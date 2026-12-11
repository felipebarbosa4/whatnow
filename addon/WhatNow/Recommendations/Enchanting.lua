local _, app = ...
local Enchanting = {}
app.Enchanting = Enchanting
Enchanting.skill = app.Pack.primarySkillGoals.profiles.enchanting.skill

local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field

local function selectedTarget(recipe)
    local id, transaction = app.Character.selectedRecipe()
    if id ~= recipe then return end
    local allocation = read(field(transaction, "GetEnchantAllocation", "function"), transaction)
    local guid = read(field(allocation, "GetItemGUID", "function"), allocation)
    if type(guid) == "string" and guid ~= "" then return guid end
end

local function equipmentTarget(state, snapshot, recipe, guid)
    local items, trade = C_Item, C_TradeSkillUI
    if read(trade and trade.IsEnchantTargetValid, recipe, guid) ~= true then
        return nil, "The profession window cannot confirm that this item fits the enchant."
    end
    local location = read(items and items.GetItemLocation, guid)
    if not location or read(items.DoesItemExist, location) ~= true or read(items.GetItemGUID, location) ~= guid
        or read(items.IsLocked, location) ~= false then
        return nil, "Check the item's current location and lock."
    end
    local equipped = read(field(location, "IsEquipmentSlot", "function"), location)
    local bagItem = read(field(location, "IsBagAndSlot", "function"), location)
    local link = read(items.GetItemLink, location)
    local reference, id = app.Gear.itemReference(link)
    local held
    if equipped == true and bagItem == false then
        local slot = read(field(location, "GetEquipmentSlot", "function"), location)
        if E.integer(slot) and slot > 0 then held = read(GetInventoryItemID, "player", slot) end
    elseif bagItem == true and equipped == false then
        local bag, slot = read(field(location, "GetBagAndSlot", "function"), location)
        if app.Character.isCarriedBag(bag) and E.integer(slot) and slot > 0 then
            held = read(C_Container and C_Container.GetContainerItemID, bag, slot)
        end
    end
    local nativeID, _, _, equipSlot, _, class = read(items.GetItemInfoInstant, link)
    local classes = Enum and F.plain(Enum.ItemClass)
    if not id or held ~= id or nativeID ~= id or not E.integer(class)
        or (class ~= field(classes, "Armor", "number") and class ~= field(classes, "Weapon", "number"))
        or not F.name(equipSlot) then
        return nil, "Choose equipment in your own bags or equipped slots."
    end

    local target = { guid = guid, item = id, itemLink = link, reference = reference, equipped = equipped,
        name = F.name(read(items.GetItemNameByID, link)) or ("Item " .. id), enchant = app.Gear.permanentEnchant(link) }
    app.Character.captureSavedGear(snapshot)
    if snapshot.savedSetsReadable ~= true then target.blocked = "Saved equipment sets are unreadable."
    elseif ((state.prefs.materialReserve or {})[id] or 0) > 0 then
        target.blocked = "You marked this item type to keep."
    end
    if (snapshot.savedSetItems or {})[id] then target.blocked = "A saved equipment set uses this item type." end
    return target
end

function Enchanting.approve(step, context)
    local target = step and step.enchantTarget
    if target and step.enchantReplace then
        context.enchantApproval = { key = step.key, recipe = step.craftRecipe.id, guid = target.guid,
            reference = target.reference }
    end
end

function Enchanting.guidePending(step, context)
    local pending = context.enchantCast
    if not pending or pending.key ~= step.key then return end
    local now = read(GetTime)
    if not E.finite(now) or now > pending.expires then
        context.enchantCast = nil
        return
    end
    local target = pending.target
    step.label, step.destination = "Enchant underway", pending.recipeData.name
    step.reason = "Waiting for the cast and the enchant result for " .. target.name .. "."
    step.item, step.itemName, step.itemLink = target.item, target.name, target.itemLink
    step.spell, step.spellTexture = pending.recipe, pending.texture
    step.craftRecipe, step.craftColor, step.craftBatch = pending.recipeData, pending.color, 1
    step.enchantTarget, step.skillBatch = target, pending.batch
    step.enchantRecheckAt = pending.expires + 0.1
    return true
end

function Enchanting.guide(step, state, snapshot, context, seconds, craftable)
    local recipe = step.craftRecipe.id
    local guid = selectedTarget(recipe)
    local target, issue
    if guid then target, issue = equipmentTarget(state, snapshot, recipe, guid) end
    step.enchantTarget = target
    if target then step.item, step.itemName, step.itemLink = target.item, target.name, target.itemLink end
    step.enchantSeconds = seconds
    local approved = context.enchantApproval
    if approved and (not target or approved.key ~= step.key or approved.recipe ~= recipe
        or approved.guid ~= target.guid or approved.reference ~= target.reference) then
        context.enchantApproval, approved = nil, nil
    end
    if not target then
        step.label = guid and "Check target item" or "Choose target item"
        step.reason = step.reason .. " " .. (issue or "Select this recipe and an item in your Enchanting window.")
    elseif target.blocked then
        step.label, step.reason = "Choose another item", step.reason .. " " .. target.blocked
    elseif target.enchant == nil then
        step.label = "Check target enchant"
        step.reason = step.reason .. " The current permanent enchant is unreadable."
    elseif not craftable then
        step.label = "Review enchant recipe"
    elseif target.enchant > 0 and not approved then
        step.label, step.enchantReplace = "Review enchant replacement", true
        step.reason = step.reason .. " This would replace the existing permanent enchant on "
            .. target.name .. ". Check its tooltip and confirm this one replacement."
    else
        step.label = "Enchant selected item"
        step.reason = step.reason .. " Apply one enchant to " .. target.name .. " in the profession window."
        step.enchantReady = true
    end
end

local function finishCast(pending, context)
    if not pending.succeeded or not pending.result then return end
    local batch = pending.batch
    batch.receipts[pending.castID] = true
    batch.remaining = 0
    context.enchantCast = nil
    return true
end

function Enchanting.observeCast(step, context, event, castID, spell)
    local pending = context.enchantCast
    if event == "UNIT_SPELLCAST_START" and step and step.enchantReady and spell == step.craftRecipe.id
        and type(castID) == "string" and castID ~= "" and not step.skillBatch.receipts[castID] then
        local now = read(GetTime)
        local target = step.enchantTarget
        if E.finite(now) and selectedTarget(spell) == target.guid then
            context.enchantCast = { key = step.key, recipe = spell, castID = castID, guid = target.guid,
                target = target, recipeData = step.craftRecipe, color = step.craftColor, texture = step.spellTexture,
                expires = now + (step.enchantSeconds or 15) + 5, batch = step.skillBatch }
            context.enchantApproval = nil
            return true
        end
    elseif pending and castID == pending.castID and spell == pending.recipe then
        local now = read(GetTime)
        if event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED"
            or event == "UNIT_SPELLCAST_FAILED_QUIET" or not E.finite(now) or now > pending.expires then
            context.enchantCast = nil
            return true
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            pending.succeeded = true
            return finishCast(pending, context)
        end
    end
end

function Enchanting.observeResult(context, result)
    local pending = context.enchantCast
    if not pending or field(result, "isEnchant", "boolean") ~= true
        or field(result, "itemGUID", "string") ~= pending.guid then return end
    local now = read(GetTime)
    if E.finite(now) and now <= pending.expires then
        pending.result = true
        return finishCast(pending, context)
    end
end

function Enchanting.watchForm(context, enabled, schedule)
    local form
    if enabled then
        local _, _, visibleForm = app.Character.selectedRecipe()
        form = visibleForm
    end
    local binding = context.enchantForm
    if binding and binding.form == form then return end
    if binding then
        read(field(binding.form, "UnregisterCallback", "function"), binding.form, binding.event, context)
        context.enchantForm = nil
        context.enchantApproval = nil
    end
    if not enabled then
        context.enchantApproval, context.enchantCast = nil, nil
        return
    end
    local event = field(field(form, "Event", "table"), "AllocationsModified", "string")
    local register = field(form, "RegisterCallback", "function")
    if event and register and pcall(register, form, event, schedule, context) then
        context.enchantForm = { form = form, event = event }
    end
end
