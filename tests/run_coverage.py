#!/usr/bin/env python3
"""Replay an explicitly trusted release ZIP for WN-C03. This executes addon Lua."""
import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
from itertools import product
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from build_addon import verify

BUILDS = (71346, 71427, 71542, 71619)
CLASSES = "DRUID HUNTER MAGE PALADIN PRIEST ROGUE SHAMAN WARLOCK WARRIOR".split()
FACTIONS = ("Alliance", "Horde")
CASES = list(product(BUILDS, CLASSES, FACTIONS))
ROLE = re.compile(r"[1-9][0-9]*=(?:Unassigned|Caster|Healer|Melee|Ranged|Tank)")


def check_scope(pack):
    if (pack["edition"] != "Forever" or pack["levelCap"] != 60
            or sorted(pack["builds"]) != list(BUILDS) or sorted(pack["classes"]) != CLASSES):
        raise ValueError("Review release coverage against the new pack before publishing results.")


def validate(lines):
    rows, profiles = {}, {}
    for line in lines:
        build, token, faction, level, roles, book, quest, reward = line.split("|")
        key = int(build), token, faction
        if key not in CASES or key in rows or level != "60":
            raise ValueError(f"Unexpected, duplicate or out-of-scope result {line}")
        groups = roles.split(",")
        if (not all(ROLE.fullmatch(g) for g in groups) or len(groups) != 3
                or len({g.split("=")[0] for g in groups}) != 3
                or not all(re.fullmatch("[1-9][0-9]*", n) for n in (book, quest, reward))):
            raise ValueError(f"Malformed profile for {key}")
        profile = dict(roles=groups, book=int(book), quest=int(quest), reward=int(reward))
        if profiles.setdefault(token, profile) != profile:
            raise ValueError(f"Inconsistent class profile for {key}")
        rows[key] = dict(build=int(build), token=token, faction=faction, level=int(level), **profile)
    if len(rows) != len(CASES):
        raise ValueError(f"Missing cases {sorted(set(CASES) - rows.keys())}")
    for field in ("quest", "book", "reward"):
        if len({row[field] for row in profiles.values()}) != len(CLASSES):
            raise ValueError(f"Duplicate {field} across class cases")
    return [rows[key] for key in CASES]


def validate_routines(lines):
    farms = {"Alliance": "Jangolode Mine", "Horde": "The Merchant Coast"}
    results = {}
    for line in lines:
        build, token, faction, level, *observations = line.split("|")
        key = int(build), token, faction
        if key not in CASES or key in results or level != "60":
            raise ValueError(f"Unexpected or duplicate routine {key}")
        if observations != ["5", farms[faction], "3", "8", "Use Hearthstone", "40", "55", "0", "true", "true"]:
            raise ValueError(f"Unexpected routine evidence for {key}: {observations}")
        gain, farm, reserved, kept, hearth, first, second, spent, crafted, rewarded = observations
        results[key] = dict(agility_gain=int(gain), farm=farm, linen_reserved=int(reserved),
                            linen_kept=int(kept), return_action=hearth, fare_quotes=[int(first), int(second)],
                            fare_spent=int(spent), output_observed=crafted == "true", rewarded=rewarded == "true")
    if len(results) != len(CASES):
        raise ValueError(f"Missing routines {sorted(set(CASES) - results.keys())}")
    return results


def replay(script, path, root, args):
    lua = shutil.which("lua5.1")
    if lua:
        result = subprocess.run([lua, str(path), *args], capture_output=True, text=True, cwd=root)
        if result.returncode:
            raise RuntimeError(result.stderr)
        return result.stdout.splitlines()
    from lupa.lua51 import LuaRuntime
    output = []
    vm = LuaRuntime()
    vm.globals().arg = vm.table_from(args)
    vm.globals().print = output.append
    vm.execute(script)
    return output


def run_scenario(stage, prefix, filename, version):
    script = prefix + "\n" + (ROOT / "tests" / filename).read_text(encoding="utf-8")
    path = stage / filename
    path.write_text(script, encoding="utf-8")
    lines = []
    for build, token, faction in CASES:
        args = [(stage / "WhatNow").as_posix(), token, faction, str(build), version]
        try:
            line, = replay(script, path, stage, args)
            if line.split("|")[:3] != [str(build), token, faction]:
                raise ValueError(f"Wrong profile returned {line}")
            lines.append(line)
        except Exception as error:
            raise RuntimeError(f"Failed {filename} {build} {token} {faction}") from error
    return lines


def run(archive):
    # Bind verification, execution and digest to one copy of the candidate.
    with TemporaryDirectory() as folder:
        stage = Path(folder)
        candidate = stage / "candidate.zip"
        shutil.copyfile(archive, candidate)
        manifest = verify(candidate)
        pack = manifest["pack"]
        check_scope(pack)
        with ZipFile(candidate) as z:
            for name in z.namelist():
                if (not name.startswith("WhatNow/") or "\\" in name or ":" in name
                        or any(part in {"", ".", ".."} for part in name.split("/"))):
                    raise ValueError(f"Unsafe package entry {name}")
            z.extractall(stage)
        source = (ROOT / "tests/replay.lua").read_text(encoding="utf-8")
        prefix, _ = source.split("\n-- Synthetic client setup ends here.\n")
        lines = run_scenario(stage, prefix, "coverage.lua", manifest["addon_version"])
        rows = validate(lines)
        routine_lines = run_scenario(stage, prefix, "coverage_routine.lua", manifest["addon_version"])
        routines = validate_routines(routine_lines)
        for row in rows:
            row["routine"] = routines[row["build"], row["token"], row["faction"]]
        rejected = check_failures(pack, lines, routine_lines)
        return dict(addon=manifest["addon_version"], pack=pack["revision"], edition=pack["edition"],
                    interface=manifest["interface"], sha256=hashlib.sha256(candidate.read_bytes()).hexdigest(),
                    evidence="Synthetic Lua 5.1", region="unspecified", levels=[59, 60],
                    domains=["onboarding", "session", "equipment roles", "quests", "class books", "bag pointer",
                             "navigation", "pause and reload", "compatibility", "carried gear", "local farm",
                             "profession stock", "Hearthstone", "taxi offers"],
                    cases=rows, rejection_checks=rejected)


def check_failures(pack, lines, routines):
    rejected = 0
    # Exercise the same validators against omissions and corrupt evidence.
    for bad in (BUILDS[:-1], (*BUILDS, BUILDS[0]), (*BUILDS, 99999)):
        try:
            check_scope({**pack, "builds": bad})
        except ValueError:
            rejected += 1
            continue
        raise RuntimeError("Release build mismatch passed coverage checks")
    for bad in (lines[1:], lines + lines[:1], [lines[0].replace("Alliance", "Unknown"), *lines[1:]],
                [lines[0].rsplit("|", 1)[0] + "|0", *lines[1:]], [*lines[:-1], lines[-2]]):
        try:
            validate(bad)
        except ValueError:
            rejected += 1
            continue
        raise RuntimeError("Invalid coverage passed verification")
    for bad in (routines[1:], routines + routines[:1],
                [routines[0].replace("Jangolode Mine", "The Merchant Coast"), *routines[1:]],
                [routines[0].replace("|55|0|", "|55|55|"), *routines[1:]],
                [routines[0].rsplit("|", 1)[0], *routines[1:]]):
        try:
            validate_routines(bad)
        except ValueError:
            rejected += 1
            continue
        raise RuntimeError("Invalid routine passed verification")
    return rejected


def markdown(report):
    lines = [
        "# WhatNow class coverage",
        "",
        f"**{len(report['cases'])} synthetic profiles passed** for {report['addon']} on WoW {report['edition']} "
        f"with pack `{report['pack']}` and interface {report['interface']}.",
        "",
        f"ZIP SHA-256 `{report['sha256']}`",
        "",
        "A + H means separate Alliance and Horde inputs in fresh Lua 5.1 clients. These inputs test "
        "class handling independently of faction. They make no claim about playable combinations, "
        "regional availability or live results. Region is unspecified.",
        "",
        "| Class | " + " | ".join(map(str, BUILDS)) + " | Talent skill → comparison role | Book → quest → reward |",
        "| --- | " + " --- |" * len(BUILDS) + " --- | --- |",
    ]
    for token in CLASSES:
        row = next(case for case in report["cases"] if case["token"] == token)
        roles = ", ".join(role.replace("=", " → ") for role in row["roles"])
        lines.append(f"| {token.title()} |" + " A + H |" * len(BUILDS) +
                     f" {roles} | {row['book']} → {row['quest']} → {row['reward']} |")
    lines.extend([
        "",
        "Each profile runs two separate Lua clients. The routine starts from a new character state "
        "with setup complete. Each JSON case includes the observed routine values.",
        "",
        "## Class and quest scenario",
        "",
        "- No guide at 59. At 60, complete the welcome, skip the timer, start Auto for 30 minutes, open settings, "
        "switch to Quests and back, reload with 29 minutes left, skip on return and reload without a timer.",
        "- Check three committed talent groups separately. Mixed or staged talents leave the role "
        "unassigned. A chosen Tank override stays on its original loadout across reload.",
        "- Ignore a cosmetic class and withhold class work when the base class is hidden. "
        "Advance on quest receipt, ignore a duplicate receipt, pause, reload, resume and abandon without credit.",
        "- Reject eight other books. Hold the matching quest when its book, charge, readiness, "
        "Crescent Key or timed route is unconfirmed. Switch to a local reward and preserve manual review.",
        "- Locate the book in a bag and backpack. Check scaled pointer placement and fallback on a "
        "closed bag, changed button, hidden geometry, lock, link change, pause, combat and open offer.",
        "- On confirmed access, show the North "
        "entrance arrow and the reward item, reject the wrong wing and NPC, and use an indoor arrow "
        "only with a waypoint. Withdraw it when the marker disappears. Require the turn-in event for progress.",
        "- Preserve progress on a simulated unsupported build.",
        "",
        "## Equipment, gathering, crafting and travel scenario",
        "",
        "- Auto locates the stronger cloak in backpack slot 2 and shows +5 Agility. Equipping it ends that review.",
        "- On changing zones, Alliance goes to Jangolode Mine and Horde to The Merchant Coast. "
        "A full bag prevents gathering. A partial stack makes linen eligible again.",
        "- Request three Linen Bandages, keep eight cloth protected and reserve only three more. "
        "Wait for the output before granting credit.",
        "- Wait for observed Hearthstone readiness and respect the choice to save it. "
        "Withdraw an unreadable taxi fare between quotes of 40 and 55 copper. Closing the map spends nothing.",
        "- Restore automatic Hearthstone guidance, simulate an arrival and require a separate quest receipt. "
        "Keep the observed craft completion.",
        "",
        f"**{report['rejection_checks']} rejection checks** cover invalid build sets, missing and duplicate results, "
        "wrong profiles, malformed evidence, faction mismatch and incorrect spending.",
        "",
        "## Limits and reproduction",
        "",
        "The checks exercise guide text and frame state. Rendering, real inventory changes, server "
        "acceptance and the signed-in class matrix remain open under WN-C03. This matrix does not "
        "repeat every profession, farm, PvP or travel test for every class.",
        "",
        "Run `python3 tests/run_coverage.py path/to/trusted.zip` from the matching checkout with Lua 5.1 "
        "or Python's lupa.lua51. The command executes the archive. Compare the digest above before "
        "using this snapshot for a release. CI retains the per-case JSON and Markdown with its ZIP.",
        "",
    ])
    return "\n".join(lines)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    args = parser.parse_args()
    report = run(args.archive)
    output = ROOT / "build"
    output.mkdir(exist_ok=True)
    for suffix, text in (("json", json.dumps(report, indent=2, sort_keys=True) + "\n"), ("md", markdown(report))):
        (output / f"coverage-report.{suffix}").write_bytes(text.encode("utf-8"))
    print(f"PASS {len(report['cases'])} profiles with two isolated scenarios each "
          f"and {report['rejection_checks']} rejection checks for {report['sha256']}")
