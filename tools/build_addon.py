#!/usr/bin/env python3
"""Compile reviewed data into the WhatNow Lua pack and build its installable ZIP."""

import argparse
import datetime as dt
import hashlib
import json
import re
import tempfile
from pathlib import Path, PurePosixPath
from zipfile import ZIP_STORED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "addon" / "WhatNow"
PACK = ROOT / "catalog" / "runtime.json"
GENERATED = "Data/Pack.lua"
MANIFEST = "Package.json"


def lua(value):
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return json.dumps(value, allow_nan=False)
    if isinstance(value, str):
        literal = []
        for char in value:
            if char in ('"', "\\"):
                literal.append("\\" + char)
            elif ord(char) < 32 or ord(char) == 127:
                literal.append(f"\\{ord(char):03d}")
            else:
                literal.append(char)
        return '"' + "".join(literal) + '"'
    if isinstance(value, list):
        return "{" + ", ".join(map(lua, value)) + "}"
    fields = (f"[{lua(key)}] = {lua(item)}" for key, item in sorted(value.items()))
    return "{\n" + ",\n".join(fields) + "\n}"


def compile_pack(interface):
    pack = json.loads(PACK.read_text(encoding="utf-8"))
    if pack["contract"] != 1 or pack["edition"] != "Forever" or pack["interface"] != interface:
        raise ValueError("Pack and TOC do not support the same client contract.")
    if not re.fullmatch(r"forever-[0-9.]+", pack["revision"]) or not pack["builds"]:
        raise ValueError("Pack revision and build coverage are required.")
    if any(type(build) is not int or build <= 0 for build in pack["builds"]):
        raise ValueError("Invalid client build.")
    if not pack["coverage"] or not pack["sources"] or not pack["classes"]:
        raise ValueError("Coverage, classes and provenance are required.")
    for source in pack["sources"]:
        dt.date.fromisoformat(source["reviewed"])
        if not source["url"].startswith("https://") or not source["scope"] or not source["reuse"]:
            raise ValueError("Each source needs a URL, review date, scope and reuse boundary.")
    seen = set()
    chain_ids = set()
    urls = {source["url"] for source in pack["sources"]}
    recall = pack["astralRecall"]
    if (type(recall["spell"]) is not int or recall["spell"] <= 0
            or recall["class"] not in pack["classes"] or recall["source"] not in urls):
        raise ValueError("The return spell needs a sourced identifier and class scope.")
    if type(pack["tradeCurrency"]) is not int or pack["tradeCurrency"] <= 0:
        raise ValueError("Trade guidance needs the scoped currency identifier.")
    for chain in pack["questChains"]:
        level = chain["minimumLevel"]
        stages = chain["stages"]
        if (chain["id"] in chain_ids or chain["source"] not in urls or type(level) is not int or level < 1
                or not chain["factions"] or set(chain["factions"]) - {"Alliance", "Horde"} or len(stages) < 2):
            raise ValueError("A quest chain needs sourced identifiers and applicability.")
        chain_ids.add(chain["id"])
        if "rewardItem" in chain and (type(chain["rewardItem"]) is not int or chain["rewardItem"] <= 0
                or not chain.get("title") or not chain.get("rewardName") or len(stages[-1]["quests"]) != 1):
            raise ValueError(f"Invalid reward boundary for chain {chain['id']}.")
        if "reputation" in chain and (type(chain["reputation"]) is not int or chain["reputation"] <= 0
                or "rewardItem" in chain or not chain.get("title") or not chain.get("zone") or len(chain["factions"]) != 1):
            raise ValueError(f"Invalid faction scope for chain {chain['id']}.")
        for stage in stages:
            quests = stage["quests"]
            if (not quests or type(stage.get("any", False)) is not bool or (stage.get("any") and len(quests) < 2)
                    or ("rewardItem" not in chain and len(quests) != 1)):
                raise ValueError(f"Invalid quest stage in chain {chain['id']}.")
            for quest in quests:
                quest_id = quest["id"]
                minimum = quest.get("minimumLevel", level)
                if (type(quest_id) is not int or quest_id <= 0 or quest_id in seen or type(minimum) is not int
                        or minimum < level or quest.get("group") not in (None, "group", "dungeon", "escort")
                        or ("activity" in quest and ("reputation" not in chain or quest["activity"] not in {"crates", "writs"}
                            or type(quest.get("objectiveCount")) is not int or quest["objectiveCount"] <= 0))
                        or ("startItem" in quest and (type(quest["startItem"]) is not int or quest["startItem"] <= 0
                            or not quest.get("startName")))
                        or any(not isinstance(quest[key], str) or not quest[key].strip()
                               for key in ("pickup", "objectives", "handIn", "tip") if key in quest)):
                    raise ValueError(f"Invalid or duplicate quest {quest_id} in chain {chain['id']}.")
                seen.add(quest_id)
    if any(type(quest) is not int or quest <= 0 or quest in seen for quest in pack["weeklyDungeonQuests"]):
        raise ValueError("A weekly quest has an invalid or incompatible identity.")
    linen = pack["linen"]
    if type(linen["item"]) is not int or linen["item"] <= 0 or not linen["areas"]:
        raise ValueError("Linen sources need a scoped item identity.")
    area_ids = set()
    for area in linen["areas"]:
        if (not re.fullmatch(r"farm:linen(?::[a-z-]+)?", area["id"]) or area["id"] in area_ids
                or area["source"] not in urls or area["faction"] not in {"Alliance", "Horde"}
                or type(area["minimumLevel"]) is not int or area["minimumLevel"] < 1
                or any(not isinstance(area[key], str) or not area[key].strip()
                       for key in ("zone", "destination", "targets"))):
            raise ValueError("A linen area needs sourced targets and applicability.")
        area_ids.add(area["id"])
    outputs = set()
    recipe_ids = set()
    for recipe in pack["recipes"]:
        if (recipe["source"] not in urls or recipe["id"] in recipe_ids or recipe["output"] in outputs
                or str(recipe["output"]) in recipe["inputs"] or not recipe["inputs"]
                or any(not item.isdecimal() or int(item) <= 0 or type(count) is not int or count <= 0
                       for item, count in recipe["inputs"].items())):
            raise ValueError(f"Invalid provenance or material chain for recipe {recipe['id']}.")
        outputs.add(recipe["output"])
        recipe_ids.add(recipe["id"])
    for bag in pack["bagOptions"]:
        if (bag["source"] not in urls or not 0 < bag["slots"] <= 100
                or ("quest" in bag and bag["quest"] not in seen)
                or ("recipe" in bag and bag["recipe"] not in recipe_ids)):
            raise ValueError(f"Unbound bag option {bag['item']}.")
    producers = {recipe["output"]: recipe["inputs"] for recipe in pack["recipes"]}

    def visit(item, path):
        if item in path:
            raise ValueError("Recipe dependency cycle.")
        for ingredient in producers.get(item, {}):
            visit(int(ingredient), path | {item})

    for item in producers:
        visit(item, set())
    canonical = json.dumps(pack, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()
    pack["sha256"] = hashlib.sha256(canonical).hexdigest()
    compiled = ("-- Generated by tools/build_addon.py\nlocal _, app = ...\napp.Pack = " + lua(pack) + "\n").encode()
    return compiled, pack


def package(folder):
    toc = (ADDON / "WhatNow.toc").read_text(encoding="utf-8")
    version = re.search(r"^## Version: ([0-9][0-9A-Za-z.-]+)$", toc, re.MULTILINE).group(1)
    interface = int(re.search(r"^## Interface: ([0-9]+)$", toc, re.MULTILINE).group(1))
    entries = {"WhatNow.toc": toc.encode()}
    for name in (line.strip() for line in toc.splitlines()):
        if not name or name.startswith("#"):
            continue
        path = PurePosixPath(name)
        if not re.fullmatch(r"(?:[A-Za-z]+/)*[A-Za-z]+\.lua", name) or name in entries:
            raise ValueError(f"Unexpected TOC entry {name}")
        if name == GENERATED:
            entries[name], pack = compile_pack(interface)
        else:
            entries[name] = (ADDON / path).read_text(encoding="utf-8").encode()
    if list(entries)[1:2] != [GENERATED]:
        raise ValueError("Generated pack must load before the Lua runtime.")
    manifest = {
        "addon_version": version,
        "interface": interface,
        "character_save_schema": 1,
        "domain_save_schema": 1,
        "pack": pack,
        "files": {name: hashlib.sha256(data).hexdigest() for name, data in sorted(entries.items())},
    }
    entries[MANIFEST] = (json.dumps(manifest, indent=2, ensure_ascii=False, sort_keys=True) + "\n").encode()
    folder.mkdir(parents=True, exist_ok=True)
    output = folder / f"WhatNow-{version}.zip"
    with tempfile.TemporaryDirectory(dir=folder) as stage:
        temporary = Path(stage) / output.name
        with ZipFile(temporary, "w", compression=ZIP_STORED) as archive:
            for name, data in sorted(entries.items()):
                info = ZipInfo("WhatNow/" + name, date_time=(1980, 1, 1, 0, 0, 0))
                info.create_system = 3
                info.external_attr = 0o100644 << 16
                archive.writestr(info, data)
        temporary.replace(output)
    return output


def verify(path):
    with ZipFile(path) as archive:
        manifest = json.loads(archive.read(f"WhatNow/{MANIFEST}"))
        files = manifest["files"]
        expected = {f"WhatNow/{name}" for name in [*files, MANIFEST]}
        actual = archive.namelist()
        if len(actual) != len(expected) or set(actual) != expected or archive.testzip() is not None:
            raise ValueError("Package entries or ZIP checksums are invalid.")
        toc = archive.read("WhatNow/WhatNow.toc").decode()
        load_order = [line.strip() for line in toc.splitlines() if line.strip() and not line.startswith("#")]
        if not load_order or load_order[0] != GENERATED or set(load_order) | {"WhatNow.toc"} != set(files):
            raise ValueError("The package manifest does not match the addon TOC.")
        for name, digest in files.items():
            if hashlib.sha256(archive.read(f"WhatNow/{name}")).hexdigest() != digest:
                raise ValueError(f"Package file checksum mismatch {name}")
        return manifest


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "build")
    parser.add_argument("--verify", type=Path, metavar="ZIP")
    arguments = parser.parse_args()
    result = arguments.verify or package(arguments.output)
    verify(result)
    print(f"{hashlib.sha256(result.read_bytes()).hexdigest()}  {result}")
