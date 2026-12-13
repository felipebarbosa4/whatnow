local _, app = ...
local Auction = {}
app.Auction = Auction
local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local freshnessSeconds, maxRows = 30, 32
-- Auctionator 348 separated Forever's faction price databases.
local auctionatorFactionRelease = 348

local function copper(value)
    return E.integer(value) and value > 0 and value <= 9007199254740991
end

function Auction.cachedPrice(item)
    local api = field(field(F.plain(Auctionator), "API", "table"), "v1", "table")
    if not api then return end
    local version = read(field(C_AddOns, "GetAddOnMetadata", "function"), "Auctionator", "Version")
    local release = type(version) == "string" and version:match("^%d+$") and tonumber(version)
    if not E.integer(release) or release < auctionatorFactionRelease then return end
    local age = read(field(api, "GetAuctionAgeByItemID", "function"), "WhatNow", item)
    if not E.integer(age) or age > 1 then return end
    local price = read(field(api, "GetAuctionPriceByItemID", "function"), "WhatNow", item)
    if copper(price) then return price, age end
end

local listingEvents = {
    AUCTION_HOUSE_NEW_RESULTS_RECEIVED = true,
    COMMODITY_SEARCH_RESULTS_ADDED = true,
    COMMODITY_SEARCH_RESULTS_UPDATED = true,
}
local itemListingEvents = { ITEM_SEARCH_RESULTS_ADDED = true, ITEM_SEARCH_RESULTS_UPDATED = true }
Auction.events = {
    AUCTION_HOUSE_SHOW = true,
    AUCTION_HOUSE_CLOSED = true,
    AUCTION_HOUSE_PURCHASE_COMPLETED = true,
    COMMODITY_SEARCH_RESULTS_RECEIVED = true,
    COMMODITY_PRICE_UPDATED = true,
    COMMODITY_PRICE_UNAVAILABLE = true,
    COMMODITY_PURCHASE_FAILED = true,
    COMMODITY_PURCHASE_SUCCEEDED = true,
    COMMODITY_PURCHASED = true,
}
for event in pairs(listingEvents) do Auction.events[event] = true end
for event in pairs(itemListingEvents) do Auction.events[event] = true end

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

local function commoditySale(market)
    if not market.gold then return end
    local frame = F.plain(AuctionHouseFrame)
    local sell = field(frame, "CommoditiesSellFrame", "table")
    if not (visible(frame) and visible(sell)) then return end
    local location, duration, quantity, unit = read(field(sell, "GetPostDetails", "function"), sell)
    if read(field(location, "IsValid", "function"), location) ~= true
        or not (E.integer(duration) and duration > 0 and E.integer(quantity) and quantity > 0 and copper(unit)) then return end
    local item = read(C_Item and C_Item.GetItemID, location)
    if not E.integer(item) or not app.Economy.byItem[item] or not copper(quantity * unit) then return end
    local deposit = read(C_AuctionHouse and C_AuctionHouse.CalculateCommodityDeposit, item, duration, quantity)
    if not copper(deposit) and deposit ~= 0 then deposit = nil end
    return { item = item, duration = duration, quantity = quantity, unit = unit, deposit = deposit }
end

local function sameSale(first, second)
    if not first or not second then return first == second end
    return first.item == second.item and first.duration == second.duration and first.quantity == second.quantity
        and first.unit == second.unit and first.deposit == second.deposit
end

local function itemKey(record)
    local id, level = field(record, "itemID", "number"), field(record, "itemLevel", "number")
    local suffix, pet = field(record, "itemSuffix", "number"), field(record, "battlePetSpeciesID", "number")
    if E.integer(id) and id > 0 and E.integer(level) and suffix == 0 and pet == 0 then
        return { itemID = id, itemLevel = level, itemSuffix = suffix, battlePetSpeciesID = pet }
    end
end

local function itemView()
    local frame = F.plain(AuctionHouseFrame)
    local buy = field(frame, "ItemBuyFrame", "table")
    if visible(frame) and visible(buy) then return itemKey(field(buy, "itemKey", "table")) end
end

local function sameKey(first, second)
    return first and second and first.itemID == second.itemID and first.itemLevel == second.itemLevel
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

local function itemListingPrice(market, slot, item, trackPurchases)
    local listing = market[slot]
    local key = listing and itemView()
    if not fresh(listing, read(GetTime)) or not sameKey(listing.key, key) or key.itemID ~= item then
        market[slot] = nil
        return
    end
    if listing.price ~= nil then return listing.price or nil end
    local api = C_AuctionHouse
    local count = read(api and api.GetNumItemSearchResults, key)
    if not E.integer(count) then return end
    local best
    local ids = trackPurchases and {} or nil
    for index = 1, math.min(count, maxRows) do
        local row = read(api.GetItemSearchResultInfo, key, index)
        local price = field(row, "buyoutAmount", "number")
        local id = trackPurchases and field(row, "auctionID", "number")
        if sameKey(itemKey(field(row, "itemKey", "table")), key) and field(row, "quantity", "number") == 1
            and field(row, "containsOwnerItem", "boolean") == false and field(row, "containsAccountItem", "boolean") == false
            and copper(price) and (not ids or (E.integer(id) and id > 0)) then
            best = math.min(best or price, price)
            if ids then ids[id] = true end
        end
    end
    listing.price, listing.auctions = best or false, ids
    return best
end

local function patternPurchased(state, context, market, id)
    local selected = context.recipeLearning
    local item = market and market.patternItem
    if not (market and market.active and item and selected and selected.channel == "auction" and selected.pattern == item
        and E.integer(id) and id > 0 and F.itemCount(item) == 0) then return false end
    local now = read(GetTime)
    local function observed(listing)
        return fresh(listing, now) and listing.key.itemID == item and listing.auctions and listing.auctions[id]
    end
    if not (observed(market.patternListing) or observed(market.previousPatternListing)) then return false end
    if type(state.skillPatternDeliveries) ~= "table" then state.skillPatternDeliveries = {} end
    state.skillPatternDeliveries[item] = id
    market.patternListing, market.previousPatternListing = nil, nil
    return true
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

function Auction.observe(state, context, event, value, extra)
    if event == "AUCTION_HOUSE_SHOW" then
        context.auction = {}
    elseif event == "AUCTION_HOUSE_CLOSED" then
        context.auction = nil
    else
        local market = context.auction
        if event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
            return patternPurchased(state, context, market, F.plain(value))
        end
        if event == "COMMODITY_PURCHASED" then
            local shopping, item, quantity = context.recipeShopping, F.plain(value), F.plain(extra)
            if not (market and shopping and shopping.auction and item == shopping.item and item == market.skillItem
                and E.integer(quantity) and quantity > 0) then return false end
            local before = shopping.checkoutStock or shopping.carried
            if E.integer(before) then
                local target = math.max(shopping.deliveryTarget or 0, before) + quantity
                if copper(target) then shopping.deliveryTarget = target end
            end
            shopping.checkoutStock = nil
            market.quote, market.listing = nil, nil
            return
        end
        if not market then return not itemListingEvents[event] end
        if itemListingEvents[event] then
            if not (market.comparisonItem or market.patternItem) then return false end
            local key, now = itemKey(F.plain(value)), read(GetTime)
            if key and (key.itemID == market.comparisonItem or key.itemID == market.patternItem)
                and sameKey(key, itemView()) and E.finite(now) then
                if key.itemID == market.comparisonItem then market.itemListing = { key = key, at = now } end
                if key.itemID == market.patternItem then
                    if market.patternListing and market.patternListing.auctions then
                        market.previousPatternListing = market.patternListing
                    end
                    market.patternListing = { key = key, at = now }
                end
            end
        elseif listingEvents[event] then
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
                local shopping = context.recipeShopping
                if shopping and shopping.auction and shopping.item == item then
                    shopping.checkoutStock = F.itemCount(item)
                end
            end
        elseif event ~= "COMMODITY_SEARCH_RESULTS_RECEIVED" then
            market.quote = nil
            market.listing = nil
        end
    end
end

local function current(market)
    local frame, item, display = commodityView()
    if not item or not ((market.gold and app.Economy.byItem[item])
        or (market.recipe and app.Professions.usesMaterial(market.recipe, item))
        or item == market.comparisonItem or item == market.skillItem) then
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

local function comparisonPrice(market, item, rows)
    if not market.comparisonItem then return end
    if item == market.comparisonItem then return rows and rows[1] and rows[1].price end
    return itemListingPrice(market, "itemListing", market.comparisonItem)
end

local function patternPrice(market)
    local shown = market.patternItem and visible(F.plain(AuctionHouseFrame))
    if shown then return itemListingPrice(market, "patternListing", market.patternItem, true), true end
    market.patternListing = nil
end

function Auction.capture(snapshot, state, context, refresh)
    local market = context.auction
    if not market then return end
    snapshot.auctionOpen = true
    local goal, recipe = state.prefs.goal, nil
    local wanted = state.craft
    if goal == "professions" and wanted and not state.prefs.professionFocus then
        local receipt = state.progress[wanted.key]
        if not (receipt and receipt.client) then recipe = app.Professions.stockRecipe(wanted, context.nativeRecipe) end
    end
    local focus = goal == "professions" and app.Professions.choices[state.prefs.professionFocus]
    local comparisonItem = focus and focus.primary and not focus.minimumUseRank and state.prefs.content ~= "pvp"
        and app.Professions.recipes[focus.recipe].output or nil
    if market.comparisonItem ~= comparisonItem then market.itemListing = nil end
    local shopping = context.recipeShopping
    market.skillItem = shopping and shopping.auction and shopping.item or nil
    local learning = context.recipeLearning
    local pattern = learning and learning.channel == "auction" and learning.pattern or nil
    if market.patternItem ~= pattern then market.patternListing, market.previousPatternListing = nil, nil end
    market.patternItem = pattern
    market.gold, market.recipe = goal == "gold", recipe
    market.comparisonItem = comparisonItem
    market.active = E.value(snapshot, "unsafe") == false and not app.State.isPaused(state)
        and (market.gold or recipe or market.comparisonItem or market.skillItem or market.patternItem)
        and C_Timer and type(C_Timer.After) == "function"
    if not market.active then
        market.listing, market.quote, market.itemListing = nil, nil, nil
        market.patternListing, market.previousPatternListing = nil, nil
        return
    end
    local item, rows, quote, remaining = current(market)
    local compared = comparisonPrice(market, item, rows)
    local patternQuote, patternVisible = patternPrice(market)
    local sale = commoditySale(market)
    market.shownItem, market.shownRows, market.shownQuote = item, rows, quote
    market.shownSale = sale
    snapshot.commoditySale = sale
    market.shownComparisonPrice = compared
    market.shownPatternPrice, market.shownPatternVisible = patternQuote, patternVisible
    if compared then
        snapshot.professionMarket = { item = market.comparisonItem, price = compared }
    end
    if market.skillItem then
        snapshot.skillAuctionVisible = visible(F.plain(AuctionHouseFrame))
    end
    if patternVisible then snapshot.patternAuction = { item = market.patternItem, price = patternQuote } end
    if item then
        local sample = { item = item, rows = rows, quote = quote and { quantity = quote.quantity, price = quote.price } }
        if market.gold or recipe then snapshot.commodityMarket = sample end
        if item == market.skillItem then snapshot.skillMarket = sample end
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
        local visibleComparison = comparisonPrice(market, visibleItem, visibleRows)
        local visiblePattern, patternOpen = patternPrice(market)
        if visibleItem ~= market.shownItem or visibleRows ~= market.shownRows or liveQuote ~= market.shownQuote
            or visibleComparison ~= market.shownComparisonPrice or visiblePattern ~= market.shownPatternPrice
            or patternOpen ~= market.shownPatternVisible or not sameSale(commoditySale(market), market.shownSale) then
            market.watching = false
            refresh()
        else
            C_Timer.After(math.min(1, quoteTime or 1), verifyVisible)
        end
    end
    C_Timer.After(math.min(1, remaining or 1), verifyVisible)
end
