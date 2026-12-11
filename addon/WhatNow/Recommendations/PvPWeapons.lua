local _, app = ...
local PvPWeapons = {}
app.PvPWeapons = PvPWeapons

local E, F, Rewards = app.Evidence, app.Forever, app.PvPRewards
local read, field = F.read, F.field
local pack = app.Pack.pvpWeapons
local honorCurrency = app.Pack.pvpInsignia.honorCurrency
local marks, factions, rankMatches = {}, {}, {}
for _, mark in ipairs(app.Pack.pvpArmor.marks) do marks[mark.item] = mark end
for _, match in ipairs(app.Pack.pvpJourney.battlegrounds) do rankMatches[match.id] = match.rankPoints end
for faction, profile in pairs(pack.factions) do
    local offers = {}
    for kind, ids in pairs(profile.items) do
        for _, id in ipairs(ids) do offers[id] = pack.offers[kind] end
    end
    factions[faction] = { vendor = profile.vendor, offers = offers }
end

local function currentOffers(profile)
    local count = read(GetMerchantNumItems)
    if not E.integer(count) or count > 80 then return {} end
    local offers, seen = {}, {}
    for index = 1, count do
        local link = read(GetMerchantItemLink, index)
        local _, id = app.Gear.itemReference(link)
        local terms = profile.offers[id]
        if terms then
            if seen[id] then
                offers[id] = nil
            else
                offers[id] = Rewards.readMerchantOffer(index, link, marks[terms.mark])
                seen[id] = true
            end
        end
    end
    return offers
end

local function observedTerms(context, snapshot, vendor, offers)
    local season, mode = read(GetCurrentArenaSeason), E.value(snapshot, "gameMode")
    if not E.integer(season) or season == 0 or not E.integer(mode) then return {} end
    if offers then
        local terms = {}
        for id, row in pairs(offers) do terms[id] = { honor = row.honor, marks = row.marks } end
        context.pvpWeaponTerms = { vendor = vendor.id, mode = mode, season = season, build = snapshot.build, terms = terms }
        return {}
    end
    local past = context.pvpWeaponTerms
    if past and past.vendor == vendor.id and past.mode == mode and past.season == season and past.build == snapshot.build then
        return past.terms
    end
    context.pvpWeaponTerms = nil
    return {}
end

local function knownLink(id, context)
    local api = C_Item
    local _, link = read(api and api.GetItemInfo, id)
    local _, observed = app.Gear.itemReference(link)
    if observed == id then return link end
    context.pvpWeaponRequested = context.pvpWeaponRequested or {}
    if api and (not context.pvpWeaponRequested[id]) and read(api.IsItemDataCachedByID, id) == false then
        context.pvpWeaponRequested[id] = true
        read(api.RequestLoadItemDataByID, id)
    end
end

local function comparison(link, snapshot, prefs, slots, role)
    local item = app.Character.pvpWeapon(link, snapshot, slots)
    if not item then return end
    local grade, reason = app.Gear.pvpWeaponGain(item, snapshot, prefs, role)
    if item.slot == "INVTYPE_WEAPON" and grade ~= 3 then
        local alternate = app.Character.pvpWeapon(link, snapshot, slots, true)
        if alternate then
            local offGrade, offReason = app.Gear.pvpWeaponGain(alternate, snapshot, prefs, role)
            if offGrade and (not grade or offGrade > grade) then return alternate, offGrade, offReason end
        end
    end
    if grade then return item, grade, reason end
end

local function choice(id, terms, quote, state, snapshot, context, world, slots)
    local api = C_Item
    if state.later["pvp-weapon:" .. id] or read(api and api.IsEquippedItem, id) ~= false then return end
    local held = F.itemCount(id)
    if not E.integer(held) then return end
    local owned, link = held > 0
    if owned then
        link = app.Character.carriedPvPWeapon(id)
    elseif read(api.GetItemCount, id, true, false, false, false) == 0 then
        link = quote and quote.link or (world.auto and not world.viewing and knownLink(id, context))
    end
    if not link then return end
    local item, grade, explanation = comparison(link, snapshot, state.prefs, slots, world.role)
    if not item or item.id ~= id or (grade == 1 and not owned and not world.viewing) then return end
    local prior = not quote and world.terms[id]
    local observed = quote or prior
    local mark = marks[terms.mark]
    local honor, amount = observed and observed.honor or terms.honor, observed and observed.marks or terms.quantity
    local available = world.marks[mark.item]
    local inBudget = world.rank >= pack.requiredRank and E.integer(world.honor) and world.honor >= honor
        and E.integer(available) and available >= amount
    local blocker
    if quote and not owned then
        if grade == 1 then
            blocker = "Review the equipment trade-offs before spending."
        elseif not inBudget then
            blocker = "Check your rank, Honor and available marks against this offer."
        elseif not quote.ready then
            blocker = "Check current stock and purchase requirements."
        elseif not world.space then
            blocker = "Check for a free slot in a general bag."
        else
            blocker = Rewards.gearCoinBlocker(quote.cash, state, snapshot)
        end
    end
    local ready = not owned and quote and not blocker
    return { item = item, explanation = explanation, owned = owned, quote = quote, prior = prior, blocker = blocker,
        honor = honor, mark = mark, amount = amount, available = available, inBudget = inBudget, ready = ready,
        score = grade + (owned and 12 or ready and 8 or inBudget and 4 or 0) }
end

local function progress(target, world)
    local item, mark = target.item, target.mark
    local description = item.title .. ". Rank " .. world.rank .. " / " .. pack.requiredRank .. "."
    if world.points then description = description .. " " .. world.points .. " Rank Points to go." end
    if world.cap and world.rank < pack.requiredRank then
        description = description .. " This week's rank cap is " .. world.cap .. "."
        if world.cap == world.rank then description = description .. " You have reached it." end
    end
    if not target.owned then
        local origin = target.quote and " Terms from the open quartermaster."
            or target.prior and " Recheck these earlier terms at the quartermaster."
            or " Check the current offer at the quartermaster."
        description = description .. "\nHonor " .. (world.honor or "unknown") .. " / " .. target.honor .. ". "
            .. mark.name .. " available " .. (target.available or "unknown") .. " / " .. target.amount .. "." .. origin
    end
    local rankOpen = world.rank < pack.requiredRank and world.cap and world.rank < world.cap
    return {
        note = description, profile = { item = item.id, name = item.title },
        slot = { noun = "weapon" }, gear = { mark = mark }, rankOpen = rankOpen,
        capped = world.rank < pack.requiredRank and world.rank == world.cap,
        needsHonor = not target.owned and E.integer(world.honor) and world.honor < target.honor,
        needsMarks = not target.owned and E.integer(target.available) and target.available < target.amount
            and (not rankOpen or rankMatches[mark.battleground]),
    }
end

local function stepFor(target, guidance, state, snapshot, world, vendor)
    local item, quote = target.item, target.quote
    local step = {
        key = "pvp-weapon:" .. item.id, goal = "gear", content = "pvp", title = item.title,
        item = item.id, itemName = item.title, itemLink = item.link, pvpMilestone = guidance.note,
        gearSlot = item.inventorySlot, gearComparison = item,
        priority = 1, phase = "verify", fallback = true,
    }
    local reason
    if target.owned then
        step.label, step.priority, step.fallback = "Review carried weapon", 6, nil
        step.evidence = "Current carried weapon and equipment"
        reason = "You already carry this item."
    elseif quote then
        step.label, step.destination = "Compare PvP weapon", vendor.name
        step.evidence = "Exact current faction weapon offer and equipment"
        reason = "The current price is " .. target.honor .. " Honor and " .. target.amount .. " " .. target.mark.name
            .. (quote.cash > 0 and (" plus " .. quote.cash .. " copper") or "") .. ". "
            .. (target.blocker or "Review the item in the merchant window.")
        if target.ready then
            local resource = app.Professions.resource(target.mark.item)
            snapshot.facts.pvpHonor = E.observed(world.honor, "Current spendable Honor", snapshot.revision)
            snapshot.facts[resource] = E.observed(target.available, "Current carried marks after reserves", snapshot.revision)
            step.costs = { pvpHonor = target.honor, [resource] = target.amount,
                cash = quote.cash > 0 and quote.cash or nil }
            step.label, step.phase, step.priority, step.fallback = "Buy PvP weapon", "buy", 4, nil
            step.merchantGearReview = true
        end
    elseif target.inBudget and world.space and not world.viewing then
        local position = E.value(snapshot, "position")
        local point = F.mapPoint(vendor.map, vendor.x, vendor.y, vendor.id)
        local range = state.prefs.sessionSeconds and app.Routes.arrivalRange or app.Routes.serviceRange
        local yards = app.Routes.distance(position, point)
        if not yards or yards > range then return end
        step.label, step.travelLabel = "Check weapon offer", "Find weapon vendor"
        step.destination, step.point, step.localRange = vendor.name, point, range
        step.evidence = "Current rank and equipment, reviewed quartermaster"
        reason = "Speak with " .. vendor.name .. " to check the current price and stock."
    else
        return
    end
    step.reason = reason .. "\n" .. target.explanation .. "\n"
        .. app.Gear.equipmentDetails(item, snapshot, state.prefs, "on this item")
        .. "\nReview speed, enchantments, effects and role-specific value in the game."
    return step
end

function PvPWeapons.candidate(state, snapshot, context, allowAuto)
    local auto = allowAuto and not state.prefs.goal and state.prefs.content == "pvp"
    if not auto and not context.merchant then return end
    if not Rewards.gearScope(state, snapshot) then return end
    local faction = factions[E.value(snapshot, "faction")]
    if not faction then return end
    local viewing = Rewards.openQuartermaster(context, faction.vendor)
    if not viewing and (not auto or context.merchant) then return end
    local rank, points, cap = Rewards.rankProgress(pack.requiredRank)
    if not rank then return end
    local wallet = read(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, honorCurrency)
    local world = { rank = rank, points = points, cap = cap, honor = field(wallet, "quantity", "number"),
        auto = auto, viewing = viewing, marks = {}, space = app.Character.hasGeneralBagSpace() == true,
        role = app.GearPlan.role(state, snapshot) }
    if not E.integer(world.honor) then world.honor = nil end
    for _, terms in pairs(pack.offers) do
        local held, reserve = F.itemCount(terms.mark), (state.prefs.materialReserve or {})[terms.mark] or 0
        if held then world.marks[terms.mark] = math.max(0, held - reserve) end
    end
    local offers = viewing and currentOffers(faction) or {}
    world.terms = observedTerms(context, snapshot, faction.vendor, viewing and offers or nil)
    app.Character.captureSavedGear(snapshot)
    local slots, best = {}, nil
    for id, terms in pairs(faction.offers) do
        local target = choice(id, terms, offers[id], state, snapshot, context, world, slots)
        if target and (not best or target.score > best.score or (target.score == best.score
            and (target.honor < best.honor or (target.honor == best.honor and id < best.item.id)))) then best = target end
    end
    if not best then return end
    local guidance = progress(best, world)
    if auto then snapshot.pvpMilestone = guidance.note end
    return stepFor(best, guidance, state, snapshot, world, faction.vendor), auto and guidance or nil
end
