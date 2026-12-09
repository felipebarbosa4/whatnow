local _, app = ...
local Itinerary = {}
app.Itinerary = Itinerary
local E = app.Evidence

local function near(distance, limit)
    return distance and distance <= limit
end

local function trip(estimate, mode, fare, covered)
    if estimate and estimate.count >= 2 and E.integer(fare) then
        return { minimum = estimate.minimum, maximum = estimate.maximum, mode = mode, fare = fare, covered = covered }
    end
end

local function forecastFlight(state, snapshot, from, to)
    local origin, landing = app.Forever.flightConnection(snapshot, from, to)
    if not origin or not landing then return end
    local approach = app.Routes.distance(from, origin.point)
    local arrival = app.Routes.distance(to, landing.point)
    local range = app.Routes.flightMasterRange
    if not (near(approach, range) and near(arrival, range)) then return end
    local times = app.Timing.flightEstimate(state, snapshot, origin.id, landing.id)
    return times and trip(times, "taxi", times.fare,
        near(approach, app.Routes.arrivalRange) and near(arrival, app.Routes.arrivalRange))
end

local function option(first, middle, last, wait, limits)
    if not first or not last then return end
    local fare = first.fare + middle.fare + last.fare
    if not app.Budget.canReserve(limits.budget, limits.prefs, fare, limits.cash, limits.protected) then return end
    local low, high = first.minimum + middle.minimum, first.maximum + middle.maximum
    local expectedReady
    if wait then
        local travel = wait.afterFirst and middle.minimum or low
        expectedReady = wait.maximum <= travel
        low = math.max(low, wait.minimum + (wait.afterFirst and first.minimum or 0))
        high = math.max(high, wait.maximum + (wait.afterFirst and first.maximum or 0))
    end
    low, high = low + last.minimum, high + last.maximum
    if limits.cap and (high > limits.cap or not (first.covered and middle.covered and last.covered)) then return end
    return { first = first.mode, last = last.mode, minimum = low, maximum = high, fare = fare, ready = expectedReady }
end

local function shorter(first, second)
    if not first then return second end
    if not second or first.maximum < second.maximum or (first.maximum == second.maximum and first.fare <= second.fare) then
        return first
    end
    return second
end

local function describe(label, route)
    return string.format("\n%s. %d to %d seconds of travel and any cooldown wait. %d copper in fares.",
        label, route.minimum, route.maximum, route.fare)
end

function Itinerary.choose(state, plan, snapshot, home, taxi, flightTimes, hearthTimes, limits)
    local path, step = plan.itinerary, plan.current
    if not path or not taxi or not flightTimes or not home then return end
    local from = path.second or step.point
    if from.map == path.finish.map then return end
    local radius = app.Routes.arrivalRange
    local arrival = app.Routes.distance(taxi.point, step.point)
    if not near(arrival, app.Routes.flightMasterRange) then return end
    local currentFlight = trip(flightTimes, "taxi", taxi.fare, near(arrival, radius))
    if not currentFlight then return end
    local middle = { minimum = 0, maximum = 0, fare = 0, covered = true }
    if path.second then
        middle = forecastFlight(state, snapshot, step.point, path.second)
        if not middle then return end
    end
    local backDistance = app.Routes.distance(home.point, path.finish)
    local hearth = E.value(snapshot, "hearth")
    local canForecastHearth = not state.prefs.saveHearth and hearth and hearth.usable == true
        and E.finite(hearth.remaining) and near(backDistance, radius)
    local backHearth, currentWait
    if canForecastHearth then
        backHearth = trip(app.Timing.hearthEstimate(state, snapshot, home, from.map), "hearth", 0, true)
        currentWait = { minimum = math.floor(hearth.remaining), maximum = math.ceil(hearth.remaining) }
    end
    local backFlight = forecastFlight(state, snapshot, from, path.finish)
    local preserve = shorter(option(currentFlight, middle, backHearth, currentWait, limits),
        option(currentFlight, middle, backFlight, nil, limits))
    local use
    if path.second and canForecastHearth and hearth.ready and hearthTimes
        and near(app.Routes.distance(home.point, step.point), radius) then
        local firstHearth = trip(hearthTimes, "hearth", 0, true)
        local cooldown = hearthTimes.cooldown
        local reuse, anotherFlight
        if cooldown then
            local wait = { minimum = cooldown.minimum, maximum = cooldown.maximum, afterFirst = true }
            reuse = option(firstHearth, middle, backHearth, wait, limits)
        end
        if backFlight and backFlight.covered then
            anotherFlight = option(firstHearth, middle, backFlight, nil, limits)
        end
        use = shorter(reuse, anotherFlight)
    end

    local choice = preserve
    if use and (not preserve or use.maximum < preserve.minimum) then choice = use end
    if not choice then return end
    if preserve then
        plan.finishNote = plan.finishNote .. describe(path.second and "Keep Hearthstone for later" or "Fly to the hand-in", preserve)
    end
    if use then plan.finishNote = plan.finishNote .. describe("Use Hearthstone first", use) end
    plan.finishNote = plan.finishNote .. (choice.last == "hearth" and "\nThe forecast ends with Hearthstone."
        or "\nThe forecast ends with a flight.")
        .. " Later offers and readiness get a fresh check. Hand-ins and unmeasured local travel can add time."
    if choice.ready then plan.finishNote = plan.finishNote .. " Hearthstone is expected to be ready at the last hand-in." end
    return choice.first
end
