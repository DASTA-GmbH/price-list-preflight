# DASTA Price List Preflight

Turn two supplier CSV files into comparable EUR price lists before producing a purchasing report. A price of €12.50 for one filter and €125 for ten filters can describe the same offer. This tool stops when the price basis changes so you can check the supplier's terms first.

See the [English report walkthrough](https://www.dasta-gmbh.de/en/insights/price-list-compare/) or the [deutsche Anleitung zum Preisvergleich](https://www.dasta-gmbh.de/wissen/preislisten-vergleichen/) for the next step.

## Try the two sample lists

With Crystal 1.18 or later in the 1.x series and Shards installed, run these commands from the project root. There are no external shard dependencies.

```sh
shards build
bin/price-list-preflight examples/before.csv examples/after.csv ready
cat ready/before.csv
```

The first supplier uses semicolons and a decimal comma. The second uses commas, a decimal point and a different column order. The new directory contains before.csv and after.csv. The first file reads as follows.

```csv
sku,item,unit,price_eur
0012,Filter A,1,12.50
12,"Dichtung, universell",10,4.20
77,Mutter M6,100,3.00
```

The second file lists 0012 at €13.50, keeps 12 at €4.20 per ten, adds 0301 and omits 77. Neither the internal notes nor the cost column is copied. Change the unit of 0012 in a copy of the second input from 1 to 10 to see the check stop at line 3.

For a PDF, copy both output files into the template directory of a fresh [DASTA Price List Compare checkout](https://github.com/DASTA-GmbH/price-list-compare/tree/v0.1.0), replacing its sample files. From that checkout run `typst compile --root . local.typ report.pdf` with Typst 0.15 or later. The preflight tool itself needs no Typst installation.

## Input and output

Supply two UTF-8 files with headers and at least one data row each. A leading UTF-8 BOM is allowed. Use either commas or semicolons per file. Use only one kind of separator in the header, even inside quotes. Place each record on one line. Quote fields containing a separator and double any embedded quotes. Control characters, multiline fields, empty lines and rows of the wrong width fail validation.

| Output | Accepted input headings | Meaning |
| --- | --- | --- |
| sku | sku, Artikelnummer | Unique case-sensitive text. Leading zeros matter. |
| item | item, Bezeichnung | Display name. Renaming is allowed. |
| unit | unit, Preiseinheit | Same text on both sides for each shared SKU. |
| price_eur | price_eur, Preis_EUR | Nonnegative EUR amount per pricing unit. |

Headings ignore case. Field boundaries are trimmed. Use nonempty, unique headings even for extra columns. Each required column must occur exactly once and contain a value in every row. Additional columns are discarded. Use up to eight digits before the decimal mark and up to two after it. Quote decimal commas in comma-separated files. No thousands separators, currency symbols, implicit rounding or unit conversion.

Pass two file paths and a **new** directory name. Its parent must exist. The program validates both lists before creating the directory and refuses to reuse an existing one. Exit codes are 0 for success, 1 for invalid input or an I/O failure and 2 for incorrect arguments. Discard incomplete files after a write error. Input order is retained within each file.

## Use from Crystal

Add the following dependency to shard.yml and run `shards install`.

```yaml
dependencies:
  price_list_preflight:
    github: DASTA-GmbH/price-list-preflight
    version: 0.1.0
```

```crystal
require "price_list_preflight"

File.open("before.csv") do |a|
  File.open("after.csv") do |b|
    result = PriceListPreflight.prepare(a, b)
    puts result[:after]
  end
end
```

The method returns both CSV strings or raises `PriceListPreflight::Invalid` for invalid input. It holds the results and SKU indexes in memory. Run `crystal spec` for the tests and `crystal docs` for local API documentation.

## Before sharing

The tool runs locally. It cannot determine which rows a customer may see. Review every row and the four retained fields, including any notes typed into item names. Confirm matching tax, currency, discount and unit conventions yourself. The output is intended for the Typst report. Import as text in spreadsheets to avoid evaluating formulas or losing leading zeros.

MIT-0 license. All examples are synthetic.
