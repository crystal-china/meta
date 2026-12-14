require "spec"
require "./fixtures/private_types"
require "../src/meta"

describe "File-private type metadata" do
  it "queries a private class without resolving the public type of the same name" do
    groups = MetaSpecPrivateFixture.type.methods
    groups.keys.should eq(["MetaSpecPrivateNameCollision"])
    methods = groups["MetaSpecPrivateNameCollision"]

    methods.map(&.name).should contain("private_type_method")
    methods.map(&.name).should_not contain("public_type_method")
    methods.find { |method| method.name == "private_type_method" }.not_nil!.to_s.should eq("def private_type_method(value : Int32 = 1) : Int32")
    methods.find { |method| method.name == "hidden_method" }.not_nil!.visibility.should eq(:private)
    methods.find { |method| method.name == "private_type_method" }.not_nil!.owner.should eq("MetaSpecPrivateNameCollision")
  end

  it "queries class methods and instances of a private class from another file" do
    method = MetaSpecPrivateFixture.type.class_methods.values.first.find { |entry| entry.name == "private_class_method" }.not_nil!
    method.class_method?.should be_true
    method.owner.should eq("MetaSpecPrivateNameCollision")
    MetaSpecPrivateFixture.instance.methods.values.first.map(&.name).should contain("private_type_method")
    MetaSpecPrivateFixture.value.methods.values.first.map(&.name).should contain("value_method")
    MetaSpecPrivateFixture.mixin.methods.values.first.map(&.name).should contain("mixed_method")
  end

  it "preserves declared annotations in a private generic type with a private type argument" do
    method = MetaSpecPrivateFixture.generic_type.methods.values.first.find { |method| method.name == "generic_method" }.not_nil!

    method.args.first.restriction.should eq("T")
    method.return_type.should eq("T")
    method.owner.should eq("MetaSpecPrivateGeneric(MetaSpecPrivatePayload)")
  end

  it "uses bare private generic template names without resolving public constants" do
    owner = "MetaSpecPrivateGeneric"
    [MetaSpecPrivateFixture.generic_template.methods, MetaSpecPrivateFixture.generic_template.all_methods(owner: owner)].each do |groups|
      groups.keys.should eq([owner])
      entry = groups[owner].find { |method| method.name == "generic_method" }.not_nil!
      entry.owner.should eq(owner)
      entry.args.first.restriction.should eq("T")
    end
  end

  it "groups private ancestors and mixins without naming their constants in generated code" do
    groups = MetaSpecPrivateFixture.instance.all_methods

    groups["MetaSpecPrivateNameCollision"].map(&.name).should contain("private_type_method")
    groups["MetaSpecPrivateParent"].map(&.name).should contain("inherited_method")
    groups["MetaSpecPrivateMixin"].map(&.name).should contain("mixed_method")
    method = groups["MetaSpecPrivateGenericMixin(String)"].find { |entry| entry.name == "mixed_generic" }.not_nil!
    method.args.first.restriction.should eq("T")
    groups.each do |owner, entries|
      entries.each { |entry| entry.owner.should eq(owner) }
    end
  end

  it "can exclude private mixins while preserving private superclass methods" do
    groups = MetaSpecPrivateFixture.instance.all_methods(include_module: false)

    groups["MetaSpecPrivateParent"].map(&.name).should contain("inherited_method")
    groups.keys.should_not contain("MetaSpecPrivateMixin")
    groups.keys.should_not contain("MetaSpecPrivateGenericMixin(String)")
  end

  it "uses the private type's own name when querying a class object" do
    [true, false].each do |include_module|
      groups = MetaSpecPrivateFixture.type.all_methods(include_module: include_module)

      groups.keys.first.should eq("MetaSpecPrivateNameCollision")
      groups["MetaSpecPrivateNameCollision"].map(&.name).should contain("private_type_method")
      groups["MetaSpecPrivateNameCollision"].map(&.name).should_not contain("public_type_method")
      MetaSpecPrivateFixture.generic_type.all_methods(include_module: include_module).keys.first.should eq("MetaSpecPrivateGeneric(MetaSpecPrivatePayload)")
    end
  end

  it "queries private mixins of a public receiver, including private generic arguments" do
    groups = MetaSpecPrivateFixture.public_instance.all_methods

    groups["MetaSpecPrivateMixin"].map(&.name).should contain("mixed_method")
    method = groups["MetaSpecPrivateGenericMixin(MetaSpecPrivatePayload)"].find { |entry| entry.name == "mixed_generic" }.not_nil!
    method.args.first.restriction.should eq("T")

    owners = MetaSpecPrivateFixture.public_instance.all_methods(include_module: false).keys
    owners.should_not contain("MetaSpecPrivateMixin")
    owners.should_not contain("MetaSpecPrivateGenericMixin(MetaSpecPrivatePayload)")
  end

  it "sorts private type queries without resolving their names as public constants" do
    methods = MetaSpecPrivateFixture.type.methods(sort: true).values.first
    methods.map(&.name).should eq(MetaSpecPrivateFixture.type.methods.values.first.map(&.name).sort)
    methods.map(&.name).should_not contain("public_type_method")
    MetaSpecPrivateFixture.type.class_methods(sort: true).values.first.map(&.name).should eq(MetaSpecPrivateFixture.type.class_methods.values.first.map(&.name).sort)

    groups = MetaSpecPrivateFixture.instance.all_methods(sort: true)
    groups.keys.should eq(MetaSpecPrivateFixture.instance.all_methods.keys)
    groups.each_value { |entries| entries.map(&.name).should eq(entries.map(&.name).sort) }
    MetaSpecPrivateFixture.generic_type.methods(sort: true).values.first.find { |entry| entry.name == "generic_method" }.not_nil!.owner.should eq("MetaSpecPrivateGeneric(MetaSpecPrivatePayload)")
  end

  it "filters private types and mixins using their metadata without resolving constants" do
    own = MetaSpecPrivateFixture.type.methods(name: "private_type_method", owner: "MetaSpecPrivateNameCollision", visibility: :public)
    own.keys.should eq(["MetaSpecPrivateNameCollision"])
    own.values.first.map(&.name).should eq(["private_type_method"])
    MetaSpecPrivateFixture.type.class_methods(name: "private_class_method", include_empty: false).values.first.map(&.name).should eq(["private_class_method"])

    groups = MetaSpecPrivateFixture.instance.all_methods(name: "mixed_generic", owner: /MetaSpecPrivateGenericMixin/, include_empty: false)
    groups.keys.should eq(["MetaSpecPrivateGenericMixin(String)"])
    groups.values.first.map(&.name).should eq(["mixed_generic"])
  end

  it "accepts private class and module values as owner filters across files" do
    [
      {MetaSpecPrivateFixture.type.methods(owner: MetaSpecPrivateFixture.type), "MetaSpecPrivateNameCollision"},
      {MetaSpecPrivateFixture.type.class_methods(owner: MetaSpecPrivateFixture.type), "MetaSpecPrivateNameCollision.class"},
      {MetaSpecPrivateFixture.instance.all_methods(owner: MetaSpecPrivateFixture.mixin), "MetaSpecPrivateMixin"},
      {MetaSpecPrivateFixture.generic_template.methods(owner: MetaSpecPrivateFixture.generic_template), "MetaSpecPrivateGeneric"},
      {MetaSpecPrivateFixture.generic_type.methods(owner: MetaSpecPrivateFixture.generic_type), "MetaSpecPrivateGeneric(MetaSpecPrivatePayload)"},
    ].each do |groups, owner|
      groups.keys.should eq([owner])
      groups[owner].should_not be_empty
      groups[owner].each { |entry| entry.owner.should eq(owner.sub(/\.class$/, "")) }
    end
  end
end

class MetaSpecPrivateNameCollision
  def public_type_method
  end
end
