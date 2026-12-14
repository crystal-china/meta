require "spec"
require "../src/meta"

module MetaSpecMethodOrdering
  module Mixin(T)
    def order_mixin_zeta(value : T)
    end

    def order_mixin_alpha(value : T)
    end
  end

  module Empty
  end

  class Parent
    def order_parent_zeta
    end

    def order_parent_alpha
    end
  end

  class Receiver < Parent
    include Mixin(String)

    def order_zeta
    end

    def order_beta(value : Int32)
    end

    def order_alpha
    end

    def order_beta(value : String)
    end

    def self.order_zeta
    end

    def self.order_beta(value : Int32)
    end

    def self.order_alpha
    end

    def self.order_beta(value : String)
    end
  end

  class Generic(T)
    def order_zeta(value : T)
    end

    def order_alpha(value : T)
    end

    def self.order_zeta
    end

    def self.order_alpha
    end
  end
end

def meta_spec_order_zeta
end

def meta_spec_order_alpha
end

describe "Method name ordering" do
  it "preserves compiler order by default and when sorting is disabled" do
    instance_names = {{MetaSpecMethodOrdering::Receiver.methods.map(&.name.stringify)}}.select(&.starts_with?("order_"))
    class_names = {{MetaSpecMethodOrdering::Receiver.class.methods.map(&.name.stringify)}}.select(&.starts_with?("order_"))

    [MetaSpecMethodOrdering::Receiver.methods.values.first, MetaSpecMethodOrdering::Receiver.methods(sort: false).values.first, MetaSpecMethodOrdering::Receiver.new.methods.values.first].each do |methods|
      methods.map(&.name).select(&.starts_with?("order_")).should eq(instance_names)
    end
    [MetaSpecMethodOrdering::Receiver.class_methods.values.first, MetaSpecMethodOrdering::Receiver.class_methods(sort: false).values.first].each do |methods|
      methods.map(&.name).select(&.starts_with?("order_")).should eq(class_names)
    end
  end

  it "sorts instance, class, module, and generic method queries by name" do
    [
      {MetaSpecMethodOrdering::Receiver.methods.values.first, MetaSpecMethodOrdering::Receiver.methods(sort: true).values.first},
      {MetaSpecMethodOrdering::Receiver.new.methods.values.first, MetaSpecMethodOrdering::Receiver.new.methods(sort: true).values.first},
      {MetaSpecMethodOrdering::Receiver.class_methods.values.first, MetaSpecMethodOrdering::Receiver.class_methods(sort: true).values.first},
      {MetaSpecMethodOrdering::Mixin(String).methods.values.first, MetaSpecMethodOrdering::Mixin(String).methods(sort: true).values.first},
      {MetaSpecMethodOrdering::Generic(Int32).methods.values.first, MetaSpecMethodOrdering::Generic(Int32).methods(sort: true).values.first},
      {MetaSpecMethodOrdering::Generic(Int32).class_methods.values.first, MetaSpecMethodOrdering::Generic(Int32).class_methods(sort: true).values.first},
    ].each do |original, sorted|
      sorted.map(&.name).should eq(original.map(&.name).sort)
      sorted.group_by(&.name).each do |name, entries|
        entries.should eq(original.select { |method| method.name == name })
      end
    end
  end

  it "preserves same-name overload order and leaves earlier query results untouched" do
    original = MetaSpecMethodOrdering::Receiver.methods.values.first
    signatures = original.map(&.to_s)
    sorted = MetaSpecMethodOrdering::Receiver.methods(sort: true).values.first
    overloads = original.select { |method| method.name == "order_beta" }

    overloads.size.should eq(2)
    sorted.select { |method| method.name == "order_beta" }.should eq(overloads)
    original.map(&.to_s).should eq(signatures)
  end

  it "sorts top-level declarations using the same option" do
    sorted = methods(sort: true)["Top-level"]

    sorted.map(&.name).should eq(methods["Top-level"].map(&.name).sort)
    sorted.map(&.name).select(&.starts_with?("meta_spec_order_")).should eq(["meta_spec_order_alpha", "meta_spec_order_zeta"])
  end

  it "sorts within all_methods groups while preserving owner order and module filtering" do
    [false, true].each do |include_module|
      [
        {MetaSpecMethodOrdering::Receiver.all_methods(include_module: include_module), MetaSpecMethodOrdering::Receiver.all_methods(include_module: include_module, sort: true)},
        {MetaSpecMethodOrdering::Receiver.new.all_methods(include_module: include_module), MetaSpecMethodOrdering::Receiver.new.all_methods(include_module: include_module, sort: true)},
      ].each do |original, sorted|
        sorted.keys.should eq(original.keys)
        sorted.has_key?("MetaSpecMethodOrdering::Mixin(String)").should eq(include_module)
        sorted.each do |owner, entries|
          entries.map(&.name).should eq(original[owner].map(&.name).sort)
          entries.group_by(&.name).each do |name, overloads|
            overloads.should eq(original[owner].select { |method| method.name == name })
          end
        end
      end
    end
  end

  it "retains a typed empty owner group when sorting a module without methods" do
    groups = MetaSpecMethodOrdering::Empty.methods(sort: true)

    groups.should be_a(Hash(String, Array(Meta::AbstractMethod)))
    groups.keys.should eq(["MetaSpecMethodOrdering::Empty"])
    groups["MetaSpecMethodOrdering::Empty"].should be_empty
  end

  it "preserves sorted order when source display and streamed printing are used" do
    display = MetaSpecMethodOrdering::Receiver.methods(sort: true).transform_values { |entries| entries.map(&.with_source) }
    inspector = AwesomePrint::Inspector.new(colors_enabled: false, index: false, width: nil)
    formatted = AwesomePrint.format(display, inspector)
    positions = display.values.first.map { |method| formatted.index(method.to_s).not_nil! }

    positions.should eq(positions.sort)
    output = IO::Memory.new
    inspector.write_awesome(output, display)
    output.to_s.should eq(formatted)
  end
end
