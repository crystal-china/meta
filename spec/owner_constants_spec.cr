require "spec"
require "../src/meta"

describe "Owner constant filters" do
  it "accepts class and module constants through all method entry points" do
    [
      {MetaSpecOwnerConstants::Child.methods(owner: MetaSpecOwnerConstants::Child), "MetaSpecOwnerConstants::Child"},
      {MetaSpecOwnerConstants::Child.new.methods(owner: MetaSpecOwnerConstants::Child), "MetaSpecOwnerConstants::Child"},
      {MetaSpecOwnerConstants::Child.class_methods(owner: MetaSpecOwnerConstants::Child), "MetaSpecOwnerConstants::Child.class"},
      {MetaSpecOwnerConstants::Child.all_methods(owner: MetaSpecOwnerConstants::Mixin), "MetaSpecOwnerConstants::Mixin"},
      {MetaSpecOwnerConstants::Child.new.all_methods(owner: MetaSpecOwnerConstants::Parent), "MetaSpecOwnerConstants::Parent"},
      {MetaSpecOwnerConstants::Mixin.methods(owner: MetaSpecOwnerConstants::Mixin), "MetaSpecOwnerConstants::Mixin"},
      {MetaSpecOwnerConstants::Mixin.class_methods(owner: MetaSpecOwnerConstants::Mixin), "MetaSpecOwnerConstants::Mixin.class"},
      {MetaSpecOwnerConstants::Value.methods(owner: MetaSpecOwnerConstants::Value), "MetaSpecOwnerConstants::Value"},
    ].each do |groups, owner|
      groups.keys.should eq([owner])
      groups[owner].should_not be_empty
      groups[owner].each { |entry| entry.owner.should eq(owner.sub(/\.class$/, "")) }
    end

    MetaSpecOwnerConstants::Child.all_methods(owner: MetaSpecOwnerConstants::Mixin).values.first.map(&.name).should eq(["mixed"])
    methods(owner: MetaSpecOwnerConstants::Child).should be_empty
  end

  it "supports aliases and runtime variables without changing name, visibility or module filtering" do
    owner = MetaSpecOwnerConstants::MixinAlias
    groups = MetaSpecOwnerConstants::Child.all_methods(owner: owner, name: "mixed", visibility: :public, include_empty: false)

    groups.keys.should eq(["MetaSpecOwnerConstants::Mixin"])
    groups.values.first.map(&.name).should eq(["mixed"])
    MetaSpecOwnerConstants::Child.all_methods(owner: owner).should eq(MetaSpecOwnerConstants::Child.all_methods(owner: "MetaSpecOwnerConstants::Mixin"))
    MetaSpecOwnerConstants::Child.all_methods(include_module: false, owner: owner).should be_empty
    MetaSpecOwnerConstants::Child.methods(owner: MetaSpecOwnerConstants::ChildAlias).keys.should eq(["MetaSpecOwnerConstants::Child"])
  end

  it "uses bare names for generic declarations and exact arguments for concrete types" do
    [
      {MetaSpecOwnerConstants::Generic.methods(owner: MetaSpecOwnerConstants::Generic), "MetaSpecOwnerConstants::Generic"},
      {MetaSpecOwnerConstants::Generic.class_methods(owner: MetaSpecOwnerConstants::Generic), "MetaSpecOwnerConstants::Generic.class"},
      {MetaSpecOwnerConstants::Generic(Int32).methods(owner: MetaSpecOwnerConstants::Generic(Int32)), "MetaSpecOwnerConstants::Generic(Int32)"},
      {MetaSpecOwnerConstants::Generic(String).class_methods(owner: MetaSpecOwnerConstants::Generic(String)), "MetaSpecOwnerConstants::Generic(String).class"},
      {MetaSpecOwnerConstants::GenericMixin.methods(owner: MetaSpecOwnerConstants::GenericMixin), "MetaSpecOwnerConstants::GenericMixin"},
      {MetaSpecOwnerConstants::Child.all_methods(owner: MetaSpecOwnerConstants::GenericMixin(Int32)), "MetaSpecOwnerConstants::GenericMixin(Int32)"},
      {MetaSpecOwnerConstants::Sized.methods(owner: MetaSpecOwnerConstants::Sized), "MetaSpecOwnerConstants::Sized"},
      {MetaSpecOwnerConstants::Sized(Int32, 3).methods(owner: MetaSpecOwnerConstants::Sized(Int32, 3)), "MetaSpecOwnerConstants::Sized(Int32, 3)"},
    ].each do |groups, owner|
      groups.keys.should eq([owner])
      groups[owner].each { |entry| entry.owner.should eq(owner.sub(/\.class$/, "")) }
    end

    MetaSpecOwnerConstants::Generic(Int32).methods(owner: MetaSpecOwnerConstants::Generic(String)).should be_empty
    MetaSpecOwnerConstants::Generic(Int32).all_methods(owner: MetaSpecOwnerConstants::Generic).should be_empty
    MetaSpecOwnerConstants::Child.all_methods(owner: MetaSpecOwnerConstants::GenericMixin).should be_empty
  end

  it "preserves the actual concrete class when owner variables can hold different types" do
    owners = [MetaSpecOwnerConstants::Generic(Int32), MetaSpecOwnerConstants::Generic(String)]
    owners.each_with_index do |owner, index|
      groups = MetaSpecOwnerConstants::Generic(Int32).methods(owner: owner)
      if index == 0
        groups.keys.should eq(["MetaSpecOwnerConstants::Generic(Int32)"])
      else
        groups.should be_empty
      end
    end
  end

  it "retains or removes an empty owner group according to include_empty" do
    owner = MetaSpecOwnerConstants::Empty

    MetaSpecOwnerConstants::Empty.methods(owner: owner).keys.should eq(["MetaSpecOwnerConstants::Empty"])
    MetaSpecOwnerConstants::Empty.class_methods(owner: owner).values.first.should be_empty
    MetaSpecOwnerConstants::Empty.methods(owner: owner, include_empty: false).should be_empty
    MetaSpecOwnerConstants::Child.methods(owner: MetaSpecOwnerConstants::Child, name: "no_such_method").values.first.should be_empty
    MetaSpecOwnerConstants::Child.methods(owner: MetaSpecOwnerConstants::Child, name: "no_such_method", include_empty: false).should be_empty
  end
end

module MetaSpecOwnerConstants
  module Mixin
    def mixed
    end

    def self.build
    end
  end

  module GenericMixin(T)
    def generic_mixed(value : T)
    end
  end

  module Empty(T)
  end

  class Parent
    def inherited
    end
  end

  class Child < Parent
    include Mixin
    include GenericMixin(Int32)

    def local
    end

    def self.build
    end
  end

  class Generic(T)
    def echo(value : T)
    end

    def self.build
    end
  end

  struct Value
    def local
    end
  end

  class Sized(T, N)
    def local
    end
  end

  alias MixinAlias = Mixin
  alias ChildAlias = Child
end
