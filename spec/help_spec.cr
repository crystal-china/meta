require "spec"
require "../src/meta"

describe "Meta help" do
  it "prints all reflection entry points grouped by receiver" do
    output = meta_spec_capture_help { meta_help.should be_nil }

    ["Top-level", "Object", "Class"].each do |group|
      output.should contain(group.inspect)
    end
    ["methods", "all_methods", "instance_vars", "superclass", "superclasses",
     "subclasses", "all_subclasses", "includers", "constants", "ancestors", "class_methods"].each do |name|
      output.should contain("def #{name}(")
    end
    output.scan(/def methods\(/).size.should eq(3)
    output.should contain("include_module : Bool = true")
    output.scan(/sort : Bool = false/).size.should eq(5)
    ["name :", "owner :", "visibility :", "include_empty : Bool = true"].each do |option|
      output.should contain(option)
    end
  end

  it "excludes standard-library methods, unrelated extensions, and private helpers" do
    output = meta_spec_capture_help { meta_help }

    output.should_not contain("def puts(")
    output.should_not contain("def to_s(")
    output.should_not contain("meta_spec_help_unrelated")
    output.should_not contain("meta_help")
    output.should_not contain("build_methods")
    output.should_not contain("__meta_query_owner_name")
  end

  it "explicitly lists the ap! macro from awesome_print" do
    output = meta_spec_capture_help { meta_help }

    output.should contain("\"awesome_print\"")
    output.should contain("macro ap!(*args,")
    output.should contain("**options)")
  end

  it "is a private kernel method callable from an instance method" do
    help = Crystal::Meta::Kernel.methods.values.first.find { |method| method.name == "meta_help" }.not_nil!
    help.visibility.should eq(:private)

    output = meta_spec_capture_help { MetaSpecHelpCaller.new.call.should be_nil }
    output.should contain("def class_methods(")
  end
end

private def meta_spec_capture_help(&)
  previous_output = AwesomePrint.output
  output = IO::Memory.new

  begin
    AwesomePrint.output = output
    yield
    output.to_s.gsub(/\e\[[\d;]*m/, "")
  ensure
    AwesomePrint.output = previous_output
  end
end

def meta_spec_help_unrelated
end

class MetaSpecHelpCaller
  def call
    meta_help
  end
end
