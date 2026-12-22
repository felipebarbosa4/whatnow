#!/usr/bin/env python3
"""Compile reviewed data into the WhatNow Lua pack and build its installable ZIP."""

import argparse
import datetime as dt
import hashlib
import json
import math
import re
import tempfile
from difflib import unified_diff
from pathlib import Path, PurePosixPath
from zipfile import ZIP_STORED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "addon" / "WhatNow"
PACK = ROOT / "catalog" / "runtime.json"
GENERATED = "Data/Pack.lua"
PACK_SEAL = "Data/PackSeal.lua"
PACK_GUARD = "Core/PackGuard.lua"
PACK_STARTUP = [GENERATED, PACK_SEAL, PACK_GUARD]
RELEASE_PLACEHOLDER = b'local plannerRelease = "@WHATNOW_RELEASE@"\n'
RUNTIME_GUARD = b"if not select(2, ...).PackReady then return end\n"
MANIFEST = "Package.json"
PACK_REVISION = r"forever-[0-9]+(?:\.[0-9]+)*"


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


def pack_digest(pack):
    source = {name: value for name, value in pack.items() if name != "sha256"}
    canonical = json.dumps(source, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()
    return hashlib.sha256(canonical).hexdigest()


def timing_digest(pack, added_creatures=(), added_builds=(), added_encounters=()):
    metadata = {"revision", "predecessor", "timingPredecessor", "sha256", "coverage", "sources"}
    inputs = {name: value for name, value in pack.items() if name not in metadata}
    # Reconstruct the predecessor for comparison. Runtime samples still have
    # to match the actual client build, even on an unchanged interface.
    if added_builds:
        inputs["builds"] = [build for build in pack["builds"] if build not in added_builds]
    dungeon = {name: value for name, value in pack["dungeonTiming"].items() if name != "sources"}
    dungeon["creatures"] = [row for row in dungeon.get("creatures", []) if row["creature"] not in added_creatures]
    if added_encounters:
        dungeon["encounters"] = [row for row in dungeon["encounters"] if row["id"] not in added_encounters]
    inputs["dungeonTiming"] = dungeon
    return pack_digest(inputs)


def validate_timing_predecessor(pack):
    claim = pack.get("timingPredecessor")
    if claim is None:
        return
    if (not isinstance(claim, dict) or set(claim) - {"addedBuilds", "addedEncounters", "addedMeetingLandmarks", "addedUnlockCaptions", "earlier"} != {"revision", "digest", "addedCreatures"}
            or not isinstance(claim["revision"], str) or claim["revision"] != pack.get("predecessor")
            or claim["revision"] == pack["revision"] or not isinstance(claim["digest"], str)
            or not re.fullmatch(r"[0-9a-f]{64}", claim["digest"])):
        raise ValueError("Timing compatibility must identify the pack predecessor and its reviewed digest.")
    added = claim["addedCreatures"]
    creature_ids = {row["creature"] for row in pack["dungeonTiming"].get("creatures", [])}
    if (not isinstance(added, list) or (added and not valid_item_ids(added)) or not set(added) <= creature_ids):
        raise ValueError("Timing compatibility may exclude only explicitly added timed creatures.")
    builds = claim.get("addedBuilds", [])
    if (not isinstance(builds, list) or (builds and not valid_item_ids(builds))
            or not set(builds) < set(pack["builds"])):
        raise ValueError("Timing compatibility may exclude only newly supported builds.")
    encounters = claim.get("addedEncounters", [])
    ids = {row["id"] for row in pack["dungeonTiming"]["encounters"]}
    if (not isinstance(encounters, list) or (encounters and not valid_item_ids(encounters))
            or not set(encounters) <= ids):
        raise ValueError("Timing compatibility may exclude only added dungeon encounters.")
    # Meeting-only points cannot be used to measure dungeon visits. Reconstruct
    # the exact previous inputs, still checked against the published archive.
    landmarks = "addedMeetingLandmarks" in claim
    captions = "addedUnlockCaptions" in claim
    if captions:
        if claim["addedUnlockCaptions"] is not True or not pack.get("unlockCaptions") or landmarks or added or builds or encounters:
            raise ValueError("Timing compatibility requires an isolated addition of unlock captions.")
        pack = {key: value for key, value in pack.items() if key != "unlockCaptions"}
    if landmarks:
        if claim["addedMeetingLandmarks"] is not True or not pack.get("weeklyMeetingLandmarks") or added or builds or encounters:
            raise ValueError("Timing compatibility requires a separate meeting landmark addition.")
        pack = {key: value for key, value in pack.items() if key != "weeklyMeetingLandmarks"}
    if timing_digest(pack, added, builds, encounters) != claim["digest"]:
        raise ValueError("Timing predecessor is incompatible because existing timing inputs changed.")

    # Reconstruct each earlier release against its own reviewed inputs.
    earlier = claim.get("earlier", [])
    if not isinstance(earlier, list) or len(earlier) > 4 or (earlier and (added or not (builds or encounters or landmarks or captions))):
        raise ValueError("Timing compatibility history requires consecutive reviewed additions.")
    if earlier and builds:
        # Reconstruct the previous build set for every older digest too.
        pack = {**pack, "builds": [build for build in pack["builds"] if build not in builds]}
    removed = set(encounters)
    revision = claim["revision"]
    for link in earlier:
        prefix, _, version = revision.rpartition(".")
        if (not isinstance(link, dict) or link.get("addedCreatures") != [] or not version.isdigit()
                or not {"revision", "digest"} <= set(link)
                or link["revision"] != f"{prefix}.{int(version) - 1}" or link["revision"] == pack["revision"]):
            raise ValueError("Timing compatibility history needs distinct, consecutive reviewed additions.")
        fields = set(link) - {"revision", "digest", "addedCreatures"}
        if fields == {"addedUnlockCaptions"} and link["addedUnlockCaptions"] is True and pack.get("unlockCaptions"):
            pack = {key: value for key, value in pack.items() if key != "unlockCaptions"}
        elif fields == {"addedMeetingLandmarks"} and link["addedMeetingLandmarks"] is True and pack.get("weeklyMeetingLandmarks"):
            pack = {key: value for key, value in pack.items() if key != "weeklyMeetingLandmarks"}
        elif (fields == {"addedEncounters"} and valid_item_ids(link["addedEncounters"])
              and set(link["addedEncounters"]) <= ids - removed):
            removed.update(link["addedEncounters"])
        else:
            raise ValueError("Timing compatibility history needs a distinct, reviewed addition.")
        if timing_digest(pack, added_encounters=removed) != link["digest"]:
            raise ValueError("Timing compatibility history changed existing timing inputs.")
        revision = link["revision"]


def generate_pack(pack):
    return ("-- Generated by tools/build_addon.py\nlocal _, app = ...\napp.Pack = " + lua(pack) + "\n").encode()


def pack_seal(pack):
    # Match the Lua value stream in Core/PackGuard.lua without relying on JSON formatting.
    checksum = 0

    def mix(data):
        nonlocal checksum
        for byte in data:
            checksum = (checksum * 131 + byte) % 2147483647

    def visit(value):
        if isinstance(value, bool):
            mix(b"T" if value else b"F")
        elif isinstance(value, (int, float)):
            mantissa, exponent = math.frexp(value)
            mix(f"N{int(mantissa * 2**53)}:{exponent};".encode("ascii"))
        elif isinstance(value, str):
            data = value.encode("utf-8")
            mix(f"S{len(data)}:".encode("ascii"))
            mix(data)
        else:
            mix(b"{")
            pairs = enumerate(value, 1) if isinstance(value, list) else sorted(value.items())
            for key, field in pairs:
                if field is not None:
                    visit(key)
                    visit(field)
            mix(b"}")

    visit(pack)
    return (f"-- Generated by tools/build_addon.py\nlocal _, app = ...\napp.PackExpectedChecksum = {checksum}\n").encode()


def valid_item_ids(items):
    return (isinstance(items, list) and bool(items)
            and all(type(item) is int and item > 0 for item in items)
            and len(set(items)) == len(items))


def valid_quest_items(items):
    return (isinstance(items, list) and all(isinstance(item, dict)
            and set(item) in ({"id", "quantity"}, {"id", "quantity", "name"})
            and type(item["quantity"]) is int and item["quantity"] > 0
            and ("name" not in item or (isinstance(item["name"], str) and item["name"].strip())) for item in items)
            and valid_item_ids([item["id"] for item in items]))


def valid_route_point(point, fields):
    return (isinstance(point, dict) and set(point) == fields
            and isinstance(point["name"], str) and point["name"].strip()
            and type(point["map"]) is int and point["map"] > 0
            and all(type(point[key]) in (int, float) and 0 < point[key] < 1 for key in ("x", "y")))


def valid_npc_route(point, fields, urls):
    return (valid_route_point(point, fields | {"npc", "npcSource"})
            and valid_item_ids([point["npc"]]) and point["npcSource"] in urls)


def validate_pattern_suppliers(pack, urls, recipes):
    data = pack["patternSuppliers"]
    sources = {"npcSource", "mapSource", "priceSource"}
    suppliers, prices = data["suppliers"], data["prices"]
    if (set(data) != sources | {"suppliers", "prices"}
            or any(data[key] not in urls for key in sources)
            or not valid_item_ids([seller["npc"] for seller in suppliers])):
        raise ValueError("Pattern suppliers need distinct identities and reviewed vendor data sources.")
    milestone_items = {stage["pattern"] for stage in pack["leatherworkingSkill"]["stages"] if stage.get("vendors")}
    milestone_items.add(pack["professionChoices"]["cooking"]["artisanPattern"]["item"])
    offers = set()
    fields = {"name", "map", "x", "y", "npc", "faction", "items", "source"}
    for seller in suppliers:
        if (not valid_route_point(seller, fields) or seller["source"] not in urls
                or seller["faction"] not in ("Alliance", "Horde", "Both") or not valid_item_ids(seller["items"])):
            raise ValueError("A pattern supplier needs a reviewed location, faction and exact learning items.")
        for item in seller["items"]:
            offer = (item, seller["faction"])
            recipe = recipes.get(item)
            if offer in offers or item in milestone_items or not recipe or not recipe["rank"] < recipe["gray"]:
                raise ValueError(f"Invalid or duplicate vendor source for learning item {item}.")
            offers.add(offer)
    items = {item for item, _ in offers}
    if set(prices) != {str(item) for item in items} or any(type(price) is not int or price < 1 for price in prices.values()):
        raise ValueError("Each reviewed vendor learning item needs a positive base price.")
    if any(not row["tradable"] and item not in items | milestone_items for item, row in recipes.items()):
        raise ValueError("Bound learning items require a reviewed vendor source.")


def valid_transport_point(point):
    return (isinstance(point, dict) and set(point) == {"x", "y", "assignment"}
            and valid_item_ids([point["assignment"]])
            and all(type(point[axis]) in (int, float) and 0 <= point[axis] <= 1 for axis in ("x", "y"))
            and (point["x"] != 0 or point["y"] != 0))


def validate_flight_network(network, urls):
    sources, continents, nodes = network["sources"], network["continents"], network["nodes"]
    if (set(network) != {"sources", "continents", "nodes"}
            or set(sources) != {"nodes", "paths", "waypoints", "maps", "assignments", "masterSpawns", "masterGuide", "freeLinks"}
            or not set(sources.values()) <= urls or len(continents) != 2
            or any(set(continent) != {"world", "map"} or type(continent["world"]) is not int
                   for continent in continents)
            or {continent["world"] for continent in continents} != {0, 1}
            or not valid_item_ids([continent["map"] for continent in continents])
            or not valid_item_ids([node["id"] for node in nodes])):
        raise ValueError("The flight network needs sourced continents and distinct public node identities.")
    by_id = {node["id"]: node for node in nodes}
    masters = []
    for node in nodes:
        if (set(node) != {"id", "world", "faction", "outbound", "master"}
                or type(node["world"]) is not int or node["world"] not in (0, 1)
                or node["faction"] not in ("Alliance", "Horde", "Neutral")
                or not valid_item_ids(node["outbound"]) or node["id"] in node["outbound"]):
            raise ValueError("Each public flight stop needs a faction, continent and distinct directed connections.")
        master = node["master"]
        if (not valid_route_point(master, {"name", "map", "npc", "assignment", "x", "y"})
                or any(type(master[key]) is not int or master[key] < 1 for key in ("npc", "assignment"))):
            raise ValueError(f"Flight node {node['id']} needs a reviewed flight master and map assignment.")
        masters.append(master["npc"])
        for arrival in node["outbound"]:
            landing = by_id.get(arrival)
            if (not landing or landing["world"] != node["world"]
                    or (node["faction"] != landing["faction"]
                        and "Neutral" not in (node["faction"], landing["faction"]))):
                raise ValueError("An ordinary flight connection requires same-continent, faction-compatible stops.")
    if not valid_item_ids(masters):
        raise ValueError("Scoped flight nodes must identify distinct flight masters.")
    return by_id


def has_flight_path(nodes, origin, landing, faction):
    visited = {origin}
    pending = [origin]
    while pending:
        current = pending.pop()
        if current == landing:
            return True
        for next_stop in nodes[current]["outbound"]:
            if next_stop not in visited and nodes[next_stop]["faction"] in (faction, "Neutral"):
                visited.add(next_stop)
                pending.append(next_stop)
    return False


def validate_dungeon_wrist(data, classes, urls):
    factions = ("Alliance", "Horde")
    if (set(data) != {*factions, "name", "cost", "quantity", "source", "mapSource"}
            or not isinstance(data["name"], str) or not data["name"].strip()
            or any(type(data[key]) is not int or data[key] <= 0 for key in ("cost", "quantity"))
            or any(data[key] not in urls for key in ("source", "mapSource"))):
        raise ValueError("A dungeon wrist exchange needs sourced terms and both factions.")
    quests, npcs, items = [], [], []
    point = {"name", "map", "x", "y", "source"}
    for faction in factions:
        profile = data[faction]
        giver, sample = profile["giver"], profile["sample"]
        aliases = profile["quests"]
        if (set(aliases) != set(classes) or any(not valid_item_ids(ids) for ids in aliases.values())
                or not valid_route_point(giver, point | {"city", "npcs"})
                or not valid_route_point(sample, point | {"item", "area", "enemy"})
                or not giver["city"].strip() or not sample["area"].strip() or not sample["enemy"].strip()
                or giver["map"] == sample["map"] or not valid_item_ids(giver["npcs"])
                or any(source not in urls for source in (profile["questSource"], profile["legacySource"],
                                                         giver["source"], sample["source"]))):
            raise ValueError(f"Invalid {faction} wrist aliases, source or approach.")
        quests.extend(id for ids in aliases.values() for id in ids)
        npcs.extend(giver["npcs"])
        items.append(sample["item"])
    if not (valid_item_ids(quests) and valid_item_ids(npcs) and valid_item_ids(items)):
        raise ValueError("Dungeon wrist identities must be distinct within their own domain.")


def validate_dungeon_belt(data, classes, urls):
    factions = ("Alliance", "Horde")
    if data["source"] not in urls or len(data["shared"]) != 4:
        raise ValueError("The Dungeon Set 2 belt route needs the four sourced Mux quests.")
    point = {"name", "map", "x", "y", "source"}
    for place in (data["mux"], data["vendor"]):
        if (not valid_route_point(place, point | {"npcs"}) or not valid_item_ids(place["npcs"])
                or place["source"] not in urls):
            raise ValueError("A belt route NPC needs a verified scoped point.")
    if not valid_quest_items([data["reveal"], {**data["fuel"], "quantity": 1}]):
        raise ValueError("A belt route needs the exact fuel and revealer.")
    identities = []
    for entry in data["shared"]:
        identities.append(entry["id"])
        items = entry["items"]
        if (not entry["name"].strip() or type(entry["cost"]) is not int or entry["cost"] < 0
                or not valid_quest_items([{key: item[key] for key in ("id", "name", "quantity")} for item in items])
                or ("device" in entry and entry["device"] not in {item["id"] for item in items})
                or any("point" in item and (not valid_route_point(item["point"], point)
                           or item["point"]["source"] not in urls or not 0 < len(item["label"].split()) <= 3) for item in items)):
            raise ValueError("Each Mux quest needs distinct verified items, terms and scoped collection points.")
    for faction in factions:
        branch = data[faction]
        aliases = branch["quests"]
        if (set(aliases) != set(classes) or any(not valid_item_ids(ids) for ids in aliases.values())
                or not valid_quest_items([branch["container"]])):
            raise ValueError(f"{faction} belt hand-ins need every class variant and a scoped delivery.")
        identities.extend([branch["delivery"], branch["returnQuest"]])
        identities.extend(quest_id for ids in aliases.values() for quest_id in ids)
    if not valid_item_ids(identities):
        raise ValueError("Belt route quest identities must be distinct.")


def validate_dungeon_anthion(data, classes, urls):
    if any(data[field] not in urls for field in ("source", "questSource", "legacySource")) or len(data["shared"]) != 7:
        raise ValueError("The Anthion route needs its seven common quest identities and versioned sources.")
    points = {"name", "map", "x", "y", "source"}
    places, approaches = data["places"], data["approaches"]
    for approach in approaches.values():
        point = {field: approach[field] for field in points}
        if (not valid_route_point(point, points) or approach["source"] not in urls
                or not valid_item_ids([approach["instance"]])
                or ("listings" in approach and not valid_item_ids(approach["listings"]))
                or ("key" in approach and not valid_quest_items([{**approach["key"], "quantity": 1}]))):
            raise ValueError("An Anthion dungeon approach needs a sourced outdoor point and scoped access facts.")
    for place in places.values():
        if (place["source"] not in urls or not valid_item_ids(place["npcs"])
                or ("instance" in place and (place["approach"] not in approaches
                    or place["instance"] != approaches[place["approach"]]["instance"]))
                or ("instance" not in place and not valid_route_point(place, points | {"npcs"}))):
            raise ValueError("An Anthion quest contact needs exact identities and a matching approach.")
    if not valid_quest_items([{**data["banner"], "quantity": 1}]):
        raise ValueError("The Challenge needs the exact carried banner.")
    identities = []
    for entry in data["shared"]:
        identities.append(entry["id"])
        items = [{key: item[key] for key in ("id", "name", "quantity")} for item in entry["items"]]
        if (not entry["name"].strip() or entry["giver"] not in places or entry["handIn"] not in places
                or (items and not valid_quest_items(items))
                or entry.get("activity") not in (None, "rescue", "arena")
                or any(item.get("activity") not in (None, "beads", "essence") for item in entry["items"])):
            raise ValueError("An Anthion stage needs exact contacts and supported objective requirements.")
    for faction in ("Alliance", "Horde"):
        branch = data[faction]
        if set(branch["quests"]) != set(classes) or any(not valid_item_ids(ids) for ids in branch["quests"].values()):
            raise ValueError(f"{faction} Anthion exchanges need every class variant.")
        identities.append(branch["intro"])
        identities.extend(quest_id for ids in branch["quests"].values() for quest_id in ids)
    if not valid_item_ids(identities):
        raise ValueError("Anthion route quest identities must be distinct.")


def validate_dungeon_bodley(data, classes, urls):
    if data["source"] not in urls or len(data["components"]) != 4 or len(data["summons"]) != 4:
        raise ValueError("The Bodley route needs reviewed records for the four component and summon variants.")
    point_fields = {"name", "map", "x", "y", "source"}
    points = [data["bodley"], data["bodley"]["alternate"], *data["approaches"].values(), *data["argentVendors"]]
    if not valid_item_ids(data["bodley"]["npcs"] + data["spirit"]["npcs"] + [data["valthalak"]["npc"]]):
        raise ValueError("The Bodley route needs exact contact and encounter identities.")
    if not valid_item_ids([row["brazier"] for row in data["summons"]] + [data["valthalak"]["brazier"]]):
        raise ValueError("The summon variants need distinct brazier identities.")
    for vendor in data["argentVendors"]:
        if not valid_item_ids(vendor["npcs"]) or vendor["faction"] not in ("Both", "Alliance", "Horde"):
            raise ValueError("A Hallowed Brazier quote needs a scoped quartermaster identity.")
    identities = [data["valthalak"][key] for key in ("quest", "returnQuest")]
    for phase in ("kings", "alcaz", "finalPreparations"):
        identities.append(data[phase]["id"])
    for row in data["components"]:
        identities.extend([row["first"], row["second"]])
    for row in data["summons"]:
        identities.extend([row["left"], row["right"]])
        if row["route"] not in {"lower"} | set(data["approaches"]) or not (row["boss"].strip() and row["room"].strip()):
            raise ValueError("A summon stage needs an assigned boss and its reviewed approach.")
    requirements = [*data["kings"]["items"], *data["alcaz"]["items"], *data["finalPreparations"]["items"],
                    *(row["item"] for row in data["components"]), *(data[key] for key in ("leftPiece", "rightPiece", "topPiece", "amulet"))]
    terms = [{key: item[key] for key in ("id", "quantity", "name")} for item in requirements]
    if not valid_quest_items(terms):
        raise ValueError("Each Bodley material must have an exact identity and amount.")
    for item in requirements:
        if "point" in item:
            points.append(item["point"])
            if not 0 < len(item["label"].split()) <= 3:
                raise ValueError("The active Bodley gathering phrase must be at most three words.")
    for place in points:
        point = {field: place[field] for field in point_fields}
        if point["source"] not in urls or not valid_route_point(point, point_fields):
            raise ValueError("Each Bodley approach needs a reviewed outdoor point.")
    for faction in ("Alliance", "Horde"):
        branch = data[faction]
        if set(branch["quests"]) != set(classes) or any(not valid_item_ids(ids) for ids in branch["quests"].values()):
            raise ValueError(f"{faction} Saving the Best for Last needs every class variant.")
        identities.extend([branch["intro"], branch["back"]])
        identities.extend(quest_id for ids in branch["quests"].values() for quest_id in ids)
    if not valid_item_ids(identities):
        raise ValueError("Bodley route quest identities must be distinct.")


def validate_dungeon_set_acquisition(data, classes, set_ids, weekly, urls):
    slots = {"HeadSlot", "ShoulderSlot", "ChestSlot", "WristSlot", "HandsSlot", "WaistSlot", "LegsSlot", "FeetSlot"}
    sources, locations, profiles = data["sources"], data["locations"], data["classes"]
    if (set(profiles) != set(classes) or not {"loot", "listing", "party"} <= set(sources)
            or not set(sources.values()) <= urls):
        raise ValueError("Dungeon set acquisition needs sourced coverage for every supported class.")

    targets = {target["dungeon"]: target for quest in weekly["quests"] for target in quest["targets"]}
    maps = {target["map"] for target in targets.values()}
    for location in locations.values():
        target = targets.get(location["name"])
        if (location["map"] not in maps or not location["name"].strip() or location["partyLimit"] not in (5, 10)
                or (target and target["map"] != location["map"])
                or ("listing" in location and (not target or location["listing"] != target["dungeonID"]
                                               or location.get("sharedWing")))
                or ("sharedWing" in location and (location["sharedWing"] is not True or not target))):
            raise ValueError("Dungeon set locations need scoped instance identities and wing evidence.")
        approach = location.get("approach")
        if approach and (not valid_route_point(approach, {"name", "map", "x", "y", "source"})
                         or approach["source"] not in urls):
            raise ValueError("A dungeon set approach needs a reviewed outdoor point.")

    sets, items = [], []
    for token, profile in profiles.items():
        pieces = profile["pieces"]
        if len(pieces) != len(slots) or {piece["slot"] for piece in pieces} != slots or profile["set"] not in set_ids:
            raise ValueError(f"{token} needs all eight base dungeon set slots.")
        sets.append(profile["set"])
        for piece in pieces:
            routes = piece["locations"]
            if (not piece["name"].strip() or not valid_item_ids([piece["icon"]]) or not routes or len(routes) != len(set(routes))
                    or not set(routes) <= locations.keys()
                    or (("boss" in piece) != ("creature" in piece))
                    or ("boss" in piece and (not piece["boss"].strip() or not valid_item_ids([piece["creature"]])))
                    or ("note" in piece and (not piece["note"].strip() or piece.get("noteSource") not in sources))):
                raise ValueError(f"Invalid dungeon set route for item {piece['item']}.")
            items.append(piece["item"])
    if not valid_item_ids(sets) or not valid_item_ids(items):
        raise ValueError("Base dungeon sets and their pieces need distinct identities.")


def validate_tier_sets(data, classes, set_ids, raids, weekly, urls):
    source_keys = {"membershipSource", "thresholdSource", "slotSource", "appearanceSource", "modifiedAppearanceSource",
                   "rewardSource", "dropSource", "exchangeSource", "materialSource", "questClassSource"}
    profiles, slots, giver = data["classes"], data["slots"], data["giver"]
    slot_order = ["HeadSlot", "ShoulderSlot", "ChestSlot", "HandsSlot", "LegsSlot", "FeetSlot"]
    groups = {"Harbinger", "Sentinel", "Warden"}
    if (set(profiles) != set(classes) or not {data[key] for key in source_keys} <= urls
            or [slot["slot"] for slot in slots] != slot_order
            or not valid_route_point(giver, {"id", "name", "map", "x", "y", "source"})
            or not valid_item_ids([giver["id"]]) or giver["source"] not in urls
            or giver["map"] not in {approach.get("uiMap") for approach in raids["hyjal"]["approaches"]}):
        raise ValueError("Tier 1 needs sourced class coverage, six ordered slots and a reviewed exchange point.")

    shaper = data["shaperApproach"]
    if not valid_route_point(shaper, {"name", "map", "x", "y", "source"}) or shaper["source"] not in urls:
        raise ValueError("The Shaper's Terrace needs a reviewed outdoor approach.")
    artisan = data["artisan"]
    professions, materials, limit = artisan["professions"], artisan["materials"], artisan["limit"]
    pattern_vendor, leg_standing = artisan["patternVendor"], artisan["legPatternStanding"]
    if (not valid_route_point(pattern_vendor, {"id", "name", "map", "x", "y", "source"})
            or not valid_item_ids([pattern_vendor["id"], artisan["patternCostItem"]])
            or pattern_vendor["name"] != artisan["vendor"] or pattern_vendor["source"] not in urls
            or str(artisan["patternCostItem"]) not in materials
            or set(leg_standing) != {"rank", "name", "source"} or leg_standing["rank"] != 5
            or leg_standing["name"] != "Friendly" or leg_standing["source"] not in urls):
        raise ValueError("Artisan Tier pattern guidance needs a sourced vendor, item cost and leg-pattern standing.")
    artisan_sources = {"pattern", "vendor", "itemEffects", "spells", "outputs", "reagents", "skills", "spellMisc", "casts", "cap", "seed"}
    if (set(artisan["sources"]) != artisan_sources or not set(artisan["sources"].values()) <= urls
            or not artisan["vendor"].strip() or not artisan["zone"].strip() or artisan["skill"] != 300
            or not valid_item_ids([artisan["castSeconds"]])
            or set(professions) != {"164", "165", "197"} or not all(name.strip() for name in professions.values())
            or not materials or not valid_item_ids([int(item) for item in materials])
            or not all(name.strip() for name in materials.values())
            or (limit["base"], limit["unlocked"]) != (1, 2) or not valid_item_ids([limit["item"], limit["icon"]])
            or not all(limit[key].strip() for key in ("name", "faction", "standing"))):
        raise ValueError("Artisan Tier 1 needs sourced recipes, ranked professions, ingredients and the equip limit.")
    seed_vendor = limit["vendor"]
    if (not valid_route_point(seed_vendor, {"id", "name", "map", "x", "y", "source"})
            or seed_vendor["map"] != giver["map"] or limit["rank"] != 7
            or not {seed_vendor["source"], limit["reputationSource"], limit["unlockSource"]} <= urls
            or not valid_item_ids([seed_vendor["id"], limit["factionID"], limit["spell"], limit["flag"], limit["castSeconds"],
                                   *limit["reputationQuests"]]) or not limit["reputationQuests"]):
        raise ValueError("The Artisan Tier unlock needs a sourced vendor, rank, quest opportunities and character flag.")
    dungeons = {target["dungeon"] for quest in weekly["quests"] for target in quest["targets"]}
    items, sets, quests, spells = [limit["item"]], list(set_ids), [], []
    crafted_slots = {"ShoulderSlot", "HandsSlot", "LegsSlot", "FeetSlot"}

    def add_item(item):
        if not item["name"].strip() or not valid_item_ids([item["icon"]]):
            raise ValueError("A raid reward or token needs a name and native icon.")
        items.append(item["item"])

    for slot in slots:
        if set(slot["tokens"]) != groups:
            raise ValueError("Every Tier 1 slot needs a token for each class group.")
        for token in slot["tokens"].values():
            add_item(token)
        if "drop" in slot and (slot["drop"]["raid"] not in raids or not slot["drop"]["boss"].strip()):
            raise ValueError("A known Tier 1 drop needs a named boss and a supported raid.")
        exchange = slot["exchange"]
        if (not exchange["title"].strip() or exchange["source"] not in urls
                or set(exchange["quests"]) != set(classes) or not exchange["items"]):
            raise ValueError("Each Tier 1 exchange needs reviewed quest IDs and material requirements.")
        quests.extend(exchange["quests"].values())
        for material in exchange["items"]:
            if (material["dungeon"] not in dungeons or ("boss" in material and not material["boss"].strip())
                    or ("creature" in material and not valid_item_ids([material["creature"]]))):
                raise ValueError("A Tier 1 material needs a reviewed dungeon and a valid encounter identity when known.")
            add_item(material)

    for profile in profiles.values():
        if profile["group"] not in groups or not profile["variants"]:
            raise ValueError("Every Tier 1 class needs a token group and at least one variant.")
        for variant in profile["variants"]:
            thresholds = variant["thresholds"]
            if (not variant["name"].strip() or len(variant["pieces"]) != len(slot_order)
                    or not valid_item_ids(thresholds) or thresholds != sorted(thresholds)
                    or thresholds[0] < 2 or thresholds[-1] > len(slot_order)
                    or (len(profile["variants"]) > 1 and not variant["role"].strip())):
                raise ValueError("A Tier 1 variant needs six pieces, a name and ordered bonus thresholds.")
            sets.append(variant["id"])
            for slot, piece in zip(slot_order, variant["pieces"]):
                add_item(piece)
                craft = piece.get("crafted")
                if (craft is not None) != (slot in crafted_slots):
                    raise ValueError("Each Tier 1 variant needs exactly four crafted alternatives in the supported slots.")
                if craft is None:
                    continue
                prefix = "Plans: " if craft["profession"] == 164 else "Pattern: "
                if (craft["patternName"] != prefix + piece["name"]
                        or str(craft["profession"]) not in professions or not valid_item_ids([craft["icon"]])
                        or not craft["inputs"] or not set(craft["inputs"]) <= materials.keys()
                        or any(type(count) is not int or count < 1 for count in craft["inputs"].values())):
                    raise ValueError(f"Invalid Artisan recipe for {piece['name']}.")
                items.extend([craft["item"], craft["pattern"]])
                spells.append(craft["spell"])
    if any(not valid_item_ids(identities) for identities in (sets, items, quests, spells)):
        raise ValueError("Tier 1 set, item, quest and spell IDs must be distinct within their namespaces.")
    if len(spells) != 72:
        raise ValueError("The reviewed Tier 1 roster needs all 72 Artisan recipes.")


def validate_spelunker(spelunker, urls):
    sources, bands = spelunker["sources"], spelunker["bands"]
    if (set(spelunker) != {"sources", "bands"}
            or set(sources) != {"awards", "criteria", "criteriaTrees", "modifier", "maps", "listings", "api"}
            or not set(sources.values()) <= urls or [len(band["objectives"]) for band in bands] != [6, 10, 17]
            or not valid_item_ids([identity for band in bands for identity in band["achievements"]])):
        raise ValueError("Spelunker needs three sourced dungeon bands and distinct achievement identities.")
    targets, names = [], set()
    place_fields = {"name", "map", "listing", "boss"}
    for band in bands:
        if set(band) != {"achievements", "objectives"} or len(band["achievements"]) != 2:
            raise ValueError("Each Spelunker band needs its two build-specific achievement identities.")
        seen = set()
        for entry in band["objectives"]:
            criteria = [entry["criterion"]] + ([entry["alternate"]] if "alternate" in entry else [])
            for pair in criteria:
                if (len(pair) != 2 or any(type(value) is not int for value in pair)
                        or pair[0] not in (0, 78, 165) or (pair[1] == 0) != (pair[0] == 78)
                        or pair[1] < 0 or tuple(pair) in seen):
                    raise ValueError("Spelunker criteria need a distinct type and asset within each band.")
                seen.add(tuple(pair))
            if "factions" in entry:
                if (criteria != [[78, 0]] or set(entry) != {"criterion", "factions"}
                        or set(entry["factions"]) != {"Alliance", "Horde"}):
                    raise ValueError("The alternative dungeon criterion needs both faction choices.")
                places = entry["factions"].values()
                for place in places:
                    if set(place) != place_fields | {"creature"} or not valid_item_ids([place["creature"]]):
                        raise ValueError("A faction dungeon needs its reviewed encounter creature.")
            else:
                if (entry["criterion"][0] == 78 or (entry["criterion"][0] == 165 and "alternate" not in entry)
                        or ("alternate" in entry and (entry["criterion"][0] != 165 or entry["alternate"][0] != 0))
                        or not set(entry) <= place_fields | {"criterion", "alternate", "partyLimit"}):
                    raise ValueError("A dungeon criterion needs an exact creature or reviewed encounter alias.")
                places = [entry]
            for place in places:
                name = place["name"]
                if (name in names or not name.strip() or not place["boss"].strip()
                        or not all(type(place[key]) is int and place[key] > 0 for key in ("map", "listing"))
                        or place.get("partyLimit", 5) not in (5, 10)):
                    raise ValueError("Each Spelunker choice needs a distinct dungeon and exact map and listing.")
                names.add(name)
                targets.append(place)
    return targets


def validate_dungeon_timing(timing, sets, weekly, spelunker, key_targets, urls):
    sources, encounters, creatures = timing["sources"], timing["encounters"], timing["creatures"]
    if (set(sources) != {"identities", "events", "instance", "party", "creatureDeath"} or not set(sources.values()) <= urls
            or not valid_item_ids([entry["id"] for entry in encounters])
            or not valid_item_ids([entry["creature"] for entry in creatures])):
        raise ValueError("Dungeon visit timing needs distinct native identities and reviewed interfaces.")
    targets = {(target["map"], target["boss"]) for quest in weekly["quests"] for target in quest["targets"]}
    set_targets = {(sets["locations"][stop]["map"], piece["boss"], sets["locations"][stop].get("listing"), piece.get("creature"))
                   for profile in sets["classes"].values() for piece in profile["pieces"] if "boss" in piece
                   for stop in piece["locations"]}
    targets.update((map_id, boss) for map_id, boss, _, _ in set_targets)
    targets.update((place["map"], place["boss"]) for place in spelunker)
    targets.update(key_targets)
    names = set()
    for encounter in encounters:
        game_map = encounter["map"]
        pair = encounter.get("pairedObjective")
        objective = encounter["name"]
        if "pairedObjective" in encounter:
            if (not isinstance(pair, dict) or not valid_item_ids([pair.get("creature"), pair.get("partner")])
                    or not all(pair.get(key) in urls for key in ("source", "unitSource", "creatureSource", "partnerSource"))
                    or pair.get("name") == objective or encounter.get("aliases")
                    or not any(place["map"] == game_map and place["boss"] == pair.get("name")
                               and place.get("criterion") == [0, pair["creature"]]
                               and place.get("listing") == encounter.get("listing") for place in spelunker)):
                raise ValueError("Paired timing needs distinct sourced combatants and the exact kill criterion.")
            objective = pair["name"]
        if pair or {"difficulty", "listing", "difficultySource"}.intersection(encounter):
            if (not valid_item_ids([encounter.get("difficulty")]) or not valid_item_ids([encounter.get("listing")])
                    or encounter.get("source") not in urls or encounter.get("difficultySource") not in urls
                    or not any(place["map"] == game_map and place["boss"] == objective
                               and place.get("listing") == encounter["listing"] for place in spelunker)):
                raise ValueError("Scoped encounter timing needs a sourced difficulty and matching dungeon listing.")
        declared = [(game_map, objective)]
        for alias in encounter.get("aliases", []):
            if alias["source"] not in urls:
                raise ValueError("A dungeon encounter alias needs reviewed identity evidence.")
            declared.append((game_map, alias["name"]))
        if (not valid_item_ids([game_map]) or not targets.intersection(declared)
                or any(not label.strip() for _, label in declared)
                or len(set(declared)) != len(declared) or names.intersection(declared)):
            raise ValueError("Dungeon visit timing needs a unique mapping to a sourced boss objective.")
        names.update(declared)
    for creature in creatures:
        map_id, name = creature["map"], creature["name"]
        if (set(creature) != {"map", "name", "listing", "creature", "source"}
                or (map_id, name) in names or not all(type(value) is int and value > 0 for value in (map_id, creature["listing"]))
                or (map_id, name, creature["listing"], creature["creature"]) not in set_targets
                or creature["source"] not in urls):
            raise ValueError("Creature visit timing needs a reviewed set boss, creature identity and exact dungeon listing.")
        names.add((map_id, name))


def valid_pvp_mark_reward(reward, urls, battleground_ids):
    mark = reward["mark"]
    return (valid_item_ids([reward["requiredRank"], reward["honorTarget"], mark["item"], mark["count"]])
            and mark["battleground"] in battleground_ids
            and isinstance(mark["name"], str) and mark["name"].strip()
            and mark["source"] in urls and reward["costSource"] in urls)


def valid_positive_stats(stats):
    return (isinstance(stats, dict) and bool(stats)
            and all(key and type(value) is int and value > 0 for key, value in stats.items()))


def compile_pack(interface):
    pack = json.loads(PACK.read_text(encoding="utf-8"))
    recipe_items = json.loads(PACK.with_name("recipe_items.json").read_text(encoding="utf-8"))
    patterns = {}
    recipe_professions = {129, 164, 165, 171, 185, 197, 202, 333}
    if recipe_items["build"] != "1.60.1.71346" or 71346 not in pack["builds"]:
        raise ValueError("Recipe-learning items must use the supported Forever build.")
    if recipe_items["columns"] != ["profession", "recipe", "pattern", "output", "rank", "yellow", "gray", "tradable"]:
        raise ValueError("Recipe-learning columns differ from the runtime contract.")
    by_profession = {}
    for profession, recipe, pattern, output, rank, yellow, gray, tradable in recipe_items["rows"]:
        if (any(type(v) is not int or v < 1 for v in (profession, recipe, pattern, output, rank, yellow, gray))
                or not rank < 300 or not rank <= yellow <= gray or profession not in recipe_professions
                or type(tradable) is not bool or pattern in patterns):
            raise ValueError(f"Invalid recipe-learning item {pattern}.")
        row = {
            "recipe": recipe, "pattern": pattern, "output": output, "rank": rank, "yellow": yellow, "gray": gray,
            "tradable": tradable,
        }
        patterns[pattern] = row
        by_profession.setdefault(str(profession), []).append(row)
    pack["recipeItems"] = by_profession
    if pack["contract"] != 1 or pack["edition"] != "Forever" or pack["interface"] != interface:
        raise ValueError("Pack and TOC do not support the same client contract.")
    if not re.fullmatch(PACK_REVISION, pack["revision"]) or not pack["builds"]:
        raise ValueError("Pack revision and build coverage are required.")
    predecessor = pack.get("predecessor")
    if predecessor is not None and (not isinstance(predecessor, str)
            or not re.fullmatch(PACK_REVISION, predecessor) or predecessor == pack["revision"]):
        raise ValueError("Pack predecessor must identify a different revision.")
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
    has_trade_follow_up = False
    urls = {source["url"] for source in pack["sources"]}
    validate_pattern_suppliers(pack, urls, patterns)
    forge = pack["shadowforge"]
    forge_giver, hammer = forge["giver"], forge["hammer"]
    if (forge["id"] != "shadowforge" or any(forge[key] not in urls for key in ("introSource", "questSource", "dungeonSource"))
            or not valid_item_ids([forge["introduced"], forge["quest"], forge["item"], forge_giver["id"], hammer["item"], hammer["creature"]])
            or not valid_route_point(forge_giver, {"id", "name", "map", "x", "y"})
            or any(not name.strip() for name in (forge["name"], forge["monument"], hammer["name"], hammer["boss"], hammer["room"]))):
        raise ValueError("Shadowforge guidance needs two distinct stages and sourced tomb, dungeon and reward evidence.")
    faire = pack["darkmoonFaire"]
    bag = faire["bag"]
    venues, trophies = faire["venues"], faire["trophies"]
    if (any(faire[key] not in urls for key in ("holidaySource", "routeSource", "itemSource", "vendorSource"))
            or not bag["name"].strip() or not valid_item_ids([bag[key] for key in ("item", "slots", "tickets", "vendor")])
            or not valid_item_ids([faire["currency"], faire["collector"]]) or bag["vendor"] == faire["collector"]
            or not valid_item_ids([place[key] for place in venues for key in ("map", "holiday")])
            or not valid_item_ids([texture for place in venues for texture in place["textures"]])
            or any(place["source"] not in urls or not valid_route_point(
                place, {"name", "map", "x", "y", "holiday", "textures", "source"}) for place in venues)
            or not valid_item_ids([row["item"] for row in trophies])
            or not valid_item_ids([quest for row in trophies for quest in row["quests"]])
            or any(not row["name"].strip() or type(row["count"]) is not int or row["count"] <= 0 for row in trophies)):
        raise ValueError("Darkmoon guidance needs sourced venues, distinct calendar art, exact reward and trophy records.")
    books = pack["classBooks"]
    book_classes, keepers = books["classes"], books["keepers"]
    if (set(books) != {"itemSource", "routeSource", "questSource", "rewardName", "classes", "keepers"}
            or any(books[key] not in urls for key in ("itemSource", "routeSource", "questSource"))
            or not books["rewardName"].strip() or set(book_classes) != set(pack["classes"])
            or set(keepers) != {row["keeper"] for row in book_classes.values()}
            or not valid_item_ids([row["id"] for row in keepers.values()])
            or any(not row["name"].strip() for row in keepers.values())
            or any(not valid_item_ids([row[key] for row in book_classes.values()]) for key in ("book", "quest", "reward"))
            or any(set(row) != {"book", "name", "quest", "reward", "keeper"} or not row["name"].strip()
                   for row in book_classes.values())):
        raise ValueError("Class books need one sourced starter, quest, recipient and reward for each supported class.")
    if type(pack["levelCap"]) is not int or pack["levelCap"] < 1 or pack["levelCapSource"] not in urls:
        raise ValueError("Endgame activation requires a sourced level cap.")
    legacy = pack["legacy"]
    legacy_fields = {"currency", "rewardTrack", "professionTree", "skillCriterion", "questCriterion"}
    if (set(legacy) != legacy_fields | {"pvp", "perks", "study", "dungeonSetAchievements", "spelunker"}
            or not valid_item_ids([legacy[key] for key in legacy_fields])
            or len(legacy["dungeonSetAchievements"]) != 2 or not valid_item_ids(legacy["dungeonSetAchievements"])):
        raise ValueError("Legacy guidance needs distinct positive currency, tree and criterion identities.")
    spelunker_targets = validate_spelunker(legacy["spelunker"], urls)
    study = legacy["study"]
    if (set(study) != {"spell", "maxSkill", "cooldownSeconds", "source"}
            or not valid_item_ids([study["spell"]]) or type(study["maxSkill"]) is not int or study["maxSkill"] <= 0
            or type(study["cooldownSeconds"]) is not int or study["cooldownSeconds"] <= 0 or study["source"] not in urls):
        raise ValueError("Dedicated Study needs a sourced spell, tradeskill limit and rolling cooldown.")
    perks = legacy["perks"]
    trees = [legacy["professionTree"], perks["adventureTree"], perks["resourcefulnessTree"]]
    choices, gate = perks["choices"], perks["resourcefulnessGate"]
    identities = {"node", "entry", "definition", "spell"}
    perk_fields = identities | {"tree", "ranks", "name", "benefit"}
    if (set(perks) != {"adventureTree", "resourcefulnessTree", "choices", "resourcefulnessGate"}
            or not valid_item_ids(trees)
            or set(choices) != {"skill", "gather", "discount", "outdoors", "flying", "reinforce", "reputation", "honor"}
            or any(set(row) != perk_fields or row["tree"] not in trees or not valid_item_ids([row["ranks"]])
                   or any(not isinstance(row[field], str) or not row[field].strip() for field in ("name", "benefit"))
                   for row in choices.values())
            or not valid_item_ids([row[field] for row in choices.values() for field in identities])
            or any(choices[key]["tree"] != perks["resourcefulnessTree"] for key in ("reinforce", "reputation", "honor"))
            or set(gate) != {"condition", "perkGroup", "qualifyingGroup", "required", "rankCost"}
            or not valid_item_ids(list(gate.values()))):
        raise ValueError("Legacy perk guidance needs sourced distinct perk identities, tree ranks and a Resourcefulness gate.")
    insignia = pack["pvpInsignia"]
    factions = insignia["factions"]
    if (set(factions) != {"Alliance", "Horde"} or not valid_item_ids([row["item"] for row in factions.values()])
            or insignia["costSource"] not in urls
            or not valid_item_ids([insignia[key] for key in ("rankTrack", "honorCurrency", "requiredRank", "honorTarget", "coinTarget")])):
        raise ValueError("PvP trinket guidance needs both item identities and its rank and Honor requirements.")
    for profile in factions.values():
        vendor = profile["vendor"]
        if (profile["itemSource"] not in urls or vendor["source"] not in urls
                or not valid_route_point(vendor, {"id", "name", "hall", "map", "x", "y", "source"})
                or not valid_item_ids([vendor["id"]])
                or any(not isinstance(label, str) or not label.strip() for label in (profile["name"], profile["city"], vendor["hall"]))):
            raise ValueError("A PvP trinket needs a sourced item and a reviewed vendor point.")
    journey = pack["pvpJourney"]
    if (type(journey["line"]) is not int or journey["line"] <= 0 or not valid_item_ids(journey["quests"])
            or any(journey[key] not in urls for key in ("lineSource", "membershipSource", "battlegroundSource", "mapSource"))):
        raise ValueError("PvP journey guidance needs sourced quest line and map identities.")
    stages = journey["stages"]
    if (journey["stageSource"] not in urls or journey["legacySource"] not in urls or not stages
            or not valid_item_ids([journey["rankCurrency"], pack["pvpInsignia"]["honorCurrency"]])
            or [stage["quest"] for stage in stages] != journey["quests"]):
        raise ValueError("Stage previews need the sourced quest sequence, currency identities and Legacy information.")
    for stage in stages:
        if not stage["title"].strip() or ("legacy" in stage and not valid_item_ids([stage["legacy"]])):
            raise ValueError("Stage previews need a title and a positive published Legacy amount where applicable.")
        if "source" in stage:
            if stage["source"] not in urls or any(key in stage for key in ("objective", "honor", "rankPoints")):
                raise ValueError("Identity-only stages need a specific source and no unconfirmed objectives or rewards.")
        elif not stage["objective"].strip() or not valid_item_ids([stage["honor"]]) or not valid_item_ids([stage["rankPoints"]]):
            raise ValueError("Published stages need a reviewed objective and positive published reward amounts.")
    outdoor = journey["outdoor"]
    if (not valid_route_point(outdoor, {"quest", "name", "map", "x", "y", "source"})
            or outdoor["source"] not in urls or outdoor["quest"] not in journey["quests"]
            or any(outdoor["quest"] in match["quests"] or outdoor["map"] == match["map"] for match in journey["battlegrounds"])):
        raise ValueError("The outdoor PvP approach needs a reviewed map and a distinct journey stage.")
    giver = journey["giver"]
    if (any(giver[key] not in urls for key in ("source", "questSource", "flightNodeSource", "offerCheckSource"))
            or not valid_route_point(giver, {"id", "name", "site", "map", "x", "y", "quests", "source", "questSource",
                                             "flightNodes", "flightNodeSource", "offerCheckThrough", "offerCheckSource"})
            or set(giver["flightNodes"]) != set(factions) or not valid_item_ids(list(giver["flightNodes"].values()))
            or not valid_item_ids([giver["id"]]) or not isinstance(giver["site"], str) or not giver["site"].strip()
            or not valid_item_ids(giver["quests"]) or not set(giver["quests"]).issubset(journey["quests"])
            or type(giver["offerCheckThrough"]) is not int or not 0 <= giver["offerCheckThrough"] <= len(giver["quests"])
            or giver["quests"] != [quest for quest in journey["quests"] if quest in giver["quests"]]
            or journey["duelSource"] not in urls or journey["duelQuest"] not in giver["quests"]):
        raise ValueError("Reviewed PvP quest giver guidance needs a sourced destination and exact quest associations.")
    mark_groups = pack["pvpMarkQuests"]
    mark_quests = [quest["id"] for group in mark_groups for quest in group["quests"]]
    if (len(mark_groups) != len(factions) or {group["faction"] for group in mark_groups} != set(factions)
            or not valid_item_ids(mark_quests + journey["quests"])
            or any(not group["quests"] or not group["giver"].strip()
                   or any(quest["source"] not in urls for quest in group["quests"]) for group in mark_groups)):
        raise ValueError("PvP mark exchanges need distinct sourced quest identities for both factions.")
    battlegrounds = journey["battlegrounds"]
    if not valid_item_ids([entry["id"] for entry in battlegrounds]) or not valid_item_ids([entry["map"] for entry in battlegrounds]):
        raise ValueError("Each journey battleground needs distinct queue and UI map identities.")
    if (any(journey[key] not in urls for key in ("iconSource", "artSource"))
            or not valid_item_ids([journey["duelIcon"]] + [entry["icon"] for entry in battlegrounds])
            or not valid_item_ids([entry["art"] for entry in battlegrounds])):
        raise ValueError("Field of Honor visuals require reviewed client texture references.")
    battleground_ids = {entry["id"] for entry in battlegrounds}
    pvp_legacy = legacy["pvp"]
    criterion_fields = {"rankCriterion", "rankAsset", "reputationCriterion", "exaltedAmount"}
    ranks, reputations = pvp_legacy["ranks"], pvp_legacy["reputations"]
    if (set(pvp_legacy) != criterion_fields | {"ranks", "reputations"}
            or not valid_item_ids([pvp_legacy[key] for key in criterion_fields])
            or not valid_item_ids([row["rank"] for row in ranks])
            or not valid_item_ids([row["battleground"] for row in reputations])
            or any(set(row) != {"rank", "achievements"} for row in ranks)
            or any(set(row) != {"battleground", "achievements", "factions"} for row in reputations)
            or any(row["battleground"] not in battleground_ids or set(row["factions"]) != set(factions) for row in reputations)
            or not valid_item_ids([faction for row in reputations for faction in row["factions"].values()])
            or not valid_item_ids([achievement for row in ranks + reputations for achievement in row["achievements"]])
            or any(len(row["achievements"]) != 2 for row in ranks + reputations)):
        raise ValueError("PvP Legacy guidance needs distinct rank and reputation challenges, faction branches and supported queues.")
    cloaks = pack["pvpCloaks"]
    variants = cloaks["variants"]
    cloak_ids = [item for variant in variants for item in variant["items"].values()]
    if (not valid_pvp_mark_reward(cloaks, urls, battleground_ids) or cloaks["itemSource"] not in urls
            or not valid_item_ids(cloak_ids)):
        raise ValueError("Rank 3 PvP cloak guidance needs sourced rank, item and battleground mark identities.")
    for variant in variants:
        if (set(variant["items"]) != set(factions) or set(variant["sources"]) != set(factions) or not variant["name"].strip()
                or any(url not in urls for url in variant["sources"].values()) or not valid_positive_stats(variant["stats"])):
            raise ValueError("Each PvP cloak needs both faction variants and sourced positive gear stats.")
    necklaces = pack["pvpNecklaces"]
    necklace_profiles = necklaces["factions"]
    accessory_ids = cloak_ids + [profile["item"] for profile in factions.values()]
    if (not valid_pvp_mark_reward(necklaces, urls, battleground_ids)
            or necklaces["requiredRank"] <= cloaks["requiredRank"] or set(necklace_profiles) != set(factions)
            or not valid_positive_stats(necklaces["stats"])
            or not valid_item_ids(accessory_ids + [profile["item"] for profile in necklace_profiles.values()])
            or any(not profile["name"].strip() or profile["source"] not in urls for profile in necklace_profiles.values())):
        raise ValueError("Rank 4 PvP necklace guidance needs both sourced items, stats and battleground mark terms.")
    armor = pack["pvpArmor"]
    armor_vendors, armor_marks = armor["vendors"], armor["marks"]
    if (armor["itemSource"] not in urls or type(armor["quality"]) is not int or armor["quality"] <= 0
            or type(armor["minimumLevel"]) is not int or not 0 < armor["minimumLevel"] <= pack["levelCap"]
            or set(armor_vendors) != set(factions) or len(armor_marks) != 4
            or not valid_item_ids([mark["item"] for mark in armor_marks])
            or not valid_item_ids([mark["battleground"] for mark in armor_marks])
            or not set(mark["battleground"] for mark in armor_marks).issubset(battleground_ids)
            or not valid_item_ids([vendor["id"] for vendor in armor_vendors.values()])):
        raise ValueError("PvP armor guidance needs both quartermasters, sourced equipment criteria and distinct marks.")
    for faction, vendor in armor_vendors.items():
        if (not valid_route_point(vendor, {"id", "name", "map", "x", "y", "source"}) or vendor["source"] not in urls
                or vendor["map"] != factions[faction]["vendor"]["map"]):
            raise ValueError("Each armor quartermaster needs a reviewed point in its faction capital.")
    if any(not isinstance(mark["name"], str) or not mark["name"].strip() or mark["source"] not in urls for mark in armor_marks):
        raise ValueError("Each recognized PvP armor mark needs a name and provenance.")
    seal_pack = pack["pvpSeals"]
    seals = seal_pack["seals"]
    slot_ranks = {
        "WristSlot": 8, "WaistSlot": 8, "FeetSlot": 9, "HandsSlot": 10,
        "ShoulderSlot": 12, "LegsSlot": 12, "ChestSlot": 13, "HeadSlot": 13,
    }
    seal_ids = [seal["item"] for seal in seals]
    seal_bases = [item for seal in seals for item in seal["baseItems"]]
    if (seal_pack["baseLevel"] != 60 or any(seal_pack[field] not in urls for field in ("baseSource", "offerSource"))
            or len(seals) != len(slot_ranks) or {seal["slot"]: seal["rank"] for seal in seals} != slot_ranks
            or not valid_item_ids(seal_ids + seal_bases)
            or any(len(seal["baseItems"]) != (29 if seal["slot"] == "HeadSlot" else 30)
                   or not isinstance(seal["name"], str) or not seal["name"].strip()
                   or not valid_item_ids([seal["honor"]]) for seal in seals)):
        raise ValueError("PvP seals need sourced base armor, distinct item identities and the reviewed slot requirements.")
    weapons = pack["pvpWeapons"]
    weapon_factions, weapon_offers = weapons["factions"], weapons["offers"]
    offer_counts = {"weapon": 12, "offHand": 4, "twoHand": 6}
    if (weapons["requiredRank"] != 14 or weapons["itemLevel"] != 65 or weapons["itemSource"] not in urls
            or set(weapon_factions) != set(factions) or set(weapon_offers) != set(offer_counts)
            or any(terms["mark"] not in (20560, 274895)
                   or not valid_item_ids([terms["honor"], terms["quantity"]]) for terms in weapon_offers.values())):
        raise ValueError("PvP weapons need both factions and sourced Rank 14 offer terms.")
    weapon_ids = []
    for faction, profile in weapon_factions.items():
        vendor, item_groups = profile["vendor"], profile["items"]
        if (not valid_route_point(vendor, {"id", "name", "map", "x", "y", "source"}) or vendor["source"] not in urls
                or not valid_item_ids([vendor["id"]]) or vendor["map"] != armor_vendors[faction]["map"]
                or {kind: len(items) for kind, items in item_groups.items()} != offer_counts):
            raise ValueError("Each faction needs a reviewed weapons quartermaster and all expected offer groups.")
        weapon_ids.extend(item for items in item_groups.values() for item in items)
    if not valid_item_ids(weapon_ids + seal_ids + cloak_ids) or not valid_item_ids(
            [profile["vendor"]["id"] for profile in weapon_factions.values()] + [v["id"] for v in armor_vendors.values()]):
        raise ValueError("Rank 14 offers and quartermasters need distinct identities.")
    unmapped = set(journey["quests"])
    master_ids, capital_factions = [], {}
    for entry in battlegrounds:
        if (entry["source"] not in urls or type(entry["rankPoints"]) is not bool or not valid_item_ids(entry["quests"])
                or not unmapped.issuperset(entry["quests"])):
            raise ValueError("Each matched journey quest needs one sourced battleground.")
        unmapped.difference_update(entry["quests"])
        masters = entry.get("battlemasters")
        if masters is None:
            continue
        if (not isinstance(masters["name"], str) or not masters["name"].strip() or masters["source"] not in urls
                or not valid_item_ids([stop["map"] for stop in masters["venues"]])):
            raise ValueError("Battlemaster guidance needs a sourced battleground and unique capital maps.")
        for stop in masters["venues"]:
            if (not valid_route_point(stop, {"id", "map", "faction", "name", "x", "y"})
                    or stop["faction"] not in ("Alliance", "Horde")
                    or capital_factions.setdefault(stop["map"], stop["faction"]) != stop["faction"]):
                raise ValueError("A Battlemaster needs a valid local point and consistent faction access.")
            master_ids.append(stop["id"])
    if not valid_item_ids(master_ids):
        raise ValueError("Capital Battlemasters need unique NPC identities.")
    local_vendor_ids = set()
    for section in ("repairVendors", "goldVendors"):
        profile = pack[section]
        if any(profile[key] not in urls for key in ("mapSource", "reputationSource")) or not profile["venues"]:
            raise ValueError("Merchant guidance needs sourced maps, reputation and vendors.")
        for vendor in profile["venues"]:
            fields = {"id", "name", "map", "x", "y", "reputation", "source"}
            if "faction" in vendor:
                fields.add("faction")
            if (not valid_route_point(vendor, fields)
                    or any(type(vendor[key]) is not int or vendor[key] <= 0 for key in ("id", "reputation"))
                    or vendor["id"] in local_vendor_ids or vendor["source"] not in urls
                    or ("faction" in vendor and vendor["faction"] not in ("Alliance", "Horde"))):
                raise ValueError("A local merchant needs a unique ID, sourced map point and scoped access.")
            local_vendor_ids.add(vendor["id"])
    dungeon_sets = pack["dungeonSets"]
    if not dungeon_sets["sets"] or any(
        dungeon_sets[key] not in urls for key in ("membershipSource", "thresholdSource", "slotSource")
    ):
        raise ValueError("Dungeon set comparisons need sourced identity, thresholds and equipment slots.")
    set_ids = set()
    for profile in dungeon_sets["sets"]:
        thresholds = profile["thresholds"]
        if (type(profile["id"]) is not int or profile["id"] <= 0 or profile["id"] in set_ids
                or not isinstance(profile["name"], str) or not profile["name"].strip() or not valid_item_ids(thresholds)
                or thresholds != sorted(thresholds) or thresholds[0] < 2 or thresholds[-1] > 8):
            raise ValueError("Each dungeon set comparison needs a distinct ID and ordered piece thresholds.")
        set_ids.add(profile["id"])
    validate_dungeon_set_acquisition(dungeon_sets["acquisition"], pack["classes"], set_ids, pack["weeklyDungeons"], urls)
    validate_dungeon_wrist(dungeon_sets["wristUpgrade"], pack["classes"], urls)
    validate_dungeon_belt(dungeon_sets["beltChain"], pack["classes"], urls)
    validate_dungeon_anthion(dungeon_sets["anthionChain"], pack["classes"], urls)
    validate_dungeon_bodley(dungeon_sets["bodleyChain"], pack["classes"], urls)
    depths = dungeon_sets["bodleyChain"]["approaches"]["depths"]
    key_targets = {(depths["instance"], forge["hammer"]["boss"])}
    key_targets.update((route["map"], route["boss"]) for entrance in pack["weeklyDungeons"]["entrances"]
                       if (route := entrance.get("acquisition")))
    validate_dungeon_timing(pack["dungeonTiming"], dungeon_sets["acquisition"], pack["weeklyDungeons"],
                            spelunker_targets, key_targets, urls)
    raid_release = pack["raidRelease"]
    raid_maps = [raid["map"] for raid in raid_release["raids"].values()]
    if (raid_release["source"] not in urls or type(raid_release["opensAt"]) is not int
            or raid_release["opensAt"] <= 0 or not valid_item_ids(raid_maps)
            or type(raid_release["minimumLevel"]) is not int or raid_release["minimumLevel"] < 1
            or not raid_release["openingLabel"].strip() or raid_release["approachUiMapSource"] not in urls):
        raise ValueError("Raid release needs a sourced opening time, level and distinct native maps.")
    for key, raid in raid_release["raids"].items():
        if (not re.fullmatch(r"[a-z]+", key) or raid["mapSource"] not in urls
                or type(raid["size"]) is not int or not 2 <= raid["size"] <= 40
                or any(not isinstance(raid[name], str) or not raid[name].strip() for name in ("name", "area"))
                or ("accessItem" in raid and not valid_item_ids([raid["accessItem"]]))):
            raise ValueError(f"Invalid raid profile {key}.")
        approaches = raid["approaches"]
        if not isinstance(approaches, list) or not approaches:
            raise ValueError(f"Raid {key} needs sourced approach areas.")
        seen_approaches = set()
        for approach in approaches:
            map_kind = "uiMap" if "uiMap" in approach else "instanceMap"
            map_id = approach.get(map_kind)
            identity = map_kind, map_id
            if (set(approach) != {"name", map_kind} or not valid_item_ids([map_id])
                    or identity in seen_approaches or (map_kind == "instanceMap" and map_id in raid_maps)
                    or not isinstance(approach["name"], str) or not approach["name"].strip()):
                raise ValueError(f"Raid {key} needs distinct named UI or party instance maps for each approach.")
            seen_approaches.add(identity)
    hyjal_chain = raid_release["raids"]["hyjal"]["reputationChain"]
    hyjal_stages = hyjal_chain["stages"]
    if (hyjal_chain["idSource"] not in urls or len(hyjal_stages) != 3
            or not valid_item_ids([stage["id"] for stage in hyjal_stages])
            or any(stage["source"] not in urls or not stage["name"].strip() or not stage["objective"].strip()
                   or type(stage["objectiveCount"]) is not int or not 1 <= stage["objectiveCount"] <= 3
                   or not 1 <= len(stage["action"].split()) <= 3 for stage in hyjal_stages)):
        raise ValueError("The Hyjal Summit reputation chain needs three sourced, distinct quests and compact actions.")
    validate_tier_sets(pack["tierOne"], pack["classes"], set_ids, raid_release["raids"], pack["weeklyDungeons"], urls)
    talent_profiles = pack["classTalents"]
    talents = talent_profiles["classes"]
    if talent_profiles["source"] not in urls or set(talents) != set(pack["classes"]):
        raise ValueError("Combat talent groups require a pinned source and all manifest classes.")
    if not valid_item_ids([profile["tree"] for profile in talents.values()]):
        raise ValueError("Combat class talent trees must have distinct positive identities.")
    groups = [group for profile in talents.values() for group in profile["groups"]]
    if not valid_item_ids([group["id"] for group in groups]) or not valid_item_ids([group["skill"] for group in groups]):
        raise ValueError("Combat talent groups and skill lines must have distinct positive identities.")
    for token, profile in talents.items():
        variants = {row["id"] for row in pack["tierOne"]["classes"][token]["variants"]}
        role_sets = profile.get("roles", {})
        branch_sets = [group.get("sets", []) for group in profile["groups"]]
        if len(branch_sets) != 3 or set(role_sets) - {"tank", "healer", "damage"}:
            raise ValueError(f"{token} requires three talent groups and verified role choices.")
        if any(ids and (not valid_item_ids(ids) or not set(ids) <= variants)
               for ids in [*branch_sets, *role_sets.values()]):
            raise ValueError(f"{token} talent hints must refer to its own Tier 1 variants.")
        if len(variants) > 1 and (set().union(*branch_sets) != variants or set().union(*role_sets.values()) != variants):
            raise ValueError(f"{token} needs complete branch and role links for its Tier 1 variants.")
    weapons = pack["weaponProficiencies"]
    if (weapons["source"] not in urls or not weapons["skills"]
            or any(not re.fullmatch(r"[A-Za-z][A-Za-z0-9]*", family) or type(skill) is not int or skill <= 0
                   for family, skill in weapons["skills"].items())):
        raise ValueError("Weapon skills need sourced subclass names and positive skill-line identifiers.")
    if (weapons.get("formSource") not in urls or weapons.get("formMechanicsSource") not in urls
            or weapons.get("feralForms") != {"1": "Cat Form", "5": "Bear Form", "8": "Dire Bear Form"}):
        raise ValueError("Feral weapon comparisons need sourced Forever form identities and attack mechanics.")
    flight_nodes = validate_flight_network(pack["flightNetwork"], urls)
    flight_factions = {node_id: node["faction"] for node_id, node in flight_nodes.items()}
    assignment_maps = {}
    for node in flight_nodes.values():
        master = node["master"]
        if assignment_maps.setdefault(master["assignment"], master["map"]) != master["map"]:
            raise ValueError("A flight master assignment must belong to one UI map.")
    farm_maps = {str(area["map"]) for area in pack["runecloth"]["areas"]}
    farm_maps.update(str(site["map"]) for herb in pack["herbalism"]["herbs"] for site in herb["sites"])
    farm_maps.update(str(area["map"]) for area in pack["mining"]["areas"])
    farm_maps.update(str(area["map"]) for area in pack["skinning"]["areas"])
    gold_nodes = pack["goldFlightNodes"]
    if (not gold_nodes or any(map_id not in farm_maps
            or set(nodes) != {"Alliance", "Horde"}
            or any(type(node) is not int or flight_factions.get(node) not in (faction, "Neutral")
                   or flight_nodes[node]["master"]["map"] != int(map_id) for faction, node in nodes.items())
            for map_id, nodes in gold_nodes.items())):
        raise ValueError("Gold travel needs reviewed farm maps and known flight nodes for both factions.")
    transport_directions = set()
    transport_stops = set()
    for transport in pack["transportRoutes"]:
        faction, mode = transport["faction"], transport["mode"]
        start, end = transport["fromMap"], transport["toMap"]
        markers = ("fromTrigger", "toTrigger") if mode == "portal" else ("fromPathNode", "toPathNode")
        stops = [transport.get(field) for field in markers]
        if (faction not in {"Alliance", "Horde", "Neutral"} or mode not in {"boat", "zeppelin", "skycutter", "portal"}
                or not valid_item_ids([start, end]) or not valid_item_ids(stops)
                or transport["source"] not in urls
                or any(not isinstance(transport[field], str) or not transport[field].strip()
                       for field in ("fromStop", "toStop"))):
            raise ValueError("Passenger transport needs scoped maps, distinct stops and a source.")
        if mode == "portal":
            if transport.get("triggerSource") not in urls or "path" in transport:
                raise ValueError("A portal needs a sourced area trigger at each end.")
        elif not valid_item_ids([transport.get("path")]):
            raise ValueError("A passenger service needs a reviewed native path.")
        if "fromArea" in transport and (not valid_item_ids([transport["fromArea"]]) or transport.get("areaSource") not in urls):
            raise ValueError("An area-scoped departure needs a sourced area ID.")
        if "transferOnly" in transport and transport["transferOnly"] is not True:
            raise ValueError("A transfer-only link must explicitly require an onward connection.")
        if not valid_transport_point(transport.get("fromPoint")) or pack["transportMapSource"] not in urls:
            raise ValueError("A boarding bearing needs a sourced map assignment and normalized departure coordinates.")
        assignment = transport["fromPoint"]["assignment"]
        if assignment_maps.setdefault(assignment, start) != start:
            raise ValueError("A boarding point uses an assignment belonging to a different UI map.")
        factions = ("Alliance", "Horde") if faction == "Neutral" else (faction,)
        feeders = transport.get("fromFlightNodes")
        if "fromFlightNodes" in transport and (not isinstance(feeders, dict) or not feeders
                or set(feeders) - set(factions) or transport.get("flightNodeSource") not in urls
                or any(type(node) is not int or flight_factions.get(node) not in (side, "Neutral")
                       or flight_nodes[node]["master"]["map"] != start for side, node in feeders.items())):
            raise ValueError("A crossing flight connection needs a current node in its departure map and faction.")
        scoped_directions = {(side, start, end) for side in factions}
        if scoped_directions & transport_directions:
            raise ValueError("More than one passenger service matches the same directed maps and faction.")
        transport_directions.update(scoped_directions)
        transport_stops.update(zip((start, end), stops))
    directions = set()
    for corridor in pack["flightCorridors"]:
        route = corridor["faction"], corridor["fromMap"], corridor["toMap"]
        faction, start, end = route
        if (faction not in {"Alliance", "Horde"} or type(start) is not int or type(end) is not int
                or min(start, end) < 1 or start == end or route in directions or corridor["source"] not in urls
                or any(not isinstance(corridor[name], str) or not corridor[name].strip()
                       for name in ("fromNode", "toNode"))):
            raise ValueError("A flight corridor needs distinct map frames, named ends and a sourced direction.")
        directions.add(route)
        if not corridor.get("onward"):
            continue
        origin, landing = corridor.get("fromID"), corridor.get("toID")
        point = corridor.get("fromPoint")
        if (corridor["onward"] is not True or not valid_item_ids([origin, landing])
                or not valid_transport_point(point) or pack["transportMapSource"] not in urls):
            raise ValueError("An onward flight needs exact node identities and a sourced local departure point.")
        if (flight_factions.get(origin) not in (faction, "Neutral")
                or flight_factions.get(landing) not in (faction, "Neutral")
                or flight_nodes[landing]["master"]["map"] != end):
            raise ValueError("An onward flight needs current faction-compatible nodes in the reviewed flight graph.")
        approach = corridor.get("approach")
        master = flight_nodes[origin]["master"]
        # The Durotar road approach is authored in a different map from its flight master.
        if (assignment_maps.get(point["assignment"]) != start
                or (master["map"] != start and not (isinstance(approach, str) and approach.strip()))):
            raise ValueError("An onward flight uses an unverified departure map assignment.")
        if not has_flight_path(flight_nodes, origin, landing, faction):
            raise ValueError("An onward flight needs a current directed path to its landing.")
    assigned_stops = set()
    for transfer in pack["transportTransfers"]:
        if (set(transfer) != {"map", "stops", "source"} or transfer["source"] not in urls
                or not valid_item_ids([transfer["map"]]) or not valid_item_ids(transfer["stops"])
                or len(transfer["stops"]) < 2):
            raise ValueError("Each transfer needs two or more sourced stops within one map.")
        stops = {(transfer["map"], stop) for stop in transfer["stops"]}
        if not stops <= transport_stops or stops & assigned_stops:
            raise ValueError("A transfer must group distinct known stops in the same port.")
        assigned_stops.update(stops)
    tram = pack["deeprunTram"]
    cities = tram["cities"]
    if (set(tram) != {"instance", "source", "triggerSource", "mapSource", "cities"}
            or not valid_item_ids([tram["instance"]])
            or not all(tram[key] in urls for key in ("source", "triggerSource", "mapSource"))
            or pack["transportMapSource"] not in urls or len(cities) != 2
            or not valid_item_ids([city["map"] for city in cities])
            or not valid_item_ids([city["entranceTrigger"] for city in cities] + [city["exit"]["trigger"] for city in cities])
            or any(set(city) != {"map", "name", "district", "entranceTrigger", "entrance", "exit"}
                   or not valid_transport_point(city["entrance"])
                   or any(not isinstance(city[key], str) or not city[key].strip() for key in ("name", "district"))
                   or set(city["exit"]) != {"trigger", "north", "west", "height"}
                   or any(type(city["exit"][axis]) not in (int, float) or not math.isfinite(city["exit"][axis])
                          for axis in ("north", "west", "height")) for city in cities)):
        raise ValueError("Deeprun Tram needs two distinct city approaches and sourced interior exits.")
    ferry = pack["feathermoonFerry"]
    shores = ferry["shores"]
    if (set(ferry) != {"map", "path", "seaArea", "source", "shores"}
            or not valid_item_ids([ferry["map"], ferry["path"], ferry["seaArea"]])
            or ferry["source"] not in urls or len(shores) != 2
            or not valid_item_ids([shore["stop"] for shore in shores])
            or not valid_item_ids([ferry["seaArea"]] + [area for shore in shores for area in shore["areas"]])
            or any(set(shore) != {"name", "dock", "stop", "point", "areas", "land"}
                   or not valid_transport_point(shore["point"]) or not shore["areas"] or not shore["land"]
                   or any(not isinstance(shore[key], str) or not shore[key].strip() for key in ("name", "dock"))
                   or any(len(box) != 4 or not all(type(value) in (int, float) and 0 < value < 1 for value in box)
                          or not (box[0] < box[2] and box[1] < box[3]) for box in shore["land"])
                   for shore in shores)
            or shores[0]["point"]["assignment"] != shores[1]["point"]["assignment"]):
        raise ValueError("Feathermoon ferry needs two sourced shore approaches in the same map assignment.")
    recall = pack["astralRecall"]
    if (type(recall["spell"]) is not int or recall["spell"] <= 0
            or recall["class"] not in pack["classes"] or recall["source"] not in urls):
        raise ValueError("The return spell needs a sourced identifier and class scope.")
    druid_teleport = pack["druidTeleport"]
    if (druid_teleport["class"] not in pack["classes"]
            or any(druid_teleport[key] not in urls for key in ("source", "mapSource"))
            or any(type(druid_teleport[key]) is not int or druid_teleport[key] <= 0 for key in ("map", "spell", "level"))
            or any(not isinstance(druid_teleport[key], str) or not druid_teleport[key].strip()
                   for key in ("name", "spellName"))):
        raise ValueError("Moonglade teleport needs a sourced map, class and spell.")
    teleports = pack["mageTeleports"]
    if (teleports["class"] not in pack["classes"] or not teleports["destinations"]
            or any(type(teleports[key]) is not int or teleports[key] <= 0 for key in ("reagent", "reagentCount"))
            or any(teleports[key] not in urls for key in ("mapSource", "reagentSource"))):
        raise ValueError("Capital teleports need a class, sourced maps and a sourced reagent.")
    teleport_maps, teleport_spells = set(), set()
    for city in teleports["destinations"]:
        if (any(type(city[key]) is not int or city[key] <= 0 for key in ("map", "spell", "level"))
                or city["map"] in teleport_maps or city["spell"] in teleport_spells
                or city["faction"] not in {"Alliance", "Horde"}
                or any(not isinstance(city[key], str) or not city[key].strip() for key in ("name", "spellName"))):
            raise ValueError("Each capital teleport needs a unique spell and map with explicit faction and level.")
        teleport_maps.add(city["map"])
        teleport_spells.add(city["spell"])
    if type(pack["tradeCurrency"]) is not int or pack["tradeCurrency"] <= 0:
        raise ValueError("Trade guidance needs the scoped currency identifier.")
    undermine_gear = pack["undermineGear"]
    if (set(undermine_gear) != {"currency", "source", "earningSource", "lootSource", "daily"}
            or not valid_item_ids([undermine_gear["currency"]])
            or undermine_gear["currency"] in (pack["tradeCurrency"], pack["pvpInsignia"]["honorCurrency"])
            or any(undermine_gear[key] not in urls for key in ("source", "earningSource", "lootSource"))):
        raise ValueError("Undermine equipment guidance needs a distinct sourced currency.")
    daily_reals = undermine_gear["daily"]
    real_rows = daily_reals["encounters"]
    named_maps = daily_reals["instances"]
    encounter_maps = {row["id"]: str(row["map"]) for row in pack["dungeonTiming"]["encounters"]}
    if (set(daily_reals) != {"flagSource", "questSource", "effectSource", "instances", "encounters"}
            or any(daily_reals[key] not in urls for key in ("flagSource", "questSource", "effectSource"))
            or not valid_item_ids([row["encounter"] for row in real_rows])
            or not valid_item_ids([row["flag"] for row in real_rows])
            or not valid_item_ids([row["effect"] for row in real_rows if "effect" in row])
            or any(set(row) not in ({"encounter", "flag"}, {"encounter", "flag", "effect"}) for row in real_rows)
            or set(named_maps) != {encounter_maps.get(row["encounter"]) for row in real_rows}
            or any(not isinstance(name, str) or not name.strip() for name in named_maps.values())):
        raise ValueError("Daily Real review needs distinct flags, scoped encounters and versioned sources.")
    for chain in pack["questChains"]:
        level = chain["minimumLevel"]
        stages = chain["stages"]
        if (chain["id"] in chain_ids or chain["source"] not in urls or type(level) is not int or level < 1
                or type(chain.get("requiresPickupEvidence", False)) is not bool
                or not chain["factions"] or set(chain["factions"]) - {"Alliance", "Horde"} or len(stages) < 2):
            raise ValueError("A quest chain needs sourced identifiers and applicability.")
        chain_ids.add(chain["id"])
        if "rewardItem" in chain and (type(chain["rewardItem"]) is not int or chain["rewardItem"] <= 0
                or not chain.get("title") or not chain.get("rewardName") or len(stages[-1]["quests"]) != 1):
            raise ValueError(f"Invalid reward boundary for chain {chain['id']}.")
        if "reputation" in chain:
            if (type(chain["reputation"]) is not int or chain["reputation"] <= 0
                    or "rewardItem" in chain or not chain.get("title") or len(chain["factions"]) != 1 or "camp" not in chain):
                raise ValueError(f"Invalid faction or camp scope for chain {chain['id']}.")
        if "camp" in chain:
            camp = chain["camp"]
            if (not valid_route_point(camp, {"name", "map", "x", "y", "giverID", "source", "mapSource"})
                    or type(camp["giverID"]) is not int or camp["giverID"] <= 0
                    or any(camp[key] not in urls for key in ("source", "mapSource"))):
                raise ValueError(f"Invalid camp location for chain {chain['id']}.")
        if "followUp" in chain:
            follow_up = chain["followUp"]
            strings = ("title", "pickup", "handIn")
            identifiers = ("id", "objectiveCount")
            sources = ("source",)
            if (has_trade_follow_up or "reputation" not in chain or not isinstance(follow_up, dict)
                    or set(follow_up) != {*strings, *identifiers, *sources, "activity"}
                    or any(not isinstance(follow_up[key], str) or not follow_up[key].strip() for key in strings + sources)
                    or any(follow_up[key] not in urls for key in sources)
                    or any(type(follow_up[key]) is not int or follow_up[key] < 1 for key in identifiers)
                    or follow_up["id"] in seen or follow_up["activity"] != "writs"):
                raise ValueError(f"Invalid authored trade follow-up for chain {chain['id']}.")
            has_trade_follow_up = True
            seen.add(follow_up["id"])
        for index, stage in enumerate(stages):
            quests = stage["quests"]
            if (not quests or type(stage.get("any", False)) is not bool or (stage.get("any") and len(quests) < 2)
                    or ("rewardItem" not in chain and len(quests) != 1)):
                raise ValueError(f"Invalid quest stage in chain {chain['id']}.")
            if "acceptNextStarter" in stage:
                next_quests = stages[index + 1]["quests"] if index + 1 < len(stages) else []
                if (stage["acceptNextStarter"] is not True or len(quests) != 1 or quests[0].get("source") not in urls
                        or len(next_quests) != 1 or "startItem" not in next_quests[0]):
                    raise ValueError(f"An introductory stage needs a sourced prerequisite and an item-started next quest in {chain['id']}.")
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
                if "handInItems" in quest and (quest.get("source") not in urls or not valid_quest_items(quest["handInItems"])):
                    raise ValueError(f"Invalid carried hand-in requirements for quest {quest_id}.")
                if "objectiveSupplies" in quest:
                    supplies = quest["objectiveSupplies"]
                    if (quest.get("source") not in urls or not isinstance(supplies, dict)
                            or set(supplies) not in ({"items"}, {"items", "container", "name"})
                            or not valid_quest_items(supplies["items"])):
                        raise ValueError(f"Invalid objective supplies for quest {quest_id}.")
                    if "container" in supplies and (type(supplies["container"]) is not int or supplies["container"] < 1
                            or supplies["container"] in {item["id"] for item in supplies["items"]}
                            or not isinstance(supplies["name"], str) or not supplies["name"].strip()):
                        raise ValueError(f"Invalid objective supply container for quest {quest_id}.")
                seen.add(quest_id)
    unlocks = {quest["id"]: (chain, quest) for chain in pack["questChains"] if chain.get("rewardItem")
               for stage in chain["stages"] for quest in stage["quests"]}
    captioned = set()
    for caption in pack.get("unlockCaptions", []):
        if (not isinstance(caption, dict) or set(caption) != {"quest", "pickup", "turnIn", "source", "items"}
                or caption["quest"] not in unlocks or caption["quest"] in captioned):
            raise ValueError("Unlock captions need one supported stage.")
        captioned.add(caption["quest"])
        chain, quest = unlocks[caption["quest"]]
        rows = caption["items"]
        required = {item["id"] for item in quest.get("handInItems", [])}
        if (caption["source"] != chain.get("source") or caption["source"] not in urls
                or not isinstance(rows, list) or any(not isinstance(row, dict) or set(row) != {"id", "sourceName"} for row in rows)
                or not valid_item_ids([row["id"] for row in rows]) or not {row["id"] for row in rows} <= required
                or any(not isinstance(label, str) or not label.strip() or any(c in label for c in "|\r\n")
                       for label in [caption["pickup"], caption["turnIn"], *(row["sourceName"] for row in rows)])):
            raise ValueError("Unlock captions must identify sourced names and distinct required items.")
    watchers = pack["watchers"]
    barrow_chain = next((chain for chain in pack["questChains"] if chain["id"] == watchers["chain"]), None)
    shards, owl, filigree = watchers["shards"], watchers["owl"], watchers["filigree"]
    if (not barrow_chain or not barrow_chain.get("rewardItem") or not barrow_chain.get("camp")
            or set(barrow_chain["factions"]) != {"Alliance", "Horde"} or barrow_chain["minimumLevel"] != pack["levelCap"]
            or barrow_chain.get("reputation") is not None or len(barrow_chain["stages"]) != 2
            or not isinstance(watchers["prison"], str) or not watchers["prison"].strip()
            or not valid_quest_items([{"id": row["id"], "name": row["name"], "quantity": 1} for row in shards])
            or len(shards) != 5 or owl["quest"] in seen
            or not valid_item_ids([watchers["reputation"], watchers["combineSpell"], owl["quest"], owl["item"],
                                  filigree["id"], filigree["vendorID"], *[row["id"] for row in shards]])
            or type(owl["reward"]) is not int or owl["reward"] <= 0 or not owl["name"].strip()
            or type(filigree["standing"]) is not int or not 1 <= filigree["standing"] <= 8
            or not filigree["standingName"].strip() or not filigree["vendor"].strip()
            or any(watchers[field] not in urls for field in ("broochSource", "previewSource", "itemSource", "linkSource", "effectSource"))
            or any(url not in urls for url in (owl["source"], filigree["source"], filigree["vendorSource"]))):
        raise ValueError("The Watchers guide needs a distinct quest chain, sourced shards, reputation and items.")
    seen.add(owl["quest"])
    writs = pack["writs"]
    starters = writs["entries"]
    writ_quests = [row["quest"] for row in starters]
    writ_recipes = {recipe["id"]: recipe for recipe in pack["recipes"] if recipe.get("castSeconds")
                    and not recipe.get("rollingCooldown") and recipe.get("outputPerCraft", 1) == 1}
    if (set(writs) != {"itemSource", "questSource", "ruleSource", "entries"}
            or any(writs[key] not in urls for key in ("itemSource", "questSource", "ruleSource"))
            or not 1 <= len(starters) <= 200 or not valid_item_ids(writ_quests)
            or seen.intersection(writ_quests) or not valid_item_ids([row["item"] for row in starters])
            or any(set(row) not in ({"item", "quest", "name"}, {"item", "quest", "name", "recipe", "goodsSource"})
                   or not isinstance(row["name"], str) or not row["name"].strip()
                   or ("recipe" in row and (row["goodsSource"] not in urls
                       or not valid_item_ids([row["recipe"]]) or row["recipe"] not in writ_recipes
                       or writ_recipes[row["recipe"]]["name"] != row["name"])) for row in starters)):
        raise ValueError("Craftsman's Writs need sourced, distinct native starter and quest identities.")
    seen.update(writ_quests)
    argent = pack["argentDawn"]
    argent_items, argent_camps, argent_farm = argent["exchanges"], argent["camps"], argent["farm"]
    class_quest = argent["classQuest"]
    if (not valid_item_ids([argent["faction"]] + argent["trinkets"])
            or argent["commissionItem"] not in argent["trinkets"]
            or not isinstance(argent["name"], str) or not argent["name"].strip()
            or type(argent["minimumLevel"]) is not int or not 1 <= argent["minimumLevel"] <= pack["levelCap"]
            or any(argent[key] not in urls for key in ("source", "mapSource"))
            or len(argent_items) != 3
            or not valid_quest_items([{"id": row["item"], "quantity": row["quantity"]} for row in argent_items])
            or any(not isinstance(row["itemName"], str) or not row["itemName"].strip() for row in argent_items)):
        raise ValueError("Argent Dawn guidance needs sourced trinkets and exact Scourgestone quantities.")
    if (len(argent_camps) != 3 or {camp["faction"] for camp in argent_camps} != {"Alliance", "Horde", "Both"}
            or not valid_item_ids([camp["map"] for camp in argent_camps])
            or not valid_item_ids([camp["giverID"] for camp in argent_camps])
            or not valid_item_ids([quest for camp in argent_camps for quest in [camp["commission"]] + camp["exchanges"]])
            or any(len(camp["exchanges"]) != len(argent_items) or camp["source"] not in urls
                   or not valid_route_point(camp, {"name", "giver", "giverID", "faction", "map", "x", "y", "commission", "exchanges", "source"})
                   or not isinstance(camp["giver"], str) or not camp["giver"].strip() for camp in argent_camps)):
        raise ValueError("Argent Dawn requires distinct camp, faction and quest identities with local points.")
    if (not valid_route_point(argent_farm, {"name", "map", "x", "y", "item", "source"})
            or argent_farm["source"] not in urls or argent_farm["item"] != argent_items[0]["item"]
            or not valid_item_ids([class_quest["id"]]) or class_quest["source"] not in urls
            or class_quest["class"] not in pack["classes"] or class_quest["item"] != argent_farm["item"]
            or not valid_quest_items([{"id": class_quest["item"], "quantity": class_quest["quantity"]}])):
        raise ValueError("Argent Dawn collection needs a sourced approach and the overlapping class requirement.")
    motes = pack["unstableMagic"]
    mote_sides = [motes["Alliance"], motes["Horde"]]
    mote_quests = [side[key] for side in mote_sides for key in ("intro", "exchange")]
    mote_fields = {"name", "map", "x", "y", "faction", "intro", "exchange", "giver", "giverID",
                   "tool", "toolName", "useLabel", "source", "giverSource"}
    if (not valid_item_ids(mote_quests) or seen.intersection(mote_quests)
            or not valid_item_ids([motes["item"], motes["aura"]] + [side["tool"] for side in mote_sides])
            or not valid_item_ids([side["faction"] for side in mote_sides])
            or not valid_item_ids([side["giverID"] for side in mote_sides])
            or not valid_item_ids([motes["farm"]["instance"]])
            or not valid_route_point(motes["farm"], {"name", "map", "x", "y", "mapSource", "source", "instance"})
            or not {motes[key] for key in ("bindingSource", "effectSource", "linkSource")} <= urls
            or not {motes["farm"][key] for key in ("source", "mapSource")} <= urls
            or any(type(motes[key]) is not int or motes[key] <= 0 for key in
                   ("introQuantity", "introReputation", "repeatQuantity", "repeatReputation"))
            or not 1 < motes["repeatBelow"] <= 8 or motes["repeatQuantity"] >= motes["introQuantity"]
            or any(not valid_route_point(side, mote_fields) or not {side["source"], side["giverSource"]} <= urls
                   or not all(isinstance(side[key], str) and side[key].strip() for key in ("giver", "toolName", "useLabel"))
                   or len(side["useLabel"].split()) > 3 for side in mote_sides)):
        raise ValueError("Unstable Magic requires distinct faction quest IDs, current binding and tool sources, and supported map approaches.")
    seen.update(mote_quests)
    mote_access = pack["moteAccess"]
    approach_fields = {"map", "name", "x", "y", "nearLabel", "travelLabel", "instruction"}
    if set(mote_access) != {"Alliance", "Horde"}:
        raise ValueError("Mote travel needs a scoped lead-in for each faction.")
    for faction, access in mote_access.items():
        flight, bounds = access["flight"], access["arrival"]
        stages = [access["first"], access["second"]]
        if "road" in access:
            stages.append(access["road"])
        if (access["faction"] != faction or not valid_item_ids([access["area"], flight["assignment"]])
                or not valid_route_point(flight, {"map", "name", "x", "y", "node", "assignment"})
                or flight_factions.get(flight["node"]) != faction or flight["map"] != stages[0]["map"]
                or stages[1]["map"] != motes[faction]["map"] or flight["map"] == stages[1]["map"]
                or (len(stages) == 3 and stages[2]["map"] != stages[1]["map"])
                or len(bounds) != 4 or not all(type(v) in (int, float) and 0 < v < 1 for v in bounds)
                or not (bounds[0] < bounds[2] and bounds[1] < bounds[3])
                or not {access[key] for key in ("routeSource", "firstSource", "secondSource")} <= urls
                or any(not valid_route_point(stage, approach_fields)
                       or not isinstance(stage["instruction"], str) or not stage["instruction"].strip()
                       or any(not isinstance(stage[key], str) or not 1 <= len(stage[key].split()) <= 3
                              for key in ("nearLabel", "travelLabel")) for stage in stages)):
            raise ValueError("Mote travel approaches require compatible maps, exact feeder nodes and sourced landmarks.")
    timbermaw = pack["timbermaw"]
    if (type(timbermaw["faction"]) is not int or timbermaw["faction"] < 1
            or not isinstance(timbermaw["name"], str) or not timbermaw["name"].strip()
            or not timbermaw["routes"]
            or any(timbermaw[key] not in urls for key in ("source", "mapSource", "routeSource"))):
        raise ValueError("Timbermaw guidance needs a sourced faction and local routes.")
    for route in timbermaw["routes"]:
        identifiers = ("intro", "introLevel", "id", "minimumLevel", "item", "quantity", "giverID", "map")
        if (any(type(route[key]) is not int or route[key] < 1 for key in identifiers)
                or route["intro"] == route["id"] or {route["intro"], route["id"]} & seen
                or route["introLevel"] > route["minimumLevel"]
                or any(type(route[axis]) not in (int, float) or not 0 <= route[axis] <= 1 for axis in ("x", "y"))
                or any(route[key] not in urls for key in ("introSource", "source", "itemSource", "giverSource"))
                or type(route.get("introExchange", False)) is not bool
                or ((route.get("introExchange") or "sequenceSource" in route) and route.get("sequenceSource") not in urls)
                or any(not isinstance(route[key], str) or not route[key].strip()
                       for key in ("introName", "itemName", "label", "sourceArea", "giver"))
                or not 1 <= len(route["label"].split()) <= 3):
            raise ValueError("Each Timbermaw route needs distinct quest IDs, a sourced item and a local giver.")
        if "dungeon" in route:
            dungeon = route["dungeon"]
            if (type(dungeon["map"]) is not int or dungeon["map"] < 1
                    or type(dungeon["partyLimit"]) is not int or dungeon["partyLimit"] < 2
                    or not valid_item_ids(dungeon["approachMaps"]) or route["map"] not in dungeon["approachMaps"]
                    or dungeon["mapSource"] not in urls or route.get("supplySource") not in urls):
                raise ValueError("Timbermaw dungeon supply needs a sourced game map and distinct local UI frames.")
        seen.update((route["intro"], route["id"]))
    weekly = pack["weeklyDungeons"]
    if (weekly["source"] not in urls or not weekly["quests"]
            or any(weekly[key] not in urls for key in ("mapSource", "dungeonSource", "uiMapSource"))
            or any(type(weekly[key]) is not int or weekly[key] < 1 for key in ("handInMap", "minimumLevel"))
            or any(not isinstance(weekly[key], str) or not weekly[key].strip() for key in ("giver", "destination"))):
        raise ValueError("Weekly dungeon guidance needs a sourced quest giver, destination and level scope.")
    giver = weekly["giverApproach"]
    reward = weekly["reward"]
    if (not isinstance(giver, dict) or set(giver) != {"id", "map", "x", "y"}
            or not valid_route_point(dict(name=weekly["giver"], **giver), {"id", "name", "map", "x", "y"})
            or type(giver["id"]) is not int or giver["id"] < 1 or giver["map"] != weekly["handInMap"]
            or not isinstance(reward, dict) or set(reward) != {"item", "name"}
            or type(reward["item"]) is not int or reward["item"] < 1
            or not isinstance(reward["name"], str) or not reward["name"].strip()):
        raise ValueError("Weekly dungeon guidance needs a reviewed local giver and exact reward.")
    weekly_items = set()
    weekly_dungeons = set()
    weekly_maps = {}
    weekly_listings = {}
    weekly_creatures = set()
    for quest in weekly["quests"]:
        quest_id = quest["id"]
        if (type(quest_id) is not int or quest_id <= 0 or quest_id in seen
                or quest["source"] not in urls or len(quest["targets"]) != 3):
            raise ValueError("A weekly dungeon quest needs a unique sourced ID and three dungeon targets.")
        seen.add(quest_id)
        for target in quest["targets"]:
            item = target["item"]
            game_map, listing = target["map"], target["dungeonID"]
            if (type(item) is not int or item < 1 or item in weekly_items
                    or any(type(value) is not int or value < 1 for value in (game_map, listing))
                    or any(not isinstance(target[key], str) or not target[key].strip() for key in ("dungeon", "boss"))):
                raise ValueError(f"Invalid or duplicate weekly dungeon target for quest {quest_id}.")
            if listing in weekly_listings and weekly_listings[listing] != game_map:
                raise ValueError("A shared weekly dungeon listing must refer to the same game map.")
            weekly_listings[listing] = game_map
            creatures = target.get("creatures", [])
            if not isinstance(creatures, list):
                raise ValueError("Weekly target creatures need a sourced list.")
            for creature in creatures:
                if (not isinstance(creature, dict) or set(creature) != {"id", "source"}
                        or type(creature["id"]) is not int or creature["id"] < 1
                        or creature["id"] in weekly_creatures or creature["source"] not in urls):
                    raise ValueError("Invalid or duplicate weekly target creature.")
                weekly_creatures.add(creature["id"])
            weekly_maps.setdefault(game_map, []).append(target)
            weekly_items.add(item)
            weekly_dungeons.add(target["dungeon"])
    for targets in weekly_maps.values():
        if len(targets) > 1 and any(not target.get("creatures") for target in targets):
            raise ValueError("Weekly targets that share a game map need distinct creature evidence.")
    portal = weekly["commonPortal"]
    if (not isinstance(portal, dict) or set(portal) != {"map", "source"} or type(portal["map"]) is not int
            or len(weekly_maps.get(portal["map"], ())) < 2 or portal["source"] not in urls):
        raise ValueError("A common portal needs sourced shared weekly map evidence.")
    approach_maps = set()
    for approach in weekly["publicApproaches"]:
        if (not valid_route_point(approach, {"instanceMap", "name", "map", "x", "y", "source"})
                or type(approach["instanceMap"]) is not int or len(weekly_maps.get(approach["instanceMap"], ())) < 2
                or approach["instanceMap"] in approach_maps or approach["instanceMap"] == portal["map"]
                or approach["source"] not in urls):
            raise ValueError("A public weekly approach needs a distinct sourced shared instance and UI map point.")
        approach_maps.add(approach["instanceMap"])
    landmarks = pack["weeklyMeetingLandmarks"]
    if not isinstance(landmarks, list) or len(landmarks) != 2:
        raise ValueError("Weekly meeting landmarks need both outdoor sites.")
    sites = {109: 1435, 2974: 1447}
    for site in landmarks:
        if (not valid_route_point(site, {"instanceMap", "name", "map", "x", "y", "source"})
                or type(site["instanceMap"]) is not int or sites.pop(site["instanceMap"], None) != site["map"]
                or len(weekly_maps.get(site["instanceMap"], ())) != 1 or site["source"] not in urls):
            raise ValueError("Weekly meeting landmarks require a distinct sourced dungeon and outdoor map.")
    collection_ids = set()
    for profile in pack["questCollections"]:
        quest_id, items = profile["id"], profile["items"]
        if (type(quest_id) is not int or quest_id < 1 or quest_id in seen or quest_id in collection_ids
                or profile["source"] not in urls or not isinstance(items, list) or not 1 <= len(items) <= 32
                or any(not isinstance(item, dict) or set(item) != {"id", "name", "quantity"}
                       or not isinstance(item["name"], str) or not item["name"].strip() for item in items)
                or len({item["name"] for item in items}) != len(items)
                or not valid_quest_items([{"id": item["id"], "quantity": item["quantity"]} for item in items])):
            raise ValueError(f"Invalid ordinary collection profile for quest {quest_id}.")
        collection_ids.add(quest_id)
        if "route" in profile:
            route = profile["route"]
            point_fields = {"name", "map", "x", "y"}
            if (type(route["minimumLevel"]) is not int or not 1 <= route["minimumLevel"] <= pack["levelCap"]
                    or route["roadSource"] not in urls or route["mapSource"] not in urls
                    or any(not valid_route_point(route[key], point_fields) for key in ("objectives", "handIn"))
                    or not isinstance(route["approaches"], list)):
                raise ValueError(f"Invalid sourced collection route for quest {quest_id}.")
            maps = {route[key]["map"] for key in ("objectives", "handIn")}
            departures = set()
            for point in route["approaches"]:
                if (not valid_route_point(point, point_fields | {"to"}) or type(point["to"]) is not int
                        or len(maps) != 2 or {point["map"], point["to"]} != maps or point["map"] in departures):
                    raise ValueError(f"Invalid or duplicate road approach for quest {quest_id}.")
                departures.add(point["map"])
    entrance_items, covered_entrances, key_tracks = set(), set(), set(chain_ids)
    for entrance in weekly["entrances"]:
        item, dungeons = entrance["item"], entrance["dungeons"]
        if (type(item) is not int or item <= 0 or item in weekly_items or item in entrance_items
                or not isinstance(entrance["name"], str) or not entrance["name"].strip()
                or entrance["source"] not in urls or entrance["itemSource"] not in urls
                or not dungeons or len(set(dungeons)) != len(dungeons)
                or set(dungeons) - weekly_dungeons or set(dungeons) & covered_entrances):
            raise ValueError("A weekly entrance needs a unique sourced key and known dungeon targets.")
        entrance_items.add(item)
        covered_entrances.update(dungeons)
        if "acquisition" in entrance:
            acquisition = entrance["acquisition"]
            names = ("id", "dungeon", "area", "boss")
            identifiers = ("creature", "map", "dungeonID", "recommendedLevel")
            sources = ("source", "creatureSource", "mapSource", "dungeonSource", "levelSource")
            if (not isinstance(acquisition, dict) or set(acquisition) != {*names, *identifiers, *sources}
                    or any(not isinstance(acquisition[key], str) or not acquisition[key].strip()
                           for key in names + sources)
                    or not re.fullmatch(r"[a-z]+(?:-[a-z]+)*", acquisition["id"])
                    or acquisition["id"] in key_tracks
                    or acquisition["dungeon"] not in weekly_dungeons or acquisition["dungeon"] in dungeons
                    or any(type(acquisition[key]) is not int or acquisition[key] < 1 for key in identifiers)
                    or any(acquisition[key] not in urls for key in sources)):
                raise ValueError(f"Invalid sourced dungeon key acquisition for {entrance['name']}.")
            key_tracks.add(acquisition["id"])
    linen = pack["linen"]
    linen_maps = [area["measurementMap"] for area in linen["areas"]]
    if (not valid_item_ids([linen["item"]]) or not valid_item_ids(linen_maps)
            or linen["mapSource"] not in urls or linen["areaSource"] not in urls):
        raise ValueError("Linen sources need sourced item, map and subzone scope.")
    area_ids = set()
    for area in linen["areas"]:
        if (not re.fullmatch(r"farm:linen(?::[a-z-]+)?", area["id"]) or area["id"] in area_ids
                or area["source"] not in urls or area["faction"] not in {"Alliance", "Horde"}
                or type(area["minimumLevel"]) is not int or area["minimumLevel"] < 1
                or any(not isinstance(area[key], str) or not area[key].strip()
                       for key in ("zone", "destination", "targets"))):
            raise ValueError("A linen area needs sourced targets and applicability.")
        area_ids.add(area["id"])
    felcloth = pack["felcloth"]
    felcloth_maps = [area["map"] for area in felcloth["areas"]]
    if (felcloth["source"] not in urls or not valid_item_ids([felcloth["item"]])
            or not valid_item_ids(felcloth_maps)):
        raise ValueError("Felcloth needs sourced loot and distinct zone maps.")
    for area in felcloth["areas"]:
        if (area["id"] in area_ids or area["source"] not in urls or area["faction"] != "Neutral"
                or type(area["minimumLevel"]) is not int or area["minimumLevel"] < 1
                or any(not isinstance(area[key], str) or not area[key].strip()
                       for key in ("id", "zone", "destination", "targets"))):
            raise ValueError("Felcloth areas need sourced targets and level scope.")
        area_ids.add(area["id"])
    runecloth = pack["runecloth"]
    runecloth_maps = [area["map"] for area in runecloth["areas"]]
    if (runecloth["item"] != 14047 or not valid_item_ids([linen["item"], felcloth["item"], runecloth["item"]])
            or len(runecloth_maps) != 2 or not valid_item_ids(linen_maps + felcloth_maps + runecloth_maps)
            or any(runecloth[key] not in urls
                   for key in ("itemSource", "lootSource", "mapSource", "areaSource", "approachSource"))):
        raise ValueError("Runecloth needs sourced item, loot and two distinct outdoor areas.")
    for area in runecloth["areas"]:
        point = area["point"]
        if (not re.fullmatch(r"farm:runecloth:[a-z-]+", area["id"]) or area["id"] in area_ids
                or area["source"] not in urls or area["faction"] != "Neutral" or area["minimumLevel"] != pack["levelCap"]
                or any(not isinstance(area[key], str) or not area[key].strip()
                       for key in ("zone", "destination", "targets"))
                or not valid_route_point(point, {"map", "x", "y", "name"})
                or point["map"] != area["map"] or point["name"] != area["destination"]):
            raise ValueError("A Runecloth source needs a matching reviewed outdoor landmark.")
        area_ids.add(area["id"])
    skinning = pack["skinning"]
    if (not valid_item_ids([skinning["skill"], skinning["leather"], skinning["hide"]])
            or not valid_item_ids(skinning["tools"])
            or {skinning["leather"], skinning["hide"]} & {linen["item"], felcloth["item"], runecloth["item"]}
            or any(skinning[key] not in urls
                   for key in ("itemSource", "skillSource", "toolSource", "ruleSource", "mapSource", "areaSource"))
            or not valid_item_ids([area["map"] for area in skinning["areas"]])
            or not valid_item_ids([area["areaID"] for area in skinning["areas"]])):
        raise ValueError("Skinning needs sourced products, skill, tools and distinct map and area scope.")
    for area in skinning["areas"]:
        point = area["point"]
        if (not re.fullmatch(r"farm:skinning:[a-z-]+", area["id"]) or area["id"] in area_ids
                or any(area[key] not in urls for key in ("source", "siteSource", "approachSource"))
                or ("supportingSource" in area and area["supportingSource"] not in urls)
                or area["faction"] != "Neutral" or area["minimumLevel"] != pack["levelCap"]
                or not valid_item_ids([area["minimumSkill"]])
                or type(area["flightApproachRange"]) is not int or area["flightApproachRange"] <= 0
                or any(not isinstance(area[key], str) or not area[key].strip() for key in ("zone", "destination", "targets"))
                or not valid_route_point(point, {"map", "x", "y", "name"})
                or point["map"] != area["map"] or point["name"] != area["destination"]):
            raise ValueError("A Skinning site needs reviewed drops, rank and an exact local landmark.")
        area_ids.add(area["id"])
    mining = pack["mining"]
    products = [mining["ore"], mining["crystal"], mining["heavyOre"]]
    if (not valid_item_ids(products) or not valid_item_ids([mining["skill"]]) or not valid_item_ids(mining["tools"])
            or set(products) & {linen["item"], felcloth["item"], runecloth["item"], skinning["hide"], skinning["leather"]}
            or any(mining[key] not in urls for key in ("ruleSource", "itemSource", "mapSource"))):
        raise ValueError("Mining needs distinct sourced items, tools, maps and skill.")
    observed_products = set()
    for area in mining["areas"]:
        point = area["point"]
        scopes = {"wholeMap", "searchArea"} & area.keys()
        if (not re.fullmatch(r"farm:mining:[a-z-]+", area["id"]) or area["id"] in area_ids
                or area["source"] not in urls or not valid_item_ids([area["node"]])
                or area["faction"] != "Neutral" or area["minimumLevel"] != pack["levelCap"]
                or area["minimumSkill"] not in {275, 300}
                or len(scopes) != 1 or any(area[key] is not True for key in scopes)
                or not valid_item_ids(area["items"]) or not set(area["items"]) <= set(products)
                or not all(area[key].strip() for key in ("zone", "destination", "targets"))
                or not valid_route_point(point, {"map", "x", "y", "name"})
                or point["map"] != area["map"] or point["name"] != area["destination"]):
            raise ValueError("Mining source needs a reviewed node, output, rank and same-map search point.")
        observed_products.update(area["items"])
        area_ids.add(area["id"])
    if observed_products != set(products):
        raise ValueError("Each tracked mining material needs a reviewed source.")
    cenarion = pack["cenarionGear"]
    profiles, vendors = cenarion["recipes"], cenarion["vendors"]
    ranks = {"HandsSlot": (285, 5), "WaistSlot": (290, 6), "FeetSlot": (295, 6)}
    if (not cenarion["sources"] or any(source not in urls for source in cenarion["sources"])
            or len(profiles) != 24 or len(vendors) != 3
            or not valid_item_ids([row[key] for row in profiles for key in ("pattern", "output")])
            or not valid_item_ids([row["spell"] for row in profiles])):
        raise ValueError("Cenarion armor needs unique exact pattern, recipe and output IDs and reviewed sources.")
    for vendor in vendors.values():
        if (not valid_route_point(vendor, {"name", "map", "x", "y", "npcs", "source"})
                or vendor["source"] not in urls or vendor["map"] != pack["silithusTwilight"]["map"]
                or not valid_item_ids(vendor["npcs"])):
            raise ValueError("Cenarion recipe vendors need reviewed identities and Silithus map points.")
    for row in profiles:
        if (not row["name"].strip() or row["skill"] not in {164, 165, 197} or row["vendor"] not in vendors
                or ranks.get(row["slot"]) != (row["rank"], row["standing"])
                or not row["inputs"] or any(not item.isdigit() or int(item) <= 0 or type(count) is not int or count <= 0
                                             for item, count in row["inputs"].items())):
            raise ValueError("Cenarion armor recipes need the verified rank, material requirements, slot and vendor.")
    twilight = pack["silithusTwilight"]
    twilight_ids = [quest["id"] for quest in twilight["quests"]]
    if (not valid_item_ids(twilight_ids + [twilight["disabledQuest"]])
            or not valid_item_ids([twilight["map"], twilight["faction"]])
            or not twilight["sources"] or any(source not in urls for source in twilight["sources"])
            or not valid_item_ids([giver["id"] for giver in twilight["givers"].values()])
            or any(not valid_route_point(giver, {"id", "name", "map", "x", "y", "source"})
                   or giver["map"] != twilight["map"] or giver["source"] not in urls for giver in twilight["givers"].values())
            or not valid_item_ids([item["item"] for item in twilight["items"].values()])):
        raise ValueError("The Silithus Twilight route needs distinct quest identities and sourced locations.")
    for item in twilight["items"].values():
        if (item["source"] not in urls or not item["name"].strip() or not valid_item_ids([item["quantity"]])
                or ("point" in item and (not valid_route_point(item["point"], {"name", "map", "x", "y"})
                    or item["point"]["map"] != twilight["map"] or not 1 <= len(item["label"].split()) <= 3))):
            raise ValueError("The Silithus Twilight items need exact quantities and reviewed collection approaches.")
    predecessors = set()
    for index, quest in enumerate(twilight["quests"]):
        previous = quest.get("previous")
        if (quest["source"] not in urls or not quest["title"].strip()
                or any(quest[key] not in twilight["givers"] for key in ("giver", "handIn"))
                or not quest["items"] or len(set(quest["items"])) != len(quest["items"])
                or any(key not in twilight["items"] for key in quest["items"])
                or (previous is not None and (previous not in twilight_ids[:index] or previous in predecessors))
                or (quest.get("repeatable") and (previous is None or len(quest["items"]) != 1 or quest.get("reputation")))):
            raise ValueError("The Silithus Twilight sequence needs exact requirements and separate reputation and recipe exchanges.")
        if previous is not None:
            predecessors.add(previous)
    blasted = pack["blastedBuffs"]
    buffs = blasted["options"]
    point_fields = {"name", "map", "x", "y"}
    if (set(buffs) != {"strength", "stamina", "agility", "intellect", "spirit"}
            or set(blasted["givers"]) != {"drazial", "lynnore"} or not blasted["zone"].strip()
            or not valid_item_ids([giver["id"] for giver in blasted["givers"].values()])
            or any(not valid_route_point(giver, point_fields | {"id"}) or giver["map"] != 1419
                   for giver in blasted["givers"].values())
            or len(blasted["parts"]) != 5 or not valid_item_ids([part["id"] for part in blasted["parts"]])
            or any(not part["name"].strip() or not 1 <= len(part["label"].split()) <= 3
                   or not valid_item_ids([part["icon"]]) or part["source"] not in urls
                   or not valid_route_point(part["point"], point_fields) or part["point"]["map"] != 1419
                   for part in blasted["parts"])
            or not blasted["sources"] or any(source not in urls for source in blasted["sources"])):
        raise ValueError("Blasted Lands prep needs reviewed givers, parts and local guide points for the five buffs.")
    part_ids = {part["id"] for part in blasted["parts"]}
    if (not valid_item_ids([id_ for buff in buffs.values() for id_ in (buff["first"], buff["repeatQuest"])])
            or any(not valid_item_ids([buff[field] for buff in buffs.values()]) for field in ("item", "aura", "icon"))
            or any(buff["giver"] not in blasted["givers"] or not buff["name"].strip()
                   or buff["stat"].lower() != stat or buff["amount"] != 25 or not valid_quest_items(buff["requires"])
                   or not {term["id"] for term in buff["requires"]} <= part_ids for stat, buff in buffs.items())):
        raise ValueError("Each Blasted Lands buff needs a distinct first and repeat quest, item, effect and sourced costs.")
    hyjal = pack["hyjalAccess"]
    giver, arrival, potion = (hyjal[key] for key in ("giver", "arrival", "potion"))
    materials = hyjal["materials"]
    landmarks = [hyjal["road"], hyjal["mouth"], *hyjal["passage"], *(material["point"] for material in materials)]
    if (not valid_item_ids([hyjal["firstQuest"], hyjal["repeatQuest"]]) or not hyjal["questName"].strip()
            or not valid_item_ids([potion["item"], *(material["item"] for material in materials)])
            or not valid_item_ids([potion["icon"], *(material["icon"] for material in materials)])
            or not valid_item_ids([potion["aura"], giver["id"]]) or not potion["name"].strip()
            or not valid_route_point(giver, point_fields | {"id"}) or giver["map"] != 1452
            or not valid_route_point(arrival, point_fields | {"id"}) or arrival["map"] != 2482
            or set(hyjal["everlook"]) != {"Alliance", "Horde"}
            or not valid_item_ids([arrival["id"], *hyjal["everlook"].values()])
            or not hyjal["passage"] or any(not valid_route_point(stop, point_fields) or stop["map"] != 1452 for stop in landmarks)
            or len({(stop["x"], stop["y"]) for stop in landmarks}) != len(landmarks)
            or len(materials) != 2 or any(material["quantity"] != 5 or material["source"] not in urls
                or not material["name"].strip() or not 1 <= len(material["action"].split()) <= 3 for material in materials)
            or not hyjal["sources"] or any(source not in urls for source in hyjal["sources"])):
        raise ValueError("Mount Hyjal access needs sourced quest, potion, flight and distinct outdoor checkpoint data.")
    barkskin = pack["barkskin"]
    intro, follow_up, exchange = (barkskin[key] for key in ("intro", "followUp", "exchange"))
    giver, beads, bag = (barkskin[key] for key in ("giver", "beads", "bag"))
    vendor = bag["vendor"]
    if (not valid_item_ids([intro["id"], follow_up["id"], exchange["id"]])
            or not valid_item_ids([giver["id"], vendor["id"], barkskin["faction"]])
            or not valid_item_ids([beads["item"], bag["item"]]) or not valid_item_ids([beads["icon"], bag["icon"]])
            or (beads["quantity"], exchange["baseReputation"], bag["slots"], bag["rank"], bag["price"]) != (8, 150, 18, 6, 15)
            or any(barkskin[key] not in urls for key in ("factionSource", "itemSource", "iconSource"))
            or any(part["source"] not in urls for part in (intro, follow_up, exchange, giver, beads, bag, vendor))):
        raise ValueError("Barkskin progression needs reviewed quest, standing, item, and exchange terms.")
    for place in (giver, vendor, intro["objective"], follow_up["turnIn"], beads["objective"]):
        if (not valid_route_point(place, {"name", "map", "x", "y", *({"id", "source"} if "id" in place else set())})
                or place["map"] != giver["map"]):
            raise ValueError("Barkskin progression needs reviewed outdoor points in the same map.")
    herbalism = pack["herbalism"]
    herbs = herbalism["herbs"]
    if (not valid_item_ids([herbalism["skill"]]) or not valid_item_ids([herb["item"] for herb in herbs])
            or any(herbalism[key] not in urls for key in ("source", "ruleSource", "mapSource", "itemSource"))
            or len({herb["key"] for herb in herbs}) != len(herbs)):
        raise ValueError("Herb guidance needs sourced profession, item and map identities.")
    herb_sites = set()
    for herb in herbs:
        if (set(herb) != {"key", "item", "name", "minimumSkill", "source", "sites"}
                or herb["source"] not in urls or not valid_item_ids([herb["minimumSkill"]])
                or not isinstance(herb["name"], str) or not 1 <= len(herb["name"].split()) <= 2
                or not isinstance(herb["key"], str) or not re.fullmatch(r"[a-z]+", herb["key"])
                or not herb["sites"]
                or not valid_item_ids([site["map"] for site in herb["sites"]])):
            raise ValueError("Each supported herb needs sourced rank and distinct local approaches.")
        for site in herb["sites"]:
            if (not valid_route_point(site, {"id", "zone", "map", "x", "y", "name"})
                    or not isinstance(site["zone"], str) or not site["zone"].strip()
                    or not isinstance(site["id"], str) or site["id"] in herb_sites
                    or not re.fullmatch(rf"farm:{herb['key']}:[a-z-]+", site["id"])):
                raise ValueError("Each herb approach needs a distinct local farm identity and map point.")
            herb_sites.add(site["id"])
    outputs = set()
    recipe_ids = set()
    recipe_names = set()
    for recipe in pack["recipes"]:
        station = recipe.get("station")
        tools = recipe.get("tools")
        equipment_slot = recipe.get("equipmentSlot")
        name = recipe.get("name")
        if (any(type(recipe[key]) is not int or recipe[key] <= 0 for key in ("id", "output"))
                or recipe["source"] not in urls or recipe["id"] in recipe_ids or recipe["output"] in outputs
                or not isinstance(name, str) or not name.strip() or name != name.strip() or name.lower() in recipe_names
                or str(recipe["output"]) in recipe["inputs"] or not recipe["inputs"]
                or ("profession" in recipe and (type(recipe["profession"]) is not int or recipe["profession"] <= 0
                    or any(recipe.get(key) not in urls for key in ("professionSource", "outputSource"))))
                or any(not isinstance(source, str) or source not in urls
                       for key, source in recipe.items() if key.endswith("Source"))
                or ("rollingCooldown" in recipe and type(recipe["rollingCooldown"]) is not bool)
                or ("label" in recipe and (not isinstance(recipe["label"], str)
                    or not re.fullmatch(r"[A-Za-z]+(?: [A-Za-z]+){0,2}", recipe["label"])))
                or ("outputPerCraft" in recipe and not valid_item_ids([recipe["outputPerCraft"]]))
                or ("castSeconds" in recipe and (type(recipe["castSeconds"]) not in (int, float)
                    or not 0 < recipe["castSeconds"] <= 300
                    or any(recipe.get(key) not in urls for key in ("castSource", "spellSource"))))
                or ("station" in recipe and (not isinstance(station, str) or not re.fullmatch(r"[A-Za-z ]+", station)))
                or ("tools" in recipe and (not station or recipe.get("toolSource") not in urls
                    or not isinstance(tools, list) or not 1 <= len(tools) <= 4
                    or any(not isinstance(tool, str) or not re.fullmatch(r"[A-Za-z]+(?: [A-Za-z]+)*", tool)
                           for tool in tools) or len(set(tools)) != len(tools)))
                or ("equipmentSlot" in recipe and (not isinstance(equipment_slot, str)
                    or not re.fullmatch(r"INVTYPE_[A-Z]+", equipment_slot)
                    or any(recipe.get(key) not in urls for key in ("outputSource", "itemSource"))))
                or any(not item.isdecimal() or int(item) <= 0 or type(count) is not int or count <= 0
                       for item, count in recipe["inputs"].items())):
            raise ValueError(f"Invalid provenance or material chain for recipe {recipe['id']}.")
        outputs.add(recipe["output"])
        recipe_ids.add(recipe["id"])
        recipe_names.add(name.lower())
    shopping = pack["recipeShopping"]
    if any(shopping[key] not in urls for key in ("mapSource", "auctionSource", "locationSource", "priceSource")):
        raise ValueError("Recipe shopping needs verified service and map sources.")
    city_fields = {"name", "map", "x", "y", "faction", "npc"}
    auctions, suppliers = shopping["auctioneers"], shopping["suppliers"]
    if (not auctions or not suppliers
            or not valid_item_ids([shop["npc"] for shop in auctions + suppliers])
            or not valid_item_ids([shop["map"] for shop in auctions])
            or any(not valid_route_point(shop, city_fields) or shop["faction"] not in ("Alliance", "Horde")
                   for shop in auctions)
            or any(not valid_route_point(shop, city_fields | {"source", "items"})
                   or shop["source"] not in urls or not shop["items"] or not valid_item_ids(shop["items"])
                   or not any(auction["map"] == shop["map"] and auction["faction"] == shop["faction"] for auction in auctions)
                   for shop in suppliers)):
        raise ValueError("Invalid recipe supplier or auctioneer.")
    mailboxes = shopping["mailboxes"]
    auction_cities = {(shop["map"], shop["faction"]) for shop in auctions}
    if (not mailboxes or any(not valid_route_point(stop, {"name", "map", "x", "y", "faction", "source"})
                             or stop["source"] not in urls for stop in mailboxes)
            or {(stop["map"], stop["faction"]) for stop in mailboxes} != auction_cities
            or len({(stop["map"], stop["x"], stop["y"]) for stop in mailboxes}) != len(mailboxes)):
        raise ValueError("Recipe mailboxes need distinct sourced locations for the reviewed auction cities.")
    vendor_prices = shopping["vendorPrices"]
    if (set(vendor_prices) != {str(item) for shop in suppliers for item in shop["items"]}
            or any(set(bundle) != {"price", "quantity"}
                   or any(type(bundle[key]) is not int or bundle[key] <= 0 for key in ("price", "quantity"))
                   or bundle["price"] % bundle["quantity"] != 0 for bundle in vendor_prices.values())):
        raise ValueError("Recipe shopping needs a whole-copper base unit value and bundle price for each reviewed supply.")
    leather = pack["leatherworkingSkill"]
    leather_recipes = {recipe["id"]: recipe for recipe in pack["recipes"] if recipe.get("profession") == leather["skill"]}
    comparisons = leather["comparisonRecipes"]
    stages, alternatives = leather["stages"], leather["alternatives"]
    rows = stages + alternatives
    skill_recipes = [row["recipe"] for row in rows] + comparisons
    if (not stages or not alternatives or not comparisons
            or not all(leather[key] in urls for key in ("vendorSource", "skillSource", "materialSource"))
            or not valid_item_ids([leather["skill"], leather["start"], leather["target"]])
            or not leather["start"] < leather["target"]
            or stages[-1]["stop"] != leather["target"]
            or sorted({row["stop"] for row in stages}) != [row["stop"] for row in stages]
            or any(row["rank"] > previous for row, previous in zip(stages, [leather["start"]] + [r["stop"] for r in stages]))
            or not valid_item_ids([row["pattern"] for row in rows])
            or not valid_item_ids(skill_recipes)
            or not set(skill_recipes) <= leather_recipes.keys()
            or any(not set(recipe["inputs"]) <= leather["materials"].keys() or not recipe.get("castSeconds")
                   for recipe in (leather_recipes[id] for id in skill_recipes))):
        raise ValueError("Leatherworking progression needs sourced recipes, prices and contiguous reviewed milestones.")
    for row in rows:
        vendors = row.get("vendors", {})
        drop = row.get("drop")
        if (row["source"] not in urls or any(type(row[key]) is not int or row[key] <= 0
                                             for key in ("rank", "yellow", "gray", "stop"))
                or not row["rank"] < row["yellow"] < row["gray"]
                or not row["rank"] < row["stop"] <= min(row["gray"], leather["target"])
                or (row in stages and not (vendors or drop))
                or (vendors and set(vendors) not in ({"Alliance", "Horde"}, {"Both"}))
                or any(not valid_npc_route(vendor, {"name", "map", "x", "y", "zone"}, urls) or not vendor["zone"]
                       for vendor in vendors.values())
                or (drop and (set(drop) != {"name", "zone"} or not all(drop.values())))):
            raise ValueError(f"Invalid Leatherworking pattern route for recipe {row['recipe']}.")
    transmutes = pack["alchemyTransmutes"]
    transmute_sources = {"categorySource", "cooldownSource", "toolSource", "castSource", "spellSource"}
    alchemy = pack["professionChoices"]["alchemy"]["skill"]
    rolling_alchemy = {recipe["id"] for recipe in pack["recipes"]
                       if recipe.get("rollingCooldown") and recipe.get("profession") == alchemy}
    if (set(transmutes) != {"recipes", "castSeconds", "cooldownHours"} | transmute_sources
            or not valid_item_ids(transmutes["recipes"]) or len(transmutes["recipes"]) < 2
            or not set(transmutes["recipes"]) <= rolling_alchemy
            or any(type(transmutes[key]) is not int or transmutes[key] < 1 for key in ("castSeconds", "cooldownHours"))
            or any(transmutes[key] not in urls for key in transmute_sources)):
        raise ValueError("Shared transmutations need sourced timing, tools and distinct rolling Alchemy recipes.")
    shaker = pack["saltShaker"]
    shaker_sources = {"itemSource", "linkSource", "cooldownSource", "castSource", "spellSource"}
    shaker_numbers = {"item", "recipe", "minimumSkill", "castSeconds", "cooldownHours"}
    salt = next((recipe for recipe in pack["recipes"] if recipe["id"] == shaker["recipe"]), {})
    if (set(shaker) != shaker_sources | shaker_numbers | {"name"}
            or not valid_item_ids([shaker[key] for key in shaker_numbers])
            or any(shaker[key] not in urls for key in shaker_sources)
            or not isinstance(shaker["name"], str) or not shaker["name"].strip()
            or not salt.get("profession") or not salt.get("rollingCooldown") or salt.get("station")
            or salt.get("outputPerCraft", 1) != 1 or len(salt["inputs"]) != 1
            or next(iter(salt["inputs"].values())) != 1 or shaker["item"] == salt["output"]):
        raise ValueError("A Salt Shaker use needs a sourced carried tool, skill, recipe and rolling cooldown.")
    fishing = pack["fishingTournament"]
    fishing_sources = {"calendarSource", "itemSource", "mapSource", "rulesSource"}
    fishing_ids = {"holiday", "texture", "map", "skill", "fish", "coin"}
    if (set(fishing) != fishing_sources | fishing_ids | {"name", "fishName", "coast", "winner", "spare"}
            or not valid_item_ids([fishing[key] for key in fishing_ids])
            or any(fishing[key] not in urls for key in fishing_sources)
            or not valid_route_point(fishing["coast"], {"map", "x", "y", "name"})
            or fishing["coast"]["map"] != fishing["map"]
            or any(not isinstance(fishing[key], str) or not fishing[key].strip() for key in ("name", "fishName"))):
        raise ValueError("The fishing tournament needs a sourced holiday, fish, prizes and coast.")
    exchanges = [fishing[key] for key in ("winner", "spare")]
    if (not valid_item_ids([offer["quest"] for offer in exchanges])
            or not valid_item_ids([offer["npc"] for offer in exchanges])
            or any(not valid_route_point(offer, {"map", "x", "y", "name", "quest", "npc", "quantity", "source"})
                   or offer["map"] != fishing["map"]
                   or type(offer["quantity"]) is not int or offer["quantity"] < 1 or offer["source"] not in urls
                   for offer in exchanges)):
        raise ValueError("The fishing tournament needs distinct NPC and quest identities with exact positive requirements.")
    fishing_skill = pack["fishingSkill"]
    pole, cast, expert = (fishing_skill[key] for key in ("pole", "cast", "expert"))
    catches, spots = fishing_skill["catches"], fishing_skill["spots"]
    trainers, artisan = fishing_skill["trainers"], fishing_skill["artisan"]
    route_fields = {"map", "x", "y", "name"}
    factions = {"Alliance", "Horde"}
    if (fishing_skill["skill"] != fishing["skill"] or fishing_skill["rosterSlot"] != 4
            or not valid_item_ids([fishing_skill[key] for key in ("skill", "skillLine")])
            or not all(fishing_skill[key] in urls for key in ("trainerSource", "waterSource"))
            or set(pole) != {"item", "class", "subclass", "source"} or pole["source"] not in urls
            or not all(valid_item_ids([pole[key]]) for key in ("item", "class", "subclass"))
            or set(cast) != {"seconds", "source"} or not valid_item_ids([cast["seconds"]]) or cast["source"] not in urls
            or set(trainers) != factions or any(not valid_npc_route(route, route_fields, urls) for route in trainers.values())
            or not valid_npc_route(expert, route_fields | {"item", "bookName", "required", "source"}, urls)
            or not valid_item_ids([expert["item"], expert["required"]]) or expert["source"] not in urls
            or not expert["bookName"].strip() or expert["required"] > 150
            or set(artisan) != {"Both"}
            or any(not valid_route_point(route, route_fields | {"quest", "questName", "npc", "source"})
                   or not valid_item_ids([route["quest"], route["npc"]])
                   or route["source"] not in urls or not route["questName"].strip() for route in artisan.values())
            or len(catches) != 4 or not valid_item_ids([stop["item"] for stop in catches])
            or any(not valid_route_point(stop, route_fields | {"item", "fishName"})
                   or not stop["fishName"].strip() for stop in catches)
            or {stop["faction"] for stop in spots} != factions | {"Both"}
            or any(not valid_route_point(stop, route_fields | {"faction", "required"})
                   or not valid_item_ids([stop["required"]]) or stop["required"] > 225 for stop in spots)):
        raise ValueError("Fishing skill needs sourced rank routes, separated tool identity and four distinct catch approaches.")
    primary_goals = pack["primarySkillGoals"]
    goal_sources = {"skillSource", "trainerSource", "uldamanSource"}
    goal_profiles = primary_goals["profiles"]
    if (set(primary_goals) != goal_sources | {"profiles"}
            or any(primary_goals[key] not in urls for key in goal_sources)
            or set(goal_profiles) != {"alchemy", "blacksmithing", "enchanting", "engineering", "leatherworking", "tailoring"}
            or not valid_item_ids([profile["skill"] for profile in goal_profiles.values()])
            or not valid_item_ids([profile["skillLine"] for profile in goal_profiles.values()])):
        raise ValueError("Primary skill targets need the six distinct sourced profession skill lines.")
    for key, profile in goal_profiles.items():
        if (set(profile) != {"name", "skill", "skillLine", "primary", "trainers"}
                or profile["primary"] is not True or not re.fullmatch(r"[A-Za-z]+", profile["name"])
                or profile["skill"] not in pack["professionReview"]["primarySkills"]
                or set(profile["trainers"]) != {"75", "150", "225"}):
            raise ValueError(f"Invalid primary skill target {key}.")
        for cap, sides in profile["trainers"].items():
            underground = key == "enchanting" and cap == "225"
            if underground:
                valid = set(sides) == {"Both"} and all(
                    valid_route_point(entrance, route_fields | {"instance"}) and valid_item_ids([entrance["instance"]])
                    for entrance in sides.values())
            else:
                valid = set(sides) in (factions, {"Both"}) and all(
                    valid_npc_route(trainer, route_fields, urls) for trainer in sides.values())
            if not valid:
                raise ValueError(f"Invalid faction or rank trainer route for {key} at cap {cap}.")
    gathering = pack["gatheringSkill"]
    gathering_profiles = gathering["profiles"]
    if (set(gathering) != {"profiles", "skillSource", "mapSource"}
            or any(gathering[field] not in urls for field in ("skillSource", "mapSource"))
            or set(gathering_profiles) != {"herbalism", "mining", "skinning"}
            or not valid_item_ids([profile["skillLine"] for profile in [*goal_profiles.values(), *gathering_profiles.values()]])):
        raise ValueError("Gathering skill goals need three sourced, distinct skill identities.")
    for key, profile in gathering_profiles.items():
        catalog = pack[key]
        required = {"name", "primary", "skill", "skillLine", "action", "source", "trainerSource", "trainer", "bands"}
        labels = [profile["name"], profile["action"]]
        if catalog.get("tools"):
            required.update(("toolName", "toolAction"))
            labels.append(profile["toolAction"])
        if (set(profile) != required or profile["primary"] is not True or profile["skill"] != catalog["skill"]
                or not all(0 < len(label.split()) <= 3 for label in labels)
                or any(profile[field] not in urls for field in ("source", "trainerSource"))
                or set(profile["trainer"]) != factions
                or not all(valid_npc_route(trainer, route_fields, urls) for trainer in profile["trainer"].values())):
            raise ValueError(f"Invalid gathering skill goal or rank trainer for {key}.")
        sites = {site["id"]: (site["map"], site["minimumSkill"]) for site in catalog.get("areas", []) if "point" in site}
        for herb in catalog.get("herbs", []):
            sites.update({site["id"]: (site["map"], herb["minimumSkill"]) for site in herb["sites"]})
        ranks = [band["rank"] for band in profile["bands"]]
        if not valid_item_ids(ranks) or ranks != sorted(ranks) or ranks[0] != 1 or ranks[-1] >= 300:
            raise ValueError(f"Invalid gathering rank bands for {key}.")
        for band in profile["bands"]:
            areas = band["areas"]
            if (set(band) - {"rank", "target", "areas"} or not valid_item_ids([area["map"] for area in areas])
                    or not all(any(area["faction"] in {side, "Both"} for area in areas) for side in factions)):
                raise ValueError(f"Gathering band {key} {band['rank']} needs a valid area for each faction.")
            for area in areas:
                target = area.get("target", band.get("target"))
                site = sites.get(area.get("site"))
                if (set(area) - {"map", "zone", "faction", "target", "site"} or not area["zone"].strip()
                        or area["faction"] not in factions | {"Both"} or not target or not target.strip()
                        or ("site" in area and (not site or site[0] != area["map"] or site[1] > band["rank"]))):
                    raise ValueError(f"Invalid gathering area for {key} at rank {band['rank']}.")
    recipes_by_id = {recipe["id"]: recipe for recipe in pack["recipes"]}
    for key, choice in pack["professionChoices"].items():
        if (not re.fullmatch(r"[a-z]+", key) or choice["source"] not in urls
                or type(choice["primary"]) is not bool or choice["recipe"] not in recipe_ids
                or (choice["primary"] and ("rosterSlot" in choice or not valid_item_ids([choice.get("skill")])))
                or (not choice["primary"] and choice.get("rosterSlot") not in (3, 4, 5))
                or (("pattern" in choice or "patternSkill" in choice)
                    and (not choice["primary"] or not valid_item_ids([choice.get("pattern"), choice.get("patternSkill")])))
                or ("minimumUseRank" in choice and (not choice["primary"] or not valid_item_ids([choice["minimumUseRank"]])
                    or recipes_by_id[choice["recipe"]].get("itemSource") not in urls
                    or recipes_by_id[choice["recipe"]].get("profession") != choice["skill"]))
                or not 1 <= len(choice["name"].split()) <= 2
                or not re.fullmatch(r"[A-Za-z ]+", choice["name"])):
            raise ValueError(f"Invalid profession choice {key}.")
    review = pack["professionReview"]
    for key, sides in (("cooking", {"Both"}), ("firstaid", {"Alliance", "Horde"})):
        choice = pack["professionChoices"][key]
        artisan = choice["artisan"]
        if (choice["primary"] or not valid_item_ids([choice["skill"], choice["skillLine"]]) or set(artisan) != sides
                or not valid_item_ids([route["quest"] for route in artisan.values()])
                or not valid_item_ids([route["npc"] for route in artisan.values()])
                or any(not valid_route_point(route, {"map", "x", "y", "name", "questName", "quest", "npc", "source"})
                       or route["source"] not in urls or not route["questName"].strip() for route in artisan.values())):
            raise ValueError(f"Invalid Artisan skill route {key}.")
    cooking = pack["professionChoices"]["cooking"]
    ingredients = cooking["artisanMaterials"]
    if (cooking["artisanMaterialsSource"] not in urls or not valid_item_ids([row["id"] for row in ingredients])
            or not all(valid_item_ids([row["quantity"]]) for row in ingredients)):
        raise ValueError("Artisan Cooking needs sourced and distinct hand-in ingredients.")
    pattern = cooking["artisanPattern"]
    if (pattern["source"] not in urls or not valid_item_ids([pattern["price"]])
            or not any(row["pattern"] == pattern["item"] for row in by_profession[str(cooking["skill"])])):
        raise ValueError("Artisan Cooking vendor needs a cataloged recipe pattern and sourced base price.")
    equipped = review["equippedRequirements"]
    if (set(review) != {"itemSource", "skillSource", "primarySkills", "equippedRequirements"}
            or review["itemSource"] not in urls or review["skillSource"] not in urls
            or not valid_item_ids(review["primarySkills"])
            or any(choice["skill"] not in review["primarySkills"]
                   for choice in pack["professionChoices"].values() if choice["primary"])
            or not valid_item_ids([group["skill"] for group in equipped])
            or any(set(group) != {"skill", "ranks"} or not group["ranks"]
                   or group["skill"] not in review["primarySkills"]
                   or any(not item.isdecimal() or str(int(item)) != item or type(rank) is not int or rank < 1
                          for item, rank in group["ranks"].items()) for group in equipped)
            or not valid_item_ids([int(item) for group in equipped for item in group["ranks"]])):
        raise ValueError("Profession comparisons need sourced distinct equipped item and skill requirements.")
    dungeon_gear = pack["dungeonGear"]
    loot_items = set()
    for gear in (dungeon_gear, *dungeon_gear.get("accessTargets", [])):
        if (any(gear[key] not in urls for key in ("source", "mapSource", "encounterSource"))
                or any(type(gear[key]) is not int or gear[key] < 1 for key in ("item", "minimumLevel", "map", "encounter"))
                or any(not isinstance(gear[key], str) or not gear[key].strip() for key in ("name", "instance", "boss"))
                or gear["item"] in loot_items):
            raise ValueError("Dungeon gear needs unique sourced item, instance and encounter identities.")
        loot_items.add(gear["item"])
        if gear is not dungeon_gear and (gear.get("class") not in pack["classes"]
                or not isinstance(gear.get("slot"), str) or not re.fullmatch(r"INVTYPE_[A-Z0-9]+", gear["slot"])
                or any(gear.get(key) not in urls for key in ("wingSource", "creatureSource"))
                or any(type(gear.get(key)) is not int or gear[key] < 1 for key in ("accessItem", "creature", "dungeonID"))
                or not any(chain.get("rewardItem") == gear["accessItem"] for chain in pack["questChains"])
                or not any(entrance["item"] == gear["accessItem"] and gear["instance"] in entrance["dungeons"]
                           for entrance in pack["weeklyDungeons"]["entrances"])):
            raise ValueError("An access target needs a supported class, equipment slot, verified wing and key.")
    for bag in pack["bagOptions"]:
        if (bag["source"] not in urls or not 0 < bag["slots"] <= 100
                or ("quest" in bag and bag["quest"] not in seen)
                or ("recipe" in bag and bag["recipe"] not in recipe_ids)):
            raise ValueError(f"Unbound bag option {bag['item']}.")
        drop = bag.get("drop")
        if drop is not None and (not isinstance(drop, dict) or drop.get("source") not in urls
                or type(drop.get("map")) is not int or drop["map"] <= 0
                or type(drop.get("level")) is not int or drop["level"] <= 0
                or not isinstance(drop.get("creature"), str) or not drop["creature"].strip()):
            raise ValueError(f"A random bag drop needs a sourced creature and map: {bag['item']}.")
    producers = {recipe["output"]: recipe["inputs"] for recipe in pack["recipes"]}

    def visit(item, path):
        if item in path:
            raise ValueError("Recipe dependency cycle.")
        for ingredient in producers.get(item, {}):
            visit(int(ingredient), path | {item})

    for item in producers:
        visit(item, set())
    validate_timing_predecessor(pack)
    pack["sha256"] = pack_digest(pack)
    return generate_pack(pack), pack


def toc_assets(toc):
    assets = re.findall(r"^## X-WhatNow-Asset: (.*)$", toc, re.MULTILINE)
    if len(set(assets)) != len(assets) or any(not re.fullmatch(r"Media/[A-Za-z]+\.tga", name) for name in assets):
        raise ValueError("Unexpected TOC asset declaration.")
    return assets


def release_line(version):
    if not isinstance(version, str) or not re.fullmatch(r"[0-9][0-9A-Za-z.-]{0,39}", version):
        raise ValueError("Invalid planner release.")
    return f'local plannerRelease = "{version}"\n'.encode()


def package(folder):
    toc = (ADDON / "WhatNow.toc").read_text(encoding="utf-8")
    version = re.search(r"^## Version: ([0-9][0-9A-Za-z.-]+)$", toc, re.MULTILINE).group(1)
    interface = int(re.search(r"^## Interface: ([0-9]+)$", toc, re.MULTILINE).group(1))
    entries = {"WhatNow.toc": toc.encode()}
    pack_source, pack = compile_pack(interface)
    for name in (line.strip() for line in toc.splitlines()):
        if not name or name.startswith("#"):
            continue
        path = PurePosixPath(name)
        if not re.fullmatch(r"(?:[A-Za-z]+/)*[A-Za-z]+\.lua", name) or name in entries:
            raise ValueError(f"Unexpected TOC entry {name}")
        if name == GENERATED:
            entries[name] = pack_source
        elif name == PACK_SEAL:
            entries[name] = pack_seal(pack)
        else:
            source = (ADDON / path).read_text(encoding="utf-8").encode()
            if name == "Main.lua":
                if not source.startswith(RELEASE_PLACEHOLDER):
                    raise ValueError("Missing planner release placeholder.")
                source = release_line(version) + source[len(RELEASE_PLACEHOLDER):]
            entries[name] = source if name == PACK_GUARD else RUNTIME_GUARD + source
    if list(entries)[1:4] != PACK_STARTUP:
        raise ValueError("The generated pack and its guard must load before the Lua runtime.")
    for name in toc_assets(toc):
        entries[name] = (ADDON / name).read_bytes()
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
        toc_text = archive.read("WhatNow/WhatNow.toc").decode()
        toc = toc_text.splitlines()
        load_order = [line.strip() for line in toc if line.strip() and not line.startswith("#")]
        declared = {"WhatNow.toc", *load_order, *toc_assets(toc_text)}
        if not load_order or load_order[0] != GENERATED or declared != set(files):
            raise ValueError("The package manifest does not match the addon TOC.")
        for name, digest in files.items():
            if hashlib.sha256(archive.read(f"WhatNow/{name}")).hexdigest() != digest:
                raise ValueError(f"Package file checksum mismatch {name}")
        pack = manifest["pack"]
        if pack["sha256"] != pack_digest(pack) or archive.read(f"WhatNow/{GENERATED}") != generate_pack(pack):
            raise ValueError("The package manifest does not match the generated data pack.")
        validate_timing_predecessor(pack)
        main = archive.read("WhatNow/Main.lua") if "Main.lua" in files else b""
        guarded = main.startswith(RUNTIME_GUARD)
        # Older archives have no release marker and remain valid rollback inputs.
        if b"lastPlannerRelease" in main or b"local plannerRelease =" in main:
            if not main.startswith(RUNTIME_GUARD + release_line(manifest["addon_version"])):
                raise ValueError("Embedded planner release differs from the manifest.")
        if guarded or PACK_GUARD in files or PACK_SEAL in files:
            if (load_order[:3] != PACK_STARTUP or archive.read(f"WhatNow/{PACK_SEAL}") != pack_seal(pack)
                    or any(not archive.read(f"WhatNow/{name}").startswith(RUNTIME_GUARD) for name in load_order[3:])):
                raise ValueError("The package does not match the installed data pack check.")
        if (pack["interface"] != manifest["interface"]
                or f"## Interface: {manifest['interface']}" not in toc
                or f"## Version: {manifest['addon_version']}" not in toc):
            raise ValueError("The package manifest does not match the TOC version and interface.")
        return manifest


def compare_pack(previous, candidate):
    before, after = previous["revision"], candidate["revision"]
    if before == after:
        if previous["sha256"] != candidate["sha256"]:
            raise ValueError(f"Data changed without a new pack revision ({after}).")
        return ()
    if candidate.get("predecessor") != before:
        raise ValueError(f"Pack {after} does not declare {before} as its predecessor.")
    if claim := candidate.get("timingPredecessor"):
        validate_timing_predecessor(candidate)
        if claim["digest"] != timing_digest(previous):
            raise ValueError("Timing compatibility does not match the previous package.")
        if earlier := claim.get("earlier"):
            prior = dict(previous.get("timingPredecessor") or {})
            history = prior.pop("earlier", [])
            if earlier != [prior, *history][:len(earlier)]:
                raise ValueError("Timing history does not match the previous package.")
    return unified_diff(
        json.dumps(previous, indent=2, sort_keys=True, ensure_ascii=False).splitlines(),
        json.dumps(candidate, indent=2, sort_keys=True, ensure_ascii=False).splitlines(),
        fromfile=before,
        tofile=after,
        lineterm="",
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "build")
    parser.add_argument("--verify", type=Path, metavar="ZIP")
    parser.add_argument(
        "--previous", type=Path, metavar="ZIP",
        help="Verify and show a data diff against the last accepted ZIP.",
    )
    arguments = parser.parse_args()
    result = arguments.verify or package(arguments.output)
    manifest = verify(result)
    if arguments.previous:
        previous = verify(arguments.previous)
        changes = tuple(compare_pack(previous["pack"], manifest["pack"]))
        print("\n".join(changes) if changes else "The data pack matches the previous release.")
    print(f"{hashlib.sha256(result.read_bytes()).hexdigest()}  {result}")
