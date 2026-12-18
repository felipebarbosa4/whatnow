local _, app = ...
local E, F = app.Evidence, app.Forever
local Questie = {}
app.Questie = Questie

-- Read only the current log's IDs. A name index would scan the entire provider
-- and cannot distinguish repeated quest titles or successive stages.
local provider, getter, cache, count
local function library()
    if getter ~= GetLibQuestieDB then
        getter, provider, cache, count = GetLibQuestieDB, nil, {}, 0
    end
    if type(getter) ~= "function" then return end
    if provider == nil then provider = F.plain(getter(6, "WhatNow")) or false end
    if provider and provider.flavor and provider.flavor.name == "Forever" then return provider end
end

local function positive(n)
    return E.integer(n) and n > 0
end

-- Contract 6 exposes the Forever zone mapping as a table literal in support
-- data. Read an exact numeric entry only. Never execute another addon's text.
local function zoneMap(db, area)
    local zones = db.Support.Get("ZoneDB").private
    local function lookup(rows)
        if type(rows) == "table" then return rows[area] end
        if type(rows) == "string" then
            return tonumber((rows:match("\n%s*%[" .. area .. "%]%s*=%s*(%d+)%s*,")))
        end
    end
    local override = lookup(zones.areaIdToUiMapIdOverride)
    if override ~= nil then return end -- May be a display alias or an instance entrance.
    local map = lookup(zones.areaIdToUiMapId)
    if positive(map) then return map end
end

local function single(rows)
    if type(rows) == "table" and next(rows) == 1 and next(rows, 1) == nil then return rows[1] end
end

local function target(db, id, ready)
    local groups
    if ready then groups = db.Quest.finishedBy(id) else groups = db.Quest.objectives(id) end
    if type(groups) ~= "table" then return end
    local kind, row
    for key, list in pairs(groups) do
        if type(list) ~= "table" then return end
        if next(list) then
            if kind or (key ~= 1 and key ~= 2 and (ready or key ~= 3)) then return end
            kind, row = key, single(list)
        end
    end
    if not row then return end
    if ready then return kind, row end
    if type(row) ~= "table" or not positive(row[1]) then return end
    if kind ~= 3 then return kind, row[1] end
    local item = row[1]
    local npcs, objects = db.Item.npcDrops(item), db.Item.objectDrops(item)
    local containers = db.Item.itemDrops(item)
    if containers and next(containers) then return end
    if npcs and next(npcs) and not (objects and next(objects)) then return 1, single(npcs), item end
    if objects and next(objects) and not (npcs and next(npcs)) then return 2, single(objects), item end
end

local function resolve(db, id, ready)
    local kind, entity, item = target(db, id, ready)
    if not positive(entity) then return end
    local records = kind == 1 and db.Npc or db.Object
    local name = F.name(records.name(entity))
    local match = name
    if item then match = F.name(db.Item.name(item)) end
    if not name or not match then return end
    local spawns = records.spawns(entity)
    if type(spawns) ~= "table" then return end
    local area, points = next(spawns)
    if not positive(area) or next(spawns, area) or type(points) ~= "table" or not next(points) then return end
    local map = zoneMap(db, area)
    if not map then return end
    local result = { map = map, area = area, name = name, match = match,
        objective = item and "item" or (kind == 1 and "monster" or "object") }
    local spot = single(points)
    if type(spot) ~= "table" or spot[3] ~= nil then return result end
    local path = kind == 1 and records.waypoints(entity)
    if path and next(path) then return result end
    local x, y = spot[1], spot[2]
    if E.finite(x) and E.finite(y) and x > 0 and x < 100 and y > 0 and y < 100 then
        result.x, result.y = x / 100, y / 100
    end
    return result
end

local function record(db, quest, now)
    local id = quest.id
    local old = cache[id]
    if old and old.ready == quest.ready and now >= old.at and now - old.at < 30 then return old.value end
    if count >= 96 then cache, count = {}, 0 end
    local value = resolve(db, id, quest.ready)
    if not cache[id] then count = count + 1 end
    cache[id] = { ready = quest.ready, value = value, at = now }
    return value
end

local function activeObjective(id, data)
    local rows = F.read(C_QuestLog.GetQuestObjectives, id)
    if type(rows) ~= "table" then return end
    local row
    for _, objective in pairs(rows) do
        if F.field(objective, "finished", "boolean") ~= true then
            if row then return end
            row = objective
        end
    end
    if not row or F.field(row, "finished", "boolean") ~= false
        or F.field(row, "type", "string") ~= data.objective then return end
    local text = F.field(row, "text", "string")
    local done, total = F.field(row, "numFulfilled", "number"), F.field(row, "numRequired", "number")
    if not text or not E.integer(done) or not E.integer(total) or done >= total then return end
    local first, last = text:find(data.match, 1, true)
    return first and (first == 1 or text:sub(first - 1, first - 1):match("[%s:()]"))
        and (last == #text or text:sub(last + 1, last + 1):match("[%s:()]"))
end

local function lookup(quest, snapshot, maps)
    local db = library()
    if not db or not E.finite(snapshot.observedAt) then return end
    local data = record(db, quest, snapshot.observedAt)
    if not data or (not quest.ready and not activeObjective(quest.id, data)) then return end
    local map = F.read(C_Map.GetMapInfo, data.map)
    local name = F.name(F.field(map, "name", "string"))
    if not name or not Enum.UIMapType.Zone or F.field(map, "mapType", "number") ~= Enum.UIMapType.Zone
        or F.read(C_Map.GetAreaInfo, data.area) ~= name then return end
    local hint = data.name .. " in " .. name
    local point
    if data.x then
        hint = hint .. string.format(" (%.1f, %.1f)", data.x * 100, data.y * 100)
        point = F.mapPoint(data.map, data.x, data.y, nil, maps)
    end
    local native = quest.location
    if native then
        if native.waypointMap and native.waypointMap ~= data.map then return end
        if native.point and (not point or (app.Routes.distance(native.point, point) or math.huge) > app.Routes.serviceRange) then return end
    end
    return { text = hint, name = data.name, point = point }
end

function Questie.destination(quest, snapshot, maps)
    if not GetLibQuestieDB or not positive(quest.id) or quest.failed ~= false or quest.task ~= false
        or not (quest.ready == true or (quest.ready == false and quest.complete == false)) then return end
    local ok, result = pcall(lookup, quest, snapshot, maps)
    if ok then return result end
end
