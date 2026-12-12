require "spec"
require "../src/meta"

describe "Object#all_methods" do
  it "can exclude module methods and only walk the superclass chain" do
    groups = MetaSpecChild.new.all_methods(include_module: false)

    groups.keys.select(&.starts_with?("MetaSpec")).should eq([
      "MetaSpecChild",
      "MetaSpecParent",
    ])
    groups.keys.last.should eq("Object")
    groups.values.flatten.map(&.name).should_not contain("mixed_method")
    groups.values.flatten.map(&.name).should_not contain("parent_mixed_method")
  end

  it "groups methods by their declaring class or module" do
    groups = MetaSpecChild.new.all_methods

    groups["MetaSpecChild"].map(&.name).should contain("child_method")
    groups["MetaSpecParent"].map(&.name).should contain("parent_method")
    groups["MetaSpecMixin"].map(&.name).should contain("mixed_method")
    groups["MetaSpecParentMixin"].map(&.name).should contain("parent_mixed_method")
    groups["MetaSpecChild"].map(&.name).should_not contain("parent_method")
    groups["MetaSpecParent"].map(&.name).should_not contain("child_method")
  end

  it "retains overridden definitions in both owner groups" do
    groups = MetaSpecChild.new.all_methods

    groups["MetaSpecChild"].count { |method| method.name == "shared_method" }.should eq(1)
    groups["MetaSpecParent"].count { |method| method.name == "shared_method" }.should eq(1)
  end

  it "handles user-defined generic mixins" do
    groups = MetaSpecGenericReceiver.new.all_methods
    method = groups["MetaSpecGenericMixin(String)"].find { |method| method.name == "generic_mixed_method" }.not_nil!

    method.args.first.restriction.should eq("T")
    MetaSpecGenericReceiver.new.all_methods(include_module: false).keys.should_not contain("MetaSpecGenericMixin(String)")
  end

  it "handles Comparable ancestors with different generic arguments" do
    [
      1.all_methods,
      "a".all_methods,
      [1, 2].all_methods,
      {1, 2}.all_methods,
      MetaSpecEnum::One.all_methods,
    ].each do |groups|
      groups.keys.any?(&.starts_with?("Comparable(")).should be_true
    end
  end

  it "uses Comparable methods for Comparable ancestor entries" do
    _, comparable_methods = 1.all_methods.find { |owner, _| owner.starts_with?("Comparable(") }.not_nil!

    comparable_methods.map(&.name).should contain("<")
    comparable_methods.map(&.name).should contain("<=")
  end
end

enum MetaSpecEnum
  One
end

module MetaSpecMixin
  def mixed_method
  end
end

module MetaSpecParentMixin
  def parent_mixed_method
  end
end

class MetaSpecParent
  include MetaSpecParentMixin

  def parent_method
  end

  def shared_method
  end
end

class MetaSpecChild < MetaSpecParent
  include MetaSpecMixin

  def child_method
  end

  def shared_method
  end
end

module MetaSpecGenericMixin(T)
  def generic_mixed_method(value : T)
  end
end

class MetaSpecGenericReceiver
  include MetaSpecGenericMixin(String)
end
