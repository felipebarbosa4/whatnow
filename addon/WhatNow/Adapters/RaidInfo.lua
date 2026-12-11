local _, app = ...
local RaidInfo = {}
app.RaidInfo = RaidInfo
local E = app.Evidence
local read, name = app.Forever.read, app.Forever.name
local release = app.Pack.raidRelease
local refreshSeconds = 120
local knownMaps = {}
for key, raid in pairs(release.raids) do knownMaps[raid.map] = key end

local function savedInstance(index)
    local _, _, reset, _, locked, extended, _, isRaid, _, _, total, completed, _, map = GetSavedInstanceInfo(index)
    return map, isRaid, locked, extended, reset, total, completed
end

local function encounterList(index, total, completed)
    if type(GetSavedInstanceEncounterInfo) ~= "function" or total > 32 then return end
    local encounters, seen, kills = {}, {}, 0
    for encounter = 1, total do
        local title, _, killed = read(GetSavedInstanceEncounterInfo, index, encounter)
        title = name(title)
        if not title or seen[title] or type(killed) ~= "boolean" then return end
        seen[title] = true
        encounters[#encounters + 1] = { name = title, killed = killed }
        if killed then kills = kills + 1 end
    end
    if kills == completed then return encounters end
end

function RaidInfo.observe(context)
    if not context.raidTracked then return false end
    context.raidReport = nil
    local clock, count = read(GetTime), read(GetNumSavedInstances)
    if not E.finite(clock) or not E.integer(count) or count > 64 then return true end
    local report = { at = clock, complete = true, uncertain = {}, active = {} }
    local indexes = {}
    for index = 1, count do
        local map, raid, locked, extended, reset, total, completed = read(savedInstance, index)
        if raid ~= false then
            if not E.integer(map) or map == 0 then
                report.complete = false
            elseif knownMaps[map] then
                if raid == true and locked == true and E.finite(reset) and reset > 0 then
                    local prior = report.active[map]
                    local expires = clock + reset
                    local row = { active = true, expiresAt = prior and math.min(prior.expiresAt, expires) or expires }
                    indexes[map] = not prior and index or nil
                    if not prior and E.integer(total) and total > 0
                        and E.integer(completed) and completed <= total then
                        row.total, row.completed = total, completed
                    end
                    report.active[map] = row
                elseif raid ~= true or locked ~= false or extended ~= false then
                    report.uncertain[map] = true
                end
            end
        end
    end
    if report.complete then
        for map, index in pairs(indexes) do
            if not report.uncertain[map] then
                local row = report.active[map]
                row.unique = true
                if row.total then row.encounters = encounterList(index, row.total, row.completed) end
            end
        end
    end
    context.raidReport = report
    return true
end

local function currentApproach(raid, snapshot, partyMap)
    local position = E.value(snapshot, "position")
    for _, approach in ipairs(raid.approaches) do
        if position and position.map == approach.uiMap then
            return { name = approach.name, point = app.Forever.instanceEntrance(position, raid.map) }
        elseif partyMap and partyMap == approach.instanceMap then
            return { name = approach.name }
        end
    end
end

local function currentInstance()
    local inside, kind = read(IsInInstance)
    if inside ~= true or (kind ~= "raid" and kind ~= "party") then return end
    local _, _, difficulty, _, _, _, _, map, _, listing = read(GetInstanceInfo)
    return kind, map, difficulty, listing
end

function RaidInfo.encounterEnded(context, encounter, difficulty, success)
    if not context.raidTracked or success ~= 1 or not E.integer(encounter) or encounter == 0
        or not E.integer(difficulty) or difficulty == 0 then return end
    local kind, map, currentDifficulty = currentInstance()
    if kind ~= "raid" or map ~= context.raidTracked or currentDifficulty ~= difficulty then return end
    local clock = read(GetTime)
    if not E.finite(clock) then return end
    local previous = context.raidLastEncounter
    if previous and previous.map == map and previous.id == encounter and previous.difficulty == difficulty
        and clock >= previous.at and clock - previous.at < 5 then return end
    context.raidLastEncounter = { map = map, id = encounter, difficulty = difficulty, at = clock }
    context.raidReport, context.raidRequestedAt = nil, nil
    return true
end

function RaidInfo.capture(state, snapshot, context, requested)
    if state.prefs.content == "pvp" then
        context.raidTracked = nil
        return
    end
    if app.State.isPaused(state) or E.value(snapshot, "unsafe") ~= false then return end
    local raid = release.raids[requested] or app.Raids.target(state)
    context.raidTracked = nil
    local level, now, clock = E.value(snapshot, "level"), snapshot.serverTime, snapshot.observedAt
    if not E.integer(level) or level < release.minimumLevel then return end
    local seed = state.prefs.goal == "seedpod"
    if not raid and state.prefs.goal and not seed then return end
    local kind, instanceMap, _, listing = currentInstance()
    if seed and (kind ~= "raid" or instanceMap ~= release.raids.hyjal.map) then return end
    if not raid and kind == "raid" and knownMaps[instanceMap] then
        snapshot.raidKey = knownMaps[instanceMap]
        raid = release.raids[snapshot.raidKey]
    end
    if not raid then return end
    if requested and not now then
        local serverTime = read(GetServerTime)
        if E.integer(serverTime) and serverTime > 0 then now = serverTime end
    end
    context.raidTracked = raid.map
    snapshot.raidTracking, snapshot.raidServerTime = raid.map, now
    snapshot.inOtherRaid = kind == "raid" and instanceMap ~= raid.map
    if kind == "raid" and instanceMap == raid.map then
        snapshot.raidInstance = instanceMap
        snapshot.raidListing = E.integer(listing) and listing > 0 and listing or nil
    end
    snapshot.inRaid = read(IsInRaid)
    if not E.finite(clock)
        or (not snapshot.raidInstance and (not E.integer(now) or now < release.opensAt)) then return end
    if not snapshot.raidInstance then
        snapshot.raidApproach = currentApproach(raid, snapshot, kind == "party" and instanceMap or nil)
    end
    local report = context.raidReport
    local active = report and report.active[raid.map]
    local previous = context.raidRequestedAt
    local expired = active and clock >= active.expiresAt and (not previous or previous <= report.at)
    if report and clock >= report.at and clock - report.at < refreshSeconds then
        local expires = report.at + refreshSeconds
        if active and clock < active.expiresAt then
            snapshot.raidSave = active
            snapshot.raidSaveRecheckAt = math.min(expires, active.expiresAt)
        elseif not active and report.complete and not report.uncertain[raid.map] then
            snapshot.raidSave = { active = false }
            snapshot.raidSaveRecheckAt = expires
        end
    end
    if not previous or expired or clock < previous or clock - previous >= refreshSeconds then
        context.raidRequestedAt = clock
        read(RequestRaidInfo)
    end
    snapshot.raidSaveRecheckAt = snapshot.raidSaveRecheckAt or (context.raidRequestedAt + refreshSeconds)
end
