require "spec"
require "../src/meta"

describe "Quoted external argument names" do
  it "quotes names through every method query while preserving their raw metadata" do
    [
      {MetaSpecQuotedArguments.methods("spaced").first, "spaced"},
      {MetaSpecQuotedArguments.new.methods("spaced").first, "spaced"},
      {MetaSpecQuotedArguments.class_methods("spaced").first, "spaced"},
      {MetaSpecQuotedArguments.all_methods("spaced", owner: MetaSpecQuotedArguments).first, "spaced"},
      {methods(/^meta_spec_quoted_argument_top$/).first, "meta_spec_quoted_argument_top"},
    ].each do |method, name|
      arg = method.args.first
      arg.name.should eq("odd key")
      arg.internal_name.should eq("value")
      arg.to_s.should eq(%q("odd key" value : Int32))
      arg.inspect.should eq(arg.to_s)
      method.to_s.should eq(%(def #{name}("odd key" value : Int32)))
      method.inspect.should eq(method.to_s)
    end
  end

  it "escapes quotes, backslashes and line breaks" do
    [
      {"escaped", %q(quote"\slash), %q("quote\"\\slash" value : Int32)},
      {"line_break", "line\nkey", %q("line\nkey" value : Int32)},
    ].each do |name, external_name, signature|
      arg = MetaSpecQuotedArguments.methods(name).first.args.first
      arg.name.should eq(external_name)
      arg.to_s.should eq(signature)
      arg.inspect.should eq(signature)
      Meta::Arg.new(external_name, "value", "Int32", nil).to_s.should eq(signature)
    end
  end

  it "keeps ordinary names, aliases and anonymous argument markers unchanged" do
    Meta::Arg.new("value", "value", nil, nil).to_s.should eq("value")
    Meta::Arg.new("external", "value", nil, nil).to_s.should eq("external value")
    Meta::Arg.new("", "", nil, nil).to_s.should eq("")
  end

  it "uses the same quoted text in plain, colored, grouped and source-decorated output" do
    methods = MetaSpecQuotedArguments.methods("spaced")
    method = methods.first
    arg = method.args.first
    {arg, method}.each do |value|
      [false, true].each do |colors|
        formatted = AwesomePrint.format(value, colors_enabled: colors, width: nil)
        formatted.gsub(/\e\[[\d;]*m/, "").should eq(value.to_s)
        if colors
          formatted.should contain(AwesomePrint::Colors.variable(%q("odd key")))
        end
      end
    end
    {methods, methods.map(&.with_source)}.each do |values|
      values.pretty_inspect.should contain(method.to_s)
      [false, true].each do |colors|
        inspector = AwesomePrint::Inspector.new(colors_enabled: colors, width: nil)
        formatted = AwesomePrint.format(values, inspector)
        formatted.gsub(/\e\[[\d;]*m/, "").should contain(method.to_s)
        streamed = IO::Memory.new
        inspector.write_awesome(streamed, values)
        streamed.to_s.should eq(formatted)
      end
    end
    AwesomePrint.format(arg, raw: true, colors_enabled: false).should match(/@name\s*=\s*"odd key"/)
  end
end

class MetaSpecQuotedArguments
  def spaced("odd key" value : Int32)
  end

  def self.spaced("odd key" value : Int32)
  end

  def escaped("quote\"\\slash" value : Int32)
  end

  def line_break("line\nkey" value : Int32)
  end
end

def meta_spec_quoted_argument_top("odd key" value : Int32)
end
