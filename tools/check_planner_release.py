#!/usr/bin/env python3
"""Compare a single local WhatNow save with an explicit verified package."""

import argparse
import re
from pathlib import Path
from zipfile import BadZipFile, ZipFile

from build_addon import verify

# Only the subset emitted by the client for WhatNow. Reject unfamiliar forms.
STRING = rb'"(?:[^"\\\r\n]|\\.)*"'
NUMBER = rb'-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?'
ENTRY = re.compile(
    rb'(?:\[(?P<key>' + STRING + rb'|' + NUMBER + rb')\]\s*=\s*)?'
    rb'(?P<value>' + STRING + rb'|' + NUMBER + rb'|true|false|nil|\{\}|\{|\})'
    rb'(?P<comma>,?)\s*(?:--\s*\[\d+\])?'
)
FIELD = b'"lastPlannerRelease"'


def recorded_release(path):
    """Read one top-level field. Never load Lua or expose unrelated values."""
    if path.name != "WhatNow.lua" or not path.is_file() or path.stat().st_size > 8 * 1024 * 1024:
        return None
    depth, closed, marker = 0, False, None
    with path.open("rb") as stream:
        for raw in stream:
            if len(raw) > 65536:
                return None
            line = raw.strip()
            if not line:
                continue
            if closed:
                return None
            if not depth:
                if not re.fullmatch(rb"WhatNowCharacter\s*=\s*\{", line):
                    return None
                depth = 1
                continue
            entry = ENTRY.fullmatch(line)
            if not entry:
                return None
            key, value, comma = entry.groups()
            if value == b"}":
                if key or bool(comma) != (depth > 1):
                    return None
                depth -= 1
                closed = not depth
                continue
            if depth == 1 and key == FIELD:
                if marker is not None or not value.startswith(b'"'):
                    return None
                marker = value[1:-1]
            if value == b"{":
                if comma or depth >= 64:
                    return None
                depth += 1
            elif not comma:
                return None
    return marker if closed else None


def matches(archive, save):
    manifest = verify(archive)
    with ZipFile(archive) as package:
        if b"state.lastPlannerRelease =" not in package.read("WhatNow/Main.lua"):
            return False
    pack = manifest["pack"]
    marker = recorded_release(save)
    return any(marker == f"{manifest['addon_version']}/{build}/{pack['revision']}".encode()
               for build in pack["builds"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("save", type=Path, help="One per-character SavedVariables/WhatNow.lua")
    args = parser.parse_args()
    try:
        matched = matches(args.archive, args.save)
    except (OSError, BadZipFile, ValueError, KeyError, TypeError, RuntimeError):
        matched = False
    if matched:
        print("Matching planner refresh recorded. Current session and screen unverified.")
        return 0
    print("No verified matching planner record.")
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
