local _, app = ...
local Reputation = { introductions = {}, maps = {} }
app.Reputation = Reputation
local E = app.Evidence
local profile = app.Pack.timbermaw

for _, route in ipairs(profile.routes) do
    Reputation.introductions[route.intro] = route
    Reputation.maps[route.map] = true
end

local function batchKey(route)
    return "timbermaw:" .. route.id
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
    if seen.introOffer then
        return {
            key = "quest-offer:" .. route.intro, quest = route.intro, goal = "reputation",
            title = route.introName, destination = route.giver, phase = "verify", fallback = true,
            label = room and "Review quest offer" or "Check quest space", priority = room and 1.5 or 0,
            reason = room and "Review the current introduction with the quest giver."
                or "Check for a free quest slot before starting the introduction.",
        }
    elseif room and not snapshot.questDialogue and distance and distance <= app.Quests.pickupRange then
        return {
            key = "quest-offer:" .. route.intro, quest = route.intro, goal = "reputation",
            title = route.introName, destination = route.giver, point = marker.point, localRange = app.Quests.pickupRange,
            label = "Check quest giver", phase = "verify", fallback = true, priority = 1,
            reason = "The current map shows the matched introduction at this giver.",
        }
    end
end

local function batchCandidate(route, seen, snapshot)
    local resource = app.Professions.resource(route.item)
    local available = E.value(snapshot, resource)
    if not E.integer(available) then return end
    local step = {
        key = batchKey(route), quest = route.id, goal = "reputation", title = profile.name,
        item = route.item, itemName = route.itemName, phase = "verify", fallback = true,
        evidence = "Verified route and current carried stock",
    }
    -- A proposed batch ranks below work already accepted in the journal.
    local remaining = route.quantity - available
    if remaining > 0 then
        step.label, step.destination, step.priority = route.label, route.sourceArea, 0.75
        step.reason = "Gather " .. remaining .. " more for one batch after your protected stock."
        if seen.progress or seen.offer then
            step.label, step.destination = "Check quest items", route.giver
        elseif snapshot.questDialogue then
            return
        end
    elseif seen.readyLink then
        step.label, step.destination, step.priority = "Turn in materials", route.giver, 1.9
        step.itemLink, step.costs = seen.readyLink, { [resource] = route.quantity }
        step.reason = "The current turn-in has the matching requirement and your unprotected stock covers it."
    elseif seen.offer or seen.progress then
        step.label, step.destination, step.priority = "Review turn-in", route.giver, 1.7
        step.reason = "Check the current exchange in the quest window."
    elseif not snapshot.questDialogue then
        step.label, step.destination, step.priority = "Check turn-in", route.giver, 1.25
        step.point, step.localRange = seen.point, app.Quests.pickupRange
        step.reason = "You carry enough unprotected stock for one batch. Check the exchange with the giver."
    else
        return
    end
    return step
end

local function acceptedTurnIn(step, route, seen, state, snapshot, canProgress)
    if step.conflict or step.goal ~= "quests" then return end
    if canProgress and state.prefs.goal ~= "quests" then step.goal = "reputation" end
    step.item, step.itemName, step.itemLink, step.itemTexture = route.item, route.itemName, seen.readyLink, nil
    step.flightIntent = nil
    if step.phase == "turnIn" or step.phase == "objectives" then
        local resource = app.Professions.resource(route.item)
        local available = seen.active == true and E.value(snapshot, resource)
        if not E.integer(available) then
            step.label, step.reason = "Check quest items", "Check the required stock for the current exchange."
            step.phase, step.point, step.costs, step.manual = "verify", nil, nil, nil
        elseif available < route.quantity then
            step.label, step.destination, step.point = route.label, route.sourceArea, nil
            step.reason = "Gather " .. (route.quantity - available) .. " more for the current quest after your reserve."
            step.phase, step.costs, step.manual = "objectives", nil, nil
        elseif step.phase == "turnIn" and (seen.requiredMoney ~= 0 or (seen.progress and not seen.readyLink)) then
            step.label, step.reason = "Review turn-in", "Check the current item and coin requirements for the exchange."
            step.phase, step.point, step.costs, step.manual = "verify", nil, nil, nil
        elseif step.phase == "turnIn" then
            step.label, step.destination, step.point = "Turn in materials", route.giver, seen.point
            step.localRange = app.Quests.pickupRange
            step.costs = step.costs or {}
            step.costs[resource] = route.quantity
        else
            step.label, step.destination, step.point = "Check turn-in", route.giver, seen.point
            step.localRange = app.Quests.pickupRange
            step.reason = "Your unprotected stock covers the requirement. Check the quest's readiness."
        end
    end
    if state.pinned == batchKey(route) then state.pinned = step.key end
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
            local intro, accepted = visible[route.intro], visible[route.id]
            if data.canProgress and intro and intro.goal == "quests" and focus ~= "quests" then
                intro.goal = "reputation"
                standingNote(intro, data)
            end
            if accepted then
                acceptedTurnIn(accepted, route, seen, state, snapshot, data.canProgress)
                standingNote(accepted, data)
            end
            if data.canProgress and focus ~= "quests" then
                local complete = introduced(state, route, seen)
                local step
                if complete == false and not intro then
                    step = introCandidate(route, seen, snapshot)
                elseif complete == true and seen.active == false then
                    step = batchCandidate(route, seen, snapshot)
                end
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
                standingNote(step, data)
                return
            end
        end
        standingNote(best, data)
        candidates[#candidates + 1] = best
    end
end
