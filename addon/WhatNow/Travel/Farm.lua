local _, app = ...
local FarmTravel = {}
app.FarmTravel = FarmTravel

local E, F, Routes, Economy = app.Evidence, app.Forever, app.Routes, app.Economy
FarmTravel.approachRange = 2 * Routes.serviceRange
FarmTravel.minimumWorkTime = 60

local sites = {}
for _, profile in ipairs(Economy.materials) do
    if profile.gathering or profile.key == "runecloth" then
        for _, area in ipairs(profile.areas) do
            local flights = app.Pack.goldFlightNodes[tostring(area.map)]
            if flights then sites[#sites + 1] = { area = area, profile = profile, flights = flights } end
        end
    end
end

local function scoped(state, snapshot)
    local saved = state.farmTravel
    if type(saved) == "table" and type(saved.intent) == "string" and E.integer(saved.serial)
        and saved.build == snapshot.build and saved.mode == E.value(snapshot, "gameMode")
        and saved.faction == E.value(snapshot, "faction") and not (state.progress[saved.intent] or {}).client then
        return saved
    end
end

function FarmTravel.active(state, snapshot)
    local travel = scoped(state, snapshot)
    if travel and state.prefs.goal == "gold" and state.prefs.content ~= "pvp"
        and not state.later["farm-route:" .. tostring(travel.site)] then
        return travel
    end
end

local function intent(state, snapshot, area, profile)
    local saved = scoped(state, snapshot)
    local serial = saved and saved.serial
    if not serial then
        serial = (type(state.farmTravel) == "table" and E.integer(state.farmTravel.serial) and state.farmTravel.serial or 0) + 1
    end
    local mode, faction = E.value(snapshot, "gameMode"), E.value(snapshot, "faction")
    local key = "gold-trip:" .. snapshot.build .. ":" .. mode .. ":" .. faction .. ":" .. serial
    return { intent = key, serial = serial, build = snapshot.build, mode = mode,
        faction = faction, site = area.id, item = profile.item }
end

local function materialReady(area, profile, slots, ranks)
    local gathering = profile.gathering
    if gathering then
        local rank = ranks[gathering.skill]
        if rank == nil then
            rank = app.Character.gatheringRank(slots, gathering) or false
            ranks[gathering.skill] = rank
        end
        if not E.integer(rank) or rank < area.minimumSkill then return false end
    end
    local item = profile.item
    local count = F.itemCount(item)
    if not E.integer(count) then return false end
    local family = F.read(C_Item and C_Item.GetItemFamily, item)
    local free, partial = app.Character.reagentBagRoom({ [item] = true }, { [item] = count }, family)
    return free == true or next(partial) ~= nil
end

local function prefer(choice, best, active)
    if not best then return true end
    if active then
        local a, b = choice.farmTravel, best.farmTravel
        local current = a.site == active.site and a.item == active.item
        local other = b.site == active.site and b.item == active.item
        if current ~= other then return current end
    end
    if choice.travelCost ~= best.travelCost then return choice.travelCost < best.travelCost end
    if choice.travelDistance ~= best.travelDistance then return choice.travelDistance < best.travelDistance end
    if choice.key ~= best.key then return choice.key < best.key end
    return choice.item < best.item
end

local function departureCheck(state, snapshot, step, point)
    local origin = F.checkFarmFlight(snapshot, point, step.giverFlightNode, step.farmApproachRange)
    if not origin then return end
    local checked = snapshot.flightCheck
    local fare = checked and checked.origin == origin.id and (checked.fares or {})[step.giverFlightNode]
    if fare then
        local budget = app.Budget.preview(state, step.flightIntent, snapshot, 0)
        if not app.Budget.canReserve(budget, state.prefs, fare, E.value(snapshot, "cash"), 0) then return end
    end
    return origin
end

function FarmTravel.candidate(state, snapshot, home, localFarm)
    if state.prefs.goal ~= "gold" or state.prefs.content == "pvp" or app.State.isPaused(state)
        or snapshot.farmActive or state.finish or (state.flight and state.flight.pending)
        or E.value(snapshot, "unsafe") ~= false or E.value(snapshot, "flying") ~= false
        or E.value(snapshot, "groupSize") ~= 0 or not E.integer(snapshot.build)
        or not E.integer(E.value(snapshot, "gameMode")) or not snapshot.compatible or F.read(IsInInstance) ~= false then return end
    local position, faction = E.value(snapshot, "position"), E.value(snapshot, "faction")
    if not position or (faction ~= "Alliance" and faction ~= "Horde")
        or E.value(snapshot, "level") ~= app.Pack.levelCap then return end
    local remaining, unknown = app.State.sessionRemaining(state, snapshot.serverTime)
    if unknown or (remaining and remaining <= FarmTravel.minimumWorkTime) then return end
    local active = FarmTravel.active(state, snapshot)
    local alternative = localFarm and localFarm.farmAlternative
    if localFarm and not (active or alternative) then return end
    local slots = snapshot.professionSlots or app.Character.professionSlots() or {}
    local ranks = {}
    local best, checkedMaps = nil, {}
    for _, site in ipairs(sites) do
        local area, profile = site.area, site.profile
        local continuing = active and active.site == area.id and active.item == profile.item
        local key = "farm-route:" .. area.id
        local allowed = not state.later[key] and (not state.pinned or state.pinned == key)
            and (continuing or (not localFarm or (alternative and localFarm.item == profile.item and alternative ~= area.id)))
        if allowed and (continuing or position.map ~= area.map) and materialReady(area, profile, slots, ranks) then
            local point = F.mapPoint(area.map, area.point.x, area.point.y)
            local travel = intent(state, snapshot, area, profile)
            local range = area.flightApproachRange or FarmTravel.approachRange
            local step = {
                key = key, goal = "gold", content = "pve", item = profile.item, itemName = profile.name,
                title = area.destination, destination = area.destination, label = "Find " .. profile.term, priority = -0.5,
                fallback = true, point = point, flightIntent = travel.intent, farmTravel = travel, farmApproachRange = range,
                reason = "Reach " .. area.destination .. " in " .. area.zone .. " to gather " .. profile.name .. "."
                    .. " The current yield and sale proceeds are unknown.",
                evidence = "Reviewed Gold source and current travel options",
            }
            if alternative and alternative ~= area.id then
                step.reason = "Your local measurement supports checking another source. " .. step.reason
            end
            if profile.mining then
                step.reason = step.reason .. " Search around the reported vein approach. Current deposits are unknown."
            end
            if point then
                local distance = Routes.distance(position, point)
                if distance then
                    if continuing and not remaining and distance > Routes.arrivalRange and distance <= range
                        and not Economy.farmSiteReady(snapshot, area) then
                        step.localRange, step.worldPin, step.travelLabel = range, point, step.label
                        step.travelCost, step.travelDistance = 0, distance
                        step.priority = 0.5
                        step.reason = step.reason .. " Follow the local paths using the bearing to the reviewed area."
                    end
                else
                    step.giverFlightNode = site.flights[faction]
                    if snapshot.taxiOpen and not checkedMaps[area.map] then
                        F.captureDirectFlightOffers(snapshot, area.map)
                        checkedMaps[area.map] = true
                    end
                    local action, offer = Routes.serviceTravelOption(state, snapshot, step, home)
                    if action then
                        step.label, step.travelCost = action, offer and offer.fare or 0
                        step.travelDistance = Routes.distance(offer and offer.point or home.point, point)
                    elseif not remaining and not snapshot.taxiOpen then
                        local origin = departureCheck(state, snapshot, step, point)
                        if origin then
                            local npcPoint, npcName = app.FlightNetwork.masterApproach(origin)
                            local approach = npcPoint or origin.point
                            step.label, step.destination, step.travelLabel = "Check flight", npcName or origin.name, "Check flight"
                            step.point, step.worldPin, step.localRange = approach, approach, Routes.flightMasterRange
                            step.giverFlightNode = nil
                            step.travelCost, step.travelDistance = math.huge, Routes.distance(position, origin.point)
                            step.reason = step.reason .. " Ask this discovered flight master for the current offer and fare."
                        end
                    end
                end
                if step.travelCost and prefer(step, best, active) then best = step end
            end
        end
    end
    return best
end

function FarmTravel.measured(state, sample, item, gain)
    local travel = state.farmTravel
    if type(travel) == "table" and E.integer(sample.observedAt) and gain > 0 and travel.item == item
        and travel.site == sample.site and travel.build == sample.build and travel.mode == sample.mode
        and travel.faction == sample.faction and type(travel.intent) == "string" then
        app.State.record(state, travel.intent, "client")
        if state.pinned == "farm-route:" .. travel.site then state.pinned = nil end
    end
end
