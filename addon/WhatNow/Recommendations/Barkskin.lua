local _, app = ...
local Barkskin = {}
app.Barkskin = Barkskin
local E, data = app.Evidence, app.Pack.barkskin
local intro, followUp, exchange = data.intro, data.followUp, data.exchange
local giver, beads, bag = data.giver, data.beads, data.bag
local bagKey, beadKey = "barkskin:satchel", "barkskin:beads"
Barkskin.quests = { [intro.id] = true, [followUp.id] = true, [exchange.id] = true }

local function completed(state, id, client)
    local saved = state.accepted[id]
    local receipt = saved and saved.rewarded and state.progress[saved.key]
    if receipt and receipt.client then return true end
    return client
end

function Barkskin.observe(state, snapshot, context)
    local seen = snapshot.barkskin
    local trade = seen and seen.exchange
    local direct = trade and trade.active == false and trade.readyLink
        and completed(state, intro.id, seen.introComplete) == true
    if direct and not context.barkskinHandIn then app.State.accept(state, exchange.id) end
    context.barkskinHandIn = direct and true or nil
end

local function activeQuest(state, snapshot, id)
    local saved = state.accepted[id]
    if not saved or saved.removed or saved.rewarded then return end
    local found
    for _, quest in ipairs(snapshot.quests or {}) do
        if quest.id == id then
            if found or quest.failed ~= false or quest.task ~= false then return end
            found = quest
        end
    end
    return found, saved.key
end

local function stopAt(state, snapshot, step, place, travel)
    local point = app.Forever.mapPoint(place.map, place.x, place.y, place.id)
    local distance = app.Routes.distance(E.value(snapshot, "position"), point)
    if not distance then return end
    if state.prefs.sessionSeconds and distance > app.Quests.pickupRange then return end
    step.destination, step.point, step.worldPin, step.travelLabel = place.name, point, point, travel
    return step
end

local function stepFor(key, focus, target, benefit)
    local item = target.item and target or (focus == "gear" and bag or nil)
    return {
        key = key, goal = focus, content = "pve", title = target.name,
        item = item and item.item, itemName = item and item.name, itemTexture = item and item.icon,
        priority = 1.5, fallback = true, phase = "verify", reason = benefit,
        evidence = "Current character and reviewed Forever Barkskin route",
    }
end

local function currentOffer(state, snapshot, branch, focus, offer, ready, benefit)
    local step = stepFor("barkskin:offer:" .. branch.id, focus, branch, benefit)
    step.quest, step.destination = branch.id, giver.name
    local slots = E.value(snapshot, "questSlots")
    if not (E.integer(slots) and slots > 0) then
        if offer then step.label = "Check quest space" return step end
    elseif offer then
        step.label = ready and "Accept quest" or "Review quest offer"
        if ready then step.phase, step.costs = "pickup", { questSlots = 1 } end
        return step
    elseif not snapshot.questDialogue and branch == intro then
        step.label = "Check quest giver"
        return stopAt(state, snapshot, step, giver, "Find Brerufa")
    end
end

local function followQuest(state, snapshot, branch, focus, benefit)
    local quest, key = activeQuest(state, snapshot, branch.id)
    if not quest then return end
    local step = stepFor(key, focus, branch, benefit)
    step.quest, step.priority, step.fallback = branch.id, 4, nil
    if quest.ready == true and quest.requiredMoney == 0 then
        step.phase, step.label = "turnIn", "Turn in quest"
        return stopAt(state, snapshot, step, branch.turnIn or giver, branch.turnIn and "Find Osi Mistpaw" or "Return to Brerufa")
    elseif quest.ready == false and branch == intro then
        step.phase, step.label = "objectives", "Defeat Den Guardians"
        return stopAt(state, snapshot, step, intro.objective, "Find Deadwood Den")
    end
    step.label, step.destination = "Check quest progress", branch.name
    return step
end

local function satchelOffer(context)
    local F = app.Forever
    local frame = F.plain(MerchantFrame)
    if not context.merchant or F.creatureID("npc") ~= bag.vendor.id
        or F.read(F.field(frame, "IsVisible", "function"), frame) ~= true then return end
    local count = F.read(GetMerchantNumItems)
    local match
    if not E.integer(count) or count > 100 then return false end
    for index = 1, count do
        local link = F.read(GetMerchantItemLink, index)
        local _, id = app.Gear.itemReference(link)
        if id == bag.item then
            if match then return false end
            local row = F.read(C_MerchantFrame and C_MerchantFrame.GetItemInfo, index)
            local stock = F.field(row, "numAvailable", "number")
            local kind, item, amount = F.merchantCostTerm(index, 1)
            if kind ~= "Item" or item ~= beads.item or amount ~= bag.price or F.read(GetMerchantItemCostInfo, index) ~= 1
                or F.field(row, "price", "number") ~= 0 or F.field(row, "stackCount", "number") ~= 1
                or F.field(row, "hasExtendedCost", "boolean") ~= true or F.field(row, "isUsable", "boolean") ~= true
                or F.field(row, "isPurchasable", "boolean") ~= true or F.read(CanAffordMerchantItem, index) ~= true
                or not (stock == -1 or (E.integer(stock) and stock > 0)) or F.read(GetMerchantItemLink, index) ~= link then
                return false
            end
            match = link
        end
    end
    return match or false
end

local function buyBag(state, snapshot, context, stock, resource, benefit)
    local step = stepFor(bagKey, "gear", bag, benefit)
    if not E.integer(stock) then
        step.label, step.destination = "Check carried beads", bag.name
        return step
    end
    if stock < bag.price then
        step.label, step.item, step.itemName, step.itemTexture = "Collect more beads", beads.item, beads.name, beads.icon
        step.reason = "Collect " .. (bag.price - stock) .. " more unreserved beads. " .. benefit
        return stopAt(state, snapshot, step, beads.objective, "Find Deadwood Den")
    end
    local offer = satchelOffer(context)
    if offer ~= nil then
        step.destination = bag.vendor.name
        if not offer then
            step.label = "Check satchel offer"
        elseif not app.Character.hasGeneralBagSpace() then
            step.label = "Check bag space"
        else
            step.label, step.itemLink, step.costs = "Buy Barkskin Satchel", offer, { [resource] = bag.price }
            step.priority = 6
        end
        return step
    end
    step.label = "Check satchel offer"
    return stopAt(state, snapshot, step, bag.vendor, "Find Dala Fairmaw")
end

local function exchangeBeads(state, snapshot, seen, focus, stock, resource, benefit)
    local offer = seen.exchange
    if not offer or offer.active == nil then return end
    local quest, key = activeQuest(state, snapshot, exchange.id)
    if offer.active == true and not quest then return end
    if offer.active == false and not offer.offer and not offer.progress and snapshot.questDialogue then return end
    local step = stepFor(key or beadKey, focus, beads, benefit)
    step.title, step.quest = exchange.name, exchange.id
    if state.pinned == beadKey and key then state.pinned = key end
    local kept = focus == "gear" and bag.price or 0
    if kept > 0 then step.reason = "Keep " .. kept .. " unreserved beads for the satchel. " .. benefit end
    if not E.integer(stock) then
        step.label, step.destination = "Check carried beads", giver.name
        return step
    end
    local missing = kept + beads.quantity - stock
    if missing > 0 then
        step.label = "Collect more beads"
        step.reason = "Collect " .. missing .. " more before this exchange. " .. step.reason
        return stopAt(state, snapshot, step, beads.objective, "Find Deadwood Den")
    end
    step.reason = "Each exchange uses " .. beads.quantity .. " beads for " .. exchange.baseReputation
        .. " base reputation. " .. step.reason
    if offer.readyLink or (quest and quest.ready == true and quest.requiredMoney == 0 and not offer.progress) then
        step.label, step.phase = "Turn in beads", "turnIn"
        step.itemLink, step.costs, step.priority = offer.readyLink, { [resource] = beads.quantity }, 4
    else
        step.label = "Check bead exchange"
    end
    if offer.progress or offer.offer then step.destination = giver.name return step end
    return stopAt(state, snapshot, step, giver, "Find Brerufa")
end

function Barkskin.candidate(state, snapshot, context)
    local seen, prefs = snapshot.barkskin, state.prefs
    if not seen or not seen.rank or not E.value(snapshot, "position") then return end
    local F = app.Forever
    local focus = prefs.goal
    local smallest = snapshot.smallestBag
    local upgrade
    if not focus or focus == "gear" then
        if prefs.compareItem or app.Gear.lootGoal(state) then return end
        local worn = F.read(C_Item and C_Item.IsEquippedItem, bag.item)
        local total = F.itemCount(bag.item, true)
        if (worn == true or (total and total > 0)) and state.current == bagKey then
            app.State.record(state, bagKey .. ":owned", "client",
                app.Journal.entry({ title = bag.name, item = bag.item, label = "Bag acquired" }, snapshot.serverTime, snapshot.dailyWindow))
        end
        upgrade = E.integer(smallest) and smallest < bag.slots and worn == false and total == 0
        if upgrade then focus = "gear" end
    end
    if not focus and seen.rank < 8 then focus = "reputation" end
    local benefit
    if focus == "gear" and upgrade then
        benefit = smallest == 0 and "The Barkskin Satchel fills an empty bag slot with 18 spaces."
            or ("The 18-slot Barkskin Satchel improves your " .. smallest .. "-slot bag.")
        benefit = benefit .. " It needs Honored with Barkskin Burrow."
    elseif (focus == "reputation" or focus == "quests") and seen.rank < 8 then
        benefit = "Build reputation with Barkskin Burrow."
    else
        return
    end
    if seen.remaining then benefit = benefit .. " Next standing in " .. seen.remaining .. " reputation." end
    local stock, resource = F.handInStock(snapshot, prefs, beads.item)
    if focus == "gear" and seen.rank >= bag.rank then return buyBag(state, snapshot, context, stock, resource, benefit) end
    local progress = followQuest(state, snapshot, intro, focus, benefit)
        or followQuest(state, snapshot, followUp, focus, benefit)
    if progress then return progress end
    local complete = completed(state, intro.id, seen.introComplete)
    if complete == false and seen.intro and seen.intro.active == false then
        return currentOffer(state, snapshot, intro, focus, seen.intro.offer, seen.acceptReady, benefit)
    elseif complete == true then
        if seen.followUp and seen.followUp.active == false and seen.followUp.offer
            and completed(state, followUp.id, seen.followUpComplete) == false then
            return currentOffer(state, snapshot, followUp, focus, true, seen.acceptReady, benefit)
        end
        return exchangeBeads(state, snapshot, seen, focus, stock, resource, benefit)
    end
end
