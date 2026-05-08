require "spec"
require "../src/meta"

describe "Object#all_methods" do
  it "can exclude module methods and only walk the superclass chain" do
    MetaSpecChild.new.all_methods(include_module: false).keys.should eq([
      "MetaSpecChild",
      "MetaSpecParent",
      "Reference",
      "Object",
    ])
  end
end

module MetaSpecMixin
  def mixed_method
  end
end

class MetaSpecParent
  def parent_method
  end
end

class MetaSpecChild < MetaSpecParent
  include MetaSpecMixin

  def child_method
  end
end

