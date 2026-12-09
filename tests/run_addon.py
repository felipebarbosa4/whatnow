#!/usr/bin/env python3
"""Execute the packaged addon under Lua 5.1 with a synthetic client."""

import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from build_addon import package, verify


def main():
    build = ROOT / "build"
    build.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=build) as directory:
        stage = Path(directory)
        original = package(stage)
        second = package(stage / "rebuild")
        if original.read_bytes() != second.read_bytes():
            raise RuntimeError("Repeating the package build changed its bytes.")
        verify(original)
        with ZipFile(original) as archive:
            archive.extractall(stage)
        addon = stage / "WhatNow"
        fixture = ROOT / "tests" / "replay.lua"
        interpreter = shutil.which("lua5.1")
        if interpreter:
            subprocess.run([interpreter, str(fixture), str(addon)], check=True)
        else:
            from lupa.lua51 import LuaRuntime

            runtime = LuaRuntime()
            runtime.globals().arg = runtime.table_from({1: str(addon)})
            runtime.execute(fixture.read_text(encoding="utf-8"), name=str(fixture))


if __name__ == "__main__":
    main()
