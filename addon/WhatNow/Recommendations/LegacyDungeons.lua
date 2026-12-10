local _, app = ...
local Dungeons = {}
app.LegacyDungeons = Dungeons

local E, F = app.Evidence, app.Forever
local read = F.read
local bands = app.Pack.legacy.spelunker.bands
local byAchievement, maps = {}, {}

local function register(place)
    local map = maps[place.map] or { count = 0, listings = {} }
    map.count = map.count + 1
    map.listings[place.listing] = (map.listings[place.listing] or 0) + 1
    maps[place.map] = map
end

for _, band in ipairs(bands) do
    for _, id in ipairs(band.achievements) do byAchievement[id] = band end
    for _, objective in ipairs(band.objectives) do
        if objective.factions then
            for _, place in pairs(objective.factions) do register(place) end
        else
            register(objective)
        end
    end
end
Dungeons.bands, Dungeons.byAchievement = bands, byAchievement

local function criterionKey(kind, asset)
    return kind .. ":" .. asset
end

local function observedCriteria(id)
    local result = {}
    local count = read(GetAchievementNumCriteria, id)
    if not E.integer(count) or count > 80 then return result end
    for index = 1, count do
        local _, kind, complete, quantity, required, _, _, asset, _, _, eligible =
            read(GetAchievementCriteriaInfo, id, index)
        if E.integer(kind) and E.integer(asset) then
            local key = criterionKey(kind, asset)
            local status = "unknown"
            if required == 1 and complete == true then
                status = "done"
            elseif required == 1 and complete == false and quantity == 0 and type(eligible) == "boolean" then
                status = eligible and "open" or "unavailable"
            end
            result[key] = not result[key] and status or "unknown"
        end
    end
    return result
end

function Dungeons.progress(challenge, band, faction)
    local criteria = not challenge.complete and observedCriteria(challenge.id) or nil
    local rows, done, partial = {}, 0, false
    for _, objective in ipairs(band.objectives) do
        local place = objective
        if objective.factions then place = objective.factions[faction] end
        if place then
            local alias = challenge.id == band.achievements[2] and objective.alternate
            local criterion = alias or objective.criterion
            local creature = place.creature or (objective.alternate or criterion)[2]
            local status = challenge.complete and "done" or criteria[criterionKey(criterion[1], criterion[2])] or "unknown"
            if status == "done" then done = done + 1 end
            if status == "unknown" then partial = true end
            rows[#rows + 1] = { place = place, creature = creature, status = status,
                key = "legacy-dungeon:" .. challenge.id .. ":" .. creature }
        else
            partial = true
        end
    end
    challenge.dungeons, challenge.remaining, challenge.dungeonPartial = rows, #band.objectives - done, partial
    challenge.progress = done .. "/" .. #band.objectives .. " dungeons confirmed"
end

function Dungeons.recordCredit(state, snapshot)
    local intent = state.flight and state.flight.intent
    local current = state.current
    local active = (current and current:find("legacy-dungeon:", 1, true) == 1)
        or (intent and intent:find("legacy-dungeon:", 1, true) == 1)
    local challenges = active and snapshot.legacy and snapshot.legacy.spelunker
    if not challenges then return end
    for _, band in ipairs(bands) do
        local challenge = challenges[band]
        for _, row in ipairs(challenge and challenge.dungeons or {}) do
            local key, saved = row.key, state.progress[row.key]
            if row.status == "done" and (key == current or key == intent) and not (saved and saved.client) then
                local entry = app.Journal.entry({ title = row.place.name, label = "Dungeon credit confirmed" },
                    snapshot.serverTime, snapshot.dailyWindow)
                app.State.record(state, key, "client", entry)
                if state.pinned == key then state.pinned = nil end
            end
        end
    end
end

local function activeInstance(kind)
    if kind ~= "party" and kind ~= "raid" then return end
    local _, reported, _, _, _, _, _, map, _, listing = read(GetInstanceInfo)
    if reported == kind and maps[map] then
        return { map = map, listing = E.integer(listing) and listing > 0 and listing or nil,
            creature = F.creatureID("target") }
    end
end

local function matchesInstance(row, instance)
    local place = row.place
    if not instance or instance.map ~= place.map or (instance.listing and instance.listing ~= place.listing) then
        return false
    end
    local map = maps[place.map]
    return map.count == 1 or instance.creature == row.creature
        or (instance.listing == place.listing and map.listings[place.listing] == 1)
end

local function approach(position, place, entries)
    if not position then return end
    local school = app.Pack.dungeonSets.acquisition.locations.scholo
    if place.map == school.map then
        local door = school.approach
        return F.mapPoint(door.map, door.x, door.y), door.name
    end
    local point, name = F.publicDungeonApproach(place.map)
    if name then return point, name end
    return F.instanceEntrance(position, place.map, entries)
end

local function fitsParty(place, party)
    local limit = place.partyLimit or 5
    return party and party.size <= limit and (limit > 5 or party.raid == false)
end

local function accessible(gate, group)
    if not gate or (group and group.access) then return true end
    local count = F.itemCount(gate.item)
    if count and count > 0 then return true end
    if gate.item == 12344 then
        return app.Character.equippedItemID("Finger0Slot") == gate.item
            or app.Character.equippedItemID("Finger1Slot") == gate.item
    end
end

local function better(choice, previous)
    if not previous then return true end
    if choice.priority ~= previous.priority then return choice.priority > previous.priority end
    if choice.remaining ~= previous.remaining then return choice.remaining < previous.remaining end
    return choice.distance < previous.distance
end

function Dungeons.candidate(state, snapshot, context)
    local challenges = snapshot.legacy and snapshot.legacy.spelunker
    local goal = state.prefs.goal
    if state.prefs.content == "pvp" or (goal and goal ~= "legacy" and goal ~= "dungeons") then
        context.spelunkerGroup = nil
        return
    end
    if not challenges then return end
    local deliberate = goal == "legacy" or goal == "dungeons"
    local inside, kind = read(IsInInstance)
    local instance = inside and activeInstance(kind)
    snapshot.spelunkerTargetWatch = instance and maps[instance.map].count > 1
    local group = context.spelunkerGroup
    if group or deliberate then
        local roster, size, raid = app.DungeonTiming.party()
        if roster then snapshot.spelunkerParty = { roster = roster, size = size, raid = raid } end
        if group and (group.roster ~= roster or group.role ~= state.prefs.role) then
            context.spelunkerGroup, group = nil, nil
        end
    end
    if not (instance or (inside == false and (deliberate or group))) then return end

    local position = E.value(snapshot, "position")
    local journal = C_EncounterJournal
    local entries = position and read(journal and journal.GetDungeonEntrancesForMap, position.map) or false
    local best
    for _, band in ipairs(bands) do
        local challenge = challenges[band]
        for _, row in ipairs(challenge and challenge.dungeons or {}) do
            if row.status == "open" and not state.later[row.key] then
                local place = row.place
                local matched = matchesInstance(row, instance)
                local confirmed = group and group.key == row.key and fitsParty(place, snapshot.spelunkerParty)
                local ambiguousWing = instance and instance.map == place.map and not matched and confirmed
                if matched or ambiguousWing or (not instance and (deliberate or confirmed)) then
                    local point, name = approach(position, place, entries)
                    local distance = app.Routes.distance(position, point) or math.huge
                    local priority = matched and 4 or confirmed and 3 or distance < math.huge and 2 or 1
                    if state.pinned == row.key then priority = priority + 5 end
                    local choice = { row = row, challenge = challenge, point = point, approach = name,
                        matched = matched, ambiguousWing = ambiguousWing, confirmed = confirmed,
                        priority = priority, distance = distance,
                        remaining = not challenge.dungeonPartial and challenge.remaining or math.huge }
                    if better(choice, best) then best = choice end
                end
            end
        end
    end
    if not best then return end

    local row, challenge = best.row, best.challenge
    local place = row.place
    local reason = challenge.progress .. " for " .. challenge.title .. ". Defeat " .. place.boss .. " for this credit."
    local step = {
        key = row.key, goal = goal or "legacy", content = "pve", destination = place.name, title = place.name,
        label = "Plan dungeon group", priority = best.remaining == 1 and 3 or 1, fallback = true,
        legacyPoint = challenge, spelunkerDungeon = place, evidence = "Current Legacy challenge criterion",
        objectiveTexture = challenge.icon,
        reason = reason .. " Confirm the dungeon and access with your group.",
    }
    if best.matched then
        step.inDungeon, step.fallback = true, false
        step.destination, step.label = place.boss, "Reach legacy boss"
        step.reason = reason .. " The game records the dungeon credit when your objective counts."
        return step
    end
    if best.ambiguousWing then
        step.label = "Check dungeon wing"
        step.reason = reason .. " Confirm this wing with your group."
        return step
    end
    local gate = app.Quests.weeklyEntrances[place.name]
    if not accessible(gate, best.confirmed and group) then
        step.label, step.spelunkerAccess = "Check dungeon entry", true
        step.item, step.itemName = gate.item, gate.name
        step.reason = reason .. " Confirm the " .. gate.name .. " with your group."
    elseif best.confirmed and best.point then
        step.fallback, step.point = false, best.point
        step.sessionWork, step.flightIntent = "dungeon", row.key
        step.dungeonVisit = app.DungeonTiming.target(place.map, place.name, place.listing, place.boss, best.point)
        step.label, step.travelLabel = maps[place.map].count > 1 and "Find dungeon wing" or "Enter dungeon", "Reach dungeon"
        step.destination = best.approach or place.name
        step.reason = reason .. " Follow the entrance agreed with your group."
    elseif best.confirmed then
        step.label, step.reason = "Check dungeon route", reason .. " Confirm the entrance on the world map."
    end
    return step
end

function Dungeons.canConfirm(snapshot, step, option)
    return step and step.spelunkerDungeon and not step.inDungeon and fitsParty(step.spelunkerDungeon, snapshot.spelunkerParty)
        and (option == "ready" or (option == "access" and step.spelunkerAccess))
end

function Dungeons.confirm(context, state, snapshot, step, option)
    if not Dungeons.canConfirm(snapshot, step, option) then return end
    local roster = snapshot.spelunkerParty.roster
    local previous = context.spelunkerGroup
    context.spelunkerGroup = { key = step.key, role = state.prefs.role, roster = roster, access = option == "access"
        or (previous and previous.key == step.key and previous.roster == roster and previous.access) }
    return true
end
