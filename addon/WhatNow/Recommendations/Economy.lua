local _, app = ...
local Economy = {}
app.Economy = Economy
local E = app.Evidence

local function linenArea(snapshot, current, excluded)
    local faction, level = E.value(snapshot, "faction"), E.value(snapshot, "level")
    if not E.integer(level) then return end
    for _, area in ipairs(app.Pack.linen.areas) do
        if (not excluded or not excluded[area.id]) and area.faction == faction and level >= area.minimumLevel
            and (not current or snapshot.zone == area.zone) then return area end
    end
end

function Economy.localLinenArea(snapshot)
    return linenArea(snapshot, true)
end

function Economy.eligibleLinenArea(snapshot)
    return linenArea(snapshot, false)
end

function Economy.linenAsk(snapshot, quantity)
    local market = snapshot.linenMarket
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

local function unreservedLinen(state, quantity)
    if state.craft and not state.progress[state.craft.key] then return 0 end
    local protected = (state.prefs.materialReserve or {})[app.Pack.linen.item] or 0
    return math.max(0, quantity - protected)
end

function Economy.readSample(snapshot)
    local position = E.value(snapshot, "position")
    local cash = E.value(snapshot, "cash")
    local stock = snapshot.linenStock
    if position and E.integer(cash) and E.integer(stock) and E.finite(snapshot.observedAt) then
        local area = Economy.localLinenArea(snapshot)
        return { map = position.map, cash = cash, linen = stock, monotonic = snapshot.observedAt,
            site = area and area.id, build = snapshot.build, lastCash = cash, cashIn = 0, cashOut = 0 }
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

function Economy.close(state, start, snapshot)
    local finish = Economy.readSample(snapshot)
    if not start or not finish or start.interrupted or start.map ~= finish.map
        or finish.monotonic <= start.monotonic then return false end
    local seconds = finish.monotonic - start.monotonic
    local linen = finish.linen - start.linen
    local vendor
    if E.integer(snapshot.linenVendor) and linen > 0 then
        vendor = math.min(linen, unreservedLinen(state, finish.linen)) * snapshot.linenVendor
    end
    local samples = state.samples or {}
    if #samples == 6 then table.remove(samples, 1) end
    local purseDelta = finish.cash - start.cash
    local tracked = start.lastCash == finish.cash and E.integer(start.cashIn) and E.integer(start.cashOut)
        and start.cashIn - start.cashOut == purseDelta
    samples[#samples + 1] = {
        map = start.map, seconds = seconds, purseDelta = purseDelta,
        cashIn = tracked and start.cashIn or nil, cashOut = tracked and start.cashOut or nil,
        externalCash = start.externalCash,
        linenDelta = linen, unsoldVendorValue = vendor,
        site = start.site == finish.site and start.site or nil,
        build = start.build == finish.build and start.build or nil,
    }
    state.samples = samples
    return true
end

function Economy.decorateQuest(step, quest, prefs)
    if prefs.goal == "gold" and E.integer(quest.money) and quest.money > 0 then
        step.goal = "gold"
        step.reason = step.reason .. " The quest log shows a " .. quest.money .. "-copper reward."
        if step.label == "Do quest objectives" then step.label = "Earn quest gold" end
    end
end

local function saleStep(invoice)
    local statement = "This sale was " .. invoice.gross .. " copper with a " .. invoice.fee .. " copper auction cut."
        .. " Net sale proceeds are " .. invoice.net .. " copper."
        .. "\nThe deposit return is " .. invoice.deposit .. " copper."
    if invoice.ready then
        statement = statement .. " Collect the " .. invoice.settlement .. " copper attached to this mail."
    else
        statement = statement .. " The " .. invoice.settlement .. " copper settlement is pending."
    end
    return {
        key = "market:seller-mail", goal = "gold", destination = "Mailbox",
        label = invoice.ready and "Collect auction mail" or "Review pending sale",
        priority = invoice.ready and 8 or -1, fallback = not invoice.ready,
        reason = statement, evidence = "Open native seller invoice and mail attachment state",
    }
end

local function vendorOutcome(sample)
    if not sample.externalCash and E.integer(sample.unsoldVendorValue) then
        return sample.purseDelta + sample.unsoldVendorValue
    end
end

local function weakSample(sample)
    local outcome = vendorOutcome(sample)
    return sample.linenDelta <= 0 or (outcome and outcome <= 0 and sample.purseDelta < 0)
end

function Economy.linenReview(state, snapshot)
    if state.prefs.goal ~= "gold" or snapshot.farmActive or not snapshot.linenMarket then return end
    local price = Economy.linenAsk(snapshot, 1)
    local reason = "No current Linen Cloth listing estimate is available. Check the quantity and price in the open view."
    if price then
        reason = "The open Auction House lists one buyable Linen Cloth at " .. price .. " copper."
            .. " Sale fees, net sale proceeds and time to sell are unknown."
    end
    if E.integer(snapshot.linenStock) then
        local held = unreservedLinen(state, snapshot.linenStock)
        if held > 0 and E.integer(snapshot.linenVendor) then
            reason = reason .. " Your " .. held .. " unreserved linen has "
                .. (held * snapshot.linenVendor) .. " copper in vendor value."
        end
    end
    return {
        key = "market:linen", goal = "gold", destination = "Auction House", label = "Review linen prices", priority = -2,
        reason = reason, evidence = "Current auction window and carried stock", fallback = true,
    }
end

function Economy.candidate(state, snapshot)
    local goal = state.prefs.goal
    if goal and goal ~= "gold" then return end
    if goal == "gold" and not snapshot.farmActive and snapshot.saleInvoice then
        return saleStep(snapshot.saleInvoice)
    end
    local area = Economy.localLinenArea(snapshot)
    if not area then return end
    local position = E.value(snapshot, "position")
    local latest, legacy, count = nil, nil, 0
    for _, sample in ipairs(state.samples or {}) do
        if position and sample.map == position.map then
            if sample.site == area.id and sample.build == snapshot.build then
                latest, count = sample, count + 1
            elseif not sample.site then
                legacy = sample
            end
        end
    end
    local step = {
        key = area.id, goal = "gold", label = "Gather linen", priority = 0, destination = area.destination,
        fallback = true,
        reason = area.targets .. " in " .. area.zone .. " can drop linen. Measure what you collect before comparing sources.",
        evidence = "Forever drop observations and current character",
    }
    local sample = latest or legacy
    if sample then
        local lead = latest and "The latest local sample" or "An older map sample"
        step.reason = step.reason .. "\n" .. lead .. " recorded " .. sample.linenDelta .. " net linen and "
            .. sample.purseDelta .. " copper purse change over " .. math.floor(sample.seconds) .. " seconds."
        if count > 0 then step.reason = step.reason .. " Local sample count is " .. count .. "." end
        if E.integer(sample.cashIn) and E.integer(sample.cashOut) and sample.cashIn - sample.cashOut == sample.purseDelta then
            step.reason = step.reason .. "\nWallet movements seen were " .. sample.cashIn .. " copper in and "
                .. sample.cashOut .. " copper out. The purse change already includes those decreases."
        else
            step.reason = step.reason .. " Separate wallet movements were unavailable."
        end
        if sample.externalCash then
            step.reason = step.reason .. " Mail or quest activity overlapped this sample."
        end
        if sample.unsoldVendorValue then
            step.reason = step.reason .. " Unreserved unsold linen had " .. sample.unsoldVendorValue .. " copper vendor value."
            local outcome = vendorOutcome(sample)
            if outcome then
                step.reason = step.reason .. " Vendoring that added cloth would bring this sample to "
                    .. outcome .. " copper after observed wallet decreases. Travel outside the sample and supplies used from stock may add costs."
            end
        end
    end
    if latest and weakSample(latest) and not snapshot.farmActive then
        if goal ~= "gold" then return end
        local recent = {}
        for _, other in ipairs(state.samples or {}) do
            if other.site and other.build == snapshot.build then recent[other.site] = other end
        end
        local excluded = { [area.id] = true }
        for site, other in pairs(recent) do
            if weakSample(other) then excluded[site] = true end
        end
        local alternate = linenArea(snapshot, false, excluded)
        step.key, step.label, step.destination = "review:" .. area.id, "Review farm", nil
        step.priority = -1
        if alternate then
            step.label, step.destination = "Check linen source", alternate.destination
            local result = latest.linenDelta <= 0 and "The last local sample had no net linen gain."
                or "Unreserved unsold linen would not cover the recorded wallet loss."
            step.reason = result .. " Check " .. alternate.destination .. " in "
                .. alternate.zone .. " for " .. alternate.targets .. ". Travel and yield are unmeasured.\n" .. step.reason
        end
    end
    if not E.integer(snapshot.linenStock) then
        if goal ~= "gold" then return end
        step.label, step.destination, step.priority = "Check bag stock", nil, -1
        step.reason = "The current linen count is unavailable. Check the cloth in your bags."
    end
    return step
end
