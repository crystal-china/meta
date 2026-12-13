# A file-private macro keeps @type in the calling method's scope.
private macro __meta_build_methods(type = nil, class_methods = false, ancestor_index = nil, sort = false)
  {% owner = type == :instance ? @type : type ? type.resolve : @top_level %}
  {% owner = owner.ancestors[ancestor_index] if ancestor_index %}
  {% owner_name = type ? owner.stringify : nil %}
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
          owner: {{owner_name}},
          class_method: {{class_methods}},
        ),
      {% end %}
    ] of Crystal::Meta::AbstractMethod
    %entries.sort_by!(&.name) if {{sort}}
    %entries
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

  def methods(*, sort : Bool = false) : Hash(String, Array(Crystal::Meta::AbstractMethod))
    { {{@type.stringify}} => __meta_build_methods(:instance, sort: sort) }
  end

  def class_methods(*, sort : Bool = false) : Hash(String, Array(Crystal::Meta::AbstractMethod))
    { {{@type.stringify}} => __meta_build_methods(:instance, class_methods: true, sort: sort) }
  end
end

class Object
  def methods(*, sort : Bool = false) : Hash(String, Array(Crystal::Meta::AbstractMethod))
    { {{@type.stringify}} => __meta_build_methods(:instance, sort: sort) }
  end

  def all_methods(include_module : Bool = true, *, sort : Bool = false) : Hash(String, Array(Crystal::Meta::AbstractMethod))
    a = methods(sort: sort)

    {% for ancestor, index in @type.ancestors %}
      if include_module || {{!ancestor.module?}}
        a[{{ancestor.stringify}}] = __meta_build_methods(:instance, ancestor_index: {{index}}, sort: sort)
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

def methods(*, sort : Bool = false) : Hash(String, Array(Crystal::Meta::AbstractMethod))
  {"Top-level" => __meta_build_methods(sort: sort)}
end

module Crystal::Meta::Kernel
  # Lists this shard's public reflection helpers and its printer.
  private def meta_help : Nil
    helpers = ::methods(sort: true).merge(::Object.methods(sort: true)).merge(::Class.methods(sort: true)).transform_values do |entries|
      entries = entries.select { |entry| entry.filename == __FILE__ && entry.visibility == :public }
      entries.map { |entry| entry.as(Crystal::Meta::AbstractMethod | String) }
    end
    helpers["awesome_print"] = ["macro ap!(*args, file = __FILE__, line = __LINE__, **options)"] of Crystal::Meta::AbstractMethod | String

    ap! helpers
    nil
  end
end

include Crystal::Meta::Kernel
