local _, app = ...
local Timing = {}
app.Timing = Timing
local E = app.Evidence

local historyLimit = 24
local freshness = 7 * 24 * 60 * 60

function Timing.beginFlight(context, snapshot, slot, startedAt)
    context.flightTiming = nil
    local faction = E.value(snapshot, "faction")
    local mode = E.value(snapshot, "gameMode")
    local taxi, cash = snapshot.taxi, E.value(snapshot, "cash")
    if not context.taxiSession or snapshot.taxiSession ~= context.taxiSession or not taxi or not E.integer(cash)
        or (faction ~= "Alliance" and faction ~= "Horde") or not E.integer(mode)
        or not E.finite(startedAt) or startedAt < 0 then return end
    local origin, offer = taxi.origin, nil
    if not E.integer(origin) or origin == 0 then return end
    for _, node in ipairs(taxi.nodes) do
        if node.slot == slot and node.state == "reachable" and node.id ~= origin and node.point and E.integer(node.fare) then
            if offer then return end
            offer = node
        end
    end
    if not offer then return end
    context.flightTiming = {
        origin = origin, landing = offer.id, faction = faction, mode = mode, build = snapshot.build,
        startedAt = startedAt, lastAt = startedAt,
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

    local history = type(state.flightSamples) == "table" and state.flightSamples or {}
    local retained = {}
    for index = math.max(1, #history - historyLimit + 2), #history do
        retained[#retained + 1] = history[index]
    end
    retained[#retained + 1] = {
        origin = timing.origin, landing = timing.landing, faction = timing.faction, mode = timing.mode, build = timing.build,
        seconds = seconds, observedAt = observedAt,
    }
    state.flightSamples = retained
end

function Timing.flightEstimate(state, snapshot, origin, landing)
    local history = state.flightSamples
    local now, faction = snapshot.serverTime, E.value(snapshot, "faction")
    local mode = E.value(snapshot, "gameMode")
    if type(history) ~= "table" or not E.integer(now) or now == 0 or not E.integer(mode)
        or (faction ~= "Alliance" and faction ~= "Horde") then return end
    local count, minimum, maximum = 0, math.huge, 0
    for index = math.max(1, #history - historyLimit + 1), #history do
        local sample = history[index]
        if type(sample) == "table" and sample.build == snapshot.build and sample.faction == faction and sample.mode == mode
            and sample.origin == origin and sample.landing == landing and E.integer(sample.observedAt)
            and sample.observedAt > 0 and now >= sample.observedAt and now - sample.observedAt < freshness
            and E.finite(sample.seconds) and sample.seconds > 0 then
            count = count + 1
            minimum, maximum = math.min(minimum, sample.seconds), math.max(maximum, sample.seconds)
        end
    end
    if count > 0 then return { count = count, minimum = math.floor(minimum), maximum = math.ceil(maximum) } end
end
