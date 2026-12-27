require "spec"
require "../src/price_list_preflight"

private HEADER = "sku,item,unit,price_eur\n"
private GOOD   = HEADER + "0012,Filter A,1,12.50\n"

private def prepare(first = GOOD, second = GOOD)
  PriceListPreflight.prepare(IO::Memory.new(first), IO::Memory.new(second))
end

describe PriceListPreflight do
  it "preserves leading zeros, order and distinct SKUs and drops internal columns" do
    pair = prepare(File.read("examples/before.csv"), File.read("examples/after.csv"))
    pair[:before].should eq(HEADER + "0012,Filter A,1,12.50\n12,\"Dichtung, universell\",10,4.20\n77,Mutter M6,100,3.00\n")
    pair[:after].should eq(HEADER + "12,\"Dichtung, universell\",10,4.20\n0012,Filter A,1,13.50\n0301,LED 24 V,10,8.00\n")
  end

  it "accepts a BOM, CRLF, escaped quotes, reordered headers and quoted decimal comma" do
    input = "\uFEFFUNIT,sku,item,Preis_EUR\r\n1, 0012 ,\"Größe \"\"S\"\"\",\"0,1\"\r\n"
    prepare(input)[:before].should eq(HEADER + "0012,\"Größe \"\"S\"\"\",1,0.10\n")
  end

  it "keeps letter case, zero, and the maximum amount without rounding" do
    result = prepare(HEADER + "a,x,1,0000\nA,x,2,99999999.99")
    result[:before].should eq(HEADER + "a,x,1,0.00\nA,x,2,99999999.99\n")
  end

  it "compares units by SKU across reordered rows" do
    expect_raises(PriceListPreflight::Invalid, /after line 3: unit differs/) do
      prepare(GOOD, HEADER + "X,Y,1,9\n0012,Filter A,10,125")
    end
  end

  it "reports both lines of a duplicate without disclosing the row" do
    expect_raises(PriceListPreflight::Invalid, /before line 3: duplicate sku from line 2/) do
      prepare(GOOD + " 0012 ,secret,1,99")
    end
    expect_raises(PriceListPreflight::Invalid, /after line 3/) { prepare(GOOD, GOOD + "0012,B,1,1") }
  end

  ["", "-1", "1.000", "1,000", "1e2", "100000000", "12 EUR", "1,25.0", "NaN"].each do |price|
    it "rejects price #{price.inspect}" do
      expect_raises(PriceListPreflight::Invalid, /before line 2/) do
        prepare("sku;item;unit;price_eur\nA;B;1;#{price}")
      end
    end
  end

  ["", HEADER, "sku;item;unit;price\nA;B;1;1", "sku,artikelnummer,item,unit,price_eur\na,a,x,1,2",
   "sku,item,unit,price_eur,\na,x,1,2,x", GOOD + "\n", HEADER + "A,x,1", HEADER + "A,x,1,1,2",
   HEADER + "A, ,1,3", HEADER + ",x,1,3", HEADER + "A,B,,1", HEADER + "A,\"oops,1,3",
   HEADER + "A,ö\t,1,1", HEADER + "A,B,1,2\0secret", HEADER + "A,\"two\nlines\",1,2",
   HEADER + "A,\xFF,1,1"].each_with_index do |input, i|
    it "rejects malformed or incomplete list #{i + 1}" do
      expect_raises(PriceListPreflight::Invalid) { prepare(input) }
    end
  end
end
