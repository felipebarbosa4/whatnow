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
build = benchmark_build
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
local probes = 0
if benchmark_objectives then
    Enum = setmetatable({ QuestFrequency = { Default = 0 } }, { __index = Enum or {} })
    local baseInfo = C_QuestLog.GetInfo
    C_QuestLog.GetInfo = function(index)
        local data = baseInfo(index)
        data.frequency = 0
        return data
    end
    GetNumGroupMembers = function() return 0 end
    C_QuestLog.IsQuestTrivial = function() return false end
    C_QuestLog.GetQuestObjectives = function(id)
        probes = probes + 1
        local count = questByID(id).ready and 5 or id % 5
        return {{ text = "Marsh prowlers: " .. count .. "/5", type = "monster", finished = count == 5,
            numFulfilled = count, numRequired = 5 }}
    end
end
local event = boot()
SlashCmdList.WHATNOW("session 30")
local function refresh()
    probes = 0
    event("QUEST_LOG_UPDATE")
    assert(not benchmark_objectives or probes == 34)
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


def benchmark(package, objectives, build):
    verify(package)
    source = (ROOT / "tests/replay.lua").read_text(encoding="utf-8")
    prefix, separator, _ = source.partition("\n-- Synthetic client setup ends here.\n")
    if not separator:
        raise RuntimeError("Could not identify the synthetic client setup in replay.lua")
    with tempfile.TemporaryDirectory() as directory:
        with ZipFile(package) as archive:
            archive.extractall(directory)
        lua = LuaRuntime()
        lua.globals().arg = lua.table_from([str(Path(directory).resolve() / "WhatNow")])
        lua.globals().benchmark_now = perf_counter
        lua.globals().benchmark_objectives = objectives
        lua.globals().benchmark_build = build
        labels, sizes, elapsed, allocated = lua.execute(prefix + WORKLOAD, name="Auto benchmark")
    print(package.name, "build", build, hashlib.sha256(package.read_bytes()).hexdigest())
    counter = "34 objective reads, " if objectives else ""
    print(f"34 rows, 34 waypoints, {counter}{labels} map names, {sizes} map sizes, "
          f"{elapsed:.3f} ms and {allocated:.2f} KiB per synthetic refresh (median batch)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--objectives", action="store_true", help="Include monster counters behind a ready hand-in")
    parser.add_argument("--build", default="71346", choices=("71346", "71427", "71542", "71619"))
    parser.add_argument("packages", type=Path, nargs="+")
    args = parser.parse_args()
    for package in args.packages:
        benchmark(package, args.objectives, args.build)
