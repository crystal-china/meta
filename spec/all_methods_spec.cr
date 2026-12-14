require "spec"
require "semantic_version"
require "../src/meta"

describe "Object#all_methods" do
  it "uses the receiver type as the owner for both class objects and instances" do
    [true, false].each do |include_module|
      [
        MetaSpecChild.all_methods(include_module: include_module),
        MetaSpecChild.new.all_methods(include_module: include_module),
      ].each do |groups|
        groups = groups.group_by(&.owner.not_nil!)
        groups.keys.first.should eq("MetaSpecChild")
        groups.has_key?("Class").should be_false
        groups["MetaSpecChild"].map(&.name).should contain("child_method")
        groups["MetaSpecChild"].map(&.name).should_not contain("child_class_method")
        groups["MetaSpecParent"].map(&.name).should contain("parent_method")
        groups.has_key?("MetaSpecMixin").should eq(include_module)
        groups.has_key?("MetaSpecParentMixin").should eq(include_module)
      end
    end
  end

  it "preserves namespaces and concrete generic arguments in the receiver owner" do
    [true, false].each do |include_module|
      [
        MetaSpecOwnerNamespace::Generic(Int32).all_methods(include_module: include_module),
        MetaSpecOwnerNamespace::Generic(Int32).new.all_methods(include_module: include_module),
      ].each do |groups|
        groups = groups.group_by(&.owner.not_nil!)
        groups.keys.first.should eq("MetaSpecOwnerNamespace::Generic(Int32)")
        method = groups["MetaSpecOwnerNamespace::Generic(Int32)"].find { |entry| entry.name == "generic_owned" }.not_nil!
        method.args.first.restriction.should eq("T")
      end
    end
  end

  it "can exclude module methods and only walk the superclass chain" do
    groups = MetaSpecChild.new.all_methods(include_module: false).group_by(&.owner.not_nil!)

    groups.keys.select(&.starts_with?("MetaSpec")).should eq([
      "MetaSpecChild",
      "MetaSpecParent",
    ])
    groups.keys.last.should eq("Object")
    groups.values.flatten.map(&.name).should_not contain("mixed_method")
    groups.values.flatten.map(&.name).should_not contain("parent_mixed_method")
  end

  it "groups methods by their declaring class or module" do
    groups = MetaSpecChild.new.all_methods.group_by(&.owner.not_nil!)

    groups["MetaSpecChild"].map(&.name).should contain("child_method")
    groups["MetaSpecParent"].map(&.name).should contain("parent_method")
    groups["MetaSpecMixin"].map(&.name).should contain("mixed_method")
    groups["MetaSpecParentMixin"].map(&.name).should contain("parent_mixed_method")
    groups["MetaSpecChild"].map(&.name).should_not contain("parent_method")
    groups["MetaSpecParent"].map(&.name).should_not contain("child_method")
  end

  it "retains overridden definitions in both owner groups" do
    groups = MetaSpecChild.new.all_methods.group_by(&.owner.not_nil!)

    groups["MetaSpecChild"].count { |method| method.name == "shared_method" }.should eq(1)
    groups["MetaSpecParent"].count { |method| method.name == "shared_method" }.should eq(1)
  end

  it "handles user-defined generic mixins" do
    groups = MetaSpecGenericReceiver.new.all_methods.group_by(&.owner.not_nil!)
    method = groups["MetaSpecGenericMixin(String)"].find { |method| method.name == "generic_mixed_method" }.not_nil!

    method.args.first.restriction.should eq("T")
    MetaSpecGenericReceiver.new.all_methods(include_module: false).map(&.owner.not_nil!).uniq.should_not contain("MetaSpecGenericMixin(String)")
  end

  it "handles Comparable ancestors with different generic arguments" do
    meta_spec_comparable_samples.each_value do |groups|
      groups = groups.group_by(&.owner.not_nil!)
      groups.keys.any?(&.starts_with?("Comparable(")).should be_true
    end
  end

  it "preserves the actual Comparable owner rather than replacing it with the generic template" do
    meta_spec_comparable_samples.each do |label, groups|
      groups = groups.group_by(&.owner.not_nil!)
      owner, comparable_methods = groups.find { |name, _| name.starts_with?("Comparable(") }.not_nil!

      comparable_methods.map(&.name).should contain("<"), label
      comparable_methods.map(&.name).should contain("<="), label
      comparable_methods.each do |method|
        method.owner.should eq(owner), label
        method.class_method?.should be_false
      end
    end
  end

  it "prints previously bypassed Comparable ancestors with colors, raw fields, and streamed output" do
    meta_spec_comparable_samples.each do |label, groups|
      [false, true].each do |raw|
        plain = AwesomePrint.format(groups, raw: raw, colors_enabled: false)
        plain.should_not be_empty

        [false, true].each do |colors_enabled|
          inspector = AwesomePrint::Inspector.new(raw: raw, colors_enabled: colors_enabled)
          formatted = AwesomePrint.format(groups, inspector)
          formatted.gsub(/\e\[[\d;]*m/, "").should eq(plain), label

          output = IO::Memory.new
          inspector.write_awesome(output, groups)
          output.to_s.should eq(formatted), label
        end
      end
    end
  end
end

private def meta_spec_comparable_samples
  {
    "Int32"           => 1.all_methods,
    "Int64"           => 1_i64.all_methods,
    "Float64"         => 1.0.all_methods,
    "String"          => "a".all_methods,
    "Array"           => [1, 2].all_methods,
    "Tuple"           => {1, 2}.all_methods,
    "Enum"            => MetaSpecEnum::One.all_methods,
    "Char"            => 'a'.all_methods,
    "Time"            => Time.unix(0).all_methods,
    "Time::Span"      => 1.second.all_methods,
    "Path"            => Path.new("example").all_methods,
    "SemanticVersion" => SemanticVersion.new(1, 2, 3).all_methods,
    "Generic"         => MetaSpecComparableGeneric(Int32).new(1).all_methods,
  }
end

class MetaSpecComparableGeneric(T)
  include Comparable(self)

  getter value : T

  def initialize(@value : T)
  end

  def <=>(other : self)
    value <=> other.value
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

  def self.child_class_method
  end
end

module MetaSpecGenericMixin(T)
  def generic_mixed_method(value : T)
  end
end

class MetaSpecGenericReceiver
  include MetaSpecGenericMixin(String)
end

module MetaSpecOwnerNamespace
  class Generic(T)
    def generic_owned(value : T)
    end
  end
end
