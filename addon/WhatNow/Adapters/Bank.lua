local _, app = ...
local Bank = {}
app.Bank = Bank
local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local observedFrame

Bank.events = {
    BANKFRAME_OPENED = true, BANKFRAME_CLOSED = true, BANK_TABS_CHANGED = true,
    PLAYERBANKSLOTS_CHANGED = true, ITEM_LOCK_CHANGED = true,
    PLAYER_INTERACTION_MANAGER_FRAME_SHOW = true, PLAYER_INTERACTION_MANAGER_FRAME_HIDE = true,
}

local function stockGoal(state)
    local prefs, craft = state.prefs, state.craft
    if prefs.goal == "professions" and not app.State.isPaused(state) and not prefs.professionFocus and craft and not craft.gear then
        local receipt = state.progress[craft.key]
        if not (receipt and receipt.client) then return craft end
    end
end

local function gearGoal(state)
    local prefs = state.prefs
    return (not prefs.goal or prefs.goal == "gear") and prefs.content ~= "pvp" and not prefs.compareItem
        and not state.undermineTarget and not app.Gear.lootGoal(state) and not app.State.isPaused(state)
        and not state.finish and not (state.flight and state.flight.pending)
end

local function visibleFrame()
    local frame = F.plain(BankFrame)
    if read(field(frame, "IsVisible", "function"), frame) == true then return frame end
end

function Bank.isOpen()
    return visibleFrame() ~= nil
end

local function bankerInteraction(value)
    local interaction = Enum and Enum.PlayerInteractionType
    local kind = F.plain(value)
    return interaction and E.integer(kind) and (kind == F.plain(interaction.Banker)
        or kind == F.plain(interaction.CharacterBanker) or kind == F.plain(interaction.AccountBanker))
end

function Bank.opened(event, value)
    return event == "BANKFRAME_OPENED"
        or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and bankerInteraction(value))
end

function Bank.relevantEvent(state, snapshot, event, value, step)
    if not (stockGoal(state) or gearGoal(state) or (snapshot and (snapshot.pinnedReal or snapshot.pinnedCoin))
        or (step and step.skillBatch and step.craftRecipe)
        or app.PvPRewards.insigniaScope(state, snapshot)) then return false end
    if event == "ITEM_LOCK_CHANGED" then return Bank.isOpen() end
    if event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" or event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        return bankerInteraction(value)
    end
    return true
end

local function observeTabs(frame, refresh)
    if frame ~= observedFrame and type(refresh) == "function" and type(hooksecurefunc) == "function"
        and field(frame, "SetTab", "function") then
        if pcall(hooksecurefunc, frame, "SetTab", refresh) then observedFrame = frame end
    end
    return frame == observedFrame
end

local function characterTabs(refresh)
    local frame = visibleFrame()
    if not frame or not observeTabs(frame, refresh) then return end
    local api, container = C_Bank, C_Container
    local bankType = Enum and Enum.BankType and F.plain(Enum.BankType.Character)
    if not api or not container or not E.integer(bankType)
        or read(field(frame, "GetActiveBankType", "function"), frame) ~= bankType
        or read(api.CanUseBank, bankType) ~= true then return end
    local tabs = read(api.FetchPurchasedBankTabData, bankType)
    if type(tabs) == "table" then return container, tabs, bankType end
end

local function transferQuantity(item, id, count, emptySlot, partial)
    if emptySlot then return count end
    if field(item, "isBound", "boolean") ~= false then return end
    local reference, linkedID = app.Gear.itemReference(field(item, "hyperlink", "string"))
    local stack = linkedID == id and partial[reference]
    if stack and count <= stack.limit then return math.min(count, stack.room) end
end

local function visitBankSlots(container, tabs, bankType, visit)
    local seen = {}
    -- A bounded scan only supplies positive evidence for the stacks it reads.
    local readsLeft = 512
    for _, tab in ipairs(tabs) do
        tab = F.plain(tab)
        local bag = field(tab, "ID", "number")
        if E.finite(bag) and bag % 1 == 0 and not seen[bag]
            and field(tab, "bankType", "number") == bankType then
            seen[bag] = true
            local slots = read(container.GetContainerNumSlots, bag)
            if E.integer(slots) then
                local count = math.min(slots, readsLeft)
                for slot = 1, count do
                    local item = read(container.GetContainerItemInfo, bag, slot)
                    local id, amount = field(item, "itemID", "number"), field(item, "stackCount", "number")
                    if E.integer(id) and E.integer(amount) and amount > 0 and field(item, "isLocked", "boolean") == false then
                        visit(item, id, amount, tab, slot)
                    end
                end
                readsLeft = readsLeft - count
                if readsLeft == 0 then break end
            end
        end
    end
end

local function materialStacks(container, tabs, bankType, materials, carried)
    local emptySlot, partial = app.Character.reagentBagRoom(materials, carried)
    local stacks = {}
    visitBankSlots(container, tabs, bankType, function(item, id, amount, tab, slot)
        if not materials[id] then return end
        local stack = stacks[id] or {}
        local quantity = transferQuantity(item, id, amount, emptySlot, partial)
        if quantity and (not stack.quantity or quantity > stack.quantity) then
            stack.quantity, stack.slot = quantity, slot
            stack.tab = F.name(field(tab, "name", "string"))
        end
        stacks[id] = stack
    end)
    if next(stacks) then return { stacks = stacks, emptySlot = emptySlot } end
end

function Bank.skillMaterials(reagents, refresh)
    local container, tabs, bankType = characterTabs(refresh)
    if not container then return end
    local materials, carried = {}, {}
    for _, reagent in ipairs(reagents) do
        if E.integer(reagent.missing) and reagent.missing > 0 then
            local count = F.itemCount(reagent.item)
            if E.integer(count) then materials[reagent.item], carried[reagent.item] = true, count end
        end
    end
    if next(materials) then return materialStacks(container, tabs, bankType, materials, carried) end
end

function Bank.capture(snapshot, state, context, refresh)
    local craft = stockGoal(state)
    local safe = snapshot.compatible and E.value(snapshot, "unsafe") == false
    local equipment = safe and gearGoal(state)
    local targets = {}
    local function track(quote, observed)
        if quote and observed and not (observed.equipped or observed.carried) then
            targets[#targets + 1] = { quote = quote, observed = observed, otherCopies = 0 }
        end
    end
    if safe and not app.State.isPaused(state) then
        track(app.Gear.pinnedReal(state, snapshot), snapshot.pinnedReal)
        track(app.Gear.pinnedCoin(state, snapshot), snapshot.pinnedCoin)
    end
    local recipes = context.materialRecipes
    local recipe = craft and recipes and recipes[craft.id] and app.Professions.stockRecipe(craft, snapshot.nativeRecipe)
    local amount = recipe and snapshot.carried and snapshot.carried[recipe.output]
    local insignia = safe and app.PvPRewards.insigniaScope(state, snapshot)
        and app.Pack.pvpInsignia.factions[E.value(snapshot, "faction")]
    if not (equipment or insignia or #targets > 0) and (not E.integer(amount) or amount >= craft.target) then return end
    local container, tabs, bankType = characterTabs(refresh)
    if not container then return end

    if equipment or insignia or #targets > 0 then
        local items, seen, slots = {}, {}, {}
        local banked
        local _, insigniaSpell
        if insignia then _, insigniaSpell = read(C_Item and C_Item.GetItemSpell, insignia.item) end
        visitBankSlots(container, tabs, bankType, function(row, id, quantity, tab, slot)
            if insignia and id == insignia.item then snapshot.bankedInsignia = id end
            if E.integer(insigniaSpell) and insigniaSpell > 0 and not snapshot.bankedInsigniaEquivalent and id ~= insignia.item then
                local link = field(row, "hyperlink", "string")
                local linkID, _, _, kind = read(C_Item.GetItemInfoInstant, link)
                if id == linkID and kind == "INVTYPE_TRINKET" and read(C_Item.IsUsableItem, link) == true then
                    local _, spell = read(C_Item.GetItemSpell, link)
                    if spell == insigniaSpell then
                        snapshot.bankedInsigniaEquivalent = F.name(read(C_Item.GetItemNameByID, id)) or "A banked trinket"
                        context.seenBankInsignia = { factionItem = insignia.item, id = id, name = snapshot.bankedInsigniaEquivalent }
                    end
                end
            end
            if quantity ~= 1 or not (equipment or #targets > 0) then return end
            local link = field(row, "hyperlink", "string")
            local reference, linkedID = app.Gear.itemReference(link)
            if linkedID ~= id then return end
            for _, target in ipairs(targets) do
                if id == target.quote.id then
                    if reference == target.quote.reference then
                        local observed = target.observed
                        observed.banked = observed.banked or { link = link, slot = slot, tab = F.name(field(tab, "name", "string")) }
                        banked = true
                    else
                        target.otherCopies = target.otherCopies + 1
                    end
                end
            end
            if not equipment or seen[reference] then return end
            seen[reference] = true
            local item = app.Character.compareBankEquipment(id, link, snapshot, slots)
            if item then
                item.reference, item.bankSlot = reference, slot
                item.bankTab = F.name(field(tab, "name", "string"))
                items[#items + 1] = item
            end
        end)
        local room
        if banked or #items > 0 then room = app.Character.hasGeneralBagSpace() end
        for _, target in ipairs(targets) do
            local observed = target.observed
            if observed.banked then
                observed.banked.room = room
            elseif target.otherCopies == observed.bankCopies then
                observed.bankCopies = nil
            end
        end
        if #items > 0 then
            snapshot.bankedEquipment = items
            snapshot.bankGearRoom = room
            app.Character.captureSavedGear(snapshot)
        end
        return
    end
    snapshot.materialRecipes = recipes
    local materials = {}
    for id in pairs(snapshot.carried) do
        if app.Professions.usesMaterial(recipe, id) then materials[id] = true end
    end
    snapshot.materialBank = materialStacks(container, tabs, bankType, materials, snapshot.carried)
end
