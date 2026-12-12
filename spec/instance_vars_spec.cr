require "spec"
require "../src/meta"

describe "Object#instance_vars" do
  it "includes inherited and local instance variables" do
    MetaSpecIvarChild.new(1).instance_vars.sort.should eq(["@child", "@parent"])
  end

  it "returns a typed empty array for objects without instance variables" do
    vars = MetaSpecIvarEmpty.new.instance_vars

    vars.should be_a(Array(String))
    vars.should be_empty
  end

  it "works for structs" do
    MetaSpecIvarValue.new("value").instance_vars.should eq(["@value"])
  end
end

class MetaSpecIvarParent
  def initialize(@parent : Int32)
  end
end

class MetaSpecIvarChild < MetaSpecIvarParent
  @child = "child"
end

class MetaSpecIvarEmpty
end

struct MetaSpecIvarValue
  def initialize(@value : String)
  end
end
