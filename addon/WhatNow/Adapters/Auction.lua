local _, app = ...
local Auction = {}
app.Auction = Auction
local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local linen, felcloth = app.Pack.linen.item, app.Pack.felcloth.item
local freshnessSeconds, maxRows = 30, 32

local listingEvents = {
    AUCTION_HOUSE_NEW_RESULTS_RECEIVED = true,
    COMMODITY_SEARCH_RESULTS_ADDED = true,
    COMMODITY_SEARCH_RESULTS_UPDATED = true,
}
Auction.events = {
    AUCTION_HOUSE_SHOW = true,
    AUCTION_HOUSE_CLOSED = true,
    COMMODITY_SEARCH_RESULTS_RECEIVED = true,
    COMMODITY_PRICE_UPDATED = true,
    COMMODITY_PRICE_UNAVAILABLE = true,
    COMMODITY_PURCHASE_FAILED = true,
    COMMODITY_PURCHASE_SUCCEEDED = true,
}
for event in pairs(listingEvents) do Auction.events[event] = true end

local function visible(frame)
    return read(field(frame, "IsVisible", "function"), frame) == true
end

local function commodityView()
    local frame = F.plain(AuctionHouseFrame)
    local buy = field(frame, "CommoditiesBuyFrame", "table")
    if visible(frame) and visible(buy) then
        local item = read(field(buy, "GetItemID", "function"), buy)
        if E.integer(item) and item > 0 then return frame, item, field(buy, "BuyDisplay", "table") end
    end
end

local function copper(value)
    return E.integer(value) and value > 0 and value <= 9007199254740991
end

local function listingRows(item)
    local api = C_AuctionHouse
    local count = read(api and api.GetNumCommoditySearchResults, item)
    local rows, lastPrice = {}, 0
    if not E.integer(count) then return rows end
    for index = 1, math.min(count, maxRows) do
        local row = read(api.GetCommoditySearchResultInfo, item, index)
        local price = field(row, "unitPrice", "number")
        local quantity = field(row, "quantity", "number")
        local owned = field(row, "numOwnerItems", "number")
        local owner = field(row, "containsOwnerItem", "boolean")
        local account = field(row, "containsAccountItem", "boolean")
        if field(row, "itemID", "number") ~= item or not copper(price) or price < lastPrice
            or not E.integer(quantity) or quantity < 1 or not E.integer(owned) or owned > quantity
            or owner ~= (owned > 0) or account == nil or (account and owned < quantity) then break end
        lastPrice = price
        if quantity > owned then rows[#rows + 1] = { price = price, quantity = quantity - owned } end
    end
    return rows
end

local function commodityDialog(frame, item)
    local dialog = field(frame, "BuyDialog", "table")
    if item and visible(dialog) and field(dialog, "itemID", "number") == item then return dialog end
end

local function fresh(record, now)
    return record and E.finite(now) and now >= record.at and now - record.at < freshnessSeconds
end

local function checkout(record, frame, item, now)
    if not fresh(record, now) or record.item ~= item then return end
    local dialog = commodityDialog(frame, item)
    if dialog ~= record.dialog or field(dialog, "quantity", "number") ~= record.quantity then return end
    local button = field(dialog, "BuyNowButton", "table")
    if not visible(button) or read(field(button, "IsEnabled", "function"), button) ~= true then return end
    local priceFrame = field(dialog, "PriceFrame", "table")
    local displayed = read(field(priceFrame, "GetAmount", "function"), priceFrame)
    if not copper(displayed) or (record.displayed and displayed ~= record.displayed) then return end
    local remaining = read(C_AuctionHouse and C_AuctionHouse.GetQuoteDurationRemaining)
    if not E.finite(remaining) or remaining <= 0 then return end
    record.displayed = displayed
    record.price = math.max(displayed, record.total)
    return record, math.min(remaining, freshnessSeconds - (now - record.at))
end

function Auction.observe(context, event, value, extra)
    if event == "AUCTION_HOUSE_SHOW" then
        context.auction = {}
    elseif event == "AUCTION_HOUSE_CLOSED" then
        context.auction = nil
    else
        local market = context.auction
        if not market then return end
        if listingEvents[event] then
            local item = F.plain(value)
            if event == "AUCTION_HOUSE_NEW_RESULTS_RECEIVED" then item = field(item, "itemID", "number") end
            local now = read(GetTime)
            local _, selected = commodityView()
            if selected and item == selected and E.finite(now) then market.listing = { item = item, at = now } end
        elseif event == "COMMODITY_PRICE_UPDATED" then
            local frame, item = commodityView()
            local dialog = commodityDialog(frame, item)
            local quantity = field(dialog, "quantity", "number")
            local total, now = F.plain(extra), read(GetTime)
            market.quote = nil
            if E.integer(quantity) and quantity > 0 and copper(total) and E.finite(now) then
                market.quote = { item = item, dialog = dialog, quantity = quantity, total = total, at = now }
            end
        elseif event ~= "COMMODITY_SEARCH_RESULTS_RECEIVED" then
            market.quote = nil
            market.listing = nil
        end
    end
end

local function current(market)
    local frame, item, display = commodityView()
    if not item or not ((market.gold and (item == linen or item == felcloth))
        or (market.recipe and app.Professions.usesMaterial(market.recipe, item))) then
        market.listing, market.quote = nil, nil
        return
    end
    local now = read(GetTime)
    local listing, rows = market.listing, nil
    if not fresh(listing, now) or listing.item ~= item then
        market.listing = nil
    elseif field(display, "resultsLoaded", "boolean") == true then
        listing.rows = listing.rows or listingRows(item)
        rows = listing.rows
    elseif listing.rows then
        market.listing = nil
    end
    local quote, remaining = checkout(market.quote, frame, item, now)
    market.quote = quote
    return item, rows, quote, remaining
end

function Auction.capture(snapshot, state, context, refresh)
    local market = context.auction
    if not market then return end
    local goal, recipe = state.prefs.goal, nil
    local wanted = state.craft
    if goal == "professions" and wanted and not state.prefs.professionFocus then
        local receipt = state.progress[wanted.key]
        if not (receipt and receipt.client) then recipe = app.Professions.stockRecipe(wanted, context.nativeRecipe) end
    end
    market.gold, market.recipe = goal == "gold", recipe
    market.active = E.value(snapshot, "unsafe") == false and not app.State.isPaused(state)
        and (market.gold or recipe) and C_Timer and type(C_Timer.After) == "function"
    if not market.active then
        market.listing, market.quote = nil, nil
        return
    end
    local item, rows, quote, remaining = current(market)
    market.shownItem, market.shownRows, market.shownQuote = item, rows, quote
    if item then
        snapshot.commodityMarket = { item = item, rows = rows,
            quote = quote and { quantity = quote.quantity, price = quote.price } }
    end
    if market.watching then return end

    -- The window can change or the native quote can expire without an addon event.
    market.watching = true
    local function verifyVisible()
        if context.auction ~= market or not market.active then
            market.watching = false
            return
        end
        local visibleItem, visibleRows, liveQuote, quoteTime = current(market)
        if visibleItem ~= market.shownItem or visibleRows ~= market.shownRows or liveQuote ~= market.shownQuote then
            market.watching = false
            refresh()
        else
            C_Timer.After(math.min(1, quoteTime or 1), verifyVisible)
        end
    end
    C_Timer.After(math.min(1, remaining or 1), verifyVisible)
end
