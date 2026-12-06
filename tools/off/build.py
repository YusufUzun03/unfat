"""Turn extract.py output into ios/UnFat/Resources/seed/foods_branded.json (SeedFood format).
Usage: python build.py <tr.jsonl> <foods_branded.json>
Data (c) Open Food Facts contributors, ODbL 1.0 (https://opendatacommons.org/licenses/odbl/1-0/)."""
import json, re, sys

def clean(s):
    return re.sub(r"\s+", " ", s or "").strip()

def display_name(brand, name):
    if not brand or name.lower().startswith(brand.lower()):
        return name
    return f"{brand} {name}"

def consistent(r):
    return abs(4 * r["p"] + 4 * r["c"] + 9 * r["f"] - r["kcal"]) <= max(40, 0.35 * r["kcal"])

def main(src, dst):
    seen, foods = set(), []
    for line in open(src, encoding="utf-8"):
        r = json.loads(line)
        code, name, brand = clean(r["code"]), clean(r["name"]), clean(r["brand"])
        if not code.isdigit() or code in seen or len(name) < 2 or None in (r["p"], r["c"], r["f"]) or not consistent(r):
            continue
        seen.add(code)
        per = {"kcal": round(r["kcal"]), "protein": round(r["p"], 1), "carbs": round(r["c"], 1), "fat": round(r["f"], 1)}
        if r["fiber"] is not None:
            per["fiber"] = round(r["fiber"], 1)
        food = {"id": code, "name": display_name(brand, name), "per100g": per, "source": "off"}
        grams = r["servingG"]
        if grams and 0 < grams <= 1000:
            food["servings"] = [{"label": "porsiyon", "grams": round(grams, 1)}]
        foods.append(food)
    foods.sort(key=lambda f: f["id"])
    with open(dst, "w", encoding="utf-8") as out:
        json.dump({"version": 1, "foods": foods}, out, ensure_ascii=False, separators=(",", ":"))
    print(f"{len(foods)} branded foods")

main(sys.argv[1], sys.argv[2])
