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
    MetaSpecSuperclassChild.superclasses.should eq([
      "MetaSpecSuperclassParent", "Reference", "Object",
    ])
    MetaSpecSuperclassChild.new.superclasses.should eq([
      "MetaSpecSuperclassParent", "Reference", "Object",
    ])
  end

  it "walks value type superclasses through Value to Object" do
    MetaSpecSuperclassValue.superclass.should eq(Struct)
    MetaSpecSuperclassValue.new.superclasses.should eq(["Struct", "Value", "Object"])
  end

  it "can enumerate root methods without adding fictitious superclasses" do
    Object.all_methods(include_module: false).keys.should eq(["Object"])
  end

  it "can enumerate value type methods along the superclass chain" do
    MetaSpecSuperclassValue.new.all_methods(include_module: false).keys.should eq([
      "MetaSpecSuperclassValue", "Struct", "Value", "Object",
    ])
  end
end

module MetaSpecSuperclassModule
end

class MetaSpecSuperclassParent
end

class MetaSpecSuperclassChild < MetaSpecSuperclassParent
end

struct MetaSpecSuperclassValue
end
