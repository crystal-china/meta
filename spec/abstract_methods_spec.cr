require "spec"
require "../src/meta"

describe "Abstract method metadata" do
  it "preserves abstract declarations, argument types, and visibility" do
    methods = MetaSpecAbstractSignatures.methods.values.first
    call = methods.find { |method| method.name == "call" }.not_nil!

    call.abstract?.should be_true
    call.to_s.should eq("abstract def call(value : Int32) : String")
    call.inspect.should eq(call.to_s)
    methods.find { |method| method.name == "hidden" }.not_nil!.to_s.should eq("private abstract def hidden()")
    methods.find { |method| method.name == "guarded" }.not_nil!.to_s.should eq("protected abstract def guarded(value : Int32) : Nil")
  end

  it "keeps concrete methods on an abstract class non-abstract" do
    method = MetaSpecAbstractSignatures.methods.values.first.find { |entry| entry.name == "concrete" }.not_nil!

    method.abstract?.should be_false
    method.to_s.should eq("def concrete() : Int32")
    MetaSpecAbstractSignatures.class_methods.values.first.find { |entry| entry.name == "concrete_class" }.not_nil!.abstract?.should be_false
  end

  it "distinguishes concrete overrides from abstract class and module declarations" do
    groups = MetaSpecConcreteSignatures.new.all_methods

    groups["MetaSpecConcreteSignatures"].find { |method| method.name == "call" }.not_nil!.abstract?.should be_false
    groups["MetaSpecAbstractSignatures"].find { |method| method.name == "call" }.not_nil!.abstract?.should be_true
    groups["MetaSpecAbstractContract"].find { |method| method.name == "contract" }.not_nil!.abstract?.should be_true
    MetaSpecAbstractContract.methods.values.first.find { |method| method.name == "contract" }.not_nil!.abstract?.should be_true
  end
end

module MetaSpecAbstractContract
  abstract def contract : Bool
end

abstract class MetaSpecAbstractSignatures
  include MetaSpecAbstractContract

  abstract def call(value : Int32) : String
  private abstract def hidden
  protected abstract def guarded(value : Int32) : Nil

  def concrete : Int32
    1
  end

  def self.concrete_class
  end
end

class MetaSpecConcreteSignatures < MetaSpecAbstractSignatures
  def call(value : Int32) : String
    value.to_s
  end

  def contract : Bool
    true
  end

  private def hidden
  end

  protected def guarded(value : Int32) : Nil
  end
end
