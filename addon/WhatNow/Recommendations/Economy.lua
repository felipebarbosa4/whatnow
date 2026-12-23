local _, app = ...
local Economy = {}
app.Economy = Economy
local E = app.Evidence
Economy.bagServiceKey = "gold:bag-service"
local linen = { key = "linen", name = "Linen Cloth", term = "linen", sampleField = "samples" }
local felcloth = { key = "felcloth", name = "Felcloth", term = "Felcloth", sampleField = "felclothSamples" }
local runecloth = { key = "runecloth", name = "Runecloth", term = "Runecloth", sampleField = "runeclothSamples" }
local skinning, mining, herbalism = app.Pack.skinning, app.Pack.mining, app.Pack.herbalism
local hide = { key = "ruggedHide", name = "Rugged Hide", term = "rugged hide", sampleField = "ruggedHideSamples",
    gathering = skinning, item = skinning.hide }
local leather = { key = "ruggedLeather", name = "Rugged Leather", term = "rugged leather", sampleField = "ruggedLeatherSamples",
    gathering = skinning, item = skinning.leather }
local crystal = { key = "arcaneCrystal", name = "Arcane Crystal", term = "Arcane Crystal", sampleField = "arcaneCrystalSamples",
    gathering = mining, item = mining.crystal }
local ore = { key = "thoriumOre", name = "Thorium Ore", term = "thorium ore", sampleField = "thoriumOreSamples",
    gathering = mining, item = mining.ore }
local heavyOre = { key = "heavyThoriumOre", name = "Heavy Thorium Ore", term = "heavy thorium", sampleField = "heavyThoriumOreSamples",
    gathering = mining, item = mining.heavyOre }
Economy.materials = { linen, felcloth, runecloth, hide, leather, crystal, ore, heavyOre }
for _, herb in ipairs(herbalism.herbs) do
    local areas = {}
    for _, site in ipairs(herb.sites) do
        areas[#areas + 1] = {
            id = site.id, map = site.map, zone = site.zone, destination = site.name, point = site, searchArea = true,
            faction = "Neutral", minimumLevel = app.Pack.levelCap, minimumSkill = herb.minimumSkill,
        }
    end
    Economy.materials[#Economy.materials + 1] = {
        key = herb.key, name = herb.name, term = herb.name, sampleField = herb.key .. "Samples", item = herb.item,
        gathering = herbalism, herb = true, areas = areas,
    }
end
Economy.byItem = {}
for _, profile in ipairs(Economy.materials) do
    local catalog = profile.gathering or app.Pack[profile.key]
    profile.item, profile.areas = profile.item or catalog.item, profile.areas or catalog.areas
    if catalog == mining then
        profile.areas = {}
        for _, area in ipairs(catalog.areas) do
            for _, item in ipairs(area.items) do
                if item == profile.item then profile.areas[#profile.areas + 1] = area end
            end
        end
        profile.mining = true
    end
    profile.stockField = profile.key .. "Stock"
    profile.vendorField = profile.key .. "Vendor"
    profile.deltaField = profile.key .. "Delta"
    Economy.byItem[profile.item] = profile
end
local sampleFreshness = 7 * 24 * 60 * 60
local minimumSampleSeconds = 60
local comparisonPeriod = 10 * 60
local rangeScope = "\nThese ranges cover active farming. Drops and future returns can vary."

local function searchPoint(area, position)
    if not position or area.map ~= position.map then return end
    local point = app.Forever.mapPoint(area.map, area.point.x, area.point.y)
    local distance = app.Routes.distance(position, point)
    if distance and distance <= app.Routes.serviceRange then return point end
end

function Economy.materialArea(snapshot, item, current, excluded)
    local profile = Economy.byItem[item]
    local faction, level = E.value(snapshot, "faction"), E.value(snapshot, "level")
    if not profile or not E.integer(level) or (faction ~= "Alliance" and faction ~= "Horde") then return end
    local position = E.value(snapshot, "position")
    local rank = profile.gathering and (snapshot.gatheringRanks or {})[profile.gathering.skill]
    for _, area in ipairs(profile.areas) do
        local canGather = not profile.gathering or (E.integer(rank) and rank >= area.minimumSkill)
        if canGather and level >= area.minimumLevel and (not excluded or not excluded[area.id])
            and (area.faction == faction or area.faction == "Neutral") then
            if not current then return area end
            if area.searchArea then
                local point = searchPoint(area, position)
                if point then return area, point end
            elseif (position and position.map == (area.map or area.measurementMap))
                or (not area.map and snapshot.zone == area.zone) then
                return area
            end
        end
    end
end

function Economy.localSource(snapshot)
    local target = snapshot.farmTarget
    if target then
        local area, point = Economy.materialArea(snapshot, target.item, true)
        if area and area.id == target.site then return area, Economy.byItem[target.item], point end
    end
    -- Check exact map sources before Linen's legacy zone-name fallback.
    local herbArea, herbProfile, herbPoint
    for index = #Economy.materials, 1, -1 do
        local profile = Economy.materials[index]
        local area, point = Economy.materialArea(snapshot, profile.item, true)
        if area then
            if not profile.herb or (snapshot.herbRoom or {})[profile.item] then return area, profile, point end
            if not herbArea then herbArea, herbProfile, herbPoint = area, profile, point end
        end
    end
    return herbArea, herbProfile, herbPoint
end

function Economy.commodityAsk(market, quantity)
    if not market or not market.rows then return end
    local remaining, total = quantity, 0
    for _, row in ipairs(market.rows) do
        local covered = math.min(remaining, row.quantity)
        total = total + covered * row.price
        if total > 9007199254740991 then return end
        remaining = remaining - covered
        if remaining == 0 then return total end
    end
end

local function committedToCraft(state, snapshot, item)
    local craft = state.craft
    local recipe = app.Professions.stockRecipe(craft, snapshot.nativeRecipe)
        or (craft and craft.profession and type(craft.inputs) == "table" and craft)
    return recipe and not state.progress[craft.key] and app.Professions.usesMaterial(recipe, item)
end

local function protectedStock(state, snapshot, item)
    if (snapshot.uncertainDeliveries or {})[item] or committedToCraft(state, snapshot, item) then return end
    return ((state.prefs.materialReserve or {})[item] or 0) + ((snapshot.questHandInItems or {})[item] or 0)
end

local function unreservedStock(state, snapshot, quantity, item)
    local protected = protectedStock(state, snapshot, item)
    return protected and math.max(0, quantity - protected) or 0
end

local function atMeasurementSite(snapshot, area, position)
    if area and area.searchArea then return searchPoint(area, position) ~= nil end
    return area and position and position.map == (area.measurementMap or area.map)
        and (area.wholeMap or snapshot.subzone == area.destination)
end

function Economy.farmSiteReady(snapshot, area)
    return atMeasurementSite(snapshot, area, E.value(snapshot, "position"))
end

function Economy.guideSource(step, snapshot, area)
    step.materialSource = area
    local running = step.farmTravelMode == "run"
    local landmark = running and snapshot.farmRunWatch.point or area.point
    local position = landmark and E.value(snapshot, "position")
    if not position or position.map ~= landmark.map
        or (not (area.wholeMap or area.searchArea) and atMeasurementSite(snapshot, area, position)) then return end
    local point = running and landmark or app.Forever.mapPoint(landmark.map, landmark.x, landmark.y)
    local distance = app.Routes.distance(position, point)
    local profile = Economy.byItem[step.item]
    if distance and (profile.gathering or distance <= app.Routes.serviceRange) then
        if not running and (profile.mining or profile.herb) and distance <= 40 then return end
        step.point = point
        if profile.gathering then
            step.worldPin = point
        else
            step.localRange = app.Routes.serviceRange
        end
        if running or area.searchArea then step.localRange = app.Routes.serviceRange end
        step.travelLabel = "Find " .. profile.term
    end
end

function Economy.readSample(snapshot, item)
    local position = E.value(snapshot, "position")
    local cash = E.value(snapshot, "cash")
    local area, profile, point
    if item == nil then
        area, profile, point = Economy.localSource(snapshot)
        profile = profile or linen
    else
        profile = Economy.byItem[item]
        area, point = Economy.materialArea(snapshot, item, true)
    end
    if not profile then return end
    if profile.gathering and not E.integer((snapshot.gatheringRanks or {})[profile.gathering.skill]) then
        if profile.herb then return nil, "Confirm your Herbalism skill near a covered search area before measuring." end
        return nil, profile.mining and "Confirm your Mining skill and a carried Mining Pick before measuring."
            or "Confirm your Skinning skill and a carried knife before measuring."
    end
    local mode, faction = E.value(snapshot, "gameMode"), E.value(snapshot, "faction")
    local scoped = E.integer(mode) and (point ~= nil or atMeasurementSite(snapshot, area, position))
    if profile ~= linen and not scoped then
        return nil, "Start the " .. profile.name .. " measurement at the named outdoor source."
    end
    local stock = snapshot[profile.stockField]
    if not position or not E.integer(cash) or not E.integer(stock) or not E.finite(snapshot.observedAt) then return end
    return {
        item = profile.item, stock = stock, map = position.map, cash = cash, monotonic = snapshot.observedAt,
        site = area and area.id,
        subzone = scoped and (area.searchArea and area.destination or area.wholeMap and area.zone or snapshot.subzone) or nil,
        wholeMap = scoped and area.wholeMap, searchPoint = scoped and point or nil,
        mode = mode, faction = faction, build = snapshot.build, lastCash = cash, cashIn = 0, cashOut = 0,
        groupSize = E.value(snapshot, "groupSize"), level = E.value(snapshot, "level"), serverTime = snapshot.serverTime,
    }
end

local function sampleHistory(state, profile)
    local history = state[profile.sampleField]
    return type(history) == "table" and history or {}
end

local function autoSamples(state, profile)
    local automatic = state.autoFarmSamples
    local history = type(automatic) == "table" and automatic[profile.item]
    if type(history) == "table" then return history end
end

local function comparisonHistory(state, profile, auto)
    local manual = sampleHistory(state, profile)
    local learned = auto and autoSamples(state, profile)
    if not learned then return manual end
    local both = {}
    for _, sample in ipairs(manual) do both[#both + 1] = sample end
    for _, sample in ipairs(learned) do both[#both + 1] = sample end
    return both
end

-- A previous quest can remain the saved checkpoint while a different
-- action owns the current quote. Do not change the active fare ledger.
function Economy.farmQuote(state)
    local travel, flight = state.farmTravel, state.flight
    local quote = flight and not flight.pending and flight.reservation
    return quote and type(travel) == "table" and travel.autoDeadline and travel.intent
        and quote.farmIntent == travel.intent and quote.farmSite == travel.site
end

function Economy.autoFarmWindow(state, snapshot)
    local flight = state.flight
    local quoted = Economy.farmQuote(state) or app.Budget.deliveryOffer(state, snapshot)
    if state.prefs.goal or state.prefs.content == "pvp" or state.pinned or state.finish
        or snapshot.farmActive or snapshot.farmTarget or snapshot.farmReview
        or (state.flight and (state.flight.pending or (state.flight.reservation and not quoted) or (state.flight.spent or 0) > 0))
        or E.value(snapshot, "unsafe") ~= false or E.value(snapshot, "flying") ~= false
        or E.value(snapshot, "groupSize") ~= 0 or E.value(snapshot, "level") ~= app.Pack.levelCap then return end
    local remaining, unreadable = app.State.sessionRemaining(state, snapshot.serverTime)
    local open = not state.prefs.sessionSeconds
    if unreadable or (not open and (not remaining or remaining <= app.FarmTravel.minimumWorkTime))
        or (open and (snapshot.taxiOpen or (flight and flight.reservation))) then return end
    local measured
    for _, profile in ipairs(Economy.materials) do
        local learned = autoSamples(state, profile)
        local count = #sampleHistory(state, profile) + (learned and #learned or 0)
        if count >= 2 then
            if measured or count >= 4 then return remaining, open end
            measured = true
        end
    end
end

function Economy.observePurse(sample, cash, atMailbox)
    if atMailbox and (not E.integer(cash) or cash ~= sample.lastCash) then sample.externalCash = true end
    if sample.lastCash == nil or not E.integer(cash) then
        sample.lastCash = nil
        return
    end
    local change = cash - sample.lastCash
    sample.cashIn = sample.cashIn + math.max(0, change)
    sample.cashOut = sample.cashOut + math.max(0, -change)
    sample.lastCash = cash
end

local function sameSite(start, finish)
    return start.map == finish.map and (not start.subzone or (start.build == finish.build and start.mode == finish.mode
        and start.faction == finish.faction and start.site == finish.site and start.subzone == finish.subzone))
end

local function observedSample(state, start, snapshot, finish)
    if not start or start.interrupted then return end
    local profile = Economy.byItem[start.item]
    if not profile then return end
    finish = finish or Economy.readSample(snapshot, start.item)
    if not finish or finish.item ~= start.item or not sameSite(start, finish) or finish.monotonic <= start.monotonic then return end
    local seconds = finish.monotonic - start.monotonic
    local delta = finish.stock - start.stock
    local quote = snapshot[profile.vendorField]
    local vendor
    if E.integer(quote) and delta > 0 then
        vendor = math.min(delta, unreservedStock(state, snapshot, finish.stock, start.item)) * quote
    end
    local purseDelta = finish.cash - start.cash
    local tracked = start.lastCash == finish.cash and E.integer(start.cashIn) and E.integer(start.cashOut)
        and start.cashIn - start.cashOut == purseDelta
    local comparable = start.subzone and start.groupSize == 0 and finish.groupSize == 0
        and E.integer(start.level) and start.level == finish.level
        and tracked and not (start.externalCash or start.comparisonBlocked)
        and E.integer(start.serverTime) and start.serverTime > 0 and E.integer(finish.serverTime)
        and finish.serverTime >= start.serverTime
    return {
        map = start.map, seconds = seconds, purseDelta = purseDelta,
        cashIn = tracked and start.cashIn or nil, cashOut = tracked and start.cashOut or nil,
        externalCash = start.externalCash,
        [profile.deltaField] = delta,
        unsoldVendorValue = vendor,
        site = start.site == finish.site and start.site or nil,
        build = start.build == finish.build and start.build or nil,
        mode = (profile ~= linen or comparable) and start.mode or nil,
        faction = (profile ~= linen or comparable) and start.faction or nil,
        subzone = comparable and start.subzone or nil,
        observedAt = comparable and finish.serverTime or nil, level = comparable and finish.level or nil,
        target = start.target,
    }
end

local function saveSample(state, item, sample)
    local profile = Economy.byItem[item]
    local samples = sampleHistory(state, profile)
    if #samples >= 6 then table.remove(samples, 1) end
    samples[#samples + 1] = sample
    state[profile.sampleField] = samples
    app.FarmTravel.measured(state, sample, item, sample[profile.deltaField])
    return sample
end

function Economy.close(state, start, snapshot)
    local sample = observedSample(state, start, snapshot)
    if sample then return saveSample(state, start.item, sample) end
end

local farmEnd = {
    target = "You reached your carried stock target.",
    deadline = "The measurement reached its time limit.",
    session = "Your play window ended.",
    bags = "The current bags and matching stacks are full for the tracked item.",
    reserve = "Your purse fell below the protected coin amount.",
    changed = "Conditions changed during the measurement. Start a fresh run for a comparable result.",
    clock = "Your remaining play time could not be confirmed.",
    timer = "The farm timer could not be confirmed.",
}

local function vendorOutcome(sample)
    if not sample.externalCash and E.integer(sample.unsoldVendorValue) then
        return sample.purseDelta + sample.unsoldVendorValue
    end
end

local function sampleWalletDetail(sample, material, units)
    local detail
    if E.integer(sample.cashIn) and E.integer(sample.cashOut) and sample.cashIn - sample.cashOut == sample.purseDelta then
        detail = "\nWallet movements seen were " .. sample.cashIn .. " copper in and " .. sample.cashOut
            .. " copper out. The purse change already includes those decreases."
    else
        detail = "\nSeparate wallet movements were unavailable."
    end
    if sample.externalCash then detail = detail .. " Mail or quest activity overlapped this sample." end
    if E.integer(sample.unsoldVendorValue) then
        detail = detail .. " Unreserved unsold " .. material .. " had " .. sample.unsoldVendorValue .. " copper vendor value."
    end
    local outcome = vendorOutcome(sample)
    if outcome then
        detail = detail .. " Vendoring that added " .. units .. " would bring this sample to "
            .. outcome .. " copper after observed wallet decreases."
    end
    if sample.seconds < minimumSampleSeconds then
        detail = detail .. "\nThis run was shorter than the " .. minimumSampleSeconds .. "-second comparison minimum."
    end
    return detail .. " Travel outside the sample and supplies used from stock may add costs."
        .. " Auction proceeds and fees are unknown for this sample."
end

function Economy.checkFarm(state, snapshot, start)
    local time = snapshot.observedAt
    local clockAvailable = E.finite(time)
    local due = clockAvailable and time >= start.endsAt
    local remaining, unknownTime, sessionEnd = app.State.sessionRemaining(state, snapshot.serverTime)
    local expired = remaining == 0
    local interrupted = start.interrupted or start.comparisonBlocked or start.externalCash or app.State.isPaused(state)
    local finish = not interrupted and Economy.readSample(snapshot, start.item)
    if finish and (not sameSite(start, finish) or finish.groupSize ~= 0 or finish.level ~= start.level
        or finish.monotonic < start.monotonic) then
        interrupted, finish = true, nil
    end
    local partial = not clockAvailable or unknownTime
        or (expired and (not finish or snapshot.serverTime ~= sessionEnd))
        or (due and (not finish or time > start.endsAt))
    local gain = finish and finish.stock - start.stock
    local reason
    if interrupted then
        reason = "changed"
    elseif unknownTime then
        reason = "clock"
    elseif expired then
        reason = "session"
    elseif not clockAvailable then
        reason = "timer"
    elseif not partial and gain and gain >= start.target then
        reason = "target"
    elseif due then
        reason = "deadline"
    elseif finish and snapshot.farmBagsFull then
        reason = "bags"
    elseif finish and finish.cash < (state.prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight) then
        reason = "reserve"
    end
    local record
    if not interrupted then
        if partial then
            record = start.lastInWindow
        elseif finish then
            record = observedSample(state, start, snapshot, finish)
        end
    end
    if not reason then
        if record then start.lastInWindow = record end
        return nil, gain
    end
    if record then saveSample(state, start.item, record) end
    local profile = Economy.byItem[start.item]
    local units = profile.gathering and profile.term or "cloth"
    local detail = farmEnd[reason]
    if partial and not interrupted then detail = detail .. " The final target result is unconfirmed." end
    if record then
        local observation = partial and " The last in-window check observed " or " The run observed "
        detail = detail .. observation .. record[profile.deltaField] .. " of " .. start.target .. " additional " .. units
            .. " over " .. math.floor(record.seconds) .. " seconds. The purse changed by " .. record.purseDelta .. " copper."
            .. sampleWalletDetail(record, profile.term, units)
    else
        detail = detail .. " The run has no comparable closing measurement."
    end
    return {
        site = start.site, item = start.item, reason = detail,
        bagLimited = reason == "bags",
        shortfall = reason == "deadline" and not partial and record and record.observedAt ~= nil and gain < start.target,
        label = reason == "bags" and "Review bag room" or reason == "reserve" and "Review coin reserve" or "Review farm",
    }
end

function Economy.decorateQuest(step, quest, prefs)
    if not prefs.goal and step.phase == "turnIn" and quest.requiredMoney == 0
        and quest.money == 0 and quest.gearRewardSlots == 0 then
        step.noCoinOrItems = true
    end
    if not E.integer(quest.money) or quest.money == 0 then return end
    if not prefs.goal and step.phase == "turnIn" and quest.requiredMoney == 0 then
        step.coinReward = quest.money
        step.noRewardItems = quest.gearRewardSlots == 0
    elseif prefs.goal == "gold" then
        step.reason = step.reason .. " The quest log shows a " .. quest.money .. "-copper reward."
        if E.integer(quest.requiredMoney) and quest.money > quest.requiredMoney then
            step.goal = "gold"
            if step.label == "Do quest objectives" then step.label = "Earn quest gold" end
        end
    end
end

function Economy.saleReview(state, snapshot)
    local invoice = snapshot.saleInvoice
    if not invoice or snapshot.farmActive or state.prefs.goal ~= "gold" or state.prefs.content == "pvp" then return end
    local statement = "This sale was " .. invoice.gross .. " copper with a " .. invoice.fee .. " copper auction cut."
        .. " Net sale proceeds are " .. invoice.net .. " copper."
        .. "\nThe deposit return is " .. invoice.deposit .. " copper."
    if invoice.ready then
        statement = statement .. " Collect the " .. invoice.settlement .. " copper attached to this mail."
    else
        statement = statement .. " The " .. invoice.settlement .. " copper settlement is pending."
    end
    return {
        key = invoice.ready and "market:seller-mail" or "market:pending-sale", goal = "gold", destination = "Mailbox",
        label = invoice.ready and "Collect auction mail" or "Review pending sale",
        priority = invoice.ready and 8 or -1, fallback = not invoice.ready, pendingSale = not invoice.ready,
        saleReview = true,
        reason = statement, evidence = "Open native seller invoice and mail attachment state",
    }
end

local function weakSample(sample, deltaKey)
    local outcome = vendorOutcome(sample)
    return sample[deltaKey] <= 0 or (outcome and outcome <= 0 and sample.purseDelta < 0)
end

local function comparableSample(sample, snapshot, profile, area)
    local now, level = snapshot.serverTime, E.value(snapshot, "level")
    local mode, faction = E.value(snapshot, "gameMode"), E.value(snapshot, "faction")
    local subzone = area.wholeMap and area.zone or area.destination
    return type(sample) == "table" and sample.site == area.id and sample.map == (area.measurementMap or area.map)
        and sample.subzone == subzone and sample.build == snapshot.build and E.integer(level) and sample.level == level
        and E.integer(mode) and sample.mode == mode and (faction == "Alliance" or faction == "Horde")
        and sample.faction == faction and not sample.externalCash
        and E.integer(now) and E.integer(sample.observedAt) and sample.observedAt > 0 and now >= sample.observedAt
        and now - sample.observedAt < sampleFreshness and E.finite(sample.seconds) and sample.seconds >= minimumSampleSeconds
        and E.finite(sample[profile.deltaField]) and E.integer(sample.cashIn) and E.integer(sample.cashOut)
        and sample.purseDelta == sample.cashIn - sample.cashOut
end

function Economy.farmSettlement(state, snapshot, input)
    local values = {}
    local usage = "Use /whatnow farm settle item minutes travel repairs bought lost carried. Enter seven numbers."
    for token in input:gmatch("%S+") do
        local value = tonumber(token)
        if not token:match("^%d+$") or not E.integer(value) or value > 9007199254740991 or #values == 7 then
            return nil, usage
        end
        values[#values + 1] = value
    end
    if #values ~= 7 then return nil, usage end
    local item, minutes, travel, repairs, bought, lost, stock = unpack(values)
    local invoice, profile = snapshot.saleInvoice, Economy.byItem[item]
    local F = app.Forever
    local name = profile and F.name(F.read(C_Item and C_Item.GetItemNameByID, item))
    if not (invoice and invoice.quantity and name and invoice.itemName == name) then
        return nil, "Open the matching seller invoice with a readable sold quantity."
    end
    local samples = sampleHistory(state, profile)
    local sample = samples[#samples]
    local area
    for _, source in ipairs(profile.areas) do
        if sample and source.id == sample.site then area = source break end
    end
    local quantity = sample and sample[profile.deltaField]
    if not (area and comparableSample(sample, snapshot, profile, area) and E.integer(quantity)
        and invoice.quantity <= quantity and (minutes == 0 or minutes * 60 >= sample.seconds)) then
        return nil, "Use a current complete farm sample with enough measured stock and time for this attributed sale."
    end
    local cashCosts = travel + repairs + bought + lost
    if cashCosts + stock + math.abs(sample.purseDelta) + invoice.net > 9007199254740991 then
        return nil, "The combined amounts are too large to compare."
    end
    local cash = sample.purseDelta + invoice.net - cashCosts
    local economic = cash - stock
    local reason = string.format("Manual farm attribution for %d of %d measured %s. Remaining units are outside this review."
        .. "\nThe farm's purse changed by %d copper after %d in measured spending."
        .. "\nThe invoice brings %d copper after a %d copper auction cut. The %d copper deposit return restores coin."
        .. "\nOutside the sample you entered %d copper for travel, %d for repairs, %d for bought supplies and %d in lost deposits."
        .. "\nCash surplus on collection is %d copper. Economic surplus is %d copper after %d copper of carried supplies.",
        invoice.quantity, quantity, profile.name, sample.purseDelta, sample.cashOut, invoice.net, invoice.fee,
        invoice.deposit, travel, repairs, bought, lost, cash, economic, stock)
    if minutes > 0 then
        reason = reason .. string.format("\nOver the %d minutes entered, that is %.1f copper per hour in cash surplus"
            .. " and %.1f in economic surplus.", minutes, cash / minutes * 60, economic / minutes * 60)
    end
    return reason
end

local function sampleRecheck(snapshot, expiresAt)
    if not E.finite(snapshot.observedAt) then return end
    local at = snapshot.observedAt + expiresAt - snapshot.serverTime
    snapshot.farmComparisonRecheck = math.min(snapshot.farmComparisonRecheck or at, at)
end

-- A rejected comparison can improve when its oldest sample expires.
-- Only schedule a fresh read if at least two samples could remain.
-- This does not qualify the option or shorten the comparison window.
function Economy.watchFarmExpiry(snapshot, range)
    if range and range.count > 2 and (snapshot.openFarmRates or (snapshot.autoFarmWindow
        and range.expiresAt < snapshot.serverTime + snapshot.autoFarmWindow - app.FarmTravel.minimumWorkTime)) then
        sampleRecheck(snapshot, range.expiresAt)
    end
end

local function farmRange(history, snapshot, area, profile)
    local deltaKey = profile.deltaField
    local count, clothLow, clothHigh, cashLow, cashHigh = 0, math.huge, -math.huge, math.huge, -math.huge
    local quoted, vendorLow, vendorHigh = 0, math.huge, -math.huge
    local oldest, shortest, passive, lowestRun
    for _, sample in ipairs(history) do
        if comparableSample(sample, snapshot, profile, area) then
            if sample.passive then passive = true end
            local clothRate = sample[deltaKey] * comparisonPeriod / sample.seconds
            local cashRate = sample.purseDelta * comparisonPeriod / sample.seconds
            count = count + 1
            oldest = math.min(oldest or sample.observedAt, sample.observedAt)
            shortest = math.min(shortest or sample.seconds, sample.seconds)
            clothLow, clothHigh = math.min(clothLow, clothRate), math.max(clothHigh, clothRate)
            cashLow, cashHigh = math.min(cashLow, cashRate), math.max(cashHigh, cashRate)
            if sample[deltaKey] >= 0 then
                local proceeds = vendorOutcome(sample)
                if sample[deltaKey] == 0 then proceeds = sample.purseDelta end
                if proceeds then
                    local rate = proceeds * comparisonPeriod / sample.seconds
                    quoted = quoted + 1
                    if rate < vendorLow then lowestRun = sample end
                    vendorLow, vendorHigh = math.min(vendorLow, rate), math.max(vendorHigh, rate)
                end
            end
        end
    end
    if count >= 2 then
        return {
            count = count, clothLow = math.floor(clothLow), clothHigh = math.ceil(clothHigh),
            cashLow = math.floor(cashLow), cashHigh = math.ceil(cashHigh),
            expiresAt = oldest + sampleFreshness,
            shortest = shortest,
            passive = passive,
            lowestRun = quoted == count and lowestRun or nil,
            vendorLow = quoted == count and math.floor(vendorLow) or nil,
            vendorHigh = quoted == count and math.ceil(vendorHigh) or nil,
        }
    end
end

local function preferFarmArea(snapshot, area, history, profile, here)
    local fallback, fallbackRange, best, bestRange
    local excluded = { [area.id] = true }
    for _ = 1, #profile.areas - 1 do
        local alternate = Economy.materialArea(snapshot, profile.item, false, excluded)
        if not alternate then break end
        excluded[alternate.id] = true
        local there = farmRange(history, snapshot, alternate, profile)
        if there then
            if not fallback then fallback, fallbackRange = alternate, there end
            if there.clothLow > math.max(0, here.clothHigh) and there.cashLow >= here.cashHigh
                and (not bestRange or there.clothLow > bestRange.clothLow) then best, bestRange = alternate, there end
        end
    end
    return best or fallback, bestRange or fallbackRange, best ~= nil
end

local function materialRoom(snapshot, profile)
    local room = snapshot.farmRoom
    if profile.herb then room = snapshot.herbRoom end
    if profile.mining then room = snapshot.miningRoom end
    return room and room[profile.item] == true
end

local function saveAutoSample(state, profile, start, snapshot, current)
    local sample = observedSample(state, start, snapshot, current)
    if not sample or not sample.observedAt or sample.seconds > 165
        or math.abs(sample.observedAt - start.serverTime - sample.seconds) > 2 then return end
    if type(state.autoFarmSamples) ~= "table" then state.autoFarmSamples = {} end
    local samples = autoSamples(state, profile) or {}
    if #samples > 6 then return end
    if #samples == 6 then table.remove(samples, 1) end
    sample.passive = true
    samples[#samples + 1] = sample
    state.autoFarmSamples[profile.item] = samples
end

-- Observe stock and wallet changes between repeated outdoor loots. Keep the
-- opening loot outside the interval. Quiet intervals matter just as much.
function Economy.observeAutoFarm(state, snapshot, context)
    local run, loot = context.autoFarm, context.autoLoot
    if not (loot or run) then return end
    local now = snapshot.observedAt
    local remaining, _, deadline = app.State.sessionRemaining(state, snapshot.serverTime)
    local F = app.Forever
    if state.prefs.goal or state.prefs.content == "pvp" or state.finish or state.pinned or app.State.isPaused(state)
        or context.farm or context.farmRequest or context.merchant or context.auction or context.mail
        or context.playerTrade or context.trade or snapshot.questDialogue or snapshot.taxiOpen or app.Bank.isOpen()
        or not remaining or remaining <= 0 or not E.finite(now) or not snapshot.compatible
        or E.value(snapshot, "level") ~= app.Pack.levelCap or E.value(snapshot, "flying") ~= false
        or F.read(UnitIsAFK, "player") ~= false or F.read(IsInInstance) ~= false then
        context.autoFarm, context.autoLoot = nil, nil
        return
    end
    if snapshot.worldReads == "combat" then return end
    if E.value(snapshot, "unsafe") ~= false or E.value(snapshot, "groupSize") ~= 0 then
        context.autoFarm, context.autoLoot = nil, nil
        return
    end
    if run and (run.deadline ~= deadline or now < run.last or now - run.last > 45) then
        run, context.autoFarm = nil, nil
    end
    if not loot or now < loot or now - loot > 5 then
        context.autoLoot = nil
        if run and run.cash ~= E.value(snapshot, "cash") then context.autoFarm = nil end
        return
    end
    local position = E.value(snapshot, "position")
    if not run then
        if remaining <= 120 then return end
        run = { deadline = deadline, starts = {} }
        context.autoFarm = run
    end
    local close = run.start and now - run.start >= 120
    for _, profile in ipairs(Economy.materials) do
        local id = profile.item
        local area = Economy.materialArea(snapshot, id, true)
        local current = area and materialRoom(snapshot, profile) and atMeasurementSite(snapshot, area, position)
            and (not area.wholeMap or searchPoint(area, position))
            and protectedStock(state, snapshot, id) == 0
            and Economy.readSample(snapshot, id)
        local start = run.starts[id]
        if not current or not current.subzone or (start and (not sameSite(start, current)
            or current.stock < (start.lastStock or start.stock))) then
            run.starts[id] = nil
        elseif not run.start then
            run.starts[id] = current
        elseif start then
            start.lastStock = current.stock
            Economy.observePurse(start, current.cash)
            if close then
                saveAutoSample(state, profile, start, snapshot, current)
                run.starts[id] = current
            end
        end
    end
    if not next(run.starts) then context.autoFarm, context.autoLoot = nil, nil return end
    run.last, run.cash = loot, E.value(snapshot, "cash")
    if close or not run.start then run.start = now end
    if close then snapshot.autoFarmWindow = Economy.autoFarmWindow(state, snapshot) end
end

Economy.passiveNote = " Includes automatic solo loot observations. Other activity may affect the totals."

function Economy.autoRemoteRange(state, snapshot, area, profile)
    local id = profile.item
    if state.later[area.id] or protectedStock(state, snapshot, id) ~= 0 then return end
    local range = farmRange(comparisonHistory(state, profile, true), snapshot, area, profile)
    Economy.watchFarmExpiry(snapshot, range)
    if range and range.clothLow > 0 and range.vendorLow and range.vendorLow > 0 then return range end
end

local function measuredLocalFarm(state, snapshot, area, profile)
    local remaining, unreadable = app.State.sessionRemaining(state, snapshot.serverTime)
    local auto = snapshot.autoFarmWindow or snapshot.openFarmRates
    if (state.prefs.goal ~= "gold" and not auto) or state.prefs.content == "pvp" or state.pinned or state.finish
        or snapshot.farmActive or snapshot.farmTarget or snapshot.farmReview or (snapshot.taxiOpen and not auto)
        or (state.flight and state.flight.pending) or unreadable or (remaining and remaining <= app.FarmTravel.minimumWorkTime)
        or E.value(snapshot, "unsafe") ~= false or E.value(snapshot, "flying") ~= false
        or E.value(snapshot, "groupSize") ~= 0 or E.value(snapshot, "level") ~= app.Pack.levelCap
        or not E.integer(snapshot.serverTime) or not E.integer(E.value(snapshot, "gameMode")) then return end
    local position = E.value(snapshot, "position")
    local baseline, baselineProfile = nil, profile
    if not auto then
        if not atMeasurementSite(snapshot, area, position) then return end
        baseline = farmRange(sampleHistory(state, profile), snapshot, area, profile)
        if not (baseline and baseline.vendorHigh) then return end
    end
    local best, bestArea, bestProfile
    local comparisons = auto and {}
    for _, option in ipairs(Economy.materials) do
        local id = option.item
        if (auto or option ~= profile) and materialRoom(snapshot, option) and E.integer(snapshot[option.stockField])
            and protectedStock(state, snapshot, id) == 0 then
            local nearby = Economy.materialArea(snapshot, id, true)
            if nearby and not state.later[nearby.id] and atMeasurementSite(snapshot, nearby, position)
                and (not nearby.wholeMap or searchPoint(nearby, position)) then
                local range = farmRange(comparisonHistory(state, option, auto), snapshot, nearby, option)
                if comparisons and range and range.vendorHigh then
                    comparisons[#comparisons + 1] = { profile = option, range = range }
                    sampleRecheck(snapshot, range.expiresAt)
                elseif comparisons then
                    Economy.watchFarmExpiry(snapshot, range)
                end
                if range and range.vendorLow and range.clothLow > 0
                    and range.vendorLow > (auto and 0 or math.max(0, baseline.vendorHigh))
                    and (not best or range.vendorLow > best.vendorLow) then
                    best, bestArea, bestProfile = range, nearby, option
                end
            end
        end
    end
    if comparisons then
        local here = { seconds = math.min(snapshot.autoFarmWindow or comparisonPeriod, comparisonPeriod), high = 0, expiresAt = math.huge }
        for _, comparison in ipairs(comparisons) do
            local range = comparison.range
            here.seconds = math.min(here.seconds, math.floor(range.shortest))
            here.high = math.max(here.high, range.vendorHigh)
            here.passive = here.passive or range.passive
            here.expiresAt = math.min(here.expiresAt, range.expiresAt)
            if comparison.profile ~= bestProfile and (not baseline or comparison.range.vendorHigh > baseline.vendorHigh) then
                baseline, baselineProfile = comparison.range, comparison.profile
            end
        end
        -- Only a timed comparison can fund a journey. Open rates are for work already at hand.
        if snapshot.autoFarmWindow and here.high > 0 then snapshot.autoFarmBaseline = here end
    end
    if best and baseline then return bestArea, bestProfile, best, baseline, baselineProfile end
end

-- A search radius identifies a sample site. It does not make the trip
-- to the marked working area free. Use the same speed sample as quests.
local function searchRun(snapshot, watch, position, sample)
    local yards = app.Routes.distance(position, watch.point)
    if not yards or yards > app.Routes.serviceRange
        or app.Routes.requiresApproach(position, watch.point, snapshot) then return end
    if yards <= app.Routes.arrivalRange then return 0 end
    if watch.timed then
        local seconds = app.Planner.runSeconds(yards, sample)
        if seconds and seconds + app.FarmTravel.minimumWorkTime < watch.window then return seconds end
    end
end

function Economy.searchRunChanged(snapshot, position, sample)
    local watch = snapshot.farmRunWatch
    if not watch then return end
    local seconds = searchRun(snapshot, watch, position, sample)
    return seconds ~= watch.seconds
end

local function localTravel(snapshot, area, window)
    if not (area.searchArea or area.wholeMap) then return 0 end
    local position = E.value(snapshot, "position")
    local point = searchPoint(area, position)
    if not point then return end
    local watch = { point = point, timed = snapshot.autoFarmWindow ~= nil, window = window }
    watch.seconds = searchRun(snapshot, watch, position, snapshot)
    snapshot.farmRunWatch = watch
    return watch.seconds
end

local function describeRange(area, range, material)
    local description = string.format("\n%s (%d runs), %.0f to %.0f %s and %.0f to %.0f copper purse change.",
        area.destination, range.count, range.clothLow, range.clothHigh, material, range.cashLow, range.cashHigh)
    if range.vendorLow then
        description = description .. string.format(" Estimated net %.0f to %.0f copper with vendoring.",
            range.vendorLow, range.vendorHigh)
    end
    return description
end

local function sourceCheckLabel(profile)
    if profile.mining then return "Check mining source" end
    return profile.gathering and "Check Skinning source" or ("Check " .. profile.term .. " source")
end

-- Use one elapsed window, including the journey. Never extrapolate a
-- short run to make its one-time fare look smaller.
function Economy.autoTripValue(here, remote, travel, fare, seconds)
    if seconds <= travel + app.FarmTravel.minimumWorkTime then return end
    -- Rank with the numerator so whole-copper rounding cannot alternate
    -- the selected trip on either side of the crossover.
    local net = remote.vendorLow * (seconds - travel) - fare * comparisonPeriod
    return math.floor(net / comparisonPeriod), math.ceil(here.high * seconds / comparisonPeriod), net
end

-- Called only for a missed premium. A shorter window can round the
-- local ceiling down before it reduces the other farm's whole copper.
-- Skip directly to the largest local ceiling the current proceeds can
-- support. Every retry strictly shortens the window (at most ten minutes).
function Economy.watchFarmPremium(snapshot, highRate, lowRate, travel, fare, window)
    if highRate <= 0 then return end
    local cutoff = travel + app.FarmTravel.minimumWorkTime
    while window > cutoff do
        local net = lowRate * (window - travel) - fare * comparisonPeriod
        -- Fixed travel and fare only get worse per second. If the raw
        -- return falls short, conservative rounding cannot rescue it.
        if net * 2 < 3 * highRate * window then return end
        local ceiling = math.floor(math.floor(net / comparisonPeriod) * 2 / 3)
        local latest = math.floor(ceiling * comparisonPeriod / highRate)
        if latest >= window then
            sampleRecheck(snapshot, snapshot.serverTime + snapshot.autoFarmWindow - window)
            return
        end
        window = latest
    end
end

-- Estimates stay on the candidate. Unsold gains never enter the wallet.
function Economy.farmEstimate(range, window, travel, fare)
    return { window = window, travel = travel, fare = fare, rate = range.vendorHigh,
        high = math.ceil(range.vendorHigh * (window - travel) / comparisonPeriod) - fare }
end

-- Limit the comparison to time the player would spend travelling anyway.
function Economy.localFarmPremium(estimate, travel, payout)
    local seconds = math.floor(math.min(travel, estimate.window))
    if seconds < app.FarmTravel.minimumWorkTime or not estimate.lowRate then return end
    local low = math.floor(estimate.lowRate * seconds / comparisonPeriod)
    if low > 0 and low >= payout * 1.5 then return low, seconds end
end

function Economy.beatsFarm(snapshot, estimate, money, upgrade)
    if money > estimate.high or (upgrade and money == estimate.high) then return true end
    -- Revisit the first shorter whole-second window where a fixed reward
    -- beats the high estimate. A verified role upgrade may break a tie.
    local target = money + estimate.fare - (upgrade and 0 or 1)
    local crossover = math.floor(target * comparisonPeriod / estimate.rate + estimate.travel)
    -- The player may have moved closer by then. Recheck the walk at the crossover.
    if crossover > app.FarmTravel.minimumWorkTime and crossover < estimate.window then
        sampleRecheck(snapshot, snapshot.serverTime + snapshot.autoFarmWindow - crossover)
    end
    return false
end

function Economy.farmTravelComparison(alternative, fare, remaining, seconds)
    if not (remaining and seconds) then
        return false, "A net comparison after the " .. fare .. " copper fare needs a measured trip and a set play window."
    end
    if not (alternative.localVendorHigh and alternative.remoteVendorLow) then
        return false, "A net comparison after the " .. fare .. " copper fare is missing a farm vendor estimate."
    end
    local localTotal = alternative.localVendorHigh * remaining
    local remoteTotal = alternative.remoteVendorLow * (remaining - seconds) - fare * comparisonPeriod
    local advantage = remoteTotal - math.max(0, localTotal)
    local fareDetail = fare > 0 and (" and a " .. fare .. " copper fare") or ""
    local detail = string.format(
        "For the remaining play window, the local vendor estimate is up to %d copper."
            .. " The alternative estimates at least %d copper after %d seconds of travel%s."
            .. " These estimates include observed wallet changes. Return costs, supplies from stock and auction proceeds and fees are unknown.",
        math.floor(localTotal / comparisonPeriod), math.floor(remoteTotal / comparisonPeriod), seconds, fareDetail)
    if advantage < comparisonPeriod then return false, detail, nil, advantage end
    -- The advantage shrinks as the play window runs down. Recheck at the first second it falls below one copper.
    local gainPerSecond = alternative.remoteVendorLow - math.max(0, alternative.localVendorHigh)
    return true, detail, math.floor((advantage - comparisonPeriod) / gainPerSecond) + 1, advantage
end

local function compareSources(state, snapshot, step, area, history, profile)
    if state.prefs.goal ~= "gold" or snapshot.farmActive
        or not atMeasurementSite(snapshot, area, E.value(snapshot, "position"))
        or E.value(snapshot, "groupSize") ~= 0 or not E.integer(snapshot.serverTime)
        or not E.integer(E.value(snapshot, "gameMode")) then return end
    local here = farmRange(history, snapshot, area, profile)
    if not here then return end
    local alternate, there, better = preferFarmArea(snapshot, area, history, profile, here)
    step.reason = step.reason .. "\nRecent solo runs scaled to ten minutes each."
        .. describeRange(area, here, profile.name)
    if there then step.reason = step.reason .. describeRange(alternate, there, profile.name) end
    step.reason = step.reason .. rangeScope .. " Travel, supplies from stock and future sale proceeds remain outside these measurements."
    local expiresAt = there and math.min(here.expiresAt, there.expiresAt) or here.expiresAt
    sampleRecheck(snapshot, expiresAt)
    if not alternate then return end
    if not profile.herb and better and state.pinned ~= area.id then
        step.farmAlternative = {
            target = alternate.id, expiresAt = expiresAt, localVendorHigh = here.vendorHigh, remoteVendorLow = there.vendorLow,
        }
        if not state.prefs.sessionSeconds then
            step.key, step.label, step.destination = "review:" .. area.id, sourceCheckLabel(profile), alternate.destination
            step.priority = -1
        end
    end
    return true
end

local function listingReview(state, snapshot, sale)
    local profile = Economy.byItem[sale.item]
    local reason = "The selected listing asks " .. (sale.quantity * sale.unit) .. " copper for " .. sale.quantity .. " " .. profile.name .. "."
    local stock = snapshot[profile.stockField]
    if (snapshot.questHandInItems or {})[sale.item] or (snapshot.uncertainDeliveries or {})[sale.item] then
        if not E.integer(stock) or (snapshot.uncertainDeliveries or {})[sale.item] then
            reason = reason .. "\nKeep this material until the quest delivery can be verified."
        elseif sale.quantity > unreservedStock(state, snapshot, stock, sale.item) then
            reason = reason .. "\nKeep the quest supplies. This listing exceeds your unreserved stock."
        end
    end
    if sale.deposit then
        reason = reason .. " The current deposit is " .. sale.deposit .. " copper up front."
        if sale.deposit > 0 then
            reason = reason .. " A returned deposit restores your coin."
            local cash = E.value(snapshot, "cash")
            local protected = app.Budget.outstandingFare(state.flight) + (state.prefs.cashReserve or 0)
            if E.integer(cash) and sale.deposit > cash - protected then
                reason = reason .. " This deposit exceeds the coin available after your reserve and any unpaid fare."
            elseif not E.integer(cash) then
                reason = reason .. " Available coin for the deposit is unconfirmed."
            end
        end
    else
        reason = reason .. " The current deposit is unavailable."
    end
    reason = reason .. " The sale fee, net proceeds and time to sell remain unknown."
    return {
        key = "market:sell:" .. profile.key, goal = "gold", destination = "Auction House",
        label = "Review sale costs", priority = -2, item = profile.item, itemName = profile.name,
        reason = reason, evidence = "Current commodity sell form and purse", fallback = true,
    }
end

function Economy.marketReview(state, snapshot)
    if state.prefs.goal ~= "gold" or snapshot.farmActive then return end
    if snapshot.commoditySale and state.prefs.content ~= "pvp" then return listingReview(state, snapshot, snapshot.commoditySale) end
    local market = snapshot.commodityMarket
    local item = market and market.item
    local profile = Economy.byItem[item]
    if not profile then return end
    local material, name = profile.term, profile.name
    local stock, vendor = snapshot[profile.stockField], snapshot[profile.vendorField]
    local price = Economy.commodityAsk(market, 1)
    local reason = "No current " .. name .. " listing estimate is available. Check the quantity and price in the open view."
    if price then
        reason = "The open Auction House lists one buyable " .. name .. " at " .. price .. " copper."
            .. " Sale fees, net sale proceeds and time to sell are unknown."
    end
    if E.integer(stock) and E.integer(vendor) then
        local held = unreservedStock(state, snapshot, stock, item)
        if held > 0 then
            reason = reason .. " Your " .. held .. " unreserved " .. material .. (held == 1 and " has " or " have ")
                .. (held * vendor) .. " copper in vendor value."
        end
    end
    return {
        key = "market:" .. profile.key, goal = "gold", destination = "Auction House",
        label = profile.gathering and "Review market prices" or ("Review " .. material .. " prices"),
        priority = -2, item = item, itemName = name,
        reason = reason, evidence = "Current auction window and carried stock", fallback = true,
    }
end

function Economy.cachedMarketNote(state, snapshot, step)
    if state.prefs.goal ~= "gold" or step.goal ~= "gold" or not snapshot or snapshot.auctionOpen then return end
    local profile = Economy.byItem[step.item]
    if not profile then return end
    local price, age = app.Auction.cachedPrice(profile.item)
    if not price then return end
    local when = age == 0 and "today" or "yesterday"
    return "Cached Auctionator price for " .. profile.name .. " is " .. price .. " copper each, saved " .. when
        .. ". Current listings, selling fees and time to sell need a market check."
end

local function vendorReview(state, snapshot)
    local market = snapshot.merchantValues
    if not market then return end
    local quotes, best, greatest = {}, nil, 0
    for _, profile in ipairs(Economy.materials) do
        local id = profile.item
        local stock = market.stock[id]
        local count = math.min(stock.sellable, unreservedStock(state, snapshot, stock.total, id))
        local value = stock.value and stock.value * count
        if E.integer(value) and value > 0 then
            quotes[#quotes + 1] = "Vendor value of " .. count .. " unreserved " .. profile.name .. " is " .. value .. " copper."
            if value > greatest then best, greatest = profile, value end
        end
    end
    if not best then return end
    return {
        key = "gold:merchant", goal = "gold", content = "pve", destination = market.name,
        label = "Review vendor value", priority = 1, fallback = true, item = best.item, itemName = best.name,
        reason = table.concat(quotes, "\n") .. "\nChoose how much to sell in the game. The Auction House may offer a different value.",
        evidence = "Current merchant, sellable bags and native item vendor values",
    }
end

local function bagService(state, snapshot)
    local service = snapshot.bagService
    if not service then return end
    local item, count, copper
    for _, profile in ipairs(Economy.materials) do
        local stock = service.stock[profile.item]
        local stack = stock.smallestStack
        if stack and stock.value and stack <= unreservedStock(state, snapshot, stock.total, profile.item) then
            local worth = stack * stock.value
            if E.integer(worth) and worth > 0 and (not copper or worth < copper) then
                item, count, copper = profile, stack, worth
            end
        end
    end
    if not item then return end
    local why = "Your regular bags are full. Selling one whole unreserved stack of " .. count .. " " .. item.name
        .. " would free a slot. Its current vendor value is " .. copper .. " copper."
    if service.point then
        why = why .. " Open the merchant to check the sale before deciding."
    else
        why = why .. " Choose whether to sell the stack. Keeping it for later or checking the Auction House is also possible."
    end
    return {
        key = Economy.bagServiceKey, goal = "gold", content = "pve", destination = service.name,
        label = service.point and "Find merchant" or "Review vendor stack",
        point = service.point, worldPin = service.point, travelLabel = "Find merchant",
        priority = 2, fallback = true, item = item.item, itemName = item.name,
        reason = why, evidence = "Current bag space and native item vendor value",
    }
end

function Economy.merchantNote(state, snapshot)
    local receipt = state and state.merchantReceipt
    if type(receipt) ~= "table" or state.prefs.goal ~= "gold" or state.prefs.content == "pvp"
        or receipt.build ~= snapshot.build or not E.integer(receipt.mode) or receipt.mode ~= E.value(snapshot, "gameMode")
        or not E.integer(receipt.copper) or receipt.copper == 0 or type(receipt.quantities) ~= "table" then return end
    local quantities = {}
    for _, profile in ipairs(Economy.materials) do
        local count = receipt.quantities[profile.item]
        if E.integer(count) and count > 0 then quantities[#quantities + 1] = count .. " " .. profile.name end
    end
    if #quantities == 0 then return end
    local activity = receipt.buyback and "You bought back " or "You sold "
    local money = receipt.buyback and " and paid " or " and received "
    local text = "Last confirmed merchant transaction. " .. activity .. table.concat(quantities, " and ")
        .. money .. receipt.copper .. " copper."
    local cash = E.value(snapshot, "cash")
    if E.integer(cash) then text = text .. " Your current purse holds " .. cash .. " copper." end
    return text
end

function Economy.candidate(state, snapshot)
    local goal = state.prefs.goal
    if goal and goal ~= "gold" then return end
    local review = goal == "gold" and not snapshot.farmActive and (bagService(state, snapshot) or vendorReview(state, snapshot))
    if review then return review end
    local run = snapshot.timedFarm
    if run and not E.finite(snapshot.farmGain) then
        return {
            key = run.site, goal = "gold", label = "Check farm inputs", priority = 7, item = run.item,
            reason = "The active measurement needs readable stock, purse and location evidence.",
            evidence = "Current timed target",
        }
    end
    local farmReview = goal == "gold" and snapshot.farmReview
    local area, profile = Economy.localSource(snapshot)
    local reviewArea = farmReview and Economy.materialArea(snapshot, farmReview.item, true)
    local savedPin = state.pinnedFarm
    local pinnedItem = goal == "gold" and state.pinned and type(savedPin) == "table"
        and savedPin.site == state.pinned and savedPin.item
    local pinnedArea = pinnedItem and Economy.materialArea(snapshot, pinnedItem, true)
    local tracked = snapshot.farmItem or (run and run.item) or (reviewArea and farmReview.site == reviewArea.id and farmReview.item)
        or (pinnedArea and pinnedArea.id == state.pinned and pinnedItem)
    if tracked and (not profile or tracked ~= profile.item) then
        local trackedArea = Economy.materialArea(snapshot, tracked, true)
        if trackedArea then area, profile = trackedArea, Economy.byItem[tracked] end
    end
    local recentRun = farmReview and (not area or farmReview.site == area.id) and farmReview or nil
    if recentRun and (not area or not recentRun.shortfall) then
        return {
            key = "review:" .. recentRun.site, goal = "gold", label = recentRun.label, priority = -1,
            item = recentRun.item, fallback = true, farmReview = true,
            reason = recentRun.reason .. "\nStart another run or use /whatnow farm clear to dismiss this review.",
            evidence = "Current timed farm review",
        }
    end
    if not area then return end
    local betterArea, betterProfile, betterRange, baseline, baselineProfile = measuredLocalFarm(state, snapshot, area, profile)
    local autoValue
    if betterRange and (snapshot.autoFarmWindow or snapshot.openFarmRates) then
        -- Normalize to the shortest observation, never to a fictional play window.
        local seconds = math.floor(math.min(snapshot.autoFarmWindow or comparisonPeriod, comparisonPeriod,
            betterRange.shortest, baseline.shortest))
        local travel = localTravel(snapshot, betterArea, seconds)
        local low = travel and math.floor(betterRange.vendorLow * (seconds - travel) / comparisonPeriod)
        local high = math.ceil(math.max(0, baseline.vendorHigh) * seconds / comparisonPeriod)
        if not low or high <= 0 or low < high * 1.5 or seconds < app.FarmTravel.minimumWorkTime then
            if travel and snapshot.autoFarmWindow then
                Economy.watchFarmPremium(snapshot, baseline.vendorHigh, betterRange.vendorLow, travel, 0, seconds)
            end
            betterArea, betterProfile, betterRange = nil, nil, nil
        elseif snapshot.openFarmRates then
            autoValue = { seconds = seconds, low = low, high = high }
        else
            -- Rounding down proceeds and up for the alternative can erase
            -- a narrow advantage as the window shrinks. At most ten minutes.
            local cutoff = app.FarmTravel.minimumWorkTime + travel
            for window = seconds - 1, cutoff + 1, -1 do
                local estimate = math.floor(betterRange.vendorLow * (window - travel) / comparisonPeriod)
                if estimate < 1.5 * math.ceil(baseline.vendorHigh * window / comparisonPeriod) then
                    cutoff = window
                    break
                end
            end
            autoValue = { seconds = seconds, low = low, high = high, cutoff = cutoff, travel = travel }
        end
    end
    if betterArea then area, profile = betterArea, betterProfile end
    if snapshot.farmRoom and snapshot.farmRoom[profile.item] == false and not (snapshot.farmActive or recentRun) then
        if not goal and state.pinned ~= area.id then return end
        return {
            key = area.id, goal = "gold", item = profile.item, itemName = profile.name,
            label = "Check bag space", priority = -1, fallback = true,
            reason = "Confirm space for " .. profile.name .. " before gathering.",
            evidence = "Current carried bags",
        }
    end
    local material, deltaKey = profile.term, profile.deltaField
    local units = profile.gathering and material or "cloth"
    local stock = snapshot[profile.stockField]
    local position = E.value(snapshot, "position")
    local history = sampleHistory(state, profile)
    local mode, faction = E.value(snapshot, "gameMode"), E.value(snapshot, "faction")
    local level = E.value(snapshot, "level")
    local function usable(sample)
        if type(sample) ~= "table" or not E.finite(sample[deltaKey]) or not E.finite(sample.purseDelta)
            or not E.finite(sample.seconds) then return false end
        if profile ~= linen then
            return E.integer(mode) and sample.mode == mode and sample.faction == faction and sample.build == snapshot.build
                and (profile == felcloth or sample.level == nil or sample.level == level)
        end
        return (sample.mode == nil or sample.mode == mode) and (sample.faction == nil or sample.faction == faction)
            and (sample.level == nil or sample.level == level)
    end
    local latest, legacy, count = nil, nil, 0
    for _, sample in ipairs(history) do
        if usable(sample) and position and sample.map == position.map then
            if sample.site == area.id and sample.build == snapshot.build then
                latest, count = sample, count + 1
            elseif not sample.site then
                legacy = sample
            end
        end
    end
    local source
    if profile.mining then
        source = area.targets .. " in " .. area.zone .. " can yield " .. profile.name
            .. ". The pin marks a recorded search area."
    elseif profile.herb then
        source = "Look for " .. profile.name .. " near " .. area.destination .. ". The pin marks a reviewed search area."
    elseif profile.gathering then
        source = "Skin " .. area.targets .. " in " .. area.zone .. " for " .. material .. "."
    else
        source = area.targets .. " in " .. area.zone .. " can drop " .. material .. "."
    end
    local step = {
        key = area.id, goal = "gold", label = "Gather " .. material, priority = 0, destination = area.destination,
        item = profile.item, itemName = profile.name,
        fallback = true, farmAtSite = atMeasurementSite(snapshot, area, position) == true,
        reason = source .. " Measure what you collect before comparing sources.",
        evidence = "Forever drop observations and current character",
    }
    if not goal and snapshot.farmTarget and snapshot.farmTarget.autoDeadline and area.id == snapshot.farmTarget.site
        and not snapshot.farmActive and E.value(snapshot, "unsafe") == false and E.value(snapshot, "flying") == false
        and E.value(snapshot, "groupSize") == 0 and E.value(snapshot, "level") == app.Pack.levelCap
        and step.farmAtSite and materialRoom(snapshot, profile) and Economy.autoRemoteRange(state, snapshot, area, profile) then
        step.measuredAutoFarm = true
        step.reason = source .. "\nYou reached the higher-value farm. Actual drops may vary."
        sampleRecheck(snapshot, snapshot.farmTarget.evidenceUntil)
    elseif betterRange then
        step.reason = source .. "\nRecent solo runs scaled to ten minutes, including wallet change "
            .. "and the vendor value of unreserved gains."
            .. string.format("\n%s (%d runs)  %.0f to %.0f copper.\n%s (%d runs)  %.0f to %.0f copper.",
                profile.name, betterRange.count, betterRange.vendorLow, betterRange.vendorHigh,
                baselineProfile.name, baseline.count, baseline.vendorLow, baseline.vendorHigh)
            .. rangeScope .. " Travel and supplies consumed from stock may add costs."
        step.evidence = "Current reachable source and recent comparable solo runs"
        if autoValue then
            step.measuredAutoFarm = true
            local summary = snapshot.openFarmRates
                and "Recent solo runs per %d seconds here, counting cash and vendor value, showed at least %d copper for %s and up to %d for %s."
                or "For %d seconds here, the observed vendor estimate is at least %d copper for %s and up to %d for %s."
            if autoValue.travel and autoValue.travel > 0 then
                step.farmTravelMode = "run"
                summary = "Over %d seconds, the vendor estimate is at least %d copper for %s versus up to %d for %s. "
                    .. "Includes about " .. autoValue.travel .. " seconds of running. Terrain can add time."
            end
            step.reason = source .. "\n" .. string.format(summary,
                autoValue.seconds, autoValue.low, profile.name, autoValue.high, baselineProfile.name)
                .. "\n" .. string.format(
                    "In the lowest-rate run, your balance changed by %d copper. Unsold drops had a vendor value of %d copper.",
                    betterRange.lowestRun.purseDelta, betterRange.lowestRun.unsoldVendorValue)
                .. " Supply use from stock is unconfirmed."
            if betterRange.passive or baseline.passive then step.reason = step.reason .. Economy.passiveNote end
            if snapshot.openFarmRates then
                step.openFarmRate = { window = autoValue.seconds, low = autoValue.low }
            else
                local cutoff = snapshot.serverTime + snapshot.autoFarmWindow - autoValue.cutoff
                sampleRecheck(snapshot, math.min(betterRange.expiresAt, baseline.expiresAt, cutoff))
            end
        end
    end
    -- A shared zone is not proof that an unpriced walk is worth the player's time.
    -- Committed journeys have their own measured approach in FarmTravel.
    local incidental = not goal and not run and state.pinned ~= area.id and not step.measuredAutoFarm
    if incidental then
        if area.point and not materialRoom(snapshot, profile) then return end
        if area.point and not step.farmAtSite then
            snapshot.deferredFarmTrip = true
            return
        end
        step.reason = source .. (step.farmAtSite and " You are already here." or "") .. " Earnings are uncertain."
    end
    if (profile.mining and not (snapshot.miningRoom or {})[profile.item])
        or (profile.herb and not run and not (snapshot.herbRoom or {})[profile.item]) then
        step.label, step.reason = "Check bag space", "Confirm space for " .. profile.name .. " before gathering."
        return step
    end
    if run and run.site == area.id then
        step.priority = 7
        if run.item == profile.item then
            step.materialSource = area
            step.farmGain, step.farmGoal = snapshot.farmGain, run.target
        end
        step.reason = step.reason .. " You have " .. snapshot.farmGain .. " of " .. run.target .. " additional " .. units .. "."
        return step
    end
    local sample = latest or legacy
    if sample and not betterRange and not step.measuredAutoFarm then
        local lead = latest and "The latest local sample" or "An older map sample"
        step.reason = step.reason .. "\n" .. lead .. " recorded " .. sample[deltaKey] .. " net " .. material .. " and "
            .. sample.purseDelta .. " copper purse change over " .. math.floor(sample.seconds) .. " seconds."
        if count > 0 then step.reason = step.reason .. " Local sample count is " .. count .. "." end
        step.reason = step.reason .. sampleWalletDetail(sample, material, units)
    end
    local compared = betterRange or compareSources(state, snapshot, step, area, history, profile)
    local poor = step.farmAtSite and E.value(snapshot, "groupSize") == 0 and comparableSample(latest, snapshot, profile, area)
        and (recentRun or weakSample(latest, deltaKey))
    if (recentRun or poor) and not snapshot.farmActive and step.key == area.id and not step.farmAlternative
        and state.pinned ~= area.id then
        if goal ~= "gold" then return end
        local recent = {}
        for _, other in ipairs(history) do
            if usable(other) and other.site and other.build == snapshot.build then recent[other.site] = other end
        end
        local excluded = { [area.id] = true }
        for _, otherArea in ipairs(profile.areas) do
            local other = recent[otherArea.id]
            if comparableSample(other, snapshot, profile, otherArea) and weakSample(other, deltaKey) then
                excluded[otherArea.id] = true
                if poor then sampleRecheck(snapshot, other.observedAt + sampleFreshness) end
            end
        end
        local alternate
        if poor and not profile.herb and not compared and not state.prefs.sessionSeconds then
            alternate = Economy.materialArea(snapshot, profile.item, false, excluded)
        end
        step.key, step.label, step.destination = "review:" .. area.id, "Review farm", nil
        if poor then
            local expiresAt = latest.observedAt + sampleFreshness
            step.farmAlternative = { excluded = excluded, expiresAt = expiresAt }
            sampleRecheck(snapshot, expiresAt)
        end
        step.priority = -1
        if alternate then
            step.label, step.destination = sourceCheckLabel(profile), alternate.destination
            local result = recentRun and "The last run fell short of your target."
                or latest[deltaKey] <= 0 and ("The last local sample had no net " .. material .. " gain.")
                or ("Unreserved unsold " .. material .. " would not cover the recorded wallet loss.")
            step.reason = result .. " Check " .. alternate.destination .. " in "
                .. alternate.zone .. " for " .. alternate.targets .. ". Travel and yield are unmeasured.\n" .. step.reason
        end
    end
    if not E.integer(stock) then
        if goal ~= "gold" then return end
        step.label, step.destination, step.priority = "Check bag stock", nil, -1
        step.reason = "The current " .. material .. " count is unavailable. Check your carried stock."
    elseif step.key == area.id then
        Economy.guideSource(step, snapshot, area)
        if incidental and step.point then
            snapshot.deferredFarmTrip = true
            return
        end
        step.localFarm = step.farmAtSite
        if autoValue and step.localFarm and not step.openFarmRate then
            local distance = step.point and app.Routes.distance(position, step.point)
            step.exceptionalLocalFarm = autoValue.travel == 0 and (not step.point or (distance and distance <= app.Routes.arrivalRange))
            if step.exceptionalLocalFarm or step.farmTravelMode == "run" then
                step.farmEstimate = Economy.farmEstimate(betterRange, autoValue.seconds, autoValue.travel, 0)
                step.farmEstimate.low = autoValue.low
                step.farmEstimate.lowRate = betterRange.vendorLow
            end
        end
    end
    if recentRun then
        step.farmReview = true
        step.reason = recentRun.reason .. "\n" .. step.reason
            .. "\nStart another run or use /whatnow farm clear to dismiss this review."
    end
    return step
end
