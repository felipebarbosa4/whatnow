local _, app = ...
local Faire = {}
app.Darkmoon = Faire

local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local pack = app.Pack.darkmoonFaire
local bag = pack.bag
local bagKey = "darkmoon:storage-box"
local venues, textures, trophies = {}, {}, {}
for _, place in ipairs(pack.venues) do
    venues[place.map] = place
    for _, texture in ipairs(place.textures) do textures[texture] = place end
end
for _, trophy in ipairs(pack.trophies) do
    for _, id in ipairs(trophy.quests) do trophies[id] = trophy end
end
Faire.quests = trophies

local function activeVenue(snapshot)
    local calendar, offset, date, count, today, minute = F.calendarDay()
    if not calendar then return end
    local now = today * 1440 + minute
    local active, starts, ends, nextStart
    for index = 1, count do
        local row = read(calendar.GetDayEvent, offset, date, index)
        if field(row, "calendarType", "string") == "HOLIDAY" then
            local info = read(calendar.GetHolidayInfo, offset, date, index)
            local holidayPlace = textures[field(info, "texture", "number")]
            local dayPlace = textures[field(row, "iconTexture", "number")]
            if holidayPlace and dayPlace and holidayPlace ~= dayPlace then return end
            local place = holidayPlace or dayPlace
            if place then
                local first, open = F.calendarMinute(field(info, "startTime", "table") or field(row, "startTime", "table"))
                local last, close = F.calendarMinute(field(info, "endTime", "table") or field(row, "endTime", "table"))
                if not first or not last then return end
                local startAt, endAt = first * 1440 + open, last * 1440 + close
                if endAt <= startAt then return end
                if now >= startAt and now < endAt then
                    if active and (active ~= place or starts ~= startAt or ends ~= endAt) then return end
                    active, starts, ends = place, startAt, endAt
                elseif first == today and startAt > now then
                    nextStart = math.min(nextStart or startAt, startAt)
                end
            end
        end
    end
    local untilClose = active and math.min(ends - now, 1440 - minute) * 60 - 60
    local untilStart = nextStart and (nextStart - now) * 60 - 60
    local recheck = untilStart and math.min(untilStart, untilClose or untilStart) or untilClose
    if recheck and E.finite(snapshot.observedAt) then
        snapshot.darkmoonRecheckAt = snapshot.observedAt + math.max(15, recheck)
    end
    if active then return active, math.max(0, untilClose) end
end

local function supports(prefs, snapshot)
    return venues[snapshot.playerMap] and prefs.content ~= "pvp" and (not prefs.goal or prefs.goal == "gear")
end

function Faire.captureDialogue(snapshot, prefs, gossip, rows, detail, inProgress)
    if not supports(prefs, snapshot) or not snapshot.questDialogue or F.creatureID("npc") ~= pack.collector then return end
    local id = inProgress and read(GetQuestID)
    local trophy = trophies[id]
    if trophy then
        return { id = id, trophy = trophy, progress = F.questProgress(id, 1) }
    end
    for _, row in ipairs(pack.trophies) do
        for _, quest in ipairs(row.quests) do
            if F.currentQuestOffer(gossip, rows, detail, quest) then return { id = quest, trophy = row } end
        end
    end
end

local function quote(context)
    local frame = F.plain(MerchantFrame)
    if not context.merchant or F.creatureID("npc") ~= bag.vendor or read(field(frame, "IsVisible", "function"), frame) ~= true then return end
    local count, match = read(GetMerchantNumItems)
    if not E.integer(count) or count > 100 then return false end
    for index = 1, count do
        local link = read(GetMerchantItemLink, index)
        local _, id = app.Gear.itemReference(link)
        if id == bag.item then
            if match then return false end
            local row = read(C_MerchantFrame and C_MerchantFrame.GetItemInfo, index)
            local stock = field(row, "numAvailable", "number")
            local kind, currency, amount = F.merchantCostTerm(index, 1)
            if kind ~= "Currency" or currency ~= pack.currency or amount ~= bag.tickets or read(GetMerchantItemCostInfo, index) ~= 1
                or field(row, "price", "number") ~= 0 or field(row, "stackCount", "number") ~= 1
                or field(row, "hasExtendedCost", "boolean") ~= true or field(row, "isUsable", "boolean") ~= true
                or field(row, "isPurchasable", "boolean") ~= true or read(CanAffordMerchantItem, index) ~= true
                or not (stock == -1 or (E.integer(stock) and stock > 0)) or read(GetMerchantItemLink, index) ~= link then return false end
            match = link
        end
    end
    return match or false
end

local function trophyStock(state, snapshot, trophy)
    local craft = state.craft
    local recipe = app.Professions.stockRecipe(craft, snapshot.nativeRecipe)
    if recipe and not (state.progress[craft.key] or {}).client and app.Professions.usesMaterial(recipe, trophy.item) then return end
    return F.handInStock(snapshot, state.prefs, trophy.item)
end

local function handIn(state, snapshot, context, step, exchange)
    local row, progress = exchange.trophy, exchange.progress
    local available, resource = trophyStock(state, snapshot, row)
    if not E.integer(available) or available < row.count then return end
    local pending = context.darkmoonHandIn
    if pending and pending.rewarded and pending.id == exchange.id then return end
    step.key = "darkmoon:trophy:" .. exchange.id
    step.item, step.itemName, step.destination = row.item, row.name, "Yebb Neblegear"
    step.label = "Review trophy exchange"
    step.reason = "You carry enough unreserved trophies for this exchange. Check the current ticket reward with Yebb.\n" .. step.reason
    local need = progress and progress.items and progress.items[1]
    if need and need.id == row.item and need.quantity == row.count and progress.ready and progress.cost == 0 then
        step.label, step.phase, step.costs, step.priority = "Turn in trophies", "turnIn", { [resource] = row.count }, 5
        step.evidence = "Current matching reward pane and carried trophies"
        context.darkmoonHandIn = { id = exchange.id, item = row.item, map = snapshot.playerMap, key = step.key,
            build = snapshot.build, mode = E.value(snapshot, "gameMode") }
    end
    return step
end

function Faire.candidate(state, snapshot, context)
    local pending = context.darkmoonHandIn
    if pending and (pending.map ~= snapshot.playerMap or (pending.rewarded and not snapshot.questDialogue)) then
        context.darkmoonHandIn = nil
    end
    if context.darkmoonBag ~= snapshot.playerMap then context.darkmoonBag = nil end
    if not supports(state.prefs, snapshot) or state.finish or state.prefs.compareItem or state.undermineTarget or app.Gear.lootGoal(state) then
        context.darkmoonBag = nil
        return
    end
    local smallest = snapshot.smallestBag
    local equipped, owned = read(C_Item and C_Item.IsEquippedItem, bag.item), F.itemCount(bag.item, true)
    if equipped == true or (owned and owned > 0) then
        local carried = context.darkmoonBag and F.itemCount(bag.item)
        if context.darkmoonBag and (equipped == true or (carried and carried > 0)) then
            app.State.record(state, bagKey .. ":owned", "client", app.Journal.entry({ title = bag.name,
                item = bag.item, label = "Bag acquired" }, read(GetServerTime), snapshot.dailyWindow))
            if state.pinned == bagKey then state.pinned = nil end
        end
        context.darkmoonBag = nil
        return
    end
    if E.value(snapshot, "unsafe") ~= false or snapshot.timedFarm or (state.flight and state.flight.pending) then return end
    if equipped ~= false or owned ~= 0 or not E.integer(smallest) or smallest >= bag.slots then return end
    local wallet = F.characterCurrency(pack.currency)
    if wallet == nil then return end
    local canPay = wallet >= bag.tickets
    local availableTime, unknown = app.State.sessionRemaining(state, snapshot.serverTime)
    if unknown or availableTime == 0 then return end

    local step = { key = bagKey, goal = "gear", content = "pve", phase = "verify", title = bag.name,
        item = bag.item, itemName = bag.name, priority = 3, evidence = "Current bag capacity and ticket wallet",
        reason = (smallest == 0 and ("Fill an empty bag slot with " .. bag.slots .. " spaces.") or ("Replace a " .. smallest
            .. "-slot bag with a " .. bag.slots .. "-slot bag.")) .. " You have " .. wallet .. " of the "
            .. bag.tickets .. " Darkmoon Prize Tickets needed." }
    if not canPay and snapshot.darkmoonTrophies then return handIn(state, snapshot, context, step, snapshot.darkmoonTrophies) end
    if context.merchant then
        if not canPay then return end
        local link = quote(context)
        if link == nil then return end
        step.destination, step.label = "Gelvas Grimegate", "Review bag offer"
        if link then
            local room = app.Character.hasGeneralBagSpace()
            step.label = room and "Buy Darkmoon bag" or "Check bag space"
            if room then context.darkmoonBag = snapshot.playerMap end
            step.itemLink, step.priority, step.evidence = link, 6, "Current exact merchant offer and ticket wallet"
            step.darkmoonReady = true
        end
        return step
    end
    if snapshot.questDialogue then return end
    if not canPay then
        local stocked
        for _, trophy in ipairs(pack.trophies) do
            local count = trophyStock(state, snapshot, trophy)
            if E.integer(count) and count >= trophy.count then stocked = trophy break end
        end
        if not stocked then return end
        step.item, step.itemName, step.key = stocked.item, stocked.name, "darkmoon:faire-trophies"
        step.reason = "Check Yebb Neblegear's current offer for your unreserved trophies. " .. step.reason
    end
    local place, seconds = activeVenue(snapshot)
    if not place or place.map ~= snapshot.playerMap then return end
    local point = F.mapPoint(place.map, place.x, place.y)
    local distance = app.Routes.distance(E.value(snapshot, "position"), point)
    if not distance or distance > app.Routes.serviceRange
        or ((seconds < 60 or (availableTime and availableTime < 60)) and distance > app.Routes.arrivalRange) then return end
    step.point, step.worldPin, step.localRange = point, point, app.Routes.serviceRange
    step.travelLabel, step.darkmoonReady = "Find Faire", true
    step.destination = place.name
    step.label = canPay and "Find Gelvas" or "Find Yebb"
    step.evidence = "Current Faire calendar, nearby approach and carried resources"
    return step
end

function Faire.reward(state, snapshot, context, id, alreadyRecorded)
    local pending = context.darkmoonHandIn
    if not pending or pending.rewarded or pending.id ~= id or not snapshot or pending.map ~= snapshot.playerMap
        or pending.build ~= snapshot.build or pending.mode ~= E.value(snapshot, "gameMode") then return end
    pending.rewarded = true
    if not alreadyRecorded then
        state.serial = state.serial + 1
        app.State.record(state, "darkmoon:hand-in:" .. state.serial, "client", app.Journal.entry({
            title = "Darkmoon Faire", item = pending.item, quest = id, label = "Handed in trophies",
        }, read(GetServerTime), snapshot.dailyWindow))
    end
    if state.pinned == pending.key then state.pinned = nil end
end
