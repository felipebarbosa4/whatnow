local _, app = ...
local Hyjal = {}
app.Hyjal = Hyjal

local E, data = app.Evidence, app.Pack.hyjalAccess
local tripKey = "travel:hyjal"
Hyjal.quests = { [data.firstQuest] = true, [data.repeatQuest] = true }
local road = { data.road, data.mouth }
for _, stop in ipairs(data.passage) do road[#road + 1] = stop end

function Hyjal.enabled(state)
    return state and (state.hyjalAccess == true or (state.prefs.goal == "seedpod" and state.prefs.content ~= "pvp")
        or (state.prefs.goal == "tierpattern" and state.prefs.content ~= "pvp")
        or (state.hyjalAccess ~= false
        and state.prefs.content ~= "pvp" and state.prefs.goal == "raids" and state.prefs.raid == "hyjal"))
end

function Hyjal.select(state, enabled)
    state.hyjalAccess = enabled
    state.later[tripKey] = nil
    if not enabled then
        state.hyjalCheckpoint = nil
        if state.pinned == tripKey then state.pinned = nil end
    end
end

local function point(stop)
    return app.Forever.mapPoint(stop.map, stop.x, stop.y, stop.id)
end

local function near(position, stop)
    return (app.Routes.distance(position, point(stop)) or math.huge) <= app.Routes.arrivalRange
end

local function at(step, stop, travel)
    step.point, step.destination, step.travelLabel = point(stop), stop.name, travel
    step.worldPin = step.point
    return step
end

local function item(step, target)
    step.item, step.itemName, step.icon = target.item, target.name, target.icon
end

function Hyjal.observe(state, snapshot, context)
    local seen = snapshot.hyjalAccess
    local position = E.value(snapshot, "position")
    if not seen or not position then return end
    if position.map == data.arrival.map then
        if state.hyjalAccess == true or state.hyjalCheckpoint then
            local entry = app.Journal.entry({ title = "Mount Hyjal", label = "Reached Mount Hyjal" }, snapshot.serverTime)
            app.State.record(state, tripKey .. ":arrival", "client", entry)
        end
        if state.hyjalAccess == true then state.hyjalAccess = nil end
        state.hyjalCheckpoint = nil
        if state.pinned == tripKey then state.pinned = nil end
    elseif position.map ~= data.giver.map then
        state.hyjalCheckpoint = nil
    end
    local progress = seen.progress
    local direct = progress and progress.ready and progress.id == data.repeatQuest and seen.firstComplete == true
    if direct and context.hyjalHandIn ~= progress.id then app.State.accept(state, progress.id) end
    context.hyjalHandIn = direct and progress.id or nil
end

local function preparation(step, state, snapshot, seen)
    at(step, data.giver, "Find Evie")
    step.title, step.label = data.questName, "Check potion quest"
    step.reason = "Check Shroud of the Winter Wilds with Evie Whirlbrew in Everlook. Its potion reduces detection in Winterspring."
    local first = state.accepted[data.firstQuest]
    local completed = seen.firstComplete == true or (first and first.rewarded and state.progress[first.key]
        and state.progress[first.key].client)
    local id = completed and data.repeatQuest or data.firstQuest
    local exchange = seen.quests[id]
    if not exchange then return step end
    step.interacting = exchange.offer or exchange.progress
    step.quest = id
    local progress = seen.progress and seen.progress.id == id and seen.progress or nil
    local accepted = seen.accepted[id]
    if accepted or progress then
        local costs, missing = {}, nil
        for _, material in ipairs(data.materials) do
            local available, resource = app.Forever.handInStock(snapshot, state.prefs, material.item)
            if available == nil then
                step.label, step.reason = "Check carried materials", "Your accessible quest materials could not be confirmed."
                return step
            end
            if available < material.quantity and not missing then missing = material end
            costs[resource] = material.quantity
        end
        if progress and progress.ready and not missing then
            step.label, step.phase, step.costs = "Turn in materials", "turnIn", costs
            step.reason = "Evie's open hand-in requests five furs and five feathers. Your available stock covers both after reserves."
        elseif progress or (accepted.ready == true or accepted.complete == true) then
            step.label, step.reason = "Check potion hand-in", "Ask Evie to confirm the hand-in. The current requirements and unreserved stock must match."
            if missing then
                item(step, missing)
                step.reason = "Evie needs five furs and five feathers beyond your material reserve."
            end
        elseif missing and accepted.ready == false and accepted.complete == false then
            item(step, missing)
            step.label, step.phase = missing.action, "objectives"
            step.reason = "Gather " .. missing.name .. " in this area for Evie. The quest needs five after your material reserve."
            at(step, missing.point, missing.action)
        end
    elseif exchange.offer then
        local slots = E.value(snapshot, "questSlots")
        step.label = "Review potion quest"
        if not E.integer(slots) or slots == 0 then
            step.label = "Check quest space"
        elseif exchange.acceptReady then
            step.label, step.phase, step.costs = "Accept potion quest", "pickup", { questSlots = 1 }
        end
        step.reason = "Evie's current offer rewards Winterspring shrouding. Follow the game quest for the five furs and five feathers."
    end
    return step
end

local function groundRoute(step, state, snapshot, seen, position)
    local checkpoint = E.integer(state.hyjalCheckpoint) and state.hyjalCheckpoint or 0
    if checkpoint < 0 or checkpoint > #road or near(position, data.giver) then checkpoint = 0 end
    -- Rejoin only at a physically observed checkpoint, including after reload.
    for index, stop in ipairs(road) do
        if near(position, stop) then checkpoint = index end
    end
    if checkpoint < 2 and not seen.shroudedUntil and not (seen.potionCount and seen.potionCount > 0) then
        return preparation(step, state, snapshot, seen)
    end
    state.hyjalCheckpoint = checkpoint > 0 and checkpoint or nil
    if checkpoint >= 2 and not seen.shroudedUntil then
        item(step, data.potion)
        step.label, step.destination = "Check shrouding", "Darkwhisper Gorge"
        step.reason = "Pause here. The game has yet to confirm active Winterspring Shrouding for the passage."
        if seen.auraReadable and seen.potionCount and seen.potionCount > 0 and seen.potionReady then
            step.label = "Use shrouding potion"
            step.reason = "Use the carried potion here. Follow the passage when the game reports the shrouding effect."
        end
        step.travelRecheckAt = seen.potionRecheckAt
        return step
    end
    local stop = road[checkpoint + 1]
    if not stop then
        step.label, step.destination = "Follow Hyjal tunnel", data.arrival.name
        step.reason = "Continue through the tunnel. The trip completes when the game reports outdoor Mount Hyjal."
    elseif checkpoint < 2 then
        step.label = checkpoint == 0 and "Follow Frostmaul road" or "Reach Darkwhisper Gorge"
        step.reason = "Follow the road south of Everlook through Frostmaul. Prepare the potion at the mouth of Darkwhisper Gorge."
        at(step, stop, step.label)
    else
        step.label = "Follow gorge passage"
        step.reason = "Use the passage to " .. stop.name .. ". Your shrouding is active. Keep to the passage and give enemies room."
        if stop == data.passage[3] then step.reason = step.reason .. " Keep to the northwestern passage past the fel pool." end
        at(step, stop, step.label)
    end
    step.travelRecheckAt = seen.shroudedUntil
    return step
end

function Hyjal.candidate(state, snapshot, home)
    local seen, position = snapshot.hyjalAccess, E.value(snapshot, "position")
    if not Hyjal.enabled(state) or not seen or not position or position.map == data.arrival.map then return end
    local seedTrip = app.TierSets.seedTravelReady(state, snapshot)
    local seedGoal = state.prefs.goal == "seedpod"
    local patternGoal = state.prefs.goal == "tierpattern"
    local patternTrip = patternGoal and app.TierSets.patternTravelReady(snapshot)
    if (seedGoal and not seedTrip) or (patternGoal and not patternTrip) then return end
    local explicit = seedTrip or patternTrip or state.hyjalAccess == true
    local group = E.value(snapshot, "groupSize")
    if not explicit and (snapshot.inRaid ~= true or not E.integer(group) or group < 2
        or group > app.Pack.raidRelease.raids.hyjal.size or not snapshot.raidSave or snapshot.raidSave.active) then return end
    local step = {
        key = tripKey, title = "Reach Mount Hyjal", goal = state.prefs.goal or "unlocks", content = "pve",
        priority = 6, phase = "travel", label = "Reach Mount Hyjal", destination = data.arrival.name,
        reason = "Reach outdoor Mount Hyjal. Your current goal resumes after the game confirms arrival.",
        evidence = "Observed travel options and reviewed Forever approach", flightIntent = tripKey,
        hyjalTravel = true, explicitHyjal = explicit, point = point(data.arrival),
        raidRecheckAt = not explicit and snapshot.raidSaveRecheckAt or nil,
    }
    if patternTrip then
        local craft = snapshot.tierPattern.target.piece.crafted
        step.item, step.itemName = craft.pattern, craft.patternName
        step.shopping = "Check " .. craft.patternName .. " with Aisarra Nightmeadow."
    end
    if position.map ~= data.giver.map then return step end
    if app.Routes.canReachHyjal(state, snapshot, step, home) then return step end
    local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
    if state.prefs.sessionSeconds and not (state.hyjalCheckpoint and remaining and remaining > 0) then
        step.point, step.label, step.destination = nil, "Check play time", "Darkwhisper Gorge"
        step.reason = "The ground trip through Darkwhisper Gorge has no measured duration. Review your play window before starting it."
        return step
    end
    step.point = nil
    return groundRoute(step, state, snapshot, seen, position)
end
