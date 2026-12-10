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

function Bank.relevantEvent(state, event, value)
    if not stockGoal(state) then return false end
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

local function transferQuantity(item, id, count, emptySlot, partial)
    if emptySlot then return count end
    if field(item, "isBound", "boolean") ~= false then return end
    local reference, linkedID = app.Gear.itemReference(field(item, "hyperlink", "string"))
    local stack = linkedID == id and partial[reference]
    if stack and count <= stack.limit then return math.min(count, stack.room) end
end

local function bankStacks(container, tabs, bankType, materials, emptySlot, partial)
    local stacks, seen = {}, {}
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
                    if E.integer(id) and materials[id] and E.integer(amount) and amount > 0
                        and field(item, "isLocked", "boolean") == false then
                        local stack = stacks[id] or {}
                        local quantity = transferQuantity(item, id, amount, emptySlot, partial)
                        if quantity and (not stack.quantity or quantity > stack.quantity) then stack.quantity = quantity end
                        stacks[id] = stack
                    end
                end
                readsLeft = readsLeft - count
                if readsLeft == 0 then break end
            end
        end
    end
    return stacks
end

function Bank.capture(snapshot, state, context, refresh)
    local craft = stockGoal(state)
    local recipes = context.materialRecipes
    local recipe = craft and recipes and recipes[craft.id] and app.Professions.stockRecipe(craft, snapshot.nativeRecipe)
    local amount = recipe and snapshot.carried and snapshot.carried[recipe.output]
    if not E.integer(amount) or amount >= craft.target then return end
    local frame = visibleFrame()
    if not frame or not observeTabs(frame, refresh) then return end

    local api, container = C_Bank, C_Container
    local bankType = Enum and Enum.BankType and F.plain(Enum.BankType.Character)
    if not api or not container or not E.integer(bankType)
        or read(field(frame, "GetActiveBankType", "function"), frame) ~= bankType
        or read(api.CanUseBank, bankType) ~= true then return end
    local tabs = read(api.FetchPurchasedBankTabData, bankType)
    if type(tabs) ~= "table" then return end
    snapshot.materialRecipes = recipes
    local materials = {}
    for id in pairs(snapshot.carried) do
        if app.Professions.usesMaterial(recipe, id) then materials[id] = true end
    end
    local emptySlot, partial = app.Character.reagentBagRoom(materials, snapshot.carried)
    local stacks = bankStacks(container, tabs, bankType, materials, emptySlot, partial)
    if next(stacks) then
        snapshot.materialBank = { stacks = stacks, emptySlot = emptySlot }
    end
end
