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

  it "returns a typed empty method array for a module without definitions" do
    methods = MetaSpecEmptyMetadata.methods

    methods.should be_a(Array(Crystal::Meta::AbstractMethod))
    methods.should be_empty
  end
end

module MetaSpecEmptyMetadata
end
