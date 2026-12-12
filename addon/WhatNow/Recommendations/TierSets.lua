local _, app = ...
local TierSets = {}
app.TierSets = TierSets
local E = app.Evidence
local Quests, Anthion = app.Quests, app.DungeonAnthion
local catalog = app.Pack.tierOne
local giver, artisan = catalog.giver, catalog.artisan
local seed = artisan.limit
local patternVendor, essence = artisan.patternVendor, artisan.patternCostItem
local seedKey = "artisan:seed-pod"
local raidRoles = { Tank = "tank", Healer = "healer", Melee = "damage", Ranged = "damage", Caster = "damage" }
local seedQuests = {}
for _, id in ipairs(seed.reputationQuests) do seedQuests[id] = true end
local byItem, byCraft, venues = {}, {}, {}
TierSets.quests = {}

for _, slot in ipairs(catalog.slots) do
    for class, id in pairs(slot.exchange.quests) do TierSets.quests[id] = { class = class, slot = slot } end
end
for _, quest in ipairs(app.Pack.weeklyDungeons.quests) do
    for _, target in ipairs(quest.targets) do venues[target.dungeon] = target end
end
local dungeonSets = app.Pack.dungeonSets
local approaches = {
    ["Upper Blackrock Spire"] = dungeonSets.bodleyChain.bodley.alternate,
    ["Dire Maul North"] = dungeonSets.anthionChain.approaches.library,
    ["Dire Maul West"] = dungeonSets.anthionChain.approaches.west,
    ["Scholomance"] = dungeonSets.acquisition.locations.scholo.approach,
    ["The Shaper's Terrace"] = catalog.shaperApproach,
}

for class, entry in pairs(catalog.classes) do
    for index, profile in ipairs(entry.variants) do
        for slotIndex, piece in ipairs(profile.pieces) do
            local slot = catalog.slots[slotIndex]
            local target = { class = class, variant = index, piece = piece, slot = slot, token = slot.tokens[entry.group] }
            byItem[piece.item] = target
            if piece.crafted then byCraft[piece.crafted.item] = target end
        end
    end
end

local function key(item)
    return "tier:" .. item
end

local function receiptKey(item)
    return key(item) .. ":found"
end

local function acceptedExchanges(snapshot)
    local accepted = {}
    local class = E.value(snapshot, "class")
    for _, quest in ipairs(snapshot.quests or {}) do
        local branch = TierSets.quests[quest.id]
        if branch and branch.class == class then
            local slot = branch.slot
            if accepted[slot] ~= nil then accepted[slot] = false else accepted[slot] = quest end
        end
    end
    return accepted
end

local function inspect(target, accepted)
    local status, owned = app.Character.itemOwnership(target.slot.slot, target.piece.item)
    local quest = accepted[target.slot]
    local counts = quest and quest.failed == false and quest.task == false
        and app.Forever.exchangeObjectives(quest.id, target.slot.exchange.items, target.token)
    local tokens = app.Forever.itemCount(target.token.item)
    return { target = target, status = status, owned = owned, tokens = tokens,
        tokenTotal = tokens == 0 and app.Forever.itemCount(target.token.item, true) or nil,
        quest = quest, counts = counts }
end

local function canFollow(row)
    return row.owned == false and (row.counts
        or (E.integer(row.tokens) and (row.tokens > 0
            or (row.quest == nil and (row.target.slot.drop ~= nil or (row.tokenTotal or 0) > 0)))))
end

local function usesItem(stepKey, item)
    local base = key(item)
    return stepKey == base or (type(stepKey) == "string" and stepKey:sub(1, #base + 1) == base .. ":")
end

function TierSets.clear(state)
    local item = state.prefs.tierItem
    if state.prefs.goal == "tier" then state.prefs.goal = nil end
    if item and usesItem(state.pinned, item) then state.pinned = nil end
    state.prefs.tierItem, state.prefs.tierQuest, state.prefs.tierRewardPending = nil, nil, nil
end

function TierSets.select(state, snapshot, option)
    if option == "clear" then TierSets.clear(state) return true end
    local target = byItem[tonumber(option)]
    if not (target and snapshot.compatible and E.value(snapshot, "unsafe") == false
        and target.class == E.value(snapshot, "class") and state.prefs.content ~= "pvp"
        and canFollow(inspect(target, acceptedExchanges(snapshot)))) then
        return false
    end
    TierSets.clear(state)
    state.prefs.goal, state.prefs.tierItem = "tier", target.piece.item
    for deferred in pairs(state.later) do
        if usesItem(deferred, target.piece.item) then state.later[deferred] = nil end
    end
    return true
end

local function activeTarget(state, snapshot)
    if state.prefs.content == "pvp" then return end
    if state.prefs.goal == "tier" then return byItem[state.prefs.tierItem] end
    local id, saved = app.GearPlan.tierPin(state, snapshot)
    return byItem[id], saved
end

function TierSets.observeQuest(state, snapshot, id, rewarded)
    local target, saved = activeTarget(state, snapshot)
    if not target then return end
    if saved then
        local exchange = saved.tierExchange
        if type(exchange) == "table" and exchange.quest == id then exchange.rewarded = rewarded or nil end
    elseif state.prefs.tierQuest == id then
        state.prefs.tierRewardPending = rewarded or nil
    end
end

function TierSets.matchesCraft(recipe)
    local target = byCraft[recipe.output]
    local craft = target and target.piece.crafted
    if not craft or not recipe.native or recipe.id ~= craft.spell or recipe.profession ~= craft.profession
        or recipe.outputPerCraft ~= 1 then return false end
    for id, count in pairs(craft.inputs) do
        if recipe.inputs[id] ~= count then return false end
    end
    for id in pairs(recipe.inputs) do
        if not craft.inputs[id] then return false end
    end
    return true
end

function TierSets.isCraftedPiece(id)
    return byCraft[id] ~= nil
end

local function readyCraft(snapshot, item)
    local recipe = snapshot.selectedRecipe
    if recipe and recipe.output == item and snapshot.recipes and snapshot.recipes[recipe.id]
        and TierSets.matchesCraft(recipe) then return recipe end
end

local function promoteHyjalQuests(candidates, goal, detail)
    for _, quest in ipairs(candidates) do
        if seedQuests[quest.quest] and quest.content ~= "pvp" and not quest.fallback and not quest.conflict
            and quest.point and quest.point.map == seed.vendor.map
            and (quest.phase == "objectives" or quest.phase == "turnIn" or quest.ordinaryPickup) then
            quest.progressionGoal, quest.content = goal, "pve"
            quest.reason = quest.reason .. "\n" .. detail
        end
    end
end

function TierSets.requestCraft(state, snapshot, option)
    local item = tonumber(option)
    local target = byCraft[item]
    if not (target and snapshot.compatible and E.value(snapshot, "unsafe") == false
        and target.class == E.value(snapshot, "class") and state.prefs.content ~= "pvp") then return false end
    local recipe = readyCraft(snapshot, item)
    local _, owned = app.Character.itemOwnership(target.slot.slot, item)
    if not recipe or owned ~= false or not snapshot.carried or snapshot.carried[item] ~= 0 then return false end
    local wanted = state.craft
    if wanted and wanted.artisan and wanted.id == recipe.id and wanted.output == item
        and state.prefs.goal == "professions" and not (state.progress[wanted.key] or {}).client then return true end
    if not app.Professions.request(state, snapshot, recipe.id, 1) then return false end
    state.craft.artisan, state.craft.gear = true, nil
    state.prefs.goal = "professions"
    return true
end

local function reconcileCraft(state, snapshot, class, wanted)
    local target = byCraft[wanted.output]
    if not target or target.class ~= class or wanted.id ~= target.piece.crafted.spell or wanted.target ~= 1 then return end
    local _, owned = app.Character.itemOwnership(target.slot.slot, wanted.output)
    if owned then
        app.State.record(state, wanted.key, "client",
            app.Journal.entry({ title = target.piece.name, item = wanted.output, label = "Crafted piece acquired" },
                snapshot.serverTime, snapshot.dailyWindow))
        if wanted.artisanReturn ~= nil then state.prefs.goal = wanted.artisanReturn or nil end
    end
end

local function artisanRank(slots, profession)
    for _, skill in pairs(slots or {}) do
        if skill and skill.id == profession then return skill.rank end
    end
end

function TierSets.selectPattern(state, snapshot, option)
    if option == "clear" then
        local wanted = state.tierPattern
        if state.prefs.goal == "tierpattern" then state.prefs.goal = wanted and wanted.priorGoal end
        state.tierPattern = nil
        return true
    end
    local item = tonumber(option)
    local target = byCraft[item]
    if not (target and snapshot.compatible and E.value(snapshot, "unsafe") == false
        and target.class == E.value(snapshot, "class") and state.prefs.content ~= "pvp") then return end
    local _, owned = app.Character.itemOwnership(target.slot.slot, item)
    local rank = artisanRank(app.Character.professionSlots(), target.piece.crafted.profession)
    if owned ~= false or not rank or rank < artisan.skill then return end
    local prior = state.prefs.goal
    if prior == "tierpattern" then prior = state.tierPattern and state.tierPattern.priorGoal end
    state.tierPattern = { item = item, priorGoal = prior }
    state.prefs.goal, state.later["tierpattern:" .. item] = "tierpattern", nil
    return true
end

local function patternQuote(id)
    local F = app.Forever
    local read, field = F.read, F.field
    local merchant = F.plain(MerchantFrame)
    if F.creatureID("npc") ~= patternVendor.id
        or read(field(merchant, "IsVisible", "function"), merchant) ~= true then return end
    local count, offer = read(GetMerchantNumItems)
    if not E.integer(count) or count > 120 then return false end
    for index = 1, count do
        local link = read(GetMerchantItemLink, index)
        local _, item = app.Gear.itemReference(link)
        if item == id then
            local row = F.plain(read(C_MerchantFrame and C_MerchantFrame.GetItemInfo, index))
            if offer or type(row) ~= "table" or type(row.currencyID) ~= "nil" or type(row.spellID) ~= "nil"
                or field(row, "price", "number") ~= 0 or field(row, "stackCount", "number") ~= 1
                or field(row, "hasExtendedCost", "boolean") ~= true or read(GetMerchantItemCostInfo, index) ~= 1 then return false end
            local kind, reagent, amount = F.merchantCostTerm(index, 1)
            if kind ~= "Item" or reagent ~= essence or read(GetMerchantItemLink, index) ~= link then return false end
            local stock = field(row, "numAvailable", "number")
            offer = { link = link, cost = amount,
                purchasable = (stock == -1 or (E.integer(stock) and stock > 0))
                    and field(row, "isPurchasable", "boolean") == true and field(row, "isUsable", "boolean") == true,
                affordable = read(CanAffordMerchantItem, index) == true }
        end
    end
    return offer or false
end

local function capturePattern(state, snapshot, context, class, slots)
    if state.prefs.goal ~= "tierpattern" or state.prefs.content == "pvp" then
        context.tierPatternKnowledge = nil
        return
    end
    local wanted = state.tierPattern
    local target = type(wanted) == "table" and byCraft[wanted.item]
    if not target or target.class ~= class then return end
    local F, craft = app.Forever, target.piece.crafted
    local _, owned = app.Character.itemOwnership(target.slot.slot, craft.item)
    if owned then TierSets.selectPattern(state, snapshot, "clear") return end
    local current = { target = target, rank = artisanRank(slots, craft.profession), owned = owned }
    snapshot.tierPattern = current
    if owned ~= false or not current.rank or current.rank < artisan.skill then return end

    if context.trade then
        local known = app.Character.ownRecipeKnowledge(craft.profession, craft.spell)
        local previous = context.tierPatternKnowledge
        if known == true or not (previous and previous.target == wanted and previous.learned) then
            context.tierPatternKnowledge = known ~= nil and { target = wanted, learned = known } or nil
        end
    end
    local known = context.tierPatternKnowledge
    if known and known.target == wanted then current.learned = known.learned end
    local stock = state.craft
    current.existing = stock and not (state.progress[stock.key] or {}).client
    local recipe = readyCraft(snapshot, craft.item)
    if recipe then
        current.learned = true
        if not current.existing and not app.State.isPaused(state) and TierSets.requestCraft(state, snapshot, craft.item) then
            state.craft.artisanReturn = wanted.priorGoal or false
            snapshot.nativeRecipe = recipe
            app.Character.captureCraftOutputRoom(snapshot, state.craft)
            state.tierPattern, snapshot.tierPattern = nil, nil
            return
        end
    end
    if current.learned == true then return end
    current.carried = F.itemCount(craft.pattern)
    if current.carried and current.carried > 0 then
        current.usable = F.read(C_Item and C_Item.IsUsableItem, craft.pattern) == true
        return
    end
    if current.carried == 0 then current.stored = F.itemCount(craft.pattern, true) end
    if current.learned ~= false or current.stored ~= 0 or current.existing then return end
    if target.slot.slot == "LegsSlot" then
        current.standing = F.reputationStanding(seed.factionID)
        current.standingRequired = artisan.legPatternStanding
    end
    if context.merchant then current.offer = patternQuote(craft.pattern) end
end

function TierSets.patternLearned(state, context, spell)
    local wanted = state.prefs.goal == "tierpattern" and state.tierPattern
    local target = type(wanted) == "table" and byCraft[wanted.item]
    if target and spell == target.piece.crafted.spell then
        context.tierPatternKnowledge = { target = wanted, learned = true }
    end
end

function TierSets.patternTravelReady(snapshot)
    local found = snapshot.tierPattern
    return found and found.learned == false and found.carried == 0 and found.stored == 0 and not found.existing
        and (not found.standingRequired or (found.standing and found.standing >= found.standingRequired.rank))
end

function TierSets.patternCandidate(state, snapshot, candidates)
    local found = snapshot.tierPattern
    if not found or state.prefs.goal ~= "tierpattern" then return end
    local target, craft = found.target, found.target.piece.crafted
    local profession = artisan.professions[tostring(craft.profession)]
    local step = { key = "tierpattern:" .. craft.item, goal = "tierpattern", content = "pve", priority = 3,
        title = craft.patternName, item = craft.pattern, itemName = craft.patternName,
        label = "Check tier pattern", destination = craft.patternName, reason = "Find the recipe for " .. target.piece.name .. ".",
        evidence = "Reviewed Artisan pattern and current character or merchant state" }
    if found.owned ~= false then
        step.reason = "Confirm whether the selected crafted piece is already equipped or stored."
    elseif not found.rank or found.rank < artisan.skill then
        step.label, step.destination = "Check profession rank", profession
        step.reason = "This recipe requires " .. profession .. " " .. artisan.skill .. "."
    elseif found.learned == true then
        step.label = found.existing and "Review existing craft" or "Select tier recipe"
        step.reason = found.existing and "The recipe is learned. Your existing stock goal is still active."
            or ("Select the learned recipe for " .. target.piece.name .. " in your own " .. profession .. " window.")
    elseif found.carried and found.carried > 0 then
        step.label = found.usable and "Learn tier recipe" or "Check tier pattern"
        step.reason = "The selected recipe item is in your bags. Learning and crafting are separate steps."
    elseif found.carried == nil or found.stored ~= 0 then
        step.label = found.stored and found.stored > 0 and "Retrieve tier pattern" or "Check pattern storage"
        step.reason = "Check your bags and bank for the exact recipe item."
    elseif found.learned ~= false then
        step.label, step.destination = "Open profession", profession
        step.reason = "Open your own profession window to confirm whether you know this recipe."
    elseif found.existing then
        step.label = "Review existing craft"
        step.reason = "Your existing stock goal remains active and may need these materials."
    elseif not TierSets.patternTravelReady(snapshot) then
        step.label, step.destination = "Check Hyjal standing", seed.faction
        step.reason = "Aisarra's published leg patterns require " .. found.standingRequired.name .. "."
        step.priority = 0
        if found.standing then
            promoteHyjalQuests(candidates, "tierpattern", "This quest contributes toward the pattern's Guardians of Hyjal standing.")
        end
    elseif type(found.offer) == "table" then
        local offer = found.offer
        local available, resource = app.Forever.handInStock(snapshot, state.prefs, essence)
        local reagentName = artisan.materials[tostring(essence)]
        step.itemLink = offer.link
        step.reason = "Aisarra asks for " .. offer.cost .. " " .. reagentName .. " for the recipe."
        if E.integer(available) then step.reason = step.reason .. " You have " .. available .. " available after reserves." end
        if not offer.purchasable then
            step.label = "Check pattern requirements"
        elseif not available then
            step.label = "Check carried essence"
        elseif available < offer.cost then
            step.label = "Gather more essence"
        elseif not offer.affordable then
            step.label = "Check pattern requirements"
        elseif not app.Character.hasGeneralBagSpace() then
            step.label = "Check bag space"
        else
            step.label, step.costs = "Buy tier pattern", { [resource] = offer.cost }
        end
    else
        step.label, step.destination = "Check pattern stock", patternVendor.name
        step.reason = "Check the selected pattern with Aisarra at the Summit of Eternity. The current merchant offer confirms access and cost."
        local position = E.value(snapshot, "position")
        if position and position.map ~= patternVendor.map then
            step.label, step.destination = "Reach Mount Hyjal", artisan.zone
        elseif found.offer == nil and position then
            local point = app.Forever.mapPoint(patternVendor.map, patternVendor.x, patternVendor.y, patternVendor.id)
            step.worldPin = point
            local distance = app.Routes.distance(position, point)
            if state.prefs.sessionSeconds and (not distance or distance > app.Routes.arrivalRange) then
                step.label = "Check play time"
            else
                step.point, step.travelLabel = point, "Find Aisarra"
            end
        end
    end
    return step
end

local function stopSeed(state)
    if state.prefs.goal == "seedpod" then state.prefs.goal = state.seedPodReturn end
    state.seedPodReturn = nil
    if state.pinned == seedKey then state.pinned = nil end
end

function TierSets.selectSeed(state, snapshot, option)
    if option == "clear" then stopSeed(state) return true end
    if (option and option ~= "") or not snapshot.compatible or E.value(snapshot, "unsafe") ~= false
        or state.prefs.content == "pvp" then return end
    if snapshot.seedPod and snapshot.seedPod.unlocked then return end
    if state.prefs.goal ~= "seedpod" then state.seedPodReturn = state.prefs.goal end
    state.prefs.goal, state.later[seedKey] = "seedpod", nil
    return true
end

local function seedQuote()
    local F = app.Forever
    local read, field = F.read, F.field
    local merchant = F.plain(MerchantFrame)
    if F.creatureID("npc") ~= seed.vendor.id or read(field(merchant, "IsVisible", "function"), merchant) ~= true then return end
    local count, offer = read(GetMerchantNumItems)
    if not E.integer(count) or count > 120 then return false end
    for index = 1, count do
        local link = read(GetMerchantItemLink, index)
        local _, item = app.Gear.itemReference(link)
        if item == seed.item then
            if offer then return false end
            local row = read(C_MerchantFrame and C_MerchantFrame.GetItemInfo, index)
            local price, quantity = app.Character.coinOffer(row)
            if not price or price <= 0 or quantity ~= 1 or read(GetMerchantItemLink, index) ~= link then return false end
            offer = { price = price, link = link, affordable = read(CanAffordMerchantItem, index) == true }
        end
    end
    return offer or false
end

local function captureSeed(state, snapshot, context)
    local F = app.Forever
    local unlocked = F.characterQuestCompletion(seed.flag, false)
    local profile = { unlocked = unlocked }
    snapshot.seedPod = profile
    if unlocked == true then
        if state.prefs.goal == "seedpod" then
            app.State.record(state, seedKey, "client",
                app.Journal.entry({ title = seed.name, item = seed.item, label = "Artisan Tier unlocked" },
                    snapshot.serverTime, snapshot.dailyWindow))
            stopSeed(state)
        end
        state.seedPodAwaiting = nil
        return
    end
    profile.rank, profile.remaining = F.reputationStanding(seed.factionID)
    profile.carried = F.itemCount(seed.item)
    if profile.carried == 0 then profile.stored = F.itemCount(seed.item, true) end
    if state.prefs.goal ~= "seedpod" then return end
    if profile.carried and profile.carried > 0 then
        profile.usable = F.read(C_Item and C_Item.IsUsableItem, seed.item) == true
    end
    if context.merchant then profile.offer = seedQuote() end
end

function TierSets.seedTravelReady(state, snapshot)
    local found = snapshot.seedPod
    return state.prefs.goal == "seedpod" and state.prefs.content ~= "pvp" and not state.seedPodAwaiting
        and found and found.unlocked == false and found.carried == 0 and found.stored == 0
        and found.rank and found.rank >= seed.rank
end

function TierSets.observeSeedCast(state, spell)
    if state.prefs.goal ~= "seedpod" or spell ~= seed.spell then return end
    state.seedPodAwaiting = true
    return true
end

function TierSets.seedCandidate(state, snapshot, candidates)
    local found = snapshot.seedPod
    if state.prefs.goal ~= "seedpod" or state.prefs.content == "pvp" or not found or found.unlocked then return end
    local step = { key = seedKey, title = seed.name, item = seed.item, itemName = seed.name, icon = seed.icon,
        goal = "seedpod", content = "pve", priority = 2, label = "Check tier unlock",
        reason = "The game must confirm your character's current Artisan Tier unlock.",
        evidence = "Reviewed unlock and current character state" }
    if found.unlocked ~= false then return step end
    if state.seedPodAwaiting then
        step.reason = "The Seed Pod cast finished. Waiting for the game to confirm the unlock."
    elseif found.carried and found.carried > 0 then
        local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
        local fits = not state.prefs.sessionSeconds or (remaining and remaining >= seed.castSeconds + 2)
        step.label = not fits and "Check play time" or (found.usable and "Use seed pod" or "Check seed pod")
        step.reason = "You carry the Rousing Seed Pod. Use it to unlock a second equipped Artisan Tier piece."
        if not fits then step.reason = "Allow time to use the carried Seed Pod and confirm the unlock." end
    elseif found.carried == nil or found.stored ~= 0 then
        step.label = found.stored and found.stored > 0 and "Retrieve seed pod" or "Check seed storage"
        step.reason = "Check your carried or stored Seed Pod before buying one."
    elseif not found.rank or found.rank < seed.rank then
        step.label, step.destination = "Check Hyjal standing", seed.faction
        step.priority = 0
        step.reason = "Reach Revered with the Guardians of Hyjal to buy the Seed Pod."
        if found.remaining then step.reason = step.reason .. " Next standing in " .. found.remaining .. " reputation." end
        promoteHyjalQuests(candidates, "seedpod", "This quest contributes toward the Seed Pod's Guardians of Hyjal standing.")
        return step
    elseif found.offer then
        local offer = found.offer
        local prefs, cash = state.prefs, E.value(snapshot, "cash")
        local price, reserved = offer.price, (prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
        local room = app.Character.hasGeneralBagSpace()
        step.itemLink = offer.link
        step.reason = "Rhylin offers one Seed Pod for " .. string.format("%dg %02ds %02dc",
            math.floor(price / 10000), math.floor(price / 100) % 100, price % 100) .. "."
        if not E.integer(prefs.gearBudget) or price > prefs.gearBudget or not E.integer(cash)
            or not offer.affordable or cash < reserved + price then
            step.label = "Check gear budget"
            step.reason = step.reason .. " Check your gear limit and available gold after reserves and fares."
        elseif not room then
            step.label = "Check bag space"
        else
            step.label, step.costs = "Buy seed pod", { cash = price }
        end
    else
        local position = E.value(snapshot, "position")
        step.label, step.destination = "Check seed stock", seed.vendor.name
        step.reason = "Ask Rhylin about the Seed Pod. The merchant window confirms current stock and price."
        if found.offer == nil and position and position.map == seed.vendor.map then
            local point = app.Forever.mapPoint(seed.vendor.map, seed.vendor.x, seed.vendor.y, seed.vendor.id)
            local distance = app.Routes.distance(position, point)
            step.worldPin = point
            if state.prefs.sessionSeconds and (not distance or distance > app.Routes.arrivalRange) then
                step.label = "Check play time"
                step.reason = "The map shows Rhylin. The remaining walk has no verified travel time."
            else
                step.point, step.travelLabel = point, "Find Rhylin"
            end
        elseif position and position.map ~= seed.vendor.map then
            step.label, step.destination = "Reach Mount Hyjal", "Mount Hyjal"
        end
    end
    return step
end

local function suggestedVariant(entry, profile, role, talents)
    if #entry.variants == 1 then return end
    local branches = talents and talents.dominant
    local roleSets = role and profile.roles[role]
    if role and not roleSets then return nil, "Browse variants for your chosen " .. role .. " role." end

    local allowed, choices = {}, {}
    for _, id in ipairs(roleSets or {}) do allowed[id] = true end
    for _, id in ipairs(branches and branches.sets or {}) do
        if not role or allowed[id] then choices[#choices + 1] = id end
    end

    local target = #choices == 1 and choices[1] or (roleSets and #roleSets == 1 and roleSets[1])
    if target then
        local reason = role and ("Chosen " .. role .. " role") or (branches.points .. " " .. branches.name .. " points")
        if role and branches and #choices == 0 then reason = reason .. " · active " .. branches.name .. " talents" end
        for index, variant in ipairs(entry.variants) do
            if variant.id == target then return index, reason end
        end
    end
    if branches and role then return nil, "Active " .. branches.name .. " talents. Browse " .. role .. " variants." end
    if branches then return nil, branches.name .. " has multiple set options. Browse variants." end
    if talents then return nil, "Mixed talents. Browse variants for your build." end
    return nil, "Talent points unavailable. Browse variants."
end

function TierSets.capture(state, snapshot, context, reviewing, gearReview)
    if (reviewing or state.prefs.goal == "seedpod") and snapshot.compatible and E.value(snapshot, "unsafe") == false then
        captureSeed(state, snapshot, context)
    end
    local wanted = state.craft
    local activeCraft = wanted and wanted.artisan and state.prefs.goal == "professions" and state.prefs.content ~= "pvp"
        and not (state.progress[wanted.key] or {}).client
    local followingPattern = state.prefs.goal == "tierpattern"
    if not (reviewing or state.prefs.goal == "tier" or activeCraft or followingPattern) or not snapshot.compatible
        or E.value(snapshot, "unsafe") ~= false then return end
    local class = E.value(snapshot, "class")
    local entry = catalog.classes[class]
    if not entry then return end
    local slots = (reviewing or followingPattern) and app.Character.professionSlots()
    capturePattern(state, snapshot, context, class, slots)
    if activeCraft then reconcileCraft(state, snapshot, class, wanted) end
    if not (reviewing or state.prefs.goal == "tier") then return end
    local accepted = acceptedExchanges(snapshot)
    local active, saved = activeTarget(state, snapshot)
    local tracked
    if active and active.class == class then
        tracked = inspect(active, accepted)
        if tracked.owned then
            local item = active.piece
            app.State.record(state, receiptKey(item.item), "client",
                app.Journal.entry({ title = item.name, item = item.item, label = "Tier piece acquired" },
                    snapshot.serverTime, snapshot.dailyWindow))
            if saved then
                saved.pin, saved.tierExchange = nil, nil
            else
                TierSets.clear(state)
            end
        else
            snapshot.tierPursuit = tracked
            tracked.profile = saved ~= nil
            if tracked.counts then
                local id = tracked.quest.id
                if saved then
                    local exchange = saved.tierExchange
                    if type(exchange) ~= "table" or exchange.quest ~= id then saved.tierExchange = { quest = id } end
                else
                    if state.prefs.tierQuest ~= id then state.prefs.tierRewardPending = nil end
                    state.prefs.tierQuest = id
                end
            end
            if saved then
                tracked.rewardPending = type(saved.tierExchange) == "table" and saved.tierExchange.rewarded == true
            else
                tracked.rewardPending = state.prefs.tierRewardPending
            end
            local drop = active.slot.drop
            if drop and tracked.owned == false and tracked.tokens == 0 and tracked.tokenTotal == 0 and not tracked.rewardPending
                and (tracked.quest == nil or (tracked.counts and tracked.counts[active.token.item] == false)) then
                tracked.raidKey = drop.raid
            end
        end
    end
    if not reviewing then return end

    local reviewed = (not gearReview and context.tierVariant) or (tracked and active.variant)
    local suggestion, basis
    if not reviewed then
        local role = gearReview and app.GearPlan.role(state, snapshot)
        if role == "Hybrid" and #entry.variants > 1 then
            basis = "Chosen hybrid role. Browse variants for your build."
        else
            local roleChoice = gearReview and raidRoles[role] or (not gearReview and snapshot.groupRole)
            suggestion, basis = suggestedVariant(entry, app.Pack.classTalents.classes[class], roleChoice,
                E.value(snapshot, "talentPoints"))
        end
    end
    local index = reviewed or suggestion or 1
    local profile = entry.variants[index]
    if not profile then index, profile = 1, entry.variants[1] end
    local set = { profile = profile, count = 0, variant = index, variants = #entry.variants, rows = {}, crafted = {},
        craftedCount = 0, suggested = suggestion ~= nil, basis = basis }
    for _, piece in ipairs(profile.pieces) do
        local target = byItem[piece.item]
        local row = tracked and target == active and tracked or inspect(target, accepted)
        row.selectable = state.prefs.content ~= "pvp" and canFollow(row)
        if row.owned then set.count = set.count + 1 end
        set.rows[#set.rows + 1] = row
        local craft = piece.crafted
        if craft then
            local status, owned = app.Character.itemOwnership(target.slot.slot, craft.item)
            if owned then set.craftedCount = set.craftedCount + 1 end
            local eligible = owned == false and state.prefs.content ~= "pvp"
            local learned = eligible and readyCraft(snapshot, craft.item) ~= nil
            local rank = eligible and artisanRank(slots, craft.profession)
            local pattern = eligible and not learned and rank and rank >= artisan.skill
            set.crafted[#set.crafted + 1] = { target = target, status = status, selectable = learned or pattern, pattern = pattern }
        end
    end
    snapshot.tierSet = set
end

local function exchangeDetails(row)
    local exchange = row.target.slot.exchange
    local text = { exchange.title }
    for _, part in ipairs(exchange.items) do
        local count = row.counts and (row.counts[part.item] and " 1/1" or " 0/1") or ""
        text[#text + 1] = part.name .. count .. " · " .. (part.boss or "Gordok Tribute") .. " · " .. part.dungeon
    end
    return table.concat(text, "\n")
end

function TierSets.describe(row)
    local slot, token = row.target.slot, row.target.token
    local drop = slot.drop
    local location = drop and drop.boss .. " · " .. app.Pack.raidRelease.raids[drop.raid].name
    local source = location and ("Token from " .. location .. ".") or "The token's drop source is unconfirmed."
    local stock = row.tokens == nil and "Token count unavailable."
        or row.tokens > 0 and "Token in your bags." or "No matching token in your bags."
    local description = token.name .. "\n" .. source .. "\n" .. stock .. "\n\n" .. exchangeDetails(row)
    local detail = row.quest and "Exchange accepted" or row.tokens and row.tokens > 0 and "Token in bags" or location
    return detail or "Source unconfirmed", description
end

function TierSets.describeCraft(row)
    local craft = row.target.piece.crafted
    local skill = artisan.professions[tostring(craft.profession)] .. " " .. artisan.skill
    local materials = {}
    for id, count in pairs(craft.inputs) do
        materials[#materials + 1] = artisan.materials[id] .. " × " .. count
    end
    table.sort(materials)
    return skill, craft.patternName .. "\n" .. skill .. "\nCheck the recipe with " .. artisan.vendor .. " in " .. artisan.zone
        .. ". A crafter who knows the recipe can also make this piece.\n\nMaterials\n" .. table.concat(materials, "\n")
end

local function visitGiver(step, label, travelLabel)
    step.label, step.travelLabel, step.destination = label, travelLabel, giver.name
    step.point = app.Forever.mapPoint(giver.map, giver.x, giver.y, giver.id)
    step.worldPin = step.point
end

local function readyReward(state, snapshot, step, row)
    local F, target = app.Forever, row.target
    local items, costs = target.slot.exchange.items, {}
    local function reserve(id, name, icon)
        local count, resource = F.handInStock(snapshot, state.prefs, id)
        if row.counts[id] == true and count and count >= 1 then costs[resource] = 1 return true end
        step.label, step.item, step.itemName, step.itemTexture = "Check turn-in items", id, name, icon
        step.reason = "Check the quest count, bags and protected stock for " .. name .. ".\n\n" .. step.reason
    end
    for _, item in ipairs(items) do if not reserve(item.item, item.name, item.icon) then return end end
    local token = target.token
    if row.counts[token.item] ~= nil and not reserve(token.item, token.name, token.icon) then return end
    visitGiver(step, "Review tier reward", "Return to Loren")
    step.phase, step.costs = "turnIn", costs
    step.reason = "The quest log reports this exchange ready. At Loren, check the reward for " .. target.piece.name
        .. " before choosing.\n\n" .. step.reason
end

local function missingObjective(row, snapshot)
    local instance = snapshot.setParty
    local party = instance and { map = instance.map, dungeon = instance.listing, creature = instance.creature }
    local first
    for _, part in ipairs(row.target.slot.exchange.items) do
        if row.counts[part.item] == false then
            local venue = venues[part.dungeon]
            if Quests.inDungeonWing(venue, party) or (party and party.map == venue.map
                and (not party.dungeon or party.dungeon == venue.dungeonID) and part.creature and party.creature == part.creature) then
                return part, true
            end
            first = first or part
        end
    end
    return first
end

local function guideObjective(snapshot, step, part, inside)
    local F, venue = app.Forever, venues[part.dungeon]
    local gate = Quests.weeklyEntrances[part.dungeon]
    local group = { instance = venue.map, partyLimit = venue.map == app.Pack.weeklyDungeons.commonPortal.map and 10 or 5,
        key = gate and { id = gate.item, name = gate.name } }
    step.key = step.key .. ":" .. part.dungeon
    step.groupConfirmation = true
    step.item, step.itemName, step.itemTexture = part.item, part.name, part.icon
    step.destination = part.dungeon
    if not part.boss then
        step.reason = "Review the Gordok Tribute with your party. The exact jewel loot point is unconfirmed.\n\n" .. step.reason
    end
    if not Anthion.checkGroup(snapshot, step, group, inside, true) then
        if step.entranceTarget and gate then
            local chain = Quests.attunementFor(gate.item, snapshot)
            step.item, step.itemName, step.itemTexture = gate.item, gate.name, nil
            step.attunement = gate.acquisition and gate.acquisition.id or (chain and chain.id)
        end
        return
    end
    if inside then
        step.label = part.boss and "Collect quest item" or "Check Gordok Tribute"
        step.destination = part.boss or "Gordok Tribute"
        step.phase, step.inDungeon = "objectives", true
        return
    end

    local position = E.value(snapshot, "position")
    local point, approachName, sharedGate
    if position and venue.map == app.Pack.weeklyDungeons.commonPortal.map then
        point = F.instanceEntrance(position, venue.map)
    end
    local approach = approaches[part.dungeon]
    if not point and approach then
        point, approachName = F.mapPoint(approach.map, approach.x, approach.y), approach.name
    elseif not point then
        point, approachName = F.publicDungeonApproach(venue.map)
        sharedGate = approachName ~= nil
    end
    step.dungeonVisit = app.DungeonTiming.target(venue.map, part.dungeon, venue.dungeonID, part.boss, point)
    step.label = point and (sharedGate and "Find dungeon wing" or "Enter dungeon") or "Check dungeon route"
    step.destination, step.point, step.travelLabel = approachName or part.dungeon, point, "Reach dungeon gate"
end

local function guideToken(state, snapshot, step, row)
    local token, drop = row.target.token, row.target.slot.drop
    step.item, step.itemName, step.itemTexture = token.item, token.name, token.icon
    step.label = "Check tier token"
    if not row.raidKey then
        local reason
        if row.tokens == 0 and row.tokenTotal and row.tokenTotal > 0 then
            step.label = "Retrieve tier token"
            reason = "The game counts " .. token.name .. " in storage. Move it to your bags to continue."
        elseif row.tokens == 0 and row.tokenTotal == nil then
            step.label = "Check token storage"
            reason = "Your bag count is zero. The game could not confirm storage for " .. token.name .. "."
        elseif drop then
            reason = "Check the quest and bag counts for " .. token.name .. "."
        else
            reason = "The raid drop source for " .. token.name .. " is unconfirmed."
        end
        step.reason = step.reason and (reason .. "\n\n" .. step.reason) or reason
        return
    end
    local raid = app.Pack.raidRelease.raids[row.raidKey]
    local route = app.Raids.candidate(state, snapshot, row.raidKey)
    local reason = drop.boss .. " in " .. raid.name .. " is a documented source for " .. token.name
        .. ". Check loot with your raid. Continue the exchange once the token is in your bags."
    step.key = step.key .. ":token"
    step.destination = route.destination
    step.raidRecheckAt = route.raidRecheckAt
    step.evidence = "Reviewed Forever drop source and current raid evidence"
    if snapshot.inOtherRaid then
        step.label = "Review raid target"
        reason = "You are in a different raid. Review this target after your current run.\n\n" .. reason
    elseif snapshot.raidTracking == raid.map and app.Raids.defeatedInSave(snapshot.raidSave, drop.boss) then
        step.label = snapshot.raidInstance == raid.map and "Check token loot" or "Review raid lockout"
        reason = "Your personal save lists this boss as defeated. The matching token is still missing.\n\n" .. reason
    elseif snapshot.raidInstance == raid.map then
        local size = E.value(snapshot, "groupSize")
        if snapshot.inRaid == true and E.integer(size) and size > 1 and size <= raid.size then
            step.label, step.destination = "Seek raid token", drop.boss
            step.inDungeon = true
        else
            step.label = "Check raid group"
        end
        reason = reason .. " Follow your raid inside. No boss waypoint is confirmed."
    else
        step.label, step.point, step.travelLabel = route.label, route.point, "Reach raid entrance"
        step.attunement, step.sessionWork = route.attunement, route.sessionWork
    end
    step.reason = reason .. "\n\n" .. route.reason .. (step.reason and ("\n\n" .. step.reason) or "")
end

function TierSets.candidate(state, snapshot)
    local row = snapshot.tierPursuit
    if not row then return end
    local target = row.target
    local piece, token = target.piece, target.token
    local step = {
        key = key(piece.item), title = piece.name, item = piece.item, itemName = piece.name, itemTexture = piece.icon,
        goal = "tier", content = "pve", priority = 50, label = "Check tier token", evidence = "Current equipment and item counts",
        flightIntent = receiptKey(piece.item), groupConfirmation = false,
    }
    local drop = target.slot.drop
    step.gearActivity = drop and app.Pack.raidRelease.raids[drop.raid].name
    if row.profile then
        step.progressionGoal, step.gearProfileTarget, step.gearAcquisition = "gear", true, step.key
        step.gearTarget = { item = piece.item, itemName = piece.name }
    end
    if row.owned == nil then
        step.label, step.reason = "Check tier piece", "The game could not confirm whether you already have " .. piece.name .. "."
    elseif row.rewardPending then
        step.label = "Check tier reward"
        step.reason = "The exchange was turned in. Check for " .. piece.name .. " in your equipment or inventory."
    elseif row.quest ~= nil then
        step.label, step.reason = "Check tier quest", exchangeDetails(row)
        if row.quest and row.counts then
            local quest = row.quest
            step.key, step.quest = step.key .. ":" .. quest.id, quest.id
            step.evidence = "Current quest log and matching Forever quest items"
            if quest.ready == true then
                readyReward(state, snapshot, step, row)
            elseif quest.ready == false and quest.complete == false then
                local part, inside = missingObjective(row, snapshot)
                if part then
                    guideObjective(snapshot, step, part, inside)
                elseif row.counts[token.item] == false then
                    guideToken(state, snapshot, step, row)
                end
            end
        else
            step.reason = "Check the active exchange and its current item requirements in the quest log.\n\n" .. step.reason
        end
    elseif row.tokens == nil then
        step.reason = "The game could not read your carried " .. token.name .. " count."
    elseif row.tokens == 0 then
        guideToken(state, snapshot, step, row)
    else
        visitGiver(step, "Check tier exchange", "Visit Loren")
        step.evidence = "Matching carried token and reviewed Forever giver location"
        step.reason = "Bring your " .. token.name .. " to Loren at the tower mailbox in Mount Hyjal. "
            .. "Check the offered quest and confirm that the reward is " .. piece.name .. " before choosing."
        step.reason = step.reason .. "\n\n" .. exchangeDetails(row)
    end
    return step
end

function TierSets.gearCandidates(state, snapshot, candidates)
    local set = snapshot.tierSet
    if not set or state.prefs.goal == "tier" then return end
    for _, row in ipairs(set.rows) do
        if row.owned == false and row ~= snapshot.tierPursuit then
            local target = row.target
            local source, detail = TierSets.describe(row)
            local drop = target.slot.drop
            local activity = drop and app.Pack.raidRelease.raids[drop.raid].name
            local step = {
                key = key(target.piece.item), goal = "tier", progressionGoal = "gear", content = "pve",
                item = target.piece.item, itemName = target.piece.name, itemTexture = target.piece.icon,
                title = target.piece.name, label = "Review tier token",
                priority = row.tokens and row.tokens > 0 and 2 or (row.selectable and 0 or -1),
                gearActivity = activity,
                gearPinnable = row.selectable,
                gearPlanReviewOnly = state.prefs.goal ~= "gear" or snapshot.tierPursuit ~= nil,
                phase = "verify", fallback = true,
                reason = detail .. (row.selectable and "\nPin this piece in your Raid gear plan to follow it."
                    or "\nFollow this exchange once the matching token or quest is available."),
                evidence = "Reviewed Forever tier exchange and current item counts",
            }
            if row.tokens and row.tokens > 0 then
                visitGiver(step, "Check tier exchange", "Visit Loren")
            elseif activity then
                step.destination = source
            end
            candidates[#candidates + 1] = step
        end
    end
end
