"""Exercise the packaged addon with a local copy of TomTom file 9964066."""

import argparse
import hashlib
import io
import tempfile
from pathlib import Path
from zipfile import ZipFile

from lupa.lua51 import LuaRuntime

from run_addon import ROOT, package, verify


PUBLISHER_SHA256 = "40ba58f6dd524d7449257aaeba67d7acb6c158c15bbc2fe84c0754c29164ee73"
MODULES = (
    "libs/LibStub/LibStub.lua",
    "libs/CallbackHandler-1.0/CallbackHandler-1.0.lua",
    "AddonCore.lua",
    "core/callbacks.lua",
    "modules/crazy_arrow/crazy_arrow.lua",
)


def replay(stage, data, marker):
    lua = LuaRuntime(register_eval=False, register_builtins=False)
    with ZipFile(io.BytesIO(data)) as provider:
        sources = lua.table_from([
            lua.compile(provider.read("TomTom/" + name).decode("utf-8-sig"), name="@" + name)
            for name in MODULES
        ])
        toc = provider.read("TomTom/TomTom.toc").decode("utf-8-sig")
    tests = ROOT / "tests"
    scenario = lua.execute((tests / "tomtom.lua").read_text(encoding="utf-8"), sources, toc, marker,
                           name="@tests/tomtom.lua")
    lua.globals().arg = lua.table_from({1: str(stage / "WhatNow"), 4: scenario})
    lua.execute((tests / "replay.lua").read_text(encoding="utf-8"), name="@tests/replay.lua")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    args = parser.parse_args()
    data = args.archive.read_bytes()
    if hashlib.sha256(data).hexdigest() != PUBLISHER_SHA256:
        parser.error("Expected the reviewed TomTom v4.5.0-release ZIP (file 9964066)")

    with tempfile.TemporaryDirectory() as directory:
        stage = Path(directory)
        archive = package(stage)
        verify(archive)
        print(archive.name, hashlib.sha256(archive.read_bytes()).hexdigest(), flush=True)
        with ZipFile(archive) as addon:
            addon.extractall(stage)
        for marker in (False, True):
            replay(stage, data, marker)


if __name__ == "__main__":
    main()
