require "spec"
require "../src/meta"

private alias MetaSpecRecursiveMethodHashValue = Array(Meta::AbstractMethod) | Array(Meta::MethodWithSource) | Hash(String, MetaSpecRecursiveMethodHashValue)

describe "Method array printing" do
  it "keeps same-name declarations in a flat array with their owners" do
    entries = MetaSpecArrayPrinting::Child.all_methods(/^shared$/)

    entries.should be_a(Array(Meta::AbstractMethod))
    entries.map(&.name).should eq(["shared", "shared"])
    entries.map(&.owner).should eq(["MetaSpecArrayPrinting::Child", "MetaSpecArrayPrinting::Parent"])
    entries.first.should be_a(Meta::Method)
  end

  it "groups methods and source displays for both printers without changing array inspection" do
    entries = MetaSpecArrayPrinting::Child.all_methods(/^shared$/)
    {entries, entries.map(&.with_source)}.each do |values|
      values.inspect.should start_with("[")
      plain = values.pretty_inspect
      awesome = AwesomePrint.format(values, colors_enabled: false, width: nil)
      ["MetaSpecArrayPrinting::Child", "MetaSpecArrayPrinting::Parent"].each do |owner|
        [plain, awesome].each do |output|
          output.should match(/#{Regex.escape(owner.inspect)}\s*=>\s*\[/)
          output.scan(Regex.new(Regex.escape(owner.inspect))).size.should eq(1)
        end
      end
      values.each do |method|
        plain.should contain(method.to_s)
        awesome.should contain(method.to_s)
      end
    end
  end

  it "retains the class suffix and source location after mapping with_source" do
    entries = MetaSpecArrayPrinting::Child.class_methods(/^build$/).map(&.with_source)
    [entries.pretty_inspect, AwesomePrint.format(entries, colors_enabled: false, width: nil)].each do |output|
      output.should match(/"MetaSpecArrayPrinting::Child\.class"\s*=>\s*\[/)
      output.should contain("# #{entries.first.method.filename}:#{entries.first.method.line_number}")
    end
  end

  it "uses grouped display for concrete and mixed method display arrays" do
    method = MetaSpecArrayPrinting::Child.methods(/^shared$/).first.as(Meta::Method)
    {[method], [method, method.with_source]}.each do |values|
      values.pretty_inspect.should match(/"MetaSpecArrayPrinting::Child"\s*=>\s*\[/)
      AwesomePrint.format(values, colors_enabled: false).should contain("\"MetaSpecArrayPrinting::Child\" => [")
    end
  end

  it "shares color, raw and streamed output behavior inside nested containers" do
    entries = MetaSpecArrayPrinting::Child.all_methods(/^shared$/)
    meta_spec_check_array_output(entries)
    meta_spec_check_array_output(entries.map(&.with_source))
  end

  it "prints union hashes containing methods or source displays" do
    entries = MetaSpecArrayPrinting::Child.methods(/^shared$/)
    values = [{"methods" => entries}, {"methods" => entries.map(&.with_source)}]
    values.each do |value|
      [false, true].each do |raw|
        inspector = AwesomePrint::Inspector.new(raw: raw, colors_enabled: false, width: nil)
        output = AwesomePrint.format(value, inspector)
        output.should contain(entries.first.owner.not_nil!.inspect)
        output.should contain(raw ? "@args" : entries.first.to_s)
        stream = IO::Memory.new
        inspector.write_awesome(stream, value)
        stream.to_s.should eq(output)
      end
    end
  end

  it "preserves recursive hash aliases containing real method arrays" do
    entries = MetaSpecArrayPrinting::Child.methods(/^shared$/)
    values = {} of String => MetaSpecRecursiveMethodHashValue
    values["methods"] = entries
    values["source"] = entries.map(&.with_source)
    values["self"] = values
    inspector = AwesomePrint::Inspector.new(colors_enabled: false, width: nil)

    output = AwesomePrint.format(values, inspector)
    output.should contain(%("self" => {...}))
    output.should contain(entries.first.owner.not_nil!.inspect)
    output.should contain(entries.first.to_s)
    stream = IO::Memory.new
    inspector.write_awesome(stream, values)
    stream.to_s.should eq(output)
    AwesomePrint.format(values, inspector).should eq(output)
  end

  it "restores multiline mode after formatting a method array as a hash key" do
    entries = MetaSpecArrayPrinting::Child.methods(/^shared$/)
    key = entries.map(&.with_source)
    values = {key => entries}
    inspector = AwesomePrint::Inspector.new(colors_enabled: false, width: nil)

    output = AwesomePrint.format(values, inspector)
    key_text = AwesomePrint.format(key, colors_enabled: false, width: nil, multiline: false)
    output.should contain("#{key_text} =>")
    output.should contain(entries.first.to_s)
    output.should contain(entries.first.owner.not_nil!.inspect)
    inspector.multiline.should be_true
    inspector.current_indentation.should eq(0)
    inspector.current_column.should eq(0)
    stream = IO::Memory.new
    inspector.write_awesome(stream, values)
    stream.to_s.should eq(output)
    inspector.multiline.should be_true
  end

  it "prints the source-map shorthand while returning the original mapped array" do
    previous_output = AwesomePrint.output
    output = IO::Memory.new
    begin
      AwesomePrint.output = output
      values = ap! MetaSpecArrayPrinting::Child.all_methods(/^shared$/).map &.with_source
      values.should be_a(Array(Meta::MethodWithSource))
      values.first.method.owner.should eq("MetaSpecArrayPrinting::Child")
      output.to_s.should contain("MetaSpecArrayPrinting::Child")
      output.to_s.should contain("MetaSpecArrayPrinting::Parent")
    ensure
      AwesomePrint.output = previous_output
    end
  end

  it "leaves ordinary and union arrays on the standard array formatting path" do
    ordinary = [[1, 2], [3, 4]]
    ordinary.pretty_inspect.should eq("[[1, 2], [3, 4]]")
    values = [[1, 2], ["a", "b"]] of Array(Int32) | Array(String)
    [false, true].each do |multiline|
      values.each do |value|
        inspector = AwesomePrint::Inspector.new(multiline: multiline, colors_enabled: false)
        output = AwesomePrint.format(value, inspector)
        stream = IO::Memory.new
        inspector.write_awesome(stream, value)
        stream.to_s.should eq(output)
        output.should start_with("[")
        output.should_not contain("=>")
      end
    end
  end
end

private def meta_spec_check_array_output(values : Array(T)) forall T
  {values, {"metadata" => [values]}}.each do |nested|
    [false, true].each do |raw|
      plain = AwesomePrint.format(nested, raw: raw, colors_enabled: false, width: nil)
      [false, true].each do |colors|
        inspector = AwesomePrint::Inspector.new(raw: raw, colors_enabled: colors, width: nil, indent_size: 4)
        formatted = AwesomePrint.format(nested, inspector)
        formatted.gsub(/\e\[[\d;]*m/, "").should eq(plain)
        output = IO::Memory.new
        inspector.write_awesome(output, nested)
        output.to_s.should eq(formatted)
        inspector.current_indentation.should eq(0)
        inspector.current_column.should eq(0)
        AwesomePrint.format(nested, inspector).should eq(formatted)
      end
      plain.should contain(raw ? "@args" : "def shared(")
    end
  end
end

module MetaSpecArrayPrinting
  class Parent
    def shared(value : Int32)
    end
  end

  class Child < Parent
    def shared(value : String)
    end

    def self.build
    end
  end
end
