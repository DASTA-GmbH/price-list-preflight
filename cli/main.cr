require "../src/price_list_preflight"

usage = "Usage: price-list-preflight BEFORE.csv AFTER.csv NEW_DIRECTORY"
if ARGV == ["--help"]
  puts usage
  exit
end
if ARGV == ["--version"]
  puts PriceListPreflight::VERSION
  exit
end
unless ARGV.size == 3
  STDERR.puts usage
  exit 2
end

begin
  result = File.open(ARGV[0]) do |before|
    File.open(ARGV[1]) { |after| PriceListPreflight.prepare(before, after) }
  end
  output = ARGV[2]
  Dir.mkdir(output, 0o700)
  begin
    result.each do |name, contents|
      File.write(File.join(output, "#{name}.csv"), contents)
    end
  rescue ex : IO::Error
    STDERR.puts "Write failed. Discard the incomplete directory."
    raise ex
  end
  puts "Prepared before.csv and after.csv in #{output}"
rescue ex : PriceListPreflight::Invalid | IO::Error
  STDERR.puts ex.message
  exit 1
end
