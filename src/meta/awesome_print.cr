module Meta
  # :nodoc:
  class SignatureFormatter < AwesomePrint::Formatters::BaseFormatter
    def format(value : Method | Arg | MethodWithSource) : String
      if value.is_a?(Arg) || !inspector.multiline || inspector.width.nil?
        return format_flat(value)
      end

      parts = [] of {Symbol, String}
      SignatureParts.each(value) { |kind, text| parts << {kind, text} }
      opening = parts.index { |kind, _| kind == :arguments_start }.not_nil!
      closing = parts.index { |kind, _| kind == :arguments_end }.not_nil!
      source = parts.index { |kind, _| kind == :source_break } || parts.size

      AwesomePrint.layout(inspector) do |layout|
        layout.group do
          # A source location can wrap while a fitting signature stays flat.
          layout.group do
            write_parts(layout, parts, 0, opening + 1)
            if closing > opening + 1
              layout.nest do
                layout.breakable("")
                write_parts(layout, parts, opening + 1, closing)
              end
              layout.breakable("")
            end
            write_parts(layout, parts, closing, source)
          end
          if source < parts.size
            layout.breakable
            write_parts(layout, parts, source + 1, parts.size)
          end
        end
      end
    end

    private def format_flat(value) : String
      return value.to_s unless inspector.colorize?

      String.build do |io|
        SignatureParts.each(value) { |kind, text| io << format_part(kind, text) }
      end
    end

    private def write_parts(layout, parts, first : Int32, last : Int32) : Nil
      (first...last).each do |index|
        kind, text = parts[index]
        if kind == :argument_break
          layout.breakable(text)
        else
          layout.text(format_part(kind, text))
        end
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
      when :punctuation, :arguments_start, :arguments_end
        colorize(text, :hash)
      when :source_location
        colorize(text, :gray)
      else
        text
      end
    end
  end
end

struct Meta::Type(T)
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
  def format(value : Meta::PrintableMethodArray) : String
    if value.empty?
      AwesomePrint::Formatters::ArrayFormatter.new(value, inspector).format
    else
      AwesomePrint::Formatters::HashFormatter.new(Meta::MethodDisplay.groups(value), inspector).format
    end
  end

  def write(value : Meta::PrintableMethodArray, io : IO) : Nil
    io << format(value)
  end

  def format(value : Meta::MethodDisplay::Group) : String
    AwesomePrint::Formatters::ArrayFormatter.new(value.entries, inspector).format
  end

  def format(value : Meta::MethodWithSource) : String
    if inspector.raw
      format(value.method)
    else
      Meta::SignatureFormatter.new(inspector).format(value)
    end
  end

  def format(value : Meta::Method) : String
    if inspector.raw
      AwesomePrint::Formatters::StructFormatter.new(value, inspector).format
    else
      Meta::SignatureFormatter.new(inspector).format(value)
    end
  end

  def format(value : Meta::Arg) : String
    if inspector.raw
      AwesomePrint::Formatters::StructFormatter.new(value, inspector).format
    else
      Meta::SignatureFormatter.new(inspector).format(value)
    end
  end

  def format(value : Meta::Type) : String
    value.__meta_awesome_print(inspector)
  end
end
