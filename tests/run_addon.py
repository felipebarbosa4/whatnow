#!/usr/bin/env python3
"""Execute the packaged addon under Lua 5.1 with a synthetic client."""

import argparse
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from build_addon import PACK_SEAL, compare_pack, pack_digest, package, verify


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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--previous", type=Path, metavar="ZIP",
        help="Replay upgrade and rollback with an accepted release.",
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
        fixture_args = [str(stage / "WhatNow")]
        if arguments.previous:
            previous = verify(arguments.previous)
            compare_pack(previous["pack"], manifest["pack"])
            previous_folder = stage / "previous"
            with ZipFile(arguments.previous) as archive:
                archive.extractall(previous_folder)
            fixture_args.append(str(previous_folder / "WhatNow"))
        check_pack_manifest(original, stage, manifest)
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
