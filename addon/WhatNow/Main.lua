local addon, app = ...
local state, view, snapshot, plan
local revision, scheduled, inWorld = 0, false, false
local context = {}
local observedSelection, home, bindEvent = false, nil, false
local refresh

local function line(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("WhatNow: " .. message) end
end

local function dispatch(command, arg, extra)
    if not view or not plan then return end
    local step = plan.current
    if command == "details" then
        view.toggle("details")
    elseif command == "settings" then
        view.toggle(view.mode == "settings" and "details" or "settings")
    elseif command == "diagnose" then
        line("build=" .. tostring(snapshot.build or "outside coverage")
            .. " | pack=" .. app.Pack.revision
            .. " | quest coverage=" .. (snapshot.questCoverage or "unknown")
            .. " | position=" .. (app.Evidence.value(snapshot, "position") and "readable" or "unknown")
            .. " | cash=" .. (app.Evidence.value(snapshot, "cash") and "readable" or "unknown")
            .. " | bind name=" .. (app.Evidence.value(snapshot, "bind") and "readable" or "unknown")
            .. " | hearth=" .. (app.Evidence.value(snapshot, "hearth") and "readable" or "unknown")
            .. " | taxi=" .. (snapshot.taxi and "open flight map" or "unknown"))
    elseif state then
        if command == "pause" then
            state.prefs.paused = not state.prefs.paused
        elseif command == "later" and step then
            state.later[step.key] = true
            if state.pinned == step.key then state.pinned = nil end
        elseif command == "restore" then
            state.later = {}
        elseif command == "pin" and step then
            if state.pinned == step.key then state.pinned = nil else state.pinned = step.key end
        elseif command == "done" and step and step.manual then
            app.State.record(state, step.key, "manual")
            state.progress[step.key].manualPhase = step.phase
            state.lastManual = step.key
        elseif command == "undo" then
            app.State.undo(state)
        elseif command == "goal" and (arg == "auto" or arg == "quests" or arg == "dungeons") then
            state.prefs.goal = arg ~= "auto" and arg or nil
        elseif command == "group" and arg == "ready" and step and step.quest
            and (app.Evidence.value(snapshot, "groupSize") or 0) > 1 then
            context.groupQuest = step.quest
        elseif command == "group" and arg == "solo" then
            context.groupQuest = nil
        elseif command == "owner" and (arg == "auto" or arg == "whatnow" or arg == "other") then
            state.prefs.owner = arg ~= "auto" and arg or nil
        elseif command == "scale" and app.Evidence.finite(tonumber(arg)) then
            state.prefs.scale = math.max(0.8, math.min(tonumber(arg), 1.6))
        elseif command == "resume" and (arg == "on" or arg == "off") then
            state.prefs.resume = arg == "on"
            state.prefs.paused = arg == "off"
        elseif command == "position" then
            state.prefs.x, state.prefs.y = arg, extra
        elseif command == "bind" then
            local point = app.Evidence.value(snapshot, "position")
            local bind = app.Evidence.value(snapshot, "bind")
            if point and bind then home = { point = point, bind = bind, origin = "manual" } end
        elseif command == "hearth" and (arg == "save" or arg == "auto") then
            state.prefs.saveHearth = arg == "save"
        elseif command == "flightbudget" and (arg == "auto" or app.Evidence.integer(tonumber(arg))) then
            app.Budget.replace(state, tonumber(arg))
        elseif command == "flightpercent" and app.Evidence.integer(tonumber(arg)) and tonumber(arg) <= 100 then
            state.prefs.flightPercent = tonumber(arg)
        elseif command == "reserve" and app.Evidence.integer(tonumber(arg)) then
            state.prefs.cashReserve = tonumber(arg)
        elseif command == "fare" and (arg == "paid" or arg == "release")
            and app.Evidence.value(snapshot, "flying") == false then
            app.Budget.reconcile(state, arg == "paid")
        else
            line("Use /whatnow for details or /whatnow settings for controls.")
        end
        refresh()
        return
    end
    view.render(plan, state)
end

refresh = function()
    if not inWorld then return end
    scheduled = false
    revision = revision + 1
    snapshot = app.Forever.capture(revision, state and state.prefs or {}, context)
    if state then
        local E = app.Evidence
        local position, bind = E.value(snapshot, "position"), E.value(snapshot, "bind")
        if bindEvent then
            home = position and bind and { point = position, bind = bind, origin = "client" } or nil
            bindEvent = false
        end
        app.Budget.observe(state.flight, E.value(snapshot, "flying"), position,
            E.value(snapshot, "cash"), observedSelection)
        if not (state.flight and state.flight.pending) then observedSelection = false end
    end
    plan = app.Planner.plan(state, snapshot, app.Quests.candidates(state, snapshot))
    app.Planner.commit(state, plan, revision)
    app.Routes.guidance(state, plan, snapshot, home)
    view.render(plan, state)
end

local function schedule()
    if scheduled or not inWorld then return end
    scheduled = true
    if C_Timer and C_Timer.After then C_Timer.After(0, refresh) else refresh() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LEAVING_WORLD")
events:SetScript("OnEvent", function(_, event, value, ...)
    if event == "ADDON_LOADED" and value == addon then
        events:UnregisterEvent("ADDON_LOADED")
        local compatible = app.Forever.compatibility()
        if compatible then
            local writable
            state, writable = app.State.open(WhatNowCharacter)
            if writable then
                WhatNowCharacter = state
                if state.prefs.resume == false then state.prefs.paused = true end
            end
        end
        view = app.Guidance.create(dispatch, state and state.prefs or {})
        SLASH_WHATNOW1 = "/whatnow"
        SlashCmdList.WHATNOW = function(input)
            local command, arg = input:lower():match("^%s*(%S*)%s*(.-)%s*$")
            dispatch(command ~= "" and command or "details", arg)
        end
        local observedEvents = {
            "QUEST_ACCEPTED", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_POI_UPDATE",
            "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_MONEY",
            "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
            "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "USER_WAYPOINT_UPDATED", "PLAYER_LEVEL_UP",
            "PLAYER_STOPPED_MOVING", "TAXIMAP_OPENED", "TAXIMAP_CLOSED", "TAXI_NODE_STATUS_CHANGED",
            "HEARTHSTONE_BOUND", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN",
            "GOSSIP_SHOW", "GOSSIP_CLOSED", "GROUP_ROSTER_UPDATE",
        }
        for _, name in ipairs(observedEvents) do
            pcall(events.RegisterEvent, events, name)
        end
        if state then
            app.Forever.observeTaxiSelection(function(slot)
                if snapshot then
                    local cash = app.Evidence.value(snapshot, "cash")
                    observedSelection = app.Budget.book(state.flight, slot, cash) or observedSelection
                    schedule()
                end
            end)
        end
    elseif event == "PLAYER_ENTERING_WORLD" and view then
        inWorld = true
        refresh()
    elseif event == "PLAYER_LEAVING_WORLD" then
        inWorld = false
        scheduled = false
        context = {}
    elseif state then
        local id = app.Forever.eventQuestID(value)
        if id and event == "QUEST_ACCEPTED" then
            app.State.accept(state, id)
            if app.Quests.chainByID[id] then app.State.record(state, "offer:" .. id, "client") end
        elseif id and event == "QUEST_REMOVED" then
            app.State.removeQuest(state, id)
        elseif id and event == "QUEST_TURNED_IN" then
            app.State.rewardQuest(state, id)
        elseif event == "TAXIMAP_OPENED" then
            context.taxi = true
        elseif event == "TAXIMAP_CLOSED" then
            context.taxi = false
        elseif event == "HEARTHSTONE_BOUND" then
            bindEvent = true
        elseif event == "GOSSIP_SHOW" then
            context.gossip = true
        elseif event == "GOSSIP_CLOSED" then
            context.gossip = false
        elseif event == "GROUP_ROSTER_UPDATE" then
            context.groupQuest = nil
        end
        schedule()
    end
end)
