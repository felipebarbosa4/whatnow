#!/usr/bin/env python3
"""Compare trusted WhatNow packages on a fixed synthetic Lua 5.1 workload."""

import argparse
import hashlib
import sys
import tempfile
from pathlib import Path
from time import perf_counter
from zipfile import ZipFile

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from build_addon import verify


WORKLOAD = """
class = "HUNTER"
for id = 910001, 910032 do
    quests[#quests + 1] = { id = id, title = "Synthetic quest " .. id, ready = false, map = 90001 }
end
local rows, points, labels, sizes = 0, 0, 0, 0
local info, waypoint = C_QuestLog.GetInfo, C_QuestLog.GetNextWaypoint
local label, size = C_Map.GetMapInfo, C_Map.GetMapWorldSize
C_QuestLog.GetInfo = function(i) rows = rows + 1 return info(i) end
C_QuestLog.GetNextWaypoint = function(id) points = points + 1 return waypoint(id) end
C_Map.GetMapInfo = function(id) labels = labels + 1 return label(id) end
C_Map.GetMapWorldSize = function(id) sizes = sizes + 1 return size(id) end
C_QuestLog.IsAccountQuest = function() return false end
C_QuestLog.IsQuestFlaggedCompleted = function() return false end
C_QuestLog.IsRepeatableQuest = function() return false end
C_QuestLog.GetMaxNumQuestsCanAccept = function() return 40 end
C_Item = { GetItemCount = function() return 0 end }
GetServerTime = function() return 1800000000 end
local event = boot()
SlashCmdList.WHATNOW("session 30")
local function refresh()
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and not detailsShown())
end
for i = 1, 5 do refresh() end
rows, points, labels, sizes = 0, 0, 0, 0
refresh()
assert(rows == 34 and points == 34)
local labelReads, sizeReads = labels, sizes
local times, heaps = {}, {}
for i = 1, 7 do
    collectgarbage("collect")
    collectgarbage("stop")
    local before = collectgarbage("count")
    local started = benchmark_now()
    for j = 1, 20 do refresh() end
    times[i] = (benchmark_now() - started) * 1000 / 20
    heaps[i] = (collectgarbage("count") - before) / 20
    collectgarbage("restart")
end
table.sort(times)
table.sort(heaps)
return labelReads, sizeReads, times[4], heaps[4]
"""


def benchmark(package):
    verify(package)
    source = (ROOT / "tests/replay.lua").read_text(encoding="utf-8")
    prefix, separator, _ = source.partition("\ndo\n    local timers, logReads = {}, 0")
    if not separator:
        raise RuntimeError("Could not identify the synthetic client setup in replay.lua")
    with tempfile.TemporaryDirectory() as directory:
        with ZipFile(package) as archive:
            archive.extractall(directory)
        lua = LuaRuntime()
        lua.globals().arg = lua.table_from([str(Path(directory).resolve() / "WhatNow")])
        lua.globals().benchmark_now = perf_counter
        labels, sizes, elapsed, allocated = lua.execute(prefix + WORKLOAD, name="Auto benchmark")
    print(package.name, hashlib.sha256(package.read_bytes()).hexdigest())
    print(f"34 rows, 34 waypoints, {labels} map names, {sizes} map sizes, "
          f"{elapsed:.3f} ms and {allocated:.2f} KiB per synthetic refresh (median batch)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("packages", type=Path, nargs="+")
    for package in parser.parse_args().packages:
        benchmark(package)
