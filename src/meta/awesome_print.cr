class AwesomePrint::Formatter
  def format(value : Crystal::Meta::Type) : String
    if inspector.raw
      AwesomePrint::Formatters::StructFormatter.new(value, inspector).format
    else
      AwesomePrint::Formatters::ClassFormatter.new(value.type, inspector).format
    end
  end
end
