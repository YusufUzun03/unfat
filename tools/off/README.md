# Open Food Facts Turkey bundle

Builds `ios/UnFat/Resources/seed/foods_branded.json`: packaged products sold in Turkey, searched
offline by brand and product name. Data (c) Open Food Facts contributors, licensed under the
ODbL 1.0 (https://opendatacommons.org/licenses/odbl/1-0/); contents under DbCL 1.0. This
derived database is published here under the same license, as ODbL requires.

```
curl -L -o off.csv.gz https://openfoodfacts-ds.s3.eu-west-3.amazonaws.com/en.openfoodfacts.org.products.csv.gz
python -I tools/off/extract.py off.csv.gz tr.jsonl      # Turkey-sold products with kcal per 100 g
python -I tools/off/build.py tr.jsonl ios/UnFat/Resources/seed/foods_branded.json
```

`build.py` keeps numeric barcodes, drops duplicates, rows without protein/carbs/fat and rows whose
kcal differs from 4P+4C+9F by more than max(40, 35 percent). Last build (2026-12-06 dump): 5,076 products, ~870 KB.
The raw dump (1.5 GB) is not committed.
