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
      method.abstract?.should be_false
      method.free_vars.should eq(["T", "U"])
    end
  end

  it "reports block support for methods with yield or an untyped unnamed block" do
    ["yielding", "unnamed"].each do |name|
      method = MetaSpecSignatures.methods.find { |method| method.name == name }.not_nil!

      method.accepts_block?.should be_true
      method.block_arg.should be_nil
      method.to_s.should eq("def #{name}(&)")
    end
  end

  it "preserves typed unnamed blocks through every method query" do
    [
      {MetaSpecSignatures.methods("typed_unnamed").first, "typed_unnamed"},
      {MetaSpecSignatures.new.methods("typed_unnamed").first, "typed_unnamed"},
      {MetaSpecSignatures.class_methods("typed_unnamed").first, "typed_unnamed"},
      {MetaSpecSignatures.all_methods("typed_unnamed", owner: MetaSpecSignatures).first, "typed_unnamed"},
      {methods(/^meta_spec_typed_unnamed$/).first, "meta_spec_typed_unnamed"},
    ].each do |method, name|
      method.accepts_block?.should be_true
      method.args.should be_empty
      block_arg = method.block_arg.not_nil!
      block_arg.name.should eq("")
      block_arg.internal_name.should eq("")
      block_arg.restriction.should eq("(Int32 -> String)")
      block_arg.default_value.should be_nil
      method.to_s.should eq("def #{name}(& : (Int32 -> String))")
      method.inspect.should eq(method.to_s)
      [false, true].each do |colors|
        AwesomePrint.format(method, colors_enabled: colors, width: nil).gsub(/\e\[[\d;]*m/, "").should eq(method.to_s)
      end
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

  it "retains all overloads through each method entry point" do
    [
      {MetaSpecSignatures.methods, "overloaded"},
      {MetaSpecSignatures.class_methods, "overloaded"},
      {methods, "meta_spec_overloaded"},
    ].each do |method_list, name|
      signatures = method_list.select { |method| method.name == name }.map do |method|
        {method.args.first.restriction.not_nil!, method.return_type.not_nil!}
      end

      signatures.sort.should eq([{"Int32", "Int32"}, {"String", "String"}])
    end
  end

  it "preserves keyword-only arguments and their false and nil defaults" do
    method = MetaSpecSignatures.methods.find { |method| method.name == "keyword_only" }.not_nil!

    method.splat_index.should eq(0)
    method.to_s.should eq("def keyword_only(*, enabled = false, tag = nil)")
  end

  it "preserves a typed splat at the first argument position" do
    method = MetaSpecSignatures.methods.find { |method| method.name == "rest_only" }.not_nil!

    method.splat_index.should eq(0)
    method.args.map(&.name).should eq(["values"])
    method.args.first.restriction.should eq("Int32")
    method.to_s.should eq("def rest_only(*values : Int32)")
  end

  it "preserves external and internal argument names" do
    method = MetaSpecSignatures.methods.find { |method| method.name == "renamed" }.not_nil!

    method.args.first.name.should eq("external")
    method.args.first.internal_name.should eq("internal")
    method.args.first.restriction.should eq("String")
    method.to_s.should eq("def renamed(external internal : String)")
  end

  it "reports declared return types without substituting inferred types" do
    MetaSpecSignatures.new.inferred_return.should eq(1)
    method_list = MetaSpecSignatures.methods

    method_list.find { |method| method.name == "declared_return" }.not_nil!.return_type.should eq("Int32")
    method_list.find { |method| method.name == "inferred_return" }.not_nil!.return_type.should be_nil
  end

  it "separates unnamed blocks from positional arguments and keyword splats" do
    signatures = MetaSpecSignatures.methods.map(&.to_s)

    signatures.should contain("def yielding_value(value, &)")
    signatures.should contain("def yielding_options(**options, &)")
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

  def typed_unnamed(& : Int32 -> String)
    yield 1
  end

  def self.typed_unnamed(& : Int32 -> String)
    yield 1
  end

  private def hidden
  end

  protected def guarded
  end

  private def self.hidden
  end

  def overloaded(value : String) : String
    value
  end

  def overloaded(value : Int32) : Int32
    value
  end

  def self.overloaded(value : String) : String
    value
  end

  def self.overloaded(value : Int32) : Int32
    value
  end

  def keyword_only(*, enabled = false, tag = nil)
  end

  def rest_only(*values : Int32)
  end

  def renamed(external internal : String)
  end

  def declared_return : Int32
    1
  end

  def inferred_return
    1
  end

  def yielding_value(value, &)
    yield value
  end

  def yielding_options(**options, &)
    yield options
  end
end

def meta_spec_call(first : T, *rest : U, flag = false, **options, &block : (T -> U)) : U forall T, U
  block.call(first)
end

def meta_spec_typed_unnamed(& : Int32 -> String)
  yield 1
end

def meta_spec_overloaded(value : String) : String
  value
end

def meta_spec_overloaded(value : Int32) : Int32
  value
end
