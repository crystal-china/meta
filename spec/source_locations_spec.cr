require "spec"
require "../src/meta"

describe "Method source locations" do
  it "reports instance method declarations through class and object entry points" do
    [MetaSpecLocated.methods.values.first, MetaSpecLocated.new.methods.values.first].each do |method_list|
      method = method_list.find { |method| method.name == "located_instance" }.not_nil!

      meta_spec_assert_source_location(method, "def located_instance")
    end
  end

  it "reports class method declarations" do
    method = MetaSpecLocated.class_methods.values.first.find { |method| method.name == "located_class" }.not_nil!

    meta_spec_assert_source_location(method, "def self.located_class")
  end

  it "reports top-level method declarations" do
    method = methods["Top-level"].find { |method| method.name == "meta_spec_located_top" }.not_nil!

    meta_spec_assert_source_location(method, "def meta_spec_located_top")
  end

  it "preserves the declaring source for overridden methods" do
    groups = MetaSpecLocatedChild.new.all_methods
    parent_method = groups["MetaSpecLocated"].find { |method| method.name == "located_instance" }.not_nil!
    child_method = groups["MetaSpecLocatedChild"].find { |method| method.name == "located_instance" }.not_nil!

    meta_spec_assert_source_location(parent_method, "def located_instance")
    meta_spec_assert_source_location(child_method, "def located_instance : Symbol")
  end

  it "preserves the declaring source for included module methods" do
    method = MetaSpecLocated.new.all_methods["MetaSpecLocatedMixin"].find { |method| method.name == "located_mixin" }.not_nil!

    meta_spec_assert_source_location(method, "def located_mixin")
  end
end

private def meta_spec_assert_source_location(method, declaration : String)
  filename = method.filename.not_nil!
  line_number = method.line_number.not_nil!

  File.expand_path(filename).should eq(File.expand_path(__FILE__))
  line_number.should be > 0
  File.read_lines(filename)[line_number - 1].strip.should eq(declaration)
end

module MetaSpecLocatedMixin
  def located_mixin
  end
end

class MetaSpecLocated
  include MetaSpecLocatedMixin

  def located_instance
    :parent
  end

  def self.located_class
  end
end

class MetaSpecLocatedChild < MetaSpecLocated
  def located_instance : Symbol
    :child
  end
end

def meta_spec_located_top
end
