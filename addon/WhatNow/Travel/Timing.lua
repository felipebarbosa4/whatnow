local _, app = ...
local Timing = {}
app.Timing = Timing
local E = app.Evidence
local timingPredecessor = app.Pack.timingPredecessor
local compatible = { [app.Pack.revision] = true }
if timingPredecessor then
    compatible[timingPredecessor.revision] = true
    for _, link in ipairs(timingPredecessor.earlier or {}) do compatible[link.revision] = true end
end

local historyLimit = 24
local questHistoryLimit, questVisitLimit = 96, 6 * 60 * 60
local earlierObjectiveLimit = 23
local freshness = 7 * 24 * 60 * 60
local questFreshness = { daily = freshness, weekly = 4 * freshness, attunement = 4 * freshness }
local hearthArrivalWindow = 120
local cooldownGrace = 3
local matchSampleMinimum, matchMargin = 3, 120
local battlegroundMaps = {}
for _, battleground in ipairs(app.Pack.pvpJourney.battlegrounds) do
    battlegroundMaps[battleground.id] = battleground.map
end

function Timing.matchesPack(revision)
    return type(revision) == "string" and compatible[revision] == true
end

function Timing.append(prior, sample, limit)
    local history = type(prior) == "table" and prior or {}
    local retained = {}
    for index = math.max(1, #history - (limit or historyLimit) + 2), #history do
        retained[#retained + 1] = history[index]
    end
    retained[#retained + 1] = sample
    return retained
end

function Timing.beginFlight(context, snapshot, offer, startedAt, step)
    context.flightTiming = nil
    local faction = E.value(snapshot, "faction")
    local mode = E.value(snapshot, "gameMode")
    local cash = E.value(snapshot, "cash")
    if not E.integer(cash)
        or (faction ~= "Alliance" and faction ~= "Horde") or not E.integer(mode)
        or not E.finite(startedAt) or startedAt < 0 then return end
    context.flightTiming = {
        origin = snapshot.taxi.origin, landing = offer.id, faction = faction, mode = mode, build = snapshot.build,
        startedAt = startedAt, lastAt = startedAt, handIn = step,
        trip = { point = offer.point, fare = offer.fare, cashBefore = cash },
    }
end

function Timing.observeFlight(state, context, snapshot)
    local timing = context.flightTiming
    if not timing then return end
    local clock = snapshot.observedAt
    if snapshot.build ~= timing.build or E.value(snapshot, "faction") ~= timing.faction
        or E.value(snapshot, "gameMode") ~= timing.mode or not E.finite(clock) or clock < timing.lastAt then
        context.flightTiming = nil
        return
    end
    timing.lastAt = clock
    local _, arrived = app.Budget.observeTrip(timing.trip, E.value(snapshot, "flying"),
        E.value(snapshot, "position"), E.value(snapshot, "cash"), true)
    if arrived == nil then return end
    context.flightTiming = nil
    local seconds = clock - timing.startedAt
    local observedAt = snapshot.serverTime
    if not arrived or not timing.trip.paid or seconds <= 0
        or not E.integer(observedAt) or observedAt == 0 then return end

    local sample = {
        origin = timing.origin, landing = timing.landing, faction = timing.faction, mode = timing.mode, build = timing.build,
        seconds = seconds, fare = timing.trip.fare, observedAt = observedAt, point = timing.trip.point,
    }
    state.flightSamples = Timing.append(state.flightSamples, sample)
    return sample, timing.handIn
end

function Timing.cancelHearth(context, result)
    if not context.hearthTiming then return end
    context.hearthTiming, context.hearthResult = nil, result or "unconfirmed"
end

function Timing.hearthCast(context, snapshot, home, event, castID, spell, step)
    if event == "UNIT_SPELLCAST_START" then
        Timing.cancelHearth(context)
        local position = E.value(snapshot, "position")
        local bind = E.value(snapshot, "bind")
        local hearth = E.value(snapshot, "hearth")
        local mode, faction = E.value(snapshot, "gameMode"), E.value(snapshot, "faction")
        if not position or not bind or (home and bind ~= home.bind)
            or not hearth or not hearth.present or not E.integer(mode) or (faction ~= "Alliance" and faction ~= "Horde")
            or type(castID) ~= "string" or castID == "" or not E.integer(spell)
            or spell ~= app.Forever.hearthSpell() then return end
        if app.Forever.playerMap() ~= position.map then return end
        local ferryFrom
        if home and home.point.map == position.map then
            if not Timing.currentHearthHome(home, snapshot) or app.Forever.travelState() ~= false then return end
            local actual = app.Forever.playerPosition(position.map)
            local shore = app.Routes.oppositeFerryShore(actual, home.point, faction)
            if not shore then return end
            ferryFrom = shore.stop
        end
        local now = app.Forever.read(GetTime)
        if not E.finite(now) or now < 0 then return end
        context.hearthResult = nil
        context.hearthTiming = {
            id = castID, spell = spell, home = home, bind = bind, origin = position.map, startedAt = now, lastAt = now,
            build = snapshot.build, faction = faction, mode = mode, handIn = step, ferryFrom = ferryFrom,
        }
        return true
    end
    local timing = context.hearthTiming
    if not timing or timing.id ~= castID or timing.spell ~= spell then return end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if timing.succeededAt then return true end
        local now = app.Forever.read(GetTime)
        if E.finite(now) and now >= timing.lastAt then timing.succeededAt = now else Timing.cancelHearth(context) end
    elseif event ~= "UNIT_SPELLCAST_STOP" then
        Timing.cancelHearth(context, event == "UNIT_SPELLCAST_INTERRUPTED" and "interrupted" or "failed")
    end
    return true
end

function Timing.observeHearth(state, context, snapshot, home)
    local timing = context.hearthTiming
    if not timing then return end
    local clock = snapshot.observedAt
    local bind = E.value(snapshot, "bind")
    if snapshot.build ~= timing.build or E.value(snapshot, "faction") ~= timing.faction
        or E.value(snapshot, "gameMode") ~= timing.mode or not E.finite(clock) or clock < timing.lastAt
        or home ~= timing.home or (bind and bind ~= timing.bind) or E.value(snapshot, "unsafe") == true
        or clock - (timing.succeededAt or timing.startedAt) > hearthArrivalWindow then
        return Timing.cancelHearth(context)
    end
    timing.lastAt = clock
    local position = E.value(snapshot, "position")
    local landing = timing.landing
    if landing and (clock > landing.expires or snapshot.playerMoving
        or app.Routes.distance(landing.point, position) ~= 0) then return Timing.cancelHearth(context) end
    if not timing.succeededAt or not position then return end
    if timing.ferryFrom then
        if position.map ~= timing.origin then
            return Timing.cancelHearth(context)
        end
        local shore = app.Routes.ferryPlayerShore(position)
        if not shore or shore.stop == timing.ferryFrom then return end
    elseif position.map == timing.origin then
        return
    end
    local hearth, observedAt = E.value(snapshot, "hearth"), snapshot.serverTime
    if bind ~= timing.bind or not hearth or not hearth.present or clock <= timing.startedAt then
        return Timing.cancelHearth(context)
    end

    local learned
    if home then
        local distance = app.Routes.distance(position, home.point)
        if not distance or distance > app.Routes.arrivalRange then return Timing.cancelHearth(context) end
    elseif E.value(snapshot, "hearthLandingSubzone") == bind then
        learned = { point = landing and landing.point or position, bind = bind, origin = "arrival",
            build = timing.build, faction = timing.faction, mode = timing.mode }
        home = learned
    else
        return Timing.cancelHearth(context)
    end

    -- Keep only an independently matched landing. A later cast, position or
    -- newly started cooldown cannot supply evidence for this arrival.
    if not hearth.startedAt then
        if snapshot.playerMoving then return Timing.cancelHearth(context) end
        if not landing then
            landing = { point = position, at = clock,
                expires = math.min(clock + cooldownGrace, timing.succeededAt + hearthArrivalWindow) }
            timing.landing = landing
        end
        if clock >= landing.expires then return Timing.cancelHearth(context) end
        snapshot.hearthArrivalRecheck = clock < landing.at + 1 and landing.at + 1 or landing.expires
        return
    end
    if hearth.startedAt < timing.startedAt or (landing and hearth.startedAt > landing.at) then
        return Timing.cancelHearth(context)
    end
    -- Include any wait in the measured time up to usable confirmation.
    context.hearthTiming, context.hearthResult = nil, landing and "confirmed after retry" or "confirmed"
    local sample
    if E.integer(observedAt) and observedAt > 0 then
        sample = {
            spell = timing.spell, origin = timing.origin, bind = bind, point = home.point,
            faction = timing.faction, mode = timing.mode, build = timing.build,
            seconds = clock - timing.startedAt, observedAt = observedAt, cooldownAfterArrival = hearth.remaining,
        }
        if timing.ferryFrom then
            sample.ferryFrom, sample.pack = timing.ferryFrom, app.Pack.revision
        end
        state.hearthSamples = Timing.append(state.hearthSamples, sample)
    end
    return learned, sample, timing.handIn
end

function Timing.currentHearthHome(home, snapshot)
    if not home then return end
    local bind = E.value(snapshot, "bind")
    if bind and bind ~= home.bind then return nil, true end
    if home.origin ~= "arrival" then return bind == home.bind and home or nil end
    local mode, faction = E.value(snapshot, "gameMode"), E.value(snapshot, "faction")
    if snapshot.build ~= home.build
        or (E.integer(mode) and mode ~= home.mode) or (faction and faction ~= home.faction) then
        return nil, true
    end
    if bind == home.bind and mode == home.mode and faction == home.faction then return home end
end

function Timing.estimate(history, snapshot, matches, limit, ageLimit, durationField)
    local now, faction = snapshot.serverTime, E.value(snapshot, "faction")
    local mode = E.value(snapshot, "gameMode")
    if type(history) ~= "table" or not E.integer(now) or now == 0 or not E.integer(mode)
        or (faction ~= "Alliance" and faction ~= "Horde") then return end
    local result = { count = 0, minimum = math.huge, maximum = 0 }
    ageLimit = ageLimit or freshness
    durationField = durationField or "seconds"
    local readDuration = type(durationField) == "function" and durationField
        or function(sample) return sample[durationField] end
    local total, matchTotal, matchCount = 0, 0, 0
    local fareCount, highFare = 0, 0
    local cooldownCount, lowCooldown, highCooldown = 0, math.huge, 0
    for index = math.max(1, #history - (limit or historyLimit) + 1), #history do
        local sample = history[index]
        local seconds = type(sample) == "table" and readDuration(sample)
        if type(sample) == "table" and sample.build == snapshot.build and sample.faction == faction and sample.mode == mode
            and E.integer(sample.observedAt) and sample.observedAt > 0 and now >= sample.observedAt
            and now - sample.observedAt < ageLimit and E.finite(seconds) and seconds > 0
            and matches(sample) then
            result.count = result.count + 1
            result.minimum = math.min(result.minimum, seconds)
            result.maximum = math.max(result.maximum, seconds)
            total = total + seconds
            if E.integer(sample.matchSeconds) and sample.matchSeconds > 0 and sample.matchSeconds <= seconds then
                matchCount, matchTotal = matchCount + 1, matchTotal + sample.matchSeconds
            end
            local expiresAt = sample.observedAt + ageLimit
            result.expiresAt = math.min(result.expiresAt or expiresAt, expiresAt)
            if E.integer(sample.fare) then
                fareCount, highFare = fareCount + 1, math.max(highFare, sample.fare)
            end
            local cooldown = sample.cooldownAfterArrival
            if E.finite(cooldown) and cooldown > 0 then
                cooldownCount = cooldownCount + 1
                lowCooldown, highCooldown = math.min(lowCooldown, cooldown), math.max(highCooldown, cooldown)
            end
        end
    end
    if result.count == 0 then return end
    result.mean = total / result.count
    if matchCount > 0 then result.matchMean, result.matchCount = matchTotal / matchCount, matchCount end
    result.minimum, result.maximum = math.floor(result.minimum), math.ceil(result.maximum)
    if fareCount >= 2 then result.fare = highFare end
    if cooldownCount >= 2 then
        result.cooldown = { minimum = math.floor(lowCooldown), maximum = math.ceil(highCooldown) }
    end
    return result
end

local function samePoint(first, second)
    local distance = type(second) == "table" and app.Routes.distance(first, second)
    return distance and distance <= 1
end

function Timing.observeTram(state, context, snapshot, step, otherArrival)
    local trip = context.tramTiming
    context.tramTiming = nil
    local R, F = app.Routes, app.Forever
    local position, interior = E.value(snapshot, "position"), snapshot.deeprunTram
    local city = not interior and R.tramEntrance(position, trip and trip.entered and R.serviceRange or R.arrivalRange)
    if not (trip or city) or otherArrival or context.hearthTiming
        or E.value(snapshot, "unsafe") ~= false or E.value(snapshot, "groupSize") ~= 0
        or E.value(snapshot, "faction") ~= "Alliance" or app.State.isPaused(state)
        or F.read(UnitIsAFK, "player") ~= false then return end
    local clock, mode = snapshot.observedAt, E.value(snapshot, "gameMode")
    local now = snapshot.serverTime or F.read(GetServerTime)
    if not E.integer(mode) or not E.finite(clock) or clock < 0 or not E.integer(now) or now == 0 then return end
    local seconds = trip and clock - trip.startedAt
    if trip and (snapshot.build ~= trip.build or mode ~= trip.mode or clock < trip.lastAt
        or seconds > 20 * 60 or math.abs(now - trip.serverStart - seconds) > 3) then return end
    if interior then
        if not (trip and interior.north) then return end
        local terminal = trip.entered and trip.destination or trip.origin
        local distance, _, _, sameLevel = R.tramPlatform(interior, terminal)
        local atPlatform = sameLevel and distance <= R.arrivalRange
        if not (trip.entered or atPlatform) then return end
        trip.exitSeen = trip.entered and atPlatform and clock or nil
        trip.entered, trip.lastAt = true, clock
        context.tramTiming = trip
        return
    end
    if not city or F.read(IsInInstance) ~= false then return end
    if trip and trip.entered then
        if not (trip.exitSeen and clock - trip.exitSeen <= 30 and city == trip.destination and seconds > 0) then return end
        local sample = { tram = trip.origin.map, point = position, pack = app.Pack.revision, seconds = seconds,
            build = snapshot.build, faction = "Alliance", mode = mode, observedAt = now }
        state.tramSamples = Timing.append(state.tramSamples, sample)
        return sample, trip.goal
    end
    for _, other in ipairs(app.Pack.deeprunTram.cities) do
        if other ~= city then
            context.tramTiming = { origin = city, destination = other, build = snapshot.build, mode = mode,
                startedAt = clock, lastAt = clock, serverStart = now,
                goal = step and step.point and step.point.map == other.map and step or nil }
            return
        end
    end
end

function Timing.tramEstimate(state, snapshot, origin, destination)
    local landing, incompatible, spread = nil, false, 0
    local routes = app.Routes
    local estimate = Timing.estimate(state.tramSamples, snapshot, function(sample)
        local point = sample.point
        if sample.tram ~= origin or not Timing.matchesPack(sample.pack) or type(point) ~= "table"
            or point.map ~= destination or not routes.tramEntrance(point, routes.serviceRange) then return false end
        landing = landing or point
        local distance = routes.distance(landing, point)
        if not distance or distance > routes.arrivalRange then incompatible = true
        else spread = math.max(spread, distance) end
        return not incompatible
    end)
    if not incompatible then return estimate, landing, spread end
end

function Timing.flightEstimate(state, snapshot, origin, landing, point)
    if type(point) ~= "table" then return end
    return Timing.estimate(state.flightSamples, snapshot, function(sample)
        return sample.origin == origin and sample.landing == landing and samePoint(point, sample.point)
    end)
end

function Timing.flightConnections(state, snapshot)
    local history, connections, seen = state.flightSamples, {}, {}
    if type(history) ~= "table" then return connections end
    for index = math.max(1, #history - historyLimit + 1), #history do
        local sample = history[index]
        if type(sample) == "table" then
            local origin, landing = sample.origin, sample.landing
            if E.integer(origin) and origin > 0 and E.integer(landing) and landing > 0 and origin ~= landing then
                local key = origin .. ":" .. landing
                if not seen[key] then
                    seen[key] = true
                    -- A past ride can identify a connection to check even when its old landing is unknown.
                    if Timing.estimate(history, snapshot, function(record)
                        return record.origin == origin and record.landing == landing
                    end) then
                        connections[#connections + 1] = { origin = origin, landing = landing }
                    end
                end
            end
        end
    end
    return connections
end

function Timing.hearthEstimate(state, snapshot, home, originMap, exactLanding, ferryFrom)
    if type(state.hearthSamples) ~= "table" then return end
    local position = E.value(snapshot, "position")
    originMap = originMap or (position and position.map)
    local spell = app.Forever.hearthSpell()
    if not spell or not originMap then return end
    return Timing.estimate(state.hearthSamples, snapshot, function(sample)
        if sample.origin ~= originMap or sample.spell ~= spell or sample.bind ~= home.bind
            or sample.ferryFrom ~= ferryFrom or type(sample.point) ~= "table" then return false end
        if ferryFrom then return Timing.matchesPack(sample.pack) and samePoint(home.point, sample.point) end
        if exactLanding then return samePoint(home.point, sample.point) end
        local distance = app.Routes.distance(home.point, sample.point)
        return distance and distance <= app.Routes.arrivalRange
    end)
end

function Timing.finishHearthEstimate(state, snapshot, home, origin)
    if not origin or not home or not home.point or home.bind ~= E.value(snapshot, "bind") then return end
    if origin.map ~= home.point.map then return Timing.hearthEstimate(state, snapshot, home, origin.map) end
    local departure = app.Routes.ferryOriginBetween(origin, home.point, E.value(snapshot, "faction"))
    if departure then return Timing.hearthEstimate(state, snapshot, home, origin.map, true, departure.stop) end
end

local function handInPoint(step)
    if step and step.phase == "turnIn" and E.integer(step.quest) and not (step.fallback or step.conflict
        or step.indoor or step.npcApproach or step.inDungeon) then
        return step.point
    end
end

local function sameQuestPoint(point, other)
    return type(other) == "table" and point.npc == other.npc and samePoint(point, other)
end

local function readyHandIn(snapshot, step)
    for _, quest in ipairs(snapshot.quests) do
        if quest.id == step.quest then return quest.ready == true end
    end
end

local function arrivedFromQuestRide(snapshot, departed, arrival, ride)
    local distance = ride and app.Routes.distance(E.value(snapshot, "position"), ride.point)
    local matching = ride and (ride.tram and (app.Routes.distance(ride.point, arrival.point) or math.huge) <= app.Routes.arrivalRange
        or (not ride.tram and samePoint(ride.point, arrival.point)))
    if not (ride and ride.landing == arrival.landing and ride.bind == arrival.bind and ride.tram == arrival.tram
        and matching and distance and distance <= app.Routes.arrivalRange)
        or (ride.expiresAt and ride.expiresAt <= snapshot.serverTime) then return end
    return {
        key = departed.key, quest = departed.quest, attunement = departed.attunement, point = departed.point,
        startedAt = snapshot.serverTime, endsAt = snapshot.serverTime + ride.ground, tram = ride.tram,
        build = arrival.build, mode = arrival.mode, faction = arrival.faction, pack = app.Pack.revision,
        resetKind = departed.resetKind, timedWork = ride.timedWork, goal = ride.goal, content = ride.content,
    }
end

local function questStopContinuation(state, snapshot, departed, arrival, field, ride)
    local now = snapshot.serverTime
    if not E.integer(now) or now <= 0 or E.value(snapshot, "unsafe") ~= false then return end
    if arrival then
        local landed = arrivedFromQuestRide(snapshot, departed, arrival, ride)
        if landed and field == "handInContinuation" then landed.goal, landed.content = state.prefs.goal, state.prefs.content end
        state[field] = landed
    end
    local saved = state[field]
    if not saved then return end
    state[field] = nil
    -- A confirmed pickup arrival can supersede the provisional cue shown during a Hearthstone transition.
    local freshPickup = arrival and field == "pickupContinuation"
    if type(saved) ~= "table" or (saved.key ~= state.current and not freshPickup) or state.later[saved.key]
        or (state.pinned and state.pinned ~= saved.key) or not E.integer(saved.endsAt)
        or not E.integer(saved.startedAt) or now < saved.startedAt
        or saved.build ~= snapshot.build or saved.mode ~= E.value(snapshot, "gameMode")
        or saved.faction ~= E.value(snapshot, "faction") or not Timing.matchesPack(saved.pack)
        or saved.goal ~= state.prefs.goal or saved.content ~= state.prefs.content
        or E.value(snapshot, "groupSize") ~= 0 or state.finish then return end
    if app.State.isPaused(state) or app.Forever.otherWaypoint(state.prefs) then
        state[field] = saved
        return
    end

    local remaining, unknown = app.State.sessionRemaining(state, now)
    if unknown or remaining == 0 then return end
    return saved, remaining
end

local function continueHandIn(state, snapshot, candidates, departed, arrival)
    local saved, remaining = questStopContinuation(state, snapshot, departed, arrival, "handInContinuation", departed and departed.handInRide)
    if not saved then return end
    local now = snapshot.serverTime
    local position = E.value(snapshot, "position")
    for _, step in ipairs(candidates) do
        if step.key == saved.key then
            local point = handInPoint(step)
            local yards = point and app.Routes.distance(position, point)
            if not yards or not sameQuestPoint(point, saved.point) or not readyHandIn(snapshot, step)
                or (saved.resetKind and (saved.resetKind ~= step.resetKind or not step.resetIn or step.resetIn <= 0)) then return end

            saved.reached = saved.reached == true or yards <= app.Routes.arrivalRadius(point)
            local timeLeft = saved.endsAt - now
            if saved.reached then
                if yards > app.Routes.arrivalRange then return end
            elseif (not saved.tram and yards > app.Routes.serviceRange) or timeLeft <= 0 or (remaining and timeLeft > remaining)
                or (step.resetIn and timeLeft >= step.resetIn) then
                return
            else
                step.handInContinuationUntil = snapshot.observedAt and snapshot.observedAt + timeLeft
            end
            state.handInContinuation = saved
            step.handInContinuation = true
            return
        end
    end
end

local function continuePickup(state, snapshot, candidates, departed, arrival)
    local saved, remaining = questStopContinuation(state, snapshot, departed, arrival, "pickupContinuation", departed and departed.pickupRide)
    if not saved or not remaining or E.value(snapshot, "flying") ~= false then return end
    local now = snapshot.serverTime
    local position = E.value(snapshot, "position")
    for _, step in ipairs(candidates) do
        if step.key == saved.key and step.quest == saved.quest and step.attunement == saved.attunement then
            local yards = type(saved.point) == "table" and app.Routes.distance(position, saved.point)
            if not yards then return end
            local near = yards <= app.Routes.arrivalRange
            local offer = (snapshot.offers or {})[step.quest]
            local exactOffer = near and step.phase == "offer" and offer and offer.ready == true
            local exactPickup = step.phase == "pickup" and step.measurePickupApproach and step.point
                and sameQuestPoint(step.point, saved.point)
            if not (exactOffer or exactPickup) or (saved.reached and not near) then return end
            local walk = near and 0 or (saved.endsAt - now)
            if (not near and walk <= 0) or walk >= remaining then return end
            if saved.timedWork and (not step.questBudget or remaining <= walk + step.questBudget
                or step.questTiming.expiresAt <= now + walk) then return end
            saved.reached = near
            state.pickupContinuation = saved
            step.pickupContinuation = true
            if walk > 0 then step.pickupWalk = { maximum = walk, expiresAt = saved.endsAt } end
            return
        end
    end
end

function Timing.continueQuestStops(state, snapshot, candidates, departed, arrival)
    if arrival or state.handInContinuation then continueHandIn(state, snapshot, candidates, departed, arrival) end
    if arrival or state.pickupContinuation then continuePickup(state, snapshot, candidates, departed, arrival) end
end

local function questApproachPoint(snapshot, step)
    if step and step.phase == "pickup" and step.measurePickupApproach then return step.point end
    local point = handInPoint(step)
    if point and readyHandIn(snapshot, step) then return point end
end

local function approachHistory(step, tram)
    -- Older packages must never use pickup approaches as hand-in samples.
    if tram then return step.phase == "pickup" and "tramPickupApproachSamples" or "tramHandInApproachSamples" end
    return step.phase == "pickup" and "pickupApproachSamples" or "handInApproachSamples"
end

function Timing.questApproachEstimate(state, snapshot, step, landingPoint, node, bind, tram)
    local point = questApproachPoint(snapshot, step)
    local distance = point and app.Routes.distance(landingPoint, point)
    if not distance or distance <= app.Routes.arrivalRange
        or (not tram and step.phase == "turnIn" and distance > app.Routes.serviceRange) then return end

    local estimate = Timing.estimate(state[approachHistory(step, tram)], snapshot, function(sample)
        return sample.quest == step.quest and Timing.matchesPack(sample.pack) and sample.landing == node
            and sample.bind == bind and sample.tram == tram and (step.phase == "turnIn" or sample.chain == step.attunement)
            and sameQuestPoint(point, sample.target)
            and (tram and type(sample.point) == "table" and (app.Routes.distance(landingPoint, sample.point) or math.huge) <= app.Routes.arrivalRange
                or (not tram and samePoint(landingPoint, sample.point)))
    end)
    if estimate and estimate.count >= 2 then return estimate end
end

function Timing.observeQuestApproach(state, context, snapshot, step, departed, arrival)
    local approach = context.questApproach
    if not (arrival or approach) then return end
    context.questApproach = nil
    local point = questApproachPoint(snapshot, step)
    local position = E.value(snapshot, "position")
    local distance = point and app.Routes.distance(position, point)
    local now = snapshot.observedAt
    local tram = arrival and arrival.tram or (approach and approach.arrival.tram)
    if not distance or (not tram and step.phase == "turnIn" and distance > app.Routes.serviceRange) or not E.finite(now)
        or E.value(snapshot, "unsafe") ~= false or E.value(snapshot, "groupSize") ~= 0
        or E.value(snapshot, "flying") ~= false or app.Forever.otherWaypoint(state.prefs) then return end

    local radius = step.phase == "pickup" and app.Routes.arrivalRange or app.Routes.arrivalRadius(point)
    if arrival then
        local length = app.Routes.distance(arrival.point, point)
        local departedPoint = questApproachPoint(snapshot, departed)
        local landingDistance = app.Routes.distance(position, arrival.point)
        local completeApproach = (tram or step.phase == "pickup") and landingDistance and landingDistance <= app.Routes.arrivalRange
            or (not tram and step.phase == "turnIn" and length and length <= app.Routes.serviceRange)
        if departedPoint and departed.key == step.key and departed.phase == step.phase
            and sameQuestPoint(point, departedPoint)
            and length and length > app.Routes.arrivalRange and completeApproach
            and distance > radius then
            context.questApproach = { key = step.key, phase = step.phase, target = point, arrival = arrival, startedAt = now }
        end
        return
    end
    if approach.key ~= step.key or approach.phase ~= step.phase or not sameQuestPoint(point, approach.target) then return end
    arrival = approach.arrival
    local elapsed = now - approach.startedAt
    if arrival.build ~= snapshot.build or arrival.mode ~= E.value(snapshot, "gameMode")
        or arrival.faction ~= E.value(snapshot, "faction")
        or (arrival.bind and arrival.bind ~= E.value(snapshot, "bind"))
        or elapsed < 0 or elapsed > 600 then return end
    if distance > radius then
        context.questApproach = approach
        return
    end
    local observedAt = snapshot.serverTime
    if not E.integer(observedAt) or observedAt <= 0 or elapsed <= 0 then return end
    local history = approachHistory(step, arrival.tram)
    state[history] = Timing.append(state[history], {
        quest = step.quest, chain = step.phase == "pickup" and step.attunement or nil,
        target = approach.target, pack = app.Pack.revision,
        point = arrival.point, landing = arrival.landing, bind = arrival.bind, tram = arrival.tram,
        seconds = elapsed, observedAt = observedAt,
        build = arrival.build, mode = arrival.mode, faction = arrival.faction,
    })
end

local function activityScope()
    local F = app.Forever
    local compatible, build = F.compatibility()
    local faction = F.read(UnitFactionGroup, "player")
    local mode = F.read(C_GameRules and C_GameRules.GetActiveGameMode)
    local now = F.read(GetTime)
    if compatible and (faction == "Alliance" or faction == "Horde") and E.integer(mode) and E.finite(now) and now >= 0 then
        return build, faction, mode, now
    end
end

local function questClock()
    local F = app.Forever
    local build, faction, mode, now = activityScope()
    if not build or F.read(GetNumGroupMembers) ~= 0 or F.read(UnitIsAFK, "player") ~= false
        or F.read(IsInInstance) ~= false then return end
    local at = F.read(GetServerTime)
    if E.integer(at) and at > 0 then return build, faction, mode, now, at end
end

local function handoffEndpoint()
    local F = app.Forever
    local unsafe = F.travelState()
    if unsafe ~= false then return end
    local build, faction, mode, now, at = questClock()
    if not build then return end
    local point = F.playerPosition(F.playerMap())
    local class = F.read(UnitClassBase, "player")
    if point and type(class) == "string" and class ~= "" then
        return { build = build, faction = faction, mode = mode, class = class, startedAt = now, observedAt = at, point = point }
    end
end

function Timing.beginAttunementHandoff(state, context, snapshot, id, rewarded)
    context.attunementHandoff = nil
    local entry = app.Quests.chainByID[id]
    local nextID = app.Quests.attunementSuccessor(entry)
    if not rewarded or not nextID or not app.Quests.applies(entry.chain, snapshot) or app.State.isPaused(state)
        or app.Forever.characterQuestCompletion(nextID, false) ~= false then return end
    local origin = handoffEndpoint()
    if not origin then return end
    origin.chain, origin.fromQuest, origin.toQuest = entry.chain.id, id, nextID
    context.attunementHandoff = origin
end

function Timing.completeAttunementHandoff(state, context, id, ordinary)
    local origin = context.attunementHandoff
    context.attunementHandoff = nil
    if not origin or origin.toQuest ~= id or ordinary ~= true or app.State.isPaused(state)
        or not app.Forever.questTimingEligible(id) then return end
    local destination = handoffEndpoint()
    if not destination or destination.build ~= origin.build or destination.faction ~= origin.faction
        or destination.mode ~= origin.mode or destination.class ~= origin.class then return end
    local elapsed = destination.startedAt - origin.startedAt
    if elapsed <= 0 or elapsed > 30 * 60
        or math.abs(destination.observedAt - origin.observedAt - elapsed) > 3 then return end
    state.attunementHandoffSamples = Timing.append(state.attunementHandoffSamples, {
        chain = origin.chain, fromQuest = origin.fromQuest, toQuest = id, pack = app.Pack.revision,
        class = origin.class, build = origin.build, faction = origin.faction, mode = origin.mode,
        fromPoint = origin.point, toPoint = destination.point, seconds = elapsed, observedAt = destination.observedAt,
    })
end

function Timing.attunementHandoffEstimate(state, snapshot, chain, fromID, toID, turnIn)
    local class = E.value(snapshot, "class")
    if not class or not app.Quests.applies(chain, snapshot) then return end
    local first, incompatible
    local estimate = Timing.estimate(state.attunementHandoffSamples, snapshot, function(sample)
        if sample.chain ~= chain.id or sample.fromQuest ~= fromID or sample.toQuest ~= toID
            or not Timing.matchesPack(sample.pack) or sample.class ~= class
            or type(sample.fromPoint) ~= "table" or type(sample.toPoint) ~= "table"
            or not app.Routes.distance(sample.fromPoint, sample.fromPoint) or not app.Routes.distance(sample.toPoint, sample.toPoint) then
            return false
        end
        if turnIn then
            local distance = app.Routes.distance(turnIn, sample.fromPoint)
            local length = app.Routes.distance(sample.fromPoint, sample.toPoint)
            if not distance or distance > app.Routes.arrivalRange or not length or length > app.Routes.serviceRange then
                return false
            end
        end
        first = first or sample
        local fromDistance = app.Routes.distance(first.fromPoint, sample.fromPoint)
        local toDistance = app.Routes.distance(first.toPoint, sample.toPoint)
        if not fromDistance or fromDistance > app.Routes.arrivalRange
            or not toDistance or toDistance > app.Routes.arrivalRange then incompatible = true end
        return not incompatible
    end)
    if not incompatible then return estimate, first and first.toPoint end
end

function Timing.beginQuest(state, context, snapshot, id, period, ordinary)
    local occurrence = state.accepted[id]
    if not occurrence or occurrence.rewarded or occurrence.removed or app.State.isPaused(state) then return end
    local entry = app.Quests.chainByID[id]
    local window = app.QuestCalendar.matches(occurrence, period) and period or nil
    local kind = window and window.kind
        or (ordinary and entry and entry.chain.rewardItem and app.Quests.applies(entry.chain, snapshot) and "attunement")
    if not kind and not ordinary then
        -- Acceptance can precede the updated log. Use the exact visible offer and its confirmed reset.
        local offer = (snapshot.ordinaryOffers or {})[id]
        window = offer and offer.ready and (offer.daily and snapshot.dailyWindow or offer.weekly and snapshot.weeklyOfferWindow)
        if window and window.resetIn and window.boundary then kind = window.kind end
    end
    if not kind or not app.Forever.questTimingEligible(id) then return end
    local build, faction, mode, now, at = questClock()
    if not build then return end
    local F = app.Forever
    local point = F.playerPosition(F.playerMap())
    if not point then return end
    local attempts = context.questTiming or {}
    for quest, attempt in pairs(attempts) do
        if now < attempt.startedAt or now - attempt.startedAt > questVisitLimit
            or (attempt.removedAt and now - attempt.removedAt > 5) then attempts[quest] = nil end
    end
    local prior = attempts[id]
    if prior and prior.key == occurrence.key then return end
    local class = F.travelState() == false and F.read(UnitClassBase, "player")
    attempts[id] = { key = occurrence.key, kind = kind, point = point, calendar = window or nil,
        class = type(class) == "string" and class or nil,
        build = build, faction = faction, mode = mode, startedAt = now, serverStart = at }
    context.questTiming = attempts
end

function Timing.removeQuest(context, id)
    local attempt = context.questTiming and context.questTiming[id]
    if not attempt then return end
    -- A native reward may remove the log entry immediately before reporting turn-in.
    local now = app.Forever.read(GetTime)
    if not E.finite(now) or now < attempt.startedAt then context.questTiming[id] = nil return end
    attempt.removedAt = attempt.removedAt or now
end

local function questAttemptElapsed(attempt, snapshot)
    if attempt.removedAt or attempt.build ~= snapshot.build or attempt.faction ~= E.value(snapshot, "faction")
        or attempt.mode ~= E.value(snapshot, "gameMode") or E.value(snapshot, "groupSize") ~= 0
        or E.value(snapshot, "unsafe") ~= false or not E.finite(snapshot.observedAt)
        or not E.integer(snapshot.serverTime) then return end
    local seconds = snapshot.observedAt - attempt.startedAt
    if seconds >= 0 and seconds <= questVisitLimit
        and math.abs(snapshot.serverTime - attempt.serverStart - seconds) <= 3 then return seconds end
end

function Timing.questReady(quest)
    return quest and quest.ready == true and quest.failed == false and quest.task == false
        and (quest.ordinaryFrequency == true or quest.calendar) and quest.elite == false and not quest.dungeonTag
        and (quest.groupSize == 0 or quest.groupSize == 1) and quest.requiredMoney == 0
end

function Timing.interruptQuestReady(context)
    for _, attempt in pairs(context.questTiming or {}) do
        if attempt.ready then attempt.ready, attempt.readySpoiled = nil, true end
    end
end

local function observeQuestObjective(attempt, quest, elapsed, position, ready)
    if attempt.objectiveSpoiled then return end
    local prior = attempt.objective
    local progress = quest and quest.timingObjective
    if prior and (not elapsed or elapsed < prior.elapsed or (not ready and (not progress or progress.required ~= prior.required
        or progress.done < prior.done))) then
        attempt.objective, attempt.earlierObjectives, attempt.objectiveSpoiled = nil, nil, true
    elseif elapsed and progress and progress.done > 0 and (not prior or progress.done > prior.done) then
        if prior then
            local earlier = attempt.earlierObjectives or {}
            -- Retain the first observed count and the most recent counts on long quests.
            if #earlier == earlierObjectiveLimit then table.remove(earlier, 2) end
            earlier[#earlier + 1] = prior
            attempt.earlierObjectives = earlier
        end
        attempt.objective = { done = progress.done, required = progress.required, waypoint = progress.waypoint,
            point = position, elapsed = elapsed }
    end
end

function Timing.observeQuestProgress(context, snapshot)
    local attempts = context.questTiming
    if not attempts then return end
    local visible = {}
    for _, quest in ipairs(snapshot.quests or {}) do
        if attempts[quest.id] then visible[quest.id] = quest end
    end
    local position = E.value(snapshot, "position")
    local class = E.value(snapshot, "class")
    for id, attempt in pairs(attempts) do
        if attempt.class and not attempt.removedAt then
            local quest = visible[id]
            local ready = Timing.questReady(quest)
            local elapsed = attempt.class == class and position and questAttemptElapsed(attempt, snapshot)
            observeQuestObjective(attempt, quest, elapsed, position, ready)
            if not attempt.readySpoiled then
                if attempt.ready then
                    if not ready or not elapsed or not app.Routes.distance(attempt.ready.point, position) then
                        attempt.ready, attempt.readySpoiled = nil, true
                    end
                elseif ready and elapsed then
                    attempt.ready = { point = position, elapsed = elapsed }
                end
            end
        end
    end
end

local function questObjectiveSample(progress, seconds)
    return { done = progress.done, required = progress.required, point = progress.point,
        waypoint = progress.waypoint, seconds = seconds }
end

function Timing.completeQuest(state, context, id, rewarded)
    local attempt = context.questTiming and context.questTiming[id]
    if not attempt then return end
    context.questTiming[id] = nil
    if not rewarded or state.accepted[id].key ~= attempt.key or app.State.isPaused(state) then return end
    if attempt.calendar and not app.QuestCalendar.matches(attempt, state.accepted[id].calendar) then return end
    local build, faction, mode, now, at = questClock()
    if not build or build ~= attempt.build or faction ~= attempt.faction or mode ~= attempt.mode then return end
    local seconds = now - attempt.startedAt
    if seconds <= 0 or seconds > questVisitLimit or math.abs(at - attempt.serverStart - seconds) > 3
        or (attempt.removedAt and (now < attempt.removedAt or now - attempt.removedAt > 5)) then return end
    local history = type(state.questTimingSamples) == "table" and state.questTimingSamples or {}
    local sample = {
        quest = id, kind = attempt.kind, point = attempt.point, build = build, faction = faction,
        mode = mode, seconds = seconds, observedAt = at,
    }
    local F = app.Forever
    if attempt.class and F.read(UnitClassBase, "player") == attempt.class and F.travelState() == false then
        local turnIn = F.playerPosition(F.playerMap())
        if turnIn then
            sample.turnIn, sample.class, sample.pack = turnIn, attempt.class, app.Pack.revision
            local ready = attempt.ready
            if ready and seconds > ready.elapsed and app.Routes.distance(ready.point, turnIn) then
                sample.readyPoint, sample.readySeconds = ready.point, seconds - ready.elapsed
            end
            local progress = attempt.objective
            if progress and seconds > progress.elapsed then
                -- Keep the last observation in the format read by older packages.
                sample.objective = questObjectiveSample(progress)
                sample.objectiveSeconds = seconds - progress.elapsed
            end
            for _, earlier in ipairs(attempt.earlierObjectives or {}) do
                if seconds > earlier.elapsed then
                    sample.earlierObjectives = sample.earlierObjectives or {}
                    sample.earlierObjectives[earlier.done] = questObjectiveSample(earlier, seconds - earlier.elapsed)
                end
            end
        end
    end
    history[attempt.kind] = Timing.append(history[attempt.kind], sample, questHistoryLimit)
    state.questTimingSamples = history
end

function Timing.questEstimate(state, snapshot, id, kind, position, connect, destination)
    local histories = state.questTimingSamples
    if type(histories) ~= "table" or not questFreshness[kind] then return end
    local class = connect and E.value(snapshot, "class")
    if connect and (not class or not position) then return end
    local ready = connect == "ready"
    local startField = ready and "readyPoint" or "point"
    local turnIn, incompatible
    local estimate = Timing.estimate(histories[kind], snapshot, function(sample)
        local point = sample[startField]
        local distance = position and type(point) == "table" and app.Routes.distance(position, point)
        if sample.quest ~= id or sample.kind ~= kind or (position and (not distance or distance > app.Routes.arrivalRange)) then
            return false
        end
        if not connect then return true end
        local target = sample.turnIn
        if sample.class ~= class or not Timing.matchesPack(sample.pack)
            or type(target) ~= "table" or not app.Routes.distance(target, target) then return false end
        if destination and (app.Routes.distance(destination, target) or math.huge) > app.Routes.arrivalRange then return false end
        if ready and (not E.finite(sample.seconds) or sample.readySeconds > sample.seconds
            or not app.Routes.distance(point, target)) then return false end
        turnIn = turnIn or target
        distance = app.Routes.distance(turnIn, target)
        if not distance or distance > app.Routes.arrivalRange then incompatible = true end
        return not incompatible
    end, questHistoryLimit, questFreshness[kind], ready and "readySeconds" or nil)
    if not incompatible then return estimate, turnIn end
end

function Timing.segmentAllowance(estimate, startsAt, quest)
    if estimate and estimate.count >= matchSampleMinimum and estimate.expiresAt > startsAt then
        return estimate.maximum + (quest and matchMargin or 0)
    end
end

-- The travel estimate belongs to this route. A measured walk already ends at the giver.
function Timing.includeHandIn(state, snapshot, step, travel, landing, forecast)
    if not (travel and step and step.phase == "turnIn" and step.readyForTiming and step.timingKind
        and handInPoint(step) and state.prefs.sessionSeconds and not state.finish
        and E.integer(snapshot.serverTime) and E.value(snapshot, "unsafe") == false
        and E.value(snapshot, "groupSize") == 0 and not app.State.isPaused(state)) then return travel end
    local origin = travel.ground and step.point or landing
    if (app.Routes.distance(origin, step.point) or math.huge) > app.Routes.arrivalRange then return travel end
    local ready = Timing.questEstimate(state, snapshot, step.quest, step.timingKind, origin, "ready", step.point)
    local allowance = Timing.segmentAllowance(ready, snapshot.serverTime + travel.maximum, true)
    if not allowance then return travel end
    travel.travelMaximum = travel.maximum
    travel.expiresAt = math.min(travel.expiresAt, ready.expiresAt - travel.maximum)
    travel.maximum = travel.maximum + allowance
    -- A cooldown forecast has its own earlier check if the whole trip fits.
    if not forecast and E.finite(snapshot.observedAt) then
        local recheck = snapshot.observedAt + travel.expiresAt - snapshot.serverTime
        step.questRecheckAt = math.min(step.questRecheckAt or recheck, recheck)
    end
    return travel
end

local function activeObjectiveEstimate(state, snapshot, step)
    local progress = step.timingObjective
    local position, class = E.value(snapshot, "position"), E.value(snapshot, "class")
    if not (progress and position and class and E.value(snapshot, "unsafe") == false
        and E.value(snapshot, "groupSize") == 0 and E.integer(snapshot.serverTime)
        and not (app.State.isPaused(state) or state.finish)) then return end
    local function matchingObservation(sample)
        local latest = sample.objective
        if type(latest) == "table" and latest.done == progress.done then return latest, sample.objectiveSeconds end
        local earlier = type(sample.earlierObjectives) == "table" and sample.earlierObjectives[progress.done]
        if type(earlier) == "table" then return earlier, earlier.seconds end
    end
    local function matchingDuration(sample)
        local _, duration = matchingObservation(sample)
        return duration
    end
    local radius = app.Routes.arrivalRange
    local turnIn, maxDistance, incompatible = nil, 0, false
    local estimate = Timing.estimate(state.questTimingSamples[step.timingKind], snapshot, function(sample)
        local observed, seconds = matchingObservation(sample)
        if sample.quest ~= step.quest or sample.kind ~= step.timingKind or sample.class ~= class
            or not Timing.matchesPack(sample.pack) or not observed
            or observed.done ~= progress.done or observed.required ~= progress.required
            or type(observed.point) ~= "table" or type(observed.waypoint) ~= "table" or type(sample.turnIn) ~= "table"
            or not E.finite(sample.seconds) or seconds > sample.seconds then return false end
        local distance = app.Routes.distance(position, observed.point)
        local toWaypoint = app.Routes.distance(progress.waypoint, observed.waypoint)
        if not distance or distance > radius or not toWaypoint or toWaypoint > radius
            or not app.Routes.distance(sample.turnIn, sample.turnIn) then return false end
        local target = turnIn or sample.turnIn
        local toReward = app.Routes.distance(target, sample.turnIn)
        if not toReward or toReward > radius then
            incompatible = true
            return false
        end
        turnIn, maxDistance = target, math.max(maxDistance, distance)
        return true
    end, questHistoryLimit, questFreshness[step.timingKind], matchingDuration)
    if estimate and not incompatible then
        return { timing = estimate, allowance = Timing.segmentAllowance(estimate, snapshot.serverTime, true),
            origin = position, radius = radius - maxDistance, done = progress.done, required = progress.required }
    end
end

local function questElapsed(attempt, snapshot, step)
    if not attempt or attempt.key ~= step.key or attempt.kind ~= step.timingKind then return end
    local seconds = questAttemptElapsed(attempt, snapshot)
    if seconds and seconds > 0 then return seconds end
end

function Timing.describeQuest(state, snapshot, step, context)
    if not step.timingKind or step.conflict then return end
    local attempt = context and context.questTiming and context.questTiming[step.quest]
    step.questElapsed = questElapsed(attempt, snapshot, step)
    local position = step.timingOffer and E.value(snapshot, "position")
    if step.attunementStage and step.measurePickupApproach then position = step.point end
    if step.timingOffer and not position then return end
    local estimate = Timing.questEstimate(state, snapshot, step.quest, step.timingKind, position or nil)
    if not estimate then return end
    step.questTiming = estimate
    if step.timingObjective then step.activeObjectiveTiming = activeObjectiveEstimate(state, snapshot, step) end
    local movingRecurring = snapshot.playerMoving and step.timingKind ~= "attunement" and state.prefs.sessionSeconds
    if step.readyForTiming and (not snapshot.playerMoving or movingRecurring)
        and not app.State.isPaused(state) and not state.finish and E.value(snapshot, "unsafe") == false
        and E.value(snapshot, "groupSize") == 0 and E.integer(snapshot.serverTime) then
        local from = E.value(snapshot, "position")
        local ready = Timing.questEstimate(state, snapshot, step.quest, step.timingKind, from, "ready", step.point)
        if ready then
            local allowance = step.point and Timing.segmentAllowance(ready, snapshot.serverTime, true)
            step.readyHandIn = { timing = ready, allowance = allowance, moving = snapshot.playerMoving }
            local recheck = ready.expiresAt - snapshot.serverTime
            if allowance then
                local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
                if remaining and remaining > allowance then recheck = math.min(recheck, remaining - allowance) end
                if step.resetIn and step.resetIn > allowance then recheck = math.min(recheck, step.resetIn - allowance) end
            end
            if E.finite(snapshot.observedAt) then
                recheck = snapshot.observedAt + recheck
                step.questRecheckAt = math.min(step.questRecheckAt or recheck, recheck)
            end
        end
    end
    local budget = Timing.segmentAllowance(estimate, snapshot.serverTime, true)
    if budget and (step.phase == "pickup" or (step.attunementStage and step.phase == "offer"))
        and E.value(snapshot, "groupSize") == 0 then
        step.sessionWork = "quest"
        step.questBudget = budget
    end
end

local function sameBattlegroundScope(timing, build, faction, mode, now)
    return build and timing.build == build and timing.faction == faction and timing.mode == mode and now >= timing.lastAt
end

function Timing.observeBattlegroundQueue(context)
    local F = app.Forever
    local attempt = context.battlegroundTiming
    if (attempt and attempt.inMatch) or F.read(IsInInstance) ~= false then return end
    local queue, ambiguous = F.battlefieldQueue()
    if not queue or ambiguous or queue.grouped ~= false or queue.suspended ~= false or F.read(GetNumGroupMembers) ~= 0
        or F.read(C_GameRules and C_GameRules.IsHardcoreActive) ~= false then
        context.battlegroundTiming = nil
        return
    end

    local id = F.battlegroundQueueID(queue.name)
    local map = battlegroundMaps[id]
    local build, faction, mode, now = activityScope()
    if not map or not build then
        context.battlegroundTiming = nil
        return
    end
    local same = attempt and attempt.slot == queue.slot and attempt.map == map
        and sameBattlegroundScope(attempt, build, faction, mode, now)
    if queue.status == "queued" then
        local milliseconds = F.read(GetBattlefieldTimeWaited, queue.slot)
        context.battlegroundTiming = nil
        if milliseconds == 0 then return true end
        if not E.finite(milliseconds) or milliseconds < 0 or milliseconds / 1000 > now then return end
        context.battlegroundTiming = {
            slot = queue.slot, map = map, build = build, faction = faction, mode = mode,
            queuedAt = now - milliseconds / 1000, lastAt = now,
        }
    elseif not same or (queue.status == "active" and not attempt.invitedAt) then
        context.battlegroundTiming = nil
    elseif queue.status == "confirm" then
        attempt.invitedAt = attempt.invitedAt or now
        attempt.lastAt = now
    end
end

function Timing.observeBattlegroundEntry(context, worldEntry)
    local attempt = context.battlegroundTiming
    if not attempt or not attempt.invitedAt then return end
    local F = app.Forever
    local inside, instanceType = F.read(IsInInstance)
    local api = C_PvP
    if inside ~= true or F.read(api and api.IsBattleground) ~= true then
        if worldEntry and (inside == false or (inside and instanceType and instanceType ~= "pvp")) then
            context.battlegroundTiming = nil
        end
        return
    end

    local map = F.read(C_Map and C_Map.GetBestMapForUnit, "player")
    local build, faction, mode, now = activityScope()
    if (map and map ~= attempt.map) or not sameBattlegroundScope(attempt, build, faction, mode, now) then
        context.battlegroundTiming = nil
        return
    end
    if map ~= attempt.map then return end
    attempt.inMatch, attempt.lastAt = true, now
    local stages = Enum and Enum.PvPMatchState
    local stage = F.read(api.GetActiveMatchState)
    if not stages or not E.integer(stage) then return end
    if stage == stages.Waiting or stage == stages.StartUp then
        if attempt.engagedAt then context.battlegroundTiming = nil else attempt.atStart = true end
    elseif stage == stages.Engaged then
        if attempt.atStart then attempt.engagedAt = attempt.engagedAt or now else context.battlegroundTiming = nil end
    end
end

function Timing.completeBattleground(state, context, duration)
    local attempt = context.battlegroundTiming
    context.battlegroundTiming = nil
    if not attempt or not attempt.engagedAt or not E.integer(duration) or duration == 0 then return end
    local F = app.Forever
    local api = C_PvP
    local build, faction, mode, now = activityScope()
    if not sameBattlegroundScope(attempt, build, faction, mode, now) or F.read(IsInInstance) ~= true
        or F.read(api and api.IsBattleground) ~= true
        or F.read(C_Map and C_Map.GetBestMapForUnit, "player") ~= attempt.map then return end
    local seconds = math.ceil(now - attempt.queuedAt)
    local observedAt = F.read(GetServerTime)
    if duration > seconds or not E.integer(observedAt) or observedAt == 0 then return end
    local inviteSeconds = math.ceil(now - attempt.invitedAt)
    local engagedSeconds = math.ceil(now - attempt.engagedAt)
    state.battlegroundSamples = Timing.append(state.battlegroundSamples, {
        map = attempt.map, faction = faction, mode = mode, build = build, seconds = seconds, observedAt = observedAt,
        matchSeconds = duration,
        inviteSeconds = duration <= inviteSeconds and inviteSeconds <= seconds and inviteSeconds or nil,
        engagedSeconds = engagedSeconds > 0 and engagedSeconds <= inviteSeconds and engagedSeconds or nil,
    })
end

function Timing.battlegroundPanel(context, isArena, id)
    context.battlegroundPanel = isArena == false and battlegroundMaps[id] and id or nil
end

local function queueEstimate(state, snapshot)
    local queue, now = snapshot.battleground, snapshot.observedAt
    local waited = queue and queue.waitedMilliseconds
    if not E.finite(now) or not E.finite(waited) or waited <= 0 or waited / 1000 > now then return end
    local map = battlegroundMaps[queue.specificID]
    if not map then return end
    local elapsed = math.floor(waited / 1000)
    local nextInvite = math.huge
    local timing = Timing.estimate(state.battlegroundSamples, snapshot, function(sample)
        if sample.map ~= map or not E.integer(sample.inviteSeconds) or not E.integer(sample.matchSeconds)
            or sample.matchSeconds == 0 or sample.inviteSeconds < sample.matchSeconds then return false end
        -- Only compare runs that were still waiting at this point in the queue.
        local wait = sample.seconds - sample.inviteSeconds
        if wait <= elapsed then return false end
        nextInvite = math.min(nextInvite, wait)
        return true
    end, nil, nil, function(sample)
        if E.integer(sample.seconds) then return sample.seconds - elapsed end
    end)
    local result = { elapsed = elapsed, timing = timing }
    if timing then
        result.allowance = Timing.segmentAllowance(timing, snapshot.serverTime, true)
        result.recheckAt = now + math.min(nextInvite - elapsed, timing.expiresAt - snapshot.serverTime)
    end
    return result
end

local function inviteEstimate(state, snapshot, context, map)
    local queue, attempt = snapshot.battleground, context.battlegroundTiming
    if not queue or queue.status ~= "confirm" or queue.ambiguous or queue.grouped ~= false or queue.suspended ~= false
        or E.value(snapshot, "groupSize") ~= 0 or not attempt or not attempt.invitedAt or attempt.inMatch
        or attempt.slot ~= queue.slot or attempt.map ~= map or not E.finite(snapshot.observedAt)
        or not sameBattlegroundScope(attempt, snapshot.build, E.value(snapshot, "faction"),
            E.value(snapshot, "gameMode"), snapshot.observedAt) then return end
    return Timing.estimate(state.battlegroundSamples, snapshot, function(sample)
        return sample.map == map and E.integer(sample.matchSeconds) and sample.matchSeconds > 0
            and E.finite(sample.seconds) and sample.inviteSeconds >= sample.matchSeconds and sample.inviteSeconds <= sample.seconds
    end, nil, nil, "inviteSeconds")
end

local function activeMatchEstimate(state, snapshot, context, map)
    local attempt, now = context.battlegroundTiming, snapshot.observedAt
    local stages = Enum and Enum.PvPMatchState
    if not attempt or not attempt.inMatch or not attempt.engagedAt or attempt.map ~= map or not E.finite(now)
        or not stages or not E.integer(stages.Engaged)
        or app.Forever.read(C_PvP and C_PvP.GetActiveMatchState) ~= stages.Engaged
        or not sameBattlegroundScope(attempt, snapshot.build, E.value(snapshot, "faction"),
            E.value(snapshot, "gameMode"), now) then return end
    local elapsed = math.floor(now - attempt.engagedAt)
    local timing = Timing.estimate(state.battlegroundSamples, snapshot, function(sample)
        return sample.map == map and E.finite(sample.seconds) and sample.engagedSeconds <= sample.seconds
    end, nil, nil, function(sample)
        if E.integer(sample.engagedSeconds) then return sample.engagedSeconds - elapsed end
    end)
    local result = { elapsed = elapsed, timing = timing }
    if timing then
        result.allowance = Timing.segmentAllowance(timing, snapshot.serverTime, true)
        result.recheckAt = math.min(attempt.engagedAt + elapsed + timing.minimum,
            now + timing.expiresAt - snapshot.serverTime)
    end
    return result
end

function Timing.recentBattleground(state, snapshot, id)
    local map = battlegroundMaps[id]
    if map then
        return Timing.estimate(state.battlegroundSamples, snapshot, function(sample) return sample.map == map end)
    end
end

function Timing.describeBattleground(state, snapshot, context, step)
    if not step or not E.integer(snapshot.serverTime) then return end
    if step.inQueue then
        step.queueRemainder = queueEstimate(state, snapshot)
        return
    end
    local map = step.battlegroundMap or battlegroundMaps[step.battleground]
    if not map and step.matchInvite then
        map = battlegroundMaps[app.Forever.battlegroundQueueID(step.destination)]
    end
    if not map then return end
    if step.inBattleground then
        step.activeMatch = activeMatchEstimate(state, snapshot, context, map)
        return
    end
    if step.matchInvite then
        step.inviteTiming = inviteEstimate(state, snapshot, context, map)
        if step.inviteTiming then
            step.inviteBudget = Timing.segmentAllowance(step.inviteTiming, snapshot.serverTime, true)
            step.reason = "The game has a match offer. Review it in the game's invite."
        end
        return
    end
    local id = step.battleground
    local timing = Timing.recentBattleground(state, snapshot, id)
    if not timing then return end
    step.matchTiming = timing
    local stop = (snapshot.battlemasters or {})[id]
    local offer = (snapshot.battlegroundOffers or {})[id]
    if step.sessionWork == "match" and offer and offer.status == "available"
        and stop and stop.distance <= app.Routes.arrivalRange and timing.count >= matchSampleMinimum then
        step.matchName = offer.name
        if context.battlegroundPanel == step.battleground then
            step.matchBudget = timing.maximum + matchMargin
        else
            step.matchConfirmation = stop.name
        end
    end
end
