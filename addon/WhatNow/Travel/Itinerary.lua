local _, app = ...
local Itinerary = {}
app.Itinerary = Itinerary
local E = app.Evidence

local function near(distance, limit)
    return distance and distance <= limit
end

local function trip(estimate, mode, fare, covered)
    if estimate and estimate.count >= 2 and E.integer(fare) then
        return { minimum = estimate.minimum, maximum = estimate.maximum, mode = mode, fare = fare,
            covered = covered, expiresAt = estimate.expiresAt }
    end
end

local function crossesMapOrShore(snapshot, from, to)
    return from.map ~= to.map or app.Routes.ferryOriginBetween(from, to, E.value(snapshot, "faction"))
end

local function forecastFlights(state, snapshot, flights, from, to, coveredOnly)
    local options = {}
    local radius = app.Routes.arrivalRange
    local range = coveredOnly and radius or app.Routes.flightMasterRange
    for _, flight in ipairs(flights) do
        local origin, landing = app.Forever.flightConnection(snapshot, from, to, flight.origin, flight.landing)
        if origin and landing then
            local approach = app.Routes.distance(from, origin.point)
            local arrival = app.Routes.distance(to, landing.point)
            if near(approach, range) and near(arrival, range) then
                local timing = app.Timing.flightEstimate(state, snapshot, flight.origin, flight.landing, landing.point)
                if timing and timing.fare then
                    options[#options + 1] = trip(timing, "taxi", timing.fare,
                        near(approach, radius) and near(arrival, radius))
                end
            end
        end
    end
    return options
end

function Itinerary.returnFlights(state, snapshot, from, to)
    if not crossesMapOrShore(snapshot, from, to) then return {} end
    return forecastFlights(state, snapshot, app.Timing.flightConnections(state, snapshot), from, to, true)
end

local function option(first, middle, last, wait, limits)
    if not first or not last then return end
    if limits.firstResetLimit and (not first.covered or first.maximum > limits.firstResetLimit) then return end
    local handIns = first.maximum + middle.maximum
    if limits.secondResetLimit and (not (first.covered and middle.covered) or handIns > limits.secondResetLimit) then return end
    local fare = first.fare + middle.fare + last.fare
    if not app.Budget.canReserve(limits.budget, limits.prefs, fare, limits.cash, limits.protected) then return end
    local low, high = first.minimum + middle.minimum, handIns
    local fixed = high
    local expectedReady
    if wait then
        local travel = wait.afterFirst and middle.minimum or low
        expectedReady = wait.maximum <= travel
        low = math.max(low, wait.minimum + (wait.afterFirst and first.minimum or 0))
        high = math.max(high, wait.maximum + (wait.afterFirst and first.maximum or 0))
        if wait.afterFirst then fixed = high end
    end
    low, high = low + last.minimum, high + last.maximum
    if limits.cap and (high > limits.cap or not (first.covered and middle.covered and last.covered)) then return end
    local expiresAt = math.min(first.expiresAt, middle.expiresAt or math.huge, last.expiresAt)
    return { first = first.mode, offer = first.offer, last = last.mode, minimum = low, maximum = high, fare = fare,
        fixedSeconds = fixed + last.maximum, secondSeconds = handIns, ready = expectedReady, expiresAt = expiresAt }
end

local function shorter(first, second)
    if not first then return second end
    if not second or first.maximum < second.maximum or (first.maximum == second.maximum and first.fare <= second.fare) then
        return first
    end
    return second
end

local function throughReturn(first, middle, hearth, wait, flights, limits, allowPartial)
    local best = option(first, middle, hearth, wait, limits)
    for _, flight in ipairs(flights) do
        if allowPartial or flight.covered then best = shorter(best, option(first, middle, flight, nil, limits)) end
    end
    return best
end

local function describe(label, route)
    return string.format("\n%s. %d to %d seconds of travel and any cooldown wait. %d copper in fares.",
        label, route.minimum, route.maximum, route.fare)
end

function Itinerary.choose(state, plan, snapshot, home, firstLegs, hearthTimes, limits)
    local path, step = plan.itinerary, plan.current
    local from = path.second or step.point
    if not crossesMapOrShore(snapshot, from, path.finish) then return end
    local radius = app.Routes.arrivalRange
    local sameStop = path.second and near(app.Routes.distance(step.point, path.second), radius)
    -- shorter keeps the first of two equal time and fare totals.
    table.sort(firstLegs, function(a, b)
        if a.distance ~= b.distance then return a.distance < b.distance end
        return a.node.id < b.node.id
    end)
    local currentFlights = {}
    for _, offer in ipairs(firstLegs) do
        local covered = near(offer.distance, radius)
            and (not sameStop or near(app.Routes.distance(offer.node.point, path.second), radius))
        local flight = trip(offer.estimate, "taxi", offer.node.fare, covered)
        flight.offer = offer
        currentFlights[#currentFlights + 1] = flight
    end
    local backDistance = home and app.Routes.distance(home.point, path.finish)
    local hearth = E.value(snapshot, "hearth")
    local canForecastHearth = not state.prefs.saveHearth and hearth and hearth.usable == true
        and E.finite(hearth.remaining) and near(backDistance, radius)
    local firstHearth = path.second and canForecastHearth and hearth.ready
        and near(app.Routes.distance(home.point, step.point), radius) and trip(hearthTimes, "hearth", 0, true)
    if #currentFlights == 0 and not firstHearth then return end

    local flights = not path.returnFlights and app.Timing.flightConnections(state, snapshot)
    local onward = { { minimum = 0, maximum = 0, fare = 0, covered = true } }
    if path.second then
        if sameStop then
            if firstHearth then
                firstHearth.covered = firstHearth.covered and near(app.Routes.distance(home.point, path.second), radius)
            end
        else
            onward = forecastFlights(state, snapshot, flights, step.point, path.second)
            if #onward == 0 then return end
        end
    end
    local backHearth, currentWait
    if canForecastHearth then
        backHearth = trip(app.Timing.finishHearthEstimate(state, snapshot, home, from), "hearth", 0, true)
        currentWait = { minimum = math.floor(hearth.remaining), maximum = math.ceil(hearth.remaining) }
    end
    local backFlights = path.returnFlights or forecastFlights(state, snapshot, flights, from, path.finish)
    local cooldown = firstHearth and hearthTimes.cooldown
    local nextWait = cooldown and { minimum = cooldown.minimum, maximum = cooldown.maximum, afterFirst = true }
    local preserve, use
    for _, currentFlight in ipairs(currentFlights) do
        for _, middle in ipairs(onward) do
            preserve = shorter(preserve, throughReturn(currentFlight, middle, backHearth, currentWait, backFlights, limits, true))
        end
    end
    if firstHearth then
        for _, middle in ipairs(onward) do
            use = shorter(use, throughReturn(firstHearth, middle, nextWait and backHearth, nextWait, backFlights, limits, false))
        end
    end

    local choice = preserve
    if use and (not preserve or use.maximum < preserve.minimum) then choice = use end
    if not choice then return end
    plan.finishNote = path.note or plan.finishNote
    if preserve then
        plan.finishNote = plan.finishNote .. describe(path.second and "Keep Hearthstone for later" or "Fly to the hand-in", preserve)
    end
    if use then plan.finishNote = plan.finishNote .. describe("Use Hearthstone first", use) end
    plan.finishNote = plan.finishNote .. (choice.last == "hearth" and "\nThe forecast ends with Hearthstone."
        or "\nThe forecast ends with a flight.")
        .. " Later offers and readiness get a fresh check. Hand-ins and unmeasured local travel can add time."
    if choice.ready then plan.finishNote = plan.finishNote .. " Hearthstone is expected to be ready at the last hand-in." end
    plan.itinerarySeconds = choice.fixedSeconds
    plan.travelEvidenceExpiresAt = math.min(plan.travelEvidenceExpiresAt or math.huge,
        preserve and preserve.expiresAt or math.huge, use and use.expiresAt or math.huge)
    if limits.secondResetLimit then plan.itinerarySecondSeconds = choice.secondSeconds end
    return choice.first, choice.offer
end
