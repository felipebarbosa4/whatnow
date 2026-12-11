local _, app = ...
local Watchers = {}
app.Watchers = Watchers
local E, data = app.Evidence, app.Pack.watchers
local owl, filigree = data.owl, data.filigree
local raids = app.Pack.raidRelease
for _, chain in ipairs(app.Pack.questChains) do
    if chain.id == data.chain then Watchers.chain = chain break end
end
local chain, barrow = Watchers.chain, raids.raids.barrow
local camp = chain.camp
local vendor = { map = camp.map, npcs = { filigree.vendorID } }
Watchers.owlQuest = owl.quest

function Watchers.campPoint()
    return app.Forever.mapPoint(camp.map, camp.x, camp.y, camp.giverID)
end

function Watchers.offer(id, fromDetail, playerMap)
    local F = app.Forever
    local entry = app.Quests.chainByID[id]
    local item = id == owl.quest and owl.item or entry and entry.quest.startItem
    if item then
        local count = F.itemCount(item)
        return fromDetail and count and count > 0
    end
    return playerMap == camp.map and F.creatureID("npc") == camp.giverID
end

local function owlGoal(state, snapshot)
    if state.prefs.content == "pvp" or not app.Quests.applies(chain, snapshot) then return end
    local focus = state.prefs.goal
    if app.Raids.target(state) == barrow then return "raids" end
    if focus == "reputation" or focus == "quests" then return focus end
    if not focus then
        local position = E.value(snapshot, "position")
        local distance = position and position.map == camp.map and app.Routes.distance(position, Watchers.campPoint())
        if distance and distance <= app.Quests.pickupRange then return "reputation" end
    end
end

local function owlBenefit()
    local _, nextRank = app.Forever.reputationStanding(data.reputation)
    return "The Watchers reward " .. owl.reward .. " base reputation for this delivery."
        .. (nextRank and (" Your current standing is " .. nextRank .. " reputation from the next rank.") or "")
end

function Watchers.owlPickup(state, snapshot)
    local goal, F = owlGoal(state, snapshot), app.Forever
    local slots = E.value(snapshot, "questSlots")
    local offer = snapshot.watchersOwlOffer
    if not goal or snapshot.questCoverage ~= "visible log" or not (slots and slots > 0)
        or (snapshot.questDialogue and not offer) then return end
    local count = F.itemCount(owl.item)
    local previous = state.accepted[owl.quest]
    if not (count and count > 0) or (previous and previous.rewarded)
        or F.characterQuestCompletion(owl.quest, false) ~= false
        or F.read(C_QuestLog and C_QuestLog.IsQuestDisabledForSession, owl.quest) ~= false then return end
    return { key = "quest-offer:" .. owl.quest, quest = owl.quest, goal = goal, content = "pve",
        title = owl.name, label = offer and "Accept owl quest" or "Read owl statuette",
        destination = not offer and "Bags" or nil, priority = 4, phase = offer and "offer" or "verify",
        item = owl.item, itemName = owl.name, reason = owlBenefit(), evidence = "Carried item and character quest history",
        costs = offer and { questSlots = 1 } or nil }
end

function Watchers.owlTurnIn(step, quest, state, snapshot)
    local goal = owlGoal(state, snapshot)
    if not (goal and step and quest.ordinaryFrequency)
        or app.Forever.characterQuestCompletion(quest.id, true) ~= false then return end
    step.item, step.itemName, step.goal, step.content = owl.item, owl.name, goal, "pve"
    step.manual = false
    local stock, resource = app.Forever.handInStock(snapshot, state.prefs, owl.item)
    local location = quest.location
    local map = location and location.waypointMap
    local point = location and location.point or ((not map or map == camp.map) and Watchers.campPoint())
    if step.phase == "turnIn" and not step.fallback and stock and stock > 0 and point then
        step.label, step.travelLabel = "Turn in statuette", "Reach Watchers camp"
        step.point, step.destination, step.questWaypoint = point, camp.name, true
        step.costs = step.costs or {}
        step.costs[resource] = 1
    elseif not step.conflict then
        step.label = "Check owl quest"
        if not stock or stock == 0 then
            step.reason = "Confirm the statuette is available in your unprotected carried stock."
        elseif not point then
            step.reason = "Check the hand-in location in your current quest log."
        end
        step.phase, step.priority, step.fallback = "verify", 0, true
        step.point, step.destination, step.questWaypoint, step.flightIntent, step.costs = nil, nil, nil, nil, nil
    end
    step.reason = step.reason .. " " .. owlBenefit()
    return step
end

function Watchers.material(item, snapshot)
    if item ~= filigree.id then return end
    local F = app.Forever
    local standing = F.reputationStanding(data.reputation)
    local reason = filigree.vendor .. " offers Intricate Filigree to characters with " .. filigree.standingName .. " Watchers standing."
    if not standing then return "Check Watchers rank", reason .. " Confirm your character's current standing." end
    if standing < filigree.standing then return "Earn Watchers reputation", reason end
    local quote = app.Character.questMerchantQuote(snapshot, vendor, item)
    if quote then reason = reason .. " The current offer costs " .. quote.price .. " copper." end
    return "Review filigree", reason, { name = filigree.vendor, point = Watchers.campPoint(), travelLabel = "Reach Watchers camp" }
end

function Watchers.fragments(state, snapshot, goal)
    local F, now = app.Forever, snapshot.serverTime
    if state.prefs.content == "pvp" or not E.integer(now) or now < raids.opensAt then return end
    local _, _, _, _, _, _, _, map = F.read(GetInstanceInfo)
    local inside, kind = F.read(IsInInstance)
    local here = inside == true and kind == "raid" and map == barrow.map
    local first, missing, canCombine, costs, notes = nil, nil, true, {}, {}
    for _, shard in ipairs(data.shards) do
        local count, resource = F.handInStock(snapshot, state.prefs, shard.id)
        local status
        if count and count > 0 then
            costs[resource] = 1
            status = "Carried"
        else
            first = first or shard
            local held = F.itemCount(shard.id)
            if held == 0 then missing = missing or shard end
            canCombine = false
            status = held == 0 and "Missing" or (held and "Protected" or "Unknown")
        end
        notes[#notes + 1] = shard.name .. "  " .. status
    end
    local candidate
    if canCombine then
        for _, shard in ipairs(data.shards) do
            local _, spell = F.read(C_Item and C_Item.GetItemSpell, shard.id)
            if spell == data.combineSpell and F.read(C_Item.IsUsableItem, shard.id) == true then candidate = shard break end
        end
    end
    local item = candidate or missing or first or data.shards[1]
    local gather = here and missing ~= nil
    return { key = "watchers:shards", title = chain.rewardName, goal = goal, content = "pve",
        label = candidate and "Combine raid shards" or (gather and "Collect raid shards" or "Review raid shards"),
        phase = "verify", priority = candidate and 5 or (gather and 3 or 0), fallback = not candidate and not gather,
        destination = candidate and "Bags" or barrow.name, item = item.id, itemName = item.name,
        attunement = chain.id, unlockDestination = data.prison, costs = candidate and costs or nil,
        reason = "The Corrupted Gemstone starts the prison key quests. Check the five shards from Barrow Deeps.\n\n"
            .. table.concat(notes, "\n"), evidence = "Carried shards and reviewed Forever item effect" }
end
