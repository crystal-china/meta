require "spec"
require "../src/meta"

describe "Method source display" do
  it "explicitly adds reflected source locations while preserving the original method" do
    [
      {MetaSpecSourceDisplay::Receiver.methods.values.first, "call"},
      {MetaSpecSourceDisplay::Receiver.new.methods.values.first, "call"},
      {MetaSpecSourceDisplay::Receiver.class_methods.values.first, "build"},
      {methods["Top-level"], "meta_spec_source_display_top"},
    ].each do |methods, name|
      method = methods.find { |entry| entry.name == name }.not_nil!
      signature = method.to_s
      display = method.with_source
      filename = method.filename.not_nil!
      line = method.line_number.not_nil!

      File.expand_path(filename).should eq(File.expand_path(__FILE__))
      display.method.should eq(method)
      display.to_s.should eq("#{signature} # #{filename}:#{line}")
      display.inspect.should eq(display.to_s)
      method.to_s.should eq(signature)
      method.inspect.should eq(signature)
      AwesomePrint.format(method, colors_enabled: false).should eq(signature)
    end
  end

  it "uses each declaration's location for overrides and mixins" do
    groups = MetaSpecSourceDisplay::Receiver.new.all_methods

    [
      {"MetaSpecSourceDisplay::Receiver", "call"},
      {"MetaSpecSourceDisplay::Parent", "call"},
      {"MetaSpecSourceDisplay::Mixin", "mixed"},
    ].each do |owner, name|
      method = groups[owner].find { |entry| entry.name == name }.not_nil!
      location = "#{method.filename.not_nil!}:#{method.line_number.not_nil!}"

      AwesomePrint.format(method.with_source, colors_enabled: false, width: nil).should eq("#{method.to_s} # #{location}")
    end
  end

  it "colors the signature and source separately without changing their text" do
    method = MetaSpecSourceDisplay::Receiver.methods.values.first.find { |entry| entry.name == "call" }.not_nil!
    display = method.with_source
    output = AwesomePrint.format(display, colors_enabled: true, width: nil)

    output.should contain(AwesomePrint::Colors.keyword("def"))
    output.should contain(AwesomePrint::Colors.symbol("call"))
    output.should end_with(AwesomePrint::Colors.gray("# #{method.filename}:#{method.line_number}"))
    output.gsub(/\e\[[\d;]*m/, "").should eq(display.to_s)
    AwesomePrint.format(display, colors_enabled: false, width: nil).should eq(display.to_s)
  end

  it "handles missing filenames and line numbers without inventing a location" do
    [
      {nil, nil, ""},
      {nil, 7, ""},
      {"", 7, ""},
      {"sample.cr", nil, " # sample.cr"},
      {"sample.cr", 7, " # sample.cr:7"},
    ].each do |filename, line, suffix|
      method = Crystal::Meta::Method.new("call", [] of Crystal::Meta::Arg, nil, nil, filename: filename, line_number: line)
      display = method.with_source

      display.to_s.should eq("def call()#{suffix}")
      AwesomePrint.format(display, colors_enabled: false, width: nil).should eq(display.to_s)
      AwesomePrint.format(display, colors_enabled: true, width: nil).gsub(/\e\[[\d;]*m/, "").should eq(display.to_s)
    end
  end

  it "expands the original method metadata in raw mode" do
    method = MetaSpecSourceDisplay::Receiver.class_methods.values.first.find { |entry| entry.name == "build" }.not_nil!

    [false, true].each do |colors_enabled|
      AwesomePrint.format(method.with_source, raw: true, colors_enabled: colors_enabled).should eq(
        AwesomePrint.format(method, raw: true, colors_enabled: colors_enabled)
      )
    end
  end

  it "works in grouped collections and ap! with the current inspector options" do
    groups = MetaSpecSourceDisplay::Receiver.new.all_methods.select { |owner, _| owner.starts_with?("MetaSpecSourceDisplay::") }
    display = groups.transform_values { |methods| methods.map(&.with_source) }

    [false, true].each do |raw|
      [false, true].each do |colors_enabled|
        formatted = AwesomePrint.format(display, raw: raw, colors_enabled: colors_enabled, indent_size: 2, index: false, width: nil)
        output = meta_spec_capture_source_display do
          ap! display, raw: raw, colors_enabled: colors_enabled, indent_size: 2, index: false, width: nil
        end

        output.split('\n', 2)[1].should eq(formatted + "\n")
        unless raw
          plain = formatted.gsub(/\e\[[\d;]*m/, "")
          display.each_value do |methods|
            methods.each { |method| plain.should contain(method.to_s) }
          end
        end
      end
    end
  end
end

private def meta_spec_capture_source_display(&)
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

module MetaSpecSourceDisplay
  module Mixin
    def mixed
    end
  end

  class Parent
    def call(value : Int32 = 1) : Int32
      value
    end
  end

  class Receiver < Parent
    include Mixin

    def call(value : Int32 = 2) : Int32
      value
    end

    def self.build
    end
  end
end

def meta_spec_source_display_top
end
