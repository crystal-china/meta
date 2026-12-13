module Crystal::Meta
  module AbstractType
  end

  struct Type(T)
    include AbstractType

    getter type : T

    def initialize(@type : T)
    end

    def name
      @type.name
    end

    # def subclasses
    #   @type.subclasses
    # end

    def all_subclasses
      @type.all_subclasses
    end

    def to_s(io : IO)
      io << @type
    end

    def inspect(io : IO)
      to_s(io)
    end

    def ==(other : Type)
      @type == other.@type
    end
  end

  module AbstractMethod
  end

  struct Method
    include AbstractMethod

    getter name : String
    getter args : Array(Arg)
    getter splat_index : Int32?
    getter return_type : String?
    getter double_splat : Arg?
    getter block_arg : Arg?
    getter? accepts_block : Bool
    getter visibility : Symbol
    getter free_vars : Array(String)
    getter filename : String?
    getter line_number : Int32?
    getter? abstract : Bool
    getter owner : String?
    getter? class_method : Bool

    def initialize(
      @name : String,
      @args : Array(Arg),
      @splat_index : Int32?,
      @return_type : String?,
      @double_splat : Arg? = nil,
      @block_arg : Arg? = nil,
      @accepts_block : Bool = !block_arg.nil?,
      @visibility : Symbol = :public,
      @free_vars : Array(String) = [] of String,
      @filename : String? = nil,
      @line_number : Int32? = nil,
      @abstract : Bool = false,
      @owner : String? = nil,
      @class_method : Bool = false,
    )
    end

    def to_s(io : IO)
      SignatureParts.each(self) { |_, text| io << text }
    end

    def inspect(io : IO)
      to_s(io)
    end

    def with_source : MethodWithSource
      MethodWithSource.new(self)
    end
  end

  struct Arg
    getter name : String
    getter internal_name : String
    getter restriction : String?
    getter default_value : String?

    def initialize(
      @name : String,
      @internal_name : String,
      @restriction : String?,
      @default_value : String?,
    )
    end

    def to_s(io : IO)
      SignatureParts.each(self) { |_, text| io << text }
    end

    def inspect(io : IO)
      to_s(io)
    end
  end
end
