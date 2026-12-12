require "spec"
require "../src/meta"

describe "Class subclass introspection" do
  it "preserves concrete generic arguments in direct subclasses" do
    MetaSpecGenericParent(Int32).subclasses.map(&.name).sort.should eq([
      "MetaSpecGenericChild(Int32)",
      "MetaSpecIntChild",
    ])
    MetaSpecGenericParent(String).subclasses.map(&.name).should eq([
      "MetaSpecGenericChild(String)",
    ])
  end

  it "only includes descendants of the requested generic instance" do
    MetaSpecGenericParent(Int32).all_subclasses.map(&.name).sort.should eq([
      "MetaSpecGenericChild(Int32)",
      "MetaSpecIntChild",
      "MetaSpecIntGrandchild",
    ])
    MetaSpecGenericParent(String).all_subclasses.map(&.name).sort.should eq([
      "MetaSpecGenericChild(String)",
      "MetaSpecStringGrandchild",
    ])
  end

  it "retains the generic instance when querying a returned type" do
    child = MetaSpecGenericParent(String).subclasses.first

    (child.type == MetaSpecGenericChild(String)).should be_true
    child.all_subclasses.map(&.name).should eq(["MetaSpecStringGrandchild"])
  end

  it "can enumerate uninstantiated generic templates" do
    MetaSpecGenericParent.subclasses.map(&.name).sort.should eq([
      "MetaSpecGenericChild(T)",
      "MetaSpecIntChild",
    ])
    MetaSpecGenericParent.all_subclasses.map(&.name).sort.should eq([
      "MetaSpecGenericChild(T)",
      "MetaSpecIntChild",
      "MetaSpecIntGrandchild",
      "MetaSpecStringGrandchild",
    ])
  end

  it "returns empty collections for generic instances without subclasses" do
    MetaSpecGenericChild(Bool).subclasses.should be_empty
    MetaSpecGenericChild(Bool).all_subclasses.should be_empty
  end

  it "preserves namespaces, nested type arguments, and multiple generic arguments" do
    MetaSpecSubclassNamespace::Parent(Array(Int32)).subclasses.map(&.name).sort.should eq([
      "MetaSpecSubclassNamespace::Child(Array(Int32), Bool)",
      "MetaSpecSubclassNamespace::Child(Array(Int32), String)",
    ])
  end

  it "keeps descendants of multiple generic specializations in their own branches" do
    MetaSpecSubclassNamespace::Parent(Array(Int32)).all_subclasses.map(&.name).sort.should eq([
      "MetaSpecSubclassNamespace::Child(Array(Int32), Bool)",
      "MetaSpecSubclassNamespace::Child(Array(Int32), String)",
      "MetaSpecSubclassNamespace::IntBool",
      "MetaSpecSubclassNamespace::IntString",
    ])
    MetaSpecSubclassNamespace::Parent(Array(String)).all_subclasses.map(&.name).sort.should eq([
      "MetaSpecSubclassNamespace::Child(Array(String), Int32)",
      "MetaSpecSubclassNamespace::StringInt",
    ])
  end
end

class MetaSpecGenericParent(T)
end

class MetaSpecGenericChild(T) < MetaSpecGenericParent(T)
end

class MetaSpecIntChild < MetaSpecGenericParent(Int32)
end

class MetaSpecIntGrandchild < MetaSpecGenericChild(Int32)
end

class MetaSpecStringGrandchild < MetaSpecGenericChild(String)
end

module MetaSpecSubclassNamespace
  class Parent(T)
  end

  class Child(T, U) < Parent(T)
  end

  class IntString < Child(Array(Int32), String)
  end

  class IntBool < Child(Array(Int32), Bool)
  end

  class StringInt < Child(Array(String), Int32)
  end
end
