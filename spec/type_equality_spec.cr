require "spec"
require "set"
require "../src/meta"

describe "Type wrapper equality" do
  it "compares wrappers and native classes symmetrically" do
    wrapped = Crystal::Meta::Type.new(String)

    (wrapped == String).should be_false
    (String == wrapped).should be_false
  end

  it "keeps wrappers and native classes distinct in sets in either insertion order" do
    wrapped = Crystal::Meta::Type.new(String)

    Set{wrapped, String}.size.should eq(2)
    Set{String, wrapped}.size.should eq(2)
  end

  it "keeps wrappers and native classes distinct as hash keys in either insertion order" do
    wrapped = Crystal::Meta::Type.new(String)
    forward = {wrapped => "wrapped", String => "class"}
    reverse = {String => "class", wrapped => "wrapped"}

    [forward, reverse].each do |values|
      values.size.should eq(2)
      values[wrapped].should eq("wrapped")
      values[String].should eq("class")
    end
  end

  it "treats wrappers of the same class as equal collection keys" do
    first = Crystal::Meta::Type.new(String)
    second = Crystal::Meta::Type.new(String)

    first.should eq(second)
    second.should eq(first)
    first.hash.should eq(second.hash)
    Set{first, second}.size.should eq(1)
    {first => "value"}[second].should eq("value")
  end

  it "distinguishes wrappers of different classes" do
    string_type = Crystal::Meta::Type.new(String)
    int_type = Crystal::Meta::Type.new(Int32)

    (string_type == int_type).should be_false
    (int_type == string_type).should be_false
  end

  it "preserves equality and hashing when wrapping an exposed class again" do
    original = Crystal::Meta::Type.new(String)
    rewrapped = Crystal::Meta::Type.new(original.type)

    rewrapped.type.should eq(String)
    original.should eq(rewrapped)
    rewrapped.should eq(original)
    original.hash.should eq(rewrapped.hash)
    Set{original, rewrapped}.size.should eq(1)
  end
end
