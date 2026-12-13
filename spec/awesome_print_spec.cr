require "spec"
require "../src/meta"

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
    methods = MetaSpecAwesomePrint::Signatures.methods + MetaSpecAwesomePrint::Contract.methods

    methods.each do |method|
      method.inspect.should eq(method.to_s)

      [false, true].each do |colors_enabled|
        output = AwesomePrint.format(method, colors_enabled: colors_enabled)

        meta_spec_print_without_colors(output).should eq(method.to_s)
        output.should eq(method.to_s) unless colors_enabled
      end
    end
  end

  it "preserves reflected argument signatures, including defaults, splats, and blocks" do
    args = MetaSpecAwesomePrint::Signatures.methods.flat_map do |method|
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
    method = MetaSpecAwesomePrint::Signatures.methods.find { |entry| entry.name == "perform" }.not_nil!
    output = AwesomePrint.format(method, colors_enabled: true)

    output.should contain(AwesomePrint::Colors.keyword("def"))
    output.should contain(AwesomePrint::Colors.symbol("perform"))
    meta_spec_print_without_colors(output).should eq(method.to_s)
  end

  it "expands reflected method and argument metadata in raw mode" do
    method = MetaSpecAwesomePrint::Signatures.methods.find { |entry| entry.name == "call" }.not_nil!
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
      output = meta_spec_print_without_colors(AwesomePrint.format(groups, raw: raw, colors_enabled: true))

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
    method = MetaSpecAwesomePrint::Signatures.methods.find { |entry| entry.name == "call" }.not_nil!
    arg = MetaSpecAwesomePrint::Signatures.methods.find { |entry| entry.name == "generic" }.not_nil!.double_splat.not_nil!
    type = MetaSpecAwesomePrint::Parent.subclasses.find { |entry| entry.name == "MetaSpecAwesomePrint::Child" }.not_nil!
    values = [method, arg, type] of Crystal::Meta::AbstractMethod | Crystal::Meta::Arg | Crystal::Meta::AbstractType

    {values, {"metadata" => values}}.each do |value|
      [false, true].each do |raw|
        [false, true].each do |colors_enabled|
          formatted = AwesomePrint.format(value, raw: raw, colors_enabled: colors_enabled)
          output = meta_spec_capture_print { ap! value, raw: raw, colors_enabled: colors_enabled }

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

    private def hidden(value : Array(Int32))
    end

    protected def guarded
    end
  end
end
