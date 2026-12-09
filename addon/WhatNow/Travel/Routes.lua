local _, app = ...
local Routes = {}
app.Routes = Routes
local E = app.Evidence
Routes.arrivalRange = 30

local function positive(number)
    return E.finite(number) and number > 0
end

function Routes.distance(from, to)
    if not from or not to or from.map ~= to.map or from.frame ~= to.frame
        or not E.point(from.map, from.x, from.y) or not E.point(to.map, to.x, to.y)
        or not positive(from.width) or not positive(from.height)
        or from.width ~= to.width or from.height ~= to.height then return end
    local dx, dy = (to.x - from.x) * from.width, (to.y - from.y) * from.height
    return math.sqrt(dx * dx + dy * dy), dx, dy
end

local bearings = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
function Routes.direction(from, to)
    local yards, east, south = Routes.distance(from, to)
    if yards and yards > Routes.arrivalRange then
        local radians = math.atan2(east, -south)
        return bearings[math.floor(radians * 4 / math.pi + 0.5) % 8 + 1]
    end
end

-- Compare complete alternatives inside a small reviewed graph. An unknown travel time
-- is carried to the result and cannot satisfy an explicit time limit.
function Routes.find(edges, origin, goal, limits)
    local best, expanded = nil, 0
    local visited, path = { [origin] = true }, {}
    local function explore(node, elapsed, fare, usedHearth)
        expanded = expanded + 1
        if node == goal then
            local score = elapsed or math.huge
            local bestScore = best and (best.seconds or math.huge) or math.huge
            if not best or score < bestScore or (score == bestScore and fare < best.fare) then
                best = { seconds = elapsed, fare = fare, edges = { unpack(path) } }
            end
            return
        end
        if expanded >= 64 or #path >= 6 then return end
        for index = 1, math.min(#edges, 128) do
            local edge = edges[index]
            if edge.from == node and not visited[edge.to] and edge.available == true
                and not (edge.mode == "hearth" and (usedHearth or limits.saveHearth))
                and E.integer(edge.fare) and (edge.fare == 0 or
                    (E.integer(limits.cash) and fare + edge.fare <= limits.cash)) then
                local seconds = elapsed and E.finite(edge.seconds) and edge.seconds >= 0 and elapsed + edge.seconds or nil
                if not limits.seconds or (seconds and seconds <= limits.seconds) then
                    visited[edge.to] = true
                    path[#path + 1] = edge
                    explore(edge.to, seconds, fare + edge.fare, usedHearth or edge.mode == "hearth")
                    path[#path], visited[edge.to] = nil, nil
                end
            end
            if expanded >= 64 then return end
        end
    end
    explore(origin, 0, 0, false)
    return best
end

local function taxiOption(taxi, goal, budget, prefs, cash, protected)
    if not taxi or not taxi.origin then return end
    local picked, bestDistance
    for _, node in ipairs(taxi.nodes) do
        local distance = Routes.distance(node.point, goal)
        if node.state == "reachable" and distance
            and app.Budget.canReserve(budget, prefs, node.fare, cash, protected)
            and (not bestDistance or distance < bestDistance or (distance == bestDistance and node.id < picked.id)) then
            picked, bestDistance = node, distance
        end
    end
    return picked
end

function Routes.guidance(state, plan, snapshot, home)
    if not state then return end
    local step = plan.current
    local budget = state.flight
    if budget then budget.reservation = nil end
    if not step then
        if plan.status and plan.status.label == "Waiting" and E.value(snapshot, "flying") == true then
            local trip = budget and budget.pending
            plan.status.label = "In transit"
            plan.status.destination = trip and trip.name
        end
        return
    end
    local protected = plan.reservations.cash or 0
    budget = app.Budget.open(state, step.flightIntent, snapshot, protected)
    if not step.point then return end
    local position = E.value(snapshot, "position")
    local distance = Routes.distance(position, step.point)
    if distance then
        if distance > Routes.arrivalRange then
            step.direction = Routes.direction(position, step.point)
            step.label = "Go to destination"
        end
        return
    end

    local prefs = state.prefs
    local cash = E.value(snapshot, "cash")
    local taxi = taxiOption(snapshot.taxi, step.point, budget, prefs, cash, protected)
    local hearth = E.value(snapshot, "hearth")
    local recall = E.value(snapshot, "astralRecall")
    local returnLabel
    if hearth and hearth.ready then
        returnLabel = "Use Hearthstone"
    elseif recall and recall.ready then
        returnLabel = "Use Astral Recall"
    end
    local atHomeGoal = home and home.bind == E.value(snapshot, "bind")
        and Routes.distance(home.point, step.point)
    local atHomeNext = plan.next and home and Routes.distance(home.point, plan.next.point)
    local keepHearth = prefs.saveHearth or (atHomeNext and atHomeGoal and atHomeNext < atHomeGoal)
    local edges = {}
    if taxi then
        edges[#edges + 1] = { from = "here", to = "goal", available = true, mode = "taxi", fare = taxi.fare }
    end
    if returnLabel and atHomeGoal and position then
        edges[#edges + 1] = { from = "here", to = "goal", available = true, mode = "hearth", fare = 0 }
    end
    local route = Routes.find(edges, "here", "goal", {
        cash = cash, saveHearth = keepHearth, seconds = prefs.sessionSeconds,
    })
    if route and route.edges[1].mode == "hearth" then
        step.label, step.destination = returnLabel, home.bind
        step.reason = "Your observed bind is in the destination map. This is an available return option."
    elseif route and taxi then
        step.label, step.destination = "Take flight", taxi.name
        step.reason = "This flight is offered here and fits the remaining fare allowance. Travel time is unknown."
        budget.reservation = { id = taxi.id, slot = taxi.slot, point = taxi.point, fare = taxi.fare, name = taxi.name }
    else
        local near = snapshot.flightMaster
        if near then
            step.label, step.destination = "Check flight", near.name
            step.direction = Routes.direction(position, near.point)
            step.reason = "A discovered flight master is nearby. Open the flight map to check for a usable connection."
        else
            step.label = "Check route"
            step.reason = "No verified local direction or usable transport for this destination."
        end
    end
end
