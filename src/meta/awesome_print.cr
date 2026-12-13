module Crystal::Meta
  # :nodoc:
  class SignatureFormatter < AwesomePrint::Formatters::BaseFormatter
    def format(value : Method | Arg | MethodWithSource) : String
      return value.to_s unless inspector.colorize?

      String.build do |io|
        SignatureParts.each(value) { |kind, text| io << format_part(kind, text) }
      end
    end

    private def format_part(kind : Symbol, text : String) : String
      return text if text.empty?

      case kind
      when :type_expression, :default_expression
        AwesomePrint.highlight_fragment(text, inspector)
      when :keyword
        colorize(text, :keyword)
      when :method_name
        colorize(text, :symbol)
      when :argument_name
        colorize(text, :variable)
      when :type_variable
        colorize(text, :class)
      when :punctuation
        colorize(text, :hash)
      when :source_location
        colorize(text, :gray)
      else
        text
      end
    end
  end
end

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
  def format(value : Crystal::Meta::MethodWithSource) : String
    if inspector.raw
      format(value.method)
    else
      Crystal::Meta::SignatureFormatter.new(inspector).format(value)
    end
  end

  def format(value : Crystal::Meta::Method) : String
    if inspector.raw
      AwesomePrint::Formatters::StructFormatter.new(value, inspector).format
    else
      Crystal::Meta::SignatureFormatter.new(inspector).format(value)
    end
  end

  def format(value : Crystal::Meta::Arg) : String
    if inspector.raw
      AwesomePrint::Formatters::StructFormatter.new(value, inspector).format
    else
      Crystal::Meta::SignatureFormatter.new(inspector).format(value)
    end
  end

  def format(value : Crystal::Meta::Type) : String
    value.__meta_awesome_print(inspector)
  end
end
