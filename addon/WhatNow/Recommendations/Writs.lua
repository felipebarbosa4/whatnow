local _, app = ...
local Writs = { byQuest = {} }
app.Writs = Writs
local E = app.Evidence
local entries = app.Pack.writs.entries
local byItem = {}
for _, entry in ipairs(entries) do
    Writs.byQuest[entry.quest], byItem[entry.item] = entry, entry
end

local deliveries = {}
for _, chain in ipairs(app.Pack.questChains) do
    if chain.reputation then
        local quest = chain.followUp or chain.stages[#chain.stages].quests[1]
        if quest.activity == "writs" then deliveries[chain.factions[1]] = quest end
    end
end

local function itemName(entry)
    return "Craftsman's Writ: " .. entry.name
end

local function deliveriesRemaining(snapshot, definition)
    for _, quest in ipairs(snapshot.quests) do
        if quest.id == definition.id and quest.failed == false and quest.task == false and quest.ordinaryFrequency
            and quest.ready == false and quest.complete == false and E.integer(quest.remaining)
            and quest.remaining > 0 and quest.remaining <= definition.objectiveCount then return quest.remaining end
    end
end

local statusOrder = { Ready = 1, Accepted = 2, Carried = 3, ["Check status"] = 4, Completed = 5 }

local function status(state, entry, quest, carried)
    local id = entry.quest
    local complete = app.Forever.characterQuestCompletion(id, quest ~= nil)
    local occurrence = state.accepted[id]
    local receipt = occurrence and state.progress[occurrence.key]
    if not quest and (complete == true or (complete == false and receipt and receipt.writReceipt == true)) then
        return "Completed"
    elseif quest and complete == false and quest.ordinaryFrequency and quest.failed == false and quest.task == false then
        return quest.ready == true and carried and "Ready" or "Accepted"
    elseif carried and not quest and complete == false then
        return "Carried"
    elseif quest or carried then
        return "Check status"
    end
end

function Writs.capture(snapshot, state, context, reviewing)
    local definition = deliveries[E.value(snapshot, "faction")]
    if not definition or not snapshot.compatible then return end
    local prefs = state.prefs
    local remaining = deliveriesRemaining(snapshot, definition)
    local planBags = prefs.content ~= "pvp" and (prefs.goal == "reputation" or (not prefs.goal and remaining))
    local planAccepted = planBags or (prefs.content ~= "pvp" and prefs.goal == "quests")
    if not (reviewing or planAccepted) then return end
    local F = app.Forever
    local data, active = { remaining = remaining, accepted = {} }, {}
    snapshot.writs = data
    for _, quest in ipairs(snapshot.quests) do
        if Writs.byQuest[quest.id] then active[quest.id] = quest end
    end
    if reviewing then data.journal = {} end
    if (reviewing or planBags) and not context.writBags and E.value(snapshot, "unsafe") == false then
        context.writBags = app.Character.carriedMatches(byItem)
    end
    local bagItems = context.writBags or {}
    local slots = E.value(snapshot, "questSlots")
    local canOpen = planBags and snapshot.questCoverage == "visible log" and E.integer(slots) and slots > 0
    local offer = snapshot.writOffer
    local preferred = tonumber((state.pinned or state.current or ""):match("^quest%-offer:(%d+)$"))
    for _, entry in ipairs(entries) do
        local quest = active[entry.quest]
        if reviewing or quest or bagItems[entry.item] then
            local count = (quest or bagItems[entry.item]) and F.itemCount(entry.item)
            local carried = E.integer(count) and count > 0
            local observed = status(state, entry, quest, carried)
            if planAccepted and (observed == "Ready" or observed == "Accepted") then data.accepted[entry.quest] = true end
            if canOpen and observed == "Carried"
                and (not snapshot.questDialogue or (offer and offer.id == entry.quest))
                and F.read(C_QuestLog and C_QuestLog.IsQuestDisabledForSession, entry.quest) == false then
                if not data.starter or offer or entry.quest == preferred then data.starter = entry end
            end
            if data.journal and observed then
                local name = itemName(entry)
                data.journal[#data.journal + 1] = { title = entry.name, status = observed, detail = carried and "In your bags" or nil,
                    icon = { item = entry.item, itemName = name, title = name }, order = statusOrder[observed], id = entry.item }
            end
        end
    end
    if data.journal then
        table.sort(data.journal, function(a, b)
            if a.order ~= b.order then return a.order < b.order end
            if a.title ~= b.title then return a.title < b.title end
            return a.id < b.id
        end)
    end
end

local function benefit(remaining)
    return remaining and (" Special Deliveries still needs " .. remaining .. (remaining == 1 and " writ." or " writs."))
        or " Craftsman's Writs can be fulfilled once for trade reputation."
end

function Writs.pickup(snapshot)
    local data = snapshot.writs
    local entry = data and data.starter
    if not entry then return end
    local offer = snapshot.writOffer
    local title = itemName(entry)
    return {
        key = "quest-offer:" .. entry.quest, quest = entry.quest, label = offer and (offer.ready and "Accept crafting writ"
            or "Review crafting writ") or "Open crafting writ", goal = "reputation", content = "pve",
        title = title, item = entry.item, itemName = title, destination = not offer and "Bags" or nil,
        phase = "verify", priority = offer and 5 or 4,
        writForDelivery = data.remaining ~= nil,
        reason = (offer and "Read the requested goods in the current offer." or "Open the writ from your bags to see the goods it requests.")
            .. benefit(data.remaining),
    }
end

local function missingGoods(step, state, snapshot, entry, recipe)
    if app.Forever.itemCount(recipe.output) ~= 0 then return end
    local progress = app.Forever.exchangeObjectives(entry.quest, {{ item = recipe.output, name = recipe.name }},
        { item = entry.item, name = itemName(entry) })
    if not progress or progress[recipe.output] ~= false or progress[entry.item] == false then return end
    step.item, step.itemName = recipe.output, recipe.name
    step.label, step.reason = "Get writ goods", "Collect one " .. recipe.name .. " for this delivery."
    step.evidence = "Active writ objective and current bag stock"
    app.Professions.writCraft(step, state, snapshot, recipe)
end

function Writs.decorate(step, quest, snapshot, state)
    local data = snapshot.writs
    if not (step and data and data.accepted[quest.id]) then return end
    local prefs = state.prefs
    local entry = Writs.byQuest[quest.id]
    local recipe = app.Professions.recipes[entry.recipe]
    local title = itemName(entry)
    step.goal, step.content, step.manual = "reputation", "pve", false
    step.item, step.itemName, step.itemLink, step.itemTexture = entry.item, title, nil, nil
    local stock, resource = app.Forever.handInStock(snapshot, prefs, entry.item)
    local turnIn = step.phase == "turnIn" and step.point and step.questWaypoint and not step.fallback
    local goods, goodsResource
    if recipe and turnIn then goods, goodsResource = app.Forever.handInStock(snapshot, prefs, recipe.output) end
    local checkGoods = recipe and turnIn and (not goods or goods < 1)
    if turnIn and stock and stock > 0 and not checkGoods then
        step.label, step.travelLabel, step.priority = "Turn in writ", "Deliver writ", 6
        step.costs = step.costs or {}
        step.costs[resource] = 1
        if recipe then step.costs[goodsResource] = 1 end
        step.writForDelivery = data.remaining ~= nil
    elseif not step.conflict then
        local reviewGoods = quest.ready ~= true and stock and stock > 0
        if not stock or stock == 0 then
            step.label, step.reason = "Check writ item", "Confirm the writ is in your unprotected carried stock."
        elseif checkGoods then
            step.label, step.reason = "Check writ goods", "Confirm one " .. recipe.name .. " in your unprotected carried stock."
            step.item, step.itemName = recipe.output, recipe.name
        elseif reviewGoods then
            step.label, step.reason = "Review writ goods", "Review the goods requested by this accepted writ in the quest log."
            step.writForDelivery = data.remaining ~= nil
        elseif not (step.point and step.questWaypoint) then
            step.label, step.reason = "Check writ location", "The game has yet to supply a usable location for this hand-in."
        end
        step.phase, step.fallback, step.priority = "verify", not reviewGoods, reviewGoods and 5 or 0
        step.point, step.road, step.flightIntent, step.destination = nil, nil, nil, nil
        step.costs, step.shareable, step.questWaypoint, step.soloQuest = nil, nil, nil, nil
        if reviewGoods and recipe and quest.ready == false and quest.complete == false then
            missingGoods(step, state, snapshot, entry, recipe)
        end
    end
    step.reason = step.reason .. benefit(data.remaining)
    return step
end

function Writs.record(state, id, occurrence)
    local F, api = app.Forever, C_QuestLog
    if Writs.byQuest[id] and not (occurrence.calendar or occurrence.weeklyWindow) and api
        and F.read(api.IsAccountQuest, id) == false and F.read(api.IsRepeatableQuest, id) == false then
        state.progress[occurrence.key].writReceipt = true
    end
end
