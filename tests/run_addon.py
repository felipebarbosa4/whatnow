#!/usr/bin/env python3
"""Execute the packaged addon under Lua 5.1 with a synthetic client."""

import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
import tempfile
from copy import deepcopy
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from check_planner_release import matches
from build_addon import PACK, PACK_SEAL, compare_pack, compile_pack, pack_digest, package, verify


def check_rejected_archive(original, changed, replacements, expected_error):
    with ZipFile(original) as source, ZipFile(changed, "w") as destination:
        for name in source.namelist():
            data = replacements[name] if name in replacements else source.read(name)
            destination.writestr(name, data)
    try:
        verify(changed)
    except ValueError as error:
        if expected_error not in str(error):
            raise
    else:
        raise RuntimeError(f"Package verification accepted {changed.name}.")


def check_pack_manifest(original, stage, manifest):
    # Per-file checks alone cannot establish that the two generated files describe the same pack.
    with ZipFile(original) as archive:
        seal = archive.read(f"WhatNow/{PACK_SEAL}")
    mismatched = seal + b"app.PackExpectedChecksum = -1\n"
    new_files = {**manifest["files"], PACK_SEAL: hashlib.sha256(mismatched).hexdigest()}
    check_rejected_archive(original, stage / "edited-seal.zip", {
        f"WhatNow/{PACK_SEAL}": mismatched,
        "WhatNow/Package.json": json.dumps({**manifest, "files": new_files}),
    }, "installed data pack check")

    pack = {**manifest["pack"], "coverage": [*manifest["pack"]["coverage"], "Synthetic unsupported coverage"]}
    pack["sha256"] = pack_digest(pack)
    check_rejected_archive(original, stage / "edited-manifest.zip", {
        "WhatNow/Package.json": json.dumps({**manifest, "pack": pack}),
    }, "generated data pack")
    print("PASS manifest coverage matches the generated pack", flush=True)


def check_planner_release(original, stage, manifest):
    version = manifest["addon_version"]
    with ZipFile(original) as source:
        main = source.read("WhatNow/Main.lua")
    changed = main.replace(f'local plannerRelease = "{version}"'.encode(),
                           b'local plannerRelease = "0.0.0-stale"', 1)
    files = {**manifest["files"], "Main.lua": hashlib.sha256(changed).hexdigest()}
    check_rejected_archive(original, stage / "stale-planner.zip", {
        "WhatNow/Main.lua": changed,
        "WhatNow/Package.json": json.dumps({**manifest, "files": files}),
    }, "Embedded planner release")

    save = stage / "WhatNow.lua"
    pack = manifest["pack"]
    marker = f'{version}/{pack["builds"][-1]}/{pack["revision"]}'
    field = f'["lastPlannerRelease"] = "{marker}",\n'
    header = '\nWhatNowCharacter = {\n["prefs"] = {\n["language"] = "enUS",\n},\n'
    valid = header + field + '["history"] = {\n"escaped \\" }", -- [1]\n},\n}\n'
    save.write_bytes(valid.replace("\n", "\r\n").encode())
    before = save.read_bytes()
    if not matches(original, save) or save.read_bytes() != before:
        raise RuntimeError("Expected a matching historical planner release in an unchanged save.")
    for text in (header + "}\n", valid.replace(version, "0.0.0-stale"),
                 valid.replace(pack["revision"], "other"), valid.replace(marker, f'{version}/0/{pack["revision"]}'),
                 valid.replace(field, field * 2), valid.replace(field, '["nested"] = {\n' + field + '},\n'),
                 valid.rstrip()[:-1], valid + "error('never execute')\n", "--[[\n" + valid + "]]\n"):
        save.write_text(text, encoding="utf-8")
        if matches(original, save):
            raise RuntimeError("An ambiguous, invalid or different planner release was accepted.")
    print("PASS packaged planner version and read-only historical release check", flush=True)


def check_character_save_scope(archive):
    with ZipFile(archive) as package_zip:
        toc = package_zip.read("WhatNow/WhatNow.toc").decode("utf-8-sig")
    scopes = {"## SavedVariablesPerCharacter": set(), "## SavedVariables": set()}
    for line in toc.splitlines():
        key, _, value = line.partition(":")
        if key.strip() in scopes:
            scopes[key.strip()].update(name.strip() for name in value.split(","))
    if "WhatNowCharacter" not in scopes["## SavedVariablesPerCharacter"] or "WhatNowCharacter" in scopes["## SavedVariables"]:
        raise RuntimeError("The package must declare WhatNowCharacter only as per-character saved data.")
    print("PASS the packaged manifest scopes WhatNowCharacter to the current character", flush=True)


def check_recipe_cycle(stage, interface):
    pack = json.loads(PACK.read_text(encoding="utf-8"))
    recipes = {recipe["id"]: recipe for recipe in pack["recipes"]}
    bolt, bag = recipes[2963], recipes[3755]
    if str(bolt["output"]) not in bag["inputs"]:
        raise RuntimeError("The synthetic cycle needs a final recipe that consumes the intermediate.")
    bolt["inputs"][str(bag["output"])] = 1
    fixture = stage / "cycle" / PACK.name
    fixture.parent.mkdir()
    fixture.write_text(json.dumps(pack), encoding="utf-8")
    recipe_items = PACK.with_name("recipe_items.json")
    shutil.copyfile(recipe_items, fixture.with_name(recipe_items.name))
    with patch("build_addon.PACK", fixture):
        try:
            compile_pack(interface)
        except ValueError as error:
            if str(error) != "Recipe dependency cycle.":
                raise
        else:
            raise RuntimeError("Pack compilation accepted a final output as its own intermediate input.")
    print("PASS the pack compiler rejects a cyclic intermediate recipe", flush=True)


def check_route_pack_update(stage, manifest):
    pack = json.loads(PACK.read_text(encoding="utf-8"))
    fixture = stage / "route-update" / PACK.name
    fixture.parent.mkdir()
    recipe_items = PACK.with_name("recipe_items.json")
    shutil.copyfile(recipe_items, fixture.with_name(recipe_items.name))

    def menethil_flight(candidate):
        return next(route for route in candidate["flightCorridors"] if route.get("fromID") == 7 and route.get("toID") == 6)

    retired = deepcopy(pack)
    nodes = retired["flightNetwork"]["nodes"]
    nodes[:] = [node for node in nodes if node["id"] != 6]
    for node in nodes:
        node["outbound"] = [landing for landing in node["outbound"] if landing != 6]

    disconnected = deepcopy(pack)
    for node in disconnected["flightNetwork"]["nodes"]:
        if 6 in node["outbound"]:
            node["outbound"] = [landing for landing in node["outbound"] if landing != 6]
    wrong_assignment = deepcopy(pack)
    menethil_flight(wrong_assignment)["fromPoint"]["assignment"] = 46763
    wrong_feeder = deepcopy(pack)
    boat = next(route for route in wrong_feeder["transportRoutes"] if route["fromMap"] == 1437 and route.get("fromFlightNodes"))
    boat["fromFlightNodes"]["Alliance"] = 2

    with patch("build_addon.PACK", fixture):
        if pack.get("timingPredecessor", {}).get("earlier"):
            def reject_timing_change(edit, message):
                invalid = deepcopy(pack)
                edit(invalid["timingPredecessor"], invalid["dungeonTiming"]["encounters"])
                fixture.write_text(json.dumps(invalid), encoding="utf-8")
                try:
                    compile_pack(manifest["interface"])
                except ValueError as error:
                    if message not in str(error):
                        raise
                else:
                    raise RuntimeError(f"Unexpected timing declaration accepted: {message}")

            for key, value in (("creature", 3975), ("partner", 3976), ("unitSource", "unknown")):
                def change_pair(claim, encounters):
                    next(row for row in encounters if row["id"] == 450)["pairedObjective"][key] = value
                reject_timing_change(change_pair, "Paired timing")
            for field in ("addedUnlockCaptions", "addedMeetingLandmarks"):
                if any(field in link for link in pack["timingPredecessor"]["earlier"]):
                    def disable_addition(claim, encounters):
                        next(link for link in claim["earlier"] if field in link)[field] = False
                    reject_timing_change(disable_addition, "Timing compatibility history")
            prior_encounter = next(link["addedEncounters"] for link in pack["timingPredecessor"]["earlier"] if "addedEncounters" in link)
            other_encounter = [2910] if prior_encounter == [450] else [450]
            for key, value in (("revision", "forever-71542.153"), ("addedEncounters", other_encounter),
                               ("addedEncounters", [448]), ("digest", "0" * 64)):
                def change_link(claim, encounters):
                    link = next(entry for entry in claim["earlier"] if "addedEncounters" in entry)
                    link[key] = value
                reject_timing_change(change_link, "Timing compatibility history")
            print("PASS timing validation rejects unrelated paired creatures and altered or skipped pack history", flush=True)
        if pack.get("unlockCaptions"):
            for key, value in (("id", 0), ("id", 12335), ("id", 12344), ("sourceName", "|cffff0000unknown")):
                invalid = deepcopy(pack)
                invalid["unlockCaptions"][0]["items"][0][key] = value
                fixture.write_text(json.dumps(invalid), encoding="utf-8")
                try:
                    compile_pack(manifest["interface"])
                except ValueError as error:
                    if "Unlock captions" not in str(error):
                        raise
                else:
                    raise RuntimeError(f"Unexpected unlock caption accepted: {key}={value}")
            print("PASS unlock captions reject unrelated or repeated items and unsafe labels", flush=True)
        if pack.get("weeklyMeetingLandmarks"):
            for key, value in (("instanceMap", 2974), ("map", 1447), ("source", "unknown"), ("x", -1)):
                invalid = deepcopy(pack)
                invalid["weeklyMeetingLandmarks"][0][key] = value
                fixture.write_text(json.dumps(invalid), encoding="utf-8")
                try:
                    compile_pack(manifest["interface"])
                except ValueError as error:
                    if "Weekly meeting landmarks" not in str(error):
                        raise
                else:
                    raise RuntimeError(f"Unexpected meeting landmark accepted: {key}")
            print("PASS weekly meeting points reject duplicates, wrong zones, unknown sources and invalid coordinates", flush=True)
        if pack.get("timingPredecessor") and pack.get("weeklyMeetingLandmarks"):
            for excluded in ([99999], [450, 450], [2735], [450, 2735]):
                invalid = deepcopy(pack)
                invalid["timingPredecessor"]["addedEncounters"] = excluded
                fixture.write_text(json.dumps(invalid), encoding="utf-8")
                try:
                    compile_pack(manifest["interface"])
                except ValueError as error:
                    if "Timing compatibility" not in str(error) and "existing timing inputs changed" not in str(error):
                        raise
                else:
                    raise RuntimeError(f"Unexpected predecessor encounter exclusion accepted: {excluded}")
            for key, value in (("difficulty", 0), ("listing", 33), ("difficultySource", "unknown")):
                invalid = deepcopy(pack)
                next(row for row in invalid["dungeonTiming"]["encounters"] if row["id"] == 2910)[key] = value
                fixture.write_text(json.dumps(invalid), encoding="utf-8")
                try:
                    compile_pack(manifest["interface"])
                except ValueError as error:
                    if "Scoped encounter timing" not in str(error):
                        raise
                else:
                    raise RuntimeError(f"Unexpected scoped encounter accepted: {key}={value}")
            print("PASS scoped encounter pack rejects wrong listing, difficulty, source and predecessor exclusions", flush=True)
        if pack.get("timingPredecessor", {}).get("addedBuilds"):
            for excluded in ([99999], pack["builds"], [71346], [71427, 71427]):
                invalid = deepcopy(pack)
                invalid["timingPredecessor"]["addedBuilds"] = excluded
                fixture.write_text(json.dumps(invalid), encoding="utf-8")
                try:
                    compile_pack(manifest["interface"])
                except ValueError as error:
                    if "Timing compatibility" not in str(error) and "existing timing inputs changed" not in str(error):
                        raise
                else:
                    raise RuntimeError(f"Unexpected predecessor build exclusion accepted: {excluded}")
        for invalid, expected in (
            (retired, "current faction-compatible nodes"),
            (disconnected, "current directed path"),
            (wrong_assignment, "unverified departure map assignment"),
            (wrong_feeder, "current node in its departure map and faction"),
        ):
            fixture.write_text(json.dumps(invalid), encoding="utf-8")
            try:
                compile_pack(manifest["interface"])
            except ValueError as error:
                if expected not in str(error):
                    raise
            else:
                raise RuntimeError(f"Pack compilation accepted a route without {expected}.")

        # A clean retirement removes the dependent corridors while retaining unrelated routes.
        retired["flightCorridors"] = [
            corridor for corridor in retired["flightCorridors"]
            if 6 not in (corridor.get("fromID"), corridor.get("toID"))
        ]
        if retired.get("timingPredecessor"):
            fixture.write_text(json.dumps(retired), encoding="utf-8")
            try:
                compile_pack(manifest["interface"])
            except ValueError as error:
                if "existing timing inputs changed" not in str(error):
                    raise
            else:
                raise RuntimeError("Timing compatibility accepted a changed flight network.")
            retired.pop("timingPredecessor")
            print("PASS compatible timing pack declarations reject changed routing inputs", flush=True)
        prefix, number = retired["revision"].rsplit(".", 1)
        retired["predecessor"] = retired["revision"]
        retired["revision"] = f"{prefix}.{int(number) + 1}"
        fixture.write_text(json.dumps(retired), encoding="utf-8")
        archive = package(fixture.parent)
    compare_pack(manifest["pack"], verify(archive)["pack"])
    with ZipFile(archive) as validated:
        validated.extractall(fixture.parent)
    print("PASS the pack compiler rejects retired flight links, disconnected paths and wrong map references", flush=True)
    return fixture.parent / "WhatNow"


def published_previous(stage, candidate, pin):
    """Fetch only the reviewed, immediately preceding public alpha for CI."""
    match = re.fullmatch(r"([0-9]+\.[0-9]+\.[0-9]+-alpha\.)([1-9][0-9]*)", candidate)
    if not match or int(match[2]) < 2:
        raise ValueError("Review the predecessor policy for this release series.")
    version = f"{match[1]}{int(match[2]) - 1}"
    name = f"WhatNow-{version}.zip"
    record = re.fullmatch(r"([0-9a-f]{64})  " + re.escape(name) + r"\n?", pin)
    if not record:
        raise ValueError(f"Expected a reviewed SHA-256 for {name} in tests/previous_release.sha256")
    archive = stage / name
    url = f"https://github.com/felipebarbosa4/whatnow/releases/download/v{version}/{name}"
    subprocess.run([
        "curl", "--disable", "--fail", "--silent", "--show-error", "--location", "--proto", "=https",
        "--retry", "2", "--max-time", "45", "--retry-max-time", "90", "--max-filesize", "16777216",
        "--output", str(archive), url,
    ], check=True)
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    if digest != record[1]:
        raise ValueError(f"Published ZIP differs from the reviewed SHA-256 for {name}")
    manifest = verify(archive)
    if manifest["addon_version"] != version:
        raise ValueError(f"Unexpected addon version in {name}")
    print(f"Verified predecessor {name} SHA-256 {digest} for {candidate}", flush=True)
    return archive, manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group()
    source.add_argument(
        "--previous", type=Path, metavar="ZIP",
        help="Replay upgrade and rollback with an accepted release.",
    )
    source.add_argument(
        "--published-previous", action="store_true",
        help="Download and replay the exact preceding public alpha after verifying its pinned digest.",
    )
    arguments = parser.parse_args()
    build = ROOT / "build"
    build.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=build) as directory:
        stage = Path(directory)
        original = package(stage)
        second = package(stage / "rebuild")
        if original.read_bytes() != second.read_bytes():
            raise RuntimeError("Repeating the package build changed its bytes.")
        manifest = verify(original)
        with ZipFile(original) as archive:
            archive.extractall(stage)
        predecessor_path = ""
        if arguments.published_previous or arguments.previous:
            if arguments.published_previous:
                pin = (ROOT / "tests/previous_release.sha256").read_text(encoding="ascii")
                path, previous = published_previous(stage, manifest["addon_version"], pin)
            else:
                path = stage / "previous.zip"
                shutil.copyfile(arguments.previous, path)
                previous = verify(path)
            compare_pack(previous["pack"], manifest["pack"])
            previous_folder = stage / "previous"
            with ZipFile(path) as archive:
                archive.extractall(previous_folder)
            predecessor_path = str(previous_folder / "WhatNow")
        check_pack_manifest(original, stage, manifest)
        check_character_save_scope(original)
        check_planner_release(original, stage, manifest)
        check_recipe_cycle(stage, manifest["interface"])
        retired_path = check_route_pack_update(stage, manifest)
        fixture_args = [str(stage / "WhatNow"), predecessor_path, str(retired_path)]
        fixture = ROOT / "tests" / "replay.lua"
        interpreter = shutil.which("lua5.1")
        if interpreter:
            subprocess.run([interpreter, str(fixture), *fixture_args], check=True)
        else:
            from lupa.lua51 import LuaRuntime

            runtime = LuaRuntime()
            runtime.globals().arg = runtime.table_from(fixture_args)
            runtime.execute(fixture.read_text(encoding="utf-8"), name=str(fixture))


if __name__ == "__main__":
    main()
