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

  it "returns ordinary typed empty arrays when there are no methods" do
    [MetaSpecEmptyMetadata.methods, MetaSpecEmptyMetadata.class_methods, MetaSpecEmptyMetadata.all_methods,
     MetaSpecEmptyGeneric.methods, MetaSpecEmptyGeneric.class_methods, MetaSpecEmptyGeneric.all_methods].each do |entries|
      entries.should be_a(Array(Meta::AbstractMethod))
      entries.should be_empty
      entries.pretty_inspect.should eq("[]")
      AwesomePrint.format(entries, colors_enabled: false).should eq("[]")
    end
  end

  it "returns an empty array when no methods match an owner or name" do
    MetaSpecEmptyGeneric.methods(owner: "MetaSpecEmptyGeneric").should be_empty
    MetaSpecEmptyMetadata.methods("no_such_method").should be_empty
  end
end

module MetaSpecEmptyMetadata
end

module MetaSpecEmptyGeneric(T)
end
