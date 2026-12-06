"""Filter the Open Food Facts CSV dump (en.openfoodfacts.org.products.csv.gz) to Turkey-sold
products with usable per-100 g nutrition. Usage: python extract.py <dump.csv.gz> <out.jsonl>
Data (c) Open Food Facts contributors, ODbL 1.0."""
import csv, gzip, json, sys

csv.field_size_limit(1 << 30)
COLS = {"code": "code", "product_name": "name", "brands": "brands", "countries_tags": "countries",
        "serving_size": "serving", "serving_quantity": "servingG", "energy-kcal_100g": "kcal",
        "proteins_100g": "p", "carbohydrates_100g": "c", "fat_100g": "f", "fiber_100g": "fiber"}

def num(s):
    try:
        return float(s)
    except (TypeError, ValueError):
        return None

def main(src, dst):
    total = kept = 0
    with gzip.open(src, "rt", encoding="utf-8", newline="") as fh, open(dst, "w", encoding="utf-8") as out:
        rd = csv.reader(fh, delimiter="\t")
        head = next(rd)
        idx = {name: head.index(col) for col, name in COLS.items()}
        for row in rd:
            total += 1
            try:
                if "en:turkey" not in row[idx["countries"]].split(","):
                    continue
            except IndexError:
                continue
            rec = {k: row[i] if i < len(row) else "" for k, i in idx.items()}
            kcal, p, c, f = (num(rec[k]) for k in ("kcal", "p", "c", "f"))
            name = rec["name"].strip()
            if not name or kcal is None or not (0 <= kcal <= 900):
                continue
            kept += 1
            out.write(json.dumps({
                "code": rec["code"], "name": name, "brand": rec["brands"].split(",")[0].strip(),
                "kcal": kcal, "p": p, "c": c, "f": f, "fiber": num(rec["fiber"]),
                "serving": rec["serving"], "servingG": num(rec["servingG"]),
            }, ensure_ascii=False) + "\n")
    print(f"rows {total}, turkey with kcal {kept}")

main(sys.argv[1], sys.argv[2])
