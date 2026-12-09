local _, app = ...
local Reputation = { introductions = {}, maps = {} }
app.Reputation = Reputation
local E = app.Evidence
local profile = app.Pack.timbermaw

for _, route in ipairs(profile.routes) do
    Reputation.introductions[route.intro] = route
    Reputation.maps[route.map] = true
end

local function batchKey(id)
    return "timbermaw:" .. id
end

local function introduced(state, route, seen)
    if seen.introComplete ~= false then return seen.introComplete end
    local occurrence = state.accepted[route.intro]
    local history = occurrence and state.progress[occurrence.key]
    return occurrence and occurrence.rewarded and history and history.client == true or false
end

local function standingNote(step, data)
    if data.remaining then step.reason = step.reason .. "\nNext standing in " .. data.remaining .. " reputation." end
end

local function introCandidate(route, seen, snapshot)
    local slots = E.value(snapshot, "questSlots")
    local room = E.integer(slots) and slots > 0
    local marker = snapshot.questStarts[route.intro]
    local distance = marker and app.Routes.distance(seen.point, marker.point)
    local step = {
        key = "quest-offer:" .. route.intro, quest = route.intro, goal = "reputation",
        title = route.introName, destination = route.giver, phase = "verify", fallback = true,
    }
    local offer = seen.introOffer
    if route.introExchange then
        offer = seen.firstExchange.offer
        step.item, step.itemName = route.item, route.itemName
    end
    if offer then
        step.label, step.priority = room and "Review quest offer" or "Check quest space", room and 1.5 or 0
        step.reason = room and "Review the current offer with the quest giver."
            or "Check for a free quest slot before starting the quest."
    elseif room and not snapshot.questDialogue and distance and distance <= app.Quests.pickupRange then
        step.point, step.localRange = marker.point, app.Quests.pickupRange
        step.label, step.priority = "Check quest giver", 1
        step.reason = "The current map shows the matched quest at this giver."
    else
        return
    end
    return step
end

local function shortageReason(route, remaining)
    if route.dungeonSupply then
        return "Check the supply from " .. route.sourceArea .. " with your group. You need "
            .. remaining .. " more after your protected stock."
    end
    return "Gather " .. remaining .. " more for one batch after your protected stock."
end

local function batchCandidate(route, id, point, exchange, snapshot)
    local resource = app.Professions.resource(route.item)
    local available = E.value(snapshot, resource)
    if not E.integer(available) then return end
    local step = {
        key = batchKey(id), quest = id, goal = "reputation", title = profile.name,
        item = route.item, itemName = route.itemName, phase = "verify", fallback = true,
        evidence = "Verified route and current carried stock",
    }
    -- A proposed batch ranks below work already accepted in the journal.
    local remaining = route.quantity - available
    if remaining > 0 then
        step.label, step.destination, step.priority = route.label, route.sourceArea, 0.75
        step.reason = shortageReason(route, remaining)
        if exchange.progress or exchange.offer then
            step.label, step.destination = "Check quest items", route.giver
        elseif snapshot.questDialogue then
            return
        end
    elseif exchange.readyLink then
        step.label, step.destination, step.priority = "Turn in materials", route.giver, 1.9
        step.itemLink, step.costs = exchange.readyLink, { [resource] = route.quantity }
        step.reason = "The current turn-in has the matching requirement and your unprotected stock covers it."
    elseif exchange.offer or exchange.progress then
        step.label, step.destination, step.priority = "Review turn-in", route.giver, 1.7
        step.reason = "Check the current exchange in the quest window."
    elseif not snapshot.questDialogue then
        step.label, step.destination, step.priority = "Check turn-in", route.giver, 1.25
        step.point, step.localRange = point, app.Quests.pickupRange
        step.reason = "You carry enough unprotected stock for one batch. Check the exchange with the giver."
    else
        return
    end
    return step
end

local function acceptedTurnIn(step, route, point, exchange, state, snapshot, canProgress)
    if step.conflict or step.goal ~= "quests" then return end
    if canProgress and state.prefs.goal ~= "quests" then step.goal = "reputation" end
    step.item, step.itemName = route.item, route.itemName
    step.itemLink, step.itemTexture = exchange and exchange.readyLink, nil
    step.flightIntent = nil
    if route.dungeonSupply then
        step.soloQuest, step.shareable = nil, nil
    end
    if step.phase == "turnIn" or step.phase == "objectives" then
        local resource = app.Professions.resource(route.item)
        local available = exchange and exchange.active == true and E.value(snapshot, resource)
        if not E.integer(available) then
            step.label, step.reason = "Check quest items", "Check the required stock for the current exchange."
            step.phase, step.point, step.costs, step.manual = "verify", nil, nil, nil
            if not exchange then step.priority, step.fallback = 0, true end
        elseif available < route.quantity then
            step.label, step.destination, step.point = route.label, route.sourceArea, nil
            step.reason = shortageReason(route, route.quantity - available)
            step.phase, step.costs, step.manual = "objectives", nil, nil
        elseif step.phase == "turnIn"
            and (exchange.requiredMoney ~= 0 or (exchange.progress and not exchange.readyLink)) then
            step.label, step.reason = "Review turn-in", "Check the current item and coin requirements for the exchange."
            step.phase, step.point, step.costs, step.manual = "verify", nil, nil, nil
        elseif step.phase == "turnIn" then
            step.label, step.destination, step.point = "Turn in materials", route.giver, point
            step.localRange = app.Quests.pickupRange
            step.costs = step.costs or {}
            step.costs[resource] = route.quantity
        else
            step.label, step.destination, step.point = "Check turn-in", route.giver, point
            step.localRange = app.Quests.pickupRange
            step.reason = "Your unprotected stock covers the requirement. Check the quest's readiness."
        end
    end
    if state.pinned == batchKey(step.quest) then state.pinned = step.key end
end

local function localCandidate(route, seen, complete, intro, snapshot)
    if complete == false and not intro then
        if route.introExchange then
            local first = seen.firstExchange
            if not first or first.active ~= false then return end
            if first.progress then return batchCandidate(route, route.intro, seen.point, first, snapshot) end
        end
        return introCandidate(route, seen, snapshot)
    end
    local exchange = seen.exchange
    if complete == true and exchange and exchange.active == false then
        return batchCandidate(route, route.id, seen.point, exchange, snapshot)
    end
end

local function preferred(step, distance, best, bestDistance, pinned)
    if not best or step.key == pinned then return true end
    if best.key == pinned then return false end
    return step.priority > best.priority
        or (step.priority == best.priority and (distance < bestDistance
            or (distance == bestDistance and step.quest < best.quest)))
end

function Reputation.candidates(state, snapshot, candidates, visible)
    local data = snapshot.timbermaw
    if not data then return end
    local focus = state.prefs.goal
    local position = E.value(snapshot, "position")
    local best, bestDistance
    for _, route in ipairs(profile.routes) do
        local seen = data.routes[route.id]
        if seen then
            local complete = introduced(state, route, seen)
            local intro, accepted = visible[route.intro], visible[route.id]
            if intro then
                if route.introExchange then
                    acceptedTurnIn(intro, route, seen.point, seen.firstExchange, state, snapshot, data.canProgress)
                elseif data.canProgress and intro.goal == "quests" and focus ~= "quests" then
                    intro.goal = "reputation"
                end
                standingNote(intro, data)
            end
            if accepted then
                local exchange = (not route.introExchange or complete == true) and seen.exchange or nil
                acceptedTurnIn(accepted, route, seen.point, exchange, state, snapshot, data.canProgress)
                standingNote(accepted, data)
            end
            if data.canProgress and focus ~= "quests" then
                local step = localCandidate(route, seen, complete, intro, snapshot)
                if step and not state.later[step.key] then
                    local distance = app.Routes.distance(position, seen.point) or math.huge
                    if preferred(step, distance, best, bestDistance, state.pinned) then
                        best, bestDistance = step, distance
                    end
                end
            end
        end
    end
    if best then
        for _, step in ipairs(candidates) do
            if step.key == best.key then
                step.goal = best.goal
                if best.item and not step.item then step.item, step.itemName = best.item, best.itemName end
                standingNote(step, data)
                return
            end
        end
        standingNote(best, data)
        candidates[#candidates + 1] = best
    end
end
