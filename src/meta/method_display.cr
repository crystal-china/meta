require "pretty_print"

module Meta
  # :nodoc:
  alias PrintableMethod = AbstractMethod | MethodWithSource

  # :nodoc:
  alias PrintableMethodArray = Array(AbstractMethod) | Array(Method) | Array(MethodWithSource) | Array(PrintableMethod) | Array(Method | MethodWithSource)

  # :nodoc:
  module MethodDisplay
    def self.groups(entries)
      groups = {} of String => Array(typeof(entries.first))
      entries.each do |entry|
        method = entry.is_a?(MethodWithSource) ? entry.method : entry
        owner = method.owner || "Top-level"
        label = method.class_method? ? "#{owner}.class" : owner
        (groups[label] ||= [] of typeof(entries.first)) << entry
      end
      groups.transform_values { |methods| Group.new(methods) }
    end

    # A rendering-only view avoids grouping the same array again inside its hash.
    # Queries still return ordinary arrays, with no attached display state.
    # :nodoc:
    struct Group(A)
      getter entries : A

      def initialize(@entries : A)
      end

      def pretty_print(pp) : Nil
        pp.list("[", entries, "]")
      end
    end
  end
end

class Array(T)
  def pretty_print(pp) : Nil
    {% if T <= Meta::PrintableMethod %}
      if empty?
        pp.text("[]")
      else
        Meta::MethodDisplay.groups(self).pretty_print(pp)
      end
    {% else %}
      previous_def
    {% end %}
  end
end
