private module MetaSpecPrivateMixin
  def mixed_method
  end
end

private module MetaSpecPrivateGenericMixin(T)
  def mixed_generic(value : T)
  end
end

private class MetaSpecPrivateParent
  def inherited_method
  end
end

private class MetaSpecPrivateNameCollision < MetaSpecPrivateParent
  include MetaSpecPrivateMixin
  include MetaSpecPrivateGenericMixin(String)

  def private_type_method(value : Int32 = 1) : Int32
    value
  end

  def self.private_class_method
  end

  private def hidden_method
  end
end

private class MetaSpecPrivatePayload
end

private class MetaSpecPrivateGeneric(T)
  def generic_method(value : T) : T
    value
  end
end

private struct MetaSpecPrivateStruct
  def value_method
  end
end

class MetaSpecPublicPrivateMixinReceiver
  include MetaSpecPrivateMixin
  include MetaSpecPrivateGenericMixin(MetaSpecPrivatePayload)
end

module MetaSpecPrivateFixture
  def self.type
    MetaSpecPrivateNameCollision
  end

  def self.instance
    MetaSpecPrivateNameCollision.new
  end

  def self.generic_type
    MetaSpecPrivateGeneric(MetaSpecPrivatePayload)
  end

  def self.generic_template
    MetaSpecPrivateGeneric
  end

  def self.value
    MetaSpecPrivateStruct.new
  end

  def self.mixin
    MetaSpecPrivateMixin
  end

  def self.public_instance
    MetaSpecPublicPrivateMixinReceiver.new
  end
end
