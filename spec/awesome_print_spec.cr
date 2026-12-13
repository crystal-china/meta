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
    type = Crystal::Meta::Type.new(String)
    output = AwesomePrint.format(type, raw: true, colors_enabled: false)

    output.should contain("Crystal::Meta::Type(")
    output.should contain("@type = String")
  end

  it "uses the same type representation in format and ap!, including raw mode" do
    type = Crystal::Meta::Type.new(String)

    [false, true].each do |raw|
      [false, true].each do |colors_enabled|
        output = meta_spec_capture_type_print do
          ap!(type, raw: raw, colors_enabled: colors_enabled).should eq(type)
        end

        body = output.split('\n', 2)[1]
        body.should eq(AwesomePrint.format(type, raw: raw, colors_enabled: colors_enabled) + "\n")
      end
    end
  end
end

private def meta_spec_capture_type_print(&)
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
end
