local _, app = ...
local Blasted = {}
app.Blasted = Blasted

local E, data = app.Evidence, app.Pack.blastedBuffs
local defaults = {
    DRUID = "stamina", HUNTER = "agility", MAGE = "intellect", PALADIN = "stamina", PRIEST = "intellect",
    ROGUE = "agility", SHAMAN = "stamina", WARLOCK = "intellect", WARRIOR = "strength",
}
local parts, items = {}, {}
Blasted.quests = {}
for _, part in ipairs(data.parts) do parts[part.id] = part end
for _, option in pairs(data.options) do
    Blasted.quests[option.first], Blasted.quests[option.repeatQuest] = option, option
    items[option.item] = option
end

function Blasted.profile(prefs, class, choice)
    if prefs.content == "pvp" or not defaults[class] or (not choice and prefs.goal and prefs.goal ~= "quests") then return end
    local selected = data.options[choice]
    if selected then return selected, "You selected this attribute." end
    if prefs.role == "tank" then return data.options.stamina, "Your selected Tank role favors Stamina here." end
    if prefs.role == "healer" then return data.options.intellect, "Your selected Healer role favors Intellect here." end
    return data.options[defaults[class]], "This is the default for your class. Choose a different attribute in Goals."
end

function Blasted.select(state, choice)
    if choice == "clear" then
        state.blastedBuff, state.blastedIntent = nil, nil
        if state.pinned == "prepare:blasted" then state.pinned = nil end
        return true
    end
    if choice ~= "auto" and not data.options[choice] then return false end
    if state.blastedBuff ~= choice or not state.blastedIntent then
        state.serial = state.serial + 1
        state.blastedIntent = "prepare:blasted:" .. state.serial
    end
    state.blastedBuff = choice
    state.later["prepare:blasted"] = nil
    return true
end

function Blasted.observe(state, snapshot, context)
    local seen = snapshot.blastedBuff
    local progress = seen and seen.progress
    local direct = progress and progress.ready and progress.id == seen.profile.repeatQuest
        and not seen.accepted[progress.id]
    if direct and context.blastedHandIn ~= progress.id then app.State.accept(state, progress.id) end
    context.blastedHandIn = direct and progress.id or nil

    local pending = state.blastedPending
    local option = type(pending) == "table" and items[pending.item]
    if option and type(pending.key) == "string" and snapshot.compatible and E.value(snapshot, "unsafe") == false then
        local count = app.Forever.itemCount(option.item)
        if count and count > 0 then
            local title = { title = option.name, item = option.item, label = "Prepared raid buff" }
            local entry = app.Journal.entry(title, app.Forever.read(GetServerTime), snapshot.dailyWindow)
            app.State.record(state, "blasted:reward:" .. pending.key, "client", entry)
            if pending.intent and state.flight and state.flight.intent == pending.intent then
                app.State.record(state, pending.intent, "client")
            end
            state.blastedPending = nil
        end
    end
    if state.blastedBuff and seen and seen.carried and seen.carried > 0 then Blasted.select(state, "clear") end
end

function Blasted.track(state, step)
    if not step or not step.blastedReward or step.phase ~= "turnIn" then return end
    local occurrence = state.accepted[step.quest]
    if occurrence and not occurrence.rewarded and not occurrence.removed then
        state.blastedPending = { key = occurrence.key, item = step.blastedReward, intent = step.flightIntent }
    end
end

local function afterIntro(state, seen)
    local intro = state.accepted[seen.profile.first]
    local receipt = intro and intro.rewarded and state.progress[intro.key]
    return seen.firstComplete == true or (receipt and receipt.client)
end

local function place(step, stop, label, travel, interacting)
    step.point = app.Forever.mapPoint(stop.map, stop.x, stop.y, stop.id)
    step.worldPin, step.destination = step.point, stop.name
    step.label, step.travelLabel, step.interacting = label, travel, interacting
    return step
end

local function status(step, label, reason)
    step.label, step.reason = label, reason .. " " .. step.reason
    return step
end

local function ingredients(state, snapshot, profile, position)
    local requirements, missing, nearest = {}, nil, math.huge
    for _, term in ipairs(profile.requires) do
        local count, resource = app.Forever.handInStock(snapshot, state.prefs, term.id)
        if not E.integer(count) then return end
        requirements[resource] = term.quantity
        if count < term.quantity then
            local part = parts[term.id]
            local stop = part.point
            local point = app.Forever.mapPoint(stop.map, stop.x, stop.y)
            local distance = app.Routes.distance(position, point) or math.huge
            if not missing or distance < nearest then
                missing, nearest = { part = part, quantity = term.quantity, available = count }, distance
            end
        end
    end
    return requirements, missing
end

function Blasted.candidate(state, snapshot)
    local seen, position = snapshot.blastedBuff, E.value(snapshot, "position")
    if not seen or not position then return end
    local explicit = state.blastedBuff ~= nil
    local option, giver = seen.profile, seen.giver
    local step = {
        key = explicit and "prepare:blasted" or ("prepare:blasted:" .. option.item), goal = state.prefs.goal or "quests",
        content = "pve", priority = 2, fallback = true, phase = "verify", title = option.name,
        item = option.item, itemName = option.name, itemTexture = option.icon, destination = giver.name,
        evidence = "Forever quest requirements and current carried stock", blastedFocus = explicit, blasted = true,
        flightIntent = explicit and state.blastedIntent or nil,
        reason = option.name .. " grants +" .. option.amount .. " " .. option.stat .. ". " .. seen.reason,
    }
    if not E.integer(seen.owned) then
        return explicit and status(step, "Check carried buff", "Check your bags and bank for the unique consumable.") or nil
    elseif seen.owned > 0 then
        return explicit and status(step, "Retrieve stored buff", "You have this unique consumable in storage.") or nil
    end
    if not explicit and (not seen.auraKnown or seen.activeBuff) then return end
    local repeatExchange = seen.quests[option.repeatQuest]
    local firstActive = seen.accepted[option.first]
    local repeatActive = seen.accepted[option.repeatQuest]
    if firstActive and repeatActive then return end
    local useRepeat = not firstActive and (repeatActive or afterIntro(state, seen) or (repeatExchange and repeatExchange.offer))
    local id = useRepeat and option.repeatQuest or option.first
    local exchange, accepted = seen.quests[id], seen.accepted[id]
    local progress = seen.progress and seen.progress.id == id and seen.progress or nil
    if not explicit and not (accepted or progress or (exchange and exchange.offer)) then return end
    step.quest = id
    local goalPoint = app.Forever.mapPoint(giver.map, giver.x, giver.y, giver.id)
    local distance = app.Routes.distance(position, goalPoint) or math.huge
    local limited = state.prefs.sessionSeconds ~= nil
    if (limited or not explicit) and distance > app.Routes.arrivalRange and not (not limited and accepted) then
        return explicit and status(step, "Check play time", "The trip to the Bloodmage has no measured duration.") or nil
    end

    local costs, missing = ingredients(state, snapshot, option, position)
    if not costs then return explicit and status(step, "Check carried parts", "Your available parts could not be confirmed.") or nil end
    if limited and missing then
        return explicit and status(step, "Check play time", "Gathering the missing parts has no measured duration.") or nil
    end
    if progress or (accepted and accepted.ready == true) then
        if missing then
            step.item, step.itemName, step.itemTexture = missing.part.id, missing.part.name, missing.part.icon
            return status(step, "Check part reserves", "This exchange needs more " .. missing.part.name .. " beyond your reserve.")
        end
        if seen.bagRoom ~= true then
            return status(step, "Check bag space", "Keep a slot in a normal bag for the reward.")
        end
        if progress and progress.ready then
            step.phase, step.costs, step.blastedReward, step.blastedReady = "turnIn", costs, option.item, true
            step.priority, step.fallback = 4, nil
            return place(step, giver, "Trade for buff", "Return for buff", true)
        end
        return place(step, giver, "Check buff exchange", "Return for buff", progress ~= nil)
    end
    if accepted and missing and accepted.ready == false and accepted.complete == false then
        local part = missing.part
        step.item, step.itemName, step.itemTexture = part.id, part.name, part.icon
        step.phase, step.priority, step.fallback = "objectives", 3, nil
        step.reason = missing.available .. "/" .. missing.quantity .. " unreserved " .. part.name .. ". " .. step.reason
        return place(step, part.point, part.label, part.label)
    end
    if exchange and exchange.offer then
        local slots = E.value(snapshot, "questSlots")
        if not E.integer(slots) or slots < 1 then return status(step, "Check quest space", "The exchange needs a free quest log slot.") end
        if not explicit and (missing or seen.bagRoom ~= true) then return end
        if exchange.acceptReady then
            step.phase, step.costs, step.blastedReady = "pickup", { questSlots = 1 }, true
        end
        return place(step, giver, exchange.acceptReady and "Accept buff quest" or "Review buff offer", "Find Bloodmage", true)
    end
    if explicit or accepted then return place(step, giver, "Check buff quest", "Find Bloodmage") end
end
