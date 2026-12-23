local _, app = ...
local Forever = {}
app.Forever = Forever
local E = app.Evidence
local supportedClasses = {}
for _, token in ipairs(app.Pack.classes) do supportedClasses[token] = true end
local journeyGiver = app.Pack.pvpJourney.giver
local publishedJourneyQuests = {}
for index = 1, journeyGiver.offerCheckThrough do
    publishedJourneyQuests[journeyGiver.quests[index]] = true
end
local weeklyApproaches = {}
for _, approach in ipairs(app.Pack.weeklyDungeons.publicApproaches) do
    weeklyApproaches[approach.instanceMap] = approach
end
local collectionProfiles, collectionRoutes = {}, {}
for _, profile in ipairs(app.Pack.questCollections or {}) do
    collectionProfiles[profile.id] = profile.items
    collectionRoutes[profile.id] = profile.route
end

local function plain(value)
    if type(value) ~= "nil" and not (issecretvalue and issecretvalue(value)) then return value end
end

-- Frequent scalar queries need only the first protected result.
local function readOne(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, value = pcall(fn, ...)
    if ok then return (plain(value)) end
end

local function read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f, g, h, i, j, k = pcall(fn, ...)
    if ok then
        return plain(a), plain(b), plain(c), plain(d), plain(e), plain(f), plain(g), plain(h), plain(i), plain(j), plain(k)
    end
end

local function field(record, key, kind)
    if type(record) ~= "table" then return end
    local value = plain(record[key])
    if type(value) == kind then return value end
end

local function name(value)
    if type(value) ~= "string" then return end
    value = value:gsub("|", ""):gsub("%c", " ")
    if value:match("%S") then return value end
end

Forever.read, Forever.field, Forever.name, Forever.plain = read, field, name, plain

function Forever.merchantCostTerm(index, term)
    local _, amount, link = read(GetMerchantItemCostItem, index, term)
    if not E.integer(amount) or amount == 0 then return end
    if type(link) == "string" then
        local currency = link:match("|Hcurrency:(%d+)[|:]")
        if currency then return "Currency", tonumber(currency), amount end
        local _, item = app.Gear.itemReference(link)
        if item then return "Item", item, amount end
    end
    local types = Enum and plain(Enum.TooltipDataType)
    local info = read(C_TooltipInfo and C_TooltipInfo.GetMerchantCostItem, index, term)
    local kind, id = field(info, "type", "number"), field(info, "id", "number")
    if not kind or not id then return end
    if kind == field(types, "Currency", "number") then return "Currency", id, amount end
    if kind == field(types, "Item", "number") then return "Item", id, amount end
end

function Forever.performanceUsage(addon)
    local usage = {}
    if type(UpdateAddOnMemoryUsage) == "function" and type(GetAddOnMemoryUsage) == "function" then
        local memory = read(function()
            UpdateAddOnMemoryUsage()
            return GetAddOnMemoryUsage(addon)
        end)
        if E.finite(memory) and memory > 0 then usage.memory = memory end
    end
    local profiler = C_AddOnProfiler
    local metrics = Enum and plain(Enum.AddOnProfilerMetric)
    if read(profiler and profiler.IsEnabled) == true then
        local average = field(metrics, "SessionAverageTime", "number")
        local peak = field(metrics, "PeakTime", "number")
        if E.integer(average) then usage.averageTick = read(profiler.GetAddOnMetric, addon, average) end
        if E.integer(peak) then usage.peakTick = read(profiler.GetAddOnMetric, addon, peak) end
    end
    return usage
end

function Forever.itemCount(id, includeBank)
    local count = readOne(C_Item and C_Item.GetItemCount, id, includeBank == true, false, false, false)
    if E.integer(count) then return count end
end

function Forever.handInStock(snapshot, prefs, item)
    local resource = app.Professions.resource(item)
    if not snapshot.facts[resource] then
        local carried = Forever.itemCount(item)
        local protected = (prefs.materialReserve or {})[item] or 0
        local available = carried and math.max(0, carried - protected)
        snapshot.facts[resource] = E.observed(available, "Accessible carried items after protected reserve", snapshot.revision)
    end
    return E.value(snapshot, resource), resource
end

local function carriedQuestItems(items)
    local allCarried, counts = true, {}
    for _, item in ipairs(items) do
        local count = Forever.itemCount(item.id)
        counts[item.id] = count
        if count and count < item.quantity then
            allCarried = false
        elseif count == nil and allCarried == true then
            allCarried = nil
        end
    end
    return allCarried, counts
end

local function vector(point)
    if type(point) == "table" or type(point) == "userdata" then
        return read(function() return point:GetXY() end)
    end
end

local function mapLabel(map, maps)
    if not E.integer(map) or map == 0 then return end
    local known = maps and maps[map]
    if known and known.label then return known.label end
    local label = name(field(readOne(C_Map and C_Map.GetMapInfo, map), "name", "string"))
    if label and maps then
        maps[map] = known or {}
        maps[map].label = label
    end
    return label
end

local function mapPoint(map, x, y, npc, maps)
    local point = E.point(map, x, y)
    if not point then return end
    local known = maps and maps[map]
    local width, height
    if known and known.width then
        width, height = known.width, known.height
    else
        width, height = read(C_Map and C_Map.GetMapWorldSize, map)
        if not (E.finite(width) and E.finite(height) and width > 0 and height > 0) then return end
        if maps then
            maps[map] = known or {}
            maps[map].width, maps[map].height = width, height
        end
    end
    point.width, point.height, point.npc = width, height, npc
    return point
end
Forever.mapPoint = mapPoint

local function identifyJourneyGiver(point)
    local giver = app.Pack.pvpJourney.giver
    if not point or point.map ~= giver.map then return end
    local offset = app.Routes.distance(point, mapPoint(giver.map, giver.x, giver.y))
    if offset and offset <= app.Routes.arrivalRange then
        point.npc = giver.id
        return giver.name
    end
end

function Forever.publicDungeonApproach(instanceMap)
    local approach = weeklyApproaches[instanceMap]
    if approach then return mapPoint(approach.map, approach.x, approach.y), approach.name end
end

local function readInstanceEntrance(position, instanceMap, rows, nearbyOnly)
    local api = C_EncounterJournal
    local journal = read(api and api.GetInstanceForGameMap, instanceMap)
    if not E.integer(journal) or journal == 0 then return end
    if rows == nil then rows = read(api.GetDungeonEntrancesForMap, position.map) end
    if rows == nil then return end
    if type(rows) ~= "table" or #rows > 128 then return nil, true end
    local found, foundID
    for _, row in ipairs(rows) do
        row = plain(row)
        if field(row, "journalInstanceID", "number") == journal then
            local id = field(row, "areaPoiID", "number")
            local x, y = vector(plain(row.position))
            local point = mapPoint(position.map, x, y)
            local distance = app.Routes.distance(position, point)
            if not E.integer(id) or id == 0 or not distance then return nil, true end
            if not nearbyOnly or distance <= app.Routes.arrivalRange then
                if found and (id ~= foundID or app.Routes.distance(found, point) ~= 0) then return nil, true end
                found, foundID = point, id
            end
        end
    end
    return found
end

function Forever.instanceEntrance(position, instanceMap, rows, nearbyOnly)
    local point = readInstanceEntrance(position, instanceMap, rows, nearbyOnly)
    return point
end

function Forever.playerMap()
    local inside = read(IsInInstance)
    if inside ~= false then return nil, inside == true and "instance" or "instance state" end
    if not C_Map or type(C_Map.GetBestMapForUnit) ~= "function" then return nil, "map API" end
    local map = read(C_Map.GetBestMapForUnit, "player")
    if E.integer(map) and map > 0 then return map end
    return nil, "map"
end

function Forever.playerPosition(map)
    if not map then return end
    local x, y = vector(read(C_Map and C_Map.GetPlayerMapPosition, map, "player"))
    local point = mapPoint(map, x, y)
    if point then return point end
    return nil, E.point(map, x, y) and "map scale" or "coordinates"
end

function Forever.projectOutdoorPoint(position, target)
    local api = C_Map
    local zone = field(Enum and plain(Enum.UIMapType), "Zone", "number")
    if not api or not zone or not position or not target or position.map == target.map
        or position.frame or target.frame or not E.point(position.map, position.x, position.y)
        or not E.point(target.map, target.x, target.y) then return end
    local currentMap, targetMap = read(api.GetMapInfo, position.map), read(api.GetMapInfo, target.map)
    if field(currentMap, "mapID", "number") ~= position.map or field(currentMap, "mapType", "number") ~= zone
        or field(targetMap, "mapID", "number") ~= target.map or field(targetMap, "mapType", "number") ~= zone then return end

    local from = read(CreateVector2D, position.x, position.y)
    local to = read(CreateVector2D, target.x, target.y)
    if not from or not to then return end
    local continent, playerWorld = read(api.GetWorldPosFromMapPos, position.map, from)
    local destinationContinent, destinationWorld = read(api.GetWorldPosFromMapPos, target.map, to)
    local playerX, playerY = vector(playerWorld)
    local destinationX, destinationY = vector(destinationWorld)
    if not E.integer(continent) or destinationContinent ~= continent
        or not E.finite(playerX) or not E.finite(playerY) or not E.finite(destinationX) or not E.finite(destinationY) then return end

    local map, projected = read(api.GetMapPosFromWorldPos, continent, destinationWorld, position.map)
    if map ~= position.map then return end
    local x, y = vector(projected)
    local point = mapPoint(map, x, y, target.npc)
    if not point then return end
    -- Let native coordinates round-trip with sub-yard rounding tolerance.
    local checkedContinent, checked = read(api.GetWorldPosFromMapPos, map, projected)
    local checkedX, checkedY = vector(checked)
    if checkedContinent == continent and E.finite(checkedX) and E.finite(checkedY)
        and (checkedX - destinationX)^2 + (checkedY - destinationY)^2 <= 1 then return point end
end

local function questLocation(questID, api, mapPOIs, maps, camp)
    -- Only an absent primary waypoint permits the secondary map query.
    -- Preserve the distinction from failed, restricted and malformed reads.
    local ok, rawMap, rawX, rawY = pcall(api.GetNextWaypoint, questID)
    local map, x, y = ok and plain(rawMap), ok and plain(rawX), ok and plain(rawY)
    if camp then
        local waypointMap = E.integer(map) and map > 0 and map or nil
        local point = waypointMap == camp.map and mapPoint(map, x, y, nil, maps) or nil
        return { name = camp.name, waypointMap = waypointMap, point = point }
    end
    local label = mapLabel(map, maps)
    if label then return { name = label, point = mapPoint(map, x, y, nil, maps), waypointMap = map, questWaypoint = true } end
    if app.Quests.weeklyDungeon[questID] and E.integer(map) and map > 0 then return { waypointMap = map } end
    local poi = mapPOIs[questID]
    label = poi and mapLabel(poi.map, maps)
    if label then return { name = label, point = poi, mapPin = true } end
    return nil, ok and type(rawMap) == "nil" and type(rawX) == "nil" and type(rawY) == "nil"
end

local function currentMapMarker(api, quest, snapshot, maps)
    if not quest.ordinaryFrequency or quest.trivial ~= false or quest.failed ~= false or quest.task ~= false
        or quest.elite ~= false or quest.dungeonTag or (quest.groupSize ~= 0 and quest.groupSize ~= 1)
        or not (quest.ready == true or (quest.ready == false and quest.complete == false))
        or quest.requiredMoney ~= 0 or E.value(snapshot, "groupSize") ~= 0 or readOne(IsInInstance) ~= false then return end
    local origin = E.value(snapshot, "position")
    if not origin or origin.map ~= snapshot.playerMap then return end
    local x, y = read(api.GetNextWaypointForMap, quest.id, origin.map)
    local point = mapPoint(origin.map, x, y, nil, maps)
    local yards = app.Routes.distance(origin, point)
    if yards and yards <= app.Routes.serviceRange and not app.Routes.requiresApproach(origin, point, snapshot) then
        return point
    end
end

local function taxiDestination(map, position)
    local x, y = vector(position)
    if not E.point(map, x, y) or not C_Map then return end
    local zone = read(C_Map.GetMapInfoAtPosition, map, x, y)
    local zoneID = field(zone, "mapID", "number")
    local zoneType = field(zone, "mapType", "number")
    if not E.integer(zoneID) or zoneID <= 0 or not (Enum and Enum.UIMapType)
        or (zoneType ~= Enum.UIMapType.Zone and zoneType ~= Enum.UIMapType.Micro) then return end
    if zoneID == map then return mapPoint(map, x, y), zoneID end
    local continent, world = read(C_Map.GetWorldPosFromMapPos, map, position)
    if E.integer(continent) and world then
        local result, localPosition = read(C_Map.GetMapPosFromWorldPos, continent, world, zoneID)
        if result == zoneID then
            local zoneX, zoneY = vector(localPosition)
            return mapPoint(zoneID, zoneX, zoneY), zoneID
        end
    end
    return nil, zoneID
end

local function taxiSnapshot()
    local types = Enum and Enum.FlightPathState
    local map = read(GetTaxiMapID)
    if not types or not E.integer(map) or map == 0 then return end
    local rows = read(C_TaxiMap and C_TaxiMap.GetAllTaxiNodes, map)
    if type(rows) ~= "table" or #rows > 240 then return end
    local nodes, origin, ambiguous = {}, nil, false
    local ids, slots, bySlot, positions = {}, {}, {}, {}
    for index = 1, #rows do
        local row = plain(rows[index])
        local id = field(row, "nodeID", "number")
        local label = name(field(row, "name", "string"))
        local code = field(row, "state", "number")
        local slot = field(row, "slotIndex", "number")
        local validID = E.integer(id) and id > 0
        local validSlot = E.integer(slot) and slot > 0
        -- A restricted row can still conflict with a readable destination or slot.
        if validID then ids[id] = (ids[id] or 0) + 1 end
        if validSlot then slots[slot] = (slots[slot] or 0) + 1 end
        if code == types.Current then
            if origin or not (validID and label) then ambiguous = true end
            if validID and label then origin = id end
        end
        if validID and label then
            local node = { id = id, name = label, state = "unknown" }
            if code == types.Current then
                node.state = "current"
            elseif code == types.Unreachable then
                node.state = "unreachable"
            elseif code == types.Reachable then
                node.state = "reachable"
                if validSlot and field(row, "isMapLayerTransition", "boolean") == false
                    and field(row, "useSpecialIcon", "boolean") == false then
                    node.slot = slot
                    positions[node] = plain(row.position)
                end
            end
            nodes[#nodes + 1] = node
        end
    end
    if ambiguous or ids[origin] ~= 1 then origin = nil end
    for _, node in ipairs(nodes) do
        local slot = node.slot
        if ids[node.id] ~= 1 or (slot and slots[slot] ~= 1) then
            node.state, node.slot = "ambiguous", nil
        elseif slot and origin then
            local fare = read(TaxiNodeCost, slot)
            node.fare = E.integer(fare) and fare or nil
            node.point, node.landingMap = taxiDestination(map, positions[node])
            bySlot[slot] = node
        else
            node.slot = nil
        end
    end
    return { map = map, nodes = nodes, origin = origin, bySlot = bySlot, seenIDs = ids, coverage = "open flight map" }
end

local function rememberFlightCheck(snapshot, context)
    local map, faction = snapshot.playerMap, E.value(snapshot, "faction")
    local mode = E.value(snapshot, "gameMode")
    local scope, taxi = context.flightChecks, snapshot.taxi
    if scope and (scope.map ~= map or scope.faction ~= faction or scope.mode ~= mode or scope.build ~= snapshot.build) then
        scope = nil
    end
    if map and faction and E.integer(mode) and taxi and taxi.origin then
        scope = scope or { map = map, faction = faction, mode = mode, build = snapshot.build, byOrigin = {}, order = {} }
        local origin = taxi.origin
        for index, prior in ipairs(scope.order) do
            if prior == origin then table.remove(scope.order, index) break end
        end
        if #scope.order == 8 then table.remove(scope.order, 1) end
        local byOrigin = {}
        for _, remembered in ipairs(scope.order) do byOrigin[remembered] = scope.byOrigin[remembered] end
        local states, fares = {}, {}
        for _, node in ipairs(taxi.nodes) do
            states[node.id] = states[node.id] and "ambiguous" or node.state
            if states[node.id] == "reachable" then fares[node.id] = node.fare else fares[node.id] = nil end
        end
        byOrigin[origin] = { states = states, fares = fares }
        scope.byOrigin = byOrigin
        scope.order[#scope.order + 1] = origin
    end
    context.flightChecks, snapshot.flightChecks = scope, scope and scope.byOrigin
end

local function mapFlightNodes(map, faction, discoveryOnly)
    local types = Enum and Enum.FlightPathFaction
    local side = types and plain(types[faction])
    if not E.integer(side) then return {} end
    local neutral = plain(types.Neutral)
    local rows = read(C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap, map)
    local nodes = {}
    if type(rows) ~= "table" then return nodes end
    for index = 1, math.min(#rows, 80) do
        local row = plain(rows[index])
        local owner = field(row, "faction", "number")
        local label = name(field(row, "name", "string"))
        if label and E.integer(owner) and (owner == side or owner == neutral) then
            local id = field(row, "nodeID", "number")
            local point
            if not discoveryOnly then
                local x, y = vector(plain(row.position))
                point = mapPoint(map, x, y)
            end
            nodes[#nodes + 1] = {
                id = E.integer(id) and id > 0 and id or nil,
                name = label, point = point,
                side = owner == neutral and "Neutral" or faction,
                undiscovered = field(row, "isUndiscovered", "boolean"),
            }
        end
    end
    return nodes
end

local function matchingFlightNode(nodes, label, id)
    local shortName = label and label:match("^([^,]+),")
    local match
    for _, node in ipairs(nodes) do
        if (id and node.id == id) or (label and (node.name == label or node.name == shortName)) then
            if match then return end
            match = node
        end
    end
    return match
end

local function observedFlightNodes(snapshot, map, faction)
    snapshot.flightNodes = snapshot.flightNodes or {}
    if not snapshot.flightNodes[map] then snapshot.flightNodes[map] = mapFlightNodes(map, faction) end
    return snapshot.flightNodes[map]
end

local function discoveredFlightNode(snapshot, map, faction, id)
    local node = matchingFlightNode(observedFlightNodes(snapshot, map, faction), nil, id)
    if node and node.undiscovered == false and node.point then return node end
end

local function scopeOfferLandings(snapshot, map, faction, id)
    for _, offer in ipairs(snapshot.taxi.nodes) do
        if offer.state == "reachable" and offer.slot and not offer.point and (not id or id == offer.id)
            and (not offer.landingMap or offer.landingMap == map) then
            local node = discoveredFlightNode(snapshot, map, faction, offer.id)
            if node then offer.point = node.point end
        end
    end
end

function Forever.flightConnection(snapshot, from, to, originID, landingID)
    local faction = E.value(snapshot, "faction")
    local origin = discoveredFlightNode(snapshot, from.map, faction, originID)
    local landing = origin and discoveredFlightNode(snapshot, to.map, faction, landingID)
    if landing then return origin, landing end
end

-- Explain only a single learned destination. Never create an offer from the zone listing.
function Forever.flightStopEvidence(snapshot, goal)
    local taxi = snapshot.taxiOpen and snapshot.taxi
    local position, faction = E.value(snapshot, "position"), E.value(snapshot, "faction")
    if not (taxi and taxi.origin and taxi.seenIDs and position and faction and goal and goal.map ~= position.map
        and discoveredFlightNode(snapshot, position.map, faction, taxi.origin)) then return end
    local stops = observedFlightNodes(snapshot, goal.map, faction)
    local stop = #stops == 1 and stops[1]
    if not (stop and stop.id and stop.id ~= taxi.origin and stop.undiscovered == false
        and app.Routes.distance(stop.point, goal)) then return end
    if not taxi.seenIDs[stop.id] then return stop end
    local offer = matchingFlightNode(taxi.nodes, nil, stop.id)
    if offer and offer.state == "unreachable" then return stop, offer end
    if offer and offer.state == "reachable" and offer.slot and offer.point and offer.point.map == goal.map
        and Forever.matchesZoneLanding(snapshot, offer) then return stop, offer end
end

function Forever.captureDirectFlightOffers(snapshot, map)
    local position, faction = E.value(snapshot, "position"), E.value(snapshot, "faction")
    local taxi = snapshot.taxiOpen and snapshot.taxi
    if taxi and taxi.origin and position and faction and discoveredFlightNode(snapshot, position.map, faction, taxi.origin) then
        scopeOfferLandings(snapshot, map, faction)
    end
end

function Forever.zoneFlightApproach(snapshot, areas, fareFits)
    local position, faction = E.value(snapshot, "position"), E.value(snapshot, "faction")
    if not position or not faction or snapshot.taxiOpen then return end
    local network = app.FlightNetwork
    local origins = observedFlightNodes(snapshot, position.map, faction)
    local continent = network.continentMap(origins, faction)
    if not continent then return end
    local transit = mapFlightNodes(continent, faction, true)
    local best, destination
    for _, area in ipairs(areas) do
        local landings = observedFlightNodes(snapshot, area.map, faction)
        local route = network.approach(snapshot, nil, origins, landings, transit, false, nil, fareFits)
        if route and network.preferred(route, best) then best, destination = route, area end
    end
    return best, destination
end

function Forever.matchesZoneLanding(snapshot, offer)
    local faction = E.value(snapshot, "faction")
    local node = faction and discoveredFlightNode(snapshot, offer.point.map, faction, offer.id)
    local distance = node and app.Routes.distance(offer.point, node.point)
    return distance and distance <= app.Routes.arrivalRange
end

function Forever.checkFarmFlight(snapshot, point, nodeID, range, fareFits)
    local position, faction = E.value(snapshot, "position"), E.value(snapshot, "faction")
    if not (position and faction) then return end
    local landing = discoveredFlightNode(snapshot, point.map, faction, nodeID)
    local walk = landing and app.Routes.distance(landing.point, point)
    if not walk or walk > range then return end
    local nodes = observedFlightNodes(snapshot, position.map, faction)
    local network = app.FlightNetwork
    local continent = network.continentMap(nodes, faction)
    if not continent then return end
    local option = network.approach(snapshot, point, nodes, observedFlightNodes(snapshot, point.map, faction),
        mapFlightNodes(continent, faction, true), true, nodeID, fareFits)
    if option and option.priority == 3 then return option.origin, option.landing.name end
end

function Forever.captureFlightApproach(snapshot, goal, journeyReturn, sessionLimited)
    local position = E.value(snapshot, "position")
    local faction = E.value(snapshot, "faction")
    if not goal or not position or goal.map == position.map or not faction then return end
    if snapshot.taxiOpen then
        local taxi = snapshot.taxi
        if not taxi or not taxi.origin then return end
        Forever.captureDirectFlightOffers(snapshot, goal.map)
        for _, route in ipairs(app.Routes.transportsTo(goal.map, faction)) do
            local id = route.fromFlightNodes and route.fromFlightNodes[faction]
            if id and position.map ~= route.fromMap then
                scopeOfferLandings(snapshot, route.fromMap, faction, id)
            end
        end
        return
    end
    local nodes = observedFlightNodes(snapshot, position.map, faction)
    local corridor = app.Routes.flightCorridor(position.map, goal.map, faction)
    if corridor then
        local origin = matchingFlightNode(nodes, not corridor.fromID and corridor.fromNode or nil, corridor.fromID)
        local landing = matchingFlightNode(observedFlightNodes(snapshot, goal.map, faction),
            not corridor.toID and corridor.toNode or nil, corridor.toID)
        if corridor.onward and not (origin and origin.point) then
            local point = mapPoint(position.map, corridor.fromPoint.x, corridor.fromPoint.y)
            if point then
                origin = { id = corridor.fromID, name = corridor.fromNode, point = point,
                    undiscovered = origin and origin.undiscovered }
            end
        end
        snapshot.flightCorridor = {
            origin = origin, landing = landing, landingID = corridor.toID, destination = corridor.toNode,
            onward = corridor.onward, approach = corridor.approach,
        }
    end
    local network = app.FlightNetwork
    local continent = network.continentMap(nodes, faction)
    local transit = continent and mapFlightNodes(continent, faction, true)
    local flight, rejected
    if continent then
        flight, rejected = network.approach(snapshot, goal, nodes, observedFlightNodes(snapshot, goal.map, faction),
            transit, sessionLimited)
    end
    if continent and not flight and not sessionLimited then
        for _, route in ipairs(app.Routes.transportsTo(goal.map, faction)) do
            local landing = route.fromFlightNodes and route.fromFlightNodes[faction]
            local anchor = route.fromPoint
            if landing and anchor and route.fromMap ~= position.map then
                local boarding = mapPoint(route.fromMap, anchor.x, anchor.y)
                if boarding then
                    local option, unavailable = network.approach(snapshot, boarding, nodes,
                        observedFlightNodes(snapshot, route.fromMap, faction), transit, false, landing)
                    for id in pairs(unavailable or {}) do
                        rejected = rejected or {}
                        rejected[id] = true
                    end
                    if option and network.preferred(option, flight) then
                        option.crossing, flight = route, option
                    end
                end
            end
        end
    end
    snapshot.networkFlight = flight
    -- A generic nearest-master fallback must not send the player straight
    -- back to a declined connection outside the authored network.
    local function rejectedDeparture(id)
        if rejected and rejected[id] then return true end
        if not (snapshot.approachBudget and snapshot.flightChecks[id]) then return false end
        local found = false
        for _, node in ipairs(observedFlightNodes(snapshot, goal.map, faction)) do
            if node.undiscovered == false then
                if not node.id or not network.unavailable(snapshot, id, node.id) then return false end
                found = true
            end
        end
        return found
    end
    local nearest, range
    for _, node in ipairs(nodes) do
        local distance = app.Routes.distance(position, node.point)
        if node.undiscovered == false and distance and (journeyReturn or distance <= app.Routes.flightMasterRange)
            and not rejectedDeparture(node.id)
            and (not node.id or matchingFlightNode(nodes, nil, node.id) == node)
            and (not range or distance < range) then
            nearest, range = node, distance
        end
    end
    snapshot.flightMaster = nearest
end

local function hearthSnapshot(clock)
    local api = C_Item
    if not api or not E.finite(clock) then return end
    local item = app.Pack.hearthstoneItem
    local count = Forever.itemCount(item)
    if count == nil then return end
    if count == 0 then return { present = false } end
    local start, duration, enabled = read(api.GetItemCooldown, item)
    local usable = read(api.IsUsableItem, item)
    local result = { present = true, usable = usable }
    if E.finite(start) and start >= 0 and E.finite(duration) and duration >= 0 and enabled == true then
        local ends = start + duration
        if E.finite(ends) then
            result.remaining = math.max(0, ends - clock)
            result.ready = result.remaining == 0 and usable == true
            if result.remaining > 0 and start <= clock then
                result.recheckAt, result.startedAt = ends, start
            end
        end
    end
    return result
end

function Forever.hearthSpell()
    local _, id = read(C_Item and C_Item.GetItemSpell, app.Pack.hearthstoneItem)
    if E.integer(id) and id > 0 then return id end
end

local function guaranteedRewards(id)
    local rewards = {}
    local count = read(GetNumQuestLogRewards, id)
    if E.integer(count) then
        for index = 1, math.min(count, 12) do
            local _, _, _, _, usable, item = read(GetQuestLogRewardInfo, index, id)
            if E.integer(item) and usable == true then rewards[item] = true end
        end
    end
    return rewards
end

local function objectiveRemaining(api, id, required)
    local rows = readOne(api.GetQuestObjectives, id)
    if type(rows) ~= "table" or #rows ~= 1 then return end
    local row = plain(rows[1])
    local done = field(row, "numFulfilled", "number")
    if field(row, "numRequired", "number") == required and E.integer(done) and done <= required
        and field(row, "finished", "boolean") == (done == required) then
        return required - done
    end
end

-- Numeric fields supply progress. Reject conflicting or ambiguous visible counters.
local function countedObjective(text, count, required)
    if not text or #text > 240 or text:find("[|%c]") then return end
    text = text:match("^%s*(.-)%s*$")
    local done, total, label = text:match("^(%d+)%s*/%s*(%d+)%s+(.+)$")
    if not label then label, done, total = text:match("^(.+)%s+%((%d+)%s*/%s*(%d+)%)$") end
    if not label then label, done, total = text:match("^(.+)%s+(%d+)%s*/%s*(%d+)$") end
    if done and (tonumber(done) ~= count or tonumber(total) ~= required) then return end
    label = (label or text):gsub("[:%s]+$", "")
    if not label:find("%S") or label:find("%d%s*/%s*%d") then return end
    return { text = label, done = count, required = required }
end

-- Only the current display and actual comparisons need the parsed label.
-- A candidate belongs to one scan. Never cache results by quest ID.
function Forever.objectiveProgress(step)
    if step.objectiveText then
        step.countedObjective = countedObjective(step.objectiveText, step.objectiveDone, step.objectiveTotal)
        step.objectiveText = nil
    end
    return step.countedObjective
end

local function questStopEvidence(api, quest, captureProgress, compareListed)
    local location = quest.location
    local waypoint = location and location.questWaypoint and location.point
    local pin = location and location.mapPin and location.point
    -- A unique local listing may support a payout comparison. It cannot
    -- establish a native waypoint, a shared stop or a timing observation.
    local listed = compareListed and not location and quest.databaseStop and quest.databaseStop.point
        and quest.ready == true and quest.requiredMoney == 0 and E.integer(quest.money)
        and quest.trivial == false and quest.ordinaryFrequency and not quest.dungeonTag
    if not (waypoint or pin or quest.mapMarker or listed) or quest.failed ~= false
        or quest.task ~= false or quest.elite ~= false or (quest.groupSize ~= 0 and quest.groupSize ~= 1)
        or not (quest.ready == true or (quest.ready == false and quest.complete == false)) then return end
    local rows = readOne(api.GetQuestObjectives, quest.id)
    if type(rows) ~= "table" or #rows == 0 then return end
    local finished, progress = true
    for index = 1, #rows do
        local row = plain(rows[index])
        local count = field(row, "numFulfilled", "number")
        local required = field(row, "numRequired", "number")
        if field(row, "type", "string") ~= "monster" or not E.integer(required) or required < 1
            or not E.integer(count) or count > required
            or field(row, "finished", "boolean") ~= (count == required) then return end
        if listed and count ~= required then return end
        finished = finished and count == required
        if #rows == 1 and count > 0 and count < required and quest.requiredMoney == 0 then
            quest.remainingKills = required - count
        end
        -- A map pin can establish progress, never a shared stop or a timing sample.
        if not (waypoint or listed) then return end
        if captureProgress and #rows == 1 and count < required then
            progress = { done = count, required = required, waypoint = location.point }
        end
        if #rows == 1 and count < required and quest.ordinaryFrequency and quest.trivial == false
            and not quest.dungeonTag and quest.requiredMoney == 0 then
            local text = field(row, "text", "string")
            if text then
                quest.objectiveText, quest.objectiveDone, quest.objectiveTotal = text, count, required
            end
        end
    end
    if listed then
        if not finished or readOne(api.ShouldShowQuestRewards, quest.id) ~= true then return end
        local fixed = readOne(GetNumQuestLogRewards, quest.id)
        local choices = readOne(GetNumQuestLogChoices, quest.id)
        if fixed == 0 and choices == 0 then
            quest.listedCoinOnly = quest.money > 0
        elseif fixed == 1 and choices == 0 then
            quest.listedGearKind = "reward"
        elseif fixed == 0 and choices == 1 then
            quest.listedGearKind = "choice"
        end
        return
    end
    if finished == quest.ready and quest.requiredMoney == 0 then return true, progress end
end

local function questTrackerItem(api, index, quest)
    if not quest.ordinaryFrequency or quest.failed ~= false or quest.task ~= false then return end
    local active = quest.ready == false and quest.complete == false
    local complete = quest.ready == true or quest.complete == true
    if not active and not complete then return end
    local link, icon, _, showWhenComplete = read(GetQuestLogSpecialItemInfo, index)
    if complete and showWhenComplete ~= true then return end
    local _, id = app.Gear.itemReference(link)
    if not E.integer(id) or id == 0 or readOne(api.GetLogIndexForQuestID, quest.id) ~= index then return end
    return { id = id, link = link, texture = E.integer(icon) and icon > 0 and icon or nil }
end

function Forever.weeklyWindow()
    local start = readOne(C_DateAndTime and C_DateAndTime.GetWeeklyResetStartTime)
    if E.integer(start) and start > 0 then return start end
end

local function weeklyFrequency()
    local frequency = Enum and Enum.QuestFrequency and plain(Enum.QuestFrequency.Weekly)
    if E.integer(frequency) then return frequency end
end

local function dailyFrequency()
    local frequency = Enum and Enum.QuestFrequency and plain(Enum.QuestFrequency.Daily)
    if E.integer(frequency) then return frequency end
end

local function calendarKind(frequency, daily, weekly)
    if frequency ~= nil and frequency == daily then return "daily" end
    if frequency ~= nil and frequency == weekly then return "weekly" end
end

local function calendarPeriod(kind, build, mode, clock)
    local period = { kind = kind, build = build, mode = mode }
    local api = C_DateAndTime
    if not api or not E.integer(build) or not E.integer(mode) then return period end
    local now = read(GetServerTime)
    if not E.integer(now) or now == 0 then return period end
    local remaining
    local margin = app.QuestCalendar.dailyClockMargin
    if kind == "daily" then
        remaining = read(api.GetSecondsUntilDailyReset)
        if read(GetServerTime) ~= now or not E.integer(remaining) then return period end
        if remaining > margin and E.integer(now + remaining) then
            period.boundary, period.observedAt = now + remaining, now
        end
    else
        local week = Forever.weeklyWindow()
        remaining = read(api.GetSecondsUntilWeeklyReset)
        if read(GetServerTime) ~= now or not week or week > now then return period end
        if not E.integer(remaining) or remaining > margin then period.boundary, period.observedAt = week, now end
    end
    if E.integer(remaining) and remaining > 0 then
        if period.observedAt and remaining > margin then period.resetIn = remaining end
        if E.finite(clock) then period.recheckAt = clock + remaining + margin + 1 end
    end
    return period
end

function Forever.eventQuestCalendar(id, previous, accepting)
    local api = C_QuestLog
    local index = api and read(api.GetLogIndexForQuestID, id)
    local info = E.integer(index) and index > 0 and read(api.GetInfo, index)
    local frequency
    if field(info, "questID", "number") == id then frequency = field(info, "frequency", "number") end
    local ordinary = Enum and Enum.QuestFrequency and plain(Enum.QuestFrequency.Default)
    if E.integer(ordinary) and frequency == ordinary then return nil, true end
    local kind = calendarKind(frequency, dailyFrequency(), weeklyFrequency())
    if not kind then
        local saved = previous and previous.calendar
        if type(saved) ~= "table" or (saved.kind ~= "daily" and saved.kind ~= "weekly") then return end
        kind = saved.kind
        if accepting or frequency ~= nil then return { kind = kind } end
    end
    local compatible, build = Forever.compatibility()
    if not compatible then return { kind = kind } end
    local mode = read(C_GameRules and C_GameRules.GetActiveGameMode)
    return calendarPeriod(kind, build, mode)
end

local function oneTimeFrequency(row)
    local frequency = row.frequency
    local ordinary = Enum and Enum.QuestFrequency and plain(Enum.QuestFrequency.Default)
    if issecretvalue and issecretvalue(frequency) then return false end
    return frequency == nil or frequency == ordinary
end

function Forever.questActive(id)
    return readOne(C_QuestLog and C_QuestLog.IsOnQuest, id)
end

function Forever.characterQuestCompletion(id, active)
    local api = C_QuestLog
    if not api or Forever.questActive(id) ~= active or readOne(api.IsAccountQuest, id) ~= false
        or readOne(api.IsRepeatableQuest, id) ~= false then return end
    local complete = readOne(api.IsQuestFlaggedCompleted, id)
    if type(complete) == "boolean" then return complete end
end

local function genericPickup(id)
    local api = C_QuestLog
    return id and not app.Quests.chainByID[id] and not app.Quests.weeklyDungeon[id] and not app.Quests.pvpMarkQuests[id]
        and not app.Reputation.argentQuests[id] and not app.Reputation.moteQuests[id]
        and not app.DungeonWrist.quests[id] and not app.DungeonUpgrades.quests[id]
        and not app.Writs.byQuest[id] and not app.TierSets.quests[id] and id ~= app.Watchers.owlQuest
        and not app.Raids.hyjalQuests[id]
        and not app.Barkskin.quests[id] and not app.Hyjal.quests[id] and not app.Blasted.quests[id] and not app.Twilight.owns(id)
        and not app.ClassBooks.quests[id] and not app.Darkmoon.quests[id] and not app.Shadowforge.quests[id]
        and read(api.IsQuestDisabledForSession, id) == false
        and read(api.IsQuestTask, id) == false and read(api.IsEliteQuest, id) == false
end

local function ordinaryPickup(id)
    return genericPickup(id) and Forever.characterQuestCompletion(id, false) == false
end

local function currentJourneyOffer(id)
    local api = C_QuestLog
    return read(api.IsOnQuest, id) == false and read(api.IsQuestDisabledForSession, id) == false
        and read(api.IsQuestTask, id) == false and Forever.characterQuestCompletion(id, false) ~= true
end

local function questFlag(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, result = pcall(fn, ...)
    if ok and not (issecretvalue and issecretvalue(result)) then return result, true end
end

-- The quest UI uses a missing tag or PvP flag as absence after a successful read.
local function questFlagClear(fn, ...)
    local result, observed = questFlag(fn, ...)
    return observed == true and (result == nil or result == false)
end

local function recurringPickup(id)
    local api = C_QuestLog
    if app.Quests.pvpJourney[id] or not genericPickup(id) or read(api.IsOnQuest, id) ~= false
        or read(api.IsAccountQuest, id) ~= false or not questFlagClear(api.GetQuestTagInfo, id) then return end
    local group = read(api.GetSuggestedGroupSize, id)
    return group == 0 or group == 1
end

function Forever.questTimingEligible(id)
    local api = C_QuestLog
    local group = read(api and api.GetSuggestedGroupSize, id)
    return (group == 0 or group == 1) and not app.Quests.pvpJourney[id] and not app.Quests.pvpMarkQuests[id]
        and questFlagClear(api.GetQuestTagInfo, id) and read(api.IsQuestTask, id) == false
        and read(api.IsEliteQuest, id) == false and read(api.IsAccountQuest, id) == false
end

local function dungeonTag(tag)
    local tags = Enum and Enum.QuestTag
    return tag and tags and (tag == plain(tags.Dungeon) or tag == plain(tags.Heroic))
end

local function questContent(id)
    if app.Quests.pvpJourney[id] or app.Quests.pvpMarkQuests[id] then return "pvp" end
    local fishing = app.Pack.fishingTournament
    if id == fishing.winner.quest or id == fishing.spare.quest or app.Shadowforge.quests[id] then return "pve" end
    local info, observed = questFlag(C_QuestLog and C_QuestLog.GetQuestTagInfo, id)
    local tag, tags = field(info, "tagID", "number"), Enum and Enum.QuestTag
    if tag and tags and tag == plain(tags.PvP) then return "pvp" end
    if app.Quests.chainByID[id] or app.Quests.weeklyDungeon[id] or app.Reputation.argentQuests[id] or app.Reputation.moteQuests[id]
        or app.DungeonWrist.quests[id]
        or app.DungeonUpgrades.quests[id] or app.Writs.byQuest[id] or id == app.Watchers.owlQuest or app.Barkskin.quests[id]
        or app.Hyjal.quests[id] or app.Blasted.quests[id] or app.Twilight.quests[id] or app.Raids.hyjalQuests[id]
        or (observed and (info == nil or info == false)) or dungeonTag(tag)
        or (tag and tags and (tag == plain(tags.Raid) or tag == plain(tags.Raid10) or tag == plain(tags.Raid25))) then return "pve" end
end

function Forever.captureQuestContent(candidates)
    local types = {}
    for _, step in ipairs(candidates) do
        local id = step.quest
        if id then
            if types[id] == nil then types[id] = questContent(id) or false end
            step.content = types[id] or nil
            if step.content == "pvp" and step.phase == "objectives" and not step.inBattleground then
                step.sessionWork = step.sessionWork or "PvP"
            end
        end
    end
end

local function itemObjectiveLabel(text)
    if not text then return end
    local label, have, need = text:match("^(.-):%s*(%d+)/(%d+)%s*$")
    if label then return label, tonumber(have), tonumber(need) end
    have, need, label = text:match("^(%d+)/(%d+)%s+(.+)$")
    if label then return label, tonumber(have), tonumber(need) end
    return text
end

local function activeCollectionQuest(snapshot, id, allowReady)
    local quest
    for _, entry in ipairs(snapshot.quests) do
        if entry.id == id then
            if quest then return end
            quest = entry
        end
    end
    if not quest or not quest.ordinaryFrequency or quest.task ~= false or quest.failed ~= false then return end
    if not (allowReady and quest.ready == true) and (quest.ready ~= false or quest.complete ~= false) then return end
    return quest
end

local function requiredQuestItems(count)
    local items, seen = {}, {}
    for index = 1, count do
        if read(IsQuestItemHidden, index) ~= 0 then return end
        local label, texture, quantity, _, _, reportedID = read(GetQuestItemInfo, "required", index)
        local link = read(GetQuestItemLink, "required", index)
        local _, itemID = app.Gear.itemReference(link)
        if type(label) ~= "string" or not label:match("%S") or not E.integer(quantity) or quantity < 1
            or not E.integer(itemID) or itemID < 1 or seen[itemID] or (reportedID and reportedID ~= itemID) then
            return
        end
        seen[itemID] = true
        items[index] = { id = itemID, name = label, quantity = quantity, link = link,
            texture = E.integer(texture) and texture > 0 and texture or nil }
    end
    return items
end

local function collectionRequirements(snapshot, pane)
    local id = Forever.eventQuestID(read(GetQuestID))
    if not id or app.Quests.chainByID[id] or app.Quests.weeklyDungeon[id] or app.Quests.pvpJourney[id]
        or app.Quests.pvpMarkQuests[id] or app.Reputation.argentQuests[id] or app.Reputation.moteQuests[id] or app.DungeonWrist.quests[id]
        or app.DungeonUpgrades.quests[id] or app.TierSets.quests[id] or app.Twilight.owns(id)
        or app.Shadowforge.quests[id] then return end
    local quest = activeCollectionQuest(snapshot, id, true)
    if not quest or quest.tradeFollowUp then return end

    local offer = C_QuestOffer
    local hidden = read(offer and offer.GetHideRequiredItems)
    local count = read(GetNumQuestItems)
    local readable = hidden == false and E.integer(count)
    local items = readable and count > 0 and count <= 32 and requiredQuestItems(count) or nil
    if items and (read(GetNumQuestItems) ~= count or read(offer.GetHideRequiredItems) ~= false) then items = nil end
    -- The progress panel has its own live charge, independent of the log.
    -- Keep it on this snapshot only, never in the remembered item terms.
    local charge, canContinue
    if quest.ready == true and quest.complete == true and snapshot.questCoverage == "visible log" then
        local money = read(GetQuestMoneyToGet)
        local button = plain(QuestFrameCompleteButton)
        if E.integer(money) and read(GetQuestMoneyToGet) == money then
            charge = money
            canContinue = readable and (count == 0 or items ~= nil)
                and read(GetNumQuestItems) == count and read(offer.GetHideRequiredItems) == false
                and read(GetNumQuestCurrencies) == 0 and read(IsQuestCompletable) == true
                and read(field(button, "IsVisible", "function"), button) == true
                and read(field(button, "IsEnabled", "function"), button) == true
        end
    end
    if pane ~= plain(QuestFrameProgressPanel) or read(field(pane, "IsVisible", "function"), pane) ~= true
        or read(GetQuestID) ~= id then return end
    return { id = id, items = items, requiresItems = not readable or count > 0,
        positiveItemCount = E.integer(count) and count > 0, charge = charge, canContinue = canContinue }
end

function Forever.collectionItem(snapshot, id, observed, stop)
    -- Journal order is useful only when no particular objective is selected.
    if stop and stop.objective and not stop.itemID then return end
    local items = collectionProfiles[id] or (observed and observed.items)
    if not items or not activeCollectionQuest(snapshot, id) then return end
    local rows = readOne(C_QuestLog and C_QuestLog.GetQuestObjectives, id)
    if type(rows) ~= "table" or #rows < #items or #rows > 32 then return end
    local locale = read(GetLocale)
    local english = locale == "enUS" or locale == "enGB"
    local names = {}
    for _, item in ipairs(items) do
        local label = item.link and item.name or read(C_Item and C_Item.GetItemNameByID, item.id)
            or (english and item.name)
        if type(label) ~= "string" or not label:match("%S") or names[label] then return end
        names[label] = item
    end

    local seen, matched, missing = {}, 0, nil
    for index = 1, #rows do
        local row = plain(rows[index])
        local kind = field(row, "type", "string")
        if not kind then return end
        if kind == "item" then
            local label, textCount, textRequired = itemObjectiveLabel(field(row, "text", "string"))
            if not label then return end
            local item = names[label]
            if item then
                local count = field(row, "numFulfilled", "number")
                local required = field(row, "numRequired", "number")
                if seen[item.id] or required ~= item.quantity or not E.integer(count) or count > required
                    or field(row, "finished", "boolean") ~= (count == required)
                    or (textCount and (count ~= textCount or required ~= textRequired)) then return end
                seen[item.id], matched = true, matched + 1
                local selected = not stop or not stop.objective or (item.id == stop.itemID
                    and label == stop.itemTarget and count == stop.done and required == stop.total)
                if selected and not missing and count < required then
                    missing = { id = item.id, name = label, count = count, required = required,
                        link = item.link, texture = item.texture }
                end
            end
        end
    end
    if matched == #items then return missing end
end

function Forever.collectionRoute(snapshot, quest)
    local route = collectionRoutes[quest.id]
    local level = E.value(snapshot, "level")
    if not route or not E.integer(level) or level < route.minimumLevel or not quest.ordinaryFrequency
        or (quest.groupSize ~= 0 and quest.groupSize ~= 1) or quest.elite ~= false then return end
    local item = quest.ready == false and Forever.collectionItem(snapshot, quest.id)
    local stop = quest.ready == true and route.handIn or (item and route.objectives)
    if not stop then return end
    local location = quest.location
    if not (location and location.point) then
        local point = mapPoint(stop.map, stop.x, stop.y)
        if not point then return end
        location = { name = stop.name, point = point, reviewed = true }
    end
    if location.point.map == stop.map then
        for _, crossing in ipairs(route.approaches) do
            if crossing.map == snapshot.playerMap and crossing.to == stop.map then
                local point = mapPoint(crossing.map, crossing.x, crossing.y)
                if point then
                    location.road = { point = point, name = crossing.name, toward = mapLabel(stop.map) or stop.name }
                end
                break
            end
        end
    end
    return location, item
end

local function countedQuestItems(api, id, targets, token, quantities, checkCounts)
    local rows = readOne(api.GetQuestObjectives, id)
    if checkCounts and (not rows or (type(rows) == "table" and #rows == 0)) then return nil, "missing" end
    if type(rows) ~= "table" then return end
    local includesToken = token and #rows == #targets + 1
    if #rows ~= #targets and not includesToken then return end
    local locale = (token or quantities) and read(GetLocale)
    local english = locale == "enUS" or locale == "enGB"
    local names = {}
    local function addName(target)
        local itemName = read(C_Item and C_Item.GetItemNameByID, target.item) or (english and target.name)
        if type(itemName) ~= "string" or not name(itemName) or names[itemName] then return end
        names[itemName] = target
        return true
    end
    for _, target in ipairs(targets) do
        if not addName(target) then
            if checkCounts then return nil, "names", rows end
            return
        end
    end
    if includesToken and not addName(token) then return end
    local completion = {}
    for index = 1, #rows do
        local row = plain(rows[index])
        local itemName, textCount, textRequired = itemObjectiveLabel(field(row, "text", "string"))
        local target = itemName and names[itemName]
        local item = target and target.item
        local required = quantities and target and target.quantity or 1
        local count = field(row, "numFulfilled", "number")
        if checkCounts and not item then return nil, "names", rows end
        if not item or completion[item] ~= nil or field(row, "type", "string") ~= "item"
            or field(row, "numRequired", "number") ~= required or not E.integer(count) or count > required
            or ((token or quantities or checkCounts) and textCount and (textCount ~= count or textRequired ~= required))
            or field(row, "finished", "boolean") ~= (count == required) then return end
        completion[item] = count == required
    end
    return completion
end

function Forever.exchangeObjectives(id, targets, token)
    if C_QuestLog then return countedQuestItems(C_QuestLog, id, targets, token) end
end

-- Request the full missing set together. The game may deliver a result
-- synchronously, so mark each ID before calling it. Never cache progress.
-- A current visit or preparation shortcut does not establish a persistent
-- calendar identity. Never pass the mode-free observation to the scheduler.
local function weeklyGuidance(snapshot, period)
    local week = snapshot.weeklyWindow
    if period.mode ~= nil or not week then return period end
    local now = readOne(GetServerTime)
    local left = readOne(C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset)
    local current = {}
    if E.integer(now) and now >= week and Forever.weeklyWindow() == week
        and E.integer(left) and left > 0 and readOne(GetServerTime) == now then
        local margin = app.QuestCalendar.dailyClockMargin
        if left > margin then current.boundary, current.resetIn = week, left end
        if E.finite(snapshot.observedAt) then current.recheckAt = snapshot.observedAt + left + margin + 1 end
    end
    return current
end

local function weeklyItems(api, id, targets, context, week, period)
    local counts, issue, rows = countedQuestItems(api, id, targets, nil, nil, true)
    local items = C_Item
    if counts or not items or not period or period.boundary ~= week
        or type(items.RequestLoadItemDataByID) ~= "function" then return counts, issue, rows end
    local batch = context.weeklyItems
    if not batch or batch.week ~= week then
        batch = { week = week }
        context.weeklyItems = batch
    end
    for _, target in ipairs(targets) do
        local item = target.item
        if not batch[item] and not name(readOne(items.GetItemNameByID, item))
            and readOne(items.IsItemDataCachedByID, item) == false then
            batch[item] = true
            readOne(items.RequestLoadItemDataByID, item)
        end
    end
    return nil, issue, rows
end

-- Use the client's own listing, filters and Post button. The dungeon catalog
-- identifies quest wings, never C_LFGList activity IDs.
-- Only a confirmed false permits a new selection. Nil means no access or
-- no trustworthy entry state.
local function weeklyPostActive()
    local api = C_LFGList
    local style = Enum and field(Enum.PremadeGroupFinderStyle, "Vanilla", "number")
    if not style or not api or readOne(api.GetPremadeGroupFinderStyle) ~= style then return nil, "style" end
    local allowed = readOne(C_LFGInfo and C_LFGInfo.CanPlayerUsePremadeGroup)
    if allowed ~= true then return nil, allowed == false and "locked" or "access unknown" end
    local posted = readOne(api.HasActiveEntryInfo)
    if type(posted) == "boolean" then return posted end
    return nil, "entry unknown"
end

local function weeklyListingQuest(snapshot, state)
    if not state or not snapshot or snapshot.worldReads ~= "enabled"
        or state.prefs.paused or state.prefs.content == "pvp" or E.value(snapshot, "groupSize") ~= 0 then return end
    if snapshot.questCoverage == "partial log" and not snapshot.partialWeekly then return nil, "partial log" end
    local remaining, unavailable = app.State.sessionRemaining(state, snapshot.serverTime)
    if unavailable or remaining == 0 or state.finish then return end
    local source = snapshot.weeklySource
    if source and (source.recovered or source.openOnly) then return source end
    local listing
    for _, quest in ipairs(snapshot.quests or {}) do
        local definition = app.Quests.weeklyDungeon[quest.id]
        if definition then
            local saved = state.accepted[quest.id]
            if listing or not saved or saved.rewarded or saved.removed or quest.failed or quest.task or not quest.weeklyWindow
                or quest.weeklyWindow ~= snapshot.weeklyWindow or saved.weeklyWindow ~= quest.weeklyWindow
                or quest.ready ~= false or quest.complete ~= false then return end
            if not quest.weeklyGuidance or quest.weeklyGuidance.boundary ~= quest.weeklyWindow then return nil, "reset" end
            if not quest.weeklyTarget then return nil, "objectives" end
            listing = { id = quest.id, week = quest.weeklyWindow, targets = definition.targets,
                counts = quest.weeklyObjectives, target = quest.weeklyTarget }
        end
    end
    if listing and readOne(IsInInstance) == false then return listing end
end

local function listingName(text)
    return type(text) == "string" and text:lower():gsub("[%s%p]", "") or nil
end

local function weeklyActivities(activities, listing)
    local selected, missing, covered = {}, {}, {}
    local uncertain = false
    for _, target in ipairs(listing.targets) do
        if listing.daily or listing.counts[target.item] == false then
            local exact, whole
            local expected = listingName(target.dungeon)
            local localized = listingName(read(GetLFGDungeonInfo, target.dungeonID))
            for id in pairs(activities) do
                local row = readOne(C_LFGList.GetActivityInfoTable, id)
                local map = field(row, "mapID", "number")
                local title = listingName(field(row, "fullName", "string"))
                local category = field(row, "categoryID", "number")
                if not E.integer(map) or not title or title == "" or not E.integer(category) or category == 0 then
                    uncertain = true
                end
                if category == 2 and title and (map == target.map or map == 0)
                    and field(row, "isHeroicActivity", "boolean") ~= true
                    and field(row, "isMythicActivity", "boolean") ~= true then
                    if title == expected then exact = exact and -1 or id
                    elseif localized and title == localized and map == target.map then
                        whole = whole and -1 or id
                    end
                end
            end
            local match = exact or whole
            if match == -1 then uncertain = true end
            if match and match > 0 then selected[match], covered[target.item] = true, true
            else missing[#missing + 1] = target.dungeon end
        end
    end
    return selected, missing, covered, uncertain
end

-- Read only the activity IDs. The native post can contain unrelated dungeons
-- or a wing that has been completed since the player posted.
local function weeklySearch(listing)
    local ids = field(readOne(C_LFGList.GetActiveEntryInfo), "activityIDs", "table")
    if not ids then return end
    local activities, posted = {}, {}
    for key, value in pairs(ids) do
        local id = plain(value)
        local index = plain(key)
        if not E.integer(index) or index == 0 or index > #ids
            or not E.integer(id) or id == 0 or activities[id] then return end
        activities[id] = true
        posted[#posted + 1] = id
    end
    if #posted == 0 or #posted ~= #ids then return end
    local selected, _, covered, uncertain = weeklyActivities(activities, listing)
    if not next(selected) then
        if uncertain or listing.daily then return nil, "no match" end
        local remaining = {}
        for _, target in ipairs(listing.targets) do
            if listing.counts[target.item] == false then remaining[#remaining + 1] = target.item end
        end
        if #remaining == 0 then return end
        table.sort(posted)
        return nil, "no match", table.concat(posted, ",") .. "/" .. table.concat(remaining, ",")
    end
    local filter = {}
    for id in pairs(selected) do filter[#filter + 1] = id end
    table.sort(filter)
    return { ids = filter, key = table.concat(filter, ","), covered = covered }
end

function Forever.postedDailyTargets(targets)
    if weeklyPostActive() ~= true then return end
    local search = weeklySearch({daily=true, targets=targets})
    return search and search.covered or {}
end

local function weeklyBrowserReady(frame)
    return frame and type(frame.SetSelectedSearchActivities) == "function"
        and frame.CategoryDropdown and frame.ActivityDropdown and type(LFGVanilla_ShowFrame) == "function"
end

-- OnShow loads the current post into the native editor. Preserve hidden edits.
local function canViewWeeklyPost(frame)
    return (not frame and type(GroupFinderVanillaStyle_LoadUI) == "function")
        or (frame and type(frame.IsVisible) == "function" and type(LFGVanilla_ShowFrame) == "function"
            and (not frame.dirty or readOne(frame.IsVisible, frame) == true))
end

function Forever.weeklyListing(snapshot, state, daily)
    local listing, reason
    if daily then listing = daily
    else listing, reason = weeklyListingQuest(snapshot, state) end
    if not listing then return nil, reason end
    local posted, access = weeklyPostActive()
    -- The optional Vanilla shortcut cannot displace ordinary preparation
    -- on a client without this Group Finder interface.
    if access == "style" then return nil, access end
    if daily and posted == false and not canViewWeeklyPost(LFGListingFrame) then return nil, "browser" end
    if posted == nil then return nil, access, listing end
    if listing.openOnly then
        if posted and not canViewWeeklyPost(LFGListingFrame) then return nil, "browser", listing end
        listing.posted = posted
        return listing, "open"
    end
    if posted then
        listing.search, reason, listing.reviewKey = weeklySearch(listing)
        if listing.reviewKey and canViewWeeklyPost(LFGListingFrame) then
            listing.openOnly, listing.posted = true, true
            return listing, reason
        end
        if LFGBrowseFrame then
            if not weeklyBrowserReady(LFGBrowseFrame) then return nil, "browser", listing end
        elseif type(GroupFinderVanillaStyle_LoadUI) ~= "function" then return nil, "browser", listing end
        if not listing.search then return nil, reason or "entry unknown", listing end
    end
    return listing, posted and "browse" or "join"
end

local function browseWeeklyListing(listing)
    if not LFGBrowseFrame and type(GroupFinderVanillaStyle_LoadUI) == "function" then GroupFinderVanillaStyle_LoadUI() end
    local frame = LFGBrowseFrame
    if not weeklyBrowserReady(frame) or weeklyPostActive() ~= true then return end
    if not frame:IsVisible() then LFGVanilla_ShowFrame(2) end
    if not frame:IsVisible() or weeklyPostActive() ~= true then return end
    local search = weeklySearch(listing)
    if not search or search.key ~= listing.search.key then return end
    if frame.searching then return "Group Finder is already searching." end
    -- This native method starts the search itself. Never call it on refresh.
    frame:SetSelectedSearchActivities(search.ids)
    local values = frame.ActivityDropdown.selectedValues
    if not frame:IsVisible() or frame.CategoryDropdown:GetValue() ~= 2
        or type(values) ~= "table" or #values ~= #search.ids then return end
    for _, id in ipairs(search.ids) do if not frame.ActivityDropdown:ValueIsSelected(id) then return end end
    return "Choose a group in Group Finder."
end

function Forever.openWeeklyListing(listing)
    if not listing or Forever.travelState() ~= false or Forever.weeklyWindow() ~= listing.week
        or (not listing.daily and readOne(C_QuestLog.IsOnQuest, listing.id) ~= true)
        or readOne(GetNumGroupMembers) ~= 0
        or weeklyPostActive() ~= (listing.posted or listing.search ~= nil) then return end
    if listing.search then return browseWeeklyListing(listing) end
    if not LFGListingFrame and type(GroupFinderVanillaStyle_LoadUI) == "function" then GroupFinderVanillaStyle_LoadUI() end
    local frame = LFGListingFrame
    if not frame or type(LFGVanilla_ShowFrame) ~= "function" then return end
    if listing.openOnly then
        if listing.posted and (not canViewWeeklyPost(frame) or weeklyPostActive() ~= true) then return end
        if listing.reviewKey then
            local _, _, key = weeklySearch(listing)
            if key ~= listing.reviewKey then return end
        end
        if not frame:IsVisible() then LFGVanilla_ShowFrame(1) end
        if frame:IsVisible() then return "Group Finder opened. Your selections are unchanged." end
        return
    end
    local draft = frame.dirty or frame:IsAnyActivitySelected()
    -- Closing the parent can leave the listing tab shown but invisible.
    if not frame:IsVisible() then LFGVanilla_ShowFrame(1) end
    if not frame:IsVisible() or weeklyPostActive() ~= false or readOne(LFGListingUtil_CanEditListing) ~= true then return end
    if draft or frame.dirty or frame:IsAnyActivitySelected() then
        return "Your existing LFG choices were kept."
    end
    frame:SetCategorySelection(2)
    local selected, missing = weeklyActivities(frame.activities, listing)
    if not frame:IsVisible() or weeklyPostActive() ~= false then return end
    -- The client can select category defaults even if no quest wing matched.
    frame:SetAllActivities(false, true)
    for id in pairs(selected) do frame:SetActivity(id, true, false, true) end
    LFGListingActivityView_UpdateActivities(frame.ActivityView)
    if not frame:IsVisible() or weeklyPostActive() ~= false then return end
    for id in pairs(selected) do if not frame:IsActivitySelected(id) then return end end
    for id, checked in pairs(frame.activities) do if checked and not selected[id] then return end end
    if #missing > 0 then return "No unique LFG match for " .. table.concat(missing, ", ") .. "." end
    if not next(selected) then return end
    if listing.daily then return "Dungeon selected. Confirm your role and post in Group Finder." end
    return "Weekly dungeons selected. Confirm your role and post in Group Finder."
end

-- These landmarks are only for meeting the party. They cannot start gate
-- timing, stand in for a native portal, or identify a wing from outside.
local meetingSites = {}
for _, site in ipairs(app.Pack.weeklyMeetingLandmarks) do meetingSites[site.instanceMap] = site end
local chain = app.Pack.dungeonSets.bodleyChain
meetingSites[app.Pack.weeklyDungeons.commonPortal.map] = chain.bodley.alternate
for _, site in ipairs({ chain.approaches.depths, chain.approaches.scholomance }) do meetingSites[site.instance] = site end

local function weeklyApproach(target, position, context, window)
    if not position then return end
    local point, approachName = Forever.publicDungeonApproach(target.map)
    if approachName then
        if not point then return end
        if position.map ~= point.map then
            -- Offer the destination to the travel planner until a local bearing is possible.
            return { point = point, gate = point, name = approachName }
        end
        local distance = app.Routes.distance(position, point)
        if not distance then return end
        if distance <= app.Routes.arrivalRange then
            context.weeklyGate = { item = target.item, map = position.map, window = window, group = context.groupOccurrence }
        end
        local gate = context.weeklyGate
        local reached = gate and gate.item == target.item and gate.window == window
        return { point = not reached and point or nil, gate = point, name = approachName }
    end
    if #app.Quests.weeklyMaps[target.map] == 1 or target.map == app.Pack.weeklyDungeons.commonPortal.map then
        local point, conflict = readInstanceEntrance(position, target.map)
        if point then return { point = point, gate = point } end
        if conflict then return end
        local site = meetingSites[target.map] or (target.dungeon == "The Shaper's Terrace" and app.Pack.tierOne.shaperApproach)
        if site then
            return { meetingPoint = mapPoint(site.map, site.x, site.y), meetingName = site.name }
        end
    end
end

-- Names can be unavailable on login. Never infer item identity from row
-- order. Check the totals and every name we can resolve against stock.
local function weeklyStock(targets, rows)
    local counts, known, needed = {}, {}, 0
    for _, target in ipairs(targets) do
        local stock = Forever.itemCount(target.item, true)
        if not stock then return nil, "inventory" end
        if stock == 0 then
            counts[target.item] = false
            needed = needed + 1
        end
        local label = rows and name(readOne(C_Item.GetItemNameByID, target.item))
        if label then known[label] = stock == 0 end
    end
    if rows then
        local seen = {}
        for _, row in ipairs(rows) do
            row = plain(row)
            local label, have, need = itemObjectiveLabel(field(row, "text", "string"))
            local count = field(row, "numFulfilled", "number")
            if not label or seen[label] or field(row, "type", "string") ~= "item"
                or field(row, "numRequired", "number") ~= 1 or (count ~= 0 and count ~= 1)
                or (have and (have ~= count or need ~= 1))
                or field(row, "finished", "boolean") ~= (count == 1)
                or (known[label] ~= nil and known[label] ~= (count == 0)) then return nil, "objectives" end
            seen[label] = true
            if count == 0 then needed = needed - 1 end
        end
        if needed ~= 0 then return nil, "objectives" end
    end
    return counts
end

-- A source for an item in the active log is useful even without a saved
-- weekly occurrence. Keep it out of quest progression and group approval.
function Forever.weeklySource(snapshot, state, plan, context)
    local direct = snapshot.weeklyPickupState == "direct"
    local party = snapshot.weeklyParty
    if not state or (not direct and snapshot.weeklyPickupState ~= "accepted") or snapshot.worldReads ~= "enabled"
        or state.prefs.goal or state.prefs.paused or state.pinned or state.finish or state.prefs.content == "pvp"
        or (state.flight and state.flight.pending) or snapshot.questDialogue or plan.itinerary
        or (snapshot.questCoverage ~= "visible log" and not snapshot.partialWeekly)
        or (not party and readOne(IsInInstance) ~= false) then return end
    local idle = not plan.current and plan.status and (plan.status.label == "No verified task" or plan.status.groupIdle)
    local work = plan.current or plan.deferredDungeon
    local solo = E.value(snapshot, "groupSize") == 0
    if not idle and not (solo and work) then return end
    if not solo and not ((party or snapshot.outdoorGroup) and readOne(IsInRaid) == false) then return end
    local quest
    for _, row in ipairs(snapshot.quests) do
        if app.Quests.weeklyDungeon[row.id] then
            if quest then return end
            quest = row
        end
    end
    if direct then
        -- Keep the direct read out of the journal, calendar and reward planner.
        local id = snapshot.partialWeekly
        if quest or not id or not solo or readOne(C_QuestLog.IsFailed, id) ~= false
            or readOne(C_QuestLog.IsComplete, id) ~= false or readOne(C_QuestLog.ReadyForTurnIn, id) == true then return end
        quest = { id = id, title = name(readOne(C_QuestLog.GetTitleForQuestID, id)) or "In Demand" }
    end
    if not quest then return end
    -- Preserve the ordinary party confirmation and any established run.
    local alternate = not direct and (quest.task or not quest.weeklyWindow)
    if (party or (idle and plan.status.groupIdle)) and (not alternate or snapshot.groupQuest) then return end
    -- Missing log fields can affect the shortcut even while another reward
    -- leads Auto. Leave its bearing and action alone. The usual listing
    -- path already has everything it needs when the weekly row is complete.
    local listingOnly = not idle and work.quest ~= quest.id
    if listingOnly then
        if not plan.current or (quest.weeklyTarget and quest.complete == false and not quest.task) then return end
    elseif not idle and (work.phase ~= "prepare" or work.label ~= "Prepare dungeon"
        or work.conflict or work.dungeonBudget
        or not (plan.current or (plan.status and plan.status.label == "Check dungeon time"))) then return end
    local saved, week = state.accepted[quest.id], snapshot.weeklyWindow
    if not saved and not direct then return end
    if saved and (saved.rewarded or saved.removed or state.progress[saved.key] or state.later[saved.key]
        or (week and saved.weeklyWindow and saved.weeklyWindow ~= week)) then return end
    local remaining, unavailable = app.State.sessionRemaining(state, snapshot.serverTime)
    if unavailable or remaining == 0 then return end
    local targets = app.Quests.weeklyDungeon[quest.id].targets
    local source = { id = quest.id, targets = targets, key = saved and saved.key, week = week, idle = idle, direct = direct,
        title = quest.title, remaining = remaining, solo = solo, listingOnly = listingOnly }
    local function stop(reason)
        source.issue = reason
        -- The listing tab can be opened without choosing activities. Only
        -- offer this when no other task is active and the reset is known.
        local unusual = quest.task or (not quest.weeklyWindow and not quest.weeklyFrequencyMissing)
        source.openOnly = idle and solo and not direct and source.resetIn ~= nil
            and (reason == "failed" or (unusual and (reason == "inventory" or reason == "objectives")))
        return source
    end
    local period = quest.weeklyGuidance or weeklyGuidance(snapshot,
        calendarPeriod("weekly", snapshot.build, E.value(snapshot, "gameMode"), snapshot.observedAt))
    source.recheckAt = period.recheckAt
    if not week or period.boundary ~= week or not period.resetIn then return stop("reset") end
    source.resetIn = period.resetIn
    if quest.failed == true then return stop("failed") end
    if quest.ready == true or quest.complete == true then
        if alternate and idle and not party and quest.ready == true and quest.complete == true
            and quest.failed == false and quest.requiredMoney == 0 then
            local where = quest.location
            local point = where and where.questWaypoint and where.point or snapshot.weeklyReturn
            if point and point.map == app.Pack.weeklyDungeons.handInMap then
                local done = weeklyItems(C_QuestLog, quest.id, targets, context, week, period)
                for _, entry in ipairs(targets) do
                    if not done or done[entry.item] ~= true then return stop("turn-in") end
                end
                source.returnPoint = point
                return source
            end
        end
        return stop("turn-in")
    end
    -- Calendar and task flags control progression. They do not change
    -- which bosses drop the items still needed by this exact active ID.
    local counts, issue, rows = quest.weeklyObjectives, quest.weeklyIssue, quest.weeklyRows
    if not quest.weeklyWindow or quest.ready ~= false then
        counts, issue, rows = weeklyItems(C_QuestLog, quest.id, targets, context, week, period)
    end
    if not direct and not counts and (issue == "missing" or issue == "names")
        and (quest.ready == false or quest.complete == false) then
        counts, issue = weeklyStock(targets, rows)
        if not counts then return stop(issue) end
        source.stock = true
    end
    if not counts then return stop("objectives") end
    if party then
        if source.stock or quest.complete ~= false or quest.ready ~= false or quest.failed ~= false then return end
        local wings = app.Quests.weeklyMaps[party.map]
        if wings and #wings > 1 and not snapshot.weeklyTargetWatch then
            snapshot.weeklyTargetWatch = true
            party.creature = Forever.creatureID("target")
        end
    end
    local target, inside = app.Quests.nextWeeklyTarget(app.Quests.weeklyDungeon[quest.id], counts, party)
    if party then
        if not inside then
            for _, entry in ipairs(targets) do
                if counts[entry.item] == true and app.Quests.inDungeonWing(entry, party) then
                    source.collected = entry
                    return source
                end
            end
            return
        end
        source.inside = {id=quest.id, location=quest.location, weeklyTarget=target, weeklyObjectives=counts}
        return source
    end
    if not target then return stop("turn-in") end
    source.counts, source.target = counts, target
    source.recovered = (idle or listingOnly) and solo
    if listingOnly then return source end
    if counts == quest.weeklyObjectives and quest.weeklyTarget then
        source.target, source.advantage = quest.weeklyTarget, quest.weeklyAdvantage
    else
        source.target, source.advantage = app.Planner.weeklyTarget(snapshot, targets, counts, target,
            remaining, period.resetIn)
    end
    return source
end

function Forever.weeklyKeyCount(snapshot, target)
    local entrance = app.Quests.weeklyEntrances[target.dungeon]
    if not entrance then return end
    if entrance.acquisition then
        local key = snapshot.dungeonKeys and snapshot.dungeonKeys[entrance.acquisition.id]
        return key and key.count
    end
    return Forever.itemCount(entrance.item)
end

function Forever.weeklySourceRoute(snapshot, source)
    -- A solo approach must never mark a party's gate reached.
    return weeklyApproach(source.target, E.value(snapshot, "position"), {}, source.week)
end

local function currentPvpObjective(api, id, preferFinished)
    local objectives = readOne(api.GetQuestObjectives, id)
    if type(objectives) ~= "table" or #objectives > 10 then return end
    local complete
    for _, objective in ipairs(objectives) do
        local row = plain(objective)
        local text = name(field(row, "text", "string"))
        local finished = field(row, "finished", "boolean")
        if text and #text <= 240 and type(finished) == "boolean" then
            local count = field(row, "numFulfilled", "number")
            local total = field(row, "numRequired", "number")
            local first, last, sentence = text:match("^%s*(%d+)%s*/%s*(%d+)%s+(.+)$")
            if not sentence then
                sentence, first, last = text:match("^(.+)%s+%(?(%d+)%s*/%s*(%d+)%)?%s*$")
            end
            local consistent = not first or (tonumber(first) == count and tonumber(last) == total)
            local measured = E.integer(count) and E.integer(total) and total > 0 and count <= total
                and finished == (count == total) and consistent
            local observation = {
                text = sentence and sentence:gsub("[:%s]+$", "") or text,
                count = measured and count or nil,
                total = measured and total or nil,
                complete = #objectives == 1 and measured and finished or nil,
            }
            if finished == preferFinished then return observation end
            if observation.complete then complete = observation end
        end
    end
    return complete
end

local function currentJourneyRewards(id)
    local rows = read(C_QuestLog.GetQuestRewardCurrencies, id)
    if type(rows) ~= "table" or #rows > 16 then return end
    local honor = app.Pack.pvpInsignia.honorCurrency
    local rank = app.Pack.pvpJourney.rankCurrency
    local rewards, seen = {}, {}
    for _, row in ipairs(rows) do
        local currency = field(plain(row), "currencyID", "number")
        local key = currency == honor and "honor" or currency == rank and "rankPoints"
        if key then
            local amount = field(row, "totalRewardAmount", "number")
            if not seen[key] and E.integer(amount) and amount > 0 then
                local container = plain(read(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyContainerInfo, currency, amount))
                local display = field(container, "displayAmount", "number")
                if currency == honor and not container then display = amount end
                if E.integer(display) and display > 0 then
                    rewards[key] = display
                    local icon = field(container, "icon", "number")
                    if not (E.integer(icon) and icon > 0) then
                        local info = read(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, currency)
                        if field(info, "currencyID", "number") == currency then icon = field(info, "iconFileID", "number") end
                    end
                    if E.integer(icon) and icon > 0 then rewards[key .. "Icon"] = icon end
                end
            else
                rewards[key] = nil
                rewards[key .. "Icon"] = nil
            end
            seen[key] = true
        end
    end
    if next(rewards) then return rewards end
end

-- GetRequiredMoney() uses the selected quest. Never change selection,
-- fall through a protected read, or apply another quest's price.
local function questCharge(api, id, ready)
    if type(api.GetRequiredMoney) ~= "function" then return nil, "unavailable" end
    local ok, amount = pcall(api.GetRequiredMoney, id)
    if not ok then return nil, "failed" end
    if issecretvalue and issecretvalue(amount) then return nil, "unreadable" end
    if type(amount) ~= "nil" then
        if E.integer(amount) then return amount end
        return nil, "unreadable"
    end
    if ready ~= true or readOne(api.GetSelectedQuest) ~= id then return nil, "missing" end
    local first = readOne(api.GetRequiredMoney)
    if not E.integer(first) or readOne(api.GetSelectedQuest) ~= id then return nil, "unstable" end
    local second = readOne(api.GetRequiredMoney)
    if first ~= second or readOne(api.GetSelectedQuest) ~= id then return nil, "unstable" end
    return first, "selected"
end

-- Frequency is optional. Only a current acceptance or an explicit weekly
-- row can start this evidence. A saved occurrence alone cannot supply it.
function Forever.rememberWeekly(context, snapshot, id, week)
    local mode = E.value(snapshot, "gameMode")
    if week and snapshot.weeklyWindow == week and E.integer(mode) then
        context.weeklyProof = context.weeklyProof or {}
        context.weeklyProof[id] = { week = week, build = snapshot.build, mode = mode }
    end
end

local function questSnapshot(playerMap, prefs, snapshot, limit, context, detail)
    local priorWeekly = context.weeklyProof
    context.weeklyProof = nil
    local api = C_QuestLog
    local result = {}
    if not api then return result, "unknown" end
    local shown, total = read(api.GetNumQuestLogEntries)
    if not E.integer(shown) or not E.integer(total) then return result, "unknown" end
    local frequency, daily = weeklyFrequency(), dailyFrequency()
    local week, followUp = snapshot.weeklyWindow, snapshot.tradeFollowUp
    local periods = { daily = snapshot.dailyWindow }
    local ordinary = Enum and Enum.QuestFrequency and plain(Enum.QuestFrequency.Default)
    local mapPOIs, questStarts, pickupPoints = {}, {}, {}
    -- Share confirmed map metadata only for this log scan. Each quest owns its point.
    local maps = {}
    local hasRoom = E.integer(limit) and total < limit
    local pinnedOffer = context.pinnedQuestOffer
    local pickupOrigin = (hasRoom or pinnedOffer) and (not prefs.goal or prefs.goal == "quests" or prefs.goal == "legacy")
        and not snapshot.questDialogue and E.value(snapshot, "position")
    local dailyScope = prefs.content ~= "pvp" and prefs.goal ~= "legacy"
    local dailyStartAllowed = dailyScope and snapshot.dailyWindow.boundary
    local rows = playerMap and read(api.GetQuestsOnMap, playerMap)
    if type(rows) == "table" then
        for index = 1, math.min(#rows, 300) do
            local poi = plain(rows[index])
            local id = field(poi, "questID", "number")
            if E.integer(id) and field(poi, "mapID", "number") == playerMap then
                local inProgress = field(poi, "inProgress", "boolean")
                local isStart = field(poi, "isQuestStart", "boolean")
                local journey = app.Quests.pvpJourney[id]
                local chainEntry = app.Quests.chainByID[id]
                local isDaily = not journey and field(poi, "isDaily", "boolean")
                local detailStart = detail and dailyScope and detail.id == id and isDaily == true
                if inProgress == true and isStart == false then
                    local point = mapPoint(playerMap, field(poi, "x", "number"), field(poi, "y", "number"), nil, maps)
                    local prior = mapPOIs[id]
                    if prior == nil then
                        mapPOIs[id] = point or false
                    elseif prior and (not point or prior.x ~= point.x or prior.y ~= point.y) then
                        mapPOIs[id] = false
                    end
                elseif inProgress == false and isStart == true and (chainEntry or app.Twilight.quests[id]) then
                    local label = mapLabel(playerMap, maps)
                    local point = mapPoint(playerMap, field(poi, "x", "number"), field(poi, "y", "number"), nil, maps)
                    local prior = questStarts[id]
                    local conflicting = prior == false or not point or (prior and (prior.point.x ~= point.x or prior.point.y ~= point.y))
                    if (app.Twilight.quests[id] and prior ~= nil) or (chainEntry and chainEntry.chain.rewardItem and conflicting) then
                        questStarts[id] = false
                    elseif label and point then
                        questStarts[id] = { name = label, point = point }
                    end
                elseif ((pickupOrigin and (hasRoom or id == pinnedOffer)) or detailStart or app.Reputation.introductions[id]) and id > 0
                    and inProgress == false and isStart == true
                    and not (app.Quests.weeklyDungeon[id] or app.Quests.pvpMarkQuests[id])
                    and (journey or isDaily == false or (isDaily == true and (dailyStartAllowed or detailStart)))
                    and field(poi, "isCombatAllyQuest", "boolean") == false and field(poi, "isMeta", "boolean") == false
                    and field(poi, "isMapIndicatorQuest", "boolean") == false then
                    local x, y = field(poi, "x", "number"), field(poi, "y", "number")
                    local point
                    if pickupOrigin then
                        point = E.point(playerMap, x, y)
                        if point then point.width, point.height = pickupOrigin.width, pickupOrigin.height end
                    else
                        point = mapPoint(playerMap, x, y, nil, maps)
                    end
                    local previous = pickupPoints[id]
                    if previous == nil then
                        pickupPoints[id] = point and { point = point, daily = isDaily == true } or false
                    elseif previous and (previous.daily or isDaily == true or not point
                        or point.x ~= previous.point.x or point.y ~= previous.point.y) then
                        pickupPoints[id] = false
                    end
                end
            end
        end
    end
    for index = 1, math.min(shown, 300) do
        local info = readOne(api.GetInfo, index)
        local id = field(info, "questID", "number")
        local title = name(field(info, "title", "string"))
        if E.integer(id) and id > 0 and title and field(info, "isHeader", "boolean") == false
            and field(info, "isHidden", "boolean") == false and Forever.questActive(id) == true then
            local recurs = field(info, "frequency", "number")
            local weekly = app.Quests.weeklyDungeon[id]
            local window = weekly and frequency and recurs == frequency and week or nil
            local proof = weekly and priorWeekly and priorWeekly[id]
            local omitted = proof and week and frequency and proof.week == week
                and proof.build == snapshot.build and proof.mode == E.value(snapshot, "gameMode")
                and type(info.frequency) == "nil"
            local calendar = not weekly and calendarKind(recurs, daily, frequency)
            if window or omitted then calendar = "weekly" end
            if calendar and not periods[calendar] then
                periods[calendar] = calendarPeriod(calendar, snapshot.build, E.value(snapshot, "gameMode"),
                    snapshot.observedAt)
            end
            if (window or omitted) and periods.weekly.boundary == week then
                window = week
                Forever.rememberWeekly(context, snapshot, id, week)
            end
            local ready = readOne(api.ReadyForTurnIn, id)
            local complete = readOne(api.IsComplete, id)
            local requiredMoney, chargeRead = questCharge(api, id, ready)
            if window and not periods.guidance then
                periods.guidance = weeklyGuidance(snapshot, periods.weekly)
                snapshot.weeklyGiverRecheck = periods.guidance.recheckAt
            end
            local currentObjectives, weeklyIssue, weeklyRows
            if window and ready == false then
                currentObjectives, weeklyIssue, weeklyRows = weeklyItems(api, id, weekly.targets,
                    context, window, periods.guidance)
            end
            local party = snapshot.weeklyParty
            local wings = party and app.Quests.weeklyMaps[party.map]
            if currentObjectives and wings and #wings > 1 and not snapshot.weeklyTargetWatch then
                for _, target in ipairs(weekly.targets) do
                    if target.map == party.map and currentObjectives[target.item] == false then
                        snapshot.weeklyTargetWatch = true
                        party.creature = Forever.creatureID("target")
                        break
                    end
                end
            end
            local nextTarget, inside = app.Quests.nextWeeklyTarget(weekly, currentObjectives, party)
            local advantage, autoItem
            if nextTarget and not party and not prefs.goal and prefs.content ~= "pvp" and not prefs.paused
                and complete == false and periods.guidance.boundary == window then
                local agreed = snapshot.groupQuest == id and context.weeklyPartyItem
                if agreed and currentObjectives[agreed] == false then
                    -- Moving through another dungeon's zone cannot change the agreed wing.
                    for _, target in ipairs(weekly.targets) do
                        if target.item == agreed then nextTarget, autoItem = target, agreed break end
                    end
                elseif not snapshot.groupQuest then
                    local remaining, unavailable = app.State.sessionRemaining(
                        { prefs = prefs, playWindow = context.autoPlayWindow }, snapshot.serverTime)
                    if not unavailable then
                        nextTarget, advantage = app.Planner.weeklyTarget(snapshot, weekly.targets,
                            currentObjectives, nextTarget, remaining, periods.guidance.resetIn)
                        if advantage then autoItem = nextTarget.item end
                    end
                end
            end
            if weekly and nextTarget and (snapshot.outdoorGroup or inside) and readOne(IsInRaid) == false then
                snapshot.weeklyPartyQuest = id
            end
            if snapshot.groupQuest == id and context.weeklyPartyItem and nextTarget
                and nextTarget.item ~= context.weeklyPartyItem then
                snapshot.groupQuest, context.groupQuest, context.weeklyGate = nil, nil, nil
            end
            local weeklyKeyCount = nextTarget and not inside and Forever.weeklyKeyCount(snapshot, nextTarget) or nil
            local tradeFollowUp = followUp and id == followUp.id and followUp.active == true and oneTimeFrequency(info)
            local entry = app.Quests.chainByID[id]
            local journey = app.Quests.pvpJourney[id]
            local authored = entry and entry.quest
            local tag = not (entry or weekly or journey) and field(readOne(api.GetQuestTagInfo, id), "tagID", "number")
            local trivial
            local openHandIn = prefs.goal == "quests" and snapshot.questDialogue and ready == true
            if (not prefs.goal or openHandIn) and not (entry or weekly or calendar or journey) then
                trivial = readOne(api.IsQuestTrivial, id)
            end
            local required = authored and authored.objectiveCount
            local handInReady, handInCounts
            if authored and authored.handInItems then
                handInReady, handInCounts = carriedQuestItems(authored.handInItems)
            end
            local supplies = authored and authored.objectiveSupplies
            local suppliesReady, supplyCounts, supplyContainerCount
            if supplies and ready == false and handInReady ~= true then
                suppliesReady, supplyCounts = carriedQuestItems(supplies.items)
                if supplies.container and suppliesReady ~= true then
                    supplyContainerCount = Forever.itemCount(supplies.container)
                end
            end
            local location, absent = questLocation(id, api, ready == false and mapPOIs or {}, maps,
                (entry and entry.chain.camp) or (id == app.Watchers.owlQuest and app.Watchers.chain.camp))
            local quest = {
                id = id,
                title = title,
                ready = ready,
                complete = complete,
                failed = readOne(api.IsFailed, id),
                task = field(info, "isTask", "boolean"),
                trivial = trivial,
                groupSize = field(info, "suggestedGroup", "number"),
                dungeonTag = dungeonTag(tag) or nil,
                elite = readOne(api.IsEliteQuest, id),
                ordinaryFrequency = E.integer(ordinary) and recurs == ordinary or nil,
                calendar = not weekly and calendar and periods[calendar] or nil,
                weeklyDeadline = window and periods.weekly or nil,
                weeklyFrequencyMissing = weekly and type(info.frequency) == "nil" or nil,
                weeklyGuidance = window and periods.guidance or nil,
                weeklyWindow = window,
                weeklyObjectives = currentObjectives,
                weeklyIssue = weeklyIssue, weeklyRows = weeklyRows,
                weeklyTarget = nextTarget,
                weeklyAdvantage = advantage,
                weeklyAutoItem = autoItem,
                weeklyInside = inside,
                weeklyApproach = nextTarget and not inside and snapshot.groupQuest == id
                    and weeklyApproach(nextTarget, E.value(snapshot, "position"), context, window) or nil,
                weeklyKeyCount = weeklyKeyCount,
                pvpObjective = journey and prefs.content ~= "pve"
                    and currentPvpObjective(api, id, ready == true or complete == true) or nil,
                journeyRewards = journey and prefs.content ~= "pve" and currentJourneyRewards(id) or nil,
                location = location,
                requiredMoney = requiredMoney, chargeRead = chargeRead,
                money = (prefs.goal == "gold" or (not prefs.goal and ready == true and requiredMoney == 0))
                    and readOne(GetQuestLogRewardMoney, id) or nil,
                rewardItems = app.Gear.questReward[id] and guaranteedRewards(id) or nil,
                remaining = required and objectiveRemaining(api, id, required) or nil,
                carriesHandInItems = handInReady,
                handInCounts = handInCounts,
                carriesObjectiveSupplies = suppliesReady,
                supplyCounts = supplyCounts,
                supplyContainerCount = supplyContainerCount,
                tradeFollowUp = tradeFollowUp,
            }
            if absent and mapPOIs[id] == nil and not (entry or weekly or journey or prefs.goal or snapshot.questDialogue)
                and prefs.content ~= "pvp" and type(api.GetNextWaypointForMap) == "function" then
                quest.mapMarker = currentMapMarker(api, quest, snapshot, maps)
            end
            if app.Questie and (absent or (location and (location.point or location.questWaypoint)))
                and not (entry or weekly or journey or quest.mapMarker) and mapPOIs[id] ~= false
                and prefs.content ~= "pvp" then
                quest.databaseStop = app.Questie.destination(quest, snapshot, maps)
            end
            local timedObjective = not (journey or weekly or (authored and (authored.group or supplies or authored.handInItems)))
                and ((quest.calendar and quest.calendar.boundary) or (entry and entry.chain.rewardItem))
                and (context.questTiming and context.questTiming[id] or (context.questTimingHistory and prefs.sessionSeconds))
            if not weekly and (not entry or timedObjective) then
                local listedPoint = quest.databaseStop and quest.databaseStop.point
                local compareListed = not prefs.goal and (prefs.sessionSeconds or (listedPoint and not location
                    and (app.Routes.distance(E.value(snapshot, "position"), listedPoint) or math.huge) <= app.Routes.serviceRange))
                local shareable, progress = questStopEvidence(api, quest, timedObjective, compareListed)
                quest.timingObjective = progress
                quest.shareable = not entry and shareable or nil
            end
            if not entry and not weekly then
                quest.trackerItem = questTrackerItem(api, index, quest)
            end
            result[#result + 1] = quest
        elseif id and app.Quests.weeklyDungeon[id] then
            -- Never recover an explicitly hidden or rejected row by ID.
            snapshot.rejectedWeekly = true
        end
    end
    local coverage = #result == total and shown <= 300 and "visible log" or "partial log"
    snapshot.missingQuestRows = #result < total and shown <= 300
    if next(pickupPoints) then
        local label = mapLabel(playerMap, maps)
        snapshot.ordinaryStarts = {}
        for id, start in pairs(pickupPoints) do
            local point = start and start.point
            if detail and detail.id == id and point and start.daily then detail.daily = true end
            if label and point and not start.daily and app.Reputation.introductions[id] then
                questStarts[id] = { name = label, point = point }
            end
            local distance = pickupOrigin and coverage == "visible log" and point and app.Routes.distance(pickupOrigin, point)
            local journey = app.Quests.pvpJourney[id]
            if label and distance and distance <= app.Quests.pickupRange then
                local eligible = journey and prefs.content ~= "pve" and currentJourneyOffer(id)
                    and read(api.IsQuestFlaggedCompleted, id) == false
                local ordinary = not journey and read(api.IsQuestTrivial, id) == false
                    and ((start.daily and recurringPickup(id))
                        or (not start.daily and ordinaryPickup(id) and questFlagClear(api.GetQuestTagInfo, id)))
                if eligible or ordinary then
                    local title = name(read(api.GetTitleForQuestID, id))
                    if title then
                        local giverName = eligible and identifyJourneyGiver(point)
                        snapshot.ordinaryStarts[id] = { name = giverName or label, point = point, distance = distance, title = title,
                            daily = start.daily or nil }
                    end
                end
            end
        end
    end
    return result, coverage, total, questStarts
end

local function acceptReady()
    local button = plain(QuestFrameAcceptButton)
    return read(QuestGetAutoAccept) == false and read(field(button, "IsVisible", "function"), button) == true
        and read(field(button, "IsEnabled", "function"), button) == true
end

local function questOffers(context, playerMap)
    local offers, weeklies = {}, {}
    local rows, visible, detail
    local frequency = weeklyFrequency()
    local function capture(id, title, currentWeeklyOffer, fromDetail)
        if not id or not title then return end
        local entry = app.Quests.chainByID[id]
        if entry and not entry.followUp then
            if entry.chain == app.Watchers.chain and not app.Watchers.offer(id, fromDetail, playerMap) then return end
            if entry.chain.rewardItem and not fromDetail and (not visible or detail) then return end
            offers[id] = { title = title }
            if entry.chain.rewardItem and fromDetail then offers[id].ready = acceptReady() end
        elseif app.Quests.weeklyDungeon[id] and currentWeeklyOffer and read(C_QuestLog.IsOnQuest, id) == false then
            weeklies[id] = { title = title }
        end
    end
    if context.questDetail and QuestFrameDetailPanel
        and read(function() return QuestFrameDetailPanel:IsVisible() end) == true then
        local id = Forever.eventQuestID(read(GetQuestID))
        local title = read(GetTitleText)
        detail = { id = id, title = title }
    end
    if context.gossip then
        visible = GossipFrame and read(function() return GossipFrame:IsVisible() end) == true
        rows = read(C_GossipInfo and C_GossipInfo.GetAvailableQuests)
        if type(rows) == "table" then
            for index = 1, math.min(#rows, 50) do
                local entry = plain(rows[index])
                local id = field(entry, "questID", "number")
                local title = name(field(entry, "title", "string"))
                local recurs = field(entry, "frequency", "number")
                capture(id, title, visible and (recurs == nil or recurs == frequency))
            end
        end
    end
    if detail then
        capture(detail.id, name(detail.title), true, true)
    end
    return offers, weeklies, visible, rows, detail
end

-- Only the current gossip page can substitute for a missing turn-in point.
local function conversationHandIns(offers)
    if type(offers) ~= "table" or #offers > 50 then return end
    local active = readOne(field(C_GossipInfo, "GetActiveQuests", "function"))
    if type(active) ~= "table" or #active == 0 or #active > 50 then return end
    local titles, seen = {}, {}
    for _, rows in ipairs({ offers, active }) do
        for index = 1, #rows do
            local row = plain(rows[index])
            local id = Forever.eventQuestID(field(row, "questID", "number"))
            if not id or seen[id] then return end
            seen[id] = true
            if rows == active and field(row, "isComplete", "boolean") == true
                and field(row, "isIgnored", "boolean") == false and field(row, "isTrivial", "boolean") == false
                and oneTimeFrequency(row) and not (issecretvalue and issecretvalue(row.repeatable))
                and (row.repeatable == nil or row.repeatable == false) then
                titles[id] = name(field(row, "title", "string"))
            end
        end
    end
    return titles
end

local function weeklyMenu(snapshot, context, visible, rows)
    local menu = context.weeklyMenu
    local npc = read(UnitGUID, "npc")
    local mode = E.value(snapshot, "gameMode")
    if not visible then return menu end
    if not menu then
        menu = { npc = npc, map = snapshot.playerMap, mode = mode, week = snapshot.weeklyWindow, rows = {} }
        context.weeklyMenu = menu
    end
    if menu.npc ~= npc or menu.map ~= snapshot.playerMap or menu.mode ~= mode or menu.week ~= snapshot.weeklyWindow then
        return menu
    end
    local frequency = weeklyFrequency()
    local seen, offers = {}, {}
    if frequency and type(rows) == "table" then
        local count = read(C_GossipInfo and C_GossipInfo.GetNumAvailableQuests)
        local complete = count == #rows and count <= 50
        for index = 1, math.min(#rows, 50) do
            local row = plain(rows[index])
            local id = Forever.eventQuestID(field(row, "questID", "number"))
            if id then
                if field(row, "frequency", "number") == frequency then
                    local eligible = complete and not seen[id] and field(row, "isTrivial", "boolean") == false
                        and field(row, "isIgnored", "boolean") == false and field(row, "isLegendary", "boolean") == false
                        and field(row, "isMeta", "boolean") == false and field(row, "isComplete", "boolean") ~= true
                    offers[id] = eligible and name(field(row, "title", "string")) or false
                elseif offers[id] ~= nil then
                    offers[id] = false
                end
                seen[id] = true
            end
        end
    end
    menu.rows = offers
    return menu
end

local function ordinaryOffers(snapshot, context, visible, rows, detail, allowRecurring)
    local offers = {}
    local giver = name(read(UnitName, "npc"))
    local frequency = allowRecurring and dailyFrequency()
    local menu = weeklyMenu(snapshot, context, visible, rows)
    local currentMenu = menu and type(menu.npc) == "string" and menu.npc == read(UnitGUID, "npc") and menu.map
        and menu.map == snapshot.playerMap and E.integer(menu.mode) and menu.mode == E.value(snapshot, "gameMode")
        and menu.week == snapshot.weeklyWindow
    if detail then
        local title = name(detail.title)
        local journey = app.Quests.pvpJourney[detail.id]
        local eligible = journey and currentJourneyOffer(detail.id) and read(GetQuestID) == detail.id
        local isDaily, observed = questFlag(QuestIsDaily)
        local dailyFlag = isDaily == true or isDaily == 1
        local listedWeekly = menu and menu.rows[detail.id]
        local weekly = allowRecurring and currentMenu and not dailyFlag and title and listedWeekly == title and recurringPickup(detail.id)
            and read(GetQuestID) == detail.id and questFlagClear(QuestFlagsPVP)
        local daily = allowRecurring and listedWeekly == nil and (dailyFlag or (not observed and detail.daily))
            and recurringPickup(detail.id) and read(GetQuestID) == detail.id and questFlagClear(QuestFlagsPVP)
        if title and (eligible or daily or weekly
            or (not journey and listedWeekly == nil and not (dailyFlag or detail.daily) and ordinaryPickup(detail.id))) then
            local ready = (journey or (questFlagClear(C_QuestLog.GetQuestTagInfo, detail.id) and questFlagClear(QuestFlagsPVP)))
                and acceptReady()
            offers[detail.id] = {
                title = title, giver = giver, ready = ready, daily = daily or nil, weekly = weekly or nil,
                journeyRewards = eligible and currentJourneyRewards(detail.id) or nil,
            }
        end
    elseif visible and type(rows) == "table" then
        local seen = {}
        for index = 1, math.min(#rows, 50) do
            local row = plain(rows[index])
            local id = Forever.eventQuestID(field(row, "questID", "number"))
            local title = name(field(row, "title", "string"))
            if id and seen[id] then
                offers[id] = nil
            elseif id then
                seen[id] = true
                if title and field(row, "isIgnored", "boolean") == false and field(row, "isLegendary", "boolean") == false
                    and field(row, "isMeta", "boolean") == false then
                    local repeatable = row.repeatable
                    local journey = app.Quests.pvpJourney[id]
                    local ordinary = not journey and field(row, "isTrivial", "boolean") == false
                        and (not issecretvalue or not issecretvalue(repeatable)) and repeatable ~= true and oneTimeFrequency(row)
                        and ordinaryPickup(id)
                    local daily = frequency and field(row, "frequency", "number") == frequency
                        and field(row, "isTrivial", "boolean") == false and recurringPickup(id)
                    local weekly = allowRecurring and currentMenu and menu.rows[id] == title and recurringPickup(id)
                    if ordinary or daily or weekly or (journey and currentJourneyOffer(id)) then
                        offers[id] = { title = title, giver = giver, daily = daily or nil, weekly = weekly or nil }
                    end
                end
            end
        end
    end
    return offers
end

local watchedQuestPanes = {}
local watchedAcceptButton

function Forever.watchQuestPanes(refresh)
    for _, frame in pairs({ plain(GossipFrame), plain(QuestFrameDetailPanel), plain(QuestFrameProgressPanel) }) do
        local hook = field(frame, "HookScript", "function")
        if hook and not watchedQuestPanes[frame] then
            watchedQuestPanes[frame] = pcall(hook, frame, "OnHide", refresh)
        end
    end
    -- The quest text animation can enable the native button without a quest event.
    local button = plain(QuestFrameAcceptButton)
    if button and button ~= watchedAcceptButton and type(hooksecurefunc) == "function" then
        watchedAcceptButton = button
        if field(button, "Enable", "function") then pcall(hooksecurefunc, button, "Enable", refresh) end
        if field(button, "Disable", "function") then pcall(hooksecurefunc, button, "Disable", refresh) end
    end
end

function Forever.creatureFromGUID(guid)
    if type(guid) == "string" then
        return tonumber(guid:match("^Creature%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)%-[^-]+$"))
    end
end

local function creatureID(unit)
    return Forever.creatureFromGUID(read(UnitGUID, unit))
end
Forever.creatureID = creatureID

local function currentOffer(gossip, rows, detail, id)
    if detail then return detail.id == id and name(detail.title) ~= nil end
    if not gossip or type(rows) ~= "table" or #rows > 50 then return false end
    local found = false
    for _, row in ipairs(rows) do
        row = plain(row)
        if field(row, "questID", "number") == id then
            if found or field(row, "isIgnored", "boolean") ~= false
                or not name(field(row, "title", "string")) then return false end
            found = true
        end
    end
    return found
end

local function matchesGiver(place, map, npc, party)
    if place.instance then
        if not party or party.map ~= place.instance then return false end
    elseif place.map ~= map and (not place.alternate or place.alternate.map ~= map) then
        return false
    end
    for _, id in ipairs(place.npcs) do if id == npc then return true end end
    return false
end

local function setQuestProgress(id, expected)
    local button, offer = plain(QuestFrameCompleteButton), C_QuestOffer
    local count = read(GetNumQuestItems)
    local items
    if count == expected and read(GetNumQuestCurrencies) == 0
        and read(offer and offer.GetHideRequiredItems) == false then
        items = requiredQuestItems(count)
    end
    local ready = read(IsQuestCompletable) == true and read(field(button, "IsVisible", "function"), button) == true
        and read(field(button, "IsEnabled", "function"), button) == true
    if read(GetQuestID) == id and read(function() return QuestFrameProgressPanel:IsVisible() end) == true then
        return { progress = id, items = items, ready = ready, cost = read(C_QuestLog.GetRequiredMoney, id) }
    end
end

local function availableSetOffer(gossip, rows, detail, id)
    local api = C_QuestLog
    return currentOffer(gossip, rows, detail, id) and read(api.IsOnQuest, id) == false
        and read(api.IsQuestDisabledForSession, id) == false and read(api.IsQuestTask, id) == false
end

Forever.currentQuestOffer = currentOffer
Forever.questProgress = setQuestProgress

function Forever.calendarMinute(value)
    local year, month = field(value, "year", "number"), field(value, "month", "number")
    local day = field(value, "monthDay", "number")
    local hour, minute = field(value, "hour", "number"), field(value, "minute", "number")
    if E.integer(year) and year >= 2000 and E.integer(month) and month >= 1 and month <= 12
        and E.integer(day) and day >= 1 and day <= 31 and E.integer(hour) and hour < 24
        and E.integer(minute) and minute < 60 then
        return year * 10000 + month * 100 + day, hour * 60 + minute, year, month, day
    end
end

function Forever.calendarDay()
    local calendar, clock = C_Calendar, C_DateAndTime
    if not calendar or not clock then return end
    local day, minute, year, month, dayOfMonth = Forever.calendarMinute(read(clock.GetCurrentCalendarTime))
    if not day then return end
    local view = read(calendar.GetMonthInfo, 0)
    local viewMonth, viewYear = field(view, "month", "number"), field(view, "year", "number")
    if not E.integer(viewMonth) or viewMonth < 1 or viewMonth > 12 or not E.integer(viewYear) then return end
    local offset = (year - viewYear) * 12 + month - viewMonth
    local count = read(calendar.GetNumDayEvents, offset, dayOfMonth)
    if E.integer(count) and count <= 64 then return calendar, offset, dayOfMonth, count, day, minute end
end

local function wristDialogue(snapshot, prefs, progress, gossip, rows, detail)
    if not app.DungeonWrist.selected(prefs) or not snapshot.questDialogue then return end
    local profile, aliases = app.DungeonWrist.profile(snapshot)
    if not profile or not matchesGiver(profile.giver, snapshot.playerMap, creatureID("npc")) then return end
    if progress then
        local id = Forever.eventQuestID(read(GetQuestID))
        if id and app.DungeonWrist.quests[id] == aliases then return setQuestProgress(id, 2) end
        return
    end

    local witnessed
    for _, id in ipairs(aliases) do
        if availableSetOffer(gossip, rows, detail, id) then
            if witnessed then return { ambiguous = true } end
            witnessed = id
        end
    end
    if witnessed then return { offer = witnessed, ready = detail and read(GetQuestID) == witnessed and acceptReady() } end
    if gossip and type(rows) == "table" and #rows == 0 then return { empty = true } end
end

local function setDialogue(snapshot, prefs, progress, gossip, rows, detail)
    if not app.DungeonWrist.selected(prefs) or not snapshot.questDialogue then return end
    local path = app.DungeonUpgrades.path(snapshot)
    local map, npc, party = snapshot.playerMap, creatureID("npc"), snapshot.setParty
    if not path or not npc then return end
    local current = progress and Forever.eventQuestID(read(GetQuestID))
    local witnessed, place
    for _, stage in ipairs(path) do
        if progress and matchesGiver(stage.handIn, map, npc, party) then
            for _, id in ipairs(stage.ids) do
                if id == current then return setQuestProgress(id, #app.DungeonUpgrades.variant(stage, id).items) end
            end
        elseif not progress and matchesGiver(stage.giver, map, npc, party) then
            place = stage.giver
            for _, id in ipairs(stage.ids) do
                if availableSetOffer(gossip, rows, detail, id) then
                    if witnessed then return { ambiguous = true } end
                    witnessed = id
                end
            end
        end
    end
    if witnessed then return { offer = witnessed, ready = detail and read(GetQuestID) == witnessed and acceptReady() } end
    if place and gossip and type(rows) == "table" and #rows == 0 then return { empty = true, place = place } end
end

local function reputationHandIn(material)
    local button = plain(QuestFrameCompleteButton)
    if read(IsQuestCompletable) ~= true or read(GetNumQuestItems) ~= 1 or read(GetNumQuestCurrencies) ~= 0
        or read(GetQuestMoneyToGet) ~= 0 or read(field(button, "IsVisible", "function"), button) ~= true
        or read(field(button, "IsEnabled", "function"), button) ~= true then return end
    local _, _, count = read(GetQuestItemInfo, "required", 1)
    local link = read(GetQuestItemLink, "required", 1)
    local _, id = app.Gear.itemReference(link)
    if count == material.quantity and id == material.item then return link end
end

local function reputationExchange(route, id, repeatable, dialogue, material)
    local api = C_QuestLog
    if read(api.IsAccountQuest, id) ~= false or read(api.IsRepeatableQuest, id) ~= repeatable
        or read(api.IsQuestDisabledForSession, id) ~= false then return end
    local isGiver = dialogue.map == route.map and dialogue.npc == route.giverID
    local exchange = {
        active = read(api.IsOnQuest, id),
        requiredMoney = read(api.GetRequiredMoney, id),
        offer = isGiver and currentOffer(dialogue.gossip, dialogue.rows, dialogue.detail, id),
        progress = isGiver and dialogue.progressID == id,
    }
    if material and exchange.progress and (exchange.requiredMoney == nil or exchange.requiredMoney == 0) then
        exchange.readyLink = reputationHandIn(material)
    end
    return exchange
end

local function barkskinSnapshot(snapshot, prefs, progress, gossip, rows, detail)
    local data = app.Pack.barkskin
    local focus, faction = prefs.goal, E.value(snapshot, "faction")
    if prefs.content == "pvp" or (focus and focus ~= "gear" and focus ~= "reputation" and focus ~= "quests")
        or (faction ~= "Alliance" and faction ~= "Horde")
        or snapshot.playerMap ~= data.giver.map or read(IsInInstance) ~= false then return end
    local rank, remaining = Forever.reputationStanding(data.faction)
    local scope = { map = data.giver.map, giverID = data.giver.id }
    local dialogue = { map = snapshot.playerMap, npc = snapshot.questDialogue and creatureID("npc"),
        progressID = progress and Forever.eventQuestID(read(GetQuestID)), gossip = gossip, rows = rows, detail = detail }
    return {
        rank = rank, remaining = remaining, panel = progress, acceptReady = detail and acceptReady(),
        intro = reputationExchange(scope, data.intro.id, false, dialogue),
        introComplete = Forever.characterQuestCompletion(data.intro.id, false),
        followUp = reputationExchange(scope, data.followUp.id, false, dialogue),
        followUpComplete = Forever.characterQuestCompletion(data.followUp.id, false),
        exchange = reputationExchange(scope, data.exchange.id, true, dialogue, data.beads),
    }
end

local function observedAura(spell, clock)
    local aura = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if type(aura) ~= "function" or not E.finite(clock) then return end
    local ok, value = pcall(aura, spell)
    if not ok or (issecretvalue and issecretvalue(value)) then return end
    if value == nil then return nil, true end
    local ends = field(value, "expirationTime", "number")
    if field(value, "spellId", "number") == spell and E.finite(ends) then
        return ends > clock and ends or nil, true
    end
end

function Forever.moteAuraChanged(snapshot)
    local seen = snapshot.unstableMagic
    if not (seen and seen.toolCount and seen.toolCount > 0) then return false end
    local ends, readable = observedAura(app.Pack.unstableMagic.aura, read(GetTime))
    return ends ~= seen.auraEnd or readable ~= seen.auraReadable
end

local function motesSnapshot(snapshot, prefs, progress, gossip, rows, detail)
    local focus = prefs.goal
    if prefs.content == "pvp" or (focus and focus ~= "reputation" and focus ~= "quests") then return end
    local faction = E.value(snapshot, "faction")
    if faction ~= "Alliance" and faction ~= "Horde" then return end
    local data = app.Pack.unstableMagic
    local side = data[faction]
    local api = C_QuestLog
    local starter = read(api.IsOnQuest, side.intro)
    local repeating = read(api.IsOnQuest, side.exchange)
    local tools = Forever.itemCount(side.tool)
    local localGiver = snapshot.playerMap == side.map and read(IsInInstance) == false
    if not (localGiver or starter == true or repeating == true or (E.integer(tools) and tools > 0)) then return end
    local stock, resource = Forever.handInStock(snapshot, prefs, data.item)
    local rank, remaining = Forever.reputationStanding(side.faction)
    local seen = {
        side = side, stock = stock, resource = resource, rank = rank, remaining = remaining,
        introComplete = Forever.characterQuestCompletion(side.intro, false),
        toolCount = tools,
    }
    local dialogue = { map = snapshot.playerMap, npc = localGiver and snapshot.questDialogue and creatureID("npc"),
        progressID = progress and Forever.eventQuestID(read(GetQuestID)), gossip = gossip, rows = rows, detail = detail }
    seen.panel = localGiver and dialogue.npc == side.giverID and snapshot.questDialogue
    seen.intro = reputationExchange(side, side.intro, false, dialogue, {item = data.item, quantity = data.introQuantity})
    seen.exchange = reputationExchange(side, side.exchange, true, dialogue, {item = data.item, quantity = data.repeatQuantity})
    local function objective(exchange, id, quantity)
        if exchange and exchange.active == true then
            local counts = countedQuestItems(api, id, {{item = data.item, name = data.itemName, quantity = quantity}}, nil, true)
            exchange.objectiveComplete = counts and counts[data.item]
        end
    end
    objective(seen.intro, side.intro, data.introQuantity)
    objective(seen.exchange, side.exchange, data.repeatQuantity)
    seen.acceptID = seen.panel and detail and acceptReady() and detail.id or nil
    if tools and tools > 0 then
        seen.auraEnd, seen.auraReadable = observedAura(data.aura, snapshot.observedAt)
        if not seen.auraEnd then
            local itemAPI = C_Item
            local start, duration, enabled = read(itemAPI and itemAPI.GetItemCooldown, side.tool)
            seen.toolReady = enabled == true and start == 0 and duration == 0
                and read(itemAPI and itemAPI.IsUsableItem, side.tool) == true
        end
    end
    seen.inFarm = Forever.partyMap() == data.farm.instance
    return seen
end

local function exactQuestMaterials(pane, materials)
    if not pane or not pane.items or not pane.ready or read(GetQuestMoneyToGet) ~= 0 then return false end
    for _, part in ipairs(materials) do
        local found = false
        for _, required in ipairs(pane.items) do
            if required.id == (part.id or part.item) and required.quantity == part.quantity then found = true end
        end
        if not found then return false end
    end
    return true
end

local function twilightSnapshot(snapshot, prefs, progress, gossip, rows, detail)
    local data, twilight = app.Pack.silithusTwilight, app.Twilight
    local focus, faction = prefs.goal, E.value(snapshot, "faction")
    if prefs.content == "pvp" or (focus and focus ~= "quests" and focus ~= "reputation" and focus ~= "gold"
        and (focus ~= "professions" or prefs.professionFocus))
        or E.value(snapshot, "level") ~= app.Pack.levelCap or (faction ~= "Alliance" and faction ~= "Horde")
        or read(IsInInstance) ~= false then return end
    local active = {}
    for _, quest in ipairs(snapshot.quests) do
        if twilight.quests[quest.id] then
            local eligible = quest.task == false and quest.failed == false and quest.elite ~= true
                and (not quest.groupSize or quest.groupSize <= 1)
            active[quest.id] = active[quest.id] == nil and eligible and quest or false
        end
    end
    local localZone = snapshot.playerMap == data.map
    if not localZone and not next(active) then return end
    local npc = localZone and snapshot.questDialogue and creatureID("npc")
    local progressID = npc and progress and Forever.eventQuestID(read(GetQuestID))
    local api, observed = C_QuestLog, {}
    observed.rank, observed.remaining = Forever.reputationStanding(data.faction)
    for _, profile in ipairs(data.quests) do
        local id = profile.id
        if (localZone or active[id]) and active[id] ~= false
            and read(api.IsAccountQuest, id) == false and read(api.IsRepeatableQuest, id) == (profile.repeatable == true)
            and read(api.IsQuestDisabledForSession, id) == false and read(api.IsQuestTask, id) == false then
            local seen = { active = read(api.IsOnQuest, id) }
            if not profile.repeatable then seen.complete = Forever.characterQuestCompletion(id, false) end
            if seen.active == true then seen.quest = active[id] end
            if seen.active == false and seen.complete ~= true and npc == data.givers[profile.giver].id then
                seen.offer = currentOffer(gossip, rows, detail, id) and (not detail or read(GetQuestID) == id)
                seen.acceptReady = seen.offer and detail and acceptReady()
                if seen.offer then observed.panel = true end
            end
            local materials = twilight.materials[id]
            if seen.quest then
                seen.objectives = countedQuestItems(api, id, materials, nil, true)
            end
            if progressID == id and npc == data.givers[profile.handIn].id then
                local pane = setQuestProgress(id, #materials)
                local cost = pane and pane.cost
                seen.ready = (cost == nil or cost == 0) and exactQuestMaterials(pane, materials)
                if profile.repeatable and seen.ready and seen.active == false then observed.direct = id end
                observed.panel = true
            end
            observed[id] = seen
        end
    end
    return observed
end

local function blastedSnapshot(snapshot, prefs, choice, progress, gossip, rows, detail)
    local data = app.Pack.blastedBuffs
    local profile, reason = app.Blasted.profile(prefs, E.value(snapshot, "class"), choice)
    local faction = E.value(snapshot, "faction")
    if not profile or (faction ~= "Alliance" and faction ~= "Horde") or read(IsInInstance) ~= false then return end
    local giver = data.givers[profile.giver]
    if not choice and snapshot.playerMap ~= giver.map then return end
    local seen = { profile = profile, reason = reason, giver = giver, quests = {}, accepted = {},
        carried = Forever.itemCount(profile.item), owned = Forever.itemCount(profile.item, true) }
    if snapshot.playerMap ~= giver.map then return seen end
    seen.auraKnown = true
    for _, option in pairs(data.options) do
        local expiresAt, observed = observedAura(option.aura, snapshot.observedAt)
        if not observed then seen.auraKnown = false end
        if expiresAt then seen.activeBuff = true end
    end
    seen.bagRoom = app.Character.hasGeneralBagSpace()
    seen.firstComplete = Forever.characterQuestCompletion(profile.first, false)
    local scope = { map = giver.map, giverID = giver.id }
    local dialogue = { map = snapshot.playerMap, npc = snapshot.questDialogue and creatureID("npc"),
        progressID = progress and Forever.eventQuestID(read(GetQuestID)), gossip = gossip, rows = rows, detail = detail }
    for _, id in ipairs({ profile.first, profile.repeatQuest }) do
        local exchange = reputationExchange(scope, id, id == profile.repeatQuest, dialogue)
        if exchange and read(C_QuestLog.IsQuestTask, id) == false then
            exchange.offer = exchange.offer and exchange.active == false
            exchange.acceptReady = exchange.offer and detail and read(GetQuestID) == id and acceptReady()
            seen.quests[id] = exchange
            if exchange.progress then
                local pane = setQuestProgress(id, #profile.requires)
                local noFee = exchange.requiredMoney == nil or exchange.requiredMoney == 0
                seen.progress = { id = id, ready = noFee and exactQuestMaterials(pane, profile.requires) }
            end
        end
    end
    for _, quest in ipairs(snapshot.quests) do
        if seen.quests[quest.id] and quest.failed == false and quest.task == false then
            seen.accepted[quest.id] = quest
        end
    end
    seen.panel = dialogue.npc == giver.id and snapshot.questDialogue
    return seen
end

local function hyjalSnapshot(snapshot, prefs, progress, gossip, rows, detail)
    local data, api = app.Pack.hyjalAccess, C_QuestLog
    local faction = E.value(snapshot, "faction")
    if (faction ~= "Alliance" and faction ~= "Horde") or read(IsInInstance) ~= false then return end
    local seen = {}
    if snapshot.playerMap ~= data.giver.map then return seen end
    local clock, potion = snapshot.observedAt, data.potion
    seen.potionCount = Forever.handInStock(snapshot, prefs, potion.item)
    seen.shroudedUntil, seen.auraReadable = observedAura(potion.aura, clock)
    if E.finite(clock) and seen.potionCount and seen.potionCount > 0 then
        local start, duration, enabled = read(C_Item and C_Item.GetItemCooldown, potion.item)
        if E.finite(start) and start >= 0 and start <= clock and E.finite(duration) and duration >= 0 and enabled == true then
            local ends = start + duration
            if ends <= clock then
                seen.potionReady = read(C_Item.IsUsableItem, potion.item) == true
            else
                seen.potionRecheckAt = ends
            end
        end
    end
    seen.quests, seen.accepted = {}, {}
    if not api then return seen end
    seen.firstComplete = Forever.characterQuestCompletion(data.firstQuest, false)
    local scope = { map = data.giver.map, giverID = data.giver.id }
    local dialogue = { map = snapshot.playerMap, npc = snapshot.questDialogue and creatureID("npc"),
        progressID = progress and Forever.eventQuestID(read(GetQuestID)), gossip = gossip, rows = rows, detail = detail }
    for id in pairs(app.Hyjal.quests) do
        local exchange = reputationExchange(scope, id, id == data.repeatQuest, dialogue)
        if exchange and read(api.IsQuestTask, id) == false then
            exchange.offer = exchange.offer and exchange.active == false
            exchange.acceptReady = exchange.offer and detail and read(GetQuestID) == id and acceptReady()
            seen.quests[id] = exchange
            if exchange.progress and (exchange.requiredMoney == nil or exchange.requiredMoney == 0) then
                local pane = setQuestProgress(id, #data.materials)
                seen.progress = { id = id, ready = exactQuestMaterials(pane, data.materials) }
            end
        end
    end
    for _, quest in ipairs(snapshot.quests) do
        if seen.quests[quest.id] and quest.failed == false and quest.task == false then
            seen.accepted[quest.id] = quest
        end
    end
    seen.panel = dialogue.npc == data.giver.id and snapshot.questDialogue
    return seen
end

function Forever.reputationStanding(id)
    local standing = read(C_Reputation and C_Reputation.GetFactionDataByID, id)
    local rank = field(standing, "reaction", "number")
    if field(standing, "factionID", "number") ~= id or field(standing, "isAccountWide", "boolean") ~= false
        or not E.integer(rank) or rank < 1 or rank > 8 then return end
    local current = field(standing, "currentStanding", "number")
    local low = field(standing, "currentReactionThreshold", "number")
    local high = field(standing, "nextReactionThreshold", "number")
    if rank < 8 and E.finite(current) and E.finite(low) and E.finite(high) and low <= current and current < high then
        return rank, high - current
    end
    return rank
end

local function currentPartyMap(allowRaid)
    local inside, kind = read(IsInInstance)
    if inside ~= true or (kind ~= "party" and not (allowRaid and kind == "raid")) then return end
    local _, instanceKind, _, _, _, _, _, map, _, listing = read(GetInstanceInfo)
    if instanceKind == kind and E.integer(map) and map > 0 then
        return map, E.integer(listing) and listing > 0 and listing or nil, kind
    end
end
Forever.partyMap = currentPartyMap

function Forever.dungeonPosition(instance, listing, uiMap, raid)
    local map, wing, kind = currentPartyMap(raid)
    if map ~= instance or wing ~= listing or (raid and kind ~= "raid")
        or not C_Map or read(C_Map.GetBestMapForUnit, "player") ~= uiMap then return end
    local types = Enum and plain(Enum.UIMapType)
    local kind = field(read(C_Map.GetMapInfo, uiMap), "mapType", "number")
    if E.integer(kind) and (kind == field(types, "Dungeon", "number") or kind == field(types, "Micro", "number")) then
        return Forever.playerPosition(uiMap)
    end
end

-- Map pins identify journal entries, not the combat encounter. Resolve
-- the two namespaces without changing the player's journal selection.
function Forever.dungeonBossMarker(instance, listing, encounter)
    local map = read(C_Map and C_Map.GetBestMapForUnit, "player")
    if not E.integer(map) or map == 0 then return end
    local position = Forever.dungeonPosition(instance, listing, map)
    if not position then return end
    local api = C_EncounterJournal
    local journal = read(api and api.GetInstanceForGameMap, instance)
    if not E.integer(journal) or journal == 0 then return end
    local rows = read(api.GetEncountersOnMap, map)
    if type(rows) ~= "table" or #rows > 64 then return end
    local point
    for _, row in ipairs(rows) do
        row = plain(row)
        local id = field(row, "encounterID", "number")
        if not E.integer(id) or id == 0 then return end
        local _, _, entry, _, _, book, boss, gameMap = read(EJ_GetEncounterInfo, id)
        if entry ~= id or book ~= journal or gameMap ~= instance or not E.integer(boss) then return end
        if boss == encounter then
            if point then return end
            point = mapPoint(map, field(row, "mapX", "number"), field(row, "mapY", "number"))
            if not point then return end
        end
    end
    if point then return position, point end
end

local function timbermawDungeon(route, snapshot, partyMap)
    local target = route.dungeon
    if not target then return end
    if partyMap == target.map then return { inside = true } end
    for _, map in ipairs(target.approachMaps) do
        if snapshot.playerMap == map then
            local size = E.value(snapshot, "groupSize")
            local party = E.integer(size) and size > 1 and size <= target.partyLimit and read(IsInRaid) == false
            local position = E.value(snapshot, "position")
            local confirmedQuest = snapshot.groupQuest
            local entrance = party and size == snapshot.confirmedGroupSize and position
                and (confirmedQuest == route.intro or confirmedQuest == route.id)
                and Forever.instanceEntrance(position, target.map) or nil
            return { party = party, entrance = entrance }
        end
    end
end

local function timbermawSnapshot(snapshot, prefs, progressVisible, gossip, rows, detail)
    local profile = app.Pack.timbermaw
    local map, faction, level = snapshot.playerMap, E.value(snapshot, "faction"), E.value(snapshot, "level")
    if not level or (faction ~= "Alliance" and faction ~= "Horde")
        or (prefs.goal and prefs.goal ~= "quests" and prefs.goal ~= "reputation") then return end
    local partyMap = not map and (snapshot.weeklyParty and snapshot.weeklyParty.map or currentPartyMap()) or nil
    if not app.Reputation.maps[map] and not app.Reputation.dungeonMaps[partyMap] then return end
    local rank, remaining = Forever.reputationStanding(profile.faction)
    local data = { canProgress = rank and rank < 8, remaining = remaining, routes = {}, panel = progressVisible }
    local dialogue = {
        map = map,
        npc = snapshot.questDialogue and creatureID("npc"),
        progressID = progressVisible and Forever.eventQuestID(read(GetQuestID)),
        gossip = gossip, rows = rows, detail = detail,
    }
    local position = E.value(snapshot, "position")
    local observedItems = {}
    for _, route in ipairs(profile.routes) do
        local giverFrame = map == route.map
        local dungeon = level >= route.minimumLevel and timbermawDungeon(route, snapshot, partyMap) or nil
        if (giverFrame or dungeon) and level >= route.introLevel then
            local seen = {
                introComplete = Forever.characterQuestCompletion(route.intro, false),
                introOffer = giverFrame and dialogue.npc == route.giverID
                    and currentOffer(gossip, rows, detail, route.intro),
                giverFrame = giverFrame,
                point = giverFrame and position and mapPoint(map, route.x, route.y, route.giverID) or nil,
                dungeon = dungeon,
            }
            if route.introExchange then
                seen.firstExchange = reputationExchange(route, route.intro, false, dialogue, route)
            end
            if level >= route.minimumLevel then
                seen.exchange = reputationExchange(route, route.id, true, dialogue, route)
            end
            local item = route.item
            if (seen.exchange or seen.firstExchange) and not observedItems[item] then
                local carried = Forever.itemCount(item)
                local protected = (prefs.materialReserve or {})[item] or 0
                local resource = app.Professions.resource(item)
                snapshot.facts[resource] = E.observed(carried and math.max(0, carried - protected),
                    "Current carried Timbermaw items after reserves", snapshot.revision)
                observedItems[item] = true
            end
            data.routes[route.id] = seen
        end
    end
    return data
end

local function argentTrinkets(profile)
    local known, equipped, carried = true, false, nil
    for _, item in ipairs(profile.trinkets) do
        local worn = read(C_Item and C_Item.IsEquippedItem, item)
        if worn == true then equipped = true end
        local count = Forever.itemCount(item)
        if worn == false and count and count > 0 and not carried then carried = item end
        if worn == nil or count == nil then known = false end
    end
    return equipped, carried, known
end

local function argentSnapshot(snapshot, prefs, progress, gossip, rows, detail)
    if prefs.content == "pvp" or (prefs.goal and prefs.goal ~= "reputation" and prefs.goal ~= "quests") then return end
    local profile = app.Pack.argentDawn
    local map, level, faction = snapshot.playerMap, E.value(snapshot, "level"), E.value(snapshot, "faction")
    if not E.integer(level) or level < profile.minimumLevel or (faction ~= "Alliance" and faction ~= "Horde") then return end
    local camp = app.Reputation.argentCamps[map]
    if camp and camp.faction ~= "Both" and camp.faction ~= faction then camp = nil end
    local position = E.value(snapshot, "position")
    local farm = profile.farm
    local farmPoint = position and map == farm.map and mapPoint(farm.map, farm.x, farm.y) or nil
    if not camp and not farmPoint then return end
    local rank, remaining = Forever.reputationStanding(profile.faction)
    if not rank or rank < 4 then return end
    local equipped, carried, knownTrinkets = argentTrinkets(profile)
    local data = {
        canProgress = rank < 8, remaining = remaining, camp = camp, farm = farmPoint,
        exchanges = {}, stock = {}, panel = progress, equipped = equipped, carried = carried, knownTrinkets = knownTrinkets,
    }
    local classQuest = profile.classQuest
    local classReserve = false
    if faction == "Alliance" and E.value(snapshot, "class") == classQuest.class then
        classReserve = read(C_QuestLog.IsOnQuest, classQuest.id)
    end
    for _, row in ipairs(profile.exchanges) do
        local available = Forever.handInStock(snapshot, prefs, row.item)
        if row.item == classQuest.item then
            if classReserve == true and available then available = math.max(0, available - classQuest.quantity) end
            if classReserve == nil then available = nil end
        end
        data.stock[row.item] = available
    end
    data.classReserve = classReserve == true
    if not camp then return data end
    data.point = position and mapPoint(camp.map, camp.x, camp.y, camp.giverID) or nil
    local dialogue = {
        map = map, npc = snapshot.questDialogue and creatureID("npc"),
        progressID = progress and Forever.eventQuestID(read(GetQuestID)), gossip = gossip, rows = rows, detail = detail,
    }
    data.commission = reputationExchange(camp, camp.commission, false, dialogue)
    if data.commission and not (equipped or carried) then
        local first, completed = true, false
        for _, route in ipairs(profile.camps) do
            local result = Forever.characterQuestCompletion(route.commission, false)
            first, completed = first and result == false, completed or result == true
        end
        data.firstCommission, data.commissionComplete = first, completed
        data.commissionRoom = app.Character.hasGeneralBagSpace()
    end
    for index, id in ipairs(camp.exchanges) do
        local exchange = reputationExchange(camp, id, true, dialogue, profile.exchanges[index])
        data.exchanges[id] = exchange
        if exchange and exchange.readyLink and exchange.active == false then data.directQuest = id end
    end
    return data
end

local function tradeOffer(id, gossipVisible, rows, detail)
    if detail then
        local title = name(detail.title)
        if detail.id == id and title then return { title = title } end
        return
    end
    if not gossipVisible or type(rows) ~= "table" or #rows > 50 then return end
    local offer
    for _, entry in ipairs(rows) do
        local row = plain(entry)
        if field(row, "questID", "number") == id then
            local title = name(field(row, "title", "string"))
            local repeatable = row.repeatable
            if offer or not title or (issecretvalue and issecretvalue(repeatable))
                or (repeatable ~= nil and repeatable ~= false) or not oneTimeFrequency(row) then return end
            offer = { title = title }
        end
    end
    return offer
end

local function tradeFollowUp(snapshot, playerMap, gossipVisible, gossipRows, detail)
    local chain = app.Quests.tradeFollowUpChain
    if not chain or not app.Quests.applies(chain, snapshot)
        or snapshot.completedQuests[chain.stages[#chain.stages].quests[1].id] ~= true then return end
    local quest = chain.followUp
    local id = quest.id
    local api = C_QuestLog
    if read(api.IsAccountQuest, id) ~= false or read(api.IsRepeatableQuest, id) ~= false then return end
    local active, completed = read(api.IsOnQuest, id), read(api.IsQuestFlaggedCompleted, id)
    if active == true and completed == true then return end
    local offer
    if active == false and completed == false and playerMap == chain.camp.map and (gossipVisible or detail)
        and creatureID("npc") == chain.camp.giverID then
        offer = tradeOffer(id, gossipVisible, gossipRows, detail)
    end
    return { id = id, offer = offer, active = active, completed = completed }
end

local function tradeFacts(snapshot, chain)
    local rep = read(C_Reputation and C_Reputation.GetFactionDataByID, chain.reputation)
    local standing, nextThreshold = field(rep, "currentStanding", "number"), field(rep, "nextReactionThreshold", "number")
    local currentThreshold = field(rep, "currentReactionThreshold", "number")
    local remaining
    if field(rep, "factionID", "number") == chain.reputation and field(rep, "isAccountWide", "boolean") == false
        and E.finite(standing) and E.finite(currentThreshold) and E.finite(nextThreshold)
        and currentThreshold <= standing and standing < nextThreshold then
        remaining = nextThreshold - standing
    end
    snapshot.facts.tradeStanding = E.observed(remaining, "Current character faction standing", snapshot.revision)

    local quantity = Forever.characterCurrency(app.Pack.tradeCurrency)
    snapshot.facts.tradeFavor = E.observed(quantity, "Current character trade currency", snapshot.revision)
end

function Forever.characterCurrency(id)
    local info = read(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, id)
    local quantity = field(info, "quantity", "number")
    if field(info, "currencyID", "number") == id and field(info, "discovered", "boolean") == true
        and field(info, "isAccountWide", "boolean") == false and E.integer(quantity) then
        return quantity, info
    end
end

local function keySnapshot(snapshot, prefs)
    snapshot.dungeonKeys = {}
    local target = app.Quests.keyTarget(prefs)
    local kind, map, dungeon
    if target and read(IsInInstance) == true then
        local _, instanceKind, _, _, _, _, _, instanceMap, _, dungeonID = read(GetInstanceInfo)
        kind, map, dungeon = instanceKind, instanceMap, dungeonID
    end
    for id, entrance in pairs(app.Quests.dungeonKeys) do
        local route = entrance.acquisition
        local observed = { count = Forever.itemCount(entrance.item) }
        if entrance == target and kind == "party" and map == route.map then
            observed.inside = true
            if E.integer(dungeon) and dungeon > 0 then observed.wing = dungeon == route.dungeonID end
            if observed.wing ~= false and creatureID("target") == route.creature then
                local dead = read(UnitIsDeadOrGhost, "target")
                if type(dead) == "boolean" then observed.targetDead = dead end
            end
        end
        snapshot.dungeonKeys[id] = observed
    end
end

local function chainSnapshot(snapshot)
    local api = C_QuestLog
    snapshot.completedQuests, snapshot.activeChainQuests = {}, {}
    snapshot.chainItems, snapshot.chainTitles = {}, {}
    for _, chain in ipairs(app.Pack.questChains) do
        if app.Quests.applies(chain, snapshot) and (chain.rewardItem or chain.reputation or next(snapshot.offers)) then
            if chain.rewardItem then snapshot.chainItems[chain.rewardItem] = Forever.itemCount(chain.rewardItem) end
            if chain.reputation then
                tradeFacts(snapshot, chain)
                local camp = chain.camp
                snapshot.tradeCamp = mapPoint(camp.map, camp.x, camp.y)
            end
            for _, stage in ipairs(chain.stages) do
                for _, quest in ipairs(stage.quests) do
                    local id = quest.id
                    if readOne(api.IsAccountQuest, id) == false
                        and (chain ~= app.Watchers.chain or readOne(api.IsRepeatableQuest, id) == false) then
                        local completed = readOne(api.IsQuestFlaggedCompleted, id)
                        if type(completed) == "boolean" then snapshot.completedQuests[id] = completed end
                    end
                    if snapshot.completedQuests[id] == false then
                        local active = readOne(api.IsOnQuest, id)
                        if type(active) == "boolean" then snapshot.activeChainQuests[id] = active end
                        if (chain.rewardItem or chain.reputation) and active == false then
                            snapshot.chainTitles[id] = name(readOne(api.GetTitleForQuestID, id))
                        end
                    end
                    if quest.startItem and (chain.reputation or snapshot.activeChainQuests[id] == false) then
                        snapshot.chainItems[quest.startItem] = Forever.itemCount(quest.startItem)
                    end
                end
            end
        end
    end
end

function Forever.captureSetParty(snapshot, tier)
    local map, listing = currentPartyMap(true)
    if map then
        snapshot.setParty = { map = map, listing = listing, creature = tier and creatureID("target") or nil }
    end
    snapshot.setOutside = read(IsInInstance) == false
    snapshot.setRaid = read(IsInRaid)
end

function Forever.compatibility()
    local version, build, _, interface = read(GetBuildInfo)
    local project, forever = plain(WOW_PROJECT_ID), plain(WOW_PROJECT_CAMELOT)
    -- Only an accepted build may occupy the second result or key character history.
    -- A rejected client may expose a numeric build for troubleshooting, never raw metadata.
    if type(build) == "string" and #build <= 8 and build:match("^[1-9]%d*$") then build = tonumber(build) end
    if not E.integer(build) or build < 1 or build > 99999999 then build = nil end
    if app.Pack.contract ~= 1 or app.Pack.edition ~= "Forever" then return false, nil, "pack" end
    if forever and project and project ~= forever then return false, nil, "project" end
    if type(version) ~= "string" or version == "" or not E.integer(interface) then
        return false, nil, "unreadable", build
    end
    if version ~= "1.60.1" then return false, nil, "version", build end
    if interface ~= app.Pack.interface then return false, nil, "interface", build end
    if not build then return false, nil, "unreadable" end
    for _, supported in ipairs(app.Pack.builds) do
        if build == supported then return true, supported end
    end
    return false, nil, "unlisted", build
end

function Forever.playerLevel()
    local level = read(UnitLevel, "player")
    if E.integer(level) and level > 0 then return level end
end

function Forever.travelState()
    local combat = read(InCombatLockdown)
    local dead = read(UnitIsDeadOrGhost, "player")
    local taxi = read(UnitOnTaxi, "player")
    local unsafe
    if combat == true or dead == true or taxi == true then
        unsafe = true
    elseif combat == false and dead == false and taxi == false then
        unsafe = false
    end
    return unsafe, combat, taxi, dead
end

function Forever.boundHome()
    if Forever.travelState() ~= false then return end
    local bind = name(read(GetBindLocation))
    local point = Forever.playerPosition(Forever.playerMap())
    if bind and point then return { bind = bind, point = point, origin = "client" } end
end

local function gameWaypoint()
    local active = read(C_Map and C_Map.HasUserWaypoint)
    if type(active) == "boolean" then return active end
end

function Forever.otherWaypoint(prefs)
    return prefs.owner == "other" or (prefs.owner ~= "whatnow"
        and (gameWaypoint() == true or app.TomTom.active() == true))
end

local queueOrder = { queued = 1, confirm = 2, active = 3 }

function Forever.battlefieldQueue()
    local slots = read(GetMaxBattlefieldID)
    if not E.integer(slots) or slots == 0 or slots > 16 then return nil, true end
    local queue, ambiguous
    for slot = 1, slots do
        local status, mapName, _, _, suspended, _, _, _, grouped = read(GetBattlefieldStatus, slot)
        local priority = queueOrder[status]
        if priority then
            if queue then ambiguous = true end
            if not queue or priority > queueOrder[queue.status] then
                queue = { slot = slot, status = status, name = name(mapName), suspended = suspended, grouped = grouped }
            end
        elseif status ~= "none" then
            ambiguous = true
        end
    end
    return queue, ambiguous
end

function Forever.battlegroundQueueID(title)
    if not title then return end
    local api = C_PvP
    local count = read(GetNumBattlegroundTypes)
    if not api or not E.integer(count) or count > 32 then return end
    local match
    for index = 1, count do
        local row = read(api.GetBattlegroundInfo, index)
        if name(field(row, "name", "string")) == title then
            local id = field(row, "battlegroundID", "number")
            if not E.integer(id) or id == 0 or (match and match ~= id)
                or field(row, "isRandom", "boolean") ~= false or field(row, "isTrainingGround", "boolean") ~= false then
                return
            end
            match = id
        end
    end
    return match
end

local function battlegroundSnapshot(groupSize, wanted, collectOffers)
    local api = C_PvP
    if not api then return end
    if read(api.IsBattleground) == true then
        local map = read(C_Map and C_Map.GetBestMapForUnit, "player")
        return { status = "active", name = name(read(GetRealZoneText)), inside = read(api.IsMatchActive) == true,
            map = E.integer(map) and map > 0 and map or nil }
    end
    local queue, unknown = Forever.battlefieldQueue()
    if queue then
        queue.ambiguous = unknown
        if queue.status == "queued" and not unknown and queue.suspended == false then
            queue.specificID = Forever.battlegroundQueueID(queue.name)
            if queue.specificID and queue.grouped == false and groupSize == 0 and read(IsInInstance) == false
                and read(C_GameRules and C_GameRules.IsHardcoreActive) == false then
                queue.waitedMilliseconds = read(GetBattlefieldTimeWaited, queue.slot)
            end
        end
        return queue
    end
    if unknown or groupSize ~= 0 or read(IsInInstance) ~= false then return end
    local count = read(GetNumBattlegroundTypes)
    if not E.integer(count) or count > 32 then return end
    local order, matched = {}, {}
    local offers = (wanted or collectOffers) and {} or nil
    for index = 1, count do
        local row = read(api.GetBattlegroundInfo, index)
        local id, title = field(row, "battlegroundID", "number"), name(field(row, "name", "string"))
        if E.integer(id) and id > 0 then
            local eligible = title and field(row, "canEnter", "boolean") == true
                and field(row, "isRandom", "boolean") == false and field(row, "isTrainingGround", "boolean") == false
            local offer = eligible and { status = "available", id = id, name = title,
                holiday = field(row, "isHoliday", "boolean") } or nil
            if offer and not offers then return offer end
            if offers then
                local previous = offers[id]
                if previous == nil then
                    offers[id] = offer or false
                    if offer then order[#order + 1] = id end
                elseif not (previous and offer and previous.name == offer.name and previous.holiday == offer.holiday) then
                    offers[id] = false
                end
            end
        end
    end
    local available
    for _, id in ipairs(order) do
        local offer = offers[id]
        if offer then
            available = available or offer
            if wanted and wanted[id] then matched[id] = offer.name end
        end
    end
    return available, matched, offers
end

local function capitalAccess(snapshot, position, point, faction, home)
    local hearth = home and E.value(snapshot, "hearth")
    if hearth and hearth.ready and home.bind == E.value(snapshot, "bind")
        and app.Routes.distance(home.point, point) then return 0, true end

    local taxi = snapshot.taxiOpen and snapshot.taxi
    if taxi and taxi.origin and discoveredFlightNode(snapshot, position.map, faction, taxi.origin) then
        scopeOfferLandings(snapshot, point.map, faction)
        local fare
        for _, offer in ipairs(taxi.nodes) do
            if offer.slot and Forever.selectedTaxiOffer(snapshot, snapshot.taxiSession, offer.slot) == offer
                and app.Routes.distance(offer.point, point) then
                fare = math.min(fare or offer.fare, offer.fare)
            end
        end
        if fare then return fare, true end
    end
    local distance, corridor, legs = app.Routes.reviewedDepartureDistance(position, point.map, faction)
    if distance and corridor then
        local landing = matchingFlightNode(observedFlightNodes(snapshot, point.map, faction), nil, corridor.toID)
        if (landing and landing.undiscovered == true)
            or app.FlightNetwork.unavailable(snapshot, corridor.fromID, corridor.toID) then return end
    end
    return distance, false, legs
end

local function battlemasterSnapshot(snapshot, groups, travelGoals, home, openBattleground)
    local match = snapshot.battleground
    local position = E.value(snapshot, "position")
    if groups ~= 0 or not position or (match and match.status ~= "available")
        or read(C_GameRules and C_GameRules.IsHardcoreActive) ~= false then return end
    local faction = E.value(snapshot, "faction")
    local stops, travel, nearest = {}, {}, nil
    for _, battleground in ipairs(app.Pack.pvpJourney.battlegrounds) do
        local masters = battleground.battlemasters
        for _, venue in ipairs(masters and masters.venues or {}) do
            if venue.faction == faction then
                if venue.map == position.map then
                    local point = { map = venue.map, x = venue.x, y = venue.y,
                        width = position.width, height = position.height, npc = venue.id }
                    local distance = app.Routes.distance(position, point)
                    if distance then
                        local stop = { id = venue.id, name = venue.name, queue = masters.name, battleground = battleground.id,
                            rankPoints = battleground.rankPoints, point = point, distance = distance }
                        stops[battleground.id] = stop
                        if stop.rankPoints and (not nearest or distance < nearest.distance) then nearest = stop end
                    end
                elseif travelGoals and travelGoals[battleground.id] and not stops[battleground.id]
                    and not (openBattleground == battleground.id and (snapshot.journeyMatches or {})[battleground.id]) then
                    local point = mapPoint(venue.map, venue.x, venue.y, venue.id)
                    if point then
                        local estimate, confirmed, legs = capitalAccess(snapshot, position, point, faction, home)
                        local best = travel[battleground.id]
                        -- Compare confirmed fares first, then route legs and the current ground approach.
                        local priority = estimate and (confirmed and 0 or legs)
                        if priority and (not best or priority < best.priority
                            or (priority == best.priority and estimate < best.estimate)) then
                            travel[battleground.id] = {
                                name = venue.name, queue = masters.name, point = point,
                                confirmed = confirmed, estimate = estimate, priority = priority,
                            }
                        end
                    end
                end
            end
        end
    end
    return stops, nearest, travel
end

local function noQuestOffer(rows, known)
    if type(rows) ~= "table" or #rows > 50 then return end
    local unreadable
    for index = 1, #rows do
        local id = field(plain(rows[index]), "questID", "number")
        if not E.integer(id) or id == 0 then
            unreadable = true
        elseif known[id] then
            return false
        end
    end
    if not unreadable then return true end
end

-- On clients without a world projection, identify the continent through
-- the native map hierarchy. Never mix a rectangle from another continent.
local function weeklyParent(map)
    for _ = 1, 5 do
        for _, frame in ipairs(app.Pack.flightNetwork.continents) do
            if frame.map == map then return frame.world end
        end
        local info = readOne(C_Map.GetMapInfo, map)
        if field(info, "mapID", "number") ~= map then return end
        map = field(info, "parentMapID", "number")
        if not E.integer(map) or map == 0 then return end
    end
end

local function weeklyRectangle(point, map)
    if not point or not C_Map.GetMapRectOnMap then return end
    local parent = weeklyParent(point.map)
    if not parent or parent ~= weeklyParent(map) then return end
    local x1, x2, y1, y2 = read(C_Map.GetMapRectOnMap, point.map, map)
    if not (E.finite(x1) and E.finite(x2) and E.finite(y1) and E.finite(y2))
        or x1 < 0 or y1 < 0 or x2 > 1 or y2 > 1 or x2 <= x1 or y2 <= y1 then return end
    return mapPoint(map, x1 + (x2 - x1) * point.x, y1 + (y2 - y1) * point.y, point.npc)
end

-- Use one coordinate frame for both ends. Never subtract two different zone coordinates.
function Forever.weeklyPosition(position, map)
    local origin = Forever.playerPosition(map)
    if origin then return origin end
    local value = read(CreateVector2D, position.x, position.y)
    if value then
        local world, at = read(C_Map.GetWorldPosFromMapPos, position.map, value)
        if E.integer(world) and at then
            local current, p = read(C_Map.GetMapPosFromWorldPos, world, at, map)
            if current == map then return mapPoint(map, vector(p)) end
            if current then return end
        end
    end
    return weeklyRectangle(position, map)
end

-- Attach a refusal only to this observed map. A new live map replaces
-- the record, and a new area, build, faction or game mode drops it.
local function weeklyFlightScope(snapshot, prefs)
    return { week = snapshot.weeklyWindow, seconds = prefs.sessionSeconds,
        budget = prefs.flightBudget, reserve = prefs.cashReserve, percent = prefs.flightPercent,
        cash = E.value(snapshot, "cash") }
end

local function declinedWeeklyFlight(snapshot, prefs, origin)
    local check = snapshot.flightChecks and snapshot.flightChecks[origin]
    local previous = check and check.weeklyRefusal
    if not previous then return false end
    local now = weeklyFlightScope(snapshot, prefs)
    return previous.week == now.week and previous.seconds == now.seconds and previous.budget == now.budget
        and previous.reserve == now.reserve and previous.percent == now.percent and previous.cash == now.cash
end

function Forever.weeklyFallback(snapshot, prefs, step)
    local visit = snapshot.weeklyGiver
    if not (step and step.weeklyLogin and visit and visit.taxi and snapshot.taxiOpen)
        or step.label ~= "No confirmed route" then return end
    local origin = snapshot.taxi and snapshot.taxi.origin
    local check = origin and snapshot.flightChecks and snapshot.flightChecks[origin]
    if check then check.weeklyRefusal = weeklyFlightScope(snapshot, prefs) end
    local leg = visit.alternative
    if not leg then return end
    step.weeklyCompass, step.point, step.destination = leg.compass, leg.point, leg.destination
    step.travelLabel, step.worldPin = leg.label, nil
    step.reason = "Straight-line direction only. Travel time is unconfirmed.\n" .. step.reason
    return app.Routes.localGuidance(step, leg.compass)
end

local function weeklyWorld(point)
    local vector2 = read(CreateVector2D, point.x, point.y)
    if vector2 then
        local world, at = read(C_Map.GetWorldPosFromMapPos, point.map, vector2)
        if world ~= nil then return world, at end
    end
    return weeklyParent(point.map)
end

local function weeklyProjection(position, target, here)
    for _, frame in ipairs(app.Pack.flightNetwork.continents) do
        if frame.world == here then
            local world, at = weeklyWorld(target)
            if world ~= here then return end
            local map, projected, point
            if at then map, projected = read(C_Map.GetMapPosFromWorldPos, here, at, frame.map) end
            if map == nil and projected == nil then
                point = weeklyRectangle(target, frame.map)
            elseif map == frame.map then
                local x, y = vector(projected)
                point = mapPoint(map, x, y, target.npc)
            end
            if not point then return end
            local origin = Forever.weeklyPosition(position, frame.map)
            if app.Routes.direction(origin, point) then return point, origin end
        end
    end
end

-- A cross-continent compass points only to the departure on this side.
-- Reuse the reviewed neutral crossing in either direction from the weekly hub.
local function weeklyDeparture(here, there, faction)
    if faction ~= "Horde" and faction ~= "Alliance" then return end
    local hub = app.Pack.weeklyDungeons.handInMap
    for _, boat in ipairs(app.Pack.transportRoutes) do
        if boat.mode == "boat" and boat.faction == "Neutral" and boat.fromPoint
            and (boat.fromMap == hub or boat.toMap == hub) then
            local pier = mapPoint(boat.fromMap, boat.fromPoint.x, boat.fromPoint.y)
            if pier and weeklyWorld(pier) == here then
                for _, back in ipairs(app.Pack.transportRoutes) do
                    if back.path == boat.path and back.fromMap == boat.toMap and back.toMap == boat.fromMap and back.fromPoint then
                        local landing = mapPoint(back.fromMap, back.fromPoint.x, back.fromPoint.y)
                        if landing and weeklyWorld(landing) == there then return pier, boat.fromStop, boat.toStop end
                    end
                end
            end
        end
    end
end

-- Compare the outdoor destinations themselves. Never rank a cross-continent
-- run by the distance to its first dock or to a nearby flight master.
function Forever.weeklyWalkPoints(position, target, window)
    local route = weeklyApproach(target, position, {}, window)
    local point = route and (route.meetingPoint or route.gate)
    if not point then return end
    if position.map == point.map then return point, position, "zone" end
    local here, there = weeklyWorld(position), weeklyWorld(point)
    if not E.integer(here) or not E.integer(there) then return end
    if here ~= there then return nil, nil, "crossing" end
    local projected, origin = weeklyProjection(position, point, here)
    return projected, origin, "continent"
end

-- Recheck the same directed network and the exact live departure. Zone
-- discovery can locate a landing, but only the open pane supplies a quote.
local function nearbyWeeklyFlight(snapshot, position, goal)
    local faction = E.value(snapshot, "faction")
    if not faction then return end
    local network = app.FlightNetwork
    local origins = observedFlightNodes(snapshot, position.map, faction)
    local continent = network.continentMap(origins, faction)
    if not continent then return end
    local flight = network.approach(snapshot, goal, origins, observedFlightNodes(snapshot, goal.map, faction),
        mapFlightNodes(continent, faction, true), true)
    if flight and flight.priority == 3 then return flight end
end

local function weeklyOffer(snapshot, position, goal)
    local taxi = snapshot.taxi
    if not (taxi and taxi.origin and snapshot.taxiSession) then return end
    local flight = nearbyWeeklyFlight(snapshot, position, goal)
    if not flight or flight.origin.id ~= taxi.origin then return end
    local offer = matchingFlightNode(taxi.nodes, nil, flight.landing.id)
    if not (offer and offer.slot) then return end
    scopeOfferLandings(snapshot, goal.map, E.value(snapshot, "faction"), offer.id)
    if Forever.selectedTaxiOffer(snapshot, snapshot.taxiSession, offer.slot) == offer
        and offer.point.map == goal.map and Forever.matchesZoneLanding(snapshot, offer) then
        return { offer = offer, goal = goal }
    end
end

function Forever.weeklyTravelLeg(snapshot, state, step, position, route, agreed)
    local target, name = route.meetingPoint or route.gate, route.meetingName or step.destination
    if not target then return end
    local distance = app.Routes.distance(position, target)
    if route.gate and not route.point and (not distance or distance > app.Routes.arrivalRange) then return end
    local leg = { point = target, destination = name, landmark = route.meetingPoint ~= nil }
    if distance then return leg end
    local here, there = weeklyWorld(position), weeklyWorld(target)
    if not E.integer(here) or not E.integer(there) then return end
    if here ~= there then
        leg.point, leg.destination, leg.crossing = weeklyDeparture(here, there, E.value(snapshot, "faction"))
        if not leg.point then return end
        if leg.point.map == position.map then return leg end
    end
    -- Suggest a nearby learned departure once. No booking, fare deduction
    -- or claim that the live taxi offers this destination.
    if not snapshot.taxiOpen then
        local flight = nearbyWeeklyFlight(snapshot, position, leg.point)
        if flight and not (snapshot.flightChecks and snapshot.flightChecks[flight.origin.id]) then
            local protected = app.Budget.outstandingFare(state.flight)
            local preview = app.Budget.preview(state, step.key, snapshot, protected)
            local cash = E.value(snapshot, "cash")
            if preview and not preview.pending and E.integer(preview.allowance) and E.integer(preview.spent)
                and preview.spent < preview.allowance and E.integer(cash) and cash > protected + (state.prefs.cashReserve or 0) then
                local master, title = app.FlightNetwork.masterApproach(flight.origin)
                return { point = master or flight.origin.point, destination = title or flight.origin.name,
                    via = flight.landing.name }
            end
        end
    end
    local option = agreed and snapshot.taxiOpen and weeklyOffer(snapshot, position, leg.point)
    leg.point, leg.compass = weeklyProjection(position, leg.point, here)
    return leg.point and leg or nil, option
end

local function weeklyLeg(snapshot, position, goal, prefs)
    if not goal then return end
    local R = app.Routes
    if R.distance(position, goal) then return { point = goal, login = true } end
    local faction = E.value(snapshot, "faction")
    local boat
    for _, route in ipairs(R.transportsTo(goal.map, faction)) do
        if route.toMap == goal.map and route.mode == "boat" and route.fromPoint then boat = route break end
    end
    local destination, label, target = app.Pack.weeklyDungeons.giver, "Find Pix Xizzix", goal
    local function pier()
        destination, label = boat.fromStop, "Reach Ratchet docks"
        return mapPoint(boat.fromMap, boat.fromPoint.x, boat.fromPoint.y)
    end
    if boat and position.map == boat.fromMap then
        return { point = pier(), login = true, destination = destination, label = label, crossing = boat.toStop }
    end
    local here = weeklyWorld(position)
    local there = weeklyWorld(goal)
    if not E.integer(here) or not E.integer(there) then return end
    if here ~= there then
        if not boat then return end
        target = pier()
        if not target or weeklyWorld(target) ~= here then return end
    end
    -- The live pane must still get first choice of every permitted ride.
    local taxi = snapshot.taxiOpen and { point = goal, login = true, taxi = true } or nil
    if not taxi then
        local probe = setmetatable({}, { __index = snapshot })
        Forever.captureFlightApproach(probe, target, false, false)
        local flight = probe.networkFlight
        if flight and flight.origin and flight.origin.point
            and not declinedWeeklyFlight(snapshot, prefs, flight.origin.id) then
            local master, title = app.FlightNetwork.masterApproach(flight.origin)
            return { point = master or flight.origin.point, login = true, destination = title or flight.origin.name,
                label = "Reach flight master", via = flight.landing.name }
        end
    end
    local point, origin = weeklyProjection(position, target, here)
    if not point then return taxi end
    local leg = { point = point, compass = origin, login = true, destination = destination, label = label }
    if boat and label == "Reach Ratchet docks" then leg.crossing = boat.toStop end
    if taxi then taxi.alternative = leg end
    return taxi or leg
end

local function singleActiveWeekly()
    local active
    for id in pairs(app.Quests.weeklyDungeon) do
        local present = Forever.questActive(id)
        if present == true and not active then active = id
        elseif present ~= false then return end
    end
    return active
end

local function weeklyGiverSnapshot(snapshot, prefs, context, gossipVisible, rows)
    local weekly = app.Pack.weeklyDungeons
    local giver = weekly.giverApproach
    local level = E.value(snapshot, "level")
    local login = context.weeklyLogin and not prefs.goal
    if not login and snapshot.playerMap ~= giver.map then context.emptyWeeklyGiver = nil end
    if prefs.content == "pvp" or not E.integer(level) or level < weekly.minimumLevel then return end

    local active, returnPoint
    for _, quest in ipairs(snapshot.quests) do
        if app.Quests.weeklyDungeon[quest.id] then
            active = quest.id
            local location = quest.location
            if quest.ready == true and not (location and (location.point
                or (location.waypointMap and location.waypointMap ~= giver.map))) then
                returnPoint = mapPoint(giver.map, giver.x, giver.y, giver.id)
                break
            end
        end
    end
    if active then
        context.weeklyLogin, snapshot.weeklyPickupState = nil, "accepted"
        -- A collapsed or missing unrelated row need not hide a visible weekly.
        -- Confirm this variant and rule out all others without widening log coverage.
        if snapshot.questCoverage == "partial log" then
            if singleActiveWeekly() ~= active then
                snapshot.weeklyPickupState = "partial log"
                return
            end
            snapshot.partialWeekly = active
        end
        return nil, returnPoint
    end

    if snapshot.missingQuestRows and not snapshot.rejectedWeekly and not prefs.goal and not prefs.paused
        and not snapshot.questDialogue and E.value(snapshot, "groupSize") == 0 and readOne(IsInInstance) == false then
        snapshot.partialWeekly = singleActiveWeekly()
        if snapshot.partialWeekly then
            context.weeklyLogin, snapshot.weeklyPickupState = nil, "direct"
            return
        end
    end

    local position = E.value(snapshot, "position")
    local slots = E.value(snapshot, "questSlots")
    local function unavailable(reason)
        if login then snapshot.weeklyPickupState = reason end
    end
    if not position then return unavailable("position") end
    if (not login and position.map ~= giver.map)
        or (prefs.goal and prefs.goal ~= "quests" and prefs.goal ~= "dungeons") then return end
    if snapshot.questCoverage ~= "visible log" then return unavailable("partial log") end
    local party = login and snapshot.outdoorGroup and readOne(IsInRaid) == false
    if not party and E.value(snapshot, "groupSize") ~= 0 then return unavailable("group") end
    local point = mapPoint(giver.map, giver.x, giver.y, giver.id)
    local distance = app.Routes.distance(position, point)
    if not login and (not distance or distance > app.Quests.pickupRange) then return end
    local mode = E.value(snapshot, "gameMode")
    local period = calendarPeriod("weekly", snapshot.build, mode, snapshot.observedAt)
    if login then period = weeklyGuidance(snapshot, period) end
    snapshot.weeklyGiverRecheck = period.recheckAt
    local window = period.boundary
    if not window or window ~= snapshot.weeklyWindow then return unavailable("reset") end
    if gossipVisible and creatureID("npc") == giver.id then
        context.emptyWeeklyGiver = noQuestOffer(rows, app.Quests.weeklyDungeon) and window or nil
    end
    if context.emptyWeeklyGiver == window then return unavailable("no offer") end
    if snapshot.questDialogue then return unavailable("dialogue") end
    if login then
        for _, variant in ipairs(weekly.quests) do
            if readOne(C_QuestLog.IsOnQuest, variant.id) == true then return unavailable("active flag") end
            if readOne(C_QuestLog.IsQuestFlaggedCompleted, variant.id) == true then return unavailable("completion flag") end
        end
    end
    if not E.integer(slots) then return unavailable("capacity") end
    if slots == 0 then return unavailable("full log") end
    if login then
        local visit = weeklyLeg(snapshot, position, point, prefs)
        if not visit then return unavailable("map") end
        visit.party = party
        snapshot.weeklyPickupState = "available"
        return visit
    end
    return { point = point }
end

local function journeyGiverAvailability(snapshot, context, giver, gossipVisible, rows)
    local saved, observed = context.savedPvpGiverEmpty, context.pvpGiverEmpty
    local offered = context.pvpGiverOffers
    local atGiver = snapshot.questDialogue and creatureID("npc") == giver.id
    if not (saved or observed or offered or atGiver) then return end

    local mode = E.value(snapshot, "gameMode")
    local period = calendarPeriod("weekly", snapshot.build, mode, snapshot.observedAt)
    local week = period.boundary
    if offered and (not week or offered.week ~= week or offered.build ~= snapshot.build or offered.mode ~= mode) then
        context.pvpGiverOffers, offered = nil, nil
    end
    local sameScope = type(saved) == "table" and saved.build == snapshot.build and saved.giver == giver.id
        and E.integer(mode) and saved.mode == mode and E.integer(saved.week) and saved.week > 0
    local savedEmpty = sameScope and (not week or week <= saved.week)
    if sameScope and not savedEmpty then snapshot.pvpGiverEmptyUpdate = false end
    if observed and (observed.build ~= snapshot.build or observed.mode ~= mode
        or (week and observed.week and week > observed.week)) then
        observed = nil
        context.pvpGiverEmpty = nil
    end
    if observed and not observed.week and week then observed.week = week end

    if atGiver then
        local empty
        if gossipVisible then
            empty = noQuestOffer(rows, app.Quests.pvpJourney)
        else
            for id in pairs(snapshot.ordinaryOffers or {}) do
                if app.Quests.pvpJourney[id] then empty = false break end
            end
        end
        if empty == true then
            local check = { build = snapshot.build, mode = mode, giver = giver.id, week = week }
            context.pvpGiverEmpty = check
            context.pvpGiverOffers = nil
            -- A partial or still-loading offer list may only affect the current session.
            if week and (not sameScope or week >= saved.week)
                and read(C_GossipInfo and C_GossipInfo.GetNumAvailableQuests) == #rows then
                snapshot.pvpGiverEmptyUpdate = check
            end
            return true, period.recheckAt
        elseif empty == false then
            context.pvpGiverEmpty = nil
            if sameScope then snapshot.pvpGiverEmptyUpdate = false end
            local quests = {}
            for id in pairs(snapshot.ordinaryOffers or {}) do
                if app.Quests.pvpJourney[id] and not publishedJourneyQuests[id] then quests[id] = true end
            end
            offered = week and next(quests) and { build = snapshot.build, mode = mode, week = week, quests = quests } or nil
            context.pvpGiverOffers = offered
            return false, period.recheckAt, offered and offered.quests
        end
    end
    return savedEmpty or observed ~= nil, period.recheckAt, offered and offered.quests
end

local function journeyGiverSnapshot(snapshot, prefs, context, gossipVisible, rows, home)
    local giver = journeyGiver
    local empty, recheckAt, offered = journeyGiverAvailability(snapshot, context, giver, gossipVisible, rows)
    for id, start in pairs(snapshot.ordinaryStarts or {}) do
        local atGiver = start.point.npc == giver.id
        -- A later stage's map pin can exist before the NPC offers the quest.
        local confirmed = publishedJourneyQuests[id] or (atGiver and offered and offered[id])
        if app.Quests.pvpJourney[id] and (not confirmed or (atGiver and empty)) then
            snapshot.ordinaryStarts[id] = nil
        end
    end
    if empty or offered then snapshot.pvpGiverRecheck = recheckAt end

    local match = snapshot.battleground
    local position, faction = E.value(snapshot, "position"), E.value(snapshot, "faction")
    if prefs.content == "pve" or (faction ~= "Alliance" and faction ~= "Horde")
        or E.value(snapshot, "level") ~= app.Pack.levelCap then return end

    local accepted
    for _, quest in ipairs(snapshot.quests) do
        if app.Quests.pvpJourney[quest.id] then
            accepted = true
            if app.Quests.journeyReturn(quest) then
                local point = mapPoint(giver.map, giver.x, giver.y, giver.id)
                if quest.ready == true then identifyJourneyGiver(quest.location and quest.location.point) end
                return point and { point = point }
            end
        end
    end
    local slots = E.value(snapshot, "questSlots")
    if accepted or not position or prefs.goal or prefs.content ~= "pvp" or (match and match.status ~= "available")
        or read(C_GameRules and C_GameRules.IsHardcoreActive) ~= false
        or snapshot.questCoverage ~= "visible log" or not E.integer(slots) or slots == 0 then return end
    local localVisit = position.map == giver.map
    if not localVisit then
        local offeredFlight = snapshot.taxi and snapshot.taxi.origin
        local nearbyBind = home and home.origin ~= "manual" and home.point.map == giver.map
        if E.value(snapshot, "groupSize") ~= 0 or not snapshot.battlegroundOffers
            or not (offeredFlight or nearbyBind) then return end
    end
    if snapshot.questDialogue or empty then return end

    local point = mapPoint(giver.map, giver.x, giver.y, giver.id)
    local distance = localVisit and app.Routes.distance(position, point) or nil
    if not point or (localVisit and not distance) then return end
    local unfinished, completed = {}, {}
    for _, id in ipairs(giver.quests) do
        local complete = Forever.characterQuestCompletion(id, false)
        if complete == true then
            completed[id] = true
        elseif publishedJourneyQuests[id] and complete == false
            and read(C_QuestLog.IsQuestDisabledForSession, id) == false and read(C_QuestLog.IsQuestTask, id) == false then
            unfinished[id] = true
        end
    end
    if next(unfinished) then return { point = point, distance = distance, unfinished = unfinished, completed = completed } end
end

function Forever.capture(revision, prefs, context, home)
    context = context or {}
    local compatible, build, rejection, reported = Forever.compatibility()
    local snapshot = { revision = revision, compatible = compatible, build = build, facts = {}, quests = {} }
    if not compatible then
        snapshot.rejection, snapshot.reportedBuild = rejection, reported
        return snapshot
    end

    local function observe(key, value, source)
        snapshot.facts[key] = E.observed(value, source, revision)
    end

    local clock = read(GetTime)
    snapshot.observedAt = E.finite(clock) and clock or nil
    if context.taxi or context.flightTiming or context.flightHistory or context.hearthTiming or context.hearthHistory or context.tramTiming
        or context.battlegroundHistory or context.dungeonHistory or context.dungeonVisit or context.questTimingHistory
        or context.attunementHandoffHistory
        or (context.questTiming and next(context.questTiming))
        or context.questStopContinuation or context.questApproach
        or context.finishTiming or context.farm or context.hyjalTrip or prefs.sessionSeconds
        or prefs.goal == "raids" or prefs.goal == "gold" or prefs.goal == "skill" then
        local serverTime = read(GetServerTime)
        if E.integer(serverTime) and serverTime > 0 then snapshot.serverTime = serverTime end
    end
    local unsafe, combat, taxi, dead = Forever.travelState()
    -- Explain the gate on this snapshot without querying the player again when it is copied.
    -- Death invalidates the displayed task even while combat or taxi flags linger.
    snapshot.worldReads = dead == true and "dead or ghost" or taxi == true and "taxi flight"
        or combat == true and "combat" or unsafe == false and "enabled" or "unknown"
    -- A missing combat or taxi signal alone need not discard an interrupted cue.
    -- worldReads names only one gate when combat and a taxi overlap.
    snapshot.combatActive = combat
    snapshot.awaitingTravelState = unsafe == nil and dead == false
    observe("unsafe", unsafe, "combat, life and taxi state")
    observe("flying", taxi, "UnitOnTaxi")

    local class = read(UnitClassBase, "player")
    local readableClass = type(class) == "string" and class ~= ""
    local supported = readableClass and supportedClasses[class]
    snapshot.classOutsideCoverage = readableClass and not supported
    observe("class", supported and class or nil, "UnitClassBase")
    observe("level", Forever.playerLevel(), "UnitLevel")
    observe("faction", name(read(UnitFactionGroup, "player")), "UnitFactionGroup")
    observe("gameMode", read(C_GameRules and C_GameRules.GetActiveGameMode), "C_GameRules.GetActiveGameMode")
    observe("mapWaypoint", gameWaypoint(), "C_Map.HasUserWaypoint")
    observe("tomTomNavigation", app.TomTom.active(), "TomTom waypoint arrow")

    if combat == false then
        local cash = read(GetMoney)
        observe("cash", E.integer(cash) and cash or nil, "GetMoney, copper")
    end
    if unsafe ~= false then return snapshot end
    local playerMap, issue = Forever.playerMap()
    snapshot.playerMap = playerMap
    if playerMap then
        local point, missing = Forever.playerPosition(playerMap)
        issue = missing
        observe("position", point, "C_Map.GetPlayerMapPosition")
    end
    snapshot.positionIssue = issue
    if E.value(snapshot, "faction") == "Alliance" then
        local _, _, _, _, _, _, _, instance = read(GetInstanceInfo)
        if instance == app.Pack.deeprunTram.instance then
            snapshot.deeprunTram = {}
            local north, west, height, map = read(UnitPosition, "player")
            if instance == map and E.finite(north) and E.finite(west) and E.finite(height) then
                snapshot.deeprunTram = { north = north, west = west, height = height }
            end
        end
    end
    observe("bind", name(read(GetBindLocation)), "GetBindLocation, name only")
    local hearthTrip = context.hearthTiming
    local hearth = hearthSnapshot(clock)
    if hearthTrip and hearthTrip.succeededAt and hearth and not hearth.startedAt then
        -- A zero reading just after the cast cannot authorize a second return.
        hearth.ready, hearth.remaining = nil, nil
    end
    observe("hearth", hearth, "C_Item possession, usability and current-session cooldown")
    if hearthTrip and hearthTrip.succeededAt and not hearthTrip.home and playerMap and playerMap ~= hearthTrip.origin then
        observe("hearthLandingSubzone", name(read(GetSubZoneText)), "GetSubZoneText at observed arrival")
    end
    snapshot.taxiOpen = context.taxi == true
    if snapshot.taxiOpen then
        snapshot.taxi, snapshot.taxiSession = taxiSnapshot(), context.taxiSession
    end
    if snapshot.taxiOpen or context.flightChecks then rememberFlightCheck(snapshot, context) end
    local groups = read(GetNumGroupMembers)
    observe("groupSize", E.integer(groups) and groups or nil, "GetNumGroupMembers")
    snapshot.outdoorGroup = E.integer(groups) and groups > 1 and readOne(IsInInstance) == false
    if app.DungeonWrist.selected(prefs) or prefs.goal == "tier" then
        Forever.captureSetParty(snapshot, prefs.goal == "tier")
    end
    if E.integer(groups) and groups > 1 then
        if not context.confirmedGroupSize or groups == context.confirmedGroupSize then
            snapshot.groupQuest = context.groupQuest
            snapshot.groupOccurrence = context.groupOccurrence
            snapshot.groupEntrance = context.groupEntrance
            snapshot.confirmedGroupSize = context.confirmedGroupSize
        end
        if not playerMap then
            local map, dungeon = currentPartyMap()
            if map then snapshot.weeklyParty = { map = map, dungeon = dungeon } end
        end
    end
    local gate = context.weeklyGate
    if gate and (playerMap ~= gate.map or not snapshot.groupQuest or snapshot.groupOccurrence ~= gate.group) then
        context.weeklyGate = nil
    end
    local locale = read(GetLocale)
    if locale == "enUS" then snapshot.zone = mapLabel(playerMap) end
    snapshot.dailyWindow = calendarPeriod("daily", snapshot.build, E.value(snapshot, "gameMode"), clock)
    snapshot.weeklyWindow = Forever.weeklyWindow()
    keySnapshot(snapshot, prefs)
    local gossipVisible, gossipRows
    if C_QuestLog then
        local detail
        snapshot.offers, snapshot.weeklyOffers, gossipVisible, gossipRows, detail = questOffers(context, playerMap)
        chainSnapshot(snapshot)
        snapshot.tradeFollowUp = tradeFollowUp(snapshot, playerMap, gossipVisible, gossipRows, detail)
        local progress = plain(QuestFrameProgressPanel)
        local progressVisible = read(field(progress, "IsVisible", "function"), progress) == true
        if context.moteHandIn and progressVisible then
            local id = Forever.eventQuestID(read(GetQuestID))
            snapshot.moteProgressVisible = not id or id == context.moteHandIn
        end
        snapshot.questDialogue = gossipVisible or detail ~= nil or progressVisible
        if context.activeQuestPage and gossipVisible and not (detail or progressVisible) then
            snapshot.conversationHandIns = conversationHandIns(gossipRows)
        end
        local attunement = detail and app.Quests.chainByID[detail.id]
        if attunement and attunement.chain.rewardItem and snapshot.offers[detail.id] then
            snapshot.attunementQuestPane = true
        end
        if detail and detail.id == app.Watchers.owlQuest and name(detail.title) and app.Watchers.offer(detail.id, true, playerMap) then
            snapshot.attunementQuestPane = true
            snapshot.watchersOwlOffer = acceptReady()
        end
        if detail and app.Writs.byQuest[detail.id] and name(detail.title) then
            snapshot.writOffer = { id = detail.id, ready = acceptReady() }
        end
        if detail and app.ClassBooks.quests[detail.id] and name(detail.title) then
            snapshot.classBookOffer = { id = detail.id, ready = acceptReady() }
        end
        if detail and app.Raids.hyjalQuests[detail.id] and name(detail.title) then
            snapshot.hyjalRaidOffer = { id = detail.id, ready = acceptReady(), giver = name(read(UnitName, "npc")) }
        end
        if progressVisible then
            local id = Forever.eventQuestID(read(GetQuestID))
            if app.Raids.hyjalQuests[id] then
                snapshot.hyjalRaidHandIn = { id = id, giver = name(read(UnitName, "npc")) }
            end
        end
        local nativeLimit = C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept
        local limit
        if type(nativeLimit) == "function" then
            limit = read(nativeLimit)
        else
            limit = Constants and Constants.QuestLogConsts
                and plain(Constants.QuestLogConsts.MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT)
        end
        if not E.integer(limit) or limit == 0 then limit = nil end
        local count
        snapshot.quests, snapshot.questCoverage, count, snapshot.questStarts =
            questSnapshot(playerMap, prefs, snapshot, limit, context, detail)
        if snapshot.questDialogue and (not prefs.goal or prefs.goal == "quests" or prefs.goal == "legacy") then
            local allowRecurring = prefs.content ~= "pvp" and prefs.goal ~= "legacy"
            snapshot.ordinaryOffers = ordinaryOffers(snapshot, context, gossipVisible, gossipRows, detail, allowRecurring)
            for _, offer in pairs(snapshot.ordinaryOffers) do
                if offer.weekly then
                    local period = calendarPeriod("weekly", snapshot.build, E.value(snapshot, "gameMode"), clock)
                    if not period.boundary or period.boundary == snapshot.weeklyWindow then
                        snapshot.weeklyOfferWindow = period
                    end
                    break
                end
            end
        end
        if progressVisible then snapshot.collectionRequirements = collectionRequirements(snapshot, progress) end
        snapshot.questStarts = snapshot.questStarts or {}
        local slots
        if E.integer(count) and E.integer(limit) and limit > 0 then slots = math.max(0, limit - count) end
        observe("questSlots", slots, "Quest log count and the client's quest log limit")
        snapshot.wristDialogue = wristDialogue(snapshot, prefs, progressVisible, gossipVisible, gossipRows, detail)
        snapshot.setDialogue = setDialogue(snapshot, prefs, progressVisible, gossipVisible, gossipRows, detail)
        snapshot.timbermaw = timbermawSnapshot(snapshot, prefs, progressVisible, gossipVisible, gossipRows, detail)
        snapshot.argentDawn = argentSnapshot(snapshot, prefs, progressVisible, gossipVisible, gossipRows, detail)
        snapshot.unstableMagic = motesSnapshot(snapshot, prefs, progressVisible, gossipVisible, gossipRows, detail)
        snapshot.twilight = twilightSnapshot(snapshot, prefs, progressVisible, gossipVisible, gossipRows, detail)
        snapshot.barkskin = barkskinSnapshot(snapshot, prefs, progressVisible, gossipVisible, gossipRows, detail)
        if context.hyjalTrip then
            snapshot.hyjalAccess = hyjalSnapshot(snapshot, prefs, progressVisible, gossipVisible, gossipRows, detail)
        end
        if context.blastedChoice or playerMap == app.Pack.blastedBuffs.givers.drazial.map then
            snapshot.blastedBuff = blastedSnapshot(snapshot, prefs, context.blastedChoice,
                progressVisible, gossipVisible, gossipRows, detail)
        end
        snapshot.fishingTournament =
            app.FishingTournament.capture(snapshot, prefs, context, gossipVisible, gossipRows, detail, progressVisible)
        snapshot.darkmoonTrophies =
            app.Darkmoon.captureDialogue(snapshot, prefs, gossipVisible, gossipRows, detail, progressVisible)
        snapshot.shadowforge = app.Shadowforge.capture(snapshot, gossipVisible, gossipRows, detail,
            detail and app.Shadowforge.quests[detail.id] and acceptReady(), progressVisible)
    else
        snapshot.questCoverage = "unknown"
    end
    snapshot.weeklyGiver, snapshot.weeklyReturn = weeklyGiverSnapshot(snapshot, prefs, context, gossipVisible, gossipRows)
    if prefs.content ~= "pve" and (not prefs.goal or prefs.goal == "quests" or prefs.goal == "legacy") then
        local wanted = {}
        for _, quest in ipairs(snapshot.quests) do
            local journey = app.Quests.pvpJourney[quest.id]
            if journey and journey.map and quest.pvpObjective and quest.ready == false
                and quest.complete == false and quest.failed == false and not quest.pvpObjective.complete then
                wanted[journey.id] = true
            end
        end
        local expected = next(wanted) and wanted or nil
        local legacyFocus = prefs.goal == "legacy"
        if not prefs.goal or expected or legacyFocus then
            local pvpAuto = not prefs.goal and prefs.content == "pvp"
            local localPanel = prefs.sessionSeconds and context.battlegroundPanel
            snapshot.battleground, snapshot.journeyMatches, snapshot.battlegroundOffers =
                battlegroundSnapshot(groups, expected, pvpAuto or legacyFocus or localPanel
                    or (prefs.sessionSeconds and context.battlegroundHistory))
        end
        if expected or legacyFocus or (not prefs.goal and (prefs.content == "pvp" or snapshot.battleground)) then
            local travelGoals = not prefs.sessionSeconds and expected
            snapshot.battlemasters, snapshot.nearestBattlemaster, snapshot.battlemasterTravel =
                battlemasterSnapshot(snapshot, groups, travelGoals, not prefs.saveHearth and home, context.battlegroundPanel)
        end
    end
    snapshot.pvpJourneyGiver = journeyGiverSnapshot(snapshot, prefs, context, gossipVisible, gossipRows, home)
    return snapshot
end

function Forever.selectedTaxiOffer(snapshot, session, slot)
    local taxi = snapshot and snapshot.taxi
    if not taxi or not taxi.origin or not session or snapshot.taxiSession ~= session then return end
    local selected = taxi.bySlot and taxi.bySlot[slot]
    if selected and selected.state == "reachable" and selected.id ~= taxi.origin
        and selected.point and E.integer(selected.fare) then return selected end
end

function Forever.captureGearPvP(snapshot, prefs, context, home)
    if E.value(snapshot, "unsafe") ~= false or read(C_GameRules and C_GameRules.IsHardcoreActive) ~= false then return end
    local groups = E.value(snapshot, "groupSize")
    snapshot.battleground, snapshot.journeyMatches, snapshot.battlegroundOffers =
        battlegroundSnapshot(groups, nil, true)
    snapshot.battlemasters, snapshot.nearestBattlemaster, snapshot.battlemasterTravel =
        battlemasterSnapshot(snapshot, groups, nil, not prefs.saveHearth and home, context.battlegroundPanel)
end

local taxiRefusals = {
    ERR_TAXINOSUCHPATH = true,
    ERR_TAXINOTENOUGHMONEY = true,
    ERR_TAXITOOFARAWAY = true,
    ERR_TAXINOVENDORNEARBY = true,
    ERR_TAXINOTVISITED = true,
    ERR_TAXIPLAYERBUSY = true,
    ERR_TAXIPLAYERALREADYMOUNTED = true,
    ERR_TAXIPLAYERSHAPESHIFTED = true,
    ERR_TAXIPLAYERMOVING = true,
    ERR_TAXINOTELIGIBLE = true,
    ERR_TAXINOTSTANDING = true,
}

function Forever.isTaxiRefusal(index)
    index = plain(index)
    if E.integer(index) and index > 0 then
        return taxiRefusals[read(GetGameMessageInfo, index)] == true
    end
    return false
end

function Forever.observeTaxiSelection(callback)
    if type(hooksecurefunc) == "function" and type(TakeTaxiNode) == "function" then
        return pcall(hooksecurefunc, "TakeTaxiNode", function(slot)
            slot = plain(slot)
            if E.integer(slot) and slot > 0 then callback(slot) end
        end)
    end
    return false
end

function Forever.eventQuestID(value)
    value = plain(value)
    if E.integer(value) and value > 0 then return value end
end

function Forever.eventCash(value)
    value = plain(value)
    if E.integer(value) then return value end
end
