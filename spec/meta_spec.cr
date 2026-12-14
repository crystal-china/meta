require "spec"
require "../src/meta"

describe "Meta" do
  it "lists direct and recursive subclasses without depending on sibling order" do
    Foo.subclasses.map(&.name).sort.should eq(["Bar", "Baz"])
    Foo.all_subclasses.map(&.name).sort.should eq(["Bar", "Baz", "End"])
  end

  it "lists class methods declared on the receiver" do
    foo_names = Foo.class_methods["Foo.class"].map(&.name)
    bar_names = Bar.class_methods["Bar.class"].map(&.name)

    foo_names.should contain("cfoo")
    foo_names.should_not contain("foo1")
    foo_names.should_not contain("cbar")
    bar_names.should contain("cbar")
    bar_names.should_not contain("cfoo")
  end

  it "lists local constants and nested types without inherited constants" do
    Foo.constants.sort.should eq(["A", "Nested"])
    Bar.constants.should be_empty
  end

  it "preserves the order of user-defined ancestors" do
    Bar.ancestors.select { |name| name == "M" || name == "Foo" }.should eq(["M", "Foo"])
    Bar.ancestors.should_not contain("Bar")
  end

  it "walks from the direct superclass to Object" do
    chain = Bar.new.superclasses

    chain.first.should eq("Foo")
    chain.last.should eq("Object")
    chain.should_not contain("Bar")
  end

  it "lists module includers without depending on declaration order" do
    M.includers.sort.should eq(["Bar", "End"])
  end

  it "only lists direct module includers" do
    MetaSpecDirectInclusion.includers.should eq(["MetaSpecDirectIncluderParent"])
  end

  it "lists an object's own methods without inherited or included methods" do
    foo_names = Foo.new.methods["Foo"].map(&.name)
    bar_names = Bar.new.methods["Bar"].map(&.name)

    foo_names.should contain("foo1")
    foo_names.should contain("foo2")
    bar_names.should contain("bar1")
    bar_names.should contain("bar2")
    bar_names.should_not contain("foo1")
    bar_names.should_not contain("m1")
  end

  it "lists instance variables" do
    Foo.new.instance_vars.should eq(["@arg"])
  end

  it "lists instance methods through the class entry point" do
    names = Foo.methods["Foo"].map(&.name)

    names.should contain("foo1")
    names.should contain("foo2")
    names.should_not contain("cfoo")
    names.should_not contain("bar1")
  end

  it "can query methods declared in a module" do
    names = M.methods["M"].map(&.name)

    names.should contain("m1")
    names.should contain("m2")
    names.should_not contain("foo1")
  end
end

module M
  def m1
  end

  def m2
  end
end

class Foo
  A = 1

  class Nested
  end

  def initialize(@arg = 1)
  end

  def foo1
  end

  def foo2
  end

  def self.cfoo
  end
end

class Bar < Foo
  include M

  def bar1
  end

  def bar2
  end

  def self.cbar
  end
end

class Baz < Foo
  def baz1
  end

  def baz2
  end

  def self.cbaz
  end
end

class End < Baz
  include M
end

module MetaSpecDirectInclusion
end

class MetaSpecDirectIncluderParent
  include MetaSpecDirectInclusion
end

class MetaSpecDirectIncluderChild < MetaSpecDirectIncluderParent
end
