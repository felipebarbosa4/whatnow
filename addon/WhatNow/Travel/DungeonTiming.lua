local _, app = ...
local DungeonTiming = {}
app.DungeonTiming = DungeonTiming
local E = app.Evidence
local encounters, creatures = {}, {}
local sampleMinimum, planningMargin = 3, 120
local transitionLimit, visitLimit = 120, 6 * 60 * 60

for _, encounter in ipairs(app.Pack.dungeonTiming.encounters) do
    local map = encounters[encounter.map] or {}
    encounters[encounter.map] = map
    local pair = encounter.pairedObjective
    map[pair and pair.name or encounter.name] = encounter
    for _, alias in ipairs(encounter.aliases or {}) do map[alias.name] = encounter end
end

for _, creature in ipairs(app.Pack.dungeonTiming.creatures or {}) do
    local map = creatures[creature.map] or {}
    creatures[creature.map], map[creature.name] = map, creature
end

function DungeonTiming.target(map, wing, listing, boss, gate, strictListing)
    local encounter = encounters[map] and encounters[map][boss]
    if gate and encounter and (not encounter.listing or encounter.listing == listing) then
        local pair = encounter.pairedObjective
        return { map = map, wing = wing, listing = listing, encounter = encounter.id, gate = gate,
            boss = pair and pair.name or encounter.name, pair = pair, creature = pair and pair.creature,
            difficulty = encounter.difficulty, strictListing = encounter.listing ~= nil or strictListing }
    end
end

function DungeonTiming.creatureTarget(map, wing, listing, boss, position)
    local creature = creatures[map] and creatures[map][boss]
    if not creature or creature.listing ~= listing or not position then return end
    local gate = app.Forever.instanceEntrance(position, map, nil, true)
    if gate then
        return { map = map, wing = wing, listing = listing, creature = creature.creature, boss = boss,
            gate = gate, strictListing = true }
    end
end

function DungeonTiming.encounterID(map, boss)
    local match = encounters[map] and encounters[map][boss]
    return match and match.id, match and match.difficulty, match and match.listing, match and match.pairedObjective
end

local function atGate(gate, position)
    local distance = app.Routes.distance(gate, position)
    return distance and distance <= app.Routes.arrivalRange
end

function DungeonTiming.gateCandidate(chosen, target, position)
    if chosen == false or not target or not atGate(target.gate, position) then return chosen end
    if not chosen then return target end
    if chosen.map == target.map and chosen.wing == target.wing and chosen.listing == target.listing
        and chosen.encounter == target.encounter and chosen.creature == target.creature
        and (chosen.strictListing == true) == (target.strictListing == true)
        and app.Routes.distance(chosen.gate, target.gate) == 0 then return chosen end
    return false
end

-- Difficulty-specific records are limited to the listed five-player party.
-- A shared boss name or the same display name for two modes is insufficient.
local function compatibleParty(target, difficulty, raid)
    return not target.difficulty or (not raid and target.difficulty == difficulty)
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

local function visitClock(attempt, now, server)
    return E.integer(server) and server > 0 and E.finite(now) and now >= attempt.lastAt
        and now - attempt.startedAt <= visitLimit
        and math.abs(server - attempt.serverStart - (now - attempt.startedAt)) <= 3
end

local function liveScope(attempt, snapshot)
    local F = app.Forever
    local compatible, build = F.compatibility()
    -- Arrival and Details already checked both clocks from the same snapshot.
    local now = snapshot and snapshot.observedAt or F.read(GetTime)
    if not compatible or build ~= attempt.build or not E.finite(now) or now < attempt.lastAt
        or F.read(UnitFactionGroup, "player") ~= attempt.faction
        or F.read(C_GameRules and C_GameRules.GetActiveGameMode) ~= attempt.mode then return end
    if attempt.startedAt and not snapshot and not visitClock(attempt, now, F.read(GetServerTime)) then return end
    local roster, _, raid = currentParty()
    if roster == attempt.roster and raid == attempt.raid then return now end
end

local function matchesInstance(attempt, exactListing)
    local read = app.Forever.read
    local inside, kind = read(IsInInstance)
    if inside ~= true or (kind ~= "party" and (kind ~= "raid" or not attempt.raid)) then return false end
    local _, reportedType, difficulty, _, _, _, _, map, _, listing = read(GetInstanceInfo)
    local target = attempt.target
    if attempt.observed and ((listing ~= nil and not E.integer(listing))
        or (target.shared and (not listing or listing == 0))) then return false end
    local strictListing = target.strictListing or (exactListing and target.listing ~= nil)
    local listingMatches = target.listing == listing
        or (not strictListing and (not target.listing or not E.integer(listing) or listing == 0))
    return reportedType == kind and map == target.map and difficulty == attempt.difficulty
        and listingMatches, (E.integer(listing) and listing > 0 and listing) or nil
end

local function sameReturnInstance(attempt)
    local matches, listing = matchesInstance(attempt, true)
    return matches and listing == attempt.returnListing
end

local function positionAtBoss(map)
    local x, y, z, reportedMap = app.Forever.read(UnitPosition, "player")
    if reportedMap == map and E.finite(x) and E.finite(y) and E.finite(z) then
        return { map = map, x = x, y = y, z = z }
    end
end

local function matchesBossArea(position, other)
    if not position or type(other) ~= "table" or position.map ~= other.map
        or not (E.finite(other.x) and E.finite(other.y) and E.finite(other.z)) then return false end
    return (position.x - other.x)^2 + (position.y - other.y)^2 + (position.z - other.z)^2 <= app.Routes.arrivalRange^2
end

local function canObserve(state)
    return state and state.onboardingComplete and not (state.prefs.goal or state.prefs.content == "pvp"
        or state.pinned or state.finish or app.State.isPaused(state) or (state.flight and state.flight.pending))
end

function DungeonTiming.arm(state, context, snapshot, step, observation)
    local attempt = context.dungeonVisit
    if attempt and attempt.observed and not canObserve(state) then context.dungeonVisit = nil return end
    if attempt and attempt.phase ~= "gate" then return end
    context.dungeonVisit = nil
    local target = step and step.dungeonVisit
    local position = E.value(snapshot, "position")
    if not target or not atGate(target.gate, position) then target = observation end
    if not target or E.value(snapshot, "unsafe") ~= false or not atGate(target.gate, position) then return end
    local faction, mode = E.value(snapshot, "faction"), E.value(snapshot, "gameMode")
    local difficulty = app.Forever.read(GetDungeonDifficultyID)
    if (faction ~= "Alliance" and faction ~= "Horde") or not E.integer(mode) or not E.finite(snapshot.observedAt)
        or not E.integer(difficulty) or difficulty == 0 then return end
    local roster, size, raid = currentParty()
    if roster and compatibleParty(target, difficulty, raid) then
        context.dungeonVisit = {
            phase = "gate", target = target, roster = roster, size = size, raid = raid, difficulty = difficulty,
            faction = faction, mode = mode, build = snapshot.build, role = state.prefs.role, lastAt = snapshot.observedAt,
            key = step and step.dungeonVisit == target and step.key or nil,
        }
    end
end

local function autoDeparture(state, snapshot)
    if not canObserve(state) or not snapshot or not snapshot.compatible or snapshot.worldReads ~= "enabled"
        or E.value(snapshot, "unsafe") ~= false or E.value(snapshot, "level") ~= app.Pack.levelCap then return end
    local F = app.Forever
    local roster, size, raid = currentParty()
    if not roster then return end
    local difficulty = F.read(GetDungeonDifficultyID)
    local faction, mode = E.value(snapshot, "faction"), E.value(snapshot, "gameMode")
    local position = F.playerPosition(F.playerMap())
    if not position or (faction ~= "Alliance" and faction ~= "Horde") or not E.integer(mode)
        or not E.integer(difficulty) or difficulty == 0 or not E.finite(snapshot.observedAt) then return end
    local remaining = app.State.sessionRemaining(state, F.read(GetServerTime))
    if state.prefs.sessionSeconds and (not remaining or remaining <= 0) then return end
    local target = app.LegacyDungeons.observationGate(position, faction, size, raid, E.value(snapshot, "class"))
    if target then
        return { phase = "gate", target = target, roster = roster, size = size, raid = raid, difficulty = difficulty,
            faction = faction, mode = mode, build = snapshot.build, role = state.prefs.role, lastAt = snapshot.observedAt,
            observed = {} }
    end
end

function DungeonTiming.leave(context, state, snapshot)
    local attempt = context.dungeonVisit or autoDeparture(state, snapshot)
    if not attempt then return end
    local now = liveScope(attempt)
    if not now then return end
    if attempt.phase == "gate" then
        local F = app.Forever
        local position = F.playerPosition(F.playerMap())
        local server = F.read(GetServerTime)
        if F.travelState() ~= false or not atGate(attempt.target.gate, position)
            or F.read(GetDungeonDifficultyID) ~= attempt.difficulty
            or not E.integer(server) or server == 0 then return end
        attempt.phase, attempt.startedAt, attempt.serverStart = "entering", now, server
    elseif attempt.phase == "inside" and attempt.defeatedAt and matchesInstance(attempt) then
        if attempt.observed and (not canObserve(state) or not sameReturnInstance(attempt)) then return end
        if attempt.defeatPoint and not sameReturnInstance(attempt) then attempt.defeatPoint = nil end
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
    if (attempt.observed and not canObserve(state)) or state.prefs.role ~= attempt.role
        or not visitClock(attempt, clock, snapshot.serverTime)
        or clock - attempt.lastAt > transitionLimit then
        context.dungeonVisit = nil
        return
    end
    local F = app.Forever
    local inside = F.read(IsInInstance)
    if inside == nil then return end
    if attempt.phase == "entering" then
        local _, _, _, completed = F.read(GetInstanceLockTimeRemaining)
        if completed == 0 and inside and liveScope(attempt, snapshot) and matchesInstance(attempt) then
            attempt.phase, attempt.lastAt = "inside", clock
            attempt.returnScoped, attempt.returnListing = matchesInstance(attempt, true)
        else
            context.dungeonVisit = nil
        end
        return
    end
    local position = E.value(snapshot, "position")
    if not inside and not position then return end
    context.dungeonVisit = nil
    if inside or not atGate(attempt.target.gate, position) or not liveScope(attempt, snapshot) then return end
    local seconds = math.ceil(clock - attempt.startedAt)
    local observedAt = snapshot.serverTime
    if seconds < 1 or not E.integer(observedAt) or observedAt == 0 then return end
    local function save(target, defeat)
        state.dungeonSamples = app.Timing.append(state.dungeonSamples, {
            encounter = target.encounter, creature = target.creature, wing = target.wing, gate = attempt.target.gate,
            size = attempt.size, raid = attempt.raid,
            build = attempt.build, faction = attempt.faction, mode = attempt.mode, difficulty = attempt.difficulty,
            role = attempt.role, seconds = seconds, observedAt = observedAt,
            returnSeconds = defeat.defeatPoint and math.ceil(clock - defeat.defeatedAt),
            defeatPoint = defeat.defeatPoint, listing = attempt.returnListing, pack = app.Pack.revision,
        })
    end
    if attempt.observed then
        for _, defeat in ipairs(attempt.observed) do save(defeat, defeat) end
    else
        save(attempt.target, attempt)
    end
end

local function observeDefeat(attempt, now, record)
    record = record or attempt
    attempt.defeatedAt, record.defeatedAt = now, now
    if attempt.returnScoped and sameReturnInstance(attempt) then
        record.defeatPoint = positionAtBoss(attempt.target.map)
    end
    if attempt.observed then attempt.observed[#attempt.observed + 1] = record end
end

-- A paired objective needs both the named encounter and a separate
-- witnessed death. Either receipt can arrive last. Keep GUIDs in memory.
local function finishPair(attempt, now)
    local fight = attempt.fight
    if fight.succeeded and fight.slain then
        observeDefeat(attempt, now, fight.record)
        attempt.fight = nil
        return true
    end
end

function DungeonTiming.encounter(context, event, id, difficulty, success)
    local attempt = context.dungeonVisit
    if not attempt or attempt.phase ~= "inside" then return end
    if attempt.fight and attempt.engagedID ~= id then
        attempt.fight, attempt.engagedAt = nil, nil
    end
    local record = attempt
    if attempt.observed then
        if attempt.engagedID ~= id then attempt.engagedAt = nil end
        record = attempt.target.watches[id]
        if not record or record.defeatedAt or not attempt.returnScoped then return end
        if not compatibleParty(record, attempt.difficulty, attempt.raid) then return end
        if (record.difficulty or attempt.returnListing) and record.listing ~= attempt.returnListing then return end
    elseif attempt.defeatedAt or not attempt.target.encounter or id ~= attempt.target.encounter then
        return
    end
    local now = liveScope(attempt)
    if not now or difficulty ~= attempt.difficulty or not matchesInstance(attempt)
        or (attempt.observed and not sameReturnInstance(attempt)) then
        context.dungeonVisit = nil
        return
    end
    local pair = attempt.observed and record.pair or attempt.target.pair
    if event == "ENCOUNTER_START" then
        if pair then attempt.fight = { pair = pair, record = record } end
        attempt.engagedAt, attempt.engagedID = now, id
        attempt.returnScoped = attempt.returnScoped and sameReturnInstance(attempt)
    elseif event == "ENCOUNTER_END" then
        if success == 1 and attempt.engagedAt and now > attempt.engagedAt then
            if pair then
                if attempt.fight and attempt.fight.partnerAt then
                    attempt.fight.succeeded = true
                    finishPair(attempt, now)
                else
                    attempt.fight = nil
                end
            else
                observeDefeat(attempt, now, record)
            end
        elseif success ~= 1 then
            attempt.fight = nil
        end
        attempt.engagedAt = nil
    end
    attempt.lastAt = now
    return true
end

-- Ignore the first fall. Wait for the partner to enter combat, then
-- witness the objective alive and attackable again before accepting a GUID.
local function observePair(context, attempt, unit)
    local fight, F = attempt.fight, app.Forever
    if fight.guid or type(unit) ~= "string" then return end
    local guid = F.read(UnitGUID, unit)
    local expected = fight.partnerAt and fight.pair.creature or fight.pair.partner
    if F.creatureFromGUID(guid) ~= expected or F.read(UnitIsDeadOrGhost, unit) ~= false
        or F.read(UnitAffectingCombat, unit) ~= true or F.read(UnitCanAttack, "player", unit) ~= true then return end
    local now = liveScope(attempt)
    if not now or not sameReturnInstance(attempt) then
        context.dungeonVisit = nil
    elseif not fight.partnerAt then
        fight.partnerAt, attempt.lastAt = now, now
    elseif now > fight.partnerAt then
        fight.guid, fight.seenAt, attempt.lastAt = guid, now, now
    end
end

function DungeonTiming.observeCreature(context, unit)
    local attempt = context.dungeonVisit
    if not attempt or attempt.phase ~= "inside" then return end
    if attempt.fight then return observePair(context, attempt, unit) end
    if attempt.target.pair or not attempt.target.creature or attempt.defeatedAt or type(unit) ~= "string" then return end
    local F = app.Forever
    local guid = F.read(UnitGUID, unit)
    if F.creatureFromGUID(guid) ~= attempt.target.creature or F.read(UnitIsDeadOrGhost, unit) ~= false then return end
    local now = liveScope(attempt)
    if not now or now - attempt.startedAt > visitLimit or not sameReturnInstance(attempt) then
        context.dungeonVisit = nil
    elseif guid ~= attempt.creatureGUID then
        attempt.creatureGUID, attempt.creatureSeenAt, attempt.lastAt = guid, now, now
    end
end

function DungeonTiming.creatureDied(context, guid)
    local attempt = context.dungeonVisit
    if not attempt or attempt.phase ~= "inside" then return end
    local fight = attempt.fight
    if fight then
        if not fight.guid or guid ~= fight.guid or fight.slain then return end
        local now = liveScope(attempt)
        if not now or not sameReturnInstance(attempt) then
            context.dungeonVisit = nil
        elseif now > fight.seenAt then
            fight.slain, attempt.lastAt = true, now
            return finishPair(attempt, now)
        end
        return
    end
    if attempt.defeatedAt or not attempt.creatureGUID or guid ~= attempt.creatureGUID then return end
    local now = liveScope(attempt)
    if not now or now - attempt.startedAt > visitLimit or not sameReturnInstance(attempt) then
        context.dungeonVisit = nil
        return
    end
    if now > attempt.creatureSeenAt then
        observeDefeat(attempt, now)
        attempt.lastAt = now
        return true
    end
end

function DungeonTiming.rosterChanged(context)
    local attempt = context.dungeonVisit
    if attempt and not liveScope(attempt) then context.dungeonVisit = nil end
end

local function sameVisit(sample, target, difficulty, size, raid, role)
    -- Older full visits can predate pack tags. Never reuse a conflicting tag or wing.
    if not E.integer(sample.seconds) or sample.seconds == 0 or sample.seconds > visitLimit
        or (sample.pack ~= nil and not app.Timing.matchesPack(sample.pack)) then return false end
    if not compatibleParty(target, difficulty, raid) then return false end
    if target.listing and (target.strictListing or sample.listing ~= nil)
        and sample.listing ~= target.listing then return false end
    return sample.encounter == target.encounter and sample.creature == target.creature and sample.wing == target.wing
        and sample.size == size and sample.raid == raid and sample.difficulty == difficulty and sample.role == role
        and type(sample.gate) == "table" and app.Routes.distance(sample.gate, target.gate) == 0
end

local function activeVisitEstimate(state, snapshot, attempt, now)
    local elapsed = math.floor(now - attempt.startedAt)
    local result = { elapsed = elapsed }
    if not (attempt.returnScoped and sameReturnInstance(attempt)) then return result end
    local earliestDefeat = math.huge
    local function defeatBoundary(sample)
        if E.integer(sample.seconds) and E.integer(sample.returnSeconds) and sample.returnSeconds > 0 then
            -- Both stored durations round up. Their difference minus one bounds the earliest defeat.
            return sample.seconds - sample.returnSeconds - 1
        end
    end
    result.timing = app.Timing.estimate(state.dungeonSamples, snapshot, function(sample)
        if sameVisit(sample, attempt.target, attempt.difficulty, attempt.size, attempt.raid, attempt.role)
            and app.Timing.matchesPack(sample.pack) and sample.listing == attempt.returnListing then
            earliestDefeat = math.min(earliestDefeat, defeatBoundary(sample))
            return true
        end
    end, nil, nil, function(sample)
        local defeat = defeatBoundary(sample)
        if defeat and elapsed < defeat then return sample.seconds - elapsed end
    end)
    return result, attempt.startedAt + earliestDefeat - now
end

local function returnEstimate(state, snapshot, attempt, moving)
    local target = attempt.target
    local position = not moving and attempt.defeatPoint and positionAtBoss(target.map)
    if not matchesBossArea(position, attempt.defeatPoint) or not sameReturnInstance(attempt) then return end
    return app.Timing.estimate(state.dungeonSamples, snapshot, function(sample)
        return sameVisit(sample, target, attempt.difficulty, attempt.size, attempt.raid, attempt.role)
            and app.Timing.matchesPack(sample.pack) and sample.listing == attempt.returnListing
            and E.integer(sample.seconds) and sample.returnSeconds <= sample.seconds
            and matchesBossArea(attempt.defeatPoint, sample.defeatPoint) and matchesBossArea(position, sample.defeatPoint)
    end, nil, nil, "returnSeconds")
end

function DungeonTiming.describeRemaining(state, snapshot, context, moving)
    local attempt = context.dungeonVisit
    if not attempt or attempt.observed or attempt.phase ~= "inside" or attempt.role ~= state.prefs.role
        or state.finish or app.State.isPaused(state) or E.value(snapshot, "unsafe") ~= false then return end
    if not visitClock(attempt, snapshot.observedAt, snapshot.serverTime) then
        context.dungeonVisit = nil
        return
    end
    local now = liveScope(attempt, snapshot)
    if not now or now - attempt.startedAt >= visitLimit or not matchesInstance(attempt) then return end
    attempt.lastAt = now
    local result, phaseRecheck
    if attempt.defeatedAt then
        result = { defeated = true, timing = returnEstimate(state, snapshot, attempt, moving) }
    else
        result, phaseRecheck = activeVisitEstimate(state, snapshot, attempt, now)
    end
    result.boss, result.key, result.encounter = attempt.target.boss, attempt.key, attempt.target.encounter
    local estimate = result.timing
    if not estimate then return result end
    local recheckIn = math.min(estimate.expiresAt - snapshot.serverTime, visitLimit - (now - attempt.startedAt),
        phaseRecheck or math.huge)
    if estimate.count >= sampleMinimum then
        result.allowance = estimate.maximum + planningMargin
        result.remaining = app.State.sessionRemaining(state, snapshot.serverTime)
        if result.defeated and result.remaining and result.remaining > result.allowance then
            recheckIn = math.min(recheckIn, result.remaining - result.allowance)
        end
    end
    if E.finite(snapshot.observedAt) then result.recheckAt = snapshot.observedAt + recheckIn end
    return result
end

local function visitScope()
    local difficulty = app.Forever.read(GetDungeonDifficultyID)
    if not E.integer(difficulty) or difficulty == 0 then return end
    local roster, size, raid = currentParty()
    if not roster then return end
    return difficulty, size, raid
end

local function visitEstimate(state, snapshot, target, difficulty, size, raid)
    local estimate = app.Timing.estimate(state.dungeonSamples, snapshot, function(sample)
        return sameVisit(sample, target, difficulty, size, raid, state.prefs.role)
    end)
    if estimate then
        return estimate, estimate.count >= sampleMinimum and (estimate.maximum + planningMargin) or nil
    end
end

-- A proposal never arms observation or grants the budget of an agreed visit.
function DungeonTiming.weeklyEstimates(state, snapshot)
    if type(state.dungeonSamples) ~= "table" or #state.dungeonSamples < sampleMinimum then return end
    local difficulty, size, raid = visitScope()
    if not difficulty or raid or size ~= E.value(snapshot, "groupSize") then return end
    return function(target)
        return visitEstimate(state, snapshot, target, difficulty, size, raid)
    end
end

function DungeonTiming.describe(state, snapshot, step)
    local target = step.dungeonVisit
    local position = E.value(snapshot, "position")
    if not target or not position or type(state.dungeonSamples) ~= "table" then return end
    local difficulty, size, raid = visitScope()
    if not difficulty then return end
    local estimate, allowance = visitEstimate(state, snapshot, target, difficulty, size, raid)
    if not estimate then return end
    step.dungeonTiming = estimate
    if allowance and atGate(target.gate, position) then
        step.dungeonBudget = allowance
        -- Retain the watched point after arrival so walking away rechecks fit.
        step.point = step.point or target.gate
    elseif allowance and step.sessionWork == "dungeon"
        and not step.inDungeon and app.Routes.distance(step.point, target.gate) == 0 then
        -- Only an agreed route can add a local approach. Proposals and
        -- passive timing still require the player to reach the gate.
        step.dungeonAllowance = allowance
    end
end
