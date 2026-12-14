require "spec"
require "../src/meta"

describe "Method query arrays and grouped display" do
  it "returns ordinary arrays for class, instance, module, struct and generic queries" do
    [
      {MetaSpecGroups::Child.methods, "MetaSpecGroups::Child"},
      {MetaSpecGroups::Child.new.methods, "MetaSpecGroups::Child"},
      {MetaSpecGroups::Child.class_methods, "MetaSpecGroups::Child"},
      {MetaSpecGroups::Child.all_methods(owner: MetaSpecGroups::Child), "MetaSpecGroups::Child"},
      {MetaSpecGroups::Mixin.methods, "MetaSpecGroups::Mixin"},
      {MetaSpecGroups::Mixin.class_methods, "MetaSpecGroups::Mixin"},
      {MetaSpecGroups::Value.methods, "MetaSpecGroups::Value"},
      {MetaSpecGroups::Generic(Int32).methods, "MetaSpecGroups::Generic(Int32)"},
      {MetaSpecGroups::Generic(Int32).class_methods, "MetaSpecGroups::Generic(Int32)"},
      {MetaSpecGroups::Generic.methods, "MetaSpecGroups::Generic"},
      {MetaSpecGroups::Generic.class_methods, "MetaSpecGroups::Generic"},
      {MetaSpecGroups::GenericMixin.methods, "MetaSpecGroups::GenericMixin"},
      {MetaSpecGroups::GenericMixin.class_methods, "MetaSpecGroups::GenericMixin"},
      {MetaSpecGroups::GenericMixin(Int32).methods, "MetaSpecGroups::GenericMixin(Int32)"},
      {MetaSpecGroups::GenericValue.methods, "MetaSpecGroups::GenericValue"},
      {MetaSpecGroups::GenericValue(Int32).methods, "MetaSpecGroups::GenericValue(Int32)"},
      {MetaSpecGroups::Sized.methods, "MetaSpecGroups::Sized"},
      {MetaSpecGroups::Sized(Int32, 3).methods, "MetaSpecGroups::Sized(Int32, 3)"},
      {MetaSpecGroups::Variadic.methods, "MetaSpecGroups::Variadic"},
      {MetaSpecGroups::Variadic(Int32, String).methods, "MetaSpecGroups::Variadic(Int32, String)"},
    ].each do |entries, owner|
      entries.should be_a(Array(Meta::AbstractMethod))
      entries.should_not be_empty
      entries.first.should be_a(Meta::Method)
      entries.each { |method| method.owner.should eq(owner) }
    end
  end

  it "keeps instance and class groups distinct when printing a combined array" do
    entries = MetaSpecGroups::Child.methods + MetaSpecGroups::Child.class_methods
    output = AwesomePrint.format(entries, colors_enabled: false, width: nil)

    output.should contain("\"MetaSpecGroups::Child\" => [")
    output.should contain("\"MetaSpecGroups::Child.class\" => [")
    output.should contain("def local()")
    output.should contain("def build()")
  end

  it "starts all_methods with own methods and retains flat ancestor declarations" do
    own = MetaSpecGroups::Child.methods
    [MetaSpecGroups::Child.all_methods, MetaSpecGroups::Child.new.all_methods].each do |entries|
      entries.should be_a(Array(Meta::AbstractMethod))
      entries.first(own.size).should eq(own)
      entries.find { |entry| entry.name == "mixed" }.not_nil!.owner.should eq("MetaSpecGroups::Mixin")
      entries.find { |entry| entry.name == "inherited" }.not_nil!.owner.should eq("MetaSpecGroups::Parent")
    end
    own.map(&.name).should_not contain("mixed")
    own.map(&.name).should_not contain("inherited")
    class_names = MetaSpecGroups::Child.class_methods.map(&.name)
    class_names.should contain("build")
    ["local", "mixed", "inherited"].each { |name| class_names.should_not contain(name) }
  end

  it "labels top-level methods when printing without assigning a type owner" do
    entries = methods(/^meta_spec_group_top$/)
    entries.should be_a(Array(Meta::AbstractMethod))
    entries.first.owner.should be_nil
    entries.first.class_method?.should be_false
    AwesomePrint.format(entries, colors_enabled: false).should contain("\"Top-level\" => [")
  end

  it "prints nonempty query arrays as groups through format and ap!, including raw output" do
    [MetaSpecGroups::Child.methods, MetaSpecGroups::Child.class_methods,
     MetaSpecGroups::Child.all_methods(owner: /^MetaSpecGroups::/)].each do |entries|
      [false, true].each do |raw|
        formatted = AwesomePrint.format(entries, raw: raw, colors_enabled: false, width: nil)
        entries.each do |method|
          owner = method.class_method? ? "#{method.owner}.class" : method.owner.not_nil!
          formatted.should contain(owner.inspect)
          formatted.should contain(raw ? "@args" : method.to_s)
        end
        previous_output = AwesomePrint.output
        output = IO::Memory.new
        begin
          AwesomePrint.output = output
          ap!(entries, raw: raw, colors_enabled: false, width: nil).should be(entries)
          output.to_s.split('\n', 2)[1].should eq(formatted + "\n")
        ensure
          AwesomePrint.output = previous_output
        end
      end
    end
  end
end

module MetaSpecGroups
  module Empty
  end

  module Mixin
    def mixed
    end

    def self.utility
    end
  end

  class Parent
    def inherited
    end
  end

  class Child < Parent
    include Mixin

    def local
    end

    def self.build
    end
  end

  struct Value
    def local
    end
  end

  class Generic(T)
    def echo(value : T) : T
      value
    end

    def self.build
    end
  end

  module GenericMixin(T)
    def mixed(value : T)
    end

    def self.build
    end
  end

  struct GenericValue(T)
    def local(value : T)
    end
  end

  class Sized(T, N)
    def local(value : T)
    end
  end

  class Variadic(*T)
    def local
    end
  end
end

def meta_spec_group_top
end
