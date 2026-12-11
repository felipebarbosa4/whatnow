"""Derive exact tradable or vendor-backed recipes from the reviewed Forever 71346 CSV export."""

import argparse
import csv
import json
from collections import defaultdict
from pathlib import Path

BUILD = "1.60.1.71346"
SKILL_LINES = {129: 2942, 164: 2938, 165: 2945, 171: 2937, 185: 2939, 197: 2948, 202: 2941, 333: 2940}


def read(folder, table):
    with (folder / (table + ".csv")).open(encoding="utf-8-sig", newline="") as source:
        yield from csv.DictReader(source)


def extract(folder, vendor_patterns):
    patterns = {int(row["ID"]) for row in read(folder, "Item") if row["ClassID"] == "9"}
    items = {int(row["ID"]): row for row in read(folder, "ItemSparse")}
    learning_effects = {int(row["ID"]): int(row["SpellID"]) for row in read(folder, "ItemEffect")
                        if row["TriggerType"] == "6"}
    spells = defaultdict(set)
    for row in read(folder, "ItemXItemEffect"):
        item, effect = int(row["ItemID"]), int(row["ItemEffectID"])
        if item in patterns and effect in learning_effects:
            spells[item].add(learning_effects[effect])

    abilities = defaultdict(list)
    for row in read(folder, "SkillLineAbility"):
        profession = int(row["SkillLine"])
        if SKILL_LINES.get(profession) == int(row["SkillupSkillLineID"]):
            abilities[(profession, int(row["Spell"]))].append(row)

    effects = defaultdict(list)
    for row in read(folder, "SpellEffect"):
        if row["DifficultyID"] == "0":
            effects[int(row["SpellID"])].append(row)

    rows = []
    for pattern, teaching in spells.items():
        info = items.get(pattern)
        if info is None:
            continue
        bonding = int(info["Bonding"])
        vendor_bound = bonding == 1 and pattern in vendor_patterns
        if len(teaching) != 1 or (bonding != 0 and not vendor_bound):
            continue
        if any(int(info[key]) for key in ("RequiredAbility", "MinFactionID", "MinReputation")):
            continue
        if int(info["RequiredLevel"]) > 60 or int(info["AllowableClass"]) not in (-1, 0):
            continue
        profession, recipe = int(info["RequiredSkill"]), next(iter(teaching))
        rules = abilities[(profession, recipe)]
        creation = effects[recipe]
        if len(rules) != 1 or len(creation) != 1 or creation[0]["Effect"] != "24":
            continue
        rank = int(info["RequiredSkillRank"])
        yellow = int(rules[0]["TrivialSkillLineRankLow"])
        gray = int(rules[0]["TrivialSkillLineRankHigh"])
        if not 0 < rank < 300 or not rank <= yellow <= gray:
            continue
        if any(int(rules[0][key]) for key in ("ClassMask", "RaceMasks_0", "RaceMasks_1")):
            continue
        output = int(creation[0]["EffectItemType"])
        if output not in items or items[output]["Bonding"] not in ("0", "2"):
            continue
        rows.append((profession, recipe, pattern, output, rank, yellow, gray, bonding == 0))
    return sorted(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path, help=f"Directory containing the {BUILD} CSV exports")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    catalog = Path(__file__).resolve().parents[1] / "catalog" / "runtime.json"
    pack = json.loads(catalog.read_text(encoding="utf-8"))
    vendor_patterns = {item for seller in pack["patternSuppliers"]["suppliers"] for item in seller["items"]}
    vendor_patterns.update(stage["pattern"] for stage in pack["leatherworkingSkill"]["stages"] if stage.get("vendors"))
    vendor_patterns.add(pack["professionChoices"]["cooking"]["artisanPattern"]["item"])
    rows = extract(args.csv, vendor_patterns)
    metadata = {"build": BUILD, "columns": ["profession", "recipe", "pattern", "output",
                                             "rank", "yellow", "gray", "tradable"]}
    header = json.dumps(metadata, indent=2)[:-2]
    body = ",\n".join("    " + json.dumps(row) for row in rows)
    args.output.write_bytes((header + ',\n  "rows": [\n' + body + '\n  ]\n}\n').encode())
    print(f"{len(rows)} recipe items from {BUILD}")


if __name__ == "__main__":
    main()
