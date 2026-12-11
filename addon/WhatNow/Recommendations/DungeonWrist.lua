local _, app = ...
local Wrist = {}
app.DungeonWrist = Wrist

local E = app.Evidence
local catalog = app.Pack.dungeonSets.wristUpgrade
local quests = {}
for _, faction in ipairs({ "Alliance", "Horde" }) do
    for _, aliases in pairs(catalog[faction].quests) do
        for _, id in ipairs(aliases) do quests[id] = aliases end
    end
end
Wrist.quests = quests

function Wrist.selected(prefs)
    return prefs.goal == "sets" and prefs.setUpgrade == true and prefs.content ~= "pvp"
end

function Wrist.profile(snapshot)
    if E.value(snapshot, "level") ~= app.Pack.levelCap then return end
    local faction = E.value(snapshot, "faction")
    if faction ~= "Alliance" and faction ~= "Horde" then return end
    local profile = catalog[faction]
    local aliases = profile.quests[E.value(snapshot, "class")]
    if aliases then return profile, aliases end
end

function Wrist.capture(state, snapshot, context, base)
    local profile, aliases = Wrist.profile(snapshot)
    if not (base and profile) then return end
    local F = app.Forever
    local key = "set:wrist:" .. aliases[1]
    local model = { key = key, profile = profile, base = base, availableHistory = false }
    for _, id in ipairs(aliases) do
        local occurrence = state.accepted[id]
        local receipt = occurrence and occurrence.rewarded and state.progress[occurrence.key]
        local completed = F.characterQuestCompletion(id, false)
        if completed == true or (receipt and receipt.client) then model.complete = true end
        if completed == false then model.availableHistory = true end
    end
    if model.complete then
        if state.flight and state.flight.intent == key and not (state.progress[key] or {}).client then
            app.State.record(state, key, "client")
        end
        return model
    end
    if not Wrist.selected(state.prefs) then return model end

    local dialogue = snapshot.wristDialogue or {}
    model.dialogue = dialogue
    if snapshot.playerMap ~= profile.giver.map or dialogue.offer then context.wristEmpty = nil end
    if dialogue.empty then context.wristEmpty = key end
    model.checked = context.wristEmpty == key
    for _, quest in ipairs(snapshot.quests) do
        local occurrence = state.accepted[quest.id]
        if quests[quest.id] == aliases and not (occurrence and occurrence.removed) then
            if model.quest then model.ambiguous = true end
            model.quest = quest
        end
    end
    if model.ambiguous or dialogue.ambiguous then model.ambiguous = true end
    local piece = base.piece
    local count = F.itemCount(piece.item)
    model.carried, model.worn = count, app.Character.equippedItemID(piece.slot)
    model.samples = F.itemCount(profile.sample.item)
    model.samplesAvailable, model.sampleResource = F.handInStock(snapshot, state.prefs, profile.sample.item)
    model.baseAvailable, model.baseResource = F.handInStock(snapshot, state.prefs, piece.item)
    if count and count > 0 and model.worn and model.worn ~= piece.item then
        model.link = app.Character.carriedItemLink(piece.item)
        if model.quest and model.samples and model.samples >= catalog.quantity then app.Character.captureSavedGear(snapshot) end
    end
    return model
end

function Wrist.approach(state, snapshot, step, place, label, timedLabel)
    local point = app.Forever.mapPoint(place.map, place.x, place.y, place.npcs)
    local yards = app.Routes.distance(E.value(snapshot, "position"), point)
    if state.prefs.sessionSeconds and (not yards or yards > app.Quests.pickupRange) then
        step.label = timedLabel
        step.reason = step.reason .. " Travel and remaining work time are unknown for this play window."
        return
    end
    step.point, step.travelLabel, step.flightIntent = point, label, step.key
end

local function currentTerms(model, quest)
    local dialogue = model.dialogue
    if dialogue.progress ~= quest.id or dialogue.cost ~= catalog.cost or not dialogue.items then return end
    local base, sample
    for _, item in ipairs(dialogue.items) do
        if item.id == model.base.piece.item and item.quantity == 1 then base = true end
        if item.id == model.profile.sample.item and item.quantity == catalog.quantity then sample = true end
    end
    return base and sample and dialogue.ready and quest.ready == true
end

local function reserveCoin(state, snapshot)
    local prefs = state.prefs
    if prefs.gearBudget and prefs.gearBudget < catalog.cost then
        return "Check gear budget", "The exchange exceeds your gear budget."
    end
    local cash = E.value(snapshot, "cash")
    local reserved = (prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    if not E.integer(cash) or cash - reserved < catalog.cost then
        return "Check coin reserve", "The exchange needs 20 gold in addition to your reserve and any outstanding fare."
    end
end

function Wrist.candidate(state, snapshot, model)
    if not model then return end
    local profile, piece = model.profile, model.base.piece
    local giver, sample = profile.giver, profile.sample
    local step = {
        key = model.key, goal = "sets", content = "pve", title = catalog.name, priority = 3, fallback = true,
        item = piece.item, itemName = piece.name, itemTexture = piece.icon, itemLink = model.link,
        label = "Check wrist quest", phase = "verify", evidence = "Reviewed Forever wrist exchange and character quest data",
    }
    local terms = "Upgrade your " .. piece.name .. " with " .. giver.name .. " in " .. giver.city .. ". Bring the original piece, "
        .. catalog.quantity .. " " .. sample.name .. " and 20 gold."
    if model.complete then
        step.key, step.label = model.key .. ":rewarded", "Wrist upgrade complete"
        step.item, step.itemName, step.itemTexture, step.itemLink = nil, nil, nil, nil
        step.reason = "The game confirms the wrist quest reward was claimed. Check your equipped and carried items for the reward you chose."
        return step
    end
    step.exchangeRequirements = terms
    step.reason = "This exchange starts your Dungeon Set 2 upgrades."
    local dialogue, quest = model.dialogue, model.quest
    if model.ambiguous then
        step.reason = "Check the matching quest in the game. More than one wrist quest record is visible."
        return step
    end
    if not quest then
        if dialogue.offer then
            local slots = E.value(snapshot, "questSlots")
            step.quest, step.destination = dialogue.offer, giver.name
            if not E.integer(slots) or slots == 0 then
                step.label, step.reason = "Check quest space", "The current offer needs space in your quest log."
            elseif dialogue.ready then
                step.label, step.phase, step.costs = "Accept wrist quest", "pickup", { questSlots = 1 }
            else
                step.label = "Review wrist offer"
            end
        elseif model.base.owned == false then
            return nil, true
        elseif model.checked then
            step.label, step.reason = "No wrist offer", "This visit produced an empty offer list."
        elseif model.availableHistory and snapshot.questCoverage == "visible log" and not snapshot.questDialogue then
            step.label, step.destination = "Check wrist offer", giver.name
            Wrist.approach(state, snapshot, step, giver, "Find " .. giver.name, "Check travel time")
        end
        return step
    end

    step.quest = quest.id
    app.Gear.decorateQuest(step, quest, snapshot, state.prefs)
    if quest.failed ~= false or quest.task ~= false then return step end
    if model.samples == nil then
        step.label, step.item, step.itemName, step.itemTexture, step.itemLink = "Check sample stock", sample.item, sample.name, nil, nil
        return step
    end
    if model.samples < catalog.quantity then
        if model.base.owned == false and snapshot.playerMap ~= sample.map then return nil, true end
        step.item, step.itemName, step.itemTexture, step.itemLink = sample.item, sample.name, nil, nil
        step.label, step.destination = "Collect quest samples", sample.area
        step.reason = model.samples .. "/" .. catalog.quantity .. " " .. sample.name .. " carried. Defeat " .. sample.enemy
            .. " near this approach. The game determines drops."
        Wrist.approach(state, snapshot, step, sample, "Collect quest samples", "Check farm time")
        return step
    end
    if model.base.owned == false then return nil, true end
    if not model.samplesAvailable or model.samplesAvailable < catalog.quantity then
        step.label, step.reason = "Check sample reserve", "The exchange needs 15 unreserved samples."
    elseif model.worn == piece.item then
        step.label, step.reason = "Review worn bracers", "These bracers are equipped. Check your replacement before exchanging them."
    elseif model.carried == 0 and model.base.status == "In bank" then
        step.label, step.reason = "Retrieve set bracers", "Bring your original bracers from the bank."
    elseif model.carried and model.carried > 1 then
        step.label, step.reason = "Review spare bracers", "Bring only the pair that you intend to exchange."
    elseif not model.link or model.worn == nil or model.baseAvailable ~= 1 then
        step.label, step.reason = "Check carried bracers", "Verify one unreserved pair of the original bracers in your bags."
    elseif snapshot.savedSetsReadable ~= true or snapshot.savedSetItems[piece.item] then
        step.label, step.reason = "Review saved gear", "Check your saved equipment sets before exchanging these bracers."
    elseif quest.requiredMoney ~= catalog.cost then
        step.label, step.reason = "Check exchange cost", "Check the current quest's coin requirement."
    else
        local label, reason = reserveCoin(state, snapshot)
        if label then
            step.label, step.reason = label, reason
        else
            step.label, step.destination = "Review wrist exchange", giver.name
            step.costs = { cash = catalog.cost, [model.baseResource] = 1, [model.sampleResource] = catalog.quantity }
            if currentTerms(model, quest) then
                step.label, step.phase = "Turn in quest", "turnIn"
                step.reason = "The game's hand-in confirms your materials and 20 gold. Choose your reward in the quest window."
            elseif not snapshot.questDialogue then
                Wrist.approach(state, snapshot, step, giver, "Find " .. giver.name, "Check travel time")
            else
                step.reason = "Review the two item requirements and coin cost in the game's hand-in."
            end
        end
    end
    return step
end
