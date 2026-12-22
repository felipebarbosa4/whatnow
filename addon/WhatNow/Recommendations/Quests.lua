local _, app = ...
local Quests = {}
app.Quests = Quests
local E = app.Evidence
Quests.pickupRange = 250
Quests.readyReason = "The game reports this accepted quest is ready to turn in."

local pendingCost = "The game has not confirmed the hand-in cost. WhatNow will retry automatically."

function Quests.deferCost(step, reason)
    step.label, step.reason, step.pendingQuestCost = "Hand-in pending", reason or pendingCost, true
end

local ordinaryPickupPriority = 1.5
local byID, weeklyDungeon, weeklyMaps = {}, {}, {}
local weekly = app.Pack.weeklyDungeons
local weeklyEntrances, dungeonKeys = {}, {}
local accessDestinations = {}
local unlockCaptions = {}
for _, caption in ipairs(app.Pack.unlockCaptions or {}) do unlockCaptions[caption.quest] = caption end
local pvpJourney = {}
for _, id in ipairs(app.Pack.pvpJourney.quests) do pvpJourney[id] = {} end
local journeyStages, nextJourney = {}, {}
for _, stage in ipairs(app.Pack.pvpJourney.stages) do journeyStages[stage.quest] = stage end
for index, id in ipairs(app.Pack.pvpJourney.quests) do
    nextJourney[id] = journeyStages[app.Pack.pvpJourney.quests[index + 1]]
end
for _, battleground in ipairs(app.Pack.pvpJourney.battlegrounds) do
    for _, id in ipairs(battleground.quests) do pvpJourney[id] = battleground end
end
pvpJourney[app.Pack.pvpJourney.duelQuest].duels = true
local outdoorStage = app.Pack.pvpJourney.outdoor
pvpJourney[outdoorStage.quest].outdoor = outdoorStage
Quests.pvpJourney = pvpJourney
local pvpMarkQuests = {}
for _, group in ipairs(app.Pack.pvpMarkQuests) do
    for _, entry in ipairs(group.quests) do pvpMarkQuests[entry.id] = group end
end
Quests.pvpMarkQuests = pvpMarkQuests
local journeyGiver = app.Pack.pvpJourney.giver
local journeyGiverQuests = {}
for _, id in ipairs(journeyGiver.quests) do journeyGiverQuests[id] = true end

function Quests.journeyReturn(quest)
    return journeyGiverQuests[quest.id] and (quest.ready == true or quest.complete == true
        or (quest.pvpObjective and quest.pvpObjective.complete == true))
end

local journeyBenefit = "Field of Honor can award Honor and Rank Points. Check the current rewards in the game."
for _, chain in ipairs(app.Pack.questChains) do
    if chain.followUp then
        Quests.tradeFollowUpChain = chain
        byID[chain.followUp.id] = { chain = chain, quest = chain.followUp, followUp = true }
    end
    for index, stage in ipairs(chain.stages) do
        for _, quest in ipairs(stage.quests) do
            byID[quest.id] = { chain = chain, quest = quest, stage = index }
        end
    end
end
for _, quest in ipairs(weekly.quests) do
    weeklyDungeon[quest.id] = quest
    for _, target in ipairs(quest.targets) do
        local sameMap = weeklyMaps[target.map] or {}
        sameMap[#sameMap + 1] = target
        weeklyMaps[target.map] = sameMap
    end
end
for _, entrance in ipairs(weekly.entrances) do
    for _, dungeon in ipairs(entrance.dungeons) do weeklyEntrances[dungeon] = entrance end
    accessDestinations[entrance.item] = table.concat(entrance.dungeons, " and ")
    local acquisition = entrance.acquisition
    if acquisition then dungeonKeys[acquisition.id] = entrance end
end
for _, raid in pairs(app.Pack.raidRelease.raids) do
    if raid.accessItem then accessDestinations[raid.accessItem] = raid.name end
end
local Watchers = app.Watchers
accessDestinations[Watchers.chain.rewardItem] = app.Pack.watchers.prison
Quests.chainByID, Quests.weeklyDungeon = byID, weeklyDungeon
Quests.weeklyEntrances, Quests.dungeonKeys = weeklyEntrances, dungeonKeys
Quests.weeklyMaps = weeklyMaps

function Quests.keyTarget(prefs)
    if prefs.goal == "unlocks" then return dungeonKeys[prefs.dungeonKey] end
end

function Quests.selectKey(state, key)
    if key == "clear" then
        state.prefs.dungeonKey = nil
        return true
    end
    if dungeonKeys[key] or key == app.Pack.shadowforge.id then
        state.prefs.goal, state.prefs.dungeonKey = "unlocks", key
        return true
    end
end

local function chainIntent(chain)
    return "quest-chain:" .. chain.id
end

local function chainGoal(chain)
    return chain.reputation and "reputation" or "unlocks"
end

local function attunementTarget(step, chain)
    if chain and chain.rewardItem then
        step.attunement = chain.id
        step.unlockDestination = accessDestinations[chain.rewardItem]
        if not step.item then step.item, step.itemName = chain.rewardItem, chain.rewardName end
    end
    return step
end

function Quests.describeUnlock(step)
    if not step or not step.unlockDestination then return end
    step.unlockCard, step.unlockStock = nil, nil
    local description = "Opens " .. step.unlockDestination .. "."
    local entry = step.quest and byID[step.quest]
    if entry then
        description = description .. " Stage " .. entry.stage .. " of " .. #entry.chain.stages .. "."
        local caption = unlockCaptions[step.quest]
        local card = {stage=entry.stage, stages=#entry.chain.stages}
        step.unlockCard = card
        local pickup = step.phase == "pickup" or step.phase == "offer" or step.phase == "review"
        if pickup then
            card.source = caption and caption.pickup
            card.place = entry.quest.pickup
        elseif step.phase == "turnIn" then
            card.source = caption and caption.turnIn
            card.place = entry.quest.handIn
        end
        local requirements = entry.quest.handInItems
        if requirements then
            local missing = {}
            local F = app.Forever
            local ready, known = 0, true
            for index, item in ipairs(requirements) do
                local count = F.itemCount(item.id)
                if count == nil then known = false
                elseif count >= item.quantity then ready = ready + 1 end
                if not pickup and step.item == item.id and count and count < item.quantity then
                    card.item, card.name, card.have, card.need = item.id, item.name, count, item.quantity
                    if step.phase == "objectives" or step.phase == "prepare" then
                        card.place = entry.quest.objectives
                        if caption then
                            for _, row in ipairs(caption.items) do
                                if row.id == item.id then card.source = row.sourceName break end
                            end
                        end
                    end
                end
                if count == nil or count < item.quantity then
                    local title = item.name or F.name(F.read(C_Item and C_Item.GetItemNameByID, item.id))
                        or ("Quest item " .. index)
                    local progress = count and (count .. "/" .. item.quantity) or "Count unknown"
                    missing[#missing + 1] = title .. "  " .. progress
                end
            end
            -- A complete material type is not quest completion or receipt of the key.
            if known and not card.item and step.item == entry.chain.rewardItem then
                card.materials, card.have, card.need = true, ready, #requirements
            end
            if #missing > 0 then
                step.unlockStock = "Turn-in items to check\n" .. table.concat(missing, "\n")
            else
                step.unlockStock = "You carry the required turn-in items."
            end
        end
    end
    step.unlockSummary = description
end

function Quests.scopedFlightIntent(legacy)
    local pickup = tonumber(legacy:match("^pickup:(%d+)$"))
    local entry = pickup and byID[pickup]
    if entry and entry.chain.rewardItem then return chainIntent(entry.chain) end
    local oldID = legacy:match("^history:([a-z-]+):%d+$")
    if oldID then
        for _, chain in ipairs(app.Pack.questChains) do
            if chain.id == oldID and chain.rewardItem then return chainIntent(chain) end
        end
    end
end

local function appliesToFaction(chain, faction)
    for _, allowed in ipairs(chain.factions) do
        if allowed == faction then return true end
    end
    return false
end

function Quests.applies(chain, snapshot)
    local level = E.value(snapshot, "level")
    return E.integer(level) and level >= chain.minimumLevel and appliesToFaction(chain, E.value(snapshot, "faction"))
end

function Quests.attunementSuccessor(entry)
    local chain = entry and entry.chain
    if not chain or not chain.rewardItem or not entry.stage then return end
    local stage, nextStage = chain.stages[entry.stage], chain.stages[entry.stage + 1]
    if not nextStage or stage.any or nextStage.any or stage.acceptNextStarter
        or #stage.quests ~= 1 or #nextStage.quests ~= 1 then return end
    local quest = nextStage.quests[1]
    if quest.pickup and not (quest.startItem or quest.group) then return quest.id end
end

function Quests.attunementFor(item, snapshot)
    local faction = E.value(snapshot, "faction")
    for _, chain in ipairs(app.Pack.questChains) do
        if chain.rewardItem and chain.rewardItem == item and appliesToFaction(chain, faction) then return chain end
    end
end

local function locationNamed(location, destination)
    return location or (destination and { name = destination })
end

local function firstMissingItem(required, counts)
    if not (required and counts) then return end
    for _, item in ipairs(required) do
        local count = counts[item.id]
        if count and count < item.quantity then return item.id end
    end
end

function Quests.inDungeonWing(target, party)
    if not party or party.map ~= target.map or (party.dungeon and party.dungeon ~= target.dungeonID) then return false end
    local sameMap = weeklyMaps[target.map]
    if #sameMap == 1 then return true end
    local listings = 0
    for _, wing in ipairs(sameMap) do
        for _, creature in ipairs(wing.creatures) do
            if party.creature == creature.id then return wing == target end
        end
        if wing.dungeonID == target.dungeonID then listings = listings + 1 end
    end
    return listings == 1 and party.dungeon == target.dungeonID
end

function Quests.nextWeeklyTarget(definition, objectives, party)
    if not objectives then return end
    local first
    for _, target in ipairs(definition.targets) do
        if objectives[target.item] == false then
            if Quests.inDungeonWing(target, party) then return target, true end
            first = first or target
        end
    end
    return first
end

local function weeklyAction(quest, occurrence, snapshot, definition)
    local level = E.value(snapshot, "level")
    if not E.integer(level) or level < weekly.minimumLevel
        or not quest.weeklyWindow or quest.weeklyWindow ~= occurrence.weeklyWindow then
        return "verify", "Check weekly quest", "Confirm the current weekly quest and your character's eligibility.", 0
    end
    if quest.ready == true then
        local location = quest.location
        local point = location and location.questWaypoint and location.point
        local nativeMap = point and point.map or (location and location.waypointMap)
        if nativeMap and nativeMap ~= weekly.handInMap then
            return "turnIn", "Destination unclear", "The weekly is ready. Its map marker disagrees with the listed hand-in. WhatNow will recheck automatically.", 5,
                { item = weekly.reward.item, itemName = weekly.reward.name }
        end
        local approach = not point and snapshot.weeklyReturn
        return "turnIn", "Turn in quest", "Hand in the ready weekly to " .. weekly.giver
            .. " to receive the " .. weekly.reward.name .. ".", 5, {
            name = approach and weekly.giver or weekly.destination,
            point = approach or (point and point.map == weekly.handInMap and point or nil),
            reviewed = approach and true or nil,
            travelLabel = approach and "Return to Pix" or nil,
            item = weekly.reward.item, itemName = weekly.reward.name,
        }
    end
    if quest.complete == true then
        return "completeObjectives", "Check turn-in", "The quest log has yet to confirm readiness to turn in.", 3
    end
    if quest.ready ~= false or quest.complete ~= false or not quest.weeklyObjectives then
        return "verify", "Check quest log", "Confirm the current weekly's required items in the quest log.", 0
    end

    local remaining = quest.weeklyTarget
    local lines = {}
    for _, target in ipairs(definition.targets) do
        local complete = quest.weeklyObjectives[target.item]
        local count = complete == true and "1/1" or complete == false and "0/1" or "Check count"
        lines[#lines + 1] = target.dungeon .. "  " .. target.boss .. " (" .. count .. ")"
    end
    local details = table.concat(lines, "\n")
    if not remaining then
        return "completeObjectives", "Check turn-in", "Check readiness to hand in the collected items.\n" .. details, 3
    end
    local location = { name = remaining.dungeon, item = remaining.item }
    local groupReady = snapshot.groupQuest == quest.id and snapshot.groupOccurrence == occurrence.key
    if quest.weeklyInside then
        location.name, location.inDungeon = remaining.boss, true
        local context = "Your party is inside " .. remaining.dungeon .. ". "
        if groupReady then
            return "objectives", "Collect quest item", context .. "Time to finish is unknown.\n" .. details, 2, location
        end
        return "prepare", "Confirm group", context .. "Confirm readiness for this objective.\n" .. details, 1, location
    end
    if snapshot.weeklyParty and snapshot.weeklyParty.map == remaining.map then
        return "verify", "Check dungeon wing", "Confirm the wing for " .. remaining.dungeon .. " with your party.\n"
            .. details, 0, location
    end
    local entrance = weeklyEntrances[remaining.dungeon]
    if entrance then
        local carried = quest.weeklyKeyCount and quest.weeklyKeyCount > 0
        local confirmed = groupReady and snapshot.groupEntrance == remaining.item
        if not carried then location.entranceTarget = remaining.item end
        if carried then
            details = "You carry the " .. entrance.name .. " for this entrance.\n" .. details
        elseif confirmed then
            details = "You confirmed access for this entrance with your group.\n" .. details
        else
            details = "The " .. entrance.name .. " opens this gate. Use /whatnow group access after your group confirms who can open it.\n" .. details
            if groupReady then
                location.item, location.itemName = entrance.item, entrance.name
                local chain = Quests.attunementFor(entrance.item, snapshot)
                location.attunement = entrance.acquisition and entrance.acquisition.id or (chain and chain.id)
                return "prepare", "Check dungeon entry", details, 1, location
            end
        end
    end
    if groupReady then
        local route = quest.weeklyApproach
        if route and route.gate then
            location.point, location.reviewed = route.point, true
            location.dungeonVisit = app.DungeonTiming.target(remaining.map, remaining.dungeon, remaining.dungeonID,
                remaining.boss, route.gate)
            if route.name then
                location.name, location.travelLabel = route.name, "Reach main gate"
                local stop = route.point and "Meet at the public main gate. " or "You reached the public main gate. "
                return "objectives", "Find dungeon wing",
                    stop .. "Your next objective is in " .. remaining.dungeon
                        .. ". Check the route and access inside with your group.\n" .. details, 2, location
            end
            location.travelLabel = "Reach dungeon"
            return "objectives", "Enter dungeon",
                "Your confirmed group can use this marked entrance to reach " .. remaining.dungeon .. ".\n" .. details,
                2, location
        end
        return "objectives", "Entrance unknown",
            "Your group is confirmed. The current map could not confirm the entrance for " .. remaining.dungeon .. ".\n"
                .. details, 2, location
    end
    return "prepare", "Prepare dungeon", "Check the required items and dungeon access with your group.\n" .. details, 1, location
end

local function journeyObjective(quest, stage, snapshot)
    if not quest.pvpObjective then
        return "Check PvP objective", "The current quest objective could not be read."
    end
    if stage.duels then
        return "Win duels", "Win player duels to advance this Field of Honor stage.", quest.location
    end
    if stage.outdoor then
        local arena = stage.outdoor
        local match = snapshot.battleground
        if not (match and match.inside) then
            local point = app.Forever.mapPoint(arena.map, arena.x, arena.y)
            if point then
                local location = quest.location
                if location and location.point and location.waypointMap == arena.map then point = location.point end
                return "Review arena goal", "Check the current Field of Honor objective at the outdoor Gurubashi Arena.",
                    { name = arena.name, point = point, travelLabel = "Reach Gurubashi", reviewed = true }
            end
        end
        return "Check PvP objective", "Review the Gurubashi Arena objective in your quest log."
    end
    if stage.map then
        local match = snapshot.battleground
        if match and match.inside and match.map == stage.map then
            return "Continue PvP objective", "This battleground matches the current quest objective.",
                { name = match.name }, true
        end
        local eligible = (snapshot.journeyMatches or {})[stage.id]
        local stop = (snapshot.battlemasters or {})[stage.id]
        if match and match.status == "queued" and match.specificID == stage.id then
            return "PvP queue active", "You are queued for this quest's battleground.", { name = match.name, inQueue = true }
        end
        if stop and (not eligible or stop.distance > app.Routes.arrivalRange) then
            return "Check PvP queue", "Speak with " .. stop.name .. " to check the " .. stop.queue .. " queue for this quest.",
                { name = stop.name, point = stop.point, travelLabel = "Find Battlemaster", reviewed = true }
        end
        if match and match.status == "queued" then
            return "PvP queue active", "A PvP queue is active. Check its current battleground and status in the game."
        end
        local travel = (snapshot.battlemasterTravel or {})[stage.id]
        if travel then
            return "Find Battlemaster", "Follow the route to " .. travel.name .. " to check the " .. travel.queue
                .. " queue for this quest.", {
                    name = travel.name, point = travel.point, travelLabel = "Find Battlemaster",
                    reviewed = true, battlemasterTravel = true,
                }
        end
        if eligible then
            return "Review battleground", "The game lists this quest's battleground as available. One match can advance the objective.",
                { name = eligible, npcApproach = stop and stop.point }
        end
        return "Check PvP queue", "Speak with a Battlemaster to check this battleground's queue."
    end
    if quest.location and quest.location.point then
        return "Follow PvP objective", "The quest log supplies a current objective and location.", quest.location
    end
    return "Check PvP objective", "Review the current objective in your quest log."
end

-- Keep one concrete shortage in Details. A hidden count is never a zero.
local function materialWait(items, counts)
    local missing = firstMissingItem(items, counts)
    for _, item in ipairs(items) do
        if item.id == missing then
            local F = app.Forever
            local name = item.name or F.name(F.read(C_Item and C_Item.GetItemNameByID, item.id)) or "Required item"
            return { label = "Materials missing", reason = name .. "  " .. counts[missing] .. "/" .. item.quantity
                .. " in your bags. WhatNow will retry when your inventory changes." }
        end
    end
    return { label = "Inventory pending", reason = "A required item count is unavailable. WhatNow will recheck your bags." }
end

local function candidate(quest, occurrence, snapshot, state)
    if occurrence.removed or occurrence.rewarded or quest.failed ~= false or quest.task ~= false then return end
    local fishing = app.Pack.fishingTournament
    if quest.id == fishing.winner.quest or quest.id == fishing.spare.quest then return end
    local entry = byID[quest.id]
    if entry and entry.followUp and not quest.tradeFollowUp then return end
    local authored = entry and entry.quest or {}
    local trade = entry and entry.chain.reputation
    local wardens = entry and entry.chain == Watchers.chain
    if wardens and (state.prefs.content == "pvp" or not quest.ordinaryFrequency
        or app.Forever.characterQuestCompletion(quest.id, true) ~= false) then return end
    local accessReward = entry and authored.handInItems and entry.chain.rewardItem
    if (trade or accessReward) and not Quests.applies(entry.chain, snapshot) then return end
    local heldReward = accessReward and (snapshot.chainItems or {})[accessReward]
    if heldReward and heldReward > 0 then return end
    local weeklyQuest = weeklyDungeon[quest.id]
    local journey = pvpJourney[quest.id]
    local journeyReturn = Quests.journeyReturn(quest)
    local dungeon = weeklyQuest or quest.dungeonTag or authored.group == "dungeon" or authored.group == "escort"
    local group = dungeon or authored.group == "group"
    local ready = quest.ready == true
    local solo = (quest.groupSize == 0 or quest.groupSize == 1) and quest.elite == false and not group
    local groupReady = snapshot.groupQuest == quest.id
        and (not occurrence.calendar or snapshot.groupOccurrence == occurrence.key)
    local phase, label, detail, priority = "verify", "Check quest log", "The quest log cannot confirm the next action.", 0
    if journey then
        label, detail = "Check PvP objective", "The game has yet to confirm the next step for this PvP quest."
    end
    local location = quest.location
    if journeyReturn then
        local objectiveMap = journey.map or (journey.outdoor and journey.outdoor.map)
        if not (ready and location and location.point and location.waypointMap ~= objectiveMap) then location = nil end
        if not location then
            local point = snapshot.pvpJourneyGiver and snapshot.pvpJourneyGiver.point
            location = { name = journeyGiver.name, point = point, reviewed = point ~= nil, travelLabel = "Return to Wizzik" }
        end
    end
    local collectionItem
    if not entry and not weeklyQuest and not journey then
        local reviewed, item = app.Forever.collectionRoute(snapshot, quest)
        if item and quest.databaseStop and quest.databaseStop.objective then
            item = app.Forever.collectionItem(snapshot, quest.id, nil, quest.databaseStop)
        end
        location, collectionItem = reviewed or location, item
    end
    local requiredItem, requiredName, unconfirmedQuestItems, unlockWait
    local followingMatch
    local labelCount = trade and authored.startItem and (snapshot.chainItems or {})[authored.startItem]
    if weeklyQuest then
        phase, label, detail, priority, location = weeklyAction(quest, occurrence, snapshot, weeklyQuest)
    elseif ready and authored.handInItems and quest.carriesHandInItems ~= true then
        unconfirmedQuestItems = true
        if accessReward then unlockWait = materialWait(authored.handInItems, quest.handInCounts) end
        label, detail, location = "Check quest items", "Confirm the required items in your carried inventory before the hand-in.", nil
        requiredItem = firstMissingItem(authored.handInItems, quest.handInCounts)
    elseif ready and trade and authored.startItem and not (labelCount and labelCount > 0) then
        label, detail, location = "Check shipping label", "Confirm the Shipping Label is in your bags before handing it in.", nil
    elseif ready then
        phase, label, priority = "turnIn", "Turn in quest", 5
        detail = Quests.readyReason
        if trade or wardens then
            local point = location and location.point
            local nativeMap = location and location.waypointMap
            local reviewed
            if not point and (not nativeMap or nativeMap == entry.chain.camp.map) then
                if wardens then point = Watchers.campPoint() else point = snapshot.tradeCamp end
                reviewed = point ~= nil
            end
            location = { name = authored.handIn, point = point, reviewed = reviewed,
                travelLabel = wardens and "Reach Watchers camp" or "Reach trade camp", questWaypoint = wardens and point ~= nil }
            if wardens and not point then
                phase, label, detail, priority = "verify", "Check hand-in route", "Check the current route to Thera Duskwhisper.", 0
            end
        elseif journeyReturn then
            detail = "The game reports your Field of Honor quest is ready to turn in."
        else
            location = locationNamed(location, authored.handIn)
        end
    elseif journeyReturn then
        phase, label, priority = "completeObjectives", "Check turn-in", 5
        detail = "Your Field of Honor objective is complete. Check the turn-in with " .. journeyGiver.name
            .. " in " .. journeyGiver.site .. "."
    elseif wardens and quest.ready == false then
        requiredItem = firstMissingItem(authored.handInItems, quest.handInCounts)
        if requiredItem then
            local materialLabel, materialReason, vendor = Watchers.material(requiredItem, snapshot)
            label, detail, location = materialLabel or "Gather brooch materials",
                materialReason or "Review the required carried goods for the Brooch of the Wardens.", vendor
            priority = 2
        else
            unconfirmedQuestItems = true
            label, detail, location = "Check quest items", "Confirm the materials and current hand-in in your quest log.", nil
        end
    elseif quest.complete == true then
        phase, label, priority = "completeObjectives", "Check turn-in", 3
        detail = "Objectives are complete. The game has yet to confirm readiness to turn in."
        if entry and entry.chain.rewardItem then
            unlockWait = { label = "Awaiting turn-in", reason = detail }
        end
        location = nil
    elseif journey and quest.ready == false and quest.complete == false then
        phase, priority = "objectives", 4
        label, detail, location, followingMatch = journeyObjective(quest, journey, snapshot)
    elseif quest.carriesHandInItems == true then
        label, detail, priority = "Check turn-in", "You carry the required items. Check the quest log for readiness to turn in.", 1
        if accessReward then
            unlockWait = { label = "Awaiting turn-in", reason = "You have the items. WhatNow will resume when the quest is ready." }
        end
        location = nil
    elseif authored.objectiveSupplies and quest.carriesObjectiveSupplies ~= true then
        local supplies = authored.objectiveSupplies
        label, detail, location = "Check quest supplies", "Check the carried items needed for this objective.", nil
        if quest.supplyContainerCount and quest.supplyContainerCount > 0 then
            label, detail = "Open quest gift", "Open " .. supplies.name .. " to check the forging supplies."
            location = locationNamed(nil, supplies.name)
            requiredItem, requiredName = supplies.container, supplies.name
        else
            requiredItem = firstMissingItem(supplies.items, quest.supplyCounts)
            if entry.chain.rewardItem then unlockWait = materialWait(supplies.items, quest.supplyCounts) end
        end
    elseif trade and authored.activity then
        location = nil
        if quest.remaining and quest.remaining > 0 then
            local crates = authored.activity == "crates"
            label = crates and "Check stocked crates" or "Review crafting writs"
            local action = crates and "deliver " or "fulfill "
            local unit = crates and "stocked crate" or "Craftsman's Writ"
            if quest.remaining ~= 1 then unit = unit .. "s" end
            detail = "The quest log shows you still need to " .. action .. quest.remaining .. " " .. unit
                .. ". Check the required goods and keep protected materials available."
            if quest.tradeFollowUp then phase, priority = "objectives", 2 end
        elseif quest.remaining == 0 then
            label, detail = "Check turn-in", "The objective is recorded as complete. Confirm readiness in the quest log."
        end
    elseif quest.ready == false and quest.complete == false and (solo or groupReady) then
        phase, label, priority = "objectives", "Do quest objectives", 2
        detail = solo and "This is a solo-eligible quest in your current log."
            or "You confirmed that your current group is ready for this quest."
        location = locationNamed(location, authored.objectives or authored.handIn)
    elseif group and quest.ready == false and quest.complete == false then
        phase, label, priority = "prepare", dungeon and "Prepare dungeon" or "Prepare group", 1
        detail = "Review the objectives and confirm your group before planning travel."
        location = locationNamed(nil, authored.objectives)
    else
        location = nil
    end
    local saved = state.progress[occurrence.key]
    local conflict = saved and saved.manual and saved.manualPhase and saved.manualPhase ~= phase
    -- The player's own NPC interaction needs no travel or party readiness.
    -- Keep the solo-quest guards and leave group objectives alone.
    local personalHandIn = solo and (E.value(snapshot, "groupSize") == 0 or snapshot.outdoorGroup)
    local costs, costCheck, panelHandIn, chargeState
    if conflict then
        label, detail, location = "Check quest status",
            "The current quest state differs from the manual confirmation. Undo it to resume guidance.", nil
    elseif phase == "turnIn" then
        local fee = quest.requiredMoney
        local panel = snapshot.collectionRequirements
        if panel and panel.id == quest.id and not (entry or journey or weeklyQuest) and solo then
            if fee ~= nil and panel.charge ~= nil and fee ~= panel.charge then
                fee, chargeState = nil, "conflict"
            elseif panel.canContinue and quest.trivial == false and personalHandIn
                and not (state.finish or (state.pinned and state.pinned ~= occurrence.key)
                    or (state.flight and (state.flight.pending or state.flight.reservation)))
                and (not state.prefs.goal or state.prefs.goal == "quests") then
                fee, panelHandIn = panel.charge, true
                location = { name = quest.title }
                detail = "The hand-in is open. Choose Continue to review the reward."
            end
        end
        if fee == nil then
            costCheck, chargeState = pendingCost, chargeState or "unknown"
        elseif fee > 0 then
            local cash = E.value(snapshot, "cash")
            local protected = (state.prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
            local charge = "The hand-in costs " .. fee .. " copper."
            if not E.integer(cash) or fee > cash - protected then
                local reason = E.integer(cash) and "There is not enough unreserved gold. WhatNow will retry automatically."
                    or "Your coin balance is unavailable. WhatNow will retry automatically."
                chargeState = not E.integer(cash) and "balance unknown" or (fee > cash and "insufficient" or "reserved")
                costCheck = charge .. "\n" .. reason
            elseif location then
                costs = { cash = fee }
            else
                detail = detail .. " " .. charge
            end
        end
        if costCheck and journeyReturn then
            phase, label, detail = "verify", "Check turn-in", detail .. " " .. costCheck
        elseif costCheck then
            phase, label, detail, priority, location = "verify", "Hand-in pending", costCheck, 0, nil
        end
    end
    local ordinary = not (entry or journey or weeklyQuest)
    local progressReason
    if ordinary and phase == "objectives" and solo and quest.remainingKills then
        progressReason = quest.remainingKills == 1 and "One kill left on your active objective."
            or ("You started this objective. " .. quest.remainingKills .. " kills left.")
        detail = progressReason
    end
    local incompleteWaypoint = ordinary and location and location.questWaypoint and not location.point
    if incompleteWaypoint then location = nil end
    local conversation = not location and not conflict and phase == "turnIn" and ordinary and personalHandIn
        and quest.complete == true and quest.ordinaryFrequency and quest.trivial == false and quest.requiredMoney == 0
        and snapshot.questCoverage == "visible log" and snapshot.conversationHandIns
        and snapshot.conversationHandIns[quest.id] == quest.title
        and not (state.prefs.goal or state.finish or state.pinned
            or (state.flight and (state.flight.pending or state.flight.reservation)))
    if panelHandIn and not costCheck then
        conversation = true
    elseif conversation then
        location = { name = quest.title }
        detail = "Select this quest in the open conversation to review its reward."
    end
    local rangePoint, localRange
    local stop = ordinary and not conflict and not conversation and quest.databaseStop
    if stop and not location and solo and not (quest.mapMarker or incompleteWaypoint or snapshot.questDialogue)
        and (phase == "turnIn" or phase == "objectives") and quest.requiredMoney == 0
        and snapshot.questCoverage == "visible log" and app.Forever.read(IsInInstance) == false then
        local position = E.value(snapshot, "position")
        local distance = stop.point and app.Routes.distance(position, stop.point)
        if distance and not app.Routes.requiresApproach(position, stop.point, snapshot) then
            local explicit = state.prefs.goal == "quests" or state.pinned == occurrence.key
            if explicit or distance <= app.Routes.serviceRange then
                location = { name = stop.itemTarget or stop.name, point = stop.point }
                if not explicit then localRange = app.Routes.serviceRange end
            elseif ready or progressReason or stop.lastObjective or stop.itemTarget then
                -- A distant listing can trigger a fresh evaluation, never a route.
                rangePoint = stop.point
            end
        end
    end
    if stop and stop.lastObjective and stop.point and location and location.point == stop.point
        and phase == "objectives" and quest.ordinaryFrequency and quest.trivial == false and not quest.dungeonTag
        and not progressReason then
        progressReason = "Only one objective remains on this quest."
        detail = progressReason
    elseif stop and stop.nearest and location and location.point == stop.point and not progressReason then
        detail = "This is the nearest mapped objective left for this quest in your zone."
    end
    local missingDestination = not conflict and not location
        and (phase == "turnIn" or (phase == "objectives" and not (quest.tradeFollowUp or journey)))
    if missingDestination and ordinary and solo and quest.mapMarker and snapshot.questCoverage == "visible log"
        and not (state.finish or (state.pinned and state.pinned ~= occurrence.key) or state.prefs.goal or (state.flight and
            (state.flight.reservation or state.flight.pending or (state.flight.spent or 0) > 0))) then
        return {
            key = occurrence.key, quest = quest.id, goal = "quests", title = quest.title, destination = quest.title,
            phase = "verify", label = "Check quest marker", travelLabel = "Follow quest marker",
            priority = 0, fallback = true, mapMarker = quest.mapMarker, localRange = app.Routes.serviceRange,
            needsQuestBenefit = not (ready or progressReason),
            reason = (progressReason or detail) .. " The game shows a nearby marker for this quest. The final destination and completion time are unknown.",
        }
    end
    local missingAttunementDestination = not conflict and entry and entry.chain.rewardItem ~= nil
        and (phase == "turnIn" or phase == "objectives")
        and not (location and (location.point or location.inDungeon or location.npcApproach))
    if missingDestination then
        label = journey and "Check turn-in" or "Check quest log"
    end
    if missingDestination or missingAttunementDestination then
        detail = detail .. " A usable destination is unavailable."
    end
    local pvpObjective
    if journey and not conflict then
        detail = detail .. " " .. journeyBenefit
        local objective = quest.pvpObjective
        local nativeText = objective and objective.text
        pvpObjective = {
            title = journey.battlemasters and journey.battlemasters.name or (journey.outdoor and journey.outdoor.name)
                or (journey.duels and "Duels" or "Quest objective"),
            icon = journey.icon or (journey.duels and app.Pack.pvpJourney.duelIcon) or nil,
            art = journey.art,
            text = nativeText or (journeyStages[quest.id] and journeyStages[quest.id].objective),
            nativeText = nativeText ~= nil,
            count = objective and objective.count,
            total = objective and objective.total,
        }
    end
    if authored.tip and not conflict then detail = detail .. " " .. authored.tip end
    if group and snapshot.groupRole and (phase == "prepare" or phase == "objectives") then
        detail = detail .. " Your planned role is " .. snapshot.groupRole .. "."
    end
    local weeklyCheck = weeklyQuest and phase == "verify" and not costCheck
    local fallback = weeklyCheck or costCheck ~= nil or (journeyReturn and not ready)
    local questAction = phase == "objectives" or phase == "turnIn"
    local ordinaryCheck = solo and quest.ordinaryFrequency and not entry and not costCheck and not conversation
        and (not ready or quest.requiredMoney == 0)
        and (phase == "verify" or phase == "completeObjectives" or (questAction and not (location and location.point)))
    local groupCheck = group and phase == "prepare" and not groupReady
    local evidence = "Client quest log"
    if followingMatch and not conflict then
        evidence = "Client quest log and active battleground"
    elseif journey and label == "Review battleground" then
        evidence = "Client quest log and current PvP eligibility"
    elseif location and location.inDungeon then
        evidence = "Client quest log and current party instance"
    elseif location and (location.reviewed or location.road) then
        evidence = "Client quest log and reviewed Forever route"
    end
    local queueReview = journey and label == "Review battleground" and not conflict
    local arenaApproach = journey and journey.outdoor and phase == "objectives" and location and location.point
    local arenaDistance = arenaApproach and app.Routes.distance(E.value(snapshot, "position"), location.point)
    local arenaTravel = arenaApproach and (not arenaDistance or arenaDistance > app.Routes.arrivalRange)
    local nextStage = journey and not conflict and nextJourney[quest.id]
    if nextStage and app.Forever.characterQuestCompletion(nextStage.quest, false) == true then nextStage = nil end
    local step = {
        key = occurrence.key, quest = quest.id, goal = journey and "pvp" or (weeklyQuest and "dungeons" or "quests"),
        title = quest.title, content = wardens and "pve" or nil,
        destination = location and location.name or (label == "Check PvP queue" and pvpObjective and pvpObjective.title) or nil,
        point = location and location.point,
        npcApproach = not conflict and location and location.npcApproach,
        road = location and location.road, travelLabel = location and location.travelLabel, collectionItem = collectionItem,
        item = location and location.item, itemName = location and location.itemName,
        attunement = location and location.attunement,
        label = label, priority = priority + (location and 1 or 0), reason = detail,
        evidence = evidence, phase = phase, manual = not conflict and not fallback and not conversation, conflict = conflict,
        conversationHandIn = conversation,
        flightIntent = not (weeklyCheck or conversation) and occurrence.key or nil, fallback = fallback, costs = costs,
        weekly = quest.weeklyWindow, oneTimeQuest = quest.ordinaryFrequency,
        weeklyAutoItem = quest.weeklyAutoItem,
        weeklyPending = weeklyCheck and not location,
        timingKind = not (journey or weeklyQuest or group) and (quest.calendar and quest.calendar.kind
            or (quest.ordinaryFrequency and entry and entry.chain.rewardItem and "attunement")) or nil,
        readyForTiming = app.Timing.questReady(quest) and phase == "turnIn" and not conflict,
        timingObjective = not (conflict or fallback or group) and phase == "objectives" and location
            and location.questWaypoint and quest.timingObjective or nil,
        pvpJourney = journey ~= nil, pvpObjective = pvpObjective, inBattleground = followingMatch and not conflict,
        inQueue = location and location.inQueue and not conflict,
        journeyReturn = journeyReturn and not conflict,
        battlemasterTravel = location and location.battlemasterTravel,
        journeyStage = not conflict and journeyStages[quest.id] or nil,
        journeyRewards = not conflict and quest.journeyRewards or nil,
        journeyFee = not conflict and journeyReturn and ready and quest.requiredMoney or nil,
        nextStage = nextStage,
        handInPlace = not conflict and journeyReturn
            and (journeyGiver.name .. " in " .. journeyGiver.site .. ", Tanaris") or nil,
        questBattleground = journey and journey.map and not conflict and phase == "objectives"
            and location and location.point and not quest.pvpObjective.complete and journey.id or nil,
        battleground = queueReview and journey.id or nil,
        battlegroundMap = followingMatch and not conflict and journey.map or nil,
        entranceTarget = location and location.entranceTarget,
        tradeFollowUp = quest.tradeFollowUp,
        dungeonQuest = weeklyQuest ~= nil or quest.dungeonTag or authored.group == "dungeon",
        dungeonVisit = location and location.dungeonVisit,
        inDungeon = location and location.inDungeon,
        sessionWork = queueReview and "match" or arenaTravel and "arena"
            or group and not (location and location.inDungeon) and (phase == "prepare" or phase == "objectives")
            and (dungeon and "dungeon" or "group") or nil,
        shareable = quest.shareable and not conflict,
        questWaypoint = location and location.questWaypoint,
        questMapPin = location and location.mapPin,
        soloQuest = not journey and solo and questAction,
        ordinaryObjective = solo and phase == "objectives" and quest.ordinaryFrequency and quest.trivial == false
            and quest.requiredMoney == 0 and location and location.questWaypoint
            and not (entry or journey or weeklyQuest or fallback or conflict) or nil,
        questCheck = not journey and not conflict and (ordinaryCheck or groupCheck),
        ordinaryCheck = ordinaryCheck and not conflict,
        unresolvedQuest = not conflict and (label == "Check quest log"
            or (ordinary and phase == "completeObjectives")),
        needsQuestBenefit = ordinary and solo and phase == "objectives" and not (progressReason or collectionItem or groupReady),
        unconfirmedQuestItems = unconfirmedQuestItems and not conflict,
        pendingQuestCost = costCheck ~= nil and not journeyReturn,
        databaseStop = stop and (questAction or costCheck) and stop or nil,
        rangePoint = rangePoint, localRange = localRange,
        ordinaryQuest = ordinary and not (quest.tradeFollowUp or quest.dungeonTag) and (quest.ordinaryFrequency or stop ~= nil),
        chargeReason = costCheck, chargeState = chargeState, chargeRead = quest.chargeRead,
        missingOrdinaryDestination = missingDestination and ordinary,
        incompleteHandIn = incompleteWaypoint and phase == "turnIn",
        missingAttunementDestination = missingAttunementDestination,
        trivialQuest = quest.trivial == true and not groupReady,
    }
    if questAction then
        app.Gear.decorateQuest(step, quest, snapshot, state.prefs)
        app.Economy.decorateQuest(step, quest, state.prefs)
    end
    if phase == "prepare" or phase == "objectives" then
        requiredItem = firstMissingItem(authored.handInItems, quest.handInCounts)
    end
    if requiredItem and not conflict then
        step.item, step.itemName, step.itemLink = requiredItem, requiredName, nil
        if authored.objectiveSupplies and requiredItem == authored.objectiveSupplies.container then
            step.bagAction = requiredItem
        end
    end
    local trackerItem = quest.trackerItem
    if trackerItem and not step.item and not conflict
        and (phase == "objectives" or phase == "completeObjectives" or phase == "turnIn") then
        step.item, step.itemLink, step.itemTexture = trackerItem.id, trackerItem.link, trackerItem.texture
        step.reason = step.reason .. " The quest tracker shows this item for the current quest."
    end
    if entry and Quests.applies(entry.chain, snapshot) then
        attunementTarget(step, entry.chain)
        if not conflict then step.unlockWait = unlockWait end
    end
    if step.ordinaryObjective and step.shareable and quest.objectiveText and step.goal == "quests"
        and not (step.item or step.travelLabel or step.costs)
        and step.label == "Do quest objectives" then
        step.objectiveText, step.objectiveDone, step.objectiveTotal = quest.objectiveText, quest.objectiveDone, quest.objectiveTotal
    end
    if step.databaseStop then
        local note = stop.multiple and "Several possible sources near the marker."
            or (ready and "Listed turn-in" or "Possible source") .. "  " .. stop.text .. "."
        if stop.objective then
            note = stop.objective .. "  " .. stop.done .. "/" .. stop.total .. "\n" .. note
        end
        step.reason = note .. "\n" .. step.reason
        if costCheck then step.destination = stop.name end
        step.listedHandIn = ready and quest.requiredMoney == 0
        if stop.objective and step.point and step.questWaypoint and step.goal == "quests"
            and not step.travelLabel and step.label == "Do quest objectives"
            and app.Routes.distance(E.value(snapshot, "position"), step.point) then
            step.destination = stop.itemTarget or stop.name
            step.travelLabel = stop.itemTarget and "Reach item source" or "Reach objective"
            if stop.itemTarget then step.label = "Collect quest items" end
        elseif step.point and step.point == stop.point then
            step.databasePoint = true
            step.listedCoinOnly = ready and quest.listedCoinOnly
            if ready and quest.listedGearKind then
                step.listedReward = { id = quest.id, listedGearKind = quest.listedGearKind,
                    requiredMoney = quest.requiredMoney, money = quest.money }
            end
            step.travelLabel = ready and "Reach turn-in" or (stop.itemTarget and "Reach item source" or "Reach objective")
            if stop.itemTarget and step.label == "Do quest objectives" then step.label = "Collect quest items" end
        end
    end
    return step
end

local function collectionOccurrence(state, id)
    local occurrence = state.accepted[id]
    if occurrence and not occurrence.removed and not occurrence.rewarded
        and not occurrence.calendar and not occurrence.weeklyWindow then return occurrence end
end

function Quests.observeCollection(state, snapshot, context)
    local observed = snapshot.collectionRequirements
    if not observed and not context.questCollections then return end
    local remembered = context.questCollections or {}
    local visible
    if next(remembered) and snapshot.questCoverage == "visible log" then
        visible = {}
        for _, quest in ipairs(snapshot.quests) do visible[quest.id] = visible[quest.id] == nil end
    end
    for id, profile in pairs(remembered) do
        local occurrence = collectionOccurrence(state, id)
        if not occurrence or occurrence.key ~= profile.key or (visible and not visible[id]) then
            remembered[id] = nil
        end
    end
    if observed then
        local occurrence = collectionOccurrence(state, observed.id)
        if occurrence then
            local previous = remembered[observed.id]
            remembered[observed.id] = { key = occurrence.key, items = observed.items,
                -- Hidden terms cannot authorize a hand-in or release the last known material for sale.
                uncertain = not observed.items and previous and (previous.items or previous.uncertain) or nil,
                positiveItemCount = observed.positiveItemCount or (previous and previous.positiveItemCount),
                requiresItems = observed.requiresItems or (previous and previous.requiresItems) }
        end
    end
    context.questCollections = next(remembered) and remembered or nil
end

local function checkHandInStock(step, item, reason)
    step.unconfirmedQuestItems = true
    step.label, step.reason = "Check quest items", reason
    step.phase, step.manual, step.fallback, step.priority = "verify", false, true, 0
    step.point, step.road, step.destination = nil, nil, nil
    step.costs, step.shareable, step.questCheck = nil, nil, true
    if item then step.item, step.itemName, step.itemLink, step.itemTexture = item.id, item.name, item.link, item.texture end
end

function Quests.reserveHandIns(candidates, state, snapshot, remembered)
    -- These are delivery commitments, independent of the two suggested actions.
    -- Do not deduct them from the ledger that funds the hand-ins themselves.
    local needed, uncertain
    local function protect(items)
        needed = needed or {}
        for _, item in ipairs(items) do
            needed[item.id] = (needed[item.id] or 0) + item.quantity
        end
    end
    -- observeCollection retains native terms only for a matching occurrence.
    -- A partial log is not proof of abandonment. Authored chains have their own terms.
    if remembered then
        for _, observed in pairs(remembered) do
            if observed.items then
                protect(observed.items)
            elseif observed.uncertain then
                uncertain = uncertain or {}
                for _, item in ipairs(observed.uncertain) do uncertain[item.id] = true end
            end
        end
    end
    if snapshot.questCoverage == "visible log" then
        for _, quest in ipairs(snapshot.quests) do
            local authored = byID[quest.id]
            if authored and authored.quest.handInItems then protect(authored.quest.handInItems) end
        end
    elseif snapshot.worldReads == "enabled" then
        for id, authored in pairs(byID) do
            local occurrence = authored.quest.handInItems and state.accepted[id]
            if occurrence and not occurrence.removed and not occurrence.rewarded then protect(authored.quest.handInItems) end
        end
    end
    snapshot.questHandInItems, snapshot.uncertainDeliveries = needed, uncertain
    for _, step in ipairs(candidates) do
        if step.needsQuestBenefit and step.point and not state.prefs.goal and not step.item then
            local observed = remembered and remembered[step.quest]
            step.collectionItem = app.Forever.collectionItem(snapshot, step.quest,
                observed and observed.key == step.key and observed, step.databaseStop)
            if step.collectionItem then step.needsQuestBenefit = nil end
        end
        if step.quest and step.phase == "turnIn" and not step.conflict then
            local authored = byID[step.quest]
            local observed = remembered and remembered[step.quest]
            if observed and observed.key ~= step.key then observed = nil end
            local items = authored and authored.quest.handInItems or (observed and observed.items)
            if items then
                local costs, blockedItem, reason = {}, nil, nil
                for _, item in ipairs(items) do
                    local available, resource = app.Forever.handInStock(snapshot, state.prefs, item.id)
                    local previous = step.costs and step.costs[resource]
                    if (previous and previous ~= item.quantity) or not E.integer(available) or available < item.quantity then
                        local name = item.name or app.Forever.name(app.Forever.read(C_Item and C_Item.GetItemNameByID, item.id))
                            or ("item " .. item.id)
                        blockedItem = item
                        reason = "Confirm " .. item.quantity .. " " .. name .. " in your unprotected carried stock for this hand-in."
                        break
                    end
                    costs[resource] = item.quantity
                end
                if blockedItem then
                    checkHandInStock(step, blockedItem, reason)
                else
                    for resource, amount in pairs(step.costs or {}) do costs[resource] = amount end
                    step.costs = costs
                    if step.soloQuest and step.oneTimeQuest and step.questWaypoint and step.point and not costs.cash then
                        step.shareable = true
                    end
                end
            elseif observed and observed.requiresItems then
                -- A temporarily unreadable pane can recover in place. Never
                -- use a later empty pane to release an observed requirement.
                local panel = snapshot.collectionRequirements
                if observed.positiveItemCount or observed.uncertain or not (step.conversationHandIn
                    and panel and panel.id == step.quest and panel.canContinue and panel.requiresItems == false) then
                    checkHandInStock(step, nil, "Check the required items in the current quest dialog.")
                end
            end
        end
    end
end

function Quests.decorateCollection(step, snapshot, remembered)
    local writGoods = step and step.label == "Review writ goods" and app.Writs.byQuest[step.quest]
    if not step or (step.phase ~= "objectives" and not writGoods) or step.conflict or (step.item and not writGoods) or step.attunement
        or step.goal == "gear" or not step.quest or byID[step.quest] then return end
    local observed = remembered and remembered[step.quest]
    local item = step.collectionItem
        or app.Forever.collectionItem(snapshot, step.quest, observed and observed.key == step.key and observed, step.databaseStop)
    if not item then return end
    if writGoods and item.id == writGoods.item then return end
    step.collectionItem = item
    step.item, step.itemName, step.itemLink, step.itemTexture = item.id, item.name, item.link, item.texture
    if item.link then step.evidence = "Client quest log and quest giver" end
    if step.label == "Do quest objectives" then
        step.label = "Collect quest items"
        if step.reason == "This is a solo-eligible quest in your current log." then
            step.reason = "These items are still needed for this objective."
        end
    end
    if not (step.databaseStop and step.databaseStop.objective) then
        step.reason = step.reason .. "\nQuest progress  " .. item.name .. "  " .. item.count .. "/" .. item.required
    end
end

local function roomReason(slots)
    if slots == 0 then return "Your quest log is full. Look for a ready turn-in to make room." end
    return "A free quest log slot could not be confirmed."
end

local function weeklyOffers(candidates, snapshot, state)
    local level = E.value(snapshot, "level")
    if not E.integer(level) or level < weekly.minimumLevel then return end
    local slots = E.value(snapshot, "questSlots")
    local window = snapshot.weeklyWindow
    for id, offer in pairs(snapshot.weeklyOffers or {}) do
        local occurrence = state.accepted[id]
        local rewarded = window and occurrence and occurrence.rewarded and occurrence.weeklyWindow == window
        if not rewarded then
            local label, reason, priority, costs
            if not window or (occurrence and occurrence.weeklyWindow and window < occurrence.weeklyWindow) then
                label, reason, priority = "Check weekly quest", "The current reset window could not be confirmed.", 0
            elseif not slots or slots == 0 then
                label, reason, priority = "Check quest log", roomReason(slots), 0
            else
                label, reason, priority, costs = "Accept quest", "Collect three dungeon items for "
                    .. weekly.giver .. " to earn the " .. weekly.reward.name .. ".", 5,
                    { questSlots = 1 }
            end
            candidates[#candidates + 1] = {
                key = "weekly-offer:" .. id .. ":" .. (window or "unknown"), goal = "dungeons", progressionGoal = "quests",
                title = offer.title, content = "pve", item = weekly.reward.item, itemName = weekly.reward.name,
                label = label, priority = priority, reason = reason, phase = costs and "offer" or "review",
                costs = costs, evidence = "Current quest offer and weekly window", fallback = not costs,
                weeklyPending = label == "Check weekly quest",
                questSpace = slots == 0 and label == "Check quest log",
            }
        end
    end
end

local function weeklyGiverCheck(candidates, snapshot, state)
    local visit, window = snapshot.weeklyGiver, snapshot.weeklyWindow
    if not (visit and visit.point and window) then return end
    if visit.login and (state.pinned or state.finish or (state.flight and state.flight.pending)) then
        snapshot.weeklyPickupState = "commitment"
        return
    end
    local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
    if state.prefs.sessionSeconds and (not remaining or remaining == 0) then return end
    for _, quest in ipairs(weekly.quests) do
        local occurrence = state.accepted[quest.id]
        if occurrence and occurrence.weeklyWindow == window and occurrence.rewarded then
            if visit.login then snapshot.weeklyPickupState = "rewarded" end
            return
        end
    end
    candidates[#candidates + 1] = {
        key = "weekly-giver:" .. window, goal = "dungeons", progressionGoal = "quests", content = "pve",
        title = "In Demand", destination = visit.destination or weekly.giver, item = weekly.reward.item, itemName = weekly.reward.name,
        label = visit.login and (visit.via and "Talk to master" or visit.label == "Reach Ratchet docks" and "Board the boat" or "Talk to Pix")
            or "Check weekly offer", travelLabel = visit.label or "Find Pix Xizzix", point = visit.point,
        weeklyCompass = visit.compass, weeklyLogin = visit.login, flightIntent = visit.login and ("weekly-giver:" .. window),
        localRange = not visit.login and Quests.pickupRange or nil, priority = 1, phase = "verify",
        fallback = true, weeklyPickup = true, partyPickup = visit.party, flightLanding = visit.via,
        crossingMode = visit.crossing and "Boat", crossingTarget = visit.crossing,
        reason = (visit.via and ("Look for a flight to " .. visit.via .. ". ") or "")
            .. (visit.compass and "Straight-line direction only. " or "")
            .. "Check the current In Demand offer with " .. weekly.giver .. " in " .. weekly.destination
            .. ". The weekly rewards the " .. weekly.reward.name .. " for collecting three dungeon items.",
        evidence = "Current weekly window and reviewed Forever quest giver",
    }
end

local weeklyWait = {
    ["full log"] = {"Quest log full", "In Demand needs one free quest slot. The route to Pix Xizzix will resume when space opens."},
    ["partial log"] = {"Weekly log incomplete", "The game has not shown the full quest log yet. WhatNow will recheck In Demand automatically."},
    capacity = {"Quest space unknown", "The game has not confirmed space for In Demand yet."},
    reset = {"Weekly reset pending", "The current weekly reset is unclear. WhatNow will recheck before sending you to Pix Xizzix."},
    ["active flag"] = {"Weekly already active", "The game reports In Demand is active. Waiting for its objectives in the quest log."},
    accepted = {"Weekly in log", "In Demand is in your log. WhatNow will recheck its objectives and the current group before suggesting the next step."},
    group = {"Weekly pickup pending", "The weekly route needs a confirmed solo player or an outdoor dungeon party."},
    ["no offer"] = {"Weekly unavailable", "Pix Xizzix had no In Demand quest for you this week."},
    map = {"Weekly route pending", "The game has not supplied a direction to Pix Xizzix in Booty Bay from here. WhatNow will recheck as your location updates."},
}

function Quests.describeWeeklyWait(plan, snapshot, state, context)
    local idle = plan.status
    local post = context and context.dailyPost
    if context then
        -- Retain agreement only. The next safe snapshot still has to prove
        -- the weekly, daily, party and route before publishing any direction.
        context.dailyPost = app.DailyReals.interruptedPost(snapshot, state, post)
    end
    if post and post.agreement and snapshot.weeklyParty then
        return app.DailyReals.inside(plan, snapshot, state, context, post)
    end
    if idle and (idle.label == "No verified task" or idle.deferredCharge or (post and idle.groupIdle))
        and not plan.current and state and not state.prefs.goal
        and not state.pinned and not state.finish and not snapshot.questDialogue then
        local done = snapshot.weeklyPickupState == "completion flag" or snapshot.weeklyPickupState == "rewarded"
        if not done and not snapshot.weeklyPickupState and snapshot.weeklyWindow then
            for _, row in ipairs(weekly.quests) do
                local saved = state.accepted[row.id]
                if saved and saved.rewarded and saved.weeklyWindow == snapshot.weeklyWindow then done = true break end
            end
        end
        if done then
            if idle.deferredCharge and not idle.groupIdle then
                idle.label, idle.title, idle.skippedQuest = "No verified task", nil, "quest charge"
                idle.reason = "Auto will retry the deferred hand-in when the quest or your money changes."
            end
            return app.DailyReals.afterWeekly(plan, snapshot, state, context, post)
        end
    end
    local wait = weeklyWait[snapshot.weeklyPickupState]
    if not wait or plan.current or not idle or idle.label ~= "No verified task" or not state
        or (snapshot.weeklyPickupState == "accepted" and idle.skippedQuest ~= "quest charge")
        or state.pinned or state.finish or state.prefs.goal or snapshot.questDialogue then return end
    idle.label, idle.reason, idle.weeklyWait = wait[1], wait[2], true
end

-- A quest pin identifies the next marker, not the exact boss position.
-- Keep the indoor approach out of flight planning and reward recognition.
local function weeklyInside(step, quest, party)
    local target, where = quest.weeklyTarget, quest.location
    local item = app.Forever.name(app.Forever.read(C_Item and C_Item.GetItemNameByID, target.item))
    step.reason = (item or "Weekly item") .. " from " .. target.boss .. " in " .. target.dungeon
        .. " counts toward the " .. weekly.reward.name .. ".\n" .. step.reason
    if not (where and where.questWaypoint and where.point and party) then return end
    for _, other in ipairs(weeklyDungeon[quest.id].targets) do
        if other.map == target.map and other.item ~= target.item and quest.weeklyObjectives[other.item] ~= true then return end
    end
    local position = app.Forever.dungeonPosition(party.map, party.dungeon, where.waypointMap)
    if not app.Routes.distance(position, where.point) then return end
    step.indoor = { instance = party.map, listing = party.dungeon, position = position }
    step.travelLabel = "Follow quest marker"
    app.Routes.localGuidance(step, position, where.point)
    if step.direction then step.destination = where.name end
end

-- Party membership alone says nothing about which dungeon the party agreed to.
-- Use the existing confirmation path and leave timed runs in the planner.
function Quests.describeWeeklyParty(plan, snapshot, state)
    if not snapshot.weeklyPartyQuest or snapshot.worldReads ~= "enabled" or not state or state.finish
        or (state.prefs.goal and state.prefs.goal ~= "dungeons")
        or state.prefs.paused or state.prefs.content == "pvp" then return end
    local step, cue = plan.current or plan.deferredDungeon, plan.current or plan.status
    if not step or step.quest ~= snapshot.weeklyPartyQuest or not step.weekly or step.weekly ~= snapshot.weeklyWindow
        or step.conflict or step.groupConfirmation == false or step.dungeonBudget
        or (not plan.current and (not cue or cue.label ~= "Check dungeon time")) then return end
    local saved = state.accepted[step.quest]
    if not saved or saved.key ~= step.key or saved.weeklyWindow ~= step.weekly or saved.rewarded or saved.removed then return end
    local remaining, unavailable = app.State.sessionRemaining(state, snapshot.serverTime)
    if unavailable or remaining == 0 then return end
    local target, route, inside, meetingLimit, advantage
    for _, quest in ipairs(snapshot.quests) do
        if quest.id == step.quest and quest.weeklyWindow == step.weekly and quest.ready == false
            and quest.weeklyGuidance and quest.weeklyGuidance.boundary == step.weekly
            and quest.complete == false and quest.weeklyTarget then
            target, route = quest.weeklyTarget, quest.weeklyApproach
            meetingLimit = quest.weeklyGuidance.resetIn
            advantage = quest.weeklyAdvantage
            plan.weeklyOptions = quest.weeklyOptions
            if quest.weeklyInside then inside = quest end
            break
        end
    end
    if not target then return end
    local ready = snapshot.groupQuest == step.quest and snapshot.groupOccurrence == step.key
    if inside then
        if not plan.current or not step.inDungeon or step.item ~= target.item then return end
        if ready then
            if step.phase == "objectives" and not app.Forever.otherWaypoint(state.prefs) then
                weeklyInside(step, inside, snapshot.weeklyParty)
            end
            return
        end
    end
    local access = ready and step.entranceTarget == target.item and step.label == "Check dungeon entry"
    if ready and not access then
        if not plan.current and step.phase == "objectives" then
            cue.label, cue.title, cue.destination = "Party ready", step.title, target.dungeon
            cue.reason = "Your party agreed to " .. target.dungeon .. ". "
                .. (step.dungeonAllowance and "The full trip is unconfirmed." or "The run has no confirmed time for this session.") .. "\n"
                .. target.boss .. "  ·  " .. weekly.reward.name
            if route and not app.Forever.otherWaypoint(state.prefs) then
                return nil, app.Planner.weeklyMeeting(plan, snapshot, remaining, state, route, meetingLimit)
            end
        end
        return
    end
    if step.phase ~= "prepare" or (not access and step.label ~= (inside and "Confirm group" or "Prepare dungeon")) then return end
    local gate = weeklyEntrances[target.dungeon]
    local options = plan.weeklyOptions
    if options and options.blocked then
        cue.label, cue.title, cue.destination = options.blocked, step.title, nil
        cue.reason = options.reason
        return nil, options.recheckAt
    end
    cue.weeklyPartyButton, cue.title, cue.destination = true, step.title, target.dungeon
    cue.label = inside and "Confirm group" or access and "Confirm gate access" or "Confirm party"
    cue.reason = (access and ("Confirm only if your party can open the gate with the " .. gate.name .. ".")
        or ("Confirm only if your party agreed to run " .. target.dungeon .. "."))
        .. "\n" .. target.boss .. "  ·  " .. weekly.reward.name
        .. (advantage and "\n" .. advantage or "")
        .. (remaining and "\nYour session limit still applies." or "")
    local loadout = E.value(snapshot, "loadout") or {}
    return { key = step.key, item = target.item, week = step.weekly, size = E.value(snapshot, "groupSize"),
        proposal = options and options.kind,
        instance = inside and snapshot.weeklyParty.map, listing = inside and snapshot.weeklyParty.dungeon,
        group = loadout.group, config = loadout.config, mode = access and "access" or "ready" },
        options and options.recheckAt
end

-- Listing is preparation only. Keep the timed run deferred and never grant credit.
local weeklyReview = "Your post has no matching dungeon left. Open LFG to review it. WhatNow leaves your choices unchanged."

function Quests.describeWeeklyListing(plan, listing, blocked)
    if not listing or (listing.openOnly and not listing.reviewKey) then return end
    local work = plan.current or plan.deferredDungeon
    local cue = plan.current or plan.status
    if not work or work.quest ~= listing.id or work.weekly ~= listing.week or work.conflict
        or work.phase ~= "prepare" or work.label ~= "Prepare dungeon" or work.dungeonBudget
        or (not plan.current and (not cue or cue.label ~= "Check dungeon time")) then return end
    local outstanding, seen, shared = {}, {}
    local listed, other = {}, {}
    for _, target in ipairs(listing.targets) do
        if listing.counts[target.item] == false then
            if seen[target.dungeonID] then shared = true end
            seen[target.dungeonID] = true
            local line = target.dungeon .. "  ·  " .. target.boss
            outstanding[#outstanding + 1] = line
            if listing.search then
                if listing.search.covered[target.item] then listed[#listed + 1] = line
                else other[#other + 1] = line end
            end
        end
    end
    if #outstanding == 0 then return end
    if blocked then
        cue.title, cue.destination = work.title, weekly.reward.name
        cue.label = blocked == "no match" and "LFG listing unmatched" or "Group Finder unavailable"
        local why = blocked == "no match" and "Your post has no confirmed match for the remaining dungeons."
            or blocked == "locked" and "The game has disabled premade groups for now."
            or "Group Finder is not ready. WhatNow will retry automatically."
        cue.reason = why .. "\nRemaining for the " .. weekly.reward.name .. "\n" .. table.concat(outstanding, "\n")
        return
    end
    cue.weeklyJoin, cue.title, cue.destination = true, work.title, weekly.reward.name
    if listing.reviewKey then
        cue.label, cue.destination = "Review LFG post", listing.target and listing.target.dungeon or weekly.reward.name
        cue.reason = weeklyReview .. "\nRemaining for the " .. weekly.reward.name .. "\n" .. table.concat(outstanding, "\n")
        return
    end
    if listing.search then
        cue.label = "Listed in LFG"
        cue.reason = "Browse LFG searches your posted dungeons for the " .. weekly.reward.name .. ".\n"
            .. table.concat(listed, "\n")
            .. (#other > 0 and ("\nAlso needed outside this search\n" .. table.concat(other, "\n")) or "")
            .. "\nChoose a group in Group Finder. Group search and run times are unknown."
        return
    end
    cue.label = #outstanding == 1 and "1 dungeon left" or (#outstanding .. (shared and " items left" or " dungeons left"))
    cue.reason = "Collect the remaining items for the " .. weekly.reward.name .. ".\n"
        .. table.concat(outstanding, "\n") .. "\nJoin LFG selects matching dungeons. Confirm your role and post in Group Finder."
        .. "\nGroup search and run times are unknown."
end

local weeklySourceWait = {
    ["turn-in"] = "No outstanding drop confirmed. Waiting for the hand-in status.",
    failed = "The game marks this quest as failed. No dungeon credit is confirmed.",
    reset = "Waiting for the weekly reset time.",
    inventory = "Quest objectives and item counts are unavailable.",
    objectives = "The item counts do not yet identify a remaining boss.",
}

function Quests.describeWeeklySource(plan, snapshot, state)
    local source = snapshot.weeklySource
    if not source then return end
    local cue, listing = plan.current or plan.status, snapshot.weeklyListing
    snapshot.weeklySourceState = source.issue or (source.stock and "stock" or "objectives")
    if source.listingOnly then return end
    if source.collected then
        snapshot.weeklySourceState = "collected"
        cue.title, cue.label, cue.destination = source.title, "Weekly item collected", source.collected.dungeon
        cue.reason = "You have the item from " .. source.collected.boss .. ". Your route updates outside the dungeon."
        return
    end
    if source.inside then
        local target = source.inside.weeklyTarget
        snapshot.weeklySourceState = "inside"
        cue.title, cue.label, cue.destination = source.title, "Weekly boss", target.boss
        cue.reason = target.dungeon .. "  ·  " .. weekly.reward.name
        if app.Forever.otherWaypoint(state.prefs) then return end
        cue.reason = ""
        weeklyInside(cue, source.inside, snapshot.weeklyParty)
        if cue.indoor then
            plan.weeklyMeeting, cue.weeklySource = cue, true
            cue.reason = cue.reason .. "The marker is on your current floor."
        else
            cue.reason = cue.reason .. "No unique quest marker on this floor."
        end
        return
    end
    if source.returnPoint then
        snapshot.weeklySourceState = "return"
        cue.title, cue.label, cue.destination = source.title, "Weekly ready", weekly.giver
        cue.reason = "Your weekly is ready at " .. weekly.giver .. " for the " .. weekly.reward.name .. "."
        if app.Forever.otherWaypoint(state.prefs) then return end
        source.destination = weekly.giver
        local recheck = app.Planner.weeklySource(plan, snapshot, state, source, cue)
        if recheck then cue.weeklySource, cue.groupIdle = true, nil end
        return recheck
    end
    if source.issue then
        if source.idle and (source.direct or source.openOnly or cue.skippedQuest == "quest charge") then
            local lines = { weeklySourceWait[source.issue] }
            if listing and listing.openOnly then
                cue.weeklyJoin = true
                lines[#lines + 1] = "Open LFG leaves your dungeon choices unchanged."
            end
            for _, entry in ipairs(source.targets) do lines[#lines + 1] = entry.dungeon .. "  ·  " .. entry.boss end
            cue.title, cue.reason = source.title, table.concat(lines, "\n")
            cue.label = source.issue == "failed" and "Weekly failed" or "Weekly items pending"
            if cue.weeklyJoin then
                cue.destination = source.issue == "failed" and "Weekly failed" or source.title
                cue.label = "Open LFG"
            end
        end
        return
    end
    if listing and listing.search then
        for _, entry in ipairs(source.targets) do
            if listing.search.covered[entry.item] then
                source.target, source.advantage = app.Planner.weeklyTarget(snapshot, source.targets,
                    source.counts, entry, source.remaining, source.resetIn, listing.search.covered)
                break
            end
        end
    end
    local target = source.target
    if source.idle then
        cue.label = listing and (listing.reviewKey and "Review LFG post" or listing.search and "Browse LFG" or "Join LFG")
            or "Dungeon objective"
        cue.weeklyJoin = listing and true or nil
        cue.reason = listing and (listing.reviewKey and weeklyReview or listing.search and "Browse groups for your posted dungeons."
            or "Join LFG selects matching dungeons. Choose your role and post in Group Finder.")
            or (source.solo and "No matching Group Finder shortcut is available." or "Your party has not confirmed this run.")
        cue.reason = cue.reason .. "\nGroup search and run times are unknown."
    end
    cue.title, cue.destination = source.title, target.dungeon
    local why = (source.stock and "Missing item" or "Quest item") .. " from " .. target.boss .. " in "
        .. target.dungeon .. " for the " .. weekly.reward.name .. "."
    if source.advantage then why = why .. "\n" .. source.advantage end
    local gate = weeklyEntrances[target.dungeon]
    local recheck
    if not app.Forever.otherWaypoint(state.prefs) then
        recheck = app.Planner.weeklySource(plan, snapshot, state, source, cue)
    end
    cue.reason = why .. (gate and "\nGate access requires " .. gate.name .. "." or "") .. "\n" .. cue.reason
    if recheck then
        cue.weeklySource, cue.groupIdle = true, nil
        if cue.bearing then cue.weeklyJoin = nil end
    elseif source.idle and not listing then
        cue.reason = cue.reason .. "\nNo confirmed direction within the current window."
    end
    return recheck
end

local function pickupKey(id)
    return "quest-offer:" .. id
end

local function rewardedOccurrence(state, id, period)
    local occurrence = state.accepted[id]
    return occurrence and occurrence.rewarded and app.QuestCalendar.matches(occurrence, period)
end

local function offerWindow(period, observedAt)
    if period and E.integer(period.resetIn) and period.boundary and E.finite(observedAt) then
        return observedAt + period.resetIn - app.QuestCalendar.dailyClockMargin
    end
    return period and period.recheckAt
end

local function ordinaryPickups(candidates, snapshot, state)
    local focus = state.prefs.goal
    if focus and focus ~= "quests" and focus ~= "legacy" then return end
    local legacyQuests
    if focus == "legacy" then
        if not snapshot.legacy then return end
        legacyQuests = snapshot.legacy.quests
    end
    local slots = E.value(snapshot, "questSlots")
    local hasSpace = E.integer(slots) and slots > 0
    local day = snapshot.dailyWindow
    local knownDay = day and E.integer(day.resetIn) and day.boundary
    local week = snapshot.weeklyOfferWindow
    local knownWeek = week and E.integer(week.resetIn) and week.boundary
    local dailyRecheck = offerWindow(day, snapshot.observedAt)
    local weeklyRecheck = offerWindow(week, snapshot.observedAt)
    local limited = state.prefs.sessionSeconds ~= nil
    local remaining = limited and app.State.sessionRemaining(state, snapshot.serverTime)
    local hasTime = not limited or (remaining and remaining > 0)
    for id, offer in pairs(snapshot.ordinaryOffers or {}) do
        local cadence = offer.weekly and "weekly" or offer.daily and "daily"
        local period = offer.weekly and week or (offer.daily and day)
        local known = (offer.weekly and knownWeek) or (offer.daily and knownDay)
        if not (cadence and rewardedOccurrence(state, id, period)) then
            local label, reason = "Review quest offer", "The open quest pane offers this quest. Check the requirements there."
            local pickupAvailable = hasSpace and (not cadence or (known and hasTime))
            local ready = pickupAvailable and offer.ready
            if not hasSpace then
                label = "Check quest space"
                reason = roomReason(slots)
            elseif ready then
                label = cadence and ("Accept " .. cadence .. " quest") or "Accept quest"
                reason = "The current quest details show an available acceptance and your log has space."
            elseif cadence then
                label = "Review " .. cadence .. " quest"
                if not known then
                    reason = "The current " .. cadence .. " reset window is unavailable."
                elseif not hasTime then
                    reason = "Check your remaining play time before starting this quest."
                end
            end
            if cadence and known and hasSpace then
                reason = reason .. " The game confirms the current " .. cadence .. " window."
            end
            local journey = pvpJourney[id]
            if journey then
                if hasSpace then label = ready and "Accept PvP quest" or "Review PvP quest" end
                reason = reason .. " " .. journeyBenefit
            end
            candidates[#candidates + 1] = {
                key = pickupKey(id), quest = id, goal = journey and "pvp" or "quests", title = offer.title,
                label = label, destination = offer.giver or "Quest offer",
                priority = pickupAvailable and (journey and 4 or ordinaryPickupPriority) or 0,
                phase = ready and "pickup" or "verify", fallback = true, costs = ready and { questSlots = 1 } or nil,
                reason = reason, evidence = "Current native quest pane", ordinaryPickup = pickupAvailable, journeyStage = journeyStages[id],
                timingKind = not journey and cadence or nil, timingOffer = cadence ~= nil,
                timingResetIn = known and period.resetIn or nil,
                questSpace = slots == 0,
                journeyRewards = offer.journeyRewards,
                questRecheckAt = (offer.weekly and weeklyRecheck) or (offer.daily and dailyRecheck) or nil,
            }
        end
    end
    if snapshot.questDialogue then return end
    local best, quest, pinned
    for id, start in pairs(snapshot.ordinaryStarts or {}) do
        local key = pickupKey(id)
        local isPinned = state.pinned == key
        local content = pvpJourney[id] and "pvp" or "pve"
        local preference = state.prefs.content
        if (hasSpace or isPinned) and (not legacyQuests or legacyQuests[id])
            and (not preference or preference == "both" or preference == content)
            and (not start.daily or (knownDay and hasTime and not rewardedOccurrence(state, id, day)))
            and not state.later[key] and (isPinned or (not pinned and
            (not best or start.distance < best.distance or (start.distance == best.distance and id < quest)))) then
            best, quest, pinned = start, id, isPinned
        end
    end
    if best then
        local journey = pvpJourney[quest]
        if not hasSpace then
            candidates[#candidates + 1] = {
                key = pickupKey(quest), quest = quest, goal = journey and "pvp" or "quests", title = best.title,
                label = "Check quest space", reason = roomReason(slots), evidence = "Current matching quest start marker and quest log",
                priority = 0, phase = "verify", fallback = true, questSpace = slots == 0,
                questRecheckAt = best.daily and dailyRecheck or nil,
            }
            return
        end
        local label = journey and "Check PvP giver" or best.daily and "Check daily giver"
        local reason = "Follow the local map bearing to the quest start and check the offer with the quest giver."
        if journey then reason = reason .. " " .. journeyBenefit end
        if best.daily then reason = reason .. " Time to finish this daily quest is unknown." end
        candidates[#candidates + 1] = {
            key = pickupKey(quest), quest = quest, goal = journey and "pvp" or "quests", title = best.title,
            label = label or "Check quest giver", travelLabel = label or nil,
            destination = best.name, point = best.point, localRange = Quests.pickupRange,
            priority = journey and 4 or ordinaryPickupPriority, phase = "verify", fallback = true, ordinaryPickup = true,
            reason = reason, evidence = "Current matching quest start marker", journeyStage = journeyStages[quest],
            dailyPickup = best.daily, questRecheckAt = best.daily and dailyRecheck or nil,
        }
    end
end

local function journeyFlightIntent(snapshot, quest)
    local mode = E.value(snapshot, "gameMode")
    if E.integer(snapshot.build) and E.integer(mode) then
        return "pvp-journey:" .. snapshot.build .. ":" .. mode .. ":" .. quest
    end
end

local function journeyGiverCheck(candidates, snapshot, state, home)
    local visit = snapshot.pvpJourneyGiver
    if not visit or not visit.unfinished
        or (state.prefs.sessionSeconds and visit.distance and visit.distance > Quests.pickupRange) then return end
    for id in pairs(snapshot.ordinaryStarts or {}) do
        if pvpJourney[id] then return end
    end
    local firstUnfinished, lastCompleted
    for _, id in ipairs(app.Pack.pvpJourney.quests) do
        local occurrence = state.accepted[id]
        local receipt = occurrence and occurrence.rewarded and state.progress[occurrence.key]
        if visit.completed[id] or (journeyGiverQuests[id] and receipt and receipt.client) then
            lastCompleted = id
        elseif visit.unfinished[id] and not (occurrence and occurrence.rewarded) then
            firstUnfinished = firstUnfinished or id
        end
    end
    local stage = nextJourney[lastCompleted]
    local occurrence = stage and state.accepted[stage.quest]
    if stage and (not visit.unfinished[stage.quest] or (occurrence and occurrence.rewarded)) then stage = nil end
    local id = stage and stage.quest or firstUnfinished
    if not id then return end

    local step = {
        key = "pvp-journey-giver:" .. journeyGiver.id, goal = "pvp", content = "pvp",
        title = stage and stage.title or "Field of Honor", quest = stage and stage.quest,
        label = stage and "Check next quest" or "Check PvP quests", travelLabel = "Find Wizzik", destination = journeyGiver.name,
        point = visit.point, priority = stage and 3 or 2, phase = "verify", fallback = true,
        journeyCheck = stage ~= nil, journeyStage = stage,
        reason = stage and "Your Field of Honor history points to this stage. In Gadgetzan, check whether Wizzik offers it."
            or ("Check the current Field of Honor offers with " .. journeyGiver.name .. " in " .. journeyGiver.site
                .. ". " .. journeyBenefit),
        evidence = "Personal quest history and reviewed Forever quest giver",
    }
    if not visit.distance then
        if app.State.isPaused(state) or (state.pinned and state.pinned ~= step.key) then return end
        step.flightIntent = journeyFlightIntent(snapshot, id)
        if not step.flightIntent or (state.progress[step.flightIntent] or {}).client then return end
        step.giverFlightNode = journeyGiver.flightNodes[E.value(snapshot, "faction")]
        if snapshot.taxiOpen then app.Forever.captureFlightApproach(snapshot, step.point) end
        if not app.Routes.canReachGiver(state, snapshot, step, home) then return end
    end
    candidates[#candidates + 1] = step
end

local function mailOffers(candidates, snapshot)
    for id, offer in pairs(snapshot.offers or {}) do
        local entry = byID[id]
        local chain = entry.chain
        if not chain.rewardItem and not chain.reputation and snapshot.completedQuests[id] == false
            and snapshot.activeChainQuests[id] == false then
            local previous = chain.stages[entry.stage - 1]
            local prerequisite = not previous or snapshot.completedQuests[previous.quests[1].id] == true
            local slots = E.value(snapshot, "questSlots")
            local room = slots and slots > 0
            local ready = prerequisite and room
            local reason = "The game is offering the next supported quest in the mail chain."
            if not prerequisite then
                reason = "Confirm the preceding quest in the mail chain before taking this offer."
            elseif not room then
                reason = roomReason(slots)
            end
            candidates[#candidates + 1] = {
                key = "offer:" .. id, title = offer.title, goal = "quests",
                label = ready and "Accept quest" or "Check quest log", priority = ready and 5 or 0,
                reason = reason, evidence = "Current quest offer and character history",
                phase = ready and "offer" or "verify",
                costs = ready and { questSlots = 1 } or nil, flightIntent = ready and ("offer:" .. id) or nil,
                questSpace = prerequisite and slots == 0,
            }
        end
    end
end

local function stageComplete(stage, history)
    local decisive = stage.any == true
    local unknown = false
    for _, quest in ipairs(stage.quests) do
        local completed = history[quest.id]
        if completed == decisive then return decisive end
        if completed == nil then unknown = true end
    end
    if not unknown then return not decisive end
end

local function qualifyAttunementStage(state, snapshot, chain, quest, step, offer)
    if not state.prefs.sessionSeconds or not chain.rewardItem or quest.group or quest.startItem or quest.objectiveSupplies then return end
    local live = step.phase == "offer" and offer and offer.ready == true
    if not (live or step.measurePickupApproach) then return end
    if quest.handInItems then
        if quest.objectives or not quest.pickup or quest.pickup ~= quest.handIn then return end
        local costs = { questSlots = 1 }
        for _, item in ipairs(quest.handInItems) do
            local available, resource = app.Forever.handInStock(snapshot, state.prefs, item.id)
            local needed = (costs[resource] or 0) + item.quantity
            if not available or available < needed then return end
            costs[resource] = needed
        end
        step.costs = costs
        step.readyAttunementOffer = live or nil
    end
    step.timingKind, step.timingOffer, step.attunementStage = "attunement", true, true
end

local function nextPickup(chain, quest, state, snapshot, currentFollowUp)
    local id, offer = quest.id, snapshot.offers[quest.id]
    local wardens = chain == Watchers.chain
    if currentFollowUp then offer = currentFollowUp.offer end
    local step = {
        key = "pickup:" .. id, quest = id, title = offer and offer.title or snapshot.chainTitles[id] or quest.title or chain.title,
        goal = chainGoal(chain), content = wardens and "pve" or nil, label = "Check quest pickup", priority = 1,
        reason = "Your quest history points to this stage. Check whether the quest giver offers it when you arrive.",
        evidence = "Character quest history and Forever quest requirements", phase = "pickup",
    }
    local slots = E.value(snapshot, "questSlots")
    local level = E.value(snapshot, "level")
    local count = quest.startItem and snapshot.chainItems[quest.startItem]
    if level < (quest.minimumLevel or chain.minimumLevel) then
        step.label, step.priority = "Gain levels", 0
        step.reason = "This step requires level " .. (quest.minimumLevel or chain.minimumLevel) .. "."
    elseif chain.reputation and quest.startItem and not (count and count > 0) then
        step.label, step.priority = "Check shipping label", 0
        step.reason = "Check your bags for the Shipping Label while working with your first stocked Waylaid Crate."
    elseif not slots or slots == 0 then
        step.label, step.priority, step.phase = "Check quest log", 0, "verify"
        step.reason = roomReason(slots)
        step.questSpace = slots == 0
    elseif offer and quest.group == "escort" and snapshot.groupQuest ~= id then
        step.label, step.priority, step.destination = "Prepare dungeon", 3, quest.objectives
        step.reason = "The escort is offered. Confirm that your current group is ready before starting it."
        if snapshot.groupRole then step.reason = step.reason .. " Your planned role is " .. snapshot.groupRole .. "." end
    elseif chain.rewardItem and offer and offer.ready ~= true then
        step.label, step.phase, step.priority, step.fallback = "Review quest offer", "review", 3, true
        step.reason = "The open quest pane offers this quest. Check the requirements there."
    elseif offer then
        step.label, step.priority, step.phase = "Accept quest", 5, "offer"
        step.reason, step.evidence = "The game is offering this required quest.", "Current quest offer and character history"
        step.costs = { questSlots = 1 }
        if not currentFollowUp then step.flightIntent = chainIntent(chain) end
    elseif count and count > 0 then
        step.label, step.destination, step.priority = wardens and "Read gemstone quest" or "Read quest item", quest.startName, 3
        step.item, step.itemName = quest.startItem, quest.startName
        step.reason = "You are carrying the item that opens this quest. Inspect it to see the offer."
        step.evidence = "Carried item and verified quest start"
        step.flightIntent = chainIntent(chain)
    else
        local marker = snapshot.questStarts[id]
        if chain.camp then
            step.destination, step.travelLabel = quest.pickup, wardens and "Reach Watchers camp" or "Reach trade camp"
            local camp = wardens and Watchers.campPoint()
            local distance = marker and camp and app.Routes.distance(marker.point, camp)
            if camp and quest.pickup == chain.camp.name and not quest.startItem
                and (marker == nil or (distance and distance <= app.Routes.arrivalRange)) then
                step.point, step.priority, step.measurePickupApproach = camp, 2, true
                step.evidence = "Character quest history and reviewed Watchers camp"
            elseif marker and marker.point.map == chain.camp.map then
                step.point, step.priority = marker.point, 2
            elseif not marker and wardens then
                step.point, step.priority = camp, 2
                step.evidence = "Character quest history and reviewed Watchers camp"
            elseif not marker and snapshot.tradeCamp then
                step.point = snapshot.tradeCamp
                step.evidence = "Character quest history and reviewed Forever trade camp"
            end
            if step.point then step.flightIntent = chainIntent(chain) end
        else
            step.destination = marker and marker.name or quest.pickup
            if marker then
                step.point, step.priority, step.flightIntent = marker.point, 2, chainIntent(chain)
                step.measurePickupApproach = chain.rewardItem and quest.pickup ~= nil and not quest.startItem or nil
            end
        end
        if not step.point then
            step.fallback = true
            step.missingAttunementDestination = chain.rewardItem ~= nil
        end
    end
    if quest.tip then step.reason = step.reason .. " " .. quest.tip end
    if (quest.group == "escort" and offer) or (quest.group == "dungeon" and step.point) then
        step.sessionWork = "dungeon"
    end
    qualifyAttunementStage(state, snapshot, chain, quest, step, offer)
    return attunementTarget(step, chain)
end

local function tradeDetails(step, snapshot)
    local remaining, favor = E.value(snapshot, "tradeStanding"), E.value(snapshot, "tradeFavor")
    if remaining then step.reason = step.reason .. "\nNext standing in " .. remaining .. " reputation." end
    if favor then step.reason = step.reason .. "\nCurrent Merchant's Favor is " .. favor .. "." end
    return step
end

local function rewarded(state, id)
    local occurrence = state.accepted[id]
    local receipt = occurrence and state.progress[occurrence.key]
    return occurrence and occurrence.rewarded and receipt and receipt.client
end

local function progressionHistory(chain, state, snapshot)
    local history = {}
    local flags = snapshot.completedQuests or {}
    for _, stage in ipairs(chain.stages) do
        for _, quest in ipairs(stage.quests) do
            if rewarded(state, quest.id) then
                history[quest.id] = true
            else
                history[quest.id] = flags[quest.id]
            end
        end
    end
    return history
end

local function stageProgress(chain, index, history, active, visible, items)
    local stage = chain.stages[index]
    local complete = stageComplete(stage, history)
    if complete ~= true and stage.acceptNextStarter then
        local following = chain.stages[index + 1].quests[1]
        local starter = items[following.startItem]
        -- Reaching the next stage satisfies the prerequisite without a receipt for the introduction.
        if visible[following.id] or active[following.id] == true or history[following.id] == true
            or (starter and starter > 0) then return true, true end
    end
    return complete
end

local function attunementStatus(quest, snapshot, history, live, stageDone, bypassed, ready)
    local id = quest.id
    if history[id] == true then return "Completed" end
    if bypassed then return "Next stage reached" end
    if stageDone then return "Other path complete" end
    if live then
        if live.failed == true then return "Check failed quest" end
        if live.ready == true then return "Ready to turn in" end
        if live.complete == true then return "Objectives complete" end
        return "In progress"
    end
    local active = (snapshot.activeChainQuests or {})[id]
    if active == true then return "In progress" end
    if (snapshot.offers or {})[id] then return "Offered" end
    local level = E.value(snapshot, "level")
    if quest.minimumLevel and E.integer(level) and level < quest.minimumLevel then
        return "Requires level " .. quest.minimumLevel
    end
    if ready == false then return "Requires prior stage" end
    if ready == nil or history[id] == nil or active == nil then return "Unknown" end
    local starter = (snapshot.chainItems or {})[quest.startItem]
    if starter and starter > 0 then return "Starter in bags" end
    return "Pending"
end

local function addAttunementItems(items, required, counts, note)
    for _, item in ipairs(required) do
        items[#items + 1] = { id = item.id, name = item.name, quantity = item.quantity, note = note,
            count = counts and counts[item.id], checked = counts ~= nil }
    end
end

local function attunementItems(quest, live, snapshot)
    if not (quest.startItem or quest.handInItems or quest.objectiveSupplies) then return end
    local items = {}
    if quest.startItem then
        local count = (snapshot.chainItems or {})[quest.startItem]
        items[#items + 1] = { id = quest.startItem, name = quest.startName, note = "Starts this quest",
            count = count, checked = (snapshot.activeChainQuests or {})[quest.id] == false }
    end
    if quest.handInItems then
        addAttunementItems(items, quest.handInItems, live and live.handInCounts, "Required for turn-in")
    end
    local supplies = quest.objectiveSupplies
    if supplies then
        addAttunementItems(items, supplies.items, live and live.supplyCounts, "Used for this quest")
        local container = live and live.supplyContainerCount
        if container and container > 0 then
            items[#items + 1] = { id = supplies.container, name = supplies.name, note = "Contains quest supplies",
                count = container, checked = true }
        end
    end
    return items
end

local function keyTrack(entrance, snapshot)
    local route = entrance.acquisition
    local observed = (snapshot.dungeonKeys or {})[route.id] or {}
    local status = "Check carried key"
    if observed.count then status = observed.count > 0 and "Completed" or "Pending" end
    local encounter = "Check in dungeon"
    if observed.targetDead == true then
        encounter = "Check loot"
    elseif observed.targetDead == false then
        encounter = "Target observed"
    end
    local arrival = "Plan with a group"
    if observed.wing == true then
        arrival = "Wing observed"
    elseif observed.inside then
        arrival = "Check current wing"
    end
    return {
        id = route.id, name = entrance.name, item = entrance.item, itemName = entrance.name,
        summary = status == "Completed" and (entrance.name .. " in your bags.")
            or ("Opens " .. table.concat(entrance.dungeons, " and ") .. "."),
        stages = {
            { steps = {{ title = "Reach " .. route.dungeon,
                status = arrival,
                tip = "Enter from " .. route.area .. ". Plan for level " .. route.recommendedLevel .. " and up." }} },
            { steps = {{ title = "Find " .. route.boss, status = encounter,
                tip = "Speak to " .. route.boss .. " and follow him between stops in " .. route.dungeon .. "." }} },
            { steps = {{ title = "Collect " .. entrance.name, status = status,
                item = entrance.item, itemName = entrance.name,
                tip = route.boss .. " can drop the key. The optional book quest has its own turn-in." }} },
        },
    }
end

local function keyCandidate(entrance, snapshot)
    local route = entrance.acquisition
    local observed = (snapshot.dungeonKeys or {})[route.id]
    if not observed or (observed.count and observed.count > 0) then return end
    local faction, level = E.value(snapshot, "faction"), E.value(snapshot, "level")
    local group = E.value(snapshot, "groupSize")
    local party = E.integer(group) and group >= 2 and group <= 5
    local encounter = "Speak to " .. route.boss .. " and follow him between stops. He can drop the "
        .. entrance.name .. " after the encounter."
    local label, destination = "Reach Dire Maul", route.dungeon
    local reason = "Enter " .. route.dungeon .. " from " .. route.area .. ". " .. encounter
    local inDungeon, sessionWork, dungeonVisit
    if not observed.count then
        label, reason, destination = "Check inventory", "Confirm your current carried key.", entrance.name
    elseif (faction ~= "Alliance" and faction ~= "Horde") or not E.integer(level) then
        label, reason = "Check character", "Confirm your character level and faction first."
    elseif level < route.recommendedLevel then
        label, reason = "Review level", "The covered dungeon route is planned for level " .. route.recommendedLevel .. " and up."
    elseif observed.targetDead == true then
        label, reason, destination = "Check loot", "Your target is the defeated " .. route.boss .. ". Look for the key in the loot.", route.boss
    elseif observed.targetDead == false or observed.wing == true then
        label, destination = "Find boss", route.boss
        if observed.targetDead == false then label = "Check target" end
        if party then
            inDungeon = true
            reason = "You are already inside " .. route.dungeon .. ". " .. encounter .. " Time to finish is unknown."
        else
            sessionWork = "dungeon"
        end
    elseif observed.inside then
        label = "Check dungeon wing"
        reason = "Confirm you are in " .. route.dungeon .. "."
    else
        sessionWork = "dungeon"
        if not party then
            label = "Prepare group"
            reason = "Form a dungeon party. " .. reason
        elseif app.Forever.read(IsInRaid) == false then
            local position = E.value(snapshot, "position")
            local gate = position and app.Forever.instanceEntrance(position, route.map, nil, true)
            dungeonVisit = app.DungeonTiming.target(route.map, route.dungeon, route.dungeonID, route.boss, gate, true)
            if dungeonVisit then label = "Find East entrance" end
        end
    end
    return {
        key = "dungeon-key:" .. route.id, goal = "unlocks", title = entrance.name, priority = 9,
        item = entrance.item, itemName = entrance.name, attunement = route.id,
        unlockDestination = accessDestinations[entrance.item],
        inDungeon = inDungeon, sessionWork = sessionWork, dungeonVisit = dungeonVisit,
        label = label, destination = destination, reason = reason,
        evidence = "Forever key source and current character observations",
    }
end

local function withKeyTiming(track, current)
    if current and current.attunement == track.id and current.dungeonTiming then
        track.timingNote = app.Planner.timingSummary(current.dungeonTiming) .. " From the dungeon gate to the objective and back."
    end
    return track
end

local function forecastDelivery(state, snapshot, items, ledger)
    local costs = {}
    for _, item in ipairs(items) do
        local _, resource = app.Forever.handInStock(snapshot, state.prefs, item.id)
        costs[resource] = (costs[resource] or 0) + item.quantity
    end
    return app.Planner.reserve(snapshot, ledger, costs, 0)
end

local function attunementForecast(state, snapshot, chain, first, history, active, visible)
    local now = snapshot.serverTime
    local position = E.value(snapshot, "position")
    local slots = E.value(snapshot, "questSlots")
    if not first or not E.integer(now) or not position
        or E.value(snapshot, "groupSize") ~= 0 or E.value(snapshot, "unsafe") ~= false
        or stageComplete(chain.stages[#chain.stages], history) == true then return end
    local timing, level = app.Timing, E.value(snapshot, "level")
    local firstID = chain.stages[first].quests[1].id
    local live = visible[firstID]
    local ready = active[firstID] == true and live and (live.readyForTiming or timing.questReady(live))
    local destination
    if ready then
        destination = live.point or (live.location and live.location.point)
        if not destination or snapshot.playerMoving or app.State.isPaused(state) or state.finish then return end
    else
        local offer = (snapshot.offers or {})[firstID]
        if not offer or offer.ready ~= true or not E.integer(slots) or slots == 0 then return end
    end
    local forecast = { quests = 0, mean = 0, minimum = 0, maximum = 0, allowance = 0, fromReady = ready }
    local priorQuest, materials = nil, {}
    for index = first, #chain.stages do
        local stage = chain.stages[index]
        local quest = stage.quests[1]
        local id = quest.id
        local currentReady = index == first and ready
        if stage.any or #stage.quests ~= 1 or quest.group or quest.objectiveSupplies
            or (quest.minimumLevel and quest.minimumLevel > level)
            or history[id] ~= false or (not currentReady and (active[id] ~= false or visible[id])) then break end
        if not currentReady and quest.handInItems
            and (quest.objectives or (quest.pickup ~= quest.handIn and not (index == first and quest.startItem))) then
            break
        end
        local startAt = now + forecast.allowance
        local handoff, handoffAllowance
        if priorQuest then
            if Quests.attunementSuccessor(byID[priorQuest]) ~= id then break end
            handoff, position = timing.attunementHandoffEstimate(state, snapshot, chain, priorQuest, id, position)
            handoffAllowance = timing.segmentAllowance(handoff, startAt)
            if not handoffAllowance then break end
            startAt = startAt + handoffAllowance
        end
        local segment = currentReady and "ready" or "accepted"
        local estimate, turnIn = timing.questEstimate(state, snapshot, id, "attunement", position, segment,
            currentReady and destination or nil)
        local allowance = timing.segmentAllowance(estimate, startAt, true)
        if not allowance then break end
        if quest.handInItems and not forecastDelivery(state, snapshot, quest.handInItems, materials) then
            forecast.nextMaterials = true
            break
        end
        forecast.quests = forecast.quests + 1
        local expiresAt = estimate.expiresAt - (startAt - now)
        if handoff then expiresAt = math.min(expiresAt, handoff.expiresAt - forecast.allowance) end
        forecast.expiresAt = math.min(forecast.expiresAt or expiresAt, expiresAt)
        forecast.mean = forecast.mean + estimate.mean + (handoff and handoff.mean or 0)
        forecast.minimum = forecast.minimum + estimate.minimum + (handoff and handoff.minimum or 0)
        forecast.maximum = forecast.maximum + estimate.maximum + (handoff and handoff.maximum or 0)
        forecast.allowance = forecast.allowance + allowance + (handoffAllowance or 0)
        position, priorQuest = turnIn, id
        forecast.complete = index == #chain.stages
    end
    if forecast.quests > 0 then
        local remaining = app.State.sessionRemaining(state, now)
        local recheckIn = math.min(forecast.expiresAt - now, 24 * 60 * 60)
        if forecast.complete and remaining and remaining > forecast.allowance then
            recheckIn = math.min(recheckIn, remaining - forecast.allowance)
        end
        if E.finite(snapshot.observedAt) then forecast.recheckAt = snapshot.observedAt + recheckIn end
        return forecast
    end
end

function Quests.attunements(state, snapshot, current)
    if not snapshot.compatible then return {}, "This client is outside the current pack's coverage." end
    if not state then return {}, "Saved progress is unavailable." end
    local faction, level = E.value(snapshot, "faction"), E.value(snapshot, "level")
    local tracks, visible = {}, {}
    local wardensTrack
    for _, quest in ipairs(snapshot.quests) do visible[quest.id] = quest end
    local active, offers, items = snapshot.activeChainQuests or {}, snapshot.offers or {}, snapshot.chainItems or {}
    local titles = snapshot.chainTitles or {}
    for _, chain in ipairs(app.Pack.questChains) do
        if chain.rewardItem and appliesToFaction(chain, faction) then
            local history = progressionHistory(chain, state, snapshot)
            local track = { id = chain.id, name = chain.title, item = chain.rewardItem,
                itemName = chain.rewardName, stages = {} }
            local carried = items[chain.rewardItem]
            if E.integer(carried) and carried > 0 then
                track.summary = chain.rewardName .. " in your bags."
            elseif not E.integer(level) then
                track.summary = "Check your character level."
            elseif level < chain.minimumLevel then
                track.summary = "Requires level " .. chain.minimumLevel .. "."
            elseif stageComplete(chain.stages[#chain.stages], history) == true then
                track.summary = "Final quest recorded. Check for " .. chain.rewardName .. "."
            elseif not E.integer(carried) then
                track.summary = "Check carried " .. chain.rewardName .. "."
            else
                track.summary = "Earn " .. chain.rewardName .. "."
            end
            local ready = true
            local firstRemaining
            local timingTotal = { quests = 0, workSeconds = 0, unknownQuests = 0, handoffs = 0, handoffSeconds = 0 }
            for index, stage in ipairs(chain.stages) do
                local done, bypassed = stageProgress(chain, index, history, active, visible, items)
                if done ~= true and not firstRemaining then firstRemaining = index end
                local row = { quests = {}, rule = stage.any and "Choose one quest"
                    or (#stage.quests > 1 and "Complete all quests" or nil) }
                if stage.any and done ~= true then timingTotal.unknownQuests = timingTotal.unknownQuests + 1 end
                for _, quest in ipairs(stage.quests) do
                    local id = quest.id
                    local record = visible[id] or offers[id]
                    local timing = app.Timing.questEstimate(state, snapshot, id, "attunement")
                    local currentQuest = current and current.attunement == chain.id and current.quest == id and current
                    local dungeon = currentQuest and currentQuest.dungeonTiming
                    local timingNote = timing and (app.Planner.timingSummary(timing) .. " From acceptance through turn-in.")
                        or (dungeon and (app.Planner.timingSummary(dungeon) .. " From the dungeon gate to the objective and back."))
                    if done ~= true and history[id] ~= true then
                        if not stage.any then
                            if timing and not quest.group and history[id] == false and active[id] == false and not visible[id] then
                                timingTotal.quests = timingTotal.quests + 1
                                timingTotal.workSeconds = timingTotal.workSeconds + timing.mean
                            else
                                timingTotal.unknownQuests = timingTotal.unknownQuests + 1
                            end
                        end
                        timingNote = timingNote or "Stage duration is unconfirmed."
                        local elapsed = currentQuest and app.Planner.questElapsedNote(currentQuest)
                        if elapsed then timingNote = timingNote .. " " .. elapsed end
                        local approach = currentQuest and currentQuest.attunementApproach
                        if approach and E.integer(snapshot.serverTime) and approach.expiresAt > snapshot.serverTime then
                            timingTotal.approachSeconds = approach.maximum
                        end
                    end
                    local previous = index > 1 and chain.stages[index - 1].quests[1]
                    if previous and Quests.attunementSuccessor(byID[previous.id]) == id then
                        local handoff = app.Timing.attunementHandoffEstimate(state, snapshot, chain, previous.id, id)
                        if handoff then
                            timingNote = (timingNote and timingNote .. "\n" or "") .. app.Planner.timingSummary(handoff)
                                .. " From the prior turn-in to accepting this quest."
                            if history[previous.id] == false and history[id] == false and active[id] == false and not visible[id] then
                                timingTotal.handoffs = timingTotal.handoffs + 1
                                timingTotal.handoffSeconds = timingTotal.handoffSeconds + handoff.mean
                            end
                        end
                    end
                    row.quests[#row.quests + 1] = {
                        id = id, title = (record and record.title) or titles[id],
                        status = attunementStatus(quest, snapshot, history, visible[id], done, bypassed, ready),
                        pickup = quest.pickup, objectives = quest.objectives, handIn = quest.handIn,
                        group = quest.group, tip = quest.tip, starter = quest.startName,
                        items = attunementItems(quest, visible[id], snapshot),
                        timingNote = timingNote,
                    }
                end
                if ready ~= false and done ~= true then ready = done end
                track.stages[#track.stages + 1] = row
            end
            if Quests.applies(chain, snapshot) and not (E.integer(carried) and carried > 0) then
                local forecast = current and current.attunement == chain.id and current.attunementForecast
                    or attunementForecast(state, snapshot, chain, firstRemaining, history, active, visible)
                track.timingNote = app.Planner.attunementTimingSummary(timingTotal, forecast,
                    forecast and app.State.sessionRemaining(state, snapshot.serverTime))
                track.timingRecheckAt = forecast and forecast.recheckAt
            end
            if chain == Watchers.chain then wardensTrack = track else tracks[#tracks + 1] = track end
        end
    end
    if faction == "Alliance" or faction == "Horde" then
        for _, entrance in ipairs(weekly.entrances) do
            if entrance.acquisition then tracks[#tracks + 1] = withKeyTiming(keyTrack(entrance, snapshot), current) end
        end
        tracks[#tracks + 1] = withKeyTiming(app.Shadowforge.track(state, snapshot), current)
    end
    if wardensTrack then tracks[#tracks + 1] = wardensTrack end
    return tracks, "Confirm your character's faction to view its attunements."
end

local function tradeFollowUpCandidate(candidates, chain, state, snapshot, visible, focused)
    local quest = chain.followUp
    local followUp = snapshot.tradeFollowUp
    local id = quest.id
    local intent = chainIntent(chain) .. ":follow-up:" .. id
    local receipt = state.progress[intent]
    if (followUp and followUp.completed == true) or rewarded(state, id) or (receipt and receipt.client) then
        app.State.record(state, intent, "client")
        return "complete"
    end
    if not followUp then return end

    local step = visible[id]
    if step and step.tradeFollowUp then
        step.goal = chainGoal(chain)
        step.flightIntent = step.point and intent or nil
        tradeDetails(step, snapshot)
        return "guiding"
    end
    if followUp.offer or (focused and followUp.active == false and followUp.completed == false) then
        step = nextPickup(chain, quest, state, snapshot, followUp)
        step.destination = quest.pickup
        step.flightIntent = step.point and intent or nil
        candidates[#candidates + 1] = tradeDetails(step, snapshot)
        return "guiding"
    end
end

local function progressionCandidates(candidates, chain, state, snapshot, visible)
    local intent = chainIntent(chain)
    local goal = chainGoal(chain)
    local raid = app.Raids.target(state)
    local wardens = chain == Watchers.chain
    if wardens and (state.prefs.content == "pvp" or Quests.keyTarget(state.prefs)) then return end
    if raid and raid.accessItem and raid.accessItem == chain.rewardItem and snapshot.raidInstance ~= raid.map then
        goal = "raids"
    end
    if wardens and raid == app.Pack.raidRelease.raids.barrow then goal = "raids" end
    local gear = snapshot.gearLoot
    if gear and gear.needsAccess and gear.accessItem == chain.rewardItem then goal = "gear" end
    local focused = state.prefs.goal == goal
    local carried = chain.rewardItem and snapshot.chainItems[chain.rewardItem]
    if carried and carried > 0 then
        app.State.record(state, intent, "client")
        return
    end
    local history, active = progressionHistory(chain, state, snapshot), snapshot.activeChainQuests
    local final = chain.stages[#chain.stages].quests[1].id
    if chain.reputation and history[final] == true then app.State.record(state, intent, "client") end
    local prior = state.progress[intent]
    if history[final] == true or (prior and prior.client) then
        local followUp = chain.followUp and tradeFollowUpCandidate(candidates, chain, state, snapshot, visible, focused)
        if followUp == "guiding" then return end
        if focused and chain.rewardItem then
            candidates[#candidates + 1] = attunementTarget({
                key = "item:" .. chain.rewardItem, goal = goal, title = chain.title,
                destination = chain.rewardName, label = "Check inventory", priority = wardens and 4 or 0,
                reason = "Your earlier preparation is recorded. Check that you carry the " .. chain.rewardName .. ".",
                evidence = "Character quest history and current carried item coverage", phase = "verify",
            }, chain)
        elseif focused then
            local checkCamp = chain.followUp and followUp ~= "complete"
            candidates[#candidates + 1] = tradeDetails({
                key = "trade:" .. chain.id, goal = goal, title = chain.title, priority = 0, phase = "verify",
                label = checkCamp and "Check trade camp" or "Review trade standing",
                destination = checkCamp and chain.followUp.pickup or nil,
                reason = checkCamp and ("The introduction is complete. Ask the camp officer about " .. chain.followUp.title .. ".")
                    or "The covered one-time trade quests are complete. Review your current standing before choosing another goal.",
                evidence = "Character quest and faction reads",
            }, snapshot)
        end
        return
    end
    if wardens then
        local first = chain.stages[1].quests[1]
        local count = snapshot.chainItems[first.startItem]
        if history[first.id] == false and active[first.id] == false and not (count and count > 0)
            and not visible[final] and active[final] ~= true then
            if focused and count == 0 then
                local step = Watchers.fragments(state, snapshot, goal)
                if step then candidates[#candidates + 1] = step end
            end
            return
        end
    end
    for index, stage in ipairs(chain.stages) do
        local complete = stageProgress(chain, index, history, active, visible, snapshot.chainItems)
        if complete ~= true then
            local competing, added, accepted = false, false, false
            for _, quest in ipairs(stage.quests) do
                if stage.any and active[quest.id] ~= false then competing = true end
                local step = visible[quest.id]
                if step then
                    accepted = true
                    step.progressionGoal = goal
                    if step.goal == "quests" then step.goal = goal end
                    step.flightIntent = intent
                    if chain.reputation then tradeDetails(step, snapshot) end
                    if chain.rewardItem and step.readyForTiming and type(state.questTimingSamples) == "table" then
                        step.attunementForecast = attunementForecast(state, snapshot, chain, index, history, active, visible)
                    end
                end
            end
            if complete == false and not competing then
                local alternate
                for _, quest in ipairs(stage.quests) do
                    local count = quest.startItem and snapshot.chainItems[quest.startItem]
                    local observed = snapshot.offers[quest.id] or snapshot.questStarts[quest.id] or (count and count > 0)
                    local knownPickup = focused or observed or not (chain.reputation or chain.requiresPickupEvidence)
                    local timedCamp = not state.prefs.goal and state.prefs.sessionSeconds and wardens
                    if history[quest.id] == false and active[quest.id] == false and (knownPickup or timedCamp) then
                        local step = nextPickup(chain, quest, state, snapshot)
                        step.goal = goal
                        if chain.reputation then tradeDetails(step, snapshot) end
                        if chain.rewardItem and step.phase == "offer" and type(state.questTimingSamples) == "table" then
                            step.attunementForecast = attunementForecast(state, snapshot, chain, index, history, active, visible)
                        end
                        if knownPickup or (step.attunementStage and step.measurePickupApproach) then
                            step.timedPickupOnly = not knownPickup or nil
                            if stage.any then
                                if not alternate or step.priority > alternate.priority then alternate = step end
                            else
                                candidates[#candidates + 1] = step
                            end
                            added = true
                        end
                    end
                end
                if alternate then candidates[#candidates + 1] = alternate end
            end
            local needsCheck = (focused and (not chain.requiresPickupEvidence or complete == false))
                or (chain.rewardItem and index > 1)
            if not added and not accepted and needsCheck then
                candidates[#candidates + 1] = attunementTarget({
                    key = "history:" .. chain.id .. ":" .. index, goal = goal, title = chain.title,
                    unconfirmedStage = true,
                    label = "Check quest log", priority = 0, phase = "verify",
                    reason = "The log or character history could not confirm the next required quest.",
                }, chain)
            end
            return
        end
    end
end

local function pendingOrdinaryQuest(state, key, id)
    local occurrence = type(key) == "string" and E.integer(id) and id > 0 and state.accepted[id]
    local receipt = occurrence and state.progress[key]
    if occurrence and occurrence.key == key and not occurrence.weeklyWindow and not occurrence.calendar and not occurrence.rewarded
        and not (receipt and receipt.client) then return occurrence end
end

function Quests.observeIncompleteQuest(state, snapshot, step, readyOnly)
    if not step or step.flightIntent ~= step.key then return end
    local phase = step.phase
    if phase ~= "turnIn" and (readyOnly or (phase ~= "objectives" and phase ~= "completeObjectives")) then return end
    local occurrence = pendingOrdinaryQuest(state, step.key, step.quest)
    if not occurrence or occurrence.removed then return end
    for _, quest in ipairs(snapshot.quests) do
        if quest.id == step.quest and quest.ordinaryFrequency and (not readyOnly or quest.ready == true)
            and app.Forever.characterQuestCompletion(quest.id, true) == false then return quest.id end
    end
end

function Quests.recoverHandIn(state, key, id)
    if pendingOrdinaryQuest(state, key, id) and app.Forever.characterQuestCompletion(id, false) == true
        and app.State.rewardQuest(state, id) then
        state.progress[key].questFlag = true
        return true
    end
end

function Quests.trackCurrentHandIn(state, snapshot, step)
    local mode = E.value(snapshot, "gameMode")
    if not E.integer(mode) or not E.integer(snapshot.build) then return end
    local saved = state.currentHandIn
    if type(saved) == "table" and saved.key == step.key then return end
    local id = Quests.observeIncompleteQuest(state, snapshot, step)
    if not id then return end
    -- The visible focus can move while the earlier quest still holds the flight allowance.
    if type(saved) == "table" and state.flight and state.flight.intent == saved.key then
        state.flightHandIn = saved
    end
    state.currentHandIn = { key = step.key, id = id, build = snapshot.build, mode = mode }
end

local function reconcileHandIn(state, snapshot, saved, mode)
    if type(saved) ~= "table" or not pendingOrdinaryQuest(state, saved.key, saved.id) then return end
    if saved.build == snapshot.build and saved.mode == mode and Quests.recoverHandIn(state, saved.key, saved.id) then return end
    return saved
end

function Quests.reconcileHandIns(state, snapshot)
    local mode = snapshot.compatible and E.value(snapshot, "gameMode")
    if not E.integer(mode) or E.value(snapshot, "unsafe") ~= false then return end
    state.currentHandIn = reconcileHandIn(state, snapshot, state.currentHandIn, mode)
    local flight = state.flightHandIn
    if type(flight) == "table" and state.flight and state.flight.intent == flight.key then
        state.flightHandIn = reconcileHandIn(state, snapshot, flight, mode)
    else
        state.flightHandIn = nil
    end
    local intent = state.flight and state.flight.intent
    local id = intent and tonumber(intent:match("^pvp%-journey:%d+:%d+:(%d+)$"))
    if journeyGiverQuests[id] and journeyFlightIntent(snapshot, id) == intent and not (state.progress[intent] or {}).client then
        local occurrence = state.accepted[id]
        if (occurrence and occurrence.rewarded and (state.progress[occurrence.key] or {}).client)
            or app.Forever.characterQuestCompletion(id, false) == true then app.State.record(state, intent, "client") end
    end
end

function Quests.candidates(state, snapshot, home)
    local candidates, visible = {}, {}
    if not state then return candidates end
    for _, quest in ipairs(snapshot.quests) do
        local observed = quest.calendar
        local weekly = weeklyDungeon[quest.id]
        if weekly then app.Planner.weeklyProposal(state, snapshot, quest, weekly) end
        local ordinary = quest.ordinaryFrequency and not weekly
        local occurrence = observed and app.QuestCalendar.observe(state, quest.id, observed)
            or app.State.syncQuest(state, quest.id, quest.weeklyWindow, ordinary)
        local pendingWeeklyReset = weekly and not quest.weeklyWindow and app.State.canRecoverReacceptedQuest(state, quest.id)
        local step
        local marks = pvpMarkQuests[quest.id]
        local specialized = app.DungeonWrist.quests[quest.id] or app.DungeonUpgrades.quests[quest.id]
            or app.TierSets.quests[quest.id] or app.Twilight.owns(quest.id)
            or (app.Darkmoon.quests[quest.id] and state.prefs.goal ~= "quests")
            or (app.Hyjal.quests[quest.id] and snapshot.hyjalAccess)
            or (snapshot.blastedBuff and app.Blasted.quests[quest.id] == snapshot.blastedBuff.profile)
            or (app.Barkskin.quests[quest.id] and (snapshot.barkskin or state.prefs.content == "pvp"
                or quest.id == app.Pack.barkskin.exchange.id))
            or app.Raids.hyjalQuests[quest.id]
        if marks then
            if (state.prefs.goal == "quests" or state.pinned == occurrence.key) and quest.failed == false
                and quest.task == false and not occurrence.removed and not occurrence.rewarded
                and marks.faction == E.value(snapshot, "faction") then
                step = {
                    key = occurrence.key, quest = quest.id, goal = "pvp", content = "pvp", title = quest.title,
                    label = "Review PvP marks", destination = marks.giver, phase = "verify", priority = 0, fallback = true,
                    reason = "This exchange uses battleground marks. Review its current requirements and the gear you want before handing in marks.",
                    evidence = "Reviewed Forever battleground quest",
                }
            end
        elseif app.ClassBooks.quests[quest.id] then
            step = app.ClassBooks.handIn(state, snapshot, quest, occurrence)
        elseif app.Shadowforge.quests[quest.id] then
            step = app.Shadowforge.accepted(state, snapshot, quest, occurrence)
        elseif app.Reputation.moteQuests[quest.id] then
            step = app.Reputation.acceptedMotes(state, snapshot, quest, occurrence)
        elseif quest.id == Watchers.owlQuest then
            step = Watchers.owlTurnIn(candidate(quest, occurrence, snapshot, state), quest, state, snapshot)
        elseif app.Writs.byQuest[quest.id] then
            if snapshot.writs and snapshot.writs.accepted[quest.id] then
                step = app.Writs.decorate(candidate(quest, occurrence, snapshot, state), quest, snapshot, state)
            end
        elseif not specialized and (pendingWeeklyReset or (not weekly and (observed or occurrence.calendar)
            and not app.QuestCalendar.matches(occurrence, observed))) then
            step = {
                key = "quest-reset:" .. quest.id, goal = "quests", title = quest.title,
                weeklyPending = pendingWeeklyReset,
                label = pendingWeeklyReset and "Check weekly quest" or "Check quest reset",
                priority = 0, phase = "verify", fallback = true,
                reason = "The game could not confirm the current reset window for this accepted quest.",
            }
            if pvpJourney[quest.id] then step.quest, step.goal = quest.id, "pvp" end
        elseif not specialized then
            step = candidate(quest, occurrence, snapshot, state)
            if step and observed then
                step.evidence = "Client quest log and current " .. observed.kind .. " reset window"
            end
        end
        if step then
            local recurring = observed and app.QuestCalendar.matches(occurrence, observed)
            if (quest.ordinaryFrequency or ((recurring or pvpJourney[quest.id]) and step.key == occurrence.key)) and step.quest == quest.id
                and state.pinned == pickupKey(quest.id) then
                state.pinned = step.key
            end
            local period = observed or quest.weeklyDeadline
            step.questRecheckAt = (period and period.recheckAt) or step.questRecheckAt
            if period and (observed or period.boundary == quest.weeklyWindow) then
                step.resetKind, step.resetIn = period.kind, period.resetIn
            end
            candidates[#candidates + 1] = step
            visible[quest.id] = step
        end
    end
    weeklyOffers(candidates, snapshot, state)
    weeklyGiverCheck(candidates, snapshot, state)
    ordinaryPickups(candidates, snapshot, state)
    local classBook = app.ClassBooks.pickup(state, snapshot)
    if classBook then candidates[#candidates + 1] = classBook end
    local writ = app.Writs.pickup(snapshot)
    if writ then candidates[#candidates + 1] = writ end
    local owl = Watchers.owlPickup(state, snapshot)
    if owl then candidates[#candidates + 1] = owl end
    journeyGiverCheck(candidates, snapshot, state, home)
    app.Reputation.candidates(state, snapshot, candidates, visible)
    app.Reputation.argentCandidates(state, snapshot, candidates, visible)
    local motes = app.Reputation.moteOffer(state, snapshot, visible)
    if motes then candidates[#candidates + 1] = motes end
    app.Twilight.candidates(state, snapshot, candidates)
    local keyTarget = Quests.keyTarget(state.prefs)
    local key = keyTarget and keyCandidate(keyTarget, snapshot)
    if key then candidates[#candidates + 1] = key end
    local forge = app.Shadowforge.pickup(state, snapshot)
    if forge then candidates[#candidates + 1] = forge end
    if snapshot.completedQuests then
        mailOffers(candidates, snapshot)
        for _, chain in ipairs(app.Pack.questChains) do
            if (chain.rewardItem or chain.reputation) and Quests.applies(chain, snapshot) then
                progressionCandidates(candidates, chain, state, snapshot, visible)
            end
        end
    end
    return candidates
end
