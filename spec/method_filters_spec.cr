require "spec"
require "../src/meta"

describe "Method query filters" do
  it "accepts the same filters through every method entry point" do
    name = "filter_pick"
    owner = /^(MetaSpecFiltering::Child|Top-level)$/
    [
      {MetaSpecFiltering::Child.methods(name, owner: owner, visibility: :public, sort: true), "filter_pick"},
      {MetaSpecFiltering::Child.new.methods(name, owner: owner, visibility: :public, sort: true), "filter_pick"},
      {MetaSpecFiltering::Child.class_methods(name, owner: owner, visibility: :public, sort: true), "filter_pick"},
      {MetaSpecFiltering::Child.all_methods(name, owner: owner, visibility: :public, sort: true), "filter_pick"},
      {methods(name, owner: owner, visibility: :public, sort: true), "meta_spec_filter_pick"},
    ].each do |entries, expected_name|
      entries.should_not be_empty
      entries.each { |entry| entry.name.should eq(expected_name) }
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
      ].each { |positional, named| positional.should eq(named) }
    end
  end

  it "accepts a bare regex with keyword module filtering" do
    with_modules = MetaSpecFiltering::Child.all_methods /^filter_/, owner: /^MetaSpecFiltering::/, include_module: true
    without_modules = MetaSpecFiltering::Child.new.all_methods /^filter_/, owner: /^MetaSpecFiltering::/, include_module: false

    with_modules.map(&.owner.not_nil!).should contain("MetaSpecFiltering::Mixin")
    without_modules.map(&.owner.not_nil!).should_not contain("MetaSpecFiltering::Mixin")
    without_modules.should eq(with_modules.reject { |entry| entry.owner == "MetaSpecFiltering::Mixin" })
    with_modules.each { |method| method.name.should start_with("filter_") }
  end

  it "keeps other options keyword-only and places include_module last" do
    [
      Class.methods("methods").first,
      Class.methods("class_methods").first,
      Object.methods("methods").first,
      Object.methods("all_methods").first,
      methods(/^methods$/).first,
    ].each do |method|
      method.args.first.name.should eq("name")
      method.splat_index.should eq(1)
      method.args[1].name.should eq("")
    end
    Object.methods("all_methods").first.args.last.name.should eq("include_module")
  end

  it "treats string name filters as literal substrings" do
    MetaSpecFiltering::Child.methods("pick").map(&.name).should eq(["filter_pick", "filter_pick"])
    MetaSpecFiltering::Child.methods("?").map(&.name).should eq(["filter_ready?"])
    MetaSpecFiltering::Child.methods("[").map(&.name).should eq(["[]"])
  end

  it "preserves regex anchors, alternatives and options" do
    entries = MetaSpecFiltering::Child.methods(/^FILTER_(PICK|ZETA)$/i, sort: true)
    entries.map(&.name).should eq(["filter_pick", "filter_pick", "filter_zeta"])
    MetaSpecFiltering::Child.methods(/^pick$/).should be_empty
  end

  it "matches only method names, excluding argument names, defaults and type expressions" do
    ["needle", "String", "MetaSpecFiltering"].each do |name|
      MetaSpecFiltering::Child.methods(name).should be_empty
    end
  end

  it "matches owner strings exactly and owner regexes against declaring names" do
    owner = "MetaSpecFiltering::Mixin"
    entries = MetaSpecFiltering::Child.all_methods(owner: owner)
    entries.should_not be_empty
    entries.map(&.owner.not_nil!).uniq.should eq([owner])
    entries.map(&.name).should contain("filter_mixed")
    MetaSpecFiltering::Child.all_methods(owner: /::Mixin$/).should eq(entries)
    MetaSpecFiltering::Child.all_methods(owner: "Mixin").should be_empty
    MetaSpecFiltering::Child.methods(owner: owner).should be_empty
  end

  it "filters class methods by declaring owner while printing the class suffix" do
    [MetaSpecFiltering::Child, "MetaSpecFiltering::Child", /^MetaSpecFiltering::Child$/].each do |owner|
      entries = MetaSpecFiltering::Child.class_methods("filter_pick", owner: owner)
      entries.map(&.name).should eq(["filter_pick"])
      entries.first.owner.should eq("MetaSpecFiltering::Child")
      entries.first.class_method?.should be_true
      AwesomePrint.format(entries, colors_enabled: false).should contain("\"MetaSpecFiltering::Child.class\"")
    end
    MetaSpecFiltering::Child.class_methods(owner: "NoSuchOwner").should be_empty
    MetaSpecFiltering::Child.class_methods("no_such_method", owner: "MetaSpecFiltering::Child").should be_empty
  end

  it "combines names, owners and visibility" do
    entries = MetaSpecFiltering::Child.all_methods(/^filter_/, owner: /^MetaSpecFiltering::/, visibility: :private)
    entries.map(&.name).should eq(["filter_hidden", "filter_parent_hidden"])
    entries.map(&.owner.not_nil!).should eq(["MetaSpecFiltering::Child", "MetaSpecFiltering::Parent"])
    entries.each { |entry| entry.visibility.should eq(:private) }
    MetaSpecFiltering::Child.methods(visibility: :protected).map(&.name).should eq(["filter_guarded"])
  end

  it "returns empty arrays when no methods match" do
    [
      MetaSpecFiltering::Child.all_methods("__no_matching_method__"),
      MetaSpecFiltering::Child.methods("__no_matching_method__"),
      MetaSpecFiltering::Empty.methods,
      MetaSpecFiltering::Empty.class_methods,
      MetaSpecFiltering::Empty.all_methods,
    ].each do |entries|
      entries.should be_a(Array(Meta::AbstractMethod))
      entries.should be_empty
    end
  end

  it "does not restore excluded modules when their owner matches" do
    owner = "MetaSpecFiltering::Mixin"
    MetaSpecFiltering::Child.all_methods(owner: owner).map(&.owner.not_nil!).uniq.should eq([owner])
    MetaSpecFiltering::Child.all_methods(owner: owner, include_module: false).should be_empty
    MetaSpecFiltering::Child.new.all_methods(owner: owner, include_module: false).should be_empty
  end

  it "preserves owner order and stable overload sorting without changing earlier results" do
    original = MetaSpecFiltering::Child.all_methods
    signatures = original.map(&.to_s)
    selected = MetaSpecFiltering::Child.all_methods(/^filter_(pick|zeta)$/, owner: /^MetaSpecFiltering::/, sort: true)

    selected.map(&.name).should eq(["filter_pick", "filter_pick", "filter_zeta"])
    selected.select { |entry| entry.name == "filter_pick" }.should eq(original.select { |entry| entry.name == "filter_pick" })
    original.map(&.to_s).should eq(signatures)
  end

  it "filters module, struct, concrete generic and generic template declarations" do
    [
      {MetaSpecFiltering::Mixin.methods("filter_mixed", visibility: :public), "MetaSpecFiltering::Mixin", "filter_mixed"},
      {MetaSpecFiltering::Value.methods("filter_value", visibility: :public), "MetaSpecFiltering::Value", "filter_value"},
      {MetaSpecFiltering::Generic(Int32).methods("filter_echo", owner: "MetaSpecFiltering::Generic(Int32)"), "MetaSpecFiltering::Generic(Int32)", "filter_echo"},
      {MetaSpecFiltering::Generic.methods("filter_echo", owner: "MetaSpecFiltering::Generic"), "MetaSpecFiltering::Generic", "filter_echo"},
      {MetaSpecFiltering::Generic(Int32).class_methods("filter_build", owner: /Generic\(Int32\)$/), "MetaSpecFiltering::Generic(Int32)", "filter_build"},
    ].each do |entries, owner, name|
      entries.map(&.owner.not_nil!).uniq.should eq([owner])
      entries.map(&.name).should eq([name])
    end
  end

  it "filters top-level declarations by their display label while retaining nil owners" do
    entries = methods(/^meta_spec_filter_pick$/, owner: "Top-level")
    entries.map(&.name).should eq(["meta_spec_filter_pick"])
    entries.first.owner.should be_nil
    methods(/^meta_spec_filter_pick$/, owner: "NoSuchOwner").should be_empty
  end

  it "rejects invalid visibility values even when no owner matches" do
    expect_raises(ArgumentError, /Invalid method visibility/) do
      MetaSpecFiltering::Child.all_methods(owner: "NoSuchOwner", visibility: :unknown)
    end
  end

  it "prints filtered arrays with source locations consistently through format and ap!" do
    [
      MetaSpecFiltering::Child.methods(/^filter_pick$/),
      MetaSpecFiltering::Child.class_methods(/^filter_pick$/),
      MetaSpecFiltering::Child.all_methods(/^filter_pick$/, owner: /^MetaSpecFiltering::/),
    ].each do |entries|
      display = entries.map(&.with_source)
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
