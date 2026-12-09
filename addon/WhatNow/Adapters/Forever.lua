local _, app = ...
local Forever = {}
app.Forever = Forever
local E = app.Evidence

local function plain(value)
    if type(value) ~= "nil" and not (issecretvalue and issecretvalue(value)) then return value end
end

local function read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f = pcall(fn, ...)
    if ok then return plain(a), plain(b), plain(c), plain(d), plain(e), plain(f) end
end

local function field(record, key, kind)
    if type(record) ~= "table" then return end
    local value = plain(record[key])
    if type(value) == kind then return value end
end

local function name(value)
    if type(value) ~= "string" then return end
    value = value:gsub("|", ""):gsub("%c", " ")
    if value:match("%S") then return value end
end

local function vector(point)
    if type(point) == "table" then return read(plain(point.GetXY), point) end
end

local function mapLabel(map)
    if not E.integer(map) or map == 0 then return end
    return name(field(read(C_Map and C_Map.GetMapInfo, map), "name", "string"))
end

local function questLocation(questID, api)
    local map, x, y = read(api.GetNextWaypoint, questID)
    local label = mapLabel(map)
    if label then
        return { name = label, point = E.point(map, x, y) }
    end
end

local function questSnapshot()
    local api = C_QuestLog
    local result = {}
    if not api then return result, "unknown" end
    local shown, total = read(api.GetNumQuestLogEntries)
    if not E.integer(shown) or not E.integer(total) then return result, "unknown" end
    for index = 1, math.min(shown, 300) do
        local info = read(api.GetInfo, index)
        local id = field(info, "questID", "number")
        local title = name(field(info, "title", "string"))
        if E.integer(id) and id > 0 and title and field(info, "isHeader", "boolean") == false
            and field(info, "isHidden", "boolean") == false and read(api.IsOnQuest, id) == true then
            result[#result + 1] = {
                id = id,
                title = title,
                ready = read(api.ReadyForTurnIn, id),
                failed = read(api.IsFailed, id),
                task = field(info, "isTask", "boolean"),
                groupSize = field(info, "suggestedGroup", "number"),
                elite = read(api.IsEliteQuest, id),
                frequency = field(info, "frequency", "number"),
                location = questLocation(id, api),
            }
        end
    end
    local coverage = #result == total and shown <= 300 and "visible log" or "partial log"
    return result, coverage
end

function Forever.compatibility()
    local version, build, _, interface = read(GetBuildInfo)
    local project, forever = plain(WOW_PROJECT_ID), plain(WOW_PROJECT_CAMELOT)
    local matches = app.Pack.contract == 1 and app.Pack.edition == "Forever"
        and type(version) == "string" and version:match("^1%.60%.1$")
        and interface == app.Pack.interface
        and (not forever or not project or project == forever)
    if matches then
        for _, supported in ipairs(app.Pack.builds) do
            if tonumber(build) == supported then return true, supported end
        end
    end
    return false
end

function Forever.capture(revision, prefs)
    local compatible, build = Forever.compatibility()
    local snapshot = { revision = revision, compatible = compatible, build = build, facts = {}, quests = {} }
    if not compatible then return snapshot end

    local function observe(key, value, source)
        snapshot.facts[key] = E.observed(value, source, revision)
    end

    local clock = read(GetTime)
    snapshot.observedAt = E.finite(clock) and clock or nil
    local combat = read(InCombatLockdown)
    local dead = read(UnitIsDeadOrGhost, "player")
    local taxi = read(UnitOnTaxi, "player")
    local unsafe
    if combat == true or dead == true or taxi == true then
        unsafe = true
    elseif combat == false and dead == false and taxi == false then
        unsafe = false
    end
    observe("unsafe", unsafe, "combat, life and taxi state")

    local _, class = read(UnitClass, "player")
    local level = read(UnitLevel, "player")
    observe("class", name(class), "UnitClass")
    observe("level", E.integer(level) and level > 0 and level or nil, "UnitLevel")
    observe("faction", name(read(UnitFactionGroup, "player")), "UnitFactionGroup")
    observe("gameMode", read(C_GameRules and C_GameRules.GetActiveGameMode), "C_GameRules.GetActiveGameMode")
    observe("otherOwner", prefs.owner ~= "whatnow" and read(C_Map and C_Map.HasUserWaypoint) == true,
        "C_Map.HasUserWaypoint and local navigation preference")

    if unsafe ~= false then return snapshot end
    local cash = read(GetMoney)
    observe("cash", E.integer(cash) and cash or nil, "GetMoney, copper")
    local map = read(C_Map and C_Map.GetBestMapForUnit, "player")
    if E.integer(map) and map > 0 then
        local pos = read(C_Map.GetPlayerMapPosition, map, "player")
        local x, y = vector(pos)
        observe("position", E.point(map, x, y), "C_Map.GetPlayerMapPosition")
    end
    observe("bind", name(read(GetBindLocation)), "GetBindLocation, name only")
    snapshot.quests, snapshot.questCoverage = questSnapshot()
    return snapshot
end

function Forever.eventQuestID(value)
    value = plain(value)
    if E.integer(value) and value > 0 then return value end
end
