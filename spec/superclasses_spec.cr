require "spec"
require "../src/meta"

describe "Superclass introspection" do
  it "returns nil for Object's superclass" do
    Object.superclass.should be_nil
  end

  it "returns an empty superclass chain for Object" do
    Object.superclasses.should eq([] of String)
  end

  it "returns no superclass or superclass chain for a module" do
    MetaSpecSuperclassModule.superclass.should be_nil
    MetaSpecSuperclassModule.superclasses.should eq([] of String)
  end

  it "preserves the superclass chain for classes and their instances" do
    MetaSpecSuperclassChild.superclass.should eq(MetaSpecSuperclassParent)
    MetaSpecSuperclassChild.new.superclass.should eq(MetaSpecSuperclassParent)
    chain = MetaSpecSuperclassChild.superclasses

    chain.select(&.starts_with?("MetaSpecSuperclass")).should eq([
      "MetaSpecSuperclassParent", "MetaSpecSuperclassGrandparent",
    ])
    chain.last.should eq("Object")
    MetaSpecSuperclassChild.new.superclasses.should eq(chain)
  end

  it "walks value type superclasses through Value to Object" do
    chain = MetaSpecSuperclassValue.new.superclasses

    MetaSpecSuperclassValue.superclass.should_not be_nil
    chain.should contain("Value")
    chain.last.should eq("Object")
    chain.should_not contain("MetaSpecSuperclassValue")
  end

  it "can enumerate root methods without adding fictitious superclasses" do
    Object.all_methods(include_module: false).map(&.owner.not_nil!).uniq.should eq(["Object"])
  end

  it "can enumerate value type methods along the superclass chain" do
    owners = MetaSpecSuperclassValue.new.all_methods(include_module: false).map(&.owner.not_nil!).uniq

    owners.first.should eq("MetaSpecSuperclassValue")
    owners.should contain("Value")
    owners.last.should eq("Object")
    owners.should_not contain("Nil")
  end

  it "preserves concrete generic arguments throughout the superclass chain" do
    child = MetaSpecSuperclassGenericChild(Int32).new
    expected = [
      "MetaSpecSuperclassGenericParent(Int32)",
      "MetaSpecSuperclassGenericBase(Int32)",
    ]

    (child.superclass == MetaSpecSuperclassGenericParent(Int32)).should be_true
    child.superclasses.select(&.starts_with?("MetaSpecSuperclassGeneric")).should eq(expected)
    MetaSpecSuperclassGenericChild(Int32).superclasses.should eq(child.superclasses)
    child.all_methods(include_module: false).map(&.owner.not_nil!).uniq.select(&.starts_with?("MetaSpecSuperclassGeneric")).should eq([
      "MetaSpecSuperclassGenericChild(Int32)",
      "MetaSpecSuperclassGenericParent(Int32)",
      "MetaSpecSuperclassGenericBase(Int32)",
    ])
  end
end

module MetaSpecSuperclassModule
end

class MetaSpecSuperclassGrandparent
end

class MetaSpecSuperclassParent < MetaSpecSuperclassGrandparent
end

class MetaSpecSuperclassChild < MetaSpecSuperclassParent
end

struct MetaSpecSuperclassValue
end

class MetaSpecSuperclassGenericBase(T)
  def generic_base
  end
end

class MetaSpecSuperclassGenericParent(T) < MetaSpecSuperclassGenericBase(T)
  def generic_parent
  end
end

class MetaSpecSuperclassGenericChild(T) < MetaSpecSuperclassGenericParent(T)
  def generic_child
  end
end
