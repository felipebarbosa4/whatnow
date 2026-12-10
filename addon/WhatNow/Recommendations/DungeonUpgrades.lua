local _, app = ...
local Upgrades = {}
app.DungeonUpgrades = Upgrades

local E, Wrist, Anthion, Bodley = app.Evidence, app.DungeonWrist, app.DungeonAnthion, app.DungeonBodley
local catalog = app.Pack.dungeonSets.beltChain
local paths, quests = {}, {}
Upgrades.quests = quests

local function stage(ids, name, giver, handIn, items, cost, chain)
    for _, id in ipairs(ids) do quests[id] = true end
    return { ids = ids, name = name, giver = giver, handIn = handIn, items = items, cost = cost,
        chain = chain, key = "set:" .. (chain or "belt") .. ":" .. ids[1] }
end

local function originals(class, slots)
    local items = {}
    for _, piece in ipairs(app.Pack.dungeonSets.acquisition.classes[class].pieces) do
        if slots[piece.slot] then
            items[#items + 1] = { id = piece.item, name = piece.name, quantity = 1, gear = piece }
        end
    end
    return items
end

local common = {}
for _, row in ipairs(catalog.shared) do
    local entry = stage({ row.id }, row.name, catalog.mux, catalog.mux, row.items, row.cost)
    entry.device = row.device
    common[#common + 1] = entry
end

for _, faction in ipairs({ "Alliance", "Horde" }) do
    local data, home = catalog[faction], app.Pack.dungeonSets.wristUpgrade[faction].giver
    local delivery = stage({ data.delivery }, "A Supernatural Device", home, catalog.mux, { data.container }, 0)
    local returnHome = stage({ data.returnQuest }, "Return to " .. home.name, catalog.mux, home, { catalog.reveal }, 0)
    paths[faction] = {}
    for class, ids in pairs(data.quests) do
        local items = originals(class, { WaistSlot = true, HandsSlot = true })
        local exchange = stage(ids, "Just Compensation", home, home, items, 0)
        exchange.exchange = "belt"
        local path = { delivery, common[1], common[2], common[3], common[4], returnHome, exchange }
        Anthion.append(path, stage, faction, class, home, originals(class, { FeetSlot = true, LegsSlot = true, ShoulderSlot = true }))
        Bodley.append(path, stage, faction, class, home, originals(class, { HeadSlot = true, ChestSlot = true }))
        paths[faction][class] = path
    end
end

function Upgrades.path(snapshot)
    if E.value(snapshot, "level") ~= app.Pack.levelCap then return end
    local faction = paths[E.value(snapshot, "faction")]
    return faction and faction[E.value(snapshot, "class")]
end

function Upgrades.variant(stage, id)
    return stage.variants and stage.variants[id] or stage
end

local function completed(state, id)
    local occurrence = state.accepted[id]
    local receipt = occurrence and occurrence.rewarded and state.progress[occurrence.key]
    return (receipt and receipt.client == true) or app.Forever.characterQuestCompletion(id, false) == true
end

local function publishedItems(entry)
    local parts = {}
    for _, item in ipairs(entry.items) do parts[#parts + 1] = item.quantity .. " × " .. item.name end
    if entry.cost > 0 then parts[#parts + 1] = (entry.cost / 10000) .. " gold" end
    if #parts > 0 then return table.concat(parts, " · ") end
end

function Upgrades.capture(state, snapshot, context, model)
    local path = Upgrades.path(snapshot)
    if not path then return end
    local dialogue = snapshot.setDialogue or {}
    local active, duplicate, progress, exchanges = {}, {}, {}, {}
    for _, quest in ipairs(snapshot.quests) do
        if quests[quest.id] then
            local occurrence = state.accepted[quest.id]
            if not (occurrence and occurrence.removed) then
                duplicate[quest.id] = active[quest.id] ~= nil
                active[quest.id] = quest
            end
        end
    end
    for i, entry in ipairs(path) do
        for _, id in ipairs(entry.ids) do
            if completed(state, id) then
                progress[i] = true
                local key = Upgrades.variant(entry, id).key
                if state.flight and state.flight.intent == key and not (state.progress[key] or {}).client then
                    app.State.record(state, key, "client")
                end
                if state.pinned == key then state.pinned = nil end
            end
        end
        if progress[i] and entry.exchange then exchanges[entry.exchange] = true end
    end
    if progress[#path] then return { complete = true, entry = path[#path], exchanges = exchanges } end

    local stageIndex = model.wrist and model.wrist.complete and 1 or nil
    local quest, ambiguous
    for i, entry in ipairs(path) do
        if progress[i] then stageIndex, quest, ambiguous = i + 1, nil, nil end
        if not progress[i] then
            local found, conflict, offered
            for _, id in ipairs(entry.ids) do
                if active[id] then
                    conflict = conflict or found ~= nil or duplicate[id]
                    found = active[id]
                end
                if dialogue.offer == id then offered = true end
            end
            if found or offered then stageIndex, quest, ambiguous = i, found, conflict end
        end
    end
    if not stageIndex then return end
    local entry = Upgrades.variant(path[stageIndex], quest and quest.id or dialogue.offer)
    local data = { entry = entry, quest = quest, ambiguous = ambiguous, next = path[stageIndex + 1], exchanges = exchanges }
    if not Wrist.selected(state.prefs) then return data end

    local giver, party = entry.giver, snapshot.setParty
    local sameMap = giver.instance and party and giver.instance == party.map or giver.map and giver.map == snapshot.playerMap
        or giver.alternate and giver.alternate.map == snapshot.playerMap
    if not sameMap or dialogue.offer then context.setOfferChecked = nil end
    if dialogue.empty and dialogue.place == giver then context.setOfferChecked = entry.key end
    data.checked = context.setOfferChecked == entry.key
    data.dialogue = dialogue
    if not quest then return data end

    data.stock = {}
    local F = app.Forever
    for _, item in ipairs(entry.items) do
        local available, resource = F.handInStock(snapshot, state.prefs, item.id)
        data.stock[item.id] = { count = F.itemCount(item.id), available = available, resource = resource }
        if item.gear then app.Character.captureSavedGear(snapshot) end
        if item.merchant then
            data.vendor = item.merchant == "argent" and Bodley.quartermaster(snapshot) or catalog.vendor
            if context.merchant then data.quote = app.Character.questMerchantQuote(snapshot, data.vendor, item.id) end
        end
    end
    if entry.device then data.fuel = F.handInStock(snapshot, state.prefs, catalog.fuel.id) end
    return data
end

local function targetItem(step, item)
    step.item, step.itemName = item.id, item.name
    step.itemTexture = item.gear and item.gear.icon
end

local function coinFits(state, snapshot, copper)
    local cash = E.value(snapshot, "cash")
    local held = (state.prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    return E.integer(cash) and cash - held >= copper
end

local function vendorStep(state, snapshot, data, step, item, stock)
    local quote, vendor = data.quote, data.vendor
    local argent = item.merchant == "argent"
    step.label = argent and "Inspect Hallowed Brazier" or "Inspect elemental rod"
    step.destination, step.reason = vendor.name, item.hint
    if argent then
        local owned = stock.count == 0 and app.Forever.itemCount(item.id, true)
        if owned and owned > 0 then
            step.label, step.destination = "Retrieve Hallowed Brazier", nil
            step.reason = "Move your stored Hallowed Brazier to your bags for this quest."
            return
        end
        local rank = app.Forever.reputationStanding(app.Pack.argentDawn.faction)
        if not rank or rank < 5 then
            step.label = rank and "Reach Honored" or "Check Argent standing"
            step.destination = nil
            return
        end
    end
    if quote and stock.count == 0 then
        step.itemLink = quote.link
        step.reason = vendor.name .. " lists " .. item.name .. " for " .. quote.price .. " copper. " .. item.hint
        local budget = state.prefs.gearBudget
        if quote.room and quote.affordable and budget and budget >= quote.price and coinFits(state, snapshot, quote.price) then
            step.label = argent and "Buy Hallowed Brazier" or "Buy elemental rod"
            step.costs = { cash = quote.price }
        else
            step.reason = step.reason .. " Check bag space, available coin and your equipment budget before buying."
        end
    elseif not snapshot.questDialogue then
        Wrist.approach(state, snapshot, step, vendor, argent and "Find Argent quartermaster" or "Find rod vendor", "Check travel time")
    end
end

local function hasTerms(data)
    local entry, quest, dialogue = data.entry, data.quest, data.dialogue
    if dialogue.progress ~= quest.id or not dialogue.ready or dialogue.cost ~= entry.cost then return false end
    if not dialogue.items or #dialogue.items ~= #entry.items then return false end
    local required = {}
    for _, item in ipairs(entry.items) do required[item.id] = item.quantity end
    for _, item in ipairs(dialogue.items) do
        if required[item.id] ~= item.quantity then return false end
    end
    return true
end

local function needsGear(snapshot, item, stock)
    local worn = app.Character.equippedItemID(item.gear.slot)
    if worn == item.id then return "Review worn gear", "This original piece is equipped." end
    if stock.count and stock.count > 1 then return "Review spare gear", "Carry only the original piece you intend to exchange." end
    if snapshot.savedSetsReadable ~= true or snapshot.savedSetItems[item.id] then
        return "Review saved gear", "Check which equipment your saved sets need before exchanging this piece."
    end
    if worn == nil or not app.Character.carriedItemLink(item.id) then
        return "Check carried gear", "Verify the exact original piece in your bags."
    end
end

local function collect(state, snapshot, data, step, item)
    local stock = data.stock[item.id]
    targetItem(step, item)
    if stock.count == nil then
        step.label, step.reason = "Check item count", "Check carried stock for this requirement."
    elseif stock.count >= item.quantity then
        step.label, step.reason = "Check item reserve", "The exchange needs enough unreserved items."
    elseif item.merchant then
        vendorStep(state, snapshot, data, step, item, stock)
    elseif data.entry.chain == "bodley" and (item.activity or item.group) then
        Bodley.collect(state, snapshot, step, item)
        step.reason = stock.count .. "/" .. item.quantity .. " carried. " .. step.reason
    elseif item.activity then
        Anthion.objective(state, snapshot, step, item.activity)
        step.reason = stock.count .. "/" .. item.quantity .. " carried. " .. step.reason
    elseif not item.point then
        step.label, step.reason = item.gear and "Retrieve original gear" or "Find quest materials",
            item.hint or "Carry the original set piece before returning for this exchange."
    else
        step.label, step.destination, step.reason = item.label, item.point.name, item.hint
        if data.entry.device then
            if not data.fuel or data.fuel == 0 then
                targetItem(step, catalog.fuel)
                step.label, step.destination = "Check rocket fuel", nil
                step.reason = "Carry unreserved Goblin Rocket Fuel for the distiller."
                return step
            end
            step.reason = step.reason .. " Stay within 20 yards of the device and defeat the spirits within its range."
        end
        step.reason = stock.count .. "/" .. item.quantity .. " carried. " .. step.reason
        Wrist.approach(state, snapshot, step, item.point, item.label, "Check farm time")
    end
    return step
end

local function approach(state, snapshot, step, entry, place)
    if entry.chain == "anthion" then
        if place.approach and not step.quest then step.quest = entry.ids[1] end
        if Anthion.approach(state, snapshot, step, place) then return end
    elseif entry.chain == "bodley" then
        if place.instance and not step.quest then step.quest = entry.ids[1] end
        if Bodley.approach(state, snapshot, step, place) then return end
    end
    Wrist.approach(state, snapshot, step, place, "Find quest giver", "Check travel time")
end

function Upgrades.candidate(state, snapshot, model)
    local data = model.upgrade
    if not data then return end
    local entry, dialogue, quest = data.entry, data.dialogue, data.quest
    local step = {
        key = entry.key, title = entry.name, goal = "sets", content = "pve", label = "Check quest offer",
        priority = 3, phase = "verify", fallback = true, evidence = "Reviewed Forever quest chain and current character evidence",
        chainNext = data.next and data.next.name, exchangeRequirements = publishedItems(entry),
        dungeonSetUpgrade = true,
        reason = entry.chain == "bodley" and "This step advances your Dungeon Set 2 helm and chest upgrades."
            or entry.chain == "anthion" and "This step advances your Dungeon Set 2 boots, legs and shoulder upgrades."
            or "This step advances your Dungeon Set 2 belt and glove upgrades.",
    }
    if data.complete then
        step.key, step.label, step.exchangeRequirements = entry.key .. ":rewarded", "Set exchange complete", nil
        step.dungeonSetUpgrade = nil
        step.reason = "The game confirms Saving the Best for Last was rewarded. Check your bags for the upgraded pieces."
        return step
    end
    if #entry.items == 1 then targetItem(step, entry.items[1]) end
    if data.ambiguous or dialogue.ambiguous then
        step.label, step.reason = "Check matching quest", "More than one matching quest record needs a check."
        return step
    end
    if not quest then
        step.destination = entry.giver.name
        if dialogue.offer then
            for _, id in ipairs(entry.ids) do if id == dialogue.offer then step.quest = id break end end
        end
        if step.quest then
            local slots = E.value(snapshot, "questSlots")
            if not E.integer(slots) or slots == 0 then step.label = "Check quest space"
            elseif dialogue.ready then step.label, step.phase, step.costs = "Accept quest", "pickup", { questSlots = 1 } end
        elseif data.checked then
            step.label, step.reason = "No quest offer", "The giver has no offer in this visit."
        elseif snapshot.questCoverage == "visible log" and not snapshot.questDialogue then
            approach(state, snapshot, step, entry, entry.giver)
        end
        return step
    end
    step.quest = quest.id
    app.Gear.decorateQuest(step, quest, snapshot, state.prefs)
    if quest.failed ~= false or quest.task ~= false then
        step.label = "Check quest status"
        return step
    end
    if (entry.activity or entry.objective) and quest.ready ~= true then
        if quest.ready == false and quest.complete == false then
            if entry.objective then
                Bodley.objective(state, snapshot, step, entry)
                return step
            end
            return Anthion.objective(state, snapshot, step, entry.activity)
        end
        step.label = "Check quest readiness"
        return step
    end

    local missing, localNeed
    for _, item in ipairs(entry.items) do
        local stock = data.stock[item.id]
        if not stock.available or stock.available < item.quantity then
            missing = missing or item
            local localItem = (item.point and item.point.map == snapshot.playerMap)
                or (entry.chain == "bodley" and Bodley.localItem(snapshot, item))
            if stock.count and stock.count < item.quantity and localItem then
                localNeed = item
            end
            if item.gear and model.byItem[item.id].owned == false then return nil, item.id end
        end
    end
    if entry.device and data.stock[entry.device].available ~= 1 then missing, localNeed = entry.items[1], nil end
    if missing then return collect(state, snapshot, data, step, localNeed or missing) end

    local costs = {}
    for _, item in ipairs(entry.items) do
        local stock = data.stock[item.id]
        if item.gear then
            local label, reason = needsGear(snapshot, item, stock)
            if label then
                targetItem(step, item)
                step.label, step.reason = label, reason
                return step
            end
        end
        costs[stock.resource] = item.quantity
    end
    if quest.requiredMoney ~= entry.cost then
        step.label, step.reason = "Check quest cost", "Check the game's current turn-in charge."
        return step
    end
    if entry.cost > 0 then
        local budget = state.prefs.gearBudget
        if not coinFits(state, snapshot, entry.cost) or (budget and budget < entry.cost) then
            step.label, step.reason = "Check coin reserve", "Protect your coin reserve, outstanding fare and equipment budget."
            return step
        end
        costs.cash = entry.cost
    end
    step.destination, step.label, step.costs = entry.handIn.name, "Review quest hand-in", costs
    if quest.ready == true and hasTerms(data) then
        step.label, step.phase = "Turn in quest", "turnIn"
    elseif not snapshot.questDialogue then
        approach(state, snapshot, step, entry, entry.handIn)
    else
        step.reason = "Check the required items and the current Complete control in the native quest window."
    end
    return step
end
