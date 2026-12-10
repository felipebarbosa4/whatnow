local _, app = ...
local PvPArmor = {}
app.PvPArmor = PvPArmor

local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local honorCurrency = app.Pack.pvpInsignia.honorCurrency
local marks, matchMaps, knownQueues = {}, {}, {}
local pvpSeals, sealItems, baseArmor = app.Pack.pvpSeals, {}, {}
for _, seal in ipairs(pvpSeals.seals) do
    sealItems[seal.item] = true
    for _, id in ipairs(seal.baseItems) do baseArmor[id] = seal.item end
end
for _, mark in ipairs(app.Pack.pvpArmor.marks) do marks[mark.item] = mark end
for _, match in ipairs(app.Pack.pvpJourney.battlegrounds) do
    matchMaps[match.map], knownQueues[match.id] = match.id, true
end

local function pvpAuto(state)
    return not state.prefs.goal and state.prefs.content == "pvp"
end

local function seasonScope(snapshot)
    local season, mode = read(GetCurrentArenaSeason), E.value(snapshot, "gameMode")
    if E.integer(season) and season > 0 and E.integer(mode) then return season, mode end
end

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
                if sealItems[id] or (item == id and app.Character.isPvPArmorSlot(kind)) then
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
    local listed = (stock == -1 or (E.integer(stock) and stock > 0)) and field(row, "isPurchasable", "boolean") == true
    local available = listed and read(CanAffordMerchantItem, index) == true
    return { item = item, coin = coin, honor = honor, mark = mark, quantity = quantity,
        listed = listed, available = available, reference = entry.reference }
end

local function coinBlocker(coin, state, snapshot)
    if coin == 0 then return end
    local prefs, cash = state.prefs, E.value(snapshot, "cash")
    local reserve = (prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    if not E.integer(prefs.gearBudget) or coin > prefs.gearBudget then
        return "Check the equipment cap for the coin price."
    end
    if not E.integer(cash) or coin + reserve > cash then return "Keep your coin reserve and any committed fare." end
end

local function purchaseBlocker(offer, state, snapshot, honor, held, space)
    if not E.integer(honor) then return "Check your current Honor balance." end
    if honor < offer.honor then return "You need " .. (offer.honor - honor) .. " more Honor." end
    if not E.integer(held) then return "Check your available " .. offer.mark.name .. "." end
    if held < offer.quantity then return "You are " .. (offer.quantity - held) .. " short on " .. offer.mark.name .. "." end
    if not offer.available then return "Check stock and purchase requirements at the merchant." end
    if space ~= true then return "Free a slot in a general bag." end
    return coinBlocker(offer.coin, state, snapshot)
end

local function availableMarks(state, id)
    local count = F.itemCount(id)
    return count and math.max(0, count - ((state.prefs.materialReserve or {})[id] or 0))
end

local function rememberedOffer(state, snapshot, offer, faction, vendor)
    if not pvpAuto(state) then return end
    local season, mode = seasonScope(snapshot)
    if not season then return end
    if not offer.listed or coinBlocker(offer.coin, state, snapshot) then return end
    return {
        id = offer.item.id, reference = offer.reference, mark = offer.mark.item, quantity = offer.quantity,
        honor = offer.honor, coin = offer.coin, faction = faction, vendor = vendor.id,
        season = season, mode = mode, build = snapshot.build,
    }
end

local function armorOffer(state, snapshot, context, vendor, honor, faction)
    local entries = offerIndex(context, vendor)
    if not entries then return end
    -- A readable current list replaces any previous planning quote from this merchant.
    if pvpAuto(state) and context.pvpArmorIndex.count > 0 then state.pvpArmorTarget = nil end
    app.Character.captureSavedGear(snapshot)
    local slots, carried = {}, {}
    local space = app.Character.hasGeneralBagSpace()
    local best, bestRank
    for id, entry in pairs(entries) do
        if not sealItems[id] and not state.later["pvp-armor:" .. id] then
            local offer = liveOffer(entry, snapshot, slots)
            local gain, empty
            if offer then gain, empty = app.Gear.merchantStatGain(offer.item, snapshot, state.prefs, true) end
            if gain then
                local markID = offer.mark.item
                if carried[markID] == nil then carried[markID] = availableMarks(state, markID) or false end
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
        pvpArmorPlan = rememberedOffer(state, snapshot, best, faction, vendor),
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

local function armorPursuit(state, snapshot, faction, vendor, honor)
    local record = state.pvpArmorTarget
    if not pvpAuto(state) or type(record) ~= "table" then return end
    local season, mode = seasonScope(snapshot)
    if not season then return end
    if record.faction ~= faction or record.vendor ~= vendor.id or record.build ~= snapshot.build
        or record.mode ~= mode or record.season ~= season then
        state.pvpArmorTarget = nil
        return
    end
    local reference, id = app.Gear.itemReference(record.reference)
    local mark = marks[record.mark]
    if not (reference and id == record.id and mark and E.integer(record.quantity) and record.quantity > 0
        and E.integer(record.honor) and record.honor > 0 and E.integer(record.coin)) then
        state.pvpArmorTarget = nil
        return
    end
    local key, owned = "pvp-armor:" .. id, F.itemCount(id)
    if (owned and owned > 0) or read(C_Item and C_Item.IsEquippedItem, id) == true then
        state.pvpArmorTarget = nil
        return
    end
    local held = availableMarks(state, record.mark)
    if owned ~= 0 or state.later[key] or not E.integer(honor) or not E.integer(held)
        or coinBlocker(record.coin, state, snapshot) then return end
    local item, unique = app.Character.comparePvPArmor(reference, snapshot)
    if not item or (unique and read(C_Item.GetItemCount, id, true, false, false, false) ~= 0) then return end
    app.Character.captureSavedGear(snapshot)
    if not app.Gear.merchantStatGain(item, snapshot, state.prefs, true) then return end

    local honorShort, markShort = math.max(0, record.honor - honor), math.max(0, record.quantity - held)
    local note = item.title .. ". Last checked at " .. vendor.name .. "."
    if honorShort > 0 then note = note .. " You need " .. honorShort .. " more Honor." end
    if markShort > 0 then note = note .. " You are " .. markShort .. " short on " .. mark.name .. "." end
    if honorShort == 0 and markShort == 0 then
        note = note .. " Your current Honor and marks cover the earlier quote. Recheck the offer at the merchant."
    end
    snapshot.pvpMilestone = note
    return { key = key, item = item, mark = mark, markShort = markShort, honorShort = honorShort, note = note }
end

local function returnToVendor(state, snapshot, vendor, pursuit)
    if app.Character.hasGeneralBagSpace() ~= true then return end
    local point = F.mapPoint(vendor.map, vendor.x, vendor.y)
    if not point then return end
    local range
    if state.prefs.sessionSeconds then
        range = app.Routes.arrivalRange
        local distance = app.Routes.distance(E.value(snapshot, "position"), point)
        if not distance or distance > range then return end
    end
    local item = pursuit.item
    return {
        key = pursuit.key, goal = "gear", content = "pvp", title = item.title,
        label = "Recheck armor offer", travelLabel = "Find armor vendor", destination = vendor.name,
        item = item.id, itemName = item.title, itemLink = item.link, pvpMilestone = pursuit.note,
        point = point, localRange = range, flightIntent = pursuit.key, phase = "verify", priority = 2, fallback = true,
        reason = "Open the quartermaster's offer to check the current price and stock.",
        evidence = "Prior exact armor quote, current carried resources and reviewed quartermaster",
    }
end

function PvPArmor.queue(snapshot, pursuit)
    if not pursuit then return end
    local offers = snapshot.battlegroundOffers or {}
    if pursuit.markShort > 0 then
        local id = pursuit.mark.battleground
        if offers[id] then return offers[id] end
        return nil, (snapshot.battlemasters or {})[id]
    end
    local bonus = app.PvPRewards.preferredQueue(snapshot, { needsHonor = true })
    if bonus then return bonus end
    local observed = snapshot.battleground
    if observed and knownQueues[observed.id] then return observed end
    for _, match in ipairs(app.Pack.pvpJourney.battlegrounds) do
        if offers[match.id] then return offers[match.id] end
    end
    return nil, snapshot.nearestBattlemaster
end

function PvPArmor.describeProgress(candidates, pursuit)
    if not pursuit or (pursuit.honorShort == 0 and pursuit.markShort == 0) then return end
    for _, step in ipairs(candidates) do
        local queue = step.battleground or matchMaps[step.battlegroundMap]
        local markWork = pursuit.markShort > 0 and queue == pursuit.mark.battleground
        local questWork = app.Quests.pvpJourney[step.quest]
            and (step.ordinaryPickup or step.phase == "objectives" or step.phase == "turnIn")
        local honorWork = pursuit.honorShort > 0 and (knownQueues[queue] or questWork)
        if step.content == "pvp" and not step.conflict and (markWork or honorWork) then
            local item = pursuit.item
            if not step.item then step.item, step.itemName, step.itemLink = item.id, item.title, item.link end
            step.pvpMilestone = pursuit.note
            if markWork then
                step.reason = step.reason .. " This battleground awards the " .. pursuit.mark.name .. " the item requires."
            elseif honorWork then
                step.reason = step.reason .. " This can earn Honor toward the armor."
            end
        end
    end
end

local function armorMerchant(context, position, vendor)
    if not (context.merchant and position and position.map == vendor.map) then return end
    local frame = F.plain(MerchantFrame)
    return read(field(frame, "IsVisible", "function"), frame) == true and F.creatureID("npc") == vendor.id
end

local function sealTarget(seal, state, snapshot, entry, honor)
    local worn = app.Character.pvpEquipmentSlot(snapshot, seal.slot)
    local _, id = app.Gear.itemReference(worn and worn.link)
    local reserve = state.prefs.materialReserve or {}
    if not id or baseArmor[id] ~= seal.item or not worn.title or worn.quality ~= app.Pack.pvpArmor.quality
        or snapshot.savedSetsReadable ~= true or (snapshot.savedSetItems or {})[id]
        or (reserve[id] or 0) > 0 or (reserve[seal.item] or 0) > 0 then return end
    local itemLevel = read(C_Item and C_Item.GetDetailedItemLevelInfo, worn.link)
    if itemLevel ~= pvpSeals.baseLevel then return end
    local key = "pvp-seal:" .. id
    local held = F.itemCount(seal.item)
    if not E.integer(held) or state.later[key] then return end
    local rank, points, cap = app.PvPRewards.rankProgress(seal.rank)
    if not rank then return end
    local offer = entry and app.PvPRewards.readMerchantOffer(entry.index, entry.link)
    local price = offer and offer.honor or seal.honor
    local note = worn.title .. " → " .. seal.name .. ". Requires Rank " .. seal.rank .. ". Your rank is " .. rank .. "."
    if points then note = note .. " " .. points .. " Rank Points to go." end
    if cap and rank < seal.rank and cap < seal.rank then
        note = note .. " This week's rank cap is " .. cap .. "."
        if rank == cap then note = note .. " You have reached it." end
    end
    if held == 0 then
        if E.integer(honor) then note = note .. " Honor " .. honor .. " / " .. price .. "." end
        note = note .. (offer and " Price from the open merchant." or " Check the current price at the quartermaster.")
    end
    return {
        profile = { item = seal.item, name = seal.name }, slot = { noun = "armor seal" },
        key = key, worn = worn, note = note, held = held, offer = offer,
        rankReady = rank >= seal.rank, rankOpen = rank < seal.rank and cap and rank < cap,
        capped = rank < seal.rank and cap == rank, needsHonor = held == 0 and E.integer(honor) and honor < price,
    }
end

local function sealStep(target, state, snapshot, context, vendor, position, honor)
    if not target.rankReady then return end
    local profile, offer = target.profile, target.offer
    local step = {
        key = target.key, goal = "gear", content = "pvp", title = profile.name,
        item = profile.item, itemName = profile.name, pvpMilestone = target.note,
        phase = "verify", priority = 1, fallback = true,
    }
    if target.held > 0 then
        step.label, step.priority, step.fallback = "Review armor upgrade", 6, nil
        step.reason = "Your bags contain this seal for " .. target.worn.title
            .. ". Check the item target, effects and set bonuses in the game before using it."
        step.evidence = "Current matching seal and equipped Premier armor"
    elseif offer then
        local reason, cash = nil, offer.cash
        if not E.integer(honor) or honor < offer.honor then
            reason = "Check your available Honor against the current offer."
        elseif not offer.ready then
            reason = "Check current stock and purchase requirements."
        elseif app.Character.hasGeneralBagSpace() ~= true then
            reason = "Check for a free slot in a general bag."
        else
            reason = coinBlocker(cash, state, snapshot)
        end
        step.destination, step.itemLink = vendor.name, offer.link
        step.reason = "This seal upgrades " .. target.worn.title .. ". The merchant asks for " .. offer.honor
            .. " Honor" .. (cash > 0 and (" and " .. cash .. " copper") or "") .. ". "
            .. (reason or "Review the item in the merchant window before buying.")
        step.evidence = "Current matching seal offer and equipped Premier armor"
        if reason then
            step.label = "Review armor seal"
        else
            snapshot.facts.pvpHonor = E.observed(honor, "Current Honor balance", snapshot.revision)
            step.label, step.phase, step.priority, step.fallback = "Buy armor seal", "buy", 4, nil
            step.merchantGearReview = true
            step.costs = { pvpHonor = offer.honor, cash = cash > 0 and cash or nil }
        end
    elseif not context.merchant and not target.needsHonor and E.integer(honor)
        and position and position.map == vendor.map and app.Character.hasGeneralBagSpace() == true then
        local point = F.mapPoint(vendor.map, vendor.x, vendor.y)
        local range = state.prefs.sessionSeconds and app.Routes.arrivalRange or app.Routes.serviceRange
        local distance = point and app.Routes.distance(position, point)
        if not distance or distance > range then return end
        step.label, step.travelLabel, step.destination = "Check seal offer", "Find armor seal", vendor.name
        step.point, step.localRange = point, range
        step.reason = "Speak with " .. vendor.name .. " to check the current price and stock for this upgrade to "
            .. target.worn.title .. "."
        step.evidence = "Current rank, equipped Premier armor and reviewed quartermaster"
    else
        return
    end
    return step
end

function PvPArmor.epicCandidate(state, snapshot, context)
    if not pvpAuto(state) or not eligibleScope(state, snapshot) then return end
    local vendor = app.Pack.pvpArmor.vendors[E.value(snapshot, "faction")]
    if not vendor then return end
    local position = E.value(snapshot, "position")
    local entries = armorMerchant(context, position, vendor) and offerIndex(context, vendor) or {}
    local wallet = read(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, honorCurrency)
    local honor = field(wallet, "quantity", "number")
    local bestStep, bestTarget, bestRank
    for _, seal in ipairs(pvpSeals.seals) do
        local target = sealTarget(seal, state, snapshot, entries[seal.item], honor)
        if target then
            local step = sealStep(target, state, snapshot, context, vendor, position, honor)
            local rank = step and (step.fallback and 2 or step.priority) or ((target.rankOpen or target.needsHonor) and 1 or 0)
            if not bestRank or rank > bestRank then bestStep, bestTarget, bestRank = step, target, rank end
        end
    end
    if bestTarget then snapshot.pvpMilestone = bestTarget.note end
    return bestStep, bestTarget
end

function PvPArmor.candidate(state, snapshot, context)
    if not eligibleScope(state, snapshot) then return end
    local faction = E.value(snapshot, "faction")
    local vendor = app.Pack.pvpArmor.vendors[faction]
    if not vendor then return end
    local owned = receivedArmor(state, snapshot, faction)
    local pursuit = state.pvpArmorTarget
    if owned and type(pursuit) == "table" and pursuit.id == owned.item then state.pvpArmorTarget = nil end
    if owned and not state.later[owned.key] then return owned end
    if not context.merchant and state.prefs.content ~= "pvp" then return end

    local wallet = read(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, honorCurrency)
    local honor, cap = field(wallet, "quantity", "number"), field(wallet, "maxQuantity", "number")
    local atCap = E.integer(cap) and cap > 0 and honor == cap and field(wallet, "useTotalEarnedForMaxQty", "boolean") == false
    if not atCap then context.pvpArmorReviewed = nil end
    local position = E.value(snapshot, "position")
    if context.merchant then
        if armorMerchant(context, position, vendor) then
            if atCap then context.pvpArmorReviewed = vendor.id end
            return armorOffer(state, snapshot, context, vendor, honor, faction)
        end
        return
    end
    pursuit = armorPursuit(state, snapshot, faction, vendor, honor)
    if pursuit then
        if pursuit.honorShort > 0 or pursuit.markShort > 0 then return nil, pursuit end
        return returnToVendor(state, snapshot, vendor, pursuit)
    end
    if not atCap or context.pvpArmorReviewed == vendor.id or not position or position.map ~= vendor.map then return end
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
