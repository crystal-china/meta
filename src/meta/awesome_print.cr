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
