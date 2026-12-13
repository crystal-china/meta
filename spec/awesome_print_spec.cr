require "spec"
require "../src/meta"

private alias MetaSpecRecursivePrintValue = Crystal::Meta::AbstractMethod | Crystal::Meta::Arg | Crystal::Meta::AbstractType | Array(MetaSpecRecursivePrintValue)

describe "Meta awesome_print integration" do
  it "formats type wrappers with the same text and colors as native classes" do
    types = {Crystal::Meta::Type.new(String), Crystal::Meta::Type.new(Hash(String, Array(Int32)))}

    types.each do |type|
      [false, true].each do |colors_enabled|
        inspector = AwesomePrint::Inspector.new(colors_enabled: colors_enabled)

        AwesomePrint.format(type, inspector).should eq(AwesomePrint.format(type.type, inspector))
      end

      type.to_s.should eq(type.type.to_s)
      type.inspect.should eq(type.to_s)
    end
  end

  it "uses the type formatter for reflected subclasses inside collections" do
    types = MetaSpecAwesomePrint::Parent.subclasses.sort_by(&.name)
    native_types = [MetaSpecAwesomePrint::Child, MetaSpecAwesomePrint::OtherChild]

    [false, true].each do |colors_enabled|
      inspector = AwesomePrint::Inspector.new(colors_enabled: colors_enabled, indent_size: 2)

      AwesomePrint.format({"types" => types}, inspector).should eq(AwesomePrint.format({"types" => native_types}, inspector))
    end
  end

  it "expands type wrapper fields in raw mode" do
    type = MetaSpecAwesomePrint::Parent.subclasses.find { |entry| entry.name == "MetaSpecAwesomePrint::Child" }.not_nil!
    output = AwesomePrint.format(type, raw: true, colors_enabled: false)

    output.should contain("Crystal::Meta::Type(")
    output.should match(/@type\s*=\s*MetaSpecAwesomePrint::Child/)
  end

  it "uses the same type representation in format and ap!, including raw mode" do
    type = Crystal::Meta::Type.new(String)

    [false, true].each do |raw|
      [false, true].each do |colors_enabled|
        output = meta_spec_capture_print do
          ap!(type, raw: raw, colors_enabled: colors_enabled).should eq(type)
        end

        body = output.split('\n', 2)[1]
        body.should eq(AwesomePrint.format(type, raw: raw, colors_enabled: colors_enabled) + "\n")
      end
    end
  end

  it "preserves reflected method signatures with colors enabled or disabled" do
    methods = MetaSpecAwesomePrint::Signatures.methods.values.first + MetaSpecAwesomePrint::Contract.methods.values.first + MetaSpecAwesomePrint::Prefixes.methods.values.first

    methods.each do |method|
      method.inspect.should eq(method.to_s)

      [false, true].each do |colors_enabled|
        output = AwesomePrint.format(method, colors_enabled: colors_enabled, width: nil)

        meta_spec_print_without_colors(output).should eq(method.to_s)
        output.should eq(method.to_s) unless colors_enabled
      end
    end
  end

  it "preserves reflected argument signatures, including defaults, splats, and blocks" do
    args = MetaSpecAwesomePrint::Signatures.methods.values.first.flat_map do |method|
      method.args + [method.double_splat, method.block_arg].compact
    end

    args.each do |arg|
      arg.inspect.should eq(arg.to_s)

      [false, true].each do |colors_enabled|
        output = AwesomePrint.format(arg, colors_enabled: colors_enabled)

        meta_spec_print_without_colors(output).should eq(arg.to_s)
        output.should eq(arg.to_s) unless colors_enabled
      end
    end
  end

  it "colors the keyword and name of a reflected public method" do
    method = MetaSpecAwesomePrint::Signatures.methods.values.first.find { |entry| entry.name == "perform" }.not_nil!
    output = AwesomePrint.format(method, colors_enabled: true, width: nil)

    output.should contain(AwesomePrint::Colors.keyword("def"))
    output.should contain(AwesomePrint::Colors.symbol("perform"))
    meta_spec_print_without_colors(output).should eq(method.to_s)
  end

  it "colors visibility and abstract prefixes from reflected metadata" do
    methods = MetaSpecAwesomePrint::Prefixes.methods.values.first
    {
      "call"           => ["abstract", "def"],
      "hidden"         => ["private", "abstract", "def"],
      "guarded"        => ["protected", "abstract", "def"],
      "private_call"   => ["private", "def"],
      "protected_call" => ["protected", "def"],
    }.each do |name, keywords|
      method = methods.find { |entry| entry.name == name }.not_nil!
      output = AwesomePrint.format(method, colors_enabled: true, width: nil)

      keywords.each { |keyword| output.should contain(AwesomePrint::Colors.keyword(keyword)) }
      output.should contain(AwesomePrint::Colors.symbol(name))
      meta_spec_print_without_colors(output).should eq(method.to_s)
    end
  end

  it "colors argument aliases and delegates type and default fragments without quoting them" do
    methods = MetaSpecAwesomePrint::Signatures.methods.values.first
    inspector = AwesomePrint::Inspector.new(colors_enabled: true, width: nil)

    ["call", "callback", "[]?"].each do |name|
      method = methods.find { |entry| entry.name == name }.not_nil!
      method.args.each do |arg|
        output = AwesomePrint.format(arg, inspector)

        output.should contain(AwesomePrint::Colors.variable(arg.name))
        if arg.internal_name != arg.name
          output.should contain(AwesomePrint::Colors.variable(arg.internal_name))
        end
        if restriction = arg.restriction
          output.should contain(AwesomePrint.highlight_fragment(restriction, inspector))
        end
        if default_value = arg.default_value
          output.should contain(AwesomePrint.highlight_fragment(default_value, inspector))
        end
        meta_spec_print_without_colors(output).should eq(arg.to_s)
      end

      output = AwesomePrint.format(method, inspector)
      output.should end_with(AwesomePrint.highlight_fragment(method.return_type.not_nil!, inspector))
      meta_spec_print_without_colors(output).should eq(method.to_s)
    end

    method = methods.find { |entry| entry.name == "call" }.not_nil!
    output = AwesomePrint.format(method, inspector)
    output.should contain(AwesomePrint::Colors.symbol(":ready"))
    output.should_not contain(AwesomePrint::Colors.class(":ready"))
    meta_spec_print_without_colors(output).should eq(method.to_s)
  end

  it "colors splats, blocks, and forall parameters using their metadata roles" do
    method = MetaSpecAwesomePrint::Signatures.methods.values.first.find { |entry| entry.name == "generic" }.not_nil!
    output = AwesomePrint.format(method, colors_enabled: true, width: nil)

    ["first", "rest", "options", "block"].each do |name|
      output.should contain(AwesomePrint::Colors.variable(name))
    end
    ["*", "**", "&"].each { |marker| output.should contain(AwesomePrint::Colors.hash(marker)) }
    output.should end_with(
      "#{AwesomePrint::Colors.keyword("forall")} #{AwesomePrint::Colors.class("T")}#{AwesomePrint::Colors.hash(",")} #{AwesomePrint::Colors.class("U")}"
    )
    meta_spec_print_without_colors(output).should eq(method.to_s)
  end

  it "colors bare splats, unnamed blocks, and operator method names without changing text" do
    methods = MetaSpecAwesomePrint::Signatures.methods.values.first
    {"keyword_only" => "*", "yielding" => "&"}.each do |name, marker|
      method = methods.find { |entry| entry.name == name }.not_nil!
      output = AwesomePrint.format(method, colors_enabled: true, width: nil)

      output.should contain(AwesomePrint::Colors.hash(marker))
      meta_spec_print_without_colors(output).should eq(method.to_s)
    end

    method = methods.find { |entry| entry.name == "[]?" }.not_nil!
    output = AwesomePrint.format(method, colors_enabled: true, width: nil)
    output.should contain(AwesomePrint::Colors.symbol("[]?"))
    meta_spec_print_without_colors(output).should eq(method.to_s)
  end

  it "expands reflected method and argument metadata in raw mode" do
    method = MetaSpecAwesomePrint::Signatures.methods.values.first.find { |entry| entry.name == "call" }.not_nil!
    arg = method.args.find { |entry| entry.name == "state" }.not_nil!
    method_output = AwesomePrint.format(method, raw: true, colors_enabled: false)
    arg_output = AwesomePrint.format(arg, raw: true, colors_enabled: false)

    method_output.should contain("Crystal::Meta::Method")
    method_output.should match(/@name\s*=\s*"call"/)
    method_output.should contain("@args")
    method_output.should contain("@accepts_block")
    arg_output.should contain("Crystal::Meta::Arg")
    arg_output.should match(/@name\s*=\s*"state"/)
    arg_output.should match(/@default_value\s*=\s*":ready"/)
  end

  it "preserves all_methods owner groups and their reflected signatures" do
    owners = ["MetaSpecAwesomePrint::Signatures", "MetaSpecAwesomePrint::Contract"]
    groups = MetaSpecAwesomePrint::Signatures.new.all_methods.select { |owner, _| owners.includes?(owner) }
    groups.keys.sort.should eq(owners.sort)

    [false, true].each do |raw|
      output = meta_spec_print_without_colors(AwesomePrint.format(groups, raw: raw, colors_enabled: true, width: nil))

      owners.each { |owner| output.should contain(owner.inspect) }
      if raw
        output.should contain("@args")
        output.should contain("@abstract")
      else
        groups.each_value do |methods|
          methods.each { |method| output.should contain(method.to_s) }
        end
      end
    end
  end

  it "prints mixed reflected metadata consistently in nested containers and ap!" do
    method = MetaSpecAwesomePrint::Signatures.methods.values.first.find { |entry| entry.name == "call" }.not_nil!
    arg = MetaSpecAwesomePrint::Signatures.methods.values.first.find { |entry| entry.name == "generic" }.not_nil!.double_splat.not_nil!
    type = MetaSpecAwesomePrint::Parent.subclasses.find { |entry| entry.name == "MetaSpecAwesomePrint::Child" }.not_nil!
    values = [method, arg, type] of Crystal::Meta::AbstractMethod | Crystal::Meta::Arg | Crystal::Meta::AbstractType

    {values, {"metadata" => values}}.each do |value|
      [false, true].each do |raw|
        [false, true].each do |colors_enabled|
          formatted = AwesomePrint.format(value, raw: raw, colors_enabled: colors_enabled, width: nil)
          output = meta_spec_capture_print { ap! value, raw: raw, colors_enabled: colors_enabled, width: nil }

          output.split('\n', 2)[1].should eq(formatted + "\n")
          plain = meta_spec_print_without_colors(formatted)
          formatted.should eq(plain) unless colors_enabled

          if raw
            ["@args", "@internal_name", "@type"].each { |field| plain.should contain(field) }
            plain.should match(/@internal_name\s*=\s*"options"/)
          else
            [method.to_s, arg.to_s, type.to_s].each { |signature| plain.should contain(signature) }
            formatted.should contain(AwesomePrint.format(type, colors_enabled: colors_enabled))
          end
        end
      end
    end
  end

  it "shares collection limits and indentation when printing reflected owner groups" do
    owner = "MetaSpecAwesomePrint::Signatures"
    methods = MetaSpecAwesomePrint::Signatures.new.all_methods[owner].sort_by(&.name)
    groups = {owner => methods}

    [false, true].each do |multiline|
      formatted = AwesomePrint.format(groups, multiline: multiline, index: false, limit: 3, indent_size: 2, colors_enabled: false)

      formatted.should contain(methods.first.to_s)
      formatted.should contain(methods.last.to_s)
      methods[1...-1].each { |method| formatted.should_not contain(method.to_s) }
      formatted.should contain("..")
      if multiline
        line = formatted.lines.find { |entry| entry.includes?(methods.first.to_s) }.not_nil!
        (line.size - line.lstrip.size).should eq(4)
      end

      output = meta_spec_capture_print do
        ap! groups, multiline: multiline, index: false, limit: 3, indent_size: 2, colors_enabled: false
      end
      output.split('\n', 2)[1].should eq(formatted + "\n")
    end
  end

  it "preserves the current inspector's limits and indentation in raw field expansion" do
    method = MetaSpecAwesomePrint::Signatures.methods.values.first.find { |entry| entry.name == "call" }.not_nil!
    arg = method.args.find { |entry| entry.name == "state" }.not_nil!
    values = {"metadata" => [arg]}
    inspector = AwesomePrint::Inspector.new(raw: true, index: false, limit: 3, indent_size: 2, colors_enabled: false)
    output = AwesomePrint.format(values, inspector)

    output.should match(/@name\s*=\s*"state"/)
    output.should match(/@default_value\s*=\s*":ready"/)
    output.should_not match(/@internal_name\s*=/)
    output.should_not match(/@restriction\s*=/)
    output.should contain("..")
    closing = output.lines.find { |line| line.strip == "}" }.not_nil!
    (closing.size - closing.lstrip.size).should eq(4)
    inspector.current_indentation.should eq(0)

    printed = meta_spec_capture_print do
      ap! values, raw: true, index: false, limit: 3, indent_size: 2, colors_enabled: false
    end
    printed.split('\n', 2)[1].should eq(output + "\n")
  end

  it "preserves recursion detection around real metadata in both normal and raw output" do
    method = MetaSpecAwesomePrint::Signatures.methods.values.first.find { |entry| entry.name == "call" }.not_nil!
    arg = method.args.first
    type = MetaSpecAwesomePrint::Parent.subclasses.first
    values = [method, arg, type] of MetaSpecRecursivePrintValue
    values << values

    [false, true].each do |raw|
      inspector = AwesomePrint::Inspector.new(raw: raw, index: false, indent_size: 2, colors_enabled: false, width: nil)
      output = AwesomePrint.format(values, inspector)

      output.should contain("[...]")
      if raw
        ["@args", "@internal_name", "@type"].each { |field| output.should contain(field) }
      else
        [method.to_s, arg.to_s, type.to_s].each { |signature| output.should contain(signature) }
      end
      inspector.current_indentation.should eq(0)
      AwesomePrint.format(values, inspector).should eq(output)

      printed = meta_spec_capture_print do
        ap! values, raw: raw, index: false, indent_size: 2, colors_enabled: false, width: nil
      end
      printed.split('\n', 2)[1].should eq(output + "\n")
    end
  end
end

private def meta_spec_print_without_colors(output : String)
  output.gsub(/\e\[[\d;]*m/, "")
end

private def meta_spec_capture_print(&)
  previous_output = AwesomePrint.output
  output = IO::Memory.new

  begin
    AwesomePrint.output = output
    yield
    output.to_s
  ensure
    AwesomePrint.output = previous_output
  end
end

module MetaSpecAwesomePrint
  class Parent
  end

  class Child < Parent
  end

  class OtherChild < Parent
  end

  abstract class Contract
    abstract def perform(value : Int32) : String
  end

  abstract class Prefixes
    abstract def call : Nil
    private abstract def hidden
    protected abstract def guarded : Nil

    private def private_call
    end

    protected def protected_call
    end
  end

  class Signatures < Contract
    def call(external value : Hash(String, Array(Int32 | Nil)), state = :ready, enabled = false, tag = nil, label = "a\"b", &block : Int32 -> String) : String
      block.call(1)
    end

    def generic(first : T, *rest : U, **options, &block : T -> U) : U forall T, U
      block.call(first)
    end

    def perform(value : Int32) : String
      value.to_s
    end

    def callback(factory : Proc(Int32, String)) : Proc(Int32, String)
      factory
    end

    def keyword_only(*, enabled = false)
    end

    def yielding(&)
      yield 1
    end

    def []?(index : Int32) : Int32?
      nil
    end

    private def hidden(value : Array(Int32))
    end

    protected def guarded
    end
  end
end
