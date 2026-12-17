local _, app = ...
local Twilight = { quests = {}, materials = {}, nextQuest = {} }
app.Twilight = Twilight

local E, data = app.Evidence, app.Pack.silithusTwilight
for _, quest in ipairs(data.quests) do
    Twilight.quests[quest.id] = quest
    local materials = {}
    for _, key in ipairs(quest.items) do materials[#materials + 1] = data.items[key] end
    Twilight.materials[quest.id] = materials
    if quest.previous then Twilight.nextQuest[quest.previous] = quest end
end

function Twilight.owns(id)
    return Twilight.quests[id] ~= nil or id == data.disabledQuest
end

function Twilight.observe(state, snapshot, context)
    local direct = snapshot.twilight and snapshot.twilight.direct
    if direct and direct ~= context.twilightHandIn then app.State.accept(state, direct) end
    context.twilightHandIn = direct
end

local function place(step, stop, travel)
    step.destination, step.travelLabel = stop.name, travel
    step.point = app.Forever.mapPoint(stop.map, stop.x, stop.y, stop.id)
end

local function requireQuestTime(step)
    step.sessionWork = "quest"
    step.timedDestination = step.destination .. ", Silithus"
end

local function check(step, label, reason)
    step.label, step.reason = label, reason .. " " .. step.reason
    return step
end

local function material(step, item, link)
    step.item, step.itemName, step.itemLink = item.item, item.name, link
end

local function objectives(step, profile, seen, state, snapshot)
    local position = E.value(snapshot, "position")
    local selected, selectedCount, nearest, unknown, reserved, costs = nil, nil, math.huge, nil, nil, {}
    local matched = seen.objectives or {}
    for _, part in ipairs(Twilight.materials[profile.id]) do
        local available, resource = app.Forever.handInStock(snapshot, state.prefs, part.item)
        if not E.integer(available) then
            unknown = unknown or part
        elseif available >= part.quantity then
            costs[resource] = part.quantity
        elseif matched[part.item] == false and part.point then
            local stop = part.point
            local distance = app.Routes.distance(position, app.Forever.mapPoint(stop.map, stop.x, stop.y))
            if not selected or (distance and distance < nearest) then
                selected, selectedCount, nearest = part, available, distance or math.huge
            end
        elseif matched[part.item] == true then
            reserved = reserved or part
        else
            unknown = unknown or part
        end
    end
    local quest = seen.quest
    local travel = Twilight.materials[profile.id][1].point and "Return to giver" or "Deliver restored tablet"
    local handIn = seen.ready or (quest and quest.ready == true and not snapshot.questDialogue and quest.requiredMoney == 0)
    if handIn and not (selected or unknown or reserved) then
        local item = Twilight.materials[profile.id][1]
        material(step, item)
        step.phase, step.priority, step.fallback, step.costs = "turnIn", 4, nil, costs
        step.label = profile.repeatable and "Turn in texts" or "Turn in quest"
        place(step, data.givers[profile.handIn], travel)
        if not seen.ready and (app.Routes.distance(position, step.point) or math.huge) > app.Routes.arrivalRange then
            requireQuestTime(step)
        end
        if quest and E.integer(quest.money) and quest.money > 0 then
            step.coinReward, step.progressionGoal = quest.money, step.progressionGoal or "gold"
        end
        return step
    end
    if quest and quest.ready == false and quest.complete == false and selected and not snapshot.questDialogue then
        material(step, selected)
        step.phase, step.priority, step.fallback, step.label = "objectives", 3, nil, selected.label
        step.reason = selectedCount .. "/" .. selected.quantity .. " unreserved " .. selected.name .. ". " .. step.reason
        place(step, selected.point, selected.label)
        requireQuestTime(step)
        return step
    end
    if unknown or reserved then
        material(step, unknown or reserved)
        step.unconfirmedQuestItems = true
        step.conditionalHandIn = data.givers[profile.handIn].name .. ", Silithus"
        return check(step, reserved and not unknown and "Check item reserve" or "Check quest items",
            "Confirm the current requirement and your unreserved carried items.")
    end
    place(step, data.givers[profile.handIn], travel)
    if snapshot.questDialogue then step.point = nil end
    return check(step, "Check turn-in", "Check readiness and any current requirements with the quest giver.")
end

local function priorReceipt(state, id)
    local occurrence = state.accepted[id]
    local receipt = occurrence and occurrence.rewarded and state.progress[occurrence.key]
    return receipt and receipt.client == true
end

local function possiblePickup(profile, seen, at, state, snapshot)
    if seen.complete or (not profile.repeatable and priorReceipt(state, profile.id)) then return end
    if seen.offer then return true end
    if snapshot.questDialogue or snapshot.questCoverage ~= "visible log" or seen.active ~= false or seen.complete ~= false then return end
    local giver = data.givers[profile.giver]
    local point = app.Forever.mapPoint(giver.map, giver.x, giver.y, giver.id)
    local distance = app.Routes.distance(at, point)
    local range = state.prefs.sessionSeconds and app.Routes.arrivalRange or app.Quests.pickupRange
    if not distance or distance > range then return end
    local start = snapshot.questStarts[profile.id]
    if start ~= nil then
        return start and (app.Routes.distance(start.point, point) or math.huge) <= app.Routes.arrivalRange
    end
    local previous = snapshot.twilight[profile.previous]
    return profile.previous and (priorReceipt(state, profile.previous) or (previous and previous.complete))
end

local function pickup(step, profile, seen, state, snapshot)
    local slots = E.value(snapshot, "questSlots")
    local giver = data.givers[profile.giver]
    step.destination = giver.name
    if not E.integer(slots) or slots < 1 then
        return seen.offer and check(step, "Check quest space", "A free quest log slot is required to accept this offer.") or nil
    end
    step.priority, step.ordinaryPickup = 2, true
    if seen.acceptReady then
        step.label, step.phase, step.fallback, step.costs = "Accept quest", "pickup", nil, { questSlots = 1 }
    elseif seen.offer then
        step.label = "Review quest offer"
    else
        step.label, step.travelLabel, step.localRange = "Check quest giver", "Find quest giver", app.Quests.pickupRange
        place(step, giver, step.travelLabel)
        step.reason = "Check the current offer with " .. giver.name .. ". " .. step.reason
    end
    return step
end

function Twilight.candidates(state, snapshot, candidates)
    local seenQuests = snapshot.twilight
    if not seenQuests then return end
    local position = E.value(snapshot, "position")
    local craft = snapshot.cenarionCraft
    local selectedCenarion = state.prefs.goal == "professions" and state.craft and state.craft.cenarion
    if selectedCenarion and not (craft and craft.needsReputation) then return end
    for _, profile in ipairs(data.quests) do
        local id = profile.id
        local seen = (not selectedCenarion or profile.reputation) and seenQuests[id]
        local offer = "quest-offer:" .. id
        local occurrence
        if seen and (seen.quest or (profile.repeatable and seen.ready)) then
            occurrence = app.State.syncQuest(state, id)
        end
        if seen and (occurrence or possiblePickup(profile, seen, position, state, snapshot)) then
            local reputation = profile.reputation and seenQuests.rank and seenQuests.rank < 8
            local recipePath = profile.previous or Twilight.nextQuest[id]
            local step = {
                key = occurrence and occurrence.key or offer, quest = id,
                title = seen.quest and seen.quest.title or profile.title, content = "pve",
                goal = reputation and "reputation" or "quests", phase = "verify", fallback = true, priority = 1,
                progressionGoal = (selectedCenarion or recipePath) and state.prefs.goal == "professions" and "professions" or nil,
                evidence = "Current quest evidence and reviewed Forever locations",
            }
            local successor = Twilight.nextQuest[id]
            if successor and not priorReceipt(state, successor.id) then step.chainNext = successor.title end
            if profile.repeatable then
                step.reason = "Ortell can send a later mail reward with a chance at a recipe."
            elseif profile.reputation then
                step.reason = "This quest earns Cenarion Circle reputation."
                if selectedCenarion then
                    step.unlockSummary = app.Cenarion.path(craft.row)
                    step.reason = step.reason .. " This advances the standing required for " .. craft.row.name .. "."
                elseif step.progressionGoal == "professions" then
                    step.reason = step.reason .. " This route leads to Ortell's recipe exchange."
                end
                if reputation and seenQuests.remaining then
                    step.reason = step.reason .. " Next standing in " .. seenQuests.remaining .. " reputation."
                end
            else
                step.reason = "This quest leads to Ortell's recipe exchange."
            end
            if occurrence then
                if not occurrence.rewarded and not occurrence.removed then
                    if state.pinned == offer then state.pinned = occurrence.key end
                    step.priority = 2
                    step.flightIntent = occurrence.key
                    step.oneTimeQuest = not profile.repeatable and seen.quest and seen.quest.ordinaryFrequency or nil
                    candidates[#candidates + 1] = objectives(step, profile, seen, state, snapshot)
                end
            else
                local nextStep = pickup(step, profile, seen, state, snapshot)
                if nextStep then candidates[#candidates + 1] = nextStep end
            end
        end
    end
end
