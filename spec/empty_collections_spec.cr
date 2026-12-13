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
    [MetaSpecEmptyMetadata.methods, MetaSpecEmptyMetadata.class_methods, MetaSpecEmptyMetadata.all_methods].each do |groups|
      groups.should be_a(Hash(String, Array(Crystal::Meta::AbstractMethod)))
      groups.keys.should eq(["MetaSpecEmptyMetadata"])
      groups["MetaSpecEmptyMetadata"].should be_empty
    end
  end
end

module MetaSpecEmptyMetadata
end
