require "spec"
require "../src/meta"

describe "Object#all_methods" do
  it "can exclude module methods and only walk the superclass chain" do
    MetaSpecChild.new.all_methods(include_module: false).keys.should eq([
      "MetaSpecChild",
      "MetaSpecParent",
      "Reference",
      "Object",
    ])
  end

  it "handles Comparable ancestors with different generic arguments" do
    1.all_methods.keys.should contain("Comparable(Number)")
    "a".all_methods.keys.should contain("Comparable(String)")
    [1, 2].all_methods.keys.should contain("Comparable(Array(T))")
    {1, 2}.all_methods.keys.should contain("Comparable(Tuple(*T))")
    MetaSpecEnum::One.all_methods.keys.should contain("Comparable(Enum)")
  end

  it "uses Comparable methods for Comparable ancestor entries" do
    comparable_methods = 1.all_methods["Comparable(Number)"].map(&.to_s)

    comparable_methods.should contain("def <(other : T) : Bool")
    comparable_methods.should contain("def <=(other : T)")
  end
end

enum MetaSpecEnum
  One
end

module MetaSpecMixin
  def mixed_method
  end
end

class MetaSpecParent
  def parent_method
  end
end

class MetaSpecChild < MetaSpecParent
  include MetaSpecMixin

  def child_method
  end
end
