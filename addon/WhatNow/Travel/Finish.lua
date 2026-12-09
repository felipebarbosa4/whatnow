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

function Finish.choose(state, snapshot, step, option)
    if option == "auto" then
        state.finish = nil
        return true
    elseif option == "now" then
        local saved = request(state)
        if not saved or Finish.completed(state) then return false end
        saved.anchor = nil
        return true
    end

    local point, mode
    if option == "here" then
        point, mode = E.value(snapshot, "position"), E.value(snapshot, "gameMode")
        if not point or not E.integer(mode) then return false end
    end
    -- A non-actionable cue has no progress that the addon can wait for.
    local anchor = step and step.flightIntent
    if step and step.finish then anchor = nil end
    state.serial = state.serial + 1
    state.finish = {
        kind = option, key = "finish:" .. state.serial, anchor = anchor,
        point = point, build = point and snapshot.build, mode = mode,
        destination = point and (snapshot.zone or "Marked location"),
    }
    return true
end

function Finish.candidate(state, snapshot, home)
    local saved = request(state)
    if not saved or occurred(state, saved.key) then return end
    if saved.anchor and not occurred(state, saved.anchor) then return nil, saved.anchor end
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

function Finish.update(state, snapshot, plan, pending, home)
    if not pending then return end
    local saved, step = request(state), plan.current
    local point, name = target(saved, snapshot, home)
    local note = "Finish at " .. (name or (saved.kind == "bind" and "your bind" or "your marked location"))
        .. " after confirmed goal progress."
    plan.finishNote = note .. " Use /whatnow finish now to return early or /whatnow finish auto to clear the request."
    local distanceToBind = app.Routes.distance(point, bindPoint(snapshot, home))
    local returnsToBind = saved.kind == "bind" or (distanceToBind ~= nil and distanceToBind <= app.Routes.arrivalRange)
    plan.reserveHearth = returnsToBind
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
