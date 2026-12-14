require "spec"
require "../src/meta"

describe "Method query groups" do
  it "returns one owner group for class, instance, module, struct and generic queries" do
    [
      {MetaSpecGroups::Child.methods, "MetaSpecGroups::Child"},
      {MetaSpecGroups::Child.new.methods, "MetaSpecGroups::Child"},
      {MetaSpecGroups::Child.class_methods, "MetaSpecGroups::Child.class"},
      {MetaSpecGroups::Mixin.methods, "MetaSpecGroups::Mixin"},
      {MetaSpecGroups::Mixin.class_methods, "MetaSpecGroups::Mixin.class"},
      {MetaSpecGroups::Value.methods, "MetaSpecGroups::Value"},
      {MetaSpecGroups::Generic(Int32).methods, "MetaSpecGroups::Generic(Int32)"},
      {MetaSpecGroups::Generic(Int32).class_methods, "MetaSpecGroups::Generic(Int32).class"},
      {MetaSpecGroups::Generic.methods, "MetaSpecGroups::Generic"},
      {MetaSpecGroups::Generic.class_methods, "MetaSpecGroups::Generic.class"},
      {MetaSpecGroups::GenericMixin.methods, "MetaSpecGroups::GenericMixin"},
      {MetaSpecGroups::GenericMixin.class_methods, "MetaSpecGroups::GenericMixin.class"},
      {MetaSpecGroups::GenericMixin(Int32).methods, "MetaSpecGroups::GenericMixin(Int32)"},
      {MetaSpecGroups::GenericValue.methods, "MetaSpecGroups::GenericValue"},
      {MetaSpecGroups::GenericValue(Int32).methods, "MetaSpecGroups::GenericValue(Int32)"},
      {MetaSpecGroups::Sized.methods, "MetaSpecGroups::Sized"},
      {MetaSpecGroups::Sized(Int32, 3).methods, "MetaSpecGroups::Sized(Int32, 3)"},
      {MetaSpecGroups::Variadic.methods, "MetaSpecGroups::Variadic"},
      {MetaSpecGroups::Variadic(Int32, String).methods, "MetaSpecGroups::Variadic(Int32, String)"},
    ].each do |groups, owner|
      groups.should be_a(Hash(String, Array(Meta::AbstractMethod)))
      groups.keys.should eq([owner])
      groups[owner].should_not be_empty
      groups[owner].each { |method| method.owner.should eq(owner.sub(/\.class$/, "")) }
    end
  end

  it "keeps instance and class groups distinct when combining query results" do
    groups = MetaSpecGroups::Child.methods.merge(MetaSpecGroups::Child.class_methods)

    groups.keys.should eq(["MetaSpecGroups::Child", "MetaSpecGroups::Child.class"])
    groups["MetaSpecGroups::Child"].map(&.name).should contain("local")
    groups["MetaSpecGroups::Child.class"].map(&.name).should contain("build")
  end

  it "starts all_methods with the same own group and keeps ancestor arrays flat" do
    own = MetaSpecGroups::Child.methods

    [MetaSpecGroups::Child.all_methods, MetaSpecGroups::Child.new.all_methods].each do |groups|
      groups.first.should eq(own.first)
      groups["MetaSpecGroups::Mixin"].map(&.name).should contain("mixed")
      groups["MetaSpecGroups::Parent"].map(&.name).should contain("inherited")
      groups.each_value { |entries| entries.should be_a(Array(Meta::AbstractMethod)) }
    end

    own["MetaSpecGroups::Child"].map(&.name).should_not contain("mixed")
    own["MetaSpecGroups::Child"].map(&.name).should_not contain("inherited")
    class_names = MetaSpecGroups::Child.class_methods["MetaSpecGroups::Child.class"].map(&.name)
    class_names.should contain("build")
    ["local", "mixed", "inherited"].each { |name| class_names.should_not contain(name) }
  end

  it "groups top-level declarations under a display label without assigning them a type owner" do
    groups = methods

    groups.should be_a(Hash(String, Array(Meta::AbstractMethod)))
    groups.keys.should eq(["Top-level"])
    entry = groups["Top-level"].find { |method| method.name == "meta_spec_group_top" }.not_nil!
    entry.owner.should be_nil
    entry.class_method?.should be_false
  end

  it "prints every query as owner groups through format and ap!, including raw output" do
    [MetaSpecGroups::Child.methods, MetaSpecGroups::Child.class_methods, MetaSpecGroups::Child.all_methods,
     MetaSpecGroups::Empty.methods].each do |groups|
      [false, true].each do |raw|
        formatted = AwesomePrint.format(groups, raw: raw, colors_enabled: false, width: nil)
        groups.each do |owner, entries|
          formatted.should contain(owner.inspect)
          if raw
            formatted.should contain("@args") unless entries.empty?
          else
            entries.each { |entry| formatted.should contain(entry.to_s) }
          end
        end

        previous_output = AwesomePrint.output
        output = IO::Memory.new
        begin
          AwesomePrint.output = output
          ap! groups, raw: raw, colors_enabled: false, width: nil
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
