local _, app = ...
local DungeonTiming = {}
app.DungeonTiming = DungeonTiming
local E = app.Evidence
local encounters = {}
local sampleMinimum, planningMargin = 3, 120
local transitionLimit, visitLimit = 120, 6 * 60 * 60

for _, encounter in ipairs(app.Pack.dungeonTiming.encounters) do
    local map = encounters[encounter.map] or {}
    encounters[encounter.map] = map
    map[encounter.name] = encounter
    for _, alias in ipairs(encounter.aliases or {}) do map[alias.name] = encounter end
end

function DungeonTiming.target(map, wing, listing, boss, gate, strictListing)
    local encounter = encounters[map] and encounters[map][boss]
    if gate and encounter then
        return { map = map, wing = wing, listing = listing, encounter = encounter.id, boss = encounter.name, gate = gate,
            strictListing = strictListing }
    end
end

function DungeonTiming.encounterID(map, boss)
    local match = encounters[map] and encounters[map][boss]
    return match and match.id
end

local function atGate(gate, position)
    local distance = app.Routes.distance(gate, position)
    return distance and distance <= app.Routes.arrivalRange
end

local function currentParty()
    local read = app.Forever.read
    local size, raid = read(GetNumGroupMembers), read(IsInRaid)
    if not E.integer(size) or size < 2 or size > 10 or type(raid) ~= "boolean" or (not raid and size > 5) then return end
    local roster, seen = {}, {}
    for slot = 1, size do
        local unit
        if raid then
            unit = "raid" .. slot
        else
            unit = slot == 1 and "player" or ("party" .. (slot - 1))
        end
        local member = read(UnitGUID, unit)
        if type(member) ~= "string" or member == "" or seen[member] then return end
        roster[slot], seen[member] = member, true
    end
    table.sort(roster)
    -- Party identities are compared only in memory for the current visit.
    return table.concat(roster, ","), size, raid
end
DungeonTiming.party = currentParty

local function liveScope(attempt)
    local F = app.Forever
    local compatible, build = F.compatibility()
    local now = F.read(GetTime)
    if not compatible or build ~= attempt.build or not E.finite(now) or now < attempt.lastAt
        or F.read(UnitFactionGroup, "player") ~= attempt.faction
        or F.read(C_GameRules and C_GameRules.GetActiveGameMode) ~= attempt.mode then return end
    local roster, _, raid = currentParty()
    if roster == attempt.roster and raid == attempt.raid then return now end
end

local function matchesInstance(attempt)
    local read = app.Forever.read
    local inside, kind = read(IsInInstance)
    if inside ~= true or (kind ~= "party" and (kind ~= "raid" or not attempt.raid)) then return false end
    local _, reportedType, difficulty, _, _, _, _, map, _, listing = read(GetInstanceInfo)
    local target = attempt.target
    local listingMatches = target.listing == listing
        or (not target.strictListing and (not target.listing or not E.integer(listing) or listing == 0))
    return reportedType == kind and map == target.map and difficulty == attempt.difficulty
        and listingMatches
end

function DungeonTiming.arm(state, context, snapshot, step)
    local attempt = context.dungeonVisit
    if attempt and attempt.phase ~= "gate" then return end
    context.dungeonVisit = nil
    local target = step and step.dungeonVisit
    if not target or E.value(snapshot, "unsafe") ~= false or not atGate(target.gate, E.value(snapshot, "position")) then return end
    local faction, mode = E.value(snapshot, "faction"), E.value(snapshot, "gameMode")
    local difficulty = app.Forever.read(GetDungeonDifficultyID)
    if (faction ~= "Alliance" and faction ~= "Horde") or not E.integer(mode) or not E.finite(snapshot.observedAt)
        or not E.integer(difficulty) or difficulty == 0 then return end
    local roster, size, raid = currentParty()
    if roster then
        context.dungeonVisit = {
            phase = "gate", target = target, roster = roster, size = size, raid = raid, difficulty = difficulty,
            faction = faction, mode = mode, build = snapshot.build, role = state.prefs.role, lastAt = snapshot.observedAt,
        }
    end
end

function DungeonTiming.leave(context)
    local attempt = context.dungeonVisit
    if not attempt then return end
    local now = liveScope(attempt)
    if not now then return end
    if attempt.phase == "gate" then
        local F = app.Forever
        local position = F.playerPosition(F.playerMap())
        if F.travelState() ~= false or not atGate(attempt.target.gate, position)
            or F.read(GetDungeonDifficultyID) ~= attempt.difficulty then return end
        attempt.phase, attempt.startedAt = "entering", now
    elseif attempt.phase == "inside" and attempt.defeatedAt and matchesInstance(attempt) then
        attempt.phase = "exiting"
    else
        return
    end
    attempt.lastAt = now
    return attempt
end

function DungeonTiming.arrive(state, context, snapshot)
    local attempt = context.dungeonVisit
    if not attempt or (attempt.phase ~= "entering" and attempt.phase ~= "exiting") then return end
    local clock = snapshot.observedAt
    if state.prefs.role ~= attempt.role or not E.finite(clock) or clock < attempt.lastAt or clock - attempt.lastAt > transitionLimit
        or clock - attempt.startedAt > visitLimit then
        context.dungeonVisit = nil
        return
    end
    local F = app.Forever
    local inside = F.read(IsInInstance)
    if inside == nil then return end
    if attempt.phase == "entering" then
        local _, _, _, completed = F.read(GetInstanceLockTimeRemaining)
        local earlierDefeat = E.integer(completed) and completed > 0
        if not earlierDefeat and inside and liveScope(attempt) and matchesInstance(attempt) then
            attempt.phase, attempt.lastAt = "inside", clock
        else
            context.dungeonVisit = nil
        end
        return
    end
    local position = E.value(snapshot, "position")
    if not inside and not position then return end
    context.dungeonVisit = nil
    if inside or not atGate(attempt.target.gate, position) or not liveScope(attempt) then return end
    local seconds = math.ceil(clock - attempt.startedAt)
    local observedAt = snapshot.serverTime
    if seconds < 1 or not E.integer(observedAt) or observedAt == 0 then return end
    local target = attempt.target
    state.dungeonSamples = app.Timing.append(state.dungeonSamples, {
        encounter = target.encounter, wing = target.wing, gate = target.gate, size = attempt.size, raid = attempt.raid,
        build = attempt.build, faction = attempt.faction, mode = attempt.mode, difficulty = attempt.difficulty,
        role = attempt.role, seconds = seconds, observedAt = observedAt,
    })
end

function DungeonTiming.encounter(context, event, id, difficulty, success)
    local attempt = context.dungeonVisit
    if not attempt or attempt.phase ~= "inside" or attempt.defeatedAt or id ~= attempt.target.encounter then return end
    local now = liveScope(attempt)
    if not now or now - attempt.startedAt > visitLimit or difficulty ~= attempt.difficulty or not matchesInstance(attempt) then
        context.dungeonVisit = nil
        return
    end
    if event == "ENCOUNTER_START" then
        attempt.engagedAt = now
    else
        if success == 1 and attempt.engagedAt and now > attempt.engagedAt then attempt.defeatedAt = now end
        attempt.engagedAt = nil
    end
    attempt.lastAt = now
    return true
end

function DungeonTiming.rosterChanged(context)
    local attempt = context.dungeonVisit
    if attempt and not liveScope(attempt) then context.dungeonVisit = nil end
end

function DungeonTiming.describe(state, snapshot, step)
    local target = step.dungeonVisit
    local position = E.value(snapshot, "position")
    if not target or not position or type(state.dungeonSamples) ~= "table" then return end
    local difficulty = app.Forever.read(GetDungeonDifficultyID)
    if not E.integer(difficulty) or difficulty == 0 then return end
    local roster, size, raid = currentParty()
    if not roster then return end
    local estimate = app.Timing.estimate(state.dungeonSamples, snapshot, function(sample)
        return sample.encounter == target.encounter and sample.wing == target.wing
            and sample.size == size and sample.raid == raid and sample.difficulty == difficulty and sample.role == state.prefs.role
            and type(sample.gate) == "table" and app.Routes.distance(sample.gate, target.gate) == 0
    end)
    if not estimate then return end
    step.dungeonTiming = estimate
    if estimate.count >= sampleMinimum and atGate(target.gate, position) then
        step.dungeonBudget = estimate.maximum + planningMargin
        -- Retain the watched point after arrival so walking away rechecks fit.
        step.point = step.point or target.gate
    end
end
