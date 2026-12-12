require "spec"
require "../src/meta"

describe "Method signatures" do
  it "preserves keyword splats, blocks, and free variables in instance methods" do
    method = MetaSpecSignatures.methods.find { |method| method.name == "call" }.not_nil!

    method.to_s.should eq("def call(first : T, *rest : U, flag = false, **options, &block : (T -> U)) : U forall T, U")
  end

  it "preserves keyword splats, blocks, and free variables in class methods" do
    method = MetaSpecSignatures.class_methods.find { |method| method.name == "call" }.not_nil!

    method.to_s.should eq("def call(first : T, *rest : U, flag = false, **options, &block : (T -> U)) : U forall T, U")
  end

  it "preserves keyword splats, blocks, and free variables in top-level methods" do
    method = methods.find { |method| method.name == "meta_spec_call" }.not_nil!

    method.to_s.should eq("def meta_spec_call(first : T, *rest : U, flag = false, **options, &block : (T -> U)) : U forall T, U")
  end

  it "includes method visibility in signatures" do
    signatures = MetaSpecSignatures.methods.map(&.to_s)

    signatures.should contain("private def hidden()")
    signatures.should contain("protected def guarded()")
    MetaSpecSignatures.methods.find { |method| method.name == "hidden" }.not_nil!.visibility.should eq(:private)
    MetaSpecSignatures.methods.find { |method| method.name == "guarded" }.not_nil!.visibility.should eq(:protected)
    MetaSpecSignatures.class_methods.find { |method| method.name == "hidden" }.not_nil!.visibility.should eq(:private)
  end

  it "formats keyword splats and blocks without positional arguments" do
    signatures = MetaSpecSignatures.methods.map(&.to_s)

    signatures.should contain("def options(**options)")
    signatures.should contain("def callback(&block : (Int32 -> String))")
    signatures.should contain("def options_callback(**options, &block : (Int32 -> String))")
    signatures.should contain("def unnamed(&)")
  end

  it "exposes structured signature metadata through every method entry point" do
    [
      {MetaSpecSignatures.methods, "call"},
      {MetaSpecSignatures.class_methods, "call"},
      {methods, "meta_spec_call"},
    ].each do |method_list, name|
      method = method_list.find { |method| method.name == name }.not_nil!

      method.double_splat.not_nil!.name.should eq("options")
      method.block_arg.not_nil!.name.should eq("block")
      method.block_arg.not_nil!.restriction.should eq("(T -> U)")
      method.accepts_block?.should be_true
      method.visibility.should eq(:public)
      method.free_vars.should eq(["T", "U"])
    end
  end

  it "reports block support for methods with yield or an unnamed block" do
    ["yielding", "unnamed"].each do |name|
      method = MetaSpecSignatures.methods.find { |method| method.name == name }.not_nil!

      method.accepts_block?.should be_true
      method.block_arg.should be_nil
      method.to_s.should eq("def #{name}(&)")
    end
  end

  it "returns absent metadata for methods without blocks, keyword splats, or free variables" do
    method = MetaSpecSignatures.methods.find { |method| method.name == "hidden" }.not_nil!

    method.double_splat.should be_nil
    method.block_arg.should be_nil
    method.accepts_block?.should be_false
    method.free_vars.should be_empty
  end

  it "can query generic templates and union types" do
    Comparable.methods.map(&.name).should contain("<")
    (Int32 | String).methods.should be_empty
  end
end

class MetaSpecSignatures
  def call(first : T, *rest : U, flag = false, **options, &block : (T -> U)) : U forall T, U
    block.call(first)
  end

  def self.call(first : T, *rest : U, flag = false, **options, &block : (T -> U)) : U forall T, U
    block.call(first)
  end

  def options(**options)
  end

  def callback(&block : Int32 -> String)
  end

  def options_callback(**options, &block : Int32 -> String)
  end

  def unnamed(&)
  end

  def yielding(&)
    yield 1
  end

  private def hidden
  end

  protected def guarded
  end

  private def self.hidden
  end
end

def meta_spec_call(first : T, *rest : U, flag = false, **options, &block : (T -> U)) : U forall T, U
  block.call(first)
end
