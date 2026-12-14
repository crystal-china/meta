module Crystal::Meta
  # :nodoc:
  module MethodQuery
    # Each query supplies fresh groups, so filtering and sorting can run in place.
    def self.apply(
      groups : Hash(String, Array(AbstractMethod)), *,
      name : String | Regex | Nil = nil,
      owner : String | Regex | Class | Nil = nil,
      visibility : Symbol? = nil,
      sort : Bool = false,
      include_empty : Bool = true,
    ) : Hash(String, Array(AbstractMethod))
      unless visibility.nil? || {:public, :protected, :private}.includes?(visibility)
        raise ArgumentError.new("Invalid method visibility: #{visibility.inspect}; expected :public, :protected, or :private")
      end

      return groups if name.nil? && owner.nil? && visibility.nil? && !sort && include_empty

      owner_filter = owner_pattern(owner)

      groups.reject! do |declaring_owner, entries|
        if matches?(declaring_owner, owner_filter, exact: true)
          entries.select! do |method|
            matches?(method.name, name) && (visibility.nil? || method.visibility == visibility)
          end
          entries.sort_by!(&.name) if sort
          !include_empty && entries.empty?
        else
          true
        end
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
