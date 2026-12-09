local _, app = ...
local Economy = {}
app.Economy = Economy
local E = app.Evidence
local linen, felcloth = app.Pack.linen, app.Pack.felcloth
local materialProfiles = { [linen.item] = linen, [felcloth.item] = felcloth }

function Economy.materialArea(snapshot, item, current, excluded)
    local profile = materialProfiles[item]
    local faction, level = E.value(snapshot, "faction"), E.value(snapshot, "level")
    if not profile or not E.integer(level) or (faction ~= "Alliance" and faction ~= "Horde") then return end
    local position = E.value(snapshot, "position")
    for _, area in ipairs(profile.areas) do
        local localArea = (area.map and position and position.map == area.map)
            or (not area.map and snapshot.zone == area.zone)
        if (not excluded or not excluded[area.id]) and (area.faction == faction or area.faction == "Neutral")
            and level >= area.minimumLevel and (not current or localArea) then return area end
    end
end

function Economy.localLinenArea(snapshot)
    return Economy.materialArea(snapshot, linen.item, true)
end

function Economy.eligibleLinenArea(snapshot)
    return Economy.materialArea(snapshot, linen.item)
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

local function unreservedStock(state, quantity, item)
    local craft = state.craft
    local recipe = craft and app.Professions.recipes[craft.id]
    if craft and not state.progress[craft.key] and (item == linen.item or (recipe and recipe.inputs[tostring(item)])) then
        return 0
    end
    local protected = (state.prefs.materialReserve or {})[item] or 0
    return math.max(0, quantity - protected)
end

function Economy.readSample(snapshot, item)
    local position = E.value(snapshot, "position")
    local cash = E.value(snapshot, "cash")
    local felclothArea = Economy.materialArea(snapshot, felcloth.item, true)
    if item == nil then item = felclothArea and felcloth.item or linen.item end
    local isFelcloth = item == felcloth.item
    local stock = snapshot.linenStock
    if isFelcloth then stock = snapshot.felclothStock end
    if not position or not E.integer(cash) or not E.integer(stock) or not E.finite(snapshot.observedAt) then return end
    local area = isFelcloth and felclothArea or Economy.localLinenArea(snapshot)
    local mode, faction = E.value(snapshot, "gameMode"), E.value(snapshot, "faction")
    if isFelcloth and (not area or snapshot.subzone ~= area.destination or not E.integer(mode)) then
        return nil, "Start the Felcloth measurement at the named outdoor source."
    end
    return {
        item = item, stock = stock, map = position.map, cash = cash, monotonic = snapshot.observedAt,
        site = area and area.id, subzone = isFelcloth and snapshot.subzone or nil,
        mode = mode, faction = faction, build = snapshot.build, lastCash = cash, cashIn = 0, cashOut = 0,
    }
end

local function sampleHistory(state, isFelcloth)
    local field = isFelcloth and "felclothSamples" or "samples"
    local history = state[field]
    return type(history) == "table" and history or {}, field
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
    if not start or start.interrupted then return false end
    local finish = Economy.readSample(snapshot, start.item)
    local isFelcloth = start.item == felcloth.item
    if not finish or start.map ~= finish.map
        or (isFelcloth and (start.build ~= finish.build or start.mode ~= finish.mode or start.faction ~= finish.faction
            or start.site ~= finish.site or start.subzone ~= finish.subzone))
        or finish.monotonic <= start.monotonic then return false end
    local seconds = finish.monotonic - start.monotonic
    local delta = finish.stock - start.stock
    local quote = snapshot.linenVendor
    if isFelcloth then quote = snapshot.felclothVendor end
    local vendor
    if E.integer(quote) and delta > 0 then
        vendor = math.min(delta, unreservedStock(state, finish.stock, start.item)) * quote
    end
    local samples, field = sampleHistory(state, isFelcloth)
    if #samples >= 6 then table.remove(samples, 1) end
    local purseDelta = finish.cash - start.cash
    local tracked = start.lastCash == finish.cash and E.integer(start.cashIn) and E.integer(start.cashOut)
        and start.cashIn - start.cashOut == purseDelta
    samples[#samples + 1] = {
        map = start.map, seconds = seconds, purseDelta = purseDelta,
        cashIn = tracked and start.cashIn or nil, cashOut = tracked and start.cashOut or nil,
        externalCash = start.externalCash,
        linenDelta = not isFelcloth and delta or nil, felclothDelta = isFelcloth and delta or nil,
        unsoldVendorValue = vendor,
        site = start.site == finish.site and start.site or nil,
        build = start.build == finish.build and start.build or nil,
        mode = isFelcloth and start.mode or nil, faction = isFelcloth and start.faction or nil,
    }
    state[field] = samples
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

local function weakSample(sample, deltaKey)
    local outcome = vendorOutcome(sample)
    return sample[deltaKey] <= 0 or (outcome and outcome <= 0 and sample.purseDelta < 0)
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
        local held = unreservedStock(state, snapshot.linenStock, linen.item)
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
    local area = Economy.materialArea(snapshot, felcloth.item, true)
    local isFelcloth = area ~= nil
    local material, deltaKey = "linen", "linenDelta"
    local stock = snapshot.linenStock
    if isFelcloth then
        material, deltaKey, stock = "Felcloth", "felclothDelta", snapshot.felclothStock
    else
        area = Economy.localLinenArea(snapshot)
    end
    if not area then return end
    local position = E.value(snapshot, "position")
    local history = sampleHistory(state, isFelcloth)
    local mode, faction = E.value(snapshot, "gameMode"), E.value(snapshot, "faction")
    local function usable(sample)
        return type(sample) == "table" and E.finite(sample[deltaKey]) and E.finite(sample.purseDelta)
            and E.finite(sample.seconds) and (not isFelcloth or (E.integer(mode) and sample.mode == mode
                and sample.faction == faction and sample.build == snapshot.build))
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
    local step = {
        key = area.id, goal = "gold", label = "Gather " .. material, priority = 0, destination = area.destination,
        fallback = true,
        reason = area.targets .. " in " .. area.zone .. " can drop " .. material .. ". Measure what you collect before comparing sources.",
        evidence = "Forever drop observations and current character",
    }
    local sample = latest or legacy
    if sample then
        local lead = latest and "The latest local sample" or "An older map sample"
        step.reason = step.reason .. "\n" .. lead .. " recorded " .. sample[deltaKey] .. " net " .. material .. " and "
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
        if E.integer(sample.unsoldVendorValue) then
            step.reason = step.reason .. " Unreserved unsold " .. material .. " had " .. sample.unsoldVendorValue .. " copper vendor value."
            local outcome = vendorOutcome(sample)
            if outcome then
                step.reason = step.reason .. " Vendoring that added cloth would bring this sample to "
                    .. outcome .. " copper after observed wallet decreases. Travel outside the sample and supplies used from stock may add costs."
            end
        end
    end
    if latest and weakSample(latest, deltaKey) and not snapshot.farmActive then
        if goal ~= "gold" then return end
        local recent = {}
        for _, other in ipairs(history) do
            if usable(other) and other.site and other.build == snapshot.build then recent[other.site] = other end
        end
        local excluded = { [area.id] = true }
        for site, other in pairs(recent) do
            if weakSample(other, deltaKey) then excluded[site] = true end
        end
        local alternate = Economy.materialArea(snapshot, isFelcloth and felcloth.item or linen.item, false, excluded)
        step.key, step.label, step.destination = "review:" .. area.id, "Review farm", nil
        step.priority = -1
        if alternate then
            step.label, step.destination = "Check " .. material .. " source", alternate.destination
            local result = latest[deltaKey] <= 0 and ("The last local sample had no net " .. material .. " gain.")
                or ("Unreserved unsold " .. material .. " would not cover the recorded wallet loss.")
            step.reason = result .. " Check " .. alternate.destination .. " in "
                .. alternate.zone .. " for " .. alternate.targets .. ". Travel and yield are unmeasured.\n" .. step.reason
        end
    end
    if not E.integer(stock) then
        if goal ~= "gold" then return end
        step.label, step.destination, step.priority = "Check bag stock", nil, -1
        step.reason = "The current " .. material .. " count is unavailable. Check the cloth in your bags."
    end
    return step
end
