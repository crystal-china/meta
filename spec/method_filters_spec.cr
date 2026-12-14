require "spec"
require "../src/meta"

describe "Method query filters" do
  it "accepts the same filters through every method entry point" do
    name = "filter_pick"
    owner = /^(MetaSpecFiltering::Child|Top-level)$/
    [
      {MetaSpecFiltering::Child.methods(name: name, owner: owner, visibility: :public, sort: true, include_empty: false), "filter_pick"},
      {MetaSpecFiltering::Child.new.methods(name: name, owner: owner, visibility: :public, sort: true, include_empty: false), "filter_pick"},
      {MetaSpecFiltering::Child.class_methods(name: name, owner: owner, visibility: :public, sort: true, include_empty: false), "filter_pick"},
      {MetaSpecFiltering::Child.all_methods(name: name, owner: owner, visibility: :public, sort: true, include_empty: false), "filter_pick"},
      {methods(name: name, owner: owner, visibility: :public, sort: true, include_empty: false), "meta_spec_filter_pick"},
    ].each do |groups, expected_name|
      groups.size.should eq(1)
      groups.values.first.should_not be_empty
      groups.values.first.each { |entry| entry.name.should eq(expected_name) }
    end
  end

  it "accepts positional and named filters through every method entry point" do
    ["filter_pick", /^filter_pick$/, nil].each do |name|
      [
        {MetaSpecFiltering::Child.methods(name), MetaSpecFiltering::Child.methods(name: name)},
        {MetaSpecFiltering::Child.new.methods(name), MetaSpecFiltering::Child.new.methods(name: name)},
        {MetaSpecFiltering::Child.class_methods(name), MetaSpecFiltering::Child.class_methods(name: name)},
        {MetaSpecFiltering::Child.all_methods(name), MetaSpecFiltering::Child.all_methods(name: name)},
        {MetaSpecFiltering::Child.new.all_methods(name), MetaSpecFiltering::Child.new.all_methods(name: name)},
        {methods(name), methods(name: name)},
      ].each do |positional, named|
        positional.should eq(named)
      end
    end
  end

  it "accepts a bare regex with keyword module filtering" do
    with_modules = MetaSpecFiltering::Child.all_methods /^filter_/, owner: /^MetaSpecFiltering::/, include_empty: false, include_module: true
    without_modules = MetaSpecFiltering::Child.new.all_methods /^filter_/, owner: /^MetaSpecFiltering::/, include_empty: false, include_module: false

    with_modules.keys.should contain("MetaSpecFiltering::Mixin")
    without_modules.keys.should_not contain("MetaSpecFiltering::Mixin")
    without_modules.keys.should eq(with_modules.keys.reject { |owner| owner == "MetaSpecFiltering::Mixin" })
    with_modules.values.flatten.each { |method| method.name.should start_with("filter_") }
  end

  it "keeps other options keyword-only and places include_module last" do
    [
      Class.methods("methods").values.first.first,
      Class.methods("class_methods").values.first.first,
      Object.methods("methods").values.first.first,
      Object.methods("all_methods").values.first.first,
      methods(/^methods$/).values.first.first,
    ].each do |method|
      method.args.first.name.should eq("name")
      method.splat_index.should eq(1)
      method.args[1].name.should eq("")
    end
    Object.methods("all_methods").values.first.first.args.last.name.should eq("include_module")
  end

  it "treats string name filters as literal substrings" do
    MetaSpecFiltering::Child.methods(name: "pick").values.first.map(&.name).should eq(["filter_pick", "filter_pick"])
    MetaSpecFiltering::Child.methods(name: "?").values.first.map(&.name).should eq(["filter_ready?"])
    MetaSpecFiltering::Child.methods(name: "[").values.first.map(&.name).should eq(["[]"])
  end

  it "preserves regex anchors, alternatives and options" do
    entries = MetaSpecFiltering::Child.methods(name: /^FILTER_(PICK|ZETA)$/i, sort: true).values.first

    entries.map(&.name).should eq(["filter_pick", "filter_pick", "filter_zeta"])
    MetaSpecFiltering::Child.methods(name: /^pick$/).values.first.should be_empty
  end

  it "matches only method names, excluding argument names, defaults and type expressions" do
    ["needle", "String", "MetaSpecFiltering"].each do |name|
      MetaSpecFiltering::Child.methods(name: name).values.first.should be_empty
    end
  end

  it "matches owner strings exactly and owner regexes against group names" do
    owner = "MetaSpecFiltering::Mixin"
    groups = MetaSpecFiltering::Child.all_methods(owner: owner)

    groups.keys.should eq([owner])
    groups[owner].map(&.name).should contain("filter_mixed")
    MetaSpecFiltering::Child.all_methods(owner: /::Mixin$/).should eq(groups)
    MetaSpecFiltering::Child.all_methods(owner: "Mixin").should be_empty
    MetaSpecFiltering::Child.methods(owner: owner).should be_empty
  end

  it "filters class methods by the declaring owner before adding the display suffix" do
    [MetaSpecFiltering::Child, "MetaSpecFiltering::Child", /^MetaSpecFiltering::Child$/].each do |owner|
      groups = MetaSpecFiltering::Child.class_methods(owner: owner, name: "filter_pick", include_empty: false)

      groups.keys.should eq(["MetaSpecFiltering::Child.class"])
      groups.values.first.map(&.name).should eq(["filter_pick"])
      groups.values.first.first.owner.should eq("MetaSpecFiltering::Child")
      groups.values.first.first.class_method?.should be_true
    end
    MetaSpecFiltering::Child.class_methods(owner: "NoSuchOwner").should be_empty
    MetaSpecFiltering::Child.class_methods(owner: "MetaSpecFiltering::Child", name: "no_such_method").values.first.should be_empty
    MetaSpecFiltering::Child.class_methods(owner: "MetaSpecFiltering::Child", name: "no_such_method", include_empty: false).should be_empty
  end

  it "combines names, owners and visibility without dropping matching empty groups by default" do
    groups = MetaSpecFiltering::Child.all_methods(name: /^filter_/, owner: /^MetaSpecFiltering::/, visibility: :private)

    groups["MetaSpecFiltering::Child"].map(&.name).should eq(["filter_hidden"])
    groups["MetaSpecFiltering::Parent"].map(&.name).should eq(["filter_parent_hidden"])
    groups["MetaSpecFiltering::Mixin"].should be_empty
    MetaSpecFiltering::Child.methods(visibility: :protected).values.first.map(&.name).should eq(["filter_guarded"])
    groups.values.flatten.each { |entry| entry.visibility.should eq(:private) }
  end

  it "retains empty groups or omits them when requested" do
    original = MetaSpecFiltering::Child.all_methods
    unmatched = MetaSpecFiltering::Child.all_methods(name: "__no_matching_method__")

    unmatched.keys.should eq(original.keys)
    unmatched.values.all?(&.empty?).should be_true
    MetaSpecFiltering::Child.all_methods(name: "__no_matching_method__", include_empty: false).should be_empty
    MetaSpecFiltering::Child.methods(name: "__no_matching_method__", include_empty: false).should be_empty
    MetaSpecFiltering::Empty.methods.keys.should eq(["MetaSpecFiltering::Empty"])
    MetaSpecFiltering::Empty.methods(include_empty: false).should be_empty
    MetaSpecFiltering::Empty.class_methods(include_empty: false).should be_empty
    MetaSpecFiltering::Empty.all_methods(include_empty: false).should be_empty
  end

  it "does not restore excluded modules when their owner matches" do
    owner = "MetaSpecFiltering::Mixin"

    MetaSpecFiltering::Child.all_methods(owner: owner).keys.should eq([owner])
    MetaSpecFiltering::Child.all_methods(include_module: false, owner: owner).should be_empty
    MetaSpecFiltering::Child.new.all_methods(include_module: false, owner: owner).should be_empty
  end

  it "preserves owner order and stable overload sorting without changing earlier results" do
    original = MetaSpecFiltering::Child.all_methods
    signatures = original.transform_values { |entries| entries.map(&.to_s) }
    selected = MetaSpecFiltering::Child.all_methods(name: /^filter_(pick|zeta)$/, owner: /^MetaSpecFiltering::/, sort: true)
    owner = "MetaSpecFiltering::Child"

    selected.keys.should eq(original.keys.select(&.starts_with?("MetaSpecFiltering::")))
    selected[owner].map(&.name).should eq(["filter_pick", "filter_pick", "filter_zeta"])
    selected[owner].select { |entry| entry.name == "filter_pick" }.should eq(original[owner].select { |entry| entry.name == "filter_pick" })
    original.transform_values { |entries| entries.map(&.to_s) }.should eq(signatures)
  end

  it "filters module, struct, concrete generic and generic template declarations" do
    [
      {MetaSpecFiltering::Mixin.methods(name: "filter_mixed", visibility: :public), "MetaSpecFiltering::Mixin", "filter_mixed"},
      {MetaSpecFiltering::Value.methods(name: "filter_value", visibility: :public), "MetaSpecFiltering::Value", "filter_value"},
      {MetaSpecFiltering::Generic(Int32).methods(name: "filter_echo", owner: "MetaSpecFiltering::Generic(Int32)"), "MetaSpecFiltering::Generic(Int32)", "filter_echo"},
      {MetaSpecFiltering::Generic.methods(name: "filter_echo", owner: "MetaSpecFiltering::Generic"), "MetaSpecFiltering::Generic", "filter_echo"},
      {MetaSpecFiltering::Generic(Int32).class_methods(name: "filter_build", owner: /Generic\(Int32\)$/), "MetaSpecFiltering::Generic(Int32).class", "filter_build"},
    ].each do |groups, owner, name|
      groups.keys.should eq([owner])
      groups[owner].map(&.name).should eq([name])
    end
  end

  it "filters top-level declarations by their display group while retaining nil owners" do
    groups = methods(name: /^meta_spec_filter_pick$/, owner: "Top-level", include_empty: false)

    groups.keys.should eq(["Top-level"])
    groups["Top-level"].map(&.name).should eq(["meta_spec_filter_pick"])
    groups["Top-level"].first.owner.should be_nil
    methods(name: /^meta_spec_filter_pick$/, owner: "NoSuchOwner").should be_empty
  end

  it "rejects invalid visibility values even when no owner matches" do
    expect_raises(ArgumentError, /Invalid method visibility/) do
      MetaSpecFiltering::Child.all_methods(owner: "NoSuchOwner", visibility: :unknown)
    end
  end

  it "prints filtered groups with source locations consistently through format and ap!" do
    [
      MetaSpecFiltering::Child.methods(name: /^filter_pick$/, include_empty: false),
      MetaSpecFiltering::Child.class_methods(name: /^filter_pick$/, include_empty: false),
      MetaSpecFiltering::Child.all_methods(name: /^filter_pick$/, owner: /^MetaSpecFiltering::/, include_empty: false),
    ].each do |groups|
      display = groups.transform_values { |entries| entries.map(&.with_source) }
      [false, true].each do |raw|
        formatted = AwesomePrint.format(display, raw: raw, colors_enabled: true, width: nil)
        plain = formatted.gsub(/\e\[[\d;]*m/, "")
        plain.should contain("MetaSpecFiltering::Child")
        plain.should_not contain("filter_hidden")
        plain.should contain(raw ? "@args" : "def filter_pick(")

        previous_output = AwesomePrint.output
        output = IO::Memory.new
        begin
          AwesomePrint.output = output
          ap! display, raw: raw, colors_enabled: true, width: nil
          output.to_s.split('\n', 2)[1].should eq(formatted + "\n")
        ensure
          AwesomePrint.output = previous_output
        end
      end
    end
  end
end

module MetaSpecFiltering
  module Empty
  end

  module Mixin
    def filter_mixed
    end
  end

  class Parent
    def filter_parent
    end

    private def filter_parent_hidden
    end
  end

  class Child < Parent
    include Mixin

    def filter_zeta
    end

    def filter_pick(value : Int32)
    end

    def filter_pick(value : String)
    end

    def filter_ready?
      true
    end

    def [](index : Int32)
    end

    def filter_metadata(needle : String = "needle") : String
      needle
    end

    private def filter_hidden
    end

    protected def filter_guarded
    end

    def self.filter_pick
    end
  end

  struct Value
    def filter_value
    end
  end

  class Generic(T)
    def filter_echo(value : T) : T
      value
    end

    def self.filter_build
    end
  end
end

def meta_spec_filter_pick
end
