require "spec"
require "../src/meta"

describe "Method owner metadata" do
  it "identifies the receiver's declarations through class and instance queries" do
    [MetaSpecMethodOwners::Child.methods, MetaSpecMethodOwners::Child.new.methods].each do |methods|
      methods.find { |method| method.name == "local" }.not_nil!.owner.should eq("MetaSpecMethodOwners::Child")
    end
  end

  it "uses the containing type name for class methods" do
    method = MetaSpecMethodOwners::Child.class_methods.find { |entry| entry.name == "build" }.not_nil!

    method.owner.should eq("MetaSpecMethodOwners::Child")
  end

  it "reports module owners for instance and class method declarations" do
    MetaSpecMethodOwners::Mixin.methods.find { |method| method.name == "mixed" }.not_nil!.owner.should eq("MetaSpecMethodOwners::Mixin")
    MetaSpecMethodOwners::Mixin.class_methods.find { |method| method.name == "utility" }.not_nil!.owner.should eq("MetaSpecMethodOwners::Mixin")
  end

  it "retains declaring owners for inherited, mixed-in, and overridden methods" do
    [MetaSpecMethodOwners::Child.all_methods, MetaSpecMethodOwners::Child.new.all_methods].each do |groups|
      groups = groups.group_by(&.owner.not_nil!)
      groups.each do |owner, entries|
        entries.each { |method| method.owner.should eq(owner) }
      end

      groups["MetaSpecMethodOwners::Child"].find { |method| method.name == "shared" }.not_nil!.owner.should eq("MetaSpecMethodOwners::Child")
      groups["MetaSpecMethodOwners::Parent"].find { |method| method.name == "shared" }.not_nil!.owner.should eq("MetaSpecMethodOwners::Parent")
      groups["MetaSpecMethodOwners::Parent"].find { |method| method.name == "inherited" }.not_nil!.owner.should eq("MetaSpecMethodOwners::Parent")
      groups["MetaSpecMethodOwners::Mixin"].find { |method| method.name == "mixed" }.not_nil!.owner.should eq("MetaSpecMethodOwners::Mixin")
    end
  end

  it "preserves concrete generic arguments for classes, ancestors, and mixins" do
    groups = MetaSpecMethodOwners::Generic(Int32).new.all_methods.group_by(&.owner.not_nil!)

    groups["MetaSpecMethodOwners::Generic(Int32)"].find { |method| method.name == "echo" }.not_nil!.owner.should eq("MetaSpecMethodOwners::Generic(Int32)")
    groups["MetaSpecMethodOwners::GenericParent(Array(Int32))"].find { |method| method.name == "generic_inherited" }.not_nil!.owner.should eq("MetaSpecMethodOwners::GenericParent(Array(Int32))")
    groups["MetaSpecMethodOwners::GenericMixin(Int32)"].find { |method| method.name == "generic_mixed" }.not_nil!.owner.should eq("MetaSpecMethodOwners::GenericMixin(Int32)")
    MetaSpecMethodOwners::Generic(String).methods.find { |method| method.name == "echo" }.not_nil!.owner.should eq("MetaSpecMethodOwners::Generic(String)")
    MetaSpecMethodOwners::Generic(Int32).class_methods.find { |method| method.name == "class_echo" }.not_nil!.owner.should eq("MetaSpecMethodOwners::Generic(Int32)")
  end

  it "omits template parameters from owners while preserving declared annotations" do
    method = MetaSpecMethodOwners::Generic.methods.find { |entry| entry.name == "echo" }.not_nil!

    method.owner.should eq("MetaSpecMethodOwners::Generic")
    method.args.first.restriction.should eq("T")
    method.return_type.should eq("T")
  end

  it "preserves the bare template owner while class method groups have a suffix" do
    owner = "MetaSpecMethodOwners::Generic"
    [
      {MetaSpecMethodOwners::Generic.methods, owner},
      {MetaSpecMethodOwners::Generic.class_methods, "#{owner}.class"},
    ].each do |entries, group|
      entries.should_not be_empty
      entries.each { |method| method.owner.should eq(owner) }
      AwesomePrint.format(entries, colors_enabled: false).should contain(group.inspect)
    end

    groups = MetaSpecMethodOwners::Generic.all_methods.group_by(&.owner.not_nil!)
    groups.keys.first.should eq(owner)
    groups["MetaSpecMethodOwners::GenericParent(Array(T))"].map(&.name).should contain("generic_inherited")
    groups["MetaSpecMethodOwners::GenericMixin(T)"].map(&.name).should contain("generic_mixed")
    groups.each do |declaring_owner, entries|
      entries.each { |method| method.owner.should eq(declaring_owner) }
    end
  end

  it "returns nil for top-level declarations" do
    method = methods.find { |entry| entry.name == "meta_spec_owner_top" }.not_nil!

    method.owner.should be_nil
  end
end

module MetaSpecMethodOwners
  module Mixin
    def mixed
    end

    def self.utility
    end
  end

  class Parent
    def inherited
    end

    def shared
    end
  end

  class Child < Parent
    include Mixin

    def local
    end

    def shared
    end

    def self.build
    end
  end

  module GenericMixin(T)
    def generic_mixed(value : T)
    end
  end

  class GenericParent(T)
    def generic_inherited(value : T)
    end
  end

  class Generic(T) < GenericParent(Array(T))
    include GenericMixin(T)

    def echo(value : T) : T
      value
    end

    def self.class_echo
    end
  end
end

def meta_spec_owner_top
end
