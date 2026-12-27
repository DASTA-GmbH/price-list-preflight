require "csv"

# Prepare CSV inputs for a [price comparison](https://www.dasta-gmbh.de/en/insights/price-list-compare/).
# Use `PriceListPreflight.prepare` with two open files. The inputs stay unchanged.
module PriceListPreflight
  VERSION = "0.1.0"

  # Invalid input. The message names the list and the physical line when known.
  class Invalid < Exception
  end

  private COLUMNS = {"sku", "item", "unit", "price_eur"}
  private ALIASES = {"artikelnummer" => "sku", "bezeichnung" => "item",
                     "preiseinheit" => "unit", "preis_eur" => "price_eur"}

  # One row per physical line, even in discarded columns. This also keeps error
  # locations independent of how a spreadsheet application counts records.
  private def self.fields(line : String, separator : Char, at : String) : Array(String)
    unless line.valid_encoding? && !line.matches?(/[\p{Cc}\p{Zl}\p{Zp}\x{FEFF}]/)
      raise Invalid.new("#{at}: expected UTF-8 text without control characters")
    end
    CSV.parse(line, separator: separator).first?.try(&.map(&.strip)) ||
      raise Invalid.new("#{at}: empty line")
  rescue CSV::MalformedCSVError
    raise Invalid.new("#{at}: malformed CSV or multiline field")
  end

  private def self.price(value : String, at : String) : String
    unless value.matches?(/\A[0-9]{1,8}([.,][0-9]{1,2})?\z/)
      raise Invalid.new("#{at}: expected a nonnegative EUR amount with up to 8 integer and 2 decimal digits")
    end
    whole, _, fraction = value.tr(",", ".").partition('.')
    "#{whole.to_i}.#{fraction.ljust(2, '0')}"
  end

  private def self.convert(input : IO, label : String, units : Hash(String, String), previous : Bool) : String
    header = input.gets || raise Invalid.new("#{label}: missing header")
    header = header.lchop('\uFEFF')
    comma, semi = header.includes?(','), header.includes?(';')
    raise Invalid.new("#{label} line 1: use either comma or semicolon in header") if comma == semi
    separator = comma ? ',' : ';'
    names = fields(header, separator, "#{label} line 1").map do |field|
      name = field.downcase
      ALIASES.fetch(name, name)
    end
    if names.includes?("") || names.uniq.size != names.size
      raise Invalid.new("#{label} line 1: blank or duplicate column")
    end
    indices = COLUMNS.map do |name|
      names.index(name) || raise Invalid.new("#{label} line 1: missing #{name}")
    end
    seen = Hash(String, Int32).new
    CSV.build do |csv|
      csv.row(COLUMNS)
      input.each_line.with_index(2) do |line, number|
        at = "#{label} line #{number}"
        row = fields(line, separator, at)
        raise Invalid.new("#{at}: wrong column count") unless row.size == names.size
        sku, item, unit, amount = indices.map { |i| row[i] }
        if sku.empty? || item.empty? || unit.empty?
          raise Invalid.new("#{at}: empty sku, item or unit")
        end
        if original = seen[sku]?
          raise Invalid.new("#{at}: duplicate sku from line #{original}")
        end
        seen[sku] = number
        if previous
          units[sku] = unit
        elsif (old = units[sku]?) && old != unit
          raise Invalid.new("#{at}: unit differs from before for this sku")
        end
        csv.row(sku, item, unit, price(amount, at))
      end
      raise Invalid.new("#{label}: no data rows") if seen.empty?
    end
  end

  # Returns a named tuple of CSV strings with only sku, item, unit and price_eur.
  # Raises `Invalid` before returning either result if a check fails.
  #
  # ```
  # header = "sku,item,unit,price_eur\n"
  # a = IO::Memory.new(header + "0012,Filter A,1,12.5\n")
  # b = IO::Memory.new(header + "0012,Filter A,1,13.50\n")
  # PriceListPreflight.prepare(a, b)[:before].includes?("12.50") # => true
  # ```
  def self.prepare(before : IO, after : IO) : NamedTuple(before: String, after: String)
    units = Hash(String, String).new
    {before: convert(before, "before", units, true),
     after:  convert(after, "after", units, false)}
  end
end
