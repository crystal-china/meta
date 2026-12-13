require "spec"
require "../src/meta"

describe "Signature part assembly" do
  it "identifies reflected method syntax from metadata" do
    method = MetaSpecSignatureParts.methods.values.first.find { |entry| entry.name == "call" }.not_nil!
    parts = [] of {Symbol, String}
    Crystal::Meta::SignatureParts.each(method) { |kind, text| parts << {kind, text} }

    parts.select { |kind, _| kind == :keyword }.map(&.[1]).should eq(["private", "abstract", "def", "forall"])
    parts.select { |kind, _| kind == :method_name }.map(&.[1]).should eq(["call"])
    parts.select { |kind, _| kind == :argument_name }.map(&.[1]).should eq(["external", "value", "rest", "state", "options", "block"])
    parts.select { |kind, _| kind == :type_expression }.map(&.[1]).should eq(["T", "U", "(T -> U)", "U"])
    parts.select { |kind, _| kind == :default_expression }.map(&.[1]).should eq([":ready"])
    parts.select { |kind, _| kind == :type_variable }.map(&.[1]).should eq(["T", "U"])
    parts.map(&.[1]).join.should eq("private abstract def call(external value : T, *rest : U, state = :ready, **options, &block : (T -> U)) : U forall T, U")
  end

  it "keeps type and default source fragments intact and separate from names" do
    restriction = "Hash(String,\n  Array(Int32 | Nil))"
    default_value = %("private :ready\\n")
    arg = Crystal::Meta::Arg.new("external", "internal", restriction, default_value)
    parts = [] of {Symbol, String}
    Crystal::Meta::SignatureParts.each(arg) { |kind, text| parts << {kind, text} }

    parts.select { |kind, _| kind == :argument_name }.map(&.[1]).should eq(["external", "internal"])
    parts.select { |kind, _| kind == :type_expression }.map(&.[1]).should eq([restriction])
    parts.select { |kind, _| kind == :default_expression }.map(&.[1]).should eq([default_value])
    parts.map(&.[1]).join.should eq("external internal : #{restriction} = #{default_value}")
    arg.to_s.should eq("external internal : #{restriction} = #{default_value}")
    arg.inspect.should eq(arg.to_s)
  end
end

abstract class MetaSpecSignatureParts
  private abstract def call(external value : T, *rest : U, state = :ready, **options, &block : T -> U) : U forall T, U
end
