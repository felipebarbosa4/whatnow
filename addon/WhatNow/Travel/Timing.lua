local _, app = ...
local Timing = {}
app.Timing = Timing
local E = app.Evidence

local historyLimit = 24
local freshness = 7 * 24 * 60 * 60
local hearthArrivalWindow = 120

local function append(prior, sample)
    local history = type(prior) == "table" and prior or {}
    local retained = {}
    for index = math.max(1, #history - historyLimit + 2), #history do
        retained[#retained + 1] = history[index]
    end
    retained[#retained + 1] = sample
    return retained
end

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

    state.flightSamples = append(state.flightSamples, {
        origin = timing.origin, landing = timing.landing, faction = timing.faction, mode = timing.mode, build = timing.build,
        seconds = seconds, fare = timing.trip.fare, observedAt = observedAt,
    })
end

function Timing.hearthCast(context, snapshot, home, event, castID, spell)
    if event == "UNIT_SPELLCAST_START" then
        context.hearthTiming = nil
        local position = E.value(snapshot, "position")
        local bind = E.value(snapshot, "bind")
        local hearth = E.value(snapshot, "hearth")
        local mode, faction = E.value(snapshot, "gameMode"), E.value(snapshot, "faction")
        if not position or not bind or (home and (home.point.map == position.map or bind ~= home.bind))
            or not hearth or not hearth.present or not E.integer(mode) or (faction ~= "Alliance" and faction ~= "Horde")
            or type(castID) ~= "string" or castID == "" or not E.integer(spell)
            or spell ~= app.Forever.hearthSpell() then return end
        if app.Forever.playerMap() ~= position.map then return end
        local now = app.Forever.read(GetTime)
        if not E.finite(now) or now < 0 then return end
        context.hearthTiming = {
            id = castID, spell = spell, home = home, bind = bind, origin = position.map, startedAt = now, lastAt = now,
            build = snapshot.build, faction = faction, mode = mode,
        }
        return true
    end
    local timing = context.hearthTiming
    if not timing or timing.id ~= castID or timing.spell ~= spell then return end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        local now = app.Forever.read(GetTime)
        if E.finite(now) and now >= timing.lastAt then timing.succeededAt = now else context.hearthTiming = nil end
    elseif event ~= "UNIT_SPELLCAST_STOP" then
        context.hearthTiming = nil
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
        context.hearthTiming = nil
        return
    end
    timing.lastAt = clock
    local position = E.value(snapshot, "position")
    if not timing.succeededAt or not position or position.map == timing.origin then return end
    context.hearthTiming = nil
    local hearth, observedAt = E.value(snapshot, "hearth"), snapshot.serverTime
    if bind ~= timing.bind or not hearth or not hearth.startedAt or hearth.startedAt < timing.startedAt
        or clock <= timing.startedAt then return end

    local learned
    if home then
        local distance = app.Routes.distance(position, home.point)
        if not distance or distance > app.Routes.arrivalRange then return end
    elseif E.value(snapshot, "hearthLandingSubzone") == bind then
        learned = { point = position, bind = bind, origin = "arrival",
            build = timing.build, faction = timing.faction, mode = timing.mode }
        home = learned
    else
        return
    end
    if E.integer(observedAt) and observedAt > 0 then
        state.hearthSamples = append(state.hearthSamples, {
            spell = timing.spell, origin = timing.origin, bind = bind, point = home.point,
            faction = timing.faction, mode = timing.mode, build = timing.build,
            seconds = clock - timing.startedAt, observedAt = observedAt, cooldownAfterArrival = hearth.remaining,
        })
    end
    return learned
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

local function estimate(history, snapshot, matches)
    local now, faction = snapshot.serverTime, E.value(snapshot, "faction")
    local mode = E.value(snapshot, "gameMode")
    if type(history) ~= "table" or not E.integer(now) or now == 0 or not E.integer(mode)
        or (faction ~= "Alliance" and faction ~= "Horde") then return end
    local result = { count = 0, minimum = math.huge, maximum = 0 }
    local fareCount, highFare = 0, 0
    local cooldownCount, lowCooldown, highCooldown = 0, math.huge, 0
    for index = math.max(1, #history - historyLimit + 1), #history do
        local sample = history[index]
        if type(sample) == "table" and sample.build == snapshot.build and sample.faction == faction and sample.mode == mode
            and E.integer(sample.observedAt) and sample.observedAt > 0 and now >= sample.observedAt
            and now - sample.observedAt < freshness and E.finite(sample.seconds) and sample.seconds > 0
            and matches(sample) then
            result.count = result.count + 1
            result.minimum = math.min(result.minimum, sample.seconds)
            result.maximum = math.max(result.maximum, sample.seconds)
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
    result.minimum, result.maximum = math.floor(result.minimum), math.ceil(result.maximum)
    if fareCount >= 2 then result.fare = highFare end
    if cooldownCount >= 2 then
        result.cooldown = { minimum = math.floor(lowCooldown), maximum = math.ceil(highCooldown) }
    end
    return result
end

function Timing.flightEstimate(state, snapshot, origin, landing)
    return estimate(state.flightSamples, snapshot, function(sample) return sample.origin == origin and sample.landing == landing end)
end

function Timing.flightForecasts(state, snapshot)
    local history, forecasts, seen = state.flightSamples, {}, {}
    if type(history) ~= "table" then return forecasts end
    for index = math.max(1, #history - historyLimit + 1), #history do
        local sample = history[index]
        if type(sample) == "table" then
            local origin, landing = sample.origin, sample.landing
            if E.integer(origin) and origin > 0 and E.integer(landing) and landing > 0 and origin ~= landing then
                local key = origin .. ":" .. landing
                if not seen[key] then
                    seen[key] = true
                    local timing = Timing.flightEstimate(state, snapshot, origin, landing)
                    if timing and timing.count >= 2 and timing.fare then
                        forecasts[#forecasts + 1] = { origin = origin, landing = landing, timing = timing }
                    end
                end
            end
        end
    end
    return forecasts
end

function Timing.hearthEstimate(state, snapshot, home, originMap)
    if type(state.hearthSamples) ~= "table" then return end
    local position = E.value(snapshot, "position")
    originMap = originMap or (position and position.map)
    local spell = app.Forever.hearthSpell()
    if not spell or not originMap then return end
    return estimate(state.hearthSamples, snapshot, function(sample)
        if sample.origin ~= originMap or sample.spell ~= spell or sample.bind ~= home.bind
            or type(sample.point) ~= "table" then return false end
        local distance = app.Routes.distance(home.point, sample.point)
        return distance and distance <= app.Routes.arrivalRange
    end)
end
