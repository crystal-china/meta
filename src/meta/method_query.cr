module Meta
  # :nodoc:
  module MethodQuery
    # Queries supply fresh arrays, so filtering can run in place.
    def self.apply(
      entries : Array(AbstractMethod), *,
      name : String | Regex | Nil = nil,
      owner : String | Regex | Class | Nil = nil,
      visibility : Symbol? = nil,
      sort : Bool = false,
    ) : Array(AbstractMethod)
      unless visibility.nil? || {:public, :protected, :private}.includes?(visibility)
        raise ArgumentError.new("Invalid method visibility: #{visibility.inspect}; expected :public, :protected, or :private")
      end

      return entries if name.nil? && owner.nil? && visibility.nil? && !sort

      owner_filter = owner_pattern(owner)
      entries.select! do |method|
        matches?(method.owner || "Top-level", owner_filter, exact: true) &&
          matches?(method.name, name) && (visibility.nil? || method.visibility == visibility)
      end
      if sort
        # Preserve receiver-to-ancestor order and stable same-name overloads.
        entries.group_by(&.owner).values.flat_map { |group| group.sort_by!(&.name) }
      else
        entries
      end
    end

    private def self.owner_pattern(owner : String | Regex | Nil)
      owner
    end

    private def self.owner_pattern(owner : Class)
      owner.__meta_query_owner_name
    end

    private def self.matches?(text : String, pattern : String | Regex | Nil, *, exact : Bool = false) : Bool
      case pattern
      in Nil
        true
      in String
        exact ? text == pattern : text.includes?(pattern)
      in Regex
        text.matches?(pattern)
      end
    end
  end
end
