{% if flag?(:release) %}
  {% raise "meta cannot be used with --release. Remove or conditionally skip require \"meta\" before building." %}
{% end %}

# Prefer the consumer's dependency. A locally linked checkout can instead use
# the dependency installed by `shards install` in its own lib directory.
{% begin %}
  {% available = false %}
  {% for path in Crystal::PATH.split(host_flag?(:win32) ? ";" : ":") %}
    {% unless path.empty? %}
      # These are the three layouts supported by a bare Crystal require.
      {% for entry in ["awesome_print.cr", "awesome_print/awesome_print.cr", "awesome_print/src/awesome_print.cr"] %}
        {% if file_exists?("#{path.id}/#{entry.id}") %}
          {% available = true %}
        {% end %}
      {% end %}
    {% end %}
  {% end %}

  {% if available %}
    require "awesome_print"
  {% elsif file_exists?("#{__DIR__}/../lib/awesome_print/src/awesome_print.cr") %}
    require "../lib/awesome_print/src/awesome_print"
  {% else %}
    {% raise "meta requires awesome_print. Run `shards install` in your application or in the linked meta checkout." %}
  {% end %}
{% end %}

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
    )
    end

    def to_s(io : IO)
      splat_index = @splat_index

      io << @visibility << ' ' unless @visibility == :public
      io << "def "
      io << @name
      io << '('
      @args.each_with_index do |arg, i|
        io << ", " if i > 0

        if splat_index && i == splat_index
          io << "*"
        end
        io << arg
      end
      if double_splat = @double_splat
        io << ", " unless @args.empty?
        io << "**" << double_splat
      end
      if block_arg = @block_arg
        io << ", " unless @args.empty? && @double_splat.nil?
        io << '&' << block_arg
      elsif @accepts_block
        io << ", " unless @args.empty? && @double_splat.nil?
        io << '&'
      end
      io << ')'
      if return_type = @return_type
        io << " : "
        io << return_type
      end
      unless @free_vars.empty?
        io << " forall "
        @free_vars.join(io, ", ")
      end
    end

    def inspect(io : IO)
      to_s(io)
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
      io << @name
      if @internal_name != @name
        io << ' '
        io << @internal_name
      end
      if restriction = @restriction
        io << " : " << restriction
      end
      if default_value = @default_value
        io << " = " << default_value
      end
    end
  end

  # Internal conversion shared by instance, class, and top-level methods.
  macro build_methods(type = nil, class_methods = false)
    {% owner = type ? type.resolve : @top_level %}
    {% owner = owner.class if class_methods %}
    [
      {% for method in owner.methods %}
        Crystal::Meta::Method.new(
          name: {{method.name.stringify}},
          args: [
            {% for arg in method.args %}
              Crystal::Meta::Arg.new(
                name: {{arg.name.stringify}},
                internal_name: {{arg.internal_name.stringify}},
                restriction: {{arg.restriction.is_a?(Nop) ? "nil".id : arg.restriction.stringify}},
                default_value: {{arg.default_value.is_a?(Nop) ? "nil".id : arg.default_value.stringify}},
              ),
            {% end %}
          ] of Crystal::Meta::Arg,
          splat_index: {{method.splat_index}},
          return_type: {{method.return_type.is_a?(Nop) ? "nil".id : method.return_type.stringify}},
          {% for kind in [:double_splat, :block_arg] %}
            {{kind.id}}:
              {% arg = kind == :double_splat ? method.double_splat : method.block_arg %}
              {% if arg.is_a?(Nop) %}
                nil,
              {% else %}
                Crystal::Meta::Arg.new(
                  name: {{arg.name.stringify}},
                  internal_name: {{arg.internal_name.stringify}},
                  restriction: {{arg.restriction.is_a?(Nop) ? "nil".id : arg.restriction.stringify}},
                  default_value: {{arg.default_value.is_a?(Nop) ? "nil".id : arg.default_value.stringify}},
                ),
              {% end %}
          {% end %}
          accepts_block: {{method.accepts_block?}},
          visibility: {{method.visibility}},
          free_vars: [
            {% for var in method.free_vars %}
              {{var.stringify}},
            {% end %}
          ] of String,
          filename: {{method.filename}},
          line_number: {{method.line_number}},
        ),
      {% end %}
    ] of Crystal::Meta::AbstractMethod
  end
end

class Class
  def subclasses
    {% begin %}
      [
        {% for type in @type.subclasses %}
          {% unbound = type.type_vars.any? { |var| var.is_a?(MacroId) } %}
          {% type_name = type.name(generic_args: !unbound) %}
          # Only templates need their unbound type variables omitted.
          # The cast normalizes generic class values for the Type wrapper.
          Crystal::Meta::Type.new({{type_name}}.as({{type_name}}.class)),
        {% end %}
      ] of Crystal::Meta::AbstractType
    {% end %}
  end

  def includers
    {% if @type.includers.size > 0 %}
      {{ @type.includers.map &.stringify }}
    {% else %}
      [] of String
    {% end %}
  end

  def constants
    {% if @type.constants.size > 0 %}
      {{ @type.constants.map &.stringify }}
    {% else %}
      [] of String
    {% end %}
  end

  def ancestors
    {% if @type.ancestors.size > 0 %}
      {{ @type.ancestors.map &.stringify }}
    {% else %}
      [] of String
    {% end %}
  end

  def all_subclasses
    all_subclasses = [] of Crystal::Meta::AbstractType

    subclasses.each do |subclass|
      all_subclasses << subclass
      all_subclasses.concat(subclass.all_subclasses)
    end

    all_subclasses
  end

  def methods
    {% begin %}
      {% unbound = @type.type_vars.any? { |var| var.is_a?(MacroId) } %}
      {% type_name = @type.union? ? "Union(#{@type.union_types.join(", ").id})".id : @type.name(generic_args: !unbound) %}
      Crystal::Meta.build_methods({{type_name}})
    {% end %}
  end

  def class_methods
    {% begin %}
      {% unbound = @type.type_vars.any? { |var| var.is_a?(MacroId) } %}
      {% type_name = @type.union? ? "Union(#{@type.union_types.join(", ").id})".id : @type.name(generic_args: !unbound) %}
      Crystal::Meta.build_methods({{type_name}}, class_methods: true)
    {% end %}
  end
end

class Object
  def methods
    {{@type}}.methods
  end

  def all_methods(include_module : Bool = true) : Hash(String, Array(Crystal::Meta::AbstractMethod))
    a = {self.class.to_s => methods}

    if include_module
      {% for m in @type.ancestors %}
        {% if m.name(generic_args: false).stringify == "Comparable" %}
          a[{{ m.stringify }}] = Comparable.methods
        {% else %}
          a[{{ m.stringify }}] = {{ m }}.methods
        {% end %}
      {% end %}
    else
      superklass = self.superclass

      while superklass
        a[superklass.to_s] = superklass.methods

        superklass = superklass.superclass
      end
    end

    a
  end

  def instance_vars : Array(String)
    a = [] of String

    {% for ivar in @type.instance_vars %}
      a.push("@" + {{ivar.stringify}})
    {% end %}

    a
  end

  def superclass
    {% if @type.superclass.nil? %}
      nil
    {% else %}
      {{ @type.superclass }}
    {% end %}
  end

  def superclasses : Array(String)
    a = [] of String

    superklass = self.superclass

    while superklass
      a << superklass.to_s
      superklass = superklass.superclass
    end

    a
  end
end

def methods
  Crystal::Meta.build_methods
end

module Crystal::Meta::Kernel
  # Lists this shard's public reflection helpers and its printer.
  private def meta_help : Nil
    helpers = {
      "Top-level" => ::methods,
      "Object"    => ::Object.methods,
      "Class"     => ::Class.methods,
    }.transform_values do |entries|
      entries = entries.select { |entry| entry.filename == __FILE__ && entry.visibility == :public }.sort_by(&.name)
      entries.map { |entry| entry.as(Crystal::Meta::AbstractMethod | String) }
    end
    helpers["awesome_print"] = ["macro ap!(*args, file = __FILE__, line = __LINE__, **options)"] of Crystal::Meta::AbstractMethod | String

    ap! helpers
    nil
  end
end

include Crystal::Meta::Kernel
