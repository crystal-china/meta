require "spec"
require "../src/meta"

describe "Method default values" do
  it "preserves false and nil defaults in instance methods" do
    MetaSpecDefaults.methods.values.first.find { |method| method.name == "with_defaults" }.not_nil!.to_s.should eq(
      "def with_defaults(required, disabled = false, optional = nil, enabled = true, count = 0, label = \"\")"
    )
  end

  it "preserves false and nil defaults in class methods" do
    MetaSpecDefaults.class_methods.values.first.find { |method| method.name == "with_defaults" }.not_nil!.to_s.should eq(
      "def with_defaults(required, disabled = false, optional = nil, enabled = true, count = 0, label = \"\")"
    )
  end

  it "preserves false and nil defaults in top-level methods" do
    methods["Top-level"].find { |method| method.name == "meta_spec_defaults" }.not_nil!.to_s.should eq(
      "def meta_spec_defaults(required, disabled = false, optional = nil, enabled = true, count = 0, label = \"\")"
    )
  end

  it "exposes default source text and distinguishes missing defaults from nil defaults" do
    [
      {MetaSpecDefaults.methods.values.first, "with_defaults"},
      {MetaSpecDefaults.class_methods.values.first, "with_defaults"},
      {methods["Top-level"], "meta_spec_defaults"},
    ].each do |method_list, name|
      method = method_list.find { |method| method.name == name }.not_nil!

      method.args.map(&.default_value).should eq([nil, "false", "nil", "true", "0", "\"\""])
      method.args.map(&.internal_name).should eq(["required", "disabled", "optional", "enabled", "count", "label"])
    end
  end
end

class MetaSpecDefaults
  def with_defaults(required, disabled = false, optional = nil, enabled = true, count = 0, label = "")
  end

  def self.with_defaults(required, disabled = false, optional = nil, enabled = true, count = 0, label = "")
  end
end

def meta_spec_defaults(required, disabled = false, optional = nil, enabled = true, count = 0, label = "")
end
