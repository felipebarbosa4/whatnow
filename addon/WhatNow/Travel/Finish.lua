local _, app = ...
local Finish = {}
app.Finish = Finish
local E = app.Evidence

local function request(state)
    local saved = state and state.finish
    if type(saved) == "table" and (saved.kind == "bind" or saved.kind == "here")
        and type(saved.key) == "string" and saved.key:match("^finish:%d+$")
        and (saved.anchor == nil or type(saved.anchor) == "string") then return saved end
end

local function occurred(state, key)
    local history = key and state.progress[key]
    return history and history.client == true
end

local function paired(saved)
    return saved and saved.anchor == saved.key .. ":hand-ins" and type(saved.first) == "string"
        and type(saved.second) == "string" and saved.first ~= saved.second
end

function Finish.hasPair(state)
    return paired(request(state))
end

function Finish.waitingHandIn(state, pending)
    local saved = request(state)
    if paired(saved) and pending == saved.first then return saved.second end
end

function Finish.travelCap(state, snapshot)
    local cap, saved = state.prefs.sessionSeconds, request(state)
    if not cap or not paired(saved) then return cap end
    local now, began = snapshot.serverTime, saved.startedAt
    if not E.integer(began) or began == 0 or not E.integer(now) or now < began then return nil, true end
    return math.max(0, cap - (now - began))
end

local function readyHandIn(step)
    return step and step.phase == "turnIn" and step.shareable and step.flightIntent == step.key
        and not step.costs and app.Routes.distance(step.point, step.point) == 0
end

local function rememberHandIn(state, snapshot, step, quests)
    if not step or not step.quest or step.phase ~= "turnIn" or step.flightIntent ~= step.key then return end
    local occurrence = state.accepted[step.quest]
    if not occurrence or occurrence.key ~= step.key or occurrence.weeklyWindow then return end
    for _, quest in ipairs(snapshot.quests) do
        if quest.id == step.quest and quest.ordinaryFrequency and quest.ready == true
            and app.Forever.characterQuestCompletion(quest.id, true) == false then
            quests[step.key] = quest.id
            return
        end
    end
end

local function recoverHandIn(state, quests, key)
    local id = quests[key]
    local occurrence = E.integer(id) and id > 0 and state.accepted[id]
    if occurrence and occurrence.key == key and not occurrence.weeklyWindow and not occurred(state, key)
        and app.Forever.characterQuestCompletion(id, false) == true and app.State.rewardQuest(state, id) then
        state.progress[key].questFlag = true
    end
end

function Finish.completed(state)
    local saved = request(state)
    return saved and occurred(state, saved.key)
end

local function bindPoint(snapshot, home)
    if home and home.bind == E.value(snapshot, "bind") then return home.point end
end

local function target(saved, snapshot, home)
    if saved.kind == "bind" then
        local point = bindPoint(snapshot, home)
        if point then return point, home.bind end
    elseif saved.build == snapshot.build and E.integer(saved.mode) and saved.mode == E.value(snapshot, "gameMode") then
        local point = saved.point
        if type(point) == "table" and app.Routes.distance(point, point) == 0 then
            return point, type(saved.destination) == "string" and saved.destination or "Marked location"
        end
    end
end

function Finish.choose(state, snapshot, step, option, nextStep)
    if option == "auto" then
        state.finish = nil
        return true
    elseif option == "now" then
        local saved = request(state)
        if not saved or Finish.completed(state) then return false end
        saved.anchor, saved.handInHistory = nil, nil
        return true
    end

    local point, mode
    local pair = option == "bind next"
    if pair and (not readyHandIn(step) or not readyHandIn(nextStep) or step.key == nextStep.key
        or E.value(snapshot, "groupSize") ~= 0) then return false end
    if option == "here" then
        point, mode = E.value(snapshot, "position"), E.value(snapshot, "gameMode")
        if not point or not E.integer(mode) then return false end
    end
    -- A non-actionable cue has no progress that the addon can wait for.
    local anchor = step and step.flightIntent
    if step and step.finish then anchor = nil end
    state.serial = state.serial + 1
    local saved = {
        kind = pair and "bind" or option, key = "finish:" .. state.serial, anchor = anchor,
        point = point, build = point and snapshot.build, mode = mode,
        destination = point and (snapshot.zone or "Marked location"),
    }
    if pair then
        saved.anchor, saved.first, saved.second = saved.key .. ":hand-ins", step.key, nextStep.key
        saved.startedAt = snapshot.serverTime
        local flight = state.flight
        if flight and flight.intent == saved.first then flight.intent = saved.anchor end
    end
    local gameMode = E.value(snapshot, "gameMode")
    if E.integer(gameMode) and E.integer(snapshot.build) then
        local quests = {}
        rememberHandIn(state, snapshot, step, quests)
        if pair then rememberHandIn(state, snapshot, nextStep, quests) end
        if next(quests) then saved.handInHistory = { build = snapshot.build, mode = gameMode, quests = quests } end
    end
    state.finish = saved
    return true
end

function Finish.candidate(state, snapshot, home)
    local saved = request(state)
    if not saved or occurred(state, saved.key) then return end
    local history = saved.handInHistory
    if saved.anchor and snapshot.compatible and type(history) == "table" and type(history.quests) == "table"
        and history.build == snapshot.build and E.integer(history.mode) and history.mode == E.value(snapshot, "gameMode")
        and E.value(snapshot, "unsafe") == false then
        if paired(saved) then
            recoverHandIn(state, history.quests, saved.first)
            recoverHandIn(state, history.quests, saved.second)
        else
            recoverHandIn(state, history.quests, saved.anchor)
        end
    end
    if paired(saved) then
        if not occurred(state, saved.first) then return nil, saved.first end
        if not occurred(state, saved.second) then return nil, saved.second end
        if not occurred(state, saved.anchor) then app.State.record(state, saved.anchor, "client") end
    elseif saved.anchor and not occurred(state, saved.anchor) then
        return nil, saved.anchor
    end
    local point, destination = target(saved, snapshot, home)
    local label, reason
    if point then
        label, reason = "Return to hub", "Travel to your chosen finish. A readable position confirms when you reach it."
    elseif saved.kind == "bind" then
        label, reason = "Check bind", "Confirm your current bind location. Use /whatnow bind while standing at that location."
    else
        label, reason = "Check finish", "Your marked location is unavailable here. Choose a finish in this game mode."
    end
    return {
        key = saved.key, finish = true, priority = 0, label = label, reason = reason,
        point = point, destination = destination, flightIntent = not state.flight and saved.key or nil,
    }
end

function Finish.update(state, snapshot, plan, pending, home, candidates)
    if not pending then return end
    local saved, step = request(state), plan.current
    local point, name = target(saved, snapshot, home)
    local note = "Finish at " .. (name or (saved.kind == "bind" and "your bind" or "your marked location"))
        .. " after confirmed goal progress."
    plan.finishNote = note .. " Use /whatnow finish now to return early or /whatnow finish auto to clear the request."
    local distanceToBind = app.Routes.distance(point, bindPoint(snapshot, home))
    local returnsToBind = saved.kind == "bind" or (distanceToBind ~= nil and distanceToBind <= app.Routes.arrivalRange)
    plan.reserveHearth = returnsToBind
    if paired(saved) then
        plan.budgetIntent = saved.anchor
        if not step or step.key ~= pending then return end
        plan.finishTravelPending = true
        if not readyHandIn(step) or not point or E.value(snapshot, "groupSize") ~= 0 then return end
        if pending == saved.first then
            for _, nextStep in ipairs(candidates) do
                local receipt = state.progress[nextStep.key]
                if nextStep.key == saved.second and readyHandIn(nextStep) and not state.later[nextStep.key]
                    and not (receipt and (receipt.client or receipt.manual)) then
                    plan.next, plan.queue[2] = nextStep, nextStep
                    plan.itinerary = { second = nextStep.point, finish = point }
                    return
                end
            end
            return
        end
        plan.itinerary = { finish = point }
        if app.Routes.distance(step.point, point) then
            -- The ordinary finish model still handles an on-map or already reached return.
            plan.itinerary = nil
        else
            return
        end
    end
    if not step or step.flightIntent ~= pending then return end
    -- Only a single, ready quest occurrence establishes the final action point.
    local origin = step.key == pending and step.phase == "turnIn" and step.point
    local distance = app.Routes.distance(origin, point)
    plan.finishTravelPending = true
    plan.reserveHearth = returnsToBind and (not distance or distance > app.Routes.arrivalRange)
    if distance and distance <= app.Routes.arrivalRange then
        plan.returnSeconds = 0
        plan.finishNote = note .. " The confirmed hand-in is already near your chosen finish."
        return
    end

    local hearth = E.value(snapshot, "hearth")
    if origin and point and origin.map ~= point.map and returnsToBind and not state.prefs.saveHearth
        and hearth and hearth.usable == true and E.finite(hearth.remaining)
        and (hearth.ready or hearth.recheckAt) then
        local estimate = app.Timing.hearthEstimate(state, snapshot, home, origin.map)
        if estimate and estimate.count >= 2 then
            local wait = math.ceil(hearth.remaining)
            plan.returnSeconds, plan.returnReadyIn = estimate.maximum, wait
            plan.returnRecheckAt = hearth.recheckAt
            plan.finishNote = note .. " Allow " .. estimate.maximum
                .. " seconds for the measured return itself. The game rechecks the item at departure."
            if wait > 0 then
                plan.finishNote = plan.finishNote .. " Your current cooldown has " .. wait
                    .. " seconds left. Time spent traveling can overlap that wait."
            end
            plan.finishNote = plan.finishNote .. " Time to finish the activity is unknown."
            return
        end
    end
    plan.finishNote = plan.finishNote .. " Travel time through your finish is unknown."
end

function Finish.arrive(state, snapshot, step)
    if not step or not step.finish then return false end
    local distance = app.Routes.distance(E.value(snapshot, "position"), step.point)
    if not distance or distance > app.Routes.arrivalRange then return false end
    app.State.record(state, step.key, "client")
    return true
end
