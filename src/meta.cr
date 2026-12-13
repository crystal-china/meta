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
    getter? abstract : Bool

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
    )
    end

    def to_s(io : IO)
      SignatureParts.each(self) { |_, text| io << text }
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
      SignatureParts.each(self) { |_, text| io << text }
    end

    def inspect(io : IO)
      to_s(io)
    end
  end

  # :nodoc:
  # Streams signature parts for plain text and formatter-specific rendering.
  module SignatureParts
    def self.each(method : Method, &)
      unless method.visibility == :public
        yield :keyword, method.visibility.to_s
        yield :whitespace, " "
      end
      if method.abstract?
        yield :keyword, "abstract"
        yield :whitespace, " "
      end
      yield :keyword, "def"
      yield :whitespace, " "
      yield :method_name, method.name
      yield :punctuation, "("

      args = method.args
      splat_index = method.splat_index
      args.each_with_index do |arg, index|
        if index > 0
          yield :punctuation, ","
          yield :whitespace, " "
        end
        yield :punctuation, "*" if splat_index && index == splat_index
        each(arg) { |kind, text| yield kind, text }
      end
      if double_splat = method.double_splat
        unless args.empty?
          yield :punctuation, ","
          yield :whitespace, " "
        end
        yield :punctuation, "**"
        each(double_splat) { |kind, text| yield kind, text }
      end
      if block_arg = method.block_arg
        unless args.empty? && method.double_splat.nil?
          yield :punctuation, ","
          yield :whitespace, " "
        end
        yield :punctuation, "&"
        each(block_arg) { |kind, text| yield kind, text }
      elsif method.accepts_block?
        unless args.empty? && method.double_splat.nil?
          yield :punctuation, ","
          yield :whitespace, " "
        end
        yield :punctuation, "&"
      end
      yield :punctuation, ")"
      if return_type = method.return_type
        yield :whitespace, " "
        yield :punctuation, ":"
        yield :whitespace, " "
        yield :type_expression, return_type
      end
      unless method.free_vars.empty?
        yield :whitespace, " "
        yield :keyword, "forall"
        yield :whitespace, " "
        method.free_vars.each_with_index do |name, index|
          if index > 0
            yield :punctuation, ","
            yield :whitespace, " "
          end
          yield :type_variable, name
        end
      end
    end

    def self.each(arg : Arg, &)
      yield :argument_name, arg.name
      if arg.internal_name != arg.name
        yield :whitespace, " "
        yield :argument_name, arg.internal_name
      end
      if restriction = arg.restriction
        yield :whitespace, " "
        yield :punctuation, ":"
        yield :whitespace, " "
        yield :type_expression, restriction
      end
      if default_value = arg.default_value
        yield :whitespace, " "
        yield :punctuation, "="
        yield :whitespace, " "
        yield :default_expression, default_value
      end
    end
  end
end

# Keep the printing adapters here so direct source inclusion stays self-contained.
struct Crystal::Meta::Type(T)
  # Dispatch on the concrete wrapper before StructFormatter reflects its fields.
  def __meta_awesome_print(inspector : AwesomePrint::Inspector) : String
    if inspector.raw
      AwesomePrint::Formatters::StructFormatter.new(self, inspector).format
    else
      AwesomePrint::Formatters::ClassFormatter.new(type, inspector).format
    end
  end
end

class AwesomePrint::Formatter
  def format(value : Crystal::Meta::Method) : String
    AwesomePrint::Formatters::StructFormatter.new(value, inspector).format
  end

  def format(value : Crystal::Meta::Arg) : String
    AwesomePrint::Formatters::StructFormatter.new(value, inspector).format
  end

  def format(value : Crystal::Meta::Type) : String
    value.__meta_awesome_print(inspector)
  end
end

# A file-private macro keeps @type in the calling method's scope.
private macro __meta_build_methods(type = nil, class_methods = false, ancestor_index = nil)
  {% owner = type == :instance ? @type : type ? type.resolve : @top_level %}
  {% owner = owner.ancestors[ancestor_index] if ancestor_index %}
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
        abstract: {{method.abstract?}},
      ),
    {% end %}
  ] of Crystal::Meta::AbstractMethod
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
    __meta_build_methods(:instance)
  end

  def class_methods
    __meta_build_methods(:instance, class_methods: true)
  end
end

class Object
  def methods
    __meta_build_methods(:instance)
  end

  def all_methods(include_module : Bool = true) : Hash(String, Array(Crystal::Meta::AbstractMethod))
    a = { {{@type.stringify}} => methods }

    {% for ancestor, index in @type.ancestors %}
      if include_module || {{!ancestor.module?}}
        a[{{ancestor.stringify}}] = __meta_build_methods(:instance, ancestor_index: {{index}})
      end
    {% end %}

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
  __meta_build_methods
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
