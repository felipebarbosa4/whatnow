local _, app = ...
local Forge = {}
app.Shadowforge = Forge

local E, F = app.Evidence, app.Forever
local data = app.Pack.shadowforge
local giver, hammer = data.giver, data.hammer
local gate = app.Pack.dungeonSets.bodleyChain.approaches.depths
local intent = "shadowforge:key"
local benefit = "The Shadowforge Key opens doors for the East Garrison shortcut inside Blackrock Depths."
local ghostHint = "Franclorn offers Dark Iron Legacy to ghosts at Forgewright's Tomb."
Forge.quests = { [data.introduced] = true, [data.quest] = true }

function Forge.selected(prefs)
    return prefs.goal == "unlocks" and prefs.dungeonKey == data.id
end

local function completed(state, id)
    local occurrence = state.accepted[id]
    if occurrence and occurrence.rewarded and (state.progress[occurrence.key] or {}).client then return true end
    return F.characterQuestCompletion(id, false)
end

function Forge.capture(snapshot, gossip, rows, detail, acceptReady, inProgress)
    if not snapshot.questDialogue then return end
    if snapshot.playerMap == giver.map and F.creatureID("npc") == giver.id then
        for _, id in ipairs({ data.quest, data.introduced }) do
            if F.currentQuestOffer(gossip, rows, detail, id) then
                return { id = id, offer = true, ready = detail and acceptReady }
            end
        end
    elseif inProgress and F.partyMap() == gate.instance then
        return F.questProgress(data.quest, 1)
    end
end

local function stepFor(key, id, title)
    return { key = key, quest = id, goal = "unlocks", content = "pve", attunement = data.id, priority = 10,
        title = title or "Dark Iron Legacy", item = data.item, itemName = data.name, phase = "verify", fallback = true,
        reason = benefit, evidence = "Reviewed Forever quest and access requirements",
        groupConfirmation = false, unlockDestination = "East Garrison shortcut" }
end

local function tombRoute(step, state, snapshot)
    local point = F.mapPoint(giver.map, giver.x, giver.y, giver.id)
    local distance = app.Routes.distance(E.value(snapshot, "position"), point)
    if point and (not state.prefs.sessionSeconds or (distance and distance <= app.Routes.serviceRange)) then
        step.point, step.travelLabel = point, "Reach Forgewright's Tomb"
        step.fallback, step.flightIntent = false, intent
    end
end

function Forge.pickup(state, snapshot)
    local selected = Forge.selected(state.prefs) and state.prefs.content ~= "pvp"
    local committed = state.flight and state.flight.intent == intent
    if not selected and not committed then return end
    local owned = F.itemCount(data.item, true)
    local done = (owned and owned > 0) or completed(state, data.quest) == true
    if committed and done then app.State.record(state, intent, "client") end
    if not selected or E.value(snapshot, "unsafe") ~= false then return end
    if done then
        local count = F.itemCount(data.item)
        local step = stepFor("shadowforge:ownership", nil, data.name)
        step.label = count and count > 0 and "Key in bags" or "Check key storage"
        step.reason = count and count > 0 and ("You already carry the key. " .. benefit)
            or ("Check your bags and bank for the key. " .. benefit)
        return step
    end
    local api = C_QuestLog
    if F.read(api and api.IsOnQuest, data.introduced) ~= false or F.read(api and api.IsOnQuest, data.quest) ~= false then return end
    local native = snapshot.shadowforge
    local introDone = completed(state, data.introduced)
    local id = native and native.offer and native.id or (introDone == true and data.quest or data.introduced)
    if snapshot.questDialogue and not (native and native.offer) then return end
    if F.read(IsInInstance) ~= false then return end
    local step = stepFor("quest-offer:" .. id, id)
    step.destination, step.label = giver.name, "Check ghost offer"
    step.reason = ghostHint .. " " .. benefit
    if native and native.offer then
        local slots = E.value(snapshot, "questSlots")
        if native.ready and E.integer(slots) and slots > 0 then
            step.label, step.phase, step.costs = "Accept quest", "pickup", { questSlots = 1 }
            step.evidence = "Current matching quest offer"
        else
            step.label = E.integer(slots) and slots > 0 and "Review quest offer" or "Check quest space"
        end
    else
        tombRoute(step, state, snapshot)
    end
    return step
end

function Forge.accepted(state, snapshot, quest, occurrence)
    local prefs = state.prefs
    if prefs.content == "pvp" or (prefs.goal and prefs.goal ~= "quests" and not Forge.selected(prefs))
        or quest.task ~= false or quest.failed ~= false or quest.calendar or occurrence.removed or occurrence.rewarded then return end
    local step = stepFor(occurrence.key, quest.id, quest.title)
    step.evidence = "Current accepted Dark Iron Legacy quest"
    if quest.id == data.introduced then
        if F.read(IsInInstance) ~= false or (not Forge.selected(prefs) and snapshot.playerMap ~= giver.map) then return end
        step.label, step.destination = "Speak to Franclorn", giver.name
        step.reason = ghostHint .. " Finish the conversation before accepting the follow-up. " .. benefit
        if not snapshot.questDialogue then tombRoute(step, state, snapshot) end
        return step
    end

    local instance, listing = F.partyMap()
    local inside = instance == gate.instance
    local position = E.value(snapshot, "position")
    if not inside then
        if F.read(IsInInstance) ~= false then return end
        local size = E.value(snapshot, "groupSize")
        local group = E.integer(size) and size >= 2 and size <= 5 and F.read(IsInRaid) == false
        local ready = group and snapshot.groupQuest == quest.id and snapshot.groupOccurrence == occurrence.key
        if not ready and not Forge.selected(prefs) then return end
        step.label, step.destination, step.groupConfirmation = "Prepare group", "Blackrock Depths", group == true
        step.reason = "Confirm your party for Blackrock Depths before starting a run. " .. benefit
        if ready and position then
            local portal = F.instanceEntrance(position, gate.instance)
            local point = portal or F.mapPoint(gate.map, gate.x, gate.y)
            if point then
                step.label = portal and "Enter Blackrock Depths" or "Reach Blackrock Depths"
                step.travelLabel, step.point = "Reach Blackrock Depths", point
                step.destination = portal and "Blackrock Depths" or gate.name
                step.fallback, step.flightIntent, step.sessionWork = false, intent, "dungeon"
                step.reason = "Your current party is confirmed. Enter through Blackrock Mountain. " .. benefit
                if portal and quest.ready == false and quest.complete == false and F.itemCount(hammer.item) == 0 then
                    step.dungeonVisit = app.DungeonTiming.target(gate.instance, "Blackrock Depths", nil, hammer.boss, portal)
                end
            end
        end
        return step
    end

    local count = F.itemCount(hammer.item)
    step.item, step.itemName, step.inDungeon = hammer.item, hammer.name, true
    if not E.integer(count) or (count == 0 and (quest.ready == true or quest.complete == true)) then
        step.label = "Check carried Ironfel"
        step.reason = "Check your carried Ironfel before using the monument. " .. benefit
        return step
    end
    step.fallback, step.flightIntent = false, step.key
    if count > 0 then
        step.label, step.destination = "Find monument", data.monument
        step.phase = quest.ready == true and "turnIn" or "objectives"
        step.reason = "Take Ironfel to the monument in the Shrine of Thaurissan beyond Pyromancer Loregrain. " .. benefit
        local pane = snapshot.shadowforge
        local required = pane and pane.items and pane.items[1]
        if required and required.id == hammer.item and required.quantity == 1 and pane.ready and pane.cost == 0 then
            local available, resource = F.handInStock(snapshot, prefs, hammer.item)
            if E.integer(available) and available >= 1 then
                step.label, step.phase, step.costs = "Turn in quest", "turnIn", { [resource] = 1 }
                step.evidence = "Matching native hand-in pane and carried Ironfel"
            else
                step.label = "Review reserved Ironfel"
            end
            return step
        end
        if pane and pane.progress == data.quest then
            step.label, step.phase, step.fallback = "Review hand-in", "verify", true
            return step
        end
        if snapshot.questDialogue or quest.ready ~= true then return step end
    elseif quest.ready == false and quest.complete == false then
        step.label, step.destination, step.phase = "Find Fineous", hammer.boss, "objectives"
        step.reason = "From the Ring of Law, use the upper passage toward " .. hammer.room
            .. ". Recover Ironfel from " .. hammer.boss .. ". " .. benefit
        if F.creatureID("target") == hammer.creature and F.read(UnitIsDeadOrGhost, "target") == true then
            step.label = "Check Ironfel loot"
            return step
        end
    else
        step.label, step.fallback = "Check Ironfel objective", true
        return step
    end
    local where = quest.location
    if where and where.questWaypoint and where.point then
        local indoor = F.dungeonPosition(instance, listing, where.waypointMap)
        if app.Routes.distance(indoor, where.point) then
            step.point, step.travelLabel, step.questWaypoint = where.point, step.label, true
            step.indoor = { instance = instance, listing = listing, position = indoor }
        end
    end
    return step
end

function Forge.track(state, snapshot)
    local keyCount, hammerCount = F.itemCount(data.item), F.itemCount(hammer.item)
    local function stage(id, title, destination, tip, items)
        local done = completed(state, id)
        local status = done == true and "Completed" or (done == false and "Pending" or "Unknown")
        for _, row in ipairs(snapshot.quests) do
            if row.id == id and status ~= "Completed" then
                status = row.failed == true and "Check failed quest" or (row.ready == true and "Ready to turn in" or "In progress")
            end
        end
        if snapshot.shadowforge and snapshot.shadowforge.offer and snapshot.shadowforge.id == id then status = "Offered" end
        return { steps = {{ id = id, title = title, status = status, objectives = destination, tip = tip, items = items }} }
    end
    return { id = data.id, name = data.name, item = data.item, itemName = data.name,
        followKey = snapshot.compatible and state.prefs.content ~= "pvp" and not Forge.selected(state.prefs) and data.id or nil,
        summary = keyCount and keyCount > 0 and "Shadowforge Key in your bags." or benefit,
        stages = {
            stage(data.introduced, "Dark Iron Legacy", "Forgewright's Tomb", ghostHint),
            stage(data.quest, "Dark Iron Legacy", hammer.room, "Recover Ironfel from " .. hammer.boss
                .. " and bring it to the monument in the Shrine of Thaurissan.",
                {{ id = hammer.item, name = hammer.name, quantity = 1, count = hammerCount,
                    checked = true, note = "Required at the monument." }}),
        } }
end
