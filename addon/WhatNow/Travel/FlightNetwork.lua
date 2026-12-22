local _, app = ...
local Network = {}
app.FlightNetwork = Network

local E, Routes = app.Evidence, app.Routes
local byID, continents = {}, {}
for _, node in ipairs(app.Pack.flightNetwork.nodes) do byID[node.id] = node end
for _, continent in ipairs(app.Pack.flightNetwork.continents) do continents[continent.world] = continent.map end

local function eligibleStop(id, faction)
    local node = byID[id]
    if node and (node.faction == faction or node.faction == "Neutral") then return node end
end

function Network.masterApproach(node)
    local stop = byID[node.id]
    local point = node.point
    if not (stop and point and stop.faction == node.side and stop.master.map == point.map) then return end
    local master = stop.master
    local destination = app.Forever.mapPoint(master.map, master.x, master.y, master.npc)
    -- The map icon and the NPC can stand a few yards apart.
    local distance = Routes.distance(point, destination)
    if distance and distance <= 15 then return destination, master.name end
end

function Network.continentMap(origins, faction)
    local world
    for _, origin in ipairs(origins) do
        local stop = eligibleStop(origin.id, faction)
        if stop then
            if world and world ~= stop.world then return end
            world = stop.world
        end
    end
    return continents[world]
end

-- Price only closed-map approaches for this plan. The scoped observations stay
-- intact so a changed reserve or a fresh offer can immediately restore a route.
function Network.priceApproaches(state, plan, snapshot)
    local step = plan.current
    if snapshot.taxiOpen or not snapshot.flightChecks or not step.point or step.gatheringTravel then return end
    local protected = (plan.reservations.cash or 0) + (step.destinationCash or 0)
    snapshot.approachBudget = {
        ledger = app.Budget.preview(state, plan.budgetIntent or step.flightIntent, snapshot, protected),
        prefs = state.prefs, protected = protected,
    }
end

function Network.unavailable(snapshot, origin, destination, fareFits)
    local check = snapshot.flightChecks and snapshot.flightChecks[origin]
    local status = check and check.states[destination]
    if status == "unreachable" or status == "ambiguous" then return true end
    local fare = check and check.fares[destination]
    if not fare then return false end
    if fareFits then return not fareFits(fare) end
    local budget = snapshot.approachBudget
    if not budget then return false end
    local reason = app.Budget.reserveObstacle(budget.ledger, budget.prefs, fare, E.value(snapshot, "cash"), budget.protected)
    return reason == "insufficient cash" or reason == "protected funds" or reason == "over allowance"
end

local function indexedNodes(list)
    local nodes = {}
    for _, node in ipairs(list) do
        if node.id then nodes[node.id] = nodes[node.id] == nil and node or false end
    end
    return nodes
end

local function mergeDiscovery(discovery, nodes)
    for id, node in pairs(nodes) do
        local observed
        if node == false then observed = "conflict"
        elseif node.undiscovered == false then observed = "learned"
        elseif node.undiscovered == true then observed = "locked" end
        if observed then
            local prior = discovery[id]
            discovery[id] = (prior and prior ~= observed) and "conflict" or observed
        end
    end
end

local function distances(origin, faction, discovery, allowUnknown)
    local visited, queue = { [origin] = 0 }, { origin }
    local index = 1
    while queue[index] do
        local current = queue[index]
        index = index + 1
        for _, id in ipairs(byID[current].outbound) do
            local seen = discovery[id]
            if visited[id] == nil and eligibleStop(id, faction) and (seen == "learned" or (allowUnknown and seen == nil)) then
                queue[#queue + 1] = id
                visited[id] = visited[current] + 1
            end
        end
    end
    return visited
end

function Network.preferred(choice, best)
    if not best then return true end
    if choice.priority ~= best.priority then return choice.priority > best.priority end
    if choice.walk ~= best.walk then return choice.walk < best.walk end
    if choice.segments ~= best.segments then return choice.segments < best.segments end
    if choice.origin.id ~= best.origin.id then return choice.origin.id < best.origin.id end
    return choice.landing.id < best.landing.id
end

function Network.approach(snapshot, goal, origins, landings, transit, nearbyOnly, landingID, fareFits)
    local position, faction = E.value(snapshot, "position"), E.value(snapshot, "faction")
    if not position or (faction ~= "Alliance" and faction ~= "Horde") then return end
    local departures, arrivals = indexedNodes(origins), indexedNodes(landings)
    local discovery = {}
    mergeDiscovery(discovery, indexedNodes(transit or {}))
    mergeDiscovery(discovery, departures)
    mergeDiscovery(discovery, arrivals)

    local eligibleArrivals = {}
    for id, node in pairs(arrivals) do
        if node and node.undiscovered == false and (not landingID or landingID == id)
            and discovery[id] == "learned" and eligibleStop(id, faction) then
            -- A zone-level goal ends at the observed landing itself.
            local walk = Routes.distance(node.point, goal or node.point)
            if walk then eligibleArrivals[#eligibleArrivals + 1] = { node = node, walk = walk } end
        end
    end
    if #eligibleArrivals == 0 then return end

    local best, rejected = nil, {}
    for id, departure in pairs(departures) do
        local known = discovery[id]
        local stop = eligibleStop(id, faction)
        local approach = departure and stop and Routes.distance(position, departure.point)
        local nearby = approach and approach <= Routes.flightMasterRange
        local learned = departure and departure.undiscovered == false and known == "learned"
        local canLearn = departure and departure.undiscovered == true and known == "locked" and nearby
        if approach and (learned or canLearn) and (nearby or not nearbyOnly) then
            local sure = distances(id, faction, discovery, false)
            local possible
            local hadRejection, hasAlternative = false, false
            for _, arrival in ipairs(eligibleArrivals) do
                local landing = arrival.node
                local segments = sure[landing.id]
                if segments == nil and nearby then
                    possible = possible or distances(id, faction, discovery, true)
                    segments = possible[landing.id]
                end
                if segments and segments > 0 then
                    if Network.unavailable(snapshot, id, landing.id, fareFits) then
                        hadRejection = true
                    else
                        hasAlternative = true
                        local verified = sure[landing.id] ~= nil
                        local bounded = nearbyOnly or known == "locked" or not verified
                        local candidate = { origin = departure, landing = landing, segments = segments,
                            walk = approach + arrival.walk, priority = known == "locked" and 1 or (verified and 3 or 2),
                            limit = bounded and Routes.flightMasterRange or nil }
                        if Network.preferred(candidate, best) then best = candidate end
                    end
                end
            end
            if hadRejection and not hasAlternative then rejected[id] = true end
        end
    end
    return best, rejected
end
