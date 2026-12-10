local _, app = ...
local PvPArmor = {}
app.PvPArmor = PvPArmor

local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local honorCurrency = app.Pack.pvpInsignia.honorCurrency
local marks = {}
for _, mark in ipairs(app.Pack.pvpArmor.marks) do marks[mark.item] = mark end

local function eligibleScope(state, snapshot)
    local prefs = state.prefs
    local queue = snapshot.battleground or (prefs.goal == "gear" and F.battlefieldQueue())
    return prefs.content ~= "pve" and (not prefs.goal or prefs.goal == "gear")
        and not prefs.compareItem and not app.Gear.lootGoal(state)
        and not (state.craft and state.craft.gear and not (state.progress[state.craft.key] or {}).client)
        and E.value(snapshot, "unsafe") == false and not app.State.isPaused(state)
        and read(C_GameRules and C_GameRules.IsHardcoreActive) == false and read(C_PvP and C_PvP.IsBattleground) ~= true
        and not (queue and queue.status ~= "available")
end

local function offerIndex(context, vendor)
    local count = read(GetMerchantNumItems)
    if not E.integer(count) or count > 512 then return end
    local cached = context.pvpArmorIndex
    if cached and cached.vendor == vendor.id and cached.count == count then return cached.entries end

    local entries, seen = {}, {}
    for index = 1, count do
        local link = read(GetMerchantItemLink, index)
        local reference, id = app.Gear.itemReference(link)
        if id then
            if seen[id] then
                entries[id] = nil
            else
                local item, _, _, kind = read(C_Item and C_Item.GetItemInfoInstant, link)
                if item == id and app.Character.isPvPArmorSlot(kind) then
                    entries[id] = { id = id, reference = reference, index = index, link = link }
                end
                seen[id] = true
            end
        end
    end
    context.pvpArmorIndex = { vendor = vendor.id, count = count, entries = entries }
    return entries
end

local function priceTerms(index)
    if read(GetMerchantItemCostInfo, index) ~= 2 then return end
    local honor, mark, quantity
    for term = 1, 2 do
        local kind, id, amount = F.merchantCostTerm(index, term)
        if kind == "Currency" and id == honorCurrency and not honor then
            honor = amount
        elseif kind == "Item" and marks[id] and not mark then
            mark, quantity = marks[id], amount
        else
            return
        end
    end
    if honor and mark then return honor, mark, quantity end
end

local function liveOffer(entry, snapshot, slots)
    local index, link = entry.index, entry.link
    if read(GetMerchantItemLink, index) ~= link then return end
    local row = read(C_MerchantFrame and C_MerchantFrame.GetItemInfo, index)
    if type(row) ~= "table" or type(row.currencyID) ~= "nil" or type(row.spellID) ~= "nil"
        or field(row, "stackCount", "number") ~= 1 or field(row, "hasExtendedCost", "boolean") ~= true
        or field(row, "isUsable", "boolean") ~= true or F.itemCount(entry.id) ~= 0 then return end
    local coin, stock = field(row, "price", "number"), field(row, "numAvailable", "number")
    local honor, mark, quantity = priceTerms(index)
    if not (E.integer(coin) and honor) or read(GetMerchantItemLink, index) ~= link then return end
    local item, unique = app.Character.comparePvPArmor(link, snapshot, slots)
    if not item or (unique and read(C_Item.GetItemCount, entry.id, true, false, false, false) ~= 0) then return end
    local available = (stock == -1 or (E.integer(stock) and stock > 0))
        and field(row, "isPurchasable", "boolean") == true and read(CanAffordMerchantItem, index) == true
    return { item = item, coin = coin, honor = honor, mark = mark, quantity = quantity,
        available = available, reference = entry.reference }
end

local function purchaseBlocker(offer, state, snapshot, honor, held, space)
    if not E.integer(honor) then return "Check your current Honor balance." end
    if honor < offer.honor then return "You need " .. (offer.honor - honor) .. " more Honor." end
    if not E.integer(held) then return "Check your available " .. offer.mark.name .. "." end
    if held < offer.quantity then return "You are " .. (offer.quantity - held) .. " short on " .. offer.mark.name .. "." end
    if not offer.available then return "Check stock and purchase requirements at the merchant." end
    if space ~= true then return "Free a slot in a general bag." end
    if offer.coin > 0 then
        local prefs, cash = state.prefs, E.value(snapshot, "cash")
        local reserve = (prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
        if not E.integer(prefs.gearBudget) or offer.coin > prefs.gearBudget then
            return "Check the equipment cap for the coin price."
        end
        if not E.integer(cash) or offer.coin + reserve > cash then return "Keep your coin reserve and any committed fare." end
    end
end

local function armorOffer(state, snapshot, context, vendor, honor, faction)
    local entries = offerIndex(context, vendor)
    if not entries then return end
    app.Character.captureSavedGear(snapshot)
    local slots, carried, reserves = {}, {}, state.prefs.materialReserve or {}
    local space = app.Character.hasGeneralBagSpace()
    local best, bestRank
    for id, entry in pairs(entries) do
        if not state.later["pvp-armor:" .. id] then
            local offer = liveOffer(entry, snapshot, slots)
            local gain, empty
            if offer then gain, empty = app.Gear.merchantStatGain(offer.item, snapshot, state.prefs, true) end
            if gain then
                local markID = offer.mark.item
                if carried[markID] == nil then
                    local count = F.itemCount(markID)
                    carried[markID] = count and math.max(0, count - (reserves[markID] or 0)) or false
                end
                offer.blocker = purchaseBlocker(offer, state, snapshot, honor, carried[markID], space)
                local rank = (offer.blocker and 0 or 2) + (empty and 1 or 0)
                if not best or rank > bestRank or (rank == bestRank and (offer.honor < best.honor
                    or (offer.honor == best.honor and id < best.item.id))) then
                    offer.gain, offer.empty = gain, empty
                    best, bestRank = offer, rank
                end
            end
        end
    end
    if not best then return end
    local ready, item, markID = not best.blocker, best.item, best.mark.item
    local cost = best.honor .. " Honor and " .. best.quantity .. " " .. best.mark.name
    if best.coin > 0 then cost = cost .. " plus " .. best.coin .. " copper" end
    local available = carried[markID] or nil
    local balance = E.integer(honor) and (" You have " .. honor .. " Honor.") or ""
    if E.integer(available) then balance = balance .. " You have " .. available .. " available " .. best.mark.name .. "." end
    local reason = vendor.name .. " offers this item for " .. cost .. "." .. balance .. "\n"
        .. (best.empty and "This fits an empty slot. " or "") .. best.gain .. " Review the item's effects and set bonuses."
    if best.blocker then reason = reason .. "\n" .. best.blocker end
    local costs, pendingItem
    if ready then
        local resource = app.Professions.resource(markID)
        snapshot.facts.pvpHonor = E.observed(honor, "Current Honor balance", snapshot.revision)
        snapshot.facts[resource] = E.observed(available, "Current carried marks after reserves", snapshot.revision)
        costs = { pvpHonor = best.honor, [resource] = best.quantity }
        if best.coin > 0 then costs.cash = best.coin end
        pendingItem = { id = item.id, reference = best.reference, faction = faction, build = snapshot.build }
    end
    return {
        key = "pvp-armor:" .. item.id, goal = "gear", content = "pvp", title = item.title,
        label = "Compare PvP armor", destination = vendor.name,
        item = item.id, itemName = item.title, itemLink = item.link,
        phase = ready and "buy" or "verify", priority = 3, fallback = not ready,
        merchantGearReview = ready, costs = costs, pvpArmorItem = pendingItem,
        reason = reason, evidence = "Current quartermaster offer, carried marks and equipped slot",
    }
end

local function receivedArmor(state, snapshot, faction)
    local record = state.pvpArmorItem
    if type(record) ~= "table" or record.faction ~= faction or record.build ~= snapshot.build
        or not E.integer(record.id) or type(record.reference) ~= "string" then return end
    local item = app.Character.carriedPvPArmor(record, snapshot)
    if not item then return end
    app.Character.captureSavedGear(snapshot)
    local gain, empty = app.Gear.merchantStatGain(item, snapshot, state.prefs, true)
    if not gain then return end
    return {
        key = "carried-pvp-armor:" .. item.id, goal = "gear", content = "pvp", title = item.title,
        label = "Review carried armor", item = item.id, itemName = item.title, itemLink = item.link,
        fillsEmptySlot = empty, carriedStatGain = not empty, priority = 5,
        reason = "The matching armor is in your bags. " .. (empty and "This fits an empty slot. " or "")
            .. gain .. " Review its effects and set bonuses before equipping.",
        evidence = "Current carried variant and equipped slot",
    }
end

function PvPArmor.candidate(state, snapshot, context)
    if not eligibleScope(state, snapshot) then return end
    local faction = E.value(snapshot, "faction")
    local vendor = app.Pack.pvpArmor.vendors[faction]
    if not vendor then return end
    local owned = receivedArmor(state, snapshot, faction)
    if owned and not state.later[owned.key] then return owned end
    if not context.merchant and state.prefs.content ~= "pvp" then return end

    local wallet = read(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, honorCurrency)
    local honor, cap = field(wallet, "quantity", "number"), field(wallet, "maxQuantity", "number")
    local atCap = E.integer(cap) and cap > 0 and honor == cap and field(wallet, "useTotalEarnedForMaxQty", "boolean") == false
    if not atCap then context.pvpArmorReviewed = nil end
    local position = E.value(snapshot, "position")
    if not position or position.map ~= vendor.map then return end
    if context.merchant then
        local frame = F.plain(MerchantFrame)
        if read(field(frame, "IsVisible", "function"), frame) == true and F.creatureID("npc") == vendor.id then
            if atCap then context.pvpArmorReviewed = vendor.id end
            return armorOffer(state, snapshot, context, vendor, honor, faction)
        end
        return
    end
    if not atCap or context.pvpArmorReviewed == vendor.id then return end
    local point = F.mapPoint(vendor.map, vendor.x, vendor.y)
    local range = state.prefs.sessionSeconds and app.Routes.arrivalRange or app.Routes.serviceRange
    local distance = point and app.Routes.distance(position, point)
    if not distance or distance > range then return end
    return {
        key = "pvp-armor-vendor:" .. vendor.id, goal = "gear", content = "pvp", title = "Honor armor",
        label = "Review PvP armor", travelLabel = "Find armor vendor", destination = vendor.name,
        point = point, localRange = range, priority = 1, phase = "verify", fallback = true,
        reason = "Your Honor is at its limit of " .. cap .. ". Check " .. vendor.name .. " for a useful armor piece.",
        evidence = "Current Honor holding limit and reviewed local armor quartermaster",
    }
end
