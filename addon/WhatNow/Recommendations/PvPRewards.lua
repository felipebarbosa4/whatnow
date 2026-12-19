local _, app = ...
local PvPRewards = {}
app.PvPRewards = PvPRewards

local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local insignia, cloaks, necklaces = app.Pack.pvpInsignia, app.Pack.pvpCloaks, app.Pack.pvpNecklaces
local back = { key = "BackSlot", kind = "INVTYPE_CLOAK", label = "back", noun = "cloak" }
local neck = { key = "NeckSlot", kind = "INVTYPE_NECK", label = "neck", noun = "necklace" }
local byQueue, byMap = {}, {}
for _, battleground in ipairs(app.Pack.pvpJourney.battlegrounds) do
    byQueue[battleground.id], byMap[battleground.map] = battleground, battleground
end

local function insigniaKey(item)
    return "pvp-insignia:" .. item
end

function PvPRewards.observeFlightAcquisition(state, snapshot)
    local budget = state.flight
    if not budget or budget.completed or not snapshot.compatible or E.value(snapshot, "unsafe") ~= false then return end
    local trinket = insignia.factions[E.value(snapshot, "faction")]
    if not trinket or budget.intent ~= insigniaKey(trinket.item) then return end
    local count = F.itemCount(trinket.item)
    if (count and count > 0) or read(C_Item and C_Item.IsEquippedItem, trinket.item) == true
        or snapshot.bankedInsignia == trinket.item then
        -- A later acquisition can still be useful, so record completion on this ledger.
        budget.completed = true
    end
end

function PvPRewards.gearScope(state, snapshot)
    local prefs = state.prefs
    local queue = snapshot.battleground or (prefs.goal == "gear" and F.battlefieldQueue())
    return prefs.content ~= "pve" and (not prefs.goal or prefs.goal == "gear")
        and not prefs.compareItem and not app.Gear.lootGoal(state)
        and not (state.craft and state.craft.gear and not (state.progress[state.craft.key] or {}).client)
        and E.value(snapshot, "unsafe") == false and not app.State.isPaused(state)
        and read(C_GameRules and C_GameRules.IsHardcoreActive) == false and read(C_PvP and C_PvP.IsBattleground) ~= true
        and not (queue and queue.status ~= "available")
end

function PvPRewards.openQuartermaster(context, vendor)
    if not context.merchant then return end
    local frame = F.plain(MerchantFrame)
    return read(field(frame, "IsVisible", "function"), frame) == true and F.creatureID("npc") == vendor.id
end

function PvPRewards.gearCoinBlocker(coin, state, snapshot)
    if coin == 0 then return end
    local prefs, cash = state.prefs, E.value(snapshot, "cash")
    local reserve = (prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    if not E.integer(prefs.gearBudget) or coin > prefs.gearBudget then
        return "Check the equipment cap for the coin price."
    end
    if not E.integer(cash) or coin + reserve > cash then return "Keep your coin reserve and any committed fare." end
end

function PvPRewards.rankProgress(requiredRank)
    local api = C_MajorFactions
    local track = read(api and api.GetMajorFactionProgressionInfo, insignia.rankTrack)
    local rank = field(track, "renownLevel", "number")
    if not E.integer(rank) then return end
    local cap = field(track, "currentWeekProgressiveMaxLevel", "number")
    if not E.integer(cap) or cap < rank then cap = nil end
    if rank >= requiredRank then return rank, nil, cap end
    local total = read(api.GetTotalReputationForRenownLevel, insignia.rankTrack, rank)
    local required = read(api.GetTotalReputationForRenownLevel, insignia.rankTrack, requiredRank)
    local earned = field(track, "renownReputationEarned", "number")
    local remaining
    if E.integer(total) and E.integer(required) and E.integer(earned) and total + earned < required then
        remaining = required - total - earned
    end
    return rank, remaining, cap
end

local function milestone(target, points, cap)
    local profile, rank, requiredRank = target.profile, target.rank, target.gear.requiredRank
    local rankText = rank and ("PvP Rank " .. rank .. " / " .. requiredRank .. ".")
        or ("Check your PvP rank in the game. This item requires Rank " .. requiredRank .. ".")
    if rank and rank >= requiredRank and target.gear == insignia then rankText = rankText .. " Rank requirement met." end
    if points then rankText = rankText .. " " .. points .. " Rank Points to go." end
    if rank and rank < requiredRank and cap and cap < requiredRank then
        rankText = rankText .. " This week's rank cap is " .. cap .. "."
        if cap == rank then rankText = rankText .. " You have reached that cap." end
    end
    local honorText = target.honor and ("Honor " .. target.honor .. " / " .. target.honorCost .. ".")
        or ("Check your Honor balance in the game. This item costs " .. target.honorCost .. " Honor.")
    if target.needsHonor then honorText = honorText .. " Need " .. (target.honorCost - target.honor) .. " more Honor." end
    if target.gear == insignia and target.honor and target.honor >= target.honorCost then
        honorText = honorText .. " " .. (target.honor - target.honorCost) .. " Honor left at this price."
    end
    local description = profile.name .. " removes movement impairments and effects that cause loss of control."
    if target.statReview then
        description = profile.name .. ". " .. target.statReview .. " Review enhancements and effects in the game."
        if target.alternative then description = description .. " Also compare " .. target.alternative .. "." end
    end
    local marks = ""
    if target.gear.mark then
        marks = "\n" .. target.gear.mark.name .. " available " .. (target.marks or "unknown") .. " / " .. target.markCost .. "."
        if target.protectedMarks > 0 then marks = marks .. " " .. target.protectedMarks .. " reserved." end
    end
    local source = ""
    if target.gear == insignia then
        local cash = target.offer and target.offer.cash or insignia.coinTarget
        local coin = math.floor(cash / 10000) .. "g " .. math.floor(cash % 10000 / 100) .. "s " .. cash % 100 .. "c"
        source = "\n" .. (target.offer and "Merchant coin price " or "Published coin estimate ") .. coin
            .. ". " .. profile.vendor.name .. " · " .. profile.vendor.hall .. ", " .. profile.city .. "."
    end
    return description .. "\n" .. rankText .. "\n" .. honorText .. marks .. source
end

local function merchantCosts(index, mark)
    local terms = mark and 2 or 1
    if read(GetMerchantItemCostInfo, index) ~= terms then return end
    local honor, marks
    for term = 1, terms do
        local kind, id, amount = F.merchantCostTerm(index, term)
        if kind == "Currency" and id == insignia.honorCurrency and not honor then
            honor = amount
        elseif mark and kind == "Item" and id == mark.item and not marks then
            marks = amount
        else
            return
        end
    end
    if honor and (not mark or marks) then return honor, marks end
end

function PvPRewards.readMerchantOffer(index, link, mark)
    local row = read(C_MerchantFrame and C_MerchantFrame.GetItemInfo, index)
    if type(row) ~= "table" or type(row.currencyID) ~= "nil" or type(row.spellID) ~= "nil"
        or field(row, "stackCount", "number") ~= 1 or field(row, "hasExtendedCost", "boolean") ~= true then return end
    local cash = field(row, "price", "number")
    local honor, marks = merchantCosts(index, mark)
    if not E.integer(cash) or not honor or read(GetMerchantItemLink, index) ~= link then return end
    local stock = field(row, "numAvailable", "number")
    return { link = link, cash = cash, honor = honor, marks = marks, ready = (stock == -1 or (E.integer(stock) and stock > 0))
        and field(row, "isUsable", "boolean") == true and field(row, "isPurchasable", "boolean") == true
        and read(CanAffordMerchantItem, index) == true }
end

local function merchantOffer(item, mark)
    local count = read(GetMerchantNumItems)
    if not E.integer(count) or count > 80 then return end
    local offer
    for index = 1, count do
        local link = read(GetMerchantItemLink, index)
        local _, id = app.Gear.itemReference(link)
        if id == item then
            if offer then return end
            offer = PvPRewards.readMerchantOffer(index, link, mark)
            if not offer then return end
        end
    end
    return offer
end

local function purchaseBlocker(target, state, snapshot)
    local offer, honor = target.offer, target.honor
    if honor == nil then return "Check your available Honor in the game." end
    if honor < offer.honor then return "You need " .. (offer.honor - honor) .. " more Honor." end
    if target.checkStorage then return "Confirm whether the matching item is in your personal bank." end
    if offer.marks then
        local marks = target.gear.mark.name
        if target.marks == nil then return "Check your carried " .. marks .. "." end
        if target.marks < offer.marks then return "You need " .. (offer.marks - target.marks) .. " more available " .. marks .. "." end
        local stats = read(C_Item and C_Item.GetItemStats, offer.link)
        if not app.Gear.reviewPvPAccessory(stats, target.worn, snapshot, state.prefs, target.slot) then
            return "Compare the current item and your " .. target.slot.label .. " slot before buying."
        end
    end
    if not offer.ready then return "Check the stock and purchase requirements in the merchant window." end
    local prefs, cash = state.prefs, E.value(snapshot, "cash")
    local cap = prefs.gearBudget
    if not E.integer(cap) then return "Set an equipment cap under Settings and Spending to allow purchase guidance." end
    if offer.cash > cap then return "This price is above your " .. cap .. " copper equipment cap." end
    local protected = (prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    if not E.integer(cash) then return "Check your available coin in the game." end
    if offer.cash + protected > cash then return "Keep " .. protected .. " copper for your reserve and any committed flight." end
    if app.Character.hasGeneralBagSpace() ~= true then return "Check for a free slot in a general bag." end
end

local function vendorStep(target, state, snapshot)
    local profile, offer = target.profile, target.offer
    local vendor, viewingVendor = profile.vendor, target.viewingVendor
    local noun = target.slot and target.slot.noun or "trinket"
    local key = target.slot and ("pvp-" .. noun .. ":" .. profile.item) or insigniaKey(profile.item)
    local point = not viewingVendor and F.mapPoint(vendor.map, vendor.x, vendor.y, vendor.id) or nil
    local ready, reason, blocker
    if offer then
        blocker = purchaseBlocker(target, state, snapshot)
        ready = blocker == nil
        local price = offer.honor .. " Honor"
        if offer.marks then price = price .. ", " .. offer.marks .. " " .. target.gear.mark.name end
        reason = "The merchant lists this " .. noun .. " for " .. price .. " and " .. offer.cash .. " copper. "
            .. (blocker or "This fits your equipment cap, coin reserve and free bag space. Buy it from the merchant.")
    elseif viewingVendor then
        reason = "Check the " .. noun .. " in the open merchant window for its current price, requirements and stock."
    else
        reason = "Speak with " .. vendor.name .. " in " .. vendor.hall .. " to check the current " .. noun .. " offer."
    end
    local costs = ready and { cash = offer.cash, pvpHonor = offer.honor } or nil
    if costs and offer.marks then costs[target.markResource] = offer.marks end
    local purchase
    if target.gear == insignia then
        purchase = { vendor = vendor.name, city = profile.city, honor = target.honor, honorCost = target.honorCost,
            coin = offer and offer.cash or target.gear.coinTarget, quoted = offer ~= nil,
            cash = E.value(snapshot, "cash"),
            reason = ready and "Breaks crowd control" or (blocker or target.tripBlocker
                or (target.tripReady and "Ready at base price" or "Confirm price and stock")) }
    end
    return {
        key = key, goal = "gear", content = "pvp", title = profile.name, item = profile.item,
        itemName = profile.name, itemLink = offer and offer.link,
        label = ready and ("Buy PvP " .. noun) or ("Check " .. noun .. " price"), travelLabel = "Find PvP vendor",
        destination = viewingVendor and vendor.name or vendor.hall, point = point, flightIntent = point and key,
        phase = ready and "buy" or "verify", priority = 6, fallback = not ready, pvpMilestone = target.note,
        insigniaPriority = target.gear == insignia and (ready or target.tripReady), pvpPurchase = purchase,
        destinationCash = point and target.tripReady and insignia.coinTarget or nil,
        reason = reason, evidence = offer and "Current offer at the faction PvP vendor"
            or "Current PvP rank and reviewed faction vendor",
        costs = costs,
    }
end

local function cloakTarget(state, snapshot, faction, vendor)
    local worn = app.Character.pvpEquipmentSlot(snapshot, back.key)
    if not (worn and (worn.link or worn.empty)) then return end
    local _, equipped = app.Gear.itemReference(worn.link)
    local target
    for _, variant in ipairs(cloaks.variants) do
        local item = variant.items[faction]
        if equipped == item or F.itemCount(item) ~= 0 then return end
        local review = app.Gear.reviewPvPAccessory(variant.stats, worn, snapshot, state.prefs, back)
        if review then
            if target then
                target.alternative = variant.name
            else
                target = { gear = cloaks, worn = worn, statReview = review, slot = back,
                    profile = { item = item, name = variant.name, vendor = vendor } }
            end
        end
    end
    return target
end

local function necklaceTarget(state, snapshot, faction, vendor)
    local worn = app.Character.pvpEquipmentSlot(snapshot, neck.key)
    if not (worn and (worn.link or worn.empty)) then return end
    local profile = necklaces.factions[faction]
    local _, equipped = app.Gear.itemReference(worn.link)
    if equipped == profile.item or F.itemCount(profile.item) ~= 0 then return end
    local review = app.Gear.reviewPvPAccessory(necklaces.stats, worn, snapshot, state.prefs, neck)
    if review then
        return { gear = necklaces, worn = worn, statReview = review, slot = neck,
            profile = { item = profile.item, name = profile.name, vendor = vendor } }
    end
end

local function needsMarksFrom(target, battleground)
    return target.needsMarks and battleground == target.gear.mark.battleground
end

local function contributes(step, target, battleground)
    if step.goal ~= "pvp" or step.conflict then return false end
    if app.Quests.pvpJourney[step.quest] and (step.ordinaryPickup or step.phase == "turnIn" or step.phase == "objectives") then
        return target.rankOpen or target.needsHonor or needsMarksFrom(target, battleground and battleground.id)
    end
    return battleground and (target.needsHonor or (target.rankOpen and battleground.rankPoints)
        or needsMarksFrom(target, battleground.id))
end

function PvPRewards.insigniaScope(state, snapshot)
    local prefs = state.prefs
    if prefs.content == "pve" or prefs.compareItem or app.Gear.lootGoal(state) then return end
    if prefs.goal == "gear" and app.GearPlan.focus(state, snapshot) == "pvp" then return "gear" end
    if prefs.goal then return end
    if prefs.content == "pvp" then return "pvp" end
    if state.current then
        for id, quest in pairs(state.accepted) do
            if quest.key == state.current and not (quest.rewarded or quest.removed) and app.Quests.pvpJourney[id] then
                return "pvp"
            end
        end
    end
    return "both"
end

local function insigniaTripBlocker(target, state, snapshot)
    if target.checkStorage then return "Confirm personal bank ownership." end
    local amount, prefs = target.offer and target.offer.cash or insignia.coinTarget, state.prefs
    local cash = E.value(snapshot, "cash")
    if amount > 0 then
        local protected = (prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
        if not E.integer(cash) then return "Check available coin." end
        if cash < amount + protected then return "Need " .. (amount + protected - cash) .. " more copper after reserves." end
        if E.integer(prefs.gearBudget) and prefs.gearBudget < amount then return "Above equipment cap." end
    end
    if app.Character.hasGeneralBagSpace() ~= true then return "Check general bag space." end
end

function PvPRewards.observe(state, snapshot, context, home)
    local scope = PvPRewards.insigniaScope(state, snapshot)
    local level = E.value(snapshot, "level")
    if not scope or E.value(snapshot, "unsafe") ~= false or not (E.integer(level) and level >= app.Pack.levelCap)
        or read(C_GameRules and C_GameRules.IsHardcoreActive) ~= false then return end
    local mixed, explicit = scope == "both", scope == "gear"
    local match = snapshot.battleground
    if mixed and (state.finish or (state.flight and state.flight.pending) or app.State.isPaused(state)
        or E.value(snapshot, "groupSize") ~= 0 or read(IsInInstance) ~= false
        or (match and match.status ~= "available")) then return end
    local faction = E.value(snapshot, "faction")
    local trinket = insignia.factions[faction]
    if not trinket then return end
    local rank, points, cap = PvPRewards.rankProgress(insignia.requiredRank)
    local wallet = read(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, insignia.honorCurrency)
    local honor = field(wallet, "quantity", "number")
    if not E.integer(honor) then honor = nil end
    local vendor = trinket.vendor
    local viewingVendor = PvPRewards.openQuartermaster(context, vendor)
    if mixed and (not rank or rank < insignia.requiredRank or not honor
        or (not viewingVendor and honor < insignia.honorTarget)) then return end
    snapshot.facts.pvpHonor = E.observed(honor, "Honor currency", snapshot.revision)
    local count = F.itemCount(trinket.item)
    local equipped = read(C_Item and C_Item.IsEquippedItem, trinket.item)
    local banked = snapshot.bankedInsignia == trinket.item
    local carried = count and count > 0
    local total = not (equipped == true or carried or banked) and F.itemCount(trinket.item, true)
    local stored = E.integer(total) and total > 0
    local exact = equipped == true or carried or banked or stored
    local equivalent
    if not exact then
        local seen = context.seenBankInsignia
        local held = seen and seen.factionItem == trinket.item and F.itemCount(seen.id, true)
        equivalent = snapshot.bankedInsigniaEquivalent or (held and held > 0 and seen.name)
            or app.Character.insigniaEquivalent(trinket.item, snapshot, context)
    end
    local owned = exact or equivalent ~= nil
    local target
    if not owned and count == 0 and equipped == false then
        target = { gear = insignia, profile = trinket, explicit = explicit, checkStorage = not E.integer(total) }
    end
    snapshot.insigniaAcquisition = {
        key = insigniaKey(trinket.item), item = trinket.item, title = trinket.name, goal = "gear", content = "pvp",
        label = "Review PvP trinket", destination = vendor.name .. " · " .. trinket.city,
        point = F.mapPoint(vendor.map, vendor.x, vendor.y, vendor.id), rank = rank, requiredRank = insignia.requiredRank,
        honor = honor, honorCost = insignia.honorTarget, coin = insignia.coinTarget, owned = owned == true,
        evidence = insignia.costSource,
        status = owned and "Owned" or (not target and "Check ownership" or nil),
        reason = owned and (equivalent and (equivalent .. " reports the same activation spell.")
            or (banked and "A matching item is in the open personal bank.")
            or (stored and "The game reports a matching stored copy.") or "The matching item is equipped or carried.")
            or "Breaks movement impairments and effects that cause loss of control. Review your carried trinkets and unobserved storage.",
    }
    if owned and not (explicit or mixed) then
        target = cloakTarget(state, snapshot, faction, trinket.vendor) or necklaceTarget(state, snapshot, faction, trinket.vendor)
    end
    if not target then return end
    local gear, profile = target.gear, target.profile
    if gear ~= insignia then rank, points, cap = PvPRewards.rankProgress(gear.requiredRank) end
    target.viewingVendor = viewingVendor
    local offer = target.viewingVendor and merchantOffer(profile.item, gear.mark)
    target.offer, target.rank, target.honor = offer, rank, honor
    target.honorCost = offer and offer.honor or gear.honorTarget
    local needsRank = rank and rank < gear.requiredRank
    target.capped = needsRank and cap == rank
    target.rankOpen = needsRank and not target.capped
    target.needsHonor = honor and honor < target.honorCost
    if gear.mark then
        local mark, reserve = gear.mark, state.prefs.materialReserve or {}
        local held = F.itemCount(mark.item)
        target.protectedMarks = reserve[mark.item] or 0
        target.marks = held and math.max(0, held - target.protectedMarks)
        target.markCost = offer and offer.marks or mark.count
        target.needsMarks = target.marks and target.marks < target.markCost
        target.markResource = app.Professions.resource(mark.item)
        snapshot.facts[target.markResource] = E.observed(target.marks, "Available carried " .. mark.name, snapshot.revision)
    end
    target.note = milestone(target, points, cap)
    if gear == insignia then
        local row = snapshot.insigniaAcquisition
        row.reason = target.note .. "\nCheck the effects of any trinkets in unopened storage."
        row.honorCost, row.offer = target.honorCost, offer
        row.coin = offer and offer.cash or row.coin
        local blocker = offer and purchaseBlocker(target, state, snapshot)
        target.tripBlocker = insigniaTripBlocker(target, state, snapshot)
        target.tripReady = not target.viewingVendor and not target.tripBlocker
            and rank ~= nil and rank >= gear.requiredRank and honor ~= nil and honor >= target.honorCost
        row.blocker = blocker or target.tripBlocker
        local cash = E.value(snapshot, "cash")
        local shortCoin = E.integer(cash) and cash < row.coin
        row.status = target.capped and "Future rank" or needsRank and "Needs rank"
            or (rank == nil and "Check rank") or target.needsHonor and "Needs Honor"
            or (honor == nil and "Check Honor") or target.checkStorage and "Check ownership" or shortCoin and "Needs coin"
            or (offer and not blocker and "Ready") or "Check offer"
        if shortCoin then row.blocker = "You need " .. (row.coin - cash) .. " more copper before reserve." end
        row.label = target.needsHonor and "Earn more Honor" or target.capped and "Wait for reset"
            or needsRank and "Earn Rank Points" or (rank == nil and "Check PvP rank")
            or (honor == nil and "Check Honor balance")
            or row.status == "Check ownership" and "Check ownership"
            or row.status == "Ready" and "Buy PvP trinket" or "Check trinket price"
        if mixed and row.status ~= "Ready" then
            local position = E.value(snapshot, "position")
            if not (target.tripReady and position and row.point) then return end
            if state.prefs.sessionSeconds and (app.Routes.distance(position, row.point) or math.huge) > app.Routes.arrivalRange then
                local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
                -- Same-map guidance walks to the vendor. A trip duration cannot establish that walk.
                if not remaining or remaining <= 0 or position.map == row.point.map then return end
                local step = vendorStep(target, state, snapshot)
                F.captureDirectFlightOffers(snapshot, row.point.map)
                local timing = app.Routes.measuredApproach(state, snapshot, step, position, home, remaining)
                if not timing then return end
                step.timedVendorTrip = true
                step.travelRecheckAt = snapshot.observedAt and snapshot.observedAt + timing.expiresAt - snapshot.serverTime
                target.vendorStep = step
            end
        end
    end
    snapshot.pvpMilestone = target.note
    return target
end

function PvPRewards.queuePriority(target, offer)
    local match = byQueue[offer.id]
    if not match then return 0 end
    return (needsMarksFrom(target, match.id) and 4 or 0)
        + (target.rankOpen and match.rankPoints and 2 or 0)
        + (target.needsHonor and offer.holiday == true and 1 or 0)
end

function PvPRewards.preferredQueue(snapshot, target, panel)
    local observed, offers = snapshot.battleground, snapshot.battlegroundOffers
    if not target or (observed and observed.status ~= "available") then return end
    local localMarkStop = target.needsMarks and (snapshot.battlemasters or {})[target.gear.mark.battleground]
    if not (offers and observed) then return nil, localMarkStop end
    local picked, score = nil, 0
    for _, battleground in ipairs(app.Pack.pvpJourney.battlegrounds) do
        local offer = offers[battleground.id]
        if offer then
            local priority = PvPRewards.queuePriority(target, offer)
            if priority > score or (priority > 0 and priority == score and offer.id == observed.id) then
                picked, score = offer, priority
            end
        end
    end
    if picked then
        local open = panel and offers[panel]
        local stop = open and (snapshot.battlemasters or {})[panel]
        if stop and stop.distance <= app.Routes.arrivalRange and PvPRewards.queuePriority(target, open) == score then
            return open
        end
        return picked
    end
    return nil, localMarkStop or (target.rankOpen and not target.needsHonor and snapshot.nearestBattlemaster)
end

function PvPRewards.candidates(state, snapshot, target, candidates)
    if not target then return end
    local profile, rank, honor = target.profile, target.rank, target.honor
    local battleground = snapshot.battleground
    local busy = battleground and battleground.status ~= "available"
    local hasMarks = not target.gear.mark or (target.marks and target.marks >= target.markCost)
    if not busy and rank and rank >= target.gear.requiredRank
        and (target.viewingVendor or (hasMarks and honor and honor >= target.honorCost)) then
        candidates[#candidates + 1] = target.vendorStep or vendorStep(target, state, snapshot)
        return
    end
    local advancing = PvPRewards.describeProgress(candidates, target)
    if target.explicit and not busy and not advancing then
        local row = snapshot.insigniaAcquisition
        candidates[#candidates + 1] = {
            key = row.key, goal = "gear", content = "pvp", title = row.title,
            item = row.item, itemName = row.title, label = row.label, phase = "verify",
            priority = 2, fallback = true, reason = row.reason, evidence = "Reviewed Forever faction reward",
        }
    end
end

function PvPRewards.describeProgress(candidates, target)
    if not target then return end
    local profile, advancing = target.profile, false
    for _, step in ipairs(candidates) do
        local match = byMap[step.battlegroundMap] or byQueue[step.battleground or step.questBattleground]
        if not step.pvpMilestone and contributes(step, target, match) then
            advancing = true
            if not step.item then step.item, step.itemName = profile.item, profile.name end
            step.pvpMilestone = target.note
            if target.explicit then
                step.progressionGoal, step.gearAcquisition = "gear", insigniaKey(profile.item)
            end
            if match and match.rankPoints and target.rankOpen then
                step.reason = step.reason .. " This battleground can earn Rank Points toward the "
                    .. (target.slot and target.slot.noun or "Insignia") .. "."
            end
            if match and needsMarksFrom(target, match.id) then
                step.reason = step.reason .. " This battleground awards the " .. target.gear.mark.name
                    .. " this " .. target.slot.noun .. " requires."
            end
            if step.holidayHonor and target.needsHonor then
                step.reason = step.reason .. " The game shows bonus Honor for " .. step.title .. "."
            end
        elseif not step.pvpMilestone and match and target.capped then
            step.pvpMilestone = target.note
        end
    end
    return advancing
end
