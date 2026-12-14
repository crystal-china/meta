require "spec"
require "../src/meta"

describe "Empty metadata collections" do
  it "returns an empty string array when there are no constants" do
    constants = MetaSpecEmptyMetadata.constants

    constants.should be_a(Array(String))
    constants.should be_empty
  end

  it "returns an empty string array when there are no includers" do
    includers = MetaSpecEmptyMetadata.includers

    includers.should be_a(Array(String))
    includers.should be_empty
  end

  it "returns an empty string array when there are no ancestors" do
    ancestors = MetaSpecEmptyMetadata.ancestors

    ancestors.should be_a(Array(String))
    ancestors.should be_empty
  end

  it "retains a typed empty owner group for a module without definitions" do
    [
      {MetaSpecEmptyMetadata.methods, "MetaSpecEmptyMetadata"},
      {MetaSpecEmptyMetadata.class_methods, "MetaSpecEmptyMetadata.class"},
      {MetaSpecEmptyMetadata.all_methods, "MetaSpecEmptyMetadata"},
    ].each do |groups, owner|
      groups.should be_a(Hash(String, Array(Meta::AbstractMethod)))
      groups.keys.should eq([owner])
      groups[owner].should be_empty
    end
  end

  it "retains the bare name of an empty generic declaration" do
    [
      {MetaSpecEmptyGeneric.methods, "MetaSpecEmptyGeneric"},
      {MetaSpecEmptyGeneric.class_methods, "MetaSpecEmptyGeneric.class"},
      {MetaSpecEmptyGeneric.all_methods, "MetaSpecEmptyGeneric"},
    ].each do |groups, owner|
      groups.keys.should eq([owner])
      groups[owner].should be_empty
    end
    MetaSpecEmptyGeneric.methods(owner: "MetaSpecEmptyGeneric").keys.should eq(["MetaSpecEmptyGeneric"])
    MetaSpecEmptyGeneric.methods(owner: "MetaSpecEmptyGeneric", include_empty: false).should be_empty
  end
end

module MetaSpecEmptyMetadata
end

module MetaSpecEmptyGeneric(T)
end
