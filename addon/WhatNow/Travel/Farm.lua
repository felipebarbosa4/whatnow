local _, app = ...
local FarmTravel = {}
app.FarmTravel = FarmTravel

local E, F, Routes, Economy = app.Evidence, app.Forever, app.Routes, app.Economy
FarmTravel.approachRange = 2 * Routes.serviceRange
FarmTravel.minimumWorkTime = 60

local sites, byArea = {}, {}
for _, profile in ipairs(Economy.materials) do
    if profile.gathering or profile.key == "runecloth" then
        for _, area in ipairs(profile.areas) do
            local flights = app.Pack.goldFlightNodes[tostring(area.map)]
            if flights then
                local site = { area = area, profile = profile, flights = flights }
                sites[#sites + 1] = site
                byArea[area.id] = site
            end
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

-- Preserve the serial used by the fare ledger. A rejected destination
-- cannot certify a later arrival or earn credit for unrelated gathering.
function FarmTravel.withdraw(state, snapshot)
    local travel, position = scoped(state, snapshot), E.value(snapshot, "position")
    local flight = state.flight
    if not travel or not travel.autoDeadline or not position or position.map ~= travel.sourceMap
        or state.prefs.goal or state.pinned or state.finish
        or (flight and (flight.pending or (flight.spent or 0) > 0
            or (flight.reservation and not app.Budget.deliveryOffer(state, snapshot)))) then return end
    state.farmTravel = { intent = travel.intent, serial = travel.serial,
        build = travel.build, mode = travel.mode, faction = travel.faction }
end

function FarmTravel.active(state, snapshot)
    local travel = scoped(state, snapshot)
    if not travel or not travel.site then return end
    if not state.prefs.goal and state.prefs.content ~= "pvp" and not state.pinned and not state.finish
        and E.integer(travel.autoDeadline) and E.integer(travel.evidenceUntil)
        and not state.later["farm-route:" .. tostring(travel.site)] then
        local remaining, _, deadline = app.State.sessionRemaining(state, snapshot.serverTime)
        local site, position = byArea[travel.site], E.value(snapshot, "position")
        if remaining and remaining > 0 and deadline == travel.autoDeadline and snapshot.serverTime < travel.evidenceUntil
            and E.finite(snapshot.observedAt)
            and site and position and position.map == site.area.map and not state.later[travel.site] then return travel end
    end
    if state.prefs.goal == "gold" and state.prefs.content ~= "pvp"
        and not state.later["farm-route:" .. tostring(travel.site)] then
        local position = E.value(snapshot, "position")
        if E.integer(travel.evidenceUntil) and position and position.map == travel.sourceMap
            and state.pinned ~= "farm-route:" .. travel.site
            and (not E.integer(snapshot.serverTime) or snapshot.serverTime >= travel.evidenceUntil) then return end
        return travel
    end
end

function FarmTravel.approachEstimate(state, snapshot, site, point, landing, bind)
    local estimate = app.Timing.estimate(state.farmApproachSamples, snapshot, function(sample)
        if sample.site ~= site or not app.Timing.matchesPack(sample.pack) or sample.landing ~= landing
            or sample.bind ~= bind or type(sample.point) ~= "table" then return false end
        local distance = Routes.distance(point, sample.point)
        return distance and distance <= Routes.arrivalRange
    end)
    if estimate and estimate.count >= 2 then return estimate end
end

function FarmTravel.observeApproach(state, snapshot, context, arrival)
    if not (arrival or context.farmApproach) then return end
    local active = FarmTravel.active(state, snapshot)
    local site = active and byArea[active.site]
    local position = E.value(snapshot, "position")
    local now = snapshot.observedAt
    if not (site and position and position.map == site.area.map and E.finite(now))
        or E.value(snapshot, "unsafe") ~= false or E.value(snapshot, "groupSize") ~= 0 or app.State.isPaused(state)
        or state.finish or F.otherWaypoint(state.prefs)
        or (state.pinned and state.pinned ~= "farm-route:" .. active.site) then
        context.farmApproach = nil
        return
    end
    local area = site.area
    local target = F.mapPoint(area.map, area.point.x, area.point.y)
    local distance = Routes.distance(position, target)
    if not distance or distance > (area.flightApproachRange or FarmTravel.approachRange) then
        context.farmApproach = nil
        return
    end
    local ready = Economy.farmSiteReady(snapshot, area)
    if arrival then
        context.farmApproach = nil
        if ready or distance <= Routes.arrivalRange
            or (arrival.landing and arrival.landing ~= site.flights[active.faction]) then return end
        context.farmApproach = {
            intent = active.intent, site = active.site, point = arrival.point, landing = arrival.landing,
            bind = arrival.bind, startedAt = now,
        }
    end
    local approach = context.farmApproach
    if not approach then return end
    if approach.intent ~= active.intent or approach.site ~= active.site or now < approach.startedAt
        or (approach.bind and approach.bind ~= E.value(snapshot, "bind")) then
        context.farmApproach = nil
        return
    end
    if not ready then
        snapshot.farmApproach = approach
        return
    end
    context.farmApproach = nil
    local observedAt = snapshot.serverTime
    if not E.integer(observedAt) or observedAt <= 0 or now <= approach.startedAt then return end
    state.farmApproachSamples = app.Timing.append(state.farmApproachSamples, {
        site = approach.site, point = approach.point, landing = approach.landing, bind = approach.bind,
        seconds = now - approach.startedAt, observedAt = observedAt, pack = app.Pack.revision,
        build = active.build, faction = active.faction, mode = active.mode,
    })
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
    return app.Character.materialRoom(item, F.itemCount(item)) == true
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
    local budget = app.Budget.preview(state, step.flightIntent, snapshot, 0)
    local cash = E.value(snapshot, "cash")
    return F.checkFarmFlight(snapshot, point, step.giverFlightNode, step.farmApproachRange, function(fare)
        return app.Budget.canReserve(budget, state.prefs, fare, cash, 0)
    end)
end

local function localApproachFits(state, snapshot, step, remaining)
    local approach = snapshot.farmApproach
    if not approach or approach.intent ~= step.flightIntent then return end
    local estimate = FarmTravel.approachEstimate(state, snapshot, approach.site, approach.point, approach.landing, approach.bind)
    if not estimate then return end
    local seconds = approach.startedAt + estimate.maximum - snapshot.observedAt
    if seconds <= 0 or seconds + FarmTravel.minimumWorkTime >= remaining then return end
    local recheck = math.min(seconds, remaining - seconds - FarmTravel.minimumWorkTime, estimate.expiresAt - snapshot.serverTime)
    step.travelRecheckAt = snapshot.observedAt + recheck
    return true
end

local function comparedDeparture(state, snapshot, step, home, localFarm, alternative, remaining)
    local label, offer, seconds, estimate, approach = Routes.serviceTravelOption(state, snapshot, step, home)
    if not (label and alternative and alternative.target) or state.pinned == step.key then return label, offer end
    local fare = offer and offer.fare or 0
    local priced = remaining and alternative.localVendorHigh and alternative.remoteVendorLow
    if fare == 0 and not priced then return label, offer end

    local profitable, detail, recheck, advantage = Economy.farmTravelComparison(alternative, fare, remaining, seconds)
    local travelExpiry
    if not offer and priced and snapshot.taxiOpen then
        local flight, quote, duration, flightEstimate, flightApproach =
            Routes.serviceTravelOption(state, snapshot, step, home, "taxi")
        if flight then
            travelExpiry = math.min(estimate.expiresAt, flightEstimate.expiresAt,
                approach and approach.expiresAt or math.huge, flightApproach and flightApproach.expiresAt or math.huge)
            local flightWins, flightDetail, flightRecheck, flightAdvantage =
                Economy.farmTravelComparison(alternative, quote.fare, remaining, duration)
            if flightAdvantage > advantage then
                label, offer = flight, quote
                profitable, detail, recheck = flightWins, flightDetail, flightRecheck
            end
        end
    end
    local selected = profitable and step or localFarm
    selected.reason = selected.reason .. "\n" .. detail
    if E.finite(snapshot.observedAt) then
        local untilChange = travelExpiry and math.min(recheck or math.huge, travelExpiry - snapshot.serverTime) or recheck
        if untilChange then
            selected.travelRecheckAt = math.min(selected.travelRecheckAt or math.huge, snapshot.observedAt + untilChange)
        end
    end
    if profitable then return label, offer end
end

local function collectDepartures(options, state, snapshot, step, home, remote)
    local here = snapshot.autoFarmBaseline
    local window = math.min(here.seconds, math.floor(remote.shortest))
    for _, mode in ipairs({ "hearth", "taxi" }) do
        local label, quote, seconds, estimate, approach = Routes.serviceTravelOption(state, snapshot, step, home, mode, remote)
        if label and seconds and estimate then
            local fare = quote and quote.fare or 0
            local low, high = Economy.autoTripValue(here, remote, seconds, fare, window)
            -- Only a competitive, affordable trip can limit the common window.
            if low and low >= high * 1.5 then
                options.seconds = math.min(options.seconds or window, window)
                options.expiresAt = math.min(options.expiresAt or here.expiresAt, remote.expiresAt,
                    estimate.expiresAt, approach and approach.expiresAt or math.huge)
                options[#options + 1] = {
                    step = step, remote = remote, seconds = seconds, fare = fare, mode = mode, label = label,
                    fastest = estimate.minimum + (approach and approach.minimum or 0),
                    distance = Routes.distance(quote and quote.point or home.point, step.point),
                }
            elseif low then
                Economy.watchFarmPremium(snapshot, here.high, remote.vendorLow, seconds, fare, window)
            end
        end
    end
end

local function cheaper(a, b)
    if a.fare ~= b.fare then return a.fare < b.fare end
    if a.step == b.step then return a.mode == "hearth" end
    if a.distance ~= b.distance then return a.distance < b.distance end
    if a.step.key ~= b.step.key then return a.step.key < b.step.key end
    return a.step.item < b.step.item
end

local function bestDeparture(options, here, window)
    local winner, net, localHigh, best
    for _, route in ipairs(options) do
        local low, high, value = Economy.autoTripValue(here, route.remote, route.seconds, route.fare, window)
        if low and low >= high * 1.5 and (not winner or value > best or (value == best and cheaper(route, winner))) then
            winner, net, localHigh, best = route, low, high, value
        end
    end
    return winner, net, localHigh, best
end

local function autoDeparture(options, snapshot, remaining)
    local here, window = snapshot.autoFarmBaseline, options.seconds
    local winner, net, localHigh, value = bestDeparture(options, here, window)
    if not winner then return end
    -- A different destination can win before this one loses to staying put.
    -- Use cached observations only, bounded by the ten-minute sample cap.
    local cutoff = FarmTravel.minimumWorkTime
    for shorter = window - 1, cutoff + 1, -1 do
        if bestDeparture(options, here, shorter) ~= winner then cutoff = shorter break end
    end
    local step, travel = winner.step, winner.step.farmTravel
    travel.autoDeadline = snapshot.serverTime + remaining
    travel.sourceMap = E.value(snapshot, "position").map
    travel.evidenceUntil = math.min(here.expiresAt, winner.remote.expiresAt, snapshot.serverTime + window)
    local expires = math.min(options.expiresAt, travel.evidenceUntil, travel.autoDeadline - cutoff)
    step.travelRecheckAt = snapshot.observedAt + expires - snapshot.serverTime
    step.measuredAutoFarm, step.farmTravelMode = true, winner.mode
    step.farmEstimate = Economy.farmEstimate(winner.remote, window, winner.fastest, winner.fare)
    -- The lower bound uses the full trip. The high estimate above uses the fastest observed trip.
    step.farmEstimate.low = net
    step.farmEstimate.lowRate, step.farmEstimate.longest = winner.remote.vendorLow, winner.seconds
    step.farmEstimate.mode = winner.mode
    step.label, step.travelCost, step.travelDistance = winner.label, winner.fare, winner.distance
    step.reason = step.reason .. "\n" .. string.format(
        "Over %d seconds, the vendor estimate after travel is at least %d copper versus up to %d here.",
        window, net, localHigh)
    local alternative, other, runnerUp
    for _, route in ipairs(options) do
        if route.step ~= step then
            local low, _, estimate = Economy.autoTripValue(here, route.remote, route.seconds, route.fare, window)
            if estimate and (not runnerUp or estimate > runnerUp) then
                alternative, other, runnerUp = route, low, estimate
            end
        end
    end
    if alternative then
        local destination = alternative.step.title .. " (" .. alternative.step.itemName .. ")"
        step.reason = step.reason .. " " .. string.format(
            "For %s, the same window gives a net vendor estimate of %d copper.", destination, other)
        if value == runnerUp and winner.fare < alternative.fare then
            step.reason = step.reason .. " Equal returns favor the lower fare."
        elseif value > runnerUp and net == other then
            step.reason = step.reason .. " The difference is less than one copper before rounding."
        end
    end
    step.reason = step.reason .. " These estimates include observed wallet changes. Return costs, supplies from stock and auction proceeds and fees are unknown."
    if here.passive or winner.remote.passive or (alternative and alternative.remote.passive) then
        step.reason = step.reason .. Economy.passiveNote
    end
    return step
end

function FarmTravel.candidate(state, snapshot, home, localFarm)
    local auto = not state.prefs.goal and (snapshot.autoFarmBaseline or (snapshot.farmTarget and snapshot.farmTarget.autoDeadline))
    if (state.prefs.goal ~= "gold" and not auto) or state.prefs.content == "pvp" or app.State.isPaused(state)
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
    if localFarm and not (active or alternative or auto) then return end
    local slots = snapshot.professionSlots or app.Character.professionSlots() or {}
    local ranks = {}
    local best, checkedMaps, departures = nil, {}, {}
    for _, site in ipairs(sites) do
        local area, profile = site.area, site.profile
        local continuing = active and active.site == area.id and active.item == profile.item
        local key = "farm-route:" .. area.id
        local alternate = alternative and localFarm.item == profile.item
            and (alternative.target == area.id or (alternative.excluded and not alternative.excluded[area.id]))
        local resume = continuing and (not localFarm or not localFarm.farmAtSite or position.map == area.map
            or state.pinned == key)
        local remote
        if snapshot.autoFarmBaseline and E.finite(snapshot.observedAt) and position.map ~= area.map and (snapshot.taxiOpen or home)
            and (area.faction == faction or area.faction == "Neutral") and app.Pack.levelCap >= area.minimumLevel then
            remote = Economy.autoRemoteRange(state, snapshot, area, profile)
        end
        local allowed = not state.later[key] and (not state.pinned or state.pinned == key)
            and ((auto and (remote or (continuing and Economy.autoRemoteRange(state, snapshot, area, profile))))
                or (not auto and (resume or not localFarm or alternate)))
        if allowed and (continuing or position.map ~= area.map) and materialReady(area, profile, slots, ranks) then
            local point = F.mapPoint(area.map, area.point.x, area.point.y)
            local travel = intent(state, snapshot, area, profile)
            if alternate then
                travel.sourceMap, travel.evidenceUntil = position.map, alternative.expiresAt
            elseif continuing then
                travel.sourceMap, travel.evidenceUntil = active.sourceMap, active.evidenceUntil
                travel.autoDeadline = active.autoDeadline
            end
            local range = area.flightApproachRange or FarmTravel.approachRange
            local step = {
                key = key, goal = "gold", content = "pve", item = profile.item, itemName = profile.name,
                title = area.destination, destination = area.destination, label = "Find " .. profile.term, priority = -0.5,
                materialSource = area,
                fallback = true, point = point, flightIntent = travel.intent, farmTravel = travel, farmApproachRange = range,
                reason = "Reach " .. area.destination .. " in " .. area.zone .. " to gather " .. profile.name .. "."
                    .. " The current yield and sale proceeds are unknown.",
                evidence = "Reviewed Gold source and current travel options",
            }
            if alternate then
                if alternative.target then
                    step.priority = 0.25
                    step.reason = "Your comparable local runs found a stronger source for this material. " .. step.reason
                else
                    step.reason = "Your recent local run supports checking another source. " .. step.reason
                end
            end
            if profile.mining then
                step.reason = step.reason .. " Search around the reported vein approach. Current deposits are unknown."
            end
            if point then
                local distance = Routes.distance(position, point)
                if distance then
                    if continuing and distance > Routes.arrivalRange and distance <= range
                        and not Economy.farmSiteReady(snapshot, area)
                        and (not remaining or localApproachFits(state, snapshot, step, remaining)) then
                        step.localRange, step.worldPin, step.travelLabel = range, point, step.label
                        step.travelCost, step.travelDistance = 0, distance
                        step.priority = 0.5
                        if auto then
                            step.measuredAutoFarm = true
                            step.travelRecheckAt = math.min(step.travelRecheckAt, snapshot.observedAt + travel.evidenceUntil - snapshot.serverTime)
                        end
                        step.reason = step.reason .. " Follow the local paths using the bearing to the reviewed area."
                    end
                else
                    step.giverFlightNode = site.flights[faction]
                    if snapshot.taxiOpen and not checkedMaps[area.map] then
                        F.captureDirectFlightOffers(snapshot, area.map)
                        checkedMaps[area.map] = true
                    end
                    local action, offer
                    if remote then
                        collectDepartures(departures, state, snapshot, step, home, remote)
                    else
                        action, offer = comparedDeparture(state, snapshot, step, home, localFarm, alternate and alternative, remaining)
                    end
                    if action then
                        step.farmTravelMode = offer and "taxi" or "hearth"
                        step.label, step.travelCost = action, offer and offer.fare or 0
                        step.travelDistance = Routes.distance(offer and offer.point or home.point, point)
                    elseif not remaining and not snapshot.taxiOpen then
                        local origin, landing = departureCheck(state, snapshot, step, point)
                        if origin then
                            local npcPoint, npcName = app.FlightNetwork.masterApproach(origin)
                            local approach = npcPoint or origin.point
                            step.label, step.destination, step.travelLabel = "Check flight", npcName or origin.name, "Check flight"
                            step.flightLanding = landing
                            step.point, step.worldPin, step.localRange = approach, approach, Routes.flightMasterRange
                            step.giverFlightNode = nil
                            step.travelCost, step.travelDistance = math.huge, Routes.distance(position, origin.point)
                            step.reason = step.reason .. " Ask this discovered flight master for the current offer and fare."
                        end
                    end
                end
                if travel.sourceMap == position.map and E.integer(travel.evidenceUntil)
                    and E.integer(snapshot.serverTime) and E.finite(snapshot.observedAt) and state.pinned ~= key then
                    local expires = snapshot.observedAt + travel.evidenceUntil - snapshot.serverTime
                    step.travelRecheckAt = math.min(step.travelRecheckAt or expires, expires)
                end
                if step.travelCost and prefer(step, best, active) then best = step end
            end
        end
    end
    if not best and #departures > 0 then return autoDeparture(departures, snapshot, remaining) end
    return best
end

function FarmTravel.measured(state, sample, item, gain)
    local travel = state.farmTravel
    if type(travel) == "table" and travel.site and E.integer(sample.observedAt) and gain > 0 and travel.item == item
        and travel.site == sample.site and travel.build == sample.build and travel.mode == sample.mode
        and travel.faction == sample.faction and type(travel.intent) == "string" then
        app.State.record(state, travel.intent, "client")
        if state.pinned == "farm-route:" .. travel.site then state.pinned = nil end
    end
end
