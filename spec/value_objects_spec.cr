require "spec"
require "../src/meta"

describe "Meta value objects" do
  it "wraps class objects with comparable type values" do
    string_type = Meta::Type.new(String)
    other_string_type = Meta::Type.new(String)

    string_type.name.should eq("String")
    string_type.to_s.should eq("String")
    string_type.inspect.should eq("String")
    string_type.should eq(other_string_type)
    string_type.type.should eq(String)
  end

  it "formats method signatures with arguments, splats, defaults, and return types" do
    method = Meta::Method.new(
      name: "call",
      args: [
        Meta::Arg.new(
          name: "first",
          internal_name: "first",
          restriction: "String",
          default_value: nil
        ),
        Meta::Arg.new(
          name: "rest",
          internal_name: "rest",
          restriction: "Int32",
          default_value: "1"
        ),
      ] of Meta::Arg,
      splat_index: 1,
      return_type: "Bool"
    )

    method.name.should eq("call")
    method.args.map(&.to_s).should eq(["first : String", "rest : Int32 = 1"])
    method.splat_index.should eq(1)
    method.return_type.should eq("Bool")
    method.double_splat.should be_nil
    method.block_arg.should be_nil
    method.accepts_block?.should be_false
    method.visibility.should eq(:public)
    method.free_vars.should be_empty
    method.filename.should be_nil
    method.line_number.should be_nil
    method.abstract?.should be_false
    method.owner.should be_nil
    method.class_method?.should be_false
    method.to_s.should eq("def call(first : String, *rest : Int32 = 1) : Bool")
    method.inspect.should eq(method.to_s)
  end

  it "keeps the existing positional constructor compatible" do
    method = Meta::Method.new(
      "legacy", [] of Meta::Arg, nil, nil,
      nil, nil, false, :public, [] of String, "fixture.cr", 42, false, "LegacyOwner"
    )

    method.filename.should eq("fixture.cr")
    method.line_number.should eq(42)
    method.abstract?.should be_false
    method.owner.should eq("LegacyOwner")
    method.class_method?.should be_false
    method.to_s.should eq("def legacy()")
  end

  it "can explicitly construct and inspect an abstract method" do
    method = Meta::Method.new("call", [] of Meta::Arg, nil, nil, abstract: true)

    method.abstract?.should be_true
    method.to_s.should eq("abstract def call()")
    method.inspect.should eq(method.to_s)
  end

  it "accepts an optional owner without changing the printed signature" do
    method = Meta::Method.new("call", [] of Meta::Arg, nil, nil, owner: "Example")

    method.owner.should eq("Example")
    method.to_s.should eq("def call()")
    method.inspect.should eq(method.to_s)
  end

  it "accepts explicit class method metadata without changing the printed signature" do
    method = Meta::Method.new("call", [] of Meta::Arg, nil, nil, owner: "Example", class_method: true)

    method.class_method?.should be_true
    method.owner.should eq("Example")
    method.to_s.should eq("def call()")
    method.inspect.should eq(method.to_s)
  end

  it "recognizes explicitly supplied block arguments" do
    method = Meta::Method.new(
      name: "call",
      args: [] of Meta::Arg,
      splat_index: nil,
      return_type: nil,
      block_arg: Meta::Arg.new("block", "block", "Int32 -> String", nil)
    )

    method.accepts_block?.should be_true
    method.to_s.should eq("def call(&block : Int32 -> String)")
  end

  it "formats arguments with internal names, restrictions, and defaults" do
    Meta::Arg.new("name", "name", nil, nil).to_s.should eq("name")
    Meta::Arg.new("external", "internal", nil, nil).to_s.should eq("external internal")
    Meta::Arg.new("count", "count", "Int32", nil).to_s.should eq("count : Int32")
    Meta::Arg.new("limit", "limit", "Int32", "10").to_s.should eq("limit : Int32 = 10")
  end

  it "inspects arguments as plain signatures, including inside collections" do
    state = Meta::Arg.new("state", "state", "Symbol", ":ready")
    label = Meta::Arg.new("external", "internal", "String", "\"ready\"")

    state.inspect.should eq("state : Symbol = :ready")
    label.inspect.should eq("external internal : String = \"ready\"")
    [state, label].inspect.should eq("[state : Symbol = :ready, external internal : String = \"ready\"]")
  end
end
