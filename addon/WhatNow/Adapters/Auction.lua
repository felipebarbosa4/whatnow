local _, app = ...
local Auction = {}
app.Auction = Auction
local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local linen = app.Pack.linen.item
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

local function linenView()
    local frame = F.plain(AuctionHouseFrame)
    local buy = field(frame, "CommoditiesBuyFrame", "table")
    if visible(frame) and visible(buy) and read(field(buy, "GetItemID", "function"), buy) == linen then
        return frame, field(buy, "BuyDisplay", "table")
    end
end

local function copper(value)
    return E.integer(value) and value > 0 and value <= 9007199254740991
end

local function listingRows()
    local api = C_AuctionHouse
    local count = read(api and api.GetNumCommoditySearchResults, linen)
    local rows, lastPrice = {}, 0
    if not E.integer(count) then return rows end
    for index = 1, math.min(count, maxRows) do
        local row = read(api.GetCommoditySearchResultInfo, linen, index)
        local price = field(row, "unitPrice", "number")
        local quantity = field(row, "quantity", "number")
        local owned = field(row, "numOwnerItems", "number")
        local owner = field(row, "containsOwnerItem", "boolean")
        local account = field(row, "containsAccountItem", "boolean")
        if field(row, "itemID", "number") ~= linen or not copper(price) or price < lastPrice
            or not E.integer(quantity) or quantity < 1 or not E.integer(owned) or owned > quantity
            or owner ~= (owned > 0) or account == nil or (account and owned < quantity) then break end
        lastPrice = price
        if quantity > owned then rows[#rows + 1] = { price = price, quantity = quantity - owned } end
    end
    return rows
end

local function linenDialog(frame)
    local dialog = field(frame, "BuyDialog", "table")
    if visible(dialog) and field(dialog, "itemID", "number") == linen then return dialog end
end

local function fresh(record, now)
    return record and E.finite(now) and now >= record.at and now - record.at < freshnessSeconds
end

local function checkout(record, frame, now)
    if not fresh(record, now) then return end
    local dialog = linenDialog(frame)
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
            if item == linen and E.finite(now) and linenView() then market.listing = { at = now } end
        elseif event == "COMMODITY_PRICE_UPDATED" then
            local dialog = linenDialog(linenView())
            local quantity = field(dialog, "quantity", "number")
            local total, now = F.plain(extra), read(GetTime)
            market.quote = nil
            if E.integer(quantity) and quantity > 0 and copper(total) and E.finite(now) then
                market.quote = { dialog = dialog, quantity = quantity, total = total, at = now }
            end
        elseif event ~= "COMMODITY_SEARCH_RESULTS_RECEIVED" then
            market.quote = nil
            market.listing = nil
        end
    end
end

local function current(market)
    local frame, display = linenView()
    local now = read(GetTime)
    local listing, rows = market.listing, nil
    if not frame or not fresh(listing, now) then
        market.listing = nil
    elseif field(display, "resultsLoaded", "boolean") == true then
        listing.rows = listing.rows or listingRows()
        rows = listing.rows
    elseif listing.rows then
        market.listing = nil
    end
    local quote, remaining = checkout(market.quote, frame, now)
    market.quote = quote
    return frame ~= nil, rows, quote, remaining
end

function Auction.capture(snapshot, state, context, refresh)
    local market = context.auction
    if not market then return end
    local goal = state.prefs.goal
    market.active = E.value(snapshot, "unsafe") == false and not app.State.isPaused(state)
        and (goal == "gold" or goal == "professions") and C_Timer and type(C_Timer.After) == "function"
    if not market.active then
        market.listing, market.quote = nil, nil
        return
    end
    local inView, rows, quote, remaining = current(market)
    market.shownView, market.shownRows, market.shownQuote = inView, rows, quote
    if inView then
        snapshot.linenMarket = { rows = rows, quote = quote and { quantity = quote.quantity, price = quote.price } }
    end
    if market.watching then return end

    -- The window can change or the native quote can expire without an addon event.
    market.watching = true
    local function verifyVisible()
        if context.auction ~= market or not market.active then
            market.watching = false
            return
        end
        local visibleView, visibleRows, liveQuote, quoteTime = current(market)
        if visibleView ~= market.shownView or visibleRows ~= market.shownRows or liveQuote ~= market.shownQuote then
            market.watching = false
            refresh()
        else
            C_Timer.After(math.min(1, quoteTime or 1), verifyVisible)
        end
    end
    C_Timer.After(math.min(1, remaining or 1), verifyVisible)
end
