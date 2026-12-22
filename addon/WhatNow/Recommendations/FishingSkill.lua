local _, app = ...
local Fishing = {}
app.FishingSkill = Fishing

local E, F, Routes = app.Evidence, app.Forever, app.Routes
local pack = app.Pack.fishingSkill

local function point(stop)
    return F.mapPoint(stop.map, stop.x, stop.y, stop.npc)
end

local function guideStop(step, state, snapshot, stop, action, travel, cast)
    local location = point(stop)
    local distance = Routes.distance(E.value(snapshot, "position"), location)
    if state.prefs.sessionSeconds then
        local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
        local needed = (cast and pack.cast.seconds or 0) + 2
        if not remaining or remaining < needed or not distance or distance > Routes.arrivalRange then
            step.label = "Check play time"
            step.reason = step.reason .. " The current window does not cover a verified approach and this action."
            return
        end
        if cast and E.finite(snapshot.observedAt) then
            step.fishingSkillRecheckAt = snapshot.observedAt + remaining - needed + 1
        end
    end
    step.destination, step.travelLabel = stop.name, travel
    step.label = location and action or "Check destination"
    step.point, step.worldPin = location, location
    if location then step.flightIntent = step.key end
end

local function equippedPole()
    local slot = F.read(GetInventorySlotInfo, "MainHandSlot")
    if not E.integer(slot) or slot == 0 or type(GetInventoryItemID) ~= "function" then return end
    local success, equipped = pcall(GetInventoryItemID, "player", slot)
    if not success then return end
    if type(equipped) == "nil" then return false end
    equipped = F.plain(equipped)
    if not E.integer(equipped) then return end
    local id, _, _, _, _, family, kind = F.read(C_Item and C_Item.GetItemInfoInstant, equipped)
    if id == equipped and E.integer(family) and E.integer(kind) then
        return family == pack.pole.class and kind == pack.pole.subclass
    end
end

local function fishAt(step, state, snapshot, stop, action, travel)
    local pole = equippedPole()
    if pole ~= true then
        step.item, step.itemName = pack.pole.item, "Fishing Pole"
        step.label = pole == false and "Equip fishing pole" or "Check fishing pole"
        step.reason = step.reason .. " Equip a fishing pole in your main hand to fish at " .. stop.name .. "."
        return
    end
    step.reason = step.reason .. " Cast into open water at " .. stop.name
        .. ". The time to a catch or skill point varies."
    guideStop(step, state, snapshot, stop, action, travel, true)
end

function Fishing.trainer(step, state, snapshot)
    local trainer = pack.trainers[E.value(snapshot, "faction")]
    step.label = "Check fishing trainer"
    if trainer then
        step.reason = step.reason .. " Check the available rank and training price with " .. trainer.name .. "."
        guideStop(step, state, snapshot, trainer, "Check fishing trainer", "Find fishing trainer")
    end
end

local function expert(step, state, snapshot, skill)
    local book = pack.expert
    step.item, step.itemName = book.item, book.bookName
    step.reason = step.reason .. " The Expert Fishing book raises your cap to 225."
    step.label = "Check fishing book"
    if skill.rank < book.required then return end
    local count = F.handInStock(snapshot, state.prefs, book.item)
    if count and count > 0 then
        step.label, step.destination = "Read fishing book", book.bookName
        step.bagAction = book.item
    elseif count == 0 and F.itemCount(book.item) == 0 then
        step.reason = step.reason .. " Check the book's current price and stock in Booty Bay."
        guideStop(step, state, snapshot, book, "Check book stock", "Find book seller")
    end
end

local function artisan(step, state, snapshot)
    local quest = pack.artisan.Both
    step.label = "Check Artisan rank"
    step.reason = step.reason .. " Bring Nat Pagle four quest fish to unlock the 300 cap."
    local api = C_QuestLog
    local active = F.read(api and api.IsOnQuest, quest.quest)
    if type(active) ~= "boolean" or F.characterQuestCompletion(quest.quest, active) ~= false then return end
    if not active then
        if F.read(api.IsQuestDisabledForSession, quest.quest) == false then
            guideStop(step, state, snapshot, quest, "Check quest offer", "Find Nat Pagle")
        end
        return
    end
    local log
    for _, row in ipairs(snapshot.quests) do
        if row.id == quest.quest and row.failed == false then log = row break end
    end
    if not log then return end
    local lines, missing, closest, nearest, usable, protected = {}, nil, nil, math.huge, true, false
    local position = E.value(snapshot, "position")
    for _, catch in ipairs(pack.catches) do
        local carried = F.itemCount(catch.item)
        local available = carried and math.max(0, carried - ((state.prefs.materialReserve or {})[catch.item] or 0))
        lines[#lines + 1] = catch.fishName .. "  " .. (carried or "?") .. "/1"
        if available == nil or available < 1 then usable = false end
        if available == 0 and carried > 0 then protected = true end
        if carried == 0 then
            missing = missing or catch
            local distance = Routes.distance(position, point(catch))
            if distance and distance < nearest then closest, nearest = catch, distance end
        end
    end
    step.reason = step.reason .. "\n" .. table.concat(lines, "\n")
    if protected then step.reason = step.reason .. "\nA quest fish is in your material reserve." end
    step.label = "Check quest fish"
    if usable then
        local ready = log.ready == true and log.requiredMoney == 0
        guideStop(step, state, snapshot, quest, ready and "Turn in quest" or "Check quest turn-in", "Find Nat Pagle")
    elseif missing and log.ready == false and log.complete == false then
        local catch = closest or missing
        step.item, step.itemName = catch.item, catch.fishName
        fishAt(step, state, snapshot, catch, "Catch quest fish", "Find fishing spot")
    end
end

function Fishing.guide(step, state, snapshot, skill)
    step.reason = step.reason .. " Current cap " .. skill.cap .. "."
    if skill.modifier and skill.modifier > 0 then
        step.reason = step.reason .. " Current fishing bonus +" .. skill.modifier .. "."
    end
    step.evidence = "Current base Fishing skill, cap and accessible equipment"
    local faction = E.value(snapshot, "faction")
    step.label = "Check fishing skill"
    if faction ~= "Alliance" and faction ~= "Horde" then return end
    if skill.rank == skill.cap then
        if skill.cap == 75 then Fishing.trainer(step, state, snapshot)
        elseif skill.cap == 150 then expert(step, state, snapshot, skill)
        elseif skill.cap == 225 then artisan(step, state, snapshot) end
        return
    end

    local fallback, closest, nearest = nil, nil, math.huge
    local position = E.value(snapshot, "position")
    for _, spot in ipairs(pack.spots) do
        if skill.rank >= spot.required and (spot.faction == "Both" or spot.faction == faction) then
            fallback = fallback or spot
            local distance = Routes.distance(position, point(spot))
            if distance and distance < nearest then closest, nearest = spot, distance end
        end
    end
    if closest or fallback then fishAt(step, state, snapshot, closest or fallback, "Fish for skill", "Find fishing spot") end
end
