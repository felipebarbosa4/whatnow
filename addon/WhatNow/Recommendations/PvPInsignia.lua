local _, app = ...
local PvPInsignia = {}
app.PvPInsignia = PvPInsignia

local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local data = app.Pack.pvpInsignia
local byQueue, byMap = {}, {}
for _, battleground in ipairs(app.Pack.pvpJourney.battlegrounds) do
    byQueue[battleground.id], byMap[battleground.map] = battleground, battleground
end

local function rankProgress()
    local api = C_MajorFactions
    local track = read(api and api.GetMajorFactionProgressionInfo, data.rankTrack)
    local rank = field(track, "renownLevel", "number")
    if not E.integer(rank) then return end
    local cap = field(track, "currentWeekProgressiveMaxLevel", "number")
    if not E.integer(cap) or cap < rank then cap = nil end
    if rank >= data.requiredRank then return rank, nil, cap end
    local total = read(api.GetTotalReputationForRenownLevel, data.rankTrack, rank)
    local required = read(api.GetTotalReputationForRenownLevel, data.rankTrack, data.requiredRank)
    local earned = field(track, "renownReputationEarned", "number")
    local remaining
    if E.integer(total) and E.integer(required) and E.integer(earned) and total + earned < required then
        remaining = required - total - earned
    end
    return rank, remaining, cap
end

local function milestone(profile, rank, points, cap, honor, honorCost)
    local rankText = rank and ("PvP Rank " .. rank .. " / " .. data.requiredRank .. ".")
        or ("Check your PvP rank in the game. This item requires Rank " .. data.requiredRank .. ".")
    if points then rankText = rankText .. " " .. points .. " Rank Points to go." end
    if rank and rank < data.requiredRank and cap and cap < data.requiredRank then
        rankText = rankText .. " This week's rank cap is " .. cap .. "."
        if cap == rank then rankText = rankText .. " You have reached that cap." end
    end
    local honorText = honor and ("Honor " .. honor .. " / " .. honorCost .. ".")
        or ("Check your Honor balance in the game. This item costs " .. honorCost .. " Honor.")
    return profile.name .. " removes movement impairments and effects that cause loss of control.\n"
        .. rankText .. "\n" .. honorText
end

local function honorCost(index)
    if read(GetMerchantItemCostInfo, index) ~= 1 then return end
    local _, amount, link = read(GetMerchantItemCostItem, index, 1)
    if not E.integer(amount) or amount == 0 then return end
    if type(link) == "string" then
        local currency = link:match("|Hcurrency:(%d+)[|:]")
        if currency then return tonumber(currency) == data.honorCurrency and amount or nil end
        if app.Gear.itemReference(link) then return end
    end
    local currency = Enum and F.plain(Enum.TooltipDataType) and F.plain(Enum.TooltipDataType.Currency)
    local info = read(C_TooltipInfo and C_TooltipInfo.GetMerchantCostItem, index, 1)
    if E.integer(currency) and field(info, "type", "number") == currency
        and field(info, "id", "number") == data.honorCurrency then return amount end
end

local function merchantOffer(item)
    local count = read(GetMerchantNumItems)
    if not E.integer(count) or count > 80 then return end
    local offer
    for index = 1, count do
        local link = read(GetMerchantItemLink, index)
        local _, id = app.Gear.itemReference(link)
        if id == item then
            if offer then return end
            local row = read(C_MerchantFrame and C_MerchantFrame.GetItemInfo, index)
            if type(row) ~= "table" or type(row.currencyID) ~= "nil" or type(row.spellID) ~= "nil"
                or field(row, "stackCount", "number") ~= 1 or field(row, "hasExtendedCost", "boolean") ~= true then return end
            local cash, honor = field(row, "price", "number"), honorCost(index)
            if not E.integer(cash) or not honor or read(GetMerchantItemLink, index) ~= link then return end
            local stock = field(row, "numAvailable", "number")
            offer = { link = link, cash = cash, honor = honor, ready = (stock == -1 or (E.integer(stock) and stock > 0))
                and field(row, "isUsable", "boolean") == true and field(row, "isPurchasable", "boolean") == true
                and read(CanAffordMerchantItem, index) == true }
        end
    end
    return offer
end

local function purchaseBlocker(offer, state, snapshot, honor)
    if honor == nil then return "Check your available Honor in the game." end
    if honor < offer.honor then return "You need " .. (offer.honor - honor) .. " more Honor." end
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

local function vendorStep(profile, state, snapshot, viewingVendor, offer, honor, note)
    local vendor = profile.vendor
    local key = "pvp-insignia:" .. profile.item
    local point = not viewingVendor and F.mapPoint(vendor.map, vendor.x, vendor.y) or nil
    local ready, reason
    if offer then
        local blocker = purchaseBlocker(offer, state, snapshot, honor)
        ready = blocker == nil
        reason = "The merchant lists this trinket for " .. offer.honor .. " Honor and " .. offer.cash .. " copper. "
            .. (blocker or "This fits your equipment cap, coin reserve and free bag space. Buy it from the merchant.")
    elseif viewingVendor then
        reason = "Check the trinket in the open merchant window for its current price, requirements and stock."
    else
        reason = "Speak with " .. vendor.name .. " in " .. vendor.hall .. " to check the current trinket offer."
    end
    return {
        key = key, goal = "gear", content = "pvp", title = profile.name, item = profile.item,
        itemName = profile.name, itemLink = offer and offer.link,
        label = ready and "Buy PvP trinket" or "Check trinket price", travelLabel = "Find PvP vendor",
        destination = viewingVendor and vendor.name or vendor.hall, point = point, flightIntent = point and key,
        phase = ready and "buy" or "verify", priority = 6, fallback = not ready, pvpMilestone = note,
        reason = reason, evidence = offer and "Current offer at the faction PvP vendor"
            or "Current PvP rank and reviewed faction vendor",
        costs = ready and { cash = offer.cash, pvpHonor = offer.honor } or nil,
    }
end

local function contributes(step, target, battleground)
    if step.goal ~= "pvp" or step.conflict then return false end
    if app.Quests.pvpJourney[step.quest] and (step.ordinaryPickup or step.phase == "turnIn" or step.phase == "objectives") then
        return target.rankOpen or target.needsHonor
    end
    return battleground and (target.needsHonor or (target.rankOpen and battleground.rankPoints))
end

function PvPInsignia.observe(state, snapshot, context)
    if state.prefs.goal or state.prefs.content ~= "pvp" or E.value(snapshot, "unsafe") ~= false
        or read(C_GameRules and C_GameRules.IsHardcoreActive) ~= false then return end
    local profile = data.factions[E.value(snapshot, "faction")]
    if not profile or F.itemCount(profile.item) ~= 0 or read(C_Item and C_Item.IsEquippedItem, profile.item) ~= false then return end

    local rank, points, cap = rankProgress()
    local wallet = read(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, data.honorCurrency)
    local honor = field(wallet, "quantity", "number")
    if not E.integer(honor) then honor = nil end
    snapshot.facts.pvpHonor = E.observed(honor, "Honor currency", snapshot.revision)
    local viewingVendor = context.merchant and MerchantFrame and read(MerchantFrame.IsVisible, MerchantFrame) == true
        and F.creatureID("npc") == profile.vendor.id
    local offer = viewingVendor and merchantOffer(profile.item)
    local cost = offer and offer.honor or data.honorTarget
    local note = milestone(profile, rank, points, cap, honor, cost)
    snapshot.pvpMilestone = note
    local needsRank = rank and rank < data.requiredRank
    local capped = needsRank and cap == rank
    return { profile = profile, rank = rank, rankOpen = needsRank and not capped, capped = capped,
        needsHonor = honor and honor < cost, honor = honor, cost = cost, viewingVendor = viewingVendor, offer = offer, note = note }
end

function PvPInsignia.preferredQueue(snapshot, target)
    local observed, offers = snapshot.battleground, snapshot.battlegroundOffers
    if not (target and (target.rankOpen or target.needsHonor) and offers and observed and observed.status == "available") then return end
    local picked, score = nil, 0
    for _, battleground in ipairs(app.Pack.pvpJourney.battlegrounds) do
        local offer = offers[battleground.id]
        if offer then
            local advancesRank = target.rankOpen and battleground.rankPoints
            local bonusHonor = target.needsHonor and offer.holiday == true
            local priority = (advancesRank and 2 or 0) + (bonusHonor and 1 or 0)
            if priority > score or (priority > 0 and priority == score and offer.id == observed.id) then
                picked, score = offer, priority
            end
        end
    end
    local checkLocal = not picked and target.rankOpen and not target.needsHonor and snapshot.nearestBattlemaster ~= nil
    return picked, checkLocal
end

function PvPInsignia.candidates(state, snapshot, target, candidates)
    if not target then return end
    local profile, rank, honor = target.profile, target.rank, target.honor
    local battleground = snapshot.battleground
    local busy = battleground and battleground.status ~= "available"
    if not busy and rank and rank >= data.requiredRank and (target.viewingVendor or (honor and honor >= target.cost)) then
        candidates[#candidates + 1] = vendorStep(profile, state, snapshot, target.viewingVendor, target.offer, honor, target.note)
        return
    end
    for _, step in ipairs(candidates) do
        local match = byMap[step.battlegroundMap] or byQueue[step.battleground]
        if contributes(step, target, match) then
            if not step.item then step.item, step.itemName = profile.item, profile.name end
            step.pvpMilestone = target.note
            if match and match.rankPoints and target.rankOpen then
                step.reason = step.reason .. " This battleground can earn Rank Points toward the Insignia."
            end
            if step.holidayHonor and target.needsHonor then
                step.reason = step.reason .. " The game shows bonus Honor for " .. step.title .. "."
            end
        elseif match and target.capped then
            step.pvpMilestone = target.note
        end
    end
end
