local _, app = ...
local Reputation = { introductions = {}, maps = {}, dungeonMaps = {}, argentCamps = {}, argentQuests = {} }
app.Reputation = Reputation
local E = app.Evidence
local profile = app.Pack.timbermaw
local argent = app.Pack.argentDawn
local motes = app.Pack.unstableMagic
Reputation.moteQuests = {}
for _, side in ipairs({motes.Alliance, motes.Horde}) do
    Reputation.moteQuests[side.intro], Reputation.moteQuests[side.exchange] = "Unstable Magic", "More Unstable Magic"
end

local function motesIntroDone(state, seen)
    local prior = state.accepted[seen.side.intro]
    local receipt = prior and prior.rewarded and state.progress[prior.key]
    return seen.introComplete == true or (receipt and receipt.client == true)
end

local function canExchangeMotes(state, seen)
    return E.integer(seen.rank) and seen.rank < motes.repeatBelow and motesIntroDone(state, seen)
end

local function adoptMoteTravel(state, id, occurrence)
    local flight = state.flight
    if flight and not flight.pending and flight.intent == "mote-offer:" .. id then
        flight.intent = occurrence.key
    end
end

function Reputation.observeMoteHandIn(state, snapshot, context)
    if context.moteHandIn and not snapshot.moteProgressVisible then context.moteHandIn = nil end
    local seen = snapshot.unstableMagic
    if not (seen and seen.panel) then return end
    local trade = seen.exchange
    if trade and trade.active == false and trade.readyLink and canExchangeMotes(state, seen)
        and E.integer(seen.stock) and seen.stock >= motes.repeatQuantity and not context.moteHandIn then
        context.moteHandIn = seen.side.exchange
        local occurrence = app.State.accept(state, seen.side.exchange)
        adoptMoteTravel(state, seen.side.exchange, occurrence)
    end
end

local function moteStep(state, seen, id, key, repeated)
    local rep = repeated and motes.repeatReputation or motes.introReputation
    local note = "Completing this turn-in awards " .. rep .. " base " .. seen.side.name .. " reputation."
    if seen.remaining then note = note .. " Next standing in " .. seen.remaining .. " reputation." end
    return {
        key = key, quest = id, goal = state.prefs.goal == "quests" and "quests" or "reputation", content = "pve",
        title = Reputation.moteQuests[id], destination = seen.side.giver,
        item = motes.item, itemName = motes.itemName, phase = "verify", priority = 1.5, reason = note,
        evidence = "Reviewed Forever reputation quest and current character observations",
    }
end

local function moteGiver(step, state, snapshot, seen)
    if snapshot.questDialogue then return end
    local side = seen.side
    local point = app.Forever.mapPoint(side.map, side.x, side.y, side.giverID)
    local distance = app.Routes.distance(E.value(snapshot, "position"), point)
    if point and (not state.prefs.sessionSeconds or (distance and distance <= app.Quests.pickupRange)) then
        step.point, step.worldPin, step.travelLabel = point, point, "Find quest giver"
        step.moteGiver, step.flightIntent = true, step.key
    end
    return distance
end

local function moteCollection(step, state, snapshot, seen, missing)
    local farm = motes.farm
    step.destination = farm.name
    step.reason = "Gather " .. missing .. " more carried motes after your protected stock. " .. step.reason
    if not seen.auraEnd then
        step.destination = seen.side.toolName
        step.item, step.itemName = seen.side.tool, seen.side.toolName
        if seen.auraReadable and seen.toolReady then
            step.label = seen.side.useLabel
            step.reason = "Use your carried tool to gain Magical Awareness before gathering. " .. step.reason
        else
            step.label = "Check gathering tool"
            step.reason = "Check your tool and Magical Awareness in the game. " .. step.reason
        end
        return step
    end
    step.label, step.questRecheckAt = "Gather unstable motes", seen.auraEnd
    if seen.inFarm then
        step.destination, step.phase, step.inDungeon = "Blackmaw Hold", "objectives", true
        step.reason = "Magical Awareness is active. Loot eligible enemies during your current run. " .. step.reason
        return step
    end
    local point = app.Forever.mapPoint(farm.map, farm.x, farm.y)
    local yards = app.Routes.distance(E.value(snapshot, "position"), point)
    step.reason = "Anvilrage Overseers and Overmaster Pyron are elite mote sources in southwest Searing Gorge. Time to gather is unknown. " .. step.reason
    if not state.prefs.sessionSeconds and yards and yards <= app.Routes.arrivalRange then
        step.phase = "objectives"
    elseif not state.prefs.sessionSeconds and (state.prefs.goal or state.pinned == step.key or yards) then
        step.point, step.worldPin, step.travelLabel = point, point, "Find mote area"
    else
        step.label = "Review mote sources"
        step.priority, step.fallback = 0, true
    end
    return step
end

function Reputation.acceptedMotes(state, snapshot, quest, occurrence)
    local seen = snapshot.unstableMagic
    if not seen or quest.task ~= false or quest.failed ~= false or occurrence.rewarded or occurrence.removed then return end
    local repeated = quest.id == seen.side.exchange
    if (repeated and not canExchangeMotes(state, seen)) or (not repeated and quest.id ~= seen.side.intro) then return end
    local trade = repeated and seen.exchange or seen.intro
    if not (trade and trade.active == true) then return end
    adoptMoteTravel(state, quest.id, occurrence)
    local step = moteStep(state, seen, quest.id, occurrence.key, repeated)
    if state.pinned == "mote-offer:" .. quest.id then state.pinned = step.key end
    step.priority = 3
    local quantity = repeated and motes.repeatQuantity or motes.introQuantity
    if not E.integer(seen.stock) then
        step.label = "Check carried motes"
        return step
    end
    if seen.stock < quantity then
        if trade.objectiveComplete ~= nil then return moteCollection(step, state, snapshot, seen, quantity - seen.stock) end
        step.label = "Check mote objective"
        return step
    end
    step.label = "Review mote turn-in"
    if trade.readyLink or (not trade.progress and trade.objectiveComplete == true and quest.ready == true and quest.requiredMoney == 0) then
        step.phase, step.label, step.priority = "turnIn", "Turn in motes", 4
        step.itemLink, step.costs = trade.readyLink, { [seen.resource] = quantity }
    end
    if not trade.progress then moteGiver(step, state, snapshot, seen) end
    return step
end

function Reputation.moteOffer(state, snapshot, visible)
    local seen = snapshot.unstableMagic
    if not seen then return end
    local side = seen.side
    if visible[side.intro] or visible[side.exchange] then return end
    local repeated = canExchangeMotes(state, seen)
    if not repeated and (seen.introComplete ~= false or motesIntroDone(state, seen)) then return end
    local id = repeated and side.exchange or side.intro
    local trade = repeated and seen.exchange or seen.intro
    if not (trade and trade.active == false) then return end
    local step = moteStep(state, seen, id, "mote-offer:" .. id, repeated)
    step.fallback = true
    local stocked = repeated and E.integer(seen.stock) and seen.stock >= motes.repeatQuantity
    if stocked and trade.readyLink then
        local occurrence = state.accepted[id]
        if not occurrence or occurrence.rewarded then return end
        step.key, step.label, step.phase, step.priority = occurrence.key, "Turn in motes", "turnIn", 4
        step.itemLink, step.costs = trade.readyLink, { [seen.resource] = motes.repeatQuantity }
        return step
    elseif trade.progress then
        step.label = stocked and "Review mote turn-in" or "Check carried motes"
        return step
    elseif trade.offer then
        local slots = E.value(snapshot, "questSlots")
        step.label = "Review quest offer"
        if not (E.integer(slots) and slots > 0) then
            step.label = "Check quest space"
        elseif seen.acceptID == id then
            step.label, step.phase, step.costs = "Accept quest", "pickup", { questSlots = 1 }
            step.ordinaryPickup = true
        end
        return step
    end
    if snapshot.questDialogue then return end
    if repeated and not stocked then
        if E.integer(seen.stock) and (state.prefs.goal == "reputation" or seen.inFarm) then
            return moteCollection(step, state, snapshot, seen, motes.repeatQuantity - seen.stock)
        end
        return
    end
    step.label = repeated and "Check mote exchange" or "Check quest giver"
    local yards = moteGiver(step, state, snapshot, seen)
    if step.point and ((yards and yards <= app.Quests.pickupRange) or state.prefs.goal == "reputation") then return step end
end

for _, camp in ipairs(argent.camps) do
    Reputation.argentCamps[camp.map] = camp
    Reputation.argentQuests[camp.commission] = true
    for _, id in ipairs(camp.exchanges) do Reputation.argentQuests[id] = true end
end

for _, route in ipairs(profile.routes) do
    Reputation.introductions[route.intro] = route
    Reputation.maps[route.map] = true
    if route.dungeon then
        Reputation.dungeonMaps[route.dungeon.map] = true
        for _, map in ipairs(route.dungeon.approachMaps) do Reputation.maps[map] = true end
    end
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
        if seen.dungeon then step.groupConfirmation = false end
    end
    if offer then
        step.label, step.priority = room and "Review quest offer" or "Check quest space", room and 1.5 or 0
        step.reason = room and "Review the current offer with the quest giver."
            or "Check for a free quest slot before starting the quest."
    elseif room and not snapshot.questDialogue and distance and distance <= app.Quests.pickupRange then
        step.point = distance <= app.Routes.arrivalRange and seen.point or marker.point
        step.localRange = app.Quests.pickupRange
        step.label, step.priority = "Check quest giver", 1
        step.reason = "The current map shows the matched quest at this giver."
    else
        return
    end
    return step
end

local function dungeonCollection(step, dungeon, snapshot)
    if dungeon.inside then
        step.phase, step.inDungeon = "objectives", true
        step.reason = step.reason .. " You are already inside the dungeon. Time to finish is unknown."
        return
    end
    step.phase, step.label, step.groupConfirmation = "prepare", "Prepare dungeon", dungeon.party
    step.sessionWork = "dungeon"
    local size = E.value(snapshot, "groupSize")
    local ready = dungeon.party and size == snapshot.confirmedGroupSize
        and snapshot.groupQuest == step.quest and snapshot.groupOccurrence == step.key
    if ready then
        step.label, step.localRange = "Check entrance", app.Quests.pickupRange
        if not snapshot.questDialogue then step.point = dungeon.entrance end
        step.reason = step.reason .. (step.point and " Follow the current matching entrance marker nearby."
            or " Check the current map for the matching entrance marker.")
    else
        step.reason = step.reason .. " Confirm your current dungeon party with /whatnow group ready."
    end
end

local function shortageCue(step, route, seen, exchange, snapshot, remaining)
    step.label, step.destination = route.label, route.sourceArea
    step.reason = "Gather " .. remaining .. " more for one batch after your protected stock."
    if exchange.progress or exchange.offer then
        step.label, step.destination = "Check quest items", route.giver
    elseif seen.dungeon then
        dungeonCollection(step, seen.dungeon, snapshot)
    end
end

local function returnToGiver(step, route)
    step.label, step.destination, step.phase = "Return to giver", route.giver, "verify"
    step.point, step.costs, step.manual = nil, nil, nil
    step.reason = "You carry enough unprotected stock. Check the current exchange with the giver."
end

local function batchCandidate(route, id, seen, exchange, snapshot)
    local resource = app.Professions.resource(route.item)
    local available = E.value(snapshot, resource)
    if not E.integer(available) then return end
    local step = {
        key = batchKey(id), quest = id, goal = "reputation", title = profile.name,
        item = route.item, itemName = route.itemName, phase = "verify", fallback = true,
        evidence = "Verified route and current carried stock",
    }
    if seen.dungeon then step.groupConfirmation = false end
    -- A proposed batch ranks below work already accepted in the journal.
    local remaining = route.quantity - available
    if remaining > 0 then
        if snapshot.questDialogue and not (exchange.progress or exchange.offer) then return end
        step.priority = 0.75
        shortageCue(step, route, seen, exchange, snapshot, remaining)
    elseif seen.dungeon and not seen.giverFrame then
        step.priority = 1.25
        returnToGiver(step, route)
    elseif exchange.readyLink then
        step.label, step.destination, step.priority = "Turn in materials", route.giver, 1.9
        step.itemLink, step.costs = exchange.readyLink, { [resource] = route.quantity }
        step.reason = "The current turn-in has the matching requirement and your unprotected stock covers it."
    elseif exchange.offer or exchange.progress then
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

local function acceptedTurnIn(step, route, seen, exchange, state, snapshot, canProgress)
    if step.conflict or step.goal ~= "quests" then return end
    if canProgress and state.prefs.goal ~= "quests" then step.goal = "reputation" end
    step.item, step.itemName = route.item, route.itemName
    step.itemLink, step.itemTexture = exchange and exchange.readyLink, nil
    step.flightIntent = nil
    if seen.dungeon then
        step.soloQuest, step.shareable, step.point = nil, nil, nil
        step.groupConfirmation = false
    end
    local resource = app.Professions.resource(route.item)
    local available = exchange and exchange.active == true and E.value(snapshot, resource)
    local supply = seen.dungeon and E.integer(available) and (available < route.quantity or not seen.giverFrame)
    if step.phase == "turnIn" or step.phase == "objectives" or supply then
        if not E.integer(available) then
            step.unconfirmedQuestItems = true
            step.label, step.reason = "Check quest items", "Check the required stock for the current exchange."
            step.phase, step.point, step.costs, step.manual = "verify", nil, nil, nil
            if not exchange then step.priority, step.fallback = 0, true end
        elseif available < route.quantity then
            step.phase, step.point, step.costs, step.manual = "objectives", nil, nil, nil
            shortageCue(step, route, seen, exchange, snapshot, route.quantity - available)
        elseif seen.dungeon and not seen.giverFrame then
            returnToGiver(step, route)
        elseif step.phase == "turnIn"
            and (exchange.requiredMoney ~= 0 or (exchange.progress and not exchange.readyLink)) then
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
    if state.pinned == batchKey(step.quest) then state.pinned = step.key end
end

local function localCandidate(route, seen, complete, intro, snapshot)
    if complete == false and not intro then
        if route.introExchange then
            local first = seen.firstExchange
            if not first or first.active ~= false then return end
            if first.progress then return batchCandidate(route, route.intro, seen, first, snapshot) end
        end
        return introCandidate(route, seen, snapshot)
    end
    local exchange = seen.exchange
    if complete == true and exchange and exchange.active == false then
        return batchCandidate(route, route.id, seen, exchange, snapshot)
    end
end

local function preferred(step, distance, best, bestDistance, pinned, timed)
    if not best then return true end
    if timed and step.sessionWork ~= best.sessionWork then return not step.sessionWork end
    if step.key == pinned then return true end
    if best.key == pinned then return false end
    return step.priority > best.priority
        or (step.priority == best.priority and (distance < bestDistance
            or (distance == bestDistance and step.quest < best.quest)))
end

function Reputation.candidates(state, snapshot, candidates, visible)
    local data = snapshot.timbermaw
    if not data then return end
    local focus = state.prefs.goal
    local timed = state.prefs.sessionSeconds ~= nil
    local position = E.value(snapshot, "position")
    local best, bestDistance
    for _, route in ipairs(profile.routes) do
        local seen = data.routes[route.id]
        if seen then
            local complete = introduced(state, route, seen)
            local intro, accepted = visible[route.intro], visible[route.id]
            if intro then
                if route.introExchange then
                    acceptedTurnIn(intro, route, seen, seen.firstExchange, state, snapshot, data.canProgress)
                elseif data.canProgress and intro.goal == "quests" and focus ~= "quests" then
                    intro.goal = "reputation"
                end
                standingNote(intro, data)
            end
            if accepted then
                local exchange = (not route.introExchange or complete == true) and seen.exchange or nil
                acceptedTurnIn(accepted, route, seen, exchange, state, snapshot, data.canProgress)
                standingNote(accepted, data)
            end
            if data.canProgress and focus ~= "quests" then
                local step = localCandidate(route, seen, complete, intro, snapshot)
                if step and not state.later[step.key] then
                    local distance = app.Routes.distance(position, seen.point) or math.huge
                    if preferred(step, distance, best, bestDistance, state.pinned, timed) then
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
                if best.groupConfirmation ~= nil then step.groupConfirmation = best.groupConfirmation end
                standingNote(step, data)
                return
            end
        end
        standingNote(best, data)
        candidates[#candidates + 1] = best
    end
end

local function argentOffer(id)
    return "argent-offer:" .. id
end

function Reputation.observeArgentHandIn(state, snapshot, context)
    local id = snapshot.argentDawn and snapshot.argentDawn.directQuest
    if id and id ~= context.argentHandIn then app.State.accept(state, id) end
    context.argentHandIn = id
end

local function argentStep(step, id, data, state)
    local offer = argentOffer(id)
    if step then
        if step.conflict then return end
        if state.pinned == offer then state.pinned = step.key end
    else
        step = { key = offer, quest = id }
    end
    step.goal = state.prefs.goal == "quests" and "quests" or "reputation"
    step.content, step.destination, step.travelLabel = "pve", data.camp.giver, "Find Argent officer"
    step.manual, step.shareable, step.soloQuest = nil, nil, nil
    return step
end

local function argentCommission(state, snapshot, data, visible)
    local camp, offer = data.camp, data.commission
    local current = visible[camp.commission]
    if not offer or data.equipped or data.carried or not data.knownTrinkets then return end
    if not current and not data.canProgress then return end
    local walking = not snapshot.questDialogue and data.firstCommission and data.commissionRoom and offer.active == false
        and (app.Routes.distance(E.value(snapshot, "position"), data.point) or math.huge) <= app.Quests.pickupRange
    if not (current or (not data.commissionComplete and (offer.offer or walking))) then return end
    local step = argentStep(current, camp.commission, data, state)
    if not step then return end
    local ready = current and offer.active == true and offer.requiredMoney == 0 and step.phase == "turnIn"
    step.title, step.item, step.itemName = "Argent Dawn Commission", argent.commissionItem, "Argent Dawn Commission"
    step.reason = "Wear this trinket while collecting Scourgestones. The stones earn reputation and Valor Tokens at an Argent officer."
    step.evidence = "Forever officer, current quest and carried trinkets"
    step.label, step.phase, step.point, step.priority, step.fallback = "Find Argent officer", "verify", data.point, 1.25, true
    if not data.commissionRoom then
        step.point, step.label = nil, "Check bag space"
        step.reason = "Free space in a general bag for the Argent Dawn Commission."
    elseif ready then
        step.label, step.phase, step.priority, step.fallback = "Collect Commission", "turnIn", 4, false
    elseif offer.offer then
        step.point = nil
        local slots = E.value(snapshot, "questSlots")
        if E.integer(slots) and slots > 0 then
            step.label, step.priority, step.fallback = "Accept Commission", 2.5, false
        else
            step.label = "Check quest space"
            step.reason = "Check for a free quest log slot before accepting the Argent Dawn Commission."
        end
    end
    standingNote(step, data)
    if current then return end
    return step
end

local function argentExchange(state, snapshot, data, id, row, current)
    local exchange, stock = data.exchanges[id], data.stock[row.item]
    local enough = E.integer(stock) and stock >= row.quantity
    local live = exchange and (exchange.readyLink or exchange.offer or exchange.progress)
    local nearby = not snapshot.questDialogue and (data.equipped or data.carried)
        and (app.Routes.distance(E.value(snapshot, "position"), data.point) or math.huge) <= app.Quests.pickupRange
    if not current and (not exchange or not enough or (not live and not nearby) or not data.canProgress) then return end
    local step = argentStep(current, id, data, state)
    if not step then return end
    step.title, step.item, step.itemName = argent.name, row.item, row.itemName
    step.phase, step.fallback, step.priority = "verify", true, 1.5
    step.costs, step.road, step.point = nil, nil, nil
    step.evidence = "Current carried stones and Forever officer"
    if not enough then
        step.label = "Check stone stock"
        step.reason = "Keep " .. row.quantity .. " unprotected " .. row.itemName .. " for this exchange."
        if row.item == argent.classQuest.item and data.classReserve then
            step.reason = step.reason .. " Your active Dispelling Evil quest needs its own stack."
        end
    else
        step.label = "Review stone exchange"
        step.reason = "Exchange the matching stones for Argent Dawn reputation and a Valor Token. Save tokens for shoulder enchant unlocks."
        if exchange and exchange.readyLink then
            local receipt = state.accepted[id]
            if not current and receipt and receipt.rewarded then return end
            if receipt and state.pinned == argentOffer(id) then state.pinned = receipt.key end
            if receipt then step.key = receipt.key end
            local resource = app.Professions.resource(row.item)
            step.costs, step.itemLink = { [resource] = row.quantity }, exchange.readyLink
            step.label, step.phase, step.priority, step.fallback = "Turn in stones", "turnIn", 5, false
            step.argentReward = true
            step.evidence = "Current officer dialogue, exact required stones and carried stock"
        elseif exchange and not snapshot.questDialogue then
            step.point = data.point
        end
    end
    standingNote(step, data)
    if current then return end
    return step
end

local function argentCollection(state, snapshot, data)
    local stock = data.stock[argent.farm.item]
    local yards = app.Routes.distance(E.value(snapshot, "position"), data.farm)
    if state.prefs.goal ~= "reputation" or state.prefs.sessionSeconds or snapshot.questDialogue
        or not data.canProgress or not yards or yards > 1000 or not E.integer(stock)
        or stock >= argent.exchanges[1].quantity or not (data.equipped or data.knownTrinkets and data.carried) then return end
    local step = { key = "argent-collect", goal = "reputation", content = "pve", title = argent.name,
        priority = 1, fallback = true, evidence = "Current collecting trinket and reviewed Sorrow Hill approach" }
    if data.equipped then
        step.label, step.travelLabel, step.destination, step.point = "Gather Scourgestones", "Find Sorrow Hill", argent.farm.name, data.farm
        step.item, step.itemName = argent.exchanges[1].item, argent.exchanges[1].itemName
        step.reason = "With your Argent Dawn trinket equipped, local undead can drop Minion's Scourgestones. Current yield varies."
    else
        step.label, step.item = "Equip Argent trinket", data.carried
        step.reason = "Your carried Argent Dawn trinket enables Scourgestone drops while equipped. Choose the trinket slot in the game."
    end
    standingNote(step, data)
    return step
end

function Reputation.argentCandidates(state, snapshot, candidates, visible)
    local data = snapshot.argentDawn
    if not data then return end
    if data.camp then
        local commission = argentCommission(state, snapshot, data, visible)
        if commission then candidates[#candidates + 1] = commission end
        for index, id in ipairs(data.camp.exchanges) do
            local exchange = argentExchange(state, snapshot, data, id, argent.exchanges[index], visible[id])
            if exchange then candidates[#candidates + 1] = exchange end
        end
    end
    local collection = argentCollection(state, snapshot, data)
    if collection then candidates[#candidates + 1] = collection end
end
