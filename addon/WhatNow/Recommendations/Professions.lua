local _, app = ...
local Professions = {}
app.Professions = Professions
local E = app.Evidence
local recipes, recipeNames, producers = {}, {}, {}
for _, recipe in ipairs(app.Pack.recipes) do
    recipes[recipe.id], producers[recipe.output] = recipe, recipe
    recipeNames[recipe.name:lower()] = recipe
end
Professions.recipes = recipes
Professions.choices = app.Pack.professionChoices
Professions.transmutes = {}
local transmutation = app.Pack.alchemyTransmutes
for _, id in ipairs(transmutation.recipes) do Professions.transmutes[id] = recipes[id] end
local shaker = app.Pack.saltShaker
local refinedSalt = recipes[shaker.recipe]
local primarySkillGoals = app.Pack.primarySkillGoals.profiles
local gatheringSkillGoals = app.Pack.gatheringSkill.profiles
local gatheringSites = {}
for _, herb in ipairs(app.Pack.herbalism.herbs) do
    for _, site in ipairs(herb.sites) do gatheringSites[site.id] = site end
end
for _, catalog in ipairs({ app.Pack.mining, app.Pack.skinning }) do
    for _, site in ipairs(catalog.areas) do gatheringSites[site.id] = site.point end
end
local choiceNames, primarySkills, trainerProfiles = {}, {}, {}
for name in pairs(Professions.choices) do choiceNames[#choiceNames + 1] = name end
for _, skill in ipairs(app.Pack.professionReview.primarySkills) do primarySkills[skill] = true end
for _, profiles in ipairs({primarySkillGoals, gatheringSkillGoals}) do
    for _, profile in pairs(profiles) do
        primarySkills[profile.skillLine] = true
        trainerProfiles[profile.skill], trainerProfiles[profile.skillLine] = profile, profile
    end
end
table.sort(choiceNames)

local function skillProfile(option)
    if option == "fishing" then return app.Pack.fishingSkill end
    local choice = Professions.choices[option]
    return primarySkillGoals[option] or gatheringSkillGoals[option] or (choice and choice.artisan and choice)
end

function Professions.skillChoice(state)
    local target = state and state.skillTarget
    if state and state.prefs.goal == "skill" and type(target) == "table" and type(target.key) == "string"
        and E.integer(target.rank) and target.rank >= 1 and target.rank <= 300 then
        local choice = skillProfile(target.profession)
        if choice then return choice, target end
    end
end

function Professions.chooseSkill(state, option, rank)
    local _, previous = Professions.skillChoice(state)
    if option == "clear" then
        if state.prefs.goal == "skill" then state.prefs.goal = previous and previous.priorGoal end
        if previous and state.pinned == previous.key then state.pinned = nil end
        state.skillTarget = nil
        return true
    end
    local choice = skillProfile(option)
    if not choice or state.prefs.content == "pvp"
        or not E.integer(rank) or rank < 1 or rank > 300 then return end
    if previous and previous.profession == option and previous.rank == rank then
        state.later[previous.key] = nil
        return true
    end
    local priorGoal = state.prefs.goal
    if priorGoal == "skill" then priorGoal = previous and previous.priorGoal end
    if previous and state.pinned == previous.key then state.pinned = nil end
    state.serial = state.serial + 1
    state.skillTarget = { profession = option, rank = rank, key = "skill:" .. state.serial, priorGoal = priorGoal }
    state.prefs.goal = "skill"
    return true
end

function Professions.resource(id)
    return "bag:" .. id
end

function Professions.recipeForRequest(value, selected)
    if not value then return end
    local id = value:match("^%d+$") and tonumber(value)
    return recipes[id] or recipeNames[value:lower()] or (selected and selected.id == id and selected)
end

function Professions.stockRecipe(wanted, observed)
    if not wanted then return end
    local recipe = recipes[wanted.id]
    if wanted.profession and (not recipe or recipe.profession ~= wanted.profession) then
        recipe = observed and observed.id == wanted.id and observed.profession == wanted.profession and observed
    end
    if recipe and (not wanted.output or wanted.output == recipe.output)
        and (not wanted.artisan or app.TierSets.matchesCraft(recipe))
        and (not wanted.cenarion or app.Cenarion.matchesCraft(wanted, recipe)) then return recipe end
end

function Professions.craftCount(recipe, outputs)
    return math.min(recipe.rollingCooldown and 1 or 10, math.ceil(outputs / (recipe.outputPerCraft or 1)))
end

function Professions.usesMaterial(recipe, item)
    local itemKey = tostring(item)
    if recipe.inputs[itemKey] then return true end
    for input in pairs(recipe.inputs) do
        local producer = producers[tonumber(input)]
        if producer and producer.inputs[itemKey] then return true end
    end
    return false
end

function Professions.request(state, snapshot, id, quantity)
    local recipe = Professions.recipeForRequest(tostring(id), snapshot.selectedRecipe)
    if not recipe or not E.integer(quantity) or quantity < 1 or quantity > 10 then return false end
    local present = snapshot.carried and snapshot.carried[recipe.output]
    if not E.integer(present) then return false end
    local offer = snapshot.craftEquipment
    local gear = quantity == 1 and present == 0 and offer and offer.recipe == recipe and not offer.owned
    state.serial = state.serial + 1
    state.craft = { id = id, output = recipe.output, target = present + quantity,
        key = "stock:" .. state.serial, gear = gear or nil, profession = recipe.native and recipe.profession or nil,
        inputs = recipe.native and recipe.inputs or nil }
    state.prefs.goal = gear and "gear" or "professions"
    state.prefs.professionFocus = nil
    return true
end

function Professions.stockCosts(state, snapshot, recipe, quantity, retained)
    local costs, deficit = {}, {}
    local protected = state.prefs.materialReserve or {}
    local possible = quantity
    retained = retained or {}
    for id, input in pairs(recipe.inputs) do
        local key = Professions.resource(id)
        local available = E.value(snapshot, key)
        if not E.integer(available) then return end
        local count = input * quantity
        local keep = retained[key] or 0
        local shortage = count + keep - available
        possible = math.min(possible, math.floor(math.max(0, available - keep) / input))
        if shortage > 0 then
            local item = tonumber(id)
            local carried = snapshot.carried and snapshot.carried[item]
            if not E.integer(carried) then return end
            local replenish = math.max(0, (protected[item] or 0) - carried)
            deficit[#deficit + 1] = { id = item, count = shortage + replenish }
        end
        costs[key] = count
    end
    table.sort(deficit, function(a, b) return a.id < b.id end)
    return costs, deficit, possible
end

local function inputValue(snapshot, recipe, quantity)
    local prices = snapshot.materialVendor or {}
    local total = 0
    for id, perCraft in pairs(recipe.inputs) do
        local price = prices[tonumber(id)]
        if price == nil then return "\nVendor value for this batch is unavailable." end
        total = total + price * perCraft * quantity
    end
    if total > 9007199254740991 then return "\nVendor value for this batch is unavailable." end
    return "\nVendor value of the ingredients used is " .. total .. " copper."
end

local function skillForChoice(choice, slots, english)
    if not choice.primary then return slots[choice.rosterSlot] end
    for slot = 1, 2 do
        local skill = slots[slot]
        if skill and (skill.id == choice.skill or skill.id == choice.skillLine
            or (english and skill.name == choice.name)) then return skill end
    end
    for slot = 1, 2 do
        local skill = slots[slot]
        if skill == nil or (skill and not english and not primarySkills[skill.id]) then return end
    end
    return false
end

function Professions.skillGoalAvailable(state, snapshot, option)
    if option == "clear" then return true end
    if state.prefs.content == "pvp" then return false end
    local profile = primarySkillGoals[option] or gatheringSkillGoals[option]
    if not profile or not snapshot.professionSlots then return true end
    return skillForChoice(profile, snapshot.professionSlots, false) ~= false
end

function Professions.replacementChoice(prefs, snapshot)
    local choice = Professions.choices[prefs.professionFocus]
    local slots = snapshot.professionSlots
    if prefs.goal == "professions" and choice and choice.primary and slots and slots[1] and slots[2]
        and skillForChoice(choice, slots, snapshot.englishProfessionNames) == false then return choice end
end

local function describeTraining(step, state, snapshot, choice, learning, offer)
    if not offer or offer.unavailable or offer.opensPrimary ~= (learning and choice.primary) then
        step.reason = step.reason .. "\nVisit the appropriate trainer to check its current rank offer."
        return
    end
    local prefs = state.prefs
    local price = offer.cost
    step.reason = step.reason .. "\nThe open trainer offers the rank for " .. price .. " copper."
    local cash = E.value(snapshot, "cash")
    local protected = (prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    if not E.integer(cash) then
        step.reason = step.reason .. " Check your current cash."
    elseif price + protected > cash then
        step.reason = step.reason .. " Your cash reserve and any outstanding fare leave too little to train."
    elseif not E.integer(prefs.trainingBudget) or price > prefs.trainingBudget then
        step.reason = step.reason .. " Set or review your cap with /whatnow trainingbudget copper."
    else
        step.label = (learning and "Learn " or "Train ") .. choice.name
        step.costs = { cash = price }
        step.reason = step.reason .. " This fits your training cap and cash reserve."
    end
end

local function materialCash(state, snapshot)
    local cash = E.value(snapshot, "cash")
    if E.integer(cash) then
        return cash - (state.prefs.cashReserve or 0) - app.Budget.outstandingFare(state.flight)
    end
end

local function spendingCheck(cash, cap, price)
    if cash == nil then return " Check your current cash." end
    if price > cash then return " Your cash reserve and any outstanding fare leave too little to buy." end
    if not E.integer(cap) or price > cap then return " Set or review your cap with /whatnow materialbudget copper." end
end

local function retainedProfession(skill, established, wanted)
    local text = "Keep " .. skill.title .. " " .. skill.rank .. "/" .. skill.cap .. " to preserve your training."
    local stockRecipe = wanted and recipes[wanted.id]
    local craftSkill = wanted and (wanted.profession or (stockRecipe and stockRecipe.profession))
    if wanted and not craftSkill then
        for _, choice in pairs(Professions.choices) do
            if choice.primary and choice.recipe == wanted.id then craftSkill = choice.skill end
        end
    end
    local protectsCraft = craftSkill == skill.id
    local examples = {}
    for _, recipe in ipairs(established and established.recipes or {}) do
        if #examples < 3 then examples[#examples + 1] = recipe.name end
        if wanted and wanted.id == recipe.id then protectsCraft = true end
    end
    if #examples > 0 then text = text .. " Recipes seen in your profession include " .. table.concat(examples, ", ") .. "." end
    if protectsCraft then text = text .. " Your saved craft uses this profession." end
    for _, item in ipairs(established and established.gear or {}) do
        text = text .. " Equipped " .. item.name .. " requires " .. skill.name .. " " .. item.rank .. "."
    end
    return text
end

local function deploymentRequirement(choice, recipe)
    return recipe.name .. " requires " .. choice.name .. " " .. choice.minimumUseRank .. " to deploy."
end

local function replacementDetail(state, snapshot, choice, recipe)
    local slots = snapshot.professionSlots
    local retained = snapshot.professionReplacement and snapshot.professionReplacement.retained or {}
    local wanted = state.craft
    if wanted and (state.progress[wanted.key] or {}).client then wanted = nil end
    local text = "Learning " .. choice.name .. " for " .. recipe.name .. " uses a primary slot."
        .. " Replacing a profession gives up its skill and learned recipe access."
    for index = 1, 2 do
        local skill = slots[index]
        text = text .. "\n\n" .. retainedProfession(skill, retained[skill.id], wanted)
    end

    local offer = snapshot.training
    if offer and offer.opensPrimary then
        text = text .. "\n\nThe open trainer lists " .. offer.cost .. " copper for the first rank."
    end
    if choice.patternSkill then
        text = text .. " Learning this recipe requires " .. choice.name .. " " .. choice.patternSkill .. " and its recipe item."
        local pattern = E.value(snapshot, Professions.resource(choice.pattern))
        if pattern and pattern > 0 then text = text .. " You carry the recipe item." end
    end
    text = text .. " Check the remaining training and recipe costs in the game."
    local costs, deficit = Professions.stockCosts(state, snapshot, recipe, 1)
    if costs and #deficit == 0 then
        text = text .. "\nYour carried materials cover one craft after the recipe is learned."
    end

    if choice.minimumUseRank then
        return text .. "\n\n" .. deploymentRequirement(choice, recipe)
            .. " Ask a qualified engineer in your group to deploy one while you keep both professions."
    end
    local available = E.value(snapshot, Professions.resource(recipe.output))
    local market = snapshot.professionMarket
    if available and available > 0 then
        text = text .. "\n\nKeep both professions and use the " .. recipe.name .. " already available in your bags."
    elseif market and market.item == recipe.output then
        local blocker = spendingCheck(materialCash(state, snapshot), state.prefs.materialBudget, market.price)
        text = text .. "\n\nTo keep both skills, compare one " .. recipe.name .. " for " .. market.price
            .. " copper in the open Auction House listing."
            .. (blocker or " This price fits your material cap and protected funds.")
    else
        text = text .. "\n\nCheck a current listing for " .. recipe.name .. " if you want the item while keeping both professions."
    end
    return text
end

local function assessment(state, snapshot)
    local choices, slots = Professions.choices, snapshot.professionSlots or {}
    local focus = state.prefs.professionFocus
    local choice = choices[focus]
    local summary = {}
    for slot = 1, 7 do
        local skill = slots[slot]
        if skill then summary[#summary + 1] = skill.title .. " " .. skill.rank .. "/" .. skill.cap end
    end
    local step = {
        key = choice and ("profession:" .. focus) or "profession:assessment",
        goal = "professions", title = choice and choice.name, label = "Review professions", priority = 0,
        reason = #summary > 0 and ("Current skills include " .. table.concat(summary, ", ") .. ".")
            or "Open your profession book to check current skills.",
        evidence = "Current profession slots and trainer availability",
    }
    if not choice then
        step.reason = step.reason .. "\nUse /whatnow profession followed by " .. table.concat(choiceNames, ", ") .. "."
        return step
    end
    local skill = skillForChoice(choice, slots, snapshot.englishProfessionNames)
    local recipe = recipes[choice.recipe]
    if skill == nil then
        step.label = "Check professions"
        step.reason = step.reason .. "\nConfirm your " .. choice.name .. " skill and profession slots."
    elseif skill == false and choice.primary and slots[1] and slots[2] then
        step.label = "Keep professions"
        step.reason = replacementDetail(state, snapshot, choice, recipe)
    elseif skill == false then
        step.label = "Check trainer"
        step.reason = step.reason .. "\n" .. (choice.primary and "A primary slot is available." or choice.name .. " uses its own secondary slot.")
            .. " This path supports " .. recipe.name .. " after the recipe and materials are confirmed."
        describeTraining(step, state, snapshot, choice, true, snapshot.training)
    else
        step.reason = step.reason .. "\nKeep " .. choice.name
            .. ". Open your profession window and use Stock in Settings to choose a verified recipe."
        local observed = snapshot.recipes and snapshot.recipes[recipe.id]
        if observed and observed.ready then
            local costs, deficits = Professions.stockCosts(state, snapshot, recipe, 1)
            if costs and #deficits == 0 then
                step.reason = step.reason .. " Current bag stock covers one craft of " .. recipe.name
                    .. " after protected materials."
                    .. inputValue(snapshot, recipe, 1)
            end
        end
        if skill.rank == skill.cap then
            step.label = "Review training"
            describeTraining(step, state, snapshot, choice, false, snapshot.training)
        end
    end
    if choice.minimumUseRank and step.label ~= "Keep professions" then
        step.reason = step.reason .. "\n" .. deploymentRequirement(choice, recipe)
    end
    return step
end

local function describeCommodityPurchase(step, state, snapshot, market, quantity)
    local linen = market.item == app.Pack.linen.item
    local material = linen and "linen" or (step.itemName or ("item " .. market.item))
    local ask = app.Economy.commodityAsk(market, quantity)
    local quote = market.quote
    step.label, step.destination = linen and "Review linen prices" or "Review material prices", nil
    if linen then step.itemName = "Linen Cloth" end
    if ask then
        step.reason = step.reason .. "\nThe open Auction House lists " .. quantity .. " " .. material .. " for " .. ask
            .. " copper in total. Check the current checkout to confirm the price."
    else
        step.reason = step.reason .. "\nA listing estimate is unavailable for " .. quantity .. " " .. material .. "."
    end
    if not quote or quote.quantity ~= quantity then return end
    local price = quote.price
    step.label = linen and "Review linen purchase" or "Review material cost"
    step.evidence = "Verified recipe, current bag stock and auction checkout"
    step.reason = step.reason .. "\nCurrent checkout may cost up to " .. price .. " copper for " .. quantity
        .. " " .. material .. "."
    local check = spendingCheck(materialCash(state, snapshot), state.prefs.materialBudget, price)
    if check then
        step.reason = step.reason .. check
    else
        step.label, step.costs = linen and "Buy linen" or "Buy materials", { cash = price }
        step.reason = step.reason .. " This fits your cap. Choose in the Auction House and collect the materials."
    end
end

local function betterMaterialOffer(candidate, previous)
    if not previous then return true end
    if candidate.ready ~= previous.ready then return candidate.ready end
    if candidate.fits ~= previous.fits then return candidate.fits end
    if candidate.coverage ~= previous.coverage then return candidate.coverage > previous.coverage end
    if candidate.price ~= previous.price then return candidate.price < previous.price end
    return candidate.quantity < previous.quantity
end

local function bestMaterialOffer(offers, missing, spending)
    local best
    for _, offer in ipairs(offers or {}) do
        local fits = offer.fittingBundles ~= nil
        local wanted = math.min(offer.fittingBundles or offer.bundles, math.ceil(missing.count / offer.bundle))
        local affordable = 0
        if fits and offer.affordable and spending and spending >= 0 then
            affordable = offer.price == 0 and wanted or math.min(wanted, math.floor(spending / offer.price))
        end
        local bundles = affordable > 0 and affordable or wanted
        local quantity, price = bundles * offer.bundle, bundles * offer.price
        if price <= 9007199254740991 then
            local candidate = {
                name = offer.name, quantity = quantity, price = price, coverage = math.min(quantity, missing.count),
                item = missing.id, itemLink = offer.link,
                ready = affordable > 0, required = missing.count, fits = fits, usesCarriedStack = offer.usesCarriedStack,
            }
            if betterMaterialOffer(candidate, best) then best = candidate end
        end
    end
    return best
end

local function merchantMaterialOffer(state, snapshot, deficits)
    local merchant = snapshot.materialMerchant
    if not merchant then return end
    local cash, cap = materialCash(state, snapshot), state.prefs.materialBudget
    local spending = cash and E.integer(cap) and math.min(cash, cap)
    local offer
    for _, missing in ipairs(deficits) do
        local candidate = bestMaterialOffer(merchant.offers[missing.id], missing, spending)
        if candidate and candidate.ready then return candidate end
        if candidate and (not offer or (candidate.fits and not offer.fits)) then offer = candidate end
    end
    return offer
end

local function describeMerchantMaterials(step, state, snapshot, offer)
    step.item, step.itemLink, step.itemName = offer.item, offer.itemLink, offer.name
    step.evidence = "Verified recipe, current bag stock and open merchant offer"
    step.reason = "The open merchant offers " .. offer.quantity .. " " .. offer.name .. " for " .. offer.price .. " copper."
    if offer.quantity < offer.required then
        step.reason = step.reason .. " This covers part of the shortage."
    end
    if offer.usesCarriedStack then
        step.reason = step.reason .. " This amount fits the matching stack in your bags."
    end
    if offer.ready then
        step.label, step.costs = "Buy materials", { cash = offer.price }
        step.reason = step.reason .. " Buy it from the merchant if you choose. Your carried count will update the plan."
    elseif not offer.fits then
        step.label = "Check bag space"
        step.reason = step.reason .. " Check for room for a complete bundle in a matching stack or a free general bag slot."
    else
        step.label = "Review vendor materials"
        local reason = spendingCheck(materialCash(state, snapshot), state.prefs.materialBudget, offer.price)
        step.reason = step.reason .. (reason or " Check whether the merchant currently allows the purchase.")
    end
    return step
end

local function describeBank(step, snapshot, deficits)
    local bank = snapshot.materialBank
    if not bank then return false end
    local blocked
    for _, missing in ipairs(deficits) do
        local stack = bank.stacks[missing.id]
        if stack and stack.quantity then
            local item = (snapshot.itemNames or {})[missing.id] or ("item " .. missing.id)
            step.item, step.itemName = missing.id, item
            step.flightIntent = nil
            step.evidence = "Open character bank and current bag stock"
            step.label = "Retrieve materials"
            local destination = bank.emptySlot and "to your bags" or "into its matching carried stack"
            step.reason = "Move " .. math.min(stack.quantity, missing.count) .. " " .. item
                .. " from your character bank " .. destination .. ". Any remaining shortage will be checked again."
            return true
        end
        if stack and not blocked then blocked = missing.id end
    end
    return false, blocked
end

local function checkBankRoom(step, snapshot, id)
    local item = (snapshot.itemNames or {})[id] or ("item " .. id)
    step.item, step.itemName = id, item
    step.flightIntent = nil
    step.evidence = "Open character bank and current bag stock"
    step.label = "Check bag space"
    step.reason = "Your character bank has " .. item .. ". Check for room in a matching stack or a free general bag slot."
    return step
end

local function checkCraftRoom(step, recipe)
    step.item, step.itemName = recipe.output, recipe.name
    step.flightIntent = nil
    step.label = "Check bag space"
    step.reason = "Check your regular bags for space to hold " .. recipe.name .. ". The recipe is ready."
    step.evidence = "Open recipe and current bag space"
    return step
end

local function fitCraftBatch(outputRoom, possible, outputPerCraft)
    if not E.integer(outputRoom) then return end
    local fit = math.min(possible, math.floor(outputRoom / (outputPerCraft or 1)))
    if fit > 0 then return fit end
end

local function fitCraftWindow(step, state, snapshot, seconds, batch)
    if state.prefs.sessionSeconds == nil then return batch end
    local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
    local reason
    if not remaining then
        reason = "Your remaining play time is unavailable."
    elseif not E.finite(seconds) or seconds < 0 then
        reason = "The current recipe's cast duration is unavailable."
    elseif remaining < seconds + 2 then
        reason = "Your remaining play time cannot fit this craft."
    end
    if reason then
        step.label, step.reason, step.craftBatch = "Check play time", reason, nil
        return
    end
    local fit = seconds == 0 and 1 or math.min(batch, math.floor((remaining - 2) / seconds))
    if E.finite(snapshot.observedAt) then
        local recheck = snapshot.observedAt + remaining - math.ceil(seconds * fit + 2) + 1
        step.recipeRecheckAt = math.min(step.recipeRecheckAt or recheck, recheck)
    end
    return fit
end

-- Review only. Leave ownership, stock targets and reservations untouched.
function Professions.gearPreview(state, snapshot, step)
    local recipe = step.craftRecipe
    local retained, inputs = {}, {}
    for key, count in pairs(recipe.inputs) do
        local id = tonumber(key)
        if (snapshot.uncertainDeliveries or {})[id] then return end
        retained[Professions.resource(id)] = (snapshot.questHandInItems or {})[id]
        local name = snapshot.itemNames[id]
        if not name then return end
        inputs[#inputs + 1] = count .. " x " .. name
    end
    local _, _, possible = Professions.stockCosts(state, snapshot, recipe, 1, retained)
    local seconds = snapshot.recipes[recipe.id].castSeconds
    if possible ~= 1 or not fitCraftWindow(step, state, snapshot, seconds, 1) then return end
    table.sort(inputs)
    step.reason = step.reason .. "\nUses " .. table.concat(inputs, ", ") .. "."
        .. inputValue(snapshot, recipe, 1)
    if seconds then
        step.reason = step.reason .. string.format("\nAllow %d seconds including the cast and a two-second buffer.", math.ceil(seconds + 2))
    end
    return step
end

local leatherworking = app.Pack.leatherworkingSkill
local legacyCrafts = { [164] = true, [165] = true, [171] = true, [197] = true, [202] = true, [333] = true }
local colorPriority = { Orange = 1, Yellow = 2, Green = 3 }
local auctioneers, suppliers = {}, {}
local recipeShopping = app.Pack.recipeShopping
for _, shop in ipairs(recipeShopping.auctioneers) do auctioneers[shop.map] = shop end
for _, shop in ipairs(recipeShopping.suppliers) do
    local city = suppliers[shop.map] or {}
    suppliers[shop.map] = city
    for _, item in ipairs(shop.items) do
        local choices = city[item] or {}
        city[item] = choices
        choices[#choices + 1] = shop
    end
end
local patternVendors = {}
for _, stage in ipairs(leatherworking.stages) do
    if stage.vendors and stage.basePrice then patternVendors[stage.pattern] = stage end
end
local cooking = Professions.choices.cooking
patternVendors[cooking.artisanPattern.item] = { vendors = cooking.artisan, basePrice = cooking.artisanPattern.price }
local patternSuppliers = app.Pack.patternSuppliers
for _, seller in ipairs(patternSuppliers.suppliers) do
    for _, item in ipairs(seller.items) do
        local source = patternVendors[item] or { vendors = {}, basePrice = patternSuppliers.prices[tostring(item)] }
        source.vendors[seller.faction] = seller
        patternVendors[item] = source
    end
end

local function itemName(id)
    local F = app.Forever
    return leatherworking.materials[tostring(id)]
        or F.name(F.read(C_Item and C_Item.GetItemNameByID, id)) or ("Item " .. id)
end

local function coins(amount)
    local absolute = math.abs(amount)
    return (amount < 0 and "-" or "") .. string.format("%dg %02ds %02dc",
        math.floor(absolute / 10000), math.floor(absolute / 100) % 100, absolute % 100)
end

local function currentPatternOffer(context, snapshot, seller, item, cash, cap)
    if not context.merchant then return end
    local quote, status = app.Character.merchantItemQuote(snapshot, seller, item)
    if not status then return end
    if not quote then
        if status == "soldOut" then return { label = "Pattern sold out", note = "The vendor shows zero in stock." } end
        return { label = "Check pattern stock", note = "The current shop listing could not be confirmed." }
    end
    local offer = { price = quote.price, link = quote.link }
    local stock = quote.stock == -1 and "Unlimited stock" or (quote.stock .. " in stock")
    local cost = "Shop price " .. coins(quote.price) .. ". " .. stock .. "."
    local spending = spendingCheck(cash, cap, quote.price)
    if spending then
        offer.label, offer.note = "Check spending limits", cost .. spending
    elseif not quote.affordable then
        offer.label, offer.note = "Check available gold", cost .. " The vendor could not confirm affordability."
    elseif quote.room ~= true then
        offer.label, offer.note = "Check bag space", cost .. " Check that you have a free bag slot."
    else
        offer.label, offer.note = "Buy pattern", cost
    end
    return offer
end

local function currentPatternAuction(snapshot, item, cash, cap)
    local auction = snapshot.patternAuction
    if not auction or auction.item ~= item then return end
    local price = auction.price
    if not price then
        return { label = "Check auction listings", note = "No current single-pattern buyout was confirmed." }
    end
    local spending = spendingCheck(cash, cap, price)
    return { price = price, label = spending and "Check spending limits" or nil,
        note = "Observed buyout " .. coins(price) .. "." .. (spending or "") }
end

local function milestoneCost(recipe, state, snapshot, prices, attempts, reagents, retained)
    attempts = attempts or 1
    local function quote(id)
        if prices[id] == nil then prices[id] = app.Auction.cachedPrice(tonumber(id)) or false end
        return prices[id] or nil
    end
    local cost, outlay, stockKnown, missing, materials, costs = 0, 0, true, {}, {}, {}
    local ids = {}
    for id in pairs(recipe.inputs) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b) return tonumber(a) < tonumber(b) end)
    for _, id in ipairs(ids) do
        local count, name = recipe.inputs[id] * attempts, itemName(tonumber(id))
        materials[#materials + 1] = count .. " " .. name
        local item = tonumber(id)
        local available, resource = app.Forever.handInStock(snapshot, state.prefs, item)
        local keep = retained and retained[resource] or 0
        local need = available and math.max(0, count + keep - available)
        local reserve = (state.prefs.materialReserve or {})[item]
        if need and need > 0 and reserve and reserve > 0 then
            local carried = (snapshot.carried or {})[item] or app.Forever.itemCount(item)
            need = E.integer(carried) and (need + math.max(0, reserve - carried)) or nil
        end
        local usable = available and math.max(0, available - keep)
        stockKnown = stockKnown and need ~= nil
        costs[resource] = count
        if need and need > 0 then missing[#missing + 1] = need .. " " .. name end
        local auction, bundle = quote(id), recipeShopping.vendorPrices[id]
        local vendor = bundle and bundle.price / bundle.quantity
        local price = auction and vendor and math.min(auction, vendor) or auction or vendor
        local vendorBundles = bundle and need and math.ceil(need / bundle.quantity)
        local vendorOutlay = vendorBundles and vendorBundles * bundle.price
        local auctionOutlay = auction and need and auction * need
        local viaVendor = vendorOutlay and (not auctionOutlay or vendorOutlay <= auctionOutlay)
        local purchase = viaVendor and vendorOutlay or auctionOutlay
        if reagents then
            reagents[#reagents + 1] = { item = item, name = name, available = usable,
                each = recipe.inputs[id], required = count, missing = need,
                vendorOutlay = vendorOutlay, auctionOutlay = auctionOutlay,
                vendorBundle = bundle and bundle.quantity,
                vendorQuantity = vendorBundles and vendorBundles * bundle.quantity }
        end
        cost = cost and price and cost + count * price
        if need ~= 0 then outlay = outlay and purchase and outlay + purchase end
    end
    local sale = recipe.output and quote(tostring(recipe.output))
    if sale then sale = sale * (recipe.outputPerCraft or 1) * attempts end
    return {
        cost = cost, sale = sale, spread = sale and cost and sale - cost or nil, outlay = outlay,
        stockKnown = stockKnown, missing = missing, materials = table.concat(materials, ", "), costs = costs,
    }
end

local function cheaperOffer(a, b)
    if a.pending ~= b.pending then return a.pending == true end
    if a.firstOutlay ~= b.firstOutlay then return (a.firstOutlay or math.huge) < (b.firstOutlay or math.huge) end
    if a.spread ~= b.spread then return (a.spread or -math.huge) > (b.spread or -math.huge) end
    return a.pattern < b.pattern
end

local function addLearningOffer(rows, opportunity, channel, cost, shop, estimates, attempts, spendable, live, selectedAuction)
    if cost == nil and not live and not selectedAuction then return end
    local point = shop and not live and app.Forever.mapPoint(shop.map, shop.x, shop.y, shop.npc) or nil
    if shop and not live and not point then return end
    local batch = cost and attempts or 1
    while batch > 1 do
        local estimate = estimates[batch]
        if estimate.outlay and estimate.outlay + cost <= spendable and estimate.spread
            and (estimate.spread > cost or (cost > 0 and estimate.spread == cost)) then break end
        batch = batch - 1
    end
    local estimate = estimates[batch]
    local firstOutlay = cost and estimates[1].outlay and estimates[1].outlay + cost
    local outlay = cost and estimate.outlay and estimate.outlay + cost
    local net = cost and estimate.spread and estimate.spread - cost
    local perCraft = estimates[1].spread
    local canEstimateRecovery = cost and cost > 0 and E.finite(perCraft)
    local recovery = canEstimateRecovery and perCraft > 0 and math.ceil(cost / perCraft) or nil
    if not E.finite(recovery) then recovery = nil end
    local reason
    if live and live.label and live.label ~= "Buy pattern" then
        reason = live.label
    elseif cost == nil then
        reason = "Check auction listings"
    elseif not outlay then
        reason = "Material estimate incomplete"
    elseif outlay > spendable then
        reason = "Check spending limits"
    elseif not net then
        reason = "Sale estimate incomplete"
    elseif net <= 0 then
        reason = "No estimated profit"
    end
    local price = cost and coins(cost) or "unknown"
    if channel == "vendor" and cost then price = price .. (live and " (shop)" or " est.") end
    if channel == "auction" and cost then price = price .. (live and " (auction)" or " (cached)") end
    local craft, pattern = opportunity.craft, opportunity.pattern
    rows[#rows + 1] = {
        channel = channel, pattern = pattern.pattern, patternName = itemName(pattern.pattern),
        name = craft.recipe.name, color = craft.color, batch = batch, price = price, live = live,
        pending = live and live.pending,
        materials = estimate.cost and coins(estimate.cost), sale = estimate.sale and coins(estimate.sale),
        spread = net, net = net and ((net > 0 and "+" or "") .. coins(net)),
        source = shop and shop.name, point = point, review = reason,
        firstOutlay = firstOutlay, firstCash = firstOutlay and coins(firstOutlay),
        upfront = outlay and coins(outlay),
        recoveryCrafts = recovery, recoveryBeyondBatch = recovery and recovery > attempts,
        noRecovery = canEstimateRecovery and perCraft <= 0,
    }
end

local function learningOffers(step, opportunities, context, snapshot, state, rank, target, remaining, cash, cap, prices)
    if not (opportunities and #opportunities > 0) then return end
    local faction, position = E.value(snapshot, "faction"), E.value(snapshot, "position")
    local ah = position and auctioneers[position.map]
    if not ah or ah.faction ~= faction then
        ah = faction == "Alliance" and auctioneers[1453] or (faction == "Horde" and auctioneers[1454])
    end
    local options = { bags = {}, auction = {}, vendor = {} }
    local selected = context.recipeLearning
    if selected and selected.key ~= step.key then selected = nil end
    local spendable = math.min(cash or 0, cap or math.huge)
    local deliveries = type(state.skillPatternDeliveries) == "table" and state.skillPatternDeliveries or {}
    for _, opportunity in ipairs(opportunities) do
        local craft, pattern = opportunity.craft, opportunity.pattern
        local item = pattern.pattern
        local boundary = craft.color == "Orange" and pattern.yellow or pattern.gray
        local attempts = math.min(5, math.floor((math.min(boundary, target) - rank) / craft.skillUps))
        if state.prefs.sessionSeconds then
            attempts = craft.seconds and remaining and math.min(attempts, math.floor((remaining - 2) / craft.seconds)) or 0
        end
        if attempts > 0 then
            local carried = app.Forever.handInStock(snapshot, state.prefs, item)
            if carried ~= nil then
                local owned = app.Forever.itemCount(item)
                if E.integer(owned) and owned > 0 then deliveries[item] = nil end
                local estimates = {}
                for batch = 1, attempts do
                    estimates[batch] = milestoneCost(craft.recipe, state, snapshot, prices, batch)
                end
                if carried > 0 then
                    addLearningOffer(options.bags, opportunity, "bags", 0, nil, estimates, attempts, spendable)
                elseif E.integer(deliveries[item]) and deliveries[item] > 0 then
                    addLearningOffer(options.auction, opportunity, "auction", nil, nil, estimates, attempts, spendable,
                        { pending = true, label = "Check auction mail", note = "The game confirmed this purchase. Check your mail and bags for the pattern." })
                elseif owned == 0 then
                    local stage = patternVendors[item]
                    local seller = stage and faction and (stage.vendors[faction] or stage.vendors.Both)
                    if pattern.tradable and ah then
                        local live = currentPatternAuction(snapshot, item, cash, cap)
                        local price
                        if live then price = live.price else price = app.Auction.cachedPrice(item) end
                        local selectedAuction = selected and selected.channel == "auction" and selected.pattern == item
                        addLearningOffer(options.auction, opportunity, "auction", price, ah,
                            estimates, attempts, spendable, live, selectedAuction)
                    end
                    if seller then
                        local live = currentPatternOffer(context, snapshot, seller, item, cash, cap)
                        local price = stage.basePrice
                        if live then price = live.price end
                        addLearningOffer(options.vendor, opportunity, "vendor", price, seller,
                            estimates, attempts, spendable, live)
                    end
                end
            end
        end
    end
    local offers = {}
    local recentlyViewed = context.learningOptions
    if recentlyViewed and recentlyViewed.key ~= step.key then recentlyViewed = nil end
    for _, channel in ipairs({ "bags", "auction", "vendor" }) do
        local rows = options[channel]
        if #rows > 0 then
            table.sort(rows, cheaperOffer)
            local wanted = selected and (selected.channel == channel or channel == "bags") and selected.pattern
                or (recentlyViewed and recentlyViewed[channel])
            local index = 1
            for candidate, offer in ipairs(rows) do
                if offer.pattern == wanted then index = candidate break end
            end
            local offer = rows[index]
            if #rows > 1 then offer.nextPattern = rows[index % #rows + 1] end
            offers[#offers + 1] = offer
        end
    end
    if #offers > 0 then step.recipeLearning = offers end
end

local function resumePatternDelivery(step, milestone, state, context)
    local deliveries = state.skillPatternDeliveries
    if type(deliveries) ~= "table" or not next(deliveries) then return end
    local selected = context.recipeLearning
    if selected and selected.key ~= step.key then selected = nil end
    local manual = context.manualSkillRecipe
    if not selected and manual and manual.key == step.key then return end
    local viewed = context.learningOptions
    local alternate = viewed and viewed.key == step.key and viewed.auction
    local pending, carried, multiple
    for _, pattern in ipairs(app.Pack.recipeItems[tostring(milestone.profession)] or {}) do
        local item = pattern.pattern
        if pattern.tradable and E.integer(deliveries[item]) and deliveries[item] > 0 then
            local owned = app.Forever.itemCount(item)
            if owned and owned > 0 then
                deliveries[item] = nil
            elseif (selected and selected.channel == "auction" and selected.pattern == item)
                or (not selected and (not alternate or alternate == item)) then
                if pending then multiple = true end
                pending, carried = pattern, owned
            end
        end
    end
    if not pending or multiple then return end
    local offers = step.recipeLearning or {}
    local index = #offers + 1
    for i, offer in ipairs(offers) do
        if offer.pending and offer.pattern == pending.pattern then
            step.pendingRecipeLearning = offer
            return
        end
        if offer.channel == "auction" then index = i end
    end
    local patternName = itemName(pending.pattern)
    local recipe = recipes[pending.recipe]
    local label = carried == 0 and "Check auction mail" or "Check pattern bags"
    local offer = {
        channel = "auction", pattern = pending.pattern, patternName = patternName, name = recipe and recipe.name or patternName,
        pending = true, review = label, live = { label = label, note = "The purchase was confirmed. Check mail and bags for the pattern." },
        nextPattern = offers[index],
    }
    offers[index] = offer
    step.recipeLearning, step.pendingRecipeLearning = offers, offer
end

function Professions.nextLearningOption(step, context, channel, pattern)
    for _, offer in ipairs(step and step.recipeLearning or {}) do
        if offer.channel == channel and offer.pattern == pattern and offer.nextPattern then
            local browsed = context.learningOptions
            if not browsed or browsed.key ~= step.key then browsed = { key = step.key } end
            browsed[channel] = offer.nextPattern.pattern
            context.learningOptions = browsed
            if context.recipeLearning and context.recipeLearning.pattern == pattern then context.recipeLearning = nil end
            return
        end
    end
end

function Professions.selectRecipeLearning(step, context, channel, pattern)
    if not step then return end
    for _, offer in ipairs(step.recipeLearning or {}) do
        if offer.channel == channel and offer.pattern == pattern then
            local previous = context.recipeLearning
            if previous and previous.key == step.key and previous.pattern == pattern
                and (previous.channel == channel or channel == "bags") then
                context.recipeLearning = nil
            elseif not offer.review then
                context.recipeLearning = { key = step.key, channel = channel, pattern = pattern }
                context.recipeShopping = nil
            end
            return
        end
    end
end

function Professions.clearPatternDelivery(step, state, context, pattern)
    for _, offer in ipairs(step and step.recipeLearning or {}) do
        if offer.pattern == pattern and offer.pending then
            state.skillPatternDeliveries[pattern] = nil
            if context.recipeLearning and context.recipeLearning.pattern == pattern then context.recipeLearning = nil end
            return
        end
    end
end

function Professions.guideRecipeLearning(step, context, snapshot, refresh)
    local chosen = context.recipeLearning
    local pending = step and step.pendingRecipeLearning
    if pending and (not chosen or chosen.key ~= step.key) then
        chosen = { key = step.key, channel = "auction", pattern = pending.pattern }
        context.recipeLearning = chosen
    end
    if not chosen then return end
    if step and step.key == chosen.key then
        for _, offer in ipairs(step.recipeLearning or {}) do
            local auctionCheck = offer.channel == "auction" and offer.point
            if offer.pattern == chosen.pattern and (not offer.review or offer.live or auctionCheck)
                and (offer.channel == chosen.channel or offer.channel == "bags") then
                offer.selected = true
                step.item, step.itemName = offer.pattern, offer.patternName
                step.point, step.worldPin = offer.point, offer.point
                step.destination = offer.source or offer.patternName
                step.label = offer.channel == "bags" and "Learn pattern"
                    or (offer.channel == "vendor" and "Check pattern stock" or "Check auction listings")
                if offer.channel == "bags" and not (offer.live or offer.pending) then step.bagAction = offer.pattern end
                step.travelLabel = offer.channel == "vendor" and "Find pattern vendor" or "Find auction house"
                step.shopping = "Learn " .. offer.name .. " for skill gains. Check price and availability."
                if offer.pending then
                    step.label, step.shopping = offer.live.label, offer.live.note
                    if step.label == "Check auction mail" then app.Mail.guidePattern(step, snapshot, context, refresh) end
                elseif offer.live then
                    if offer.channel == "auction" then
                        step.destination = offer.patternName
                        step.label = offer.live.label or (offer.review and "Review pattern costs" or "Review pattern offer")
                        step.shopping = offer.live.note
                        if offer.review and offer.review ~= offer.live.label then
                            step.shopping = step.shopping .. " " .. offer.review .. "."
                        end
                    else
                        local review = offer.review and offer.live.label == "Buy pattern"
                        step.itemLink = offer.live.link
                        step.label = review and "Review pattern costs" or offer.live.label
                        step.shopping = offer.live.note .. (review and (" " .. offer.review .. ".") or "")
                    end
                end
                return true
            end
        end
    end
    context.recipeLearning = nil
end

local function localReagentStop(source, faction, position, vendor)
    if not source or source.faction ~= faction then return end
    local point = app.Forever.mapPoint(source.map, source.x, source.y, source.npc)
    local distance = app.Routes.distance(position, point)
    if distance then
        return { name = source.name, point = point, npc = source.npc, vendor = vendor }, distance
    end
end

function Professions.describeRecipe(step, state, snapshot, shopping)
    local recipe = step and step.craftRecipe
    if not recipe then return end
    local batch = step.craftBatch or 1
    local selected = shopping and shopping.key == step.key and shopping.recipe == recipe.id and shopping
    if selected then batch = math.min(batch, selected.batch) end
    local reagents = {}
    local estimate = milestoneCost(recipe, state, snapshot, {}, batch, reagents, step.craftRetained)
    local position, faction = E.value(snapshot, "position"), E.value(snapshot, "faction")
    local auction = position and auctioneers[position.map]
    local vendors = position and suppliers[position.map]
    local outlay = 0
    for _, row in ipairs(reagents) do
        if row.missing and row.missing > 0 then
            local reviewingAuction = selected and selected.auction and selected.item == row.item
                and auction and auction.npc == selected.npc
            local auctionStop = (row.auctionOutlay or reviewingAuction) and localReagentStop(auction, faction, position, false)
            local vendorStop, closest = nil, math.huge
            for _, source in ipairs((vendors and vendors[row.item]) or {}) do
                local stop, distance = localReagentStop(source, faction, position, true)
                if stop then
                    local keep = selected and selected.item == row.item and selected.npc == stop.npc
                    if keep or distance < closest then vendorStop, closest = stop, distance end
                    if keep then break end
                end
            end
            row.stop = (reviewingAuction and auctionStop) or vendorStop or auctionStop
            if step.skillBatch and vendorStop and auctionStop then
                row.alternateStop = row.stop.vendor and auctionStop or vendorStop
            end
            local vendor = row.stop and row.stop.vendor
            if not row.stop then
                vendor = row.vendorOutlay and (not row.auctionOutlay or row.vendorOutlay <= row.auctionOutlay)
            end
            if vendor then
                row.bundle, row.buyQuantity = row.vendorBundle, row.vendorQuantity or row.missing
                row.estimatedOutlay = row.vendorOutlay
                row.channel = row.vendorOutlay and "Vendor est." or nil
            else
                row.buyQuantity, row.estimatedOutlay = row.missing, row.auctionOutlay
                row.channel = row.auctionOutlay and "AH estimate" or nil
            end
            outlay = outlay and row.estimatedOutlay and outlay + row.estimatedOutlay
        elseif row.missing ~= 0 then
            outlay = nil
        end
    end
    step.recipeCard = { item = recipe.output, spell = step.spell, texture = step.spellTexture,
        name = recipe.name, reagents = reagents, batch = batch, skillBatch = step.skillBatch ~= nil,
        spaceBlocked = step.craftSpaceBlocked,
        enchantTarget = step.enchantTarget, enchantReplace = step.enchantReplace,
        alternative = step.craftAlternative,
        color = step.craftColor, rank = step.craftRank, cost = batch > 0 and estimate.cost and coins(estimate.cost),
        spread = batch > 0 and estimate.spread and ((estimate.spread > 0 and "+" or "") .. coins(estimate.spread)),
        outlay = outlay and outlay > 0 and coins(outlay) or nil }
end

function Professions.selectShopping(step, context, item, alternate)
    if not (step and step.recipeCard) then return end
    for _, row in ipairs(step.recipeCard.reagents) do
        local stop = row.stop
        if alternate then stop = row.alternateStop end
        if row.item == item and stop then
            local previous = context.recipeShopping
            if previous and previous.item == item and previous.npc == stop.npc then
                context.recipeShopping = nil
                context.recipeShoppingDeferred = step.craftRecipe.id
            else
                context.recipeShopping = { key = step.key, recipe = step.craftRecipe.id,
                    item = item, npc = stop.npc, batch = step.recipeCard.batch,
                    auction = step.skillBatch ~= nil and not stop.vendor, requested = true }
                context.recipeShoppingDeferred = nil
            end
            return
        end
    end
end

function Professions.guideSkillBank(step, bank)
    if not bank then return end
    local card, ready, blocked = step.recipeCard
    for _, row in ipairs(card.reagents) do
        local stack = bank.stacks[row.item]
        if stack then
            row.stop, row.alternateStop = nil, nil
            row.bank = { quantity = stack.quantity and math.min(row.missing, stack.quantity), tab = stack.tab, slot = stack.slot }
            if row.bank.quantity then ready = ready or row else blocked = blocked or row end
        end
    end
    local chosen = ready or blocked
    if not chosen then return end
    card.outlay = nil
    step.item, step.itemName, step.destination = chosen.item, chosen.name, "Personal bank"
    step.spell, step.spellTexture = nil, nil
    step.evidence = "Open character bank and current bag stock"
    if ready then
        local row = ready.bank
        local source = row.tab and (row.tab .. ", slot " .. row.slot) or "your personal bank"
        step.label = "Retrieve materials"
        step.reason = "Move " .. row.quantity .. " " .. chosen.name .. " from " .. source
            .. " to your bags for " .. step.craftRecipe.name .. "."
        local remaining = chosen.missing - row.quantity
        if remaining > 0 then step.reason = step.reason .. " The batch still needs " .. remaining .. " more after this transfer." end
    else
        step.label = "Check bag space"
        step.reason = "Your personal bank has " .. chosen.name .. ". Make room in your bags to withdraw it."
    end
    return true
end

local function shoppingCash(plan, state, snapshot)
    local cash = materialCash(state, snapshot)
    return cash and cash - (plan.reservations.cash or 0)
end

local function reserveShopping(plan, state, snapshot, price)
    local protected = (state.prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    if not app.Planner.reserve(snapshot, plan.reservations, { cash = price }, protected) then return false end
    local step = plan.current
    step.costs = step.costs or {}
    step.costs.cash = (step.costs.cash or 0) + price
    return true
end

local function updateShoppingOutlay(card, chosen, outlay)
    card.outlay = nil
    if not outlay then return end
    for _, row in ipairs(card.reagents) do
        if row ~= chosen and row.missing ~= 0 then
            if not row.estimatedOutlay then return end
            outlay = outlay + row.estimatedOutlay
        end
    end
    if outlay <= 9007199254740991 then card.outlay = coins(outlay) end
end

local function liveReagentShopping(plan, state, snapshot, chosen, quote, status)
    local step, card = plan.current, plan.current.recipeCard
    step.interacting, card.outlay = true, nil
    chosen.buyQuantity, chosen.bundle = nil, nil
    if not quote then
        local soldOut = status == "soldOut"
        chosen.live = soldOut and "Sold out" or "Offer unconfirmed"
        step.label = soldOut and "Reagent sold out" or "Check vendor stock"
        step.shopping = step.shopping .. (soldOut and " The shop shows zero in stock."
            or " The current coin offer could not be confirmed.")
        return
    end

    local cash, cap = shoppingCash(plan, state, snapshot), state.prefs.materialBudget
    local spending = cash and E.integer(cap) and math.min(cash, cap)
    local offer = bestMaterialOffer({ quote }, { id = chosen.item, count = chosen.missing }, spending)
    if not offer then
        chosen.live = "Offer unconfirmed"
        step.shopping = step.shopping .. " The current purchase amount could not be confirmed."
        return
    end
    chosen.live, chosen.bundle, chosen.buyQuantity = coins(offer.price), quote.bundle, offer.quantity
    step.itemLink = offer.itemLink
    step.shopping = step.shopping .. " Shop offers " .. offer.quantity .. " for " .. chosen.live .. "."
    if quote.bundle > 1 then step.shopping = step.shopping .. " Bundles of " .. quote.bundle .. "." end
    if quote.stock ~= -1 then step.shopping = step.shopping .. " " .. quote.stock .. " in stock." end
    if offer.coverage < chosen.missing then step.shopping = step.shopping .. " This covers part of the shortage." end

    if offer.ready and reserveShopping(plan, state, snapshot, offer.price) then
        step.label, chosen.shopReady = "Buy materials", true
    elseif not offer.fits then
        step.label = "Check bag space"
        step.shopping = step.shopping .. " Make room for a complete bundle."
    else
        step.label = "Review vendor materials"
        step.shopping = step.shopping .. (spendingCheck(cash, cap, offer.price) or " Check whether the shop allows the purchase.")
    end

    local bundles = math.ceil(chosen.missing / quote.bundle)
    if quote.stock == -1 or quote.stock >= bundles * quote.bundle then
        updateShoppingOutlay(card, chosen, bundles * quote.price)
    end
end

local function liveAuctionShopping(plan, state, snapshot, chosen)
    local step, market = plan.current, snapshot.skillMarket
    step.interacting, chosen.buyQuantity, chosen.bundle = true, nil, nil
    if not market or market.item ~= chosen.item then
        step.recipeCard.outlay = nil
        chosen.live = "Select reagent"
        step.shopping = step.shopping .. " Open this reagent's commodity listing."
        return
    end

    local ask = app.Economy.commodityAsk(market, chosen.missing)
    local quote = market.quote
    local exact = quote and quote.quantity == chosen.missing
    local outlay = exact and quote.price or ask
    updateShoppingOutlay(step.recipeCard, chosen, outlay)
    if ask then
        chosen.live = "Est. " .. coins(ask)
        step.label = "Review auction prices"
        step.shopping = step.shopping .. " Current listings total " .. coins(ask) .. "."
    else
        chosen.live = "Listings unconfirmed"
    end
    if not exact then
        if quote then step.label = "Check auction quantity" end
        step.shopping = step.shopping .. " Review the checkout for exactly " .. chosen.missing .. "."
        return
    end

    chosen.live = "Checkout up to " .. coins(quote.price)
    step.shopping = step.shopping .. " Current checkout may cost up to " .. coins(quote.price) .. "."
    local blocked = spendingCheck(shoppingCash(plan, state, snapshot), state.prefs.materialBudget, quote.price)
    if not blocked and reserveShopping(plan, state, snapshot, quote.price) then
        step.label, chosen.shopReady, chosen.buyQuantity = "Buy materials", true, chosen.missing
    else
        step.label = "Review auction price"
        step.shopping = step.shopping .. (blocked or " Check your available coin.")
    end
end

function Professions.shoppingGuidance(plan, context, snapshot, state)
    local step = plan.current
    if not (step and step.recipeCard) then return end
    local limited = state.prefs.sessionSeconds ~= nil
    local recipe, wanted = step.craftRecipe.id, context.recipeShopping
    if context.recipeShoppingDeferred ~= recipe then context.recipeShoppingDeferred = nil end
    local chosen, selected
    if wanted and step.key == wanted.key and recipe == wanted.recipe then
        for _, row in ipairs(step.recipeCard.reagents) do
            if row.item == wanted.item and row.stop and row.stop.npc == wanted.npc then
                chosen, selected = row, wanted
                break
            end
        end
    end
    if not chosen and not limited and not context.recipeShoppingDeferred and step.label == "Gather craft materials" then
        local position, closest = E.value(snapshot, "position"), math.huge
        for _, row in ipairs(step.recipeCard.reagents) do
            local distance = row.stop and app.Routes.distance(position, row.stop.point)
            if distance and distance < closest then chosen, closest = row, distance end
        end
    end
    if not chosen then
        context.recipeShopping = nil
        return
    end
    local stop = chosen.stop
    local auction = step.skillBatch ~= nil and not stop.vendor
    local carried = auction and app.Forever.itemCount(chosen.item) or nil
    local delivery = auction and selected and selected.deliveryTarget
    if delivery and carried and carried >= delivery then delivery = nil end
    context.recipeShopping = { key = step.key, recipe = recipe, item = chosen.item,
        npc = stop.npc, batch = step.recipeCard.batch, auction = auction, carried = carried,
        requested = selected and selected.requested,
        checkoutStock = auction and selected and selected.checkoutStock or nil, deliveryTarget = delivery }
    step.point, step.worldPin, step.destination = stop.point, stop.point, stop.name
    step.label = stop.vendor and "Check vendor stock" or "Check auction listings"
    step.travelLabel = stop.vendor and "Find reagent vendor" or "Find auction house"
    step.item, step.itemName = chosen.item, chosen.name
    step.recipeCard.shoppingItem = chosen.item
    step.shopping = "Need " .. chosen.missing .. " " .. chosen.name .. "."
    if delivery then
        step.interacting, step.recipeCard.outlay = true, nil
        step.label, chosen.live, chosen.buyQuantity = "Check auction delivery", "Delivery pending", nil
        chosen.alternateStop = nil
        step.shopping = step.shopping .. " The auction reports a purchase. Check delivery and your bags."
        return
    end
    if auction and snapshot.skillAuctionVisible then
        liveAuctionShopping(plan, state, snapshot, chosen)
        return
    end
    if step.skillBatch and context.merchant and stop.vendor then
        local quote, status = app.Character.merchantReagentQuote(snapshot, stop.point, chosen.item)
        if status then
            liveReagentShopping(plan, state, snapshot, chosen, quote, status)
            return
        end
    end
    if chosen.bundle and chosen.bundle > 1 then
        step.shopping = step.shopping .. " Allow " .. chosen.buyQuantity .. " in bundles of " .. chosen.bundle .. "."
    end
    step.shopping = step.shopping .. " Check current price and stock."
end

local function compareSkillRecipes(a, b)
    if a.fits ~= b.fits then return a.fits end
    if a.eligible ~= b.eligible then return a.eligible end
    if a.ready ~= b.ready then return a.ready end
    if a.priority ~= b.priority then return a.priority < b.priority end
    if a.seconds ~= b.seconds then return (a.seconds or math.huge) < (b.seconds or math.huge) end
    return a.recipe.id < b.recipe.id
end

local function lowerCostCraft(a, b)
    if a.estimate.outlay ~= b.estimate.outlay then return a.estimate.outlay < b.estimate.outlay end
    return compareSkillRecipes(a, b)
end

function Professions.nextSkillOption(step, context)
    local option = step and step.craftAlternative
    if not option then return end
    context.manualSkillRecipe = { key = step.key, recipe = option.id }
    context.recipeLearning, context.recipeShopping = nil, nil
    context.enchantApproval = nil
end

local function skillShopping(step, choice, state, snapshot, prices, skillBand, cash, cap, batchLimit)
    if not choice.fits then return end
    local limit = math.min(batchLimit, math.floor(skillBand / (choice.skillUps or 1)))
    if state.prefs.sessionSeconds ~= nil then
        local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
        limit = math.min(limit, math.floor((remaining - 2) / choice.seconds))
    end
    local budget = choice.carriedOnly and 0 or math.max(0, math.min(cash or math.huge, cap or math.huge))
    for attempts = limit, 2, -1 do
        local estimate = milestoneCost(choice.recipe, state, snapshot, prices, attempts)
        if estimate.outlay and estimate.outlay <= budget then
            fitCraftWindow(step, state, snapshot, choice.seconds, attempts)
            local lines = {
                "Materials for " .. attempts .. " attempts",
                estimate.materials,
                #estimate.missing > 0 and ("Missing  " .. table.concat(estimate.missing, ", ")) or "All materials in usable bags.",
                "Estimated outlay  " .. coins(estimate.outlay),
            }
            if estimate.cost then lines[#lines + 1] = "Est. material value  " .. coins(estimate.cost) end
            if estimate.spread then lines[#lines + 1] = "Estimated sale spread before fees  " .. coins(estimate.spread) end
            local check = estimate.outlay > 0 and spendingCheck(cash, cap, estimate.outlay)
            if check then lines[#lines + 1] = check:sub(2) end
            lines[#lines + 1] = "Cast time only. Recheck the recipe after each craft."
            return table.concat(lines, "\n"), attempts
        end
    end
end

function Professions.observeSkillCraft(step, context, castID, spell)
    local batch = context.skillBatch
    if not (batch and step and step.skillBatch == batch and spell == batch.recipe and type(castID) == "string"
        and castID ~= "" and not batch.receipts[castID]
        and not (step.craftRecipe and step.craftRecipe.equipmentEnchant)) then return end
    local remaining = batch.remaining or batch.shown
    if not remaining or remaining == 0 then return end
    batch.receipts[castID] = true
    batch.remaining = remaining - 1
    return true
end

local function skillRecipeComparison(choices, route, shopping)
    local rows = {}
    if shopping then rows = { shopping, "" } end
    if route then
        rows[#rows + 1] = "Route to 300"
        rows[#rows + 1] = route
    end
    if #choices == 0 then return table.concat(rows, "\n") end
    if route then rows[#rows + 1] = "" end
    rows[#rows + 1] = "Recipe comparison per craft"
    for index = 1, math.min(#choices, 8) do
        local choice = choices[index]
        local spread, cost = choice.estimate.spread, choice.estimate.cost
        local price = spread and ("Est. spread " .. (spread > 0 and "+" or "") .. coins(spread))
            or (cost and ("Est. materials " .. coins(cost)) or "Price incomplete")
        rows[#rows + 1] = choice.recipe.name .. "  -  " .. app.Locale.text(choice.color) .. "  -  " .. app.Locale.text(price)
    end
    rows[#rows + 1] = ""
    rows[#rows + 1] = "Auctionator prices are cached from today or yesterday. The original market is unconfirmed."
    rows[#rows + 1] = "Reviewed supplies may use undiscounted vendor prices."
    rows[#rows + 1] = "Sale estimates are before fees and deposits. An item may take time to sell."
    return table.concat(rows, "\n")
end

local function guideLeatherPattern(step, stage, recipe, state, snapshot, context, knowledge, cash, cap)
    step.item, step.itemName = stage.pattern, "Pattern: " .. recipe.name
    if not knowledge or knowledge[recipe.id] ~= false then
        step.label, step.destination = "Open Leatherworking", recipe.name
        step.reason = step.reason .. " Open your Leatherworking window to check the learned recipe, color and prices."
        return
    end
    local count = app.Forever.itemCount(stage.pattern)
    local available = app.Forever.handInStock(snapshot, state.prefs, stage.pattern)
    step.destination = step.itemName
    if available and available > 0 then
        step.label = "Learn pattern"
        step.bagAction = stage.pattern
        step.reason = step.reason .. " Use the pattern in your bags, then open Leatherworking."
    elseif count ~= 0 then
        step.label = "Check pattern"
        step.reason = step.reason .. " Check whether the pattern is accessible in your bags."
    else
        local faction = E.value(snapshot, "faction")
        local vendor = stage.vendors and (stage.vendors[faction] or stage.vendors.Both)
        if vendor then
            local live = currentPatternOffer(context, snapshot, vendor, stage.pattern, cash, cap)
            step.destination = vendor.name
            if live then
                step.label, step.itemLink, step.shopping = live.label, live.link, live.note
            else
                step.label, step.travelLabel = "Check pattern stock", "Find pattern vendor"
                step.point = app.Forever.mapPoint(vendor.map, vendor.x, vendor.y, vendor.npc)
                step.worldPin = step.point
                step.reason = step.reason .. " Check " .. step.itemName .. " at " .. vendor.name .. " in " .. vendor.zone .. "."
            end
        elseif stage.drop then
            step.label = "Find pattern"
            step.reason = step.reason .. " Check the auction house for " .. step.itemName .. " or look for "
                .. stage.drop.name .. " in " .. stage.drop.zone .. "."
        else
            step.label = "Check pattern"
        end
    end
end

local function leatherRoute(rank)
    local stage, route, from = nil, {}, rank
    for _, candidate in ipairs(leatherworking.stages) do
        if rank < candidate.stop then
            stage = stage or candidate
            route[#route + 1] = from .. " to " .. candidate.stop .. "  -  " .. recipes[candidate.recipe].name
            from = candidate.stop
        end
    end
    return stage, table.concat(route, "\n")
end

local function skillOutputFit(recipe, count, output)
    if recipe.equipmentEnchant then return count end
    local perCraft = recipe.outputPerCraft or 1
    return fitCraftBatch(app.Character.skillOutputRoom(recipe, count * perCraft, output), count, perCraft)
end

local function compareLearningCash(offers, learned, output)
    local outlay = learned.estimate.outlay
    if not (offers and learned.fits and not learned.protected and E.finite(outlay)
        and skillOutputFit(learned.recipe, 1, output)) then return end
    for _, offer in ipairs(offers) do
        for _, option in ipairs({offer, offer.nextPattern}) do
            if E.finite(option.firstOutlay) then
                local difference = option.firstOutlay - outlay
                if difference == 0 then
                    option.cashComparison = "Same est. outlay as current"
                else
                    local change = (difference > 0 and "+" or "-") .. coins(math.abs(difference))
                    option.cashComparison = "Est. first craft " .. change .. " vs current"
                end
            end
        end
    end
end

local function miningRecipeFits(choice, open, shopping, cap, output, requested)
    if not choice.fits or not choice.available then return end
    if not requested and (choice.protected or choice.estimate.outlay == nil) then return end
    local carried = open and choice.ready
    local shoppingTarget = shopping and shopping.recipe == choice.recipe.id
    local funded = E.integer(cap) and #choice.estimate.missing > 0 and choice.color ~= "Green"
        and (open or shoppingTarget)
    if not (carried or funded) then return end
    choice.carriedOnly = carried
    return skillOutputFit(choice.recipe, 1, output) ~= nil
end

local function guideSkillRecipes(step, milestone, state, snapshot, context)
    local rank, required = milestone.rank, milestone.challenge.required
    local target = math.min(milestone.cap or required, required)
    local mining = milestone.mining
    local shopping = context.recipeShopping
    if shopping and shopping.key ~= step.key then shopping = nil end
    local shoppingIntent = mining and shopping
    local manual = context.manualSkillRecipe
    if manual and manual.key ~= step.key then manual = nil end
    local requestedShopping = shopping and (shopping.requested or shopping.deliveryTarget)
    local requestedRecipe = (manual and manual.recipe) or (requestedShopping and shopping.recipe)
    if mining and not (context.trade or shoppingIntent) then return end
    if milestone.profession == app.Enchanting.skill and app.Enchanting.guidePending(step, context) then
        step.craftRank = rank .. "/" .. (milestone.requestedRank or target)
        return
    end
    local stage, reference
    if milestone.profession == leatherworking.skill and target == leatherworking.target and rank >= leatherworking.start then
        stage, reference = leatherRoute(rank)
    end
    local rows, knowledge, open, opportunities = app.Character.skillRecipes(snapshot, context, milestone, stage and leatherworking)
    local choices, prices, output = {}, {}, {}
    local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
    local cash, cap = materialCash(state, snapshot), state.prefs.materialBudget
    if not mining then
        learningOffers(step, opportunities, context, snapshot, state, rank, target, remaining, cash, cap, prices)
        resumePatternDelivery(step, milestone, state, context)
    end
    for _, row in ipairs(rows or {}) do
        local estimate = milestoneCost(row.recipe, state, snapshot, prices)
        local fits = state.prefs.sessionSeconds == nil or (row.seconds and remaining and remaining >= row.seconds + 2) or false
        local overBudget = estimate.outlay and estimate.outlay > 0
            and ((cash and estimate.outlay > cash) or (cap and estimate.outlay > cap)) or false
        local missing = #estimate.missing > 0
        local ready = row.ready and estimate.stockKnown and not missing
        local available = estimate.stockKnown and not row.blocked
        local noSpending = missing and ((cash and cash <= 0) or cap == 0)
        local uncheckedOutlay = not stage and (not estimate.stockKnown
            or (missing and (not estimate.outlay or not cash)))
        local choice = { recipe = row.recipe, color = row.color, seconds = row.seconds, texture = row.texture,
            skillUps = row.skillUps, estimate = estimate,
            fits = fits, available = available, eligible = available and not noSpending,
            protected = overBudget or uncheckedOutlay or row.blocked, overBudget = overBudget,
            blocked = row.blocked, requirement = row.requirement,
            ready = ready,
            priority = colorPriority[row.color] }
        if not mining or miningRecipeFits(choice, open, shoppingIntent, cap, output, row.recipe.id == requestedRecipe) then
            choices[#choices + 1] = choice
        end
    end
    table.sort(choices, function(a, b)
        if mining and a.ready ~= b.ready then return a.ready end
        return compareSkillRecipes(a, b)
    end)
    local affordable = {}
    local selected
    local current, previous, learned = nil, context.skillRecipeChoice, context.skillRecipeLearned
    local previousBatch = previous and context.skillBatches and context.skillBatches[previous.id]
    local committed = (previousBatch and previousBatch.challenge == milestone.challenge.id and previousBatch.remaining ~= nil)
        or (previous and requestedShopping and shopping.recipe == previous.id)
    for _, choice in ipairs(choices) do
        if choice.color ~= "Green" or mining then
            if choice.fits and not choice.protected and choice.estimate.outlay ~= nil
                and skillOutputFit(choice.recipe, 1, output) then
                affordable[#affordable + 1] = choice
            end
            if choice.recipe.id == requestedRecipe and choice.fits and choice.available then
                selected = choice
            end
            current = current or choice
            if choice.recipe.id == learned then context.skillRecipeLearned = nil end
            if previous and previous.challenge == milestone.challenge.id and choice.recipe.id == previous.id
                and (choice.fits or not current.fits) and (choice.eligible or not current.eligible)
                and (not current.ready or (previous.ready and choice.ready) or committed)
                and (current.recipe.id ~= learned or choice == current) then
                current = choice
            end
        end
    end
    if manual and not selected and open then context.manualSkillRecipe = nil end
    current = selected or current
    if not milestone.standalone then
        step.reason = milestone.name .. " " .. rank .. "/" .. required .. ". Reach " .. required .. " for a Legacy Point."
        if target < required then step.reason = step.reason .. " Train the next rank after reaching your cap of " .. target .. "." end
    end
    if not current then
        if mining then return end
        if open then context.skillRecipeChoice, context.skillBatch = nil, nil end
        if stage and (not open or not knowledge or knowledge[stage.recipe] ~= true) then
            local recipe = recipes[stage.recipe]
            step.craftComparison = skillRecipeComparison(choices, reference)
            step.craftRecipe = recipe
            guideLeatherPattern(step, stage, recipe, state, snapshot, context, knowledge, cash, cap)
        elseif open then
            step.label = "Check learned recipes"
            step.reason = step.reason .. " Check the skill-up markers and requirements in your profession window."
        else
            step.reason = step.reason .. " Open your own profession window to compare your learned recipes."
        end
        return
    end
    if context.skillBatchChallenge ~= milestone.challenge.id then
        context.skillBatchChallenge = milestone.challenge.id
        context.skillBatches = {}
    end
    local activeBatch = context.skillBatches[current.recipe.id]
    local shoppingChoice, learningChoice = context.recipeShopping, context.recipeLearning
    local acquiring = step.pendingRecipeLearning or (shoppingChoice and shoppingChoice.key == step.key)
        or (learningChoice and learningChoice.key == step.key)
    if open and not selected and not acquiring
        and not (activeBatch and activeBatch.remaining == 0) and not skillOutputFit(current.recipe, 1, output) then
        for _, option in ipairs(affordable) do
            local otherBatch = context.skillBatches[option.recipe.id]
            if option.ready and not option.recipe.equipmentEnchant and not (otherBatch and otherBatch.remaining == 0) then
                current = option
                break
            end
        end
    end
    local recipe, estimate = current.recipe, current.estimate
    compareLearningCash(step.recipeLearning, current, output)
    if #affordable > 0 then
        table.sort(affordable, lowerCostCraft)
        local index = 1
        for i, other in ipairs(affordable) do
            if other.recipe.id == recipe.id then
                if selected or i == 1 then index = i % #affordable + 1 end
                break
            end
        end
        local option = affordable[index]
        if option.recipe.id ~= recipe.id then
            step.craftAlternative = { id = option.recipe.id, name = option.recipe.name, cost = coins(option.estimate.outlay) }
        end
    end
    local batch = context.skillBatches[recipe.id]
    if not batch then
        batch = { challenge = milestone.challenge.id, recipe = recipe.id, receipts = {} }
        context.skillBatches[recipe.id] = batch
    end
    context.skillBatch = batch
    local limit = batch.remaining or 5
    if mining and current.color == "Green" then limit = math.min(limit, 1) end
    if limit > 0 and not recipe.equipmentEnchant then
        limit = skillOutputFit(recipe, limit, output) or 0
        step.craftSpaceBlocked = limit == 0
    end
    local shopping, attempts
    if limit > 0 and not current.blocked and not recipe.equipmentEnchant then
        shopping, attempts = skillShopping(step, current, state, snapshot, prices, (stage and stage.stop or target) - rank,
            cash, cap, limit)
    end
    batch.shown = limit == 0 and 0 or (attempts or 1)
    step.skillBatch = batch
    if open then
        context.skillRecipeChoice = { challenge = milestone.challenge.id, id = recipe.id, ready = current.ready }
    end
    step.craftRecipe, step.craftBatch, step.craftColor = recipe, batch.shown, current.color
    step.craftRank = rank .. "/" .. (milestone.requestedRank or required)
    step.craftComparison = skillRecipeComparison(choices, reference, shopping)
    step.item, step.itemName, step.destination = recipe.output, recipe.name, recipe.name
    if recipe.equipmentEnchant then step.spell, step.spellTexture = recipe.id, current.texture end
    if mining and current.color == "Green" then
        step.reason = step.reason .. " Try one craft with carried materials. A skill gain is uncertain."
    end
    if batch.remaining == 0 then
        step.label = "Batch complete"
    elseif current.blocked then
        step.label = "Check craft requirements"
        step.reason = step.reason .. (current.requirement and (" The current recipe requires " .. current.requirement .. ".")
            or " Check the tools and station for this recipe.")
    elseif step.craftSpaceBlocked then
        step.label = "Check bag space"
        step.reason = step.reason .. " Check room in your regular bags for the full output of one craft."
    elseif not current.fits and not stage then
        step.label = "Check play time"
    elseif not estimate.stockKnown then
        step.label = "Check craft materials"
    elseif #estimate.missing > 0 then
        local checkPrice = current.overBudget or (milestone.primary and current.protected)
        step.label = mining and "Review smelt costs" or (checkPrice and "Check material cost" or "Gather craft materials")
        if current.overBudget then
            if cash and estimate.outlay > cash then
                step.reason = step.reason .. " The estimated outlay exceeds the coin available after reserves and fares."
            else
                step.reason = step.reason .. " The estimated outlay exceeds your material budget."
            end
        elseif estimate.outlay then
            step.reason = step.reason .. (spendingCheck(cash, cap, estimate.outlay) or "")
        elseif milestone.primary then
            step.reason = step.reason .. " Some missing ingredients do not have current price estimates."
        end
    elseif not current.fits then
        step.label = "Check play time"
    elseif not open then
        step.label = stage and "Open Leatherworking" or "Open profession"
    elseif recipe.equipmentEnchant then
        app.Enchanting.guide(step, state, snapshot, context, current.seconds, current.ready)
        if step.enchantReady then
            fitCraftWindow(step, state, snapshot, current.seconds, 1)
            step.costs, step.priority = estimate.costs, 3
            step.fallback = false
        end
    elseif not current.ready then
        step.label = "Review recipe"
    else
        fitCraftWindow(step, state, snapshot, current.seconds, 1)
        step.label, step.costs, step.priority = "Craft recipe", estimate.costs, 3
        step.fallback = false
    end
    return true
end

local function guideArtisanRank(step, choice, state, snapshot)
    local faction = E.value(snapshot, "faction")
    local route = choice.artisan[faction] or choice.artisan.Both
    local F = app.Forever
    if not route or (faction ~= "Alliance" and faction ~= "Horde") then return end
    step.label, step.destination = "Check Artisan rank", route.name
    step.reason = step.reason .. " " .. route.questName .. " with " .. route.name .. " unlocks Artisan " .. choice.name .. "."
    local api = C_QuestLog
    local active = F.read(api and api.IsOnQuest, route.quest)
    if type(active) ~= "boolean" or F.characterQuestCompletion(route.quest, active) ~= false then return end
    if active == false and F.read(api.IsQuestDisabledForSession, route.quest) ~= false then return end
    for _, quest in ipairs(snapshot.quests) do
        if quest.id == route.quest and quest.failed == false then
            if quest.ready == true and quest.requiredMoney == 0 then
                step.label = "Turn in quest"
            elseif quest.ready == false and quest.complete == false and choice.artisanMaterials then
                local missing = {}
                for _, item in ipairs(choice.artisanMaterials) do
                    local carried = F.handInStock(snapshot, state.prefs, item.id)
                    if not E.integer(carried) or carried < item.quantity then
                        missing[#missing + 1] = itemName(item.id) .. "  " .. (carried or "?") .. "/" .. item.quantity
                    end
                end
                if #missing > 0 then
                    step.label, step.destination = "Gather quest ingredients", route.questName
                    step.reason = step.reason .. "\n" .. table.concat(missing, "\n")
                    return
                end
            elseif quest.ready == false and quest.complete == false then
                step.label = "Do Triage"
                step.reason = step.reason .. " Use the quest bandages to treat the patients."
            end
        end
    end
    local npc = step.label ~= "Do Triage" and route.npc or nil
    step.point = F.mapPoint(route.map, route.x, route.y, npc)
    step.worldPin, step.travelLabel = step.point, "Find Artisan trainer"
    if step.point then step.flightIntent = step.key end
end

local function guideRankTraining(step, state, snapshot, choice, cap, offer)
    step.label = "Review training"
    step.reason = step.reason .. " Current cap " .. cap .. "."
    step.evidence = "Current profession rank and next trainer service"
    if offer and not offer.unavailable and offer.opensPrimary == false then
        describeTraining(step, state, snapshot, choice, false, offer)
        return true
    end

    local trainers = choice.trainers and choice.trainers[tostring(cap)]
        or (cap == 75 or cap == 150 or cap == 225) and choice.trainer
    local faction = E.value(snapshot, "faction")
    if not trainers or (faction ~= "Alliance" and faction ~= "Horde") then return end
    local trainer = trainers[faction] or trainers.Both
    local F = app.Forever
    if trainer.instance then
        step.reason = step.reason .. " Annora teaches Artisan Enchanting in Uldaman, between the Map Chamber and Temple Hall."
        if F.partyMap() == trainer.instance then
            step.label, step.destination = "Find Annora", trainer.name
            return
        end
        step.reason = step.reason .. " The rear entrance is in Dustwing Gulch. Check your group's plan before entering."
    else
        step.reason = step.reason .. " Check the next rank and current price with " .. trainer.name .. "."
    end

    local point = F.mapPoint(trainer.map, trainer.x, trainer.y, trainer.npc)
    if state.prefs.sessionSeconds then
        local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
        local distance = app.Routes.distance(E.value(snapshot, "position"), point)
        if trainer.instance or not remaining or remaining <= 2 or not distance or distance > app.Routes.arrivalRange then
            step.label = trainer.instance and "Check dungeon time" or "Check play time"
            step.reason = step.reason .. " The trip has no verified duration for your current window."
            return
        end
    end
    if not point then return end
    step.point, step.worldPin, step.flightIntent = point, point, step.key
    step.destination = trainer.instance and "Uldaman rear entrance" or trainer.name
    step.label = trainer.instance and "Prepare for Uldaman" or "Check rank offer"
    step.travelLabel = trainer.instance and "Reach Uldaman entrance" or "Find rank trainer"
end

function Professions.guideSkillMilestone(step, milestone, state, snapshot, context)
    if not legacyCrafts[milestone.profession] then return end
    local stock = state.craft
    if stock and not (state.progress[stock.key] or {}).client then return end
    local training = milestone.training
    if training and milestone.rank == milestone.cap then
        local locale = context.trainer and app.Forever.read(GetLocale)
        local offer = (locale == "enUS" or locale == "enGB") and app.Character.trainerOffer(training)
        return guideRankTraining(step, state, snapshot, training, milestone.cap, offer)
    end
    guideSkillRecipes(step, milestone, state, snapshot, context)
end

local function guideGatheringSkill(step, state, snapshot, choice, catalog, skill)
    local faction = E.value(snapshot, "faction")
    step.label, step.evidence = "Check gathering area", "Current profession rank and reviewed gathering areas"
    if faction ~= "Alliance" and faction ~= "Horde" then return end
    local tool = app.Character.gatheringTool(catalog)
    if tool ~= true then
        step.item, step.itemName = catalog.tools[1], choice.toolName
        step.label = choice.toolAction
        step.reason = step.reason .. " " .. (tool == false and "Bring a " or "Confirm you carry a ") .. choice.toolName .. "."
        return
    end
    local band
    for _, candidate in ipairs(choice.bands) do
        if skill.rank < candidate.rank then break end
        band = candidate
    end
    local localArea, areas = nil, {}
    for _, area in ipairs(band.areas) do
        if area.faction == "Both" or area.faction == faction then
            areas[#areas + 1] = area
            if snapshot.playerMap == area.map then localArea = area break end
        end
    end
    local area = localArea or areas[1]
    local site = area.site and gatheringSites[area.site]
    if not localArea and (not site or state.prefs.sessionSeconds) then
        step.gatheringTravel = { areas = areas, target = band.target, reason = step.reason }
    end
    step.destination = area.zone
    step.reason = step.reason .. " Look for " .. (area.target or band.target) .. " in " .. area.zone
        .. ". Availability and skill gains vary."
    local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
    if state.prefs.sessionSeconds and (not localArea or not remaining or remaining <= 0) then
        step.label = "Check play time"
        step.reason = step.reason .. " Travel or gathering time here is unconfirmed."
        return
    end
    step.label = localArea and choice.action or "Review gathering area"
    if not site then return end
    local point = app.Forever.mapPoint(area.map, site.x, site.y)
    if state.prefs.sessionSeconds and (app.Routes.distance(E.value(snapshot, "position"), point) or math.huge)
        > app.Routes.arrivalRange then return end
    if point then
        step.point, step.worldPin, step.flightIntent = point, point, step.key
        step.destination, step.travelLabel, step.label = site.name, "Reach gathering area", choice.action
    end
end

local function skillCandidate(state, snapshot, context)
    local choice, target = Professions.skillChoice(state)
    if not choice or state.prefs.content == "pvp" then return end
    local step = { key = target.key, goal = "skill", content = "pve", title = choice.name, destination = choice.name,
        label = "Open profession", priority = 2, evidence = "Current profession rank, cap and recipe list" }
    local skill = snapshot.professionSlots and skillForChoice(choice, snapshot.professionSlots, false)
    local fishing = choice == app.Pack.fishingSkill
    if fishing and skill == false then
        step.reason = "Learn Apprentice Fishing to start advancing this skill."
        step.evidence = "Current profession roster and reviewed fishing trainer"
        if snapshot.training and not snapshot.training.unavailable then
            step.label = "Review training"
            describeTraining(step, state, snapshot, choice, true, snapshot.training)
        else
            app.FishingSkill.trainer(step, state, snapshot)
        end
        return step
    end
    if not skill or (skill.id ~= choice.skill and skill.id ~= choice.skillLine) or skill.rank < 1 then
        step.label = "Check profession skill"
        step.reason = "Open your profession book to confirm your learned " .. choice.name .. " rank."
        if choice.primary and skill == false then
            step.label = "Choose learned skill"
            step.reason = choice.name .. " is absent from your current profession roster. Choose a learned profession in Settings."
        end
        return step
    end
    if skill.rank >= target.rank then
        app.State.record(state, target.key, "client", app.Journal.entry({
            title = choice.name .. " " .. target.rank, label = "Skill target reached",
        }, snapshot.serverTime, snapshot.dailyWindow))
        Professions.chooseSkill(state, "clear")
        return
    end
    step.reason = choice.name .. " " .. skill.rank .. "/" .. target.rank .. "."
    local gathering = gatheringSkillGoals[target.profession]
    if gathering then step.objectiveTexture = skill.texture end
    if fishing then
        if skill.rank == skill.cap and skill.cap == 75 and snapshot.training and not snapshot.training.unavailable then
            step.label = "Review training"
            step.evidence = "Current Fishing skill and open trainer offer"
            step.reason = step.reason .. " Current cap " .. skill.cap .. "."
            describeTraining(step, state, snapshot, choice, false, snapshot.training)
        else
            app.FishingSkill.guide(step, state, snapshot, skill)
        end
        return step
    end
    if skill.rank == skill.cap then
        if choice.primary then
            guideRankTraining(step, state, snapshot, choice, skill.cap, snapshot.training)
        elseif skill.cap == 225 then
            guideArtisanRank(step, choice, state, snapshot)
        else
            step.label = "Review training"
            describeTraining(step, state, snapshot, choice, false, snapshot.training)
        end
        return step
    end
    if target.rank > skill.cap then step.reason = step.reason .. " Train beyond " .. skill.cap .. " after reaching your current cap." end
    local mining = choice.skill == app.Pack.mining.skill
    if not gathering or mining then
        local planned = guideSkillRecipes(step, { profession = choice.skill, name = choice.name, rank = skill.rank,
            requestedRank = target.rank, standalone = true, primary = choice.primary, mining = mining,
            challenge = { id = target.key, required = math.min(skill.cap, target.rank), skill = choice.skillLine },
        }, state, snapshot, context)
        if not mining or planned then return step end
        if context.recipeShopping and context.recipeShopping.key == target.key then context.recipeShopping = nil end
        step.reason = step.reason .. " Open Smelting at a forge to compare learned recipes that can still grant skill."
    end
    guideGatheringSkill(step, state, snapshot, choice, app.Pack[target.profession], skill)
    return step
end

function Professions.writCraft(step, state, snapshot, recipe)
    step.craftRecipe = recipe
    local observed = (snapshot.recipes or {})[recipe.id]
    step.craftColor = observed and observed.skillColor
    local goal = state.craft
    if not observed or not observed.ready or (goal and not (state.progress[goal.key] or {}).client) then return end
    for item in pairs(recipe.inputs) do app.Forever.handInStock(snapshot, state.prefs, tonumber(item)) end
    local costs, missing = Professions.stockCosts(state, snapshot, recipe, 1)
    if not costs or #missing > 0 then return end
    if not app.Character.hasGeneralBagSpace() then
        checkCraftRoom(step, recipe)
    elseif fitCraftWindow(step, state, snapshot, observed.castSeconds or recipe.castSeconds, 1) then
        step.label, step.costs, step.priority = "Craft writ goods", costs, 6
        step.reason = "Your open recipe and available materials cover one " .. recipe.name .. " for this delivery."
        step.evidence = "Active writ, current recipe and accessible bag stock"
    end
end

local function saltTerms()
    return "One Deeprock Salt makes one Refined Deeprock Salt. Allow " .. shaker.castSeconds
        .. " seconds to cast. Using the shaker starts a " .. shaker.cooldownHours .. "-hour cooldown."
end

local function guideSalt(step, costs)
    step.item, step.itemName, step.destination = shaker.item, shaker.name, shaker.name
    step.bagAction = shaker.item
    step.label, step.costs = "Refine rock salt", costs
    step.reason = "Use the Salt Shaker in your bags. " .. saltTerms()
    step.evidence = "Carried Salt Shaker, current skill, cooldown and bag stock"
end

local function addShortage(options, byItem, shortage)
    local current = byItem[shortage.id]
    if current then
        current.count = math.max(current.count, shortage.count)
    else
        current = { id = shortage.id, count = shortage.count }
        options[#options + 1], byItem[current.id] = current, current
    end
    return current
end

local function prepareIntermediate(step, state, snapshot, deficit, retained)
    local live = snapshot.recipes or {}
    local known = snapshot.materialRecipes or {}
    local options, byItem = {}, {}
    for _, missing in ipairs(deficit) do addShortage(options, byItem, missing) end
    local first, blockedRecipe = options[1]
    for _, missing in ipairs(deficit) do
        local source = producers[missing.id]
        if source and (live[source.id] or known[source.id]) then
            local batch = Professions.craftCount(source, missing.count)
            local costs, inputs, possible = Professions.stockCosts(state, snapshot, source, batch, retained)
            local observed = live[source.id]
            if costs and possible > 0 and observed and observed.ready then
                local fit = fitCraftBatch(observed.outputRoom, possible, source.outputPerCraft)
                if fit then
                    local seconds = source == refinedSalt and shaker.castSeconds or observed.castSeconds or source.castSeconds
                    fit = fitCraftWindow(step, state, snapshot, seconds, fit)
                    if not fit then return true end
                    if fit < batch then costs = Professions.stockCosts(state, snapshot, source, fit, retained) end
                    step.craftRecipe, step.craftBatch, step.craftRetained, step.craftColor = source, fit, retained, observed.skillColor
                    if source == refinedSalt then
                        guideSalt(step, costs)
                        step.reason = step.reason .. " The salt serves your " .. step.title .. " stock target."
                        return true
                    end
                    step.label, step.costs = "Craft materials", costs
                    step.item, step.itemName = source.output, source.name
                    local outputs = fit * (source.outputPerCraft or 1)
                    step.reason = "Prepare " .. outputs .. " " .. source.name
                        .. " before the final recipe. Output counts will be read again." .. inputValue(snapshot, source, fit)
                    return true
                end
                blockedRecipe = blockedRecipe or source
            end
            for _, input in ipairs(inputs or {}) do
                local option = addShortage(options, byItem, input)
                if #deficit == 1 and #inputs == 1 then first = option end
            end
        end
    end
    return false, options, first, blockedRecipe
end

local function gatherHerb(step, missing, option)
    local herb = option.herb
    step.item, step.itemName = herb.item, herb.name
    step.evidence = "Reviewed herb approach, current Herbalism and bag stock"
    if not option.space then
        step.label = "Check bag space"
        step.reason = "Make room for " .. herb.name .. " in a compatible bag or stack."
        return step
    end
    step.destination, step.point, step.localRange = option.name, option.point, app.Routes.serviceRange
    step.gatherHerb = herb.item
    step.materialNeed = missing.count
    step.label, step.travelLabel = "Gather " .. herb.name, "Find " .. herb.name
    step.reason = "Collect " .. missing.count .. " more " .. herb.name .. " for your stock target. "
        .. "Your Herbalism is " .. option.rank .. " and this herb requires " .. herb.minimumSkill .. ". "
        .. "Search the area around the marked approach. Current plants and yield are unknown."
    return step
end

local function acquireMaterials(step, state, snapshot, options, first, bankBlocked, blockedRecipe)
    local offer = merchantMaterialOffer(state, snapshot, options)
    if offer and offer.ready then return describeMerchantMaterials(step, state, snapshot, offer) end
    if bankBlocked then return checkBankRoom(step, snapshot, bankBlocked) end
    local market = snapshot.commodityMarket
    local source, localNeed, auctionNeed, noRoom, miningRoom, farmRoom
    local herbs = snapshot.herbGathering or {}
    for _, missing in ipairs(options) do
        if market and market.item == missing.id and state.prefs.goal == "professions" then
            auctionNeed = missing
        end
        local herb = herbs[missing.id]
        if herb and not herb.space and not noRoom then noRoom = missing end
        if not source then
            source = (herb and herb.space and herb) or app.Economy.materialArea(snapshot, missing.id, true)
            local profile = app.Economy.byItem[missing.id]
            if source and profile and profile.mining then
                if not snapshot.miningForRecipe then
                    source = nil
                elseif not (snapshot.miningRoom or {})[missing.id] then
                    miningRoom, source = miningRoom or missing, nil
                end
            elseif source and snapshot.farmRoom and snapshot.farmRoom[missing.id] == false then
                farmRoom, source = farmRoom or missing, nil
            end
            if source then localNeed = missing end
        end
    end
    local nextNeed = auctionNeed or localNeed
    if blockedRecipe and not nextNeed then return checkCraftRoom(step, blockedRecipe) end
    if offer and (not nextNeed or nextNeed.id == offer.item) then
        return describeMerchantMaterials(step, state, snapshot, offer)
    end
    if not auctionNeed then
        if localNeed and source.herb then return gatherHerb(step, localNeed, source) end
        if not localNeed and noRoom then return gatherHerb(step, noRoom, herbs[noRoom.id]) end
        if not localNeed and miningRoom then
            step.label, step.item = "Check bag space", miningRoom.id
            step.reason = "Confirm space for " .. app.Economy.byItem[miningRoom.id].name .. " before mining."
            return step
        end
        if not localNeed and farmRoom then
            step.label, step.item = "Check bag space", farmRoom.id
            step.reason = "Confirm space for " .. app.Economy.byItem[farmRoom.id].name .. " before gathering."
            return step
        end
    end
    first = nextNeed or first
    step.item, step.itemName = first.id, (snapshot.itemNames or {})[first.id]
    if first == localNeed then
        local profile = app.Economy.byItem[first.id]
        local material = profile.term
        step.itemName = step.itemName or profile.name
        step.label, step.destination = "Gather " .. material, source.destination
        step.materialNeed = first.count
        step.reason = "Collect " .. first.count .. " more " .. material .. ". " .. source.targets .. " in " .. source.zone
            .. " can drop it. The next step uses your updated bag count."
        if profile.mining then
            step.content = "pve"
            step.reason = "Look for " .. source.targets .. " in " .. source.zone .. " for " .. first.count .. " more "
                .. profile.name .. ". The pin marks a recorded search area. Progress comes from your updated bags."
        elseif profile.gathering then
            step.content = "pve"
            step.reason = "Skin " .. source.targets .. " at " .. source.destination .. " for " .. first.count .. " more "
                .. profile.name .. " for your stock target. The next step uses your updated bag count."
        end
        app.Economy.guideSource(step, snapshot, source)
    else
        step.reason = "The requested batch needs more accessible materials. First shortage: "
            .. first.count .. " × " .. (step.itemName or ("item " .. first.id)) .. "."
        local alternate = app.Economy.materialArea(snapshot, first.id)
        if alternate then
            step.reason = step.reason .. "\nCheck " .. alternate.destination .. " in " .. alternate.zone
                .. " for " .. alternate.targets .. ". Travel time and yield are unknown."
        end
    end
    if auctionNeed then describeCommodityPurchase(step, state, snapshot, market, first.count) end
    return step
end

local function transmuteFits(state, snapshot)
    if state.prefs.sessionSeconds == nil then return true end
    local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
    local required = transmutation.castSeconds + 2
    if not remaining or remaining < required then return false end
    if E.finite(snapshot.observedAt) then
        local recheck = snapshot.observedAt + remaining - required + 1
        snapshot.transmuteRecheckAt = math.min(snapshot.transmuteRecheckAt or recheck, recheck)
    end
    return true
end

local function transmuteTerms()
    return "Allow " .. transmutation.castSeconds .. " seconds to cast. This recipe starts a "
        .. transmutation.cooldownHours .. "-hour cooldown shared with other transmutes."
end

function Professions.transmuteCandidate(state, snapshot)
    if not snapshot.reviewTransmute or state.finish or snapshot.timedFarm
        or (state.flight and (state.flight.pending or state.flight.reservation))
        or not transmuteFits(state, snapshot) then return end
    local choice
    for _, id in ipairs(transmutation.recipes) do
        local recipe, observed = Professions.transmutes[id], snapshot.recipes[id]
        local key = "review-transmute:" .. id
        if not state.later[key] and observed and observed.ready and observed.outputRoom then
            local _, _, possible = Professions.stockCosts(state, snapshot, recipe, 1)
            if possible == 1 then
                if state.pinned == key then
                    choice = recipe
                    break
                end
                if not choice or id == snapshot.selectedTransmute then choice = recipe end
            end
        end
    end
    if not choice then return end
    local item = choice.output
    return {
        key = "review-transmute:" .. choice.id, goal = "professions", content = "pve",
        title = choice.name, destination = (snapshot.itemNames or {})[item] or choice.name,
        label = "Review transmute", item = item, priority = 3, transmuteReview = true, craftRecipe = choice,
        craftColor = snapshot.recipes[choice.id].skillColor,
        reason = transmuteTerms() .. " Use Stock in Settings to choose which bar to make.",
        evidence = "Current Alchemy recipe, tools, cooldown and available stock",
    }
end

function Professions.saltCandidate(state, snapshot)
    if not snapshot.reviewSalt or state.finish or snapshot.timedFarm
        or (state.flight and (state.flight.pending or state.flight.reservation)) then return end
    local observed = snapshot.recipes[refinedSalt.id]
    if not observed.outputRoom then return end
    local _, _, possible = Professions.stockCosts(state, snapshot, refinedSalt, 1)
    if possible ~= 1 then return end
    local step = {
        key = "review-salt", goal = "professions", progressionGoal = "gold", content = "pve", priority = 3,
        label = "Review salt craft", item = shaker.item, itemName = shaker.name, destination = shaker.name,
        title = refinedSalt.name, saltReview = true, craftRecipe = refinedSalt, craftColor = observed.skillColor,
        reason = saltTerms() .. " Choose Refined Deeprock Salt in Settings under Stock to plan more.",
        evidence = "Carried Salt Shaker, current skill, cooldown and bag stock",
    }
    if fitCraftWindow(step, state, snapshot, shaker.castSeconds, 1) then return step end
end

function Professions.studyCandidate(state, snapshot)
    local observed, prefs, craft = snapshot.study, state.prefs, state.craft
    if not observed or (prefs.goal == "professions" and prefs.professionFocus) or state.finish or snapshot.timedFarm
        or (state.flight and (state.flight.pending or state.flight.reservation))
        or (craft and not (state.progress[craft.key] or {}).client) then return end
    local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
    if not observed.casting and prefs.sessionSeconds ~= nil then
        local required = observed.seconds + 2
        if not remaining or remaining < required then return end
        if E.finite(snapshot.observedAt) then
            snapshot.studyRecheckAt = snapshot.observedAt + remaining - required + 1
        end
    end
    local reason = "Dedicated Study can raise your lowest learned tradeskill."
    local skill = observed.skill
    if observed.essences then
        reason = "Both primary professions and all three secondary professions are at 300. Dedicated Study can award random Elemental Essences."
    elseif skill and not observed.tied then
        reason = skill.name .. " is your lowest learned tradeskill at " .. skill.rank .. "/" .. skill.cap .. ". Dedicated Study can raise it."
    end
    local label = observed.casting and "Study in progress" or "Use Dedicated Study"
    if not observed.casting then reason = reason .. " Allow " .. observed.seconds .. " seconds to stand still and cast." end
    return {
        key = "dedicated-study", goal = "professions", progressionGoal = observed.essences and "gold" or nil,
        content = "pve", study = true, priority = 4, label = label, title = "Dedicated Study",
        spell = app.Pack.legacy.study.spell, spellTexture = observed.texture, reason = reason,
        evidence = "Current learned spell, cooldown and tradeskills",
    }
end

-- A trainer service can advance a learned trade even without a saved
-- skill target. Match both the service and the base rank, never a bonus.
local function trainerReview(state, snapshot, context)
    local offer, slots = snapshot.rankOffer, snapshot.professionSlots
    if not (context.trainer and offer and slots) or offer.unavailable or offer.opensPrimary
        or state.prefs.goal or state.prefs.content == "pvp" or state.pinned or state.finish
        or context.farm or snapshot.timedFarm or (state.flight and (state.flight.pending or state.flight.reservation)) then return end
    if state.prefs.sessionSeconds and (app.State.sessionRemaining(state, snapshot.serverTime) or 0) <= 0 then return end
    local choice, skill
    for i = 1, 2 do
        local slot = slots[i]
        if slot and slot.name == offer.line then
            if skill then return end
            choice = trainerProfiles[slot.id]
            skill = slot
        end
    end
    if not choice or choice.name ~= offer.line or skill.rank ~= skill.cap
        or not ((choice.trainers and choice.trainers[tostring(skill.cap)])
            or (choice.trainer and (skill.cap == 75 or skill.cap == 150 or skill.cap == 225))) then return end
    local step = {
        key = "rank-offer:" .. choice.skill .. ":" .. skill.cap, goal = "professions", content = "pve",
        title = choice.name, destination = choice.name, priority = 3, label = "Review training",
        trainerReview = true, objectiveTexture = skill.texture, evidence = "Learned profession and open trainer service",
        reason = choice.name .. " is at " .. skill.rank .. "/" .. skill.cap
            .. ". The next rank lets you keep gaining skill.",
    }
    describeTraining(step, state, snapshot, choice, false, offer)
    snapshot.trainerReview = step
    return step
end

function Professions.candidate(state, snapshot, context)
    if state.prefs.goal == "skill" then
        local skill = skillCandidate(state, snapshot, context)
        if skill or state.prefs.goal == "skill" then return skill end
    end
    local wanted = state.craft
    if state.prefs.goal == "professions" and state.prefs.professionFocus then return assessment(state, snapshot) end
    if not wanted or (state.progress[wanted.key] or {}).client then
        local review = trainerReview(state, snapshot, context)
        if review then return review end
    end
    if not wanted and state.prefs.goal ~= "professions" then return end
    if not wanted then return assessment(state, snapshot) end
    if state.progress[wanted.key] and state.progress[wanted.key].client then return end
    if wanted.artisan and state.prefs.content == "pvp" then return end
    if wanted.cenarion then
        local step, handled = app.Cenarion.candidate(state, snapshot, wanted)
        if handled then return step end
    end
    local recipe = Professions.stockRecipe(wanted, snapshot.nativeRecipe)
    if wanted.profession and not recipe then
        local count = snapshot.carried and snapshot.carried[wanted.output]
        if E.integer(count) and count >= wanted.target then
            app.State.record(state, wanted.key, "client", { item = wanted.output, action = "Stock target reached" })
            return
        end
        return {
            key = wanted.key, goal = "professions", item = wanted.output, label = "Check recipe", priority = 0,
            fallback = true, reason = "Select the saved recipe in your own profession window to check the current materials.",
        }
    end
    if not recipe then
        return {
            key = wanted.key, goal = wanted.gear and "gear" or "professions",
            item = wanted.output,
            label = "Check craft goal", priority = 0, fallback = true,
            reason = "The saved recipe or its output is unavailable in the current data pack."
                .. " Keep it for a compatible pack, choose another recipe with /whatnow craft, or use /whatnow craft clear.",
        }
    end
    if not wanted.output then wanted.output = recipe.output end
    local amount = snapshot.carried and snapshot.carried[recipe.output]
    if (E.integer(amount) and amount >= wanted.target) or (wanted.gear and snapshot.equippedCraftEquipment == recipe.output) then
        app.State.record(state, wanted.key, "client", { item = recipe.output, action = "Stock target reached" })
        return
    end
    local goal = {
        key = wanted.key, goal = wanted.gear and "gear" or "professions", title = recipe.name, label = "Check materials",
        craftRecipe = recipe,
        item = recipe.output, itemName = (snapshot.itemNames or {})[recipe.output],
        flightIntent = wanted.key,
        priority = 6, reason = "Open your own profession window to verify the recipe and accessible materials.",
        evidence = "Verified recipe and current bag stock",
    }
    if wanted.cenarion then
        goal.content, goal.unlockSummary = "pve", app.Cenarion.path(snapshot.cenarionCraft.row)
    end
    local saltTarget = recipe == refinedSalt
    if saltTarget or recipe.inputs[tostring(refinedSalt.output)] then goal.content = "pve" end
    if saltTarget then
        goal.item, goal.itemName = shaker.item, shaker.name
        goal.reason = "Have a Salt Shaker in your bags and confirm Leatherworking " .. shaker.minimumSkill .. "."
        goal.label = "Check Salt Shaker"
    end
    if wanted.gear then
        local ownedVendor = snapshot.ownedVendorGear
        if ownedVendor and ownedVendor.item.slot == recipe.equipmentSlot then return end
        local offer = snapshot.craftEquipment
        if not offer or offer.recipe ~= recipe or offer.bagSpace ~= true then
            goal.label, goal.fallback = "Check craft gear", true
            goal.reason = "Open your own recipe and confirm the empty equipment slot and space in a general bag."
            return goal
        end
    end
    local live = snapshot.recipes or {}
    local known = snapshot.materialRecipes or {}
    if not E.integer(amount) or not (live[recipe.id] or known[recipe.id] or snapshot.herbGathering or snapshot.miningForRecipe) then
        return goal
    end
    local observed = live[recipe.id]
    goal.craftColor = observed and observed.skillColor
    local quantity = Professions.craftCount(recipe, wanted.target - amount)
    local transmute = Professions.transmutes[recipe.id]
    if transmute and observed and observed.requirements ~= true then
        goal.label, goal.reason = "Check transmute tool", "Check the tool shown in your current Alchemy recipe."
        return goal
    end
    if recipe.native and observed then
        -- Remember which stock to protect. Craft readiness still comes from the current profession window.
        wanted.inputs = recipe.inputs
        if observed.requirements ~= true then
            goal.label, goal.reason = "Check requirements", "Check the recipe's current tools and station in your profession window."
            return goal
        end
        if observed.craftLimit and observed.craftLimit > 0 then quantity = math.min(quantity, observed.craftLimit) end
    end
    goal.craftBatch = quantity
    local costs, deficit, possible = Professions.stockCosts(state, snapshot, recipe, quantity)
    local readyBatch = costs and possible > 0 and observed and observed.ready
    local fit = readyBatch and (wanted.gear and 1 or fitCraftBatch(observed.outputRoom, possible, recipe.outputPerCraft))
    local bankBlocked
    if deficit and not fit then
        local retrieve
        retrieve, bankBlocked = describeBank(goal, snapshot, deficit)
        if retrieve then return goal end
    end
    local miningDeficit
    if recipe.rollingCooldown and not fit and snapshot.miningForRecipe then
        for _, missing in ipairs(deficit or {}) do
            local profile = app.Economy.byItem[missing.id]
            if profile and profile.mining and app.Economy.materialArea(snapshot, missing.id, true) then
                miningDeficit = true
                break
            end
        end
    end
    if (recipe.rollingCooldown and not miningDeficit) or (recipe.native and observed) then
        if bankBlocked then return checkBankRoom(goal, snapshot, bankBlocked) end
        if not observed then return goal end
        local seconds = observed.cooldown
        if seconds == nil then
            goal.label, goal.reason = "Check cooldown", "The current recipe cooldown could not be confirmed."
            return goal
        elseif seconds > 0 then
            local wait = math.ceil(seconds) .. " sec"
            if seconds >= 3600 then
                wait = math.ceil(seconds / 3600) .. " hr"
            elseif seconds >= 60 then
                wait = math.ceil(seconds / 60) .. " min"
            end
            goal.label, goal.reason = "Check cooldown", "Your recipe has about " .. wait
                .. " remaining. Check the recipe again before crafting."
            if E.finite(snapshot.observedAt) and seconds <= 300 then
                goal.recipeRecheckAt = snapshot.observedAt + seconds
            end
            return goal
        end
    end
    if not costs then return goal end
    local blockedRecipe = readyBatch and not fit and recipe or nil
    local missingStation = recipe.station and observed and observed.requirements ~= true
    if #deficit == 0 or fit or (missingStation and possible > 0) then
        if recipe.station and (not observed or observed.requirements ~= true) then
            goal.label, goal.destination = "Check requirements", recipe.station
            local equipment = recipe.tools and (" with " .. table.concat(recipe.tools, " and ")) or ""
            goal.reason = "The current recipe requires access to " .. recipe.station .. equipment .. "."
            if recipe.station == "Tanning Rack" then
                goal.reason = goal.reason .. " Use an accessible Tanning Rack and check the requirement in your recipe."
            else
                goal.reason = goal.reason .. " Inspect the required location in your own recipe window."
            end
        elseif fit then
            if transmute and not transmuteFits(state, snapshot) then
                goal.label, goal.reason = "Check play time", "The remaining play time could not fit a transmute cast and its margin."
                return goal
            end
            local seconds = saltTarget and shaker.castSeconds or observed.castSeconds or recipe.castSeconds
            if wanted.artisan then seconds = app.Pack.tierOne.artisan.castSeconds end
            if transmute and not seconds then seconds = transmutation.castSeconds end
            fit = fitCraftWindow(goal, state, snapshot, seconds, fit)
            if not fit then return goal end
            if fit < quantity then costs = Professions.stockCosts(state, snapshot, recipe, fit) end
            goal.craftBatch = fit
            if saltTarget then
                guideSalt(goal, costs)
                return goal
            end
            goal.label = recipe.label or (transmute and "Transmute bar")
                or ((wanted.gear or wanted.artisan or wanted.cenarion) and "Craft equipment" or "Craft items")
            goal.costs = costs
            if transmute then
                goal.reason = "Your available materials and bag space support one bar. " .. transmuteTerms()
            else
                goal.reason = "Your current recipe, materials and bag space support " .. fit .. " craft(s). "
                    .. "Reserved materials remain protected."
            end
            goal.reason = goal.reason .. inputValue(snapshot, recipe, fit)
            if recipe.outputPerCraft and recipe.outputPerCraft > 1 then
                goal.reason = goal.reason .. "\nThe planned batch makes " .. (fit * recipe.outputPerCraft) .. " items."
            end
        elseif blockedRecipe then
            return checkCraftRoom(goal, blockedRecipe)
        elseif observed then
            goal.reason = saltTarget and "The materials are present. Your carried Salt Shaker is currently unavailable."
                or "The materials are present. The current profession view still reports the recipe unavailable."
        elseif snapshot.herbGathering or snapshot.miningForRecipe then
            goal.label, goal.reason = "Open profession", "The carried materials are ready. Open your own recipe to check crafting."
        end
        return goal
    end
    local prepare, options, first, blockedIntermediate = prepareIntermediate(goal, state, snapshot, deficit, costs)
    if prepare then return goal end
    if #options > #deficit then
        local retrieve, blocked = describeBank(goal, snapshot, options)
        if retrieve then return goal end
        bankBlocked = bankBlocked or blocked
    end
    return acquireMaterials(goal, state, snapshot, options, first, bankBlocked, blockedRecipe or blockedIntermediate)
end
