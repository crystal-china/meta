require "spec"
require "../src/meta"

describe "Class method metadata" do
  it "distinguishes instance and class methods with the same name and owner" do
    class_method = MetaSpecClassMethodFlags::Receiver.class_methods.values.first.find { |method| method.name == "call" }.not_nil!

    class_method.class_method?.should be_true
    class_method.owner.should eq("MetaSpecClassMethodFlags::Receiver")
    [MetaSpecClassMethodFlags::Receiver.methods.values.first, MetaSpecClassMethodFlags::Receiver.new.methods.values.first].each do |methods|
      instance_method = methods.find { |method| method.name == "call" }.not_nil!

      instance_method.class_method?.should be_false
      instance_method.owner.should eq(class_method.owner)
      instance_method.to_s.should eq(class_method.to_s)
    end
  end

  it "keeps all_methods records marked as instance methods for class objects and instances" do
    [false, true].each do |include_module|
      [
        MetaSpecClassMethodFlags::Receiver.all_methods(include_module: include_module),
        MetaSpecClassMethodFlags::Receiver.new.all_methods(include_module: include_module),
      ].each do |groups|
        groups.each_value do |methods|
          methods.each { |method| method.class_method?.should be_false }
        end
      end
    end
  end

  it "distinguishes module instance declarations from module class methods" do
    MetaSpecClassMethodFlags::Mixin.methods.values.first.find { |method| method.name == "mixed" }.not_nil!.class_method?.should be_false
    MetaSpecClassMethodFlags::Mixin.class_methods.values.first.find { |method| method.name == "utility" }.not_nil!.class_method?.should be_true
  end

  it "preserves class method flags on concrete generic types and templates" do
    [
      {MetaSpecClassMethodFlags::Generic(Int32).class_methods.values.first, "MetaSpecClassMethodFlags::Generic(Int32)"},
      {MetaSpecClassMethodFlags::Generic(String).class_methods.values.first, "MetaSpecClassMethodFlags::Generic(String)"},
      {MetaSpecClassMethodFlags::Generic.class_methods.values.first, "MetaSpecClassMethodFlags::Generic(T)"},
    ].each do |methods, owner|
      method = methods.find { |entry| entry.name == "call" }.not_nil!

      method.class_method?.should be_true
      method.owner.should eq(owner)
    end
    MetaSpecClassMethodFlags::Generic(Int32).methods.values.first.find { |method| method.name == "call" }.not_nil!.class_method?.should be_false
  end

  it "marks private class methods independently of visibility" do
    method = MetaSpecClassMethodFlags::Receiver.class_methods.values.first.find { |entry| entry.name == "hidden" }.not_nil!

    method.class_method?.should be_true
    method.visibility.should eq(:private)
  end

  it "does not classify top-level declarations as class methods" do
    method = methods["Top-level"].find { |entry| entry.name == "meta_spec_class_flag_top" }.not_nil!

    method.class_method?.should be_false
    method.owner.should be_nil
  end
end

module MetaSpecClassMethodFlags
  module Mixin
    def mixed
    end

    def self.utility
    end
  end

  class Parent
    def inherited
    end
  end

  class Receiver < Parent
    include Mixin

    def call(value : Int32)
    end

    def self.call(value : Int32)
    end

    private def self.hidden
    end
  end

  class Generic(T)
    def call(value : T)
    end

    def self.call(value)
    end
  end
end

def meta_spec_class_flag_top
end
