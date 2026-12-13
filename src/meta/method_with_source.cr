module Crystal::Meta
  # An explicit display value that adds source metadata to a method signature.
  struct MethodWithSource
    getter method : Method

    def initialize(@method : Method)
    end

    def to_s(io : IO)
      SignatureParts.each(self) { |_, text| io << text }
    end

    def inspect(io : IO)
      to_s(io)
    end
  end
end
