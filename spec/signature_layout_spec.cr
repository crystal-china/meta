require "spec"
require "../src/meta"

describe "Reflected signature layout" do
  it "wraps real method parameters at the default width without splitting expressions" do
    method = MetaSpecSignatureLayout::Contract.methods.values.first.find { |entry| entry.name == "call" }.not_nil!
    expected = <<-TEXT
private abstract def call(
    external value : Hash(String, Array(Int32 | Nil)),
    factory : Proc(Int32, String),
    label = "a,b(c)",
    state = :ready
) : String
TEXT

    AwesomePrint.format(method, colors_enabled: false).should eq(expected)
    colored = AwesomePrint.format(method, colors_enabled: true)
    meta_spec_layout_plain(colored).should eq(expected)
    colored.should contain(AwesomePrint::Colors.keyword("private"))
    colored.should contain(AwesomePrint::Colors.keyword("abstract"))
    colored.should contain(AwesomePrint::Colors.symbol(":ready"))
    method.to_s.should_not contain('\n')
    method.inspect.should eq(method.to_s)
  end

  it "uses visible width at the exact fit boundary" do
    method = MetaSpecSignatureLayout::Signatures.methods.values.first.find { |entry| entry.name == "compact" }.not_nil!
    signature = method.to_s

    [false, true].each do |colors|
      fitting = AwesomePrint.format(method, width: signature.size, colors_enabled: colors)
      meta_spec_layout_plain(fitting).should eq(signature)
      wrapped = AwesomePrint.format(method, width: signature.size - 1, colors_enabled: colors)
      meta_spec_layout_plain(wrapped).should eq("def compact(\n    first : Int32,\n    second : String\n)")
    end
  end

  it "preserves canonical signatures when width or multiline layout is disabled" do
    method = MetaSpecSignatureLayout::Contract.methods.values.first.find { |entry| entry.name == "call" }.not_nil!
    {method, method.with_source}.each do |value|
      [false, true].each do |colors|
        meta_spec_layout_plain(AwesomePrint.format(value, width: nil, colors_enabled: colors)).should eq(value.to_s)
        meta_spec_layout_plain(AwesomePrint.format(value, width: 1, multiline: false, colors_enabled: colors)).should eq(value.to_s)
      end
    end
  end

  it "treats type and default fragments as indivisible even when they exceed the width" do
    method = MetaSpecSignatureLayout::Signatures.methods.values.first.find { |entry| entry.name == "literals" }.not_nil!
    plain = AwesomePrint.format(method, width: 20, colors_enabled: false)
    colored = AwesomePrint.format(method, width: 20, colors_enabled: true)

    plain.should contain('\n')
    method.args.each { |arg| plain.should contain(arg.to_s) }
    plain.lines.any? { |line| line.size > 20 }.should be_true
    meta_spec_layout_plain(colored).should eq(plain)
  end

  it "keeps splats, blocks and forall attached to their metadata elements" do
    method = MetaSpecSignatureLayout::Signatures.methods.values.first.find { |entry| entry.name == "generic" }.not_nil!
    expected = <<-TEXT
def generic(
  first : T,
  *rest : U,
  **options,
  &block : (T -> U)
) : U forall T, U
TEXT

    plain = AwesomePrint.format(method, width: 30, indent_size: 2, colors_enabled: false)
    plain.should eq(expected)
    meta_spec_layout_plain(AwesomePrint.format(method, width: 30, indent_size: 2, colors_enabled: true)).should eq(plain)

    {
      "keyword_only" => "def keyword_only(\n  *,\n  enabled = false\n)",
      "yielding"     => "def yielding(\n  value : Int32,\n  &\n)",
    }.each do |name, expected|
      entry = MetaSpecSignatureLayout::Signatures.methods.values.first.find { |candidate| candidate.name == name }.not_nil!
      AwesomePrint.format(entry, width: 10, indent_size: 2, colors_enabled: false).should eq(expected)
    end
  end

  it "accounts for array indices, mapping keys and nested indentation" do
    method = MetaSpecSignatureLayout::Signatures.methods.values.first.find { |entry| entry.name == "compact" }.not_nil!
    width = method.to_s.size
    AwesomePrint.format(method, width: width, colors_enabled: false).should eq(method.to_s)
    values = {"methods" => [method]}
    expected = <<-TEXT
{
  "methods" => [
    [0] def compact(
      first : Int32,
      second : String
    )
  ]
}
TEXT

    AwesomePrint.format(values, width: width, indent_size: 2, colors_enabled: false).should eq(expected)
    colored = AwesomePrint.format(values, width: width, indent_size: 2, colors_enabled: true)
    meta_spec_layout_plain(colored).should eq(expected)
    keyed = AwesomePrint.format({method: method}, width: width, indent_size: 2, colors_enabled: false)
    keyed.should contain("method: def compact(\n    first : Int32,\n    second : String\n  )")
  end

  it "can move a source location to its own line while keeping a fitting signature flat" do
    method = MetaSpecSignatureLayout::Signatures.methods.values.first.find { |entry| entry.name == "compact" }.not_nil!
    display = method.with_source
    width = method.to_s.size
    expected = "#{method}\n# #{method.filename}:#{method.line_number}"

    AwesomePrint.format(display, width: width, colors_enabled: false).should eq(expected)
    meta_spec_layout_plain(AwesomePrint.format(display, width: width, colors_enabled: true)).should eq(expected)
    display.to_s.should eq("#{method} # #{method.filename}:#{method.line_number}")
  end

  it "leaves standalone arguments and empty parameter lists intact" do
    method = MetaSpecSignatureLayout::Contract.methods.values.first.find { |entry| entry.name == "call" }.not_nil!
    arg = method.args.first
    AwesomePrint.format(arg, width: 1, colors_enabled: false).should eq(arg.to_s)
    empty = MetaSpecSignatureLayout::Signatures.methods.values.first.find { |entry| entry.name == "empty" }.not_nil!
    AwesomePrint.format(empty, width: 1, colors_enabled: false).should eq(empty.to_s)
  end

  it "shares layout with streamed ap! output and restores inspector state" do
    values = {"methods" => MetaSpecSignatureLayout::Contract.methods.values.first.map(&.with_source)}
    [false, true].each do |colors|
      inspector = AwesomePrint::Inspector.new(width: 50, indent_size: 2, colors_enabled: colors)
      formatted = AwesomePrint.format(values, inspector)
      inspector.current_indentation.should eq(0)
      inspector.current_column.should eq(0)
      AwesomePrint.format(values, inspector).should eq(formatted)
      stream = IO::Memory.new
      inspector.write_awesome(stream, values)
      stream.to_s.should eq(formatted)

      previous_output = AwesomePrint.output
      output = IO::Memory.new
      begin
        AwesomePrint.output = output
        ap! values, width: 50, indent_size: 2, colors_enabled: colors
        output.to_s.split('\n', 2)[1].should eq(formatted + "\n")
      ensure
        AwesomePrint.output = previous_output
      end
    end
  end

  it "continues to delegate raw output to the metadata struct formatter" do
    method = MetaSpecSignatureLayout::Contract.methods.values.first.find { |entry| entry.name == "call" }.not_nil!
    [false, true].each do |colors|
      inspector = AwesomePrint::Inspector.new(width: 20, raw: true, colors_enabled: colors)
      output = AwesomePrint.format(method, inspector)
      AwesomePrint.format(method.with_source, inspector).should eq(output)
      plain = meta_spec_layout_plain(output)
      ["@args", "@visibility", "@abstract"].each { |field| plain.should contain(field) }
      plain.should_not contain("private abstract def call(")
      arg = AwesomePrint.format(method.args.first, inspector)
      meta_spec_layout_plain(arg).should contain("@internal_name")
    end
  end
end

private def meta_spec_layout_plain(value : String)
  value.gsub(/\e\[[\d;]*m/, "")
end

module MetaSpecSignatureLayout
  abstract class Contract
    private abstract def call(external value : Hash(String, Array(Int32 | Nil)), factory : Proc(Int32, String), label = "a,b(c)", state = :ready) : String
  end

  class Signatures
    def compact(first : Int32, second : String)
    end

    def literals(value : Hash(String, Array(Int32 | Nil)), words = %w(one,two three), pattern = /a,b\(c\)/, label = "a,b(c) with spaces")
    end

    def generic(first : T, *rest : U, **options, &block : T -> U) : U forall T, U
      block.call(first)
    end

    def keyword_only(*, enabled = false)
    end

    def yielding(value : Int32, &)
      yield value
    end

    def empty
    end
  end
end
