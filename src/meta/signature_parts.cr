module Meta
  # :nodoc:
  # Streams signature parts for plain text and formatter-specific rendering.
  # Break roles carry the original spaces; layout may replace them with newlines.
  module SignatureParts
    def self.each(value : MethodWithSource, &)
      method = value.method
      each(method) { |kind, text| yield kind, text }

      if filename = method.filename
        unless filename.empty?
          location = filename
          if line = method.line_number
            location = "#{filename}:#{line}"
          end
          yield :source_break, " "
          yield :source_location, "# #{location}"
        end
      end
    end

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
      yield :arguments_start, "("

      args = method.args
      splat_index = method.splat_index
      args.each_with_index do |arg, index|
        if index > 0
          yield :punctuation, ","
          yield :argument_break, " "
        end
        yield :punctuation, "*" if splat_index && index == splat_index
        each(arg) { |kind, text| yield kind, text }
      end
      if double_splat = method.double_splat
        unless args.empty?
          yield :punctuation, ","
          yield :argument_break, " "
        end
        yield :punctuation, "**"
        each(double_splat) { |kind, text| yield kind, text }
      end
      if block_arg = method.block_arg
        unless args.empty? && method.double_splat.nil?
          yield :punctuation, ","
          yield :argument_break, " "
        end
        yield :punctuation, "&"
        each(block_arg) { |kind, text| yield kind, text }
      elsif method.accepts_block?
        unless args.empty? && method.double_splat.nil?
          yield :punctuation, ","
          yield :argument_break, " "
        end
        yield :punctuation, "&"
      end
      yield :arguments_end, ")"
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
      name = arg.internal_name == arg.name ? arg.name : ::Symbol.quote_for_named_argument(arg.name)
      yield :argument_name, name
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
