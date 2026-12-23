local _, app = ...
local Routes = {}
app.Routes = Routes
local E = app.Evidence
Routes.arrivalRange = 30
Routes.flightMasterRange = 250
Routes.serviceRange = 250

function Routes.arrivalRadius(point)
    return point and point.npc and 1 or Routes.arrivalRange
end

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
local function bearing(distance, east, south, limit, radius)
    if distance and distance > (radius or Routes.arrivalRange) and (not limit or distance <= limit) then
        local radians = math.atan2(east, -south)
        return bearings[math.floor(radians * 4 / math.pi + 0.5) % 8 + 1], radians
    end
end

function Routes.direction(from, to)
    local direction = bearing(Routes.distance(from, to))
    return direction
end

local function guideApproach(step, position, point, limit)
    local distance, east, south = Routes.distance(position, point)
    if not distance then return false end
    step.approachPoint, step.approachLimit = point, limit
    step.direction, step.bearing = bearing(distance, east, south, limit, Routes.arrivalRadius(point))
    return true
end

function Routes.localGuidance(step, position, point)
    if not guideApproach(step, position, point or step.point, step.localRange) then return false end
    if step.direction then
        step.approachAction = step.label
        step.label = step.travelLabel or "Go to destination"
    end
    local objective = not point and app.Forever.objectiveProgress(step)
    if objective and Routes.distance(position, step.point) <= Routes.serviceRange then
        local action = objective.required - objective.done == 1 and "Finish objective" or "Continue quest"
        if step.direction then
            step.approachAction, step.label = action, "Reach objective"
        else
            step.label = action
        end
    end
    return true
end

function Routes.updateBearing(step, position)
    local distance, east, south = Routes.distance(position, step.approachPoint)
    if not distance or (step.localRange and distance > step.localRange) then return end
    local direction, radians = bearing(distance, east, south, step.approachLimit, Routes.arrivalRadius(step.approachPoint))
    -- Revalidate a local approach when crossing its arrival range.
    if (step.localRange or not step.approachLimit) and (direction == nil) ~= (step.direction == nil) then return end
    local changed = radians ~= step.bearing
    step.direction, step.bearing = direction, radians
    return changed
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

local function flightMasterCue(step, position, master, label, reason, limit, pin, landing)
    local npcPoint, npcName = app.FlightNetwork.masterApproach(master)
    local point = npcPoint or master.point
    step.label, step.destination, step.reason = label, npcName or master.name, reason
    step.flightLanding = label == "Check flight" and landing or nil
    guideApproach(step, position, point, limit)
    if npcPoint or pin or step.journeyReturn or step.battlemasterTravel then step.worldPin = point end
end

local function recordedDeparture(state, snapshot, position, goal)
    if not position then return end
    local departure, arrival, bestDistance
    for _, flight in ipairs(app.Timing.flightConnections(state, snapshot)) do
        if not app.FlightNetwork.unavailable(snapshot, flight.origin, flight.landing) then
            local origin, landing = app.Forever.flightConnection(snapshot, position, goal, flight.origin, flight.landing)
            if origin and landing then
                local approach = Routes.distance(position, origin.point)
                local finalLeg = Routes.distance(landing.point, goal)
                local distance = approach and finalLeg and approach + finalLeg
                if distance and (not bestDistance or distance < bestDistance) then
                    departure, arrival, bestDistance = origin, landing, distance
                end
            end
        end
    end
    return departure, arrival
end

function Routes.flightCorridor(fromMap, toMap, faction)
    for _, corridor in ipairs(app.Pack.flightCorridors) do
        if corridor.faction == faction and corridor.fromMap == fromMap and corridor.toMap == toMap then return corridor end
    end
end

local function crossingDetails(route, goal, faction, connections)
    local details = route.mode == "portal" and ("Walk through the portal to " .. route.toStop .. ".")
        or ("Check the " .. route.mode .. " to " .. route.toStop .. ".")
    local leg, onward = route, connections[route]
    while onward do
        if leg.path and leg.path == onward.path and leg.toPathNode == onward.fromPathNode then
            details = details .. " Stay aboard at " .. leg.toStop .. " for " .. onward.toStop .. "."
        elseif onward.mode == "portal" then
            details = details .. " From " .. leg.toStop .. ", reach " .. onward.fromStop .. " and walk through to "
                .. onward.toStop .. "."
        else
            details = details .. " After arrival, reach " .. onward.fromStop .. " for the " .. onward.mode
                .. " to " .. onward.toStop .. "."
        end
        leg, onward = onward, connections[onward]
    end
    local corridor = Routes.flightCorridor(leg.toMap, goal, faction)
    if corridor and corridor.onward then
        details = details .. " After arrival, check a flight to " .. corridor.toNode .. "."
    end
    if leg == route and route.mode == "portal" then return details .. " Check the current portal in the game." end
    return details .. " Boarding availability, wait and travel time are unknown."
end

local flightReasons = {
    ["not listed"] = " is a known stop. This map does not confirm a connection from here.",
    unreachable = " is a known stop, but this map marks it unreachable from here.",
    ["unknown fare"] = " is listed, but the fare is unknown.",
    ["unknown cash"] = " is listed, but your available money is unknown.",
    ["insufficient cash"] = " costs more than you have.",
    ["protected funds"] = " would use money set aside for other needs.",
    ["over allowance"] = " exceeds the remaining flight allowance for this plan.",
}

local function flightExplanation(state, step, snapshot, protected)
    local stop, offer = app.Forever.flightStopEvidence(snapshot, step.point)
    if not stop then return end
    local obstacle
    if not offer then
        obstacle = "not listed"
    elseif offer.state == "unreachable" then
        obstacle = "unreachable"
    else
        obstacle = app.Budget.reserveObstacle(state.flight, state.prefs, offer.fare, E.value(snapshot, "cash"), protected)
    end
    if flightReasons[obstacle] then
        step.flightObstacle = obstacle
        return stop.name .. flightReasons[obstacle]
    end
end

local function flightVerification(state, step, position, snapshot, protected)
    if snapshot.taxiOpen then
        step.label = "No confirmed route"
        local reason = flightExplanation(state, step, snapshot, protected)
            or "The open flight map could not confirm a suitable flight within the current limits."
        step.reason = reason .. "\n\n" .. (step.reason or "")
        return
    end
    local departure, arrival = recordedDeparture(state, snapshot, position, step.point)
    if departure then
        flightMasterCue(step, position, departure, "Check flight", "You previously flew from " .. departure.name .. " to " .. arrival.name
            .. ". Follow local paths to the flight master and check the current offer and fare.\n\n" .. (step.reason or ""),
            nil, nil, arrival.name)
        return state.prefs.sessionSeconds == nil
    end
    local corridor = snapshot.flightCorridor
    local origin = corridor and corridor.origin
    local landing = corridor and corridor.landing
    local unavailable = origin and app.FlightNetwork.unavailable(snapshot, origin.id,
        corridor.landingID or (landing and landing.id))
    if corridor and corridor.onward and origin and not unavailable then
        local label = origin.undiscovered == true and "Learn flight path" or "Check flight"
        local reason = "Check the flight to " .. corridor.destination .. " with this flight master."
        if corridor.approach then reason = corridor.approach .. " " .. reason end
        if landing and landing.undiscovered == true then
            local alternative = step.point.map == app.Pack.pvpJourney.giver.map
                and "Ask about available flights, or reach Tanaris through the Shimmering Flats in Thousand Needles."
                or "Check another way to reach and discover that flight point."
            reason = corridor.destination .. " is undiscovered. " .. (corridor.approach or alternative)
        end
        flightMasterCue(step, position, origin, label, reason .. "\n\n" .. step.reason, nil, nil,
            landing and landing.undiscovered == false and corridor.destination or nil)
        return true
    elseif origin and origin.undiscovered == true and landing and landing.undiscovered == false and not unavailable then
        flightMasterCue(step, position, origin, "Learn flight path",
            "This flight master can be discovered here. Check a current offer after you speak to them.", Routes.flightMasterRange)
        return true
    elseif origin and origin.undiscovered == false and not (unavailable or (landing and landing.undiscovered == true)) then
        local detail = landing and landing.undiscovered == false
            and ("Both flight points are discovered. Check the current offer to " .. corridor.destination .. ".")
            or ("Check discovery, availability and fare for " .. corridor.destination .. ".")
        flightMasterCue(step, position, origin, "Check flight", detail, Routes.flightMasterRange, nil,
            landing and landing.undiscovered == false and corridor.destination or nil)
        return true
    end
    local network = snapshot.networkFlight
    if network then
        local learns = network.origin.undiscovered == true
        local label = learns and "Learn flight path" or "Check flight"
        local reason = (learns and "Discover this departure and check the flight to " or "Check the flight to ")
            .. network.landing.name .. ". The flight master confirms the current connection and fare."
        if network.crossing then
            local crossing = network.crossing
            local faction = E.value(snapshot, "faction")
            local _, connections = Routes.transportsTo(step.point.map, faction)
            reason = reason .. " Continue to " .. crossing.fromStop .. ". "
                .. crossingDetails(crossing, step.point.map, faction, connections)
        end
        flightMasterCue(step, position, network.origin, label, reason .. "\n\n" .. step.reason, network.limit, true,
            network.landing.name)
        return false
    elseif landing and landing.undiscovered == true then
        step.label = "No confirmed route"
        step.reason = corridor.destination .. " is undiscovered. Check another way to continue."
    elseif not step.moteGiver and snapshot.flightMaster and (not unavailable or snapshot.flightMaster.id ~= origin.id) then
        local limit = not step.journeyReturn and Routes.flightMasterRange or nil
        local detail = "Open the flight map to check for a usable connection."
        if step.journeyReturn then detail = detail .. "\n\n" .. step.reason end
        flightMasterCue(step, position, snapshot.flightMaster, "Check flight", detail, limit)
        return true
    else
        step.label = "No confirmed route"
        step.noTransport = true
        step.reason = "No route from here is confirmed. Auto will retry as your position or travel options change."
    end
end

local function stopKey(map, stop)
    return map .. ":" .. stop
end

local ports, arrivals = {}, {}
for _, transfer in ipairs(app.Pack.transportTransfers) do
    for _, stop in ipairs(transfer.stops) do
        ports[stopKey(transfer.map, stop)] = transfer
    end
end
local function transferStop(map, stop)
    local key = stopKey(map, stop)
    return ports[key] or key
end

for _, route in ipairs(app.Pack.transportRoutes) do
    local stop = transferStop(route.toMap, route.toPathNode or route.toTrigger)
    arrivals[stop] = arrivals[stop] or {}
    local routes = arrivals[stop]
    routes[#routes + 1] = route
end

function Routes.transportsTo(map, faction)
    local routes, connections, legCounts = {}, {}, {}
    if faction ~= "Alliance" and faction ~= "Horde" then return routes, connections, legCounts end
    local portLengths = {}
    local function add(route, count, onward)
        if legCounts[route] or route.fromMap == map or (route.faction ~= "Neutral" and route.faction ~= faction) then return end
        local departure = transferStop(route.fromMap, route.fromPathNode or route.fromTrigger)
        if portLengths[departure] and portLengths[departure] < count then return end
        local later = onward
        while later do
            if transferStop(later.toMap, later.toPathNode or later.toTrigger) == departure then return end
            later = connections[later]
        end
        portLengths[departure] = count
        legCounts[route], connections[route] = count, onward
        routes[#routes + 1] = route
    end
    for _, route in ipairs(app.Pack.transportRoutes) do
        local corridor = Routes.flightCorridor(route.toMap, map, faction)
        if not route.transferOnly and (route.toMap == map or (corridor and corridor.onward)) then add(route, 1) end
    end
    local index = 1
    while index <= #routes do
        local onward = routes[index]
        local count = legCounts[onward]
        if count < 6 then
            local stop = transferStop(onward.fromMap, onward.fromPathNode or onward.fromTrigger)
            for _, route in ipairs(arrivals[stop] or {}) do add(route, count + 1, onward) end
        end
        index = index + 1
    end
    return routes, connections, legCounts
end

local function inDepartureArea(route, area)
    if not route.fromArea then return true end
    local read, name = app.Forever.read, app.Forever.name
    local expected = name(read(C_Map and C_Map.GetAreaInfo, route.fromArea))
    return expected ~= nil and area == expected
end

local function crossingFrom(routes, map, position, legCounts, area)
    local closest, nearest
    for _, route in ipairs(routes) do
        if route.fromMap == map and inDepartureArea(route, area)
            and (not closest or legCounts[route] <= legCounts[closest]) then
            local anchor = route.fromPoint
            local point = anchor and app.Forever.mapPoint(route.fromMap, anchor.x, anchor.y)
            local distance = Routes.distance(position, point) or math.huge
            if not closest or legCounts[route] < legCounts[closest] or distance < nearest then
                closest, nearest = route, distance
            end
        end
    end
    return closest, nearest
end

function Routes.reviewedDepartureDistance(position, goalMap, faction)
    local routes, connections, legCounts = Routes.transportsTo(goalMap, faction)
    local area = app.Forever.name(app.Forever.read(GetSubZoneText))
    local crossing, distance = crossingFrom(routes, position.map, position, legCounts, area)
    local onward, passengerLegs
    if crossing and distance < math.huge then
        local last = crossing
        while connections[last] do last = connections[last] end
        onward = Routes.flightCorridor(last.toMap, goalMap, faction)
        passengerLegs = legCounts[crossing] + ((onward and onward.onward) and 1 or 0)
    end
    local corridor = Routes.flightCorridor(position.map, goalMap, faction)
    if corridor and corridor.onward and (not passengerLegs or passengerLegs > 1) then
        local anchor = corridor.fromPoint
        local departure = app.Forever.mapPoint(position.map, anchor.x, anchor.y)
        local approach = Routes.distance(position, departure)
        if approach then return approach, corridor, 1 end
    end
    if passengerLegs then return distance, onward, passengerLegs end
end

local function taxiToCrossing(snapshot, routes, faction, budget, prefs, protected, canShorten)
    local taxi = snapshot.taxi
    if not taxi or not taxi.origin then return end
    local cash = E.value(snapshot, "cash")
    local picked, connection
    for _, route in ipairs(routes) do
        local id = route.fromFlightNodes and route.fromFlightNodes[faction]
        if id and canShorten(route) then
            for _, node in ipairs(taxi.nodes) do
                if node.id == id and node.state == "reachable" and E.integer(node.slot) and node.slot > 0
                    and node.point and node.point.map == route.fromMap and Routes.distance(node.point, node.point) == 0
                    and app.Budget.canReserve(budget, prefs, node.fare, cash, protected)
                    and (not picked or node.fare < picked.fare or (node.fare == picked.fare and node.id < picked.id)) then
                    picked, connection = node, route
                end
            end
        end
    end
    return picked, connection
end

local function reserveTaxi(budget, taxi)
    budget.reservation = { id = taxi.id, slot = taxi.slot, point = taxi.point, fare = taxi.fare, name = taxi.name }
end

function Routes.weeklyQuote(state, snapshot, intent, protected, offer)
    local ledger = state.flight
    if not intent or (ledger and (ledger.pending or ledger.reservation)) then return end
    local budget = app.Budget.preview(state, intent, snapshot, protected)
    if not app.Budget.canReserve(budget, state.prefs, offer.fare, E.value(snapshot, "cash"), protected) then return end
    reserveTaxi(app.Budget.open(state, intent, snapshot, protected), offer)
    return true
end

local crossingLabels = { boat = "Check boat", zeppelin = "Check zeppelin", skycutter = "Check skycutter", portal = "Use portal" }

local function atMoteSite(access, point, subzone)
    if not point or point.frame or point.map ~= access.second.map then return false end
    local box = access.arrival
    if point.x < box[1] or point.x > box[3] or point.y < box[2] or point.y > box[4] then return false end
    -- Dalaran's city core is identifiable on the outdoor map. The Mulgore
    -- plateau shares its coordinates with the plains below the cliffs.
    return access.faction == "Alliance" or inDepartureArea({fromArea = access.area}, subzone)
end

local function moteAccess(step, snapshot, position)
    if not step.moteGiver or not position or position.frame then return end
    local access = app.Pack.moteAccess[E.value(snapshot, "faction") or ""]
    if not access or step.point.map ~= access.second.map then return end
    local F = app.Forever
    if not atMoteSite(access, position, F.name(F.read(GetSubZoneText))) then return access end
end

local function guideMoteApproach(step, snapshot, position, access, stage, limited)
    step.worldPin = nil
    if limited then
        step.label, step.destination = "Travel time unknown", access.destination
        step.reason = "The approach to " .. access.destination .. " has no confirmed travel time for this window.\n\n" .. step.reason
        return false
    end
    local anchor = app.Forever.mapPoint(stage.map, stage.x, stage.y)
    local distance = Routes.distance(position, anchor)
    if not distance then return false end
    local followingStairs = access.faction == "Alliance" and stage == access.first
        and position.y <= stage.y and math.abs(position.x - stage.x) < 0.035
    local followingTrail = access.faction == "Horde" and stage == access.second
        and position.x <= stage.x and position.x >= 0.36 and position.y >= 0.155 and position.y <= 0.227
    local nearUnconfirmedPlateau = access.faction == "Horde" and stage == access.second
        and (Routes.distance(position, step.point) or math.huge) <= Routes.arrivalRange
    if nearUnconfirmedPlateau then
        step.label, step.destination = "Check plateau access", access.destination
    else
        if not (followingStairs or followingTrail) then
            step.worldPin = anchor
            guideApproach(step, position, anchor)
        end
        step.label, step.destination = step.direction and stage.travelLabel or stage.nearLabel, stage.name
    end
    step.reason = stage.instruction .. "\n\n" .. step.reason
    if E.finite(snapshot.observedAt) and (not step.direction or distance <= 80) then
        step.travelRecheckAt = snapshot.observedAt + 2
    end
    return true
end

local function guideMoteTravel(state, plan, snapshot, position, access, protected, limited)
    local step = plan.current
    local stage = position.map == access.first.map and access.first or position.map == access.second.map and access.second
    if stage == access.second and access.road and (position.y >= 0.861 or (position.y >= 0.73 and position.x >= 0.275)) then
        stage = access.road
    end
    if stage then return guideMoteApproach(step, snapshot, position, access, stage, limited) end
    if limited then return end
    local F, flight = app.Forever, access.flight
    local landing = F.mapPoint(flight.map, flight.x, flight.y)
    if not landing then return end
    local note = "Continue on foot from " .. flight.name .. " to " .. access.destination .. ". Time beyond the flight stop is unknown.\n\n"
        .. step.reason
    if snapshot.taxiOpen then
        F.captureDirectFlightOffers(snapshot, flight.map)
        local taxi = snapshot.taxi
        for _, offer in ipairs(taxi and taxi.nodes or {}) do
            local distance = Routes.distance(offer.point, landing)
            if offer.id == flight.node and distance and distance <= Routes.arrivalRange
                and not app.FlightNetwork.unavailable(snapshot, taxi.origin, flight.node)
                and F.selectedTaxiOffer(snapshot, snapshot.taxiSession, offer.slot) == offer
                and app.Budget.canReserve(state.flight, state.prefs, offer.fare, E.value(snapshot, "cash"), protected) then
                reserveTaxi(state.flight, offer)
                step.worldPin = nil
                step.label, step.destination = "Take flight", offer.name
                step.reason = "The current flight fits your remaining fare allowance. " .. note
                return true
            end
        end
    else
        local cash = E.value(snapshot, "cash")
        local master = F.checkFarmFlight(snapshot, landing, flight.node, Routes.arrivalRange, function(fare)
            return app.Budget.canReserve(state.flight, state.prefs, fare, cash, protected)
        end)
        if master then
            flightMasterCue(step, position, master, "Check flight",
                "Check the current flight to " .. flight.name .. ". " .. note, nil, true, flight.name)
            return true
        end
    end
end

local ferry = app.Pack.feathermoonFerry

function Routes.ferryShore(point, area)
    if not point or point.map ~= ferry.map or point.frame or not E.point(point.map, point.x, point.y) then return end
    local F = app.Forever
    for _, shore in ipairs(ferry.shores) do
        local dock = shore.point
        local anchor = { map = ferry.map, x = dock.x, y = dock.y, width = point.width, height = point.height }
        local distance = Routes.distance(point, anchor) or math.huge
        if distance <= Routes.arrivalRange then return shore end
        if area and distance <= Routes.flightMasterRange then
            for _, id in ipairs(shore.areas) do
                local name = F.name(F.read(C_Map and C_Map.GetAreaInfo, id))
                if name == area then return shore end
            end
        end
        for _, land in ipairs(shore.land) do
            if point.x >= land[1] and point.x <= land[3] and point.y >= land[2] and point.y <= land[4] then
                return shore
            end
        end
    end
end

function Routes.ferryPlayerShore(position)
    if not position or position.map ~= ferry.map then return end
    local F = app.Forever
    local area = F.name(F.read(GetSubZoneText))
    local sea = F.name(F.read(C_Map and C_Map.GetAreaInfo, ferry.seaArea))
    if area and area == sea then
        return nil, true
    end
    return Routes.ferryShore(position, area)
end

local function ferryCrossing(position, point, faction)
    if faction ~= "Alliance" or not Routes.distance(position, point) or position.map ~= ferry.map then return end
    local target = Routes.ferryShore(point)
    if not target then return end
    local origin, atSea = Routes.ferryPlayerShore(position)
    if atSea and position.x >= 0.21 and position.x <= 0.44 and position.y >= 0.38 and position.y <= 0.61 then return target end
    if origin and origin ~= target then return target, origin end
end

function Routes.oppositeFerryShore(position, point, faction)
    local _, origin = ferryCrossing(position, point, faction)
    return origin
end

function Routes.ferryOriginBetween(origin, landing, faction)
    if faction ~= "Alliance" or not Routes.distance(origin, landing) then return end
    local departure, destination = Routes.ferryShore(origin), Routes.ferryShore(landing)
    if departure and destination and departure ~= destination then return departure end
end

function Routes.requiresApproach(position, point, snapshot)
    return position and point and (position.map ~= point.map
        or Routes.oppositeFerryShore(position, point, E.value(snapshot, "faction")) ~= nil)
end

local function guideFerry(step, position, target, origin, limited, now)
    local dock = (origin or target).point
    local anchor = app.Forever.mapPoint(ferry.map, dock.x, dock.y)
    if limited and origin then
        step.label, step.destination = "Travel time unknown", target.name
        step.reason = "The crossing to " .. target.name .. " has no confirmed travel time for this deadline.\n\n" .. step.reason
        step.worldPin = nil
        return false
    end
    step.worldPin = anchor
    if origin then
        guideApproach(step, position, anchor)
        step.label, step.destination = step.direction and "Find ferry dock" or "Check ferry", origin.dock
        step.reason = "Check the ferry to " .. target.name .. ". Departure and travel time are unknown.\n\n" .. step.reason
    else
        step.label, step.destination = "Check ferry landing", target.dock
        step.reason = "The Feralas landing for this objective is " .. target.name .. ". Check the crossing and disembark at the correct dock.\n\n"
            .. step.reason
    end
    if not step.direction and E.finite(now) then step.travelRecheckAt = now + 2 end
    return true
end

local tramCities = {}
for _, city in ipairs(app.Pack.deeprunTram.cities) do tramCities[city.map] = city end

function Routes.tramEntrance(position, range)
    local city = position and tramCities[position.map]
    local entrance = city and city.entrance
    local point = entrance and {
        map = city.map, x = entrance.x, y = entrance.y, width = position.width, height = position.height,
    }
    local distance = Routes.distance(position, point)
    if distance and distance <= range then return city end
end

function Routes.tramPlatform(position, city)
    if not position or not position.north then return end
    local exit = city.exit
    local east, south = position.west - exit.west, position.north - exit.north
    return math.sqrt(east * east + south * south), east, south, math.abs(position.height - exit.height) <= 12
end

local function guideTramEntrance(step, position, faction, measured)
    local origin = position and tramCities[position.map]
    local target = tramCities[step.point.map]
    if faction ~= "Alliance" or not origin or not target or origin == target then return end
    local anchor = origin.entrance
    local point = app.Forever.mapPoint(origin.map, anchor.x, anchor.y)
    if not guideApproach(step, position, point) then return end
    step.label = step.direction and "Find tram entrance" or "Enter tram station"
    step.destination, step.worldPin = origin.district, point
    local travel = measured and (measured.travelMaximum or measured.maximum)
    local timing = measured and ("Allow " .. travel .. " seconds for your measured tram trip and the planning margin.")
        or "Wait and ride times are unknown."
    if measured and measured.ground then
        timing = "Allow " .. travel .. " seconds for the measured tram trip, final approach and planning margin."
    end
    if measured then
        timing = app.Planner.timingSummary(measured.ride) .. " From one city entrance to the opposite exit. " .. timing
    end
    step.reason = "Use the Deeprun Tram to " .. target.name
        .. ". Board at the platform and use the exit at the other station. " .. timing .. "\n\n" .. step.reason
    return true
end

local function guideTramInterior(step, snapshot)
    local city, position = tramCities[step.point.map], snapshot.deeprunTram
    if not city or not position then return end
    step.worldPin, step.destination = nil, city.name
    step.label = "Check tram platform"
    local reason = "Check the station before leaving the tram. Use the exit at the " .. city.name .. " platform."
    local distance, east, south, sameLevel = Routes.tramPlatform(position, city)
    if distance then
        if distance > 80 then
            step.label = "Ride tram"
            reason = "The Deeprun Tram leads to " .. city.name .. ". Leave through the portal at that station."
        elseif sameLevel then
            step.direction, step.bearing = bearing(distance, east, south)
            step.routeYards = distance
            step.label = step.direction and "Find exit portal" or "Use exit portal"
            reason = "This exit leads to " .. city.district .. " in " .. city.name .. "."
        end
    end
    if E.finite(snapshot.observedAt) then step.travelRecheckAt = snapshot.observedAt + 1 end
    step.reason = reason .. "\n\n" .. step.reason
    return true
end

-- A taxi destination is one player selection even if the ride crosses intermediate nodes.
-- When timing or budget blocks booking, keep the check at the departure instead of
-- substituting a longer crossing. A check never reserves a fare or confirms arrival.
local flightLabels = {
    ["unknown fare"] = "Fare unknown", ["unknown cash"] = "Balance unknown",
    ["insufficient cash"] = "Not enough gold", ["protected funds"] = "Gold reserved",
    ["over allowance"] = "Flight limit reached", unconfirmed = "Flight unavailable",
}

local function checkDirectFlight(state, snapshot, step, position, faction, protected)
    local link = position and Routes.flightCorridor(position.map, step.point.map, faction)
    if not (link and link.onward and link.fromID and link.toID) then return end
    if snapshot.taxiOpen then
        local offers = snapshot.taxi
        if not offers or offers.origin ~= link.fromID then return end
        for _, offer in ipairs(offers.nodes) do
            if offer.id == link.toID and offer.slot and offer.state == "reachable" then
                local obstacle = "unconfirmed"
                if snapshot.taxiSession and offers.bySlot and offers.bySlot[offer.slot] == offer
                    and offer.point and offer.point.map == step.point.map then
                    obstacle = app.Budget.reserveObstacle(state.flight, state.prefs, offer.fare,
                        E.value(snapshot, "cash"), protected)
                end
                step.flightBlocked, step.flightObstacle = true, obstacle
                step.label, step.destination = flightLabels[obstacle] or "Travel time unknown", offer.name
                step.worldPin = nil
                local reason = flightReasons[obstacle] and offer.name .. flightReasons[obstacle]
                    or obstacle and "The open flight map could not confirm a suitable flight within the current limits."
                    or "The flight is offered here. The ride and final walk have no confirmed duration."
                step.reason = reason .. "\n\n" .. step.reason
                return true
            end
        end
        return
    end
    local corridor = snapshot.flightCorridor
    local origin = corridor and corridor.origin
    if not origin or origin.id ~= link.fromID or corridor.landingID ~= link.toID
        or (corridor.landing and corridor.landing.undiscovered)
        or app.FlightNetwork.unavailable(snapshot, origin.id, link.toID) then return end
    local distance = Routes.distance(position, origin.point)
    if not distance or distance > Routes.flightMasterRange then return end
    local reason = "Check the flight to " .. corridor.destination .. " with this flight master."
    flightMasterCue(step, position, origin, origin.undiscovered and "Learn flight path" or "Check flight",
        reason .. "\n\n" .. step.reason, nil, true, corridor.landing and corridor.destination)
    if distance <= Routes.arrivalRange and not origin.undiscovered and not step.direction then
        step.destination = corridor.destination
    end
    return true
end

local function transportFallback(state, plan, snapshot, home, returnLabel, protected, timedHandIn)
    local step, prefs = plan.current, state.prefs
    local position, faction = E.value(snapshot, "position"), E.value(snapshot, "faction")
    local road = step.road
    local canUseUnmeasuredTravel = not prefs.sessionSeconds and not timedHandIn
    if road and canUseUnmeasuredTravel and guideApproach(step, position, road.point) then
        step.label = step.direction and (step.travelLabel or "Reach zone road") or "Follow zone road"
        step.destination = road.name
        step.reason = "Use this road to reach " .. road.toward .. ". Follow the road once you arrive at the approach.\n\n"
            .. step.reason
        return true
    end
    if canUseUnmeasuredTravel and guideTramEntrance(step, position, faction) then return true end
    local routes, connections, legCounts = Routes.transportsTo(step.point.map, faction)
    local area = app.Forever.name(app.Forever.read(GetSubZoneText))
    local localCrossing = crossingFrom(routes, position and position.map or snapshot.playerMap, position, legCounts, area)
    if localCrossing and step.journeyReturn and checkDirectFlight(state, snapshot, step, position, faction, protected) then
        return false
    end
    if localCrossing and not canUseUnmeasuredTravel then
        step.label, step.destination, step.worldPin = "Travel time unknown", localCrossing.fromStop, nil
        step.reason = "This route has no confirmed duration for the current deadline.\n"
            .. crossingDetails(localCrossing, step.point.map, faction, connections) .. "\n\n" .. step.reason
        return false
    end
    local localLegs = localCrossing and legCounts[localCrossing]
    local function canShorten(route)
        return not localLegs or (legCounts[route] and legCounts[route] + 1 < localLegs)
    end
    local canCheckFeeder = position and position.map ~= step.point.map and canUseUnmeasuredTravel
    if canCheckFeeder then
        local feeder = step.hyjalTravel and snapshot.taxi and app.Pack.hyjalAccess.everlook[faction]
        if feeder then
            for _, offer in ipairs(snapshot.taxi.nodes) do
                if offer.id == feeder and offer.point and offer.point.map == app.Pack.hyjalAccess.giver.map
                    and app.Forever.selectedTaxiOffer(snapshot, snapshot.taxiSession, offer.slot) == offer
                    and app.Budget.canReserve(state.flight, prefs, offer.fare, E.value(snapshot, "cash"), protected) then
                    reserveTaxi(state.flight, offer)
                    step.label, step.destination = "Take flight", offer.name
                    step.reason = "Take the offered flight to Everlook. From Winterspring, prepare to cross Darkwhisper Gorge. Travel time is unknown."
                    return true
                end
            end
        end
        local taxi, route = taxiToCrossing(snapshot, routes, faction, state.flight, prefs, protected, canShorten)
        if taxi then
            reserveTaxi(state.flight, taxi)
            step.label, step.destination = "Take flight", taxi.name
            step.reason = "This current flight goes to the departure zone and fits the fare allowance. Continue at "
                .. route.fromStop .. ". " .. crossingDetails(route, step.point.map, faction, connections) .. "\n\n" .. step.reason
            return true
        end
    end
    local corridor = snapshot.flightCorridor
    if localLegs and localLegs > 1 and not snapshot.taxiOpen then
        local direct = corridor and corridor.onward and corridor.origin
            and not (corridor.landing and corridor.landing.undiscovered == true)
            and not app.FlightNetwork.unavailable(snapshot, corridor.origin.id, corridor.landingID)
        local network = snapshot.networkFlight
        if direct or (network and (not network.crossing or canShorten(network.crossing))) then
            return flightVerification(state, step, position, snapshot, protected)
        end
    end
    if localCrossing then
        step.label, step.destination = crossingLabels[localCrossing.mode], localCrossing.fromStop
        step.reason = crossingDetails(localCrossing, step.point.map, faction, connections) .. "\n\n" .. step.reason
        local anchor = localCrossing.fromPoint
        local point = anchor and app.Forever.mapPoint(localCrossing.fromMap, anchor.x, anchor.y)
        step.worldPin = point
        if guideApproach(step, position, point) and step.direction then
            step.crossingMode, step.crossingTarget = localCrossing.mode:gsub("^%l", string.upper), localCrossing.toStop
            local stop = localCrossing.mode == "portal" and "portal" or "boarding area"
            step.reason = step.reason .. "\nThe straight-line bearing points toward the " .. stop .. "."
        end
        return true
    end
    if canCheckFeeder then
        local boundCrossing
        if home and home.bind == E.value(snapshot, "bind") and Routes.distance(home.point, home.point) == 0
            and not (prefs.saveHearth or plan.reserveHearth) and E.value(snapshot, "groupSize") == 0 then
            boundCrossing = crossingFrom(routes, home.point.map, home.point, legCounts, home.subzone)
        end
        if boundCrossing and returnLabel then
            step.label, step.destination = returnLabel, home.bind
            step.reason = "Your confirmed bind is in the departure zone. Continue at " .. boundCrossing.fromStop .. ". "
                .. crossingDetails(boundCrossing, step.point.map, faction, connections) .. "\n\n" .. step.reason
            return true
        end
        local hearth = boundCrossing and E.value(snapshot, "hearth")
        if hearth and hearth.recheckAt then
            plan.hearthRecheckAt = hearth.recheckAt
            flightVerification(state, step, position, snapshot, protected)
            step.reason = step.reason .. "\nYour bind is in the departure zone. The game must confirm when Hearthstone is ready."
            return true
        end
    end
    if not timedHandIn then
        local point = app.Forever.projectOutdoorPoint(position, step.point)
        local distance = Routes.distance(position, point)
        local range = math.min(step.localRange or Routes.serviceRange, Routes.serviceRange)
        if distance and distance <= range then
            step.localRange = range
            Routes.localGuidance(step, position, point)
            step.reason = (step.reason or "") .. "\n\nThe game locates the destination on your current outdoor map."
            if step.direction then step.reason = step.reason .. " Follow local paths using the straight-line bearing." end
            return true
        end
    end
    return flightVerification(state, step, position, snapshot, protected)
end

local function travelSeconds(estimate, distance)
    if estimate and estimate.count >= 2 and distance and (distance <= Routes.arrivalRange or estimate.ground) then
        return estimate.maximum
    end
end

local function includingApproach(estimate, ground, now, arrivalAllowance)
    if not (ground and estimate and estimate.count >= 2) then return estimate end
    local departureExpiry = ground.expiresAt - (arrivalAllowance or estimate.maximum)
    if departureExpiry <= now then return estimate end
    return {
        minimum = estimate.minimum + ground.minimum, maximum = estimate.maximum + ground.maximum,
        count = math.min(estimate.count, ground.count), ground = ground.maximum, groundExpiresAt = ground.expiresAt,
        expiresAt = math.min(estimate.expiresAt, departureExpiry),
    }
end

local function nearer(node, distance, other)
    return not other or distance < other.distance or (distance == other.distance and node.id < other.node.id)
end

-- Compare the same verified cash stop using each route's full time
-- allowance. Keep the lower fare when both rates are equal.
local function betterRate(gross, fare, seconds, otherFare, otherSeconds)
    local a, b = (gross - fare) * otherSeconds, (gross - otherFare) * seconds
    return a > b or (a == b and fare < otherFare)
end

local function preferFlight(offer, best, payout)
    if not best then return true end
    if payout and offer.node.fare ~= best.node.fare then
        return betterRate(payout, offer.node.fare, offer.seconds, best.node.fare, best.seconds)
    end
    if offer.seconds ~= best.seconds then return offer.seconds < best.seconds end
    if offer.node.fare ~= best.node.fare then return offer.node.fare < best.node.fare end
    return nearer(offer.node, offer.distance, best)
end

local function flightTravel(state, snapshot, point, budget, protected, limit, acceptLanding, questApproach, firstLegs,
        payout, hearthMinimum)
    local offers = snapshot.taxi
    if not offers or not offers.origin then return end
    local cash = E.value(snapshot, "cash")
    local function timingFor(node)
        local ground = questApproach and app.Timing.questApproachEstimate(state, snapshot, questApproach, node.point, node.id)
        local trip = app.Timing.flightEstimate(state, snapshot, offers.origin, node.id, node.point)
        local estimate = includingApproach(trip, ground, snapshot.serverTime)
        if not estimate or estimate.count < 2 then return estimate end
        return app.Timing.includeHandIn(state, snapshot, questApproach, estimate, node.point)
    end
    local best, nearest
    for _, node in ipairs(offers.nodes) do
        local distance = Routes.distance(node.point, point)
        if node.state == "reachable" and distance and (not acceptLanding or acceptLanding(node))
            and app.Budget.canReserve(budget, state.prefs, node.fare, cash, protected)
            and (not payout or node.fare < payout) then
            local direct = limit and limit > 0 and (distance <= Routes.arrivalRange or questApproach)
            local onward = firstLegs and distance <= Routes.flightMasterRange
            local closest = nearer(node, distance, nearest)
            if direct or onward or closest then
                local offer = { node = node, distance = distance }
                if closest then nearest = offer end
                if direct or onward then
                    offer.estimate = timingFor(node)
                    offer.seconds = travelSeconds(offer.estimate, distance)
                    -- A slower paid landing that overlaps a fitting free return
                    -- must not hide a clearly faster, better-paying flight.
                    if direct and offer.seconds and offer.seconds <= limit
                        and (not hearthMinimum or (offer.estimate.travelMaximum or offer.seconds) < hearthMinimum)
                        and preferFlight(offer, best, payout) then best = offer end
                    -- A slower first leg may be the only one that leaves enough for the return.
                    if onward and offer.estimate and offer.estimate.count >= 2 then
                        firstLegs[#firstLegs + 1] = offer
                    end
                end
            end
        end
    end
    if best then return best.node, best.estimate, best.seconds end
    if not nearest then return end
    local estimate = nearest.estimate or timingFor(nearest.node)
    return nearest.node, estimate, travelSeconds(estimate, nearest.distance)
end

local function returnEstimate(state, snapshot, position, home, step, forecast)
    local sameMap = home.point.map == position.map
    local origin = sameMap and Routes.oppositeFerryShore(position, home.point, E.value(snapshot, "faction"))
    if sameMap and not origin then return end
    local ground = step and app.Timing.questApproachEstimate(state, snapshot, step, home.point, nil, home.bind)
    local estimate = app.Timing.hearthEstimate(state, snapshot, home, nil, ground, origin and origin.stop or nil)
    estimate = includingApproach(estimate, ground, snapshot.serverTime)
    if estimate and estimate.count >= 2 then
        estimate = app.Timing.includeHandIn(state, snapshot, step, estimate, home.point, forecast)
    end
    return estimate
end

-- The candidate can lose before the selected route gets its own timer.
-- Only schedule a fresh comparison. No forecast enters the route graph.
local function returnWait(state, snapshot, hearth, distance, limit)
    if not (distance and hearth and hearth.present and hearth.usable and E.finite(hearth.recheckAt)
        and E.finite(snapshot.observedAt) and E.integer(snapshot.serverTime) and state.hearthSamples)
        or state.prefs.saveHearth or state.finish or state.pinned or (state.flight and state.flight.pending) then return end
    local wait = math.ceil(hearth.recheckAt - snapshot.observedAt)
    if wait > 0 and wait < limit then return wait end
end

local function watchReturn(state, snapshot, step, position, home, hearth, distance, limit)
    local wait = returnWait(state, snapshot, hearth, distance, limit)
    if not wait then return end
    local estimate = returnEstimate(state, snapshot, position, home, step, true)
    local seconds = travelSeconds(estimate, distance)
    if seconds and wait + seconds <= limit and snapshot.serverTime + wait < estimate.expiresAt then
        step.questRecheckAt = math.min(step.questRecheckAt or hearth.recheckAt, hearth.recheckAt)
    end
end

local function hearthTravel(state, snapshot, point, position, home, reserved, questApproach)
    local hearth = E.value(snapshot, "hearth")
    local recall = E.value(snapshot, "astralRecall")
    local label
    if hearth and hearth.ready then
        label = "Use Hearthstone"
    elseif recall and recall.ready then
        label = "Use Astral Recall"
    end
    local distance = home and home.bind == E.value(snapshot, "bind") and Routes.distance(home.point, point)
    local available = label and distance and position and not state.prefs.saveHearth
    local estimate = available and not reserved and label == "Use Hearthstone"
        and returnEstimate(state, snapshot, position, home, questApproach)
    return hearth, label, distance, available, estimate
end

local function tramTravel(state, snapshot, point, position, questApproach)
    if not position or snapshot.deeprunTram or E.value(snapshot, "faction") ~= "Alliance"
        or E.value(snapshot, "groupSize") ~= 0 or position.map == point.map or not tramCities[point.map]
        or not Routes.tramEntrance(position, Routes.arrivalRange) then return end
    local ride, landing, spread = app.Timing.tramEstimate(state, snapshot, position.map, point.map)
    local allowance = app.Timing.segmentAllowance(ride, snapshot.serverTime, true)
    if not allowance or not landing then return end
    local distance = Routes.distance(landing, point)
    if not distance then return end
    local ground = questApproach and app.Timing.questApproachEstimate(state, snapshot, questApproach, landing, nil, nil, position.map)
    local timing = includingApproach(ride, ground, snapshot.serverTime, allowance)
    if distance + spread > Routes.arrivalRange and not timing.ground then return end
    local travel = { tram = position.map, point = landing, ride = ride,
        minimum = timing.minimum, measuredMaximum = timing.maximum, maximum = allowance + (timing.ground or 0),
        ground = timing.ground, groundExpiresAt = timing.groundExpiresAt, expiresAt = timing.expiresAt }
    return app.Timing.includeHandIn(state, snapshot, questApproach, travel, landing)
end

function Routes.canReachHyjal(state, snapshot, step, home)
    local limit, unknown = app.State.sessionRemaining(state, snapshot.serverTime)
    if unknown or limit == 0 or not step.point then return false end
    local budget = app.Budget.preview(state, step.flightIntent, snapshot, 0)
    local taxi, _, flightSeconds = flightTravel(state, snapshot, step.point, budget, 0, limit)
    if taxi and (not limit or (flightSeconds and flightSeconds < limit)) then return true end
    local _, _, distance, available, estimate = hearthTravel(state, snapshot, step.point, E.value(snapshot, "position"), home)
    local seconds = travelSeconds(estimate, distance)
    return available and (not limit or (seconds and seconds < limit))
end

local function giverTravelChoice(state, snapshot, step, home, budget, protected, mode, remote)
    local remaining, unknownTime = app.State.sessionRemaining(state, snapshot.serverTime)
    if unknownTime or remaining == 0 or state.finish or (state.flight and state.flight.pending) then return end
    local farming = step.farmTravel ~= nil
    local range = farming and step.farmApproachRange or Routes.serviceRange
    local workTime = farming and app.FarmTravel.minimumWorkTime or 0
    local function fits(point, distance, estimate, landing, bind, forecast)
        if not distance or distance > range then return end
        if not remaining then return true end
        local seconds = travelSeconds(estimate, distance)
        local approach
        if not seconds and farming and estimate and estimate.count >= 2 then
            approach = app.FarmTravel.approachEstimate(state, snapshot, step.farmTravel.site, point, landing, bind)
            if approach then seconds = estimate.maximum + approach.maximum end
        end
        if seconds and farming and snapshot.autoFarmBaseline and not forecast then
            app.Economy.watchFarmExpiry(snapshot, estimate)
            app.Economy.watchFarmExpiry(snapshot, approach)
        end
        if seconds and seconds + workTime < remaining then return true, seconds, approach end
    end
    local position = E.value(snapshot, "position")
    if mode ~= "taxi" and home and (home.origin == "client" or home.origin == "arrival") then
        local hearth, label, distance, available, estimate = hearthTravel(state, snapshot, step.point, position, home, false)
        if available and (not farming or label == "Use Hearthstone") then
            local usable, seconds, approach = fits(home.point, distance, estimate, nil, home.bind)
            if usable then return label, nil, seconds, estimate, approach end
        elseif farming and remaining and position and distance and distance <= range then
            -- A paid flight or local farm can win now. Only wake the planner if
            -- the measured return will still leave time to gather at this site.
            local wait = returnWait(state, snapshot, hearth, distance, remaining - workTime)
            if wait then
                local projected = returnEstimate(state, snapshot, position, home, nil, true)
                local _, seconds, approach = fits(home.point, distance, projected, nil, home.bind, true)
                local window = remaining - wait
                local expiry = step.farmTravel.evidenceUntil or math.huge
                if remote then
                    local here = snapshot.autoFarmBaseline
                    window = math.min(window, here.seconds, math.floor(remote.shortest))
                    expiry = math.min(expiry, here.expiresAt, remote.expiresAt)
                end
                if seconds and seconds + workTime < window and snapshot.serverTime + wait <
                    math.min(expiry, projected.expiresAt, approach and approach.expiresAt or math.huge) then
                    snapshot.farmComparisonRecheck = math.min(snapshot.farmComparisonRecheck or math.huge, hearth.recheckAt)
                end
            end
        end
    end
    if mode == "hearth" then return end
    local taxi = snapshot.taxiOpen and snapshot.taxi
    if not taxi or not taxi.origin then return end
    local landing
    for _, offer in ipairs(taxi.nodes) do
        if offer.id == step.giverFlightNode then
            if landing then return end
            landing = offer
        end
    end
    if not landing or not landing.slot or app.Forever.selectedTaxiOffer(snapshot, snapshot.taxiSession, landing.slot) ~= landing
        or not app.Budget.canReserve(budget, state.prefs, landing.fare, E.value(snapshot, "cash"), protected) then return end
    local estimate = remaining and app.Timing.flightEstimate(state, snapshot, taxi.origin, landing.id, landing.point)
    local usable, seconds, approach = fits(landing.point, Routes.distance(landing.point, step.point), estimate, landing.id)
    if usable then return "Take flight", landing, seconds, estimate, approach end
end

function Routes.serviceTravelOption(state, snapshot, step, home, mode, remote)
    local budget = app.Budget.preview(state, step.flightIntent, snapshot, 0)
    return giverTravelChoice(state, snapshot, step, home, budget, 0, mode, remote)
end

function Routes.canReachGiver(state, snapshot, step, home)
    return Routes.serviceTravelOption(state, snapshot, step, home) ~= nil
end

local function guideGiverTravel(state, plan, snapshot, home, budget, protected)
    local step = plan.current
    local label, taxi, seconds, estimate, approach = giverTravelChoice(state, snapshot, step, home, budget, protected,
        step.farmTravelMode)
    if not label then
        step.label = step.farmTravel and "Check farm route" or "Check PvP route"
        step.reason = step.reason .. "\nCheck the current flight or bind before leaving."
        return true
    end
    step.label, step.destination = label, taxi and taxi.name or home.bind
    if taxi then
        reserveTaxi(budget, taxi)
        if step.farmTravel and step.farmTravel.autoDeadline then
            budget.reservation.farmIntent = step.farmTravel.intent
            budget.reservation.farmSite = step.farmTravel.site
        end
    end
    if step.farmTravel then
        step.reason = (taxi and ("The offered fare is " .. taxi.fare .. " copper and fits the current allowance. ")
            or "Your ready Hearthstone returns to a confirmed nearby bind. ") .. step.reason
    else
        step.reason = (taxi and "The current Gadgetzan flight fits your fare allowance. "
            or "Your usable return leads to a confirmed bind near Wizzik. ") .. step.reason
    end
    if seconds then
        if approach then
            step.reason = step.reason .. " Recent trips suggest allowing " .. seconds .. " seconds to reach the farm, including "
                .. approach.maximum .. " seconds for the measured ground approach."
        else
            step.reason = step.reason .. " Your longest recent trip took " .. seconds .. " seconds to a nearby landing."
        end
        local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
        if plan.sessionRecheckAt then
            local workTime = step.farmTravel and app.FarmTravel.minimumWorkTime or 0
            local expiresAt = approach and math.min(estimate.expiresAt, approach.expiresAt) or estimate.expiresAt
            local recheck = math.min(remaining - seconds - workTime, expiresAt - snapshot.serverTime)
            plan.sessionRecheckAt = math.min(plan.sessionRecheckAt, snapshot.observedAt + recheck)
        end
    else
        step.reason = step.reason .. " Travel time is unknown."
    end
end

-- Compare the same legs in the planner and the cue. Overlapping ranges favor
-- the free return, unless a committed itinerary requires a different leg.
local function travelEdges(taxi, flightEstimate, flightSeconds, canReturn, hearthEstimate, hearthSeconds,
        tram, cap, chosen, secondLimit, payout)
    local clearlyFasterFlight = hearthSeconds and flightSeconds
        and (flightEstimate.travelMaximum or flightSeconds) < hearthEstimate.minimum
    local preferFree = cap and hearthSeconds and hearthSeconds <= cap and not clearlyFasterFlight
    if payout and not chosen and cap and taxi and taxi.fare > 0 and flightSeconds and flightSeconds <= cap then
        local function worthWaiting(seconds)
            return seconds and seconds <= cap and betterRate(payout, 0, seconds, taxi.fare, flightSeconds)
        end
        preferFree = preferFree or (canReturn and worthWaiting(hearthSeconds)) or (tram and worthWaiting(tram.maximum))
    end
    local edges = {}
    if taxi and (chosen == "taxi" or (not chosen and not preferFree)) then
        edges[#edges + 1] = { from = "here", to = "goal", available = true, mode = "taxi", fare = taxi.fare,
            landing = taxi.id, seconds = (cap or secondLimit or clearlyFasterFlight) and flightSeconds or nil }
    end
    if canReturn then
        edges[#edges + 1] = { from = "here", to = "goal", available = true, mode = "hearth", fare = 0,
            seconds = (cap or secondLimit or clearlyFasterFlight) and hearthSeconds or nil }
    end
    if tram then edges[#edges + 1] = { from = "here", to = "goal", available = true, mode = "tram", fare = 0, seconds = tram.maximum } end
    return edges, clearlyFasterFlight
end

function Routes.measuredApproach(state, snapshot, step, position, home, limit, payout)
    if limit <= 0 then return end
    local acceptLanding
    if step.point.map == position.map then
        local target, origin = ferryCrossing(position, step.point, E.value(snapshot, "faction"))
        if not origin then return end
        acceptLanding = function(node) return Routes.ferryShore(node.point) == target end
        if home and Routes.ferryShore(home.point) ~= target then home = nil end
    end
    local hearth, _, distance, canReturn, hearthEstimate = hearthTravel(state, snapshot, step.point, position, home, false, step)
    if not payout then watchReturn(state, snapshot, step, position, home, hearth, distance, limit) end
    local hearthSeconds = travelSeconds(hearthEstimate, distance)
    local taxi, flightEstimate, flightSeconds
    if snapshot.taxi then
        local protected = (step.costs and step.costs.cash or 0) + (step.destinationCash or 0)
        local budget = app.Budget.preview(state, step.flightIntent, snapshot, protected)
        taxi, flightEstimate, flightSeconds = flightTravel(state, snapshot, step.point, budget, protected, limit,
            acceptLanding, step, nil, payout,
            payout and hearthSeconds and hearthSeconds <= limit and hearthEstimate.minimum)
    end
    local tram = tramTravel(state, snapshot, step.point, position, step)
    if not (hearthSeconds or flightSeconds or tram) then return end
    local edges = travelEdges(taxi, flightEstimate, flightSeconds, canReturn, hearthEstimate, hearthSeconds, tram, limit, nil, nil, payout)
    local route = Routes.find(edges, "here", "goal", {
        cash = E.value(snapshot, "cash"), saveHearth = state.prefs.saveHearth, seconds = limit,
    })
    if route then
        local mode = route.edges[1].mode
        return mode == "tram" and tram or (mode == "hearth" and hearthEstimate or flightEstimate), route.edges[1]
    end
end

function Routes.resetLimit(step)
    if step.phase == "turnIn" and step.resetIn then return step.resetIn - 1 end
end

local function earlier(first, second)
    if first and second then return math.min(first, second) end
    return first or second
end

local function gatheringTravelFits(remaining, estimate)
    return not remaining or (estimate and estimate.count >= 2 and estimate.maximum < remaining)
end

local function gatheringTravelReason(travel, area)
    return travel.reason .. " Look for " .. (area.target or travel.target) .. " in " .. area.zone
        .. " after arrival. Time to find resources and gain skill is unknown."
end

local function describeGatheringTiming(plan, snapshot, remaining, estimate)
    if not (remaining and estimate) then return end
    plan.current.reason = plan.current.reason .. " Your longest recent matching trip took " .. estimate.maximum .. " seconds."
    if not plan.sessionRecheckAt then return end
    local untilChange = math.min(remaining - estimate.maximum, estimate.expiresAt - snapshot.serverTime)
    plan.sessionRecheckAt = earlier(plan.sessionRecheckAt, snapshot.observedAt + untilChange)
end

local function guideGatheringTravel(state, plan, snapshot, home, protected)
    local step = plan.current
    local travel = step.gatheringTravel
    local remaining, unknown = app.State.sessionRemaining(state, snapshot.serverTime)
    local position = E.value(snapshot, "position")
    if not position or not E.integer(E.value(snapshot, "gameMode")) or unknown or remaining == 0
        or state.finish or (state.flight and state.flight.pending) then return end

    local destinations = {}
    for _, area in ipairs(travel.areas) do destinations[area.map] = area end
    local bindArea = home and home.point and destinations[home.point.map]
    if bindArea and (home.origin == "client" or home.origin == "arrival") and E.value(snapshot, "groupSize") == 0 then
        local _, label, _, available, estimate = hearthTravel(state, snapshot, home.point, position, home, plan.reserveHearth)
        if available and not plan.reserveHearth and label == "Use Hearthstone" and gatheringTravelFits(remaining, estimate) then
            step.label, step.destination = label, home.bind
            step.reason = "Your ready Hearthstone returns to a confirmed bind. " .. gatheringTravelReason(travel, bindArea)
            describeGatheringTiming(plan, snapshot, remaining, estimate)
            return
        end
    end

    local F = app.Forever
    local budget = app.Budget.preview(state, step.key, snapshot, protected)
    local cash = E.value(snapshot, "cash")
    local function fareFits(fare)
        return app.Budget.canReserve(budget, state.prefs, fare, cash, protected)
    end
    if snapshot.taxiOpen then
        local taxi = snapshot.taxi
        if not (taxi and taxi.origin) then return end
        for _, area in ipairs(travel.areas) do F.captureDirectFlightOffers(snapshot, area.map) end
        local best, timing
        for _, offer in ipairs(taxi.nodes) do
            if offer.point and destinations[offer.point.map] and offer.slot
                and F.selectedTaxiOffer(snapshot, snapshot.taxiSession, offer.slot) == offer
                and not app.FlightNetwork.unavailable(snapshot, taxi.origin, offer.id)
                and F.matchesZoneLanding(snapshot, offer)
                and fareFits(offer.fare) then
                local estimate = remaining and app.Timing.flightEstimate(state, snapshot, taxi.origin, offer.id, offer.point)
                if gatheringTravelFits(remaining, estimate)
                    and (not best or offer.fare < best.fare or (offer.fare == best.fare and offer.id < best.id)) then
                    best, timing = offer, estimate
                end
            end
        end
        if best then
            reserveTaxi(app.Budget.open(state, step.key, snapshot, protected), best)
            step.label, step.destination = "Take flight", best.name
            step.reason = "The current " .. best.fare .. " copper fare fits your travel allowance. "
                .. gatheringTravelReason(travel, destinations[best.point.map])
            describeGatheringTiming(plan, snapshot, remaining, timing)
        end
    elseif not remaining then
        local route, area = F.zoneFlightApproach(snapshot, travel.areas, fareFits)
        if not route then return end
        flightMasterCue(step, position, route.origin, route.origin.undiscovered and "Learn flight path" or "Check flight",
            "Check the current connection and fare to " .. route.landing.name .. ". " .. gatheringTravelReason(travel, area),
            route.limit, true, route.landing.name)
    end
end

local function timingDetails(estimate, seconds, cap, singular, plural)
    if not estimate then return "" end
    local count, minimum, maximum = estimate.count, estimate.minimum, estimate.travelMaximum or estimate.maximum
    local line
    if estimate.ground then
        line = "\nThe measured " .. singular .. " and final approach took up to " .. maximum
            .. " seconds in total." .. (estimate.travelMaximum and "" or " Allow time to interact.")
    elseif count == 1 then
        line = "\nYour last matching " .. singular .. " took about " .. maximum .. " seconds."
    else
        local duration = minimum == maximum and tostring(maximum) or (minimum .. "–" .. maximum)
        line = "\nYour " .. count .. " recent matching " .. plural .. " took " .. duration .. " seconds."
    end
    if estimate.travelMaximum and cap and seconds and seconds > cap then
        return line .. " The measured travel and hand-in exceed your time limit."
    end
    if cap and not seconds then
        return line .. " The observations do not establish travel time to this destination."
    elseif cap and seconds > cap then
        return line .. " The high end exceeds your time limit."
    end
    return line
end

function Routes.guidance(state, plan, snapshot, home)
    if not state then return end
    local step = plan.current
    if step and step.conversationHandIn then return end
    local budget = state.flight
    if budget then budget.reservation = nil end
    if not step then
        if plan.status and plan.status.label == "Waiting" and E.value(snapshot, "flying") == true then
            local trip = budget and budget.pending
            plan.status.label = "In transit"
            plan.status.reason = "You are on a flight. WhatNow will check your quests and position again after landing."
            -- An unresolved payment can outlive its flight.
            plan.status.destination = trip and trip.departed and not trip.arrived and trip.name or nil
        end
        return
    end
    step.approachPoint, step.approachLimit, step.direction, step.bearing = nil, nil, nil, nil
    step.approachAction, step.routeYards, step.flightObstacle, step.noTransport = nil, nil, nil, nil
    step.handInRide, step.pickupRide, step.attunementApproach = nil, nil, nil
    if step.mapMarker then
        Routes.localGuidance(step, E.value(snapshot, "position"), step.mapMarker)
        return
    end
    if step.npcApproach then
        guideApproach(step, E.value(snapshot, "position"), step.npcApproach)
        return
    end
    local protected = (plan.reservations.cash or 0) + (step.destinationCash or 0)
    if step.gatheringTravel then return guideGatheringTravel(state, plan, snapshot, home, protected) end
    if step.fallback and step.phase == "verify" and not step.point then return end
    budget = app.Budget.open(state, plan.budgetIntent or step.flightIntent, snapshot, protected)
    if not step.point or step.interacting then return end
    if guideTramInterior(step, snapshot) then return end
    if step.indoor then
        Routes.localGuidance(step, step.indoor.position)
        return
    end
    local position = E.value(snapshot, "position")
    if step.weeklyCompass then
        Routes.localGuidance(step, step.weeklyCompass)
        return
    end
    local ferryTarget, ferryOrigin = ferryCrossing(position, step.point, E.value(snapshot, "faction"))
    local access = moteAccess(step, snapshot, position)
    if not ferryTarget and not access and Routes.localGuidance(step, position) then
        if step.journeyReturn then step.worldPin = step.point end
        return
    end
    if step.giverFlightNode then return guideGiverTravel(state, plan, snapshot, home, budget, protected) end

    local teleport = snapshot.mageTeleport or snapshot.druidTeleport
    local stop = teleport and (teleport.destination or teleport.city)
    if teleport and teleport.casting then
        step.label, step.destination = "Teleporting", stop.name
        step.reason = stop.spellName .. " is underway. The next leg will use your observed position."
        return
    end

    local prefs = state.prefs
    local cash = E.value(snapshot, "cash")
    local sessionLimit, unknownLimit = app.State.sessionRemaining(state, snapshot.serverTime)
    -- The quest reset bounds arrival. The play window also reserves time for the return.
    local outboundLimit = sessionLimit and sessionLimit - (plan.returnSeconds or 0)
    local resetLimit = Routes.resetLimit(step)
    local handInLimit = earlier(plan.handInTravelLimit, resetLimit)
    if sessionLimit and step.readyForTiming and step.timingKind and not state.finish then
        handInLimit = earlier(handInLimit, sessionLimit - 1)
    end
    if plan.flightFinish and not plan.itinerary and snapshot.taxi and not (unknownLimit or access) then
        local flights = app.Itinerary.returnFlights(state, snapshot, step.point, plan.flightFinish.finish)
        if #flights > 0 then
            plan.itinerary = plan.flightFinish
            plan.itinerary.returnFlights = flights
        end
    end
    local secondLimit = plan.itinerary and plan.itinerary.secondResetLimit
    local firstLimit = earlier(handInLimit, plan.pickupTravelLimit)
    local cap = earlier(outboundLimit, firstLimit)
    local approachAllowed = not plan.itinerary or plan.itinerary.returnFlights
    local questApproach = cap and approachAllowed and (step.phase == "turnIn" or step.measurePickupApproach) and step or nil
    local acceptLanding, returnHome = nil, home
    local giver = app.Pack.pvpJourney.giver
    if step.journeyReturn and step.point.map == giver.map then
        local landing = giver.flightNodes[E.value(snapshot, "faction")]
        acceptLanding = function(node) return node.id == landing end
    end
    if ferryTarget then
        plan.ferryOrigin = ferryOrigin
        acceptLanding = function(node) return Routes.ferryShore(node.point) == ferryTarget end
        if home and Routes.ferryShore(home.point) ~= ferryTarget then home = nil end
    end
    local directHome = home
    if access and home and not atMoteSite(access, home.point, home.subzone) then directHome = nil end
    local hearth, returnLabel, atHomeGoal, possibleReturn, hearthEstimate =
        hearthTravel(state, snapshot, step.point, position, directHome, plan.reserveHearth and not plan.itinerary, questApproach)
    local taxi, flightEstimate, flightSeconds
    local firstLegs = plan.itinerary and not unknownLimit and {}
    local payout = plan.delivery and plan.delivery.gross
    if not access then
        local freeSeconds = payout and cap and not plan.reserveHearth and travelSeconds(hearthEstimate, atHomeGoal)
        taxi, flightEstimate, flightSeconds =
            flightTravel(state, snapshot, step.point, budget, protected, cap, acceptLanding, questApproach, firstLegs,
                payout, freeSeconds and freeSeconds <= cap and hearthEstimate.minimum)
    end
    local chosen
    if firstLegs then
        local offer
        chosen, offer = app.Itinerary.choose(state, plan, snapshot, returnHome, firstLegs, hearthEstimate, {
            budget = budget, prefs = prefs, cash = cash, protected = protected, cap = sessionLimit,
            firstResetLimit = firstLimit, secondResetLimit = secondLimit,
        })
        if chosen then cap = earlier(sessionLimit, firstLimit) end
        if offer then taxi, flightEstimate, flightSeconds = offer.node, offer.estimate, offer.seconds end
    end
    local needsReturn = sessionLimit and plan.finishTravelPending and plan.returnSeconds == nil
    local lacksReturnTime = not chosen and (needsReturn or secondLimit)
    local returnMissesLimit = not chosen and outboundLimit and plan.returnReadyIn and plan.returnReadyIn > outboundLimit
    local canReturn = possibleReturn and (chosen == "hearth" or (not chosen and not plan.reserveHearth))
    hearthEstimate = canReturn and hearthEstimate
    local hearthSeconds = travelSeconds(hearthEstimate, atHomeGoal)
    local tram = cap and not (plan.itinerary or plan.finishTravelPending or access or ferryTarget)
        and tramTravel(state, snapshot, step.point, position, questApproach)
    local edges, clearlyFasterFlight = travelEdges(taxi, flightEstimate, flightSeconds, canReturn, hearthEstimate,
        hearthSeconds, tram, cap, chosen, secondLimit, payout)
    local mage = app.Pack.mageTeleports
    local rune = app.Professions.resource(mage.reagent)
    local reservedRunes = plan.reservations[rune] or 0
    if not chosen and teleport and (not teleport.runes or teleport.runes >= reservedRunes + mage.reagentCount) then
        edges[#edges + 1] = { from = "here", to = "goal", available = true, mode = "teleport", fare = 0 }
    end
    local route = not (unknownLimit or lacksReturnTime or returnMissesLimit) and Routes.find(edges, "here", "goal", {
        cash = cash, saveHearth = prefs.saveHearth, seconds = cap,
    })
    if route and route.seconds and E.finite(snapshot.observedAt) then
        local now = snapshot.observedAt
        local mode = route.edges[1].mode
        local byHearth = mode == "hearth"
        local timing = mode == "tram" and tram or (byHearth and hearthEstimate or flightEstimate)
        if timing and timing.travelMaximum then
            plan.selectionNote = "Allow " .. timing.maximum .. " seconds for the measured travel and hand-in."
            plan.priorityNote = app.Planner.handInResetNote(step)
        end
        if sessionLimit and timing and step.attunement and step.phase == "pickup" then step.attunementApproach = timing end
        if timing and ((timing.ground and step.phase == "turnIn") or (sessionLimit and step.measurePickupApproach)) then
            local ride = mode == "tram" and { point = tram.point, tram = tram.tram }
                or (byHearth and { point = home.point, bind = home.bind } or { point = taxi.point, landing = taxi.id })
            ride.ground, ride.expiresAt = timing.ground or 0, timing.groundExpiresAt
            if step.phase == "turnIn" then
                step.handInRide = ride
            else
                ride.goal, ride.content = prefs.goal, prefs.content
                ride.timedWork = plan.pickupTravelLimit ~= nil
                step.pickupRide = ride
            end
        end
        local required = plan.itinerarySeconds or (route.seconds + (plan.returnSeconds or 0))
        if sessionLimit and required > 1 then
            plan.sessionRecheckAt = earlier(plan.sessionRecheckAt, now + sessionLimit - required + 1)
        end
        if handInLimit then
            plan.sessionRecheckAt = earlier(plan.sessionRecheckAt, now + handInLimit - route.seconds + 1)
        end
        if secondLimit and plan.itinerarySecondSeconds then
            plan.sessionRecheckAt = earlier(plan.sessionRecheckAt, now + secondLimit - plan.itinerarySecondSeconds + 1)
        end
    end
    local unconfirmed
    local battlemasterReason = step.battlemasterTravel and step.reason
    if route and route.edges[1].mode == "hearth" then
        step.label, step.destination = returnLabel, home.bind
        step.reason = "Your observed bind is in the destination map. This is an available return option."
        if chosen then step.reason = step.reason .. " The measured itinerary can start with this return." end
    elseif route and route.edges[1].mode == "teleport" then
        step.label, step.destination = "Use Teleport", stop.name
        step.reason = stop.spellName .. " is ready. Travel time is unknown."
        if teleport.runes then
            step.reason = step.reason .. " This spell uses one carried Rune of Teleportation."
            plan.reservations[rune] = reservedRunes + mage.reagentCount
        end
        if prefs.saveHearth then step.reason = step.reason .. " Your Hearthstone is reserved for later." end
    elseif route and route.edges[1].mode == "tram" then
        guideTramEntrance(step, position, E.value(snapshot, "faction"), tram)
    elseif route and taxi then
        step.label, step.destination = "Take flight", taxi.name
        step.reason = "This flight is offered here and fits the remaining fare allowance."
        if step.resale and step.resale.offered == taxi.fare then plan.resale = step.resale end
        if chosen and plan.itinerary.second then
            step.reason = step.reason .. " This keeps Hearthstone available for later."
        end
        if clearlyFasterFlight then
            step.reason = step.reason .. " Your matching flights took less time than your Hearthstone trips."
        elseif not flightEstimate then
            step.reason = step.reason .. " Travel time is unknown."
        end
        if not chosen and plan.returnReadyIn and flightSeconds then
            local total = math.max(flightSeconds, plan.returnReadyIn) + plan.returnSeconds
            local outbound = flightEstimate.ground and "flight and final approach" or "flight"
            plan.finishNote = plan.finishNote .. "\nAllow about " .. total .. " seconds for the " .. outbound
                .. ", any wait and the return."
            if plan.returnReadyIn > 0 and flightEstimate.minimum >= plan.returnReadyIn then
                plan.finishNote = plan.finishNote .. " Hearthstone is expected to be ready after the " .. outbound .. "."
            end
        end
        reserveTaxi(budget, taxi)
        -- An unbooked delivery can change value while the flight map is open.
        if step.phase == "turnIn" and step.goal == "quests" and step.ordinaryQuest
            and step.oneTimeQuest and (plan.delivery or budget.intent == step.key) then
            budget.reservation.deliveryIntent = step.key
        end
    else
        local timedHandIn = handInLimit ~= nil or secondLimit ~= nil
        local returnReason = step.journeyReturn and step.travelLabel == "Return to Wizzik" and step.reason
        local checkAvailable
        if ferryTarget then
            checkAvailable = guideFerry(step, position, ferryTarget, ferryOrigin, prefs.sessionSeconds ~= nil or timedHandIn,
                snapshot.observedAt)
        elseif access then
            checkAvailable = guideMoteTravel(state, plan, snapshot, position, access, protected, prefs.sessionSeconds ~= nil or timedHandIn)
        end
        if checkAvailable == nil and not (unknownLimit or lacksReturnTime or returnMissesLimit)
            and app.Planner.weeklyReturn(plan, snapshot, state, cap) then
            checkAvailable, timedHandIn = true, false
        elseif checkAvailable == nil then
            checkAvailable = transportFallback(state, plan, snapshot, home, returnLabel, protected, timedHandIn)
        end
        if returnReason and step.label == "No confirmed route" then
            -- Keep the destination in Details, but do not issue a travel
            -- instruction before a usable leg to the quest giver exists.
            if not step.reason:find(returnReason, 1, true) then step.reason = returnReason .. "\n\n" .. step.reason end
            step.worldPin = step.point
        end
        unconfirmed = timedHandIn or not checkAvailable
    end
    if route and plan.delivery then plan.delivery.fare = route.edges[1].fare end
    if route and battlemasterReason then step.reason = step.reason .. "\n\n" .. battlemasterReason end
    if flightEstimate or hearthEstimate or tram then
        local expiresAt = earlier(earlier(flightEstimate and flightEstimate.expiresAt, hearthEstimate and hearthEstimate.expiresAt),
            tram and tram.expiresAt)
        plan.travelEvidenceExpiresAt = earlier(plan.travelEvidenceExpiresAt, expiresAt)
    end
    if flightEstimate or hearthEstimate then
        step.reason = step.reason .. timingDetails(flightEstimate, flightSeconds, cap, "flight", "flights")
            .. timingDetails(hearthEstimate, hearthSeconds, cap, "Hearthstone trip", "Hearthstone trips")
        if (flightEstimate and (flightEstimate.ground or flightEstimate.travelMaximum))
            or (hearthEstimate and (hearthEstimate.ground or hearthEstimate.travelMaximum)) then
            step.reason = step.reason .. "\nTravel conditions can change."
        else
            step.reason = step.reason .. "\nTravel conditions can change. Time beyond the landing is unknown."
        end
    end
    if returnMissesLimit then
        step.reason = step.reason .. "\nThe measured Hearthstone return and its cooldown exceed your travel limit."
    end
    local waitingForReturn = (not prefs.sessionSeconds and not returnLabel) or (step.finish and not route)
    if position and atHomeGoal and waitingForReturn and not (prefs.saveHearth or plan.reserveHearth)
        and hearth and hearth.recheckAt then
        plan.hearthRecheckAt = hearth.recheckAt
        step.reason = step.reason .. "\n\nYour Hearthstone is on cooldown. The game must confirm when it can be used."
    end
    return unconfirmed
end
