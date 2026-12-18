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

local function finisher(db, id)
    local groups = db.Quest.finishedBy(id)
    if type(groups) ~= "table" then return end
    local kind, entity
    for key, list in pairs(groups) do
        if type(list) ~= "table" then return end
        if next(list) then
            if kind or (key ~= 1 and key ~= 2) then return end
            kind, entity = key, single(list)
        end
    end
    return kind, entity
end

local function coordinates(spot)
    if type(spot) ~= "table" or spot[3] ~= nil then return end
    local x, y = spot[1], spot[2]
    if E.finite(x) and E.finite(y) and x > 0 and x < 100 and y > 0 and y < 100 then
        return x / 100, y / 100
    end
end

local function resolve(db, kind, entity, objective)
    if not positive(entity) then return end
    local records = kind == 1 and db.Npc or db.Object
    local name = F.name(records.name(entity))
    if not name then return end
    local spawns = records.spawns(entity)
    if type(spawns) ~= "table" then return end
    local area, points = next(spawns)
    if not positive(area) or next(spawns, area) or type(points) ~= "table" or not next(points) then return end
    local map = zoneMap(db, area)
    if not map then return end
    local result = { map = map, area = area, name = name }
    local path = kind == 1 and records.waypoints(entity)
    if path and next(path) then return result end
    local spot = single(points)
    if spot then
        result.x, result.y = coordinates(spot)
    elseif objective then
        -- Multiple positions can identify a live marker, never supply a route.
        local positions, limit = {}, 128
        for index, row in pairs(points) do
            if not positive(index) or #positions >= limit * 2 then return result end
            local x, y = coordinates(row)
            if not x then return result end
            positions[#positions + 1], positions[#positions + 2] = x, y
        end
        result.positions = positions
    end
    return result
end

local function objectiveSource(db, target)
    if target.kind ~= 3 then return resolve(db, target.kind, target.id, true) end
    local containers = db.Item.itemDrops(target.id)
    if containers and next(containers) then return end
    local sources = {}
    local groups = { db.Item.npcDrops(target.id), db.Item.objectDrops(target.id) }
    for kind = 1, 2 do
        local seen = {}
        for index, id in pairs(groups[kind] or {}) do
            if not positive(index) or not positive(id) or seen[id] or #sources >= 8 then return end
            seen[id] = true
            sources[#sources + 1] = { kind = kind, id = id }
        end
    end
    if #sources == 1 then return resolve(db, sources[1].kind, sources[1].id, true) end
    if #sources > 1 then return { alternatives = sources } end
end

-- Keep identities separate from spawns. Several named requirements may
-- share the same source name, and only the live log knows which are done.
local types = { "monster", "object", "item" }
local function objectives(db, id)
    local groups = db.Quest.objectives(id)
    if type(groups) ~= "table" then return end
    local targets = {}
    for kind, list in pairs(groups) do
        if type(list) ~= "table" or (next(list) and not types[kind]) then return end
        for _, row in pairs(list) do
            if type(row) ~= "table" or not positive(row[1]) or #targets >= 16 then return end
            local records = kind == 1 and db.Npc or kind == 2 and db.Object or db.Item
            local name = F.name(records.name(row[1]))
            if not name then return end
            targets[#targets + 1] = { kind = kind, id = row[1], name = name, label = F.name(row[2]) }
        end
    end
    if #targets > 0 then return targets end
end

local function record(db, quest, now)
    local id = quest.id
    local old = cache[id]
    if old and old.ready == quest.ready and now >= old.at and now - old.at < 30 then return old.value end
    if count >= 96 then cache, count = {}, 0 end
    local value
    if quest.ready then value = resolve(db, finisher(db, id))
    else value = objectives(db, id) end
    if not cache[id] then count = count + 1 end
    cache[id] = { ready = quest.ready, value = value, at = now }
    return value
end

local function containsName(text, name)
    if not name then return end
    local first, last = text:find(name, 1, true)
    return first and (first == 1 or text:sub(first - 1, first - 1):match("[%s:()]"))
        and (last == #text or text:sub(last + 1, last + 1):match("[%s:()]"))
end

local function matchObjective(targets, row, done, total)
    local kind = F.field(row, "type", "string")
    local text = F.field(row, "text", "string")
    if not text or not kind then return end
    local full, count, required = text:match("^%s*(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$")
    if full and (tonumber(count) ~= done or tonumber(required) ~= total) then return end
    local exact, match, ambiguous
    for _, target in ipairs(targets) do
        if types[target.kind] == kind then
            if full and (full == target.name or full == target.label) then
                if exact then return end
                exact = target
            elseif containsName(text, target.name) or containsName(text, target.label) then
                if match then ambiguous = true end
                match = target
            end
        end
    end
    if exact then return exact end
    if not ambiguous then return match end
end

local function matchesMarker(data, marker, maps)
    if marker.map ~= data.map then return end
    local xy = data.positions
    local point = F.mapPoint(data.map, xy[1], xy[2], nil, maps)
    -- Check the map frame and scale once, then compare without allocating a point per spawn.
    if not app.Routes.distance(marker, point) then return end
    for i = 1, #xy, 2 do
        local dx, dy = (marker.x - xy[i]) * marker.width, (marker.y - xy[i + 1]) * marker.height
        if dx * dx + dy * dy <= app.Routes.arrivalRange ^ 2 then return true end
    end
end

local function destination(data, native, maps)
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
    if native then
        if native.waypointMap and native.waypointMap ~= data.map then return end
        if native.point and data.positions then
            if not matchesMarker(data, native.point, maps) then return end
            return { text = hint, name = data.name, atMarker = true }
        end
        if native.point and (not point or (app.Routes.distance(native.point, point) or math.huge) > app.Routes.serviceRange) then return end
    end
    return { text = hint, name = data.name, point = point }
end

local function atMarker(stop, point)
    return stop.atMarker or (app.Routes.distance(point, stop.point) or math.huge) <= app.Routes.arrivalRange
end

local function objectiveStop(db, target, location, maps)
    if target.source == nil then target.source = objectiveSource(db, target) or false end
    local source = target.source
    local marker = location and location.point
    if not source then return nil, true end
    if not source.alternatives then
        if marker and not (source.x or source.positions) then return nil, true end
        return destination(source, location, maps)
    end
    -- Do not choose a drop source without a game marker. Cache only the
    -- provider records so the same objective can follow a changing marker.
    if not marker then return end
    local match, unknown
    for _, option in ipairs(source.alternatives) do
        if option.data == nil then option.data = resolve(db, option.kind, option.id, true) or false end
        local data = option.data
        if not data or not (data.x or data.positions) then
            unknown = true
        elseif data.map == marker.map then
            local stop = destination(data, location, maps)
            if stop and atMarker(stop, marker) then
                if match then return { atMarker = true, multiple = true } end
                match = { atMarker = true, text = stop.text, name = stop.name }
            end
        end
    end
    -- An unlocated alternative can still provide this item. If nothing
    -- matched, it could compete with a different outstanding objective.
    if match then return match end
    return nil, unknown
end

local function activeStop(db, targets, quest, snapshot, maps)
    local rows = F.read(C_QuestLog.GetQuestObjectives, quest.id)
    if type(rows) ~= "table" then return end
    local seen, pending, complete = {}, 0, 0
    local position = E.value(snapshot, "position")
    local best, nearest, only, nearby
    local native = quest.location and quest.location.point
    for _, row in pairs(rows) do
        local finished = F.field(row, "finished", "boolean")
        local done = F.field(row, "numFulfilled", "number")
        local total = F.field(row, "numRequired", "number")
        if not E.integer(done) or not positive(total) or done > total or finished ~= (done == total) then return end
        local target = matchObjective(targets, row, done, total)
        if not target or seen[target] then return end
        seen[target] = true
        if finished then
            complete = complete + 1
        else
            pending = pending + 1
            local stop, unknown = objectiveStop(db, target, quest.location, maps)
            if native and unknown then return end
            if stop then
                stop.objective, stop.done, stop.total = target.label or target.name, done, total
                if target.kind == 3 then stop.itemTarget, stop.itemID = target.name, target.id end
                only = stop
                if native then
                    -- A character can be closer to another objective than the one marked by the game.
                    if atMarker(stop, native) then
                        if nearby then return end
                        nearby = stop
                    end
                else
                    local yards = app.Routes.distance(position, stop.point)
                    if yards and not app.Routes.requiresApproach(position, stop.point, snapshot)
                        and (not nearest or yards < nearest or (yards == nearest and stop.objective < best.objective)) then
                        best, nearest = stop, yards
                    end
                end
            end
        end
    end
    if pending + complete ~= #targets then return end
    if native then return nearby end
    if pending == 1 and only then
        only.lastObjective = complete > 0
        return only
    end
    if best then best.nearest = true end
    return best
end

local function lookup(quest, snapshot, maps)
    local db = library()
    if not db or not E.finite(snapshot.observedAt) then return end
    local data = record(db, quest, snapshot.observedAt)
    if not data then return end
    if quest.ready then return destination(data, quest.location, maps) end
    return activeStop(db, data, quest, snapshot, maps)
end

-- The database describes potential rewards. Eligibility, standings and
-- completion stay with the live character. Read only the displayed quest.
local function benefit(id, now)
    local db = library()
    if not db or not E.finite(now) then return end
    local row = cache[id]
    if not row or now < row.at or now - row.at >= 30 then
        if count >= 96 then cache, count = {}, 0 end
        if not cache[id] then count = count + 1 end
        row = {at = now}
        cache[id] = row
    end
    if not row.rewards then
        local api = db.Quest
        local follow = F.read(api.nextQuestInChain, id)
        local title = positive(follow) and follow ~= id and F.name(F.read(api.name, follow)) or nil
        local rewards = F.read(api.reputationReward, id)
        local gains = {}
        if type(rewards) == "table" then
            for _, pair in pairs(rewards) do
                if type(pair) == "table" and positive(pair[1]) and positive(pair[2]) then
                    gains[#gains + 1] = {id = pair[1], amount = pair[2]}
                    if #gains >= 16 then break end
                end
            end
        end
        row.rewards = { follow = title, gains = gains }
    end
    local best, label
    for _, gain in ipairs(row.rewards.gains) do
        if not best or gain.amount > best.amount then
            local info = F.read(C_Reputation and C_Reputation.GetFactionDataByID, gain.id)
            local name = F.name(F.field(info, "name", "string"))
            local rank = F.field(info, "reaction", "number")
            if name and F.field(info, "factionID", "number") == gain.id and positive(rank) and rank < 8 then
                best, label = gain, name
            end
        end
    end
    local note = best and ("Listed reward  +" .. best.amount .. " " .. label .. " reputation.") or nil
    if row.rewards.follow then
        note = (note and (note .. "\n") or "") .. "Next in the chain  " .. row.rewards.follow .. "."
    end
    return note
end

function Questie.benefit(id, now)
    if not GetLibQuestieDB or not positive(id) then return end
    local ok, note = pcall(benefit, id, now)
    if ok then return note end
end

function Questie.destination(quest, snapshot, maps)
    if not GetLibQuestieDB or not positive(quest.id) or quest.failed ~= false or quest.task ~= false
        or not (quest.ready == true or (quest.ready == false and quest.complete == false)) then return end
    local ok, result = pcall(lookup, quest, snapshot, maps)
    if ok then return result end
end
