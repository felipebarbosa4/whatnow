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
local choiceNames = {}
for name in pairs(Professions.choices) do choiceNames[#choiceNames + 1] = name end
table.sort(choiceNames)

function Professions.resource(id)
    return "bag:" .. id
end

function Professions.recipeForRequest(value)
    if not value then return end
    local id = value:match("^%d+$") and tonumber(value)
    return recipes[id] or recipeNames[value:lower()]
end

function Professions.stockRecipe(wanted)
    local recipe = wanted and recipes[wanted.id]
    if recipe and (not wanted.output or wanted.output == recipe.output) then return recipe end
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
    local recipe = recipes[id]
    if not recipe or not E.integer(quantity) or quantity < 1 or quantity > 10 then return false end
    local present = snapshot.carried and snapshot.carried[recipe.output]
    if not E.integer(present) then return false end
    local offer = snapshot.craftEquipment
    local gear = quantity == 1 and present == 0 and offer and offer.recipe == recipe and not offer.owned
    state.serial = state.serial + 1
    state.craft = { id = id, output = recipe.output, target = present + quantity,
        key = "stock:" .. state.serial, gear = gear or nil }
    state.prefs.goal = gear and "gear" or "professions"
    state.prefs.professionFocus = nil
    return true
end

function Professions.stockCosts(state, snapshot, recipe, quantity)
    local costs, deficit = {}, {}
    local protected = state.prefs.materialReserve or {}
    for id, input in pairs(recipe.inputs) do
        local key = Professions.resource(id)
        local available = E.value(snapshot, key)
        if not E.integer(available) then return end
        local count = input * quantity
        if count > available then
            local item = tonumber(id)
            local carried = snapshot.carried and snapshot.carried[item]
            if not E.integer(carried) then return end
            local replenish = math.max(0, (protected[item] or 0) - carried)
            deficit[#deficit + 1] = { id = item, count = count - available + replenish }
        end
        costs[key] = count
    end
    table.sort(deficit, function(a, b) return a.id < b.id end)
    return costs, deficit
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
    if not english then return end
    for slot = 1, 2 do
        local skill = slots[slot]
        if skill and skill.name == choice.name then return skill end
    end
    if slots[1] ~= nil and slots[2] ~= nil then return false end
end

local function describeTraining(step, state, snapshot, choice, learning)
    local offer = snapshot.training
    if not offer or offer.opensPrimary ~= (learning and choice.primary) then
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
        step.reason = step.reason .. "\nTraining " .. choice.name .. " for " .. recipe.name .. " uses a primary slot."
            .. " Replacing either skill gives up current rank and learned recipe access. Consider future training and recipe costs."
        if snapshot.training and snapshot.training.opensPrimary then
            step.reason = step.reason .. " The trainer lists " .. snapshot.training.cost .. " copper for the first rank."
        end
    elseif skill == false then
        step.label = "Check trainer"
        step.reason = step.reason .. "\n" .. (choice.primary and "A primary slot is available." or choice.name .. " uses its own secondary slot.")
            .. " This path supports " .. recipe.name .. " after the recipe and materials are confirmed."
        describeTraining(step, state, snapshot, choice, true)
    else
        step.reason = step.reason .. "\nKeep " .. choice.name .. " and review " .. recipe.name .. " in your own recipe book."
        local observed = snapshot.recipes and snapshot.recipes[recipe.id]
        if observed then
            step.reason = step.reason .. " Use /whatnow craft " .. recipe.name .. " 1 to set a stock goal."
        end
        if observed and observed.ready then
            local costs, deficits = Professions.stockCosts(state, snapshot, recipe, 1)
            if costs and #deficits == 0 then
                step.reason = step.reason .. " Current bag stock covers one craft after protected materials."
                    .. inputValue(snapshot, recipe, 1)
            end
        end
        if skill.rank == skill.cap then
            step.label = "Review training"
            describeTraining(step, state, snapshot, choice, false)
        end
    end
    return step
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

local function describeLinenPurchase(step, state, snapshot, quantity)
    local market = snapshot.linenMarket
    if not market or state.prefs.goal ~= "professions" then return end
    local ask = app.Economy.linenAsk(snapshot, quantity)
    local quote = market.quote
    step.label, step.destination = "Review linen prices", nil
    step.item, step.itemName = app.Pack.linen.item, "Linen Cloth"
    if ask then
        step.reason = step.reason .. "\nThe open Auction House lists " .. quantity .. " linen for " .. ask
            .. " copper in total. Check the current checkout to confirm the price."
    else
        step.reason = step.reason .. "\nA listing estimate is unavailable for " .. quantity .. " linen."
    end
    if not quote or quote.quantity ~= quantity then return end
    local price = quote.price
    step.label, step.destination = "Review linen purchase", nil
    step.evidence = "Verified recipe, current bag stock and auction checkout"
    step.reason = step.reason .. "\nCurrent checkout may cost up to " .. price .. " copper for " .. quantity .. " linen."
    local check = spendingCheck(materialCash(state, snapshot), state.prefs.materialBudget, price)
    if check then
        step.reason = step.reason .. check
    else
        step.label, step.costs = "Buy linen", { cash = price }
        step.reason = step.reason .. " This fits your cap. Choose in the Auction House and collect the linen."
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

local function bestMaterialOffer(merchant, missing, spending)
    local best
    for _, offer in ipairs(merchant.offers[missing.id] or {}) do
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

local function describeMerchantMaterials(step, state, snapshot, deficits)
    local merchant = snapshot.materialMerchant
    if not merchant then return false end
    local cash, cap = materialCash(state, snapshot), state.prefs.materialBudget
    local spending = cash and E.integer(cap) and math.min(cash, cap)
    local offer
    for _, missing in ipairs(deficits) do
        local candidate = bestMaterialOffer(merchant, missing, spending)
        if candidate and candidate.ready then
            offer = candidate
            break
        end
        if candidate and (not offer or (candidate.fits and not offer.fits)) then offer = candidate end
    end
    if not offer then return false end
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
        local reason = spendingCheck(cash, cap, offer.price)
        step.reason = step.reason .. (reason or " Check whether the merchant currently allows the purchase.")
    end
    return true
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

function Professions.candidate(state, snapshot)
    local wanted = state.craft
    if state.prefs.goal == "professions" and state.prefs.professionFocus then return assessment(state, snapshot) end
    if not wanted and state.prefs.goal ~= "professions" then return end
    if not wanted then return assessment(state, snapshot) end
    if state.progress[wanted.key] and state.progress[wanted.key].client then return end
    local recipe = Professions.stockRecipe(wanted)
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
        app.State.record(state, wanted.key, "client")
        return
    end
    local goal = {
        key = wanted.key, goal = wanted.gear and "gear" or "professions", title = recipe.name, label = "Check materials",
        item = recipe.output, itemName = (snapshot.itemNames or {})[recipe.output],
        flightIntent = wanted.key,
        priority = 6, reason = "Open your own profession window to verify the recipe and accessible materials.",
        evidence = "Verified recipe and current bag stock",
    }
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
    local planning = snapshot.recipes or snapshot.materialRecipes or {}
    if not E.integer(amount) or not planning[recipe.id] then return goal end
    local observed = live[recipe.id]
    local quantity = math.min(recipe.rollingCooldown and 1 or 10, wanted.target - amount)
    local costs, deficit = Professions.stockCosts(state, snapshot, recipe, quantity)
    local bankBlocked
    if deficit then
        local retrieve
        retrieve, bankBlocked = describeBank(goal, snapshot, deficit)
        if retrieve then return goal end
    end
    if recipe.rollingCooldown then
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
    if #deficit == 0 then
        if recipe.station and (not observed or observed.requirements ~= true) then
            goal.label, goal.destination = "Check requirements", recipe.station
            goal.reason = "The current recipe requires access to " .. recipe.station
                .. ". Inspect the required location in your own recipe window."
        elseif observed and observed.ready then
            goal.label, goal.costs = wanted.gear and "Craft equipment" or "Craft items", costs
            goal.reason = "Your current recipe and bag stock support " .. quantity .. " craft(s). "
                .. "Reserved materials remain protected." .. inputValue(snapshot, recipe, quantity)
        elseif observed then
            goal.reason = "The materials are present. The current profession view still reports the recipe unavailable."
        end
        return goal
    end
    local first = deficit[1]
    local source = producers[first.id]
    local merchantDeficits = deficit
    if #deficit == 1 and source and planning[source.id] then
        local batch = math.min(10, first.count)
        local intermediate, missing = Professions.stockCosts(state, snapshot, source, batch)
        if missing then
            local retrieve, blocked = describeBank(goal, snapshot, missing)
            if retrieve then return goal end
            bankBlocked = bankBlocked or blocked
        end
        if intermediate and #missing == 0 and live[source.id] and live[source.id].ready then
            goal.label, goal.costs = "Craft materials", intermediate
            goal.item, goal.itemName = source.output, source.name
            goal.reason = "Prepare " .. batch .. " " .. source.name
                .. " before the final recipe. Output counts will be read again." .. inputValue(snapshot, source, batch)
            return goal
        end
        if missing and #missing > 0 then
            merchantDeficits = { first, unpack(missing) }
            if #missing == 1 then first = missing[1] end
        end
    end
    if bankBlocked then return checkBankRoom(goal, snapshot, bankBlocked) end
    if describeMerchantMaterials(goal, state, snapshot, merchantDeficits) then return goal end
    goal.item, goal.itemName = first.id, (snapshot.itemNames or {})[first.id]
    local area = first.id == app.Pack.linen.item and app.Economy.localLinenArea(snapshot)
    if area then
        goal.label, goal.destination = "Gather linen", area.destination
        goal.reason = "Collect " .. first.count .. " more linen. " .. area.targets .. " in " .. area.zone
            .. " can drop it. The next step uses your updated bag count."
    else
        goal.reason = "The requested batch needs more accessible materials. First shortage: "
            .. first.count .. " × " .. ((snapshot.itemNames or {})[first.id] or ("item " .. first.id)) .. "."
    end
    local felcloth = app.Pack.felcloth.item
    if #deficit == 1 and first.id == felcloth then
        local area = app.Economy.materialArea(snapshot, felcloth, true)
        if area then
            goal.label, goal.destination = "Gather Felcloth", area.destination
            goal.reason = "Collect " .. first.count .. " more Felcloth for the next craft. " .. area.targets
                .. " in " .. area.zone .. " can drop it. The next cue uses your carried count."
        else
            local alternate = app.Economy.materialArea(snapshot, felcloth)
            if alternate then
                goal.reason = goal.reason .. "\nCheck " .. alternate.destination .. " in " .. alternate.zone
                    .. " for " .. alternate.targets .. ". Travel time and yield are unknown."
            end
        end
    end
    if #deficit == 1 and first.id == app.Pack.linen.item then
        if not area then
            local alternate = app.Economy.eligibleLinenArea(snapshot)
            if alternate then
                goal.reason = goal.reason .. "\nCheck " .. alternate.destination .. " in " .. alternate.zone
                    .. " for " .. alternate.targets .. ". Travel time and yield are unknown."
            end
        end
        describeLinenPurchase(goal, state, snapshot, first.count)
    end
    return goal
end
