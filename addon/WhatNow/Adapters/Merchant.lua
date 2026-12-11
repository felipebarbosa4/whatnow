local _, app = ...
local Merchant = {}
app.Merchant = Merchant
local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local materials = app.Economy.byItem
local maxBuyback = 12
local receiptWindow = 2
local localVendors = {}
for _, venue in ipairs(app.Pack.repairVendors.venues) do localVendors[#localVendors + 1] = venue end
for _, venue in ipairs(app.Pack.goldVendors.venues) do localVendors[#localVendors + 1] = venue end

local function buybackRows()
    local count = read(GetNumBuybackItems)
    if not E.integer(count) or count > maxBuyback then return end
    local rows = {}
    for index = 1, count do
        local reference, id = app.Gear.itemReference(read(GetBuybackItemLink, index))
        local _, _, copper, quantity = read(GetBuybackItemInfo, index)
        if not reference or not E.integer(copper) or not E.integer(quantity) or quantity == 0 then return end
        rows[index] = { reference = reference, id = id, copper = copper, quantity = quantity }
    end
    return rows
end

local function sameRow(first, second)
    return second and first.reference == second.reference and first.quantity == second.quantity
        and first.copper == second.copper
end

local function sameRows(before, after)
    if #before ~= #after then return false end
    for index, row in ipairs(before) do
        if not sameRow(row, after[index]) then return false end
    end
    return true
end

local function totals()
    return { quantities = {}, copper = 0 }
end

local function addRow(result, row)
    if not materials[row.id] or row.copper == 0 then return false end
    result.quantities[row.id] = (result.quantities[row.id] or 0) + row.quantity
    result.copper = result.copper + row.copper
    return true
end

local function matches(result, before, after, sign)
    if result.copper == 0 or after.cash - before.cash ~= sign * result.copper then return end
    for id in pairs(materials) do
        if before.stock[id].total - after.stock[id].total ~= sign * (result.quantities[id] or 0) then return end
    end
    return result
end

local function confirmedSale(before, after)
    -- The merchant displays its newest buyback item at the end. A full list can drop older rows.
    local old, new = before.rows, after.rows
    if sameRows(old, new) then return end
    for retained = math.min(#old, #new - 1), 0, -1 do
        local dropped = #old - retained
        if dropped == 0 or (#new == maxBuyback and retained > 0) then
            local identical = true
            for index = 1, retained do
                if not sameRow(old[dropped + index], new[index]) then identical = false break end
            end
            if identical then
                local result = totals()
                local supported = true
                for index = retained + 1, #new do
                    if not addRow(result, new[index]) then supported = false break end
                end
                if supported and matches(result, before, after, 1) then return result end
            end
        end
    end
end

local function confirmedBuyback(before, after)
    local old, new = before.rows, after.rows
    if #old <= #new then return end
    local index, result = 1, totals()
    for _, row in ipairs(old) do
        if sameRow(row, new[index]) then
            index = index + 1
        elseif not addRow(result, row) then
            return
        end
    end
    if index == #new + 1 and matches(result, before, after, -1) then
        result.buyback = true
        return result
    end
end

local function changed(before, after)
    if before.cash ~= after.cash or not sameRows(before.rows, after.rows) then return true end
    for id in pairs(materials) do
        if before.stock[id].total ~= after.stock[id].total then return true end
    end
    return false
end

function Merchant.capture(snapshot, state, context)
    local frame = F.plain(MerchantFrame)
    if state.prefs.goal ~= "gold" or state.prefs.content == "pvp" or app.State.isPaused(state)
        or E.value(snapshot, "unsafe") ~= false or context.farm or context.auction or context.mail
        or context.playerTrade or context.trainer or snapshot.questDialogue then
        context.merchantBaseline = nil
        return
    end
    local room, ordinaryBags = app.Character.saleBagRoom()
    snapshot.goldBagRoom = room
    local bagPinned = state.pinned == app.Economy.bagServiceKey
    if room == true and bagPinned then state.pinned = nil end
    local visible = read(field(frame, "IsVisible", "function"), frame)
    if not context.merchant or visible ~= true then
        context.merchantBaseline = nil
        if ordinaryBags and not (context.merchant or visible or app.Bank.isOpen() or snapshot.taxiOpen
            or state.finish or (state.pinned and not bagPinned) or (state.flight and state.flight.pending))
            and E.value(snapshot, "flying") == false and E.value(snapshot, "groupSize") == 0 then
            local range = state.prefs.sessionSeconds and app.Routes.arrivalRange or app.Routes.serviceRange
            local stop = app.Character.nearbyVendor(snapshot, localVendors, range)
            local stock = stop and app.Character.vendorStock(materials, ordinaryBags)
            if stock then snapshot.bagService = { stock = stock, name = stop.name, point = stop.point } end
        end
        return
    end
    local vendor = F.creatureID("npc") and read(UnitGUID, "npc")
    local name = F.name(read(UnitName, "npc"))
    local stock = vendor and app.Character.vendorStock(materials, ordinaryBags)
    if not stock then context.merchantBaseline = nil return end
    snapshot.merchantValues = { stock = stock, name = name or "Merchant" }
    if ordinaryBags then snapshot.bagService = snapshot.merchantValues end
    local rows, cash, mode = buybackRows(), E.value(snapshot, "cash"), E.value(snapshot, "gameMode")
    local now = snapshot.observedAt
    if not (rows and E.integer(cash) and E.integer(mode) and E.finite(now)) then
        context.merchantBaseline = nil
        return
    end
    local before = context.merchantBaseline
    local current = { rows = rows, cash = cash, stock = stock, vendor = vendor, mode = mode, time = now }
    context.merchantBaseline = current
    if not before or before.vendor ~= vendor or before.mode ~= mode or now < before.time
        or (before.deadline and now >= before.deadline) or not changed(before, current) then return end
    local receipt
    if cash > before.cash then receipt = confirmedSale(before, current) end
    if cash < before.cash then receipt = confirmedBuyback(before, current) end
    if receipt then
        receipt.build, receipt.mode = snapshot.build, mode
        state.merchantReceipt = receipt
    else
        -- Inventory, buyback and money events can reach the addon separately.
        before.deadline = before.deadline or now + receiptWindow
        context.merchantBaseline, snapshot.merchantRecheckAt = before, before.deadline
    end
end
