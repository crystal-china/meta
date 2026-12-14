# File-private macros keep @type in the calling method's scope.
private macro __meta_owner_name(type = :instance, ancestor_index = nil)
  {% if type %}
    {% owner = type == :instance ? @type : type.resolve %}
    {% owner = owner.ancestors[ancestor_index] if ancestor_index %}
    {% template = owner.type_vars.any? { |var| var.is_a?(MacroId) } %}
    {{template ? owner.name(generic_args: false).stringify : owner.stringify}}
  {% else %}
    nil
  {% end %}
end

private macro __meta_build_methods(type = nil, class_methods = false, ancestor_index = nil)
  {% owner = type == :instance ? @type : type ? type.resolve : @top_level %}
  {% owner = owner.ancestors[ancestor_index] if ancestor_index %}
  {% owner = owner.class if class_methods %}
  begin
    %entries = [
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
          owner: __meta_owner_name({{type}}, {{ancestor_index}}),
          class_method: {{class_methods}},
        ),
      {% end %}
    ] of Crystal::Meta::AbstractMethod
    %entries
  end
end

class Class
  # :nodoc:
  # Keep the concrete receiver scope for generic declaration names.
  def __meta_query_owner_name : String
    __meta_owner_name
  end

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

  def methods(
    *,
    name : String | Regex | Nil = nil,
    owner : String | Regex | Class | Nil = nil,
    visibility : Symbol? = nil,
    sort : Bool = false,
    include_empty : Bool = true,
  ) : Hash(String, Array(Crystal::Meta::AbstractMethod))
    Crystal::Meta::MethodQuery.apply(
      {__meta_owner_name => __meta_build_methods(:instance)},
      name: name, owner: owner, visibility: visibility, sort: sort, include_empty: include_empty,
    )
  end

  def class_methods(
    *,
    name : String | Regex | Nil = nil,
    owner : String | Regex | Class | Nil = nil,
    visibility : Symbol? = nil,
    sort : Bool = false,
    include_empty : Bool = true,
  ) : Hash(String, Array(Crystal::Meta::AbstractMethod))
    Crystal::Meta::MethodQuery.apply(
      {__meta_owner_name => __meta_build_methods(:instance, class_methods: true)},
      name: name, owner: owner, visibility: visibility, sort: sort, include_empty: include_empty,
    )
  end
end

class Object
  def methods(
    *,
    name : String | Regex | Nil = nil,
    owner : String | Regex | Class | Nil = nil,
    visibility : Symbol? = nil,
    sort : Bool = false,
    include_empty : Bool = true,
  ) : Hash(String, Array(Crystal::Meta::AbstractMethod))
    Crystal::Meta::MethodQuery.apply(
      {__meta_owner_name => __meta_build_methods(:instance)},
      name: name, owner: owner, visibility: visibility, sort: sort, include_empty: include_empty,
    )
  end

  def all_methods(
    include_module : Bool = true, *,
    name : String | Regex | Nil = nil,
    owner : String | Regex | Class | Nil = nil,
    visibility : Symbol? = nil,
    sort : Bool = false,
    include_empty : Bool = true,
  ) : Hash(String, Array(Crystal::Meta::AbstractMethod))
    a = methods

    {% for ancestor, index in @type.ancestors %}
      if include_module || {{!ancestor.module?}}
        a[__meta_owner_name(:instance, {{index}})] = __meta_build_methods(:instance, ancestor_index: {{index}})
      end
    {% end %}

    Crystal::Meta::MethodQuery.apply(
      a, name: name, owner: owner, visibility: visibility, sort: sort, include_empty: include_empty)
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

def methods(
  *,
  name : String | Regex | Nil = nil,
  owner : String | Regex | Class | Nil = nil,
  visibility : Symbol? = nil,
  sort : Bool = false,
  include_empty : Bool = true,
) : Hash(String, Array(Crystal::Meta::AbstractMethod))
  Crystal::Meta::MethodQuery.apply(
    {"Top-level" => __meta_build_methods},
    name: name, owner: owner, visibility: visibility, sort: sort, include_empty: include_empty,
  )
end

module Crystal::Meta::Kernel
  # Lists this shard's public reflection helpers and its printer.
  private def meta_help : Nil
    helpers = ::methods(sort: true).merge(::Object.methods(sort: true)).merge(::Class.methods(sort: true)).transform_values do |entries|
      entries = entries.select { |entry| entry.filename == __FILE__ && entry.visibility == :public && !entry.name.starts_with?("__meta_") }
      entries.map { |entry| entry.as(Crystal::Meta::AbstractMethod | String) }
    end
    helpers["awesome_print"] = ["macro ap!(*args, file = __FILE__, line = __LINE__, **options)"] of Crystal::Meta::AbstractMethod | String

    ap! helpers
    nil
  end
end

include Crystal::Meta::Kernel
