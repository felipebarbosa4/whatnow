-- Synthetic interfaces. The production modules and TOC are loaded from the tested ZIP.
local root = assert(arg[1])
local app, frames, messages = {}, {}, {}
local combat, onTaxi, dead, waypoint = false, false, false, false
local class, build, cash = "MAGE", "71346", 123
local secret = {}
local quests = {
    { id = 900001, title = "Synthetic first quest", map = 90001, ready = true },
    { id = 900002, title = "Synthetic next quest", map = 90001, ready = false },
}

local widget = {}
local function frame(kind, name, parent)
    local object = { kind = kind, name = name, parent = parent, shown = true, scripts = {}, events = {} }
    frames[#frames + 1] = object
    return setmetatable(object, { __index = widget })
end
for _, method in ipairs({
    "SetSize", "SetPoint", "SetClampedToScreen", "SetMovable", "RegisterForClicks", "RegisterForDrag",
    "StartMoving", "StopMovingOrSizing", "SetAllPoints", "SetThickness", "SetStartPoint", "SetEndPoint",
    "SetJustifyH", "SetJustifyV", "SetWordWrap", "SetMaxLines", "SetTextColor", "SetFrameStrata", "EnableMouse", "SetScale",
    "SetMultiLine", "SetMaxLetters", "SetAutoFocus", "SetFontObject", "SetCursorPosition",
}) do
    widget[method] = function() end
end
function widget:SetScript(event, script) self.scripts[event] = script end
function widget:RegisterEvent(event) self.events[event] = true end
function widget:UnregisterEvent(event) self.events[event] = nil end
function widget:CreateTexture() return frame("Texture", nil, self) end
function widget:CreateLine() return frame("Line", nil, self) end
function widget:SetRotation(radians) self.rotation = radians end
function widget:CreateFontString(name) return frame("FontString", name, self) end
function widget:SetSize(width, height) self.width, self.height = width, height end
function widget:GetSize() return self.width, self.height end
function widget:SetClampRectInsets(...) self.clampInsets = {...} end
function widget:SetMouseClickEnabled(enabled) self.mouseClicks = enabled end
function widget:SetMouseMotionEnabled(enabled) self.mouseMotion = enabled end
function widget:SetParent(parent) self.parent = parent end
function widget:SetFrameLevel(level) self.frameLevel = level end
function widget:GetFrameLevel() return self.frameLevel or 0 end
function widget:SetWidth(width) self.width = width end
function widget:SetHeight(height) self.height = height end
function widget:SetScrollChild(child) self.child = child end
function widget:SetVerticalScroll(offset) self.scrollOffset = offset end
function widget:SetPoint(anchor, ...)
    self.points = self.points or {}
    self.points[anchor] = {...}
end
function widget:ClearAllPoints() self.points = {} end
function widget:StartMoving() self.moving = true end
function widget:StopMovingOrSizing() self.moving = false end
function widget:GetCenter() return self.centerX, self.centerY end
function widget:Hide()
    if not self.shown then return end
    self.shown = false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
end
function widget:Show() self.shown = true end
function widget:IsShown() return self.shown end
function widget:Enable() self.enabled = true end
function widget:Disable() self.enabled = false end
function widget:SetText(text) self.text = text end
function widget:SetFontHeight(height) self.fontHeight = height end
function widget:SetSpacing(spacing) self.spacing = spacing end
function widget:GetText() return self.text end
function widget:GetStringHeight()
    local _, breaks = (self.text or ""):gsub("\n", "")
    return 12 * (breaks + 1)
end
function widget:SetTexture(texture)
    self.texture = texture
    return true
end
function widget:SetColorTexture(...) self.color = {...} end
function widget:SetTexCoord() end
function widget:SetFocus() self.focused = true end
function widget:ClearFocus() self.focused = false end
function widget:HighlightText(start, stop) self.selection = {start or 0, stop or -1} end
CreateFrame = frame
UIParent = { GetWidth = function() return 960 end, GetHeight = function() return 600 end,
    GetCenter = function() return UIParent:GetWidth() / 2, UIParent:GetHeight() / 2 end }
SlashCmdList = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) messages[#messages + 1] = message end }
WOW_PROJECT_ID, WOW_PROJECT_CAMELOT = 10, 10
GetBuildInfo = function() return "1.60.1", build, "", 16001 end
GetTime = function() return 247 end
InCombatLockdown = function() return combat end
UnitIsDeadOrGhost = function() return dead end
UnitOnTaxi = function() return onTaxi end
UnitClass = function() return "Synthetic class", class end
UnitLevel = function() return 60 end
UnitFactionGroup = function() return "Alliance" end
GetMoney = function() return cash end
GetBindLocation = function() return "Synthetic inn" end
IsInInstance = function() return false end
issecretvalue = function(value) return value == secret end
C_GameRules = { GetActiveGameMode = function() return 123 end }
C_Map = {
    GetBestMapForUnit = function() return 90001 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0.4, 0.5 end } end,
    GetMapWorldSize = function() return 1000, 1000 end,
    GetMapInfo = function(id) return { name = "Synthetic zone " .. id } end,
    HasUserWaypoint = function() return waypoint end,
}
local function questByID(id)
    for _, quest in ipairs(quests) do if quest.id == id then return quest end end
end
C_QuestLog = {
    GetNumQuestLogEntries = function() return #quests, #quests end,
    GetInfo = function(index)
        local quest = quests[index]
        return {
            questID = quest.id, title = quest.title, isHeader = false, isHidden = false,
            isTask = false, suggestedGroup = 0,
        }
    end,
    IsOnQuest = function(id) return questByID(id) ~= nil end,
    IsFailed = function() return false end,
    IsEliteQuest = function() return false end,
    ReadyForTurnIn = function(id) return questByID(id).ready end,
    GetRequiredMoney = function() return 0 end,
    IsComplete = function(id) return questByID(id).ready end,
    GetNextWaypoint = function(id) return questByID(id).map, 0.4, 0.5 end,
}

local function boot(addonPath, editPack, firstUse)
    addonPath = addonPath or root
    frames, app = {}, {}
    for path in io.lines(addonPath .. "/WhatNow.toc") do
        if path:match("%.lua$") then
            assert(loadfile(addonPath .. "/" .. path))("WhatNow", app)
            if editPack and path == "Data/Pack.lua" then editPack(app.Pack) end
        end
    end
    if not firstUse and app.Guidance.createWelcome and app.Forever.compatibility() then
        local saved = app.State.open(WhatNowCharacter)
        if saved then
            WhatNowCharacter = WhatNowCharacter or saved
            WhatNowCharacter.onboardingComplete = true
        end
    end
    local listener = frames[1]
    local function event(name, ...)
        if listener.events[name] then listener.scripts.OnEvent(listener, name, ...) end
    end
    event("ADDON_LOADED", "WhatNow")
    event("PLAYER_ENTERING_WORLD")
    return event
end

local function namedFrame(name)
    for _, object in ipairs(frames) do
        if object.name == name then return object end
    end
end

local function hud()
    local cue = namedFrame("WhatNowGuidance")
    local strings = {}
    for _, object in ipairs(frames) do
        if object.parent == cue and object.kind == "FontString" and object.text ~= "" then
            strings[#strings + 1] = object.text
        end
    end
    local phrase = assert(strings[#strings])
    local _, words = phrase:gsub("%S+", "")
    assert(words <= 3 and #strings <= 2)
    assert(not cue.scripts.OnEnter, "Hover must not open a panel")
    return phrase, #strings == 2 and strings[1] or nil
end

local function detailsShown()
    local details = namedFrame("WhatNowDetails")
    return details and details:IsShown() or false
end

local function diagnosticReport()
    for _, dialog in ipairs(frames) do
        if dialog.name == "WhatNowDiagnostic" then
            for _, control in ipairs(frames) do
                if control.kind == "EditBox" and control.parent.parent == dialog then
                    return control, dialog
                end
            end
        end
    end
end

local function readDiagnostic()
    SlashCmdList.WHATNOW("diagnose")
    local report, dialog = diagnosticReport()
    assert(report and dialog:IsShown(), "Diagnosis must open a selectable report")
    local text = report:GetText()
    report.scripts.OnEscapePressed(report)
    return text
end

do
    local timers, logReads = {}, 0
    local timerAPI, getInfo, getCounts = C_Timer, C_QuestLog.GetInfo, C_QuestLog.GetNumQuestLogEntries
    C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
    C_QuestLog.GetNumQuestLogEntries = function() return 335, #quests end
    C_QuestLog.GetInfo = function(index)
        logReads = logReads + 1
        if index <= #quests then return getInfo(index) end
        return { title = "Synthetic quest log section", isHeader = true }
    end
    local function finishFrame(expectedReads)
        local callbacks = timers
        timers, logReads = {}, 0
        for _, callback in ipairs(callbacks) do callback() end
        assert(logReads == expectedReads, "Deferred callbacks read " .. logReads .. " quest rows, expected " .. expectedReads)
    end

    local event = boot()
    assert(logReads == 300 and hud() == "Turn in quest")
    for _ = 1, 200 do
        event("QUEST_LOG_UPDATE")
        event("BAG_UPDATE_DELAYED")
        event("PLAYER_STOPPED_MOVING")
    end
    assert(#timers == 1)
    finishFrame(300)

    event("QUEST_LOG_UPDATE")
    SlashCmdList.WHATNOW("goal quests")
    event("QUEST_TURNED_IN", 900001)
    assert(#timers == 2)
    finishFrame(300)
    assert(hud() == "Do quest objectives" and WhatNowCharacter.prefs.goal == "quests" and not detailsShown())
    assert(WhatNowCharacter.progress["quest:900001:1"].client)

    event("QUEST_LOG_UPDATE")
    event("PLAYER_LEAVING_WORLD")
    event("PLAYER_ENTERING_WORLD")
    event("BAG_UPDATE_DELAYED")
    assert(#timers == 2)
    finishFrame(300)
    assert(hud() == "Do quest objectives" and WhatNowCharacter.progress["quest:900001:1"].client)

    event("QUEST_LOG_UPDATE")
    event("PLAYER_LEAVING_WORLD")
    finishFrame(0)
    C_Timer, C_QuestLog.GetInfo, C_QuestLog.GetNumQuestLogEntries = timerAPI, getInfo, getCounts
    WhatNowCharacter = nil
    print("PASS event bursts and superseded callbacks keep bounded quest reads and current progress")
end

do
    local originalTimer, getPosition, getCounts, getSpeed = C_Timer, C_Map.GetPlayerMapPosition,
        C_QuestLog.GetNumQuestLogEntries, GetUnitSpeed
    local originalQuests, originalSave = quests, WhatNowCharacter
    local playerX, speed, readable = 0.15, 0, true
    local positionReads, questReads = 0, 0
    local tickers, pending = {}, {}
    C_Timer = {
        After = function(_, callback) pending[#pending + 1] = callback end,
        NewTicker = function(seconds, callback)
            assert(seconds == 0.4)
            local ticker = { sample = callback, Cancel = function(self) self.cancelled = true end }
            tickers[#tickers + 1] = ticker
            return ticker
        end,
    }
    local function finishFrame()
        local callbacks = pending
        pending = {}
        for _, callback in ipairs(callbacks) do callback() end
    end
    C_Map.GetPlayerMapPosition = function()
        positionReads = positionReads + 1
        if readable then return { GetXY = function() return playerX, 0.5 end } end
        return secret
    end
    C_QuestLog.GetNumQuestLogEntries = function()
        questReads = questReads + 1
        return getCounts()
    end
    GetUnitSpeed = function(unit) assert(unit == "player") return speed end
    quests, WhatNowCharacter = {{ id = 900015, title = "Synthetic approach", map = 90001, ready = true }}, nil
    local event = boot()
    local key, ledger = WhatNowCharacter.current, WhatNowCharacter.flight
    local function expect(action, direction)
        local label, destination = hud()
        assert(label == action and (not direction or destination == direction .. "  Synthetic zone 90001"))
    end
    expect("Go to destination", "E")
    assert(#tickers == 0)
    event("PLAYER_STARTED_MOVING")
    event("PLAYER_STARTED_MOVING")
    assert(#tickers == 1, "A moving player with a local cue needs one position ticker")
    local ticker, firstCounts = tickers[1], questReads
    playerX = 0.65
    local priorReads = positionReads
    for _ = 1, 25 do ticker.sample() end
    expect("Go to destination", "W")
    assert(positionReads == priorReads + 25 and questReads == firstCounts and #pending == 0)
    assert(WhatNowCharacter.current == key and WhatNowCharacter.flight == ledger and not WhatNowCharacter.progress[key])

    playerX = 0.4
    ticker.sample()
    assert(#pending == 1)
    finishFrame()
    assert(questReads == firstCounts + 1 and not WhatNowCharacter.progress[key])
    assert(hud() == "Turn in quest" and not detailsShown())
    playerX = 0.15
    ticker.sample()
    finishFrame()
    expect("Go to destination", "E")

    readable = false
    ticker.sample()
    finishFrame()
    assert(hud() == "Check route" and ticker.cancelled)
    priorReads = positionReads
    ticker.sample()
    assert(positionReads == priorReads, "Superseded movement callbacks must be inert")
    readable = true
    event("ZONE_CHANGED")
    finishFrame()
    expect("Go to destination", "E")
    ticker = tickers[#tickers]
    waypoint = true
    ticker.sample()
    finishFrame()
    assert(hud() == "Map marker active" and ticker.cancelled,
        "A native waypoint read establishes a map marker, without identifying a guide")
    waypoint = false
    event("USER_WAYPOINT_UPDATED")
    finishFrame()
    ticker = tickers[#tickers]
    combat = true
    ticker.sample()
    finishFrame()
    assert(hud() == "Waiting" and ticker.cancelled)
    combat = false
    event("PLAYER_REGEN_ENABLED")
    finishFrame()
    ticker = tickers[#tickers]
    SlashCmdList.WHATNOW("pause")
    assert(hud() == "Paused" and ticker.cancelled)
    SlashCmdList.WHATNOW("pause")
    ticker = tickers[#tickers]
    event("PLAYER_STOPPED_MOVING")
    assert(ticker.cancelled)
    finishFrame()
    local priorTickers = #tickers
    speed = 4
    event("PLAYER_ENTERING_WORLD")
    assert(#tickers == priorTickers + 1, "An already moving player can start sampling at world entry")
    event("PLAYER_LEAVING_WORLD")
    assert(tickers[#tickers].cancelled and not WhatNowCharacter.progress[key])

    C_Timer, C_Map.GetPlayerMapPosition, C_QuestLog.GetNumQuestLogEntries, GetUnitSpeed =
        originalTimer, getPosition, getCounts, getSpeed
    quests, WhatNowCharacter = originalQuests, originalSave
    print("PASS moving local cue updates bearing without replanning and rechecks arrival, safety and ownership")
end

do
    local prior = WhatNowCharacter
    WhatNowCharacter = nil
    local event = boot()
    SlashCmdList.WHATNOW("pause")
    SlashCmdList.WHATNOW("resume on")
    assert(hud() == "Paused" and WhatNowCharacter.prefs.paused,
        "Choosing login resume must preserve a manual pause")
    SlashCmdList.WHATNOW("pause")
    SlashCmdList.WHATNOW("resume off")
    assert(hud() ~= "Paused" and WhatNowCharacter.prefs.resume == false and not WhatNowCharacter.prefs.paused)
    event("PLAYER_LEAVING_WORLD")
    event = boot()
    assert(hud() == "Paused" and not WhatNowCharacter.prefs.paused)
    SlashCmdList.WHATNOW("pause")
    assert(hud() ~= "Paused" and WhatNowCharacter.prefs.resume == false)
    SlashCmdList.WHATNOW("pause")
    event("PLAYER_LEAVING_WORLD")
    event = boot()
    SlashCmdList.WHATNOW("resume on")
    assert(hud() == "Paused" and WhatNowCharacter.prefs.paused and WhatNowCharacter.prefs.resume)
    event("PLAYER_LEAVING_WORLD")
    WhatNowCharacter = prior
    print("PASS login hold and manual pause remain independent across commands and reload")
end

do
    local priorSave, priorWidth, specialFrames = WhatNowCharacter, UIParent.GetWidth, UISpecialFrames
    WhatNowCharacter, UISpecialFrames = nil, {}
    UIParent.GetWidth = function() return 320 end
    local event = boot()
    local saved = WhatNowCharacter
    assert(not namedFrame("WhatNowSettings") and not detailsShown())
    SlashCmdList.WHATNOW("settings")
    local panel = assert(namedFrame("WhatNowSettings"))
    local details = assert(namedFrame("WhatNowDetails"))
    assert(panel:IsShown() and details:IsShown() and UISpecialFrames[1] == "WhatNowDetails")
    local function visibleInSettings(object)
        local current = object
        while current and current ~= panel do
            if not current:IsShown() then return false end
            current = current.parent
        end
        return current == panel and panel:IsShown()
    end
    local function control(command, value)
        for _, object in ipairs(frames) do
            if object.command == command and object.value == value and visibleInSettings(object) then return object end
        end
    end
    local function choose(command, value)
        local option = assert(control(command, value))
        assert(option.enabled)
        option.scripts.OnClick(option)
    end
    local function tab(label)
        for _, object in ipairs(frames) do
            if object.parent == panel and object.text == label then
                assert(object.enabled)
                object.scripts.OnClick(object)
                return
            end
        end
        error("Missing tab " .. label)
    end
    local gear = assert(control("goal", "gear"))
    assert(gear.width >= 74 and gear.points.TOPLEFT[1] + gear.width <= 244)
    choose("goal", "gear")
    assert(saved.prefs.goal == "gear" and control("goal", "gear").enabled == false)
    local goalExplained
    for _, object in ipairs(frames) do
        if object.text and object.text:find("Compare usable equipment", 1, true) and visibleInSettings(object) then
            goalExplained = true
        end
    end
    assert(goalExplained, "The selected goal should explain what the addon will look for")
    choose("goal", "auto")
    assert(saved.prefs.goal == nil and (hud() == "Turn in quest" or hud() == "Go to destination"))
    tab("Spending")
    local spendingPurpose, units
    for _, object in ipairs(frames) do
        local purposeLine = object.text and object.text:find("which purchases WhatNow can suggest", 1, true)
        local unitsLine = object.text and object.text:find("10,000 copper equals 1 gold", 1, true)
        if (purposeLine or unitsLine) and visibleInSettings(object) then
            spendingPurpose, units = spendingPurpose or purposeLine, units or unitsLine
        end
    end
    assert(spendingPurpose and units, "Spending should explain its controls in the narrow Settings panel")
    local flight = assert(control("flightbudget"))
    local function typeAmount(value)
        flight:SetText(value)
        flight.scripts.OnTextChanged(flight, true)
    end
    assert(flight:GetText() == "Auto" and not flight.focused)
    flight:SetFocus()
    flight.scripts.OnTabPressed(flight)
    assert(control("materialbudget").focused)
    control("materialbudget"):ClearFocus()
    flight:ClearFocus()
    local ledger = assert(saved.flight)
    ledger.spent, ledger.totalSpent = 4, 4
    typeAmount("120")
    event("PLAYER_MONEY")
    assert(flight:GetText() == "120" and saved.prefs.flightBudget == nil)
    typeAmount("2.5")
    flight.scripts.OnEnterPressed(flight)
    assert(saved.prefs.flightBudget == nil and ledger.spent == 4)
    typeAmount("120")
    flight.scripts.OnEnterPressed(flight)
    assert(saved.prefs.flightBudget == 120 and ledger.allowance == 120 and ledger.spent == 4)
    ledger.allowance = 103
    flight.scripts.OnEnterPressed(flight)
    assert(ledger.allowance == 103 and ledger.spent == 4, "An unchanged field must not replace the active allowance")
    typeAmount("25")
    flight:SetFocus()
    details:Hide()
    assert(not panel:IsShown() and not flight.focused)
    SlashCmdList.WHATNOW("settings")
    assert(panel:IsShown() and flight:GetText() == "120" and saved.prefs.flightBudget == 120)
    tab("Travel")
    local readServer, now = GetServerTime, 1800000000
    GetServerTime = function() return now end
    local minutes = assert(control("session"))
    assert(minutes:GetText() == "Auto")
    minutes:SetText("30")
    minutes.scripts.OnEnterPressed(minutes)
    assert(saved.prefs.sessionSeconds == 1800 and saved.playWindow and saved.playWindow.start == now,
        "The minutes field must start a confirmed play window")
    now = now + 120
    event("PLAYER_MONEY")
    minutes.scripts.OnEnterPressed(minutes)
    assert(saved.playWindow.start == now, "Starting the same length opens a new play window")
    minutes:SetText("Auto")
    minutes.scripts.OnEnterPressed(minutes)
    GetServerTime = readServer
    assert(not saved.prefs.sessionSeconds and not saved.playWindow and ledger.spent == 4)
    SlashCmdList.WHATNOW("pause")
    choose("resume", "off")
    choose("resume", "on")
    assert(hud() == "Paused" and saved.prefs.paused)
    choose("owner", "other")
    assert(saved.prefs.owner == "other" and hud() == "Paused")
    SlashCmdList.WHATNOW("pause")
    assert(hud() == "Other guide selected")
    choose("owner", "auto")
    tab("Commands")
    local diagnostic = false
    for _, object in ipairs(frames) do
        if object.text == "Diagnostics" and visibleInSettings(object) then
            object.scripts.OnClick(object)
            diagnostic = true
            break
        end
    end
    assert(diagnostic and diagnosticReport(), "The requested command should open the redacted report")
    event("PLAYER_LEAVING_WORLD")
    event = boot()
    assert(not namedFrame("WhatNowSettings") and not detailsShown())
    assert(WhatNowCharacter.prefs.flightBudget == 120 and WhatNowCharacter.flight.spent == 4)
    event("PLAYER_LEAVING_WORLD")
    WhatNowCharacter, UIParent.GetWidth, UISpecialFrames = priorSave, priorWidth, specialFrames
    print("PASS deliberate Settings controls, durable choices, budget drafts, small layout and diagnostic access")
end

do
    local initialClass, supportedBuild = class, build
    local initialQuests, initialMessages = quests, messages
    local initialPosition = C_Map.GetPlayerMapPosition
    local classes, first, second = app.Pack.classes, quests[1], quests[2]
    local remaining = {
        DRUID = true, HUNTER = true, MAGE = true, PALADIN = true, PRIEST = true,
        ROGUE = true, SHAMAN = true, WARLOCK = true, WARRIOR = true,
    }

    for _, token in ipairs(classes) do
        assert(remaining[token], "Unexpected or duplicate Forever class " .. token)
        remaining[token] = nil
        class, WhatNowCharacter, quests, messages = token, nil, initialQuests, {}
        local playerX = 0.1
        C_Map.GetPlayerMapPosition = function() return { GetXY = function() return playerX, 0.5 end } end

        local event = boot()
        local phrase, bearing = hud()
        assert(phrase == "Go to destination" and bearing and bearing:match("^E  ")
            and not detailsShown() and #messages == 0, token .. " quiet startup and direction")
        local snapshot = app.Forever.capture(11, WhatNowCharacter.prefs, {})
        assert(app.Evidence.value(snapshot, "class") == token, token .. " class observation")

        class = secret
        event("QUEST_LOG_UPDATE")
        snapshot = app.Forever.capture(12, WhatNowCharacter.prefs, {})
        assert(app.Evidence.value(snapshot, "class") == nil and hud() == "Go to destination",
            token .. " unreadable class must retain generic guidance")
        class = token

        SlashCmdList.WHATNOW("settings")
        assert(detailsShown(), token .. " chosen settings")
        SlashCmdList.WHATNOW("")
        SlashCmdList.WHATNOW("")
        assert(not detailsShown(), token .. " dismiss details")

        local firstKey = WhatNowCharacter.current
        playerX = 0.4
        event("PLAYER_STOPPED_MOVING")
        assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[firstKey], token .. " arrival")
        quests = { second }
        event("QUEST_TURNED_IN", first.id, 0, 0)
        event("QUEST_TURNED_IN", first.id, 0, 0)
        local secondKey = WhatNowCharacter.current
        assert(hud() == "Do quest objectives" and firstKey ~= secondKey
            and WhatNowCharacter.progress[firstKey].client and not WhatNowCharacter.progress[secondKey],
            token .. " confirmed completion and automatic continuation")

        SlashCmdList.WHATNOW("pause")
        event = boot()
        assert(hud() == "Paused" and not detailsShown(), token .. " saved pause")
        SlashCmdList.WHATNOW("pause")
        assert(hud() == "Do quest objectives" and WhatNowCharacter.current == secondKey
            and WhatNowCharacter.progress[firstKey].client and not detailsShown(), token .. " resume after reload")

        local save = WhatNowCharacter
        build = "99999"
        event = boot()
        event("QUEST_TURNED_IN", second.id, 0, 0)
        assert(hud() == "Unsupported client" and not detailsShown() and WhatNowCharacter == save
            and WhatNowCharacter.current == secondKey and WhatNowCharacter.progress[firstKey].client
            and not WhatNowCharacter.progress[secondKey],
            token .. " incompatible build must preserve progress")
        build = supportedBuild
    end

    assert(not next(remaining), "The pack must cover all nine Forever classes")
    class, quests, messages, WhatNowCharacter = initialClass, initialQuests, initialMessages, nil
    C_Map.GetPlayerMapPosition = initialPosition
    print("PASS all manifest classes through startup, quest progression, reload, restricted reads and incompatible builds")
end

local event = boot()
assert(hud() == "Turn in quest")
assert(not detailsShown() and #messages == 0)
SlashCmdList.WHATNOW("")
assert(detailsShown())
SlashCmdList.WHATNOW("")
assert(not detailsShown())
print("PASS packaged Lua startup and one-cue interface")

do
    local oldQuestLog, oldQuests, oldSave = C_QuestLog, quests, WhatNowCharacter
    local oldEnum, oldConstants = Enum, Constants
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    local oldPosition, oldTimer, oldHook = C_Map.GetPlayerMapPosition, C_Timer, hooksecurefunc
    local oldGossip, oldGossipFrame, oldPanel, oldButton = C_GossipInfo, GossipFrame, QuestFrameDetailPanel, QuestFrameAcceptButton
    local oldID, oldTitle = GetQuestID, GetTitleText
    local oldPVP, oldAuto, oldAccept = QuestFlagsPVP, QuestGetAutoAccept, AcceptQuest
    local marker, alternate = 900135, 900136
    local title, otherTitle = "Synthetic ordinary start", "Synthetic second start"
    local function pin(id, x)
        return { questID = id, mapID = 90001, x = x, y = 0.5, isQuestStart = true,
            inProgress = false, isDaily = false, isCombatAllyQuest = false, isMeta = false,
            isMapIndicatorQuest = false }
    end
    local nearest, farther = pin(marker, 0.5), pin(alternate, 0.22)
    local mapRows = { farther, nearest }
    local x, total, completed, repeatable, scope, disabled = 0.4, nil, false, false, false, false
    local questID, tag, flagsPVP, autoAccept = marker, nil, nil, false
    local writes, ticker = 0, nil
    local function forbidden() writes = writes + 1 end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return x, 0.5 end } end
    C_Timer = { NewTicker = function(_, callback)
        ticker = { run = callback, Cancel = function() end }
        return ticker
    end }
    Enum = setmetatable({ QuestFrequency = { Default = 0, Daily = 1, Weekly = 2 } }, { __index = oldEnum or {} })
    Constants = setmetatable({ QuestLogConsts = { MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 25 } },
        { __index = oldConstants or {} })
    C_QuestLog = setmetatable({}, { __index = oldQuestLog })
    C_QuestLog.GetQuestsOnMap = function() return mapRows end
    C_QuestLog.GetNumQuestLogEntries = function() return #quests, total or #quests end
    C_QuestLog.GetInfo = function(index)
        local row = oldQuestLog.GetInfo(index)
        row.frequency = 0
        return row
    end
    C_QuestLog.GetTitleForQuestID = function(id)
        if id == marker then return title end
        if id == alternate then return otherTitle end
    end
    C_QuestLog.IsAccountQuest = function(id) if id == marker then return scope end return false end
    C_QuestLog.IsQuestFlaggedCompleted = function(id)
        if id == marker then return completed end
        if id == alternate then return false end
    end
    C_QuestLog.IsRepeatableQuest = function(id) if id == marker then return repeatable end return false end
    C_QuestLog.IsQuestTask = function() return false end
    C_QuestLog.IsQuestDisabledForSession = function(id) if id == marker then return disabled end return false end
    C_QuestLog.IsQuestTrivial = function() return false end
    C_QuestLog.GetQuestTagInfo = function() return tag end
    C_QuestLog.SetSelectedQuest = forbidden
    local function pane()
        return {
            shown = false,
            IsVisible = function(self) return self.shown end,
            HookScript = function(self, script, hook) self[script] = hook end,
            Hide = function(self)
                self.shown = false
                if self.OnHide then self:OnHide() end
            end,
        }
    end
    GossipFrame, QuestFrameDetailPanel = pane(), pane()
    local button = {
        enabled = false, IsVisible = function() return QuestFrameDetailPanel:IsVisible() end,
        IsEnabled = function(self) return self.enabled end,
        Enable = function(self) self.enabled = true end,
        Disable = function(self) self.enabled = false end, Click = forbidden,
    }
    QuestFrameAcceptButton = button
    hooksecurefunc = function(object, method, callback)
        if object == button then
            local original = object[method]
            object[method] = function(self)
                original(self)
                callback(self)
            end
        end
    end
    local ordinary = { questID = marker, title = title, frequency = 0, repeatable = false,
        isIgnored = false, isTrivial = false, isLegendary = false, isMeta = false }
    local gossipRows = { ordinary }
    C_GossipInfo = { GetAvailableQuests = function() return gossipRows end, SelectAvailableQuest = forbidden }
    GetQuestID, GetTitleText = function() return questID end, function() return C_QuestLog.GetTitleForQuestID(questID) end
    QuestFlagsPVP = function() return flagsPVP end
    QuestGetAutoAccept, AcceptQuest = function() return autoAccept end, forbidden
    quests, WhatNowCharacter = {}, nil
    local event = boot()
    local label, bearing = hud()
    assert(label == "Go to destination" and bearing:match("^E  ") and not detailsShown(),
        "A current ordinary marker should offer a local start when the log is empty")
    assert(WhatNowCharacter.current == "quest-offer:" .. marker and not WhatNowCharacter.flight)
    SlashCmdList.WHATNOW("later")
    assert(WhatNowCharacter.current == "quest-offer:" .. alternate)
    SlashCmdList.WHATNOW("restore")
    assert(WhatNowCharacter.current == "quest-offer:" .. marker)
    event("PLAYER_STARTED_MOVING")
    x = 0.5
    ticker.run()
    assert(hud() == "Check quest giver" and not WhatNowCharacter.accepted[marker])
    x = 0.76
    ticker.run()
    assert(hud() == "No verified task", "The moving cue should recheck when it leaves the pickup range")
    event("PLAYER_STOPPED_MOVING")
    x, mapRows = 0.4, { nearest, pin(marker, 0.55), farther }
    event("QUEST_POI_UPDATE")
    assert(WhatNowCharacter.current == "quest-offer:" .. alternate and select(2, hud()):match("^W  "))
    mapRows, nearest.mapID = { nearest }, 90021
    event("QUEST_POI_UPDATE")
    assert(hud() == "No verified task")
    nearest.mapID, nearest.inProgress = 90001, true
    event("QUEST_POI_UPDATE")
    assert(hud() == "No verified task")
    nearest.inProgress, completed = false, true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "No verified task")
    completed, repeatable = false, true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "No verified task")
    repeatable, disabled = false, secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "No verified task")
    disabled, scope = false, secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "No verified task")
    scope, total = false, secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "No verified task")
    total, GossipFrame.shown = nil, true
    event("GOSSIP_SHOW")
    assert(hud() == "Review quest offer")
    gossipRows = { ordinary, ordinary }
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() == "No verified task", "Duplicate available rows should not become a quest offer")
    gossipRows = { ordinary }
    event("GOSSIP_OPTIONS_REFRESHED")
    GossipFrame:Hide()
    assert(hud() == "Go to destination", "Hidden gossip cannot provide a current offer")

    QuestFrameDetailPanel.shown = true
    event("QUEST_DETAIL")
    assert(hud() == "Review quest offer" and not WhatNowCharacter.accepted[marker])
    button:Enable()
    assert(hud() == "Accept quest", "The native button may become ready without a quest-log event")
    local icon = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(icon.target.quest and icon.target.title == title and not detailsShown())
    assert(readDiagnostic():find("quest offer=observed", 1, true))
    assert(not readDiagnostic():find(title, 1, true))
    total = 25
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest space")
    total, flagsPVP = nil, 1
    event("QUEST_DETAIL")
    assert(hud() == "Review quest offer")
    flagsPVP, tag = nil, { tagID = 1 }
    event("QUEST_DETAIL")
    assert(hud() == "Review quest offer")
    tag, flagsPVP = nil, secret
    event("QUEST_DETAIL")
    assert(hud() == "Review quest offer")
    flagsPVP, autoAccept = nil, secret
    event("QUEST_DETAIL")
    assert(hud() == "Review quest offer")
    autoAccept, questID = false, alternate
    event("QUEST_DETAIL")
    assert(hud() == "Accept quest" and icon.target.title == otherTitle)
    QuestFrameDetailPanel:Hide()
    assert(hud() == "Go to destination" and icon.target.title == title)

    quests = {{ id = alternate, title = otherTitle, map = 90001, ready = false }}
    questID, QuestFrameDetailPanel.shown = marker, true
    event("QUEST_DETAIL")
    assert(hud() == "Do quest objectives", "An accepted quest retains priority over an ordinary offer")

    local oldRewardMoney = GetQuestLogRewardMoney
    local saved = WhatNowCharacter
    local unrelated = saved.accepted[alternate].key
    local originalIntent = saved.flight.intent
    SlashCmdList.WHATNOW("pin")
    GetQuestLogRewardMoney = function() return 0 end
    SlashCmdList.WHATNOW("goal gold")
    assert(hud() == "No suitable task" and not icon:IsShown() and saved.pinned == unrelated,
        "An accepted quest that does not serve Gold must not replace the selected goal")
    assert(saved.flight.intent == originalIntent)
    quests = {
        quests[1],
        { id = 900422, title = "Synthetic cash quest", map = 90001, ready = false },
    }
    GetQuestLogRewardMoney = function(id) return id == 900422 and 250 or 0 end
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Earn quest gold" and icon.target.title == "Synthetic cash quest")
    SlashCmdList.WHATNOW("details")
    local detailContent = assert(namedFrame("WhatNowDetailsText")).child
    for _, object in ipairs(frames) do
        if object.parent == detailContent and object.text then
            assert(not object.text:find("Next|r\n", 1, true), "Next must also exclude the unrelated quest")
        end
    end
    SlashCmdList.WHATNOW("details")
    local scope = {compatible = true, revision = 17, facts = {}}
    scope.facts.unsafe = app.Evidence.observed(false, "Synthetic", scope.revision)
    scope.facts.cash = app.Evidence.observed(1000, "Synthetic", scope.revision)
    local selected = app.Planner.plan(saved, scope, {
        {key = unrelated, goal = "quests", priority = 6, costs = {cash = 20}},
        {key = "synthetic-income", goal = "gold", priority = 2},
    })
    assert(selected.current.key == "synthetic-income" and not selected.next and not selected.reservations.cash)
    assert(saved.flight.intent == originalIntent and not saved.progress[unrelated])
    GetQuestLogRewardMoney = oldRewardMoney
    quests[2] = nil
    SlashCmdList.WHATNOW("goal quests")
    assert(hud() == "Do quest objectives" and icon.target.title == otherTitle)
    SlashCmdList.WHATNOW("pin")
    QuestFrameDetailPanel:Hide()
    mapRows = {pin(marker, 0.55)}
    SlashCmdList.WHATNOW("later")
    assert(WhatNowCharacter.current == "quest-offer:" .. marker and icon.target.title == title,
        "A verified new solo offer must be available with free slots in a nonempty quest log")
    SlashCmdList.WHATNOW("restore")
    QuestFrameDetailPanel.shown = true
    event("QUEST_DETAIL")
    quests = {}
    event("QUEST_LOG_UPDATE")
    SlashCmdList.WHATNOW("goal gear")
    assert(hud() == "Check equipment")
    SlashCmdList.WHATNOW("goal auto")
    assert(hud() == "Accept quest")
    SlashCmdList.WHATNOW("pause")
    assert(hud() == "Paused")
    SlashCmdList.WHATNOW("pause")
    SlashCmdList.WHATNOW("pin")
    assert(WhatNowCharacter.pinned == "quest-offer:" .. marker)
    button:Disable()
    assert(hud() == "Review quest offer")
    button:Enable()
    quests = {{ id = marker, title = title, map = 90001, ready = false }}
    event("QUEST_ACCEPTED", marker)
    local accepted = WhatNowCharacter.accepted[marker].key
    assert(hud() == "Do quest objectives" and WhatNowCharacter.pinned == accepted and not WhatNowCharacter.progress[accepted])
    QuestFrameDetailPanel:Hide()
    event = boot()
    assert(hud() == "Do quest objectives" and WhatNowCharacter.pinned == accepted and not detailsShown())
    quests[1].ready = true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[accepted])
    completed, quests = true, {}
    event("QUEST_TURNED_IN", marker)
    assert(hud() == "No verified task" and WhatNowCharacter.progress[accepted].client and writes == 0)

    local priorLevel, priorParty = UnitLevel, GetNumGroupMembers
    UnitLevel = function() return 60 end
    GetNumGroupMembers = function() return 0 end
    completed, x, total = false, 0.4, nil
    quests, WhatNowCharacter = {{ id = alternate, title = otherTitle, map = 90001, ready = false }}, nil
    event = boot()
    local original = WhatNowCharacter
    local originalKey = original.accepted[alternate].key
    local flight = original.flight
    local allowance, intent = flight.allowance, flight.intent
    flight.spent, flight.totalSpent = 3, 23
    assert(original.current == originalKey and hud() == "Do quest objectives")
    quests[1].map = nil
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Find quest giver" and select(2, hud()):match("^E  ") and original.current == originalKey,
        "A confirmed nearby offer should replace a blocked cue while the saved quest stays active")
    assert(not original.accepted[marker] and not original.progress[originalKey])
    local nearby = { id = 900429, title = "Synthetic nearby accepted", map = 90001, ready = false }
    quests[2] = nearby
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Do quest objectives" and original.current == originalKey,
        "Reachable accepted work takes precedence over picking up another quest")
    quests[2] = nil
    x = 0.55
    event("ZONE_CHANGED")
    assert(hud() == "Check quest giver" and not original.accepted[marker])
    QuestFrameDetailPanel.shown = true
    event("QUEST_DETAIL")
    assert(hud() == "Accept quest" and original.current == originalKey and not original.accepted[marker])
    total = Constants.QuestLogConsts.MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest log", "A full diary cannot authorize picking up the temporary offer")
    total = nil
    event("QUEST_LOG_UPDATE")
    button:Disable()
    assert(hud() == "Review quest offer")
    button:Enable()
    QuestFrameDetailPanel:Hide()
    assert(hud() == "Check quest giver", "Closing the quest pane withdraws acceptance guidance")
    quests[2] = { id = marker, title = title, map = 90001, ready = false }
    event("QUEST_ACCEPTED", marker)
    local localKey = original.accepted[marker].key
    assert(hud() == "Go to destination" and not original.progress[localKey])
    quests[1].map = 90001
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Go to destination" and namedFrame("WhatNowObjectiveIcon").target.title == otherTitle)
    assert(original.current == originalKey and flight.intent == intent and flight.allowance == allowance
        and flight.spent == 3 and flight.totalSpent == 23 and not original.progress[originalKey] and writes == 0)
    local priorClock, epoch = GetServerTime, 1801000000
    GetServerTime = function() return epoch end
    QuestFrameDetailPanel:Hide()
    quests, WhatNowCharacter = {{ id = alternate, title = otherTitle, map = 90001, ready = false }}, nil
    x, mapRows = 0.55, { pin(marker, 0.55) }
    event = boot()
    local held = WhatNowCharacter
    local timedIntent = held.current
    local timedLedger = held.flight
    timedLedger.spent, timedLedger.totalSpent = 5, 23
    SlashCmdList.WHATNOW("session 1")
    quests[1].map = nil
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest giver" and held.current == timedIntent,
        "Timed endgame Auto should use a verified offer in its arrival area while the saved quest needs a check")
    QuestFrameDetailPanel.shown = true
    event("QUEST_DETAIL")
    assert(hud() == "Accept quest" and not held.accepted[marker] and not detailsShown())
    QuestFrameDetailPanel:Hide()
    x = 0.62
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Check quest log", "The timed alternative is limited to the current arrival area")
    x, epoch = 0.55, epoch + 60
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Session time elapsed" and held.current == timedIntent)
    assert(held.flight == timedLedger and held.flight.spent == 5 and held.flight.totalSpent == 23
        and not held.progress[timedIntent] and writes == 0)
    GetServerTime = priorClock
    print("PASS a timed nearby quest offer keeps its own acceptance and leaves the saved route and fare intact")

    UnitLevel, GetNumGroupMembers = priorLevel, priorParty
    print("PASS live ordinary offers keep Auto useful while its saved quest lacks a route")

    C_QuestLog, quests, WhatNowCharacter = oldQuestLog, oldQuests, oldSave
    Enum, Constants = oldEnum, oldConstants
    C_Map.GetPlayerMapPosition, C_Timer, hooksecurefunc = oldPosition, oldTimer, oldHook
    C_GossipInfo, GossipFrame, QuestFrameDetailPanel, QuestFrameAcceptButton = oldGossip, oldGossipFrame, oldPanel, oldButton
    GetQuestID, GetTitleText = oldID, oldTitle
    QuestFlagsPVP, QuestGetAutoAccept, AcceptQuest = oldPVP, oldAuto, oldAccept
    app, frames, SlashCmdList.WHATNOW = oldApp, oldFrames, oldSlash
    print("PASS ordinary quest start, current offer and button readiness through acceptance and reward")
end

do
    local previousLog, previousQuests, previousSave = C_QuestLog, quests, WhatNowCharacter
    local previousEnum, previousItem, previousTooltip = Enum, C_Item, GameTooltip
    local previousApp, previousFrames, previousSlash = app, frames, SlashCmdList.WHATNOW
    local previousPosition = C_Map.GetPlayerMapPosition
    local previousRead, previousUse = GetQuestLogSpecialItemInfo, UseQuestLogSpecialItem
    local toolQuest = { id = 900137, title = "Synthetic quest with a tool", map = 90001, ready = false }
    local otherQuest = { id = 900138, title = "Synthetic other quest", map = 90001, ready = false }
    local first = "|cff9d9d9d|Hitem:91801:1:0|h[Synthetic tool]|h|r"
    local second = "|cff9d9d9d|Hitem:91801:2:0|h[Synthetic tool]|h|r"
    local x, link, texture, complete = 0.4, first, 61801, false
    local wrongIndex, keep, uses = nil, false, 0
    quests, WhatNowCharacter = {toolQuest}, nil
    Enum = setmetatable({ QuestFrequency = { Default = 0 } }, { __index = previousEnum or {} })
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return x, 0.5 end } end
    C_Item = { GetItemIconByID = function(item) if item == second then return 61803 end end }
    C_QuestLog = setmetatable({}, { __index = previousLog })
    C_QuestLog.GetInfo = function(index)
        local row = previousLog.GetInfo(index)
        row.frequency = 0
        return row
    end
    C_QuestLog.GetLogIndexForQuestID = function(id)
        if wrongIndex and id == toolQuest.id then return wrongIndex end
        for index, quest in ipairs(quests) do if quest.id == id then return index end end
    end
    C_QuestLog.GetNextWaypoint = function(id) return 90001, id == toolQuest.id and 0.5 or 0.7, 0.5 end
    C_QuestLog.IsComplete = function(id) return id == toolQuest.id and complete end
    GetQuestLogSpecialItemInfo = function(index)
        if quests[index] == toolQuest then return link, texture, 1, keep end
    end
    UseQuestLogSpecialItem = function() uses = uses + 1 end
    local tooltip = frame("Tooltip")
    function tooltip:SetOwner(owner) self.owner = owner end
    function tooltip:GetOwner() return self.owner end
    function tooltip:ClearLines() self.link = nil end
    function tooltip:NumLines() return self.link and 1 or 0 end
    function tooltip:SetHyperlink(itemLink) self.link = itemLink end
    function tooltip:AddLine() end
    GameTooltip = tooltip
    local update = boot()
    local objective = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(hud() == "Go to destination" and not detailsShown())
    assert(objective.target.item == 91801 and objective.art.texture == 61801,
        "The current ordinary quest should show the item confirmed by its journal index")
    objective.scripts.OnEnter(objective)
    assert(tooltip.link == first and not detailsShown())
    objective.scripts.OnClick(objective)
    assert(detailsShown() and uses == 0)
    SlashCmdList.WHATNOW("")
    SlashCmdList.WHATNOW("pin")
    objective.scripts.OnEnter(objective)
    x, link, texture = 0.5, second, nil
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Do quest objectives" and objective.art.texture == 61803 and tooltip.link == second)
    quests = { otherQuest, toolQuest }
    update("QUEST_LOG_UPDATE")
    assert(objective.target.itemLink == second and tooltip.link == second)
    wrongIndex = 1
    update("QUEST_LOG_UPDATE")
    assert(not objective.target.item and not tooltip.link and tooltip.text == toolQuest.title)
    wrongIndex, link = nil, secret
    update("ITEM_DATA_LOAD_RESULT")
    assert(not objective.target.item and not tooltip.link)
    link = "spell:91801"
    update("BAG_UPDATE_DELAYED")
    assert(not objective.target.item and not tooltip.link)
    link = nil
    update("BAG_UPDATE_DELAYED")
    assert(not objective.target.item and not tooltip.link)
    link = second
    update = boot()
    objective = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(objective.target.itemLink == second and not detailsShown())
    toolQuest.ready = secret
    update("QUEST_LOG_UPDATE")
    assert(not objective.target.item)
    toolQuest.ready, complete = false, true
    update("QUEST_LOG_UPDATE")
    assert(hud() == "Check turn-in" and not objective.target.item)
    keep = true
    update("QUEST_LOG_UPDATE")
    assert(hud() == "Check turn-in" and objective.target.itemLink == second)
    toolQuest.ready = true
    update("QUEST_LOG_UPDATE")
    local occurrence = assert(WhatNowCharacter.accepted[toolQuest.id].key)
    assert(hud() == "Turn in quest" and objective.target.itemLink == second and not WhatNowCharacter.progress[occurrence])
    keep = false
    update("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and objective.target.turnIn and not objective.target.item)
    quests = {}
    update("QUEST_TURNED_IN", toolQuest.id)
    assert(WhatNowCharacter.progress[occurrence].client and not objective:IsShown() and uses == 0)

    C_QuestLog, quests, WhatNowCharacter = previousLog, previousQuests, previousSave
    Enum, C_Item, GameTooltip = previousEnum, previousItem, previousTooltip
    C_Map.GetPlayerMapPosition = previousPosition
    GetQuestLogSpecialItemInfo, UseQuestLogSpecialItem = previousRead, previousUse
    app, frames, SlashCmdList.WHATNOW = previousApp, previousFrames, previousSlash
    print("PASS the native quest item follows the current journal entry through travel, hover, reload and completion")
end

do
    local oldSave, oldQuests, oldLog = WhatNowCharacter, quests, C_QuestLog
    local oldItem, oldEnum, oldTooltip, oldLocale = C_Item, Enum, GameTooltip, GetLocale
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    local stew = { id = 38, title = "Westfall Stew", map = 90001, ready = false }
    local names = {
        [729] = "Stringy Vulture Meat", [730] = "Murloc Eye", [731] = "Goretusk Snout", [732] = "Okra",
        [829] = "Red Leather Bandana", [5087] = "Plainstrider Beak",
        [5062] = "Raptor Head", [15043] = "Plagueland Termites",
    }
    local function objective(item, count, required, order)
        local progress = count .. "/" .. required
        local label = names[item]
        if order == "prefix" then label = progress .. " " .. label
        elseif order ~= "name" then label = label .. ": " .. progress end
        return { type = "item", text = label, numFulfilled = count, numRequired = required,
            finished = count == required }
    end
    local rows = { objective(731, 1, 3), objective(729, 3, 3),
        objective(732, 0, 3, "prefix"), objective(730, 3, 3, "name") }
    local locale, cached = "enUS", true
    quests, WhatNowCharacter = {stew}, nil
    Enum = setmetatable({ QuestFrequency = { Default = 0 } }, { __index = oldEnum or {} })
    GetLocale = function() return locale end
    C_Item = {
        GetItemNameByID = function(id) if cached then return names[id] end end,
        GetItemIconByID = function(id) if names[id] then return 60000 + id end end,
    }
    C_QuestLog = setmetatable({}, { __index = oldLog })
    C_QuestLog.GetInfo = function(index)
        local info = oldLog.GetInfo(index)
        info.frequency = Enum.QuestFrequency.Default
        return info
    end
    C_QuestLog.GetQuestObjectives = function(id) if id == stew.id then return rows end end
    local tooltip = frame("Tooltip")
    function tooltip:SetOwner(owner) self.owner = owner end
    function tooltip:GetOwner() return self.owner end
    function tooltip:ClearLines() self.item = nil end
    function tooltip:NumLines() return self.item and 1 or 0 end
    function tooltip:SetItemByID(item) self.item = item end
    function tooltip:AddLine() end
    GameTooltip = tooltip

    local update = boot()
    local icon = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(icon.target.item == 731 and icon.art.texture == 60731,
        "The active Westfall Stew objective should identify the unfinished Goretusk Snout")
    assert(hud() == "Collect quest items" and not detailsShown())
    icon.scripts.OnEnter(icon)
    assert(tooltip.item == 731 and not detailsShown())
    rows[1] = objective(731, 3, 3)
    update("QUEST_ITEM_UPDATE")
    assert(icon.target.item == 732 and tooltip.item == 732 and icon.art.texture == 60732)

    rows[3].text = "1/3 Okra"
    update("QUEST_LOG_UPDATE")
    assert(not icon.target.item and not tooltip.item)
    rows[3] = objective(732, 0, 3)
    rows[5] = objective(732, 0, 3)
    update("QUEST_LOG_UPDATE")
    assert(not icon.target.item and not tooltip.item)
    rows[5], rows[3].type = nil, "monster"
    update("QUEST_LOG_UPDATE")
    assert(not icon.target.item and not tooltip.item)
    rows[3] = objective(732, 0, 2)
    update("BAG_UPDATE_DELAYED")
    assert(not icon.target.item and not tooltip.item)
    rows[3] = objective(732, 0, 3)
    cached = false
    update("ITEM_DATA_LOAD_RESULT")
    assert(icon.target.item == 732 and tooltip.item == 732)
    locale = "frFR"
    update("QUEST_LOG_UPDATE")
    assert(not icon.target.item and not tooltip.item)
    locale, cached = "enUS", true
    update = boot()
    icon = assert(namedFrame("WhatNowObjectiveIcon"))
    local key = assert(WhatNowCharacter.accepted[stew.id].key)
    assert(icon.target.item == 732 and not WhatNowCharacter.progress[key])
    rows[3] = objective(732, 3, 3)
    update("QUEST_LOG_UPDATE")
    assert(not icon.target.item and not WhatNowCharacter.progress[key])
    stew.ready = true
    update("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and icon.target.turnIn and not icon.target.item)
    assert(not WhatNowCharacter.progress[key])
    quests = {}
    update("QUEST_TURNED_IN", stew.id)
    assert(WhatNowCharacter.progress[key].client and not icon:IsShown())

    local singleProfiles = {
        {153, "Red Leather Bandanas", 829, 15},
        {844, "Plainstrider Menace", 5087, 7},
        {869, "Raptor Thieves", 5062, 12},
        {5901, "A Plague Upon Thee", 15043, 100},
        {5903, "A Plague Upon Thee", 15043, 100},
    }
    for _, profile in ipairs(singleProfiles) do
        stew.id, stew.title, stew.ready = profile[1], profile[2], false
        quests, WhatNowCharacter = {stew}, nil
        rows = { objective(profile[3], 0, profile[4]) }
        if profile[3] == 15043 then
            rows[2] = { type = "item", text = "Empty Termite Jar: 1/1",
                numFulfilled = 1, numRequired = 1, finished = true }
        end
        update = boot()
        icon = assert(namedFrame("WhatNowObjectiveIcon"))
        assert(icon.target.item == profile[3] and icon.art.texture == 60000 + profile[3])
    end
    stew.id = 900159
    update("QUEST_LOG_UPDATE")
    assert(not icon.target.item, "An unreviewed quest must not inherit an item from similar objective text")

    WhatNowCharacter, quests, C_QuestLog = oldSave, oldQuests, oldLog
    C_Item, Enum, GameTooltip, GetLocale = oldItem, oldEnum, oldTooltip, oldLocale
    app, frames, SlashCmdList.WHATNOW = oldApp, oldFrames, oldSlash
    print("PASS current quest collection icons and tooltips follow confirmed missing items through reload and hand-in")
end

do
    local oldSave, oldQuests, oldLog = WhatNowCharacter, quests, C_QuestLog
    local oldOffer, oldPane, oldID = C_QuestOffer, QuestFrameProgressPanel, GetQuestID
    local oldItemCount, oldItem, oldLink, oldHidden = GetNumQuestItems, GetQuestItemInfo, GetQuestItemLink, IsQuestItemHidden
    local oldEnum, oldTooltip, oldPosition = Enum, GameTooltip, C_Map.GetPlayerMapPosition
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    local first = { id = 900163, title = "Synthetic crystal collection", map = 90001, ready = false }
    local other = { id = 900164, title = "Synthetic separate collection", map = 90001, ready = false }
    local shards = {
        {id = 92801, name = "Cristal clair", icon = 69801, count = 3, link = "item:92801:1:0"},
        {id = 92802, name = "Cristal sombre", icon = 69802, count = 3, link = "item:92802:5:0"},
    }
    local function objective(item, count)
        return { text = item.name .. ": " .. count .. "/3", type = "item",
            numFulfilled = count, numRequired = 3, finished = count == 3 }
    end
    local rows = {objective(shards[2], 0), objective(shards[1], 2)}
    local panelID, position = first.id, 0.4
    local visible, hideAll, hiddenIndex, replacePane, linkReads = false, false, nil, false, 0
    quests, WhatNowCharacter = {first}, nil
    Enum = setmetatable({ QuestFrequency = { Default = 0 } }, { __index = oldEnum or {} })
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local info = oldLog.GetInfo(index)
            info.frequency = Enum.QuestFrequency.Default
            return info
        end,
        GetQuestObjectives = function() return rows end,
    }, { __index = oldLog })
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return position, 0.5 end } end
    QuestFrameProgressPanel = { IsVisible = function() return visible end }
    GetQuestID = function() return panelID end
    C_QuestOffer = { GetHideRequiredItems = function() return hideAll end }
    IsQuestItemHidden = function(index) return index == hiddenIndex and 1 or 0 end
    GetNumQuestItems = function() return #shards end
    GetQuestItemInfo = function(kind, index)
        assert(visible and not hideAll and kind == "required" and index ~= hiddenIndex)
        local item = shards[index]
        return item.name, item.icon, item.count, 1, true, item.id
    end
    GetQuestItemLink = function(kind, index)
        assert(visible and not hideAll and kind == "required" and index ~= hiddenIndex)
        linkReads = linkReads + 1
        if replacePane then panelID = other.id end
        return shards[index].link
    end
    local tooltip = frame("Tooltip")
    function tooltip:SetOwner(owner) self.owner = owner end
    function tooltip:GetOwner() return self.owner end
    function tooltip:ClearLines() self.link = nil end
    function tooltip:NumLines() return self.link and 1 or 0 end
    function tooltip:SetHyperlink(link) self.link = link end
    function tooltip:AddLine() end
    GameTooltip = tooltip

    local update = boot()
    local icon = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(not icon.target.item and linkReads == 0)
    visible = true
    update("QUEST_PROGRESS")
    assert(icon.target.item == shards[2].id and icon.art.texture == shards[2].icon
        and icon.target.itemLink == shards[2].link,
        "The current native pane should identify the first unfinished item in journal order")
    assert(hud() == "Collect quest items" and not detailsShown())
    icon.scripts.OnEnter(icon)
    assert(tooltip.link == shards[2].link)

    visible, position = false, 0.2
    local capturedReads = linkReads
    update("QUEST_FINISHED")
    assert(hud() == "Go to destination" and tooltip.link == shards[2].link and linkReads == capturedReads)
    rows[1] = objective(shards[2], 3)
    update("QUEST_ITEM_UPDATE")
    assert(icon.target.item == shards[1].id and tooltip.link == shards[1].link and linkReads == capturedReads)
    rows[2] = objective(shards[1], 2)
    rows[2].numRequired = 4
    update("QUEST_LOG_UPDATE")
    assert(not icon.target.item and not tooltip.link)
    rows[2] = objective(shards[1], 2)

    visible, hideAll = true, true
    update("QUEST_PROGRESS")
    assert(linkReads == capturedReads and not icon.target.item)
    hideAll, hiddenIndex = false, 1
    update("QUEST_ITEM_UPDATE")
    assert(linkReads == capturedReads and not icon.target.item)
    visible, hiddenIndex = false, nil
    update("QUEST_FINISHED")
    assert(not icon.target.item, "Hidden requirements must invalidate the earlier link for this occurrence")

    visible, replacePane = true, true
    update("QUEST_PROGRESS")
    assert(not icon.target.item, "A pane that changes quest during the read must not provide a link")
    replacePane, panelID = false, first.id
    shards[1].link = "item:92802:7:0"
    update("QUEST_ITEM_UPDATE")
    assert(not icon.target.item, "A newer link must match the exact native required item")
    shards[1].link = "item:92801:7:0"
    update("QUEST_ITEM_UPDATE")
    assert(tooltip.link == shards[1].link)
    visible = false
    update("QUEST_FINISHED")

    quests = {first, other}
    SlashCmdList.WHATNOW("later")
    assert(icon.target.title == other.title and not icon.target.item,
        "The same journal text on another accepted quest must not inherit its link")
    SlashCmdList.WHATNOW("restore")
    SlashCmdList.WHATNOW("later")
    assert(icon.target.itemLink == shards[1].link)
    local oldOccurrence = WhatNowCharacter.accepted[first.id].key
    quests = {}
    update("QUEST_REMOVED", first.id)
    quests = {first}
    update("QUEST_ACCEPTED", first.id)
    assert(not icon.target.item and WhatNowCharacter.accepted[first.id].key ~= oldOccurrence)

    visible, position = true, 0.4
    update("QUEST_PROGRESS")
    assert(icon.target.itemLink == shards[1].link)
    visible = false
    update("QUEST_FINISHED")
    update = boot()
    icon = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(not icon.target.item and not WhatNowCharacter.progress[WhatNowCharacter.accepted[first.id].key])
    first.ready = true
    update("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and icon.target.turnIn and not icon.target.item)

    WhatNowCharacter, quests, C_QuestLog = oldSave, oldQuests, oldLog
    C_QuestOffer, QuestFrameProgressPanel, GetQuestID = oldOffer, oldPane, oldID
    GetNumQuestItems, GetQuestItemInfo, GetQuestItemLink, IsQuestItemHidden = oldItemCount, oldItem, oldLink, oldHidden
    Enum, GameTooltip, C_Map.GetPlayerMapPosition = oldEnum, oldTooltip, oldPosition
    app, frames, SlashCmdList.WHATNOW = oldApp, oldFrames, oldSlash
    print("PASS native quest giver collection links follow current journal progress and one accepted occurrence")
end

do
    local before, oldQuests, oldLog, oldEnum, oldItem = WhatNowCharacter, quests, C_QuestLog, Enum, C_Item
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    local oldOffer, oldPane, oldID = C_QuestOffer, QuestFrameProgressPanel, GetQuestID
    local oldCount, oldInfo, oldLink, oldHidden = GetNumQuestItems, GetQuestItemInfo, GetQuestItemLink, IsQuestItemHidden
    local oldGroup = GetNumGroupMembers
    local first = { id = 900279, title = "Synthetic cloth delivery", map = 90001, ready = true }
    local second = { id = 900280, title = "Synthetic other delivery", map = 90001, ready = true }
    local item, stock, panel, concealed, race = 2589, 3, first.id, false, false
    local function linked() return panel ~= nil end
    quests, WhatNowCharacter = {first, second}, nil
    Enum = setmetatable({ QuestFrequency = { Default = 0 } }, { __index = oldEnum or {} })
    GetNumGroupMembers = function() return 0 end
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local info = oldLog.GetInfo(index)
            info.frequency = 0
            return info
        end,
        GetQuestObjectives = function()
            return { { type = "item", numFulfilled = 3, numRequired = 3, finished = true } }
        end,
    }, { __index = oldLog })
    C_Item = setmetatable({
        GetItemCount = function(id, bank, uses, reagent, account)
            if id ~= item then return 0 end
            assert(bank == false and uses == false and reagent == false and account == false)
            return stock
        end,
    }, { __index = oldItem or {} })
    QuestFrameProgressPanel = { IsVisible = linked }
    C_QuestOffer = { GetHideRequiredItems = function() return concealed end }
    GetQuestID, GetNumQuestItems = function() return panel end, function() return 1 end
    IsQuestItemHidden = function() return 0 end
    GetQuestItemInfo = function() return "Linen Cloth", 6001, 3, 1, true, item end
    GetQuestItemLink = function()
        if race then panel = second.id end
        return "item:" .. item
    end
    local event = boot()
    local plan, decide = nil, app.Planner.plan
    app.Planner.plan = function(...) plan = decide(...) return plan end
    event("QUEST_PROGRESS")
    local firstKey = assert(WhatNowCharacter.accepted[first.id]).key
    local secondKey = assert(WhatNowCharacter.accepted[second.id]).key
    panel = second.id
    event("QUEST_PROGRESS")
    panel = nil
    event("QUEST_FINISHED")
    assert(plan.current.key == firstKey and not plan.next and plan.reservations["bag:2589"] == 3,
        "One visible stack must fund only one ready turn-in")
    stock = 6
    event("BAG_UPDATE_DELAYED")
    assert(plan.next.key == secondKey and plan.reservations["bag:2589"] == 6 and plan.sharedQuestStop)
    SlashCmdList.WHATNOW("bind")
    SlashCmdList.WHATNOW("finish bind next")
    assert(WhatNowCharacter.finish and WhatNowCharacter.finish.first == firstKey
        and plan.next and plan.next.key == secondKey, "A funded paired return should keep its next hand-in")
    stock = 3
    event("BAG_UPDATE_DELAYED")
    assert(not plan.next and plan.reservations["bag:2589"] == 3 and not WhatNowCharacter.progress[firstKey])
    SlashCmdList.WHATNOW("finish auto")
    local capture = app.Character.capture
    app.Character.capture = function(snapshot, state, context)
        capture(snapshot, state, context)
        snapshot.recipes = { [2963] = { ready = true, outputRoom = 20 } }
    end
    WhatNowCharacter.craft = { id = 2963, target = 1, output = 2996, key = "stock:1" }
    SlashCmdList.WHATNOW("pin")
    stock = 4
    event("BAG_UPDATE_DELAYED")
    assert(plan.current.key == firstKey and not plan.next and plan.reservations["bag:2589"] == 3)
    stock = 5
    event("BAG_UPDATE_DELAYED")
    assert(plan.next.key == "stock:1" and plan.next.label == "Craft items" and plan.reservations["bag:2589"] == 5)
    WhatNowCharacter.craft = nil
    SlashCmdList.WHATNOW("keep 2589 3")
    assert(plan.current.key == firstKey and plan.current.label == "Check quest items" and not plan.reservations["bag:2589"])
    SlashCmdList.WHATNOW("keep 2589 0")
    stock = secret
    event("BAG_UPDATE_DELAYED")
    assert(plan.current.label == "Check quest items" and not plan.reservations["bag:2589"])
    stock, panel, concealed = 6, first.id, true
    event("QUEST_PROGRESS")
    assert(plan.current.label == "Check quest items" and plan.next.key == secondKey
        and plan.reservations["bag:2589"] == 3)
    concealed, race = false, true
    event("QUEST_PROGRESS")
    assert(plan.current.label == "Check quest items", "A changed pane cannot authorize the otherwise blocked hand-in")
    race, panel = false, first.id
    event("QUEST_PROGRESS")
    assert(plan.current.label == "Turn in quest" and plan.reservations["bag:2589"] == 6)
    panel, quests, stock = nil, {second}, 3
    event("QUEST_TURNED_IN", first.id)
    assert(WhatNowCharacter.progress[firstKey].client and not WhatNowCharacter.progress[secondKey])
    assert(plan.current.key == secondKey and plan.reservations["bag:2589"] == 3)
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.progress[firstKey].client and not WhatNowCharacter.progress[secondKey])
    end

    WhatNowCharacter, quests, C_QuestLog, Enum, C_Item = before, oldQuests, oldLog, oldEnum, oldItem
    C_QuestOffer, QuestFrameProgressPanel, GetQuestID = oldOffer, oldPane, oldID
    GetNumQuestItems, GetQuestItemInfo, GetQuestItemLink, IsQuestItemHidden = oldCount, oldInfo, oldLink, oldHidden
    GetNumGroupMembers = oldGroup
    app, frames, SlashCmdList.WHATNOW = oldApp, oldFrames, oldSlash
    print("PASS exact hand-ins and craft share one unprotected bag ledger through limits, receipts and rollback")
end

do
    local before, oldQuests, oldLog, oldEnum, oldFaction = WhatNowCharacter, quests, C_QuestLog, Enum, UnitFactionGroup
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    local theolen = { id = 5382, title = "Doctor Theolen Krastinov, the Butcher", ready = false }
    local tagged = { id = 900282, title = "Synthetic dungeon tag", ready = false }
    local blocked = { id = 900283, title = "Synthetic journal entry without a point", ready = false }
    local actionable = { id = 900284, title = "Synthetic ready local turn-in", ready = true, map = 90001 }
    Enum = setmetatable({ QuestFrequency = { Default = 0 }, QuestTag = { Dungeon = 81 } }, { __index = oldEnum or {} })
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local info = oldLog.GetInfo(index)
            info.frequency = 0
            return info
        end,
        GetQuestTagInfo = function(id) if id == tagged.id then return { tagID = 81 } end end,
    }, { __index = oldLog })
    for _, faction in ipairs({"Alliance", "Horde"}) do
        UnitFactionGroup = function() return faction end
        quests, WhatNowCharacter = {theolen, blocked}, nil
        local event = boot()
        SlashCmdList.WHATNOW("content pve")
        assert(hud() == "No verified task", "PvE Auto needs a purpose or confirmed group before recommending ordinary group preparation")
        SlashCmdList.WHATNOW("goal quests")
        local label, place = hud()
        assert(label == "Prepare dungeon" and place == "Scholomance" and not namedFrame("WhatNowDirectionArrow"):IsShown(),
            "Theolen is a group objective for both factions even without a native tag")
        quests = {tagged}
        event("QUEST_LOG_UPDATE")
        SlashCmdList.WHATNOW("goal dungeons")
        assert(hud() == "Prepare dungeon", "Readable native dungeon tags must prevent solo advice")
        SlashCmdList.WHATNOW("goal auto")
        assert(hud() == "No verified task", "A native Dungeon tag alone does not establish a purpose in PvE Auto")
        quests = {blocked}
        event("QUEST_LOG_UPDATE")
        assert(hud() == "No verified task")
        quests = {blocked, actionable}
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Turn in quest")
        SlashCmdList.WHATNOW("details")
        local summary = assert(namedFrame("WhatNowDetailsSummary"))
        local extra = assert(namedFrame("WhatNowDetailsExtra"))
        assert(summary.text:find("Current|r\nTurn in quest", 1, true) and summary.text:find("Why|r", 1, true)
            and not summary.text:find("Next|r", 1, true) and summary.fontHeight >= 14 and summary.spacing == 3)
        assert(not extra:IsShown() and extra.text:find("Evidence", 1, true))
        SlashCmdList.WHATNOW("detailmore")
        assert(extra:IsShown() and hud() == "Turn in quest")
        quests = {blocked}
        event("QUEST_LOG_UPDATE")
        assert(not extra:IsShown() and hud() == "No verified task")
        SlashCmdList.WHATNOW("goal quests")
        assert(hud() == "Check quest log", "An explicit quest choice can still review an accepted entry")
    end
    WhatNowCharacter, quests, C_QuestLog, Enum, UnitFactionGroup = before, oldQuests, oldLog, oldEnum, oldFaction
    app, frames, SlashCmdList.WHATNOW = oldApp, oldFrames, oldSlash
    print("PASS PvE group classification and qualified Auto advice with concise optional Details")
end

do
    local before, oldQuests, oldLog, oldMap = WhatNowCharacter, quests, C_QuestLog, C_Map
    local oldFaction, oldFacing = UnitFactionGroup, GetPlayerFacing
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    local map, x, y = 1455, 0.41, 0.272
    local stage = { id = 96913, title = "Field of Honor: Week 2", ready = false }
    local unrelated = { id = 99001, title = "A synthetic unrelated quest", ready = false }
    local count, competingObjective, faction = 0, false, "Alliance"
    UnitFactionGroup = function() return faction end
    GetPlayerFacing = function() return 0 end
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
    }, { __index = oldMap })
    C_QuestLog = setmetatable({
        GetQuestTagInfo = function() return nil end,
        IsComplete = function() return false end,
        GetNextWaypoint = function(id) if id == stage.id then return 1460, 0.4, 0.5 end end,
        GetQuestObjectives = function(id)
            if id ~= stage.id then return end
            local rows = {{ text = count .. "/3 Complete 3 Warsong Gulch Battlegrounds",
                finished = count == 3, numFulfilled = count, numRequired = 3 }}
            if competingObjective then rows[2] = { text = "Synthetic unfinished objective", finished = false } end
            return rows
        end,
    }, { __index = oldLog })
    local exchanges = {
        { faction = "Alliance", id = 8371, title = "Concerted Efforts", nextID = 8375, nextTitle = "Remember Alterac Valley" },
        { faction = "Horde", id = 8388, title = "For Great Honor", nextID = 8387, nextTitle = "Invaders of Alterac Valley" },
    }
    for _, exchange in ipairs(exchanges) do
        faction, map, x, count, competingObjective = exchange.faction, 1455, 0.41, 0, true
        local mark = { id = exchange.id, title = exchange.title, ready = false }
        local nextMark = { id = exchange.nextID, title = exchange.nextTitle, ready = false }
        WhatNowCharacter, quests, stage.ready = nil, { stage, mark, nextMark, unrelated }, false
        local event = boot()
        SlashCmdList.WHATNOW("content pvp")
        local key = assert(WhatNowCharacter.accepted[stage.id].key)
        WhatNowCharacter.current = WhatNowCharacter.accepted[mark.id].key
        count, competingObjective = 3, false
        event("QUEST_LOG_UPDATE")
        local label, destination = hud()
        local arrow = assert(namedFrame("WhatNowDirectionArrow"))
        assert(label == "Return to Wizzik" and destination == "Wizzik Dustfizz" and not arrow:IsShown(),
            "A finished Warsong stage must displace the sticky mark exchange and name the destination before quest readiness")
        assert(not detailsShown() and not WhatNowCharacter.progress[key], "3/3 establishes neither readiness nor reward receipt")
        SlashCmdList.WHATNOW("details")
        local card = namedFrame("WhatNowPvPObjective")
        assert(card:IsShown() and card.progress:GetText() == "3/3")
        SlashCmdList.WHATNOW("details")

        map = 1446
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Return to Wizzik" and arrow:IsShown(), "Use the Gadgetzan bearing when the player reaches Tanaris")
        x, competingObjective = 0.519, true
        event("QUEST_LOG_UPDATE")
        assert(hud() ~= "Check turn-in", "An unfinished second objective cannot establish stage completion")
        competingObjective = false
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check turn-in" and not arrow:IsShown() and not WhatNowCharacter.progress[key])
        stage.ready = true
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[key])
        quests = { mark, nextMark, unrelated }
        event("QUEST_TURNED_IN", stage.id)
        assert(WhatNowCharacter.progress[key].client and hud() ~= "Check quest log", "The reward must retire the exact stage")
        SlashCmdList.WHATNOW("content pve")
        SlashCmdList.WHATNOW("goal quests")
        assert(hud() ~= "Review PvP marks", "These mark exchanges are PvP for either faction, even without a quest tag")
        SlashCmdList.WHATNOW("content pvp")
        assert(hud() == "Review PvP marks" and not arrow:IsShown(), "An explicit quest goal can review the mark exchange safely")
    end
    WhatNowCharacter, quests, C_QuestLog, C_Map = before, oldQuests, oldLog, oldMap
    UnitFactionGroup, GetPlayerFacing = oldFaction, oldFacing
    app, frames, SlashCmdList.WHATNOW = oldApp, oldFrames, oldSlash
    print("PASS finished Warsong stage, verified Wizzik return, separate reward and faction mark exchange review")
end

do
    local oldState, oldQuests, oldApp, oldFrames, oldSlash, oldCash = WhatNowCharacter, quests, app, frames, SlashCmdList.WHATNOW, cash
    local names = { "C_Map", "C_QuestLog", "C_TaxiMap", "Enum", "GetPlayerFacing", "GetTaxiMapID",
        "TaxiNodeCost", "UnitFactionGroup", "WorldMapFrame", "MapCanvasDataProviderMixin", "CreateFromMixins" }
    local old = {}
    for _, name in ipairs(names) do old[name] = _G[name] end
    local map, x, y, fee, faction = 1437, 0.16, 0.638, nil, "Alliance"
    local function at(px, py) return { GetXY = function() return px, py end } end
    local stage = { id = 96913, title = "Field of Honor: Week 2", ready = true }
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() if map then return at(x, y) end end,
        GetMapInfoAtPosition = function() return { mapID = 1437, mapType = 3 } end,
        GetWorldPosFromMapPos = function(_, point) return 0, point end,
        GetMapPosFromWorldPos = function(_, point, target) return target, point end,
    }, { __index = old.C_Map })
    C_QuestLog = setmetatable({ GetRequiredMoney = function() return fee end }, { __index = old.C_QuestLog })
    UnitFactionGroup = function() return faction end
    GetPlayerFacing = function() return 0 end
    cash, quests, WhatNowCharacter = 1000, {stage}, nil
    local event = boot()
    local arrow = assert(namedFrame("WhatNowDirectionArrow"))
    local function expect(label, destination, bearing)
        local action, name = hud()
        assert(action == label and name == destination and arrow:IsShown() == bearing,
            "Expected " .. label .. " at " .. destination .. ", got " .. action .. " at " .. tostring(name))
    end
    expect("Check boat", "Menethil Harbor", true)
    local key = WhatNowCharacter.accepted[stage.id].key
    assert(not detailsShown() and not WhatNowCharacter.progress[key])
    local canvas = frame("MapCanvas")
    canvas:SetSize(1000, 1000)
    local provider, mapView = nil, map
    WorldMapFrame = frame("Map")
    WorldMapFrame.GetMapID = function() return mapView end
    WorldMapFrame.GetCanvas = function() return canvas end
    WorldMapFrame.AddDataProvider = function(self, value)
        provider = value
        value.GetMap = function() return self end
        value:RefreshAllData()
    end
    MapCanvasDataProviderMixin, CreateFromMixins = {}, function() return {} end
    event("QUEST_LOG_UPDATE")
    local pin = assert(namedFrame("WhatNowWorldWaypoint"))
    assert(pin:IsShown() and pin.points.CENTER[3] == 47)
    SlashCmdList.WHATNOW("details")
    local detail = namedFrame("WhatNowDetailsSummary"):GetText()
    assert(detail:find("Theramore docks", 1, true) and detail:find("Hand in to Wizzik Dustfizz in Gadgetzan, Tanaris", 1, true))
    SlashCmdList.WHATNOW("details")
    x = 0.047
    event("PLAYER_STOPPED_MOVING")
    expect("Check boat", "Menethil Harbor", false)
    assert(pin:IsShown(), "The boarding point remains readable on the world map without a local bearing")
    map, mapView = nil, 1446
    event("ZONE_CHANGED_NEW_AREA")
    expect("Return to Wizzik", "Wizzik Dustfizz", false)
    provider:RefreshAllData()
    assert(pin:IsShown() and pin.points.CENTER[3] == 519 and not WhatNowCharacter.progress[key])

    map, x, y = 1445, 0.7173, 0.5666
    event("ZONE_CHANGED_NEW_AREA")
    expect("Check flight", "Theramore, Dustwallow Marsh", true)
    map, x, y = 1453, 0.35, 0.60
    event("ZONE_CHANGED_NEW_AREA")
    expect("Check boat", "Stormwind Harbor", true)
    map, x, y = 1439, 0.3053, 0.4088
    event("ZONE_CHANGED_NEW_AREA")
    expect("Check flight", "Auberdine, Darkshore", true)
    map, x, y = 1434, 0.33, 0.73
    event("ZONE_CHANGED_NEW_AREA")
    expect("Check boat", "Booty Bay docks", true)
    map, x, y = 1413, 0.685, 0.388
    event("ZONE_CHANGED_NEW_AREA")
    expect("Check flight", "Ratchet, The Barrens", true)

    Enum = setmetatable({ FlightPathFaction = { Alliance = 2, Horde = 1, Neutral = 0 },
        FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 }, UIMapType = { Zone = 3 } }, { __index = old.Enum })
    GetTaxiMapID, TaxiNodeCost = function() return 1415 end, function() return 32 end
    local available = true
    C_TaxiMap = {
        GetAllTaxiNodes = function()
            return {
                { nodeID = 6, name = "Ironforge", state = 0 },
                { nodeID = 7, name = "Menethil Harbor", state = available and 1 or 2, slotIndex = 3,
                    position = at(0.0952, 0.5966), useSpecialIcon = false, isMapLayerTransition = false },
            }
        end,
        GetTaxiNodesForMap = function(current)
            if current == 1455 then
                return {{ nodeID = 6, name = "Ironforge", faction = 2, position = at(0.5589, 0.4787), isUndiscovered = false }}
            end
        end,
    }
    map, x, y = 1455, 0.2, 0.3
    event("ZONE_CHANGED_NEW_AREA")
    expect("Check flight", "Ironforge", true)
    event("TAXIMAP_OPENED")
    expect("Take flight", "Menethil Harbor", false)
    assert(WhatNowCharacter.flight.reservation.id == 7 and WhatNowCharacter.flight.allowance == 100)
    available = false
    event("TAXI_NODE_STATUS_CHANGED")
    assert(not WhatNowCharacter.flight.reservation and not WhatNowCharacter.progress[key])
    event("TAXIMAP_CLOSED")
    C_TaxiMap = old.C_TaxiMap

    faction, map, x, y = "Horde", 1434, 0.36, 0.3045
    event("ZONE_CHANGED_NEW_AREA")
    expect("Check zeppelin", "Grom'gol zeppelin tower", true)
    map, x, y = 1411, 0.510, 0.139
    event("ZONE_CHANGED_NEW_AREA")
    expect("Check flight", "Orgrimmar, Durotar", true)
    map, x, y = 1437, 0.16, 0.638
    event("ZONE_CHANGED_NEW_AREA")
    expect("Return to Wizzik", "Wizzik Dustfizz", false)
    for _, side in ipairs({"Alliance", "Horde"}) do
        faction, map, x, y = side, 2548, 0.72, 0.5461
        event("ZONE_CHANGED_NEW_AREA")
        expect("Check boat", "Powderfuse Port", true)
        map, x, y = 1446, 0.6858, 0.2299
        event("ZONE_CHANGED_NEW_AREA")
        expect("Return to Wizzik", "Wizzik Dustfizz", true)
    end
    fee, x, y = 0, 0.519, 0.272
    event("QUEST_LOG_UPDATE")
    expect("Turn in quest", "Wizzik Dustfizz", false)
    assert(not WhatNowCharacter.progress[key], "The route cannot confirm the quest reward")
    quests = {}
    event("QUEST_TURNED_IN", stage.id)
    assert(WhatNowCharacter.progress[key].client and not arrow:IsShown())
    for _, name in ipairs(names) do _G[name] = old[name] end
    WhatNowCharacter, quests, app, frames, SlashCmdList.WHATNOW, cash = oldState, oldQuests, oldApp, oldFrames, oldSlash, oldCash
    print("PASS Gadgetzan boarding, onward arrows, flight offer, world pin and separate hand-in")
end

do
    local oldState, oldQuests, oldClass = WhatNowCharacter, quests, class
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    local names = { "UnitFactionGroup", "GetInventorySlotInfo", "GetInventoryItemLink", "ItemLocation", "C_Item", "C_Map",
        "GetNumGroupMembers", "IsInRaid", "IsInInstance", "GetInstanceInfo", "UnitGUID", "UnitIsDeadOrGhost", "GetServerTime" }
    local originals = {}
    for _, name in ipairs(names) do originals[name] = _G[name] end
    local faction, map, size, instanceMap, listing, creature, defeated = "Alliance", 1423, 0
    local carried, stored, worn = {}, {}, {}
    local slots = { HeadSlot = 1, ShoulderSlot = 3, ChestSlot = 5, WaistSlot = 6, LegsSlot = 7, FeetSlot = 8,
        WristSlot = 9, HandsSlot = 10, Finger0Slot = 11, Finger1Slot = 12 }
    quests = {{ id = 5382, title = "Doctor Theolen Krastinov, the Butcher", ready = false }}
    UnitFactionGroup = function() return faction end
    GetInventorySlotInfo = function(slot) return slots[slot] end
    GetInventoryItemLink = function(_, slot) return worn[slot] end
    ItemLocation = { CreateFromEquipmentSlot = function(_, slot) return slot end }
    C_Item = setmetatable({
        DoesItemExist = function(slot) return worn[slot] ~= nil end,
        GetItemCount = function(id, bank)
            local count = carried[id]
            if count == secret then return count end
            return (count or 0) + (bank and stored[id] or 0)
        end,
    }, { __index = originals.C_Item or {} })
    C_Map = setmetatable({ GetBestMapForUnit = function() return map end }, { __index = originals.C_Map })
    GetNumGroupMembers = function() return size end
    IsInRaid = function() return false end
    IsInInstance = function() return instanceMap ~= nil, instanceMap and "party" or "none" end
    GetInstanceInfo = function() return "Synthetic dungeon", "party", 1, nil, nil, nil, nil, instanceMap, nil, listing end
    UnitGUID = function(unit)
        if unit == "target" and creature then return "Creature-0-0-0-0-" .. creature .. "-AABBCC" end
    end
    UnitIsDeadOrGhost = function(unit) if unit == "target" then return defeated == true end return false end
    GetServerTime = function() return 1800000000 end

    local function journalShows(value)
        local panel = assert(namedFrame("WhatNowJournal"))
        assert(panel:IsShown(), "The Dungeon Set checklist should open in the Journal")
        for _, object in ipairs(frames) do
            if object.text and object.text:find(value, 1, true) then
                local parent = object.parent
                while parent and parent ~= panel do parent = parent.parent end
                if parent then return true end
            end
        end
    end

    local expectations = {
        DRUID = { "Wildheart Raiment", 16706 }, HUNTER = { "Beaststalker Armor", 16674 },
        MAGE = { "Magister's Regalia", 16688 }, PALADIN = { "Lightforge Armor", 16726 },
        PRIEST = { "Vestments of the Devout", 16690 }, ROGUE = { "Shadowcraft Armor", 16721 },
        SHAMAN = { "The Elements", 16666 }, WARLOCK = { "Dreadmist Raiment", 16700 },
        WARRIOR = { "Battlegear of Valor", 16730 },
    }
    for _, side in ipairs({ "Alliance", "Horde" }) do
        faction = side
        for token, expected in pairs(expectations) do
            class, WhatNowCharacter, worn[5] = token, nil, "item:" .. expected[2]
            stored[16675], carried[16676] = token == "HUNTER" and 1 or nil, token == "HUNTER" and secret or nil
            boot()
            assert(not namedFrame("WhatNowJournal"), "Checklist is hidden at login")
            SlashCmdList.WHATNOW("content pve")
            assert(hud() == "Review dungeon set")
            SlashCmdList.WHATNOW("sets")
            assert(journalShows(expected[1]) and journalShows("Equipped"))
            local count = 0
            for _, object in ipairs(frames) do
                if object.target and object.target.item and object.target.itemTexture and object.parent.select then
                    count = count + 1
                end
            end
            assert(count == (token == "HUNTER" and 5 or 7), "The other pieces are individually sourced and selectable")
            if token == "HUNTER" then assert(journalShows("In bank") and journalShows("Unknown")) end
        end
    end
    print("PASS full Dungeon Set 1 checklist for nine classes and both factions with observed equipped, banked and unknown pieces")

    quests = {}
    class, WhatNowCharacter, worn[5], carried, stored = "HUNTER", nil, nil, {}, {}
    local event = boot()
    SlashCmdList.WHATNOW("sets")
    assert(journalShows("Beaststalker's Boots") and journalShows("Nerub'enkan") and journalShows("Stratholme Undead"))
    SlashCmdList.WHATNOW("content pvp")
    assert(not namedFrame("WhatNowJournalFollowSet"):IsShown())
    SlashCmdList.WHATNOW("followset 16675")
    assert(not WhatNowCharacter.prefs.goal, "PvP keeps the guide browsable without starting PvE")
    SlashCmdList.WHATNOW("content pve")
    for _, object in ipairs(frames) do
        if object.target and object.target.item == 16675 and object.parent.select then
            object.scripts.OnClick(object)
            break
        end
    end
    local follow = assert(namedFrame("WhatNowJournalFollowSet"))
    assert(follow.text == "Follow piece")
    follow.scripts.OnClick(follow)
    assert(WhatNowCharacter.prefs.setItem == 16675 and hud() == "Prepare dungeon group")
    local arrow = assert(namedFrame("WhatNowDirectionArrow"))
    size = 5
    event("GROUP_ROSTER_UPDATE")
    assert(not arrow:IsShown(), "Party size alone must not start a set route")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Reach main gate" and arrow:IsShown(), "The public Stratholme approach follows a confirmation")
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check dungeon time" and not arrow:IsShown(), "An unknown dungeon duration cannot start within a timed window")
    local position = { map = map, x = 0.4, y = 0.5, width = 1000, height = 1000 }
    local snapshot = { revision = 1, compatible = true, serverTime = GetServerTime(), facts = {
        unsafe = app.Evidence.observed(false, "Safe synthetic player", 1),
        position = app.Evidence.observed(position, "Synthetic position", 1),
    } }
    local timedRun = { key = "set:16675", sessionWork = "dungeon", goal = "sets", title = "Stratholme", priority = 2 }
    local handIn = { key = "weekly:same-stop", goal = "dungeons", content = "pve", phase = "turnIn", priority = 3,
        point = position, resetIn = 80, resetKind = "weekly" }
    local plan = app.Planner.plan(WhatNowCharacter, snapshot, { timedRun, handIn })
    assert(plan.current == handIn and plan.priorityNote:find("weekly", 1, true), "Explain the ready nearby reset")
    SlashCmdList.WHATNOW("session auto")
    event("GROUP_ROSTER_UPDATE")
    assert(not arrow:IsShown(), "A changed roster removes the confirmation")

    instanceMap, listing = 329, 39
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check dungeon wing", "Stratholme's shared map and listing cannot prove the Undead wing alone")
    creature, defeated = 10437, true
    event("PLAYER_TARGET_CHANGED")
    local receipt = "set:16675:found"
    assert(hud() == "Check set loot" and not WhatNowCharacter.progress[receipt])
    carried[16675] = 1
    event("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[receipt].clientJournal.item == 16675 and not WhatNowCharacter.prefs.setItem)
    assert(WhatNowCharacter.current ~= "set:16675", "Only the exact piece advances the set")

    instanceMap, creature, defeated, map = nil, nil, nil, 1422
    event("ZONE_CHANGED_NEW_AREA")
    SlashCmdList.WHATNOW("followset 16674")
    assert(hud() == "Check dungeon entry", "Drakkisath needs Upper Spire access")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Check dungeon entry")
    worn[11] = "item:12344"
    event("PLAYER_EQUIPMENT_CHANGED", 11)
    assert(hud() == "Enter dungeon" and not arrow:IsShown(), "Equipped Seal confirms entry, without inventing an entrance point")
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.prefs.setItem == 16674 and WhatNowCharacter.progress[receipt].client)
        boot()
        assert(WhatNowCharacter.prefs.setItem == 16674 and WhatNowCharacter.progress[receipt].client)
        assert(hud() == "Prepare dungeon group", "Rollback preserves the goal and receipt without retaining current party confirmation")
    end
    for _, name in ipairs(names) do _G[name] = originals[name] end
    WhatNowCharacter, quests, class = oldState, oldQuests, oldClass
    app, frames, SlashCmdList.WHATNOW = oldApp, oldFrames, oldSlash
    print("PASS focused set loot, scope and access, exact receipts, timed weekly priority, map guidance and rollback")
end

do
    local oldState, oldQuests, oldClass, oldCash = WhatNowCharacter, quests, class, cash
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    local names = { "UnitFactionGroup", "UnitGUID", "GetPlayerFacing", "C_Map", "C_Item", "C_Container", "C_EquipmentSet", "Enum",
        "GetInventorySlotInfo", "GetInventoryItemLink", "ItemLocation", "C_QuestLog", "Constants", "GetServerTime", "GossipFrame",
        "C_GossipInfo", "QuestFrameDetailPanel", "QuestFrameAcceptButton", "QuestGetAutoAccept", "GetQuestID", "GetTitleText",
        "QuestFrameProgressPanel", "QuestFrameCompleteButton", "C_QuestOffer", "GetNumQuestItems", "GetNumQuestCurrencies",
        "GetQuestItemInfo", "GetQuestItemLink", "IsQuestItemHidden", "IsQuestCompletable", "MerchantFrame", "C_MerchantFrame",
        "GetMerchantNumItems", "GetMerchantItemLink", "CanAffordMerchantItem", "GetNumGroupMembers", "IsInRaid",
        "IsInInstance", "GetInstanceInfo", "UnitIsDead", "C_Reputation", "C_Traits", "C_MajorFactions", "C_AchievementInfo",
        "GetCategoryList", "GetCategoryNumAchievements", "GetCategoryInfo", "GetAchievementInfo", "GetAchievementNumCriteria",
        "GetAchievementCriteriaInfo", "C_GameRules" }
    local old = {}
    for _, name in ipairs(names) do old[name] = _G[name] end
    local faction, npc, map, x, y = "Alliance", 230319, 1455, 0.36, 0.526
    local wrist, sample, id, samples, carried = 16681, 21928, 84148, 0, 1
    local worn, banked, protected, unreadable, complete, disputed, ready, open = nil, 0, false, false, {}, false, false, "none"
    local fee, requirement, writes, paneReady = 200000, 15, 0, true
    local stock, bags, savedItem, nativeItems = {}, nil, nil, nil
    local partySize, instance, listing = 0, nil, nil
    local raid, corpse, target, argentRank, brazierBanked = false, false, nil, nil, false
    local slots = { HeadSlot = 1, ShoulderSlot = 3, ChestSlot = 5, WaistSlot = 6, LegsSlot = 7, FeetSlot = 8, WristSlot = 9, HandsSlot = 10 }
    local title = "An Earnest Proposition"
    UnitFactionGroup = function() return faction end
    GetPlayerFacing = function() return 0 end
    GetNumGroupMembers, IsInRaid = function() return partySize end, function() return raid end
    IsInInstance = function() return instance ~= nil, instance and (raid and "raid" or "party") or "none" end
    GetInstanceInfo = function() return "Test instance", raid and "raid" or "party", 1, nil, nil, nil, nil, instance, nil, listing end
    UnitGUID = function(unit)
        local creature = unit == "npc" and npc or unit == "target" and target
        if creature then return "Creature-0-0-0-0-" .. creature .. "-AABBCC" end
    end
    UnitIsDead = function(unit) return unit == "target" and corpse end
    C_Reputation = setmetatable({ GetFactionDataByID = function(factionID)
        if factionID == 529 and argentRank then return { factionID = 529, reaction = argentRank, isAccountWide = false } end
    end }, { __index = old.C_Reputation })
    C_Map = setmetatable({ GetBestMapForUnit = function() return map end, GetMapWorldSize = function() return 1000, 1000 end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end }, { __index = old.C_Map })
    GetInventorySlotInfo = function(slot) return slots[slot] end
    GetInventoryItemLink = function(_, slot) if slot == 9 and worn then return "item:" .. worn end end
    ItemLocation = { CreateFromEquipmentSlot = function(_, slot) return slot end }
    C_Item = setmetatable({ DoesItemExist = function(slot) return slot == 9 and worn ~= nil end,
        GetItemCount = function(item, includeBank)
            if item == wrist then return carried + (includeBank and banked or 0) end
            if item == sample then return unreadable and secret or samples end
            if item == 22014 and includeBank and brazierBanked then return 1 end
            return stock[item] or 0
        end }, { __index = old.C_Item or {} })
    Enum = setmetatable({ BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 },
        QuestFrequency = { Default = 0, Daily = 1, Weekly = 2 } }, { __index = old.Enum })
    C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and (bags and #bags or carried) or 0 end,
        GetContainerItemID = function(_, slot) return bags and bags[slot] or wrist end,
        GetContainerItemLink = function(_, slot) return disputed and "item:99035" or "item:" .. (bags and bags[slot] or wrist) end,
        GetContainerNumFreeSlots = function(bag) return bag == 0 and 1 or 0, 0 end }
    C_EquipmentSet = { CanUseEquipmentSets = function() return true end, GetEquipmentSetIDs = function() return {1} end,
        GetItemIDs = function() return protected and {[9] = savedItem or wrist} or {} end }
    Constants = { QuestLogConsts = { MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 25 } }
    GetServerTime = function() return 1800000000 end
    C_QuestLog = setmetatable({ GetInfo = function(index)
        local entry = old.C_QuestLog.GetInfo(index)
        entry.frequency = 0
        return entry
    end, IsAccountQuest = function() return false end, IsRepeatableQuest = function() return false end,
        IsQuestDisabledForSession = function() return false end, IsQuestTask = function() return false end,
        IsQuestFlaggedCompleted = function(quest) return complete[quest] == true end,
        GetRequiredMoney = function(quest) return quest == id and fee or 0 end }, { __index = old.C_QuestLog })
    GossipFrame = { IsVisible = function() return open == "gossip" or open == "empty" end }
    C_GossipInfo = { GetAvailableQuests = function()
        return open == "gossip" and {{ questID = id, title = title, isIgnored = false }} or {}
    end }
    QuestFrameDetailPanel = { IsVisible = function() return open == "detail" end }
    QuestFrameAcceptButton = { IsVisible = function() return open == "detail" end, IsEnabled = function() return ready end,
        Click = function() writes = writes + 1 end }
    QuestGetAutoAccept = function() return false end
    QuestFrameProgressPanel = { IsVisible = function() return open == "progress" end }
    QuestFrameCompleteButton = { IsVisible = function() return open == "progress" end, IsEnabled = function() return paneReady end,
        Click = function() writes = writes + 1 end }
    GetQuestID, GetTitleText = function() return id end, function() return title end
    C_QuestOffer = { GetHideRequiredItems = function() return false end }
    GetNumQuestItems, GetNumQuestCurrencies = function() return nativeItems and #nativeItems or 2 end, function() return 0 end
    IsQuestItemHidden, IsQuestCompletable = function() return 0 end, function() return true end
    GetQuestItemInfo = function(_, index)
        if nativeItems then return "Synthetic requirement", 132001, nativeItems[index][2], nil, nil, nativeItems[index][1] end
        if index == 1 then return "Synthetic wrist piece", 132001, 1, nil, nil, wrist end
        return "Synthetic samples", 132002, requirement, nil, nil, sample
    end
    GetQuestItemLink = function(_, index) return "item:" .. (nativeItems and nativeItems[index][1] or (index == 1 and wrist or sample)) end

    local function start()
        SlashCmdList.WHATNOW("sets")
        local follow = assert(namedFrame("WhatNowJournalFollowWrist"), "The Journal needs the wrist upgrade action")
        assert(follow:IsShown())
        follow.scripts.OnClick(follow)
        assert(WhatNowCharacter.prefs.setUpgrade == true)
    end
    local function icon()
        return namedFrame("WhatNowObjectiveIcon").target.item
    end
    local matrix = {
        DRUID = {84147, 84155, 16714}, HUNTER = {84148, 84156, 16681}, MAGE = {84149, 84157, 16683},
        PALADIN = {84150, 97411, 16722}, PRIEST = {84151, 84158, 16697}, ROGUE = {84152, 84159, 16710},
        SHAMAN = {97447, 84160, 16671}, WARLOCK = {84153, 84161, 16703}, WARRIOR = {84154, 84162, 16735},
    }
    for index, side in ipairs({ "Alliance", "Horde" }) do
        faction = side
        local giver = side == "Alliance" and "Deliana" or "Mokvar"
        map, npc, y = index == 1 and 1455 or 1454, index == 1 and 230319 or 230317, index == 1 and 0.526 or 0.383
        x = 0.26
        for token, route in pairs(matrix) do
            class, id, wrist, WhatNowCharacter, quests, open = token, route[index], route[3], nil, {}, "none"
            local event = boot()
            start()
            local label, destination = hud()
            assert(label == "Find " .. giver and destination == giver and icon() == wrist and not detailsShown(),
                "Use the verified giver and exact original piece for " .. side .. " " .. token .. ": " .. label
                    .. ", " .. tostring(destination) .. ", " .. tostring(icon()))
            open, ready = "detail", true
            event("QUEST_DETAIL")
            assert(hud() == "Accept wrist quest" and not WhatNowCharacter.accepted[id], "The live class offer is still unaccepted")
        end
    end
    print("PASS Dungeon Set 2 wrist offers and original item identities for all nine classes on both factions")

    class, faction, map, npc, x, y = "HUNTER", "Alliance", 1455, 16013, 0.435, 0.526
    id, wrist, sample, ready, open, carried, cash = 8906, 16681, 21928, false, "none", 0, 220000
    WhatNowCharacter, quests = nil, {}
    local event = boot()
    start()
    assert(hud() == "Prepare dungeon group" and icon() == wrist, "An absent base wrist uses its own Dungeon Set 1 route")
    carried = 1
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check wrist offer")
    open = "empty"
    event("GOSSIP_SHOW")
    open = "none"
    event("GOSSIP_CLOSED")
    assert(hud() == "No wrist offer")
    open, npc = "detail", 99938
    event("QUEST_DETAIL")
    assert(hud() ~= "Accept wrist quest", "An unrelated NPC cannot verify the offer")
    npc = 16013
    event("QUEST_DETAIL")
    assert(hud() == "Review wrist offer")
    ready = true
    id = 84147
    event("QUEST_DETAIL")
    assert(hud() ~= "Accept wrist quest", "The matching title of a different class is insufficient")
    id = 8906
    event("QUEST_DETAIL")
    assert(hud() == "Accept wrist quest")
    Constants.QuestLogConsts.MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 0
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest space", "An unavailable capacity read cannot confirm acceptance")
    Constants.QuestLogConsts.MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 1
    quests = {{ id = 99036, title = "Synthetic occupied quest slot", ready = false }}
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest space", "A full readable log cannot confirm acceptance")
    Constants.QuestLogConsts.MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 25

    open, quests = "none", {{ id = id, title = title, ready = false }}
    event("QUEST_ACCEPTED", id)
    local receipt = WhatNowCharacter.accepted[id].key
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check farm time" and not namedFrame("WhatNowDirectionArrow"):IsShown())
    SlashCmdList.WHATNOW("session auto")
    map, x, y = 1453, 0.30, 0.5686
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check boat" and select(2, hud()) == "Stormwind Harbor" and namedFrame("WhatNowDirectionArrow"):IsShown())
    SlashCmdList.WHATNOW("details")
    local summary = namedFrame("WhatNowDetailsSummary").text
    assert(summary:find("Everlook, Winterspring", 1, true) and summary:find("20 gold", 1, true))
    SlashCmdList.WHATNOW("details")
    SlashCmdList.WHATNOW("session 30")
    map, x, y = 1452, 0.45, 0.113
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Collect quest samples" and icon() == sample and namedFrame("WhatNowDirectionArrow"):IsShown())
    unreadable = true
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check sample stock")
    unreadable, samples = false, 15
    quests[1].ready, carried, banked = true, 0, 1
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Retrieve set bracers")
    worn, carried, banked = wrist, 1, 0
    event("PLAYER_EQUIPMENT_CHANGED", 9)
    assert(hud() == "Review worn bracers")
    worn, carried = nil, 2
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review spare bracers")
    carried, disputed = 1, true
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check carried bracers")
    disputed, protected = false, true
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review saved gear")
    protected = false
    WhatNowCharacter.prefs.materialReserve = { [sample] = 1 }
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check sample reserve")
    WhatNowCharacter.prefs.materialReserve = { [wrist] = 1 }
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check carried bracers")
    WhatNowCharacter.prefs.materialReserve = {}
    WhatNowCharacter.prefs.cashReserve = 20001
    event("PLAYER_MONEY")
    assert(hud() == "Check coin reserve")
    WhatNowCharacter.prefs.cashReserve = 20000
    WhatNowCharacter.prefs.gearBudget = 199999
    event("PLAYER_MONEY")
    assert(hud() == "Check gear budget")
    WhatNowCharacter.prefs.gearBudget = nil
    local checkedState = app.State.open(WhatNowCharacter)
    checkedState.flight = { pending = { fare = 1 } }
    local checkedSnapshot = app.Forever.capture(1, checkedState.prefs)
    app.DungeonSets.capture(checkedState, checkedSnapshot, {}, false)
    local checkedStep = app.DungeonWrist.candidate(checkedState, checkedSnapshot, checkedSnapshot.dungeonSet.wrist)
    assert(checkedStep.label == "Check coin reserve", "An outstanding fare keeps its own copper")
    SlashCmdList.WHATNOW("session auto")
    map, x, y = 1439, 0.40, 0.4088
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check boat" and select(2, hud()) == "Auberdine docks" and namedFrame("WhatNowDirectionArrow"):IsShown())
    map, x, y = 1455, 0.36, 0.526
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Find Deliana" and namedFrame("WhatNowDirectionArrow"):IsShown())

    open, x, requirement = "progress", 0.435, 14
    event("QUEST_PROGRESS")
    assert(hud() == "Review wrist exchange", "A changed native material count cannot enable hand-in guidance")
    requirement, fee = 15, 199999
    event("QUEST_PROGRESS")
    assert(hud() == "Check exchange cost")
    fee, paneReady = 200000, false
    event("QUEST_PROGRESS")
    assert(hud() == "Review wrist exchange")
    paneReady = true
    event("QUEST_PROGRESS")
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[receipt] and writes == 0)

    open, quests, carried, samples = "none", {}, 0, 0
    event("QUEST_TURNED_IN", id)
    assert(hud() == "Check quest offer" and WhatNowCharacter.progress[receipt].client,
        "A confirmed wrist receipt should advance the focused upgrade chain")
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.prefs.setUpgrade and WhatNowCharacter.progress[receipt].client)
    end
    event = boot()
    assert(hud() == "Check quest offer" and WhatNowCharacter.progress[receipt].client)
    print("PASS wrist acquisition, current conditions, protected exchange, exact native receipt and predecessor rollback")

    do
        local function accept(quest, label, items, charge)
            id, title, nativeItems, fee, open = quest, label, items, charge, "detail"
            event("QUEST_DETAIL")
            assert(hud() == "Accept quest" and not WhatNowCharacter.accepted[id], "Expected the exact offer for " .. title)
            open, quests = "none", {{ id = id, title = title, ready = false }}
            event("QUEST_ACCEPTED", id)
            assert(WhatNowCharacter.accepted[id])
        end
        local function at(where, creature, px, py)
            map, npc, x, y = where, creature, px, py
            event("ZONE_CHANGED_NEW_AREA")
        end
        local function progress()
            quests[1].ready = true
            open = "progress"
            event("QUEST_PROGRESS")
        end
        local function turnIn()
            local key = WhatNowCharacter.accepted[id].key
            assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[key], "Ready terms still need a quest receipt")
            open, quests = "none", {}
            event("QUEST_TURNED_IN", id)
            assert(WhatNowCharacter.progress[key].client and writes == 0)
        end
        SlashCmdList.WHATNOW("details")
        assert(namedFrame("WhatNowDetailsSummary").text:find("The Ectoplasmic Distiller", 1, true))
        SlashCmdList.WHATNOW("details")
        cash = 1000000
        WhatNowCharacter.prefs.cashReserve = 10000
        accept(8922, "A Supernatural Device", {{21985, 1}}, 0)
        stock[21985] = 1
        at(1446, 16014, 0.45, 0.272)
        assert(hud() == "Find quest giver" and select(2, hud()) == "Mux Manascrambler" and icon() == 21985,
            "Follow the verified container hand-in at Mux")
        at(1446, 16014, 0.525, 0.272)
        progress()
        turnIn()
        stock[21985] = 0

        accept(8921, "The Ectoplasmic Distiller", {{16006, 1}, {16203, 4}, {13423, 10}, {22338, 25}}, 400000)
        assert(hud() == "Find quest materials" and icon() == 16006)
        stock[16006], stock[16203], stock[13423], stock[22338] = 1, 4, 10, 0
        at(1428, nil, 0.52, 0.404)
        assert(hud() == "Collect volcanic ash" and icon() == 22338 and namedFrame("WhatNowDirectionArrow"):IsShown())
        stock[22338] = 25
        at(1446, 16014, 0.525, 0.272)
        WhatNowCharacter.prefs.cashReserve = cash - 399999
        progress()
        assert(hud() == "Check coin reserve")
        WhatNowCharacter.prefs.cashReserve = 0
        nativeItems[4][2] = 24
        progress()
        assert(hud() == "Review quest hand-in")
        nativeItems[4][2] = 25
        progress()
        turnIn()

        accept(8924, "Hunting for Ectoplasm", {{21946, 1}, {21937, 12}, {21936, 12}, {21935, 12}}, 0)
        stock[21946] = 1
        at(1452, nil, 0.45, 0.447)
        assert(hud() == "Check rocket fuel" and icon() == 9061)
        stock[9061] = 1
        for _, site in ipairs({{1452, 0.45, 0.447, 21936}, {1451, 0.54, 0.512, 21937}, {1423, 0.44, 0.548, 21935}}) do
            at(site[1], nil, site[2], site[3])
            assert(hud() == "Gather ectoplasm" and icon() == site[4] and namedFrame("WhatNowDirectionArrow"):IsShown(),
                "Use the current incomplete ectoplasm site and its exact item")
            stock[site[4]] = 12
        end
        at(1446, 16014, 0.525, 0.272)
        progress()
        turnIn()

        accept(8925, "A Portable Power Source", {{21938, 1}}, 0)
        at(1428, nil, 0.40, 0.578)
        assert(hud() == "Recover Magma Core" and icon() == 21938 and select(2, hud()) == "Magma Lord Bokk")
        stock[21938] = 1
        at(1446, 16014, 0.525, 0.272)
        progress()
        turnIn()

        accept(8928, "A Shifty Merchant", {{21939, 1}}, 0)
        local price, listings = 450000, 1
        MerchantFrame = { IsVisible = function() return true end }
        GetMerchantNumItems = function() return listings end
        GetMerchantItemLink = function() return "item:21939" end
        C_MerchantFrame = { GetItemInfo = function() return { price = price, stackCount = 1, numAvailable = -1,
            isPurchasable = true, isUsable = true, hasExtendedCost = false } end }
        CanAffordMerchantItem = function() return true end
        at(1452, 16015, 0.589, 0.784)
        event("MERCHANT_SHOW")
        assert(hud() == "Inspect elemental rod", "A current quote needs an explicit equipment spending limit")
        WhatNowCharacter.prefs.gearBudget = 500000
        event("MERCHANT_UPDATE")
        assert(hud() == "Buy elemental rod")
        listings = 2
        event("MERCHANT_UPDATE")
        assert(hud() == "Inspect elemental rod", "Duplicate merchant rows withhold the purchase cue")
        listings, price = 1, 500001
        event("MERCHANT_UPDATE")
        assert(hud() == "Inspect elemental rod")
        stock[21939] = 1
        event("MERCHANT_CLOSED")
        at(1446, 16014, 0.525, 0.272)
        progress()
        turnIn()

        accept(8977, "Return to Deliana", {{22115, 1}}, 0)
        stock[22115] = 1
        at(1455, 230319, 0.435, 0.526)
        progress()
        turnIn()

        accept(84164, "Just Compensation", {{16680, 1}, {16676, 1}}, 0)
        assert(hud() == "Prepare dungeon group", "Reuse the original belt acquisition path")
        stock[16680], stock[16676], bags, savedItem, protected = 1, 1, {16680, 16676}, 16676, true
        progress()
        assert(hud() == "Review saved gear" and icon() == 16676)
        protected = false
        progress()
        local clothReceipt = WhatNowCharacter.accepted[id].key
        turnIn()
        assert(hud() == "Check quest offer", "The Just Compensation receipt should advance to In Search of Anthion")
        if arg[2] then boot(arg[2]) assert(WhatNowCharacter.progress[clothReceipt].client) end
        event = boot()
        assert(hud() == "Check quest offer" and WhatNowCharacter.progress[clothReceipt].client)
        print("PASS Dungeon Set 2 belt and glove chain, phase recovery, merchant quote, protected equipment, receipts and rollback")

        local function inside(dungeon, wing, creature)
            instance, listing, map, npc, open = dungeon, wing, nil, creature, "none"
            event("ZONE_CHANGED_NEW_AREA")
        end
        local function outside(where, creature, px, py)
            instance, listing, open = nil, nil, "none"
            at(where, creature, px, py)
        end
        local arrow = function() return namedFrame("WhatNowDirectionArrow"):IsShown() end
        accept(8929, "In Search of Anthion", {}, 0)
        stock[22115] = 0
        outside(1423, nil, 0.17, 0.113)
        assert(hud() == "Check ghost revealer" and icon() == 22115)
        stock[22115] = 1
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Find Anthion" and select(2, hud()) == "Anthion Harmon" and arrow())
        at(1423, 16016, 0.261, 0.113)
        assert(hud() == "Reveal Anthion" and icon() == 22115)
        progress()
        turnIn()

        accept(8945, "Dead Man's Plea", {}, 0)
        assert(hud() == "Gather a party" and not arrow())
        SlashCmdList.WHATNOW("session 30")
        assert(hud() == "Check dungeon time" and not arrow(), "Do not schedule an unmeasured rescue in a short session")
        SlashCmdList.WHATNOW("details")
        assert(namedFrame("WhatNowDetailsSummary").text:find("game's 45-minute rescue timer", 1, true))
        SlashCmdList.WHATNOW("details")
        SlashCmdList.WHATNOW("session auto")
        partySize = 5
        outside(1423, nil, 0.34, 0.177)
        event("GROUP_ROSTER_UPDATE")
        assert(hud() == "Check dungeon entry" and not arrow())
        SlashCmdList.WHATNOW("group ready")
        assert(hud() == "Check dungeon entry", "A party confirmation does not supply the service gate key")
        SlashCmdList.WHATNOW("group access")
        assert(hud() == "Find dungeon entrance" and select(2, hud()) == "Stratholme service gate" and arrow())
        event("GROUP_ROSTER_UPDATE")
        assert(not arrow(), "A roster event invalidates the party's gate confirmation")
        stock[12382] = 1
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Confirm group")
        SlashCmdList.WHATNOW("group ready")
        inside(230, nil, nil)
        assert(hud() == "Check dungeon wing" and not arrow())
        inside(329, 39, nil)
        assert(hud() == "Rescue Ysida" and not arrow())
        event("ENCOUNTER_END", 484, "Baron Rivendare", 1, 5, 1)
        assert(hud() == "Rescue Ysida" and not WhatNowCharacter.accepted[8945].rewarded,
            "Defeating the boss supplies neither rescue readiness nor the quest reward")
        npc = 99938
        progress()
        assert(hud() ~= "Turn in quest", "The hand-in needs the exact Ysida dialogue")
        npc = 16031
        progress()
        turnIn()
        assert(hud() == "Find Ysida")

        accept(8946, "Proof of Life", {{22139, 1}}, 0)
        stock[22139] = 1
        outside(1423, 16016, 0.261, 0.113)
        progress()
        turnIn()
        accept(8947, "Anthion's Strange Request", {{11371, 3}, {12810, 20}, {14342, 3}, {15407, 4}}, 0)
        assert(hud() == "Find quest materials" and icon() == 11371)
        stock[11371], stock[12810], stock[14342], stock[15407] = 3, 20, 3, 4
        WhatNowCharacter.prefs.materialReserve = { [14342] = 1 }
        progress()
        assert(hud() == "Check item reserve" and icon() == 14342)
        WhatNowCharacter.prefs.materialReserve = {}
        progress()
        turnIn()

        accept(8948, "Anthion's Old Friend", {{21983, 1}}, 0)
        stock[21983], stock[18249] = 1, 1
        outside(1444, nil, 0.55, 0.249)
        assert(hud() == "Confirm group")
        SlashCmdList.WHATNOW("group ready")
        assert(hud() == "Find dungeon entrance" and select(2, hud()) == "Dire Maul North entrance" and arrow())
        inside(429, 33, nil)
        assert(hud() == "Check dungeon wing", "Dire Maul East does not establish access to the library")
        inside(429, 37, 16032)
        assert(hud() == "Find Falrin")
        progress()
        turnIn()

        accept(8949, "Falrin's Vendetta", {{21982, 25}}, 0)
        stock[21982] = 14
        inside(229, 31, nil)
        assert(hud() == "Confirm group")
        SlashCmdList.WHATNOW("group ready")
        assert(hud() == "Collect Ogre Warbeads" and select(2, hud()) == "Blackrock Spire ogres")
        stock[21982] = 25
        inside(429, 37, 16032)
        progress()
        turnIn()

        accept(8950, "The Instigator's Enchantment", {{22224, 1}, {20520, 4}, {14344, 8}}, 0)
        SlashCmdList.WHATNOW("group ready")
        assert(hud() == "Check dungeon wing", "A shared instance map is insufficient for the West objective")
        outside(1444, nil, 0.54, 0.302)
        assert(hud() == "Find dungeon entrance" and select(2, hud()) == "Dire Maul West entrance" and arrow())
        inside(429, 35, nil)
        assert(hud() == "Collect spectre essence" and icon() == 22224)
        stock[22224], stock[20520], stock[14344] = 1, 4, 8
        npc = 16032
        progress()
        turnIn()

        accept(9015, "The Challenge", {{22047, 1}}, 0)
        assert(hud() == "Check arena banner" and icon() == 21986)
        stock[21986] = 1
        outside(1427, nil, 0.27, 0.853)
        SlashCmdList.WHATNOW("group ready")
        assert(hud() == "Find dungeon entrance" and select(2, hud()) == "Blackrock Mountain" and arrow())
        inside(230, 29, nil)
        stock[22047] = 1
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Defeat Theldren", "The carried amulet alone cannot advance the arena objective")
        outside(1423, 16016, 0.261, 0.113)
        progress()
        turnIn()

        accept(84180, "Anthion's Parting Words", {{16675, 1}, {16678, 1}, {16679, 1}}, 0)
        assert(hud() == "Prepare dungeon group", "A missing original piece has a Dungeon Set 1 route")
        stock[16675], stock[16678], stock[16679], bags = 1, 1, 1, {16675, 16678, 16679}
        savedItem, protected = 16679, true
        outside(1455, 230319, 0.435, 0.526)
        progress()
        assert(hud() == "Review saved gear" and icon() == 16679)
        protected, stock[16678] = false, 2
        progress()
        assert(hud() == "Review spare gear" and icon() == 16678)
        stock[16678] = 1
        nativeItems[3][1] = 16676
        progress()
        assert(hud() == "Review quest hand-in")
        nativeItems[3][1] = 16679
        progress()
        local anthionReceipt = WhatNowCharacter.accepted[id].key
        stock[16675], stock[16678], stock[16679] = 1, 1, 1
        turnIn()
        stock[16675], stock[16678], stock[16679] = 0, 0, 0
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Check quest offer", "Anthion's Parting Words should lead to Bodley's Unfortunate Fate")
        if arg[2] then boot(arg[2]) end
        event = boot()
        assert(WhatNowCharacter.progress[anthionReceipt].client and hud() == "Check quest offer")
        print("PASS Anthion chain, group timing and gates, instance scope, exact objectives, protected gear, receipts and rollback")

        accept(8960, "Bodley's Unfortunate Fate", {}, 0)
        outside(1428, nil, 0.23, 0.258)
        assert(hud() == "Find Bodley" and arrow(), "Use the reviewed approach from the Burning Steppes side")
        outside(1428, 16033, 0.323, 0.258)
        progress()
        turnIn()

        accept(8961, "Three Kings of Flame", {{21987, 1}, {21988, 1}, {279415, 1}, {22014, 1}}, 0)
        outside(1428, nil, 0.66, 0.687)
        SlashCmdList.WHATNOW("session 30")
        assert(hud() == "Check group time" and not arrow())
        SlashCmdList.WHATNOW("session auto")
        assert(hud() == "Confirm group" and icon() == 279415)
        SlashCmdList.WHATNOW("group ready")
        assert(hud() == "Summon Asharell" and select(2, hud()) == "Forgotten Brazier" and arrow())
        stock[279415] = 1
        inside(229, 43, nil)
        assert(hud() == "Collect Ember" and icon() == 21988, "Follow the missing component in the current wing")
        stock[21988] = 1
        inside(230, 29, nil)
        assert(hud() == "Collect Incendicite" and icon() == 21987)
        stock[21987] = 1

        outside(1422, 10857, 0.428, 0.837)
        assert(hud() == "Check Argent standing")
        argentRank = 4
        event("UPDATE_FACTION")
        assert(hud() == "Reach Honored")
        argentRank, cash = 5, 2000000
        local brazierPrice = 1200000
        GetMerchantNumItems = function() return 1 end
        GetMerchantItemLink = function() return "item:22014" end
        C_MerchantFrame = { GetItemInfo = function() return { price = brazierPrice, stackCount = 1, numAvailable = -1,
            isPurchasable = true, isUsable = true, hasExtendedCost = false } end }
        WhatNowCharacter.prefs.gearBudget = nil
        event("MERCHANT_SHOW")
        assert(hud() == "Inspect Hallowed Brazier")
        WhatNowCharacter.prefs.gearBudget, WhatNowCharacter.prefs.cashReserve = 1200000, 800001
        event("MERCHANT_UPDATE")
        assert(hud() == "Inspect Hallowed Brazier", "A live quartermaster quote still respects protected coin")
        WhatNowCharacter.prefs.cashReserve = 800000
        event("MERCHANT_UPDATE")
        assert(hud() == "Buy Hallowed Brazier")
        brazierBanked = true
        event("MERCHANT_UPDATE")
        assert(hud() == "Retrieve Hallowed Brazier", "Use a confirmed owned brazier before recommending a second purchase")
        brazierBanked = false
        brazierPrice = 1200001
        event("MERCHANT_UPDATE")
        assert(hud() == "Inspect Hallowed Brazier")
        stock[22014] = 1
        event("MERCHANT_CLOSED")
        outside(1427, 16033, 0.408, 0.956)
        nativeItems[3][1] = 99041
        progress()
        assert(hud() == "Review quest hand-in", "The current Forever hand-in requires the exact Asharell item")
        nativeItems[3][1] = 279415
        progress()
        turnIn()

        accept(8965, "Components of Importance", {{22229, 1}}, 0)
        outside(1424, nil, 0.10, 0.809)
        assert(hud() == "Collect Soul Ashes" and icon() == 22229 and arrow())
        stock[22229] = 1
        outside(1427, 16033, 0.408, 0.956)
        progress()
        turnIn()

        accept(8969, "The Left Piece of Lord Valthalak's Amulet", {{21984, 1}, {22052, 1}}, 0)
        stock[22049] = 1
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Check summoning brazier" and icon() == 22052)
        stock[22052], stock[13704] = 1, 1
        outside(1422, nil, 0.63, 0.732)
        SlashCmdList.WHATNOW("group ready")
        assert(hud() == "Find dungeon entrance" and select(2, hud()) == "Scholomance door" and arrow())
        inside(289, 2, nil)
        assert(hud() == "Find summon room" and select(2, hud()) == "Ras Frostwhisper's room")
        stock[21984] = 1
        assert(not WhatNowCharacter.accepted[id].rewarded)
        outside(1427, 16033, 0.408, 0.956)
        progress()
        turnIn()

        accept(8970, "I See Alcaz Island In Your Future...", {{22094, 20}}, 0)
        outside(1445, nil, 0.70, 0.20)
        SlashCmdList.WHATNOW("group ready")
        assert(hud() == "Collect Bloodkelp" and icon() == 22094 and arrow())
        stock[22094] = 20
        outside(1427, 16033, 0.408, 0.956)
        progress()
        turnIn()

        accept(8987, "More Components of Importance", {{22228, 1}}, 0)
        outside(1423, nil, 0.69, 0.725)
        assert(hud() == "Collect Zealotry sword" and icon() == 22228 and arrow())
        stock[22228] = 1
        outside(1427, 16033, 0.408, 0.956)
        progress()
        turnIn()

        accept(8991, "The Right Piece of Lord Valthalak's Amulet", {{22048, 1}, {22051, 1}}, 0)
        stock[22051] = 1
        outside(1423, nil, 0.19, 0.104)
        SlashCmdList.WHATNOW("group ready")
        assert(hud() == "Find dungeon entrance" and select(2, hud()) == "Stratholme main gate" and arrow())
        inside(329, 39, nil)
        assert(hud() == "Find summon room" and select(2, hud()) == "Balnazzar's room")
        stock[22046], stock[22047] = 1, 1
        WhatNowCharacter.prefs.materialReserve = { [22047] = 1 }
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Check item reserve" and icon() == 22047)
        WhatNowCharacter.prefs.materialReserve = {}
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Assemble the amulet" and icon() == 22046)
        stock[22048] = 1
        outside(1427, 16033, 0.408, 0.956)
        progress()
        turnIn()

        accept(8994, "Final Preparations", {{22138, 40}, {13512, 1}}, 0)
        inside(229, 31, nil)
        SlashCmdList.WHATNOW("group ready")
        assert(hud() == "Collect Blackrock Bracers" and icon() == 22138)
        stock[22138], stock[13512] = 40, 1
        outside(1427, 16033, 0.408, 0.956)
        progress()
        turnIn()

        accept(8995, "Mea Culpa, Lord Valthalak", {{22048, 1}}, 0)
        stock[22056], partySize, raid = 1, 10, true
        outside(1427, nil, 0.40, 0.87)
        event("GROUP_ROSTER_UPDATE")
        assert(hud() == "Check dungeon entry", "Upper Spire group size alone cannot verify gate access")
        SlashCmdList.WHATNOW("group access")
        assert(hud() == "Find dungeon entrance" and arrow())
        inside(229, 31, nil)
        assert(hud() == "Check dungeon wing")
        inside(229, 43, nil)
        assert(hud() == "Summon Lord Valthalak")
        target, corpse = 16042, true
        event("PLAYER_TARGET_CHANGED")
        assert(hud() == "Use the amulet" and icon() == 22048 and not WhatNowCharacter.accepted[id].rewarded)
        target, corpse, npc = nil, false, 16073
        progress()
        turnIn()

        accept(8996, "Return to Bodley", {{22056, 1}}, 0)
        raid, partySize = false, 5
        outside(1427, 16033, 0.408, 0.956)
        progress()
        turnIn()
        accept(8997, "Back to the Beginning", {}, 0)
        outside(1455, 230319, 0.435, 0.526)
        progress()
        turnIn()

        accept(84196, "Saving the Best for Last", {{16677, 1}, {16674, 1}}, 0)
        assert(hud() == "Prepare dungeon group", "The missing original helm or chest uses its verified Tier 0 route")
        stock[16677], stock[16674], bags, savedItem, protected = 1, 1, {16677, 16674}, 16674, true
        progress()
        assert(hud() == "Review saved gear" and icon() == 16674)
        protected = false
        progress()
        local finishReceipt = WhatNowCharacter.accepted[id].key
        turnIn()
        assert(hud() == "Set exchange complete")
        if arg[2] then boot(arg[2]) end
        event = boot()
        assert(WhatNowCharacter.progress[finishReceipt].client and hud() == "Set exchange complete")
        print("PASS full Bodley sequence, Asharell, current quote, assigned parts, Upper Spire, reward and rollback")

        id, title, nativeItems = 8925, "A Portable Power Source", nil
        class, faction, map, x, y = "PALADIN", "Horde", 1428, 0.40, 0.578
        stock, bags, complete, quests, WhatNowCharacter = {}, nil, {}, {{ id = id, title = title, ready = false }}, nil
        partySize = 0
        boot()
        start()
        assert(hud() == "Recover Magma Core", "A live later quest resumes even if the earlier history is unavailable")
    end

    do
        local exchanges = {
            DRUID = {84163, 84171, 16716, 16717}, HUNTER = {84164, 84172, 16680, 16676},
            MAGE = {84165, 84173, 16685, 16684}, PALADIN = {84166, 97412, 16723, 16724},
            PRIEST = {84167, 84174, 16696, 16692}, ROGUE = {84168, 84175, 16713, 16712},
            SHAMAN = {97448, 84176, 16673, 16672}, WARLOCK = {84169, 84177, 16702, 16705},
            WARRIOR = {84170, 84178, 16736, 16737},
        }
        for index, side in ipairs({ "Alliance", "Horde" }) do
            local returned = index == 1 and 8977 or 8978
            faction, npc, map = side, index == 1 and 230319 or 230317, index == 1 and 1455 or 1454
            x, y = index == 1 and 0.435 or 0.350, index == 1 and 0.526 or 0.383
            for token, expected in pairs(exchanges) do
                class, id, title, WhatNowCharacter, quests, open = token, expected[index], "Just Compensation", nil, {}, "none"
                complete = { [returned] = true }
                event = boot()
                start()
                local plan = app.DungeonUpgrades.path(app.Forever.capture(1, WhatNowCharacter.prefs))
                local exchange = assert(plan[7])
                assert(exchange.items[1].id == expected[3] and exchange.items[2].id == expected[4])
                open = "detail"
                event("QUEST_DETAIL")
                assert(hud() == "Accept quest" and not WhatNowCharacter.accepted[id],
                    "The scoped exchange offer belongs to " .. side .. " " .. token)
            end
        end
        complete = {}
        print("PASS Just Compensation identities and original gear for all 18 class and faction profiles")
    end

    do
        local exchanges = {
            DRUID = {84179, 84187, 16715, 16718, 16719}, HUNTER = {84180, 84188, 16675, 16679, 16678},
            MAGE = {84181, 84189, 16682, 16689, 16687}, PALADIN = {84182, 97413, 16725, 16729, 16728},
            PRIEST = {84183, 84190, 16691, 16695, 16694}, ROGUE = {84184, 84191, 16711, 16708, 16709},
            SHAMAN = {97449, 84192, 16670, 16669, 16668}, WARLOCK = {84185, 84193, 16704, 16701, 16699},
            WARRIOR = {84186, 84194, 16734, 16733, 16732},
        }
        for index, side in ipairs({ "Alliance", "Horde" }) do
            faction, npc, map, x, y = side, 16016, 1423, 0.261, 0.113
            for token, expected in pairs(exchanges) do
                class, id, title, WhatNowCharacter, quests, open = token, expected[index], "Anthion's Parting Words", nil, {}, "none"
                complete = { [9015] = true }
                event = boot()
                start()
                local path = app.DungeonUpgrades.path(app.Forever.capture(1, WhatNowCharacter.prefs))
                local exchange = assert(path[16])
                for number = 1, 3 do assert(exchange.items[number].id == expected[number + 2]) end
                open = "detail"
                event("QUEST_DETAIL")
                assert(hud() == "Accept quest" and not WhatNowCharacter.accepted[id],
                    "Native Anthion offer scope for " .. side .. " " .. token)
            end
        end
        class, map, npc, x, y = "PALADIN", 1454, 230317, 0.35, 0.383
        id, title, WhatNowCharacter, quests, open, complete = 8930, "In Search of Anthion", nil, {}, "none", { [97412] = true }
        event = boot()
        start()
        open = "detail"
        event("QUEST_DETAIL")
        assert(hud() == "Accept quest" and not WhatNowCharacter.accepted[id], "Mokvar offers the Horde handoff")
        complete = {}
        print("PASS Anthion class exchange offers, original items and Horde predecessor handoff")
    end

    do
        local choices = {
            {8961, "Components of Importance", {{8962, 22226}, {8963, 22227}, {8964, 22228}, {8965, 22229}}},
            {8970, "More Components of Importance", {{8985, 22227}, {8986, 22226}, {8987, 22228}, {8988, 22229}}},
            {8962, "The Left Piece of Lord Valthalak's Amulet", {{8966, 22049}, {8967, 22050}, {8968, 22051}, {8969, 22052}}},
            {8985, "The Right Piece of Lord Valthalak's Amulet", {{8989, 22049}, {8990, 22050}, {8991, 22051}, {8992, 22052}}},
        }
        class, faction, map, npc, x, y = "HUNTER", "Alliance", 1427, 16033, 0.408, 0.956
        for _, branch in ipairs(choices) do
            for _, row in ipairs(branch[3]) do
                id, title, WhatNowCharacter, quests, open = row[1], branch[2], nil, {}, "none"
                complete, stock = { [branch[1]] = true }, { [22115] = 1 }
                event = boot()
                start()
                assert(hud() == "Reveal Bodley" and icon() == 22115,
                    "Check with the giver before inferring any assigned relic or boss")
                open = "detail"
                event("QUEST_DETAIL")
                assert(hud() == "Accept quest" and not WhatNowCharacter.accepted[id])
                open, quests = "none", {{ id = id, title = title, ready = false }}
                event("QUEST_ACCEPTED", id)
                assert(icon() == row[2], "Use the exact relic or summoning tool for the accepted assignment")
            end
        end
        print("PASS all 16 native assigned relic and summon variants retain their own requirements")
    end

    do
        local exchanges = {
            DRUID = {84195, 84203, 16720, 16706}, HUNTER = {84196, 84204, 16677, 16674},
            MAGE = {84197, 84205, 16686, 16688}, PALADIN = {84198, 97414, 16727, 16726},
            PRIEST = {84199, 84206, 16693, 16690}, ROGUE = {84200, 84207, 16707, 16721},
            SHAMAN = {97450, 84208, 16667, 16666}, WARLOCK = {84201, 84209, 16698, 16700},
            WARRIOR = {84202, 84210, 16731, 16730},
        }
        for index, side in ipairs({ "Alliance", "Horde" }) do
            faction, map, npc = side, index == 1 and 1455 or 1454, index == 1 and 230319 or 230317
            x, y = index == 1 and 0.435 or 0.350, index == 1 and 0.526 or 0.383
            local returned = index == 1 and 8997 or 8998
            for token, expected in pairs(exchanges) do
                class, id, title, WhatNowCharacter, quests, open = token, expected[index], "Saving the Best for Last", nil, {}, "none"
                complete = { [returned] = true }
                event = boot()
                start()
                local path = app.DungeonUpgrades.path(app.Forever.capture(1, WhatNowCharacter.prefs))
                local exchange = assert(path[#path])
                assert(exchange.items[1].id == expected[3] and exchange.items[2].id == expected[4])
                open = "detail"
                event("QUEST_DETAIL")
                assert(hud() == "Accept quest" and not WhatNowCharacter.accepted[id], "Scoped final exchange for " .. side .. " " .. token)
            end
        end
        id, title, WhatNowCharacter, quests, open, complete = 9032, "Bodley's Unfortunate Fate", nil, {}, "none", { [97413] = true }
        class, faction, npc, map = "PALADIN", "Horde", 230317, 1454
        event = boot()
        start()
        open = "detail"
        event("QUEST_DETAIL")
        assert(hud() == "Accept quest", "Mokvar offers the scoped Horde Bodley introduction")
        print("PASS final helm and chest identities for all 18 class and faction offers, including Horde continuation")
    end

    do
        local credited, eligible, earned, spendable = false, false, 7, 2
        local achievement = "Lord Valthalak Laid to Rest"
        C_GameRules = setmetatable({ IsHardcoreActive = function() return false end }, { __index = old.C_GameRules })
        C_Traits = { GetTraitCurrencyForAchievement = function() return 1 end,
            GetConfigIDByTreeID = function() return 12 end,
            GetTreeCurrencyInfo = function() return {{ traitCurrencyID = 4225, quantity = spendable }} end }
        C_MajorFactions = { GetCurrentRenownLevel = function() return earned end }
        C_AchievementInfo = { IsValidAchievement = function(achievementID) return achievementID == 62054 end }
        GetCategoryList = function() return {15596} end
        GetCategoryNumAchievements = function() return 2 end
        GetCategoryInfo = function() return "Adventure" end
        GetAchievementInfo = function(_, index) return index == 1 and 62054 or 64014, achievement, 0, credited end
        GetAchievementNumCriteria = function() return 2 end
        GetAchievementCriteriaInfo = function(_, index)
            return title, 27, credited, credited and 1 or 0, 1, nil, 0, index == 1 and 84195 or 84196,
                nil, nil, index == 1 or eligible
        end
        class, faction, map, npc, x, y = "HUNTER", "Alliance", 1455, 230319, 0.435, 0.526
        id, title, open, nativeItems, fee, complete = 84196, "Saving the Best for Last", "none", {{16677, 1}, {16674, 1}}, 0, {}
        WhatNowCharacter, quests, bags, stock, protected = nil, {{id = id, title = title, ready = true}}, {16677, 16674},
            {[16677] = 1, [16674] = 1}, false
        event = boot()
        start()
        open = "progress"
        event("QUEST_PROGRESS")
        SlashCmdList.WHATNOW("legacy")
        local function summary() return namedFrame("WhatNowDetailsSummary").text end
        assert(not summary():find("Recommended  " .. achievement, 1, true), "Another class's eligible criterion cannot earn this character's recommendation")
        eligible = true
        event("CRITERIA_UPDATE")
        assert(summary():find("Recommended  " .. achievement, 1, true)
            and summary():find("Available to spend  2", 1, true))
        local key = assert(WhatNowCharacter.accepted[id].key)
        open, quests = "none", {}
        event("QUEST_TURNED_IN", id)
        assert(WhatNowCharacter.progress[key].client and summary():find("Earned on your account  7", 1, true)
            and summary():find("Available to spend  2", 1, true), "The set receipt does not change either native Legacy balance")
        earned, spendable, credited = 8, 3, true
        event("ACHIEVEMENT_EARNED", 62054)
        assert(summary():find("Earned on your account  8", 1, true) and summary():find("Available to spend  3", 1, true)
            and not summary():find("Recommended  " .. achievement, 1, true))
        print("PASS scoped account Legacy challenge alternatives, separate reward receipt and spendable balance")
        for _, name in ipairs({"C_Traits", "C_MajorFactions", "C_AchievementInfo", "GetCategoryList", "GetCategoryNumAchievements",
            "GetCategoryInfo", "GetAchievementInfo", "GetAchievementNumCriteria", "GetAchievementCriteriaInfo", "C_GameRules"}) do
            _G[name] = old[name]
        end
    end

    class, faction, map, x, y = "PALADIN", "Horde", 1454, 0.40, 0.6375
    id, wrist, sample, carried, samples = 97411, 16722, 22381, 1, 3
    title = "An Earnest Proposition"
    WhatNowCharacter, quests, open = nil, {{ id = id, title = title, ready = false }}, "none"
    event = boot()
    start()
    assert(hud() == "Check flight" and select(2, hud()) == "Orgrimmar, Durotar",
        "The Horde departure points to its flight master before a live fare is available")
    map, x, y = 1451, 0.35, 0.540
    event("ZONE_CHANGED_NEW_AREA")
    local label, destination = hud()
    assert(label == "Collect quest samples" and destination == "Silithus" and icon() == sample,
        "The Horde variant uses its own sample and reviewed Silithus approach")
    for _, name in ipairs(names) do _G[name] = old[name] end
    WhatNowCharacter, quests, class, cash = oldState, oldQuests, oldClass, oldCash
    app, frames, SlashCmdList.WHATNOW = oldApp, oldFrames, oldSlash
end

do
    local oldState, oldQuests, oldClass = WhatNowCharacter, quests, class
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    local globals = { "UnitGUID", "GetInventorySlotInfo", "ItemLocation", "C_Item", "C_Map", "GetNumGroupMembers",
        "IsInRaid", "IsInInstance", "GetInstanceInfo", "GetDungeonDifficultyID", "GetInstanceLockTimeRemaining",
        "GetTime", "GetServerTime", "UnitFactionGroup" }
    local originals = {}
    for _, name in ipairs(globals) do originals[name] = _G[name] end
    local clock, origin, x, instanceMap, difficulty = 100, 1800000000, 0.697, nil, 1
    local changedMember, hiddenRoster, alreadyDefeated
    local slots = { HeadSlot = 1, ShoulderSlot = 3, ChestSlot = 5, WaistSlot = 6, LegsSlot = 7,
        FeetSlot = 8, WristSlot = 9, HandsSlot = 10 }
    class, quests, WhatNowCharacter = "HUNTER", {}, nil
    UnitFactionGroup = function() return "Alliance" end
    GetInventorySlotInfo = function(slot) return slots[slot] end
    ItemLocation = { CreateFromEquipmentSlot = function(_, slot) return slot end }
    C_Item = { DoesItemExist = function() return false end, GetItemCount = function(id) return id == 13704 and 1 or 0 end }
    C_Map = setmetatable({
        GetBestMapForUnit = function() return 1422 end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, 0.732 end } end,
    }, { __index = originals.C_Map })
    GetNumGroupMembers = function() return 5 end
    IsInRaid = function() return false end
    IsInInstance = function() return instanceMap ~= nil, instanceMap and "party" or "none" end
    GetInstanceInfo = function() return "Synthetic dungeon", "party", difficulty, nil, 5, nil, nil, instanceMap, 5, 2 end
    GetDungeonDifficultyID = function() return 1 end
    GetInstanceLockTimeRemaining = function() return 0, false, 14, alreadyDefeated and 1 or 0 end
    GetTime, GetServerTime = function() return clock end, function() return origin + clock end
    UnitGUID = function(unit)
        if unit == "party1" and hiddenRoster then return secret end
        if unit == "party1" and changedMember then return "Player-synthetic-replacement" end
        return "Player-synthetic-" .. unit
    end

    local event = boot()
    SlashCmdList.WHATNOW("sets")
    SlashCmdList.WHATNOW("followset 16677")
    assert(hud() == "Prepare dungeon group")
    local function sampleCount() return #(WhatNowCharacter.dungeonSamples or {}) end
    local function encounter(kind, id)
        event(kind, id, "Synthetic boss", difficulty, 5, kind == "ENCOUNTER_END" and 1 or nil)
    end
    local function visit(seconds, interruption)
        if interruption == "origin" then x = 0.3 end
        SlashCmdList.WHATNOW("group ready")
        local samples = sampleCount()
        local startAt = clock
        event("PLAYER_LEAVING_WORLD")
        clock, instanceMap = startAt + 5, interruption == "instance" and 329 or 289
        difficulty = interruption == "difficulty" and 2 or 1
        alreadyDefeated = interruption == "backfill"
        event("PLAYER_ENTERING_WORLD", false, false)
        changedMember = interruption == "party"
        event("GROUP_ROSTER_UPDATE")
        clock = startAt + 500
        if interruption ~= "partial" then encounter("ENCOUNTER_START", 2801) end
        clock = startAt + 700
        local boss = interruption == "boss" and 2804 or 2801
        encounter("ENCOUNTER_END", boss)
        encounter("ENCOUNTER_END", boss)
        assert(sampleCount() == samples and not WhatNowCharacter.progress["set:16677:found"],
            "A boss event establishes neither a round trip nor ownership")
        clock = startAt + seconds - 5
        event("PLAYER_LEAVING_WORLD")
        clock, instanceMap, difficulty = startAt + seconds, nil, 1
        x = interruption == "exit" and 0.3 or 0.697
        event("PLAYER_ENTERING_WORLD", false, false)
        assert(sampleCount() == samples + (interruption and 0 or 1),
            "Only a complete scoped visit is counted: " .. (interruption or "complete visit"))
        changedMember, x = false, 0.697
        event("GROUP_ROSTER_UPDATE")
    end

    visit(1000, "boss")
    visit(1000, "origin")
    visit(1000, "instance")
    visit(1000, "difficulty")
    visit(1000, "backfill")
    visit(1000, "party")
    visit(1000, "partial")
    visit(1000, "exit")
    visit(1020)
    visit(1140)
    visit(1200)
    local history = WhatNowCharacter.dungeonSamples
    assert(#history == 3 and history[1].seconds == 1020 and history[3].seconds == 1200)
    for _, sample in ipairs(history) do
        assert(sample.encounter == 2801 and sample.wing == "Scholomance" and sample.size == 5
            and not sample.roster and not sample.target, "Save timing and applicability without party identities")
    end
    print("PASS same-gate dungeon timing requires exact entry, encounter start and defeat, unchanged party and observed return")

    SlashCmdList.WHATNOW("group ready")
    SlashCmdList.WHATNOW("session 20")
    assert(hud() == "Check dungeon time", "The longest visit plus the margin exceeds 20 minutes")
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Enter dungeon", "Three scoped visits permit considering a full 30-minute window")
    SlashCmdList.WHATNOW("details")
    assert(assert(namedFrame("WhatNowDetailsSummary")).text:find("17 min to 20 min from this gate and back", 1, true))
    SlashCmdList.WHATNOW("details")
    clock = clock + 480
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Check dungeon time", "Withdraw a choice at the exact remaining-time boundary")
    SlashCmdList.WHATNOW("session 30")
    hiddenRoster = true
    event("GROUP_ROSTER_UPDATE")
    assert(hud() ~= "Enter dungeon", "An unreadable current party cannot authorize a new run")
    hiddenRoster = false
    event("GROUP_ROSTER_UPDATE")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Enter dungeon")

    local weeklyState = app.State.open()
    weeklyState.prefs.goal, weeklyState.dungeonSamples = "dungeons", history
    app.State.setSessionTime(weeklyState, 1800, GetServerTime())
    local definition = app.Quests.weeklyDungeon[96087]
    local week = GetServerTime() + 3600
    local occurrence = app.State.accept(weeklyState, definition.id, week)
    local gate = app.Forever.mapPoint(1422, 0.697, 0.732)
    local facts = app.Forever.capture(19, weeklyState.prefs, {})
    facts.groupQuest, facts.groupOccurrence = definition.id, occurrence.key
    facts.quests = {{
        id = definition.id, title = "In Demand - Plague Records", failed = false, task = false,
        ready = false, complete = false, weeklyWindow = week,
        weeklyTarget = definition.targets[1], weeklyKeyCount = 1, weeklyApproach = { gate = gate, name = "Scholomance door" },
        weeklyObjectives = { [272023] = false, [272024] = false, [272025] = false },
        weeklyDeadline = { boundary = week, kind = "weekly", resetIn = 1600 },
    }}
    local candidates = app.Quests.candidates(weeklyState, facts)
    local weekly = assert(candidates[1])
    assert(weekly.quest == definition.id and weekly.dungeonVisit and weekly.dungeonVisit.encounter == 2801)
    app.DungeonTiming.describe(weeklyState, facts, weekly)
    assert(weekly.dungeonBudget == 1320 and app.Planner.plan(weeklyState, facts, { weekly }).current == weekly)
    assert(weekly.point == gate, "The ready weekly keeps a watched gate after arrival")
    weekly.resetIn = 1320
    local waiting = app.Planner.plan(weeklyState, facts, { weekly })
    assert(not waiting.current and waiting.status.reason:find("current reset", 1, true))
    weekly.resetIn = nil
    assert(not app.Planner.plan(weeklyState, facts, { weekly }).current, "An unknown reset cannot establish timed weekly fit")
    weekly.resetIn = 1600
    weeklyState.finish = { kind = "bind", key = "finish:1" }
    assert(not app.Planner.plan(weeklyState, facts, { weekly }).current, "A requested finish retains its own time")

    if arg[2] then
        boot(arg[2])
        assert(#WhatNowCharacter.dungeonSamples == 3 and WhatNowCharacter.prefs.setItem == 16677)
        boot()
        assert(#WhatNowCharacter.dungeonSamples == 3 and not WhatNowCharacter.progress["set:16677:found"])
    end
    for _, name in ipairs(globals) do _G[name] = originals[name] end
    WhatNowCharacter, quests, class = oldState, oldQuests, oldClass
    app, frames, SlashCmdList.WHATNOW = oldApp, oldFrames, oldSlash
    print("PASS timed set and weekly dungeon choices use the shared gate, observed history, reset and return constraints")
end

do
    local oldSave, oldQuests, oldLog = WhatNowCharacter, quests, C_QuestLog
    local oldItem, oldRep, oldEnum, oldConstants = C_Item, C_Reputation, Enum, Constants
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    local oldMap, oldPosition, oldFaction, oldLevel = C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition, UnitFactionGroup, UnitLevel
    local oldInside, oldInstance, oldJournal = IsInInstance, GetInstanceInfo, C_EncounterJournal
    local oldGroup, oldInRaid, oldServer = GetNumGroupMembers, IsInRaid, GetServerTime
    local oldGossip, oldGossipFrame, oldProgress, oldButton = C_GossipInfo, GossipFrame, QuestFrameProgressPanel, QuestFrameCompleteButton
    local oldGUID, oldID, oldReady = UnitGUID, GetQuestID, IsQuestCompletable
    local oldNumItems, oldNumCurrencies, oldMoney = GetNumQuestItems, GetNumQuestCurrencies, GetQuestMoneyToGet
    local oldQuestItem, oldLink, oldComplete = GetQuestItemInfo, GetQuestItemLink, CompleteQuest
    local introductions = { [8460] = false, [8461] = false, [8464] = false, [86746] = false, [97327] = false }
    local batches = { [8466] = true, [8467] = true, [8469] = true, [86747] = true, [96246] = true }
    local carried = { [21377] = 2, [21383] = 0 }
    local map, x, y, faction, level = 1448, 0.51, 0.85, "Alliance", 60
    local rank, standing, isShared = 3, -3400, false
    local giver, openID, price, fee, count, itemID, writes = 11554, 8460, 0, 0, 5, 21377, 0
    local marker, offered, requiredReady, enabled = true, false, true, true
    local markerQuest = 8460
    quests, WhatNowCharacter = {}, nil
    Enum = setmetatable({ QuestFrequency = { Default = 0 } }, { __index = oldEnum or {} })
    Constants = setmetatable({ QuestLogConsts = { MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 25 } },
        { __index = oldConstants or {} })
    C_Map.GetBestMapForUnit = function() return map end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end
    UnitFactionGroup = function() return faction end
    UnitLevel = function() return level end
    GetServerTime = function() return 1800000000 end
    C_Reputation = { GetFactionDataByID = function(id)
        if id == 576 then
            return { factionID = id, reaction = rank, isAccountWide = isShared, currentStanding = standing,
                currentReactionThreshold = -6000, nextReactionThreshold = -3000 }
        end
    end }
    C_Item = { GetItemCount = function(id, bank, uses, reagentBank, accountBank)
        assert(bank == false and uses == false and reagentBank == false and accountBank == false)
        return carried[id]
    end }
    C_QuestLog = setmetatable({}, { __index = oldLog })
    C_QuestLog.GetInfo = function(index)
        local info = oldLog.GetInfo(index)
        info.frequency = 0
        return info
    end
    C_QuestLog.GetNextWaypoint = function() return map, x, y end
    C_QuestLog.GetQuestsOnMap = function()
        if marker then
            return {{ questID = markerQuest, mapID = map, x = x, y = y, isQuestStart = true, inProgress = false,
                isDaily = false, isCombatAllyQuest = false, isMeta = false, isMapIndicatorQuest = false }}
        end
    end
    C_QuestLog.IsRepeatableQuest = function(id)
        if batches[id] then return true end
        if introductions[id] ~= nil then return false end
    end
    C_QuestLog.IsAccountQuest = function(id)
        if batches[id] or introductions[id] ~= nil then return false end
    end
    C_QuestLog.IsQuestFlaggedCompleted = function(id) return introductions[id] end
    C_QuestLog.IsQuestDisabledForSession = function(id)
        if batches[id] or id == 97327 then return false end
    end
    C_QuestLog.GetRequiredMoney = function(id) return batches[id] and fee or 0 end
    C_GossipInfo = { GetAvailableQuests = function()
        if offered then return {{ questID = openID, title = "Observed offer", isIgnored = false }} end
    end }
    local function pane()
        local box = frame("Frame")
        function box:IsVisible() return self:IsShown() end
        function box:HookScript(event, handler) self.scripts[event] = handler end
        box:Hide()
        return box
    end
    GossipFrame, QuestFrameProgressPanel = pane(), pane()
    QuestFrameCompleteButton = {
        IsVisible = function() return QuestFrameProgressPanel:IsVisible() end,
        IsEnabled = function() return enabled end,
        Click = function() writes = writes + 1 end,
    }
    UnitGUID = function(unit)
        if unit == "npc" then return "Creature-0-0-0-0-" .. giver .. "-000001" end
    end
    GetQuestID = function() return openID end
    IsQuestCompletable = function() return requiredReady end
    GetNumQuestItems, GetNumQuestCurrencies = function() return 1 end, function() return 0 end
    GetQuestMoneyToGet = function() return price end
    GetQuestItemInfo = function() return "Shown item", nil, count end
    GetQuestItemLink = function() return "item:" .. itemID end
    CompleteQuest = function() writes = writes + 1 end
    local update = boot()
    SlashCmdList.WHATNOW("goal reputation")
    assert(hud() == "Check quest giver" and not detailsShown(),
        "Reputation focus should offer the current Timbermaw introduction")
    local objective = assert(namedFrame("WhatNowObjectiveIcon"))
    local function samplePlan()
        local previous = app.Planner.plan
        local result
        app.Planner.plan = function(...)
            result = previous(...)
            return result
        end
        update("UPDATE_FACTION")
        app.Planner.plan = previous
        return assert(result)
    end
    offered, marker = true, false
    GossipFrame:Show()
    update("GOSSIP_SHOW")
    assert(hud() == "Review quest offer")
    offered, quests = false, {{ id = 8460, title = "Timbermaw Ally", ready = false }}
    GossipFrame:Hide()
    update("QUEST_ACCEPTED", 8460)
    assert(hud() == "Do quest objectives" and not objective.target.item)
    quests[1].ready = true
    update("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest")
    quests = {}
    update("QUEST_TURNED_IN", 8460)
    local receipt = WhatNowCharacter.accepted[8460].key
    local flightIntent = WhatNowCharacter.flight.intent
    assert(WhatNowCharacter.progress[receipt].client and hud() == "Collect feathers"
        and objective.target.item == 21377 and not detailsShown())
    introductions[8460], introductions[8461] = true, true
    carried[21377] = 6
    SlashCmdList.WHATNOW("keep 21377 2")
    assert(hud() == "Collect feathers", "Protected feathers are unavailable for the batch")
    carried[21377] = 7
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check turn-in" and samplePlan().current.destination == "Grazle")
    x, y = 0.69, 0.082
    update("PLAYER_STOPPED_MOVING")
    assert(hud() == "Go to destination" and samplePlan().current.destination == "Nafien")
    x, y = 0.51, 0.85
    openID, offered = 8466, true
    GossipFrame:Show()
    update("GOSSIP_SHOW")
    assert(hud() == "Review turn-in")
    GossipFrame:Hide()
    QuestFrameProgressPanel:Show()
    update("QUEST_PROGRESS")
    local ready = samplePlan()
    assert(hud() == "Turn in materials" and ready.reservations["bag:21377"] == 5
        and objective.target.itemLink == "item:21377")
    count, itemID = 4, 21383
    update("QUEST_ITEM_UPDATE")
    assert(hud() == "Review turn-in" and not samplePlan().reservations["bag:21377"])
    count, itemID, price = 5, 21377, 1
    update("QUEST_ITEM_UPDATE")
    assert(hud() == "Review turn-in")
    price, enabled = 0, false
    update("QUEST_ITEM_UPDATE")
    assert(hud() == "Review turn-in")
    enabled, giver = true, 15395
    update("QUEST_ITEM_UPDATE")
    assert(hud() == "Check quest log", "A different giver cannot confirm this turn-in")
    giver, carried[21377] = 11554, 6
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check quest items")
    QuestFrameProgressPanel:Hide()
    assert(hud() == "Collect feathers")

    -- A native log entry and a separate reward remain the accepted quest authority.
    quests = {{ id = 8466, title = "Feathers for Grazle", ready = true }}
    carried[21377], fee = 7, 5
    update("QUEST_ACCEPTED", 8466)
    assert(hud() == "Review turn-in" and not samplePlan().reservations["bag:21377"])
    fee = 0
    update("QUEST_LOG_UPDATE")
    local firstBatch = WhatNowCharacter.accepted[8466].key
    assert(hud() == "Turn in materials" and not WhatNowCharacter.progress[firstBatch])
    carried[21377], standing, quests = 2, -3350, {}
    update("QUEST_TURNED_IN", 8466)
    update("QUEST_TURNED_IN", 8466)
    assert(WhatNowCharacter.progress[firstBatch].client and hud() == "Collect feathers")
    update = boot()
    assert(hud() == "Collect feathers" and not detailsShown())
    assert(WhatNowCharacter.progress[firstBatch].client)
    carried[21377] = secret
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check quest log", "An unreadable count cannot be treated as a deficit")
    carried[21377], quests = 7, {{ id = 8466, title = "Feathers for Grazle", ready = true }}
    update("QUEST_ACCEPTED", 8466)
    local secondBatch = WhatNowCharacter.accepted[8466].key
    assert(secondBatch ~= firstBatch and not WhatNowCharacter.progress[secondBatch] and hud() == "Turn in materials")
    quests, carried[21377] = {}, 2
    update("QUEST_TURNED_IN", 8466)
    assert(WhatNowCharacter.progress[firstBatch].client and WhatNowCharacter.progress[secondBatch].client)
    assert(WhatNowCharacter.flight.intent == flightIntent, "Local batches do not reopen the flight allowance")
    rank = 8
    update("UPDATE_FACTION")
    assert(hud() == "Check quest log")
    rank, isShared = 3, true
    update("UPDATE_FACTION")
    assert(hud() == "Check quest log")
    rank, isShared, faction, level = 3, false, "Horde", 60
    map, x, y, introductions[8464] = 1452, 0.278, 0.345, true
    update("ZONE_CHANGED_NEW_AREA")
    objective = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(hud() == "Collect beads" and objective.target.item == 21383)
    carried[21383] = 5
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check turn-in" and samplePlan().current.destination == "Salfa")
    SlashCmdList.WHATNOW("pause")
    assert(hud() == "Paused" and not objective:IsShown() and writes == 0)
    print("PASS Timbermaw local introductions, both collection supplies, native turn-in gates and repeated progress")

    map, x, y = 1447, 0.42, 0.389
    giver, markerQuest, marker, offered = 235903, 86746, true, false
    carried[235256], carried[273050] = 2, 5
    update("ZONE_CHANGED_NEW_AREA")
    SlashCmdList.WHATNOW("pause")
    assert(hud() == "Check quest giver" and samplePlan().current.quest == 86746,
        "Reputation focus should offer Ekkal's current Azshara introduction")
    marker, quests = false, {{ id = 86746, title = "The Legashi Threat", ready = false }}
    update("QUEST_ACCEPTED", 86746)
    assert(hud() == "Do quest objectives")
    quests[1].ready = true
    update("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest")
    quests = {}
    update("QUEST_TURNED_IN", 86746)
    local azsharaFlight = WhatNowCharacter.flight.intent
    assert(hud() == "Collect horns" and objective.target.item == 235256 and not detailsShown())
    assert(WhatNowCharacter.progress[WhatNowCharacter.accepted[86746].key].client)
    carried[235256], openID, itemID = 5, 86747, 235256
    QuestFrameProgressPanel:Show()
    update("QUEST_PROGRESS")
    assert(hud() == "Turn in materials" and objective.target.itemLink == "item:235256"
        and samplePlan().reservations["bag:235256"] == 5)
    SlashCmdList.WHATNOW("later")

    -- The two pouch quests have identical names, stock and giver.
    faction, openID, itemID = "Alliance", 96246, 273050
    update("QUEST_PROGRESS")
    assert(hud() == "Check quest log", "The repeatable pouch pane cannot replace the first quest")
    QuestFrameProgressPanel:Hide()
    C_GossipInfo.GetAvailableQuests = function()
        return {
            { questID = 96246, title = "Blackmaw Pouches", isIgnored = false },
            { questID = 97327, title = "Blackmaw Pouches", isIgnored = false },
        }
    end
    GossipFrame:Show()
    update("GOSSIP_SHOW")
    local firstOffer = samplePlan()
    assert(hud() == "Review quest offer" and firstOffer.current.quest == 97327
        and objective.target.item == 273050 and not firstOffer.reservations["bag:273050"])
    GossipFrame:Hide()
    openID, giver = 97327, 11554
    QuestFrameProgressPanel:Show()
    update("QUEST_PROGRESS")
    assert(hud() == "Check quest log", "The right pouch ID at the wrong giver cannot confirm a turn-in")
    giver = 235903
    update("QUEST_PROGRESS")
    assert(hud() == "Turn in materials" and samplePlan().current.quest == 97327
        and samplePlan().reservations["bag:273050"] == 5)
    QuestFrameProgressPanel:Hide()
    carried[273050], quests = 4, {{ id = 97327, title = "Blackmaw Pouches", ready = false }}
    update("QUEST_ACCEPTED", 97327)
    assert(hud() == "Prepare dungeon" and objective.target.item == 273050 and not samplePlan().current.point,
        "An accepted Blackmaw pouch shortage should offer scoped group preparation")

    local size, inRaid, inside = 3, true, false
    local instance, instanceKind, journal = 2974, "party", 601
    local entrances = {}
    local function pin(id, journalID, px, py)
        return { areaPoiID = id, journalInstanceID = journalID, position = { GetXY = function() return px, py end } }
    end
    GetNumGroupMembers, IsInRaid = function() return size end, function() return inRaid end
    IsInInstance = function() return inside, inside and "party" or "none" end
    GetInstanceInfo = function() return "Synthetic party", instanceKind, 1, "", 5, nil, nil, instance end
    C_EncounterJournal = {
        GetInstanceForGameMap = function(gameMap) assert(gameMap == 2974) return journal end,
        GetDungeonEntrancesForMap = function(uiMap) assert(uiMap == map) return entrances end,
    }
    local pouchOccurrence = WhatNowCharacter.accepted[97327].key
    update("GROUP_ROSTER_UPDATE")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Prepare dungeon" and samplePlan().current.groupConfirmation == false)
    inRaid = false
    update("UPDATE_FACTION")
    assert(hud() == "Prepare dungeon", "A readiness request from a raid cannot authorize this party")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Check entrance" and not samplePlan().current.point and not detailsShown())
    entrances = { pin(1, journal + 1, 0.49, 0.389) }
    update("QUEST_POI_UPDATE")
    assert(hud() == "Check entrance" and not samplePlan().current.point)
    entrances = { pin(2, journal, 0.49, 0.389), pin(3, journal, 0.58, 0.389) }
    update("QUEST_POI_UPDATE")
    assert(hud() == "Check entrance" and not samplePlan().current.point)
    entrances = { pin(2, journal, 0.95, 0.389) }
    update("QUEST_POI_UPDATE")
    assert(hud() == "Check entrance", "A distant matched pin cannot create a local bearing")
    entrances = { pin(2, journal, 0.49, 0.389) }
    update("QUEST_POI_UPDATE")
    assert(hud() == "Go to destination" and samplePlan().current.direction == "E")
    size = 2
    update("UPDATE_FACTION")
    assert(hud() == "Prepare dungeon", "A changed party size invalidates the confirmation")
    SlashCmdList.WHATNOW("group ready")
    update("GROUP_ROSTER_UPDATE")
    assert(hud() == "Prepare dungeon")
    SlashCmdList.WHATNOW("group ready")
    SlashCmdList.WHATNOW("role damage")
    assert(hud() == "Prepare dungeon")
    SlashCmdList.WHATNOW("group ready")
    update("ACTIVE_TALENT_GROUP_CHANGED")
    assert(hud() == "Prepare dungeon")
    SlashCmdList.WHATNOW("group ready")
    map, entrances = 1452, {}
    update("ZONE_CHANGED_INDOORS")
    assert(hud() == "Check entrance" and not samplePlan().current.point,
        "The old Azshara pin cannot guide movement in the new frame")
    entrances = { pin(4, journal, 0.42, 0.32) }
    update("QUEST_POI_UPDATE")
    local tunnel = samplePlan().current
    assert(hud() == "Go to destination" and tunnel.direction == "N" and tunnel.point.map == 1452)
    SlashCmdList.WHATNOW("session 30")
    local timed = samplePlan().current
    assert(timed and timed.quest == 8469 and timed.destination == "Salfa",
        "A finite session should prefer the available Winterspring exchange over a new Blackmaw pouch run")
    inside, instance = true, 2975
    update("ZONE_CHANGED_NEW_AREA")
    assert(hud() ~= "Collect pouches")
    instance, instanceKind = 2974, "raid"
    update("ZONE_CHANGED_NEW_AREA")
    assert(hud() ~= "Collect pouches")
    instanceKind = "party"
    update("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Collect pouches" and objective.target.item == 273050 and not samplePlan().current.point)
    carried[273050] = 5
    SlashCmdList.WHATNOW("keep 273050 2")
    assert(hud() == "Collect pouches" and not samplePlan().reservations["bag:273050"])
    carried[273050] = 7
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Return to giver" and not samplePlan().current.point
        and not WhatNowCharacter.progress[pouchOccurrence])
    inside, map, entrances = false, 1447, {}
    quests[1].ready = true
    update("ZONE_CHANGED_NEW_AREA")
    local firstPouches = WhatNowCharacter.accepted[97327].key
    assert(hud() == "Turn in materials" and firstPouches == pouchOccurrence
        and not WhatNowCharacter.progress[firstPouches])
    assert(WhatNowCharacter.prefs.sessionSeconds == 1800)
    print("PASS Blackmaw group confirmation, timed entry deferral, exact instance and pouch stock")
    carried[273050] = 14
    quests[2] = { id = 96246, title = "Blackmaw Pouches", ready = true }
    update("QUEST_ACCEPTED", 96246)
    local earlyRepeat = WhatNowCharacter.accepted[96246].key
    local confusedLog = samplePlan()
    assert(confusedLog.current.quest == 97327 and confusedLog.reservations["bag:273050"] == 5,
        "A premature repeat log entry cannot outrank or reserve stock beside the unfinished first exchange")
    quests[2] = nil
    update("QUEST_REMOVED", 96246)
    SlashCmdList.WHATNOW("session auto")
    carried[273050], quests, standing = 2, {}, -3200
    update("QUEST_TURNED_IN", 97327)
    assert(WhatNowCharacter.progress[firstPouches].client and objective.target.item == 273050
        and samplePlan().current.quest == 96246 and hud() == "Prepare dungeon")
    entrances = { pin(5, journal, 0.49, 0.389) }
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Go to destination" and samplePlan().current.quest == 96246)
    SlashCmdList.WHATNOW("pin")
    local pinnedPouches, hornBatch = WhatNowCharacter.pinned, "timbermaw:86747"
    assert(pinnedPouches == samplePlan().current.key)
    local deferredHorns = WhatNowCharacter.later[hornBatch]
    WhatNowCharacter.later[hornBatch] = nil
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check turn-in" and samplePlan().current.quest == 86747,
        "A ready nearby Timbermaw exchange should outrank a timed, pinned new pouch run")
    assert(WhatNowCharacter.pinned == pinnedPouches)
    WhatNowCharacter.later[hornBatch] = deferredHorns
    update("QUEST_LOG_UPDATE")
    local afterExchange = samplePlan()
    assert((not afterExchange.current or afterExchange.current.quest ~= 96246)
        and not namedFrame("WhatNowDirectionArrow"):IsShown())
    SlashCmdList.WHATNOW("session auto")
    SlashCmdList.WHATNOW("pin")
    update = boot()
    objective = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(hud() == "Prepare dungeon" and not samplePlan().current.point,
        "The eligible repeat needs a fresh group confirmation after reload")
    introductions[97327], carried[273050], openID = secret, 7, 96246
    QuestFrameProgressPanel:Show()
    update("QUEST_PROGRESS")
    assert(hud() == "Check quest log", "Unreadable history must leave the repeat unconfirmed")
    introductions[97327] = true
    update("QUEST_PROGRESS")
    assert(hud() == "Turn in materials" and objective.target.itemLink == "item:273050"
        and samplePlan().current.quest == 96246 and samplePlan().reservations["bag:273050"] == 5)
    QuestFrameProgressPanel:Hide()
    quests = {{ id = 96246, title = "Blackmaw Pouches", ready = true }}
    update("QUEST_ACCEPTED", 96246)
    local repeatPouches = WhatNowCharacter.accepted[96246].key
    assert(firstPouches ~= repeatPouches and earlyRepeat ~= repeatPouches
        and not WhatNowCharacter.progress[earlyRepeat] and not WhatNowCharacter.progress[repeatPouches])
    carried[273050], quests = 2, {}
    update("QUEST_TURNED_IN", 96246)
    assert(WhatNowCharacter.progress[firstPouches].client and WhatNowCharacter.progress[repeatPouches].client)
    assert(WhatNowCharacter.flight.intent == azsharaFlight and writes == 0)

    WhatNowCharacter, quests, C_QuestLog = oldSave, oldQuests, oldLog
    C_Item, C_Reputation, Enum, Constants = oldItem, oldRep, oldEnum, oldConstants
    C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition, UnitFactionGroup, UnitLevel = oldMap, oldPosition, oldFaction, oldLevel
    IsInInstance, GetInstanceInfo, C_EncounterJournal = oldInside, oldInstance, oldJournal
    GetNumGroupMembers, IsInRaid, GetServerTime = oldGroup, oldInRaid, oldServer
    C_GossipInfo, GossipFrame, QuestFrameProgressPanel, QuestFrameCompleteButton = oldGossip, oldGossipFrame, oldProgress, oldButton
    UnitGUID, GetQuestID, IsQuestCompletable = oldGUID, oldID, oldReady
    GetNumQuestItems, GetNumQuestCurrencies, GetQuestMoneyToGet = oldNumItems, oldNumCurrencies, oldMoney
    GetQuestItemInfo, GetQuestItemLink, CompleteQuest = oldQuestItem, oldLink, oldComplete
    app, frames, SlashCmdList.WHATNOW = oldApp, oldFrames, oldSlash
    print("PASS Ekkal's horn route and separate first and repeatable pouch exchanges protect stock and progress")
end

do
    local globals = { "C_Item", "C_Container", "C_Map", "C_QuestLog", "C_Reputation", "C_GossipInfo", "GossipFrame",
        "QuestFrameProgressPanel", "QuestFrameCompleteButton", "UnitFactionGroup", "UnitGUID", "GetPlayerFacing",
        "GetServerTime", "GetQuestID", "GetQuestItemInfo", "GetQuestItemLink", "GetNumQuestItems", "GetNumQuestCurrencies",
        "GetQuestMoneyToGet", "IsQuestCompletable", "Constants", "Enum", "CompleteQuest", "AcceptQuest", "EquipItemByName" }
    local previous, saved, oldQuests, oldClass = {}, WhatNowCharacter, quests, class
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    for _, name in ipairs(globals) do previous[name] = _G[name] end
    local map, x, y, faction = 1422, 0.412, 0.836, "Alliance"
    local npc, questID, pane = 10840, 5401, nil
    local standing, accountWide, fee, requiredItem, requiredCount = 5, false, 0, 12840, 20
    local commission, minion, paladin = 12846, 12840, 8414
    local counts, done, equipped, bagRoom = {}, {}, nil, 2
    local exchanges = { [5402] = true, [5403] = true, [5404] = true, [5406] = true, [5407] = true,
        [5408] = true, [5508] = true, [5509] = true, [5510] = true }
    local writes = 0
    local function unwantedWrite() writes = writes + 1 end
    CompleteQuest, AcceptQuest, EquipItemByName = unwantedWrite, unwantedWrite, unwantedWrite
    UnitFactionGroup, GetPlayerFacing = function() return faction end, function() return 0 end
    GetServerTime = function() return 1800024400 end
    UnitGUID = function(unit) if unit == "npc" then return "Creature-0-1-2-3-" .. npc .. "-0" end end
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function() return 4000, 4000 end,
        GetMapInfo = function() return { name = "Synthetic Plaguelands" } end,
    }, { __index = previous.C_Map })
    C_Item = setmetatable({
        GetItemCount = function(id, bank) assert(not bank) return counts[id] or 0 end,
        IsEquippedItem = function(id) return id == equipped end,
        GetItemIconByID = function() return 133700 end,
    }, { __index = previous.C_Item })
    C_Container = { GetContainerNumFreeSlots = function(bag) if bag == 0 then return bagRoom, 0 end end }
    Constants = { QuestLogConsts = { MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 25 } }
    Enum = setmetatable({ BagIndex = { Backpack = 0 }, QuestFrequency = { Default = 0 } }, { __index = previous.Enum })
    C_Reputation = { GetFactionDataByID = function(id)
        if id == 529 then return { factionID = id, reaction = standing, isAccountWide = accountWide,
            currentStanding = 3400, currentReactionThreshold = 3000, nextReactionThreshold = 9000 } end
    end }
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local row = previous.C_QuestLog.GetInfo(index)
            row.frequency = 0
            return row
        end,
        GetNextWaypoint = function() return map, x, y end,
        GetQuestTagInfo = function() end,
        IsAccountQuest = function() return false end,
        IsRepeatableQuest = function(id) return exchanges[id] == true end,
        IsQuestDisabledForSession = function() return false end,
        IsQuestFlaggedCompleted = function(id) return done[id] == true end,
        IsQuestTask = function() return false end,
        GetRequiredMoney = function() return fee end,
    }, { __index = previous.C_QuestLog })
    C_GossipInfo = { GetAvailableQuests = function()
        if pane == "gossip" then return {{ questID = questID, title = "Native-shaped offer", isIgnored = false }} end
    end }
    GossipFrame = { IsVisible = function() return pane == "gossip" end }
    QuestFrameProgressPanel = { IsVisible = function() return pane == "progress" end }
    QuestFrameCompleteButton = { IsVisible = function() return pane == "progress" end, IsEnabled = function() return true end }
    GetQuestID, IsQuestCompletable = function() return questID end, function() return true end
    GetNumQuestItems, GetNumQuestCurrencies = function() return 1 end, function() return 0 end
    GetQuestMoneyToGet = function() return fee end
    GetQuestItemInfo = function() return "Shown stone", 133700, requiredCount end
    GetQuestItemLink = function() return "item:" .. requiredItem end
    WhatNowCharacter, quests, class = nil, {}, "WARRIOR"
    local event = boot()
    SlashCmdList.WHATNOW("content pve")
    SlashCmdList.WHATNOW("goal reputation")
    assert(hud() == "Find Argent officer" and namedFrame("WhatNowDirectionArrow"):IsShown(),
        "A nearby cap-level character has the faction-correct Commission route")
    bagRoom = 0
    event("BAG_UPDATE_DELAYED")
    assert(hud() ~= "Find Argent officer" and hud() ~= "Check bag space", "An unsolicited trip needs bag room")
    bagRoom = 2
    x, npc, pane = 0.430, 10839, "gossip"
    event("GOSSIP_SHOW")
    assert(hud() ~= "Accept Commission", "Another NPC cannot establish the Commission offer")
    npc = 10840
    for id = 1, 25 do quests[id] = { id = 952000 + id, title = "Unrelated quest", ready = false } end
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() == "Check quest space")
    quests = {}
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Accept Commission" and namedFrame("WhatNowObjectiveIcon").target.item == commission and not detailsShown())
    pane, quests = nil, {{ id = 5401, title = "Argent Dawn Commission", ready = true }}
    event("GOSSIP_CLOSED")
    event("QUEST_ACCEPTED", 5401)
    local picked = WhatNowCharacter.accepted[5401].key
    bagRoom = 0
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check bag space" and not WhatNowCharacter.progress[picked])
    bagRoom = 2
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Collect Commission" and not WhatNowCharacter.progress[picked])
    counts[commission], done[5401], quests = 1, true, {}
    event("QUEST_TURNED_IN", 5401, 0, 0)
    assert(WhatNowCharacter.progress[picked].client and hud() == "Equip Argent trinket")
    equipped = commission
    event("PLAYER_EQUIPMENT_CHANGED", 13)
    assert(hud() == "Find Sorrow Hill" and namedFrame("WhatNowDirectionArrow"):IsShown())
    x, y = 0.499, 0.780
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Gather Scourgestones" and namedFrame("WhatNowObjectiveIcon").target.item == minion)
    SlashCmdList.WHATNOW("session 30")
    assert(hud() ~= "Gather Scourgestones", "Unknown collection time cannot establish a timed fit")
    SlashCmdList.WHATNOW("session auto")
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() ~= "Gather Scourgestones")
    SlashCmdList.WHATNOW("content pve")

    x, y, class, questID, pane = 0.430, 0.836, "PALADIN", 5402, "progress"
    quests = {{ id = paladin, title = "Dispelling Evil", ready = true }}
    counts[minion] = 20
    event("QUEST_PROGRESS")
    assert(hud() ~= "Turn in stones", "The Paladin's active quest protects its full stack")
    SlashCmdList.WHATNOW("keep 12840 5")
    counts[minion], fee = 44, 0
    event("BAG_UPDATE_DELAYED")
    assert(hud() ~= "Turn in stones", "The protected stock and class stack both need room")
    counts[minion], fee = 45, 1
    event("QUEST_ITEM_UPDATE")
    assert(hud() == "Review stone exchange", "Unverified coin terms never become a ready exchange")
    fee, requiredItem = 0, 12841
    event("QUEST_ITEM_UPDATE")
    assert(hud() == "Review stone exchange")
    requiredItem, npc = minion, 10839
    event("QUEST_ITEM_UPDATE")
    assert(hud() ~= "Turn in stones")
    npc = 10840
    event("QUEST_ITEM_UPDATE")
    local first = WhatNowCharacter.accepted[5402].key
    assert(hud() == "Turn in stones" and not WhatNowCharacter.progress[first])
    SlashCmdList.WHATNOW("pin")
    assert(WhatNowCharacter.pinned == first)
    counts[minion] = 25
    event("QUEST_TURNED_IN", 5402, 0, 0)
    event("QUEST_TURNED_IN", 5402, 0, 0)
    assert(WhatNowCharacter.progress[first].client and WhatNowCharacter.accepted[5402].key == first and not WhatNowCharacter.pinned)
    pane = nil
    event("QUEST_FINISHED")
    counts[minion], pane = 45, "progress"
    event("QUEST_PROGRESS")
    local second = WhatNowCharacter.accepted[5402].key
    assert(second ~= first and hud() == "Turn in stones" and not WhatNowCharacter.progress[second])
    counts[minion], pane = 25, nil
    event("QUEST_TURNED_IN", 5402, 0, 0)
    assert(WhatNowCharacter.progress[first].client and WhatNowCharacter.progress[second].client)

    class, faction, equipped, quests = "WARRIOR", "Horde", 19812, {}
    map, x, y, npc, questID, pane = 1420, 0.831, 0.685, 10839, 5407, "progress"
    requiredItem, requiredCount, counts[12841] = 12841, 10, 10
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Turn in stones" and namedFrame("WhatNowObjectiveIcon").target.item == 12841)
    map, x, y, npc, questID, faction = 1423, 0.716, 0.501, 11039, 5508, "Alliance"
    requiredItem, requiredCount, counts[12843] = 12843, 1, 1
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Turn in stones" and namedFrame("WhatNowObjectiveIcon").target.item == 12843)
    accountWide = true
    event("UPDATE_FACTION")
    assert(hud() ~= "Turn in stones", "Account-wide or uncertain standing cannot drive character-specific guidance")
    pane, accountWide = nil, false
    event("QUEST_FINISHED")
    local routineID = 952501
    quests = {{ id = routineID, title = "Synthetic ordinary routine", ready = false }}
    SlashCmdList.WHATNOW("goal auto")
    local routine = WhatNowCharacter.accepted[routineID].key
    assert(WhatNowCharacter.current == routine)
    pane = "progress"
    event("QUEST_PROGRESS")
    assert(hud() == "Turn in stones" and WhatNowCharacter.current == routine, "A live exchange leaves the Auto routine saved")
    pane, quests = nil, {}
    event("QUEST_FINISHED")
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.progress[picked].client and WhatNowCharacter.progress[first].client
            and WhatNowCharacter.progress[second].client, "Rollback preserves separate reputation quest receipts")
    end
    boot()
    assert(not detailsShown() and WhatNowCharacter.progress[second].client and writes == 0)
    WhatNowCharacter, quests, class = saved, oldQuests, oldClass
    for _, name in ipairs(globals) do _G[name] = previous[name] end
    app, frames, SlashCmdList.WHATNOW = oldApp, oldFrames, oldSlash
    print("PASS three Argent Dawn camps, Commission, Sorrow Hill, Paladin stock, distinct exchanges and rollback")
end

event("QUEST_LOG_UPDATE")
assert(hud() == "Turn in quest", "Position and log refresh cannot award a quest")
event("QUEST_TURNED_IN", 900001)
event("QUEST_TURNED_IN", 900001)
assert(hud() == "Do quest objectives")
assert(WhatNowCharacter.progress["quest:900001:1"].client)
assert(not WhatNowCharacter.progress[WhatNowCharacter.current])
SlashCmdList.WHATNOW("done")
assert(hud() == "No verified task")
assert(WhatNowCharacter.progress[WhatNowCharacter.lastManual].manual)
SlashCmdList.WHATNOW("undo")
assert(hud() == "Do quest objectives")
print("PASS idempotent reward, manual provenance and undo")

SlashCmdList.WHATNOW("pause")
event = boot()
assert(hud() == "Paused" and not detailsShown())
combat = true
event("PLAYER_REGEN_DISABLED")
combat = false
event("PLAYER_REGEN_ENABLED")
assert(hud() == "Paused")
SlashCmdList.WHATNOW("pause")
assert(hud() == "Do quest objectives")
waypoint = true
event("USER_WAYPOINT_UPDATED")
assert(hud() == "Map marker active" and not detailsShown())
SlashCmdList.WHATNOW("owner whatnow")
assert(hud() == "Do quest objectives")
print("PASS reload, pause, and explicit navigation ownership")

do
    local nativeWaypoint = C_Map.HasUserWaypoint
    local clearWaypoint, setWaypoint = C_Map.ClearUserWaypoint, C_Map.SetUserWaypoint
    local function disallowWaypointChange()
        error("Guidance must leave existing waypoints alone")
    end
    C_Map.ClearUserWaypoint, C_Map.SetUserWaypoint = disallowWaypointChange, disallowWaypointChange
    C_Map.HasUserWaypoint = nil
    SlashCmdList.WHATNOW("owner auto")
    assert(hud() == "Do quest objectives")
    C_Map.HasUserWaypoint = function() return secret end
    event("USER_WAYPOINT_UPDATED")
    assert(hud() == "Do quest objectives")
    SlashCmdList.WHATNOW("owner other")
    assert(hud() == "Other guide selected" and not detailsShown())
    local report = readDiagnostic()
    assert(report:find("navigation=Other guide\nmap waypoint=unknown", 1, true))
    SlashCmdList.WHATNOW("details")
    local follow, body
    local details = assert(namedFrame("WhatNowDetails"))
    for _, control in ipairs(frames) do
        if control.parent == details and control.text == "Follow WhatNow" then follow = control end
        if control.kind == "FontString" and control.text and control.text:find("Choose Follow WhatNow", 1, true) then
            body = control
        end
    end
    assert(follow and follow:IsShown() and body and body.text:find("set to Other guide", 1, true))

    C_Map.HasUserWaypoint = nativeWaypoint
    SlashCmdList.WHATNOW("owner auto")
    assert(hud() == "Map marker active" and body.text:find("game has an active map waypoint", 1, true))
    assert(readDiagnostic():find("navigation=Auto\nmap waypoint=active", 1, true))
    local current, questProgress = WhatNowCharacter.current, WhatNowCharacter.progress
    follow.scripts.OnClick(follow)
    assert(hud() == "Do quest objectives" and waypoint and detailsShown() and not follow:IsShown())
    assert(WhatNowCharacter.prefs.owner == "whatnow" and WhatNowCharacter.current == current
        and WhatNowCharacter.progress == questProgress)
    assert(readDiagnostic():find("navigation=WhatNow\nmap waypoint=active", 1, true))
    SlashCmdList.WHATNOW("details")
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.prefs.owner == "whatnow" and waypoint and hud() == "Do quest objectives")
        event = boot()
        assert(WhatNowCharacter.prefs.owner == "whatnow" and not detailsShown())
    end
    SlashCmdList.WHATNOW("owner auto")
    assert(hud() == "Map marker active" and not detailsShown())
    waypoint = false
    event("USER_WAYPOINT_UPDATED")
    assert(hud() == "Do quest objectives" and not detailsShown())
    assert(readDiagnostic():find("navigation=Auto\nmap waypoint=clear", 1, true))
    SlashCmdList.WHATNOW("owner whatnow")
    waypoint = true
    event("USER_WAYPOINT_UPDATED")
    C_Map.ClearUserWaypoint, C_Map.SetUserWaypoint = clearWaypoint, setWaypoint
    print("PASS exact navigation causes, deliberate handoff, paused map guidance, diagnosis and rollback")
end

local E = app.Evidence
local fresh = app.Forever.capture(7, {})
assert(E.value(fresh, "cash") == 123)
fresh.revision = 8
assert(E.value(fresh, "cash") == nil)
local known = { op = "eq", fact = "cash", value = 0 }
local unknown = { op = "eq", fact = "missing", value = true }
cash = 0
fresh = app.Forever.capture(9, {})
assert(E.check({ op = "any", terms = { unknown, known } }, fresh) == true)
assert(E.check({ op = "all", terms = { unknown, known } }, fresh) == nil)
assert(E.check({ op = "not", term = unknown }, fresh) == nil)
cash = secret
fresh = app.Forever.capture(10, {})
assert(E.value(fresh, "cash") == nil)
assert(E.point(90001, -0.3, 0.4) == nil)
print("PASS three-valued gates, stale revisions and secret values")

WhatNowCharacter = { schema = 99, untouched = true }
event = boot()
assert(hud() == "Needs check" and WhatNowCharacter.untouched)
print("PASS a future save schema is preserved")

local state = app.State.open(nil)
fresh = {
    revision = 13, compatible = true,
    facts = { unsafe = E.observed(false, "fixture", 13), linen = E.observed(3, "fixture", 13) },
}
local plan = app.Planner.plan(state, fresh, {
    { key = "b", priority = 1, costs = { linen = 2 } },
    { key = "a", priority = 1, costs = { linen = 2 } },
})
assert(plan.current.key == "a" and plan.next == nil and plan.reservations.linen == 2)
assert(not app.Planner.commit(state, plan, 14))
assert(app.Planner.commit(state, plan, 13))
print("PASS atomic reservation selection and stale commit rejection")

local Routes, Budget = app.Routes, app.Budget
local function point(map, x, frameID)
    return { map = map, x = x, y = 0.5, width = 1000, height = 1000, frame = frameID }
end
assert(Routes.direction(point(1, 0.4), point(1, 0.5)) == "E")
assert(Routes.distance(point(1, 0.4, 1), point(1, 0.5, 2)) == nil)
assert(Routes.distance(point(1, 0.4), point(2, 0.5)) == nil)
local edges = {
    { from = "here", to = "pier", available = true, mode = "walk", fare = 0, seconds = 10 },
    { from = "pier", to = "goal", available = true, mode = "boat", fare = 0, seconds = 20 },
    { from = "here", to = "goal", available = true, mode = "hearth", fare = 0, seconds = 5 },
    { from = "here", to = "goal", available = nil, mode = "portal", fare = 0, seconds = 1 },
}
assert(Routes.find(edges, "here", "goal", {}).edges[1].mode == "hearth")
assert(Routes.find(edges, "here", "goal", {saveHearth = true}).seconds == 30)
assert(Routes.find(edges, "here", "goal", {saveHearth = true, seconds = 20}) == nil)
print("PASS exact map frames and bounded travel alternatives")

do
    -- The travel contract's synthetic itinerary has no cooldown recovery before the return.
    local itinerary = {
        { from = "start", to = "hub", available = true, mode = "walk", fare = 0, seconds = 360 },
        { from = "start", to = "hub", available = true, mode = "hearth", fare = 0, seconds = 30 },
        { from = "hub", to = "field", available = true, mode = "walk", fare = 0, seconds = 840 },
        { from = "field", to = "work done", available = true, mode = "work", fare = 0, seconds = 600 },
        { from = "work done", to = "finish", available = true, mode = "walk", fare = 0, seconds = 840 },
        { from = "work done", to = "finish", available = true, mode = "hearth", fare = 0, seconds = 30 },
    }
    local throughFinish = Routes.find(itinerary, "start", "finish", {})
    assert(throughFinish.seconds == 1830 and throughFinish.edges[1].mode == "walk")
    assert(throughFinish.edges[4].mode == "hearth", "Preserve Hearthstone for the more valuable return")
    local earlyUse = { unpack(itinerary, 2) }
    assert(Routes.find(earlyUse, "start", "finish", {}).seconds == 2310)
    assert(Routes.find(itinerary, "start", "hub", {}).edges[1].mode == "hearth")
    assert(not Routes.find(itinerary, "start", "finish", { seconds = 1800 }))
    print("PASS bounded route search preserves Hearthstone when the same itinerary benefits more later")
end

state = app.State.open(nil)
state.prefs.cashReserve = 100
fresh.facts.cash = E.observed(1100, "fixture", fresh.revision)
local budget = Budget.open(state, "goal1", fresh, 100)
assert(budget.allowance == 90 and budget.spent == 0)
assert(Budget.canReserve(budget, state.prefs, 80, 1100, 100))
assert(not Budget.canReserve(budget, state.prefs, 80, 150, 0))
assert(not Budget.canReserve(budget, state.prefs, 91, 1100, 0))
budget.reservation = { id = 99, slot = 4, fare = 80, point = point(2, 0.3) }
assert(not Budget.book(budget, { id = 99, slot = 7, fare = 80 }, 1100))
assert(not Budget.book(budget, { id = 98, slot = 4, fare = 80 }, 1100))
assert(not Budget.book(budget, { id = 99, slot = 4, fare = 81 }, 1100))
assert(Budget.book(budget, { id = 99, slot = 4, fare = 80 }, 1100))
Budget.observe(budget, true, nil, 1020, true)
Budget.observe(budget, true, nil, 1020, true)
assert(budget.spent == 80)
Budget.observe(budget, false, point(3, 0.3), 1020, true)
assert(budget.lastArrival == "different or unreadable destination" and not budget.pending)
assert(Budget.open(state, "substitution", fresh, 0) == budget)
assert(not Budget.canReserve(budget, state.prefs, 15, 1000, 0))
app.State.record(state, "goal1", "client")
local renewed = Budget.open(state, "goal2", fresh, 0)
assert(renewed.spent == 0 and renewed.totalSpent == 80 and renewed.allowance == 100)
Budget.replace(state, 45)
assert(renewed.allowance == 45 and renewed.totalSpent == 80)
print("PASS finite flight intent, payment idempotence and wrong arrival")

local capture, Q = app.Forever.capture, app.Quests
local week = 1700000010
local groups = 5
Enum = { QuestFrequency = { Weekly = 2 } }
C_DateAndTime = { GetWeeklyResetStartTime = function() return week end }
GetNumGroupMembers = function() return groups end
quests = {{ id = 96088, title = "Synthetic weekly", map = 90001, ready = false }}
local info = C_QuestLog.GetInfo
C_QuestLog.GetInfo = function(index)
    local record = info(index)
    if app.Quests.weeklyDungeon[record.questID] then record.frequency = 2 end
    return record
end
C_Item = { GetItemNameByID = function(id) return "Synthetic item " .. id end }
C_QuestLog.GetQuestObjectives = function(id)
    if id == 96088 then
        return {
            { text = "Synthetic item 272026: 0/1", type = "item", numRequired = 1, numFulfilled = 0, finished = false },
            { text = "0/1 Synthetic item 272027", type = "item", numRequired = 1, numFulfilled = 0, finished = false },
            { text = "Synthetic item 272028", type = "item", numRequired = 1, numFulfilled = 0, finished = false },
        }
    end
end
state = app.State.open(nil)
fresh = capture(15, {}, {})
local weekly = Q.candidates(state, fresh)[1]
assert(weekly.label == "Prepare dungeon" and weekly.weekly == week and not weekly.point)
fresh = capture(16, {}, {groupQuest = 96088, groupOccurrence = weekly.key})
assert(Q.candidates(state, fresh)[1].label == "Collect quest item")
groups = 0
fresh = capture(17, {}, {groupQuest = 96088, groupOccurrence = weekly.key})
assert(Q.candidates(state, fresh)[1].label == "Prepare dungeon")
assert(app.State.rewardQuest(state, 96088, nil, week))
assert(#Q.candidates(state, fresh) == 0)
week = week + 604800
fresh = capture(18, {}, {})
local repeatQuest = Q.candidates(state, fresh)[1]
assert(repeatQuest.key ~= weekly.key and state.progress[weekly.key].client)
print("PASS weekly occurrence reuse and group readiness")

quests = {}
local completed = {[93197] = false, [93406] = false}
C_GossipInfo = { GetAvailableQuests = function() return {{questID = 93406, title = "Synthetic mail"}} end }
C_QuestLog.IsAccountQuest = function() return false end
C_QuestLog.IsQuestFlaggedCompleted = function(id) return completed[id] end
Constants = { QuestLogConsts = { MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 35 } }
fresh = capture(19, {}, {gossip = true})
assert(Q.candidates(state, fresh)[1].label == "Check quest log")
completed[93197] = true
fresh = capture(20, {}, {gossip = true})
assert(Q.candidates(state, fresh)[1].label == "Accept quest")
fresh = capture(21, {}, {gossip = false})
assert(#Q.candidates(state, fresh) == 0)
print("PASS authored chain gated by the current NPC offer and prerequisite history")

cash, waypoint = 5000, false
state = app.State.open(nil)
Enum.FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 }
Enum.UIMapType = { Zone = 3, Micro = 5 }
GetTaxiMapID = function() return 90005 end
TaxiNodeCost = function(slot) if slot == 4 then return 40 end end
C_Map.GetMapInfoAtPosition = function() return {mapID = 90002, mapType = 3} end
C_Map.GetWorldPosFromMapPos = function(_, vector) return 1, vector end
C_Map.GetMapPosFromWorldPos = function(_, vector, map) return map, vector end
C_TaxiMap = { GetAllTaxiNodes = function()
    return {
        {nodeID = 9001, name = "Origin", state = 0, slotIndex = 1},
        {nodeID = 9002, name = "Offered stop", state = 1, slotIndex = 4,
            position = {GetXY = function() return 0.4, 0.5 end}, isMapLayerTransition = false, useSpecialIcon = false},
        {nodeID = 9003, name = "Locked stop", state = 2, slotIndex = 5},
    }
end }
quests = {{ id = 900004, title = "Synthetic flight objective", map = 90002, ready = false }}
fresh = capture(22, {}, {taxi = true})
assert(fresh.taxi.nodes[3].state == "unreachable" and fresh.taxi.nodes[3].fare == nil)
plan = app.Planner.plan(state, fresh, Q.candidates(state, fresh))
Routes.guidance(state, plan, fresh)
assert(plan.current.label == "Take flight" and state.flight.reservation.fare == 40)
fresh = capture(23, {}, {})
plan = app.Planner.plan(state, fresh, Q.candidates(state, fresh))
Routes.guidance(state, plan, fresh)
assert(plan.current.label == "Check route" and state.flight.reservation == nil)
print("PASS adapter-shaped taxi offer, fare and scope loss")
Enum.FlightPathFaction = { Neutral = 0, Horde = 1, Alliance = 2 }
C_TaxiMap.GetTaxiNodesForMap = function()
    return {
        { name = "Nearby discovered master", faction = 2, isUndiscovered = false,
            position = {GetXY = function() return 0.5, 0.5 end} },
        { name = "Nearby undiscovered master", faction = 2, isUndiscovered = true,
            position = {GetXY = function() return 0.45, 0.5 end} },
    }
end
fresh = capture(24, {}, {})
plan = app.Planner.plan(state, fresh, Q.candidates(state, fresh))
app.Forever.captureFlightApproach(fresh, plan.current.point)
Routes.guidance(state, plan, fresh)
assert(plan.current.label == "Check flight" and plan.current.destination == "Nearby discovered master"
    and plan.current.direction == "E")

local function mockFreeOutputSlots()
    local oldContainer, oldIndexes = C_Container, Enum.BagIndex
    Enum.BagIndex = { Backpack = 0 }
    C_Container = { GetContainerNumFreeSlots = function() return 10, 0 end }
    return function() C_Container, Enum.BagIndex = oldContainer, oldIndexes end
end
local restoreOutputSlots = mockFreeOutputSlots()
local inventory = { [2589] = 8, [2320] = 3, [2996] = 0, [4238] = 0 }
C_Item = {
    GetItemCount = function(id, bank, uses, reagentBank, accountBank)
        assert(bank == false and uses == false and reagentBank == false and accountBank == false)
        return inventory[id] or 0
    end,
    GetItemInfo = function()
        return "Synthetic item", nil, nil, nil, nil, nil, nil, nil, nil, nil, 5
    end,
}
C_TradeSkillUI = {
    IsTradeSkillLinked = function() return false end,
    IsTradeSkillGuild = function() return false end,
    IsNPCCrafting = function() return false end,
    GetBaseProfessionInfo = function() return {professionID = 123} end,
    IsRecipeInSkillLine = function(id) return id == 2963 or id == 3755 end,
    GetRecipeInfo = function(id) return {learned = true, disabled = false, craftable = id == 2963 or inventory[2996] >= 3} end,
    GetRecipeSchematic = function(id)
        local recipe = app.Professions.recipes[id]
        local slots = {}
        for item, count in pairs(recipe.inputs) do
            slots[#slots + 1] = {reagents = {{itemID = tonumber(item)}}, quantityRequired = count, required = true}
        end
        return {outputItemID = recipe.output, quantityMin = 1, quantityMax = 1, reagentSlotSchematics = slots}
    end,
}
state = app.State.open(nil)
state.prefs.materialReserve = { [2589] = 2 }
fresh = capture(24, state.prefs)
app.Character.capture(fresh, state, {trade = true, craftRequest = true})
assert(app.Professions.request(state, fresh, 3755, 1))
fresh = capture(24, state.prefs)
app.Character.capture(fresh, state, {trade = true})
local craft = app.Professions.candidate(state, fresh)
assert(craft.label == "Craft materials" and craft.costs["bag:2589"] == 6)
inventory[2320] = 0
fresh = capture(24, state.prefs)
app.Character.capture(fresh, state, {trade = true})
craft = app.Professions.candidate(state, fresh)
assert(craft.label == "Craft materials" and craft.costs["bag:2589"] == 6,
    "Missing thread must leave a ready intermediate batch actionable")
local bolt = app.Professions.recipes[2963]
local sharedCosts, sharedMissing, sharedBatch = app.Professions.stockCosts(state, fresh, bolt, 2, { ["bag:2589"] = 4 })
assert(sharedCosts["bag:2589"] == 4 and sharedMissing[1].count == 2 and sharedBatch == 1,
    "Materials retained for the final stage reduce the current intermediate batch")
inventory[2589] = 2
state.prefs.materialBudget = 6
fresh = capture(24, state.prefs)
app.Character.capture(fresh, state, {trade = true})
fresh.facts.cash = app.Evidence.observed(100, "Synthetic purse", fresh.revision)
fresh.materialBank = { stacks = { [2320] = {} } }
fresh.materialMerchant = { offers = { [2996] = {
    {name = "Synthetic bolt offer", price = 2, bundle = 1, bundles = 3, fittingBundles = 3, affordable = true},
} } }
craft = app.Professions.candidate(state, fresh)
assert(craft.label == "Buy materials" and craft.costs.cash == 6 and craft.item == 2996,
    "A blocked thread transfer must leave an affordable bolt offer accessible")
state.prefs.materialBudget = nil
inventory[2320] = 3
inventory[2996], inventory[2589] = 3, 2
fresh = capture(25, state.prefs)
app.Character.capture(fresh, state, {trade = true})
craft = app.Professions.candidate(state, fresh)
assert(craft.label == "Craft items" and craft.costs["bag:2996"] == 3)
assert(craft.reason:find("Vendor value of the ingredients used is 30 copper.", 1, true) and not craft.costs.cash)
fresh.revision = 26
assert(app.Professions.candidate(state, fresh).costs == nil)
inventory[4238] = 1
fresh = capture(27, state.prefs)
app.Character.capture(fresh, state, {trade = false})
assert(app.Professions.candidate(state, fresh) == nil and state.progress[state.craft.key].client)
restoreOutputSlots()
print("PASS recipe chain, protected carried stock, and observed output goal")

state = app.State.open(nil)
state.prefs.goal = "gear"
local gearSteps = {}
fresh.smallestBag = 4
fresh.vendor = { [4496] = {price = 300} }
app.Gear.candidates(state, fresh, gearSteps)
assert(gearSteps[1].label == "Compare vendor bag" and not gearSteps[1].costs)
state.prefs.gearBudget = 350
gearSteps = {}
app.Gear.candidates(state, fresh, gearSteps)
assert(gearSteps[1].label == "Buy larger bag" and gearSteps[1].costs.cash == 300)
state.prefs.cashReserve = 4850
gearSteps = {}
app.Gear.candidates(state, fresh, gearSteps)
assert(#gearSteps == 0)
local upgrade = {label = "Do quest objectives", priority = 4, reason = "Accepted."}
app.Gear.decorateQuest(upgrade, {id = 93269, rewardItems = {[260307] = true}}, fresh)
assert(upgrade.goal == "gear" and upgrade.label == "Earn bag space")
print("PASS deterministic bag reward, open vendor and explicit spending gate")

local Economy = app.Economy
state.prefs.cashReserve = nil
state.prefs.materialReserve = {[2589] = 10}
fresh.linenStock, fresh.observedAt = 8, 250
local initial = Economy.readSample(fresh)
fresh.linenStock, fresh.linenVendor, fresh.observedAt = 12, 5, 290
fresh.facts.cash = E.observed(4800, "fixture", fresh.revision)
assert(Economy.close(state, initial, fresh))
local sample = state.samples[1]
assert(sample.purseDelta == -200 and sample.linenDelta == 4 and sample.unsoldVendorValue == 10)
initial.interrupted = true
assert(not Economy.close(state, initial, fresh) and #state.samples == 1)
print("PASS measured purse delta separated from protected and unsold stock")

local older = {
    schema = 1, edition = app.Pack.edition, serial = 7,
    prefs = { paused = true }, progress = {done = {client = true, cashAward = 42}},
    accepted = {}, later = {another = true}, current = "current",
    flight = { intent = "done", spent = 12, totalSpent = 32, allowance = 80, reservation = {fare = 55} },
}
local migrated, writable = app.State.open(older)
assert(writable and migrated ~= older and migrated.domainsSchema == 1 and migrated.packRevision == app.Pack.revision)
assert(migrated.prefs.paused and migrated.progress.done.cashAward == 42 and migrated.later.another)
assert(migrated.flight.spent == 12 and migrated.flight.totalSpent == 32 and not migrated.flight.reservation)
assert(older.flight.reservation.fare == 55 and older.domainsSchema == nil)
local revision = app.Pack.revision
app.Pack.revision = app.Pack.predecessor
local rollback = app.State.open(migrated)
assert(rollback.packRevision == app.Pack.predecessor and rollback.progress.done.client and rollback.flight.totalSpent == 32)
app.Pack.revision = revision
older.domainsSchema = 99
assert(app.State.open(older) == nil and older.domainsSchema == 99)
print("PASS save migration, compatible pack rollback, and future-save preservation")

do
    WhatNowCharacter = nil
    event = boot()
    assert(not diagnosticReport() and not detailsShown())
    local previousCopy, previousCash, previousTimer = CopyToClipboard, cash, C_Timer
    local clipboardCalls, chatMessages = 0, #messages
    local focusReport
    C_Timer = { After = function(_, callback) focusReport = callback end }
    CopyToClipboard = function()
        clipboardCalls = clipboardCalls + 1
        error("Native clipboard is protected")
    end
    SlashCmdList.WHATNOW("diagnose")
    local report, dialog = diagnosticReport()
    assert(report and dialog:IsShown(), "Diagnosis must open a selectable report")
    assert(not report.focused and focusReport, "Focus must wait until the chat command finishes")
    C_Timer = previousTimer
    focusReport()
    assert(report.focused and report.selection[1] == 0 and report.selection[2] == -1)
    local first = report:GetText()
    assert(first:find("build=71346\npack=", 1, true) and first:find("sale invoice=unknown", 1, true))
    assert(not first:find("900004", 1, true) and not first:find("4800", 1, true)
        and not first:find("Synthetic", 1, true))
    assert(clipboardCalls == 0 and #messages == chatMessages and not detailsShown())
    hud()

    report:SetText("Unrelated text")
    report.scripts.OnTextChanged(report, true)
    assert(report:GetText() == first and report.selection[1] == 0 and report.selection[2] == -1)
    report:ClearFocus()
    report:HighlightText(0, 0)
    for _, control in ipairs(frames) do
        if control.parent == dialog and control.text == "Select all" then control.scripts.OnClick() end
    end
    assert(report.focused and report.selection[1] == 0 and report.selection[2] == -1)
    report.scripts.OnEscapePressed(report)
    assert(not dialog:IsShown() and not report.focused)
    event("QUEST_LOG_UPDATE")
    assert(not dialog:IsShown())
    cash = secret
    event("PLAYER_MONEY")
    SlashCmdList.WHATNOW("diagnose")
    assert(diagnosticReport() == report and dialog:IsShown() and report.focused)
    assert(report:GetText():find("cash=unknown", 1, true) and report:GetText() ~= first)
    for _, control in ipairs(frames) do
        if control.parent == dialog and control.text == "Close" then control.scripts.OnClick() end
    end
    assert(not dialog:IsShown() and not report.focused and clipboardCalls == 0 and #messages == chatMessages)
    C_Timer = { After = function(_, callback) focusReport = callback end }
    SlashCmdList.WHATNOW("diagnose")
    report.scripts.OnEscapePressed(report)
    C_Timer = previousTimer
    focusReport()
    assert(not dialog:IsShown() and not report.focused, "A closed report must not reclaim keyboard focus")
    CopyToClipboard, cash = previousCopy, previousCash
    event("PLAYER_MONEY")
    print("PASS deliberate, complete and redacted capability report with copy selection")
end

do
    local savedState, oldApp, oldFrames, oldSlash = WhatNowCharacter, app, frames, SlashCmdList.WHATNOW
    local oldQuests = quests
    local oldClock, oldCounts, oldTimer = GetTimePreciseSec, C_QuestLog.GetNumQuestLogEntries, C_Timer
    local oldUpdateMemory, oldMemory = UpdateAddOnMemoryUsage, GetAddOnMemoryUsage
    local oldProfiler, oldEnum = C_AddOnProfiler, Enum
    local clock, clockReads, refreshReads, elapsed = 100, 0, 0, 0.002
    local memoryReads, memory, timingEnabled, metricReads = 0, 512.5, true, 0
    WhatNowCharacter, C_Timer = nil, nil
    quests = {
        { id = 900001, title = "Synthetic first quest", map = 90001, ready = true },
        { id = 900002, title = "Synthetic second quest", map = 90001, ready = false },
    }
    GetTimePreciseSec = function()
        clockReads = clockReads + 1
        return clock
    end
    C_QuestLog.GetNumQuestLogEntries = function()
        refreshReads = refreshReads + 1
        if type(clock) == "number" then clock = clock + elapsed end
        return oldCounts()
    end
    UpdateAddOnMemoryUsage = function() memoryReads = memoryReads + 1 end
    GetAddOnMemoryUsage = function(addon)
        assert(addon == "WhatNow" and memoryReads > 0)
        return memory
    end
    Enum = setmetatable({ AddOnProfilerMetric = { SessionAverageTime = 0, PeakTime = 4 } },
        { __index = oldEnum or {} })
    C_AddOnProfiler = {
        IsEnabled = function() return timingEnabled end,
        GetAddOnMetric = function(addon, metric)
            assert(addon == "WhatNow")
            metricReads = metricReads + 1
            if metric == 0 then return 0.25 end
            if metric == 4 then return 4.5 end
        end,
    }

    local update = boot()
    local startReads = refreshReads
    assert(not readDiagnostic():find("performance sample", 1, true))
    assert(clockReads == 0 and memoryReads == 0 and metricReads == 0 and refreshReads == startReads)
    local function startSample()
        SlashCmdList.WHATNOW("diagnose performance")
        local report, dialog = diagnosticReport()
        assert(dialog:IsShown() and report.focused and report.selection[1] == 0 and report.selection[2] == -1)
        local text = report:GetText()
        report.scripts.OnEscapePressed(report)
        return text
    end
    local first = startSample()
    assert(first:find("performance sample=collecting", 1, true) and first:find("refreshes=0", 1, true),
        "The performance request should start a bounded sample without a new planner refresh")
    assert(refreshReads == startReads)
    assert(first:find("addon memory=512.5 KB", 1, true) and first:find("addon peak tick=4.500 ms", 1, true))
    assert(not first:find("900001", 1, true) and not first:find("Synthetic", 1, true))
    update("QUEST_LOG_UPDATE")
    elapsed = 0.006
    update("BAG_UPDATE_DELAYED")
    local measured = readDiagnostic()
    assert(measured:find("refreshes=2", 1, true) and measured:find("refresh mean=4.00 ms", 1, true)
        and measured:find("refresh peak=6.00 ms", 1, true) and measured:find("peak visible quests=2", 1, true)
        and measured:find("peak queued steps=2", 1, true) and measured:find("addon average tick=0.250 ms", 1, true),
        "The report should reflect the two measured refreshes and their workload:\n" .. measured)
    assert(refreshReads == startReads + 2 and not detailsShown())
    hud()

    for _ = 1, 22 do update("QUEST_LOG_UPDATE") end
    local atLimit = clockReads
    update("QUEST_LOG_UPDATE")
    local limited = readDiagnostic()
    assert(limited:find("performance sample=complete", 1, true) and limited:find("refreshes=24", 1, true))
    assert(clockReads == atLimit, "An exhausted sample must not read the clock")

    startSample()
    clock = clock + 31
    update("QUEST_LOG_UPDATE")
    local expired = readDiagnostic()
    assert(expired:find("performance sample=complete", 1, true) and expired:find("refreshes=0", 1, true)
        and expired:find("refresh mean=unknown", 1, true))
    startSample()
    clock, memory, timingEnabled = secret, secret, false
    local previousMetrics = metricReads
    update("QUEST_LOG_UPDATE")
    local unavailable = readDiagnostic()
    assert(unavailable:find("performance sample=unavailable", 1, true)
        and unavailable:find("addon average tick=unknown", 1, true)
        and unavailable:find("addon memory=unknown", 1, true) and metricReads == previousMetrics)
    assert(WhatNowCharacter.performanceSample == nil)
    update = boot()
    assert(not readDiagnostic():find("performance sample", 1, true))

    WhatNowCharacter, app, frames, SlashCmdList.WHATNOW = savedState, oldApp, oldFrames, oldSlash
    quests = oldQuests
    GetTimePreciseSec, C_QuestLog.GetNumQuestLogEntries, C_Timer = oldClock, oldCounts, oldTimer
    UpdateAddOnMemoryUsage, GetAddOnMemoryUsage = oldUpdateMemory, oldMemory
    C_AddOnProfiler, Enum = oldProfiler, oldEnum
    print("PASS opt-in refresh timing, known memory and native tick metrics, workload bounds and copied reports")
end

local now = 247
GetTime = function() return now end
local itemCount = C_Item.GetItemCount
C_Item.GetItemCount = function(id, ...)
    if id == app.Pack.hearthstoneItem then return 1 end
    return itemCount(id, ...)
end
C_Item.GetItemCooldown = function() return 200, 60, true end
C_Item.IsUsableItem = function() return true end
fresh = capture(40, {}, {})
assert(E.value(fresh, "hearth").remaining == 13 and not E.value(fresh, "hearth").ready)
now = 265
fresh = capture(41, {}, {})
assert(E.value(fresh, "hearth").ready and E.value(fresh, "hearth").remaining == 0)
C_Item.GetItemCooldown = function() return secret, 60, true end
fresh = capture(42, {}, {})
assert(E.value(fresh, "hearth").ready == nil)
print("PASS live-shaped Hearthstone usability and session-only cooldown observation")

state = app.State.open(nil)
fresh = capture(43, {}, {})
local action = Q.candidates(state, fresh)[1]
app.State.record(state, action.key, "manual")
state.progress[action.key].manualPhase = action.phase
quests[1].ready = true
fresh = capture(44, {}, {})
plan = app.Planner.plan(state, fresh, Q.candidates(state, fresh))
assert(plan.current.label == "Check quest status" and not plan.current.point and state.progress[action.key].manual)
WOW_PROJECT_ID = 2
assert(app.Forever.compatibility() == false)
WOW_PROJECT_ID = WOW_PROJECT_CAMELOT
print("PASS manual-evidence conflict and incompatible game variant")

do
    local faction, level, visibleOffer, hidden = "Alliance", 60, false, nil
    local history, offers, starts = {}, {}, {}
    local actualOnQuest = C_QuestLog.IsOnQuest
    local accountQuest
    UnitLevel = function() return level end
    UnitFactionGroup = function() return faction end
    C_QuestLog.IsOnQuest = function(id) return hidden == id or actualOnQuest(id) end
    C_QuestLog.IsAccountQuest = function(id) return id == accountQuest end
    C_QuestLog.IsQuestFlaggedCompleted = function(id) return history[id] end
    C_QuestLog.GetQuestsOnMap = function() return starts end
    C_GossipInfo.GetAvailableQuests = function() return offers end
    QuestFrameDetailPanel = { IsVisible = function() return visibleOffer end }
    GetQuestID = function() return 4264 end
    GetTitleText = function() return "Synthetic item offer" end

    quests = {}
    state = app.State.open(nil)
    local function options(context)
        local snapshot = app.Forever.capture(45, state.prefs, context)
        return app.Quests.candidates(state, snapshot), snapshot
    end
    local function chainProgress(snapshot, id)
        local tracks = app.Quests.attunements(state, snapshot)
        for _, track in ipairs(tracks) do
            if track.id == id then
                local rows = {}
                for _, stage in ipairs(track.stages) do
                    for _, quest in ipairs(stage.quests) do
                        rows[quest.id] = { status = quest.status, rule = stage.rule }
                    end
                end
                return track, rows
            end
        end
    end
    for _, id in ipairs({4182, 4183, 4184, 4185, 4186, 4223, 4224, 4241}) do history[id] = true end
    history[4242], history[4264], inventory[11446] = false, false, 1
    local steps = options()
    assert(steps[1].quest == 4242 and steps[1].label == "Check quest pickup" and not steps[1].point)
    history[4242] = true
    level = 49
    assert(options()[1].label == "Gain levels")
    level = 50
    assert(options()[1].label == "Read quest item")
    assert(options()[1].flightIntent == "quest-chain:onyxia-alliance")
    visibleOffer = true
    assert(options({questDetail = true})[1].label == "Accept quest")
    local actualCount = C_QuestLog.GetNumQuestLogEntries
    C_QuestLog.GetNumQuestLogEntries = function() return 0, 35 end
    assert(options({questDetail = true})[1].label == "Check quest log")
    C_QuestLog.GetNumQuestLogEntries = actualCount
    visibleOffer = false
    assert(options({questDetail = true})[1].label == "Read quest item")
    inventory[11446] = 0
    starts = {{questID = 4264, mapID = 90002, x = 0.7, y = 0.5, isQuestStart = true, inProgress = false}}
    assert(not options()[1].point)
    starts[1].mapID = 90001
    local markerSteps, marked = options()
    plan = app.Planner.plan(state, marked, markerSteps)
    app.Routes.guidance(state, plan, marked)
    assert(plan.current.label == "Go to destination" and plan.current.point.map == 90001)
    assert(options()[1].quest == 4264, "A map marker cannot progress the chain")
    starts = {}
    print("PASS attunement prerequisite recovery, pickup items, log capacity and native map scope")

    history[4264], history[4282], history[4322] = true, true, false
    offers = {{questID = 4322, title = "Synthetic escort"}}
    assert(options({gossip = true})[1].label == "Prepare dungeon")
    groups = 4
    assert(options({gossip = true, groupQuest = 4322})[1].label == "Accept quest")
    history[4322], history[6402], history[6403], history[99435], history[6501] = true, true, false, false, false
    offers = {{questID = 99435, title = "Synthetic alternative"}}
    assert(options({gossip = true})[1].quest == 99435 and options({gossip = true})[1].label == "Accept quest")
    hidden = 6403
    assert(options({gossip = true})[1].label == "Check quest log" and not options({gossip = true})[1].quest)
    hidden = nil
    history[6403] = secret
    assert(options({gossip = true})[1].label == "Check quest log")
    history[99435] = true
    accountQuest = 99435
    assert(options({gossip = true})[1].label == "Check quest log")
    accountQuest = nil
    local nextSteps, branch = options({gossip = true})
    assert(nextSteps[1].quest == 6501)
    local _, alternateRows = chainProgress(branch, "onyxia-alliance")
    assert(alternateRows[6403].rule == "Choose one quest" and alternateRows[6403].status == "Other path complete")
    assert(alternateRows[99435].status == "Completed" and not chainProgress(branch, "onyxia-horde"))
    state.prefs.goal = "unlocks"
    history[6502], history[4182] = true, false
    assert(options()[1].label == "Check inventory" and not options()[1].point)
    inventory[16309] = 1
    local none, carried = options()
    assert(#none == 0 and state.progress["quest-chain:onyxia-alliance"].client)
    local track, keyRows = chainProgress(carried, "onyxia-alliance")
    assert(track.summary == "Drakefire Amulet in your bags." and keyRows[4182].status == "Pending")
    inventory[16309], history[6502] = 0, nil
    assert(options()[1].label == "Check inventory")
    print("PASS exclusive attunement variants, escort readiness and final item evidence")

    faction, level = "Horde", 54
    history = {[4903] = false}
    assert(#options() == 0)
    level = 55
    inventory[12563] = 1
    local order, introduction = options()
    assert(order[1].quest == 4903 and order[1].label == "Read quest item")
    local _, hordeRows = chainProgress(introduction, "onyxia-horde")
    assert(hordeRows[98325].status == "Next stage reached" and hordeRows[4903].status == "Starter in bags")
    for _, id in ipairs({4903, 4941, 4974, 6566, 6567, 6568, 6569, 6570, 6582}) do history[id] = true end
    history[6583], history[6584], history[6585] = false, false, false
    offers = {
        {questID = 6583, title = "Synthetic second skull"}, {questID = 6584, title = "Synthetic third skull"},
        {questID = 6585, title = "Synthetic final skull"}, {questID = 4182, title = "Wrong faction"},
    }
    C_QuestLog.GetNumQuestLogEntries = function() return 0, 34 end
    local parallel, withRoom = options({gossip = true})
    assert(#parallel == 2 and parallel[1].quest == 6583 and parallel[2].quest == 6584)
    local _, parallelRows = chainProgress(withRoom, "onyxia-horde")
    assert(parallelRows[6582].rule == "Complete all quests" and parallelRows[6582].status == "Completed"
        and parallelRows[6583].status == "Offered")
    plan = app.Planner.plan(state, withRoom, parallel)
    assert(plan.current.quest == 6583 and not plan.next and plan.reservations.questSlots == 1)
    C_QuestLog.GetNumQuestLogEntries = actualCount
    history[6583] = true
    quests = {{ id = 6584, title = "Synthetic third skull", ready = false }}
    assert(options({gossip = true})[1].label == "Prepare group")
    assert(options({gossip = true, groupQuest = 6584})[1].label == "Do quest objectives")
    quests = {}
    history[6584] = true
    assert(options({gossip = true})[1].quest == 6585)
    print("PASS parallel prerequisites, scoped faction guidance and a single reserved quest slot")

    faction, level, quests, offers = "Alliance", 60, {}, {}
    history = {[4264] = false, [4282] = false}
    for _, id in ipairs({4182, 4183, 4184, 4185, 4186, 4223, 4224, 4241, 4242}) do history[id] = true end
    inventory[11446], WhatNowCharacter = 1, nil
    local titleRead, requestTitle = C_QuestLog.GetTitleForQuestID, C_QuestLog.RequestLoadQuestByID
    local titles, requests = {}, {}
    C_QuestLog.GetTitleForQuestID = function(id) return titles[id] end
    C_QuestLog.RequestLoadQuestByID = function(id) requests[id] = (requests[id] or 0) + 1 end
    event = boot()
    assert(hud() == "Read quest item" and not detailsShown())
    assert(WhatNowCharacter.flight.intent == "quest-chain:onyxia-alliance")
    local objective = namedFrame("WhatNowObjectiveIcon")
    assert(objective:IsShown() and objective.target.item == 11446 and objective.target.attunement == "onyxia-alliance")
    assert(not namedFrame("WhatNowAttunements") and not next(requests))
    objective.scripts.OnClick(objective)
    local panel = assert(namedFrame("WhatNowAttunements"))
    assert(panel:IsShown() and not detailsShown() and requests[4264] == 1 and not requests[4742])
    local function rowStatus(title)
        for _, row in ipairs(frames) do
            if row.title and row.status and row:IsShown() and row.title.text == title then
                return row.status.text, row
            end
        end
    end
    local starterStatus, starterRow = rowStatus("Quest 4264")
    assert(starterStatus == "Starter in bags" and rowStatus("Quest 6502") == "Requires prior stage")
    local starter = assert(starterRow.materials[1])
    assert(starter.icon.target.item == 11446 and starter.quantity.text == "1")
    titles[4264] = "Synthetic Windsor note"
    panel.scripts.OnEvent(panel, "QUEST_DATA_LOAD_RESULT", 4264, true)
    assert(rowStatus(titles[4264]) == "Starter in bags" and not rowStatus("Quest 4264"))
    SlashCmdList.WHATNOW("goal unlocks")
    assert(WhatNowCharacter.prefs.goal == "unlocks")
    visibleOffer = true
    event("QUEST_DETAIL", 11446)
    assert(hud() == "Accept quest")
    event("QUEST_FINISHED")
    assert(hud() == "Read quest item")
    quests = {{ id = 4264, title = "Synthetic note", map = 90001, ready = true }}
    event("QUEST_ACCEPTED", 4264)
    assert(hud() == "Turn in quest" and rowStatus("Synthetic note") == "Ready to turn in")
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest")
    quests, history[4264] = {}, true
    event("QUEST_TURNED_IN", 4264, 1, 0)
    assert(hud() == "Check quest pickup" and WhatNowCharacter.current == "pickup:4282")
    assert(WhatNowCharacter.progress["quest:4264:1"].client)
    assert(WhatNowCharacter.flight.intent == "quest-chain:onyxia-alliance")
    assert(rowStatus(titles[4264]) == "Completed" and requests[4264] == 1)
    for _, tab in ipairs(frames) do
        if tab.track == "seal-of-ascension" then tab.scripts.OnClick(tab) end
    end
    assert(panel:IsShown() and rowStatus("Quest 4742") == "Unknown" and not rowStatus(titles[4264])
        and not starter.icon.target)
    SlashCmdList.WHATNOW("attune seal-of-ascension")
    assert(not panel:IsShown() and not detailsShown())
    SlashCmdList.WHATNOW("attune")
    assert(panel:IsShown() and rowStatus(titles[4264]) == "Completed")
    SlashCmdList.WHATNOW("")
    assert(not panel:IsShown() and detailsShown())
    SlashCmdList.WHATNOW("")
    C_QuestLog.GetTitleForQuestID, C_QuestLog.RequestLoadQuestByID = titleRead, requestTitle
    print("PASS attunement timeline uses scoped evidence, loaded titles and deliberate controls")
    history[4282], history[4322] = true, false
    offers = {{questID = 4322, title = "Synthetic escort"}}
    event("GOSSIP_SHOW")
    assert(hud() == "Prepare dungeon")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Accept quest")
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Prepare dungeon")
    print("PASS native-shaped offer events and automatic attunement advance after reward")
end

do
    local getTime, getServer = GetTime, GetServerTime
    local priorApp, priorFrames, priorEvent, priorSave = app, frames, event, WhatNowCharacter
    local priorQuests, priorCommand = quests, SlashCmdList.WHATNOW
    local getLevel, getFaction, getGroup, inRaid = UnitLevel, UnitFactionGroup, GetNumGroupMembers, IsInRaid
    local getInstanceInfo, inInstance = GetInstanceInfo, IsInInstance
    local countSaves, getSave, requestSaves = GetNumSavedInstances, GetSavedInstanceInfo, RequestRaidInfo
    local getCount, timers = C_Item.GetItemCount, C_Timer
    local completedQuest, accountQuest = C_QuestLog.IsQuestFlaggedCompleted, C_QuestLog.IsAccountQuest
    local opening = 1796857200
    local clock, serverTime, level = 100, opening - 1, 60
    local size, raidGroup, inside, faction = 10, true, nil, "Alliance"
    local amulets, orders, rows, requests, wake = 0, 0, {}, 0, nil
    UnitLevel = function() return level end
    UnitFactionGroup = function() return faction end
    GetTime = function() return clock end
    GetServerTime = function() return serverTime end
    GetNumGroupMembers = function() return size end
    IsInRaid = function() return raidGroup end
    IsInInstance = function() return inside ~= nil, inside and "raid" or "none" end
    GetInstanceInfo = function() return "Synthetic raid", "raid", 1, "", size, 0, false, inside end
    GetNumSavedInstances = function() return #rows end
    GetSavedInstanceInfo = function(index)
        local row = rows[index]
        return "Synthetic saved raid", 12345, row.reset, 1, row.locked, false,
            0, true, size, "", row.total, row.completed, false, row.map
    end
    RequestRaidInfo = function() requests = requests + 1 end
    C_Item.GetItemCount = function(id, includeBank)
        if id == 16309 then assert(includeBank == false) return amulets end
        if id == 12563 then return orders end
        return 0
    end
    C_QuestLog.IsAccountQuest = function() return false end
    C_QuestLog.IsQuestFlaggedCompleted = function() return false end
    C_Timer = {
        NewTimer = function(delay, callback)
            wake = { at = clock + delay, callback = callback, Cancel = function(self) self.cancelled = true end }
            return wake
        end,
    }
    local function detailContains(phrase)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.parent and object.parent:IsShown()
                and object.text and object.text:find(phrase, 1, true) then return true end
        end
    end
    WhatNowCharacter = nil
    quests = {{ id = 900206, title = "Synthetic local goal", map = 90001, ready = true }}
    event = boot()
    assert(app.Pack.raidRelease.opensAt == opening)
    assert(hud() == "Turn in quest" and requests == 0)
    serverTime = opening
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and requests == 0, "The raid opening cannot displace unrelated work")
    local ordinary = WhatNowCharacter.accepted[900206].key
    serverTime = opening - 1
    SlashCmdList.WHATNOW("raid barrow")
    assert(hud() == "Prepare for raid" and wake.at == 101 and requests == 0)
    serverTime = secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check raid opening" and requests == 0)
    serverTime = opening - 1
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Prepare for raid" and wake.at == 101 and not detailsShown())
    clock, serverTime = 101, opening
    wake.callback()
    assert(hud() == "Check raid access" and requests == 1, "The opening timer rechecks the native clock")
    SlashCmdList.WHATNOW("")
    assert(detailContains("Your current saved-instance state could not be confirmed."))
    SlashCmdList.WHATNOW("")
    print("PASS confirmed raid opening and access gates preserve unrelated quest work")

    rows = { { map = 249, locked = true, reset = 100, total = 1, completed = 1 } }
    event("UPDATE_INSTANCE_INFO")
    assert(hud() == "Check raid access" and requests == 1)
    SlashCmdList.WHATNOW("")
    assert(detailContains("no active personal save for this raid"))
    SlashCmdList.WHATNOW("")
    rows[2] = { map = secret, locked = true, reset = 100, total = 8, completed = 1 }
    event("UPDATE_INSTANCE_INFO")
    SlashCmdList.WHATNOW("")
    assert(detailContains("state could not be confirmed") and not detailContains("no active personal save"))
    SlashCmdList.WHATNOW("")
    rows[2] = { map = 3052, locked = true, reset = 5, total = 8, completed = 2 }
    event("UPDATE_INSTANCE_INFO")
    assert(hud() == "Review lockout" and wake.at == 106)
    SlashCmdList.WHATNOW("")
    assert(detailContains("2 of 8 encounters completed"))
    SlashCmdList.WHATNOW("")
    assert(not WhatNowCharacter.progress[ordinary] and not WhatNowCharacter.progress["raid:barrow"])
    clock = 106
    wake.callback()
    assert(hud() == "Check raid access" and requests == 2)
    event("QUEST_LOG_UPDATE")
    assert(requests == 2, "An expired observation asks for a fresh response once")
    SlashCmdList.WHATNOW("")
    assert(detailContains("state could not be confirmed") and not detailContains("no active personal save"))
    SlashCmdList.WHATNOW("")
    rows = {}
    event("UPDATE_INSTANCE_INFO")
    assert(wake.at == 226 and hud() == "Check raid access")
    clock = 226
    wake.callback()
    assert(requests == 3 and hud() == "Check raid access" and not WhatNowCharacter.progress[ordinary])
    print("PASS fresh map-scoped raid lockouts, restricted rows, expiry and bounded refresh")

    rows = { { map = 2981, locked = true, reset = 200, total = 13, completed = 8 } }
    event("UPDATE_INSTANCE_INFO")
    SlashCmdList.WHATNOW("raid hyjal")
    assert(hud() == "Review lockout" and not detailsShown())
    size = 21
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Check raid size")
    size, raidGroup, rows = 0, false, {}
    event("UPDATE_INSTANCE_INFO")
    assert(hud() == "Form raid group")
    inside = 3052
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Form raid group", "A different raid cannot confirm entry")
    inside = 2981
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Review encounters")
    inside = nil
    SlashCmdList.WHATNOW("raid onyxia")
    assert(hud() == "Check quest pickup" and WhatNowCharacter.current == "pickup:4182")
    faction = "Horde"
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest pickup" and WhatNowCharacter.current == "pickup:98325")
    orders = 1
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Read quest item" and WhatNowCharacter.current == "pickup:4903"
        and not WhatNowCharacter.accepted[98325])
    orders = 0
    quests[2] = { id = 4903, title = "Synthetic accepted dungeon quest", map = 90001, ready = false }
    event("QUEST_ACCEPTED", 4903)
    assert(WhatNowCharacter.current == WhatNowCharacter.accepted[4903].key and not WhatNowCharacter.accepted[98325])
    quests[2] = nil
    event("QUEST_REMOVED", 4903)
    quests[2] = { id = 98325, title = "Synthetic Horde introduction", map = 90001, ready = true }
    event("QUEST_ACCEPTED", 98325)
    assert(hud() == "Turn in quest" and WhatNowCharacter.current == WhatNowCharacter.accepted[98325].key)
    local introduction = WhatNowCharacter.accepted[98325].key
    quests[2] = nil
    event("QUEST_TURNED_IN", 98325, 0, 0)
    assert(hud() == "Check quest pickup" and WhatNowCharacter.current == "pickup:4903"
        and WhatNowCharacter.progress[introduction].client)
    amulets, size, raidGroup = 1, 40, true
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check raid access" and WhatNowCharacter.progress["quest-chain:onyxia-horde"].client)
    amulets = 0
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check inventory" and WhatNowCharacter.progress["quest-chain:onyxia-horde"].client)
    event("PLAYER_LEAVING_WORLD")
    event = boot()
    assert(hud() == "Check inventory")
    SlashCmdList.WHATNOW("raid auto")
    assert(hud() == "Turn in quest" and not WhatNowCharacter.prefs.raid and not WhatNowCharacter.progress[ordinary])
    print("PASS alternate raid scope, native entry, group size and Horde and Alliance Onyxia prerequisites")

    do
        local currentMap, currentPosition = C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition
        local journal, addons, currentInstance = C_EncounterJournal, C_AddOns, IsInInstance
        local map, x, instanceKind, journalReadable = 1452, 0.4, "raid", true
        local addonVersion
        for line in io.lines(root .. "/WhatNow.toc") do
            addonVersion = line:match("^## Version: (%S+)$")
            if addonVersion then break end
        end
        assert(addonVersion, "The packaged TOC supplies the diagnostic version fixture")
        local publishedMaps = { [3052] = 93081, [2981] = 93082, [249] = 93083 }
        local function pin(id, journalID, east)
            return { areaPoiID = id, journalInstanceID = journalID, name = "Synthetic private entrance",
                position = { GetXY = function() return east, 0.5 end } }
        end
        local markers = { pin(93080, 93081, 0.7), pin(93085, 93082, 0.31) }
        C_Map.GetBestMapForUnit = function() return map end
        C_Map.GetPlayerMapPosition = function() return { GetXY = function() return x, 0.5 end } end
        IsInInstance = function() return inside ~= nil, inside and instanceKind or "none" end
        C_EncounterJournal = {
            GetInstanceForGameMap = function(id) return journalReadable and publishedMaps[id] end,
            GetDungeonEntrancesForMap = function(uiMap)
                assert(uiMap == map and (map == 1452 or map == 2482 or map == 1445), "Read only the current approach map")
                return markers
            end,
        }
        C_AddOns = { GetAddOnMetadata = function(name, field)
            assert(name == "WhatNow" and field == "Version")
            return addonVersion
        end }

        serverTime = opening - 1
        size, raidGroup = 10, true
        local flight = WhatNowCharacter.flight
        SlashCmdList.WHATNOW("raid barrow")
        assert(hud() == "Prepare for raid" and not detailsShown())
        SlashCmdList.WHATNOW("details")
        assert(detailContains("Mount Hyjal, Winterspring, Blackmaw Hold"))
        SlashCmdList.WHATNOW("details")
        serverTime = opening
        event("UPDATE_INSTANCE_INFO")
        assert(hud() == "Go to destination", "A matching local entrance should offer a direction. Got " .. hud())
        local label, destination = hud()
        assert(label == "Go to destination" and destination == "E  The Barrow Deeps entrance")
        assert(not detailsShown() and not WhatNowCharacter.progress["raid:barrow"])
        local report = readDiagnostic()
        assert(report:find("addon=" .. addonVersion, 1, true) and report:find("raid entrance=map pin", 1, true))
        assert(not report:find("Synthetic private entrance", 1, true) and not report:find("93080", 1, true))
        addonVersion = secret
        assert(readDiagnostic():find("addon=unknown", 1, true))

        x = 0.7
        event("PLAYER_STOPPED_MOVING")
        label, destination = hud()
        assert(label == "Check raid entrance" and destination == "The Barrow Deeps entrance")
        assert(not WhatNowCharacter.progress["raid:barrow"] and WhatNowCharacter.flight == flight)
        markers[3] = pin(93089, 93081, 0.3)
        event("ZONE_CHANGED")
        label, destination = hud()
        assert(label == "Check raid entrance" and destination == "Winterspring")
        assert(readDiagnostic():find("raid entrance=published approach", 1, true))
        markers[3], markers[1].position = nil, secret
        event("ZONE_CHANGED")
        label, destination = hud()
        assert(label == "Check raid entrance" and destination == "Winterspring")
        markers[1] = pin(93080, 93081, 0.7)
        markers[3], journalReadable = nil, false
        event("ZONE_CHANGED")
        label, destination = hud()
        assert(label == "Check raid entrance" and destination == "Winterspring")
        journalReadable, x, map = true, 0.4, 2482
        event("ZONE_CHANGED_NEW_AREA")
        label, destination = hud()
        assert(label == "Go to destination" and destination == "E  The Barrow Deeps entrance")
        size = 11
        event("GROUP_ROSTER_UPDATE")
        assert(hud() == "Check raid size")
        size, raidGroup = 10, secret
        event("GROUP_ROSTER_UPDATE")
        assert(hud() == "Check raid access")
        raidGroup = true
        rows = {{ map = 3052, locked = true, reset = 300, total = 8, completed = 2 }}
        event("UPDATE_INSTANCE_INFO")
        assert(hud() == "Review lockout")
        rows = {}
        event("UPDATE_INSTANCE_INFO")
        waypoint = true
        event("USER_WAYPOINT_UPDATED")
        assert(hud() == "Map marker active")
        waypoint = false
        SlashCmdList.WHATNOW("pause")
        assert(hud() == "Paused")
        SlashCmdList.WHATNOW("pause")
        assert(hud() == "Go to destination")

        inside, instanceKind = 2974, "party"
        event("ZONE_CHANGED_NEW_AREA")
        label, destination = hud()
        assert(label == "Check raid entrance" and destination == "Blackmaw Hold")
        inside = 3052
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Check raid access", "A party instance cannot confirm raid entry")
        instanceKind = "raid"
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Review encounters" and not WhatNowCharacter.progress["raid:barrow"])
        print("PASS both outdoor Barrow approaches, scoped Blackmaw Hold, and independent verified raid entry")

        inside, size, map, x = nil, 20, 2482, 0.4
        SlashCmdList.WHATNOW("raid hyjal")
        label, destination = hud()
        assert(label == "Go to destination" and destination == "W  Hyjal Summit entrance",
            "A local marker for a different raid cannot replace the chosen entrance")
        map, size, amulets = 1445, 40, 0
        markers = { pin(93084, 93083, 0.8) }
        SlashCmdList.WHATNOW("raid onyxia")
        assert(hud() == "Check inventory")
        amulets = 1
        event("BAG_UPDATE_DELAYED")
        label, destination = hud()
        assert(label == "Go to destination" and destination == "E  Onyxia's Lair entrance")
        map = 90001
        event("ZONE_CHANGED_NEW_AREA")
        label, destination = hud()
        assert(label == "Check raid access" and destination == "Onyxia's Lair" and not detailsShown())
        print("PASS Hyjal and Onyxia entrance identity, access item, stale map rejection and redacted versioned diagnostic")

        C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition = currentMap, currentPosition
        C_EncounterJournal, C_AddOns, IsInInstance = journal, addons, currentInstance
    end

    GetTime, GetServerTime = getTime, getServer
    UnitLevel, UnitFactionGroup, GetNumGroupMembers, IsInRaid = getLevel, getFaction, getGroup, inRaid
    GetInstanceInfo, IsInInstance = getInstanceInfo, inInstance
    GetNumSavedInstances, GetSavedInstanceInfo, RequestRaidInfo = countSaves, getSave, requestSaves
    C_Item.GetItemCount, C_Timer = getCount, timers
    C_QuestLog.IsQuestFlaggedCompleted, C_QuestLog.IsAccountQuest = completedQuest, accountQuest
    app, frames, event, WhatNowCharacter = priorApp, priorFrames, priorEvent, priorSave
    quests, SlashCmdList.WHATNOW = priorQuests, priorCommand
end

do
    local group, configAvailable = 1, true
    C_SpecializationInfo = {
        GetActiveSpecGroup = function() return group end,
        GetCombatConfigIDForSpecGroup = function(index) return 94000 + index end,
    }
    C_Traits = { GetConfigInfo = function(id) return configAvailable and {ID = id} or nil end }
    for _, token in ipairs(app.Pack.classes) do
        class = token
        local profile = app.Forever.capture(46, {}, {})
        app.Character.capture(profile, WhatNowCharacter, {})
        assert(E.value(profile, "loadout").config == 94001)
        assert(profile.groupRole == nil)
    end
    group, configAvailable = 2, false
    local profile = app.Forever.capture(47, {}, {})
    app.Character.capture(profile, WhatNowCharacter, {})
    assert(E.value(profile, "loadout").group == 2 and E.value(profile, "loadout").config == nil)
    group = secret
    profile = app.Forever.capture(48, {}, {})
    app.Character.capture(profile, WhatNowCharacter, {})
    assert(E.value(profile, "loadout") == nil)

    group, configAvailable = 1, true
    event("PLAYER_TALENT_UPDATE")
    SlashCmdList.WHATNOW("role healer")
    assert(WhatNowCharacter.prefs.role == "healer" and hud() == "Prepare dungeon")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Accept quest")
    event("TRAIT_CONFIG_UPDATED", 94002)
    assert(hud() == "Accept quest", "Editing an inactive loadout preserves group confirmation")
    event("TRAIT_CONFIG_UPDATED", 94001)
    assert(hud() == "Prepare dungeon" and WhatNowCharacter.prefs.role == "healer")
    SlashCmdList.WHATNOW("group ready")
    group = 2
    event("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
    assert(hud() == "Prepare dungeon" and WhatNowCharacter.prefs.role == "healer")
    SlashCmdList.WHATNOW("group ready")
    SlashCmdList.WHATNOW("role damage")
    assert(hud() == "Prepare dungeon" and WhatNowCharacter.prefs.role == "damage")
    local report = readDiagnostic()
    assert(report:find("talent config=readable", 1, true) and not report:find("94002", 1, true))
    print("PASS all-class loadout reads, intended role and scoped group revalidation")
end

do
    local known, inBook, usable, form = true, true, true, 0
    local spellCooldown = {startTime = 0, duration = 0, isEnabled = true, isActive = false}
    local hearthReady = false
    Enum.SpellBookSpellBank = {Player = 0}
    C_SpellBook = {
        IsSpellKnown = function(id, bank)
            assert(id == 556 and bank == 0)
            return known
        end,
        IsSpellInSpellBook = function(id, bank, overrides)
            assert(id == 556 and bank == 0 and overrides == false)
            return inBook
        end,
    }
    GetShapeshiftForm = function() return form end
    C_Spell = {
        IsSpellUsable = function() return usable end,
        GetSpellCooldown = function() return spellCooldown end,
    }
    C_Item.GetItemCooldown = function()
        if hearthReady then return 0, 0, true end
        return 260, 60, true
    end
    class = "SHAMAN"
    quests = {{id = 900020, title = "Synthetic return quest", map = 90002, ready = true}}
    state = app.State.open(nil)
    local bind = {bind = "Synthetic inn", point = point(90002, 0.2)}
    local function route(home, closeNext)
        local snapshot = app.Forever.capture(49, state.prefs, {})
        app.Character.capture(snapshot, state, {})
        local result = app.Planner.plan(state, snapshot, app.Quests.candidates(state, snapshot))
        if closeNext then result.next = {point = home.point} end
        app.Routes.guidance(state, result, snapshot, home)
        return result.current.label, E.value(snapshot, "astralRecall")
    end
    assert(route(bind) == "Use Astral Recall")
    assert(route(nil) ~= "Use Astral Recall")
    assert(route({bind = "Another inn", point = bind.point}) ~= "Use Astral Recall")
    assert(route(bind, true) == "Use Astral Recall")
    state.prefs.saveHearth = true
    assert(route(bind, true) ~= "Use Astral Recall")
    state.prefs.saveHearth, hearthReady = false, true
    assert(route(bind, true) == "Use Hearthstone")
    state.prefs.sessionSeconds = 30
    assert(route(bind, true) ~= "Use Hearthstone")
    state.prefs.sessionSeconds = nil
    hearthReady, known, inBook = false, false, true
    local label, recall = route(bind)
    assert(label ~= "Use Astral Recall" and recall.learned == false)
    known, inBook = true, false
    assert(route(bind) ~= "Use Astral Recall")
    inBook, form = true, 1
    assert(route(bind) ~= "Use Astral Recall")
    form, usable = 0, false
    assert(route(bind) ~= "Use Astral Recall")
    usable, spellCooldown.duration = true, secret
    label, recall = route(bind)
    assert(label ~= "Use Astral Recall" and recall.ready == nil)
    spellCooldown.duration, spellCooldown.isActive = 0, true
    assert(route(bind) ~= "Use Astral Recall")
    spellCooldown.isActive = false
    class = "MAGE"
    label, recall = route(bind)
    assert(label ~= "Use Astral Recall" and recall == nil)

    class, WhatNowCharacter = "SHAMAN", nil
    local playerMap = 90002
    C_Map.GetBestMapForUnit = function() return playerMap end
    event = boot()
    SlashCmdList.WHATNOW("bind")
    hearthReady = true
    playerMap = 90001
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Use Hearthstone" and not detailsShown())
    hearthReady, spellCooldown.isActive = false, true
    event("BAG_UPDATE_COOLDOWN")
    assert(hud() ~= "Use Astral Recall" and hud() ~= "Use Hearthstone")
    spellCooldown.isActive = false
    event("SPELL_UPDATE_COOLDOWN", 556)
    assert(hud() == "Use Astral Recall" and not detailsShown())
    print("PASS each return ability requires current cooldown evidence after another is ready")
    spellCooldown.isEnabled = false
    event("SPELL_UPDATE_COOLDOWN", 556)
    assert(hud() ~= "Use Astral Recall")
    print("PASS learned return spell, current bind and cooldown gates, and one-cue travel")
end

do
    local faction, level, map = "Horde", 60, 90031
    local zones = {[90031] = "The Barrens", [90032] = "Tirisfal Glades", [90033] = "Westfall", [90034] = "Loch Modan"}
    GetLocale = function() return "enUS" end
    UnitFactionGroup = function() return faction end
    UnitLevel = function() return level end
    C_Map.GetBestMapForUnit = function() return map end
    C_Map.GetMapInfo = function(id) return {name = zones[id]} end
    C_GossipInfo.GetAvailableQuests = function() return {} end
    C_QuestLog.IsQuestFlaggedCompleted = function() return nil end
    quests, inventory[2589] = {}, 0
    state = app.State.open(nil)
    local function localSnapshot(context)
        local snapshot = app.Forever.capture(50, state.prefs, context)
        app.Character.capture(snapshot, state, context or {})
        return snapshot
    end
    local step = app.Economy.candidate(state, localSnapshot())
    assert(step.label == "Gather linen" and step.destination == "The Merchant Coast" and not step.point)
    level = 15
    assert(not app.Economy.candidate(state, localSnapshot()))
    map = 90032
    assert(app.Economy.candidate(state, localSnapshot()).destination == "Garren's Haunt")
    faction, level = "Alliance", 60
    assert(not app.Economy.candidate(state, localSnapshot()))
    map = 90033
    assert(app.Economy.candidate(state, localSnapshot()).key == "farm:linen")
    map = 90034
    assert(app.Economy.candidate(state, localSnapshot()).destination == "Stonesplinter Valley")

    faction, map = "Horde", 90031
    fresh = localSnapshot({trade = true, craftRequest = true})
    assert(app.Professions.request(state, fresh, 2963, 2))
    step = app.Professions.candidate(state, fresh)
    assert(step.label == "Gather linen" and step.destination == "The Merchant Coast" and not step.costs)
    state.craft, state.prefs.goal, state.current = nil, nil, "farm:linen:barrens"
    quests = {{id = 900030, title = "Synthetic cash quest", map = 90031, ready = false}}
    fresh = localSnapshot()
    local candidates = app.Quests.candidates(state, fresh)
    candidates[#candidates + 1] = app.Economy.candidate(state, fresh)
    assert(app.Planner.plan(state, fresh, candidates).current.quest == 900030)
    quests = {}
    print("PASS faction, level and current map scope for farming and recipe deficits")

    state.craft, state.prefs.goal = nil, "gold"
    state.samples = {{map = map, seconds = 28, linenDelta = 0, purseDelta = -10}}
    step = app.Economy.candidate(state, localSnapshot())
    assert(step.label == "Gather linen" and step.reason:find("older map sample", 1, true))
    now, cash = 300, 5000
    local start = app.Economy.readSample(localSnapshot())
    now, cash, map = 345, 4500, 90032
    assert(not app.Economy.close(state, start, localSnapshot()))
    map = 90031
    assert(app.Economy.close(state, start, localSnapshot()))
    assert(state.samples[2].site == "farm:linen:barrens" and state.samples[2].purseDelta == -500)
    step = app.Economy.candidate(state, localSnapshot())
    assert(step.label == "Check linen source" and step.destination == "Garren's Haunt" and not step.point)
    step = app.Economy.candidate(state, localSnapshot({farm = start}))
    assert(step.label == "Gather linen")

    quests = {{id = 900030, title = "Synthetic cash quest", map = 90031, ready = false}}
    GetQuestLogRewardMoney = function(id) if id == 900030 then return 200 end end
    fresh = localSnapshot()
    local options = app.Quests.candidates(state, fresh)
    options[#options + 1] = app.Economy.candidate(state, fresh)
    assert(app.Planner.plan(state, fresh, options).current.label == "Earn quest gold")
    state.samples[3] = {map = 90032, seconds = 45, linenDelta = -1, purseDelta = 20,
        site = "farm:linen:tirisfal", build = 71346}
    assert(app.Economy.candidate(state, localSnapshot()).label == "Review farm")
    assert(app.State.open(state).samples[1].map == 90031)
    print("PASS scoped sample fallback, alternate sources and current quest cash priority")

    WhatNowCharacter, quests, now = nil, {}, 360
    event = boot()
    assert(hud() == "Gather linen" and not detailsShown())
    assert(not WhatNowCharacter.flight, "A local farm suggestion must not bind the finite travel allowance")
    SlashCmdList.WHATNOW("farm start")
    now = 380
    SlashCmdList.WHATNOW("farm start")
    now, inventory[2589] = 410, 3
    SlashCmdList.WHATNOW("farm stop")
    assert(WhatNowCharacter.samples[1].seconds == 50 and WhatNowCharacter.samples[1].linenDelta == 3)
    SlashCmdList.WHATNOW("farm start")
    event("ZONE_CHANGED_NEW_AREA")
    now = 470
    SlashCmdList.WHATNOW("farm stop")
    assert(#WhatNowCharacter.samples == 1)
    print("PASS one-cue farming, duplicate start protection and interrupted sample rejection")
end

do
    local B, R = app.Budget, app.Routes
    local journey = app.State.open(nil)
    local snapshot = {revision = 51, facts = {cash = E.observed(1000, "fixture", 51)}}
    R.guidance(journey, {current = {key = "comparison:4238"}, reservations = {}}, snapshot)
    assert(journey.flight == nil)

    local chain = "quest-chain:onyxia-alliance"
    local firstQuest, nextQuest = "quest:4182:4", "quest:900030:5"
    local pending = {fare = 15, cashBefore = 150, point = point(90034, 0.5), departed = true, paid = true}
    journey.flight = {intent = "pickup:4182", allowance = 40, spent = 30, totalSpent = 85, pending = pending}
    journey = app.State.open(journey)
    assert(B.open(journey, chain, snapshot, 0).intent == "pickup:4182" and journey.flight.pending == pending)
    B.observe(journey.flight, false, pending.point, 135, false)
    assert(journey.flight.pending == nil and journey.flight.spent == 30)
    assert(B.open(journey, chain, snapshot, 0).intent == chain and journey.flight.allowance == 40)
    app.State.record(journey, firstQuest, "client")
    assert(B.open(journey, nextQuest, snapshot, 0).intent == chain and journey.flight.spent == 30)
    app.State.record(journey, chain, "manual")
    assert(B.open(journey, nextQuest, snapshot, 0).intent == chain)
    app.State.record(journey, chain, "client")
    local finished = app.State.open(nil)
    app.State.record(finished, chain, "client")
    assert(B.open(finished, chain, snapshot, 0) == nil)
    R.guidance(journey, {current = {key = "item:16309"}, reservations = {}}, snapshot)
    assert(journey.flight.intent == chain and journey.flight.spent == 30)
    B.open(journey, nextQuest, snapshot, 100)
    assert(journey.flight.intent == nextQuest and journey.flight.spent == 0
        and journey.flight.allowance == 90 and journey.flight.totalSpent == 85)

    journey.flight = {intent = "history:onyxia-alliance:7", allowance = 50, spent = 15, totalSpent = 90}
    journey.progress[chain] = nil
    assert(B.open(journey, nextQuest, snapshot, 0).intent == chain and journey.flight.spent == 15)
    journey.flight = {intent = "craft-option:4238", allowance = 20, spent = 10, totalSpent = 95}
    local stock = "stock:32"
    assert(B.open(journey, stock, snapshot, 0).intent == stock and journey.flight.allowance == 20)
    assert(journey.flight.spent == 10 and journey.flight.totalSpent == 95)
    app.State.record(journey, stock, "client")
    assert(B.open(journey, nextQuest, snapshot, 0).intent == nextQuest and journey.flight.totalSpent == 95)
    print("PASS passive flight budget gates and migration of completed, unresolved and pending intents")
end

do
    local candidateID = 900123
    local first = "|cff1eff00|Hitem:900123::::::11|h[First Synthetic Ring]|h|r"
    local second = "|cff1eff00|Hitem:900123::::::22|h[Second Synthetic Ring]|h|r"
    local base = "|cff1eff00|Hitem:900123|h[Synthetic Base Ring]|h|r"
    local wornFirst = "|Hitem:900124|h[First Worn Ring]|h"
    local wornSecond = "|Hitem:900125|h[Second Worn Ring]|h"
    local carried, requirements, secondSlot = {first}, false, wornSecond
    local equipType = "INVTYPE_FINGER"
    local stats = {
        [first] = {ITEM_MOD_INTELLECT_SHORT = 7, ITEM_MOD_STAMINA_SHORT = 2},
        [second] = {ITEM_MOD_INTELLECT_SHORT = 10},
        [wornFirst] = {ITEM_MOD_INTELLECT_SHORT = 4, ITEM_MOD_AGILITY_SHORT = secret},
        [wornSecond] = {ITEM_MOD_INTELLECT_SHORT = 11},
        [base] = {ITEM_MOD_INTELLECT_SHORT = 99},
    }
    Enum.BagIndex = {Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4}
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and #carried or 0 end,
        GetContainerItemID = function(bag, slot) if bag == 0 and carried[slot] then return candidateID end end,
        GetContainerItemLink = function(bag, slot) if bag == 0 then return carried[slot] end end,
    }
    local previousCount = C_Item.GetItemCount
    C_Item.GetItemCount = function(id, ...)
        if id == candidateID then return #carried end
        return previousCount(id, ...)
    end
    C_Item.GetItemInfo = function(link)
        local title = link == first and "First Synthetic Ring" or "Second Synthetic Ring"
        return title, base, nil, nil, 20, nil, nil, nil, equipType
    end
    C_Item.IsEquippableItem = function(link) return link == first or link == second end
    C_Item.IsUsableItem = function(link) return not requirements and (link == first or link == second) end
    C_Item.GetItemStats = function(link) return stats[link] end
    GetInventorySlotInfo = function(slot)
        return ({Finger0Slot = 91, Finger1Slot = 92, Trinket0Slot = 91, Trinket1Slot = 92})[slot]
    end
    GetInventoryItemLink = function(_, slot) return ({[91] = wornFirst, [92] = secondSlot})[slot] end

    WhatNowCharacter, quests = nil, {}
    event = boot()
    SlashCmdList.WHATNOW("Compare 900123")
    assert(hud() == "Compare equipment" and not detailsShown())
    local function comparisonText(heading)
        SlashCmdList.WHATNOW("")
        local body
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.text and object.text:find(heading or "First ring", 1, true) then
                body = object.text
            end
        end
        SlashCmdList.WHATNOW("")
        return assert(body)
    end
    local body = comparisonText()
    assert(body:find("Intellect +3", 1, true) and body:find("Intellect -4", 1, true)
        and body:find("Stamina 2 carried", 1, true) and not body:find("Agility", 1, true))
    carried = {first, first}
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Compare equipment")
    carried = {first, second}
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Compare variants")
    SlashCmdList.WHATNOW("compare " .. second)
    assert(hud() == "Compare equipment" and WhatNowCharacter.prefs.compareRef:find("22", 1, true))
    assert(comparisonText():find("Intellect +6", 1, true))
    event = boot()
    assert(hud() == "Compare equipment" and comparisonText():find("Intellect +6", 1, true))
    secondSlot = nil
    event("PLAYER_EQUIPMENT_CHANGED", 92)
    assert(comparisonText():find("Worn stats are unavailable", 1, true))
    equipType, secondSlot = "INVTYPE_TRINKET", wornSecond
    event("ITEM_DATA_LOAD_RESULT", candidateID, true)
    assert(comparisonText("First trinket"):find("Second trinket", 1, true))
    requirements = true
    event("PLAYER_LEVEL_UP")
    assert(hud() == "Check equipment")
    requirements, carried = false, {first}
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check equipment")
    SlashCmdList.WHATNOW("COMPARE CLEAR")
    assert(WhatNowCharacter.prefs.compareRef == nil and WhatNowCharacter.prefs.compareItem == nil)
    print("PASS carried links, ambiguous variants, paired worn slots and explicit equipment comparison")
end

do
    local faction, level, visibleOffer = "Alliance", 9, false
    local history = {[98247] = false, [100360] = false, [100362] = false, [98248] = false, [100361] = false, [100363] = false}
    local offers, objectives = {}, {}
    local repeatableQuest = C_QuestLog.IsRepeatableQuest
    local bestMap, playerPosition = C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition
    local positionX, positionY = 0.17, 0.71
    local standing, favor, accountWide = 1100, 0, false
    UnitFactionGroup = function() return faction end
    UnitLevel = function() return level end
    C_QuestLog.IsQuestFlaggedCompleted = function(id) return history[id] end
    C_QuestLog.IsRepeatableQuest = function(id)
        if id == 100363 then return false end
        if repeatableQuest then return repeatableQuest(id) end
    end
    C_QuestLog.GetQuestObjectives = function(id) return objectives[id] end
    C_GossipInfo.GetAvailableQuests = function() return offers end
    GetQuestID = function() return 98247 end
    GetTitleText = function() return "Synthetic label offer" end
    QuestFrameDetailPanel = {IsVisible = function() return visibleOffer end}
    C_Reputation = {GetFactionDataByID = function(id)
        assert(id == (faction == "Alliance" and 2586 or 2587))
        return {factionID = id, isAccountWide = accountWide, currentStanding = standing,
            currentReactionThreshold = 1000, nextReactionThreshold = 2000}
    end}
    C_CurrencyInfo = {GetCurrencyInfo = function(id)
        assert(id == 3402)
        return {currencyID = id, isAccountWide = accountWide, discovered = true, quantity = favor}
    end}
    state = app.State.open(nil)
    state.prefs.goal = "reputation"
    quests, inventory[280179], inventory[280180] = {}, 0, 1
    assert(#app.Quests.candidates(state, app.Forever.capture(52, state.prefs, {})) == 0)
    level = 10
    fresh = app.Forever.capture(53, state.prefs, {})
    local step = app.Quests.candidates(state, fresh)[1]
    assert(step.label == "Check shipping label" and not step.point)
    assert(E.value(fresh, "tradeStanding") == 900 and E.value(fresh, "tradeFavor") == 0)
    accountWide = true
    fresh = app.Forever.capture(54, state.prefs, {})
    assert(E.value(fresh, "tradeStanding") == nil and E.value(fresh, "tradeFavor") == nil)
    accountWide, standing, favor = false, secret, secret
    fresh = app.Forever.capture(55, state.prefs, {})
    assert(E.value(fresh, "tradeStanding") == nil and E.value(fresh, "tradeFavor") == nil)
    faction = "Horde"
    step = app.Quests.candidates(state, app.Forever.capture(56, state.prefs, {}))[1]
    assert(step.quest == 98248 and step.label == "Read quest item")
    history[98248], history[100361] = true, true
    step = app.Quests.candidates(state, app.Forever.capture(57, state.prefs, {}))[1]
    assert(step.quest == 100363 and step.point and step.point.map == 1413,
        "The verified Horde follow-up has a camp route before the character sees its offer")
    print("PASS current faction trade observations, item variants and the verified Horde pickup")

    faction, level, inventory[280179], standing, favor = "Alliance", 60, 1, 1400, 15
    C_Map.GetBestMapForUnit = function() return 1433 end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return positionX, positionY end } end
    WhatNowCharacter = nil
    event = boot()
    assert(hud() == "Read quest item" and not detailsShown())
    SlashCmdList.WHATNOW("goal reputation")
    visibleOffer = true
    event("QUEST_DETAIL", 280179)
    assert(hud() == "Accept quest")
    quests = {{id = 98247, title = "Synthetic shipping label", ready = true}}
    event("QUEST_ACCEPTED", 98247)
    local ready = app.Quests.candidates(WhatNowCharacter, app.Forever.capture(58, WhatNowCharacter.prefs, {}))[1]
    assert(ready.quest == 98247 and ready.phase == "turnIn" and ready.point and ready.point.map == 1433,
        "A ready Alliance hand-in should have a verified approach without a native waypoint")
    local cue, place = hud()
    assert(cue == "Reach trade camp" and place == "W  Three Corners, Redridge" and namedFrame("WhatNowDirectionArrow"):IsShown())
    positionX = 0.097
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[WhatNowCharacter.accepted[98247].key])
    inventory[280179] = 0
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check shipping label")
    quests = {}
    event("QUEST_TURNED_IN", 98247, 1, 0)
    assert(hud() == "Check quest pickup" and WhatNowCharacter.current == "pickup:100360")

    offers = {{questID = 100360, title = "Synthetic crate offer"}, {questID = 100362, title = "Premature writ offer"}}
    event("GOSSIP_SHOW")
    assert(hud() == "Accept quest" and WhatNowCharacter.current == "pickup:100360")
    quests = {{id = 100360, title = "Synthetic crate goal", ready = false}}
    objectives[100360] = {{numRequired = 3, numFulfilled = 1, finished = false}}
    event("QUEST_ACCEPTED", 100360)
    assert(hud() == "Check stocked crates")
    objectives[100360][1].numFulfilled = secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest log")
    quests = {}
    event("QUEST_TURNED_IN", 100360, 1, 0)
    assert(hud() == "Accept quest" and WhatNowCharacter.current == "pickup:100362")
    quests = {{id = 100362, title = "Synthetic fulfilled writs", ready = false}}
    objectives[100362] = {{numRequired = 3, numFulfilled = 3, finished = true}}
    event("QUEST_ACCEPTED", 100362)
    assert(hud() == "Check turn-in" and not WhatNowCharacter.progress["quest-chain:trade-alliance"])
    quests[1].ready = true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest")
    quests = {}
    event("QUEST_TURNED_IN", 100362, 1, 0)
    assert(hud() == "Review trade standing" and WhatNowCharacter.progress["quest-chain:trade-alliance"].client)
    assert(readDiagnostic():find("trade standing=readable\nfavor=readable", 1, true))
    C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition = bestMap, playerPosition
    C_QuestLog.IsRepeatableQuest = repeatableQuest
    print("PASS one-time trade progression, delayed flags and server-confirmed writ objectives")
end

do
    local id, other = 100363, 900902
    local title = "Synthetic localized trade quest"
    local map, x, y, locale, faction, level = 1413, 0.45, 0.293, "frFR", "Horde", 60
    local guid = "Creature-0-1-2-3-256386-0000000000"
    local giver = guid
    local available = { { questID = id, title = title, frequency = 0, repeatable = false } }
    local counter = { { numRequired = 3, numFulfilled = 2, finished = false } }
    local gossipVisible, detailVisible, full = false, false, false
    local prerequisite, completed, repeatable, account = true, false, false, false
    local dimensions, nativeMap, logFrequency = true, nil, 0
    local questLog, gossipInfo, mapAPI, frequency = C_QuestLog, C_GossipInfo, C_Map, Enum.QuestFrequency
    local gossip, questDetail = GossipFrame, QuestFrameDetailPanel
    local oldLocale, oldFaction, oldLevel, oldGUID = GetLocale, UnitFactionGroup, UnitLevel, UnitGUID
    local oldQuestID, oldTitle = GetQuestID, GetTitleText
    C_QuestLog = setmetatable({}, { __index = questLog })
    C_GossipInfo = { GetAvailableQuests = function() return available end }
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function(uiMap)
            if uiMap ~= 1413 or dimensions then return mapAPI.GetMapWorldSize(uiMap) end
        end,
    }, { __index = mapAPI })
    GetLocale = function() return locale end
    UnitFactionGroup = function() return faction end
    UnitLevel = function() return level end
    UnitGUID = function(unit) if unit == "npc" then return giver end end
    GossipFrame = { IsVisible = function() return gossipVisible end }
    QuestFrameDetailPanel = { IsVisible = function() return detailVisible end }
    GetQuestID = function() return id end
    GetTitleText = function() return title end
    Enum.QuestFrequency = { Default = 0, Weekly = 2 }
    C_QuestLog.IsQuestFlaggedCompleted = function(questID)
        if questID == id then return completed end
        if questID == 100361 then return prerequisite end
        if questID == 98248 then return true end
    end
    C_QuestLog.IsAccountQuest = function(questID) return questID == id and account end
    C_QuestLog.IsRepeatableQuest = function(questID) return questID == id and repeatable end
    C_QuestLog.GetQuestObjectives = function(questID) if questID == id then return counter end end
    C_QuestLog.GetNextWaypoint = function(questID)
        if questID == id then return nativeMap, 0.48, 0.293 end
        return questLog.GetNextWaypoint(questID)
    end
    C_QuestLog.GetNumQuestLogEntries = function()
        if full then return #quests, Constants.QuestLogConsts.MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT end
        return questLog.GetNumQuestLogEntries()
    end
    C_QuestLog.GetInfo = function(index)
        local row = questLog.GetInfo(index)
        if row.questID == id then row.frequency = logFrequency end
        return row
    end

    WhatNowCharacter, quests = nil, {}
    event = boot()
    SlashCmdList.WHATNOW("goal reputation")
    local cue, place = hud()
    assert(cue == "Reach trade camp" and place == "E  Crossroads Trade Camp")
    assert(namedFrame("WhatNowDirectionArrow"):IsShown() and not detailsShown())
    event("GOSSIP_SHOW")
    assert(hud() == "Reach trade camp" and not WhatNowCharacter.tradeFollowUp)
    gossipVisible, giver = true, "Creature-0-1-2-3-256385-0000000000"
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() ~= "Accept quest")
    giver, map = guid, 90001
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() ~= "Accept quest")
    map, faction = 1413, "Alliance"
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() ~= "Accept quest")
    faction, level = "Horde", 9
    assert(not app.Forever.capture(88, WhatNowCharacter.prefs, { gossip = true }).tradeFollowUp)
    level, prerequisite = 60, secret
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() ~= "Accept quest")
    prerequisite, available[1].frequency = true, 2
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() ~= "Accept quest")
    available[1].frequency, available[1].repeatable = 0, secret
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() ~= "Accept quest")
    available[1].repeatable, repeatable = nil, true
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() ~= "Accept quest")
    repeatable, account = false, true
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() ~= "Accept quest")
    account, available[1].questID = false, 100362
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() ~= "Accept quest", "The Alliance ID cannot stand in for the Horde follow-up")
    available[1].questID = other
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() ~= "Accept quest", "A different quest with the same title cannot stand in for the Horde follow-up")
    available[2] = { questID = id, title = title, frequency = 0, repeatable = false }
    available[3] = available[2]
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() ~= "Accept quest", "Two copies of the exact offer leave its current state uncertain")
    available[3], full = nil, true
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() == "Check quest log" and not WhatNowCharacter.tradeFollowUp)
    full = false
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Accept quest" and not detailsShown())
    gossipVisible, detailVisible = false, true
    event("QUEST_DETAIL")
    assert(hud() == "Accept quest", "A localized current offer can be recognized by its exact ID")
    print("PASS Horde follow-up accepts the exact NPC and localized quest ID only with the current offer and room")

    local intro = "quest-chain:trade-horde"
    local intent = intro .. ":follow-up:" .. id
    detailVisible, map = false, 90001
    quests, WhatNowCharacter = { { id = id, title = title, ready = false } }, nil
    event = boot()
    assert(hud() == "Review crafting writs" and not WhatNowCharacter.tradeFollowUp,
        "A fresh character checkpoint can recognize the accepted follow-up away from Dokimi")
    local saved = WhatNowCharacter
    saved.tradeFollowUp = { id = other, build = 71346 }
    saved.prefs.goal, saved.prefs.flightBudget = "reputation", 40
    saved.flight = { intent = intent, allowance = 40, spent = 16, totalSpent = 18 }
    local occurrence = saved.accepted[id].key
    event = boot()
    saved = WhatNowCharacter
    assert(hud() == "Review crafting writs" and not detailsShown() and WhatNowCharacter.accepted[id].key == occurrence)
    assert(saved.tradeFollowUp.id == other and saved.progress[intro].client and not saved.progress[intent])
    SlashCmdList.WHATNOW("")
    local remaining
    for _, object in ipairs(frames) do
        if object.text and object.text:find("fulfill 1 Craftsman's Writ.", 1, true) then remaining = true end
    end
    assert(remaining and detailsShown())
    SlashCmdList.WHATNOW("details")
    logFrequency = 2
    local captured = app.Forever.capture(89, saved.prefs, {})
    assert(not captured.quests[1].tradeFollowUp)
    logFrequency, counter[1].numRequired = 0, 4
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest log")
    counter[1] = { numRequired = 3, numFulfilled = 3, finished = true }
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check turn-in")

    local taxi, taxiMap, taxiCost = C_TaxiMap, GetTaxiMapID, TaxiNodeCost
    local fare = 20
    GetTaxiMapID = function() return 90005 end
    TaxiNodeCost = function(slot) if slot == 4 then return fare end end
    C_Map.GetMapInfoAtPosition = function() return { mapID = 1413, mapType = Enum.UIMapType.Zone } end
    C_Map.GetWorldPosFromMapPos = function(_, position) return 1, position end
    C_Map.GetMapPosFromWorldPos = function(_, position, uiMap) return uiMap, position end
    C_TaxiMap = { GetAllTaxiNodes = function()
        return {
            { nodeID = 99001, name = "Synthetic camp departure", state = Enum.FlightPathState.Current },
            { nodeID = 99002, name = "Synthetic camp landing", state = Enum.FlightPathState.Reachable, slotIndex = 4,
                position = { GetXY = function() return 0.5, 0.3 end },
                isMapLayerTransition = false, useSpecialIcon = false },
        }
    end }
    quests[1].ready = true
    event("QUEST_LOG_UPDATE")
    event("TAXIMAP_OPENED")
    local reservation = saved.flight.reservation
    assert(hud() == "Take flight" and reservation and reservation.point.map == 1413 and reservation.fare == 20,
        "A ready quest can use a current qualifying flight to the reviewed trade camp")
    fare = 25
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Check route" and not saved.flight.reservation and saved.flight.spent == 16,
        "A new trade camp fare cannot exceed the existing intent's remaining allowance")
    event("TAXIMAP_CLOSED")
    C_TaxiMap, GetTaxiMapID, TaxiNodeCost = taxi, taxiMap, taxiCost
    C_Map.GetMapInfoAtPosition, C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos = nil, nil, nil

    map = 1413
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Reach trade camp" and namedFrame("WhatNowDirectionArrow"):IsShown())
    nativeMap = 90001
    event("QUEST_POI_UPDATE")
    assert(hud() == "Turn in quest" and not namedFrame("WhatNowDirectionArrow"):IsShown(),
        "A contradictory native map cannot be turned into a camp bearing")
    nativeMap = 1413
    local snapshot = app.Forever.capture(90, saved.prefs, {})
    local handIn = app.Quests.candidates(saved, snapshot)[1]
    assert(handIn and handIn.quest == id and handIn.point.x == 0.48,
        "A valid native hand-in point takes precedence over the reviewed approach")
    nativeMap, dimensions = nil, false
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Turn in quest" and not namedFrame("WhatNowDirectionArrow"):IsShown())
    dimensions, x = true, 0.501
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Turn in quest" and not saved.progress[occurrence] and not saved.flight.reservation)
    assert(saved.flight.intent == intent and saved.flight.spent == 16 and saved.flight.totalSpent == 18)
    quests = {}
    event("QUEST_TURNED_IN", id, 0, 0)
    event("QUEST_TURNED_IN", id, 0, 0)
    assert(hud() == "Review trade standing" and saved.progress[intent].client
        and saved.progress[occurrence].client and saved.flight.totalSpent == 18)
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.progress[occurrence].client and WhatNowCharacter.progress[intent].client
            and WhatNowCharacter.flight.totalSpent == 18 and WhatNowCharacter.tradeFollowUp.id == other)
        event = boot()
        assert(hud() == "Review trade standing" and WhatNowCharacter.progress[intent].client)
    end
    print("PASS Horde trade camp fallback, native waypoints, objective and reward evidence, and preserved flight expenses")

    WhatNowCharacter, completed = assert(app.State.open(nil)), true
    WhatNowCharacter.prefs.goal = "reputation"
    event = boot()
    assert(hud() == "Review trade standing" and WhatNowCharacter.progress[intent].client)
    completed = false
    event = boot()
    assert(hud() == "Review trade standing" and WhatNowCharacter.progress[intent].client)
    print("PASS canonical Horde completion resumes without depending on a learned binding")

    C_QuestLog, C_GossipInfo, C_Map, Enum.QuestFrequency = questLog, gossipInfo, mapAPI, frequency
    GossipFrame, QuestFrameDetailPanel = gossip, questDetail
    GetLocale, UnitFactionGroup, UnitLevel, UnitGUID = oldLocale, oldFaction, oldLevel, oldGUID
    GetQuestID, GetTitleText = oldQuestID, oldTitle
    quests = {}
end

do
    local prim1, prim2, firstAid = 41, 42, nil
    local profs = {
        [41] = { "Mining", 270, 300, 5001 },
        [42] = { "Engineering", 225, 300, 5002 },
        [43] = { "Tailoring", 75, 75, 5003 },
        [44] = { "First Aid", 1, 75, 5004 },
    }
    local locale, status, lineName = "enUS", "available", "Tailoring"
    local price, opensPrimary = 30, true
    local trainerKind = 7
    GetLocale = function() return locale end
    GetProfessions = function() return prim1, prim2, firstAid, nil, nil, nil, nil end
    GetProfessionInfo = function(index)
        local skill = profs[index]
        if skill then return skill[1], nil, skill[2], skill[3], nil, nil, skill[4], nil, nil, nil, skill[1] end
    end
    Enum.TrainerType = { Pet = 9 }
    C_Trainer = { GetTrainerType = function() return trainerKind end }
    GetNumTrainerServices = function() return 3 end
    GetTrainerServiceStepIndex = function() return 2 end
    GetTrainerServiceInfo = function(index)
        return index == 2 and "Synthetic profession rank", status
    end
    GetTrainerServiceSkillLine = function(index) if index == 2 then return lineName end end
    GetTrainerServiceCost = function(index) if index == 2 then return price, opensPrimary end end
    GetMoney = function() return cash end
    cash = 100
    quests, WhatNowCharacter = {}, nil
    event = boot()
    SlashCmdList.WHATNOW("profession tailoring")
    assert(hud() == "Keep professions" and not detailsShown())
    SlashCmdList.WHATNOW("trainingbudget 30")
    event("TRAINER_SHOW")
    assert(hud() == "Keep professions")
    SlashCmdList.WHATNOW("")
    local reason
    for _, frame in ipairs(frames) do
        if frame.kind == "FontString" and frame.text and frame.text:find("Engineering 225/300", 1, true) then
            reason = frame.text
        end
    end
    assert(reason and reason:find("recipe access", 1, true) and reason:find("30 copper", 1, true))
    SlashCmdList.WHATNOW("")
    prim2 = secret
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Check professions")
    prim2 = nil
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Learn Tailoring")
    locale = "deDE"
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Check professions")
    locale = "enUS"
    print("PASS profession choices compare retained skills, exact slots and replacement consequences")

    prim2, opensPrimary = 43, false
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Train Tailoring")
    profs[43][3] = 150
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Review professions")
    prim2 = 42
    lineName = "First Aid"
    SlashCmdList.WHATNOW("profession firstaid")
    assert(hud() == "Learn First Aid" and not detailsShown())
    SlashCmdList.WHATNOW("trainingbudget auto")
    assert(hud() == "Check trainer")
    SlashCmdList.WHATNOW("trainingbudget 29")
    assert(hud() == "Check trainer")
    SlashCmdList.WHATNOW("trainingbudget 30")
    SlashCmdList.WHATNOW("reserve 71")
    assert(hud() == "Check trainer")
    SlashCmdList.WHATNOW("reserve 50")
    WhatNowCharacter.flight = {
        intent = "pending", spent = 12, totalSpent = 12, allowance = 60,
        pending = { fare = 21, cashBefore = 100, point = { map = 90001, x = 0.4, y = 0.5 } },
    }
    event("PLAYER_MONEY")
    assert(hud() == "Check trainer")
    WhatNowCharacter.flight.pending.paid = true
    event("PLAYER_MONEY")
    assert(hud() == "Learn First Aid")
    for _, restricted in ipairs({ "blocked", "secret price", "secret cash", "wrong trainer", "pet trainer", "unknown slot cost" }) do
        status = restricted == "blocked" and "unavailable" or "available"
        price = restricted == "secret price" and secret or 30
        cash = restricted == "secret cash" and secret or 100
        lineName = restricted == "wrong trainer" and "Tailoring" or "First Aid"
        trainerKind = restricted == "pet trainer" and Enum.TrainerType.Pet or 7
        opensPrimary = restricted == "unknown slot cost" and secret or false
        event("TRAINER_UPDATE")
        assert(hud() == "Check trainer", restricted)
    end
    trainerKind, opensPrimary = 7, false
    event("TRAINER_UPDATE")
    assert(hud() == "Learn First Aid")
    event("TRAINER_CLOSED")
    assert(hud() == "Check trainer")
    event = boot()
    assert(WhatNowCharacter.prefs.professionFocus == "firstaid" and WhatNowCharacter.prefs.trainingBudget == 30)
    assert(hud() == "Check trainer")
    event("TRAINER_SHOW")
    assert(hud() == "Learn First Aid")
    local text = readDiagnostic()
    assert(text:find("trainer step=matching offer", 1, true) and text:find("profession slots=observed", 1, true))
    assert(not text:find("Engineering", 1, true) and not text:find("225/300", 1, true))
    firstAid = 44
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Review professions")
    local stock = { id = 3275, target = 4, key = "stock:before-review" }
    WhatNowCharacter.craft = stock
    SlashCmdList.WHATNOW("profession auto")
    assert(WhatNowCharacter.craft == stock and WhatNowCharacter.current == stock.key)
    print("PASS live-shaped training offer, rank refresh, spending and reload gates")

    local originalTrade, originalItem = C_TradeSkillUI, C_Item
    local linked, carried = false, 3
    C_Item = {
        GetItemCount = function(id) return id == 2589 and carried or 0 end,
        GetItemInfo = function() return "Synthetic linen", nil, nil, nil, nil, nil, nil, nil, nil, nil, 6 end,
    }
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return linked end,
        IsTradeSkillGuild = function() return false end,
        IsNPCCrafting = function() return false end,
        GetBaseProfessionInfo = function() return { professionID = 129 } end,
        IsRecipeInSkillLine = function(id) return id == 3275 end,
        GetRecipeInfo = function() return { learned = true, disabled = false, craftable = true } end,
        GetRecipeSchematic = function()
            return { outputItemID = 1251, quantityMin = 1, quantityMax = 1, reagentSlotSchematics = {
                { required = true, quantityRequired = 1, reagents = { { itemID = 2589 } } },
            } }
        end,
    }
    local planner, plan = app.Planner.plan
    app.Planner.plan = function(...)
        plan = planner(...)
        return plan
    end
    event("TRADE_SKILL_SHOW")
    SlashCmdList.WHATNOW("keep 2589 2")
    SlashCmdList.WHATNOW("profession firstaid")
    assert(hud() == "Review professions" and not detailsShown() and WhatNowCharacter.craft == stock)
    assert(not plan.current.costs and not plan.reservations["bag:2589"])
    assert(plan.current.reason:find("Current bag stock covers one craft", 1, true))
    assert(plan.current.reason:find("Vendor value of the ingredients used is 6 copper.", 1, true))
    SlashCmdList.WHATNOW("keep 2589 3")
    assert(not plan.current.reason:find("Current bag stock covers one craft", 1, true))
    assert(not plan.current.reason:find("Vendor value", 1, true))
    SlashCmdList.WHATNOW("keep 2589 2")
    carried = secret
    event("BAG_UPDATE_DELAYED")
    assert(not plan.current.reason:find("Current bag stock covers one craft", 1, true))
    carried, linked = 3, true
    event("TRADE_SKILL_DATA_SOURCE_CHANGED")
    assert(not plan.current.reason:find("Current bag stock covers one craft", 1, true))
    app.Planner.plan, C_TradeSkillUI, C_Item = planner, originalTrade, originalItem
    print("PASS current profession review with a ready own recipe, reserve, unknown and linked views")
end

do
    local first = { id = 900101, title = "Synthetic first task", map = 90001, x = 0.4 }
    local detour = { id = 900102, title = "Synthetic detour", map = 90001, x = 0.7 }
    local companion = { id = 900103, title = "Synthetic companion", map = 90001, x = 0.4 }
    local playerX = 0.4
    C_Map.GetBestMapForUnit = function() return 90001 end
    C_Map.GetMapInfo = function() return { name = "Synthetic zone" } end
    C_Map.GetMapWorldSize = function() return 1000, 1000 end
    C_Map.GetPlayerMapPosition = function()
        return { GetXY = function() return playerX, 0.5 end }
    end
    C_Map.HasUserWaypoint = function() return false end
    C_QuestLog.GetNextWaypoint = function(id)
        local quest = questByID(id)
        if quest then return quest.map, quest.x, 0.5 end
    end
    C_QuestLog.GetQuestObjectives = function(id)
        local quest = questByID(id)
        local finished = quest.complete == true
        return {{ type = quest.kind or "monster", numRequired = 5,
            numFulfilled = finished and 5 or 2, finished = finished }}
    end
    C_QuestLog.GetRequiredMoney = function(id) return questByID(id).fee or 0 end
    C_QuestLog.ReadyForTurnIn = function(id) return questByID(id).ready == true end
    C_QuestLog.IsComplete = function(id) return questByID(id).complete == true end
    local function current(quest)
        return WhatNowCharacter.current == WhatNowCharacter.accepted[quest.id].key
    end
    local function detailText()
        for _, frame in ipairs(frames) do
            if frame.kind == "FontString" and frame.text and frame.text:find("Next|r\n", 1, true) then
                return frame.text
            end
        end
        return ""
    end
    local function setup()
        quests, WhatNowCharacter = {first, detour, companion}, nil
        event = boot()
        assert(current(first))
    end

    setup()
    assert(hud() == "Do quest objectives" and not detailsShown() and detailText() == "")
    SlashCmdList.WHATNOW("")
    assert(detailText():find("Next|r\nSynthetic companion", 1, true))
    assert(detailText():find("Same quest destination", 1, true))
    for _, option in ipairs({ "item objective", "unknown money", "required money", "other frame", "missing point" }) do
        companion.kind = option == "item objective" and "item" or "monster"
        companion.fee = option == "unknown money" and secret or option == "required money" and 4 or 0
        companion.map = option == "other frame" and 90002 or 90001
        companion.x = option ~= "missing point" and 0.4 or nil
        event("QUEST_LOG_UPDATE")
        assert(detailText():find("Next|r\nSynthetic detour", 1, true) and not detailText():find("Same quest destination", 1, true), option)
    end
    companion.x = 0.4
    event("QUEST_LOG_UPDATE")
    SlashCmdList.WHATNOW("")
    event("PLAYER_STOPPED_MOVING")
    assert(current(first) and not next(WhatNowCharacter.progress))
    first.complete = true
    event("QUEST_LOG_UPDATE")
    assert(current(companion) and not next(WhatNowCharacter.progress))
    first.complete = false
    setup()
    SlashCmdList.WHATNOW("pin")
    first.complete = true
    event("QUEST_LOG_UPDATE")
    assert(current(first))
    print("PASS same-frame independent quest objectives, evidence-backed handoff and pinned intent")

    for _, quest in ipairs({ first, detour, companion }) do quest.complete, quest.ready = true, true end
    setup()
    local firstKey, companionKey = WhatNowCharacter.accepted[first.id].key, WhatNowCharacter.accepted[companion.id].key
    quests = {detour, companion}
    event("QUEST_TURNED_IN", first.id, 0, 0)
    event("QUEST_TURNED_IN", first.id, 0, 0)
    assert(current(companion) and WhatNowCharacter.progress[firstKey].client and not WhatNowCharacter.progress[companionKey])
    setup()
    companion.kind = "item"
    quests = {detour, companion}
    event("QUEST_TURNED_IN", first.id, 0, 0)
    assert(current(detour))
    companion.kind = "monster"
    setup()
    playerX = 0.7
    quests = {detour, companion}
    event("QUEST_TURNED_IN", first.id, 0, 0)
    assert(current(detour))
    print("PASS same-stop quest rewards, changed requirements, duplicates and remote continuation")
end

do
    local savedQuests, savedCash, savedClass, savedOnTaxi = quests, cash, class, onTaxi
    local savedCharacter, savedReward = WhatNowCharacter, GetQuestLogRewardMoney
    local savedMap, savedTaxi, savedTaxiMap, savedFare = C_Map, C_TaxiMap, GetTaxiMapID, TaxiNodeCost
    local origin, destination = 90001, 90002
    local playerMap, fare, reward = origin, 101, 40
    local first = { id = 900210, title = "Synthetic first paid quest", map = origin,
        x = 0.4, fee = 700, ready = true, complete = true }
    local independent = { id = 900211, title = "Synthetic second paid quest", map = origin,
        x = 0.4, fee = 150, ready = true, complete = true }
    local function position() return { GetXY = function() return 0.4, 0.5 end } end
    C_Map = setmetatable({
        GetBestMapForUnit = function() return playerMap end,
        GetPlayerMapPosition = position,
        GetMapInfoAtPosition = function() return { mapID = destination, mapType = Enum.UIMapType.Zone } end,
    }, { __index = savedMap })
    C_TaxiMap = { GetAllTaxiNodes = function()
        return {
            { nodeID = 9011, name = "Current flight point", state = Enum.FlightPathState.Current },
            { nodeID = 9012, name = "Quest flight point", state = Enum.FlightPathState.Reachable, slotIndex = 3,
                isMapLayerTransition = false, useSpecialIcon = false, position = position() },
        }
    end }
    GetTaxiMapID = function() return destination end
    TaxiNodeCost = function(slot) if slot == 3 then return fare end end
    GetQuestLogRewardMoney = function(id) if id == first.id then return reward end end

    quests, cash, class, onTaxi, WhatNowCharacter = { first, independent }, 1000, "WARRIOR", false, nil
    local event, plan = boot(), nil
    local planner = app.Planner.plan
    app.Planner.plan = function(...)
        plan = planner(...)
        return plan
    end
    local ledger = WhatNowCharacter.flight
    ledger.pending = { fare = 75, cashBefore = cash, point = { map = destination, x = 0.4, y = 0.5 } }
    SlashCmdList.WHATNOW("reserve 200")
    local key = WhatNowCharacter.accepted[first.id].key
    assert(plan.current.quest == first.id and plan.reservations.cash == first.fee,
        "A paid hand-in must reserve its verified charge before the next expense")
    assert(not plan.next or plan.next.quest ~= independent.id)
    assert(hud() == "Turn in quest" and not detailsShown())

    SlashCmdList.WHATNOW("pin")
    cash = 970
    event("PLAYER_MONEY")
    assert(hud() == "Check quest cost" and plan.current.quest == first.id and not plan.current.point)
    assert(plan.next.quest == independent.id and plan.reservations.cash == independent.fee)
    SlashCmdList.WHATNOW("done")
    assert(not WhatNowCharacter.progress[key] and ledger.pending.fare == 75)
    SlashCmdList.WHATNOW("pin")
    assert(plan.current.quest == independent.id)

    quests, cash, first.fee = { first }, 1000, secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest cost" and not plan.current.point and not plan.reservations.cash)
    first.fee = 0
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and not plan.reservations.cash)

    first.fee = 700
    cash = secret
    event("PLAYER_MONEY")
    assert(hud() == "Check quest cost" and not plan.reservations.cash)
    cash = 1000
    event("PLAYER_MONEY")
    SlashCmdList.WHATNOW("goal gold")
    assert(not plan.current and hud() == "No suitable task" and not plan.reservations.cash,
        "A quest with a confirmed net loss does not serve Gold")
    reward = 700
    event("QUEST_LOG_UPDATE")
    assert(not plan.current and not plan.reservations.cash, "A break-even quest also needs a different goal")
    reward = 701
    event("QUEST_LOG_UPDATE")
    assert(plan.current.goal == "gold" and plan.reservations.cash == first.fee)
    SlashCmdList.WHATNOW("goal quests")

    first.map = destination
    SlashCmdList.WHATNOW("fare release")
    SlashCmdList.WHATNOW("flightbudget 200")
    event("TAXIMAP_OPENED")
    assert(hud() == "Check route" and not ledger.reservation)
    fare = 100
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Take flight" and ledger.reservation.fare == fare
        and plan.reservations.cash == first.fee and not detailsShown())
    SlashCmdList.WHATNOW("")
    local chargeShown = false
    for _, object in ipairs(frames) do
        if object.kind == "FontString" and object.text and object.text:find("The hand-in costs 700 copper.", 1, true) then
            chargeShown = true
        end
    end
    assert(detailsShown() and chargeShown)
    SlashCmdList.WHATNOW("")
    cash = 900
    event("TAXIMAP_CLOSED")
    assert(hud() == "Check route" and plan.reservations.cash == first.fee
        and not ledger.reservation and ledger.spent == 0)

    playerMap = destination
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[key])
    quests, cash = {}, cash - first.fee + 40
    event("QUEST_TURNED_IN", first.id, 0, 40)
    event("QUEST_TURNED_IN", first.id, 0, 90)
    local receipt = WhatNowCharacter.progress[key]
    assert(receipt.client and receipt.cashAward == 40 and not plan.reservations.cash and ledger.spent == 0)

    quests, cash, WhatNowCharacter, first.fee = { first }, 1000, nil, secret
    event = boot()
    assert(hud() == "Check quest cost" and not WhatNowCharacter.flight)
    first.fee = 700
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and WhatNowCharacter.flight.allowance == 30)

    quests, cash, class, onTaxi, WhatNowCharacter = savedQuests, savedCash, savedClass, savedOnTaxi, savedCharacter
    C_Map, C_TaxiMap, GetTaxiMapID, TaxiNodeCost = savedMap, savedTaxi, savedTaxiMap, savedFare
    GetQuestLogRewardMoney = savedReward
    print("PASS exact quest charge, cash and fare protection, Gold focus and independent reward")
end

do
    local corridor, playerMap, playerX = nil, nil, 0.4
    local side, sourceUnknown, landingUnknown, otherFrame = "Alliance", false, false, false
    local liveOrigin, listedLanding, fare, hook = 7101, 7102, 126, nil
    local function vectorAt(x)
        return { GetXY = function() return x, 0.5 end }
    end
    Enum.FlightPathFaction = { Alliance = 2, Horde = 1, Neutral = 0 }
    C_Map.GetBestMapForUnit = function() return playerMap end
    C_Map.GetPlayerMapPosition = function() return vectorAt(playerX) end
    C_Map.GetMapInfoAtPosition = function()
        if otherFrame then return { mapID = 90006, mapType = Enum.UIMapType.Zone } end
    end
    UnitFactionGroup = function() return side end
    C_TaxiMap.GetTaxiNodesForMap = function(map)
        local owner = Enum.FlightPathFaction[corridor.faction]
        if map == corridor.fromMap then
            return {
                { nodeID = 7109, name = "Unrelated close master", faction = owner,
                    isUndiscovered = false, position = vectorAt(0.41) },
                { nodeID = 7101, name = corridor.fromNode:match("^([^,]+),"),
                    faction = owner, isUndiscovered = sourceUnknown, position = vectorAt(0.52) },
            }
        elseif map == corridor.toMap then
            return {
                { nodeID = 7102, name = corridor.toNode, faction = owner,
                    isUndiscovered = landingUnknown, position = vectorAt(0.65) },
            }
        end
    end
    C_TaxiMap.GetAllTaxiNodes = function()
        return {
            { nodeID = liveOrigin, name = corridor.fromNode, state = 0 },
            { nodeID = listedLanding, name = corridor.toNode, state = 1, slotIndex = 3,
                position = vectorAt(0.6), useSpecialIcon = false, isMapLayerTransition = false },
        }
    end
    TaxiNodeCost = function(slot) if slot == 3 then return fare end end
    TakeTaxiNode = function(slot) hook(slot) end
    hooksecurefunc = function(method, callback)
        assert(method == "TakeTaxiNode")
        hook = callback
    end
    C_Item.GetItemCount = function(id) if id == app.Pack.hearthstoneItem then return 1 end end
    C_Item.GetItemCooldown = function() return 0, 0, true end
    C_Item.IsUsableItem = function() return true end
    class, cash, onTaxi = "MAGE", 10000, false
    local function destination()
        for _, frame in ipairs(frames) do
            if frame.name == "WhatNowGuidance" then
                for _, child in ipairs(frames) do
                    if child.parent == frame and child.kind == "FontString"
                        and child.text and child.text:find(corridor.fromNode:match("^([^,]+),"), 1, true) then
                        return child.text
                    end
                end
            end
        end
    end
    local corridors = {}
    for _, entry in ipairs(app.Pack.flightCorridors) do
        if not entry.onward then corridors[#corridors + 1] = entry end
    end
    local priorTimer, movement = C_Timer, nil
    C_Timer = { NewTicker = function(_, callback)
        movement = { sample = callback, Cancel = function(self) self.cancelled = true end }
        return movement
    end }
    for _, entry in ipairs(corridors) do
        corridor, side, playerMap = entry, entry.faction, entry.fromMap
        quests = {{ id = 900105, title = "Synthetic corridor objective", map = entry.toMap, x = 0.65 }}
        WhatNowCharacter = nil
        event = boot()
        assert(hud() == "Check flight" and destination():match("^E"))
        event("PLAYER_STARTED_MOVING")
        playerX = 0.1
        movement.sample()
        assert(hud() == "Check flight" and destination() == entry.fromNode:match("^([^,]+),"))
        playerX = 0.71
        movement.sample()
        assert(hud() == "Check flight" and destination():match("^W"))
        event("PLAYER_STOPPED_MOVING")
        assert(movement.cancelled)
        playerX = 0.4
    end
    C_Timer = priorTimer
    local wrongFaction = side == "Alliance" and "Horde" or "Alliance"
    side = wrongFaction
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check route" and not destination())
    side, landingUnknown = corridor.faction, true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check route")
    sourceUnknown, landingUnknown = true, false
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Learn flight path" and destination())
    sourceUnknown, landingUnknown = false, secret
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Check flight" and not WhatNowCharacter.flight.reservation)
    landingUnknown = false
    event("TAXI_NODE_STATUS_CHANGED")
    print("PASS four directed faction approaches, local bearing, unknown and learned flight points")

    SlashCmdList.WHATNOW("bind")
    local outboundMap = playerMap
    event("TAXIMAP_OPENED")
    assert(hud() == "Take flight" and WhatNowCharacter.flight.reservation.point.map == corridor.toMap)
    otherFrame = true
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation,
        "Even an authored corridor cannot overwrite a resolved landing in another frame")
    otherFrame = false
    liveOrigin = 7991
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Check route" and WhatNowCharacter.flight.reservation == nil)
    liveOrigin, listedLanding = 7101, 7992
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Check route" and WhatNowCharacter.flight.reservation == nil)
    listedLanding, fare = 7102, 1100
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Check route" and WhatNowCharacter.flight.reservation == nil)
    fare = 126
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Take flight" and WhatNowCharacter.flight.reservation.fare == 126)
    local originalTimer, refreshTaxi = C_Timer, nil
    C_Timer = { After = function(delay, callback)
        assert(delay == 0 and not refreshTaxi)
        refreshTaxi = callback
    end }
    local function refreshOffer()
        local refresh = assert(refreshTaxi)
        refreshTaxi = nil
        refresh()
    end
    local ledger = WhatNowCharacter.flight
    event("TAXIMAP_CLOSED")
    liveOrigin, listedLanding = 7991, 7992
    event("TAXIMAP_OPENED")
    TakeTaxiNode(3)
    assert(not ledger.pending, "A reused native slot must not book the old map's reservation")
    cash, onTaxi = cash - fare, true
    event("TAXIMAP_CLOSED")
    event("PLAYER_CONTROL_LOST")
    refreshOffer()
    playerMap, playerX, onTaxi = 90006, 0.6, false
    event("PLAYER_CONTROL_GAINED")
    refreshOffer()
    assert(ledger.spent == 0 and ledger.totalSpent == 0 and not WhatNowCharacter.flightSamples)

    playerMap, playerX = outboundMap, 0.4
    liveOrigin, listedLanding = 7101, 7102
    event("TAXIMAP_OPENED")
    refreshOffer()
    assert(hud() == "Take flight")
    fare = 1100
    event("TAXI_NODE_STATUS_CHANGED")
    TakeTaxiNode(3)
    assert(not ledger.pending, "A known offer change must invalidate the older quote before the refresh")
    refreshOffer()
    assert(hud() == "Check route" and not ledger.reservation)
    fare = 126
    event("TAXI_NODE_STATUS_CHANGED")
    refreshOffer()
    assert(hud() == "Take flight" and ledger.reservation.fare == 126)

    -- The native call can close the map before its secure post-hook runs.
    event("TAXIMAP_CLOSED")
    TakeTaxiNode(3)
    assert(ledger.pending and ledger.pending.id == 7102 and ledger.spent == 0)
    cash, onTaxi = cash - fare, true
    event("PLAYER_CONTROL_LOST")
    refreshOffer()
    C_Timer = originalTimer
    assert(hud() == "In transit" and WhatNowCharacter.flight.spent == 126)
    playerMap, playerX, onTaxi = corridor.toMap, 0.65, false
    local questKey = WhatNowCharacter.accepted[900105].key
    event("PLAYER_CONTROL_GAINED")
    assert(WhatNowCharacter.flight.lastArrival == "expected destination")
    assert(not WhatNowCharacter.progress[questKey] and not WhatNowCharacter.flight.pending)
    quests = {{ id = 900106, title = "Synthetic return objective", map = outboundMap, x = 0.4 }}
    event("QUEST_TURNED_IN", 900105, 0, 0)
    assert(hud() == "Use Hearthstone" and WhatNowCharacter.progress[questKey].client)
    assert(WhatNowCharacter.flight.totalSpent == 126)
    SlashCmdList.WHATNOW("hearth save")
    assert(hud() == "Check flight")
    print("PASS scoped native flight selection across map changes, quote changes and same-action closure")
    print("PASS live-offer-shaped landing scope, fare ledger, independent quest evidence and bind return")

    local originalClock, originalServer, originalMode = GetTime, GetServerTime, C_GameRules.GetActiveGameMode
    local clock, epoch, mode = 1000, 1785000000, 123
    GetTime = function() return clock end
    GetServerTime = function() return epoch + clock end
    C_GameRules.GetActiveGameMode = function() return mode end
    quests = {{ id = 900111, title = "Synthetic timed destination", map = corridor.toMap, x = 0.65 }}
    playerMap, playerX, WhatNowCharacter = corridor.fromMap, 0.4, nil
    event = boot()
    local function openAtOrigin()
        playerMap, playerX = corridor.fromMap, 0.4
        clock = clock + 30
        event("ZONE_CHANGED_NEW_AREA")
        event("TAXIMAP_OPENED")
    end
    local function depart(debit)
        TakeTaxiNode(3)
        event("TAXIMAP_CLOSED")
        cash, onTaxi = cash - debit, true
        event("PLAYER_CONTROL_LOST")
        assert(hud() == "In transit" and not detailsShown())
    end
    local function land(seconds, map, x)
        playerMap, playerX, onTaxi = map, x, false
        clock = clock + seconds
        event("PLAYER_CONTROL_GAINED")
    end
    local function detailHas(phrase)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.parent and object.parent:IsShown()
                and object.text and object.text:find(phrase, 1, true) then return true end
        end
    end

    do
        local originalErrors, originalTimer = GetGameMessageInfo, C_Timer
        local refusal, unrelated = 990010, 990011
        GetGameMessageInfo = function(id)
            if id == refusal then return "ERR_TAXINOTSTANDING" end
            if id == unrelated then return "ERR_TAXIUNSPECIFIEDSERVERERROR" end
        end
        openAtOrigin()
        local ledger, originalCash = WhatNowCharacter.flight, cash
        local allowance = ledger.allowance
        assert(hud() == "Take flight" and ledger.reservation)
        local queued
        C_Timer = { After = function(delay, callback)
            assert(delay == 0 and not queued)
            queued = callback
        end }
        local function flush()
            local refresh = queued
            queued = nil
            if refresh then refresh() end
        end
        TakeTaxiNode(3)
        event("UI_ERROR_MESSAGE", unrelated, "Synthetic refusal text")
        flush()
        assert(ledger.pending and not ledger.pending.departed)
        event("UI_ERROR_MESSAGE", refusal, "Synthetic refusal text")
        flush()
        assert(not ledger.pending and hud() == "Take flight", "A confirmed refusal should release the unused fare")
        assert(ledger.spent == 0 and ledger.totalSpent == 0 and ledger.allowance == allowance)

        event("TAXIMAP_CLOSED")
        event("UI_ERROR_MESSAGE", refusal, "Synthetic refusal before selection callback")
        TakeTaxiNode(3)
        flush()
        assert(not ledger.pending and ledger.spent == 0, "The same native action can refuse before its post-hook")
        event("TAXIMAP_OPENED")
        flush()
        assert(ledger.reservation and hud() == "Take flight")

        TakeTaxiNode(3)
        event("UI_ERROR_MESSAGE", refusal, "Synthetic refusal from a different selection")
        TakeTaxiNode(6)
        flush()
        assert(ledger.pending and not ledger.pending.paid)
        SlashCmdList.WHATNOW("fare release")

        TakeTaxiNode(3)
        cash = secret
        event("UI_ERROR_MESSAGE", refusal, "Synthetic refusal with restricted cash")
        flush()
        assert(ledger.pending and not ledger.pending.paid)
        cash = originalCash
        SlashCmdList.WHATNOW("fare release")

        TakeTaxiNode(3)
        event("TAXI_NODE_STATUS_CHANGED")
        event("UI_ERROR_MESSAGE", refusal, "Synthetic refusal after the offer changed")
        flush()
        assert(ledger.pending and not ledger.pending.paid)
        assert(ledger.spent == 0 and ledger.totalSpent == 0 and not WhatNowCharacter.flightSamples)
        local questKey = WhatNowCharacter.accepted[900111].key
        assert(not WhatNowCharacter.progress[questKey])
        GetGameMessageInfo, C_Timer = originalErrors, originalTimer
        WhatNowCharacter = nil
        event = boot()
        print("PASS scoped native taxi refusal, both event orders, unchanged allowance and ambiguous payment holds")
    end

    SlashCmdList.WHATNOW("session 1")
    openAtOrigin()
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    depart(fare) -- The player can take a native flight while WhatNow has no timing yet.
    land(72, corridor.toMap, 0.65)
    local first = WhatNowCharacter.flightSamples[1]
    assert(first.seconds == 72 and first.origin == liveOrigin and first.landing == listedLanding and first.fare == fare)
    assert(first.observedAt == epoch + clock and first.mode == mode and not first.startedAt)
    assert(WhatNowCharacter.flight.totalSpent == 0, "A manual timing must not change the plan's flight ledger")
    openAtOrigin()
    SlashCmdList.WHATNOW("session 2")
    assert(hud() == "Check route", "One timed flight does not establish a range")
    depart(fare)
    land(84, corridor.toMap, 0.65)
    event("PLAYER_CONTROL_GAINED")
    assert(#WhatNowCharacter.flightSamples == 2 and WhatNowCharacter.flightSamples[2].seconds == 84)

    event = boot()
    openAtOrigin()
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation,
        "Reload does not restore time already used by the observed flight")
    SlashCmdList.WHATNOW("session 2")
    assert(hud() == "Take flight" and WhatNowCharacter.flight.reservation.fare == fare and not detailsShown())
    SlashCmdList.WHATNOW("")
    assert(detailHas("2 recent matching flights took 72–84 seconds") and detailHas("Time beyond the landing is unknown"))
    SlashCmdList.WHATNOW("")
    local timerAPI, cutoff = C_Timer, nil
    C_Timer = { NewTimer = function(delay, callback)
        cutoff = { at = clock + delay, callback = callback, Cancel = function() end }
        return cutoff
    end }
    event("TAXI_NODE_STATUS_CHANGED")
    assert(cutoff and cutoff.at == clock + 37, "An open flight offer must be rechecked before the session ends")
    clock = cutoff.at
    cutoff.callback()
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    C_Timer = timerAPI
    SlashCmdList.WHATNOW("session 1")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    SlashCmdList.WHATNOW("session 2")
    quests[1].x = 0.86
    event("QUEST_POI_UPDATE")
    assert(hud() == "Check route", "The timed flight does not cover a further walking leg")
    quests[1].x = 0.65
    mode = 124
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check route", "The sample was taken in a different mode")
    mode, epoch = 123, epoch + 7 * 86400
    SlashCmdList.WHATNOW("session 2")
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check route", "Stale flights cannot establish a time budget")
    epoch = epoch - 7 * 86400
    local crossing = app.Forever.capture(500, WhatNowCharacter.prefs, { taxi = true })
    assert(not app.Timing.flightEstimate(WhatNowCharacter, crossing, listedLanding, liveOrigin))
    crossing.build = 71345
    assert(not app.Timing.flightEstimate(WhatNowCharacter, crossing, liveOrigin, listedLanding))
    crossing.build = 71346
    crossing.facts.faction = app.Evidence.observed(wrongFaction, "fixture", crossing.revision)
    assert(not app.Timing.flightEstimate(WhatNowCharacter, crossing, liveOrigin, listedLanding))
    SlashCmdList.WHATNOW("session auto")
    assert(hud() == "Take flight")
    print("PASS observed directed taxi timing, manual flights, recent range, reload and time decisions")

    depart(fare)
    land(44, corridor.toMap, 0.25)
    assert(#WhatNowCharacter.flightSamples == 2 and WhatNowCharacter.flight.totalSpent == fare)
    openAtOrigin()
    depart(0)
    land(78, corridor.toMap, 0.65)
    assert(#WhatNowCharacter.flightSamples == 2 and WhatNowCharacter.flight.pending)
    local originalPending = WhatNowCharacter.flight.pending
    openAtOrigin()
    depart(fare)
    assert(WhatNowCharacter.flight.pending == originalPending and not originalPending.paid,
        "A later flight debit must not settle the earlier unresolved fare")
    land(70, corridor.toMap, 0.25)
    SlashCmdList.WHATNOW("fare release")
    openAtOrigin()
    depart(0)
    event("PLAYER_LEAVING_WORLD")
    cash = cash - fare
    event("PLAYER_ENTERING_WORLD")
    assert(WhatNowCharacter.flight.pending.paid, "A confirmed in-flight attempt can settle after same-session world entry")
    event("PLAYER_LEAVING_WORLD")
    event = boot()
    land(79, corridor.toMap, 0.65)
    assert(#WhatNowCharacter.flightSamples == 2 and not WhatNowCharacter.flight.pending)
    openAtOrigin()
    depart(fare)
    GetServerTime = function() return secret end
    land(76, corridor.toMap, 0.65)
    assert(#WhatNowCharacter.flightSamples == 2)
    print("PASS taxi timing excludes diverted, unpaid, interrupted and restricted observations")

    local originalBind, itemSpell, hearthCooldown = GetBindLocation, C_Item.GetItemSpell, C_Item.GetItemCooldown
    local bindName, cooldownStart, spell = "Synthetic confirmed inn", nil, 900700
    GetBindLocation = function() return bindName end
    GetServerTime = function() return epoch + clock end
    C_Item.GetItemSpell = function(item)
        if item == 6948 then return "Synthetic hearth spell", spell end
    end
    C_Item.GetItemCooldown = function()
        if cooldownStart and clock < cooldownStart + 3600 then return cooldownStart, 3600, true end
        return 0, 0, true
    end
    event("ZONE_CHANGED_NEW_AREA")
    SlashCmdList.WHATNOW("bind")
    SlashCmdList.WHATNOW("session auto")
    local function hearthOrigin(renew)
        clock = clock + 3700
        playerMap, playerX = corridor.fromMap, 0.4
        event("ZONE_CHANGED_NEW_AREA")
        if renew then SlashCmdList.WHATNOW("session 2") end
        assert(hud() == "Use Hearthstone")
    end
    local function hearthStarted(id, spellID)
        event("UNIT_SPELLCAST_START", "player", id, spellID)
        clock = clock + 10
    end
    local function hearthSucceeded(id, spellID)
        cooldownStart = clock
        event("UNIT_SPELLCAST_SUCCEEDED", "player", id, spellID)
    end
    local function hearthLanded(totalSeconds, destinationMap, reload)
        event("PLAYER_LEAVING_WORLD")
        clock = clock + totalSeconds - 10
        playerMap, playerX = destinationMap, 0.65
        event("PLAYER_ENTERING_WORLD", false, reload == true)
    end
    hearthOrigin()
    hearthStarted("interrupted hearth", spell)
    event("UNIT_SPELLCAST_INTERRUPTED", "player", "interrupted hearth", spell)
    hearthLanded(45, corridor.toMap)
    assert(not WhatNowCharacter.hearthSamples)
    hearthOrigin()
    hearthStarted("other spell", spell + 1)
    hearthSucceeded("other spell", spell + 1)
    hearthLanded(38, corridor.toMap)
    assert(not WhatNowCharacter.hearthSamples)
    hearthOrigin()
    hearthStarted("wrong map", spell)
    hearthSucceeded("wrong map", spell)
    hearthLanded(35, 90006)
    playerMap = corridor.toMap
    event("ZONE_CHANGED_NEW_AREA")
    assert(not WhatNowCharacter.hearthSamples)
    hearthOrigin()
    hearthStarted("cast reloaded", spell)
    hearthSucceeded("cast reloaded", spell)
    hearthLanded(39, corridor.toMap, true)
    assert(not WhatNowCharacter.hearthSamples)
    hearthOrigin()
    hearthStarted("other bind", spell)
    hearthSucceeded("other bind", spell)
    bindName = "Different synthetic inn"
    hearthLanded(35, corridor.toMap)
    assert(not WhatNowCharacter.hearthSamples)
    bindName = "Synthetic confirmed inn"
    event("ZONE_CHANGED_NEW_AREA")
    SlashCmdList.WHATNOW("bind")
    hearthOrigin()
    hearthStarted("first usable observation", spell)
    hearthSucceeded("first usable observation", spell)
    hearthLanded(94, corridor.toMap)
    local firstHearth = WhatNowCharacter.hearthSamples[1]
    assert(firstHearth.seconds == 94 and firstHearth.spell == spell and not firstHearth.id and not firstHearth.startedAt
        and firstHearth.cooldownAfterArrival == 3516)
    hearthOrigin()
    hearthStarted("second usable observation", spell)
    hearthSucceeded("second usable observation", spell)
    hearthLanded(102, corridor.toMap)
    assert(#WhatNowCharacter.hearthSamples == 2 and not WhatNowCharacter.progress[WhatNowCharacter.accepted[900111].key])
    print("PASS matched Hearthstone cast, verified landing and rejection of interrupted or wrong-scope travel")

    hearthOrigin()
    event("TAXIMAP_OPENED")
    assert(hud() == "Take flight" and WhatNowCharacter.flight.reservation and not detailsShown())
    SlashCmdList.WHATNOW("")
    assert(detailHas("72–84 seconds") and detailHas("94–102 seconds") and detailHas("took less time"))
    SlashCmdList.WHATNOW("")
    SlashCmdList.WHATNOW("session 1")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    SlashCmdList.WHATNOW("session 2")
    assert(hud() == "Take flight")
    SlashCmdList.WHATNOW("reserve " .. cash)
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.flight.reservation)
    SlashCmdList.WHATNOW("hearth save")
    assert(hud() == "Check route")
    SlashCmdList.WHATNOW("reserve 0")
    assert(hud() == "Take flight")
    SlashCmdList.WHATNOW("hearth auto")
    event("TAXIMAP_CLOSED")
    assert(hud() == "Use Hearthstone")
    hearthStarted("overlapping usable observation", spell)
    hearthSucceeded("overlapping usable observation", spell)
    hearthLanded(80, corridor.toMap)
    assert(#WhatNowCharacter.hearthSamples == 3)
    hearthOrigin(true)
    event("TAXIMAP_OPENED")
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.flight.reservation,
        "Overlapping timing ranges preserve the free option")
    event("TAXIMAP_CLOSED")
    quests[1].x = 0.86
    event("QUEST_POI_UPDATE")
    assert(hud() ~= "Use Hearthstone", "A time estimate cannot cover an unmeasured approach to the objective")
    quests[1].x = 0.65
    playerMap = 90006
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() ~= "Use Hearthstone", "A timing from another origin must stay out of the time decision")
    playerMap = corridor.fromMap
    mode = 124
    event("QUEST_LOG_UPDATE")
    assert(hud() ~= "Use Hearthstone")
    mode = 123
    epoch = epoch + 7 * 86400
    SlashCmdList.WHATNOW("session 2")
    assert(hud() ~= "Use Hearthstone")

    local outboundSamples = WhatNowCharacter.flightSamples
    epoch, cooldownStart = epoch - 7 * 86400, nil
    playerMap, playerX, WhatNowCharacter = corridor.fromMap, 0.4, nil
    quests = {
        { id = 900117, title = "Synthetic quest before return", map = corridor.toMap, x = 0.65, ready = true },
        { id = 900118, title = "Synthetic later quest", map = corridor.toMap, x = 0.8 },
    }
    event = boot()
    WhatNowCharacter.flightSamples = outboundSamples
    SlashCmdList.WHATNOW("bind")
    openAtOrigin()
    SlashCmdList.WHATNOW("session 2")
    assert(hud() == "Take flight")
    local questReturn = WhatNowCharacter.accepted[900117].key
    local initialAllowance = WhatNowCharacter.flight.allowance
    SlashCmdList.WHATNOW("finish bind")
    local finishKey = WhatNowCharacter.finish.key
    assert(WhatNowCharacter.finish.anchor == questReturn and hud() == "Check route" and not detailsShown())
    SlashCmdList.WHATNOW("")
    assert(detailHas("Travel time through your finish is unknown.") and not detailHas("Synthetic later quest"))
    SlashCmdList.WHATNOW("")
    event = boot()
    assert(WhatNowCharacter.finish.key == finishKey and WhatNowCharacter.finish.anchor == questReturn)
    SlashCmdList.WHATNOW("bind")
    local bound = app.Evidence.value(app.Forever.capture(600, WhatNowCharacter.prefs, {}), "position")
    WhatNowCharacter.hearthSamples = {
        { origin = corridor.toMap, bind = bindName, spell = spell, point = bound, build = 71346,
            mode = mode, faction = side, observedAt = epoch + clock, seconds = 54 },
        { origin = corridor.toMap, bind = bindName, spell = spell, point = bound, build = 71346,
            mode = mode, faction = side, observedAt = epoch + clock, seconds = 65 },
    }
    local returnSamples = WhatNowCharacter.hearthSamples
    openAtOrigin()
    assert(hud() == "Check route", "An individually affordable flight can exceed the cap with the return")
    SlashCmdList.WHATNOW("session 3")
    assert(hud() == "Take flight" and WhatNowCharacter.flight.reservation.fare == fare)
    cooldownStart = clock - 3560
    event("BAG_UPDATE_COOLDOWN")
    assert(hud() == "Take flight", "The overlapping cooldown must not be added to the full flight duration")
    SlashCmdList.WHATNOW("")
    assert(detailHas("Allow about 149 seconds") and detailHas("has 40 seconds left")
        and detailHas("expected to be ready after the flight") and detailHas("Time to finish the activity is unknown"))
    SlashCmdList.WHATNOW("")
    cooldownStart = clock - 3470
    local timerAPI, due = C_Timer, nil
    C_Timer = {
        NewTimer = function(delay, callback)
            due = { at = clock + delay, callback = callback, Cancel = function(self) self.cancelled = true end }
            return due
        end,
    }
    event("BAG_UPDATE_COOLDOWN")
    assert(hud() == "Check route" and due.at == clock + 180, "The combined wait misses the confirmed play window")
    local windowEnd = due
    event("TAXIMAP_CLOSED")
    event("TAXIMAP_OPENED")
    assert(hud() == "Check route" and due == windowEnd and not windowEnd.cancelled)
    clock = clock + 15
    event("BAG_UPDATE_COOLDOWN")
    assert(hud() == "Check route", "The play window shrinks while the cooldown ticks")
    SlashCmdList.WHATNOW("session 3")
    assert(hud() == "Take flight")
    SlashCmdList.WHATNOW("")
    assert(detailHas("Allow about 180 seconds") and not detailHas("expected to be ready after the flight"))
    SlashCmdList.WHATNOW("")
    SlashCmdList.WHATNOW("hearth save")
    assert(hud() == "Check route")
    SlashCmdList.WHATNOW("hearth auto")
    assert(hud() == "Take flight")
    SlashCmdList.WHATNOW("done")
    assert(WhatNowCharacter.progress[questReturn].manual and not WhatNowCharacter.progress[finishKey]
        and WhatNowCharacter.finish.anchor == questReturn)
    SlashCmdList.WHATNOW("undo")
    assert(hud() == "Take flight")
    print("PASS a confirmed finish overlaps flight and cooldown, rechecks the current offer and caps the return")

    depart(fare)
    land(81, corridor.toMap, 0.65)
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[finishKey])
    quests = { quests[2] }
    event("QUEST_TURNED_IN", 900117, 0, 0)
    assert(hud() ~= "Use Hearthstone" and due.at == cooldownStart + 3600)
    clock = cooldownStart + 3600
    due.callback()
    assert(hud() == "Use Hearthstone" and WhatNowCharacter.progress[questReturn].client
        and not WhatNowCharacter.progress[finishKey])
    C_Timer = timerAPI
    assert(WhatNowCharacter.flight.intent == questReturn and WhatNowCharacter.flight.spent == fare
        and WhatNowCharacter.flight.allowance == initialAllowance)
    playerMap, playerX = corridor.fromMap, 0.58
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Go to destination" and not WhatNowCharacter.progress[finishKey])
    playerX = 0.4
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Session complete" and WhatNowCharacter.progress[finishKey].client
        and not detailsShown() and not WhatNowCharacter.flight.reservation)
    event = boot()
    event("PLAYER_ENTERING_WORLD", false, true)
    assert(hud() == "Session complete")
    event("PLAYER_ENTERING_WORLD", true, false)
    assert(hud() ~= "Session complete" and WhatNowCharacter.progress[finishKey].client)
    print("PASS native goal completion and separate return arrival preserve the active ledger and resume on login")

    SlashCmdList.WHATNOW("session auto")
    SlashCmdList.WHATNOW("finish here")
    local marked = WhatNowCharacter.finish.key
    assert(WhatNowCharacter.finish.anchor == WhatNowCharacter.accepted[900118].key)
    playerMap, playerX = corridor.toMap, 0.8
    event("ZONE_CHANGED_NEW_AREA")
    event = boot()
    mode = 124
    event("QUEST_LOG_UPDATE")
    SlashCmdList.WHATNOW("finish now")
    assert(hud() == "Check finish" and not WhatNowCharacter.progress[marked])
    mode = 123
    event("QUEST_LOG_UPDATE")
    assert(hud() ~= "Session complete")
    SlashCmdList.WHATNOW("finish auto")
    assert(not WhatNowCharacter.finish and not WhatNowCharacter.progress[marked])
    SlashCmdList.WHATNOW("finish bind")
    SlashCmdList.WHATNOW("finish now")
    local rebound = WhatNowCharacter.finish.key
    assert(hud() == "Check bind" and not WhatNowCharacter.progress[rebound])
    SlashCmdList.WHATNOW("bind")
    assert(hud() == "Session complete" and WhatNowCharacter.progress[rebound].client
        and not WhatNowCharacter.progress[WhatNowCharacter.accepted[900118].key])
    SlashCmdList.WHATNOW("goal auto")
    assert(not WhatNowCharacter.finish and hud() ~= "Session complete")
    playerX = 0.65
    quests = {{ id = 900119, title = "Synthetic hand-in at the finish", map = corridor.toMap, x = playerX, ready = true }}
    event("QUEST_LOG_UPDATE")
    SlashCmdList.WHATNOW("bind")
    SlashCmdList.WHATNOW("finish bind")
    SlashCmdList.WHATNOW("session 2")
    openAtOrigin()
    assert(hud() == "Take flight", "A verified nearby hand-in needs no additional return travel")
    SlashCmdList.WHATNOW("")
    assert(detailHas("The confirmed hand-in is already near your chosen finish."))
    print("PASS marked finish survives reload with game-mode checks, explicit early return and cancellation")

    playerMap, playerX, WhatNowCharacter = corridor.fromMap, 0.4, nil
    quests = {{ id = 900120, title = "Synthetic hand-in before marked bind", map = corridor.toMap, x = 0.65, ready = true }}
    event = boot()
    WhatNowCharacter.flightSamples, WhatNowCharacter.hearthSamples = outboundSamples, returnSamples
    SlashCmdList.WHATNOW("bind")
    SlashCmdList.WHATNOW("finish here")
    local markedBind = WhatNowCharacter.finish.key
    local markedGoal = WhatNowCharacter.accepted[900120].key
    assert(WhatNowCharacter.finish.kind == "here" and WhatNowCharacter.finish.anchor == markedGoal)
    openAtOrigin()
    SlashCmdList.WHATNOW("session 2")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    SlashCmdList.WHATNOW("session 3")
    assert(hud() == "Take flight", "A mark at the verified bind can use the measured return")
    local markedAllowance = WhatNowCharacter.flight.allowance
    SlashCmdList.WHATNOW("hearth save")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    SlashCmdList.WHATNOW("hearth auto")
    assert(hud() == "Take flight")
    event = boot()
    openAtOrigin()
    assert(hud() == "Check route" and WhatNowCharacter.finish.key == markedBind)
    SlashCmdList.WHATNOW("bind")
    assert(hud() == "Take flight")
    local priorBind = bindName
    bindName = "Changed synthetic inn"
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    bindName = priorBind
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    SlashCmdList.WHATNOW("bind")
    assert(hud() == "Take flight")
    playerX = 0.58
    event("PLAYER_STOPPED_MOVING")
    SlashCmdList.WHATNOW("finish here")
    openAtOrigin()
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    SlashCmdList.WHATNOW("finish here")
    markedBind = WhatNowCharacter.finish.key
    SlashCmdList.WHATNOW("session 3")
    assert(hud() == "Take flight" and WhatNowCharacter.finish.anchor == markedGoal)
    depart(fare)
    land(81, corridor.toMap, 0.65)
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[markedBind])
    quests = {}
    event("QUEST_TURNED_IN", 900120, 0, 0)
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.progress[markedBind])
    playerMap, playerX = corridor.fromMap, 0.58
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Go to destination" and not WhatNowCharacter.progress[markedBind])
    playerX = 0.4
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Session complete" and WhatNowCharacter.progress[markedBind].client)
    assert(WhatNowCharacter.flight.allowance == markedAllowance and WhatNowCharacter.flight.spent == fare)
    print("PASS a marked bind uses matched return timing and requires its own arrival")

    local oldOffer, oldTaxiMap, oldMapAt = C_TaxiMap.GetAllTaxiNodes, GetTaxiMapID, C_Map.GetMapInfoAtPosition
    local oldGroup, oldObjectives, oldRequiredMoney = GetNumGroupMembers, C_QuestLog.GetQuestObjectives, C_QuestLog.GetRequiredMoney
    local startMap = 900062
    local city, field = corridor.toMap, corridor.fromMap
    local cityQuest = { id = 900552, title = "Synthetic city hand-in", map = city, x = 0.65, ready = true }
    local fieldQuest = { id = 900553, title = "Synthetic field hand-in", map = field, x = 0.52, ready = true }
    GetNumGroupMembers = function() return 0 end
    C_QuestLog.GetQuestObjectives = function()
        return {{ type = "monster", numFulfilled = 1, numRequired = 1, finished = true }}
    end
    C_QuestLog.GetRequiredMoney = function() return 0 end
    GetTaxiMapID = function() return playerMap == city and field or city end
    C_Map.GetMapInfoAtPosition = function(map) return { mapID = map, mapType = Enum.UIMapType.Zone } end
    C_TaxiMap.GetAllTaxiNodes = function()
        local from, to, x = 7111, 7102, 0.65
        if playerMap == city then from, to, x = 7102, 7101, 0.52 end
        if playerMap == field then from = 7101 end
        return {
            { nodeID = from, name = "Synthetic current master", state = 0 },
            { nodeID = to, name = "Synthetic offered master", state = 1, slotIndex = 3, position = vectorAt(x),
                useSpecialIcon = false, isMapLayerTransition = false },
        }
    end
    playerMap, playerX, WhatNowCharacter, cooldownStart, cash = city, 0.65, nil, nil, 10000
    quests = { cityQuest, fieldQuest }
    event = boot()
    SlashCmdList.WHATNOW("bind")
    SlashCmdList.WHATNOW("flightbudget 180")
    local hub = app.Evidence.value(app.Forever.capture(700, WhatNowCharacter.prefs, {}), "position")
    local function flightSample(origin, landing, seconds, cost)
        return { origin = origin, landing = landing, seconds = seconds, fare = cost,
            mode = mode, faction = side, build = 71346, observedAt = epoch + clock }
    end
    local function hearthSample(origin, seconds, cooldown)
        return { origin = origin, bind = bindName, point = hub, spell = spell, seconds = seconds,
            cooldownAfterArrival = cooldown, mode = mode, faction = side, build = 71346, observedAt = epoch + clock }
    end
    local forwardA, forwardB = flightSample(7102, 7101, 60, 30), flightSample(7102, 7101, 70, 30)
    local firstHearthA, firstHearthB = hearthSample(startMap, 20, 1770), hearthSample(startMap, 25, 1790)
    WhatNowCharacter.flightSamples = {
        flightSample(7111, 7102, 90, 50), flightSample(7111, 7102, 100, 50),
        forwardA, forwardB, flightSample(7101, 7102, 210, 35), flightSample(7101, 7102, 220, 35),
    }
    WhatNowCharacter.hearthSamples = { firstHearthA, firstHearthB, hearthSample(field, 12, 1790), hearthSample(field, 15, 1786) }
    playerMap, playerX, fare = startMap, 0.4, 50
    event("ZONE_CHANGED_NEW_AREA")
    event("TAXIMAP_OPENED")
    assert(hud() == "Use Hearthstone", "Without a later stop the cheaper measured return is ready")
    SlashCmdList.WHATNOW("finish bind next")
    local sequence = WhatNowCharacter.finish
    assert(sequence and sequence.first == WhatNowCharacter.accepted[cityQuest.id].key)
    assert(sequence.second == WhatNowCharacter.accepted[fieldQuest.id].key and not detailsShown())
    assert(hud() == "Take flight" and WhatNowCharacter.flight.intent == sequence.anchor)
    SlashCmdList.WHATNOW("")
    assert(detailHas("Keep Hearthstone for later. 162 to 185") and detailHas("Use Hearthstone first. 290 to 315")
        and detailHas(fieldQuest.title) and detailHas("The forecast ends with Hearthstone"))
    SlashCmdList.WHATNOW("")

    firstHearthA.cooldownAfterArrival, firstHearthB.cooldownAfterArrival = 125, 150
    event("BAG_UPDATE_COOLDOWN")
    assert(hud() == "Take flight", "Overlapping whole-itinerary ranges preserve Hearthstone")
    firstHearthA.cooldownAfterArrival, firstHearthB.cooldownAfterArrival = 40, 45
    event("BAG_UPDATE_COOLDOWN")
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.flight.reservation)
    SlashCmdList.WHATNOW("")
    assert(detailHas("Use Hearthstone first. 92 to 110") and detailHas("Hearthstone is expected to be ready at the last hand-in"))
    SlashCmdList.WHATNOW("")
    SlashCmdList.WHATNOW("hearth save")
    assert(hud() == "Take flight")
    firstHearthA.cooldownAfterArrival, firstHearthB.cooldownAfterArrival = 1770, 1790
    SlashCmdList.WHATNOW("hearth auto")
    assert(hud() == "Take flight")
    print("PASS actual paired hand-in guidance compares the same future legs before using Hearthstone")

    firstHearthA.cooldownAfterArrival, firstHearthB.cooldownAfterArrival = 40, 45
    SlashCmdList.WHATNOW("session 2")
    local pairSamples = WhatNowCharacter.flightSamples
    event("TAXIMAP_CLOSED")
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.flight.reservation and not detailsShown(),
        "A fully measured Hearthstone itinerary needs no first taxi offer")
    SlashCmdList.WHATNOW("")
    assert(detailHas("Use Hearthstone first. 92 to 110") and detailHas("30 copper in fares"))
    SlashCmdList.WHATNOW("")
    SlashCmdList.WHATNOW("hearth save")
    assert(hud() ~= "Use Hearthstone" and not WhatNowCharacter.flight.reservation)
    SlashCmdList.WHATNOW("hearth auto")
    SlashCmdList.WHATNOW("session 1")
    assert(hud() ~= "Use Hearthstone" and not WhatNowCharacter.flight.reservation)
    SlashCmdList.WHATNOW("session 2")
    cash = 29
    event("PLAYER_MONEY")
    assert(hud() ~= "Use Hearthstone" and not WhatNowCharacter.flight.reservation,
        "The future fare must still fit the current purse")
    cash = 30
    event("PLAYER_MONEY")
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.flight.reservation)
    cash = 10000
    local lastHearthSample = WhatNowCharacter.hearthSamples[4]
    local lastHearthSampleDate = lastHearthSample.observedAt
    lastHearthSample.observedAt = epoch + clock - 8 * 86400
    event("BAG_UPDATE_COOLDOWN")
    assert(hud() ~= "Use Hearthstone" and not WhatNowCharacter.flight.reservation,
        "The first Hearthstone cannot satisfy the cap when neither return is covered within it")
    lastHearthSample.observedAt = lastHearthSampleDate
    forwardB.fare = nil
    event("PLAYER_MONEY")
    assert(hud() ~= "Use Hearthstone" and not WhatNowCharacter.flight.reservation)
    forwardB.fare, fare = 30, 181
    event("TAXIMAP_OPENED")
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.flight.reservation,
        "An unaffordable current flight cannot prevent an otherwise qualified return")
    local firstFlightSample = pairSamples[2]
    local firstFlightSampleDate = firstFlightSample.observedAt
    firstFlightSample.observedAt, fare = epoch + clock - 8 * 86400, 50
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.flight.reservation,
        "An unmeasured first taxi cannot prevent the measured Hearthstone itinerary")
    firstFlightSample.observedAt = firstFlightSampleDate
    firstHearthA.cooldownAfterArrival, firstHearthB.cooldownAfterArrival = 1770, 1790
    assert(WhatNowCharacter.flight.intent == sequence.anchor and WhatNowCharacter.flight.spent == 0
        and not WhatNowCharacter.progress[sequence.first] and not WhatNowCharacter.progress[sequence.second])
    print("PASS a measured Hearthstone itinerary can start without a viable first flight")

    SlashCmdList.WHATNOW("session 3")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    SlashCmdList.WHATNOW("session 4")
    assert(hud() == "Take flight")
    local publishedCorridors, zoneNodes = app.Pack.flightCorridors, C_TaxiMap.GetTaxiNodesForMap
    app.Pack.flightCorridors = {}
    C_TaxiMap.GetTaxiNodesForMap = function(zone)
        local nodes = zoneNodes(zone)
        if zone == city or zone == field then
            nodes[#nodes + 1] = { nodeID = zone == city and 7120 or 7119, name = "Synthetic alternative master",
                faction = Enum.FlightPathFaction[side], isUndiscovered = false,
                position = vectorAt(zone == city and 0.65 or 0.52) }
        end
        return nodes
    end
    local altA, altB = flightSample(7120, 7119, 10, 170), flightSample(7120, 7119, 20, 170)
    local samples = WhatNowCharacter.flightSamples
    samples[#samples + 1] = altA
    samples[#samples + 1] = altB
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Take flight" and WhatNowCharacter.flight.reservation.fare == 50)
    SlashCmdList.WHATNOW("")
    assert(detailHas("Keep Hearthstone for later. 162 to 185") and detailHas("80 copper in fares"),
        "A faster measured pair does not displace the eligible journey if its combined fare exceeds the allowance")
    SlashCmdList.WHATNOW("")
    altA.fare, altB.fare = 40, 40
    event("TAXI_NODE_STATUS_CHANGED")
    SlashCmdList.WHATNOW("")
    assert(detailHas("Keep Hearthstone for later. 112 to 135") and detailHas("90 copper in fares"))
    assert(WhatNowCharacter.flight.reservation.fare == 50 and WhatNowCharacter.flight.spent == 0)
    SlashCmdList.WHATNOW("")
    altB.observedAt = epoch + clock - 8 * 24 * 60 * 60
    event("TAXI_NODE_STATUS_CHANGED")
    SlashCmdList.WHATNOW("")
    assert(detailHas("Keep Hearthstone for later. 162 to 185"))
    SlashCmdList.WHATNOW("")
    forwardA.origin, forwardA.landing = 7101, 7102
    forwardB.mode = mode + 1
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation,
        "Stale, reverse and other-mode measurements leave the onward leg unverified")
    forwardA.origin, forwardA.landing, forwardB.mode = 7102, 7101, mode
    table.remove(samples)
    table.remove(samples)
    C_TaxiMap.GetTaxiNodesForMap, app.Pack.flightCorridors = zoneNodes, publishedCorridors
    event("TAXI_NODE_STATUS_CHANGED")
    print("PASS current discovered nodes qualify measured onward journeys beyond authored corridors and protect the total fare")
    forwardB.fare = nil
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Check route", "Historical timing alone cannot price a future paid leg")
    forwardB.fare = 30
    fieldQuest.x = 0.58
    event("QUEST_POI_UPDATE")
    assert(hud() == "Check route", "The cap must allow for any unmeasured approach to the later hand-in")
    fieldQuest.x = 0.52
    local readServer = GetServerTime
    GetServerTime = function() return secret end
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    GetServerTime = readServer
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Take flight")
    depart(fare)
    land(95, city, 0.65)
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[sequence.first])
    SlashCmdList.WHATNOW("done")
    assert(hud() == "No verified task" and not WhatNowCharacter.progress[sequence.anchor])
    SlashCmdList.WHATNOW("undo")
    assert(hud() == "Turn in quest")
    quests = { fieldQuest }
    event("QUEST_TURNED_IN", cityQuest.id, 0, 0)
    assert(WhatNowCharacter.progress[sequence.first].client and not WhatNowCharacter.progress[sequence.anchor])
    assert(WhatNowCharacter.flight.spent == 50 and WhatNowCharacter.flight.allowance == 180)
    event = boot()
    assert(WhatNowCharacter.current == sequence.second and WhatNowCharacter.finish.second == sequence.second)
    SlashCmdList.WHATNOW("bind")
    fare = 200
    event("TAXIMAP_OPENED")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
    fare = 30
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Take flight" and WhatNowCharacter.flight.reservation.fare == 30)
    clock = clock + 65
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation,
        "The same later offer can exceed the remaining time after a confirmed leg and a delay")
    SlashCmdList.WHATNOW("session 5")
    assert(hud() == "Take flight")
    depart(fare)
    land(65, field, 0.52)
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[sequence.second])
    quests = {}
    cooldownStart = clock - 3580
    event("QUEST_TURNED_IN", fieldQuest.id, 0, 0)
    assert(WhatNowCharacter.progress[sequence.anchor].client and not WhatNowCharacter.progress[sequence.key])
    assert(hud() ~= "Use Hearthstone")
    clock = clock + 20
    event("BAG_UPDATE_COOLDOWN")
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.progress[sequence.key])
    playerMap, playerX = city, 0.65
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Session complete" and WhatNowCharacter.progress[sequence.key].client)
    assert(WhatNowCharacter.flight.intent == sequence.anchor and WhatNowCharacter.flight.allowance == 180
        and WhatNowCharacter.flight.spent == 80 and WhatNowCharacter.flight.totalSpent == 80)
    print("PASS paired itinerary rechecks successive quotes and cooldowns, reloads and confirms the two rewards and return separately")

    playerMap, playerX, WhatNowCharacter, cooldownStart, cash = city, 0.65, nil, nil, 10000
    quests = { cityQuest, fieldQuest }
    event = boot()
    SlashCmdList.WHATNOW("bind")
    SlashCmdList.WHATNOW("flightbudget 180")
    WhatNowCharacter.flightSamples = {
        flightSample(7111, 7102, 90, 50), flightSample(7111, 7102, 100, 50),
        flightSample(7102, 7101, 60, 30), flightSample(7102, 7101, 70, 30),
        flightSample(7101, 7102, 35, 35), flightSample(7101, 7102, 40, 35),
    }
    WhatNowCharacter.hearthSamples = {
        hearthSample(startMap, 20, 1770), hearthSample(startMap, 25, 1790),
        hearthSample(field, 12, 1790), hearthSample(field, 15, 1786),
    }
    playerMap, playerX, fare = startMap, 0.4, 50
    event("ZONE_CHANGED_NEW_AREA")
    event("TAXIMAP_OPENED")
    SlashCmdList.WHATNOW("session 4")
    SlashCmdList.WHATNOW("finish bind next")
    local fastSequence = WhatNowCharacter.finish
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.flight.reservation)
    event("TAXIMAP_CLOSED")
    hearthStarted("paired first Hearthstone", spell)
    hearthSucceeded("paired first Hearthstone", spell)
    hearthLanded(24, city)
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[fastSequence.first])
    quests = { fieldQuest }
    event("QUEST_TURNED_IN", cityQuest.id, 0, 0)
    fare = 30
    event("TAXIMAP_OPENED")
    assert(hud() == "Take flight", "The second leg can use the measured non-Hearthstone return alternative")
    depart(fare)
    land(65, field, 0.52)
    assert(hud() == "Turn in quest")
    quests = {}
    event("QUEST_TURNED_IN", fieldQuest.id, 0, 0)
    assert(hud() == "Check flight" and not WhatNowCharacter.flight.reservation)
    fare = 151
    event("TAXIMAP_OPENED")
    assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation,
        "A future fare estimate cannot authorise the changed live quote")
    fare = 35
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Take flight" and WhatNowCharacter.flight.reservation.fare == 35)
    depart(fare)
    land(39, city, 0.65)
    assert(hud() == "Session complete" and WhatNowCharacter.progress[fastSequence.key].client)
    assert(WhatNowCharacter.flight.intent == fastSequence.anchor and WhatNowCharacter.flight.allowance == 180
        and WhatNowCharacter.flight.spent == 65 and WhatNowCharacter.flight.totalSpent == 65)
    print("PASS using Hearthstone first can lead to a verified paid return without relaxing the actual fare checks")

    do
        local oldTimes, oldFrequency, oldInfo, oldTimer = C_DateAndTime, Enum.QuestFrequency, C_QuestLog.GetInfo, C_Timer
        local now = epoch + clock
        local dailyReset, weeklyReset = now + 55, now + 115
        local wake
        C_Timer = { NewTimer = function(delay, callback)
            wake = { at = clock + delay, run = callback, Cancel = function() end }
            return wake
        end }
        C_DateAndTime = {
            GetSecondsUntilDailyReset = function() return dailyReset - epoch - clock end,
            GetSecondsUntilWeeklyReset = function() return weeklyReset - epoch - clock end,
            GetWeeklyResetStartTime = function() return weeklyReset - 604800 end,
        }
        Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2 }
        C_QuestLog.GetInfo = function(index)
            local info = oldInfo(index)
            if info.questID == cityQuest.id then info.frequency = 1 elseif info.questID == fieldQuest.id then info.frequency = 2 end
            return info
        end
        playerMap, playerX, WhatNowCharacter, cooldownStart, cash = city, 0.65, nil, nil, 10000
        quests = { cityQuest, fieldQuest }
        event = boot()
        SlashCmdList.WHATNOW("bind")
        SlashCmdList.WHATNOW("flightbudget 180")
        WhatNowCharacter.flightSamples = {
            flightSample(7111, 7102, 90, 50), flightSample(7111, 7102, 100, 50),
            flightSample(7102, 7101, 60, 30), flightSample(7102, 7101, 70, 30),
            flightSample(7101, 7102, 35, 35), flightSample(7101, 7102, 40, 35),
        }
        WhatNowCharacter.hearthSamples = {
            hearthSample(startMap, 20, 1770), hearthSample(startMap, 25, 1790),
            hearthSample(field, 12, 1790), hearthSample(field, 15, 1786),
        }
        SlashCmdList.WHATNOW("finish bind next")
        local recurring = assert(WhatNowCharacter.finish)
        assert(recurring.first == WhatNowCharacter.accepted[cityQuest.id].key
            and recurring.second == WhatNowCharacter.accepted[fieldQuest.id].key)
        playerMap, playerX, fare = startMap, 0.4, 50
        event("ZONE_CHANGED_NEW_AREA")
        event("TAXIMAP_OPENED")
        SlashCmdList.WHATNOW("session 4")
        assert(hud() == "Use Hearthstone" and not WhatNowCharacter.flight.reservation,
            "A measured return may end after both hand-in resets when each hand-in and the play window still fit")
        local scheduled = wake
        clock = clock + 20
        if scheduled and scheduled.at == clock then scheduled.run() else event("BAG_UPDATE_COOLDOWN") end
        assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation,
            "A combined itinerary must stop recommending travel when the second arrival reaches the weekly reset")
        assert(scheduled and scheduled.at == clock and WhatNowCharacter.finish == recurring
            and WhatNowCharacter.flight.spent == 0 and not WhatNowCharacter.progress[recurring.first]
            and not WhatNowCharacter.progress[recurring.second] and not WhatNowCharacter.progress[recurring.key])

        C_DateAndTime, Enum.QuestFrequency, C_QuestLog.GetInfo, C_Timer = oldTimes, oldFrequency, oldInfo, oldTimer
        print("PASS paired recurring hand-ins use separate reset deadlines and a measured return")
    end

    C_TaxiMap.GetAllTaxiNodes, GetTaxiMapID, C_Map.GetMapInfoAtPosition = oldOffer, oldTaxiMap, oldMapAt
    GetNumGroupMembers, C_QuestLog.GetQuestObjectives, C_QuestLog.GetRequiredMoney = oldGroup, oldObjectives, oldRequiredMoney

    GetBindLocation, C_Item.GetItemSpell, C_Item.GetItemCooldown = originalBind, itemSpell, hearthCooldown
    GetTime, GetServerTime, C_GameRules.GetActiveGameMode = originalClock, originalServer, originalMode
    print("PASS measured alternatives, overlapping timings, fare protection and a capped bind return")
end

do
    local originalMap, originalTaxi, originalItem = C_Map, C_TaxiMap, C_Item
    local originalTime, originalServer = GetTime, GetServerTime
    local originalBind, originalSubzone, originalMode = GetBindLocation, GetSubZoneText, C_GameRules.GetActiveGameMode
    local originalQuests, originalCharacter, originalCombat = quests, WhatNowCharacter, combat
    local startMap, bindMap, hearthSpell = 90050, 90051, 900752
    local bindLabel = "Synthetic unrelated label"
    local clock, map, bind, subzone, cooldown, mode, serverReadable
    local function position()
        return { GetXY = function() return 0.4, 0.5 end }
    end
    C_Map = {
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = position,
        GetMapWorldSize = function() return 1000, 1000 end,
        GetMapInfo = function() return { name = "Synthetic land" } end,
        HasUserWaypoint = function() return false end,
    }
    C_TaxiMap = nil
    C_Item = {
        GetItemCount = function(item) return item == 6948 and 1 or 0 end,
        GetItemSpell = function(item)
            if item == 6948 then return "Synthetic return spell", hearthSpell end
        end,
        GetItemCooldown = function()
            if cooldown and clock < cooldown + 3600 then return cooldown, 3600, true end
            return 0, 0, true
        end,
        IsUsableItem = function() return true end,
    }
    GetTime = function() return clock end
    GetServerTime = function() return serverReadable and 1785000000 + clock or secret end
    GetBindLocation = function() return bind end
    GetSubZoneText = function() return subzone end
    C_GameRules.GetActiveGameMode = function() return mode end

    local function castAndArrive(options)
        local goal = { id = 900753, title = "Synthetic quest", map = bindMap, x = 0.4, ready = true }
        clock, mode, map, bind, subzone, cooldown = 1000, 123, startMap, bindLabel, "Departure", nil
        serverReadable, combat = not options.noServerTime, false
        WhatNowCharacter, quests = nil, { goal }
        local session = boot()
        assert(hud() == "Check route", "The name of a bind alone must not create a route")
        local spell = options.spell or hearthSpell
        local cast = options.cast or "matched cast"
        map = options.changedOrigin or startMap
        session("UNIT_SPELLCAST_START", options.unit or "player", cast, spell)
        clock = clock + 10
        if options.interrupted then session("UNIT_SPELLCAST_INTERRUPTED", "player", "matched cast", spell) end
        cooldown = options.oldCooldown and 990 or clock
        session("UNIT_SPELLCAST_SUCCEEDED", "player", options.successID or cast, spell)
        session("PLAYER_LEAVING_WORLD")
        clock = clock + (options.arrivalDelay or 5)
        map = options.arrivalMap or bindMap
        bind, subzone, mode = options.changedBind or bindLabel, options.subzone or bindLabel, options.mode or 123
        combat = options.combat == true
        session("PLAYER_ENTERING_WORLD", false, options.reload == true)
        return session, WhatNowCharacter.accepted[goal.id].key
    end

    local function leaveBind(session)
        clock, map, subzone, mode = clock + 3700, startMap, "Departure", 123
        session("ZONE_CHANGED_NEW_AREA")
    end

    local session, quest = castAndArrive({})
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[quest] and not detailsShown())
    leaveBind(session)
    local label, destination = hud()
    assert(label == "Use Hearthstone" and destination == bindLabel,
        "A confirmed Hearthstone arrival must establish the current return without a bind command")
    local sample = WhatNowCharacter.hearthSamples[1]
    assert(sample.origin == startMap and sample.point.map == bindMap and sample.seconds == 15 and sample.observedAt)
    local report = readDiagnostic()
    assert(report:find("bind position=observed arrival", 1, true) and not report:find(bindLabel, 1, true))
    assert(not report:find(tostring(bindMap), 1, true))

    mode = secret
    session("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check route")
    mode = 123
    session("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Use Hearthstone")
    SlashCmdList.WHATNOW("finish bind")
    SlashCmdList.WHATNOW("finish now")
    local finish = WhatNowCharacter.finish.key
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.progress[finish])
    map = bindMap
    session("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Session complete" and WhatNowCharacter.progress[finish].client)
    assert(not WhatNowCharacter.progress[quest], "A return cannot confirm the quest reward")
    SlashCmdList.WHATNOW("finish auto")
    leaveBind(session)
    bind = "Another confirmed name"
    session("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check route")
    bind = bindLabel
    session("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check route", "Reading the old name after a bind change must not resurrect the learned point")

    session = boot()
    assert(hud() == "Check route" and #WhatNowCharacter.hearthSamples == 1)
    assert(readDiagnostic():find("bind position=unknown", 1, true))

    session = castAndArrive({ noServerTime = true })
    leaveBind(session)
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.hearthSamples,
        "A confirmed current destination can guide travel when a persistent measurement cannot be dated")
    session = boot()
    assert(hud() == "Check route" and not WhatNowCharacter.hearthSamples)

    for _, options in ipairs({
        { spell = hearthSpell + 1 }, { unit = "party1" }, { successID = "other cast" }, { cast = "" }, { interrupted = true },
        { subzone = "Wrong location" }, { subzone = secret }, { oldCooldown = true }, { changedBind = "Other bind" },
        { arrivalDelay = 121 }, { arrivalMap = startMap }, { changedOrigin = 90052 }, { mode = 124 },
        { reload = true }, { combat = true },
    }) do
        session = castAndArrive(options)
        bind, combat = bindLabel, false
        session("PLAYER_REGEN_ENABLED")
        leaveBind(session)
        assert(hud() == "Check route" and not WhatNowCharacter.hearthSamples and not detailsShown())
    end
    print("PASS automatic Hearthstone bind from an independently confirmed player arrival and live scope")

    local originalTimer = C_Timer
    local pending
    C_Timer = { After = function(_, callback)
        assert(not pending, "Bind and zone events should share the next refresh")
        pending = callback
    end }
    local function runNextFrame()
        local callback = assert(pending)
        pending = nil
        callback()
    end
    local function changeZone(nextMap)
        map = nextMap
        session("ZONE_CHANGED_NEW_AREA")
        runNextFrame()
    end

    clock, mode, map, bind, cooldown = 1000, 123, startMap, "Other synthetic inn", nil
    quests, WhatNowCharacter = {{ id = 900756, title = "Synthetic bind quest", map = bindMap, x = 0.4, ready = true }}, nil
    session = boot()
    quest = WhatNowCharacter.current
    assert(hud() == "Check route")

    bind, map = bindLabel, bindMap
    session("HEARTHSTONE_BOUND")
    changeZone(startMap)
    local label, destination = hud()
    assert(label == "Use Hearthstone" and destination == bindLabel,
        "The event-time bind must survive a destination change before the coalesced refresh")
    local report = readDiagnostic()
    assert(report:find("bind position=observed binding", 1, true) and not report:find(bindLabel, 1, true))
    runNextFrame()
    assert(WhatNowCharacter.current == quest and WhatNowCharacter.flight.totalSpent == 0
        and not WhatNowCharacter.progress[quest])

    bind = secret
    changeZone(startMap)
    assert(hud() == "Check route")
    bind = bindLabel
    changeZone(startMap)
    assert(hud() == "Use Hearthstone", "A transient unreadable name can be checked again")
    bind = "Other confirmed inn"
    changeZone(startMap)
    assert(hud() == "Check route")
    bind = bindLabel
    changeZone(startMap)
    assert(hud() == "Check route", "An observed different bind invalidates the original event point")

    map = secret
    session("HEARTHSTONE_BOUND")
    changeZone(bindMap)
    assert(hud() == "Turn in quest")
    changeZone(startMap)
    assert(hud() == "Check route", "A readable later position cannot fill a restricted bind event")
    map, bind = bindMap, secret
    session("HEARTHSTONE_BOUND")
    bind = bindLabel
    changeZone(startMap)
    assert(hud() == "Check route", "A later name cannot establish the bind from an unreadable event")

    changeZone(bindMap)
    SlashCmdList.WHATNOW("bind")
    changeZone(startMap)
    assert(hud() == "Use Hearthstone")
    bind = "Other confirmed inn"
    changeZone(startMap)
    bind = bindLabel
    changeZone(startMap)
    assert(hud() == "Check route", "A changed bind invalidates an older manual mark as well")

    changeZone(bindMap)
    session("HEARTHSTONE_BOUND")
    changeZone(startMap)
    assert(hud() == "Use Hearthstone")
    SlashCmdList.WHATNOW("finish bind")
    SlashCmdList.WHATNOW("finish now")
    local returnKey = WhatNowCharacter.finish.key
    assert(hud() == "Use Hearthstone" and not WhatNowCharacter.progress[returnKey])
    session = boot()
    assert(hud() == "Check bind" and not WhatNowCharacter.progress[returnKey] and not WhatNowCharacter.progress[quest])
    C_Timer = originalTimer
    print("PASS synchronous bind location, fresh names, safe finish and session-only reload")

    C_Map, C_TaxiMap, C_Item = originalMap, originalTaxi, originalItem
    GetTime, GetServerTime = originalTime, originalServer
    GetBindLocation, GetSubZoneText, C_GameRules.GetActiveGameMode = originalBind, originalSubzone, originalMode
    quests, WhatNowCharacter, combat = originalQuests, originalCharacter, originalCombat
end

do
    local savedMap, savedLog, savedTaxi, savedItem = C_Map, C_QuestLog, C_TaxiMap, C_Item
    local savedMapID, savedPrice, savedFaction = GetTaxiMapID, TaxiNodeCost, UnitFactionGroup
    local savedSide, savedState, savedMapType = Enum.FlightPathFaction, Enum.FlightPathState, Enum.UIMapType
    local savedQuests, savedMoney, savedCharacter = quests, cash, WhatNowCharacter
    local savedTime, savedMode = GetServerTime, C_GameRules.GetActiveGameMode
    local departure, destination, otherZone = 90100, 90101, 90102
    local playerMap = departure
    local listedMap, canProject, duplicate, fare = nil, true, false, 40
    local epoch, mode, offerVisible = 1800000000, 123, true
    local position = { GetXY = function() return 0.4, 0.5 end }
    local origin = { nodeID = 901200, name = "Synthetic origin", faction = 2, isUndiscovered = false, position = position }
    local landing = { nodeID = 901201, name = "Synthetic stop", faction = 0, isUndiscovered = false, position = position }
    local current = { nodeID = origin.nodeID, name = origin.name, state = 0 }
    local offer = { nodeID = landing.nodeID, name = landing.name, state = 1, slotIndex = 6,
        position = position, useSpecialIcon = false, isMapLayerTransition = false }
    local origins, landings = { origin }, { landing }
    Enum.FlightPathFaction, Enum.FlightPathState, Enum.UIMapType =
        { Alliance = 2, Horde = 1, Neutral = 0 }, { Current = 0, Reachable = 1, Unreachable = 2 }, { Zone = 3, Micro = 5 }
    UnitFactionGroup = function() return "Alliance" end
    GetTaxiMapID = function() return 90120 end
    TaxiNodeCost = function(slot) if slot == 6 then return fare end end
    C_Item = { GetItemCount = function() return 0 end }
    C_Map = setmetatable({
        GetBestMapForUnit = function() return playerMap end,
        GetPlayerMapPosition = function() return position end,
        GetMapWorldSize = function() return 1000, 1000 end,
        GetMapInfoAtPosition = function() if listedMap then return { mapID = listedMap, mapType = 3 } end end,
        GetWorldPosFromMapPos = function(_, point) return 1, point end,
        GetMapPosFromWorldPos = function(_, point, map) if canProject then return map, point end end,
    }, { __index = savedMap })
    C_QuestLog = setmetatable({ GetNextWaypoint = function() return destination, 0.4, 0.5 end }, { __index = savedLog })
    C_TaxiMap = {
        GetAllTaxiNodes = function() return offerVisible and { current, offer } or { current } end,
        GetTaxiNodesForMap = function(map)
            if map == departure then return origins end
            if map == destination then return duplicate and { landing, landing } or landings end
        end,
    }
    quests, cash, WhatNowCharacter = {{ id = 900148, title = "Synthetic non-corridor quest", ready = true }}, 1000, nil
    local event = boot()
    assert(hud() == "Check flight" and not detailsShown())
    event("TAXIMAP_OPENED")
    local reservation = WhatNowCharacter.flight.reservation
    assert(hud() == "Take flight" and reservation and reservation.point.map == destination and reservation.fare == 40,
        "The current faction or neutral zone node must recover the exact missing landing")
    assert(not detailsShown() and WhatNowCharacter.flight.totalSpent == 0)

    local function withhold(reason)
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation, reason)
    end
    listedMap = otherZone
    withhold("The zone listing cannot overwrite a native landing in a different map frame")
    canProject = false
    withhold("A known conflicting map still prevents fallback when its position is unreadable")
    listedMap, duplicate = nil, true
    withhold("Conflicting zone records must leave the landing uncertain")
    duplicate, landing.faction = false, 1
    withhold("The other faction's position cannot establish this landing")
    landing.faction, landing.isUndiscovered = 0, secret
    withhold("Unreadable discovery cannot establish this landing")
    landing.isUndiscovered, current.nodeID = false, 901299
    withhold("A different current node cannot establish the departure")
    current.nodeID, offer.useSpecialIcon = origin.nodeID, true
    withhold("The zone listing cannot make a special offer into a normal flight")
    offer.useSpecialIcon, fare = false, 101
    withhold("A new fare exceeding the allowance releases the original reservation")
    fare = 41
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Take flight" and WhatNowCharacter.flight.reservation.fare == 41)
    event("TAXIMAP_CLOSED")
    assert(hud() == "Check flight" and not WhatNowCharacter.flight.reservation and not next(WhatNowCharacter.progress))
    print("PASS exact current map node recovery for an ordinary offered flight outside authored routes")

    GetServerTime = function() return epoch end
    C_GameRules.GetActiveGameMode = function() return mode end
    origin.position = { GetXY = function() return 0.8, 0.5 end }
    local nearby = { nodeID = 901202, name = "Synthetic nearby master", faction = 2, isUndiscovered = false,
        position = { GetXY = function() return 0.48, 0.5 end } }
    origins[2] = nearby
    local trip = { origin = origin.nodeID, landing = landing.nodeID, build = app.Pack.builds[1],
        faction = "Alliance", mode = mode, observedAt = epoch - 90, seconds = 73, fare = 41 }
    WhatNowCharacter.flightSamples = { trip }

    local function checking(master)
        local label, name = hud()
        return label == "Check flight" and name and name:find(master.name, 1, true) ~= nil
    end
    event = boot()
    local ledger = WhatNowCharacter.flight
    assert(checking(origin) and namedFrame("WhatNowDirectionArrow"):IsShown(),
        "A recent directed flight should guide the closed-map departure past an unrelated nearby master")
    assert(not ledger.reservation and ledger.totalSpent == 0 and not detailsShown())

    event("TAXIMAP_OPENED")
    assert(hud() == "Take flight" and ledger.reservation and ledger.reservation.fare == 41)
    offer.state = Enum.FlightPathState.Unreachable
    event("TAXI_NODE_STATUS_CHANGED")
    assert(hud() == "Check route" and not ledger.reservation)
    event("TAXIMAP_CLOSED")
    assert(checking(nearby), "The latest unavailable connection should withdraw this recorded departure")
    offerVisible = false
    event("TAXIMAP_OPENED")
    assert(hud() == "Check route" and not ledger.reservation)
    event("TAXIMAP_CLOSED")
    assert(checking(origin), "A partial flight map cannot mark an omitted destination unavailable")
    offerVisible = true
    event("TAXIMAP_OPENED")
    event("TAXIMAP_CLOSED")
    assert(checking(nearby))
    playerMap = otherZone
    event("ZONE_CHANGED_NEW_AREA")
    playerMap = departure
    event("ZONE_CHANGED_NEW_AREA")
    assert(checking(origin), "An unavailable offer check should expire when the player leaves its map")
    offer.state = Enum.FlightPathState.Reachable

    local recent = trip.observedAt
    trip.observedAt = epoch - 7 * 24 * 60 * 60
    event("QUEST_POI_UPDATE")
    assert(checking(nearby))
    trip.observedAt, mode = recent, 124
    event("QUEST_POI_UPDATE")
    assert(checking(nearby))
    mode, trip.faction = 123, "Horde"
    event("QUEST_POI_UPDATE")
    assert(checking(nearby))
    trip.faction, trip.origin, trip.landing = "Alliance", landing.nodeID, origin.nodeID
    event("QUEST_POI_UPDATE")
    assert(checking(nearby))
    trip.origin, trip.landing, trip.build = origin.nodeID, landing.nodeID, 1
    event("QUEST_POI_UPDATE")
    assert(checking(nearby))
    trip.build, duplicate = app.Pack.builds[1], true
    event("QUEST_POI_UPDATE")
    assert(checking(nearby))
    duplicate, landing.isUndiscovered = false, secret
    event("QUEST_POI_UPDATE")
    assert(checking(nearby))
    landing.isUndiscovered = false

    local farLanding = { nodeID = 901203, name = "Synthetic farther landing", faction = 0, isUndiscovered = false,
        position = { GetXY = function() return 0.8, 0.5 end } }
    landings[2] = farLanding
    WhatNowCharacter.flightSamples[2] = { origin = nearby.nodeID, landing = farLanding.nodeID, build = trip.build,
        faction = trip.faction, mode = mode, observedAt = epoch - 120, seconds = 52, fare = 10 }
    event("QUEST_POI_UPDATE")
    assert(checking(origin), "A closer master does not necessarily provide the shorter confirmed ground approaches")
    farLanding.position = { GetXY = function() return 0.5, 0.5 end }
    event("QUEST_POI_UPDATE")
    assert(checking(nearby) and not ledger.reservation and ledger.totalSpent == 0 and not next(WhatNowCharacter.progress))
    print("PASS observed flight history guides a current departure before checking the live offer and fare")

    C_Map, C_QuestLog, C_TaxiMap, C_Item = savedMap, savedLog, savedTaxi, savedItem
    GetTaxiMapID, TaxiNodeCost, UnitFactionGroup = savedMapID, savedPrice, savedFaction
    Enum.FlightPathFaction, Enum.FlightPathState, Enum.UIMapType = savedSide, savedState, savedMapType
    GetServerTime, C_GameRules.GetActiveGameMode = savedTime, savedMode
    quests, cash, WhatNowCharacter = savedQuests, savedMoney, savedCharacter
end

do
    local oldCharacter, oldQuests, oldLog, oldEnum = WhatNowCharacter, quests, C_QuestLog, Enum
    local oldTime, oldServer, oldTimer, oldCalendar, oldDate = GetTime, GetServerTime, C_Timer, C_DateAndTime, date
    local daily = { id = 900562, title = "Synthetic daily delivery", map = 90001, frequency = 1, ready = true }
    local ordinary = { id = 900563, title = "Synthetic endgame task", map = 90001, frequency = 0, ready = true }
    local epoch, uptime, reset, wake, readable = 1800000000, 510, 1800000020, nil, true
    GetTime = function() return uptime end
    GetServerTime = function() return readable and epoch or secret end
    date = os.date
    C_DateAndTime = { GetSecondsUntilDailyReset = function() return reset - epoch end }
    C_Timer = { NewTimer = function(delay, callback)
        wake = { at = uptime + delay, callback = callback, Cancel = function() end }
        return wake
    end }
    Enum = setmetatable({ QuestFrequency = { Default = 0, Daily = 1 } }, { __index = oldEnum })
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local info = oldLog.GetInfo(index)
            info.frequency = quests[index].frequency
            return info
        end,
        GetLogIndexForQuestID = function(id)
            for index, quest in ipairs(quests) do if quest.id == id then return index end end
        end,
        GetTitleForQuestID = function(id) if id == 900564 then return "Earlier delivery" end end,
    }, { __index = oldLog })
    WhatNowCharacter, quests = app.State.open(nil), { daily, ordinary }
    WhatNowCharacter.progress["quest:900564:1"] = { client = true }
    WhatNowCharacter.serial = 1
    local event = boot()
    assert(not namedFrame("WhatNowJournal") and not detailsShown())
    local initial = WhatNowCharacter.current
    local ahead = WhatNowCharacter.accepted[ordinary.id].key
    assert(initial == WhatNowCharacter.accepted[daily.id].key and hud() == "Turn in quest")
    local journalButton
    SlashCmdList.WHATNOW("details")
    local details = namedFrame("WhatNowDetails")
    for _, object in ipairs(frames) do
        if object.parent == details and object.kind == "Button" and object.text == "Journal" then journalButton = object end
    end
    assert(journalButton, "Details should open the new on-demand Journal")
    journalButton.scripts.OnClick(journalButton)
    local panel = assert(namedFrame("WhatNowJournal"))
    local function visible(text)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.text and object.text:find(text, 1, true) then
                local parent = object
                while parent and parent ~= panel and parent.IsShown and parent:IsShown() do parent = parent.parent end
                if parent == panel and panel:IsShown() then return true end
            end
        end
    end
    assert(panel:IsShown() and not detailsShown() and visible(daily.title) and visible(ordinary.title)
        and visible("Now") and visible("Next") and not visible("Earlier delivery") and not visible("Completed today"))
    assert(WhatNowCharacter.current == initial and not WhatNowCharacter.progress[initial])
    do
        local pages = { namedFrame("WhatNowGuidance"), details, panel }
        for _, parent in ipairs(pages) do
            local warm
            for _, node in ipairs(frames) do
                if node.parent == parent and node.color and node.color[1] == app.Theme.base[1]
                    and node.color[2] == app.Theme.base[2] and node.color[3] == app.Theme.base[3] then warm = true end
            end
            assert(warm, "Main addon surfaces should share the warm palette")
        end
    end
    quests = { ordinary }
    event("QUEST_TURNED_IN", daily.id, 0, 34)
    local record = assert(WhatNowCharacter.progress[initial])
    assert(record.client and record.cashAward == 34 and record.clientJournal.at == epoch)
    assert(WhatNowCharacter.current == ahead and visible("Completed today") and visible("Quest turned in")
        and visible(daily.title) and visible(ordinary.title) and not visible("Next"))
    event("QUEST_TURNED_IN", daily.id, 0, 67)
    assert(record.cashAward == 34 and record.clientJournal.at == epoch)
    SlashCmdList.WHATNOW("done")
    assert(WhatNowCharacter.progress[ahead].manual and visible("Marked done"))
    SlashCmdList.WHATNOW("undo")
    assert(not WhatNowCharacter.progress[ahead] and not visible("Marked done") and WhatNowCharacter.current == ahead)
    local historyTab = namedFrame("WhatNowJournalHistory")
    historyTab.scripts.OnClick(historyTab)
    assert(visible("Earlier delivery") and visible("Undated") and visible("Game confirmed") and not visible("Completed today"))
    local _, before = hud()
    local todayTab = namedFrame("WhatNowJournalToday")
    todayTab.scripts.OnClick(todayTab)
    assert(not visible("Earlier delivery") and select(2, hud()) == before)

    local afterReset = assert(wake)
    assert(afterReset.at == 533)
    quests, epoch, uptime, reset = { daily, ordinary }, epoch + 23, afterReset.at, reset + 86400
    afterReset.callback()
    local second = WhatNowCharacter.accepted[daily.id].key
    assert(second ~= initial and visible(daily.title) and not visible("Completed today"),
        "The reset timer should replan a new occurrence and retain prior history without movement")
    assert(WhatNowCharacter.progress[initial].client and not WhatNowCharacter.progress[second])
    readable = false
    event("QUEST_LOG_UPDATE")
    assert(not visible("Completed today") and WhatNowCharacter.progress[initial].clientJournal.at == 1800000000)
    readable = true
    local total = #app.Journal.records(WhatNowCharacter) + 20
    WhatNowCharacter.progress["pvp-journey:71346:123:96913"] = { client = true }
    WhatNowCharacter.progress["finish:8:hand-ins"] = { client = true }
    for index = 1, 20 do
        WhatNowCharacter.progress["quest:" .. (900570 + index) .. ":" .. (100 + index)] = { client = true }
    end
    historyTab.scripts.OnClick(historyTab)
    local more = assert(namedFrame("WhatNowJournalMore"))
    assert(more:IsShown() and visible("1–20 of " .. total),
        "History should paginate the saved work and omit duplicate flight ledger receipts")
    more.scripts.OnClick(more)
    assert(visible("21–" .. total .. " of " .. total) and not more:IsShown() and not visible("Earlier delivery"))
    local previous = assert(namedFrame("WhatNowJournalPrevious"))
    previous.scripts.OnClick(previous)
    assert(visible("Earlier delivery"))

    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.progress[initial].clientJournal.at == 1800000000)
    end
    boot()
    assert(not namedFrame("WhatNowJournal"))
    SlashCmdList.WHATNOW("history")
    panel = assert(namedFrame("WhatNowJournal"))
    assert(visible("Earlier delivery") and visible(daily.title))
    SlashCmdList.WHATNOW("details")
    assert(detailsShown() and not panel:IsShown())

    WhatNowCharacter, quests, C_QuestLog, Enum = oldCharacter, oldQuests, oldLog, oldEnum
    GetTime, GetServerTime, C_Timer, C_DateAndTime, date = oldTime, oldServer, oldTimer, oldCalendar, oldDate
    print("PASS on-demand journal, native and manual history, day refresh, warm palette and exact rollback")
end

do
    local questLog, frequencies = C_QuestLog, Enum.QuestFrequency
    local getMap, getPosition = C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition
    local getBind, getGroup, getMode = GetBindLocation, GetNumGroupMembers, C_GameRules.GetActiveGameMode
    local oldCalendar, oldServerTime = C_DateAndTime, GetServerTime
    local map, x, mode = 90001, 0.35, 123
    local epoch, dailyBoundary, weekStart, nextWeek = 1800000000, 1800000060, 1799900000, 1800504800
    local dailyRounding = 0
    local first = { id = 900554, title = "Synthetic first hand-in", x = 0.45, frequency = 0, account = false,
        repeatable = false, complete = false }
    local second = { id = 900555, title = "Synthetic second hand-in", x = 0.62, frequency = 0, account = false,
        repeatable = false, complete = false }
    local known = { [first.id] = first, [second.id] = second }
    local active = {}
    Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2, ResetByScheduler = 3 }
    GetServerTime = function() return epoch end
    C_DateAndTime = {
        GetSecondsUntilDailyReset = function() return dailyBoundary and dailyBoundary - epoch + dailyRounding end,
        GetWeeklyResetStartTime = function() return weekStart end,
        GetSecondsUntilWeeklyReset = function() return nextWeek and nextWeek - epoch end,
    }
    C_Map.GetBestMapForUnit = function() return map end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return x, 0.5 end } end
    GetBindLocation = function() return "Synthetic finish inn" end
    GetNumGroupMembers = function() return 0 end
    C_GameRules.GetActiveGameMode = function() return mode end
    C_QuestLog = setmetatable({}, { __index = questLog })
    C_QuestLog.GetNumQuestLogEntries = function() return #quests, #quests end
    C_QuestLog.GetInfo = function(index)
        local quest = quests[index]
        return { questID = quest.id, title = quest.title, isHeader = false, isHidden = false,
            isTask = false, suggestedGroup = 0, frequency = quest.frequency }
    end
    C_QuestLog.GetLogIndexForQuestID = function(id)
        for index, quest in ipairs(quests) do
            if quest.id == id then return index end
        end
    end
    C_QuestLog.IsOnQuest = function(id)
        if active[id] ~= nil then return active[id] end
        return questByID(id) ~= nil
    end
    C_QuestLog.IsQuestFlaggedCompleted = function(id) if known[id] then return known[id].complete end end
    C_QuestLog.IsQuestFlaggedCompletedOnAccount = function() return true end
    C_QuestLog.IsAccountQuest = function(id) if known[id] then return known[id].account end end
    C_QuestLog.IsRepeatableQuest = function(id) if known[id] then return known[id].repeatable end end
    C_QuestLog.IsEliteQuest = function() return false end
    C_QuestLog.IsFailed = function() return false end
    C_QuestLog.ReadyForTurnIn = function(id)
        local quest = questByID(id)
        return quest ~= nil and quest.ready ~= false
    end
    C_QuestLog.IsComplete = C_QuestLog.ReadyForTurnIn
    C_QuestLog.GetNextWaypoint = function(id) return map, known[id].x, 0.5 end
    C_QuestLog.GetQuestObjectives = function(id)
        local ready = C_QuestLog.ReadyForTurnIn(id)
        return {{ type = "monster", numFulfilled = ready and 1 or 0, numRequired = 1, finished = ready }}
    end
    C_QuestLog.GetRequiredMoney = function() return 0 end

    quests, WhatNowCharacter = { first, second }, nil
    local event = boot()
    SlashCmdList.WHATNOW("bind")
    SlashCmdList.WHATNOW("flightbudget 75")
    SlashCmdList.WHATNOW("finish bind next")
    local finish = assert(WhatNowCharacter.finish)
    assert(finish.first == WhatNowCharacter.accepted[first.id].key and finish.second == WhatNowCharacter.accepted[second.id].key)
    quests = { second }
    event("QUEST_REMOVED", first.id)
    event = boot()
    SlashCmdList.WHATNOW("bind")
    assert(not WhatNowCharacter.progress[finish.first] and WhatNowCharacter.current == finish.first)
    first.complete, active[first.id] = true, secret
    event("QUEST_LOG_UPDATE")
    assert(not WhatNowCharacter.progress[finish.first], "Restricted log membership cannot establish a hand-in")
    active[first.id] = true
    event("QUEST_LOG_UPDATE")
    assert(not WhatNowCharacter.progress[finish.first], "An active quest cannot have a recovered turn-in")
    active[first.id], mode = false, 124
    event("QUEST_LOG_UPDATE")
    assert(not WhatNowCharacter.progress[finish.first], "History from another mode cannot complete the hand-in")
    mode, first.account = 123, true
    event("QUEST_LOG_UPDATE")
    assert(not WhatNowCharacter.progress[finish.first])
    first.account, first.repeatable = false, true
    event("QUEST_LOG_UPDATE")
    assert(not WhatNowCharacter.progress[finish.first])
    first.repeatable, first.complete = false, secret
    event("QUEST_LOG_UPDATE")
    assert(not WhatNowCharacter.progress[finish.first])
    first.complete = true
    event("QUEST_LOG_UPDATE")
    local receipt = assert(WhatNowCharacter.progress[finish.first], "Current character history must advance the committed hand-in")
    assert(receipt.client and receipt.questFlag and receipt.cashAward == nil)
    assert(WhatNowCharacter.current == finish.second and not WhatNowCharacter.progress[finish.anchor] and not detailsShown())
    event("QUEST_TURNED_IN", first.id, 0, 77)
    event("QUEST_TURNED_IN", first.id, 0, 99)
    assert(receipt.client and not receipt.questFlag and receipt.cashAward == 77)
    print("PASS paired finish recovers the exact character hand-in after reload and keeps direct reward cash")

    x, quests, second.complete = second.x, {}, true
    event("QUEST_LOG_UPDATE")
    assert(WhatNowCharacter.progress[finish.second].questFlag and WhatNowCharacter.progress[finish.anchor].client)
    assert(not WhatNowCharacter.progress[finish.key] and WhatNowCharacter.flight.intent == finish.anchor)
    assert(WhatNowCharacter.flight.allowance == 75 and WhatNowCharacter.flight.spent == 0)
    x = 0.35
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Session complete" and WhatNowCharacter.progress[finish.key].client)
    print("PASS confirmation of both hand-ins preserves the ledger and still requires final arrival")

    for _, uncertain in ipairs({ { frequency = 0, complete = true }, { frequency = 0, complete = secret },
        { complete = false }, { frequency = 1, complete = false }, { frequency = 2, complete = false },
        { frequency = 3, complete = false }, { frequency = secret, complete = false } }) do
        first.frequency, first.complete, active[first.id] = uncertain.frequency, uncertain.complete, nil
        quests, WhatNowCharacter = { first }, nil
        event = boot()
        SlashCmdList.WHATNOW("finish here")
        finish = assert(WhatNowCharacter.finish)
        quests, first.complete = {}, true
        event("QUEST_LOG_UPDATE")
        assert(not WhatNowCharacter.progress[finish.anchor] and not WhatNowCharacter.progress[finish.key])
    end
    quests, WhatNowCharacter, first.frequency, first.complete = { first }, nil, 0, false
    event = boot()
    SlashCmdList.WHATNOW("finish here")
    finish = assert(WhatNowCharacter.finish)
    event("QUEST_REMOVED", first.id)
    event("QUEST_ACCEPTED", first.id)
    assert(WhatNowCharacter.accepted[first.id].key ~= finish.anchor)
    quests, first.complete = {}, true
    event("QUEST_LOG_UPDATE")
    assert(not WhatNowCharacter.progress[finish.anchor] and not WhatNowCharacter.progress[finish.key])

    quests, WhatNowCharacter, first.complete = { first }, nil, false
    event = boot()
    SlashCmdList.WHATNOW("finish here")
    finish = assert(WhatNowCharacter.finish)
    quests, first.complete = {}, true
    event("QUEST_LOG_UPDATE")
    assert(WhatNowCharacter.progress[finish.anchor].questFlag and hud() == "Session complete" and not detailsShown())
    print("PASS single finish recovery requires an ordinary, incomplete baseline and its original occurrence")

    local priorCash = cash
    cash, first.ready, first.complete, second.complete = 1000, false, false, false
    quests, WhatNowCharacter = { first }, nil
    event = boot()
    local previousKey = WhatNowCharacter.accepted[first.id].key
    assert(WhatNowCharacter.current == previousKey and WhatNowCharacter.flight.intent == previousKey)
    assert(WhatNowCharacter.flight.allowance == 100 and not WhatNowCharacter.finish)
    -- Start from a saved allowance with previously observed travel spending.
    WhatNowCharacter.flight.spent, WhatNowCharacter.flight.totalSpent = 30, 50
    quests, first.complete = { second }, secret
    event("QUEST_REMOVED", first.id)
    local currentKey = WhatNowCharacter.accepted[second.id].key
    assert(WhatNowCharacter.current == currentKey and not WhatNowCharacter.progress[previousKey])
    assert(WhatNowCharacter.flight.intent == previousKey and WhatNowCharacter.flight.spent == 30)
    first.complete, mode, cash = true, 124, 760
    event = boot()
    assert(not WhatNowCharacter.progress[previousKey] and WhatNowCharacter.flight.allowance == 100)
    mode = 123
    event("QUEST_LOG_UPDATE")
    receipt = assert(WhatNowCharacter.progress[previousKey], "Auto must recover the original hand-in from current history")
    assert(receipt.client and receipt.questFlag and receipt.cashAward == nil and not WhatNowCharacter.finish)
    assert(WhatNowCharacter.current == currentKey and not detailsShown())
    assert(WhatNowCharacter.flight.intent == currentKey and WhatNowCharacter.flight.allowance == 76
        and WhatNowCharacter.flight.spent == 0 and WhatNowCharacter.flight.totalSpent == 50)
    event("QUEST_TURNED_IN", first.id, 0, 59)
    event("QUEST_TURNED_IN", first.id, 0, 88)
    assert(receipt.client and not receipt.questFlag and receipt.cashAward == 59)
    print("PASS default Auto recovers the old fare intent across reload after another quest becomes current")

    quests, WhatNowCharacter, first.complete = { first }, nil, false
    event = boot()
    previousKey = WhatNowCharacter.accepted[first.id].key
    quests = {}
    event("QUEST_REMOVED", first.id)
    quests = { first }
    event("QUEST_ACCEPTED", first.id)
    currentKey = WhatNowCharacter.accepted[first.id].key
    assert(previousKey ~= currentKey)
    quests, first.complete, first.account = {}, true, true
    event("QUEST_LOG_UPDATE")
    assert(not WhatNowCharacter.progress[previousKey] and not WhatNowCharacter.progress[currentKey])
    first.account = false
    event("QUEST_LOG_UPDATE")
    assert(not WhatNowCharacter.progress[previousKey] and WhatNowCharacter.progress[currentKey].questFlag)
    assert(WhatNowCharacter.flight.intent == previousKey)
    print("PASS Auto history cannot renew an abandoned occurrence from later character history")

    do
        local clock, timerAPI = GetTime, C_Timer
        local uptime, wake = 100, nil
        GetTime = function() return uptime end
        C_Timer = { NewTimer = function(delay, callback)
            local timer = { at = uptime + delay, callback = callback }
            function timer:Cancel() self.cancelled = true end
            wake = timer
            return timer
        end }
        cash, x, first.frequency, first.ready = 1000, first.x, 1, true
        quests, WhatNowCharacter = { first }, nil
        event = boot()
        local oldDaily = WhatNowCharacter.accepted[first.id]
        assert(hud() == "Turn in quest" and oldDaily.calendar.kind == "daily" and wake.at == 163)
        assert(not detailsShown())
        WhatNowCharacter.flight.spent, WhatNowCharacter.flight.totalSpent = 21, 41

        epoch, uptime, dailyRounding = epoch + 1, uptime + 1, 1
        event("QUEST_LOG_UPDATE")
        assert(WhatNowCharacter.accepted[first.id] == oldDaily and hud() == "Turn in quest")
        epoch, uptime, dailyRounding = dailyBoundary - 1, 159, 0
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check quest reset" and wake.at == 163)
        event("QUEST_TURNED_IN", first.id, 0, 70)
        assert(not WhatNowCharacter.progress[oldDaily.key] and WhatNowCharacter.flight.intent == oldDaily.key)

        epoch, uptime = dailyBoundary + 3, wake.at
        dailyBoundary = epoch + 82800
        wake.callback()
        local newDaily = WhatNowCharacter.accepted[first.id]
        assert(newDaily.key ~= oldDaily.key and newDaily.calendar.boundary == dailyBoundary and hud() == "Turn in quest")
        assert(WhatNowCharacter.flight.intent == oldDaily.key and WhatNowCharacter.flight.totalSpent == 41)
        quests = {}
        event("QUEST_TURNED_IN", first.id, 0, 80)
        event("QUEST_TURNED_IN", first.id, 0, 90)
        assert(WhatNowCharacter.progress[newDaily.key].cashAward == 80 and not WhatNowCharacter.progress[oldDaily.key])

        quests = { first }
        event("QUEST_ACCEPTED", first.id)
        assert(WhatNowCharacter.accepted[first.id] == newDaily and hud() ~= "Turn in quest")
        epoch, dailyBoundary = dailyBoundary + 10, dailyBoundary + 90000
        event = boot()
        assert(WhatNowCharacter.accepted[first.id].key ~= newDaily.key and hud() == "Turn in quest")
        assert(WhatNowCharacter.progress[newDaily.key].cashAward == 80 and not detailsShown())
        print("PASS current daily reset evidence handles rounding, boundary rechecks, changed interval and reload")

        GetTime, C_Timer = clock, timerAPI
    end

    do
        epoch, weekStart, nextWeek = 1800100000, 1800099900, 1800704700
        first.frequency, second.frequency, first.ready, second.ready = 2, nil, true, true
        cash, x, quests, WhatNowCharacter = 1000, first.x, { first }, nil
        event = boot()
        local firstWeek = WhatNowCharacter.accepted[first.id]
        assert(firstWeek.weeklyWindow == weekStart and firstWeek.calendar.kind == "weekly" and hud() == "Turn in quest")
        WhatNowCharacter.flight.spent, WhatNowCharacter.flight.totalSpent = 17, 22
        quests = {}
        event("QUEST_TURNED_IN", first.id, 0, 32)
        assert(WhatNowCharacter.progress[firstWeek.key].cashAward == 32)

        quests = { first }
        event("QUEST_ACCEPTED", first.id)
        assert(WhatNowCharacter.accepted[first.id].key == firstWeek.key and hud() ~= "Turn in quest")
        mode = 124
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check quest reset" and WhatNowCharacter.accepted[first.id].key == firstWeek.key)
        mode, cash = 123, 800
        weekStart, epoch, nextWeek = nextWeek, nextWeek + 50, nextWeek + 604800
        event = boot()
        local secondWeek = WhatNowCharacter.accepted[first.id]
        assert(secondWeek.key ~= firstWeek.key and secondWeek.calendar.kind == "weekly" and hud() == "Turn in quest")
        assert(WhatNowCharacter.flight.intent == secondWeek.key and WhatNowCharacter.flight.totalSpent == 22
            and WhatNowCharacter.flight.spent == 0 and WhatNowCharacter.flight.allowance == 80)

        local currentStart = weekStart
        weekStart, quests = secret, { first, second }
        event("QUEST_LOG_UPDATE")
        assert(WhatNowCharacter.current == WhatNowCharacter.accepted[second.id].key)
        event("QUEST_TURNED_IN", first.id, 0, 70)
        assert(not WhatNowCharacter.progress[secondWeek.key])
        weekStart, quests = currentStart, {}
        event("QUEST_TURNED_IN", first.id, 0, 72)
        assert(WhatNowCharacter.progress[firstWeek.key].cashAward == 32
            and WhatNowCharacter.progress[secondWeek.key].cashAward == 72)
        print("PASS current weekly window separates generic quests and retains observed lifetime spending")

        first.frequency, first.complete, quests = 0, false, { first }
        event("QUEST_ACCEPTED", first.id)
        local ordinary = WhatNowCharacter.accepted[first.id]
        assert(ordinary.key ~= secondWeek.key and ordinary.calendar == nil and hud() == "Turn in quest")
        quests = {}
        event("QUEST_TURNED_IN", first.id, 0, 12)
        assert(WhatNowCharacter.progress[ordinary.key].cashAward == 12
            and WhatNowCharacter.progress[secondWeek.key].cashAward == 72)

        first.frequency, quests = 2, { first }
        event = boot()
        assert(WhatNowCharacter.accepted[first.id].key == ordinary.key and not ordinary.calendar
            and hud() == "Check quest reset")
        event("QUEST_ACCEPTED", first.id)
        assert(WhatNowCharacter.accepted[first.id].key ~= ordinary.key and hud() == "Turn in quest")
        print("PASS a fresh acceptance can establish a changed calendar while older unscoped rewards remain intact")
    end

    do
        local clock, timerAPI, itemName, objectives = GetTime, C_Timer, C_Item.GetItemNameByID, C_QuestLog.GetQuestObjectives
        local level = UnitLevel
        UnitLevel = function() return 60 end
        local uptime, wake = 400, nil
        GetTime = function() return uptime end
        C_Timer = { NewTimer = function(delay, callback)
            wake = { at = uptime + delay, callback = callback, Cancel = function(self) self.cancelled = true end }
            return wake
        end }
        local definition = app.Pack.weeklyDungeons.quests[1]
        local weekly = { id = definition.id, title = "Synthetic dungeon weekly", frequency = 2, x = first.x, ready = false }
        known[weekly.id] = weekly
        C_Item.GetItemNameByID = function(id) return "Synthetic requirement " .. id end
        C_QuestLog.GetQuestObjectives = function(id)
            if id ~= weekly.id then return objectives(id) end
            local rows = {}
            for _, target in ipairs(definition.targets) do
                rows[#rows + 1] = { type = "item", text = C_Item.GetItemNameByID(target.item) .. ": 0/1",
                    numFulfilled = 0, numRequired = 1, finished = false }
            end
            return rows
        end
        local function detailContains(phrase)
            for _, object in ipairs(frames) do
                if object.kind == "FontString" and object.text and object.text:find(phrase, 1, true) then return true end
            end
        end

        epoch, map, x = 1800900000, app.Pack.weeklyDungeons.handInMap, first.x
        weekStart, nextWeek, dailyBoundary = epoch - 604000, epoch + 20, epoch + 45
        first.frequency, second.frequency, second.x = 1, 0, first.x
        quests, WhatNowCharacter = { weekly }, nil
        event = boot()
        assert(hud() == "Prepare dungeon" and not WhatNowCharacter.prefs.goal and not detailsShown(),
            "Expected open-ended Auto dungeon preparation, got " .. hud())
        local weeklyKey = WhatNowCharacter.current
        WhatNowCharacter.flight.spent, WhatNowCharacter.flight.totalSpent = 17, 27
        SlashCmdList.WHATNOW("session 1")
        assert(hud() == "Check dungeon time" and WhatNowCharacter.current == weeklyKey)
        quests = { weekly, first, second }
        event("QUEST_LOG_UPDATE")
        local dailyKey = WhatNowCharacter.accepted[first.id].key
        assert(hud() == "Turn in quest" and WhatNowCharacter.current == dailyKey and not detailsShown())
        SlashCmdList.WHATNOW("details")
        assert(detailContains("daily window resets in 45 sec") and detailContains("1 min remaining"))
        SlashCmdList.WHATNOW("details")

        weekly.ready = true
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Turn in quest" and WhatNowCharacter.current == weeklyKey)
        SlashCmdList.WHATNOW("details")
        assert(detailContains("weekly window resets in 20 sec"))
        SlashCmdList.WHATNOW("details")
        local nextReset = nextWeek
        nextWeek = nil
        event("QUEST_LOG_UPDATE")
        assert(WhatNowCharacter.current == dailyKey, "An unknown weekly deadline cannot displace a confirmed one")
        SlashCmdList.WHATNOW("pin")
        nextWeek = nextReset
        event("QUEST_LOG_UPDATE")
        assert(WhatNowCharacter.current == dailyKey, "A ready pinned hand-in remains the player's choice")
        SlashCmdList.WHATNOW("later")
        assert(WhatNowCharacter.current == weeklyKey and WhatNowCharacter.later[dailyKey])
        quests = { first, second }
        event("QUEST_TURNED_IN", weekly.id, 0, 22)
        assert(WhatNowCharacter.progress[weeklyKey].cashAward == 22 and not WhatNowCharacter.progress[dailyKey])
        assert(WhatNowCharacter.flight.totalSpent == 27 and not detailsShown())

        epoch, uptime = epoch + 29, uptime + 29
        event = boot()
        assert(wake.at == 448 and hud() == "Turn in quest")
        SlashCmdList.WHATNOW("details")
        assert(detailContains("31 sec remaining"))
        epoch = epoch - 1
        event("QUEST_LOG_UPDATE")
        assert(detailContains("remaining play time is unavailable") and not detailContains("31 sec remaining"))
        epoch = epoch + 1
        event("QUEST_LOG_UPDATE")
        epoch, uptime = epoch + 19, wake.at
        dailyBoundary = dailyBoundary + 86400
        wake.callback()
        assert(wake.at == 460 and hud() == "Turn in quest" and detailContains("12 sec remaining"),
            "Refreshing on the day boundary must retain the original play window")
        epoch, uptime = epoch + 12, wake.at
        wake.callback()
        assert(hud() == "Session time elapsed" and not WhatNowCharacter.progress[WhatNowCharacter.accepted[second.id].key])
        SlashCmdList.WHATNOW("details")
        SlashCmdList.WHATNOW("session 1")
        assert(hud() == "Turn in quest" and wake.at == uptime + 60 and WhatNowCharacter.later[dailyKey])
        local endedWindow = wake
        SlashCmdList.WHATNOW("session auto")
        assert(not WhatNowCharacter.playWindow and endedWindow.cancelled and wake.at > endedWindow.at
            and WhatNowCharacter.flight.totalSpent == 27)
        print("PASS Auto play windows prefer eligible nearby resets, preserve choices and expire through reload")

        GetTime, C_Timer, C_Item.GetItemNameByID, C_QuestLog.GetQuestObjectives = clock, timerAPI, itemName, objectives
        UnitLevel = level
    end

    do
        local originMap, handInMap = 94001, 94002
        local clock, timer, faction, waypoint = GetTime, C_Timer, UnitFactionGroup, C_QuestLog.GetNextWaypoint
        local savedItem, savedTaxi, savedMapID, savedPrice = C_Item, C_TaxiMap, GetTaxiMapID, TaxiNodeCost
        local uiTypes, states = Enum.UIMapType, Enum.FlightPathState
        local worldSize, atPosition = C_Map.GetMapWorldSize, C_Map.GetMapInfoAtPosition
        local uptime, wake, hearthReady, fare = 420, nil, true, 48
        local landingX, extraOffer = first.x, false
        local source, landing = 940020, 940021
        local town = { map = handInMap, x = first.x, y = 0.5, width = 1000, height = 1000 }
        local weekly = { id = 900559, title = "Synthetic remote weekly", x = first.x, frequency = 2,
            account = false, repeatable = false, complete = false, ready = true }
        known[weekly.id] = weekly
        C_QuestLog.GetNextWaypoint = function(id)
            return id == second.id and originMap or handInMap, known[id].x, 0.5
        end
        C_Map.GetMapWorldSize = function() return 1000, 1000 end
        C_Map.GetMapInfoAtPosition = function() return { mapID = handInMap, mapType = 3 } end
        Enum.UIMapType, Enum.FlightPathState = { Zone = 3, Micro = 5 }, { Current = 0, Reachable = 1, Unreachable = 2 }
        C_TaxiMap = { GetAllTaxiNodes = function()
            local nodes = {
                { nodeID = source, name = "Synthetic origin", state = 0 },
                { nodeID = landing, name = "Synthetic weekly landing", state = 1, slotIndex = 2,
                    useSpecialIcon = false, isMapLayerTransition = false,
                    position = { GetXY = function() return landingX, 0.5 end } },
            }
            if extraOffer then
                nodes[3] = { nodeID = landing + 1, name = "Synthetic unmeasured landing", state = 1, slotIndex = 3,
                    useSpecialIcon = false, isMapLayerTransition = false,
                    position = { GetXY = function() return first.x, 0.5 end } }
            end
            return nodes
        end }
        GetTaxiMapID, TaxiNodeCost = function() return handInMap end, function(slot)
            if slot == 2 then return fare end
            if slot == 3 then return 30 end
        end
        C_Item = setmetatable({
            GetItemCount = function(id) return id == 6948 and 1 or 0 end,
            GetItemCooldown = function() return 0, 0, true end,
            IsUsableItem = function() return hearthReady end,
            GetItemSpell = function() return "Hearthstone", 8690 end,
        }, { __index = savedItem })
        UnitFactionGroup = function() return "Alliance" end
        GetTime = function() return uptime end
        C_Timer = { NewTimer = function(delay, callback)
            wake = { at = uptime + delay, run = callback, Cancel = function() end }
            return wake
        end }
        local function noteContains(phrase)
            for _, object in ipairs(frames) do
                if object.kind == "FontString" and object.text and object.text:find(phrase, 1, true) then return true end
            end
        end

        epoch, mode, map, x = 1801000000, 123, handInMap, first.x
        dailyBoundary = epoch + 140
        first.frequency, first.ready, first.complete = 1, true, false
        second.frequency, second.ready, second.complete = 0, true, false
        cash, quests, WhatNowCharacter = 1000, {first}, nil
        event = boot()
        SlashCmdList.WHATNOW("bind")
        local saved = WhatNowCharacter
        local dailyKey = saved.accepted[first.id].key
        saved.flight.spent, saved.flight.totalSpent = 20, 35
        local ledger, allowance = saved.flight, saved.flight.allowance
        local function hearthSample(seconds, ago)
            return { origin = originMap, spell = 8690, bind = "Synthetic finish inn", point = town,
                seconds = seconds, observedAt = epoch - ago, build = 71346, faction = "Alliance", mode = mode }
        end
        saved.hearthSamples = { hearthSample(81, 100) }
        map, x, quests = originMap, second.x, {first, second}
        event("ZONE_CHANGED_NEW_AREA")
        SlashCmdList.WHATNOW("session 4")
        local ordinaryKey = saved.accepted[second.id].key
        assert(hud() == "Turn in quest" and saved.current == ordinaryKey, "One journey cannot prove a timed route")
        saved.hearthSamples[2] = hearthSample(90, 55)
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Use Hearthstone" and saved.current == dailyKey and not detailsShown(),
            "A measured daily hand-in with a nearer reset should receive priority")
        SlashCmdList.WHATNOW("details")
        assert(noteContains("This daily hand-in is ready") and noteContains("reset is in 2 min 20 sec"))
        SlashCmdList.WHATNOW("details")
        SlashCmdList.WHATNOW("hearth save")
        assert(hud() == "Turn in quest", "A saved Hearthstone cannot qualify the remote hand-in")
        SlashCmdList.WHATNOW("hearth auto")
        assert(hud() == "Use Hearthstone")
        assert(wake.at == uptime + 50, "Recheck at the first instant when the journey reaches the reset")
        epoch, uptime = epoch + 50, wake.at
        wake.run()
        assert(hud() == "Turn in quest" and saved.current == ordinaryKey, "A landing at the reset is too late")
        quests = {first}
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check route", "The only ready quest must still honor its earlier reset")

        hearthReady, quests = false, { weekly, second }
        nextWeek = epoch + 155
        weekStart = nextWeek - 604800
        local function flightSample(seconds, ago)
            return { origin = source, landing = landing, fare = fare, seconds = seconds,
                observedAt = epoch - ago, build = 71346, mode = mode, faction = "Alliance" }
        end
        saved.flightSamples = { flightSample(68, 110), flightSample(75, 55) }
        event("QUEST_LOG_UPDATE")
        local weeklyKey = saved.accepted[weekly.id].key
        assert(hud() == "Turn in quest" and saved.current == ordinaryKey, "A historical taxi price is not a current offer")
        event("TAXIMAP_OPENED")
        assert(hud() == "Take flight" and saved.current == weeklyKey and saved.flight.reservation.fare == 48)
        assert(saved.flight == ledger and ledger.intent == dailyKey and ledger.spent == 20 and ledger.allowance == allowance)
        landingX, extraOffer = town.x - 0.015, true
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Take flight" and ledger.reservation.id == landing,
            "A nearer unmeasured landing cannot displace a measured route that fits")
        landingX, extraOffer = town.x, false
        source = source + 2
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Turn in quest" and not ledger.reservation, "A different live departure cannot reuse the timing")
        source = source - 2
        fare = allowance - ledger.spent + 1
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Turn in quest" and not ledger.reservation, "An unaffordable route releases the foreseen fare")
        fare, landingX = 48, town.x + 0.075
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Turn in quest", "A farther landing leaves the onward approach unmeasured")
        landingX = town.x
        SlashCmdList.WHATNOW("session 1")
        assert(hud() == "Turn in quest" and not ledger.reservation, "The shorter play window also limits the journey")
        SlashCmdList.WHATNOW("session 4")
        assert(hud() == "Take flight")
        local reset = nextWeek
        nextWeek = nil
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Turn in quest", "An unreadable reset cannot qualify for the timed priority")
        nextWeek = reset
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Take flight" and not saved.progress[weeklyKey])
        map, x = handInMap, town.x
        event("TAXIMAP_CLOSED")
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Turn in quest" and not saved.progress[weeklyKey])
        quests = {second}
        event("QUEST_TURNED_IN", weekly.id, 0, 32)
        assert(saved.progress[weeklyKey].cashAward == 32 and not saved.progress[ordinaryKey] and ledger.totalSpent == 35)

        local selected = { id = 900561, title = "Synthetic timed one-time hand-in", frequency = 0, x = town.x,
            account = false, repeatable = false, complete = false, ready = true }
        known[selected.id] = selected
        C_QuestLog.GetNextWaypoint = function(id)
            return id == second.id and 94003 or handInMap, known[id].x, 0.5
        end
        local coinRequired = C_QuestLog.GetRequiredMoney
        C_QuestLog.GetRequiredMoney = function(id) return id == selected.id and 600 or 0 end
        map, x, quests, WhatNowCharacter = handInMap, town.x, {second}, nil
        event = boot()
        SlashCmdList.WHATNOW("goal quests")
        SlashCmdList.WHATNOW("bind")
        local held = WhatNowCharacter
        local heldKey = held.accepted[second.id].key
        local heldFare = held.flight
        heldFare.spent, heldFare.totalSpent = 20, 35
        map, x, quests = originMap, 0.35, {second, selected}
        event("ZONE_CHANGED_NEW_AREA")
        SlashCmdList.WHATNOW("reserve 100")
        SlashCmdList.WHATNOW("session 4")
        held.flightSamples = { flightSample(68, 110) }
        event("TAXIMAP_OPENED")
        assert(hud() == "Check route" and held.current == heldKey and not heldFare.reservation)
        held.flightSamples[2] = flightSample(75, 55)
        event("TAXI_NODE_STATUS_CHANGED")
        local selectedKey = held.accepted[selected.id].key
        assert(hud() == "Take flight" and held.current == selectedKey and heldFare.reservation.fare == 48,
            "A verified one-time hand-in that fits should displace an unresolved route in the chosen quest focus")
        assert(held.flight == heldFare and heldFare.spent == 20 and not held.progress[selectedKey])
        SlashCmdList.WHATNOW("details")
        assert(noteContains("Your measured travel to a nearby landing fits") and noteContains("Allow time to turn it in."))
        SlashCmdList.WHATNOW("details")
        cash = 740
        event("PLAYER_MONEY")
        assert(hud() ~= "Take flight" and not heldFare.reservation,
            "The plan must leave coin for the hand-in and the explicit reserve before the fare")
        hearthReady = true
        held.hearthSamples = { hearthSample(70, 105), hearthSample(72, 50) }
        event("BAG_UPDATE_COOLDOWN")
        assert(hud() == "Use Hearthstone" and held.current == selectedKey and not heldFare.reservation)
        nextWeek, weekStart, quests = epoch + 130, epoch + 130 - 604800, {second, selected, weekly}
        event("QUEST_LOG_UPDATE")
        local timedWeekly = held.accepted[weekly.id].key
        assert(held.current == timedWeekly and hud() == "Use Hearthstone",
            "A verified recurring deadline can outrank the measured one-time stop within the chosen focus")
        SlashCmdList.WHATNOW("pin")
        SlashCmdList.WHATNOW("session 1")
        assert(held.current == timedWeekly and held.pinned == timedWeekly and hud() == "Check route",
            "A short window preserves the explicit pin and withholds travel that will not fit")
        SlashCmdList.WHATNOW("session 4")
        assert(hud() == "Use Hearthstone")
        SlashCmdList.WHATNOW("session auto")
        assert(hud() == "Use Hearthstone", "The known reset still bounds the pinned route in an open-ended session")
        local scheduled = wake
        local delta = nextWeek - epoch - 72
        epoch, uptime = epoch + delta, uptime + delta
        if scheduled and scheduled.at == uptime then scheduled.run() else event("QUEST_LOG_UPDATE") end
        assert(held.pinned == timedWeekly and hud() == "Check route" and not heldFare.reservation,
            "Pinning a ready hand-in cannot keep a departure that reaches the reset")
        assert(scheduled and scheduled.at == uptime and held.flight == heldFare and heldFare.spent == 20
            and not held.progress[timedWeekly], "The pinned route needs its own earlier deadline recheck without changing progress or spending")
        SlashCmdList.WHATNOW("details")
        assert(noteContains("weekly window resets in 1 min 12 sec"))
        SlashCmdList.WHATNOW("details")
        C_QuestLog.GetRequiredMoney = coinRequired
        print("PASS timed hand-ins within the chosen goal protect coin and usable transport evidence")

        GetTime, C_Timer, UnitFactionGroup, C_QuestLog.GetNextWaypoint = clock, timer, faction, waypoint
        C_Item, C_TaxiMap, GetTaxiMapID, TaxiNodeCost = savedItem, savedTaxi, savedMapID, savedPrice
        C_Map.GetMapWorldSize, C_Map.GetMapInfoAtPosition = worldSize, atPosition
        Enum.UIMapType, Enum.FlightPathState = uiTypes, states
        print("PASS measured taxi and Hearthstone travel prioritize ready recurring hand-ins within both limits")
    end

    do
        local originalWaypoint = C_QuestLog.GetNextWaypoint
        local localDaily = { id = 900562, title = "Synthetic nearby daily objective", frequency = 1, x = 0.53,
            account = false, repeatable = false, complete = false, ready = false }
        known[localDaily.id] = localDaily
        first.frequency, first.ready = 0, false
        map, x, epoch = 90001, localDaily.x, 1802000000
        dailyBoundary = epoch + 75
        C_QuestLog.GetNextWaypoint = function(id)
            if id == localDaily.id then return map, localDaily.x, 0.5 end
        end
        quests, WhatNowCharacter = {first}, nil
        event = boot()
        local saved = WhatNowCharacter
        local activeKey = saved.current
        local budget = saved.flight
        SlashCmdList.WHATNOW("session 2")
        quests[2] = localDaily
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Do quest objectives" and saved.current == activeKey and not detailsShown(),
            "A verified daily objective within arrival range supplies a timed local step")
        SlashCmdList.WHATNOW("content pvp")
        assert(hud() ~= "Do quest objectives" and saved.current == activeKey)
        SlashCmdList.WHATNOW("content both")
        assert(hud() == "Do quest objectives")
        dailyBoundary = nil
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check quest log" and saved.flight == budget and not saved.progress[activeKey],
            "A restricted reset leaves the original check available")
        C_QuestLog.GetNextWaypoint = originalWaypoint
        print("PASS timed local daily objective requires current recurrence, range and content scope")
    end

    cash = priorCash
    C_QuestLog, Enum.QuestFrequency = questLog, frequencies
    C_DateAndTime, GetServerTime = oldCalendar, oldServerTime
    C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition = getMap, getPosition
    GetBindLocation, GetNumGroupMembers, C_GameRules.GetActiveGameMode = getBind, getGroup, getMode
end

do
    local getMap, getPosition, getMapInfo = C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition, C_Map.GetMapInfo
    local getFaction, inInstance, getUnitBind = UnitFactionGroup, IsInInstance, GetBindLocation
    local getItemCount, getCooldown, isUsable = C_Item.GetItemCount, C_Item.GetItemCooldown, C_Item.IsUsableItem
    local taxiMap, timer = C_TaxiMap, C_Timer
    local side, map, x, instanced, hearthReady = "Alliance", 1413, 0.4, false, false
    local y, readable = 0.5, true
    local zones = {
        [1411] = "Durotar", [1413] = "The Barrens", [1420] = "Tirisfal Glades",
        [1434] = "Stranglethorn Vale", [1437] = "Wetlands", [1445] = "Dustwallow Marsh",
    }
    C_Timer, C_TaxiMap = nil, nil
    C_Map.GetBestMapForUnit = function() return map end
    C_Map.GetPlayerMapPosition = function()
        if readable then return { GetXY = function() return x, y end } end
        return secret
    end
    C_Map.GetMapInfo = function(id) return { name = zones[id] or "Synthetic off-course map" } end
    UnitFactionGroup = function() return side end
    IsInInstance = function() return instanced end
    GetBindLocation = function() return "Synthetic bind" end
    C_Item.GetItemCount = function(id) return id == 6948 and 1 or 0 end
    C_Item.GetItemCooldown = function() return 0, 0, true end
    C_Item.IsUsableItem = function() return hearthReady end
    local function destination()
        local phrase = hud()
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.parent and object.parent.name == "WhatNowGuidance"
                and object.text and object.text ~= "" and object.text ~= phrase then return object.text end
        end
    end
    local function detailsHave(phrase)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.parent and object.parent:IsShown()
                and object.text and object.text:find(phrase, 1, true) then return true end
        end
    end
    local function prepare(fromMap, toMap, faction)
        side, map = faction, fromMap
        quests = {{ id = 900107, title = "Synthetic crossing task", map = toMap, x = 0.4, ready = false }}
        WhatNowCharacter = nil
        event = boot()
        return WhatNowCharacter.current
    end
    for _, leg in ipairs({
        {1413, 1434, "Alliance", "Check boat", "Ratchet docks", "Booty Bay docks", 0.638, 0.388},
        {1434, 1413, "Horde", "Check boat", "Booty Bay docks", "Ratchet docks", 0.257, 0.731},
        {1437, 1445, "Alliance", "Check boat", "Menethil Harbor", "Theramore docks", 0.047, 0.638},
        {1445, 1437, "Alliance", "Check boat", "Theramore docks", "Menethil Harbor", 0.717, 0.567},
        {1411, 1420, "Horde", "Check zeppelin", "Durotar zeppelin tower", "Tirisfal zeppelin tower", 0.510, 0.139},
        {1420, 1411, "Horde", "Check zeppelin", "Tirisfal zeppelin tower", "Durotar zeppelin tower", 0.606, 0.589},
    }) do
        local fromMap, toMap, faction, cue, fromStop, toStop, dockX, dockY = unpack(leg)
        x, y = dockX - 0.04, dockY
        local key = prepare(fromMap, toMap, faction)
        assert(hud() == cue and destination() == "E  " .. fromStop and not detailsShown(),
            "A readable same-zone position should point toward the boarding area")
        SlashCmdList.WHATNOW("")
        assert(detailsHave(toStop) and detailsHave("Boarding availability, wait and travel time are unknown"))
        assert(detailsHave("straight-line bearing"))
        SlashCmdList.WHATNOW("")
        x = dockX - 0.01
        event("PLAYER_STOPPED_MOVING")
        assert(hud() == cue and destination() == fromStop)
        assert(WhatNowCharacter.current == key and not WhatNowCharacter.progress[key])
        assert(not WhatNowCharacter.flight.reservation and WhatNowCharacter.flight.totalSpent == 0)
    end
    x, y = 0.4, 0.5
    prepare(1413, 1434, "Horde")
    assert(hud() == "Check boat")
    prepare(1434, 1413, "Alliance")
    assert(hud() == "Check boat")
    side = secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check route")
    prepare(1437, 1445, "Horde")
    assert(hud() == "Check route")
    prepare(1411, 1420, "Alliance")
    assert(hud() == "Check route")
    prepare(1413, 1420, "Horde")
    assert(hud() == "Check route", "Separate lines cannot create an inferred leg")
    instanced = true
    prepare(1413, 1434, "Alliance")
    assert(hud() == "Check route")
    instanced = false
    print("PASS six mainland boarding bearings, nearby names, both-faction boat access and wrong-scope withholding")

    do
        local ticker
        C_Timer = { NewTicker = function(_, sample)
            ticker = { sample = sample, Cancel = function(self) self.cancelled = true end }
            return ticker
        end }
        x, y = 0.5, 0.388
        local key = prepare(1413, 1434, "Horde")
        assert(hud() == "Check boat" and destination() == "E  Ratchet docks")
        event("PLAYER_STARTED_MOVING")
        x = 0.75
        ticker.sample()
        assert(hud() == "Check boat" and destination() == "W  Ratchet docks")
        readable = false
        ticker.sample()
        assert(hud() == "Check boat" and destination() == "Ratchet docks" and ticker.cancelled)
        assert(WhatNowCharacter.current == key and not WhatNowCharacter.progress[key])
        readable, x, y, C_Timer = true, 0.4, 0.5, nil
    end
    print("PASS boarding bearing follows movement and falls back to the named stop without progress")

    local key = prepare(1413, 1434, "Alliance")
    local saved = WhatNowCharacter
    assert(saved.flight and saved.flight.intent == key)
    local observed = app.Forever.capture(90, saved.prefs, {})
    observed.taxi = { origin = 903, nodes = {{ id = 905, slot = 3, name = "Synthetic available flight",
        point = observed.quests[1].location.point, state = "reachable", fare = 10 }} }
    local planned = app.Planner.plan(saved, observed, app.Quests.candidates(saved, observed))
    app.Routes.guidance(saved, planned, observed)
    assert(planned.current.label == "Take flight" and saved.flight.reservation.fare == 10)
    saved.flight.spent, saved.flight.totalSpent = 9, 12
    map = 1434
    event("ZONE_CHANGED_NEW_AREA")
    SlashCmdList.WHATNOW("bind")
    hearthReady, map = true, 1413
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Use Hearthstone")
    SlashCmdList.WHATNOW("hearth save")
    assert(hud() == "Check boat")
    SlashCmdList.WHATNOW("session 10")
    assert(hud() == "Check boat" and WhatNowCharacter.flight.totalSpent == 12)
    onTaxi = true
    event("PLAYER_CONTROL_LOST")
    assert(hud() == "In transit" and not WhatNowCharacter.progress[key])
    onTaxi, map = false, 90001
    event("PLAYER_CONTROL_GAINED")
    assert(hud() == "Check route" and not WhatNowCharacter.progress[key])
    map = 1413
    event = boot()
    assert(hud() == "Check boat" and WhatNowCharacter.current == key and WhatNowCharacter.flight.totalSpent == 12)
    map, x = 1434, 0.25
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Go to destination" and not WhatNowCharacter.progress[key])
    x = 0.4
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Do quest objectives" and not WhatNowCharacter.progress[key])
    quests[1].ready = true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[key])
    quests = {}
    event("QUEST_TURNED_IN", 900107, 0, 0)
    assert(WhatNowCharacter.progress[key].client and WhatNowCharacter.flight.totalSpent == 12)
    print("PASS crossing fallback with ready return, time limit, wrong arrival, resume and separate quest receipt")

    do
        local taxiAPI, mapID, nodeCost = C_TaxiMap, GetTaxiMapID, TaxiNodeCost
        local taxiCall, hookAPI, oldCash = TakeTaxiNode, hooksecurefunc, cash
        local mapAt, worldAt, pointAt = C_Map.GetMapInfoAtPosition, C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos
        local startMap, departure, arrival = 90021, 1437, 1445
        local terminalID, offerID, fare = 7, 7, 32
        local landingMap, undiscovered, special, direct, selected = nil, false, false, false, nil
        local displayedPort = "Synthetic Menethil flight master"
        local function taxiPosition()
            return { GetXY = function() return 0.55, 0.5 end }
        end
        GetTaxiMapID = function() return 90023 end
        TaxiNodeCost = function(slot)
            if slot == 3 then return fare end
            if slot == 4 then return 60 end
        end
        TakeTaxiNode = function(slot) selected(slot) end
        hooksecurefunc = function(name, callback)
            assert(name == "TakeTaxiNode")
            selected = callback
        end
        C_Map.GetMapInfoAtPosition = function(_, x)
            if direct and x == 0.6 then return { mapID = arrival, mapType = Enum.UIMapType.Zone } end
            if landingMap then return { mapID = landingMap, mapType = Enum.UIMapType.Zone } end
        end
        C_Map.GetWorldPosFromMapPos = function(_, point) return 1, point end
        C_Map.GetMapPosFromWorldPos = function(_, point, target) return target, point end
        C_TaxiMap = {
            GetAllTaxiNodes = function()
                local nodes = {
                    { nodeID = 700001, name = "Synthetic origin", state = 0 },
                    { nodeID = offerID, name = displayedPort, state = 1, slotIndex = 3,
                        position = taxiPosition(), useSpecialIcon = special, isMapLayerTransition = false },
                }
                if direct then
                    nodes[3] = { nodeID = 700003, name = "Synthetic direct flight", state = 1, slotIndex = 4,
                        position = { GetXY = function() return 0.6, 0.5 end },
                        useSpecialIcon = false, isMapLayerTransition = false }
                end
                return nodes
            end,
            GetTaxiNodesForMap = function(requested)
                if requested == departure then
                    return {{ nodeID = terminalID, name = displayedPort, faction = Enum.FlightPathFaction[side],
                        position = taxiPosition(), isUndiscovered = undiscovered }}
                end
            end,
        }
        x, cash, hearthReady = 0.4, 1000, false
        key = prepare(startMap, arrival, "Alliance")
        event("TAXIMAP_OPENED")
        assert(hud() == "Take flight" and destination() == displayedPort and not detailsShown())
        assert(WhatNowCharacter.flight.allowance == 100 and WhatNowCharacter.flight.reservation.id == terminalID)
        assert(WhatNowCharacter.flight.reservation.point.map == departure)
        SlashCmdList.WHATNOW("")
        assert(detailsHave("Menethil Harbor") and detailsHave("Theramore docks")
            and detailsHave("Boarding availability, wait and travel time are unknown"))
        SlashCmdList.WHATNOW("")
        direct = true
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Take flight" and WhatNowCharacter.flight.reservation.id == 700003)
        direct = false
        local function withhold()
            event("TAXI_NODE_STATUS_CHANGED")
            assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
        end
        offerID, landingMap = 700002, departure
        withhold()
        offerID, landingMap = terminalID, 1413
        withhold()
        landingMap, undiscovered = nil, true
        withhold()
        undiscovered, special = false, true
        withhold()
        special, fare = false, secret
        withhold()
        fare = 101
        withhold()
        fare, cash = 32, 20
        withhold()
        cash, side = 1000, "Horde"
        withhold()
        side = "Alliance"
        SlashCmdList.WHATNOW("session 20")
        withhold()
        SlashCmdList.WHATNOW("session auto")
        assert(hud() == "Take flight")
        event("TAXIMAP_CLOSED")
        assert(hud() == "Check route" and not WhatNowCharacter.flight.reservation)
        print("PASS crossing flights require a current exact faction terminal, landing frame, fare and an uncapped journey")

        local function depart()
            event("TAXIMAP_OPENED")
            assert(hud() == "Take flight")
            TakeTaxiNode(3)
            event("TAXIMAP_CLOSED")
            cash, onTaxi = cash - fare, true
            event("PLAYER_CONTROL_LOST")
            assert(hud() == "In transit" and not WhatNowCharacter.progress[key])
        end
        depart()
        map, onTaxi = 90009, false
        event("PLAYER_CONTROL_GAINED")
        assert(hud() == "Check route" and not WhatNowCharacter.flight.pending and not WhatNowCharacter.progress[key])
        assert(WhatNowCharacter.flight.lastArrival == "different or unreadable destination" and WhatNowCharacter.flight.spent == 32)
        map, fare = startMap, 30
        event("ZONE_CHANGED_NEW_AREA")
        depart()
        map, x, onTaxi = departure, 0.55, false
        event("PLAYER_CONTROL_GAINED")
        assert(hud() == "Check boat" and destination() == "W  Menethil Harbor")
        assert(WhatNowCharacter.flight.lastArrival == "expected destination"
            and WhatNowCharacter.flight.intent == key and WhatNowCharacter.flight.spent == 62)
        event = boot()
        assert(hud() == "Check boat" and WhatNowCharacter.flight.allowance == 100
            and WhatNowCharacter.flight.spent == 62 and not WhatNowCharacter.progress[key])
        map, x = arrival, 0.25
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Go to destination" and not WhatNowCharacter.progress[key])
        x, quests[1].ready = 0.4, true
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[key])
        quests = {}
        event("QUEST_TURNED_IN", 900107, 0, 0)
        assert(WhatNowCharacter.progress[key].client and WhatNowCharacter.flight.totalSpent == 62)
        print("PASS observed feeder payments and both arrivals preserve one goal and wait for the separate reward")

        fare, cash, x = 30, 1000, 0.4
        for _, route in ipairs({
            {1413, 1434, "Alliance", 80}, {1413, 1434, "Horde", 80}, {1434, 1413, "Alliance", 19},
            {1434, 1413, "Horde", 18}, {1445, 1437, "Alliance", 32},
        }) do
            local faction, node
            departure, arrival, faction, node = unpack(route)
            terminalID, offerID = node, node
            displayedPort = "Synthetic connecting flight master"
            prepare(startMap, arrival, faction)
            event("TAXIMAP_OPENED")
            assert(hud() == "Take flight" and WhatNowCharacter.flight.reservation.id == node)
        end
        departure, arrival, terminalID, offerID = 1434, 1413, 18, 19
        prepare(startMap, arrival, "Horde")
        event("TAXIMAP_OPENED")
        withhold()
        print("PASS supported ferry terminal IDs cover both factions with distinct Booty Bay flight nodes")

        C_TaxiMap, GetTaxiMapID, TaxiNodeCost = taxiAPI, mapID, nodeCost
        TakeTaxiNode, hooksecurefunc, cash = taxiCall, hookAPI, oldCash
        C_Map.GetMapInfoAtPosition, C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos = mapAt, worldAt, pointAt
    end

    local getTime = GetTime
    local clock, start, duration, reads = 100, 80, 35, 0
    local callbacks, created, cancelled = {}, 0, 0
    local function queue(delay, callback)
        local scheduled = { at = clock + delay, callback = callback }
        function scheduled:Cancel()
            self.cancelled = true
            cancelled = cancelled + 1
        end
        callbacks[#callbacks + 1] = scheduled
        return scheduled
    end
    local function advance(seconds)
        local stop = clock + seconds
        while true do
            local first
            for index, entry in ipairs(callbacks) do
                if entry.at <= stop and (not first or entry.at < callbacks[first].at) then first = index end
            end
            if not first then break end
            local entry = table.remove(callbacks, first)
            clock = entry.at
            if not entry.cancelled then entry.callback() end
        end
        clock = stop
    end
    GetTime = function() return clock end
    C_Item.GetItemCooldown = function()
        reads = reads + 1
        if start == secret then return secret, duration, true end
        if clock >= start + duration then return 0, 0, true end
        return start, duration, true
    end
    C_Timer = {
        After = queue,
        NewTimer = function(delay, callback)
            created = created + 1
            return queue(delay, callback)
        end,
    }
    do
        local groupCount = GetNumGroupMembers
        local group = 0
        GetNumGroupMembers = function() return group end
        hearthReady = true
        key = prepare(1411, 1420, "Horde")
        SlashCmdList.WHATNOW("bind")
        map = 90021
        event("ZONE_CHANGED_NEW_AREA")
        advance(0)
        assert(hud() == "Check route" and created == 1 and not WhatNowCharacter.progress[key])
        local earlierReads = reads
        advance(15)
        assert(hud() == "Use Hearthstone" and reads > earlierReads and not detailsShown())
        SlashCmdList.WHATNOW("")
        assert(detailsHave("Durotar zeppelin tower") and detailsHave("Tirisfal zeppelin tower"))
        SlashCmdList.WHATNOW("")
        SlashCmdList.WHATNOW("hearth save")
        assert(hud() == "Check route")
        SlashCmdList.WHATNOW("hearth auto")
        assert(hud() == "Use Hearthstone")
        group = 2
        event("GROUP_ROSTER_UPDATE")
        advance(0)
        assert(hud() == "Check route")
        group = 0
        SlashCmdList.WHATNOW("session 20")
        assert(hud() == "Check route")
        SlashCmdList.WHATNOW("session auto")
        assert(hud() == "Use Hearthstone")
        SlashCmdList.WHATNOW("finish bind")
        assert(hud() == "Check route", "The chosen finish reserves Hearthstone past the current goal")
        SlashCmdList.WHATNOW("finish auto")
        assert(hud() == "Use Hearthstone")
        map = 1411
        event("ZONE_CHANGED_NEW_AREA")
        advance(0)
        assert(hud() == "Check zeppelin" and not WhatNowCharacter.progress[key])
        assert(WhatNowCharacter.flight.spent == 0)
        print("PASS bind return to a crossing rechecks cooldown, respects solo and finish policy, and waits for observed arrival")

        GetNumGroupMembers = groupCount
        clock, start, duration, reads = 100, 80, 35, 0
        callbacks, created, cancelled = {}, 0, 0
    end
    hearthReady = true
    key = prepare(1434, 1434, "Alliance")
    SlashCmdList.WHATNOW("bind")
    map = 1413
    event("ZONE_CHANGED_NEW_AREA")
    advance(0)
    assert(hud() == "Check boat" and not detailsShown())
    local firstWakeCount = created
    SlashCmdList.WHATNOW("")
    local explained = detailsHave("Your Hearthstone is on cooldown")
    SlashCmdList.WHATNOW("")
    for _ = 1, 3 do
        event("BAG_UPDATE_COOLDOWN")
        advance(0)
    end
    local readsBefore = reads
    advance(15)
    assert(hud() == "Use Hearthstone" and reads > readsBefore,
        "A newly ready Hearthstone must recheck without an unrelated client event")
    assert(explained and firstWakeCount == 1 and created == 1, "Unchanged observations must share one wake-up")

    start, duration = clock, 10
    event("BAG_UPDATE_COOLDOWN")
    advance(0)
    assert(created == 2 and hud() == "Check boat")
    start = secret
    readsBefore = reads
    advance(10)
    assert(reads > readsBefore and hud() == "Check boat" and created == 2)

    start, duration, hearthReady = clock, 6, false
    event("BAG_UPDATE_COOLDOWN")
    advance(0)
    local priorWake = callbacks[1]
    duration = 12
    event("BAG_UPDATE_COOLDOWN")
    advance(0)
    assert(created == 4 and priorWake.cancelled and cancelled == 1)
    readsBefore = reads
    priorWake.callback()
    advance(6)
    assert(reads == readsBefore and hud() == "Check boat")
    advance(6)
    assert(reads > readsBefore and hud() == "Check boat", "A zero cooldown does not make an unusable item usable")

    start, duration, hearthReady = clock, 20, true
    event("BAG_UPDATE_COOLDOWN")
    advance(0)
    assert(created == 5)
    SlashCmdList.WHATNOW("hearth save")
    assert(cancelled == 2 and hud() == "Check boat")
    SlashCmdList.WHATNOW("session 10")
    SlashCmdList.WHATNOW("hearth auto")
    assert(created == 5)
    SlashCmdList.WHATNOW("session auto")
    assert(created == 6)
    SlashCmdList.WHATNOW("pause")
    assert(cancelled == 3 and hud() == "Paused")
    SlashCmdList.WHATNOW("pause")
    assert(created == 7)
    GetBindLocation = function() return "Changed synthetic bind" end
    event("ZONE_CHANGED_NEW_AREA")
    advance(0)
    assert(cancelled == 4 and hud() == "Check boat")
    GetBindLocation = function() return "Synthetic bind" end
    event("ZONE_CHANGED_NEW_AREA")
    advance(0)
    assert(created == 7 and hud() == "Check boat")
    map = 1434
    event("ZONE_CHANGED_NEW_AREA")
    advance(0)
    SlashCmdList.WHATNOW("bind")
    map = 1413
    event("ZONE_CHANGED_NEW_AREA")
    advance(0)
    assert(created == 8)
    quests[1].map = 1437
    event("QUEST_LOG_UPDATE")
    advance(0)
    assert(cancelled == 5 and hud() == "Check route")
    quests[1].map = 1434
    event("QUEST_LOG_UPDATE")
    advance(0)
    assert(created == 9 and hud() == "Check boat")
    event("PLAYER_LEAVING_WORLD")
    readsBefore = reads
    advance(20)
    assert(cancelled == 6 and reads == readsBefore and not WhatNowCharacter.progress[key])
    start, duration = clock, 5
    event("PLAYER_ENTERING_WORLD", false, false)
    SlashCmdList.WHATNOW("session 10")
    SlashCmdList.WHATNOW("finish bind")
    SlashCmdList.WHATNOW("finish now")
    local finishWake = created
    readsBefore = reads
    assert(hud() == "Check boat")
    advance(5)
    assert(created == finishWake and reads > readsBefore and hud() == "Check boat",
        "A capped finish rechecks readiness without assigning a duration to an unmeasured return")
    SlashCmdList.WHATNOW("finish auto")
    print("PASS automatic Hearthstone recheck, withheld readiness, rescheduled and cancelled cooldown watches")

    GetTime = getTime
    C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition, C_Map.GetMapInfo = getMap, getPosition, getMapInfo
    UnitFactionGroup, IsInInstance, GetBindLocation = getFaction, inInstance, getUnitBind
    C_Item.GetItemCount, C_Item.GetItemCooldown, C_Item.IsUsableItem = getItemCount, getCooldown, isUsable
    C_TaxiMap, C_Timer = taxiMap, timer
end

do
    local function link(id, title)
        return "|Hitem:" .. id .. ":0|h[" .. title .. "]|h"
    end
    local main = link(81101, "Synthetic sword")
    local off = link(81102, "Synthetic shield")
    local twoHand = link(81103, "Synthetic axe")
    local shield = link(81104, "Synthetic carried shield")
    local dagger = link(81105, "Synthetic off-hand dagger")
    local bow = link(81106, "Synthetic bow")
    local ranged = link(81107, "Synthetic ranged gear")
    local ring = link(81108, "Synthetic limited ring")
    local otherRing = link(81109, "Synthetic other limited ring")
    local plainRing = link(81110, "Synthetic plain ring")
    local standardStrength, intellect = "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_INTELLECT_SHORT"
    local itemData = {
        [main] = { "Synthetic sword", "INVTYPE_WEAPON", 2, 7, {[standardStrength] = 8} },
        [off] = { "Synthetic shield", "INVTYPE_SHIELD", 4, 6, {[standardStrength] = 4, [intellect] = 6} },
        [twoHand] = { "Synthetic axe", "INVTYPE_2HWEAPON", 2, 1, {[standardStrength] = 17, [intellect] = 8} },
        [shield] = { "Synthetic carried shield", "INVTYPE_SHIELD", 4, 6, {[standardStrength] = 6} },
        [dagger] = { "Synthetic off-hand dagger", "INVTYPE_WEAPONOFFHAND", 2, 15, {[standardStrength] = 9} },
        [bow] = { "Synthetic bow", "INVTYPE_RANGED", 2, 2, {[standardStrength] = 11} },
        [ranged] = { "Synthetic ranged gear", "INVTYPE_RANGED", 2, 2, {[standardStrength] = 4} },
        [ring] = { "Synthetic limited ring", "INVTYPE_FINGER", 4, 0, {[standardStrength] = 12} },
        [otherRing] = { "Synthetic other limited ring", "INVTYPE_FINGER", 4, 0, {[standardStrength] = 5} },
        [plainRing] = { "Synthetic plain ring", "INVTYPE_FINGER", 4, 0, {[standardStrength] = 3} },
    }
    local worn = { [16] = main, [17] = off, [18] = ranged, [11] = plainRing, [12] = otherRing }
    local carried = twoHand
    local hiddenSlot, unknownExistence, instantKind = nil, false, nil
    local dual, showRanged, usable, level = false, true, true, 60
    local ranks = { [172] = 225, [173] = 180, [45] = 125 }
    Enum.ItemClass = { Weapon = 2 }
    Enum.ItemWeaponSubclass = { Axe2H = 1, Bows = 2, Sword1H = 7, Dagger = 15 }
    local function id(item)
        local _, itemID = app.Gear.itemReference(item)
        return itemID
    end
    C_Item.GetItemInfo = function(item)
        local row = itemData[item]
        if row then return row[1], nil, nil, nil, 20, nil, nil, nil, row[2] end
    end
    C_Item.GetItemInfoInstant = function(item)
        local row = itemData[item]
        if row then return id(item), nil, nil, instantKind or row[2], nil, row[3], row[4] end
    end
    C_Item.GetItemCount = function(itemID) return itemID == id(carried) and 1 or 0 end
    UnitLevel = function() return level end
    C_Item.IsEquippableItem = function(item) return item == carried end
    C_Item.IsUsableItem = function(item) return item == carried and usable end
    C_Item.GetItemStats = function(item) return itemData[item][5] end
    C_Item.GetItemUniqueness = function(item)
        if item == ring or item == otherRing then return 318, 1 end
    end
    ItemLocation = { CreateFromEquipmentSlot = function(_, index) return { index = index } end }
    C_Item.DoesItemExist = function(location)
        if unknownExistence and location.index == 17 then return secret end
        return worn[location.index] ~= nil
    end
    Enum.BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 }
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end,
        GetContainerItemID = function(bag) if bag == 0 then return id(carried) end end,
        GetContainerItemLink = function(bag) if bag == 0 then return carried end end,
    }
    C_SkillInfo = {
        GetSkillLineInfoByID = function(skill) if ranks[skill] then
            return { skillID = skill, name = "Synthetic weapon skill", rank = ranks[skill] }
        end end,
    }
    GetInventorySlotInfo = function(slot)
        return ({MainHandSlot = 16, SecondaryHandSlot = 17, RangedSlot = 18, Finger0Slot = 11, Finger1Slot = 12})[slot]
    end
    GetInventoryItemLink = function(_, slot) if slot ~= hiddenSlot then return worn[slot] end end
    CanDualWield = function() return dual end
    C_PaperDollInfo = { IsRangedSlotShown = function() return showRanged end }
    local allowSets, savedSlots, setReads, mutations = true, { [17] = id(off), [16] = secret }, 0, 0
    local function mutation() mutations = mutations + 1 end
    C_EquipmentSet = {
        CanUseEquipmentSets = function() return allowSets end,
        GetEquipmentSetIDs = function() return {0} end,
        GetItemIDs = function(setID)
            assert(setID == 0)
            setReads = setReads + 1
            return savedSlots
        end,
        GetEquipmentSetInfo = mutation, SaveEquipmentSet = mutation, UseEquipmentSet = mutation,
    }
    quests, WhatNowCharacter = {}, nil
    event = boot()
    assert(setReads == 0, "Without a comparison there is no need to inspect sets")
    local function selectItem(item)
        carried = item
        SlashCmdList.WHATNOW("compare " .. item)
    end
    local function detailsWith(phrase)
        local content = namedFrame("WhatNowDetailsText").child
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.parent == content
                and object.text and object.text:find(phrase, 1, true) then return object.text end
        end
    end
    selectItem(twoHand)
    assert(hud() == "Compare weapons" and not detailsShown())
    local nativeTooltip, getIcon, getName = GameTooltip, C_Item.GetItemIconByID, C_Item.GetItemNameByID
    local tooltip = frame("Tooltip")
    function tooltip:SetOwner(owner) self.owner = owner end
    function tooltip:GetOwner() return self.owner end
    function tooltip:ClearLines() self.link, self.item, self.text = nil, nil, nil end
    function tooltip:NumLines() return self.link and 1 or 0 end
    function tooltip:SetHyperlink(link) self.link = link end
    function tooltip:SetItemByID(item) self.item = item end
    function tooltip:AddLine(text) self.lastLine = text end
    GameTooltip = tooltip
    C_Item.GetItemIconByID = function(reference) return reference == twoHand and 600103 or secret end
    C_Item.GetItemNameByID = function() return nil end
    event("ITEM_DATA_LOAD_RESULT")
    local objective = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(objective.art.texture == 600103)
    objective.scripts.OnEnter(objective)
    assert(tooltip.shown and tooltip.owner == objective and tooltip.link == twoHand and not detailsShown())
    SlashCmdList.WHATNOW("compare 89999")
    assert(tooltip.shown and not tooltip.link and tooltip.text == "Item 89999"
        and objective.art.texture == "Interface/Icons/INV_Misc_QuestionMark")
    SlashCmdList.WHATNOW("pause")
    assert(not objective:IsShown() and not tooltip.shown)
    SlashCmdList.WHATNOW("pause")
    tooltip.owner = UIParent
    tooltip:Show()
    objective.scripts.OnLeave(objective)
    assert(tooltip.shown and tooltip.owner == UIParent)
    GameTooltip, C_Item.GetItemIconByID, C_Item.GetItemNameByID = nativeTooltip, getIcon, getName
    selectItem(twoHand)
    print("PASS the single cue shows the exact carried item tooltip and clears a changed objective")
    SlashCmdList.WHATNOW("")
    local summary = assert(detailsWith("replacing both hands"))
    assert(summary:find("Strength +5", 1, true) and summary:find("Intellect 8 carried", 1, true))
    assert(summary:find("Synthetic weapon skill  225", 1, true))
    assert(detailsWith("Keep Synthetic shield if replaced. A saved equipment set uses this item type"))
    assert(not detailsWith("Keep Synthetic sword"))
    SlashCmdList.WHATNOW("keep 81101 1")
    assert(detailsWith("Keep Synthetic sword if replaced. You marked this item type to keep"))
    savedSlots = secret
    event("EQUIPMENT_SETS_CHANGED")
    assert(not detailsWith("Keep Synthetic shield") and detailsWith("Keep Synthetic sword"))
    savedSlots, allowSets = { [17] = id(off) }, secret
    local lastSetReads = setReads
    event("EQUIPMENT_SETS_CHANGED")
    assert(setReads == lastSetReads and not detailsWith("Keep Synthetic shield"))
    allowSets = true
    event("EQUIPMENT_SETS_CHANGED")
    assert(detailsWith("Keep Synthetic shield"))
    worn[17] = nil
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(detailsWith("Strength +9") and detailsWith("Off hand  empty"))
    assert(not detailsWith("Keep Synthetic shield") and detailsWith("Keep Synthetic sword"))
    unknownExistence = true
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(detailsWith("Strength 17 carried") and detailsWith("Off hand  unreadable") and not detailsWith("Strength +9"))
    unknownExistence, worn[17], hiddenSlot = false, off, 17
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(detailsWith("Off hand  unreadable") and not detailsWith("Strength +5"))
    hiddenSlot, ranks[172] = nil, secret
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Check weapon skill")
    ranks[172], instantKind = 225, "INVTYPE_WEAPON"
    event("ITEM_DATA_LOAD_RESULT")
    assert(hud() == "Check weapon skill")
    instantKind = nil
    ranks[172], usable = 225, false
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Check equipment")
    usable = true
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Compare weapons" and detailsWith("Strength +5"))
    print("PASS two-hand displacement, exact stats, confirmed empty slot and weapon skill refresh")

    worn[16], worn[17] = twoHand, nil
    selectItem(shield)
    assert(hud() == "Check weapon setup")
    worn[16] = main
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Compare equipment" and detailsWith("Retained main hand  Synthetic sword"))
    selectItem(dagger)
    assert(hud() == "Check weapon setup")
    dual = true
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Compare weapons")
    ranks[43], worn[17] = 200, off
    selectItem(main)
    assert(hud() == "Compare weapons" and detailsWith("Retained off hand  Synthetic shield"))
    selectItem(bow)
    assert(hud() == "Compare weapons" and detailsWith("Ranged slot") and detailsWith("Strength +7"))
    showRanged = false
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Check ranged slot")
    selectItem(ring)
    summary = assert(detailsWith("one-item limit"))
    assert(summary:find("First ring\nCheck", 1, true) and summary:find("Second ring\nStrength +7", 1, true))
    savedSlots = { [12] = id(otherRing) }
    event("EQUIPMENT_SETS_CHANGED")
    assert(hud() == "Compare equipment" and detailsWith("Keep Synthetic other limited ring"))
    assert(not detailsWith("Keep Synthetic plain ring"))
    SlashCmdList.WHATNOW("")
    event = boot()
    assert(hud() == "Compare equipment" and not detailsShown() and WhatNowCharacter.prefs.materialReserve[81101] == 1)
    selectItem(twoHand)
    SlashCmdList.WHATNOW("")
    assert(detailsWith("Keep Synthetic sword") and not detailsWith("Keep Synthetic shield"))
    assert(mutations == 0)
    print("PASS one-hand compatibility, ranged visibility and a known paired item-limit conflict")
    print("PASS saved equipment and manual retention across paired slots, changed sets and reload")

    local ordinary = { id = 900121, title = "Synthetic ordinary quest", map = 90001, x = 0.4 }
    local reward = { id = 900122, title = "Synthetic equipment quest", map = 90001, x = 0.4 }
    local rawWeapon = assert(app.Gear.itemReference(twoHand))
    itemData[rawWeapon] = itemData[twoHand]
    local weaponID, ringID = id(twoHand), id(ring)
    local alternative = link(81125, "Synthetic thoughtful ring")
    local alternateStats = { [standardStrength] = 2, [intellect] = 11 }
    itemData[alternative] = { "Synthetic thoughtful ring", "INVTYPE_FINGER", 4, 0, alternateStats }
    local extraChoice, alternateTooltipID = false, id(alternative)
    local fixedLink, tooltipID, choiceUsable = rawWeapon, weaponID, true
    local showRewards, playerMap = true, 90001
    C_Map.GetBestMapForUnit = function() return playerMap end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.4, 0.5 end } end
    C_Item.IsEquippableItem = function(item) return itemData[item] ~= nil end
    C_Item.IsUsableItem = function(item) return itemData[item] ~= nil end
    C_QuestLog.ShouldShowQuestRewards = function(questID) return questID == reward.id and showRewards end
    GetNumQuestLogRewards = function(questID) return questID == reward.id and 1 or 0 end
    GetNumQuestLogChoices = function(questID) return questID == reward.id and (extraChoice and 2 or 1) or 0 end
    GetQuestLogRewardInfo = function(index, questID)
        assert(index == 1 and questID == reward.id)
        return "Synthetic fixed reward", nil, 1, 2, true, weaponID
    end
    GetQuestLogChoiceInfo = function(index, questID)
        assert(questID == reward.id)
        if index == 2 and extraChoice then return "Synthetic thoughtful ring", nil, 1, 2, true, id(alternative) end
        assert(index == 1)
        return "Synthetic choice", nil, 1, 2, choiceUsable, ringID
    end
    Enum.TooltipDataType = { Item = 0, Currency = 5 }
    C_TooltipInfo = { GetQuestLogItem = function(kind, index, questID, allowCollectionText)
        assert(questID == reward.id and allowCollectionText == false)
        if kind == "reward" and index == 1 then return { type = 0, id = tooltipID, hyperlink = fixedLink } end
        if kind == "choice" and index == 1 then return { type = 0, id = ringID, hyperlink = ring } end
        if kind == "choice" and index == 2 and extraChoice then
            return { type = 0, id = alternateTooltipID, hyperlink = alternative }
        end
    end }
    savedSlots = { [17] = id(off), [12] = id(otherRing) }
    quests, WhatNowCharacter = {ordinary, reward}, nil
    event = boot()
    local rewardKey = WhatNowCharacter.accepted[reward.id].key
    assert(WhatNowCharacter.current == rewardKey and hud() == "Earn quest gear" and not detailsShown())
    local rewardIcon = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(rewardIcon.target.item == weaponID and rewardIcon.target.itemLink == rawWeapon)
    SlashCmdList.WHATNOW("")
    assert(detailsWith("Fixed reward  Synthetic axe\nBoth hands  Strength +5"))
    assert(detailsWith("Reward choice  Synthetic limited ring\nSecond ring  Strength +7"))
    assert(detailsWith("Second ring  Strength +7\nKeep Synthetic other limited ring"))
    assert(detailsWith("Both hands  Strength +5\nKeep Synthetic shield"))
    extraChoice = true
    event("QUEST_ITEM_UPDATE")
    local rewardsButton
    for _, object in ipairs(frames) do
        if object.kind == "Button" and object.parent == namedFrame("WhatNowDetails") and object.text == "Rewards" then
            rewardsButton = object
        end
    end
    assert(rewardsButton and rewardsButton:IsShown(), "The current quest details need an entry for every comparable reward")
    do
        local uiWidth, uiHeight, nativeTooltip = UIParent.GetWidth, UIParent.GetHeight, GameTooltip
        UIParent.GetWidth, UIParent.GetHeight = function() return 320 end, function() return 260 end
        local tooltip = frame("Tooltip")
        function tooltip:SetOwner(owner) self.owner = owner end
        function tooltip:GetOwner() return self.owner end
        function tooltip:ClearLines() self.link = nil end
        function tooltip:NumLines() return self.link and 1 or 0 end
        function tooltip:SetHyperlink(itemLink) self.link = itemLink end
        function tooltip:AddLine() end
        GameTooltip = tooltip
        itemData[plainRing][5][intellect] = 4
        event("PLAYER_EQUIPMENT_CHANGED")
        assert(namedFrame("WhatNowDetails").width == 300)
        rewardsButton.scripts.OnClick(rewardsButton)
        local list = assert(namedFrame("WhatNowQuestRewards"))
        local function visibleInList(object)
            while object and object ~= UIParent and object ~= list and object:IsShown() do object = object.parent end
            return object == list and list:IsShown()
        end
        local function listText(phrase)
            for _, object in ipairs(frames) do
                if object.kind == "FontString" and object.text and object.text:find(phrase, 1, true)
                    and visibleInList(object) then return object.text end
            end
        end
        local function listIcon(itemLink)
            for _, object in ipairs(frames) do
                if object.target and object.target.itemLink == itemLink and visibleInList(object) then return object end
            end
        end
        assert(list:IsShown() and list.child.width == 247 and list.child.height > 160)
        assert(listText("Fixed rewards") and listText("Choose one"))
        assert(listIcon(rawWeapon) and listIcon(ring) and listIcon(alternative))
        local alternateComparison = assert(listText("Strength -1"))
        assert(alternateComparison:find("Intellect +7", 1, true))
        local alternateIcon = listIcon(alternative)
        alternateIcon.scripts.OnEnter(alternateIcon)
        assert(tooltip.shown and tooltip.link == alternative and rewardIcon.target.itemLink == rawWeapon)
        alternateTooltipID = ringID
        event("QUEST_ITEM_UPDATE")
        assert(not listIcon(alternative) and not tooltip.shown)

        alternateTooltipID = id(alternative)
        alternateStats[standardStrength] = 10
        ranks[172] = secret
        event("SKILL_LINES_CHANGED")
        assert(hud() == "Seek quest gear" and rewardIcon.target.quest and not rewardIcon.target.itemLink)
        assert(listIcon(ring) and listIcon(alternative) and not listIcon(rawWeapon))
        extraChoice = false
        event("QUEST_ITEM_UPDATE")
        assert(hud() == "Seek quest gear" and rewardIcon.target.itemLink == ring and not listIcon(alternative))
        showRewards = false
        event("QUEST_ITEM_UPDATE")
        assert(not list:IsShown() and not rewardsButton:IsShown() and not WhatNowCharacter.progress[rewardKey])

        UIParent.GetWidth, UIParent.GetHeight, GameTooltip = uiWidth, uiHeight, nativeTooltip
        itemData[plainRing][5][intellect] = nil
        showRewards, ranks[172] = true, 225
        event("QUEST_ITEM_UPDATE")
        SlashCmdList.WHATNOW("rewards")
        assert(list:IsShown() and rewardsButton:GetText() == "Details")
        rewardsButton.scripts.OnClick(rewardsButton)
        assert(not list:IsShown() and detailsShown() and rewardsButton:GetText() == "Rewards")
        print("PASS optional exact quest reward choices, observed tradeoffs, fallback cue, hover cleanup and narrow layout")
    end
    local report = readDiagnostic()
    assert(report:find("quest equipment=observed", 1, true))
    assert(not report:find(tostring(reward.id), 1, true) and not report:find("Synthetic axe", 1, true))
    assert(not report:find("81102", 1, true) and not report:find("Synthetic shield", 1, true))

    ranks[172] = secret
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Seek quest gear" and rewardIcon.target.item == ringID and rewardIcon.target.itemLink == ring,
        "A qualifying choice needs the exact observed item link on its cue")
    do
        local attackPower = "ITEM_MOD_ATTACK_POWER_SHORT"
        local rangedPower = "ITEM_MOD_RANGED_ATTACK_POWER_SHORT"
        local spellPower = "ITEM_MOD_SPELL_POWER_SHORT"
        local healing = "ITEM_MOD_SPELL_HEALING_DONE_SHORT"
        local fireDamage = "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT"
        local offered, current = itemData[ring][5], itemData[otherRing][5]
        SlashCmdList.WHATNOW("pin")
        offered[attackPower], current[attackPower] = 12, 28
        event("PLAYER_EQUIPMENT_CHANGED")
        assert(hud() ~= "Seek quest gear" and not detailsWith("Reward choice"),
            "A readable attack power loss must withhold the passive quest gear gain")

        offered[rangedPower], current[rangedPower] = 19, 7
        offered[spellPower], current[spellPower] = 4, 8
        offered[healing], current[healing] = 20, 15
        offered[fireDamage], current[fireDamage] = 10, 0
        event("PLAYER_EQUIPMENT_CHANGED")
        SlashCmdList.WHATNOW("rewards")
        local panel = assert(namedFrame("WhatNowQuestRewards"))
        local function ringComparison(phrase)
            for _, object in ipairs(frames) do
                if object.kind == "FontString" and object.parent and object.parent.parent == panel.child
                    and object.parent:IsShown() and object.text and object.text:find(phrase, 1, true) then
                    return object.text
                end
            end
        end
        local observed = assert(ringComparison("Attack Power -16"))
        assert(observed:find("Ranged Attack Power +12", 1, true) and observed:find("Spell Power -4", 1, true)
            and observed:find("Spell Healing +5", 1, true) and observed:find("Fire Damage +10", 1, true))
        offered[attackPower] = 40
        event("PLAYER_EQUIPMENT_CHANGED")
        assert(hud() ~= "Seek quest gear", "A direct spell power loss still needs review")
        offered[spellPower] = 10
        event("PLAYER_EQUIPMENT_CHANGED")
        assert(hud() == "Seek quest gear")

        offered[attackPower], current[attackPower] = secret, secret
        event("PLAYER_EQUIPMENT_CHANGED")
        assert(hud() ~= "Seek quest gear" and ringComparison("Attack Power unavailable"))
        offered[attackPower], current[attackPower] = nil, 28
        event("PLAYER_EQUIPMENT_CHANGED")
        assert(hud() ~= "Seek quest gear" and ringComparison("Attack Power 28 worn"))
        for _, key in ipairs({attackPower, rangedPower, spellPower, healing, fireDamage}) do
            offered[key], current[key] = nil, nil
        end
        event("PLAYER_EQUIPMENT_CHANGED")
        SlashCmdList.WHATNOW("")
        SlashCmdList.WHATNOW("pin")
    end
    playerMap = 90021
    event("ZONE_CHANGED_NEW_AREA")
    assert(WhatNowCharacter.current == rewardKey and rewardIcon.target.itemLink == ring)
    playerMap, ranks[172] = 90001, 225
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Earn quest gear" and rewardIcon.target.itemLink == rawWeapon)

    do
        local spellPower = "ITEM_MOD_SPELL_POWER_SHORT"
        local healing = "ITEM_MOD_SPELL_HEALING_DONE_SHORT"
        itemData[main][5][spellPower], itemData[off][5][spellPower], itemData[twoHand][5][spellPower] = 21, 20, 30
        itemData[twoHand][5][healing] = 9
        event("PLAYER_EQUIPMENT_CHANGED")
        assert(hud() == "Seek quest gear" and not detailsWith("Fixed reward"))
        selectItem(twoHand)
        assert(detailsWith("Spell Power -11") and detailsWith("Spell Healing 9 carried"))
        itemData[off][5][spellPower] = nil
        event("PLAYER_EQUIPMENT_CHANGED")
        assert(detailsWith("Spell Power 21 main hand") and not detailsWith("Spell Power +9"))

        worn[16], worn[17], choiceUsable = nil, nil, false
        SlashCmdList.WHATNOW("compare clear")
        assert(hud() == "Earn quest gear" and detailsWith("Spell Power +30"),
            "A confirmed empty weapon setup can support a direct gain")
        worn[16], worn[17], choiceUsable = main, off, true
        itemData[main][5][spellPower], itemData[twoHand][5][spellPower], itemData[twoHand][5][healing] = nil, nil, nil
        event("PLAYER_EQUIPMENT_CHANGED")
        print("PASS reported attack and spell bonuses, guarded unknowns, mixed quest choices and both hands")
    end

    local armor = "RESISTANCE0_NAME"
    itemData[main][5][armor], itemData[off][5][armor], itemData[twoHand][5][armor] = 0, 120, 75
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Seek quest gear" and not detailsWith("Fixed reward"),
        "A two-hand reward cannot be a gain while replacing a higher-armor shield")
    selectItem(twoHand)
    local comparison = detailsWith("Armor -45")
    assert(hud() == "Compare weapons" and comparison and comparison:find("Strength +5", 1, true))
    itemData[main][5][armor] = nil
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(detailsWith("Armor 120 off hand") and not detailsWith("Armor -45"))
    SlashCmdList.WHATNOW("compare clear")
    assert(hud() == "Seek quest gear" and not detailsWith("Fixed reward"),
        "A partial defensive total cannot pass the automatic reward check")
    itemData[off][5][armor], itemData[twoHand][5][armor] = nil, nil
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Earn quest gear")
    print("PASS exact defensive losses, incomplete displaced stats and an available quest reward choice")

    ranks[172] = secret
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Seek quest gear" and not detailsWith("Fixed reward"))
    hiddenSlot = 11
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Check equipment" and not detailsWith("Reward choice"))
    hiddenSlot = nil
    ranks[172], tooltipID = 225, ringID
    event("QUEST_ITEM_UPDATE")
    assert(hud() == "Seek quest gear" and not detailsWith("Fixed reward"))
    tooltipID, fixedLink = weaponID, ring
    event("QUEST_ITEM_UPDATE")
    assert(hud() == "Seek quest gear" and not detailsWith("Fixed reward"))
    fixedLink, choiceUsable = secret, false
    event("QUEST_ITEM_UPDATE")
    assert(hud() == "Check equipment" and not detailsWith("Reward choice"))
    fixedLink = rawWeapon
    worn[17] = nil
    unknownExistence = true
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Check equipment" and not detailsWith("Fixed reward"))
    worn[17], unknownExistence = off, false
    itemData[main][5][intellect] = 3
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Check equipment" and not detailsWith("Fixed reward"))
    itemData[main][5][intellect] = nil
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Earn quest gear")
    print("PASS quest reward identity, fixed and choice scope, compatibility and observed slot gains")

    reward.fee = secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check equipment" and not detailsWith("Fixed reward"))
    reward.fee, reward.kind = 0, "item"
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check equipment" and not detailsWith("Fixed reward"))
    reward.kind, showRewards = nil, secret
    event("QUEST_ITEM_UPDATE")
    assert(hud() == "Check equipment" and not detailsWith("Fixed reward"))
    showRewards = true
    SlashCmdList.WHATNOW("goal gear")
    assert(hud() == "Earn quest gear")
    selectItem(ring)
    assert(hud() == "Compare equipment")
    SlashCmdList.WHATNOW("compare clear")
    assert(hud() == "Earn quest gear")
    event("PLAYER_STOPPED_MOVING")
    assert(WhatNowCharacter.current == rewardKey and not WhatNowCharacter.progress[rewardKey])
    ranks[172], choiceUsable = secret, true
    reward.complete, reward.ready = true, true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and WhatNowCharacter.current == rewardKey and not WhatNowCharacter.progress[rewardKey]
        and rewardIcon.target.itemLink == ring)
    quests = {ordinary}
    event("QUEST_TURNED_IN", reward.id)
    assert(WhatNowCharacter.progress[rewardKey].client and hud() == "Check equipment")
    assert(mutations == 0)
    print("PASS exact quest reward choice icon through travel and turn-in")
    C_EquipmentSet = nil
    print("PASS quest gear safety gates, explicit comparison and reward-event progression")

    local newWrist = link(81121, "Synthetic better wrist")
    local setWrist = link(81122, "Synthetic set wrist")
    local setHead = link(81123, "Synthetic set head")
    itemData[newWrist] = { "Synthetic better wrist", "INVTYPE_WRIST", 4, 1, {[intellect] = 13} }
    itemData[setWrist] = { "Synthetic set wrist", "INVTYPE_WRIST", 4, 1, {[intellect] = 9}, 181 }
    itemData[setHead] = { "Synthetic set head", "INVTYPE_HEAD", 4, 1, {[intellect] = 8}, 181 }
    local function setItemInfo(item)
        local row = itemData[item]
        if row then
            return row[1], item, 3, 50, 20, "Armor", "Cloth", 1, row[2], 1, 1,
                row[3], row[4], 2, 0, row[6], false
        end
    end
    local previousItemInfo, previousIndex = C_Item.GetItemInfo, GetInventorySlotInfo
    local setSlots = { HeadSlot = 1, ShoulderSlot = 3, ChestSlot = 5, WaistSlot = 6,
        LegsSlot = 7, FeetSlot = 8, WristSlot = 9, HandsSlot = 10 }
    C_Item.GetItemInfo = setItemInfo
    GetInventorySlotInfo = function(slot) return setSlots[slot] or previousIndex(slot) end
    worn[1], worn[9] = setHead, setWrist
    selectItem(newWrist)
    if not detailsShown() then SlashCmdList.WHATNOW("") end
    assert(detailsWith("Loses the 2-piece Magister's Regalia bonus."),
        "A base stat gain can break the current dungeon set threshold")

    local setShoulder = link(81124, "Synthetic set shoulder")
    itemData[setShoulder] = { "Synthetic set shoulder", "INVTYPE_SHOULDER", 4, 1, {[intellect] = 9}, 181 }
    worn[3] = setShoulder
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(detailsWith("Loses the 3-piece Magister's Regalia bonus.") and not detailsWith("Loses the 2-piece"))
    itemData[newWrist][6] = 181
    event("ITEM_DATA_LOAD_RESULT")
    assert(not detailsWith("Loses the") and not detailsWith("Reaches the"), "Replacing inside the set keeps its count")
    itemData[newWrist][6] = 1670
    event("ITEM_DATA_LOAD_RESULT")
    assert(detailsWith("Loses the 3-piece Magister's Regalia bonus."),
        "Different set IDs with the same name cannot be combined")
    itemData[setWrist][6], itemData[setHead][6], itemData[setShoulder][6] = 1670, 1670, 1670
    itemData[newWrist][6] = nil
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(not detailsWith("Loses the") and not detailsWith("Reaches the"), "This version has no three-piece threshold")

    itemData[setWrist][6], itemData[setHead][6], itemData[setShoulder][6] = 181, 181, 181
    hiddenSlot = 1
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(detailsWith("Check current Magister's Regalia pieces") and not detailsWith("Loses the"))
    hiddenSlot, itemData[newWrist][6] = nil, secret
    event("ITEM_DATA_LOAD_RESULT")
    assert(detailsWith("Check current Magister's Regalia pieces") and not detailsWith("Loses the"))
    itemData[newWrist][6], worn[3] = nil, nil

    local previousBagRow = C_Container.GetContainerItemInfo
    C_Container.GetContainerItemInfo = function(bag, slot)
        if bag == 0 and slot == 1 and carried then
            return { itemID = id(carried), hyperlink = carried, stackCount = 1, isLocked = false }
        end
    end
    quests, WhatNowCharacter = {}, nil
    event = boot()
    assert(hud() ~= "Review carried gear" and not detailsShown())
    SlashCmdList.WHATNOW("goal gear")
    local setIcon = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(hud() == "Review set bonus" and setIcon.target.itemLink == newWrist)
    SlashCmdList.WHATNOW("")
    assert(detailsWith("Intellect +4") and detailsWith("Loses the 2-piece Magister's Regalia bonus."))

    worn[3], itemData[setWrist][6] = setShoulder, nil
    itemData[newWrist][5][intellect], itemData[newWrist][6] = 5, 181
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Review set bonus" and detailsWith("Reaches the 3-piece Magister's Regalia bonus."),
        "A reported set gain can merit review when ordinary stats fall")
    C_Container.GetContainerItemInfo = previousBagRow

    itemData[setWrist][6], worn[3] = 181, nil
    itemData[newWrist][5][intellect], itemData[newWrist][6] = 13, nil
    fixedLink, tooltipID, weaponID, choiceUsable = newWrist, id(newWrist), id(newWrist), true
    reward.ready, reward.complete = false, false
    quests, WhatNowCharacter = {reward}, nil
    event = boot()
    local itemQuest = WhatNowCharacter.accepted[reward.id].key
    local questGearIcon = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(hud() == "Seek quest gear" and questGearIcon.target.itemLink == ring)
    itemData[newWrist][6] = 181
    event("ITEM_DATA_LOAD_RESULT")
    assert(hud() == "Earn quest gear" and questGearIcon.target.itemLink == newWrist)
    itemData[newWrist][6], choiceUsable = nil, false
    event("QUEST_ITEM_UPDATE")
    assert(hud() == "Do quest objectives" and not WhatNowCharacter.progress[itemQuest])
    reward.ready, reward.complete = true, true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest")
    quests = {}
    event("QUEST_TURNED_IN", reward.id)
    assert(WhatNowCharacter.progress[itemQuest].client and not detailsShown())

    worn[1], worn[9] = nil, nil
    C_Item.GetItemInfo, GetInventorySlotInfo = previousItemInfo, previousIndex
    print("PASS exact dungeon set thresholds, carried and quest alternatives, and independent quest progress")
end

do
    local variants = {
        { id = 96075, items = {272017, 272018, 272019}, first = "Upper Blackrock Spire", second = "Lower Blackrock Spire" },
        { id = 96076, items = {272020, 272022, 272021}, first = "Dire Maul East", second = "Dire Maul North",
            mainGate = "Dire Maul main gate" },
        { id = 96087, items = {272023, 272024, 272025}, first = "Scholomance", second = "Stratholme Undead",
            mainGate = "Stratholme main gate" },
        { id = 96088, items = {272026, 272027, 272028}, first = "Sunken Temple", second = "Blackmaw Hold" },
    }
    local offered, counts, badRow
    local visibleGossip, visibleDetail, listedFrequency = true, false, 2
    local fullLog, level, playerX = false, 60, 0.4
    local keyItems, carried = { [12344] = true, [13704] = true, [18249] = true }, {}
    local checkedItem, includedBank, crescentReads = nil, false, 0
    local originalItemCount = C_Item.GetItemCount
    C_Item.GetItemCount = function(id, bank, uses, reagentBank, accountBank)
        if keyItems[id] then
            checkedItem = id
            includedBank = includedBank or bank ~= false or uses ~= false or reagentBank ~= false or accountBank ~= false
            if id == 18249 then crescentReads = crescentReads + 1 end
            return carried[id]
        end
        if originalItemCount then return originalItemCount(id, bank, uses, reagentBank, accountBank) end
    end
    local function cueDestination(expected)
        for _, frame in ipairs(frames) do
            if frame.kind == "FontString" and frame.parent and frame.parent.name == "WhatNowGuidance"
                and frame.text == expected then return true end
        end
    end
    local function itemName(id)
        return "Synthetic item " .. id
    end
    C_Item.GetItemNameByID = itemName
    C_GossipInfo = { GetAvailableQuests = function()
        return {{ title = "Synthetic weekly offer", questID = offered.id, frequency = listedFrequency }}
    end }
    GossipFrame = { IsVisible = function() return visibleGossip end }
    QuestFrameDetailPanel = { IsVisible = function() return visibleDetail end }
    GetQuestID = function() return offered.id end
    GetTitleText = function() return "Synthetic weekly detail" end
    UnitLevel = function() return level end
    C_QuestLog.GetNumQuestLogEntries = function()
        return #quests, fullLog and Constants.QuestLogConsts.MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT or #quests
    end
    C_QuestLog.GetQuestObjectives = function(id)
        if offered.id ~= id then return end
        local rows = {}
        for _, index in ipairs({3, 1, 2}) do
            local name = itemName(offered.items[index])
            local count = counts[index]
            if badRow and index == 2 then name = itemName(offered.items[1]) end
            rows[#rows + 1] = { text = name .. ": " .. count .. "/1",
                type = "item", numRequired = 1, numFulfilled = count, finished = count == 1 }
        end
        return rows
    end
    C_Map.GetBestMapForUnit = function() return 1434 end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return playerX, 0.5 end } end
    groups = 5
    for _, variant in ipairs(variants) do
        offered, counts = variant, {0, 0, 0}
        visibleGossip, visibleDetail = true, false
        quests, WhatNowCharacter = {}, nil
        event = boot()
        assert(hud() == "No verified task")
        event("GOSSIP_SHOW")
        assert(hud() == "Accept quest" and not detailsShown())
        fullLog = true
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check quest log")
        fullLog, listedFrequency = false, 1
        event("GOSSIP_OPTIONS_REFRESHED")
        assert(hud() == "No verified task")
        listedFrequency, visibleGossip = 2, false
        event("GOSSIP_OPTIONS_REFRESHED")
        assert(hud() == "No verified task")
        visibleDetail = true
        event("QUEST_DETAIL")
        assert(hud() == "Accept quest" and not WhatNowCharacter.accepted[variant.id])
        quests = {{ id = variant.id, title = "Synthetic accepted weekly", map = 1434, x = 0.4 }}
        event("QUEST_ACCEPTED", variant.id)
        local key = WhatNowCharacter.accepted[variant.id].key
        assert(hud() == "Prepare dungeon" and cueDestination(variant.first))
        SlashCmdList.WHATNOW("group ready")
        if variant.id == 96075 or variant.id == 96087 then
            assert(hud() == "Check dungeon entry" and not detailsShown())
            assert(checkedItem == (variant.id == 96075 and 12344 or 13704) and not includedBank)
            SlashCmdList.WHATNOW("group access")
        end
        if variant.id == 96076 then
            assert(hud() == "Check route" and cueDestination(variant.mainGate))
        else
            assert(hud() == "Collect quest item" and cueDestination(variant.first))
        end
        counts[1] = 1
        local earlierReads = crescentReads
        event("QUEST_LOG_UPDATE")
        if variant.id == 96076 then
            assert(hud() == "Check dungeon entry" and cueDestination(variant.second))
            assert(crescentReads > earlierReads and not includedBank)
            SlashCmdList.WHATNOW("group access")
        end
        if variant.mainGate then
            assert(hud() == "Check route" and cueDestination(variant.mainGate))
        else
            assert(hud() == "Collect quest item" and cueDestination(variant.second))
        end
        badRow = true
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check quest log" and not cueDestination(variant.mainGate or variant.second))
        badRow, counts[2], counts[3] = false, 1, 1
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check turn-in" and not WhatNowCharacter.progress[key])
        quests[1].ready, quests[1].map = true, 90001
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Turn in quest" and cueDestination("Booty Bay"))
        quests[1].map, quests[1].x = 1434, 0.65
        event("QUEST_POI_UPDATE")
        assert(hud() == "Go to destination" and cueDestination("E  Booty Bay"))
        playerX = 0.65
        event("PLAYER_STOPPED_MOVING")
        assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[key])
        event("QUEST_TURNED_IN", variant.id, 0, 44)
        assert(WhatNowCharacter.progress[key].client and WhatNowCharacter.progress[key].cashAward == 44)
        assert(hud() == "No verified task")
        playerX = 0.4
    end
    print("PASS four current In Demand offers, scoped objective stops, group preparation and native turn-in")

    counts = {0, 0, 0}
    quests, WhatNowCharacter = {{ id = offered.id, title = "Synthetic returning weekly", map = 1434, x = 0.4 }}, nil
    event = boot()
    local oldKey = WhatNowCharacter.accepted[offered.id].key
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Collect quest item")
    local firstWindow = week
    local originalFlight = WhatNowCharacter.flight
    week = secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check weekly quest" and not cueDestination(offered.first))
    event("QUEST_TURNED_IN", offered.id, 0, 90)
    assert(not WhatNowCharacter.progress[oldKey])
    week = firstWindow
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Prepare dungeon")
    SlashCmdList.WHATNOW("group ready")
    week = firstWindow + 604800
    event("QUEST_TURNED_IN", offered.id, 0, 91)
    assert(not WhatNowCharacter.progress[oldKey] and hud() == "Prepare dungeon")
    local newKey = WhatNowCharacter.accepted[offered.id].key
    assert(newKey ~= oldKey and WhatNowCharacter.flight == originalFlight)
    week = firstWindow
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check weekly quest" and WhatNowCharacter.accepted[offered.id].key == newKey)
    week = firstWindow + 604800
    event("QUEST_LOG_UPDATE")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Collect quest item")
    quests[1].ready = true
    event("QUEST_LOG_UPDATE")
    event("QUEST_TURNED_IN", offered.id, 0, 92)
    event("QUEST_TURNED_IN", offered.id, 0, 93)
    event("QUEST_ACCEPTED", offered.id)
    assert(WhatNowCharacter.accepted[offered.id].key == newKey and WhatNowCharacter.progress[newKey].cashAward == 92)
    assert(not WhatNowCharacter.progress[oldKey])

    local nextWindow = week + 604800
    week, quests[1].ready = nextWindow, nil
    event("QUEST_ACCEPTED", offered.id)
    local abandoned = WhatNowCharacter.accepted[offered.id].key
    quests = {}
    event("QUEST_REMOVED", offered.id)
    week = secret
    quests = {{ id = offered.id, title = "Synthetic reaccepted weekly", map = 1434, x = 0.4 }}
    event("QUEST_ACCEPTED", offered.id)
    local pending = WhatNowCharacter.accepted[offered.id]
    assert(pending.key ~= abandoned and pending.weeklyWindow == nil and hud() == "Check weekly quest")
    week = nextWindow
    event("QUEST_LOG_UPDATE")
    assert(WhatNowCharacter.accepted[offered.id].key == pending.key and pending.weeklyWindow == nextWindow)
    assert(hud() == "Prepare dungeon")
    print("PASS unreadable and changed weekly windows preserve group scope, reward receipts and the flight ledger")

    offered, counts = variants[2], {1, 0, 0}
    carried[18249] = 1
    quests, WhatNowCharacter = {{ id = offered.id, title = "Synthetic weekly wings", map = 1434 }}, nil
    event = boot()
    local wingKey = WhatNowCharacter.accepted[offered.id].key
    assert(hud() == "Prepare dungeon" and cueDestination("Dire Maul North"))
    local earlierReads = crescentReads
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Check route" and cueDestination(offered.mainGate) and crescentReads > earlierReads and not includedBank)
    carried[18249], carried[13704] = 0, 1
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check dungeon entry" and cueDestination("Dire Maul North") and not detailsShown())
    local objective = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(objective.target.item == 18249, "An entry check should identify the key for this wing")
    assert(objective.target.attunement == "crescent", "The missing Crescent Key should open its acquisition track")
    objective.scripts.OnClick(objective)
    local keyPanel = assert(namedFrame("WhatNowAttunements"))
    assert(keyPanel:IsShown() and not WhatNowCharacter.prefs.dungeonKey)
    SlashCmdList.WHATNOW("attune crescent")
    assert(not keyPanel:IsShown())
    carried[18249] = secret
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check dungeon entry")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Check dungeon entry")
    SlashCmdList.WHATNOW("group access")
    assert(hud() == "Check route" and objective.target.item == offered.items[2])
    counts[2] = 1
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check dungeon entry" and cueDestination("Dire Maul West") and objective.target.item == 18249)
    assert(objective.target.attunement == "crescent")
    SlashCmdList.WHATNOW("group access")
    assert(hud() == "Check route" and cueDestination(offered.mainGate))
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Prepare dungeon" and not WhatNowCharacter.progress[wingKey])
    SlashCmdList.WHATNOW("group access")
    SlashCmdList.WHATNOW("role healer")
    assert(hud() == "Prepare dungeon")
    quests[1].ready = true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Return to Pix" and select(2, hud()):match("Pix Xizzix$") and not WhatNowCharacter.progress[wingKey])
    print("PASS weekly entry shows the current key and resumes loot guidance for the confirmed wing")

    local previousJournal, previousBestMap = C_EncounterJournal, C_Map.GetBestMapForUnit
    local previousInside, previousInstance, previousServerTime = IsInInstance, GetInstanceInfo, GetServerTime
    local previousPosition, previousGUID = C_Map.GetPlayerMapPosition, UnitGUID
    local approach, instance, wing = 1447, nil, nil
    local creature, playerY, epoch = nil, 0.5, 1800000000
    local gate = { journalInstanceID = 90110, areaPoiID = 90120, position = { GetXY = function() return 0.7, 0.5 end } }
    local other = { journalInstanceID = 90111, areaPoiID = 90121, position = { GetXY = function() return 0.2, 0.5 end } }
    local pins = { gate, other }
    C_Map.GetBestMapForUnit = function() return approach end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return playerX, playerY end } end
    GetServerTime = function() return epoch end
    IsInInstance = function() return instance ~= nil, instance and "party" or "none" end
    GetInstanceInfo = function() return "Synthetic dungeon", "party", 1, nil, 5, nil, nil, instance, 5, wing end
    UnitGUID = function(unit)
        if unit == "target" then return creature and ("Creature-0-0-0-0-" .. creature .. "-1") or nil end
        if previousGUID then return previousGUID(unit) end
    end
    C_EncounterJournal = {
        GetInstanceForGameMap = function(map) if map == 2974 then return 90110 end end,
        GetDungeonEntrancesForMap = function(map) if map == approach then return pins end end,
    }
    offered, counts = variants[4], {1, 0, 0}
    quests, WhatNowCharacter = {{ id = offered.id, title = "Synthetic routed weekly", map = approach }}, nil
    event = boot()
    local routedKey = WhatNowCharacter.accepted[offered.id].key
    local earlierFlight = WhatNowCharacter.flight
    local currentPlan, originalPlan
    local function watchWeeklyPlan()
        originalPlan = app.Planner.plan
        app.Planner.plan = function(...) currentPlan = originalPlan(...) return currentPlan end
    end
    watchWeeklyPlan()
    assert(hud() == "Prepare dungeon")
    SlashCmdList.WHATNOW("goal dungeons")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Reach dungeon" and cueDestination("E  Blackmaw Hold") and currentPlan.current.item == 272027,
        "A confirmed weekly group should get a bearing to the matching entrance in its current world map")
    pins = { gate, { journalInstanceID = 90110, areaPoiID = 90122, position = other.position } }
    event("ZONE_CHANGED")
    assert(not currentPlan.current.point and cueDestination("Blackmaw Hold"), "Conflicting native portals cannot give a bearing")
    pins, playerX = { gate, other }, 0.7
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Enter dungeon" and not cueDestination("E  Blackmaw Hold"))
    assert(not WhatNowCharacter.progress[routedKey])
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check dungeon time", "New dungeon work with unknown duration stays deferred. Got " .. tostring(hud()))
    counts[1], instance, wing = 0, 2974, 3268
    event("PLAYER_ENTERING_WORLD")
    assert(hud() == "Collect quest item" and cueDestination("Varrox Bleakhoof") and currentPlan.current.item == 272027,
        "A timed weekly should retain the still-needed objective inside the verified instance")
    assert(not currentPlan.current.point and not detailsShown() and not WhatNowCharacter.progress[routedKey])
    SlashCmdList.WHATNOW("content pve")
    assert(hud() == "Collect quest item" and currentPlan.current.item == 272027)
    wing = 3267
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check dungeon time", "A conflicting native listing cannot authorize the in-place step")
    wing = 3268
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Collect quest item" and WhatNowCharacter.flight == earlierFlight)
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Confirm group" and currentPlan.current.item == 272027)
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Collect quest item")
    groups = 0
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Check dungeon time" and not WhatNowCharacter.progress[routedKey])
    groups = 5
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Confirm group")
    SlashCmdList.WHATNOW("group ready")
    local oldWindow = week
    week = week + 604800
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Confirm group" and WhatNowCharacter.accepted[offered.id].key ~= routedKey)
    SlashCmdList.WHATNOW("group ready")
    epoch = epoch + 1800
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Session time elapsed" and not WhatNowCharacter.progress[routedKey])
    week = oldWindow
    print("PASS exact weekly entrances and in-progress objectives fit the current party and play window")

    offered, counts = variants[2], {1, 0, 0}
    approach, instance, wing, playerX, playerY = 1444, nil, nil, 0.4, 0.45
    carried[18249] = 0
    quests, WhatNowCharacter = {{ id = offered.id, title = "Synthetic shared approach weekly", map = approach }}, nil
    event = boot()
    watchWeeklyPlan()
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Check dungeon entry" and currentPlan.current.item == 18249 and not currentPlan.current.point)
    SlashCmdList.WHATNOW("group access")
    assert(hud() == "Reach main gate" and cueDestination("E  Dire Maul main gate") and currentPlan.current.item == 272022)
    playerX = 0.59
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Find dungeon wing" and cueDestination("Dire Maul main gate"))
    playerX = 0.62
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Find dungeon wing" and not currentPlan.current.point, "Passing the outdoor approach does not turn the arrow back")
    instance, wing = 429, 35
    event("PLAYER_ENTERING_WORLD")
    assert(hud() == "Collect quest item" and cueDestination("Prince Tortheldrin") and currentPlan.current.item == 272021)
    instance, wing, counts[2] = nil, nil, 1
    event("PLAYER_ENTERING_WORLD")
    assert(hud() == "Check dungeon entry" and cueDestination("Dire Maul West"))

    offered, counts = variants[3], {1, 0, 0}
    approach, playerX, playerY = 1423, 0.4, 0.104
    quests, WhatNowCharacter = {{ id = offered.id, title = "Synthetic split gate weekly", map = approach }}, nil
    event = boot()
    watchWeeklyPlan()
    SlashCmdList.WHATNOW("goal dungeons")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Reach main gate" and cueDestination("W  Stratholme main gate") and currentPlan.current.item == 272024)
    SlashCmdList.WHATNOW("session 30")
    instance, wing = 329, 39
    event("PLAYER_ENTERING_WORLD")
    assert(hud() == "Check dungeon wing" and not currentPlan.current.point,
        "Stratholme's generic listing leaves a local verification step, with no asserted route")
    creature = 10813
    event("PLAYER_TARGET_CHANGED")
    assert(hud() == "Collect quest item" and currentPlan.current.item == 272025 and not currentPlan.current.point)
    creature = 10440
    event("PLAYER_TARGET_CHANGED")
    assert(hud() == "Collect quest item" and currentPlan.current.item == 272024)
    creature = nil
    event("PLAYER_TARGET_CHANGED")
    assert(hud() == "Check dungeon wing")
    print("PASS weekly shared outdoor gates keep access scoped and resolve shared instances with current creature evidence")

    local savedMap, savedTaxi, savedMapID, savedPrice = C_Map, C_TaxiMap, GetTaxiMapID, TaxiNodeCost
    local savedFaction, savedTypes, savedCash = UnitFactionGroup, Enum.FlightPathFaction, cash
    local departure, originID, landingID = 90130, 90131, 90132
    local gateMap, gateY, gateReadable, fare
    local origin = { nodeID = originID, name = "Synthetic flight master", faction = 0, isUndiscovered = false,
        position = { GetXY = function() return 0.5, 0.45 end } }
    local landing = { nodeID = landingID, name = "Synthetic weekly landing", faction = 0, isUndiscovered = false,
        position = { GetXY = function() return 0.4, gateY end } }
    Enum.FlightPathFaction = { Alliance = 2, Horde = 1, Neutral = 0 }
    UnitFactionGroup = function() return "Alliance" end
    GetTaxiMapID = function() return 90133 end
    TaxiNodeCost = function(slot) if slot == 6 then return fare end end
    C_Map = setmetatable({
        GetMapWorldSize = function(map)
            if map ~= gateMap or gateReadable then return 1000, 1000 end
        end,
        GetMapInfoAtPosition = function() end,
    }, { __index = savedMap })
    C_TaxiMap = {
        GetTaxiNodesForMap = function(map)
            if map == departure then return { origin } end
            if map == gateMap then return { landing } end
        end,
        GetAllTaxiNodes = function()
            return {
                { nodeID = originID, name = origin.name, state = Enum.FlightPathState.Current },
                { nodeID = landingID, name = landing.name, state = Enum.FlightPathState.Reachable, slotIndex = 6,
                    position = landing.position, useSpecialIcon = false, isMapLayerTransition = false },
            }
        end,
    }
    local gateCases = {
        { variant = 2, map = 1444, x = 0.59, y = 0.45, title = "Dire Maul main gate", direction = "E", key = true },
        { variant = 3, map = 1423, x = 0.261, y = 0.104, title = "Stratholme main gate", direction = "W" },
    }
    for _, gate in ipairs(gateCases) do
        offered, counts = variants[gate.variant], {1, 0, 0}
        gateMap, gateY, gateReadable, fare = gate.map, gate.y, true, 40
        approach, instance, wing, playerX, playerY, cash = departure, nil, nil, 0.4, 0.45, 1000
        quests, WhatNowCharacter = {{ id = offered.id, title = "Synthetic cross-zone weekly", map = gateMap }}, nil
        event = boot()
        watchWeeklyPlan()
        local occurrence = WhatNowCharacter.accepted[offered.id].key
        SlashCmdList.WHATNOW("goal dungeons")
        assert(hud() == "Prepare dungeon" and not namedFrame("WhatNowDirectionArrow"):IsShown())
        SlashCmdList.WHATNOW("group ready")
        if gate.key then
            assert(hud() == "Check dungeon entry" and not currentPlan.current.point)
            SlashCmdList.WHATNOW("group access")
        end
        local arrow = namedFrame("WhatNowDirectionArrow")
        assert(hud() == "Check flight" and cueDestination("E  " .. origin.name) and arrow:IsShown(),
            "A cross-zone weekly travel leg should point to a verified local flight master for " .. gate.title)
        assert(currentPlan.current.point.map == gateMap and currentPlan.current.item == offered.items[2])

        event("TAXIMAP_OPENED")
        local ledger = WhatNowCharacter.flight
        assert(hud() == "Take flight" and cueDestination(landing.name) and not arrow:IsShown())
        assert(ledger.reservation and ledger.reservation.point.map == gateMap and ledger.reservation.fare == 40)
        fare = 101
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Check route" and not arrow:IsShown() and not ledger.reservation)
        event("TAXIMAP_CLOSED")

        gateReadable = false
        event("ZONE_CHANGED_NEW_AREA")
        assert(not currentPlan.current.point and not arrow:IsShown())
        gateReadable, approach, playerY = true, gateMap, gateY
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Reach main gate" and cueDestination(gate.direction .. "  " .. gate.title) and arrow:IsShown())
        playerX = gate.x
        event("PLAYER_STOPPED_MOVING")
        assert(hud() == "Find dungeon wing" and cueDestination(gate.title) and not arrow:IsShown())

        approach, playerX, playerY = departure, 0.4, 0.45
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Check flight" and arrow:IsShown() and currentPlan.current.key == occurrence)
        assert(ledger.totalSpent == 0 and not WhatNowCharacter.progress[occurrence] and not detailsShown())
        event("GROUP_ROSTER_UPDATE")
        assert(hud() == "Prepare dungeon" and not arrow:IsShown() and not ledger.reservation)
        SlashCmdList.WHATNOW("group ready")
        if gate.key then SlashCmdList.WHATNOW("group access") end
        SlashCmdList.WHATNOW("session 30")
        assert(hud() == "Check dungeon time" and not arrow:IsShown() and not ledger.reservation)
    end
    C_Map, C_TaxiMap, GetTaxiMapID, TaxiNodeCost = savedMap, savedTaxi, savedMapID, savedPrice
    UnitFactionGroup, Enum.FlightPathFaction, cash = savedFaction, savedTypes, savedCash
    print("PASS cross-zone weekly travel follows verified departure, offer and gate without completing the objective")

    C_Item.GetItemCount = originalItemCount
    groups, instance, wing, playerX = 5, nil, nil, 0.4
    app.Planner.plan = originalPlan
    IsInInstance, GetInstanceInfo, GetServerTime = previousInside, previousInstance, previousServerTime
    C_EncounterJournal, C_Map.GetBestMapForUnit = previousJournal, previousBestMap
    C_Map.GetPlayerMapPosition, UnitGUID = previousPosition, previousGUID
end

do
    local previousState, previousQuests = WhatNowCharacter, quests
    local globals = {
        "C_Map", "C_QuestLog", "C_GameRules", "C_DateAndTime", "C_Timer", "C_GossipInfo", "GossipFrame", "C_Item",
        "Constants", "Enum", "GetNumGroupMembers", "GetTime", "GetServerTime", "GetPlayerFacing", "UnitGUID",
        "GetQuestLogRewardMoney",
    }
    local old = {}
    for _, name in ipairs(globals) do old[name] = _G[name] end
    local pix, questID, satchel = 227853, 96075, 271994
    local map, x, y, group = 1434, 0.18, 0.758, 0
    local now, server, reset = 500, 1800020000, 7 * 86400
    local week = server + now + 600 - reset
    local nativeMap, nativeX, missingRows, visible, npc
    local rows, wake = {}, nil
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
    }, { __index = old.C_Map })
    C_GameRules = { GetActiveGameMode = function() return 123 end, IsHardcoreActive = function() return false end }
    GetTime = function() return now end
    GetServerTime = function() return server + now end
    GetNumGroupMembers = function() return group end
    GetPlayerFacing = function() return 0 end
    GetQuestLogRewardMoney = function(id) if id == 953199 then return 400 end end
    C_DateAndTime = {
        GetWeeklyResetStartTime = function() return week end,
        GetSecondsUntilWeeklyReset = function() return week and week + reset - GetServerTime() end,
    }
    C_Timer = {
        After = function(seconds, callback) assert(seconds == 0) callback() end,
        NewTimer = function(delay, callback)
            local timer = { delay = delay, callback = callback }
            function timer:Cancel() if wake == self then wake = nil end end
            wake = timer
            return timer
        end,
    }
    Enum = setmetatable({ QuestFrequency = { Default = 0, Daily = 1, Weekly = 2 } }, { __index = old.Enum })
    Constants = setmetatable({ QuestLogConsts = { MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 25 } }, { __index = old.Constants })
    C_QuestLog = setmetatable({
        GetNumQuestLogEntries = function() return #quests, #quests + (missingRows or 0) end,
        GetInfo = function(index)
            local info = old.C_QuestLog.GetInfo(index)
            info.frequency = info.questID == questID and 2 or 0
            return info
        end,
        GetNextWaypoint = function(id)
            if id == questID then return nativeMap, nativeX, y end
            return map, x, y
        end,
        GetRequiredMoney = function() return 0 end,
        IsQuestTrivial = function(id) return id ~= questID end,
        GetQuestTagInfo = function() return nil end,
        GetQuestObjectives = function(id)
            if id ~= questID then return end
            local objectives = {}
            for index, target in ipairs(app.Quests.weeklyDungeon[id].targets) do
                objectives[index] = { text = "Synthetic weekly item " .. target.item .. ": 0/1", type = "item",
                    numRequired = 1, numFulfilled = 0, finished = false }
            end
            return objectives
        end,
    }, { __index = old.C_QuestLog })
    C_Item = setmetatable({
        GetItemNameByID = function(id) return "Synthetic weekly item " .. id end,
        GetItemIconByID = function(id) if id == satchel then return 610094 end end,
    }, { __index = old.C_Item })
    GossipFrame = { IsVisible = function() return visible end }
    C_GossipInfo = { GetAvailableQuests = function() return rows end }
    UnitGUID = function(unit) if unit == "npc" then return "Creature-0-1-2-3-" .. npc .. "-4" end end

    local weekly = { id = questID, title = "Synthetic In Demand", ready = true, map = map }
    local function start()
        quests, WhatNowCharacter = {}, nil
        local event = boot()
        SlashCmdList.WHATNOW("content pve")
        SlashCmdList.WHATNOW("session 30")
        return event
    end
    local event = start()
    local initial = hud()
    quests = {weekly}
    event("QUEST_ACCEPTED", questID)
    local missingNativeReturn = hud()
    assert(initial == "Find Pix Xizzix" and missingNativeReturn == "Return to Pix",
        "Expected weekly approach and return with no native coordinates. Got " .. initial .. " and " .. missingNativeReturn)

    event = start()
    local arrow = assert(namedFrame("WhatNowDirectionArrow"))
    local icon = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(arrow:IsShown() and icon.target.item == satchel and icon.art.texture == 610094 and not detailsShown())
    SlashCmdList.WHATNOW("details")
    local purpose
    for _, widget in ipairs(frames) do
        if type(widget.text) == "string" and widget.text:find("Undermine Satchel for collecting three dungeon items", 1, true) then
            purpose = true
        end
    end
    assert(purpose and detailsShown())
    SlashCmdList.WHATNOW("details")
    quests = {{ id = 953199, title = "Synthetic ready reward", ready = true }}
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest", "Keep a verified nearby reward ahead of a weekly offer check")
    quests = {}
    for index = 1, 25 do quests[index] = { id = 953200 + index, title = "Synthetic trivial quest", ready = false } end
    event("QUEST_LOG_UPDATE")
    assert(hud() == "No verified task" and not arrow:IsShown(), "A full visible log cannot take another weekly")
    quests = {}
    missingRows = 1
    event("QUEST_LOG_UPDATE")
    assert(hud() == "No verified task" and not arrow:IsShown(), "A partial log cannot prove this is a new pickup")
    missingRows, group = 0, 2
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "No verified task")
    group, x = 0, 0.57
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "No verified task")
    local oldWindow = week
    x, week = 0.18, nil
    event("QUEST_LOG_UPDATE")
    assert(hud() == "No verified task")
    week = oldWindow
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() == "Check PvP options")
    SlashCmdList.WHATNOW("content pve")
    assert(hud() == "Find Pix Xizzix")

    visible, npc, rows = true, 1, {{ questID = 83934, title = "Another offer", frequency = 0 }}
    event("GOSSIP_SHOW")
    visible = false
    event("GOSSIP_CLOSED")
    assert(hud() == "Find Pix Xizzix", "Another NPC's pane leaves the Pix check available")
    visible, npc = true, pix
    event("GOSSIP_SHOW")
    visible = false
    event("GOSSIP_CLOSED")
    assert(hud() == "No verified task" and wake.delay == 603, "An empty weekly pane rechecks after the known reset")
    local timer = wake
    now, week = now + timer.delay, week + reset
    timer.callback()
    assert(hud() == "Find Pix Xizzix")

    x = 0.284
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Check weekly offer" and not arrow:IsShown())
    visible, rows = true, {{ questID = questID, title = weekly.title, frequency = 2 }}
    event("GOSSIP_SHOW")
    assert(hud() == "Accept quest" and icon.target.item == satchel and not WhatNowCharacter.accepted[questID])
    weekly.ready, quests = false, {weekly}
    visible = false
    event("GOSSIP_CLOSED")
    event("QUEST_ACCEPTED", questID)
    local accepted = WhatNowCharacter.accepted[questID].key
    assert(hud() == "Check dungeon time" and not WhatNowCharacter.progress[accepted],
        "The offer check cannot make a new dungeon fit the session")
    weekly.ready, x, nativeMap, nativeX = true, 0.18, 90002, 0.6
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and not arrow:IsShown())
    nativeMap = map
    event("QUEST_POI_UPDATE")
    assert(hud() == "Go to destination" and arrow:IsShown(), "A current matching native point has priority")
    nativeMap, nativeX = nil, nil
    event("QUEST_POI_UPDATE")
    assert(hud() == "Return to Pix" and arrow:IsShown() and icon.target.item == satchel)
    x = 0.284
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Turn in quest" and not arrow:IsShown() and not WhatNowCharacter.progress[accepted])
    quests = {}
    event("QUEST_TURNED_IN", questID, 0, 0)
    assert(WhatNowCharacter.progress[accepted].client and hud() == "No verified task")
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.progress[accepted].client, "Rollback keeps the earned weekly receipt")
        event = boot()
        assert(hud() == "No verified task", "The current completed week stays quiet after upgrade and reload")
    end
    week, now = week + reset, now + reset
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check weekly offer")

    WhatNowCharacter, quests = previousState, previousQuests
    for _, name in ipairs(globals) do _G[name] = old[name] end
    print("PASS Pix weekly offer and ready return use the local approach and show the satchel")
end

do
    local globals = {
        "C_Map", "C_CurrencyInfo", "C_Container", "C_Item", "C_EquipmentSet", "C_MerchantFrame", "C_TooltipInfo", "C_DateAndTime",
        "MerchantFrame", "ItemLocation", "Enum", "UnitGUID", "GetInventorySlotInfo", "GetInventoryItemLink",
        "GetMerchantNumItems", "GetMerchantItemLink", "GetMerchantItemCostInfo", "GetMerchantItemCostItem",
        "CanAffordMerchantItem", "BuyMerchantItem", "GetNumGroupMembers", "GetServerTime", "C_QuestLog", "GetQuestLogRewardMoney",
        "IsInInstance", "GetNumLootItems", "GetLootSlotType", "GetLootSlotInfo", "GetPlayerFacing",
    }
    local old, savedState, savedQuests, savedClass = {}, WhatNowCharacter, quests, class
    for _, name in ipairs(globals) do old[name] = _G[name] end
    local map, x, balance, cap, earnedMax = 1434, 0.184, 165, 165, false
    local vendor, currency, visible, space, canBuy = 227853, 3469, false, 1, true
    local terms, stock, price, purse, usable = 1, -1, 0, 75, true
    local duplicate, categorized, owned, trackedSet, tooltipCost, restricted = false, false, nil, false, false, false
    local unique, bankCopy = false, false
    local slot, sales, identity, quotedVariant = "INVTYPE_CLOAK", 0, 3469, 0
    local item, current, raw = 953501, 953502, 953503
    local weekly = 96075
    local stamina, required, worn = 7, 60, {}
    local function itemLink(id, variant)
        return "|Hitem:" .. id .. ":" .. (variant or 0) .. "|h[Synthetic equipment]|h"
    end
    local function linkID(link)
        local _, id = app.Gear.itemReference(link)
        return id
    end
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, 0.758 end } end,
    }, { __index = old.C_Map })
    C_CurrencyInfo = { GetCurrencyInfo = function(id)
        if id == currency then
            return { currencyID = identity, quantity = balance, discovered = true, isAccountWide = false,
                maxQuantity = cap, useTotalEarnedForMaxQty = earnedMax }
        end
    end }
    C_DateAndTime = nil
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local row = old.C_QuestLog.GetInfo(index)
            row.frequency = row.questID == weekly and 2 or 0
            return row
        end,
        GetNextWaypoint = function() return map, x, 0.758 end,
        IsQuestTrivial = function() return true end,
        GetQuestTagInfo = function() return nil end,
    }, { __index = old.C_QuestLog })
    GetQuestLogRewardMoney = function() return 400 end
    Enum = setmetatable({ BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 },
        TooltipDataType = { Currency = 4, Item = 0 } }, { __index = old.Enum })
    ItemLocation = { CreateFromEquipmentSlot = function(_, index) return { index = index } end }
    local slots = { BackSlot = 15, Finger0Slot = 11, Finger1Slot = 12 }
    GetInventorySlotInfo = function(key) return slots[key] end
    GetInventoryItemLink = function(_, index) return worn[index] end
    C_Item = setmetatable({
        GetItemCount = function(id, bank)
            if (owned and linkID(owned) == id) or (bank and bankCopy and id == item) then return 1 end
            return 0
        end,
        GetItemInfoInstant = function(link) return linkID(link), nil, nil, slot end,
        GetItemInfo = function(link)
            local id = linkID(link)
            if id then
                return id == item and "Synthetic Real gear" or "Synthetic worn gear", link, nil, nil, required,
                    nil, nil, nil, slot, nil, nil, nil, nil, nil, nil, nil, false
            end
        end,
        GetItemStats = function(link)
            return { ITEM_MOD_STAMINA_SHORT = linkID(link) == item and stamina or 5 }
        end,
        IsEquippableItem = function(link) return linkID(link) ~= nil end,
        IsUsableItem = function() return usable end,
        DoesItemExist = function(location) return restricted and secret or worn[location.index] ~= nil end,
        GetItemUniquenessByID = function() if categorized then return true, "Shared", 1, 5 end return unique end,
        GetItemIconByID = function() return 134501 end,
    }, { __index = old.C_Item })
    C_EquipmentSet = {
        CanUseEquipmentSets = function() return true end,
        GetEquipmentSetIDs = function() return trackedSet and {1} or {} end,
        GetItemIDs = function() return {current} end,
    }
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 4 or 0 end,
        GetContainerItemID = function(bag, index) if bag == 0 and index == 1 then return linkID(owned) end end,
        GetContainerItemLink = function(bag, index) if bag == 0 and index == 1 then return owned end end,
        GetContainerNumFreeSlots = function(bag) return bag == 0 and space or 0, 0 end,
    }
    UnitGUID = function(unit) if unit == "npc" then return "Creature-0-1-2-3-" .. vendor .. "-4" end end
    GetNumGroupMembers, GetServerTime = function() return 0 end, function() return 1800020000 end
    MerchantFrame = { IsVisible = function() return visible end }
    GetMerchantNumItems = function() return duplicate and 2 or 1 end
    GetMerchantItemLink = function() return itemLink(item, quotedVariant) end
    GetMerchantItemCostInfo = function() return terms end
    GetMerchantItemCostItem = function()
        return 133799, purse, not tooltipCost and "|Hcurrency:" .. identity .. "|h[Synthetic currency]|h" or nil
    end
    C_TooltipInfo = { GetMerchantCostItem = function() return { type = 4, id = identity } end }
    CanAffordMerchantItem = function() return canBuy end
    BuyMerchantItem = function() sales = sales + 1 end
    C_MerchantFrame = { GetItemInfo = function()
        return { price = price, stackCount = 1, numAvailable = stock,
            isPurchasable = true, isUsable = usable, hasExtendedCost = true }
    end }
    WhatNowCharacter, quests = nil, {}
    local event = boot()
    SlashCmdList.WHATNOW("content pve")
    assert(hud() == "Find Pix Xizzix" and namedFrame("WhatNowDirectionArrow"):IsShown(),
        "A confirmed full Real wallet should give a nearby endgame character a route to Pix")
    balance = 164
    event("CURRENCY_DISPLAY_UPDATE", currency)
    assert(hud() ~= "Find Pix Xizzix")
    balance, earnedMax = 165, true
    event("CURRENCY_DISPLAY_UPDATE", currency)
    assert(hud() ~= "Find Pix Xizzix", "A lifetime earning cap is not a holding limit")
    balance, earnedMax = secret, false
    event("CURRENCY_DISPLAY_UPDATE", currency)
    assert(hud() ~= "Find Pix Xizzix")
    balance, x = 165, 0.6
    event("PLAYER_STOPPED_MOVING")
    assert(hud() ~= "Find Pix Xizzix")
    x = 0.284
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Review Real gear" and not namedFrame("WhatNowDirectionArrow"):IsShown())
    SlashCmdList.WHATNOW("goal unlocks")
    assert(hud() ~= "Review Real gear")
    SlashCmdList.WHATNOW("goal auto")
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() ~= "Review Real gear")
    SlashCmdList.WHATNOW("content pve")

    local plan, makePlan = nil, app.Planner.plan
    app.Planner.plan = function(...)
        plan = makePlan(...)
        return plan
    end
    local function compare()
        assert(hud() == "Compare Real gear" and not detailsShown(), "A current pure Real offer has one review cue")
        return plan.reservations.undermineReals
    end
    local function hideOffer()
        event("MERCHANT_UPDATE")
        assert(hud() ~= "Compare Real gear", "An unconfirmed offer cannot spend Reals in Auto")
    end
    visible, vendor = true, 12
    event("MERCHANT_SHOW")
    assert(hud() ~= "Compare Real gear")
    vendor = 227853
    event("MERCHANT_UPDATE")
    assert(compare() == purse and not plan.reservations.cash and WhatNowCharacter.current == "undermine-real-vendor")
    local icon = namedFrame("WhatNowObjectiveIcon")
    assert(icon.target.item == item and icon.art.texture == 134501 and not namedFrame("WhatNowDirectionArrow"):IsShown())
    SlashCmdList.WHATNOW("details")
    local details
    for _, widget in ipairs(frames) do
        if type(widget.text) == "string" and widget.text:find("75 Tarnished Undermine Reals. You have 165.", 1, true)
            and widget.text:find("Stamina +7", 1, true) then details = true end
    end
    assert(details and detailsShown())
    SlashCmdList.WHATNOW("details")
    for _, classToken in ipairs(app.Pack.classes) do
        class = classToken
        event("MERCHANT_UPDATE")
        assert(compare() == purse)
    end
    quests = {{ id = 953504, title = "Synthetic ready reward", ready = true }}
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest", "A ready local reward retains priority over equipment comparison")
    local savedRoutine = WhatNowCharacter.current
    quests = {}
    event("QUEST_LOG_UPDATE")
    assert(compare() == purse and WhatNowCharacter.current == savedRoutine)
    terms = 2
    hideOffer()
    terms, price = 1, 1
    hideOffer()
    price, duplicate = 0, true
    hideOffer()
    duplicate, stock = false, 0
    hideOffer()
    stock, identity = -1, 1792
    hideOffer()
    identity, tooltipCost, restricted = currency, true, true
    hideOffer()
    restricted, usable = false, false
    hideOffer()
    usable, categorized = true, true
    hideOffer()
    categorized, unique, bankCopy = false, true, true
    hideOffer()
    unique, bankCopy, space = false, false, 0
    hideOffer()
    space, canBuy = 1, false
    hideOffer()
    canBuy, balance = true, 74
    event("CURRENCY_DISPLAY_UPDATE", currency)
    assert(hud() ~= "Compare Real gear" and not plan.reservations.undermineReals)
    SlashCmdList.WHATNOW("goal gear")
    assert(compare() == nil)
    SlashCmdList.WHATNOW("goal auto")
    balance = 125
    event("CURRENCY_DISPLAY_UPDATE", currency)
    assert(compare() == purse)
    worn[15] = itemLink(current)
    event("PLAYER_EQUIPMENT_CHANGED", 15)
    assert(compare() == purse, "A supported gain with no reported stat loss can justify a purchase")
    trackedSet = true
    hideOffer()
    trackedSet, stamina = false, 4
    hideOffer()
    stamina, worn[15], slot = 7, nil, "INVTYPE_FINGER"
    worn[11], worn[12] = itemLink(current), itemLink(raw)
    event("PLAYER_EQUIPMENT_CHANGED", 11)
    assert(compare() == purse and WhatNowCharacter.undermineGearItems[item].slot == slot)

    visible, balance = false, 50
    event("MERCHANT_CLOSED")
    event = boot()
    assert(hud() ~= "Review carried gear", "A balance change never proves possession")
    owned = itemLink(item, 8)
    event("BAG_UPDATE_DELAYED")
    assert(hud() ~= "Review carried gear", "Only the matched carried variant advances the suggestion")
    owned = itemLink(item)
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review carried gear" and not detailsShown() and sales == 0)
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.undermineGearItems[item].slot == slot, "Rollback preserves the saved suggestion")
        event = boot()
        assert(hud() == "Review carried gear")
    end
    worn[11], owned = owned, nil
    event("PLAYER_EQUIPMENT_CHANGED", 11)
    assert(hud() ~= "Review carried gear" and not WhatNowCharacter.undermineGearItems[item] and sales == 0)

    worn[11], balance, visible = itemLink(current), 20, true
    SlashCmdList.WHATNOW("goal gear")
    event("MERCHANT_SHOW")
    assert(compare() == nil)
    SlashCmdList.WHATNOW("pin")
    visible, x = false, 0.55
    event("MERCHANT_CLOSED")
    assert(hud() == "Earn Undermine Reals", "A pinned native quote must still guide the item after the merchant closes")
    local pin = WhatNowCharacter.pinned
    local picked = assert(WhatNowCharacter.undermineTarget)
    assert(pin == "undermine-real:" .. item and picked.price == 75 and picked.reference == "item:" .. item .. ":0")
    local receipt = pin .. ":acquired:" .. picked.reference
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.pinned == pin and WhatNowCharacter.undermineTarget.price == 75)
    end
    event = boot()
    assert(hud() == "Earn Undermine Reals" and WhatNowCharacter.pinned == pin)
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() ~= "Earn Undermine Reals" and WhatNowCharacter.pinned == pin)
    SlashCmdList.WHATNOW("content pve")

    SlashCmdList.WHATNOW("session 30")
    local snapshot = app.Forever.capture(128, WhatNowCharacter.prefs)
    app.Character.capture(snapshot, WhatNowCharacter, {})
    local knownDungeon = { key = "test:dungeon", title = "Synthetic confirmed boss", goal = "dungeons",
        content = "pve", phase = "objectives", priority = 4, dungeonVisit = { encounter = 3069, boss = "General Drakkisath" },
        sessionWork = "dungeon", dungeonBudget = 1500, reason = "The selected boss is in your party route.",
        dungeonTiming = { count = 3, minimum = 1200, maximum = 1380, expiresAt = snapshot.serverTime + 3600 },
    }
    local candidates = { knownDungeon }
    app.Gear.followPinnedReal(WhatNowCharacter, snapshot, candidates)
    local measured = app.Planner.plan(WhatNowCharacter, snapshot, candidates)
    assert(measured.current == knownDungeon and knownDungeon.realFunding == pin
        and knownDungeon.reason:find("This encounter can award Reals", 1, true))
    knownDungeon.dungeonBudget, knownDungeon.dungeonTiming.maximum = 1800, 1680
    local shortWindow = app.Planner.plan(WhatNowCharacter, snapshot, candidates)
    assert(shortWindow.current and shortWindow.current.key == pin, "The funding route must fit the play window")
    SlashCmdList.WHATNOW("session auto")

    C_DateAndTime = { GetWeeklyResetStartTime = function() return GetServerTime() - 300 end }
    Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2 }
    quests = {{ id = weekly, title = "Synthetic In Demand", ready = true }}
    event("QUEST_ACCEPTED", weekly)
    assert(hud() == "Turn in quest" and WhatNowCharacter.current == WhatNowCharacter.accepted[weekly].key,
        "The ready native weekly should help fund the chosen item")
    quests = {}
    event("QUEST_TURNED_IN", weekly, 0, 0)
    assert(hud() == "Earn Undermine Reals" and not WhatNowCharacter.progress[receipt],
        "The satchel hand-in alone never funds or acquires the item")

    local inside, shownCurrency, locked = true, 1792, false
    IsInInstance = function() return inside, inside and "party" or "none" end
    Enum.LootSlotType = { Currency = 3 }
    GetNumLootItems, GetLootSlotType = function() return 1 end, function() return 3 end
    GetLootSlotInfo = function() return 1, "Synthetic currency", 1, shownCurrency, 0, locked end
    event("ZONE_CHANGED_NEW_AREA")
    event("LOOT_OPENED")
    assert(hud() == "Earn Undermine Reals", "An unrelated currency slot cannot become a Real cue")
    shownCurrency, locked = currency, true
    event("LOOT_OPENED")
    assert(hud() == "Earn Undermine Reals", "Locked currency remains unavailable")
    locked = false
    event("LOOT_OPENED")
    assert(hud() == "Loot Reals")
    event("LOOT_SLOT_CLEARED", 1)
    assert(hud() == "Earn Undermine Reals" and not WhatNowCharacter.progress[receipt])
    event("LOOT_CLOSED")
    assert(hud() == "Earn Undermine Reals", "Closing loot cannot fund the target without a new wallet observation")
    local previousFlight = assert(WhatNowCharacter.flight)
    inside, balance = false, 75
    GetPlayerFacing = function() return 0 end
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Find Pix Xizzix" and namedFrame("WhatNowDirectionArrow"):IsShown())
    assert(WhatNowCharacter.flight == previousFlight, "Keep the existing allowance across the funding route")
    WhatNowCharacter.flight = nil
    event("PLAYER_STOPPED_MOVING")
    assert(WhatNowCharacter.flight.intent == receipt, "A fresh allowance is tied to the exact item receipt")
    x, visible, quotedVariant = 0.284, true, 8
    event("MERCHANT_SHOW")
    assert(hud() == "Check Real offer" and not WhatNowCharacter.progress[receipt])
    quotedVariant, purse = 0, 90
    event("MERCHANT_UPDATE")
    assert(hud() == "Compare Real gear" and WhatNowCharacter.undermineTarget.price == 90)
    visible = false
    event("MERCHANT_CLOSED")
    assert(hud() == "Earn Undermine Reals")
    balance = 120
    event("CURRENCY_DISPLAY_UPDATE", currency)
    assert(hud() == "Review Real offer" and not WhatNowCharacter.progress[receipt])
    owned = itemLink(item, 8)
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review Real offer" and not WhatNowCharacter.progress[receipt])
    owned = itemLink(item)
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review carried gear" and WhatNowCharacter.progress[receipt].client)
    worn[11], owned = owned, nil
    event("PLAYER_EQUIPMENT_CHANGED", 11)
    assert(not WhatNowCharacter.pinned and not WhatNowCharacter.undermineTarget and sales == 0)
    print("PASS pinned Real upgrade, live funding and loot checks, fresh quote, exact acquisition and rollback")

    WhatNowCharacter, quests, class = savedState, savedQuests, savedClass
    for _, name in ipairs(globals) do _G[name] = old[name] end
    print("PASS Pix Real gear visit, exact live quote, protected comparisons and carried or equipped evidence")
end

do
    local globals = {
        "C_Map", "C_GameRules", "C_PvP", "C_CurrencyInfo", "C_Item", "C_Container", "C_EquipmentSet", "C_MerchantFrame",
        "Enum", "ItemLocation", "MerchantFrame", "UnitGUID", "UnitFactionGroup", "GetPlayerFacing", "GetNumGroupMembers",
        "GetMaxBattlefieldID", "GetNumBattlegroundTypes", "GetBattlefieldStatus", "GetInventorySlotInfo", "GetInventoryItemLink",
        "GetMerchantNumItems", "GetMerchantItemLink", "GetMerchantItemCostInfo", "GetMerchantItemCostItem",
        "CanAffordMerchantItem", "BuyMerchantItem", "GetCurrentArenaSeason", "GetServerTime", "IsInInstance", "GetRealZoneText",
    }
    local old, saved, savedQuests, savedCash, savedClass = {}, WhatNowCharacter, quests, cash, class
    for _, name in ipairs(globals) do old[name] = _G[name] end
    local classItems = { DRUID = 272461, HUNTER = 272483, MAGE = 272454, PALADIN = 272721, PRIEST = 272567,
        ROGUE = 272465, SHAMAN = 272497, WARLOCK = 272551, WARRIOR = 272579 }
    local boots, wornItem, worn, owned = 272496, 990301, nil, nil
    local item, primaryIndex, coin, stock, terms = classItems.HUNTER, 105, 0, -1, 2
    local mark, marks, darkMarks, bankCopy = 20558, 10, 1, false
    local map, x, y, vendor, faction = 1453, 0.64, 0.670, 12777, "Alliance"
    local honor, cap, earnedMax, visible, usable, equipable, protected = 25000, 25000, false, false, true, true, false
    local duplicates, wornSet, rareQuality, freeSlots, queue, highReads, writes = false, nil, 3, 1, "none", 0, 0
    local wornStamina = 8
    local season, mode, inside, requiredMarks, showBootOffer = 1, 123, false, 10, true
    local gulch = { battlegroundID = 2, name = "Warsong Gulch", canEnter = true, isRandom = false, isTrainingGround = false }
    local options = { gulch }
    local function link(id, variant) return "|Hitem:" .. id .. ":" .. (variant or 0) .. "|h[Test armor]|h" end
    local function itemID(value) local _, id = app.Gear.itemReference(value) return id end
    local function kind(id) return id == boots and "INVTYPE_FEET" or "INVTYPE_WRIST" end
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
    }, { __index = old.C_Map })
    C_GameRules = setmetatable({ IsHardcoreActive = function() return false end, GetActiveGameMode = function() return mode end },
        { __index = old.C_GameRules })
    C_PvP = {
        IsBattleground = function() return inside end,
        IsMatchActive = function() return inside end,
        GetBattlegroundInfo = function(index) return options[index] end,
    }
    GetMaxBattlefieldID, GetNumBattlegroundTypes = function() return 1 end, function() return #options end
    GetBattlefieldStatus = function() return queue, "Warsong Gulch" end
    GetCurrentArenaSeason = function() return season end
    GetServerTime = function() return 1800020000 end
    IsInInstance = function() return inside, inside and "pvp" or "none" end
    GetRealZoneText = function() return inside and "Warsong Gulch" or "Synthetic capital" end
    GetNumGroupMembers, GetPlayerFacing = function() return 0 end, function() return 0 end
    UnitFactionGroup = function() return faction end
    UnitGUID = function(unit) if unit == "npc" then return "Creature-0-1-2-3-" .. vendor .. "-4" end end
    C_CurrencyInfo = { GetCurrencyInfo = function(id)
        if id == 1792 then return { quantity = honor, maxQuantity = cap, useTotalEarnedForMaxQty = earnedMax } end
    end }
    Enum = setmetatable({ BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 } }, { __index = old.Enum })
    ItemLocation = { CreateFromEquipmentSlot = function(_, index) return { index = index } end }
    local inventory = { WristSlot = 9, FeetSlot = 8 }
    GetInventorySlotInfo = function(slot) return inventory[slot] end
    GetInventoryItemLink = function(_, index) if index == 9 then return worn end end
    C_Item = setmetatable({
        GetItemCount = function(id, includeBank)
            if id == 20558 or id == 20560 then return marks end
            if id == 274895 then return darkMarks end
            if id == item then return (owned or (includeBank and bankCopy)) and 1 or 0 end
            return 0
        end,
        GetItemInfoInstant = function(value)
            local id = itemID(value)
            if id == item or id == boots or id == wornItem then return id, nil, nil, kind(id) end
        end,
        GetItemInfo = function(value)
            local id = itemID(value)
            if not id then return end
            local set = id == wornItem and wornSet or nil
            if id == item then set = 546 end
            return "Synthetic armor " .. id, value, id == item and rareQuality or 3, 60, 55, "Armor", nil, 1,
                kind(id), nil, nil, nil, nil, nil, nil, set, false
        end,
        IsUsableItem = function() return usable end,
        IsEquippableItem = function() return equipable end,
        GetItemStats = function(value)
            return { ITEM_MOD_STAMINA_SHORT = itemID(value) == wornItem and wornStamina or 16 }
        end,
        DoesItemExist = function(location) return location.index == 9 and worn ~= nil end,
        GetItemUniquenessByID = function() return true end,
        GetItemIconByID = function() return 134501 end,
    }, { __index = old.C_Item })
    C_EquipmentSet = {
        CanUseEquipmentSets = function() return true end,
        GetEquipmentSetIDs = function() return protected and {1} or {} end,
        GetItemIDs = function() return {wornItem} end,
    }
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and 4 or 0 end,
        GetContainerItemID = function(bag, slot) if bag == 0 and slot == 1 and owned then return itemID(owned) end end,
        GetContainerItemLink = function(bag, slot) if bag == 0 and slot == 1 then return owned end end,
        GetContainerNumFreeSlots = function(bag) return bag == 0 and freeSlots or 0, 0 end,
    }
    MerchantFrame = { IsVisible = function() return visible end }
    GetMerchantNumItems = function() return 120 end
    GetMerchantItemLink = function(index)
        if index > 80 then highReads = highReads + 1 end
        if index == primaryIndex or (index == 120 and duplicates) then return link(item) end
        if index == 119 and showBootOffer then return link(boots) end
    end
    GetMerchantItemCostInfo = function(index) return index == primaryIndex and terms or 2 end
    GetMerchantItemCostItem = function(index, term)
        local isBoots = index == 119
        if term == 1 then return 134501, isBoots and 10 or requiredMarks, link(isBoots and 274895 or mark) end
        return 134501, isBoots and 7500 or 4500, "|Hcurrency:1792|h[Honor]|h"
    end
    C_MerchantFrame = { GetItemInfo = function(index)
        return { price = index == primaryIndex and coin or 0, numAvailable = stock, stackCount = 1,
            isPurchasable = true, isUsable = usable, hasExtendedCost = true }
    end }
    CanAffordMerchantItem, BuyMerchantItem = function() return true end, function() writes = writes + 1 end

    WhatNowCharacter, quests, cash, class = nil, {}, 500, "HUNTER"
    local event = boot()
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() == "Find armor vendor" and select(2, hud()) == "Captain Dirgehammer"
        and namedFrame("WhatNowDirectionArrow"):IsShown(), "At the Honor limit, PvP Auto should suggest the reviewed local armor vendor")
    earnedMax = true
    event("CURRENCY_DISPLAY_UPDATE", 1792)
    assert(hud() ~= "Find armor vendor", "A lifetime-earned limit does not justify an armor detour")
    earnedMax = false
    SlashCmdList.WHATNOW("session 30")
    assert(hud() ~= "Find armor vendor", "The short window keeps an unmeasured merchant detour nearby")
    SlashCmdList.WHATNOW("session auto")
    x, visible, vendor = 0.759, true, 12781
    event("MERCHANT_SHOW")
    assert(hud() ~= "Compare PvP armor", "An accessory merchant does not authorize an armor offer")
    vendor = 12777

    local plan, makePlan = nil, app.Planner.plan
    app.Planner.plan = function(...) plan = makePlan(...) return plan end
    local icon = namedFrame("WhatNowObjectiveIcon")
    event("MERCHANT_UPDATE")
    assert(hud() == "Compare PvP armor" and icon.target.item == item and not detailsShown()
        and plan.reservations.pvpHonor == 4500 and plan.reservations["bag:20558"] == 10 and not plan.reservations.cash)
    local before = highReads
    event("PLAYER_MONEY")
    assert(highReads - before <= 4, "A wallet refresh must reuse the large native offer index")
    for _, token in ipairs(app.Pack.classes) do
        class, item = token, classItems[token]
        event("MERCHANT_FILTER_ITEM_UPDATE")
        assert(icon.target.item == item and plan.reservations["bag:20558"] == 10)
    end
    class, item, primaryIndex = "HUNTER", classItems.HUNTER, 117
    event("MERCHANT_FILTER_ITEM_UPDATE")
    assert(icon.target.item == item and plan.reservations.pvpHonor == 4500, "A changed filter refreshes the exact offer location")
    SlashCmdList.WHATNOW("keep 20558 1")
    assert(not plan.reservations.pvpHonor and hud() == "Compare PvP armor")
    SlashCmdList.WHATNOW("details")
    local reason
    for _, widget in ipairs(frames) do
        if type(widget.text) == "string" and widget.text:find("Stamina +16", 1, true)
            and widget.text:find("You are 1 short on Warsong Gulch marks", 1, true) then reason = true end
    end
    assert(reason and detailsShown())
    SlashCmdList.WHATNOW("details")
    darkMarks = 10
    event("BAG_UPDATE_DELAYED")
    assert(icon.target.item == boots and plan.reservations["bag:274895"] == 10, "A current affordable piece beats the blocked offer")
    SlashCmdList.WHATNOW("keep 20558 0")
    darkMarks = 1

    worn = link(wornItem)
    event("PLAYER_EQUIPMENT_CHANGED", 9)
    assert(icon.target.item == item and plan.reservations.pvpHonor == 4500, "An improving piece can start a set in a non-set slot")
    protected = true
    event("EQUIPMENT_SETS_CHANGED")
    assert(not plan.reservations["bag:20558"])
    protected, wornSet = false, 9903
    event("PLAYER_EQUIPMENT_CHANGED", 9)
    assert(not plan.reservations["bag:20558"], "A new item cannot silently lose a worn set")
    wornSet, wornStamina = nil, 18
    event("PLAYER_EQUIPMENT_CHANGED", 9)
    assert(not plan.reservations["bag:20558"], "The current offer cannot silently lose equipped Stamina")
    wornStamina, stock = 8, 0
    event("MERCHANT_UPDATE")
    assert(not plan.reservations.pvpHonor)
    stock, duplicates = -1, true
    event("MERCHANT_UPDATE")
    assert(not plan.reservations["bag:20558"], "Ambiguous duplicate rows cannot reserve a price")
    duplicates, mark = false, 2589
    event("MERCHANT_UPDATE")
    assert(not plan.reservations["bag:2589"], "A different item cannot be treated as a battleground mark")
    mark, equipable = 20558, false
    event("MERCHANT_UPDATE")
    assert(hud() ~= "Compare PvP armor")
    equipable, rareQuality, bankCopy = true, 4, false
    event("MERCHANT_UPDATE")
    assert(not plan.reservations.pvpHonor)
    rareQuality, bankCopy, freeSlots = 3, true, 1
    event("MERCHANT_UPDATE")
    assert(not plan.reservations.pvpHonor, "An already-owned unique bank copy blocks duplicate purchase guidance")
    bankCopy, freeSlots, coin = false, 0, 120
    event("MERCHANT_UPDATE")
    assert(not plan.reservations.pvpHonor)
    freeSlots = 1
    SlashCmdList.WHATNOW("gearbudget 100")
    assert(not plan.reservations.cash)
    SlashCmdList.WHATNOW("gearbudget 120")
    SlashCmdList.WHATNOW("reserve 400")
    assert(not plan.reservations.cash)
    SlashCmdList.WHATNOW("reserve 300")
    assert(plan.reservations.cash == 120 and plan.reservations["bag:20558"] == 10)
    queue = "confirm"
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Review match invite" and not plan.reservations.pvpHonor)
    queue, faction, map, x, y, vendor, coin = "none", "Horde", 1454, 0.372, 0.647, 12792, 0
    event("MERCHANT_UPDATE")
    assert(hud() == "Compare PvP armor" and select(2, hud()) == "Lady Palanseer")
    map = nil
    event("MERCHANT_UPDATE")
    assert(hud() == "Compare PvP armor" and plan.reservations.pvpHonor == 4500
        and not namedFrame("WhatNowDirectionArrow"):IsShown(),
        "An open faction armor quartermaster can supply its current rare offer inside the hall")
    map = 1454
    SlashCmdList.WHATNOW("content both")
    assert(hud() == "Compare PvP armor" and plan.reservations.pvpHonor == 4500)
    SlashCmdList.WHATNOW("content pve")
    assert(hud() ~= "Compare PvP armor")
    SlashCmdList.WHATNOW("content pvp")

    local savedOffer = WhatNowCharacter.pvpArmorItem
    visible, honor = false, 20500
    event("MERCHANT_CLOSED")
    assert(hud() ~= "Review carried armor", "A currency decrease does not establish possession")
    event = boot()
    owned = link(item, 8)
    event("BAG_UPDATE_DELAYED")
    assert(hud() ~= "Review carried armor", "An unrelated variant cannot advance the purchase")
    owned = link(item)
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review carried armor" and not detailsShown() and writes == 0)
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.pvpArmorItem == savedOffer, "Rollback retains the observed variant record")
        event = boot()
        assert(hud() == "Review carried armor")
    end
    worn, owned = owned, nil
    event("PLAYER_EQUIPMENT_CHANGED", 9)
    assert(hud() ~= "Review carried armor" and writes == 0)
    print("PASS current Honor armor offers, nine classes, both capitals and exact carried acquisition")

    local valley = { battlegroundID = 1, name = "Alterac Valley", canEnter = true,
        isRandom = false, isTrainingGround = false, isHoliday = false }
    local islands = { battlegroundID = 1157, name = "Darkspear Islands", canEnter = true,
        isRandom = false, isTrainingGround = false, isHoliday = true }
    options = { valley, gulch, islands }
    map, faction, vendor, x, y = 1453, "Alliance", 12777, 0.759, 0.670
    honor, marks, worn, owned, visible, showBootOffer = 5000, 4, nil, nil, true, false
    CanAffordMerchantItem = function() return honor >= 4500 and marks >= requiredMarks end
    WhatNowCharacter = nil
    event = boot()
    SlashCmdList.WHATNOW("content pvp")
    event("MERCHANT_SHOW")
    assert(hud() == "Compare PvP armor" and not WhatNowCharacter.pvpArmorItem)
    visible = false
    event("MERCHANT_CLOSED")
    assert(hud() == "Find Battlemaster" and select(2, hud()) == "Elfarran"
        and namedFrame("WhatNowObjectiveIcon").target and namedFrame("WhatNowObjectiveIcon").target.item == item,
        "The remembered armor should guide the matching mark queue after closing the merchant")
    local pursuit = WhatNowCharacter.pvpArmorTarget
    assert(pursuit.mark == 20558 and pursuit.quantity == 10 and pursuit.season == 1 and pursuit.mode == 123)
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.pvpArmorTarget == pursuit, "Rollback preserves the prior scope and planning terms")
    end
    event = boot()
    assert(hud() == "Find Battlemaster" and select(2, hud()) == "Elfarran" and not detailsShown())
    SlashCmdList.WHATNOW("keep 20558 2")
    marks = 7
    event("BAG_UPDATE_DELAYED")
    SlashCmdList.WHATNOW("details")
    local targetNote
    for _, widget in ipairs(frames) do
        if type(widget.text) == "string" and widget.text:find("You are 5 short on Warsong Gulch marks", 1, true)
            and widget.text:find("Last checked at Captain Dirgehammer", 1, true) then targetNote = true end
    end
    assert(targetNote and detailsShown())
    SlashCmdList.WHATNOW("details")
    gulch.canEnter, map = secret, 1446
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check PvP options", "An unrelated available queue cannot stand in for unreadable mark eligibility")
    map, x, y = 1453, 0.806, 0.394
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check PvP queue" and select(2, hud()) == "Elfarran", "A reviewed local check remains available")
    gulch.canEnter = true
    SlashCmdList.WHATNOW("session 30")
    event("BATTLEFIELDS_SHOW", false, 2)
    assert(hud() == "Check match time", "The mark goal supplies no duration estimate on its own")
    local observations = {}
    for _, seconds in ipairs({600, 900, 1200}) do
        observations[#observations + 1] = { map = 1460, mode = mode, faction = faction, build = 71346,
            seconds = seconds, observedAt = GetServerTime() - 30 }
    end
    WhatNowCharacter.battlegroundSamples = observations
    event("BATTLEFIELDS_SHOW", false, 2)
    assert(hud() == "Review battleground" and select(2, hud()) == "Warsong Gulch")
    queue = "confirm"
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Review match invite" and WhatNowCharacter.pvpArmorTarget == pursuit)
    queue, inside, map = "active", true, 1460
    event("PLAYER_JOINED_PVP_MATCH")
    assert(hud() == "Battleground active" and not WhatNowCharacter.pvpArmorItem)
    queue, inside, map, marks, honor, x, y = "none", false, 1453, 12, 4000, 0.65, 0.60
    SlashCmdList.WHATNOW("session auto")
    assert(hud() == "Find Battlemaster" and select(2, hud()) == "James Battlewing",
        "A current Honor bonus can help after the marks are covered")
    honor = 5100
    event("CURRENCY_DISPLAY_UPDATE", 1792)
    assert(hud() == "Find armor vendor" and select(2, hud()) == "Captain Dirgehammer"
        and not WhatNowCharacter.pvpArmorItem, "Sufficient resources lead only to a current offer recheck")
    x, y, visible, requiredMarks = 0.759, 0.670, true, 13
    event("MERCHANT_SHOW")
    assert(hud() == "Compare PvP armor" and WhatNowCharacter.pvpArmorTarget.quantity == 13
        and not WhatNowCharacter.pvpArmorItem, "The current quote replaces the old mark target")
    visible = false
    event("MERCHANT_CLOSED")
    assert(select(2, hud()) == "Elfarran")
    season = 2
    event("UPDATE_FACTION")
    assert(not WhatNowCharacter.pvpArmorTarget, "The previous season's offer cannot keep directing current queues")

    map, faction, vendor, x, y, mark, requiredMarks = 1454, "Horde", 12792, 0.372, 0.647, 20560, 15
    visible, marks = true, 4
    event("MERCHANT_SHOW")
    assert(WhatNowCharacter.pvpArmorTarget.faction == "Horde" and WhatNowCharacter.pvpArmorTarget.mark == 20560)
    visible = false
    event("MERCHANT_CLOSED")
    assert(hud() == "Find Battlemaster" and select(2, hud()) == "Kartra Bloodsnarl")
    visible, terms = true, 3
    event("MERCHANT_SHOW")
    assert(not WhatNowCharacter.pvpArmorTarget and hud() ~= "Compare PvP armor",
        "A readable vendor recheck that cannot confirm the prior offer retires its planning terms")
    terms = 2
    event("MERCHANT_UPDATE")
    local hordePlan = assert(WhatNowCharacter.pvpArmorTarget)
    visible, mode = false, nil
    event("MERCHANT_CLOSED")
    local shown = namedFrame("WhatNowObjectiveIcon").target
    assert(WhatNowCharacter.pvpArmorTarget == hordePlan and (not shown or shown.item ~= item),
        "An unreadable ruleset withholds the pursuit without inventing a scope change")
    mode = 124
    event("UPDATE_FACTION")
    assert(not WhatNowCharacter.pvpArmorTarget, "A confirmed different ruleset retires the previous plan")
    visible, marks = true, 15
    event("MERCHANT_SHOW")
    assert(WhatNowCharacter.pvpArmorTarget and WhatNowCharacter.pvpArmorItem)
    owned = link(item)
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review carried armor" and not WhatNowCharacter.pvpArmorTarget)
    assert(writes == 0)

    WhatNowCharacter, quests, cash, class = saved, savedQuests, savedCash, savedClass
    for _, name in ipairs(globals) do _G[name] = old[name] end
    print("PASS remembered PvP armor, exact mark routes, timed queues, season and live return quotes")
end

do
    local globals = {
        "C_Map", "C_GameRules", "C_PvP", "C_CurrencyInfo", "C_MajorFactions", "C_Item", "C_Container", "C_EquipmentSet",
        "C_MerchantFrame", "Enum", "MerchantFrame", "UnitGUID", "UnitFactionGroup", "GetPlayerFacing",
        "GetNumGroupMembers", "GetMaxBattlefieldID", "GetNumBattlegroundTypes", "GetBattlefieldStatus",
        "GetInventorySlotInfo", "GetInventoryItemLink", "GetMerchantNumItems", "GetMerchantItemLink",
        "GetMerchantItemCostInfo", "GetMerchantItemCostItem", "CanAffordMerchantItem", "BuyMerchantItem", "GetServerTime",
    }
    local old, saved, savedQuests, savedCash, savedClass = {}, WhatNowCharacter, quests, cash, class
    for _, name in ipairs(globals) do old[name] = _G[name] end
    local map, faction, vendor, x, y = 1453, "Alliance", 12777, 0.700, 0.670
    local wrist, chest, seal, equippedSlot = 272483, 272734, 275240, 9
    local equipped, quality, itemLevel, carried = wrist, 3, 60, nil
    local rank, cap, honor, price, coin, stock, terms = 8, 9, 2100, 1200, 0, -1, 1
    local visible, safeSet, reserved, wrongTerm, quotes, writes = false, true, false, false, 1, 0
    local status, slots = "none", { WristSlot = 9, ChestSlot = 5 }
    local function link(id) return "|Hitem:" .. id .. ":0|h[Premier fixture]|h" end
    local function itemID(value) local _, id = app.Gear.itemReference(value) return id end
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
    }, { __index = old.C_Map })
    C_GameRules = setmetatable({ IsHardcoreActive = function() return false end }, { __index = old.C_GameRules })
    C_PvP = {
        IsBattleground = function() return false end,
        GetBattlegroundInfo = function(index)
            return { battlegroundID = index == 1 and 1 or 2, name = index == 1 and "Alterac Valley" or "Warsong Gulch",
                isRandom = false, isTrainingGround = false, canEnter = true }
        end,
    }
    GetMaxBattlefieldID, GetNumBattlegroundTypes = function() return 1 end, function() return 2 end
    GetBattlefieldStatus = function() return status, "Warsong Gulch" end
    C_MajorFactions = {
        GetMajorFactionProgressionInfo = function(id)
            if id == 2800 then return { renownLevel = rank, currentWeekProgressiveMaxLevel = cap, renownReputationEarned = 250 } end
        end,
        GetTotalReputationForRenownLevel = function(_, atRank) return atRank * 1000 end,
    }
    C_CurrencyInfo = { GetCurrencyInfo = function(id)
        if id == 1792 then return { quantity = honor, maxQuantity = 25000, useTotalEarnedForMaxQty = false } end
    end }
    UnitFactionGroup = function() return faction end
    UnitGUID = function(unit) if unit == "npc" then return "Creature-0-1-2-3-" .. vendor .. "-4" end end
    GetNumGroupMembers, GetPlayerFacing = function() return 0 end, function() return 0 end
    GetServerTime = function() return 1800020000 end
    GetInventorySlotInfo = function(slot) return slots[slot] end
    GetInventoryItemLink = function(_, slot) if equipped and slot == equippedSlot then return link(equipped) end end
    C_Item = setmetatable({
        GetItemCount = function(id)
            if id == carried or id == 274445 or id == 274444 or id == 272698 or id == 272578
                or id == 274969 or id == 274968 then return 1 end
            return 0
        end,
        GetItemInfo = function(value)
            if itemID(value) == equipped then
                local kind = equippedSlot == 9 and "INVTYPE_WRIST" or "INVTYPE_CHEST"
                return "Test Premier armor", value, quality, itemLevel, 55, "Armor", nil, 1,
                    kind, nil, nil, nil, nil, nil, nil, 546, false
            end
        end,
        GetDetailedItemLevelInfo = function(value) if itemID(value) == equipped then return itemLevel end end,
        GetItemIconByID = function() return 134501 end,
    }, { __index = old.C_Item })
    C_EquipmentSet = {
        CanUseEquipmentSets = function() return safeSet end,
        GetEquipmentSetIDs = function() return reserved and {1} or {} end,
        GetItemIDs = function() return {equipped} end,
    }
    Enum = setmetatable({ BagIndex = { Backpack = 0 } }, { __index = old.Enum })
    C_Container = { GetContainerNumFreeSlots = function(bag) return bag == 0 and slots.free or 0, 0 end }
    slots.free = 1
    MerchantFrame = { IsVisible = function() return visible end }
    GetMerchantNumItems = function() return 104 end
    GetMerchantItemLink = function(index) if index == 103 or (index == 104 and quotes == 2) then return link(seal) end end
    GetMerchantItemCostInfo = function() return terms end
    GetMerchantItemCostItem = function() return 134501, price, wrongTerm and link(20558) or "|Hcurrency:1792|h[Honor]|h" end
    C_MerchantFrame = { GetItemInfo = function()
        return { price = coin, numAvailable = stock, stackCount = 1, isPurchasable = true, isUsable = true, hasExtendedCost = true }
    end }
    CanAffordMerchantItem, BuyMerchantItem = function() return true end, function() writes = writes + 1 end

    WhatNowCharacter, quests, cash, class = nil, {}, 500, "HUNTER"
    local event = boot()
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() == "Find armor seal" and select(2, hud()) == "Captain Dirgehammer"
        and namedFrame("WhatNowDirectionArrow"):IsShown(),
        "A ready worn Premier armor upgrade should point to the exact faction seal offer")
    local plan, makePlan = nil, app.Planner.plan
    app.Planner.plan = function(...) plan = makePlan(...) return plan end
    local icon = namedFrame("WhatNowObjectiveIcon")
    visible, vendor, x = true, 12781, 0.759
    event("MERCHANT_SHOW")
    assert(not plan.reservations.pvpHonor, "The nearby accessory quartermaster cannot verify the seal")
    vendor, price, map = 12777, 1450, nil
    event("MERCHANT_UPDATE")
    assert(hud() == "Buy armor seal" and icon.target.item == 275240 and plan.reservations.pvpHonor == 1450
        and plan.current.reason:find("Test Premier armor", 1, true) and not detailsShown())
    map = 1453
    quotes = 2
    event("MERCHANT_FILTER_ITEM_UPDATE")
    assert(not plan.reservations.pvpHonor)
    quotes, wrongTerm = 1, true
    event("MERCHANT_UPDATE")
    assert(not plan.reservations.pvpHonor)
    wrongTerm, terms = false, 2
    event("MERCHANT_UPDATE")
    assert(not plan.reservations.pvpHonor)
    terms, stock = 1, 0
    event("MERCHANT_UPDATE")
    assert(not plan.reservations.pvpHonor)
    stock, slots.free, coin = -1, 0, 100
    event("BAG_UPDATE_DELAYED")
    assert(not plan.reservations.pvpHonor)
    slots.free = 1
    SlashCmdList.WHATNOW("gearbudget 100")
    SlashCmdList.WHATNOW("reserve 450")
    assert(not plan.reservations.cash)
    SlashCmdList.WHATNOW("reserve 300")
    assert(plan.reservations.cash == 100 and plan.reservations.pvpHonor == 1450)
    reserved = true
    event("EQUIPMENT_SETS_CHANGED")
    assert(not plan.reservations.pvpHonor, "A saved-set piece needs manual review before an upgrade")
    reserved, safeSet = false, false
    event("EQUIPMENT_SETS_CHANGED")
    assert(not plan.reservations.pvpHonor)
    safeSet = true
    SlashCmdList.WHATNOW("keep 272483 1")
    assert(not plan.reservations.pvpHonor)
    SlashCmdList.WHATNOW("keep 272483 0")
    status = "confirm"
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Review match invite" and not plan.reservations.pvpHonor)

    status, visible, honor, carried = "none", false, 700, 275244
    event("MERCHANT_CLOSED")
    assert(hud() ~= "Review armor upgrade", "A different seal and spend alone cannot advance the upgrade")
    carried = 275240
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review armor upgrade" and icon.target.item == 275240 and not plan.reservations.pvpHonor)
    SlashCmdList.WHATNOW("keep 275240 1")
    assert(hud() ~= "Review armor upgrade")
    SlashCmdList.WHATNOW("keep 275240 0")
    equipped = 990301
    event("PLAYER_EQUIPMENT_CHANGED", 9)
    assert(hud() ~= "Review armor upgrade", "A rare item outside the reviewed Premier identities cannot use this path")
    equipped, itemLevel = wrist, 65
    event("PLAYER_EQUIPMENT_CHANGED", 9)
    assert(hud() ~= "Review armor upgrade", "An increased current item level retires the original base even if quality stays cached")
    itemLevel, quality = 65, 4
    event("PLAYER_EQUIPMENT_CHANGED", 9)
    assert(hud() ~= "Review armor upgrade", "Current epic armor retires the rare-piece guidance even if a seal remains")
    itemLevel, quality, equipped, carried, equippedSlot = 60, 3, chest, nil, 5
    rank, cap, honor = 12, 12, 3000
    event("PLAYER_EQUIPMENT_CHANGED", 5)
    local milestone = (plan.current or plan.status or {}).pvpMilestone
    assert(milestone and milestone:find("Rank 13", 1, true) and milestone:find("reached", 1, true)
        and not plan.reservations.pvpHonor)
    cap = 14
    event("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2800)
    assert(plan.current and plan.current.battleground == 2 and plan.current.pvpMilestone:find("750 Rank Points", 1, true))
    SlashCmdList.WHATNOW("session 30")
    assert(not (plan.current and plan.current.sessionWork) and not plan.reservations.pvpHonor)
    SlashCmdList.WHATNOW("session auto")
    map, faction, vendor, rank, visible, seal, coin = nil, "Horde", 12792, 13, true, 275238, 0
    event("MERCHANT_SHOW")
    assert(hud() == "Buy armor seal" and select(2, hud()) == "Lady Palanseer" and icon.target.item == 275238)
    SlashCmdList.WHATNOW("content pve")
    assert(not plan.reservations.pvpHonor and writes == 0)

    WhatNowCharacter, quests, cash, class = saved, savedQuests, savedCash, savedClass
    for _, name in ipairs(globals) do _G[name] = old[name] end
    print("PASS Premier armor seals, weekly rank, current merchant terms, possession and protected gear")
end

do
    local globals = {
        "C_Map", "C_GameRules", "C_PvP", "C_CurrencyInfo", "C_MajorFactions", "C_Item", "C_Container", "C_EquipmentSet",
        "C_MerchantFrame", "C_SkillInfo", "C_PaperDollInfo", "CanDualWield", "Enum", "ItemLocation", "MerchantFrame",
        "UnitGUID", "UnitFactionGroup", "GetPlayerFacing", "GetNumGroupMembers", "GetMaxBattlefieldID",
        "GetNumBattlegroundTypes", "GetBattlefieldStatus", "GetInventorySlotInfo", "GetInventoryItemLink",
        "GetMerchantNumItems", "GetMerchantItemLink", "GetMerchantItemCostInfo", "GetMerchantItemCostItem",
        "CanAffordMerchantItem", "BuyMerchantItem", "GetServerTime", "GetCurrentArenaSeason",
    }
    local old, saved, savedQuests, savedCash, savedClass = {}, WhatNowCharacter, quests, cash, class
    for _, name in ipairs(globals) do old[name] = _G[name] end
    local bow, axe, shield, plain, tome = 272841, 272593, 272591, 272592, 272685
    local wornBow, wornAxe, main, off, wrist = 990401, 990402, 990403, 990404, 272483
    local data = {
        [bow] = {"Test Premier bow", "INVTYPE_RANGED", 2, 2, 65, 12, 34},
        [axe] = {"Test Premier axe", "INVTYPE_2HWEAPON", 2, 1, 65, 20, 53},
        [shield] = {"Test Premier shield", "INVTYPE_SHIELD", 4, 6, 65, 16, nil, 900},
        [plain] = {"Test Premier handaxe", "INVTYPE_WEAPON", 2, 0, 65, 14, 41},
        [tome] = {"Test Premier tome", "INVTYPE_HOLDABLE", 4, 0, 65, 13},
        [wornBow] = {"Worn bow", "INVTYPE_RANGED", 2, 2, 55, 7, 30},
        [wornAxe] = {"Worn axe", "INVTYPE_2HWEAPON", 2, 1, 55, 14, 46},
        [main] = {"Worn handaxe", "INVTYPE_WEAPON", 2, 0, 70, 16, 49},
        [off] = {"Worn shield", "INVTYPE_SHIELD", 4, 6, 55, 10, nil, 840},
        [wrist] = {"Worn Premier wrist", "INVTYPE_WRIST", 4, 3, 60, 12},
    }
    local bag = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 }
    local slots = { MainHandSlot = 16, SecondaryHandSlot = 17, RangedSlot = 18, WristSlot = 9 }
    local equipped = {[18] = wornBow}
    local active, vendor, faction, map, x, y = bow, 12782, "Alliance", 1453, 0.680, 0.676
    local rank, cap, honor, held, mark, required, price = 13, 14, 13200, 4, 274895, 10, 12000
    local season = 1
    local coin, storage, stock, status, writes = 0, 1, -1, "none", 0
    local protected, visible, duplicate, dual, skill, carried, bankCopy = false, false, false, false, 300, nil, false
    local function link(id) return "|Hitem:" .. id .. ":0|h[" .. (data[id] and data[id][1] or "Fixture") .. "]|h" end
    local function itemID(value)
        if type(value) == "number" then return value end
        local _, id = app.Gear.itemReference(value)
        return id
    end
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
    }, { __index = old.C_Map })
    C_GameRules = setmetatable({ IsHardcoreActive = function() return false end, GetActiveGameMode = function() return 123 end },
        { __index = old.C_GameRules })
    GetCurrentArenaSeason = function() return season end
    local offers = {{1, "Alterac Valley"}, {1157, "Darkspear Islands"}, {2, "Warsong Gulch"}}
    C_PvP = {
        IsBattleground = function() return false end,
        GetBattlegroundInfo = function(index)
            local option = offers[index]
            return { battlegroundID = option[1], name = option[2], isRandom = false, isTrainingGround = false, canEnter = true }
        end,
    }
    GetNumBattlegroundTypes, GetMaxBattlefieldID = function() return #offers end, function() return 1 end
    GetBattlefieldStatus = function() return status, "Darkspear Islands" end
    GetNumGroupMembers, GetPlayerFacing = function() return 0 end, function() return 0 end
    GetServerTime = function() return 1800020000 end
    UnitFactionGroup = function() return faction end
    UnitGUID = function(unit) if unit == "npc" then return "Creature-0-1-2-3-" .. vendor .. "-4" end end
    C_MajorFactions = {
        GetMajorFactionProgressionInfo = function(id)
            if id == 2800 then return { renownLevel = rank, currentWeekProgressiveMaxLevel = cap, renownReputationEarned = 250 } end
        end,
        GetTotalReputationForRenownLevel = function(_, level) return level * 1000 end,
    }
    C_CurrencyInfo = { GetCurrencyInfo = function(id)
        if id == 1792 then return { quantity = honor, maxQuantity = 25000, useTotalEarnedForMaxQty = false } end
    end }
    Enum = setmetatable({ BagIndex = bag, ItemClass = { Weapon = 2 }, ItemWeaponSubclass = { Axe1H = 0, Axe2H = 1, Bows = 2 } },
        { __index = old.Enum })
    C_SkillInfo = { GetSkillLineInfoByID = function(id) return { skillID = id, rank = skill, name = "Test weapon skill" } end }
    C_PaperDollInfo = { IsRangedSlotShown = function() return equipped[18] ~= nil end }
    CanDualWield = function() return dual end
    ItemLocation = { CreateFromEquipmentSlot = function(_, index) return { index = index } end }
    GetInventorySlotInfo = function(key) return slots[key] end
    GetInventoryItemLink = function(_, index) if equipped[index] then return link(equipped[index]) end end
    C_Item = setmetatable({
        GetItemCount = function(id, withBank)
            if id == mark then return held end
            if id == 274445 or id == 274444 or id == 272698 or id == 272578 or id == 274969 or id == 274968
                or id == carried or (id == active and withBank and bankCopy) then return 1 end
            return 0
        end,
        IsEquippedItem = function(id) return id == equipped[16] or id == equipped[17] or id == equipped[18] end,
        IsEquippableItem = function(value) return data[itemID(value)] ~= nil end,
        IsUsableItem = function(value) return data[itemID(value)] ~= nil end,
        IsItemDataCachedByID = function() return true end,
        GetItemInfoInstant = function(value)
            local id = itemID(value)
            local item = data[id]
            if item then return id, nil, nil, item[2], nil, item[3], item[4] end
        end,
        GetItemInfo = function(value)
            local id = itemID(value)
            local item = data[id]
            if item then
                return item[1], link(id), id == wrist and 3 or 4, item[5], id == wrist and 55 or 60,
                    nil, nil, nil, item[2], nil, nil, nil, nil, nil, nil, nil, false
            end
        end,
        GetDetailedItemLevelInfo = function(value) local item = data[itemID(value)] if item then return item[5] end end,
        GetItemStats = function(value)
            local item = data[itemID(value)]
            if item then return { ITEM_MOD_STAMINA_SHORT = item[6], ITEM_MOD_DAMAGE_PER_SECOND_SHORT = item[7],
                RESISTANCE0_NAME = item[8] } end
        end,
        DoesItemExist = function(location) return equipped[location.index] ~= nil end,
        GetItemUniqueness = function() return 0, 0 end,
        GetItemIconByID = function() return 134501 end,
    }, { __index = old.C_Item })
    C_EquipmentSet = {
        CanUseEquipmentSets = function() return true end,
        GetEquipmentSetIDs = function() return protected and {1} or {} end,
        GetItemIDs = function() return {equipped[18] or equipped[16]} end,
    }
    C_Container = {
        GetContainerNumFreeSlots = function(index) return index == 0 and storage or 0, 0 end,
        GetContainerNumSlots = function(index) return index == 0 and 4 or 0 end,
        GetContainerItemID = function(index, slot) if index == 0 and slot == 1 then return carried end end,
        GetContainerItemLink = function(index, slot) if index == 0 and slot == 1 and carried then return link(carried) end end,
    }
    MerchantFrame = { IsVisible = function() return visible end }
    GetMerchantNumItems = function() return duplicate and 2 or 1 end
    GetMerchantItemLink = function() return link(active) end
    GetMerchantItemCostInfo = function() return 2 end
    GetMerchantItemCostItem = function(_, term)
        if term == 1 then return 134501, required, link(mark) end
        return 134501, price, "|Hcurrency:1792|h[Honor]|h"
    end
    C_MerchantFrame = { GetItemInfo = function()
        return { price = coin, numAvailable = stock, stackCount = 1, isPurchasable = rank >= 14,
            isUsable = true, hasExtendedCost = true }
    end }
    CanAffordMerchantItem, BuyMerchantItem = function() return true end, function() writes = writes + 1 end

    WhatNowCharacter, quests, cash, class = nil, {}, 500, "HUNTER"
    local event = boot()
    local plan, makePlan = nil, app.Planner.plan
    app.Planner.plan = function(...) plan = makePlan(...) return plan end
    local icon = namedFrame("WhatNowObjectiveIcon")
    SlashCmdList.WHATNOW("content pvp")
    assert(plan.current and plan.current.battleground == 1157 and icon.target.item == bow
        and plan.current.pvpMilestone:find("750 Rank Points", 1, true),
        "PvP Auto should connect useful Rank 14 gear to the exact mark and rank progression")
    rank, cap, equipped[9] = 7, 7, wrist
    event("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2800)
    assert(plan.current.pvpMilestone:find("You have reached it.", 1, true)
        and plan.current.pvpMilestone:find("Test Premier bow", 1, true),
        "The selected weapon queue explains its weapon goal when an earlier seal is beyond the weekly cap")
    SlashCmdList.WHATNOW("session 30")
    assert(not (plan.current and plan.current.sessionWork) and not plan.reservations.pvpHonor)
    SlashCmdList.WHATNOW("session auto")
    rank, cap, held, equipped[9] = 14, 14, 10, nil
    event("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2800)
    assert(hud() == "Find weapon vendor" and select(2, hud()) == "Captain O'Neal"
        and namedFrame("WhatNowDirectionArrow"):IsShown())
    visible, map, vendor = true, nil, 12777
    event("MERCHANT_SHOW")
    assert(not plan.reservations.pvpHonor)
    vendor, price, required = 12782, 12700, 11
    event("MERCHANT_UPDATE")
    assert(hud() == "Compare PvP weapon" and not plan.reservations.pvpHonor)
    held = 11
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Buy PvP weapon" and icon.target.item == bow and plan.reservations.pvpHonor == 12700
        and plan.reservations["bag:274895"] == 11 and plan.current.reason:find("30.0 to 34.0", 1, true))
    SlashCmdList.WHATNOW("keep 274895 1")
    assert(not plan.reservations.pvpHonor)
    SlashCmdList.WHATNOW("keep 274895 0")
    stock = 0
    event("MERCHANT_UPDATE")
    assert(not plan.reservations.pvpHonor)
    stock, duplicate = -1, true
    event("MERCHANT_FILTER_ITEM_UPDATE")
    assert(not plan.reservations.pvpHonor)
    duplicate, stock, storage = false, -1, 0
    event("BAG_UPDATE_DELAYED")
    assert(not plan.reservations.pvpHonor)
    storage, coin = 1, 100
    SlashCmdList.WHATNOW("gearbudget 100")
    SlashCmdList.WHATNOW("reserve 450")
    assert(not plan.reservations.cash)
    SlashCmdList.WHATNOW("reserve 300")
    assert(plan.reservations.cash == 100)
    protected = true
    event("EQUIPMENT_SETS_CHANGED")
    assert(not plan.reservations.pvpHonor)
    protected, skill = false, 0
    event("UPDATE_FACTION")
    assert(not plan.reservations.pvpHonor)
    skill, data[wornBow][7] = 300, 40
    event("PLAYER_EQUIPMENT_CHANGED", 18)
    assert(hud() == "Compare PvP weapon" and not plan.reservations.pvpHonor)
    data[wornBow][7], bankCopy = 30, true
    event("MERCHANT_UPDATE")
    assert(not plan.reservations.pvpHonor)
    bankCopy, status = false, "confirm"
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Review match invite" and not plan.reservations.pvpHonor)
    status, visible, honor = "none", false, 900
    event("MERCHANT_CLOSED")
    assert(hud() ~= "Review carried weapon")
    assert(plan.current.pvpMilestone:find("900 / 12700", 1, true)
        and plan.current.pvpMilestone:find("Recheck these earlier terms", 1, true))
    season = 2
    event("UPDATE_FACTION")
    assert(plan.current.pvpMilestone:find("900 / 12000", 1, true)
        and not plan.current.pvpMilestone:find("earlier terms", 1, true))
    carried = bow
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review carried weapon" and not plan.reservations.pvpHonor)
    equipped[18], carried = bow, nil
    event("PLAYER_EQUIPMENT_CHANGED", 18)
    assert(hud() ~= "Review carried weapon")

    faction, vendor, class, active, visible = "Horde", 14581, "WARRIOR", axe, true
    equipped[16], equipped[17], equipped[18] = main, off, nil
    honor, held, mark, required, price, coin = 24000, 20, 20560, 20, 22500, 0
    event("MERCHANT_SHOW")
    assert(hud() ~= "Buy PvP weapon" and not plan.reservations.pvpHonor,
        "Replacing a one-hand and shield needs an independent comparison")
    equipped[16], equipped[17] = wornAxe, nil
    event("PLAYER_EQUIPMENT_CHANGED", 16)
    assert(hud() == "Buy PvP weapon" and select(2, hud()) == "Sergeant Thunderhorn"
        and plan.reservations["bag:20560"] == 20)
    mark = 274895
    event("MERCHANT_UPDATE")
    assert(not plan.reservations.pvpHonor, "An unmatched mark quote cannot reserve resources")
    active, price, required = shield, 10500, 10
    equipped[16], equipped[17] = main, off
    event("MERCHANT_UPDATE")
    assert(hud() == "Buy PvP weapon" and plan.reservations.pvpHonor == 10500 and icon.target.item == shield)
    active, equipped[17] = tome, nil
    event("MERCHANT_UPDATE")
    assert(hud() == "Buy PvP weapon" and icon.target.item == tome)
    active, dual, price = plain, true, 12000
    event("MERCHANT_UPDATE")
    assert(hud() == "Buy PvP weapon" and plan.current.reason:find("empty off hand", 1, true))
    dual = false
    event("MERCHANT_UPDATE")
    assert(not plan.reservations.pvpHonor)
    SlashCmdList.WHATNOW("content pve")
    assert(hud() ~= "Buy PvP weapon" and not plan.reservations.pvpHonor and writes == 0)

    WhatNowCharacter, quests, cash, class = saved, savedQuests, savedCash, savedClass
    for _, name in ipairs(globals) do _G[name] = old[name] end
    print("PASS Rank 14 weapons, precise marks, hand layouts, traded stats and exact possession")
end

do
    local getFaction, getLevel, getGUID = UnitFactionGroup, UnitLevel, UnitGUID
    local getInstance, isInside, isDead = GetInstanceInfo, IsInInstance, UnitIsDeadOrGhost
    local itemCount, itemIcon, originalTooltip = C_Item.GetItemCount, C_Item.GetItemIconByID, GameTooltip
    local getWidth, previousGroups = UIParent.GetWidth, groups
    local faction, level, map, dungeon, target, targetDead, carried
    UnitFactionGroup = function() return faction end
    UnitLevel = function() return level end
    UnitGUID = function(unit) if unit == "target" then return target end end
    UnitIsDeadOrGhost = function(unit)
        if unit == "target" then return targetDead end
        return isDead(unit)
    end
    IsInInstance = function() return map ~= nil end
    GetInstanceInfo = function() return "Synthetic shared dungeon", "party", 1, "", 5, nil, nil, map, 5, dungeon end
    C_Item.GetItemCount = function(id, bank, uses, reagentBank, accountBank)
        if id == 18249 then
            assert(bank == false and uses == false and reagentBank == false and accountBank == false)
            return carried
        end
        return itemCount(id, bank, uses, reagentBank, accountBank)
    end
    C_Item.GetItemIconByID = function(id) if id == 18249 then return 610049 end end
    UIParent.GetWidth = function() return 320 end

    local function shownRow(title)
        for _, row in ipairs(frames) do
            if row.title and row.title.text == title and row:IsShown() then return row end
        end
    end

    for _, token in ipairs({"Alliance", "Horde"}) do
        faction, level, map, dungeon, target, targetDead, carried, groups = token, 60, nil, nil, nil, false, 0, 1
        quests, WhatNowCharacter = {}, nil
        local event = boot()
        assert(not namedFrame("WhatNowAttunements"))
        SlashCmdList.WHATNOW("attune crescent")
        assert(not WhatNowCharacter.prefs.goal and not WhatNowCharacter.prefs.dungeonKey and not detailsShown())
        local panel = assert(namedFrame("WhatNowAttunements"))
        assert(panel:IsShown() and shownRow("Reach Dire Maul East") and shownRow("Find Pusillin"))
        local row = assert(shownRow("Collect Crescent Key"))
        assert(row.status.text == "Pending" and row.icon.art.texture == 610049)
        local tab, sealTab
        for _, control in ipairs(frames) do
            if control.track == "crescent" then tab = control end
            if control.track == "seal-of-ascension" then sealTab = control end
        end
        assert(tab.points.TOPLEFT[2] < sealTab.points.TOPLEFT[2], "The Crescent Key tab wraps on a narrow screen")

        local tooltip = frame("Tooltip")
        function tooltip:SetOwner(owner) self.owner = owner end
        function tooltip:GetOwner() return self.owner end
        function tooltip:ClearLines() self.item, self.note = nil, nil end
        function tooltip:NumLines() return self.item and 1 or 0 end
        function tooltip:SetItemByID(item) self.item = item end
        function tooltip:AddLine(text) self.note = text end
        GameTooltip = tooltip
        row.icon.scripts.OnEnter(row.icon)
        assert(tooltip.item == 18249 and tooltip.note:find("optional book quest", 1, true))
        SlashCmdList.WHATNOW("attune crescent")
        assert(not panel:IsShown() and not tooltip:IsShown())

        SlashCmdList.WHATNOW("key crescent")
        assert(hud() == "Prepare group" and WhatNowCharacter.prefs.dungeonKey == "crescent")
        faction = secret
        event("UPDATE_FACTION")
        assert(hud() == "Check character")
        faction = token
        event("UPDATE_FACTION")
        assert(hud() == "Prepare group")
        groups = 5
        event("GROUP_ROSTER_UPDATE")
        assert(hud() == "Reach Dire Maul")
        SlashCmdList.WHATNOW("session 30")
        assert(hud() ~= "Reach Dire Maul", "A timed key session cannot offer to start an unmeasured dungeon")
        SlashCmdList.WHATNOW("session auto")
        map, target, targetDead = 90001, "Creature-0-1-429-2-14354-1234", true
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Reach Dire Maul", "A matching target in another instance cannot supply evidence")
        map, dungeon = 429, 35
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Check dungeon wing", "A contradictory native wing withholds the target cue")
        dungeon, target = 33, "Creature-0-1-429-2-14355-1234"
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Find boss")
        SlashCmdList.WHATNOW("session 30")
        assert(hud() == "Find boss", "A timed Crescent Key goal should continue in the confirmed East wing")
        groups = 6
        event("GROUP_ROSTER_UPDATE")
        assert(hud() ~= "Find boss", "An oversized group cannot qualify for the in-place key route")
        groups = 5
        event("GROUP_ROSTER_UPDATE")
        target = secret
        event("PLAYER_TARGET_CHANGED")
        assert(hud() == "Find boss")
        dungeon = secret
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Check dungeon wing")
        target, targetDead = "Creature-0-X.1-429-2-14354-X.1234", false
        event("PLAYER_TARGET_CHANGED")
        assert(hud() == "Check target")
        targetDead = true
        event("UNIT_HEALTH", "target")
        assert(hud() == "Check loot")
        SlashCmdList.WHATNOW("attune crescent")
        assert(shownRow("Find Pusillin").status.text == "Check loot")
        assert(shownRow("Collect Crescent Key").status.text == "Pending")

        quests = {{ id = 7441, title = "Synthetic book quest", ready = true }}
        event("QUEST_ACCEPTED", 7441)
        local book = WhatNowCharacter.accepted[7441].key
        quests = {}
        event("QUEST_TURNED_IN", 7441)
        assert(WhatNowCharacter.progress[book].client and hud() == "Check loot")
        if arg[2] then
            boot(arg[2])
            assert(WhatNowCharacter.prefs.dungeonKey == "crescent" and WhatNowCharacter.progress[book].client)
        end
        event = boot()
        assert(hud() == "Check loot" and WhatNowCharacter.progress[book].client and not namedFrame("WhatNowAttunements"))
        local icon = assert(namedFrame("WhatNowObjectiveIcon"))
        assert(icon.target.item == 18249 and icon.target.attunement == "crescent")
        carried = secret
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Check inventory")
        icon.scripts.OnClick(icon)
        assert(shownRow("Collect Crescent Key").status.text == "Check carried key")
        carried = 1
        event("BAG_UPDATE_DELAYED")
        assert(hud() ~= "Check loot" and hud() ~= "Check inventory")
        assert(shownRow("Collect Crescent Key").status.text == "Completed")
        SlashCmdList.WHATNOW("key clear")
        assert(not WhatNowCharacter.prefs.dungeonKey and WhatNowCharacter.progress[book].client)
    end
    UnitFactionGroup, UnitLevel, UnitGUID = getFaction, getLevel, getGUID
    GetInstanceInfo, IsInInstance, UnitIsDeadOrGhost = getInstance, isInside, isDead
    C_Item.GetItemCount, C_Item.GetItemIconByID, GameTooltip = itemCount, itemIcon, originalTooltip
    UIParent.GetWidth, groups = getWidth, previousGroups
    print("PASS both-faction Crescent Key track, exact target and item evidence, and a reloadable personal goal")
end

do
    local first, second, ring = 4742, 4743, 12344
    local faction, level, offer, full = "Alliance", 60, first, false
    local carried = { [12219] = 0, [12335] = 0, [12336] = 0, [12337] = 0, [12339] = 0,
        [12300] = 0, [12323] = 0, [12324] = 0, [ring] = 0 }
    local questLog, gossipInfo, gossipFrame = C_QuestLog, C_GossipInfo, GossipFrame
    local getFaction, getLevel, getItemCount = UnitFactionGroup, UnitLevel, C_Item.GetItemCount
    local includesBank = false
    C_QuestLog = setmetatable({}, { __index = questLog })
    C_QuestLog.IsAccountQuest = function() return false end
    C_QuestLog.IsQuestFlaggedCompleted = function(id)
        if id == first or id == second then return false end
    end
    C_QuestLog.GetNumQuestLogEntries = function()
        return #quests, full and Constants.QuestLogConsts.MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT or #quests
    end
    C_GossipInfo = { GetAvailableQuests = function()
        return {{ questID = offer, title = "Synthetic seal offer" }}
    end }
    GossipFrame = { IsVisible = function() return true end }
    UnitFactionGroup = function() return faction end
    UnitLevel = function() return level end
    C_Item.GetItemCount = function(id, bank, uses, reagentBank, accountBank)
        if carried[id] ~= nil then
            includesBank = includesBank or bank ~= false or uses ~= false or reagentBank ~= false or accountBank ~= false
            return carried[id]
        end
        return getItemCount(id, bank, uses, reagentBank, accountBank)
    end

    for _, token in ipairs({"Alliance", "Horde"}) do
        faction, offer = token, first
        quests, WhatNowCharacter = {}, nil
        event = boot()
        event("GOSSIP_SHOW")
        assert(hud() == "Accept quest" and not detailsShown())
    end
    full = true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest log")
    full, offer = false, second
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() == "No verified task", "A later offer cannot skip the first seal quest")
    offer = first
    event("GOSSIP_OPTIONS_REFRESHED")
    assert(hud() == "Accept quest")
    carried[12219], carried[12336] = 1, secret
    SlashCmdList.WHATNOW("goal unlocks")
    assert(hud() == "Accept quest" and not detailsShown())
    SlashCmdList.WHATNOW("details")
    local explanation
    for _, object in ipairs(frames) do
        if object.text and object.text:find("Opens Upper Blackrock Spire.", 1, true) then explanation = object.text end
    end
    assert(explanation and explanation:find("Stage 1 of 2", 1, true)
        and explanation:find("Gemstone of Spirestone  Count unknown", 1, true)
        and explanation:find("Gemstone of Smolderthorn  0/1", 1, true)
        and not explanation:find("Unadorned Seal of Ascension  0/1", 1, true) and not includesBank,
        "The access Details should distinguish carried items and unreadable counts before accepting the quest")
    local detailsScroll = assert(namedFrame("WhatNowDetailsText"))
    assert(detailsScroll:IsShown() and detailsScroll.child.height > 0)
    local unlockSnapshot = { compatible = true, revision = 17, facts = {} }
    unlockSnapshot.facts.unsafe = app.Evidence.observed(false, "Synthetic", unlockSnapshot.revision)
    local currentAccess = app.Planner.plan(WhatNowCharacter, unlockSnapshot, {
        { key = "first", goal = "unlocks", attunement = "seal-of-ascension", priority = 5 },
        { key = "another", goal = "unlocks", attunement = "scholomance", priority = 4 },
        { key = "follow", goal = "unlocks", attunement = "seal-of-ascension", priority = 3 },
    })
    assert(currentAccess.current.key == "first" and currentAccess.next.key == "follow")
    SlashCmdList.WHATNOW("details")
    carried[12219], carried[12336] = 0, 0
    SlashCmdList.WHATNOW("goal auto")
    quests = {{ id = first, title = "Synthetic seal gems", ready = false }}
    event("QUEST_ACCEPTED", first)
    local gems = WhatNowCharacter.accepted[first].key
    local objective = assert(namedFrame("WhatNowObjectiveIcon"))
    local function materialIcon(title, id)
        for _, row in ipairs(frames) do
            if row.title and row.title.text == title and row:IsShown() then
                for _, material in ipairs(row.materials or {}) do
                    if material.icon.target and material.icon.target.item == id then return material end
                end
            end
        end
    end
    assert(hud() == "Prepare dungeon")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Do quest objectives" and objective.target.item == 12336,
        "A known missing gem should identify the collection cue")
    objective.scripts.OnClick(objective)
    local panel = assert(namedFrame("WhatNowAttunements"))
    assert(panel:IsShown() and not detailsShown())
    local gem = assert(materialIcon(quests[1].title, 12336))
    assert(gem.quantity.text == "0" and gem.icon.target.description:find("Required for turn-in", 1, true))
    carried[12336], carried[12337] = 1, secret
    event("BAG_UPDATE_DELAYED")
    assert(objective.target.item == 12335 and gem.quantity.text == "1")
    assert(materialIcon(quests[1].title, 12337).quantity.text == "?")
    carried[12219], carried[12335] = 1, 1
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Do quest objectives" and objective.target.item == ring, "An unreadable gem is not a shortage")
    carried[12219], carried[12335], carried[12336], carried[12337] = 1, 1, 1, 1
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check turn-in" and not WhatNowCharacter.progress[gems])
    quests[1].ready, carried[12336] = true, secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest items")
    carried[12336] = 1
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[gems])
    quests, offer = {}, second
    event("QUEST_TURNED_IN", first)
    assert(hud() == "Accept quest" and WhatNowCharacter.progress[gems].client)

    quests = {{ id = second, title = "Synthetic seal forge", ready = false }}
    carried[12339] = 1
    event("QUEST_ACCEPTED", second)
    local forge = WhatNowCharacter.accepted[second].key
    assert(hud() == "Open quest gift" and objective.target.item == 12339 and not detailsShown())
    assert(materialIcon(quests[1].title, 12339).quantity.text == "1")
    assert(materialIcon(quests[1].title, 12323).quantity.text == "0")
    carried[12339], carried[12300], carried[12323] = 0, secret, 1
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check quest supplies" and objective.target.item == ring)
    assert(not materialIcon(quests[1].title, 12339) and materialIcon(quests[1].title, 12300).quantity.text == "?")
    carried[12300] = 0
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check quest supplies" and objective.target.item == 12300)
    carried[12300] = 1
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Prepare group")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Do quest objectives" and objective.target.item == 12324)
    event = boot()
    assert(hud() == "Prepare group" and WhatNowCharacter.progress[gems].client and not detailsShown())
    carried[12324] = 1
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check turn-in" and not WhatNowCharacter.progress[forge])
    quests[1].ready = true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest")
    quests = {}
    event("QUEST_TURNED_IN", second)
    local intent = "quest-chain:seal-of-ascension"
    assert(WhatNowCharacter.progress[forge].client and not WhatNowCharacter.progress[intent])
    carried[ring] = 1
    event("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[intent].client and not includesBank)

    C_QuestLog, C_GossipInfo, GossipFrame = questLog, gossipInfo, gossipFrame
    UnitFactionGroup, UnitLevel, C_Item.GetItemCount = getFaction, getLevel, getItemCount
    print("PASS Seal of Ascension item cues, observed material counts, group readiness and separate completion")
end

do
    local questLog, gossipInfo, gossipFrame, timer = C_QuestLog, C_GossipInfo, GossipFrame, C_Timer
    local getFaction, getLevel, getItemCount = UnitFactionGroup, UnitLevel, C_Item.GetItemCount
    local getMap, getPosition = C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition
    local getWidth, oldCash = UIParent.GetWidth, cash
    local faction, offer, history, carried, feeQuest, fee
    C_Timer = nil
    C_QuestLog = setmetatable({}, { __index = questLog })
    C_QuestLog.IsAccountQuest = function() return false end
    C_QuestLog.IsQuestFlaggedCompleted = function(id) return history[id] end
    C_QuestLog.GetRequiredMoney = function(id) if id == feeQuest then return fee end return 0 end
    C_GossipInfo = { GetAvailableQuests = function()
        return offer and {{ questID = offer, title = "Synthetic key offer" }} or {}
    end }
    GossipFrame = { IsVisible = function() return true end }
    UnitFactionGroup = function() return faction end
    UnitLevel = function() return 60 end
    C_Item.GetItemCount = function(id) return carried[id] or 0 end
    C_Map.GetBestMapForUnit = function() return 90001 end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.4, 0.5 end } end
    UIParent.GetWidth = function() return 320 end

    for _, path in ipairs({
        { "Alliance", "scholomance-alliance", 5092, 5097, 5533, 5537, 5538, 5801, 5803, 5505 },
        { "Horde", "scholomance-horde", 5096, 5098, 838, 964, 5514, 5802, 5804, 5511 },
    }) do
        local track, starter, towers, introduction, fragments, payment, forge, scarab, final
        faction, track, starter, towers, introduction, fragments, payment, forge, scarab, final = unpack(path)
        history, carried, cash, feeQuest, fee = {}, { [14619] = 14 }, 150000, payment, 150000
        for index = 3, #path do history[path[index]] = false end
        quests, WhatNowCharacter, offer = {}, nil, starter
        local event = boot()
        event("GOSSIP_SHOW")
        assert(hud() == "Accept quest" and not detailsShown(), "A current faction key starter should be offered")
        local objective = assert(namedFrame("WhatNowObjectiveIcon"))
        assert(objective.target.item == 13704 and objective.target.attunement == track)
        objective.scripts.OnClick(objective)
        local panel = assert(namedFrame("WhatNowAttunements"))
        assert(panel:IsShown())
        local selectedTab, otherTab
        for _, object in ipairs(frames) do
            if object.track == track then selectedTab = object end
            if object.track == "onyxia-" .. faction:lower() then otherTab = object end
            if object.track and object.track:match("^scholomance%-") then assert(object.track == track) end
        end
        assert(selectedTab.points.TOPLEFT[2] < otherTab.points.TOPLEFT[2], "The third tab should wrap in a narrow panel")

        local function accept(id, ready)
            quests, offer = {{ id = id, title = "Synthetic key quest " .. id, map = 90001, ready = ready }}, nil
            event("QUEST_ACCEPTED", id)
            return WhatNowCharacter.accepted[id].key
        end
        local function turnIn(id, nextOffer)
            quests, history[id], offer = {}, true, nextOffer
            event("QUEST_TURNED_IN", id)
        end
        local function material(id)
            for _, row in ipairs(frames) do
                if row.title and row.title.text == quests[1].title and row:IsShown() then
                    for _, control in ipairs(row.materials) do
                        if control.icon.target and control.icon.target.item == id then return control end
                    end
                end
            end
        end

        history[starter], history[towers], history[introduction] = true, true, true
        local fragmentKey = accept(fragments, false)
        assert(hud() == "Do quest objectives" and objective.target.item == 14619)
        assert(material(14619).quantity.text == "14/15")
        carried[14619] = 15
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Check turn-in" and not WhatNowCharacter.progress[fragmentKey])
        quests[1].ready = true
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Turn in quest")
        turnIn(fragments, payment)
        assert(WhatNowCharacter.progress[fragmentKey].client)

        carried[14628] = 1
        WhatNowCharacter.prefs.cashReserve = 50
        accept(payment, true)
        assert(hud() == "Check quest cost")
        cash, fee = 150050, secret
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check quest cost")
        fee = 150000
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Turn in quest")
        turnIn(payment, forge)

        carried[14644], carried[12359] = 1, 1
        local forgeKey = accept(forge, false)
        assert(hud() == "Check quest supplies" and objective.target.item == 12359)
        assert(material(12359).quantity.text == "1/2")
        carried[12359] = secret
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Check quest supplies" and objective.target.item == 13704 and material(12359).quantity.text == "?/2")
        carried[12359] = 2
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Do quest objectives" and objective.target.item == 14645)
        event = boot()
        objective = assert(namedFrame("WhatNowObjectiveIcon"))
        assert(hud() == "Do quest objectives" and objective.target.item == 14645 and not detailsShown())
        assert(WhatNowCharacter.progress[fragmentKey].client and not WhatNowCharacter.progress[forgeKey])
        carried[14644], carried[12359], carried[14645], quests[1].ready = 0, 0, 1, true
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Turn in quest")
        turnIn(forge, scarab)
        local scarabKey = accept(scarab, false)
        assert(hud() == "Prepare group" and objective.target.item == 14610)
        carried[14610], quests[1].ready = 1, true
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[scarabKey])
        turnIn(scarab, final)
        local finalKey = accept(final, true)
        assert(hud() == "Turn in quest")
        turnIn(final)
        local goal = "quest-chain:" .. track
        assert(WhatNowCharacter.progress[finalKey].client and not WhatNowCharacter.progress[goal])
        carried[13704] = 1
        event("BAG_UPDATE_DELAYED")
        assert(WhatNowCharacter.progress[goal].client)
    end
    C_QuestLog, C_GossipInfo, GossipFrame, C_Timer = questLog, gossipInfo, gossipFrame, timer
    UnitFactionGroup, UnitLevel, C_Item.GetItemCount = getFaction, getLevel, getItemCount
    C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition = getMap, getPosition
    UIParent.GetWidth, cash = getWidth, oldCash
    print("PASS both Scholomance paths, counted materials, confirmed fee, responsive track selection and separate key receipt")
end

do
    quests, WhatNowCharacter, cash = {}, nil, 100
    local now, timers = 500, {}
    local function advance(seconds)
        local untilTime = now + seconds
        while true do
            local first
            for index, timer in ipairs(timers) do
                if timer.at <= untilTime and (not first or timer.at < timers[first].at) then first = index end
            end
            if not first then break end
            local timer = table.remove(timers, first)
            now = timer.at
            timer.callback()
        end
        now = untilTime
    end
    GetTime = function() return now end
    C_Timer = { After = function(seconds, callback) timers[#timers + 1] = { at = now + seconds, callback = callback } end }
    GetLocale = function() return "enUS" end
    UnitFactionGroup = function() return "Alliance" end
    local city = false
    C_Map.GetBestMapForUnit = function() return city and 1453 or 90001 end
    C_Map.GetMapInfo = function(id) return { name = id == 1453 and "Stormwind City" or "Westfall" } end
    local stock = { [2589] = 3, [14256] = 5, [14047] = 6 }
    C_Item.GetItemCount = function(id) return stock[id] or 0 end
    local vendorPrices = { [2589] = 5, [14256] = 2000, [14047] = 400 }
    C_Item.GetItemInfo = function(id)
        return "Synthetic item " .. id, nil, nil, nil, nil, nil, nil, nil, nil, nil, vendorPrices[id]
    end
    local selected, open, pane, visibilityReads = 2589, false, true, 0
    local dialogOpen, buyEnabled, quoted, shownPrice, quoteEnd = false, true, 5, 80, 500
    local display = { resultsLoaded = false }
    local dialog = {
        itemID = 2589, quantity = quoted,
        IsVisible = function() return open and dialogOpen end,
        BuyNowButton = {
            IsVisible = function() return open and dialogOpen end,
            IsEnabled = function() return buyEnabled end,
        },
        PriceFrame = { GetAmount = function() return shownPrice end },
    }
    AuctionHouseFrame = {
        IsVisible = function() visibilityReads = visibilityReads + 1 return open end,
        CommoditiesBuyFrame = {
            IsVisible = function() return open and pane end,
            GetItemID = function() return selected end,
            BuyDisplay = display,
        },
        BuyDialog = dialog,
    }
    local function row(price, quantity, owned, account)
        return { itemID = selected, unitPrice = price, quantity = quantity, numOwnerItems = owned,
            containsOwnerItem = owned > 0, containsAccountItem = account == true }
    end
    local rows = { row(5, 1, 1), row(10, 4, 2), row(20, 3, 0), row(30, 8, 0) }
    local reads, writes = 0, 0
    local function action() writes = writes + 1 end
    C_AuctionHouse = {
        GetNumCommoditySearchResults = function(id) if id == selected then return #rows end end,
        GetCommoditySearchResultInfo = function(id, index)
            reads = reads + 1
            if id == selected then return rows[index] end
        end,
        GetQuoteDurationRemaining = function() return math.max(0, quoteEnd - now) end,
        SendSearchQuery = action, RefreshCommoditySearchResults = action, RequestMoreCommoditySearchResults = action,
        StartCommoditiesPurchase = action, ConfirmCommoditiesPurchase = action, CancelCommoditiesPurchase = action,
    }
    local currentPlan
    local function run(name, ...)
        event(name, ...)
        advance(0)
    end
    local function listing()
        display.resultsLoaded = true
        run("COMMODITY_SEARCH_RESULTS_UPDATED", selected)
    end
    local function openMarket()
        open = true
        run("AUCTION_HOUSE_SHOW")
    end
    local function closeMarket()
        open, dialogOpen = false, false
        run("AUCTION_HOUSE_CLOSED")
    end
    local function showQuote(quantity, total, shown, seconds)
        dialog.itemID = selected
        dialogOpen, dialog.quantity, shownPrice, quoteEnd = true, quantity, shown, now + seconds
        run("COMMODITY_PRICE_UPDATED", math.ceil(total / quantity), total)
    end
    local function detailsHave(phrase)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.parent and object.parent:IsShown()
                and object.text and object.text:find(phrase, 1, true) then return true end
        end
    end

    event = boot()
    openMarket()
    listing()
    assert(hud() == "Gather linen" and reads == 0, "Browsing prices cannot replace Auto guidance")
    SlashCmdList.WHATNOW("goal gold")
    run("COMMODITY_SEARCH_RESULTS_RECEIVED")
    run("AUCTION_HOUSE_NEW_RESULTS_RECEIVED", { itemID = 2592 })
    assert(hud() == "Gather linen" and reads == 0)
    display.resultsLoaded = false
    run("AUCTION_HOUSE_NEW_RESULTS_RECEIVED", { itemID = 2589 })
    assert(hud() == "Gather linen" and reads == 0)
    run("COMMODITY_SEARCH_RESULTS_RECEIVED")
    local priorReward = GetQuestLogRewardMoney
    quests = {{ id = 900052, title = "Synthetic gold goal", map = 90001, x = 0.4, ready = false }}
    GetQuestLogRewardMoney = function(id) if id == 900052 then return 200 end end
    run("QUEST_LOG_UPDATE")
    local questKey = WhatNowCharacter.current
    assert(hud() == "Earn quest gold")
    listing()
    assert(hud() == "Earn quest gold" and WhatNowCharacter.current == questKey,
        "A passive ask displaced an accepted cash quest")
    assert(reads == 4 and not detailsShown())
    advance(30)
    assert(hud() == "Earn quest gold" and WhatNowCharacter.current == questKey and not detailsShown())
    listing()
    quests[1].ready = true
    run("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and WhatNowCharacter.current == questKey)
    quests = {}
    run("QUEST_TURNED_IN", 900052, 0, 200)
    assert(WhatNowCharacter.progress[questKey].client)
    GetQuestLogRewardMoney = priorReward
    local farmKey = WhatNowCharacter.current
    assert(hud() == "Gather linen" and reads == 8 and not detailsShown())
    SlashCmdList.WHATNOW("keep 2589 2")
    SlashCmdList.WHATNOW("")
    assert(detailsHave("one buyable Linen Cloth at 10 copper"))
    assert(detailsHave("1 unreserved linen has 5 copper in vendor value"))
    assert(detailsHave("net sale proceeds and time to sell are unknown"))
    SlashCmdList.WHATNOW("")
    selected = 2592
    advance(1)
    assert(hud() == "Gather linen")
    SlashCmdList.WHATNOW("")
    assert(not detailsHave("one buyable Linen Cloth") and not detailsHave("listing estimate is available"))
    SlashCmdList.WHATNOW("")
    selected = 2589
    run("COMMODITY_SEARCH_RESULTS_RECEIVED")
    assert(hud() == "Gather linen")
    listing()
    advance(30)
    assert(hud() == "Gather linen" and WhatNowCharacter.current == farmKey)
    SlashCmdList.WHATNOW("")
    assert(detailsHave("No current Linen Cloth listing estimate") and not detailsHave("one buyable Linen Cloth"))
    SlashCmdList.WHATNOW("")
    city = true
    run("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Review linen prices", "The current purchase pane supports a price check without a local route")
    local reviewKey = WhatNowCharacter.current
    SlashCmdList.WHATNOW("later")
    assert(hud() ~= "Review linen prices")
    WhatNowCharacter.later[reviewKey] = nil
    listing()
    assert(hud() == "Review linen prices" and WhatNowCharacter.current == reviewKey)
    advance(30)
    assert(hud() == "Review linen prices" and WhatNowCharacter.current == reviewKey and not detailsShown())
    SlashCmdList.WHATNOW("pause")
    local readsWhilePaused = visibilityReads
    advance(2)
    assert(hud() == "Paused" and visibilityReads == readsWhilePaused)
    SlashCmdList.WHATNOW("pause")
    assert(hud() == "Review linen prices")
    selected = 2592
    advance(1)
    assert(hud() ~= "Review linen prices", "Leaving a price-less linen pane must withdraw the review")
    selected, city = 2589, false
    run("ZONE_CHANGED_NEW_AREA")
    listing()
    closeMarket()
    local readsAtClose = visibilityReads
    advance(2)
    assert(visibilityReads == readsAtClose, "Closing the native session stops its watch")
    openMarket()
    run("COMMODITY_SEARCH_RESULTS_RECEIVED")
    assert(hud() == "Gather linen")
    rows = { row(5, 4, 0, true), row(6, 8, 0) }
    listing()
    SlashCmdList.WHATNOW("")
    assert(detailsHave("No current Linen Cloth listing estimate"), "A mixed account-owned tier cannot be priced reliably")
    SlashCmdList.WHATNOW("")
    rows[1] = row(5, 4, 4)
    rows[2].itemID = 2592
    listing()
    SlashCmdList.WHATNOW("")
    assert(detailsHave("No current Linen Cloth listing estimate"), "A different item cannot fund a linen estimate")
    SlashCmdList.WHATNOW("")
    rows[2].itemID = 2589
    listing()
    SlashCmdList.WHATNOW("farm start")
    assert(hud() == "Gather linen")
    run("COMMODITY_PURCHASE_SUCCEEDED")
    advance(1)
    SlashCmdList.WHATNOW("farm stop")
    assert(not WhatNowCharacter.samples, "An observed auction purchase interrupts a farm sample")
    print("PASS stable cash quest and farm guidance through price updates, price expiry and current pane changes")

    selected = 14256
    rows = { row(2499, 4, 4), row(3500, 3, 0) }
    SlashCmdList.WHATNOW("keep 14256 2")
    listing()
    assert(hud() == "Gather linen" and WhatNowCharacter.current == farmKey and not detailsShown())
    SlashCmdList.WHATNOW("")
    assert(detailsHave("one buyable Felcloth at 3500 copper"), "The open Felcloth pane should support a current review")
    SlashCmdList.WHATNOW("")

    city = true
    run("ZONE_CHANGED_NEW_AREA")
    local phrase, destination = hud()
    assert(phrase == "Review Felcloth prices" and destination == "Auction House" and not detailsShown())
    local nativeTooltip, itemIcon = GameTooltip, C_Item.GetItemIconByID
    local tooltip = frame("Tooltip")
    function tooltip:SetOwner(owner) self.owner = owner end
    function tooltip:GetOwner() return self.owner end
    function tooltip:ClearLines() self.item = nil end
    function tooltip:NumLines() return self.item and 1 or 0 end
    function tooltip:SetItemByID(item) self.item = item end
    function tooltip:AddLine() end
    GameTooltip = tooltip
    C_Item.GetItemIconByID = function(id) if id == 14256 then return 609003 end end
    run("ITEM_DATA_LOAD_RESULT")
    local objective = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(objective.art.texture == 609003)
    objective.scripts.OnEnter(objective)
    assert(tooltip.shown and tooltip.item == 14256 and not detailsShown())
    objective.scripts.OnLeave(objective)
    GameTooltip, C_Item.GetItemIconByID = nativeTooltip, itemIcon

    SlashCmdList.WHATNOW("")
    assert(detailsHave("3 unreserved Felcloth have 6000 copper in vendor value"))
    assert(detailsHave("net sale proceeds and time to sell are unknown"))
    local report = readDiagnostic()
    assert(report:find("Felcloth market=observed", 1, true) and not report:find("3500 copper", 1, true))
    selected = 2589
    rows = { row(9, 2, 0) }
    run("COMMODITY_SEARCH_RESULTS_UPDATED", 14256)
    assert(hud() == "Review linen prices" and not detailsHave("3500 copper") and not detailsHave("at 9 copper"))
    listing()
    assert(detailsHave("one buyable Linen Cloth at 9 copper"))

    selected = 14256
    rows = { row(3500, 3, 1, true) }
    listing()
    assert(detailsHave("No current Felcloth listing estimate") and not detailsHave("at 9 copper"))
    rows = { row(3500, 3, 0) }
    listing()
    advance(30)
    assert(detailsHave("No current Felcloth listing estimate") and not detailsHave("3500 copper"))
    listing()
    pane = false
    advance(1)
    assert(hud() ~= "Review Felcloth prices" and not detailsHave("3500 copper"))
    selected, pane = 14047, true
    rows = { row(600, 6, 6), row(650, 4, 0) }
    SlashCmdList.WHATNOW("keep 14047 1")
    listing()
    assert(hud() == "Review Runecloth prices" and detailsHave("one buyable Runecloth at 650 copper")
        and detailsHave("5 unreserved Runecloth have 2000 copper in vendor value")
        and detailsHave("net sale proceeds and time to sell are unknown"))
    SlashCmdList.WHATNOW("")
    selected, city, pane = 2589, false, true
    run("ZONE_CHANGED_NEW_AREA")
    print("PASS current Felcloth and Runecloth quotes, native hover, reserves and stale quote withdrawal")

    local learned, maxOutput = true, 1
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return false end,
        IsTradeSkillGuild = function() return false end,
        IsNPCCrafting = function() return false end,
        GetBaseProfessionInfo = function() return { professionID = 129 } end,
        IsRecipeInSkillLine = function() return true end,
        GetRecipeInfo = function()
            return { learned = learned, disabled = false, craftable = true }
        end,
        GetRecipeSchematic = function(id)
            local recipe = app.Professions.recipes[id]
            if not recipe then return end
            local slots = {}
            for item, count in pairs(recipe.inputs) do
                slots[#slots + 1] = { required = true, quantityRequired = count, reagents = { { itemID = tonumber(item) } } }
            end
            return { outputItemID = recipe.output, quantityMin = 1, quantityMax = maxOutput, reagentSlotSchematics = slots }
        end,
    }
    local planner = app.Planner.plan
    app.Planner.plan = function(...)
        currentPlan = planner(...)
        return currentPlan
    end
    SlashCmdList.WHATNOW("keep 2589 5")
    SlashCmdList.WHATNOW("craft 3275 3")
    local key = WhatNowCharacter.craft.key
    closeMarket()
    run("TRADE_SKILL_SHOW")
    assert(hud() == "Gather linen")
    run("TRADE_SKILL_CLOSE")
    city = true
    openMarket()
    rows = { row(5, 1, 1), row(10, 4, 2) }
    listing()
    assert(hud() == "Review linen prices" and not currentPlan.reservations.cash and WhatNowCharacter.current == key)
    SlashCmdList.WHATNOW("")
    assert(detailsHave("estimate is unavailable for 5 linen"), "The returned tiers cannot cover five missing linen")
    SlashCmdList.WHATNOW("")
    rows[3] = row(20, 3, 0)
    listing()
    assert(hud() == "Review linen prices")
    SlashCmdList.WHATNOW("")
    assert(detailsHave("lists 5 linen for 80 copper in total"))
    assert(detailsHave("Check Jangolode Mine in Westfall"))
    SlashCmdList.WHATNOW("")
    showQuote(4, 60, 60, 4)
    assert(hud() == "Review linen prices" and not currentPlan.reservations.cash)
    showQuote(5, 79, 80, 4)
    assert(hud() == "Review linen purchase" and not currentPlan.reservations.cash)
    SlashCmdList.WHATNOW("materialbudget 79")
    assert(hud() == "Review linen purchase" and not currentPlan.reservations.cash)
    SlashCmdList.WHATNOW("materialbudget 80")
    assert(hud() == "Buy linen" and currentPlan.reservations.cash == 80 and not detailsShown())
    run("COMMODITY_PRICE_UPDATED", 16, secret)
    assert(hud() == "Review linen prices" and not currentPlan.reservations.cash)
    showQuote(5, 80, 80, 4)
    cash = secret
    run("PLAYER_MONEY")
    assert(hud() == "Review linen purchase" and not currentPlan.reservations.cash)
    cash = 100
    SlashCmdList.WHATNOW("reserve 21")
    assert(hud() == "Review linen purchase")
    SlashCmdList.WHATNOW("reserve 5")
    WhatNowCharacter.flight.pending = { fare = 16, cashBefore = 100, point = { map = 90001, x = 0.5, y = 0.5 } }
    run("PLAYER_MONEY")
    assert(hud() == "Review linen purchase" and WhatNowCharacter.flight.pending.fare == 16)
    SlashCmdList.WHATNOW("fare release")
    assert(hud() == "Buy linen" and currentPlan.reservations.cash == 80)
    advance(4)
    assert(hud() == "Review linen prices" and not currentPlan.reservations.cash, "Expiration withdraws the reservation")
    showQuote(5, 80, 80, 5)
    assert(hud() == "Buy linen")
    buyEnabled = false
    advance(1)
    assert(hud() == "Review linen prices")
    buyEnabled = true
    showQuote(5, 80, 80, 5)
    run("COMMODITY_PRICE_UNAVAILABLE")
    assert(hud() == "Review linen prices" and not currentPlan.reservations.cash)
    listing()
    showQuote(5, 80, 80, 5)
    pane = false
    advance(1)
    assert(hud() == "Check materials" and not currentPlan.reservations.cash)
    pane = true
    showQuote(5, 80, 80, 5)
    assert(hud() == "Buy linen")
    learned = false
    run("SKILL_LINES_CHANGED")
    assert(hud() == "Check materials" and not currentPlan.reservations.cash)
    closeMarket()
    local restoreOutputSlots = mockFreeOutputSlots()
    run("TRADE_SKILL_SHOW")
    assert(hud() == "Check materials")
    learned = true
    run("TRADE_SKILL_LIST_UPDATE")
    run("TRADE_SKILL_CLOSE")
    openMarket()
    showQuote(5, 80, 80, 5)
    assert(hud() == "Buy linen")
    run("COMMODITY_PURCHASE_SUCCEEDED")
    assert(not WhatNowCharacter.progress[key] and not currentPlan.reservations.cash)
    listing()
    stock[2589] = 8
    run("BAG_UPDATE_DELAYED")
    assert(hud() == "Check materials" and not WhatNowCharacter.progress[key], "Cached recipe never executes a craft")
    closeMarket()
    run("TRADE_SKILL_SHOW")
    assert(hud() == "Craft items" and currentPlan.reservations["bag:2589"] == 3)
    assert(not currentPlan.reservations.cash and not detailsShown())
    SlashCmdList.WHATNOW("")
    assert(detailsHave("Vendor value of the ingredients used is 15 copper.") and not detailsHave("80 copper"))
    vendorPrices[2589] = secret
    run("ITEM_DATA_LOAD_RESULT", 2589, true)
    assert(detailsHave("Vendor value for this batch is unavailable.") and not detailsHave("15 copper"))
    assert(hud() == "Craft items" and currentPlan.reservations["bag:2589"] == 3 and not currentPlan.reservations.cash)
    vendorPrices[2589] = 0
    run("ITEM_DATA_LOAD_RESULT", 2589, true)
    assert(detailsHave("Vendor value of the ingredients used is 0 copper."))
    vendorPrices[2589] = 5
    run("ITEM_DATA_LOAD_RESULT", 2589, true)
    assert(detailsHave("Vendor value of the ingredients used is 15 copper."))
    SlashCmdList.WHATNOW("")
    maxOutput = 2
    run("TRADE_SKILL_LIST_UPDATE")
    assert(hud() == "Check materials" and not currentPlan.reservations["bag:2589"])
    assert(not WhatNowCharacter.progress[key], "A variable result cannot advance a fixed-output craft goal")
    maxOutput = 1
    run("SKILL_LINES_CHANGED")
    assert(hud() == "Craft items" and not WhatNowCharacter.progress[key])
    print("PASS variable recipe output and skill refresh leave progress pending until stock is observed")
    stock[1251] = 3
    run("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[key].client)
    print("PASS exact linen shortage, checkout expiration, spending gates and observed stock advancement")

    local previousCity = city
    city = false
    run("ZONE_CHANGED_NEW_AREA")
    stock[2589], stock[2320], stock[2996], stock[4238] = 9, 0, 0, 0
    SlashCmdList.WHATNOW("craft 3755 2")
    local bagKey = WhatNowCharacter.craft.key
    local objective = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(hud() == "Craft materials" and currentPlan.reservations["bag:2589"] == 4 and objective.target.item == 2996)
    assert(not currentPlan.reservations.cash and not WhatNowCharacter.progress[bagKey])
    stock[2589], stock[2996] = 5, 2
    run("BAG_UPDATE_DELAYED")
    assert(hud() == "Gather linen" and objective.target.item == 2589 and not WhatNowCharacter.progress[bagKey])
    stock[2320], stock[2996] = 3, 3
    run("BAG_UPDATE_DELAYED")
    assert(hud() == "Craft items" and currentPlan.reservations["bag:2996"] == 3
        and currentPlan.reservations["bag:2320"] == 3 and objective.target.item == 4238)
    stock[4238], stock[2320], stock[2996] = 1, 0, 0
    run("BAG_UPDATE_DELAYED")
    assert(hud() == "Gather linen" and not WhatNowCharacter.progress[bagKey])
    stock[2320], stock[2996] = 3, 3
    run("BAG_UPDATE_DELAYED")
    assert(hud() == "Craft items")
    stock[4238], stock[2320], stock[2996] = 2, 0, 0
    run("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[bagKey].client)
    stock[4238], city = 0, previousCity
    run("ZONE_CHANGED_NEW_AREA")
    print("PASS parallel craft shortages support a partial intermediate, local gathering and partial final stock")

    stock[2589], stock[2320] = 60, 30
    SlashCmdList.WHATNOW("craft 3755 10")
    assert(hud() == "Craft materials" and currentPlan.reservations["bag:2589"] == 20)
    assert(not detailsShown() and not currentPlan.reservations.cash)
    SlashCmdList.WHATNOW("")
    assert(detailsHave("Vendor value of the ingredients used is 100 copper."))
    SlashCmdList.WHATNOW("")
    print("PASS current vendor value counts only the planned stock and stays separate from cash and checkout")
    run("TRADE_SKILL_CLOSE")
    WhatNowCharacter.progress.testQuest = { client = true }
    event = boot()
    assert(hud() == "Check materials" and WhatNowCharacter.prefs.materialBudget == 80)
    openMarket()
    listing()
    assert(hud() == "Check materials" and WhatNowCharacter.progress.testQuest.client)
    print("PASS bounded intermediate crafting, transient market and recipe evidence, and player-only auction actions")

    closeMarket()
    planner = app.Planner.plan
    app.Planner.plan = function(...)
        currentPlan = planner(...)
        return currentPlan
    end
    local alchemy, elementalFire, vial, dreamfoil, potion = 17574, 7068, 8925, 13463, 13457
    C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionID = 171 } end
    stock[elementalFire], stock[vial], stock[dreamfoil], stock[potion], cash = 1, 2, 0, 0, 75
    SlashCmdList.WHATNOW("keep " .. elementalFire .. " 1")
    SlashCmdList.WHATNOW("craft " .. alchemy .. " 2")
    local alchemyKey = WhatNowCharacter.craft.key
    SlashCmdList.WHATNOW("materialbudget 59")
    SlashCmdList.WHATNOW("reserve 5")
    run("TRADE_SKILL_SHOW")
    run("TRADE_SKILL_CLOSE")
    selected = elementalFire
    openMarket()
    rows = { row(12, 2, 1), row(20, 9, 0) }
    listing()
    objective = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(hud() == "Review material prices" and objective.target.item == elementalFire
        and not currentPlan.reservations.cash, "An exact non-linen shortage should have a current review")
    SlashCmdList.WHATNOW("")
    assert(detailsHave("lists 2 Synthetic item 7068 for 32 copper"))
    SlashCmdList.WHATNOW("")
    showQuote(1, 17, 17, 6)
    assert(hud() == "Review material prices" and not currentPlan.reservations.cash)
    showQuote(2, 55, 60, 6)
    assert(hud() == "Review material cost" and not currentPlan.reservations.cash)
    SlashCmdList.WHATNOW("materialbudget 60")
    assert(hud() == "Buy materials" and currentPlan.reservations.cash == 60)
    WhatNowCharacter.flight.pending = { fare = 11, cashBefore = 75, point = { map = 90001, x = 0.5, y = 0.5 } }
    run("PLAYER_MONEY")
    assert(hud() == "Review material cost" and not currentPlan.reservations.cash)
    SlashCmdList.WHATNOW("fare release")
    assert(hud() == "Buy materials")

    selected, dialog.itemID = dreamfoil, dreamfoil
    advance(1)
    assert(hud() == "Review material prices" and objective.target.item == dreamfoil
        and not currentPlan.reservations.cash, "A reused dialog with the same quantity needs its own item quote")
    SlashCmdList.WHATNOW("")
    assert(detailsHave("estimate is unavailable for 2 Synthetic item 13463") and not detailsHave("32 copper"))
    SlashCmdList.WHATNOW("")
    rows = { row(22, 2, 0) }
    listing()
    showQuote(2, 40, 42, 3)
    assert(hud() == "Buy materials" and currentPlan.reservations.cash == 42)
    advance(3)
    assert(hud() == "Review material prices" and not currentPlan.reservations.cash)

    selected = 2589
    showQuote(2, 15, 15, 6)
    assert(hud() == "Check materials" and not currentPlan.reservations.cash and objective.target.item ~= 2589)
    selected = elementalFire
    showQuote(2, 42, 42, 4)
    assert(hud() == "Buy materials")
    run("COMMODITY_PURCHASE_SUCCEEDED")
    assert(not WhatNowCharacter.progress[alchemyKey] and not currentPlan.reservations.cash)
    stock[elementalFire] = 3
    run("BAG_UPDATE_DELAYED")
    assert(hud() ~= "Buy materials" and not WhatNowCharacter.progress[alchemyKey])
    selected = dreamfoil
    showQuote(2, 12, 12, 4)
    assert(hud() == "Buy materials" and objective.target.item == dreamfoil)
    run("COMMODITY_PURCHASE_SUCCEEDED")
    stock[dreamfoil] = 2
    run("BAG_UPDATE_DELAYED")
    closeMarket()
    run("TRADE_SKILL_SHOW")
    assert(hud() == "Craft items" and currentPlan.reservations["bag:" .. elementalFire] == 2
        and not WhatNowCharacter.progress[alchemyKey])
    stock[potion] = 2
    run("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[alchemyKey].client and WhatNowCharacter.prefs.materialReserve[elementalFire] == 1)
    assert(writes == 0, "Market observation cannot drive the auction UI or send queries")
    restoreOutputSlots()
    C_Timer, AuctionHouseFrame, C_AuctionHouse = nil, nil, nil
    print("PASS selected non-linen commodity identity, protected stock, scoped quotes and independent craft progress")
end

do
    local originalBank, originalFrame, originalContainer, originalItem = C_Bank, BankFrame, C_Container, C_Item
    local originalTrade, originalHook = C_TradeSkillUI, hooksecurefunc
    local originalBankTypes, originalBags, originalInteraction = Enum.BankType, Enum.BagIndex, Enum.PlayerInteractionType
    local originalBinding = Enum.ItemBind
    local character, account = 0, 2
    local open, bankType, allowed, slots, family = false, character, true, 1, 0
    local tailors, linked, hook, bankReads, slotReads = false, false, nil, 0, 0
    local forbiddenCalls = 0
    local bags = { [2589] = 2, [2320] = 3 }
    local carriedRows, stackLimits = {}, { [1251] = 5, [2589] = 4 }
    local function stack(id, count, locked)
        return { itemID = id, stackCount = count, isLocked = locked or false, isBound = false,
            hyperlink = "|Hitem:" .. id .. ":0|h[Synthetic " .. id .. "]|h" }
    end
    local tabs = {
        [6] = { stack(2589, 40, true), stack(2589, 3), stack(2589, secret) },
        [7] = { stack(2589, 2), stack(2589, 50, secret) },
    }
    Enum.BankType = { Character = character, Account = account }
    Enum.BagIndex = { Backpack = 0, Bag_1 = 1 }
    Enum.ItemBind = { None = 0, OnAcquire = 1 }
    Enum.PlayerInteractionType = { Banker = 8, CharacterBanker = 67, AccountBanker = 68 }
    local function forbidden()
        forbiddenCalls = forbiddenCalls + 1
        error("A recommendation must not interact with bank or account container slots")
    end
    BankFrame = {
        IsVisible = function() return open end,
        GetActiveBankType = function() return bankType end,
        SetTab = function(_, kind)
            bankType = kind
            if hook then hook() end
        end,
    }
    hooksecurefunc = function(frame, method, callback)
        if type(frame) == "string" then return end
        assert(frame == BankFrame and method == "SetTab" and not hook)
        hook = callback
    end
    C_Bank = {
        CanUseBank = function(kind)
            assert(kind == character)
            return allowed
        end,
        FetchPurchasedBankTabData = function(kind)
            if not open or bankType ~= character or kind ~= character or allowed ~= true then forbidden() end
            bankReads = bankReads + 1
            return {
                { ID = 6, bankType = character }, { ID = 7, bankType = character },
                { ID = 6, bankType = character }, { ID = 12, bankType = account },
            }
        end,
        AutoDepositItemsIntoBank = forbidden,
    }
    C_Container = {
        GetContainerNumSlots = function(id)
            if id == 0 or id == 1 then return 16 end
            if not tabs[id] then forbidden() end
            return #tabs[id]
        end,
        GetContainerItemInfo = function(id, slot)
            if id == 0 then return carriedRows[slot] end
            if id == 1 then return end
            if not tabs[id] then forbidden() end
            slotReads = slotReads + 1
            return tabs[id][slot]
        end,
        GetContainerNumFreeSlots = function(id)
            if id == 0 then return slots, family end
            return 0, 0
        end,
        PickupContainerItem = forbidden, SplitContainerItem = forbidden, UseContainerItem = forbidden,
    }
    C_Item = {
        GetItemCount = function(id, bank, uses, reagents, shared)
            if bank ~= false or uses ~= false or reagents ~= false or shared ~= false then forbidden() end
            return bags[id] or 0
        end,
        GetItemInfo = function(id)
            return "Synthetic " .. id, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 0
        end,
        GetItemMaxStackSizeByID = function(item)
            local id = type(item) == "number" and item or tonumber(item:match("item:(%d+)"))
            return stackLimits[id]
        end,
    }
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return linked end,
        IsTradeSkillGuild = function() return false end,
        IsNPCCrafting = function() return false end,
        GetBaseProfessionInfo = function() return { professionID = tailors and 197 or 129 } end,
        IsRecipeInSkillLine = function(id)
            return tailors and (id == 2963 or id == 3755 or id == 18560) or (not tailors and id == 3275)
        end,
        GetRecipeInfo = function() return { learned = true, disabled = false, craftable = true } end,
        GetRecipeOutputItemData = function(id)
            local output = app.Professions.recipes[id].output
            return { itemID = output, hyperlink = stack(output, 1).hyperlink }
        end,
        GetRecipeSchematic = function(id)
            local recipe = app.Professions.recipes[id]
            local reagents = {}
            for item, count in pairs(recipe.inputs) do
                reagents[#reagents + 1] = { required = true, quantityRequired = count,
                    reagents = { { itemID = tonumber(item) } } }
            end
            return { outputItemID = recipe.output, quantityMin = 1, quantityMax = 1, reagentSlotSchematics = reagents }
        end,
        GetRecipeCooldown = function() return 120, false end,
    }
    local current
    local function watchPlan()
        local plan = app.Planner.plan
        app.Planner.plan = function(...)
            current = plan(...)
            return current
        end
    end
    local function transfer(expected)
        assert(hud() == "Retrieve materials" and not detailsShown())
        assert(current.current.reason:find("Move " .. expected .. " from your character bank", 1, true))
        assert(next(current.reservations) == nil and not current.current.flightIntent)
    end
    local function verifyNoRetrieval()
        assert(hud() ~= "Retrieve materials" and not current.reservations["bag:2589"])
    end

    quests, WhatNowCharacter = {}, nil
    event = boot()
    watchPlan()
    event("TRADE_SKILL_SHOW")
    SlashCmdList.WHATNOW("keep 2589 3")
    SlashCmdList.WHATNOW("craft 3275 4")
    local goal = WhatNowCharacter.craft.key
    event("TRADE_SKILL_CLOSE")
    assert(hud() == "Check materials" and bankReads == 0)
    open = true
    event("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", Enum.PlayerInteractionType.Banker)
    transfer("3 Synthetic 2589")
    assert(bankReads == 1 and slotReads == 5, "Only each distinct purchased character tab is read once")
    BankFrame:SetTab(account)
    verifyNoRetrieval()
    assert(bankReads == 1, "Switching to a different bank cannot read its tabs")
    BankFrame:SetTab(character)
    transfer("3 Synthetic 2589")
    allowed = secret
    event("BANK_TABS_CHANGED", character)
    verifyNoRetrieval()
    allowed, slots = true, secret
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check bag space" and next(current.reservations) == nil)
    slots, family = 1, 8
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check bag space", "Specialty bag room alone cannot authorize retrieval")
    family = 0
    event("BAG_UPDATE_DELAYED")
    transfer("3 Synthetic 2589")
    slots, carriedRows[1] = 0, stack(2589, 2)
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Retrieve materials", "An observed carried stack should fit a partial bank withdrawal. Got " .. hud())
    transfer("2 Synthetic 2589")
    assert(current.current.reason:find("matching carried stack", 1, true))
    carriedRows[1].isLocked = true
    event("ITEM_LOCK_CHANGED", 0, 1)
    assert(hud() == "Check bag space")
    carriedRows[1].isLocked, carriedRows[1].isBound = false, secret
    event("ITEM_LOCK_CHANGED", 0, 1)
    assert(hud() == "Check bag space")
    carriedRows[1].isBound = false
    tabs[6][2].hyperlink = "|Hitem:2589:1|h[Synthetic variant]|h"
    event("PLAYERBANKSLOTS_CHANGED", 2)
    transfer("2 Synthetic 2589")
    tabs[7][1].isBound = true
    event("PLAYERBANKSLOTS_CHANGED", 1)
    assert(hud() == "Check bag space")
    tabs[6][2], tabs[7][1] = stack(2589, 3), stack(2589, 2)
    stackLimits[2589] = secret
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check bag space" and next(current.reservations) == nil)
    stackLimits[2589] = 4
    event("BAG_UPDATE_DELAYED")
    transfer("2 Synthetic 2589")
    slots, carriedRows[1] = 1, nil
    event("BAG_UPDATE_DELAYED")
    tabs[6][2].isLocked = true
    event("ITEM_LOCK_CHANGED", 6, 2)
    transfer("2 Synthetic 2589")
    tabs[6][2].isLocked = false
    event("PLAYERBANKSLOTS_CHANGED", 2)
    transfer("3 Synthetic 2589")
    open = false
    event("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Enum.PlayerInteractionType.Banker)
    assert(hud() == "Check materials")
    print("PASS only live unlocked character bank stacks qualify retrieval, with general room and pane invalidation")

    open, hook = true, nil
    event = boot()
    watchPlan()
    assert(hud() == "Check materials", "Reload clears verified recipe access")
    linked = true
    event("TRADE_SKILL_SHOW")
    verifyNoRetrieval()
    linked = false
    event("TRADE_SKILL_DATA_SOURCE_CHANGED")
    transfer("3 Synthetic 2589")
    event("SKILL_LINES_CHANGED")
    transfer("3 Synthetic 2589")
    event("TRADE_SKILL_CLOSE")
    event("SKILL_LINES_CHANGED")
    verifyNoRetrieval()
    event("TRADE_SKILL_SHOW")
    event("TRADE_SKILL_CLOSE")
    tabs[6][2], bags[2589] = stack(2589, 0), 5
    event("BAG_UPDATE_DELAYED")
    transfer("2 Synthetic 2589")
    tabs[7][1], bags[2589] = stack(2589, 0), 7
    event("BAG_UPDATE_DELAYED")
    verifyNoRetrieval()
    assert(not WhatNowCharacter.progress[goal])
    open = false
    event("BANKFRAME_CLOSED")
    assert(hud() == "Check materials")
    event("TRADE_SKILL_SHOW")
    assert(hud() == "Craft items" and current.reservations["bag:2589"] == 4 and not WhatNowCharacter.progress[goal])
    bags[1251] = 4
    event("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[goal].client)
    print("PASS observed bag transfers clear shortages and preserve the stock goal until its output is carried")

    tailors, bags[2589] = true, 2
    SlashCmdList.WHATNOW("keep 2589 0")
    event("SKILL_LINES_CHANGED")
    SlashCmdList.WHATNOW("craft 3755 1")
    tabs[6] = { stack(2589, 9) }
    event("TRADE_SKILL_CLOSE")
    open = true
    event("BANKFRAME_OPENED")
    transfer("4 Synthetic 2589")
    slots, carriedRows[1], tabs[6] = 0, stack(2589, 2), { stack(2996, 2), stack(2589, 3) }
    event("BAG_UPDATE_DELAYED")
    transfer("2 Synthetic 2589")
    slots, carriedRows[1] = 1, nil
    print("PASS exact bank transfer space, lock and binding changes, and a feasible intermediate in full bags")
    assert(not WhatNowCharacter.progress[WhatNowCharacter.craft.key])
    open = false
    event("BANKFRAME_CLOSED")
    event("TRADE_SKILL_SHOW")
    bags[2589], bags[2320], bags[2996] = 20, 0, 4
    slots, stackLimits[2996], carriedRows[1] = 0, 5, stack(2996, 4)
    SlashCmdList.WHATNOW("craft 3755 3")
    local roomGoal = WhatNowCharacter.craft.key
    assert(hud() == "Craft materials" and current.reservations["bag:2589"] == 2,
        "A single verified opening must cap the intermediate batch")
    bags[2320] = 9
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Craft materials", "The blocked final craft must leave the feasible intermediate open")
    carriedRows[1], carriedRows[2] = stack(2996, 2), stack(2996, 2)
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Craft materials" and current.reservations["bag:2589"] == 10)
    bags[2320] = 0
    carriedRows[1].isLocked, carriedRows[2].isLocked = true, true
    event("ITEM_LOCK_CHANGED", 0, 1)
    assert(hud() == "Check bag space" and current.current.item == 2996 and not next(current.reservations))
    event("TRADE_SKILL_ITEM_CRAFTED_RESULT")
    assert(not WhatNowCharacter.progress[roomGoal])
    slots, carriedRows[1], carriedRows[2] = 1, nil, nil
    bags[2589], bags[2320], bags[2996], stackLimits[2996] = 2, 3, nil, nil
    print("PASS intermediate craft batches fit exact output stacks and recheck locked bag room")

    SlashCmdList.WHATNOW("craft 18560 2")
    assert(hud() == "Check cooldown")
    event("TRADE_SKILL_CLOSE")
    tabs[6] = { stack(14256, 9) }
    open = true
    event("BANKFRAME_OPENED")
    transfer("2 Synthetic 14256")
    bags[14256] = 2
    event("BAG_UPDATE_DELAYED")
    assert(hud() ~= "Craft items" and next(current.reservations) == nil)
    open = false
    event("BANKFRAME_CLOSED")
    event("TRADE_SKILL_SHOW")
    assert(hud() == "Check cooldown" and next(current.reservations) == nil)
    assert(forbiddenCalls == 0, "Bank guidance leaves every storage interaction to the player")
    print("PASS bank retrieval helps a verified intermediate and keeps rolling cooldown evidence independent")

    local clock, originalTime = 400, GetTime
    GetTime = function() return clock end
    SlashCmdList.WHATNOW("farm start")
    clock, bags[2589] = 460, 3
    event("BAG_UPDATE_DELAYED")
    SlashCmdList.WHATNOW("farm stop")
    local samples = WhatNowCharacter.samples
    assert(#samples == 1 and samples[1].linenDelta == 1)

    SlashCmdList.WHATNOW("farm start")
    open = true
    event("BANKFRAME_OPENED")
    clock, bags[2589] = 520, 12
    event("BAG_UPDATE_DELAYED")
    open = false
    event("BANKFRAME_CLOSED")
    SlashCmdList.WHATNOW("farm stop")
    assert(#samples == 1, "A bank withdrawal cannot enter the local yield history")

    open, bankType = true, account
    SlashCmdList.WHATNOW("farm start")
    assert(messages[#messages]:find("Close the bank", 1, true))
    open = false
    SlashCmdList.WHATNOW("farm start")
    open = true
    event("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", Enum.PlayerInteractionType.AccountBanker)
    open, clock, bags[2589] = false, 580, 15
    event("BAG_UPDATE_DELAYED")
    event("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Enum.PlayerInteractionType.AccountBanker)
    SlashCmdList.WHATNOW("farm stop")
    assert(#samples == 1)

    SlashCmdList.WHATNOW("farm start")
    clock, bags[2589] = 640, 17
    event("BAG_UPDATE_DELAYED")
    SlashCmdList.WHATNOW("farm stop")
    assert(#samples == 2 and samples[1].linenDelta == 1 and samples[2].linenDelta == 2 and forbiddenCalls == 0)
    GetTime = originalTime
    print("PASS bank overlaps cannot add farm yield and clean measurements still use carried stock")

    do
        local savedMerchant, savedMerchantCount, savedMerchantLink = C_MerchantFrame, GetMerchantNumItems, GetMerchantItemLink
        local savedMaximum, savedAfford, savedBuy = GetMerchantItemMaxStack, CanAffordMerchantItem, BuyMerchantItem
        local savedInfo, savedCash, savedMap = C_Item.GetItemInfo, cash, C_Map.GetBestMapForUnit
        local savedRequiredMoney = C_QuestLog.GetRequiredMoney
        local shown, reads, maximum, stackLimit = false, 0, 20, 20
        local thread = { id = 2320, name = "Synthetic Coarse Thread", price = 20, stackCount = 5, numAvailable = -1,
            isPurchasable = true, isUsable = true, hasExtendedCost = false, isQuestStartItem = false, affordable = true }
        local linen = { id = 2589, name = "Synthetic Linen Cloth", price = 7, stackCount = 1, numAvailable = -1,
            isPurchasable = true, isUsable = true, hasExtendedCost = false, isQuestStartItem = false, affordable = true }
        local offers = { thread }
        GetMerchantNumItems = function()
            reads = reads + 1
            assert(shown, "Closed merchant must not supply material offers")
            return #offers
        end
        GetMerchantItemLink = function(index)
            local offer = offers[index]
            return "|Hitem:" .. offer.id .. ":0|h[" .. offer.name .. "]|h"
        end
        C_MerchantFrame = { GetItemInfo = function(index) return offers[index] end }
        GetMerchantItemMaxStack = function() return maximum end
        CanAffordMerchantItem = function(index) return offers[index].affordable end
        BuyMerchantItem = forbidden
        local binding = Enum.ItemBind.None
        C_Item.GetItemInfo = function(id)
            return savedInfo(id), nil, nil, nil, nil, nil, nil, stackLimit, nil, nil, nil, nil, nil, binding
        end
        C_Map.GetBestMapForUnit = function() return 90001 end
        C_QuestLog.GetRequiredMoney = function(id) return id == 900212 and 480 or savedRequiredMoney(id) end

        local function merchant(open)
            shown = open
            event(open and "MERCHANT_SHOW" or "MERCHANT_CLOSED")
        end
        local function purchase(amount, copper, item)
            assert(hud() == "Buy materials" and current.reservations.cash == copper,
                "A verified ingredient shortage and payable merchant offer must produce buying advice")
            assert(current.current.reason:find(amount .. " " .. item, 1, true) and not detailsShown())
        end
        local function checkMaterials()
            assert(hud() == "Check materials" and not current.reservations.cash)
        end

        tailors, linked, slots, family, cash = true, false, 1, 0, 500
        bags[2589], bags[2320], bags[2996], bags[4238] = 0, 1, 6, 0
        quests, WhatNowCharacter = {}, nil
        event = boot()
        watchPlan()
        event("TRADE_SKILL_SHOW")
        SlashCmdList.WHATNOW("craft Linen Bag 2")
        local stock = WhatNowCharacter.craft
        SlashCmdList.WHATNOW("keep 2320 3")
        SlashCmdList.WHATNOW("materialbudget 100")
        event("TRADE_SKILL_CLOSE")
        checkMaterials()
        merchant(true)
        purchase(10, 40, thread.name)
        local report = readDiagnostic()
        assert(report:find("merchant materials=observed", 1, true) and not report:find(thread.name, 1, true))
        SlashCmdList.WHATNOW("")
        assert(detailsShown())
        SlashCmdList.WHATNOW("")

        local smaller = { id = thread.id, name = thread.name, price = 15, stackCount = 5, numAvailable = 5,
            isPurchasable = true, isUsable = true, hasExtendedCost = false, isQuestStartItem = false, affordable = true }
        offers[2] = smaller
        event("MERCHANT_FILTER_ITEM_UPDATE", thread.id)
        purchase(10, 40, thread.name)
        smaller.numAvailable = -1
        event("MERCHANT_FILTER_ITEM_UPDATE", thread.id)
        purchase(10, 30, thread.name)
        offers[2] = nil
        event("MERCHANT_FILTER_ITEM_UPDATE", thread.id)

        quests = {{ id = 900212, title = "Synthetic costly hand-in", map = 90001,
            x = 0.4, ready = true, complete = true, fee = 480 }}
        event("QUEST_LOG_UPDATE")
        assert(current.reservations.cash == 40 and (not current.next or current.next.quest ~= 900212))
        quests = {}
        event("QUEST_LOG_UPDATE")
        SlashCmdList.WHATNOW("materialbudget auto")
        assert(hud() == "Review vendor materials" and not current.reservations.cash)
        SlashCmdList.WHATNOW("materialbudget 20")
        purchase(5, 20, thread.name)
        SlashCmdList.WHATNOW("materialbudget 100")
        WhatNowCharacter.flight.pending = { fare = 45, cashBefore = cash, point = { map = 99001, x = 0.4, y = 0.5 } }
        SlashCmdList.WHATNOW("reserve 430")
        purchase(5, 20, thread.name)
        SlashCmdList.WHATNOW("reserve 440")
        assert(hud() == "Review vendor materials" and not current.reservations.cash)
        SlashCmdList.WHATNOW("fare release")
        purchase(10, 40, thread.name)
        SlashCmdList.WHATNOW("reserve 0")

        thread.numAvailable = 5
        event("MERCHANT_UPDATE")
        purchase(5, 20, thread.name)
        for _, stockCount in ipairs({ 4, 0, secret }) do
            thread.numAvailable = stockCount
            event("MERCHANT_UPDATE")
            checkMaterials()
        end
        thread.numAvailable, thread.hasExtendedCost = -1, true
        event("MERCHANT_UPDATE")
        checkMaterials()
        thread.hasExtendedCost, thread.currencyID = false, 777
        event("MERCHANT_UPDATE")
        checkMaterials()
        thread.currencyID, thread.isQuestStartItem = nil, true
        event("MERCHANT_UPDATE")
        checkMaterials()
        thread.isQuestStartItem, maximum = false, 5
        event("MERCHANT_UPDATE")
        purchase(5, 20, thread.name)
        maximum, stackLimit = 20, 5
        event("MERCHANT_UPDATE")
        purchase(5, 20, thread.name)
        stackLimit, slots = 20, 0
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Check bag space" and not current.reservations.cash)
        stackLimit, stackLimits[thread.id], carriedRows[1] = 7, 7, stack(thread.id, 1)
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Buy materials", "A confirmed matching carried stack should fit one merchant bundle. Got " .. hud())
        purchase(5, 20, thread.name)
        assert(current.current.reason:find("matching stack in your bags", 1, true))
        local carriedThread = carriedRows[1]
        local function needsRoom()
            assert(hud() == "Check bag space" and not current.reservations.cash)
        end
        carriedThread.isLocked = true
        event("ITEM_LOCK_CHANGED", 0, 1)
        needsRoom()
        carriedThread.isLocked, carriedThread.isBound = false, true
        event("ITEM_LOCK_CHANGED", 0, 1)
        needsRoom()
        carriedThread.isBound, carriedThread.hyperlink = false, "|Hitem:2320:1|h[Synthetic variant]|h"
        event("BAG_UPDATE_DELAYED")
        needsRoom()
        carriedRows[1], binding = stack(thread.id, 1), Enum.ItemBind.OnAcquire
        event("MERCHANT_UPDATE")
        needsRoom()
        binding, stackLimits[thread.id] = Enum.ItemBind.None, 8
        event("MERCHANT_UPDATE")
        needsRoom()
        stackLimits[thread.id], family = 7, 8
        event("BAG_UPDATE_DELAYED")
        needsRoom()
        family, bags[thread.id] = 0, 8
        carriedRows[1], carriedRows[2] = stack(thread.id, 4), stack(thread.id, 4)
        event("BAG_UPDATE_DELAYED")
        needsRoom()
        bags[thread.id], carriedRows[1], carriedRows[2] = 1, stack(thread.id, 1), nil
        SlashCmdList.WHATNOW("materialbudget 19")
        assert(hud() == "Review vendor materials" and not current.reservations.cash)
        SlashCmdList.WHATNOW("materialbudget 100")
        purchase(5, 20, thread.name)
        stackLimit, stackLimits[thread.id], carriedRows[1] = 20, nil, nil
        print("PASS one matching merchant stack limits whole bundles and rechecks lock, binding, size and spending")
        slots, cash = 1, secret
        event("PLAYER_MONEY")
        assert(hud() == "Review vendor materials" and not current.reservations.cash)
        cash, thread.affordable = 500, secret
        event("MERCHANT_UPDATE")
        assert(hud() == "Review vendor materials" and not current.reservations.cash)
        thread.affordable = true

        local beforeClosing = reads
        merchant(false)
        checkMaterials()
        assert(readDiagnostic():find("merchant materials=unknown", 1, true))
        event("MERCHANT_UPDATE")
        assert(reads == beforeClosing)
        linked = true
        event("TRADE_SKILL_SHOW")
        event("TRADE_SKILL_CLOSE")
        merchant(true)
        checkMaterials()
        linked = false
        event("TRADE_SKILL_SHOW")
        event("TRADE_SKILL_CLOSE")
        purchase(10, 40, thread.name)
        event("SKILL_LINES_CHANGED")
        checkMaterials()
        merchant(false)
        event = boot()
        watchPlan()
        merchant(true)
        checkMaterials()
        event("TRADE_SKILL_SHOW")
        event("TRADE_SKILL_CLOSE")
        purchase(10, 40, thread.name)

        cash = 480
        event("PLAYER_MONEY")
        SlashCmdList.WHATNOW("done")
        purchase(10, 40, thread.name)
        assert(not WhatNowCharacter.progress[stock.key])
        bags[2320] = 6
        event("BAG_UPDATE_DELAYED")
        purchase(5, 20, thread.name)
        bags[2320] = 11
        event("BAG_UPDATE_DELAYED")
        checkMaterials()
        assert(not WhatNowCharacter.progress[stock.key] and forbiddenCalls == 0)
        merchant(false)
        event("TRADE_SKILL_SHOW")
        assert(hud() == "Craft items" and current.reservations["bag:2320"] == 3,
            "One free slot holds one crafted bag")
        slots = 2
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Craft items" and current.reservations["bag:2320"] == 6)
        bags[4238] = 2
        event("BAG_UPDATE_DELAYED")
        assert(WhatNowCharacter.progress[stock.key].client)
        print("PASS scoped reagent bundles, material and fare budgets, stale or unavailable offers and observed purchases")

        bags[2996], offers = 0, { linen }
        SlashCmdList.WHATNOW("craft Linen Bag 1")
        event("TRADE_SKILL_CLOSE")
        merchant(true)
        purchase(6, 42, linen.name)
        bags[2589] = 6
        event("BAG_UPDATE_DELAYED")
        checkMaterials()
        merchant(false)
        slots = 3
        event("TRADE_SKILL_SHOW")
        assert(hud() == "Craft materials" and current.reservations["bag:2589"] == 6)
        assert(forbiddenCalls == 0 and not WhatNowCharacter.progress[WhatNowCharacter.craft.key])
        print("PASS merchant shortage advances through a verified intermediate without assuming any craft output")

        C_MerchantFrame, GetMerchantNumItems, GetMerchantItemLink = savedMerchant, savedMerchantCount, savedMerchantLink
        GetMerchantItemMaxStack, CanAffordMerchantItem, BuyMerchantItem = savedMaximum, savedAfford, savedBuy
        C_Item.GetItemInfo, cash, C_Map.GetBestMapForUnit = savedInfo, savedCash, savedMap
        C_QuestLog.GetRequiredMoney = savedRequiredMoney
    end

    C_Bank, BankFrame, C_Container, C_Item = originalBank, originalFrame, originalContainer, originalItem
    C_TradeSkillUI, hooksecurefunc = originalTrade, originalHook
    Enum.BankType, Enum.BagIndex, Enum.PlayerInteractionType = originalBankTypes, originalBags, originalInteraction
    Enum.ItemBind = originalBinding
end

do
    local savedTrade, savedItem, savedFocus = C_TradeSkillUI, C_Item, Enum.RecipeRequirementType
    local restoreOutputSlots = mockFreeOutputSlots()
    local savedProfessions, savedProfessionInfo, savedLocale = GetProfessions, GetProfessionInfo, GetLocale
    local savedTrainer, savedType, savedCash = C_Trainer, Enum.TrainerType, cash
    local savedStep, savedServices = GetTrainerServiceStepIndex, GetNumTrainerServices
    local savedService, savedServiceLine, savedCost = GetTrainerServiceInfo, GetTrainerServiceSkillLine, GetTrainerServiceCost
    local healing, protection, food = 1244436, 17574, 24801
    local native = {
        [healing] = { output = 13446, inputs = { [3713] = 3, [8925] = 1, [13464] = 1 } },
        [protection] = { output = 13457, inputs = { [7068] = 1, [8925] = 1, [13463] = 1 } },
        [food] = { output = 20452, inputs = { [3713] = 1, [20424] = 1 } },
    }
    local bags = { [13446] = 1, [3713] = 8, [8925] = 7, [13464] = 4, [7068] = 7, [13463] = 5, [20424] = 5 }
    local profession, learned, station = 171, true, false
    C_Item = {
        GetItemCount = function(id, bank, uses, reagent, shared)
            assert(bank == false and uses == false and reagent == false and shared == false)
            return bags[id] or 0
        end,
        GetItemInfo = function(id) return "Synthetic " .. id, nil, nil, nil, nil, nil, nil, nil, nil, nil, 5 end,
    }
    Enum.RecipeRequirementType = { SpellFocus = 4 }
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return false end,
        IsTradeSkillGuild = function() return false end,
        IsNPCCrafting = function() return false end,
        GetBaseProfessionInfo = function() return { professionID = profession } end,
        IsRecipeInSkillLine = function(id) return native[id] ~= nil end,
        GetRecipeInfo = function() return { learned = learned, disabled = false, craftable = true } end,
        GetRecipeSchematic = function(id)
            local formula = native[id]
            local reagents = {}
            for item, count in pairs(formula.inputs) do
                reagents[#reagents + 1] = { required = true, quantityRequired = count,
                    reagents = { { itemID = item } } }
            end
            return { outputItemID = formula.output, quantityMin = 1, quantityMax = 1, reagentSlotSchematics = reagents }
        end,
        GetRecipeRequirements = function(id)
            if id == food then return { { type = Enum.RecipeRequirementType.SpellFocus, met = station } } end
        end,
    }
    local cookSlot, trainerLine = nil, "Alchemy"
    local skills = {
        [41] = { "Mining", 150, 225, 186 }, [42] = { "Engineering", 260, 300, 202 },
        [43] = { "First Aid", 285, 300, 129 }, [44] = { "Cooking", 280, 300, 185 },
    }
    GetProfessions = function() return 41, 42, 43, nil, cookSlot end
    GetProfessionInfo = function(index)
        local entry = skills[index]
        if entry then return entry[1], nil, entry[2], entry[3], nil, nil, entry[4] end
    end
    GetLocale = function() return "enUS" end
    Enum.TrainerType = { Pet = 9 }
    C_Trainer = { GetTrainerType = function() return 7 end }
    GetTrainerServiceStepIndex, GetNumTrainerServices = function() return 1 end, function() return 1 end
    GetTrainerServiceInfo = function() return "Synthetic rank offer", "available" end
    GetTrainerServiceSkillLine = function() return trainerLine end
    GetTrainerServiceCost = function() return 25, trainerLine == "Alchemy" end
    cash = 200

    local current
    local function watchPlan()
        local planner = app.Planner.plan
        app.Planner.plan = function(...)
            current = planner(...)
            return current
        end
    end

    quests, WhatNowCharacter = {}, nil
    event = boot()
    watchPlan()
    event("TRADE_SKILL_SHOW")
    SlashCmdList.WHATNOW("keep 3713 2")
    SlashCmdList.WHATNOW("craft Major Healing Potion 2")
    local healGoal = WhatNowCharacter.craft
    assert(healGoal.id == healing and healGoal.output == 13446 and healGoal.target == 3)
    assert(hud() == "Check materials", "The current Alchemy book cannot verify the First Aid recipe")
    profession, learned = 129, false
    event("TRADE_SKILL_DATA_SOURCE_CHANGED")
    assert(hud() == "Check materials" and next(current.reservations) == nil)
    learned = true
    event("TRADE_SKILL_LIST_UPDATE")
    assert(hud() == "Craft items" and not detailsShown())
    assert(current.reservations["bag:3713"] == 6 and current.reservations["bag:8925"] == 2
        and current.reservations["bag:13464"] == 2 and not current.reservations.cash)
    event("TRADE_SKILL_ITEM_CRAFTED_RESULT")
    assert(not WhatNowCharacter.progress[healGoal.key])
    bags[13446] = 3
    event("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[healGoal.key].client)
    print("PASS exact learned Forever First Aid potion, English recipe selection, protected quantity and carried receipt")

    SlashCmdList.WHATNOW("profession alchemy")
    SlashCmdList.WHATNOW("trainingbudget 25")
    event("TRAINER_SHOW")
    assert(hud() == "Keep professions" and not current.reservations.cash and WhatNowCharacter.craft == healGoal)
    trainerLine = "Cooking"
    SlashCmdList.WHATNOW("profession cooking")
    assert(hud() == "Learn Cooking" and current.reservations.cash == 25 and not detailsShown())
    SlashCmdList.WHATNOW("reserve 180")
    assert(hud() == "Check trainer" and not current.reservations.cash)
    cookSlot, profession = 44, 185
    event("SKILL_LINES_CHANGED")
    assert(hud() == "Review professions" and not current.reservations.cash)
    SlashCmdList.WHATNOW("craft 24801 1")
    assert(hud() == "Check requirements" and current.current.destination == "Iron Oven")
    assert(not current.reservations["bag:20424"])
    station = secret
    event("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Check requirements")
    station = true
    event("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Craft items" and current.reservations["bag:20424"] == 1 and current.reservations["bag:3713"] == 1)
    event("TRADE_SKILL_CLOSE")
    assert(hud() == "Check materials" and next(current.reservations) == nil)
    print("PASS Alchemy retention, independent Cooking training and the live Iron Oven gate")

    profession = 171
    event("TRADE_SKILL_SHOW")
    SlashCmdList.WHATNOW("craft Greater Fire Protection Potion 2")
    local fireGoal = WhatNowCharacter.craft
    assert(fireGoal.id == protection and fireGoal.output == 13457 and hud() == "Craft items")
    assert(current.reservations["bag:7068"] == 2 and current.reservations["bag:13463"] == 2
        and current.reservations["bag:8925"] == 2 and not current.reservations.cash)
    WhatNowCharacter.flight = { intent = fireGoal.key, allowance = 50, spent = 10, totalSpent = 26 }
    WhatNowCharacter.progress["quest:900047:6"] = { client = true }
    local packRevision = app.Pack.revision
    event = boot(nil, function(pack)
        pack.predecessor, pack.revision = packRevision, "forever-71346.933"
        pack.professionChoices.alchemy = nil
        for index, recipe in ipairs(pack.recipes) do
            if recipe.id == protection then table.remove(pack.recipes, index) break end
        end
    end)
    watchPlan()
    event("PLAYER_MONEY")
    assert(hud() == "Check craft goal" and not detailsShown())
    SlashCmdList.WHATNOW("")
    assert(detailsShown() and current.current.reason:find("unavailable in the current data pack", 1, true))
    assert(WhatNowCharacter.craft.key == fireGoal.key and not WhatNowCharacter.progress[fireGoal.key])
    assert(next(current.reservations) == nil and WhatNowCharacter.flight.intent == fireGoal.key
        and WhatNowCharacter.flight.spent == 10 and WhatNowCharacter.flight.totalSpent == 26)
    assert(WhatNowCharacter.progress["quest:900047:6"].client)
    print("PASS a retired recipe leaves the original goal and travel history available for rollback")

    bags[900191] = 10
    event = boot(nil, function(pack)
        for _, recipe in ipairs(pack.recipes) do
            if recipe.id == protection then recipe.output = 900191 end
        end
    end)
    watchPlan()
    event("TRADE_SKILL_SHOW")
    assert(hud() == "Check craft goal" and next(current.reservations) == nil and not WhatNowCharacter.progress[fireGoal.key])
    event = boot(nil, function(pack)
        pack.predecessor, pack.revision = packRevision, "forever-71346.934"
        for _, recipe in ipairs(pack.recipes) do
            if recipe.id == protection then
                recipe.name = "Synthetic Fire Potion"
                recipe.inputs["8925"] = 2
            end
        end
    end)
    watchPlan()
    event("TRADE_SKILL_SHOW")
    assert(hud() == "Check materials" and not current.reservations["bag:8925"])
    native[protection].inputs[8925] = 2
    event("TRADE_SKILL_LIST_UPDATE")
    assert(hud() == "Craft items" and current.current.title == "Synthetic Fire Potion"
        and current.reservations["bag:8925"] == 4 and WhatNowCharacter.craft.key == fireGoal.key)
    native[protection].inputs[8925] = 1
    event = boot()
    watchPlan()
    event("TRADE_SKILL_SHOW")
    assert(hud() == "Craft items" and current.reservations["bag:8925"] == 2 and not WhatNowCharacter.progress[fireGoal.key])
    assert(WhatNowCharacter.craft.output == 13457 and WhatNowCharacter.flight.totalSpent == 26)
    print("PASS source changes recheck the live inputs and a different output cannot finish a saved stock goal")

    local clock, oldTime = 400, GetTime
    GetTime = function() return clock end
    SlashCmdList.WHATNOW("farm start")
    clock, bags[2589] = 460, 2
    event("BAG_UPDATE_DELAYED")
    SlashCmdList.WHATNOW("farm stop")
    assert(WhatNowCharacter.samples[1].unsoldVendorValue == 10 and not WhatNowCharacter.progress[fireGoal.key])
    GetTime = oldTime
    print("PASS an unrelated consumable goal does not protect the measured Linen Cloth")

    cash, C_TradeSkillUI, C_Item = savedCash, savedTrade, savedItem
    restoreOutputSlots()
    Enum.RecipeRequirementType, Enum.TrainerType, C_Trainer = savedFocus, savedType, savedTrainer
    GetProfessions, GetProfessionInfo, GetLocale = savedProfessions, savedProfessionInfo, savedLocale
    GetTrainerServiceStepIndex, GetNumTrainerServices = savedStep, savedServices
    GetTrainerServiceInfo, GetTrainerServiceSkillLine, GetTrainerServiceCost = savedService, savedServiceLine, savedCost
end

do
    local previousTrade, previousItem, previousLevel = C_TradeSkillUI, C_Item, UnitLevel
    local previousState, previousQuests, previousWidth = WhatNowCharacter, quests, UIParent.GetWidth
    local previousContainer, previousEnum = C_Container, Enum
    local regular, heavy, cloth = 18629, 18630, 14047
    local native = {
        [regular] = { output = 14529, count = 1, learned = false },
        [heavy] = { output = 14530, count = 2, learned = false },
    }
    local bags = { [cloth] = 9, [14530] = 19 }
    local free, locked, bound, stackLimit = 0, false, false, 20
    local outputLink, stackLink = "item:14530:0", "item:14530:0"
    local linked, writes = false, 0
    UnitLevel = function() return 60 end
    UIParent.GetWidth = function() return 320 end
    C_Item = setmetatable({
        GetItemCount = function(id, bank, uses, reagent, shared)
            assert(bank == false and uses == false and reagent == false and shared == false)
            return bags[id] or 0
        end,
        GetItemMaxStackSizeByID = function() return stackLimit end,
        GetItemInfo = function()
            return "Synthetic bandage", nil, nil, nil, nil, nil, nil, stackLimit, nil, nil, nil, nil, nil, 0
        end,
    }, { __index = previousItem })
    Enum = setmetatable({ BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4,
        ReagentBag = 5, CharacterBankTab_1 = 6 }, ItemBind = { None = 0 } }, { __index = previousEnum })
    C_Container = {
        GetContainerNumFreeSlots = function(bag)
            if bag == 0 then return free, 0 end
            if bag == 1 then return 4, 64 end
            return bag >= 5 and 4 or 0, 0
        end,
        GetContainerNumSlots = function(bag) return bag == 0 and 3 or 0 end,
        GetContainerItemInfo = function(bag, slot)
            if bag == 0 and slot == 1 then return { itemID = 14530, hyperlink = stackLink,
                stackCount = bags[14530], isLocked = locked, isBound = bound } end
            if bag == 0 and slot == 2 then return { itemID = 14529, hyperlink = "item:14529:0",
                stackCount = 1, isLocked = false, isBound = false } end
        end,
    }
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return linked end,
        IsTradeSkillGuild = function() return false end,
        IsNPCCrafting = function() return false end,
        GetBaseProfessionInfo = function() return { professionID = 129 } end,
        IsRecipeInSkillLine = function(id, skill) return skill == 129 and native[id] ~= nil end,
        GetRecipeInfo = function(id) return { learned = native[id].learned, disabled = false, craftable = true } end,
        GetRecipeOutputItemData = function(id)
            return { itemID = native[id].output, hyperlink = id == heavy and outputLink or "item:14529:0" }
        end,
        GetRecipeSchematic = function(id)
            local formula = native[id]
            return { outputItemID = formula.output, quantityMin = 1, quantityMax = 1,
                reagentSlotSchematics = {{ required = true, quantityRequired = formula.count,
                    reagents = {{ itemID = cloth }} }} }
        end,
        CraftRecipe = function() writes = writes + 1 end,
    }
    quests = {{ id = 943042, title = "Synthetic preceding quest", map = 90001, ready = false }}
    WhatNowCharacter = nil
    local update = boot()
    local saved = WhatNowCharacter
    local ledger = { intent = saved.current, allowance = 30, spent = 7, totalSpent = 18 }
    saved.flight = ledger
    SlashCmdList.WHATNOW("goal quests")
    SlashCmdList.WHATNOW("keep 14047 4")
    local current
    local originalPlan = app.Planner.plan
    app.Planner.plan = function(...)
        current = originalPlan(...)
        return current
    end
    SlashCmdList.WHATNOW("settings")
    local panel = assert(namedFrame("WhatNowSettings"))
    local function button(label)
        for _, object in ipairs(frames) do
            if object.kind == "Button" and object.text == label and object.enabled then
                local node = object
                while node and node ~= panel and node:IsShown() do node = node.parent end
                if node == panel and panel:IsShown() then return object end
            end
        end
    end
    local tab = assert(button("Stock"), "Settings must offer a stock-goal page")
    tab.scripts.OnClick(tab)
    assert(tab.width >= 74 and button("Commands").points.TOPLEFT[2] < 0,
        "The stock tab must fit by wrapping the navigation on a narrow screen")
    assert(not button("Runecloth Bandage") and not button("Heavy Runecloth Bandage"))
    update("TRADE_SKILL_SHOW")
    assert(not button("Runecloth Bandage"))
    native[regular].learned, native[heavy].learned = true, true
    update("TRADE_SKILL_DATA_SOURCE_CHANGED")
    assert(button("Runecloth Bandage"), "Late profession data should populate verified recipes in open Settings")
    local chooseHeavy = assert(button("Heavy Runecloth Bandage"))
    local amount = assert(namedFrame("WhatNowStockAmount"))
    amount:SetText("11")
    chooseHeavy.scripts.OnClick(chooseHeavy)
    assert(not saved.craft)
    amount:SetText("3")
    chooseHeavy.scripts.OnClick(chooseHeavy)
    local target = assert(saved.craft)
    assert(target.output == 14530 and target.target == 22 and hud() == "Craft items")
    assert(current.reservations["bag:14047"] == 2, "A two-craft material allowance must fit the one unit of output room")
    assert(not current.reservations.cash and saved.flight == ledger and ledger.totalSpent == 18
        and not saved.progress[target.key] and writes == 0)

    SlashCmdList.WHATNOW("")
    SlashCmdList.WHATNOW("")
    locked = true
    update("ITEM_LOCK_CHANGED", 0, 1)
    assert(hud() == "Check bag space" and not next(current.reservations) and not detailsShown())
    SlashCmdList.WHATNOW("")
    assert(detailsShown() and current.current.reason:find("Heavy Runecloth Bandage", 1, true)
        and current.current.reason:find("regular bags", 1, true))
    SlashCmdList.WHATNOW("")
    locked, bound = false, true
    update("ITEM_LOCK_CHANGED", 0, 1)
    assert(hud() == "Check bag space", "A bound stack does not prove space for an unbound result")
    bound, stackLink = false, "item:14530:4"
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check bag space", "A different item variant does not establish exact output room")
    stackLink, stackLimit, free = outputLink, nil, secret
    update("ITEM_DATA_LOAD_RESULT", 14530, true)
    assert(hud() == "Check bag space" and not next(current.reservations), "Unknown room cannot certify a craft")
    free = 1
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Craft items" and current.reservations["bag:14047"] == 2)
    stackLimit = 20
    update("ITEM_DATA_LOAD_RESULT", 14530, true)
    assert(hud() == "Craft items" and current.reservations["bag:14047"] == 4,
        "An empty regular slot and the current stack limit can fit both crafts above the protected reserve")

    SlashCmdList.WHATNOW("settings")
    local chooseRegular = assert(button("Runecloth Bandage"))
    native[regular].count = 2
    chooseRegular.scripts.OnClick(chooseRegular)
    assert(saved.craft == target and not button("Runecloth Bandage"),
        "Selection rechecks the schematic even if the displayed button was stale")
    native[regular].count = 1
    linked = true
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(not button("Heavy Runecloth Bandage") and not next(current.reservations))
    linked = false
    update("TRADE_SKILL_DATA_SOURCE_CHANGED")
    update("TRADE_SKILL_ITEM_CRAFTED_RESULT")
    assert(not saved.progress[target.key], "A craft event without the target stock cannot finish the goal")
    bags[cloth], bags[14530] = 5, 21
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check materials" and not current.reservations["bag:14047"] and not saved.progress[target.key])
    local previousMap, previousSubzone = C_Map, GetSubZoneText
    C_Map = setmetatable({
        GetBestMapForUnit = function() return 1430 end,
        GetPlayerMapPosition = function() return { GetXY = function() return 0.467, 0.650 end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
    }, { __index = previousMap })
    GetSubZoneText = function() return "Deadwind Pass" end
    update("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Find Runecloth" and current.current.bearing and current.current.item == cloth
        and current.current.reason:find("Collect 1 more Runecloth", 1, true) and not saved.progress[target.key])
    C_Map, GetSubZoneText = previousMap, previousSubzone
    update("ZONE_CHANGED_NEW_AREA")
    bags[14530] = 22
    update("BAG_UPDATE_DELAYED")
    assert(saved.progress[target.key].client)
    local clear = assert(button("Clear goal"))
    clear.scripts.OnClick(clear)
    assert(not saved.craft and saved.progress[target.key].client)
    SlashCmdList.WHATNOW("craft 18629 1")
    assert(saved.craft.output == 14529 and saved.craft.target == 1 and hud() == "Craft items"
        and current.reservations["bag:14047"] == 1 and writes == 0)
    update("TRADE_SKILL_CLOSE")
    assert(hud() == "Check materials" and not current.reservations["bag:14047"])
    assert(not button("Runecloth Bandage"))
    assert(ledger.totalSpent == 18)

    C_TradeSkillUI, C_Item, UnitLevel = previousTrade, previousItem, previousLevel
    C_Container, Enum = previousContainer, previousEnum
    WhatNowCharacter, quests, UIParent.GetWidth = previousState, previousQuests, previousWidth
    print("PASS endgame First Aid stock menu, exact output room, protected Runecloth and observed completion")
end

do
    local savedTrade, savedItem, savedContainer, savedEnum = C_TradeSkillUI, C_Item, C_Container, Enum
    local savedFrame, savedQuests, savedCharacter = ProfessionsFrame, quests, WhatNowCharacter
    local savedRegistry, savedCash = EventRegistry, cash
    local recipeID, outputID, materialID, skillLine = 974001, 974002, 2589, 974004
    local recipeName = "Synthetic precision fittings"
    local ready, visible, linked, learned, recraft = true, true, false, true, false
    local slots, maximum, yield, output, stock, materials = 1, 4, 3, outputID, 1, 12
    local cooldown, charges, maxCharges, requirement, daily = nil, nil, nil, true, false
    local currency, variable, alternative, writes = nil, false, false, 0
    local otherProfession, otherSelection = false, false
    Enum = setmetatable({ BagIndex = { Backpack = 0 }, ItemBind = { None = 0 }, TradeskillRecipeType = { Item = 1 },
        TradeskillSlotDataType = { Reagent = 1 }, CraftingReagentType = { Basic = 1 } }, { __index = savedEnum })
    C_Container = { GetContainerNumFreeSlots = function() return slots, 0 end, GetContainerNumSlots = function() return 10 end }
    C_Item = setmetatable({
        GetItemCount = function(id)
            if id == outputID then return stock end
            if id == materialID then return materials end
            return 0
        end,
        GetItemMaxStackSizeByID = function(id) if id == outputID then return maximum end end,
        GetItemInfo = function()
            return "Synthetic material", nil, nil, nil, nil, nil, nil, 20, nil, nil, 7, nil, nil, 0
        end,
    }, { __index = savedItem })
    local function info(id)
        if id == recipeID then
            return { recipeID = id, name = recipeName, learned = learned, disabled = false,
                craftable = ready, supportsQualities = false, supportsCraftingStats = false }
        end
    end
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return linked end,
        IsTradeSkillGuild = function() return false end,
        IsNPCCrafting = function() return false end,
        GetBaseProfessionInfo = function() return { professionID = otherProfession and skillLine + 1 or skillLine } end,
        IsRecipeInSkillLine = function(id, profession) return id == recipeID and profession == skillLine end,
        GetRecipeInfo = info,
        GetRecipeCooldown = function() return cooldown, daily, charges, maxCharges end,
        GetRecipeRequirements = function() return {{ met = requirement, type = 0 }} end,
        GetRecipeSchematic = function(id, isRecraft)
            if id ~= recipeID or isRecraft then return end
            local options = {{ itemID = materialID, currencyID = currency }}
            if alternative then options[2] = { itemID = materialID + 1 } end
            return { recipeID = id, recipeType = 1, isRecraft = false, name = recipeName, outputItemID = output,
                quantityMin = yield, quantityMax = variable and yield + 1 or yield,
                reagentSlotSchematics = {{ required = true, hiddenInCraftingForm = false, reagentType = 1,
                    dataSlotType = 1, quantityRequired = 2, variableQuantities = {}, reagents = options }} }
        end,
        CraftRecipe = function() writes = writes + 1 end,
    }
    ProfessionsFrame = { CraftingPage = { SchematicForm = {
        IsVisible = function() return visible end,
        GetRecipeInfo = function() return info(otherSelection and recipeID + 1 or recipeID) end,
        GetTransaction = function() return { IsRecraft = function() return recraft end } end,
    } } }
    local selectionChanged
    EventRegistry = { RegisterCallback = function(_, event, callback)
        if event == "Professions.RecipeSelected" then selectionChanged = callback end
    end }
    quests, WhatNowCharacter, cash = {}, nil, 123
    local update = boot()
    local plan
    local originalPlan = app.Planner.plan
    app.Planner.plan = function(...)
        plan = originalPlan(...)
        return plan
    end
    SlashCmdList.WHATNOW("settings")
    local panel = assert(namedFrame("WhatNowSettings"))
    local function button(label)
        for _, object in ipairs(frames) do
            if object.kind == "Button" and object.text == label and object.enabled then
                local node = object
                while node and node ~= panel and node:IsShown() do node = node.parent end
                if node == panel and panel:IsShown() then return object end
            end
        end
    end
    local tab = assert(button("Stock"))
    tab.scripts.OnClick(tab)
    update("TRADE_SKILL_SHOW")
    local choose = assert(button(recipeName), "The current confirmed recipe should be offered in Stock outside the pack")
    local amount = assert(namedFrame("WhatNowStockAmount"))
    amount:SetText("5")
    otherSelection = true
    choose.scripts.OnClick(choose)
    assert(not WhatNowCharacter.craft, "A stale Stock button must not select the old recipe")
    otherSelection = false
    assert(selectionChanged)()
    choose = assert(button(recipeName))
    choose.scripts.OnClick(choose)
    local target = assert(WhatNowCharacter.craft)
    assert(target.id == recipeID and target.output == outputID and target.target == 6)
    assert(hud() == "Craft items" and plan.reservations["bag:" .. materialID] == 2,
        "One slot with four spaces holds one three-item craft")
    assert(writes == 0 and not WhatNowCharacter.progress[target.key])

    slots = 2
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Craft items" and plan.reservations["bag:" .. materialID] == 4)
    slots, maximum = 1, 2
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check bag space" and not next(plan.reservations))
    slots, maximum, cooldown, charges, maxCharges = 2, 4, 90, 1, 2
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Craft items" and plan.reservations["bag:" .. materialID] == 2)
    charges = 0
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Check cooldown" and not next(plan.reservations))
    cooldown, charges, maxCharges, daily = nil, nil, nil, true
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Craft items" and plan.reservations["bag:" .. materialID] == 2,
        "A ready daily recipe with no charge count can plan one craft")
    daily = false
    cooldown, charges, maxCharges, requirement = nil, nil, nil, false
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Check requirements" and not next(plan.reservations))
    requirement, variable = true, true
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(not button(recipeName) and not next(plan.reservations) and WhatNowCharacter.craft == target)
    variable, currency = false, 42
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(not button(recipeName) and not next(plan.reservations))
    currency, alternative = nil, true
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(not button(recipeName) and not next(plan.reservations))
    alternative, linked = false, true
    update("TRADE_SKILL_DATA_SOURCE_CHANGED")
    assert(not button(recipeName) and not next(plan.reservations))
    linked, learned = false, false
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(not button(recipeName) and not next(plan.reservations))
    learned, recraft = true, true
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(not button(recipeName) and not next(plan.reservations))
    recraft, otherProfession = false, true
    update("TRADE_SKILL_DATA_SOURCE_CHANGED")
    assert(not button(recipeName) and not next(plan.reservations))
    otherProfession, output = false, outputID + 10
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(not next(plan.reservations) and WhatNowCharacter.craft == target)

    output = outputID
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Craft items")
    local oldMerchant, oldCount, oldLink = C_MerchantFrame, GetMerchantNumItems, GetMerchantItemLink
    local oldMaximum, oldAfford, oldBuy = GetMerchantItemMaxStack, CanAffordMerchantItem, BuyMerchantItem
    local offer = { name = "Synthetic cloth offer", price = 8, stackCount = 1, numAvailable = -1,
        isPurchasable = true, isUsable = true, hasExtendedCost = false, isQuestStartItem = false }
    C_MerchantFrame = { GetItemInfo = function() return offer end }
    GetMerchantNumItems = function() return 1 end
    GetMerchantItemLink = function() return "|Hitem:2589:0|h[Synthetic cloth]|h" end
    GetMerchantItemMaxStack = function() return 20 end
    CanAffordMerchantItem = function() return true end
    BuyMerchantItem = function() writes = writes + 1 end
    update("TRADE_SKILL_CLOSE")
    materials = 0
    SlashCmdList.WHATNOW("materialbudget 50")
    update("MERCHANT_SHOW")
    assert(hud() == "Buy materials" and plan.reservations.cash == 32 and not plan.reservations["bag:" .. materialID],
        "A current merchant can fill the observed selected recipe's shortage after closing the profession pane")
    SlashCmdList.WHATNOW("reserve 120")
    assert(not plan.reservations.cash, "The current offer must honor the cash reserve")
    SlashCmdList.WHATNOW("reserve 0")
    update("SKILL_LINES_CHANGED")
    assert(hud() == "Check recipe" and not next(plan.reservations), "A skill change withdraws the cached material plan")
    update("MERCHANT_CLOSED")
    C_MerchantFrame, GetMerchantNumItems, GetMerchantItemLink = oldMerchant, oldCount, oldLink
    GetMerchantItemMaxStack, CanAffordMerchantItem, BuyMerchantItem = oldMaximum, oldAfford, oldBuy
    materials = 12

    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.craft.key == target.key and WhatNowCharacter.craft.output == outputID
            and WhatNowCharacter.craft.inputs[tostring(materialID)] == 2 and not WhatNowCharacter.progress[target.key])
    end
    update = boot()
    assert(WhatNowCharacter.craft.key == target.key and hud() == "Check recipe")
    SlashCmdList.WHATNOW("goal gold")
    local market = app.Economy.marketReview(WhatNowCharacter, {
        commodityMarket = { item = materialID }, linenStock = materials, linenVendor = 7,
    })
    assert(market and not market.reason:find("unreserved", 1, true), "The saved stock goal protects those inputs after reload")
    SlashCmdList.WHATNOW("goal professions")
    update("TRADE_SKILL_SHOW")
    assert(hud() == "Craft items")
    update("TRADE_SKILL_CLOSE")
    assert(not WhatNowCharacter.progress[target.key])
    stock = 6
    update("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[target.key].client and writes == 0)
    C_TradeSkillUI, C_Item, C_Container, Enum = savedTrade, savedItem, savedContainer, savedEnum
    ProfessionsFrame, quests, WhatNowCharacter = savedFrame, savedQuests, savedCharacter
    EventRegistry, cash = savedRegistry, savedCash
    print("PASS selected learned item recipe plans fixed output, live craftability and preserved stock")
end

do
    local globals = {
        "C_Map", "C_Item", "C_Container", "C_TradeSkillUI", "Enum", "bit", "GetProfessions", "GetProfessionInfo",
        "GetServerTime", "GetPlayerFacing", "IsInInstance", "C_MerchantFrame", "GetMerchantNumItems", "GetMerchantItemLink",
        "GetMerchantItemMaxStack", "CanAffordMerchantItem", "BuyMerchantItem",
    }
    local old, savedState, savedQuests, savedClass = {}, WhatNowCharacter, quests, class
    for _, name in ipairs(globals) do old[name] = _G[name] end
    local dreamfoil, icecap, vial, fire = 13463, 13467, 8925, 7068
    local recipes = { [17574] = { output = 13457, [dreamfoil] = 1, [fire] = 1, [vial] = 1 },
        [17580] = { output = 13444, [dreamfoil] = 3, [icecap] = 2, [vial] = 1 } }
    local names = { [dreamfoil] = "Dreamfoil", [icecap] = "Icecap", [vial] = "Crystal Vial",
        [13457] = "Greater Fire Protection Potion", [13444] = "Major Mana Potion" }
    local stock = { [dreamfoil] = 0, [icecap] = 0, [vial] = 2, [fire] = 1 }
    local skill, herbProfession, alchemyProfession, learned, readable, linked = 270, 182, 171, true, true, false
    local map, x, y, inInstance, now = 1447, 0.426, 0.302, false, 1800020000
    local free, herbFree, bagFamily, itemFamily, stack, locked = 1, 0, 32, 32, nil, false
    local offer, buys = false, 0
    local function link(id) return "|Hitem:" .. id .. ":0|h[" .. (names[id] or "Synthetic item") .. "]|h" end
    Enum = setmetatable({ BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 },
        ItemBind = { None = 0 } }, { __index = old.Enum })
    bit = { band = function(left, right) return left == right and left or 0 end }
    GetProfessions = function() return 1, 2 end
    GetProfessionInfo = function(index)
        if index == 1 then return "Synthetic Alchemy", nil, 300, 300, nil, nil, alchemyProfession end
        if index == 2 then return "Synthetic Herbalism", nil, skill, 300, nil, nil, herbProfession end
    end
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
    }, { __index = old.C_Map })
    GetServerTime = function() return now end
    GetPlayerFacing = function() return 0 end
    IsInInstance = function() return inInstance end
    C_Item = setmetatable({
        GetItemCount = function(id) return stock[id] or 0 end,
        GetItemFamily = function(id) if id == dreamfoil or id == icecap then return itemFamily end end,
        GetItemMaxStackSizeByID = function() return 20 end,
        GetItemInfo = function(item)
            local id = item
            if type(item) == "string" then local _, parsed = app.Gear.itemReference(item) id = parsed end
            if id then return names[id], link(id), nil, nil, nil, nil, nil, 20, nil, nil, 10, nil, nil, 0 end
        end,
    }, { __index = old.C_Item })
    C_Container = {
        GetContainerNumFreeSlots = function(bag)
            if bag == 0 then return free, 0 elseif bag == 1 then return herbFree, bagFamily end
            return 0, 0
        end,
        GetContainerNumSlots = function(bag) return bag == 1 and 8 or 0 end,
        GetContainerItemInfo = function(bag, index)
            if bag == 1 and index == 1 and stack then
                return { itemID = dreamfoil, hyperlink = link(dreamfoil), stackCount = stack, isLocked = locked, isBound = false }
            end
        end,
    }
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return linked end,
        IsTradeSkillGuild = function() return false end,
        IsNPCCrafting = function() return false end,
        GetBaseProfessionInfo = function() return { professionID = 171 } end,
        IsRecipeInSkillLine = function(id, line) return recipes[id] ~= nil and line == 171 end,
        GetRecipeInfo = function(id)
            local recipe = recipes[id]
            if readable and recipe then
                local ready = true
                for item, count in pairs(recipe) do
                    if type(item) == "number" and stock[item] < count then ready = false end
                end
                return { recipeID = id, learned = learned, disabled = false, craftable = ready }
            end
        end,
        GetRecipeSchematic = function(id)
            local recipe = recipes[id]
            if readable and recipe then
                local inputs = {}
                for item, count in pairs(recipe) do
                    if type(item) == "number" then
                        inputs[#inputs + 1] = { required = true, quantityRequired = count, reagents = {{ itemID = item }} }
                    end
                end
                return { outputItemID = recipe.output, quantityMin = 1, quantityMax = 1, reagentSlotSchematics = inputs }
            end
        end,
    }
    GetMerchantNumItems = function() return offer and 1 or 0 end
    GetMerchantItemLink = function() return link(dreamfoil) end
    GetMerchantItemMaxStack = function() return 20 end
    CanAffordMerchantItem = function() return true end
    BuyMerchantItem = function() buys = buys + 1 end
    C_MerchantFrame = { GetItemInfo = function()
        return { name = "Dreamfoil", stackCount = 1, price = 11, numAvailable = -1, isUsable = true,
            hasExtendedCost = false, isPurchasable = true, isQuestStartItem = false }
    end }
    WhatNowCharacter, quests = nil, {}
    local update = boot()
    local function arrow() return namedFrame("WhatNowDirectionArrow"):IsShown() end
    update("TRADE_SKILL_SHOW")
    SlashCmdList.WHATNOW("craft 17574 1")
    local goal = assert(WhatNowCharacter.craft)
    assert(hud() == "Find Dreamfoil" and select(2, hud()) == "Northern Azshara" and arrow(),
        "A nearby learned Herbalism source should route the current Dreamfoil shortage")
    SlashCmdList.WHATNOW("keep 13463 1")
    update("TRADE_SKILL_CLOSE")
    assert(hud() == "Find Dreamfoil" and WhatNowCharacter.craft == goal)
    local plan, planner = nil, app.Planner.plan
    app.Planner.plan = function(...)
        plan = planner(...)
        return plan
    end
    for _, token in ipairs(app.Pack.classes) do
        class = token
        update("SKILL_LINES_CHANGED")
        assert(hud() == "Find Dreamfoil" and not next(plan.reservations)
            and plan.current.reason:find("Collect 2 more Dreamfoil", 1, true))
    end
    x = 0.526
    update("PLAYER_STOPPED_MOVING")
    assert(hud() == "Gather Dreamfoil" and not arrow() and not detailsShown()
        and namedFrame("WhatNowObjectiveIcon").target.item == dreamfoil)

    stock[dreamfoil], free, herbFree = 1, 0, 1
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Gather Dreamfoil", "An empty compatible herb bag can hold the missing materials")
    bagFamily = 64
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check bag space" and not arrow())
    bagFamily, itemFamily = 32, secret
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check bag space")
    itemFamily, herbFree, stack = 32, 0, 1
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Gather Dreamfoil", "A compatible unlocked partial stack can hold the next herb")
    locked = true
    update("ITEM_LOCK_CHANGED", 1, 1)
    assert(hud() == "Check bag space")
    locked, free = false, 1
    herbProfession, skill, learned = 182, 269, true
    update("SKILL_LINES_CHANGED")
    assert(hud() == "Check materials")
    skill, alchemyProfession = secret, 171
    update("SKILL_LINES_CHANGED")
    assert(hud() == "Check materials")
    skill, alchemyProfession = 270, 164
    update("SKILL_LINES_CHANGED")
    assert(hud() == "Check materials")
    alchemyProfession, learned = 171, false
    update("SKILL_LINES_CHANGED")
    assert(hud() == "Check materials")
    learned, linked = true, true
    update("TRADE_SKILL_SHOW")
    assert(hud() == "Check materials")
    linked = false
    update("TRADE_SKILL_DATA_SOURCE_CHANGED")
    assert(hud() == "Gather Dreamfoil")
    update("TRADE_SKILL_CLOSE")
    offer = true
    SlashCmdList.WHATNOW("materialbudget 100")
    update("MERCHANT_SHOW")
    assert(hud() == "Buy materials" and plan.reservations.cash == 11 and not arrow())
    update("MERCHANT_CLOSED")
    assert(hud() == "Gather Dreamfoil" and not next(plan.reservations) and buys == 0)

    map, x, y = 1423, 0.624, 0.503
    update("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Find Dreamfoil" and select(2, hud()) == "Central Eastern Plaguelands" and arrow())
    SlashCmdList.WHATNOW("session 30")
    now = now + 1800
    update("PLAYER_MONEY")
    assert(hud() ~= "Find Dreamfoil" and not arrow(), "An expired window withdraws the search")
    SlashCmdList.WHATNOW("session auto")
    inInstance = true
    update("ZONE_CHANGED")
    assert(hud() == "Check materials" and not arrow())
    inInstance = false
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() ~= "Find Dreamfoil" and not arrow())
    SlashCmdList.WHATNOW("content pve")
    assert(hud() == "Find Dreamfoil")

    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.craft.key == goal.key and WhatNowCharacter.prefs.materialReserve[dreamfoil] == 1)
    end
    update = boot()
    assert(hud() == "Find Dreamfoil" and WhatNowCharacter.craft.key == goal.key,
        "Revalidate the learned curated schematic on reload with current skill and stock")
    readable = false
    update = boot()
    assert(hud() == "Check materials" and not arrow())
    readable = true
    stock[dreamfoil] = 2
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Open profession" and not WhatNowCharacter.progress[goal.key])
    update("TRADE_SKILL_SHOW")
    assert(hud() == "Craft items")
    update("TRADE_SKILL_ITEM_CRAFTED_RESULT")
    assert(not WhatNowCharacter.progress[goal.key])
    stock[13457] = 1
    update("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[goal.key].client)

    map, x, y, skill = 1452, 0.624, 0.417, 289
    update("ZONE_CHANGED_NEW_AREA")
    SlashCmdList.WHATNOW("craft 17580 1")
    local manaGoal = assert(WhatNowCharacter.craft)
    assert(manaGoal.output == 13444 and hud() == "Check materials")
    skill = 290
    update("SKILL_LINES_CHANGED")
    assert(hud() == "Find Icecap" and select(2, hud()) == "North of Everlook" and arrow())
    x, y = 0.624, 0.317
    update("PLAYER_STOPPED_MOVING")
    assert(hud() == "Gather Icecap" and not arrow())
    stock[icecap] = 2
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check materials" and not WhatNowCharacter.progress[manaGoal.key],
        "Covering Icecap leaves the other shortage open")
    stock[dreamfoil] = 4
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Craft items" and not WhatNowCharacter.progress[manaGoal.key])
    stock[13444] = 1
    update("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[manaGoal.key].client and buys == 0)

    WhatNowCharacter, quests, class = savedState, savedQuests, savedClass
    for _, name in ipairs(globals) do _G[name] = old[name] end
    print("PASS verified local herbs serve a stock shortage through bag and recipe changes, reload and completion")
end

do
    local originalTrade, originalTimer, originalDate, originalClock = C_TradeSkillUI, C_Timer, C_DateAndTime, GetTime
    local restoreOutputSlots = mockFreeOutputSlots()
    local originalItemCount, originalRequirementType = C_Item.GetItemCount, Enum.RecipeRequirementType
    local originalMap, originalInfo, originalSubzone = C_Map.GetBestMapForUnit, C_Map.GetMapInfo, GetSubZoneText
    local originalLocale, originalFaction, originalLevel = GetLocale, UnitFactionGroup, UnitLevel
    local originalItemInfo, originalMode = C_Item.GetItemInfo, C_GameRules.GetActiveGameMode
    local recipe, item, reagent = 18560, 14342, 14256
    local clock, recipeReadyAt, dailyResetAt = 100, 120, 110
    local felcloth, mooncloth, focus = 4, 0, true
    local craftable, linked, disabled, dailyFlag, restricted = true, false, false, false, false
    local requirements, wake, timerCount, writes = "focus", nil, 0, 0
    GetTime = function() return clock end
    C_DateAndTime = {
        GetSecondsUntilDailyReset = function()
            return clock < dailyResetAt and dailyResetAt - clock or dailyResetAt + 86400 - clock
        end,
    }
    Enum.RecipeRequirementType = { SpellFocus = 0, Area = 2 }
    C_Item.GetItemCount = function(id)
        if id == item then return mooncloth end
        if id == reagent then return felcloth end
        return 0
    end
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return linked end,
        IsTradeSkillGuild = function() return false end,
        IsNPCCrafting = function() return false end,
        GetBaseProfessionInfo = function() return { professionID = 197 } end,
        IsRecipeInSkillLine = function(id, skill) return id == recipe and skill == 197 end,
        GetRecipeInfo = function() return { learned = true, disabled = disabled, craftable = craftable } end,
        GetRecipeSchematic = function()
            return { outputItemID = item, quantityMin = 1, quantityMax = 1, reagentSlotSchematics = {
                { required = true, quantityRequired = 2, reagents = { { itemID = reagent } } },
            } }
        end,
        GetRecipeRequirements = function()
            if requirements == "focus" then return { { type = 0, met = focus } } end
            return { { type = 2, met = true } }
        end,
        GetRecipeCooldown = function(id)
            assert(id == recipe)
            if restricted then return secret end
            if clock < recipeReadyAt then return recipeReadyAt - clock, dailyFlag, 0, 1 end
        end,
        CraftRecipe = function() writes = writes + 1 end,
    }
    C_Timer = {
        NewTimer = function(wait, callback)
            timerCount = timerCount + 1
            wake = { at = clock + wait, callback = callback, Cancel = function(self) self.cancelled = true end }
            return wake
        end,
    }
    local currentPlan
    local function trackPlan()
        local planner = app.Planner.plan
        app.Planner.plan = function(...)
            currentPlan = planner(...)
            return currentPlan
        end
    end
    WhatNowCharacter, quests = nil, {}
    event = boot()
    trackPlan()
    SlashCmdList.WHATNOW("craft 18560 2")
    local key = WhatNowCharacter.craft.key
    assert(hud() == "Check materials" and not detailsShown())
    event("TRADE_SKILL_SHOW")
    assert(hud() == "Check cooldown" and wake.at == recipeReadyAt and not currentPlan.reservations["bag:14256"])
    local remainingBeforeReset = C_DateAndTime.GetSecondsUntilDailyReset()
    clock = dailyResetAt
    event("QUEST_LOG_UPDATE")
    assert(C_DateAndTime.GetSecondsUntilDailyReset() > remainingBeforeReset and hud() == "Check cooldown"
        and wake.at == recipeReadyAt and timerCount == 1 and not WhatNowCharacter.progress[key])
    local oldWake = wake
    dailyFlag = true
    event("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Check cooldown" and oldWake.cancelled and not currentPlan.current.recipeRecheckAt)
    dailyFlag, restricted = false, true
    event("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Check cooldown" and not currentPlan.current.recipeRecheckAt)
    restricted = false
    event("TRADE_SKILL_DETAILS_UPDATE")
    assert(wake ~= oldWake and not wake.cancelled)
    focus = false
    clock = recipeReadyAt
    wake.callback()
    assert(hud() == "Check requirements" and not currentPlan.reservations["bag:14256"])
    print("PASS native recipe cooldown survives a daily reset, with fresh verification at expiry")

    focus, requirements = true, "other"
    event("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Check requirements", "A different met requirement cannot stand in for spell focus")
    requirements, craftable = "focus", false
    event("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Check materials")
    craftable, linked = true, true
    event("TRADE_SKILL_DATA_SOURCE_CHANGED")
    assert(hud() == "Check materials")
    linked = false
    disabled = true
    event("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Check materials" and not currentPlan.reservations["bag:14256"])
    disabled = false
    event("TRADE_SKILL_DATA_SOURCE_CHANGED")
    assert(hud() == "Craft items" and currentPlan.reservations["bag:14256"] == 2 and not detailsShown())
    SlashCmdList.WHATNOW("keep 14256 3")
    assert(hud() == "Check materials" and not currentPlan.reservations["bag:14256"])
    SlashCmdList.WHATNOW("keep 14256 0")
    assert(hud() == "Craft items" and currentPlan.reservations["bag:14256"] == 2)
    print("PASS Mooncloth requires native focus, craftability and accessible reagents for one use")

    event("TRADE_SKILL_ITEM_CRAFTED_RESULT")
    assert(not WhatNowCharacter.progress[key], "The craft event alone cannot complete the stock target")
    mooncloth, felcloth, recipeReadyAt = 1, 2, clock + 40
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check cooldown" and not WhatNowCharacter.progress[key])
    local closedWake = wake
    event("TRADE_SKILL_CLOSE")
    assert(closedWake.cancelled and hud() == "Check materials")
    event("PLAYER_LEAVING_WORLD")
    event = boot()
    trackPlan()
    closedWake.callback()
    assert(WhatNowCharacter.craft.key == key and hud() == "Check materials" and not WhatNowCharacter.progress[key])
    local cooldownRead = C_TradeSkillUI.GetRecipeCooldown
    C_TradeSkillUI.GetRecipeCooldown = nil
    event("TRADE_SKILL_SHOW")
    assert(hud() == "Check cooldown" and not currentPlan.current.recipeRecheckAt)
    C_TradeSkillUI.GetRecipeCooldown = cooldownRead
    event("TRADE_SKILL_LIST_UPDATE")
    assert(hud() == "Check cooldown" and currentPlan.current.recipeRecheckAt == recipeReadyAt)
    clock = recipeReadyAt
    wake.callback()
    assert(hud() == "Craft items" and currentPlan.reservations["bag:14256"] == 2)
    mooncloth, felcloth = 2, 0
    event("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[key].client and not currentPlan.reservations["bag:14256"] and writes == 0)
    print("PASS Mooncloth stock receipts, closed and reloaded windows, and read-only guidance")

    local map, subzone, faction, level, mode = 1448, "Ruins of Constellas", "Alliance", 60, 123
    C_Map.GetBestMapForUnit = function() return map end
    C_Map.GetMapInfo = function() return { name = "Felwood" } end
    GetSubZoneText = function() return subzone end
    GetLocale = function() return "enUS" end
    UnitFactionGroup = function() return faction end
    UnitLevel = function() return level end
    C_GameRules.GetActiveGameMode = function() return mode end
    C_Item.GetItemInfo = function(id)
        if id == reagent then return "Synthetic Felcloth", nil, nil, nil, nil, nil, nil, nil, nil, nil, 10 end
    end
    focus = false
    SlashCmdList.WHATNOW("craft 18560 2")
    local gathering = WhatNowCharacter.craft.key
    assert(hud() == "Gather Felcloth" and currentPlan.current.destination == "Ruins of Constellas")
    map = 90008
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check materials", "The native map ID controls the site, independent of the display label")
    map, subzone, faction = 1447, "Legashi Stronghold", "Horde"
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Gather Felcloth" and currentPlan.current.destination == "Legashi Stronghold")
    SlashCmdList.WHATNOW("keep 14256 3")
    felcloth = 3
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Gather Felcloth" and not currentPlan.reservations["bag:14256"])
    felcloth = 5
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check requirements" and currentPlan.current.destination == "Moonwell")
    focus = true
    event("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Craft items" and currentPlan.reservations["bag:14256"] == 2
        and not WhatNowCharacter.progress[gathering])
    print("PASS verified Felcloth sourcing, protected stock and the separate moonwell check")

    local linenHistory = { {map = 1436, seconds = 60, linenDelta = 2, purseDelta = 5} }
    WhatNowCharacter.samples = linenHistory
    cash, subzone = 500, "Valormok"
    SlashCmdList.WHATNOW("farm start")
    assert(messages[#messages]:find("named outdoor source", 1, true)
        and not WhatNowCharacter.felclothSamples)
    subzone = "Legashi Stronghold"
    event("ZONE_CHANGED")
    SlashCmdList.WHATNOW("farm start")
    assert(messages[#messages]:find("Felcloth and purse", 1, true))
    clock, felcloth, cash = clock + 20, 7, 470
    event("PLAYER_MONEY")
    SlashCmdList.WHATNOW("farm stop")
    local sample = WhatNowCharacter.felclothSamples[1]
    assert(sample.felclothDelta == 2 and sample.purseDelta == -30 and sample.cashOut == 30
        and sample.mode == mode and sample.faction == faction and sample.unsoldVendorValue == 0
        and WhatNowCharacter.samples == linenHistory and #linenHistory == 1)
    assert(hud() == "Check Felcloth source" and currentPlan.current.destination == "Ruins of Constellas")
    mode = 124
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Gather Felcloth" and not currentPlan.current.reason:find("latest local sample", 1, true))
    SlashCmdList.WHATNOW("craft clear")
    SlashCmdList.WHATNOW("farm start")
    clock, felcloth = clock + 20, 8
    subzone = "Valormok"
    event("ZONE_CHANGED")
    subzone = "Legashi Stronghold"
    event("ZONE_CHANGED")
    SlashCmdList.WHATNOW("farm stop")
    assert(#WhatNowCharacter.felclothSamples == 1, "Returning to the subzone does not restore an interrupted sample")
    SlashCmdList.WHATNOW("farm start")
    clock, felcloth, cash = clock + 20, 9, 480
    event("PLAYER_MONEY")
    SlashCmdList.WHATNOW("farm stop")
    sample = WhatNowCharacter.felclothSamples[2]
    assert(sample.felclothDelta == 1 and sample.purseDelta == 10 and sample.unsoldVendorValue == 10)
    assert(hud() == "Gather Felcloth" and currentPlan.current.reason:find("wallet decreases", 1, true))
    local rewardMoney = GetQuestLogRewardMoney
    GetQuestLogRewardMoney = function(id) if id == 900207 then return 75 end end
    quests = {{ id = 900207, title = "Synthetic cash quest", map = 1447, ready = true }}
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest", "A current cash quest keeps priority over an optional Felcloth farm")
    quests, GetQuestLogRewardMoney = {}, rewardMoney
    print("PASS Felcloth sessions preserve linen history and separate reserves, game mode, purse and stock")

    local originalServer, originalGroup = GetServerTime, GetNumGroupMembers
    local epoch, group = 1796600000, 0
    GetServerTime = function() return epoch + clock end
    GetNumGroupMembers = function() return group end
    WhatNowCharacter = nil
    event = boot()
    trackPlan()
    local function visit(nextMap, nextZone)
        map, subzone = nextMap, nextZone
        event("ZONE_CHANGED_NEW_AREA")
    end
    local function finishFarm(amount, copper, seconds)
        clock, felcloth, cash = clock + seconds, felcloth + amount, cash + copper
        event("PLAYER_MONEY")
        SlashCmdList.WHATNOW("farm stop")
        local samples = WhatNowCharacter.felclothSamples
        return samples[#samples]
    end
    local function measure(amount, copper, seconds)
        SlashCmdList.WHATNOW("farm start")
        return finishFarm(amount, copper, seconds)
    end
    local first = measure(1, 12, 120)
    local second = measure(2, 16, 120)
    assert(first.observedAt and second.observedAt and second.level == 60)
    visit(1448, "Ruins of Constellas")
    group = 2
    event("GROUP_ROSTER_UPDATE")
    local grouped = measure(8, 140, 120)
    assert(grouped.felclothDelta == 8 and not grouped.observedAt)
    group = 0
    event("GROUP_ROSTER_UPDATE")
    local alternative = measure(4, 65, 120)
    visit(1447, "Legashi Stronghold")
    assert(hud() == "Gather Felcloth", "A grouped run cannot supply the second comparable result")
    visit(1448, "Ruins of Constellas")
    local repeatRun = measure(6, 110, 240)
    assert(hud() == "Gather Felcloth", "The already stronger site stays current")
    visit(1447, "Legashi Stronghold")
    assert(hud() == "Check Felcloth source" and currentPlan.current.destination == "Ruins of Constellas")
    assert(currentPlan.current.reason:find("Legashi Stronghold (2 runs), 5 to 10 Felcloth and 60 to 80 copper", 1, true))
    assert(currentPlan.current.reason:find("Ruins of Constellas (2 runs), 15 to 20 Felcloth and 275 to 325 copper", 1, true))
    assert(not detailsShown() and not currentPlan.current.point and not currentPlan.reservations.cash)
    print("PASS repeated scoped Felcloth comparison keeps measured cloth, purse and travel separate")

    SlashCmdList.WHATNOW("session 5")
    assert(hud() == "Gather Felcloth" and currentPlan.current.reason:find("Recent solo runs", 1, true))
    SlashCmdList.WHATNOW("pin")
    SlashCmdList.WHATNOW("session auto")
    assert(hud() == "Gather Felcloth")
    SlashCmdList.WHATNOW("pin")
    assert(hud() == "Check Felcloth source")
    repeatRun.felclothDelta = 2
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Gather Felcloth", "Overlapping cloth ranges keep the current site")
    repeatRun.felclothDelta = 6
    repeatRun.purseDelta, repeatRun.cashIn = 0, 0
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Gather Felcloth", "More cloth alone cannot outweigh a worse observed purse range")
    repeatRun.purseDelta, repeatRun.cashIn = 110, 110
    repeatRun.seconds = 59
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Gather Felcloth")
    repeatRun.seconds = 240
    mode = mode + 1
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Gather Felcloth")
    mode = mode - 1
    epoch = epoch + 7 * 86400
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Gather Felcloth" and not currentPlan.current.reason:find("Recent solo runs", 1, true))
    epoch = epoch - 7 * 86400
    local serverTime = GetServerTime
    GetServerTime = function() return secret end
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Gather Felcloth" and not currentPlan.current.reason:find("Recent solo runs", 1, true))
    GetServerTime = serverTime
    SlashCmdList.WHATNOW("farm start")
    assert(hud() == "Gather Felcloth")
    event("TRADE_SHOW")
    event("TRADE_CLOSED")
    local traded = finishFarm(100, 0, 120)
    assert(traded.felclothDelta == 100 and not traded.observedAt and hud() == "Check Felcloth source")
    assert(alternative.observedAt and repeatRun.observedAt)
    event = boot()
    trackPlan()
    assert(hud() == "Check Felcloth source" and not detailsShown())
    GetQuestLogRewardMoney = function(id) if id == 900207 then return 75 end end
    quests = {{ id = 900207, title = "Synthetic cash quest", map = 1447, ready = true }}
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and not detailsShown())
    quests, GetQuestLogRewardMoney = {}, rewardMoney
    print("PASS farm comparison respects clock, scope, trade, pin and time limit across reload")

    event("PLAYER_LEAVING_WORLD")
    C_TradeSkillUI, C_Timer, C_DateAndTime, GetTime = originalTrade, originalTimer, originalDate, originalClock
    C_Item.GetItemCount, Enum.RecipeRequirementType = originalItemCount, originalRequirementType
    C_Map.GetBestMapForUnit, C_Map.GetMapInfo, GetSubZoneText = originalMap, originalInfo, originalSubzone
    GetLocale, UnitFactionGroup, UnitLevel = originalLocale, originalFaction, originalLevel
    C_Item.GetItemInfo, C_GameRules.GetActiveGameMode = originalItemInfo, originalMode
    restoreOutputSlots()
    GetServerTime, GetNumGroupMembers = originalServer, originalGroup
end

do
    local oldState, oldQuests = WhatNowCharacter, quests
    local oldApp, oldFrames, oldSlash = app, frames, SlashCmdList.WHATNOW
    local oldItem, oldTrade, oldFrame, oldRegistry = C_Item, C_TradeSkillUI, ProfessionsFrame, EventRegistry
    local oldClock, oldServer, oldTimer, oldCalendar = GetTime, GetServerTime, C_Timer, C_DateAndTime
    local oldRequirement = Enum.RecipeRequirementType
    local restoreBags = mockFreeOutputSlots()
    local arcanite, legionite = 17187, 1317279
    local recipes = {
        [arcanite] = { name = "Arcanite Bar", output = 12360, first = 12359, second = 12363 },
        [legionite] = { name = "Legionite Bar", output = 251290, first = 251291, second = 248819 },
    }
    local stock = { [12359] = 2, [12363] = 2, [251291] = 2, [248819] = 2 }
    local now, resetAt, readyAt = 100, 140, 180
    local selected, readyTool, toolKind, free = arcanite, true, 1, 1
    local linked, conflicting, restricted, daily, writes, wake = false, false, false, false, 0, nil
    Enum.RecipeRequirementType = { SpellFocus = 0, Totem = 1 }
    C_Container.GetContainerNumFreeSlots = function() return free, 0 end
    C_Item = setmetatable({
        GetItemCount = function(id) return stock[id] or 0 end,
        GetItemInfo = function(id)
            for _, recipe in pairs(recipes) do if id == recipe.output then return recipe.name end end
        end,
    }, { __index = oldItem })
    GetTime = function() return now end
    GetServerTime = function() return 1900000000 + now end
    C_DateAndTime = { GetSecondsUntilDailyReset = function() return (resetAt - now) % 86400 end }
    C_Timer = { NewTimer = function(wait, callback)
        wake = { at = now + wait, callback = callback, Cancel = function(self) self.cancelled = true end }
        return wake
    end }
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return linked end,
        IsTradeSkillGuild = function() return false end,
        IsNPCCrafting = function() return false end,
        GetBaseProfessionInfo = function() return { professionID = 171 } end,
        IsRecipeInSkillLine = function(id, skill) return skill == 171 and recipes[id] ~= nil end,
        GetRecipeInfo = function(id) if recipes[id] then
            return { recipeID = id, learned = true, disabled = false, craftable = true }
        end end,
        GetRecipeSchematic = function(id)
            local row = recipes[id]
            return { outputItemID = row.output, quantityMin = 1, quantityMax = 1, reagentSlotSchematics = {
                { required = true, quantityRequired = 1, reagents = {{ itemID = row.first }} },
                { required = true, quantityRequired = 1, reagents = {{ itemID = row.second }} },
            } }
        end,
        GetRecipeRequirements = function() return {{ type = toolKind, met = readyTool }} end,
        GetRecipeCooldown = function(id)
            if restricted then return secret end
            if conflicting and id == arcanite then return end
            if now < readyAt then return readyAt - now, daily end
        end,
        CraftRecipe = function() writes = writes + 1 end,
    }
    ProfessionsFrame = { CraftingPage = { SchematicForm = {
        IsVisible = function() return true end,
        GetTransaction = function() return { IsRecraft = function() return false end } end,
        GetRecipeInfo = function() return { recipeID = selected } end,
    } } }
    local selectRecipe
    EventRegistry = { RegisterCallback = function(_, name, callback)
        if name == "Professions.RecipeSelected" then selectRecipe = callback end
    end }
    WhatNowCharacter, quests = nil, {}
    local update = boot()
    SlashCmdList.WHATNOW("content pve")
    update("TRADE_SKILL_SHOW")
    assert(hud() ~= "Review transmute", "The initial shared cooldown withholds the opportunity")
    now, conflicting = resetAt + 4, true
    update("TRADE_SKILL_LIST_UPDATE")
    assert(hud() ~= "Review transmute" and wake and wake.at == readyAt and not wake.cancelled,
        "Neither a daily reset nor one conflicting ready display clears the shared lock")
    now, conflicting = readyAt, false
    wake.callback()
    local label, result = hud()
    assert(label == "Review transmute" and result == "Arcanite Bar" and not detailsShown() and not WhatNowCharacter.craft)
    SlashCmdList.WHATNOW("details")
    local summary = namedFrame("WhatNowDetailsSummary"):GetText()
    assert(summary:find("25 seconds", 1, true) and summary:find("47-hour cooldown shared", 1, true))
    SlashCmdList.WHATNOW("details")
    WhatNowCharacter.pinned = "review-transmute:" .. arcanite
    selected = legionite
    assert(selectRecipe)()
    label, result = hud()
    assert(label == "Review transmute" and result == "Arcanite Bar", "An explicit pin keeps its ready transmute")
    WhatNowCharacter.pinned = nil
    assert(selectRecipe)()
    label, result = hud()
    assert(label == "Review transmute" and result == "Legionite Bar")
    SlashCmdList.WHATNOW("keep 248819 2")
    label, result = hud()
    assert(label == "Review transmute" and result == "Arcanite Bar", "Use only ingredients outside protected stock")
    SlashCmdList.WHATNOW("keep 248819 0")
    toolKind = 0
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() ~= "Review transmute", "A facility flag cannot stand in for a confirmed tool")
    toolKind, free = 1, 0
    update("BAG_UPDATE_DELAYED")
    assert(hud() ~= "Review transmute")
    free, linked = 1, true
    update("TRADE_SKILL_DATA_SOURCE_CHANGED")
    assert(hud() ~= "Review transmute")
    linked = false
    update("TRADE_SKILL_DATA_SOURCE_CHANGED")
    SlashCmdList.WHATNOW("session 1")
    assert(hud() == "Review transmute")
    now = now + 34
    wake.callback()
    assert(hud() ~= "Review transmute", "The timed recommendation expires at less than 27 seconds remaining")
    SlashCmdList.WHATNOW("session auto")
    SlashCmdList.WHATNOW("craft " .. legionite .. " 2")
    local goal = assert(WhatNowCharacter.craft)
    local plan, originalPlan = nil, app.Planner.plan
    app.Planner.plan = function(...)
        plan = originalPlan(...)
        return plan
    end
    update("TRADE_SKILL_LIST_UPDATE")
    assert(hud() == "Transmute bar" and plan.reservations["bag:248819"] == 1 and plan.reservations["bag:251291"] == 1)
    readyTool = false
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Check transmute tool" and not next(plan.reservations))
    readyTool, restricted = true, true
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Check cooldown")
    restricted, daily, readyAt = false, true, now + 100
    update("TRADE_SKILL_DETAILS_UPDATE")
    assert(hud() == "Check cooldown" and not plan.current.recipeRecheckAt)
    daily = false
    update("TRADE_SKILL_ITEM_CRAFTED_RESULT")
    assert(not WhatNowCharacter.progress[goal.key] and not next(plan.reservations))
    stock[251290], stock[251291], stock[248819] = 1, 1, 1
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check cooldown" and not WhatNowCharacter.progress[goal.key])
    update("PLAYER_LEAVING_WORLD")
    goal.profession = 171
    goal.inputs = { ["251291"] = 1, ["248819"] = 1 }
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.craft.key == goal.key and not WhatNowCharacter.progress[goal.key])
    end
    update = boot()
    update("TRADE_SKILL_SHOW")
    assert(hud() == "Check cooldown")
    now = readyAt
    wake.callback()
    assert(hud() == "Transmute bar")
    stock[251290], stock[251291], stock[248819] = 2, 0, 0
    update("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.progress[goal.key].client and writes == 0)
    update("PLAYER_LEAVING_WORLD")
    WhatNowCharacter, quests, app, frames, SlashCmdList.WHATNOW = oldState, oldQuests, oldApp, oldFrames, oldSlash
    C_Item, C_TradeSkillUI, ProfessionsFrame, EventRegistry = oldItem, oldTrade, oldFrame, oldRegistry
    GetTime, GetServerTime, C_Timer, C_DateAndTime = oldClock, oldServer, oldTimer, oldCalendar
    Enum.RecipeRequirementType = oldRequirement
    restoreBags()
    print("PASS shared Alchemy cooldowns, short Auto review and single-bar stock progression")
end

do
    local oldState, oldQuests, oldCash, oldCombat = WhatNowCharacter, quests, cash, combat
    local oldMap, oldItem, oldContainer, oldBags = C_Map, C_Item, C_Container, Enum.BagIndex
    local getClock, getServer, timers, locale = GetTime, GetServerTime, C_Timer, GetLocale
    local getFaction, getLevel, getZone, getGroup = UnitFactionGroup, UnitLevel, GetSubZoneText, GetNumGroupMembers
    local rewardMoney = GetQuestLogRewardMoney
    local clock, map, zone, groups = 100, 1447, "Legashi Stronghold", 0
    local wake, free, stack = nil, 1, 6
    local felcloth, linen = 14256, 2589
    local stock = { [felcloth] = stack, [linen] = 1 }
    GetTime = function() return clock end
    GetServerTime = function() return 1800000000 + clock end
    GetLocale = function() return "enUS" end
    UnitFactionGroup = function() return "Horde" end
    UnitLevel = function() return 60 end
    GetSubZoneText = function() return zone end
    GetNumGroupMembers = function() return groups end
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetMapInfo = function() return { name = map == 1447 and "Azshara" or "The Barrens" } end,
    }, { __index = oldMap })
    C_Item = setmetatable({
        GetItemCount = function(id) return stock[id] or 0 end,
        GetItemMaxStackSizeByID = function(id) if id == felcloth then return 20 end end,
    }, { __index = oldItem })
    Enum.BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 }
    C_Container = {
        GetContainerNumFreeSlots = function(bag) return bag == 0 and free or 0, 0 end,
        GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end,
        GetContainerItemInfo = function(bag, slot)
            if bag == 0 and slot == 1 then return { itemID = felcloth, stackCount = stack } end
        end,
    }
    C_Timer = { NewTimer = function(delay, callback)
        wake = { at = clock + delay, callback = callback, Cancel = function(self) self.cancelled = true end }
        return wake
    end }
    local function detailContains(phrase)
        for _, field in ipairs(frames) do
            if field.kind == "FontString" and field.text and field.text:find(phrase, 1, true) then return true end
        end
    end
    local function expectDetail(phrase)
        SlashCmdList.WHATNOW("details")
        assert(detailContains(phrase), "Expected a timed farm explanation for " .. phrase)
        SlashCmdList.WHATNOW("details")
    end

    WhatNowCharacter, quests, cash = nil, {}, 1000
    local event = boot()
    SlashCmdList.WHATNOW("farm start 5 2")
    assert(hud() == "Gather Felcloth" and wake and wake.at == 220, "A timed target needs a bounded current timer")
    local finishes = wake
    clock, stock[felcloth] = 120, 9
    event("BAG_UPDATE_DELAYED")
    assert(wake == finishes and not WhatNowCharacter.felclothSamples)
    expectDetail("You have 3 of 5 additional cloth.")
    clock, stock[felcloth] = 130, 11
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review farm" and finishes.cancelled and not detailsShown())
    assert(WhatNowCharacter.felclothSamples[1].felclothDelta == 5 and WhatNowCharacter.felclothSamples[1].target == 5)
    finishes.callback()
    assert(#WhatNowCharacter.felclothSamples == 1)
    expectDetail("The run observed 5 of 5 additional cloth")

    SlashCmdList.WHATNOW("farm start 5 1")
    assert(wake.at == 190 and hud() == "Gather Felcloth")
    clock, stock[felcloth] = wake.at, 12
    wake.callback()
    local label, destination = hud()
    assert(label == "Check Felcloth source" and destination == "Ruins of Constellas" and #WhatNowCharacter.felclothSamples == 2)
    expectDetail("The run observed 1 of 5 additional cloth")
    quests = {{ id = 930121, title = "Synthetic current cash reward", map = map, ready = true }}
    GetQuestLogRewardMoney = function(id) if id == 930121 then return 80 end end
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and not detailsShown(), "A confirmed ready cash reward advances Gold")
    expectDetail("The measurement reached its time limit.")
    quests, GetQuestLogRewardMoney = {}, rewardMoney
    event("QUEST_LOG_UPDATE")

    SlashCmdList.WHATNOW("farm start 5 1")
    stock[felcloth], clock = secret, clock + 15
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check farm inputs" and #WhatNowCharacter.felclothSamples == 2)
    clock = wake.at
    wake.callback()
    assert(hud() == "Review farm" and #WhatNowCharacter.felclothSamples == 2)
    expectDetail("no comparable closing measurement")
    stock[felcloth], free, stack = 16, 0, 16
    SlashCmdList.WHATNOW("farm start 10 2")
    assert(hud() == "Gather Felcloth", "A matching partial stack still has room")
    stock[felcloth], clock, stack = 20, clock + 20, 20
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review bag room" and #WhatNowCharacter.felclothSamples == 3)

    free = 1
    SlashCmdList.WHATNOW("reserve 900")
    SlashCmdList.WHATNOW("farm start 5 2")
    assert(hud() == "Gather Felcloth")
    clock, cash = clock + 15, 800
    event("PLAYER_MONEY")
    assert(hud() == "Review coin reserve" and WhatNowCharacter.felclothSamples[4].purseDelta == -200)
    SlashCmdList.WHATNOW("reserve 0")
    SlashCmdList.WHATNOW("session 1")
    SlashCmdList.WHATNOW("farm start 5 3")
    assert(wake.at == clock + 60)
    clock = wake.at
    wake.callback()
    assert(hud() == "Session time elapsed" and #WhatNowCharacter.felclothSamples == 5)
    SlashCmdList.WHATNOW("session auto")
    SlashCmdList.WHATNOW("farm start 5 1")
    groups = 2
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Review farm" and #WhatNowCharacter.felclothSamples == 5)
    expectDetail("Conditions changed during the measurement")

    groups, map, zone = 0, 1413, "The Merchant Coast"
    event("ZONE_CHANGED_NEW_AREA")
    SlashCmdList.WHATNOW("farm start 2 1")
    stock[linen], clock = 3, clock + 15
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review farm" and WhatNowCharacter.samples[1].linenDelta == 2)
    assert(#WhatNowCharacter.felclothSamples == 5)
    SlashCmdList.WHATNOW("farm clear")
    assert(hud() == "Gather linen")
    SlashCmdList.WHATNOW("farm start 2 1")
    local previousTimer = wake
    event("PLAYER_LEAVING_WORLD")
    assert(previousTimer.cancelled)
    event = boot()
    assert(#WhatNowCharacter.samples == 1 and not detailsShown(), "Reload keeps samples and drops the old clock watch")

    C_Map, C_Item, C_Container, Enum.BagIndex = oldMap, oldItem, oldContainer, oldBags
    GetTime, GetServerTime, C_Timer, GetLocale = getClock, getServer, timers, locale
    UnitFactionGroup, UnitLevel, GetSubZoneText, GetNumGroupMembers = getFaction, getLevel, getZone, getGroup
    WhatNowCharacter, quests, cash, combat = oldState, oldQuests, oldCash, oldCombat
    print("PASS timed farms review actual targets, deadline, bag room, reserve, scope and current alternatives")
end

do
    local globals = { "C_Map", "C_Item", "C_Timer", "GetTime", "GetServerTime", "GetLocale", "GetSubZoneText",
        "GetNumGroupMembers", "UnitFactionGroup" }
    local old, saved, previousQuests, previousCash = {}, WhatNowCharacter, quests, cash
    for _, name in ipairs(globals) do old[name] = _G[name] end
    local item, clock, stock = 14047, 200, 0
    local map, subzone, x, y = 1430, "Deadwind Pass", 0.467, 0.650
    local faction, wake = "Alliance", nil
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
        GetMapInfo = function() return { name = map == 1430 and "Deadwind Pass" or "Winterspring" } end,
    }, { __index = old.C_Map })
    C_Item = setmetatable({
        GetItemCount = function(id) return id == item and stock or 0 end,
        GetItemInfo = function(id)
            if id == item then return "Runecloth", nil, nil, nil, nil, nil, nil, 20, nil, nil, 400 end
        end,
    }, { __index = old.C_Item })
    GetLocale = function() return "enUS" end
    GetSubZoneText = function() return subzone end
    GetNumGroupMembers = function() return 0 end
    UnitFactionGroup = function() return faction end
    GetTime = function() return clock end
    GetServerTime = function() return 1800000000 + clock end
    C_Timer = { NewTimer = function(delay, callback)
        wake = { at = clock + delay, callback = callback, Cancel = function(self) self.cancelled = true end }
        return wake
    end }

    WhatNowCharacter, quests, cash = nil, {}, 1000
    local event = boot()
    local plan, makePlan = nil, app.Planner.plan
    app.Planner.plan = function(...)
        plan = makePlan(...)
        return plan
    end
    SlashCmdList.WHATNOW("goal gold")
    assert(hud() == "Find Runecloth" and plan.current.approachPoint.map == map
        and plan.current.item == item and plan.current.bearing and not detailsShown(),
        "Gold should point to the verified nearby Runecloth landmark")
    SlashCmdList.WHATNOW("content pvp")
    assert(not plan.current or plan.current.item ~= item, "PvP-only must exclude outdoor farms")
    SlashCmdList.WHATNOW("content pve")
    SlashCmdList.WHATNOW("farm start 5 2")
    assert(hud() == "Find Runecloth" and not WhatNowCharacter.runeclothSamples,
        "Entering the general zone alone cannot start a timed sample")

    x, subzone = 0.567, "The Vice"
    event("ZONE_CHANGED")
    assert(hud() == "Gather Runecloth" and not plan.current.bearing)
    SlashCmdList.WHATNOW("keep 14047 3")
    SlashCmdList.WHATNOW("farm start 5 2")
    assert(wake and wake.at == 320)
    local timer = wake
    clock, cash = 225, 990
    event("PLAYER_MONEY")
    clock, stock, cash = 265, 5, 1020
    event("PLAYER_MONEY")
    event("BAG_UPDATE_DELAYED")
    local history = assert(WhatNowCharacter.runeclothSamples)
    local first = assert(history[1])
    assert(hud() == "Review farm" and timer.cancelled and first.runeclothDelta == 5 and first.target == 5
        and first.site == "farm:runecloth:the-vice" and first.subzone == "The Vice" and first.seconds == 65
        and first.cashIn == 30 and first.cashOut == 10 and first.purseDelta == 20 and first.unsoldVendorValue == 800)
    timer.callback()
    assert(#history == 1 and not WhatNowCharacter.felclothSamples)

    local function measure(cloth, copper)
        SlashCmdList.WHATNOW("farm start")
        clock, stock, cash = clock + 120, stock + cloth, cash + copper
        event("PLAYER_MONEY")
        SlashCmdList.WHATNOW("farm stop")
    end
    measure(2, 20)
    map, subzone, x, y = 1452, "Winterspring", 0.571, 0.341
    faction = "Horde"
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Find Runecloth" and plan.current.approachPoint.map == 1452
        and plan.current.destination == "Winterfall Village")
    faction, subzone = "Alliance", "Winterfall Village"
    event("ZONE_CHANGED")
    measure(12, 80)
    measure(14, 90)
    assert(#history == 4 and history[4].subzone == "Winterfall Village" and history[4].observedAt)
    map, subzone, x, y = 1430, "The Vice", 0.567, 0.650
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check Runecloth source" and plan.current.destination == "Winterfall Village"
        and not plan.current.bearing and plan.current.reason:find("Recent solo runs scaled to ten minutes", 1, true))
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Gather Runecloth" and plan.current.destination == "The Vice")
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.runeclothSamples == history and #history == 4)
    end
    event = boot()
    assert(WhatNowCharacter.runeclothSamples == history and hud() == "Gather Runecloth")
    event("PLAYER_LEAVING_WORLD")
    for _, name in ipairs(globals) do _G[name] = old[name] end
    WhatNowCharacter, quests, cash = saved, previousQuests, previousCash
    print("PASS both endgame Runecloth approaches, timed payout and stock, scoped comparison and rollback")
end

do
    local getClock, getServer, timers, locale = GetTime, GetServerTime, C_Timer, GetLocale
    local getMap, getMapInfo, getSubzone = C_Map.GetBestMapForUnit, C_Map.GetMapInfo, GetSubZoneText
    local getLevel, getGroup, getFaction = UnitLevel, GetNumGroupMembers, UnitFactionGroup
    local getCount, getInfo, getMode = C_Item.GetItemCount, C_Item.GetItemInfo, C_GameRules.GetActiveGameMode
    local routes = {
        { faction = "Alliance", current = { 1436, "Westfall", "Jangolode Mine" },
            alternate = { 1432, "Loch Modan", "Stonesplinter Valley" } },
        { faction = "Horde", current = { 1413, "The Barrens", "The Merchant Coast" },
            alternate = { 1420, "Tirisfal Glades", "Garren's Haunt" } },
    }
    local site, faction, stock, group, mode, epoch, now, subzone, mapOverride = nil, nil, 0, 0, 123, 1796600000, 900
    local language = "enUS"
    C_Timer = nil
    GetTime = function() return now end
    GetServerTime = function() return epoch + now end
    GetLocale = function() return language end
    C_Map.GetBestMapForUnit = function() return mapOverride or site[1] end
    C_Map.GetMapInfo = function() return { name = site[2] } end
    GetSubZoneText = function() return subzone or site[3] end
    UnitLevel = function() return 60 end
    GetNumGroupMembers = function() return group end
    UnitFactionGroup = function() return faction end
    C_GameRules.GetActiveGameMode = function() return mode end
    C_Item.GetItemCount = function(id) return id == 2589 and stock or 0 end
    C_Item.GetItemInfo = function(id)
        if id == 2589 then return "Synthetic linen", nil, nil, nil, nil, nil, nil, nil, nil, nil, 6 end
        return getInfo(id)
    end

    for _, route in ipairs(routes) do
        faction, site, stock, cash, quests, WhatNowCharacter = route.faction, route.current, 0, 500, {}, nil
        local event, plan = boot(), nil
        local planner = app.Planner.plan
        app.Planner.plan = function(...)
            plan = planner(...)
            return plan
        end
        local function visit(target)
            site = target
            event("ZONE_CHANGED_NEW_AREA")
        end
        local function measure(cloth, copper, seconds, traded)
            SlashCmdList.WHATNOW("farm start")
            if traded then
                event("TRADE_SHOW")
                event("TRADE_CLOSED")
            end
            now, stock, cash = now + seconds, stock + cloth, cash + copper
            event("PLAYER_MONEY")
            SlashCmdList.WHATNOW("farm stop")
            local history = WhatNowCharacter.samples
            return history and history[#history]
        end

        local first = measure(1, 12, 120)
        measure(2, 16, 120)
        visit(route.alternate)
        measure(4, 65, 120)
        visit(route.current)
        assert(hud() == "Gather linen", "A single alternate run cannot support a comparison")
        visit(route.alternate)
        local repeated = measure(6, 110, 240)
        visit(route.current)
        assert(hud() == "Check linen source" and plan.current.destination == route.alternate[3],
            route.faction .. " must compare two matched local and alternate Linen Cloth runs")
        assert(not plan.current.point and not plan.reservations.cash and not detailsShown())
        assert(plan.current.reason:find("5 to 10 Linen Cloth and 60 to 80 copper", 1, true))
        assert(plan.current.reason:find("15 to 20 Linen Cloth and 275 to 325 copper", 1, true))
        assert(first.subzone == route.current[3] and repeated.mode == mode and repeated.faction == faction)

        SlashCmdList.WHATNOW("session 5")
        assert(hud() == "Gather linen" and plan.current.reason:find("Recent solo runs", 1, true))
        SlashCmdList.WHATNOW("pin")
        SlashCmdList.WHATNOW("session auto")
        assert(hud() == "Gather linen")
        SlashCmdList.WHATNOW("pin")
        assert(hud() == "Check linen source")

        repeated.mode = mode + 1
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Gather linen", "A different game mode cannot qualify")
        repeated.mode, repeated.subzone = mode, nil
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Gather linen", "A legacy unscoped record cannot qualify")
        repeated.subzone = route.alternate[3]
        repeated.purseDelta, repeated.cashIn = 0, 0
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Gather linen", "A stronger cloth range alone must not imply a better farm choice")
        repeated.purseDelta, repeated.cashIn = 110, 110
        epoch = epoch + 7 * 86400
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Gather linen" and not plan.current.reason:find("Recent solo runs", 1, true))
        epoch = epoch - 7 * 86400
        group = 2
        event("GROUP_ROSTER_UPDATE")
        assert(hud() == "Gather linen")
        group = 0

        mapOverride = 99999
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Gather linen", "A familiar zone name in another UI map cannot qualify")
        mapOverride, subzone = nil, "Synthetic different subzone"
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Gather linen")
        local unscoped = measure(20, 300, 120)
        assert(unscoped.linenDelta == 20 and not unscoped.observedAt and not unscoped.subzone)
        subzone = nil
        event("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Check linen source" and #WhatNowCharacter.samples == 5)
        local traded = measure(25, 200, 120, true)
        assert(traded.linenDelta == 25 and not traded.observedAt and not traded.subzone)
        assert(hud() == "Check linen source" and #WhatNowCharacter.samples == 6)
        event = boot()
        assert(hud() == "Check linen source" and not detailsShown(), "Scoped observations survive reload")
        language = "ptBR"
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Gather linen", "The known map retains ordinary guidance while the subzone label is unverified")
        language = "enUS"
        print("PASS scoped Linen Cloth ranges and uncapped source choice for " .. route.faction)
    end

    GetTime, GetServerTime, C_Timer, GetLocale = getClock, getServer, timers, locale
    C_Map.GetBestMapForUnit, C_Map.GetMapInfo, GetSubZoneText = getMap, getMapInfo, getSubzone
    UnitLevel, GetNumGroupMembers, UnitFactionGroup = getLevel, getGroup, getFaction
    C_Item.GetItemCount, C_Item.GetItemInfo, C_GameRules.GetActiveGameMode = getCount, getInfo, getMode
end

do
    quests, WhatNowCharacter, cash = {}, nil, 500
    local now, stock, timers = 640, 0, {}
    local getTime, getFaction, getLevel = GetTime, UnitFactionGroup, UnitLevel
    local getMap, getMapInfo = C_Map.GetBestMapForUnit, C_Map.GetMapInfo
    local getItemCount, getItemInfo = C_Item.GetItemCount, C_Item.GetItemInfo
    GetTime = function() return now end
    GetLocale = function() return "enUS" end
    UnitFactionGroup = function() return "Alliance" end
    UnitLevel = function() return 60 end
    C_Map.GetBestMapForUnit = function() return 1436 end
    C_Map.GetMapInfo = function() return { name = "Westfall" } end
    C_Item.GetItemCount = function(id) return id == 2589 and stock or 0 end
    C_Item.GetItemInfo = function(id)
        if id == 2589 then return "Synthetic linen", nil, nil, nil, nil, nil, nil, nil, nil, nil, 6 end
    end
    C_Timer = { After = function(delay, callback)
        timers[#timers + 1] = { at = now + delay, callback = callback }
    end }
    local function advance(seconds)
        now = now + seconds
        local pending = timers
        timers = {}
        for _, timer in ipairs(pending) do
            if timer.at <= now then timer.callback() else timers[#timers + 1] = timer end
        end
    end
    local function observed(name, ...)
        event(name, ...)
        advance(0)
    end
    local function detailsHave(phrase)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.parent and object.parent:IsShown()
                and object.text and object.text:find(phrase, 1, true) then return true end
        end
    end

    local open, letter, invoicePane, busy = false, false, true, false
    local kind, gross, deposit, fee, attached, cod = "seller", 240, 15, 12, 243, 0
    local hasMoney, reads, forbidden = true, 0, 0
    local indexRead
    MailFrame = { IsVisible = function() return open end }
    OpenMailFrame = { IsVisible = function() return letter end }
    OpenMailInvoiceFrame = { IsVisible = function() return invoicePane end }
    InboxFrame = { openMailID = 1 }
    C_Mail = {
        IsCommandPending = function() return busy end,
        HasInboxMoney = function(index) assert(index == InboxFrame.openMailID) return hasMoney end,
    }
    GetInboxInvoiceInfo = function(index)
        reads, indexRead = reads + 1, index
        return kind, "Synthetic confidential item", "Synthetic confidential buyer", gross, gross, deposit, fee
    end
    GetInboxHeaderInfo = function(index)
        assert(index == InboxFrame.openMailID)
        return nil, nil, "Synthetic confidential sender", "Synthetic confidential subject", attached, cod
    end
    local function forbiddenMailCall() forbidden = forbidden + 1 end
    TakeInboxMoney, GetInboxNumItems, GetInboxText = forbiddenMailCall, forbiddenMailCall, forbiddenMailCall

    local shownSnapshot, shownPlan
    event = boot()
    local planner = app.Planner.plan
    app.Planner.plan = function(state, snapshot, candidates, prior)
        shownSnapshot = snapshot
        shownPlan = planner(state, snapshot, candidates, prior)
        return shownPlan
    end
    open, letter = true, true
    observed("MAIL_SHOW")
    assert(hud() == "Gather linen" and reads == 0, "Ordinary Auto must not inspect an invoice")
    letter = false
    SlashCmdList.WHATNOW("goal gold")
    assert(hud() == "Gather linen" and reads == 0, "An open inbox alone must not be scanned")
    letter = true
    advance(1)
    advance(0)
    assert(hud() == "Collect auction mail" and indexRead == 1 and not detailsShown())
    assert(app.Evidence.value(shownSnapshot, "cash") == 500 and not shownPlan.reservations.cash)
    local purchaseState = app.State.open(nil)
    purchaseState.prefs.materialBudget = 600
    local function boltInputs(snapshot)
        -- Present a checkout alongside sale evidence to exercise the planner's shared cash gate.
        return {
            revision = snapshot.revision, saleInvoice = snapshot.saleInvoice,
            facts = { cash = snapshot.facts.cash, ["bag:2589"] = E.observed(0, "Synthetic stock", snapshot.revision) },
            carried = { [2589] = 0, [2996] = 0 },
            materialRecipes = { [2963] = {} },
            commodityMarket = { item = 2589, quote = { quantity = 2, price = 600 } },
        }
    end
    assert(app.Professions.request(purchaseState, boltInputs(shownSnapshot), 2963, 1))
    local ingredient = app.Professions.candidate(purchaseState, boltInputs(shownSnapshot))
    assert(ingredient.label == "Review linen purchase" and not ingredient.costs)
    SlashCmdList.WHATNOW("")
    assert(detailsHave("Net sale proceeds are 228 copper") and detailsHave("deposit return is 15 copper"))
    assert(detailsHave("243 copper attached") and not detailsHave("Synthetic confidential"))
    SlashCmdList.WHATNOW("")
    local report = readDiagnostic()
    assert(report:find("sale invoice=observed", 1, true))
    assert(not report:find("Synthetic confidential", 1, true))

    InboxFrame.openMailID, kind, attached, hasMoney = 2, "seller_temp_invoice", 0, false
    advance(1)
    advance(0)
    assert(hud() == "Review pending sale" and indexRead == 2)
    assert(app.Evidence.value(shownSnapshot, "cash") == 500 and not shownPlan.reservations.cash)
    ingredient = app.Professions.candidate(purchaseState, boltInputs(shownSnapshot))
    assert(ingredient.label == "Review linen purchase" and not ingredient.costs)
    kind, attached, hasMoney = "seller", 244, true
    observed("MAIL_INBOX_UPDATE")
    assert(hud() == "Gather linen", "Invoice math must agree with attached money")
    attached, cod = 243, 1
    observed("MAIL_INBOX_UPDATE")
    assert(hud() == "Gather linen")
    cod, fee = 0, secret
    observed("MAIL_INBOX_UPDATE")
    assert(hud() == "Gather linen")
    fee, kind = 12, "buyer"
    observed("MAIL_INBOX_UPDATE")
    assert(hud() == "Gather linen")
    kind, busy = "seller", true
    observed("MAIL_INBOX_UPDATE")
    assert(hud() == "Gather linen")
    busy, invoicePane = false, false
    observed("MAIL_INBOX_UPDATE")
    assert(hud() == "Gather linen")
    invoicePane = true
    observed("MAIL_INBOX_UPDATE")
    assert(hud() == "Collect auction mail")
    attached, hasMoney, cash = 0, false, 743
    observed("PLAYER_MONEY")
    observed("MAIL_INBOX_UPDATE")
    assert(hud() == "Gather linen" and app.Evidence.value(shownSnapshot, "cash") == 743)
    ingredient = app.Professions.candidate(purchaseState, boltInputs(shownSnapshot))
    assert(ingredient.label == "Buy linen" and ingredient.costs.cash == 600)
    assert(not purchaseState.progress[purchaseState.craft.key])
    print("PASS pending and uncollected sale proceeds cannot fund a craft's ingredients")
    observed("MAIL_CLOSED")
    local finalReads = reads
    advance(1)
    assert(reads == finalReads and forbidden == 0)
    print("PASS open seller invoice, exact settlement, collection evidence and private read-only scope")

    open, cash = false, 500
    observed("PLAYER_MONEY")
    SlashCmdList.WHATNOW("farm start")
    cash = 560
    observed("PLAYER_MONEY")
    observed("PLAYER_MONEY")
    cash, stock = 440, 5
    observed("PLAYER_MONEY")
    advance(5)
    SlashCmdList.WHATNOW("farm stop")
    local sample = WhatNowCharacter.samples[1]
    assert(sample.purseDelta == -60 and sample.cashIn == 60 and sample.cashOut == 120 and sample.unsoldVendorValue == 30)
    assert(hud() == "Check linen source" and not detailsShown())
    SlashCmdList.WHATNOW("")
    assert(detailsHave("60 copper in and 120 copper out"))
    assert(detailsHave("bring this sample to -30 copper"))
    assert(detailsHave("outside the sample and supplies used from stock may add costs"))
    SlashCmdList.WHATNOW("")

    SlashCmdList.WHATNOW("farm start")
    cash = secret
    observed("PLAYER_MONEY")
    cash, stock = 445, 6
    advance(5)
    SlashCmdList.WHATNOW("farm stop")
    sample = WhatNowCharacter.samples[2]
    assert(sample.purseDelta == 5 and not sample.cashIn and not sample.cashOut)

    SlashCmdList.WHATNOW("farm start")
    open, cash, stock = true, 465, 7
    observed("MAIL_SHOW")
    observed("PLAYER_MONEY")
    observed("MAIL_SUCCESS")
    observed("MAIL_CLOSED")
    advance(5)
    SlashCmdList.WHATNOW("farm stop")
    sample = WhatNowCharacter.samples[3]
    assert(sample.externalCash and sample.cashIn == 20 and sample.purseDelta == 20)
    SlashCmdList.WHATNOW("")
    assert(detailsHave("Mail or quest activity overlapped") and not detailsHave("bring this sample"))
    SlashCmdList.WHATNOW("")

    SlashCmdList.WHATNOW("farm start")
    cash, stock = 470, 8
    observed("QUEST_TURNED_IN", 900039, 100, 5)
    observed("PLAYER_MONEY")
    advance(5)
    SlashCmdList.WHATNOW("farm stop")
    assert(WhatNowCharacter.samples[4].externalCash)
    event = boot()
    assert(hud() == "Gather linen" and WhatNowCharacter.samples[1].cashOut == 120)
    local readsBeforeEnter = reads
    observed("PLAYER_LEAVING_WORLD")
    observed("PLAYER_ENTERING_WORLD")
    advance(1)
    assert(reads == readsBeforeEnter and forbidden == 0)
    print("PASS wallet credits and costs, measured farm outcome and receipt overlap guards")

    GetTime, UnitFactionGroup, UnitLevel = getTime, getFaction, getLevel
    C_Map.GetBestMapForUnit, C_Map.GetMapInfo = getMap, getMapInfo
    C_Item.GetItemCount, C_Item.GetItemInfo = getItemCount, getItemInfo
    C_Timer, C_Mail, MailFrame, OpenMailFrame, OpenMailInvoiceFrame, InboxFrame = nil, nil, nil, nil, nil, nil
    GetInboxInvoiceInfo, GetInboxHeaderInfo, TakeInboxMoney, GetInboxNumItems, GetInboxText = nil, nil, nil, nil, nil
end

do
    local globals = {
        "C_Container", "C_Item", "C_GameRules", "C_Timer", "Enum", "MerchantFrame", "GetTime",
        "UnitGUID", "UnitName", "GetNumBuybackItems", "GetBuybackItemInfo", "GetBuybackItemLink", "BuybackItem",
    }
    local old, savedCharacter, savedQuests, savedCash, savedClass = {}, WhatNowCharacter, quests, cash, class
    for _, name in ipairs(globals) do old[name] = _G[name] end
    local linen, felcloth = 2589, 14256
    local names = { [linen] = "Linen Cloth", [felcloth] = "Felcloth" }
    local values = { [linen] = 13, [felcloth] = 200 }
    local bags = {
        { id = linen, count = 4 }, { id = linen, count = 3, locked = true },
        { id = linen, count = 2, bound = true }, { id = felcloth, count = 2 },
        { id = linen, count = 1, noValue = true },
    }
    local rows, now, wake, vendor = {}, 800, nil, 12345
    local visible, unreadable, buybacks, sales = true, false, 0, 0
    local function link(id) return "|Hitem:" .. id .. ":0|h[" .. (names[id] or "Other item") .. "]|h" end
    local function row(id, count, copper) return { id = id, count = count, copper = copper } end
    GetTime = function() return now end
    C_GameRules = setmetatable({ GetActiveGameMode = function() return 123 end }, { __index = old.C_GameRules })
    C_Timer = { NewTimer = function(_, callback)
        wake = callback
        return { Cancel = function() wake = nil end }
    end }
    Enum = setmetatable({ BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 } }, { __index = old.Enum })
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and #bags or 0 end,
        GetContainerItemID = function(bag, slot) if bag == 0 and bags[slot] then return bags[slot].id end end,
        GetContainerItemInfo = function(bag, slot)
            local item = bag == 0 and bags[slot]
            if item and item.id then
                return { itemID = item.id, stackCount = item.hidden and secret or item.count, hyperlink = link(item.id),
                    isLocked = item.locked == true, isBound = item.bound == true, hasNoValue = item.noValue == true }
            end
        end,
        UseContainerItem = function() sales = sales + 1 end,
    }
    C_Item = setmetatable({
        GetItemCount = function(id)
            local count = 0
            for _, item in ipairs(bags) do if item.id == id then count = count + item.count end end
            return count
        end,
        GetItemInfo = function(id)
            if values[id] then
                return names[id], link(id), nil, nil, nil, nil, nil, nil, nil, nil, values[id]
            end
        end,
    }, { __index = old.C_Item })
    MerchantFrame = { IsVisible = function() return visible end }
    UnitGUID = function(unit) if unit == "npc" then return "Creature-0-1-2-3-" .. vendor .. "-4" end end
    UnitName = function(unit) if unit == "npc" then return "Synthetic cloth merchant" end end
    GetNumBuybackItems = function() return #rows end
    GetBuybackItemLink = function(index) return link(rows[index].id) end
    GetBuybackItemInfo = function(index)
        local entry = rows[index]
        return names[entry.id] or "Other item", nil, unreadable and secret or entry.copper, entry.count
    end
    BuybackItem = function() buybacks = buybacks + 1 end
    WhatNowCharacter, quests, cash = nil, {}, 1000
    local event = boot()
    SlashCmdList.WHATNOW("goal gold")
    local plan, makePlan = nil, app.Planner.plan
    app.Planner.plan = function(...)
        plan = makePlan(...)
        return plan
    end
    event("MERCHANT_SHOW")
    assert(hud() == "Review vendor value" and select(2, hud()) == "Synthetic cloth merchant",
        "An open merchant should review the current sale value for eligible farm stock")
    local function reviewContains(phrase)
        return plan.current and plan.current.reason:find(phrase, 1, true) ~= nil
    end
    assert(reviewContains("4 unreserved Linen Cloth is 52 copper") and reviewContains("2 unreserved Felcloth is 400 copper"))
    assert(not detailsShown() and not plan.reservations.cash and not WhatNowCharacter.merchantReceipt)
    for _, token in ipairs(app.Pack.classes) do
        class = token
        event("MERCHANT_UPDATE")
        assert(hud() == "Review vendor value" and plan.current.item == felcloth)
    end
    bags[4].locked = true
    event("ITEM_LOCK_CHANGED", 0, 4)
    assert(plan.current.item == linen and not reviewContains("Felcloth"))
    bags[4].locked = false
    SlashCmdList.WHATNOW("keep 2589 9")
    SlashCmdList.WHATNOW("keep 14256 1")
    assert(reviewContains("1 unreserved Linen Cloth is 13 copper") and reviewContains("1 unreserved Felcloth is 200 copper"))
    SlashCmdList.WHATNOW("craft 18560 1")
    SlashCmdList.WHATNOW("goal gold")
    assert(plan.current.item == linen and not reviewContains("Felcloth"), "A previously requested recipe keeps its materials")
    SlashCmdList.WHATNOW("craft clear")
    SlashCmdList.WHATNOW("keep 2589 0")
    SlashCmdList.WHATNOW("keep 14256 0")
    bags[1].hidden = true
    event("BAG_UPDATE_DELAYED")
    assert(hud() ~= "Review vendor value")
    bags[1].hidden = false
    event("BAG_UPDATE_DELAYED")

    rows[1] = row(linen, 2, 26)
    event("MERCHANT_UPDATE")
    assert(not WhatNowCharacter.merchantReceipt and wake, "A buyback entry alone cannot establish cash proceeds")
    bags[1].count = 2
    event("BAG_UPDATE_DELAYED")
    assert(not WhatNowCharacter.merchantReceipt)
    cash = cash + 26
    event("PLAYER_MONEY")
    local sale = assert(WhatNowCharacter.merchantReceipt)
    assert(sale.copper == 26 and sale.quantities[linen] == 2 and not sale.buyback)
    assert(not plan.reservations.cash and plan.merchantNote:find("You sold 2 Linen Cloth and received 26 copper", 1, true))
    event("MERCHANT_UPDATE")
    assert(WhatNowCharacter.merchantReceipt == sale, "Repeating observations must preserve the same receipt")

    event("MERCHANT_CLOSED")
    for i = 1, 12 do rows[i] = row(951776, 1, i) end
    event("MERCHANT_SHOW")
    table.remove(rows, 1)
    table.remove(rows, 1)
    rows[11], rows[12] = row(linen, 1, 13), row(felcloth, 1, 200)
    bags[1].count, bags[4].count, cash = 1, 1, cash + 213
    event("MERCHANT_UPDATE")
    local grouped = assert(WhatNowCharacter.merchantReceipt)
    assert(grouped.copper == 213 and grouped.quantities[linen] == 1 and grouped.quantities[felcloth] == 1)
    table.remove(rows, 11)
    cash = cash - 13
    event("PLAYER_MONEY")
    assert(WhatNowCharacter.merchantReceipt == grouped)
    bags[1].count = 2
    event("BAG_UPDATE_DELAYED")
    local returned = assert(WhatNowCharacter.merchantReceipt)
    assert(returned.buyback and returned.copper == 13 and returned.quantities[linen] == 1)

    event("MERCHANT_CLOSED")
    for i = 1, 12 do rows[i] = row(linen, 1, 13) end
    event("MERCHANT_SHOW")
    bags[1].count, cash = 1, cash + 13
    event("PLAYER_MONEY")
    assert(WhatNowCharacter.merchantReceipt == returned, "A full unchanged list cannot prove a new sale")
    event("MERCHANT_CLOSED")
    rows, bags[4].count = {}, 2
    event("MERCHANT_SHOW")
    bags[4].count = 1
    event("BAG_UPDATE_DELAYED")
    local expiry = assert(wake)
    now = now + 3
    expiry()
    rows[1], cash = row(felcloth, 1, 200), cash + 200
    event("PLAYER_MONEY")
    assert(WhatNowCharacter.merchantReceipt == returned, "Observations after the matching window cannot join an old loss")
    rows[2], bags[1].id, unreadable = row(linen, 1, 13), nil, true
    event("MERCHANT_UPDATE")
    unreadable, cash = false, cash + 13
    event("PLAYER_MONEY")
    assert(WhatNowCharacter.merchantReceipt == returned, "Restricted rows break the active baseline")
    rows[3], cash = row(linen, 1, 13), cash + 13
    event("MERCHANT_UPDATE")
    vendor = vendor + 1
    bags[2].count = bags[2].count - 1
    event("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.merchantReceipt == returned, "Two merchants cannot share one receipt observation")
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() ~= "Review vendor value" and not plan.merchantNote)
    SlashCmdList.WHATNOW("content pve")
    visible = false
    event("MERCHANT_CLOSED")
    assert(hud() ~= "Review vendor value" and plan.merchantNote:find("bought back 1 Linen Cloth and paid 13 copper", 1, true))

    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.merchantReceipt == returned, "Rollback preserves the additive character receipt")
    end
    event = boot()
    SlashCmdList.WHATNOW("details")
    local shown
    for _, object in ipairs(frames) do
        if type(object.text) == "string" and object.text:find("You bought back 1 Linen Cloth and paid 13 copper.", 1, true)
            and object.text:find("Your current purse holds " .. cash .. " copper.", 1, true) then shown = true end
    end
    assert(shown and detailsShown() and buybacks == 0 and sales == 0)

    local runecloth = 14047
    names[runecloth], values[runecloth] = "Runecloth", 400
    bags[6] = { id = runecloth, count = 4 }
    rows, visible = {}, true
    makePlan = app.Planner.plan
    app.Planner.plan = function(...)
        plan = makePlan(...)
        return plan
    end
    SlashCmdList.WHATNOW("keep 14047 2")
    event("MERCHANT_SHOW")
    assert(plan.current.item == runecloth and reviewContains("2 unreserved Runecloth is 800 copper"))
    rows[1], cash = row(runecloth, 1, 400), cash + 400
    event("PLAYER_MONEY")
    assert(WhatNowCharacter.merchantReceipt == returned)
    bags[6].count = 3
    event("BAG_UPDATE_DELAYED")
    assert(WhatNowCharacter.merchantReceipt.quantities[runecloth] == 1
        and plan.merchantNote:find("You sold 1 Runecloth and received 400 copper", 1, true))
    assert(buybacks == 0 and sales == 0)

    WhatNowCharacter, quests, cash, class = savedCharacter, savedQuests, savedCash, savedClass
    for _, name in ipairs(globals) do _G[name] = old[name] end
    print("PASS current unreserved vendor value and confirmed merchant receipts survive replay, buyback and reload")
end

do
    quests, WhatNowCharacter, cash = {}, nil, 100
    local map, level, bagSlots, family = 1436, 60, 4, 0
    local target, targetLevel, targetDead, tapped = "Foe Reaper 4000", 20, false, false
    local attackable, visible, player = true, true, false
    local stock, bagItem, bagLink = 0, nil, nil
    GetLocale = function() return "enUS" end
    C_Map.GetBestMapForUnit = function() return map end
    C_Map.GetMapInfo = function(id) return { name = id == 1436 and "Westfall" or "Synthetic other zone" } end
    UnitLevel = function(unit) return unit == "player" and level or targetLevel end
    UnitName = function(unit) if unit == "target" then return target end end
    UnitIsDeadOrGhost = function(unit) if unit == "target" then return targetDead end return false end
    UnitIsVisible = function() return visible end
    UnitIsPlayer = function() return player end
    UnitIsTapDenied = function() return tapped end
    UnitCanAttack = function() return attackable end
    Enum.BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 }
    C_Container = {
        GetContainerNumSlots = function() return bagSlots end,
        GetContainerNumFreeSlots = function() return 1, family end,
        GetContainerItemID = function(bag, slot) if bag == 0 and slot == 1 then return bagItem end end,
        GetContainerItemLink = function(bag, slot) if bag == 0 and slot == 1 then return bagLink end end,
    }
    C_Item.GetItemCount = function(id) if id == 933 then return stock end return 0 end
    local function detailHas(phrase)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.text and object.text:find(phrase, 1, true) then return true end
        end
    end

    event = boot()
    assert(hud() == "Gather linen", "The rare cannot interrupt Auto")
    SlashCmdList.WHATNOW("goal gear")
    assert(hud() == "Check bag drop" and not detailsShown() and detailHas("Foe Reaper 4000"))
    SlashCmdList.WHATNOW("")
    assert(detailsShown() and detailHas("10-slot Large Rucksack"))
    assert(detailHas("Drop chance and encounter time are unknown"))
    SlashCmdList.WHATNOW("")
    target = secret
    event("PLAYER_TARGET_CHANGED")
    assert(hud() == "Check equipment")
    target, visible = "Foe Reaper 4000", false
    event("PLAYER_TARGET_CHANGED")
    assert(hud() == "Check equipment")
    visible, tapped = true, secret
    event("UNIT_FLAGS", "target")
    assert(hud() == "Check equipment")
    tapped, player = true, false
    event("UNIT_FLAGS", "target")
    assert(hud() == "Check equipment")
    tapped, player = false, true
    event("UNIT_FLAGS", "target")
    assert(hud() == "Check equipment")
    player, attackable = false, false
    event("UNIT_FLAGS", "target")
    assert(hud() == "Check equipment")
    attackable, targetLevel = true, 21
    event("PLAYER_TARGET_CHANGED")
    assert(hud() == "Check equipment")
    targetLevel, map = 20, 1433
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check equipment")
    map, family = 1436, 16
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check equipment", "Specialty bag capacity cannot drive a general bag recommendation")
    family, stock = 0, secret
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check equipment")
    stock = 0
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check bag drop")
    print("PASS confirmed current random-drop target, zone, level, loot scope and useful bag capacity")

    GetMerchantNumItems = function() return 1 end
    GetMerchantItemLink = function() return "|Hitem:4496|h[Synthetic vendor bag]|h" end
    C_MerchantFrame = {
        GetItemInfo = function()
            return { price = 30, numAvailable = 1, isPurchasable = true, isUsable = true,
                hasExtendedCost = false, stackCount = 1 }
        end,
    }
    event("MERCHANT_SHOW")
    SlashCmdList.WHATNOW("gearbudget 30")
    assert(hud() == "Buy larger bag")
    SlashCmdList.WHATNOW("gearbudget 29")
    assert(hud() == "Check bag drop", "A purchase above the player's cap cannot take priority")
    event("MERCHANT_CLOSED")
    event("TRADE_SKILL_SHOW")
    assert(hud() == "Review craft option")
    event("TRADE_SKILL_CLOSE")
    level = 60
    quests = {{ id = 93269, title = "Synthetic fixed bag reward", map = 1436, ready = true }}
    GetNumQuestLogRewards = function(id) return id == 93269 and 1 or 0 end
    GetQuestLogRewardInfo = function(_, id)
        if id == 93269 then return "Synthetic satchel", nil, 1, nil, true, 260307 end
    end
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest")
    quests = {}
    event("QUEST_REMOVED", 93269)
    assert(hud() == "Check bag drop")

    targetDead = true
    event("UNIT_HEALTH", "target")
    assert(hud() == "Check equipment" and not WhatNowCharacter.progress["bag-drop:933"])
    stock, bagItem, bagLink = 1, 933, "|Hitem:4496|h[Synthetic different item]|h"
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check equipment")
    bagLink = "|Hitem:933|h[Large Rucksack]|h"
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review bag upgrade" and not detailsShown())
    event = boot()
    assert(hud() == "Review bag upgrade", "Reload rechecks the carried bag")
    bagSlots = 10
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check equipment" and not WhatNowCharacter.progress["bag-drop:933"])
    print("PASS deterministic bag alternatives, unaffordable vendor, missing loot and observed carried upgrade")
end

do
    local cities = {
        {1453, 3561, "Stormwind City", "Alliance", 20}, {1454, 3567, "Orgrimmar", "Horde", 20},
        {1455, 3562, "Ironforge", "Alliance", 20}, {1456, 3566, "Thunder Bluff", "Horde", 30},
        {1457, 3565, "Darnassus", "Alliance", 30}, {1458, 3563, "Undercity", "Horde", 20},
    }
    local names = {}
    for _, city in ipairs(cities) do names[city[1]] = city[3] end
    local map, faction, level, spell = 90001, "Alliance", 60, 3561
    local learned, inBook, usable, lacksPower, casts, runes = true, true, true, false, 1, 1
    local flyoutSlot, flyoutBank
    local cooldown = { startTime = 0, duration = 0, isEnabled = true, isActive = false }
    local casting, hearthReady, spellActions = nil, false, 0
    class, cash, onTaxi, WhatNowCharacter = "MAGE", 100, false, nil
    UnitFactionGroup = function() return faction end
    UnitLevel = function() return level end
    C_Map.GetBestMapForUnit = function() return map end
    C_Map.GetMapInfo = function(id) return { name = names[id] or "Synthetic zone " .. id } end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.4, 0.5 end } end
    C_Map.GetMapWorldSize = function() return 1000, 1000 end
    C_TaxiMap = nil
    GetBindLocation = function() return "Synthetic teleport inn" end
    C_QuestLog.GetNextWaypoint = function(id) return questByID(id).map, 0.4, 0.5 end
    Enum.SpellBookSpellBank = { Player = 0 }
    C_SpellBook = {
        IsSpellKnown = function(id, bank)
            if id == spell and bank == 0 then return learned end
            return false
        end,
        IsSpellInSpellBook = function(id, bank, overrides)
            if id == spell and bank == 0 and overrides == false then return inBook end
            return false
        end,
        FindSpellBookSlotForSpell = function(id, hidden, flyouts, future, offSpec)
            if id == spell and hidden == false and flyouts == true and future == false and offSpec == false then
                return flyoutSlot, flyoutBank
            end
        end,
    }
    C_Spell = {
        IsSpellUsable = function(id) if id == spell then return usable, lacksPower end end,
        GetSpellCooldown = function(id) if id == spell then return cooldown end end,
        GetSpellCastCount = function(id) if id == spell then return casts end end,
        CastSpell = function() spellActions = spellActions + 1 end,
    }
    UnitCastingInfo = function(unit)
        if unit == "player" and casting then return "Synthetic spell", nil, nil, nil, nil, nil, nil, nil, casting end
    end
    C_Item.GetItemCount = function(id, bank, charges, reagentBank, accountBank)
        assert(bank == false and charges == false and reagentBank == false and accountBank == false)
        if id == 17031 then return runes end
        return id == 6948 and 1 or 0
    end
    C_Item.IsUsableItem = function(id) return id == 6948 end
    C_Item.GetItemCooldown = function()
        if hearthReady then return 0, 0, true end
        return 450, 60, true
    end
    local function cueHas(expected)
        for _, frame in ipairs(frames) do
            if frame.parent and frame.parent.name == "WhatNowGuidance" and frame.text == expected then return true end
        end
    end
    for _, city in ipairs(cities) do
        spell, faction = city[2], city[4]
        quests = {{ id = 900106, title = "Synthetic capital turn-in", map = city[1], ready = true }}
        event = boot()
        assert(hud() == "Use Teleport" and cueHas(city[3]) and not detailsShown())
        faction = faction == "Alliance" and "Horde" or "Alliance"
        event("UPDATE_FACTION")
        assert(hud() == "Check route")
    end
    faction, level, spell, quests[1].map = "Alliance", 60, 3561, 1453
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Use Teleport")
    for _, token in ipairs(app.Pack.classes) do
        class = token
        event("SPELLS_CHANGED")
        assert(hud() == (token == "MAGE" and "Use Teleport" or "Check route"))
    end
    class, spell, quests[1].map = "MAGE", 1297659, 90002
    event("SPELLS_CHANGED")
    assert(hud() == "Check route", "A spell record cannot establish a landing map")
    spell, quests[1].map = 3561, 1453
    event("QUEST_LOG_UPDATE")
    learned = false
    event("SPELLS_CHANGED")
    assert(hud() == "Check route")
    learned, inBook = true, secret
    event("SPELLS_CHANGED")
    assert(hud() == "Check route")
    inBook, flyoutSlot, flyoutBank = false, 12, 1
    event("SPELLS_CHANGED")
    assert(hud() == "Check route", "A pet spellbook slot does not satisfy the player spell gate")
    flyoutBank = 0
    event("SPELLS_CHANGED")
    assert(hud() == "Use Teleport", "A learned spell in the player's flyout is usable")
    inBook, lacksPower = true, true
    event("SPELL_UPDATE_USABLE")
    assert(hud() == "Check route")
    lacksPower, cooldown.isActive = false, true
    event("SPELL_UPDATE_COOLDOWN", spell)
    assert(hud() == "Check route")
    cooldown.isActive, casts = false, secret
    event("SPELL_UPDATE_USABLE")
    assert(hud() == "Check route")
    casts, runes = 1, secret
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check route")
    runes = 1
    SlashCmdList.WHATNOW("keep 17031 1")
    assert(hud() == "Check route")
    SlashCmdList.WHATNOW("keep 17031 0")
    assert(hud() == "Use Teleport")
    SlashCmdList.WHATNOW("session 10")
    assert(hud() == "Check route", "Unknown travel time cannot establish a session fit")
    SlashCmdList.WHATNOW("session auto")
    assert(hud() == "Use Teleport")
    local report = readDiagnostic()
    assert(report:find("mage travel=ready", 1, true))
    assert(not report:find("Stormwind", 1, true))
    print("PASS scoped capital spell selection and learned, usable, cooldown, reserved rune and time gates")

    map, hearthReady = 1453, true
    event("ZONE_CHANGED_NEW_AREA")
    SlashCmdList.WHATNOW("bind")
    map = 90001
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Use Hearthstone")
    SlashCmdList.WHATNOW("hearth save")
    assert(hud() == "Use Teleport")
    local session = app.Forever.capture(990, WhatNowCharacter.prefs, {})
    local route = { current = { label = "Turn in quest", point = point(1453, 0.4) }, reservations = { ["bag:17031"] = 1 } }
    session.taxi = { origin = { id = 501 }, nodes = {
        {id = 502, slot = 2, state = "reachable", name = "Synthetic landing", point = point(1453, 0.4), fare = 5},
    } }
    app.Character.captureMageTeleport(session, WhatNowCharacter, route.current.point)
    assert(session.mageTeleport and session.mageTeleport.runes == 1)
    app.Routes.guidance(WhatNowCharacter, route, session)
    assert(route.current.label == "Take flight" and route.reservations["bag:17031"] == 1)
    assert(WhatNowCharacter.flight.reservation.fare == 5)
    route.reservations["bag:17031"] = nil
    app.Routes.guidance(WhatNowCharacter, route, session)
    assert(route.current.label == "Use Teleport" and route.reservations["bag:17031"] == 1)
    assert(not WhatNowCharacter.flight.reservation)

    local key = WhatNowCharacter.current
    casting = 3561
    event("UNIT_SPELLCAST_START", "target", "synthetic-cast", 3561)
    assert(hud() == "Use Teleport")
    event("UNIT_SPELLCAST_START", "player", "synthetic-cast", 3561)
    assert(hud() == "Teleporting" and not WhatNowCharacter.progress[key])
    casting = nil
    event("UNIT_SPELLCAST_INTERRUPTED", "player", "synthetic-cast", 3561)
    assert(hud() == "Use Teleport" and not WhatNowCharacter.progress[key])
    map, runes = 1455, 0
    event("PLAYER_ENTERING_WORLD")
    assert(hud() == "Check route" and not WhatNowCharacter.progress[key])
    map = 1453
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[key])
    event = boot()
    assert(hud() == "Turn in quest" and WhatNowCharacter.prefs.saveHearth and not detailsShown())
    quests = {}
    event("QUEST_TURNED_IN", 900106, 0, 0)
    assert(WhatNowCharacter.progress[key].client and spellActions == 0)
    print("PASS teleport resource arbitration, manual cast interruption, observed arrival and separate quest completion")
end

do
    local initialSpells, initialBook, initialForm = C_Spell, C_SpellBook, GetShapeshiftForm
    local initialCast, initialMap, initialPosition = UnitCastingInfo, C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition
    local initialLevel, initialFaction, initialClass = UnitLevel, UnitFactionGroup, class
    local level, faction, map, form = 60, "Alliance", 1457, 0
    local playerX = 0.55
    local spell, known, inBook, usable, shortMana = 18960, true, true, true, false
    local casting, cooldown, writes = nil, false, 0
    local quest = { id = 900208, title = "Synthetic Moonglade hand-in", map = 1450, x = 0.55, ready = true }
    class, quests, WhatNowCharacter = "DRUID", { quest }, nil
    UnitLevel = function() return level end
    UnitFactionGroup = function() return faction end
    C_Map.GetBestMapForUnit = function() return map end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return playerX, 0.5 end } end
    C_SpellBook = {
        IsSpellKnown = function(id) return id == spell and known end,
        IsSpellInSpellBook = function(id) return id == spell and inBook end,
    }
    C_Spell = {
        IsSpellUsable = function(id) if id == spell then return usable, shortMana end end,
        GetSpellCooldown = function(id)
            if id == spell then
                return { isEnabled = true, isActive = cooldown, startTime = cooldown and 10 or 0,
                    duration = cooldown and 60 or 0 }
            end
        end,
        CastSpell = function() writes = writes + 1 end,
    }
    GetShapeshiftForm = function() return form end
    UnitCastingInfo = function()
        if casting then return "Synthetic player cast", nil, nil, 88, 98, nil, "cast", false, casting end
    end
    event = boot()
    local key = WhatNowCharacter.accepted[quest.id].key
    assert(hud() == "Use Teleport" and not detailsShown())
    faction = "Horde"
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Use Teleport")
    class = "ROGUE"
    event("PLAYER_TALENT_UPDATE")
    assert(hud() ~= "Use Teleport")
    class, quest.map = "DRUID", 1436
    event("QUEST_POI_UPDATE")
    assert(hud() ~= "Use Teleport")
    quest.map = 1450
    form = 1
    event("UPDATE_SHAPESHIFT_FORM")
    assert(hud() ~= "Use Teleport")
    form, cooldown = secret, false
    event("UPDATE_SHAPESHIFT_FORM")
    assert(hud() ~= "Use Teleport")
    form, cooldown = 0, true
    event("SPELL_UPDATE_COOLDOWN")
    assert(hud() ~= "Use Teleport")
    cooldown, shortMana = false, true
    event("SPELL_UPDATE_USABLE")
    assert(hud() ~= "Use Teleport")
    shortMana, known = false, secret
    event("SPELLS_CHANGED")
    assert(hud() ~= "Use Teleport")
    known, inBook = true, false
    event("SPELLS_CHANGED")
    assert(hud() ~= "Use Teleport")
    inBook = true
    event("SPELLS_CHANGED")
    assert(hud() == "Use Teleport")
    SlashCmdList.WHATNOW("session 5")
    assert(hud() ~= "Use Teleport", "Spell availability alone does not establish a travel duration")
    SlashCmdList.WHATNOW("session auto")
    assert(hud() == "Use Teleport")
    print("PASS Moonglade requires current learned Druid teleport, caster form, usability and the exact map")

    casting = spell
    event("UNIT_SPELLCAST_START", "target", "synthetic cast", spell)
    assert(hud() == "Use Teleport")
    event("UNIT_SPELLCAST_START", "player", "synthetic cast", spell)
    assert(hud() == "Teleporting" and not WhatNowCharacter.progress[key])
    casting = nil
    event("UNIT_SPELLCAST_FAILED", "player", "synthetic cast", spell)
    assert(hud() == "Use Teleport" and not WhatNowCharacter.progress[key])
    map = 1436
    event("PLAYER_ENTERING_WORLD", false, false)
    assert(hud() == "Use Teleport" and not WhatNowCharacter.progress[key])
    map = 1450
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Go to destination" and not WhatNowCharacter.progress[key])
    playerX = 0.4
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[key])
    quests = {}
    event("QUEST_TURNED_IN", quest.id, 0, 0)
    assert(WhatNowCharacter.progress[key].client and writes == 0)
    print("PASS observed Druid cast, interruption and Moonglade arrival keep quest reward independent")

    C_Spell, C_SpellBook, GetShapeshiftForm = initialSpells, initialBook, initialForm
    UnitCastingInfo, C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition = initialCast, initialMap, initialPosition
    UnitLevel, UnitFactionGroup, class = initialLevel, initialFaction, initialClass
end

do
    local getLevel, getInstance, isInside = UnitLevel, GetInstanceInfo, IsInInstance
    local getItemCount, getSlot, getLink = C_Item.GetItemCount, GetInventorySlotInfo, GetInventoryItemLink
    local getGroup, getServer = GetNumGroupMembers, GetServerTime
    local level, instance, difficulty, stock = 60, nil, 1, 0
    local party, now = 3, 1800000000
    local worn
    local item, encounter = 17713, 429
    UnitLevel = function() return level end
    GetNumGroupMembers = function() return party end
    GetServerTime = function() return now end
    IsInInstance = function() return instance ~= nil, instance and "party" or "none" end
    GetInstanceInfo = function() return "Synthetic dungeon", "party", difficulty, "", 5, 0, false, instance end
    C_Item.GetItemCount = function(id, bank, uses, reagentBank, accountBank)
        assert(bank == false and uses == false and reagentBank == false and accountBank == false)
        if id == item then return stock end
        return 0
    end
    GetInventorySlotInfo = function(slot)
        if slot == "Finger0Slot" then return 11 end
        if slot == "Finger1Slot" then return 12 end
        return 0
    end
    GetInventoryItemLink = function(_, index) if index == 12 then return worn end end
    WhatNowCharacter, quests = nil, {}
    event = boot()
    SlashCmdList.WHATNOW("seek 17713")
    local key = WhatNowCharacter.gearLoot.key
    assert(hud() == "Prepare dungeon" and not detailsShown())
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check dungeon time")
    instance = 329
    event("ZONE_CHANGED_NEW_AREA")
    event("ENCOUNTER_END", encounter, "Synthetic encounter", difficulty, 5, 1)
    assert(hud() == "Check dungeon time" and not WhatNowCharacter.gearLoot.encounterSeen)
    instance = 349
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Find dungeon boss", "A timed Blackstone Ring goal should continue inside the current Maraudon party map")
    party = secret
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Check dungeon time")
    party = 3
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Find dungeon boss")
    now = now + 1800
    event("PLAYER_TARGET_CHANGED")
    assert(hud() == "Session time elapsed" and not WhatNowCharacter.progress[key])
    SlashCmdList.WHATNOW("session 30")
    event("ENCOUNTER_END", encounter + 1, "Synthetic wrong encounter", difficulty, 5, 1)
    event("ENCOUNTER_END", encounter, "Synthetic wrong difficulty", difficulty + 1, 5, 1)
    event("ENCOUNTER_END", encounter, "Synthetic failed attempt", difficulty, 5, 0)
    assert(hud() == "Find dungeon boss" and not WhatNowCharacter.gearLoot.encounterSeen)
    event("ENCOUNTER_END", encounter, "Synthetic success", difficulty, 5, 1)
    event("ENCOUNTER_END", encounter, "Synthetic duplicate", difficulty, 5, 1)
    assert(hud() == "Check loot" and WhatNowCharacter.gearLoot.encounterSeen and not WhatNowCharacter.progress[key])
    assert(WhatNowCharacter.flight.intent == key and WhatNowCharacter.flight.spent == 0)
    print("PASS dungeon gear preparation, exact encounter, and an observed kill without the item")

    stock = secret
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check bag stock" and not WhatNowCharacter.progress[key])
    SlashCmdList.WHATNOW("session auto")
    stock, instance = 0, nil
    event("PLAYER_LEAVING_WORLD")
    event = boot()
    assert(hud() == "Prepare dungeon" and WhatNowCharacter.gearLoot.key == key
        and WhatNowCharacter.gearLoot.encounterSeen and not WhatNowCharacter.progress[key])
    instance, difficulty = 349, 2
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check encounter")
    event("ENCOUNTER_START", encounter, "Synthetic new visit", difficulty, 5)
    assert(hud() == "Find dungeon boss")
    stock = 1
    event("BAG_UPDATE_DELAYED")
    local receipt = WhatNowCharacter.progress[key]
    assert(receipt.client and WhatNowCharacter.flight.totalSpent == 0)
    event("ENCOUNTER_END", encounter, "Synthetic late encounter", difficulty, 5, 1)
    assert(WhatNowCharacter.progress[key] == receipt)
    stock, worn = secret, "|Hitem:17713:0|h[Synthetic worn ring]|h"
    SlashCmdList.WHATNOW("seek 17713")
    local wornKey = WhatNowCharacter.gearLoot.key
    assert(wornKey ~= key and WhatNowCharacter.progress[wornKey].client)
    SlashCmdList.WHATNOW("seek clear")
    assert(not WhatNowCharacter.gearLoot and WhatNowCharacter.progress[key].client)
    print("PASS dungeon goal resumes after reload and ends only on observed ownership")

    UnitLevel, GetInstanceInfo, IsInInstance = getLevel, getInstance, isInside
    C_Item.GetItemCount, GetInventorySlotInfo, GetInventoryItemLink = getItemCount, getSlot, getLink
    GetNumGroupMembers, GetServerTime = getGroup, getServer
end

do
    local oldState, oldQuests, oldLog, oldClass = WhatNowCharacter, quests, C_QuestLog, class
    local oldGossip, oldFrame, oldFaction = C_GossipInfo, GossipFrame, UnitFactionGroup
    local getLevel, getInstance, isInside, getGroup = UnitLevel, GetInstanceInfo, IsInInstance, GetNumGroupMembers
    local getItemCount, getSlot, getLink = C_Item.GetItemCount, GetInventorySlotInfo, GetInventoryItemLink
    local getServer, getGUID, isDead = GetServerTime, UnitGUID, UnitIsDeadOrGhost
    local instance, wing, party, count = nil, nil, 0, 0
    local wornKey, wornChest, targetGUID, targetDead
    local seal, quest, tunic, encounter = 12344, 4742, 16674, 3069
    C_QuestLog = setmetatable({
        IsAccountQuest = function() return false end,
        IsQuestFlaggedCompleted = function() return false end,
    }, { __index = oldLog })
    C_GossipInfo = { GetAvailableQuests = function() return {{ questID = quest, title = "Synthetic key offer" }} end }
    GossipFrame = { IsVisible = function() return true end }
    UnitFactionGroup = function() return "Alliance" end
    UnitLevel = function() return 60 end
    GetNumGroupMembers = function() return party end
    GetServerTime = function() return 1800000000 end
    IsInInstance = function() return instance ~= nil, instance and "party" or "none" end
    GetInstanceInfo = function() return "Synthetic Spire", "party", 1, "", 10, 0, false, instance, 10, wing end
    UnitGUID = function(unit) if unit == "target" then return targetGUID end end
    UnitIsDeadOrGhost = function(unit) if unit == "target" then return targetDead end return false end
    C_Item.GetItemCount = function(id, bank, uses, reagentBank, accountBank)
        assert(bank == false and uses == false and reagentBank == false and accountBank == false)
        if id == tunic then return count end
        return 0
    end
    GetInventorySlotInfo = function(slot)
        if slot == "Finger1Slot" then return 12 end
        if slot == "ChestSlot" then return 5 end
        return 0
    end
    GetInventoryItemLink = function(_, index)
        if index == 12 then return wornKey end
        if index == 5 then return wornChest end
    end
    local function detailContains(phrase)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.text and object.text:find(phrase, 1, true) then return true end
        end
    end

    class, quests, WhatNowCharacter = "HUNTER", {}, nil
    local event = boot()
    SlashCmdList.WHATNOW("settings")
    local button
    for _, control in ipairs(frames) do
        if control.command == "seek" and control.value == "16674" then button = control end
    end
    assert(button and button.enabled, "The reviewed Hunter target must be selectable in Goals")
    button.scripts.OnClick(button)
    local key = WhatNowCharacter.gearLoot.key
    assert(hud() == "Check quest pickup")
    SlashCmdList.WHATNOW("details")
    assert(detailContains("Seal of Ascension > Upper Blackrock Spire > General Drakkisath > Beaststalker's Tunic"))
    assert(detailContains("Gemstone of Spirestone  0/1"))
    SlashCmdList.WHATNOW("details")
    event("GOSSIP_SHOW")
    assert(hud() == "Accept quest" and namedFrame("WhatNowObjectiveIcon").target.item == seal and not detailsShown())
    class = "MAGE"
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Check item class")
    class, party = "HUNTER", 3
    event("GROUP_ROSTER_UPDATE")
    SlashCmdList.WHATNOW("group access")
    assert(hud() == "Prepare dungeon" and not WhatNowCharacter.progress["quest-chain:seal-of-ascension"])
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Accept quest", "A roster change rechecks group access")
    wornKey = "|Hitem:12344:0|h[Synthetic worn seal]|h"
    event("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Prepare dungeon", "Wearing the key avoids repeating the own-key chain")
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check dungeon time")

    instance, wing = 229, 31
    event("ZONE_CHANGED_NEW_AREA")
    event("ENCOUNTER_END", encounter, "Synthetic wrong wing", 1, 10, 1)
    assert(hud() == "Check dungeon time" and not WhatNowCharacter.gearLoot.encounterSeen)
    wing = nil
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check dungeon wing")
    wornKey, wing = nil, 43
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Find dungeon boss", "A timed gear goal should continue in the confirmed Upper Spire without a carried key")
    SlashCmdList.WHATNOW("details")
    assert(detailContains("Time to finish and drop chance are unknown."))
    SlashCmdList.WHATNOW("details")
    event("ENCOUNTER_END", 280, "Synthetic legacy encounter", 1, 10, 1)
    event("ENCOUNTER_END", encounter, "Synthetic wrong difficulty", 2, 10, 1)
    assert(hud() == "Find dungeon boss" and not WhatNowCharacter.gearLoot.encounterSeen)
    event("ENCOUNTER_END", encounter, "Synthetic Drakkisath defeat", 1, 10, 1)
    assert(hud() == "Check loot" and WhatNowCharacter.gearLoot.encounterSeen and not WhatNowCharacter.progress[key])
    event = boot()
    assert(hud() == "Check encounter" and WhatNowCharacter.gearLoot.key == key and not detailsShown())
    wing, targetGUID, targetDead = nil, "Creature-0-0-229-0-10363-0000000000", true
    event("PLAYER_TARGET_CHANGED")
    assert(hud() == "Check loot" and not WhatNowCharacter.progress[key])
    count = 1
    event("BAG_UPDATE_DELAYED")
    local receipt = WhatNowCharacter.progress[key]
    assert(hud() == "Compare chest gear" and receipt.client and not WhatNowCharacter.progress[key .. ":equip"])
    count = secret
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Check carried gear" and WhatNowCharacter.progress[key] == receipt)
    wornChest = "|Hitem:16674:0|h[Synthetic worn tunic]|h"
    event("PLAYER_EQUIPMENT_CHANGED", 5)
    assert(WhatNowCharacter.progress[key .. ":equip"].client and WhatNowCharacter.progress[key] == receipt)

    WhatNowCharacter, quests, C_QuestLog, class = oldState, oldQuests, oldLog, oldClass
    C_GossipInfo, GossipFrame, UnitFactionGroup = oldGossip, oldFrame, oldFaction
    UnitLevel, GetInstanceInfo, IsInInstance, GetNumGroupMembers = getLevel, getInstance, isInside, getGroup
    C_Item.GetItemCount, GetInventorySlotInfo, GetInventoryItemLink = getItemCount, getSlot, getLink
    GetServerTime, UnitGUID, UnitIsDeadOrGhost = getServer, getGUID, isDead
    print("PASS access target follows the Seal, verifies the exact wing and separates defeat, loot and equipment")
end

do
    local itemAPI, containerAPI, merchantAPI = C_Item, C_Container, C_MerchantFrame
    local bagIndices, itemLocation = Enum.BagIndex, ItemLocation
    local merchantCount, merchantLink, merchantAffordable = GetMerchantNumItems, GetMerchantItemLink, CanAffordMerchantItem
    local inventorySlot, inventoryLink, priorCash = GetInventorySlotInfo, GetInventoryItemLink, cash
    local openSlot, space, carried, equipped = true, 2, nil, nil
    local cheap, costly, restricted, currency = 900501, 900502, 900503, 900504
    local cape = { id = 2584, title = "Woolen Cape", level = 11 }
    local foundCape = { id = 900505, title = "Synthetic carried cape", stamina = 5 }
    local materialStock = {}
    local goods = {
        { id = costly, price = 85, title = "Synthetic sturdy cape", stamina = 4, usable = true },
        { id = cheap, price = 40, title = "Synthetic vendor cape", stamina = 2, usable = true },
        { id = restricted, price = 2, title = "Synthetic restricted cape", stamina = 3, usable = true },
        { id = currency, price = 1, title = "Synthetic currency cape", stamina = 3, usable = true, currencyID = 99999 },
    }
    local function gearLink(id, suffix)
        return "|Hitem:" .. id .. ":" .. (suffix or 0) .. "|h[Synthetic cape]|h"
    end
    local function gearInfo(link)
        local _, id = app.Gear.itemReference(link)
        if id == cape.id then return cape end
        if id == foundCape.id then return foundCape end
        for _, item in ipairs(goods) do if item.id == id then return item end end
    end
    Enum.BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4 }
    ItemLocation = { CreateFromEquipmentSlot = function(_, location) return { index = location } end }
    GetInventorySlotInfo = function(slot) if slot == "BackSlot" then return 15 end end
    GetInventoryItemLink = function(_, slot) if slot == 15 then return equipped end end
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 1 and 4 or 12 end,
        GetContainerNumFreeSlots = function(bag) return bag == 0 and space or 0, 0 end,
        GetContainerItemID = function(bag, index)
            if bag == 0 and index == 1 then
                local _, id = app.Gear.itemReference(carried)
                return id
            end
        end,
        GetContainerItemLink = function(bag, index) if bag == 0 and index == 1 then return carried end end,
    }
    C_Item = {
        GetItemCount = function(id, bank, uses, reagentBank, accountBank)
            assert(bank == false and uses == false and reagentBank == false and accountBank == false)
            local _, held = app.Gear.itemReference(carried)
            if held and held == id then return 1 end
            return materialStock[id] or 0
        end,
        GetItemInfoInstant = function(link)
            local item = gearInfo(link)
            if item then return item.id, nil, nil, "INVTYPE_CLOAK" end
        end,
        GetItemInfo = function(link)
            local item = gearInfo(link)
            if item then return item.title, link, nil, nil, item.level or 10, nil, nil, nil, "INVTYPE_CLOAK" end
        end,
        IsEquippableItem = function(link) return gearInfo(link) ~= nil end,
        IsUsableItem = function(link)
            local item = gearInfo(link)
            return item ~= nil and item.id ~= restricted
        end,
        GetItemStats = function(link)
            local item = gearInfo(link)
            if item == cape then return { ITEM_MOD_SPIRIT_SHORT = 1 } end
            if item then return { ITEM_MOD_STAMINA_SHORT = item.stamina, ITEM_MOD_AGILITY_SHORT = item.agility,
                RESISTANCE2_NAME = item.fireResistance } end
        end,
        DoesItemExist = function(location)
            if location.index == 15 and openSlot then return equipped ~= nil end
        end,
    }
    GetMerchantNumItems = function() return #goods end
    GetMerchantItemLink = function(index) return gearLink(goods[index].id) end
    CanAffordMerchantItem = function(index) return goods[index].affordable ~= false end
    C_MerchantFrame = {
        GetItemInfo = function(index)
            local item = goods[index]
            return {
                price = item.price, numAvailable = item.stock or -1, isPurchasable = true, isUsable = item.usable,
                hasExtendedCost = item.extended == true, stackCount = 1, currencyID = item.currencyID,
            }
        end,
    }
    WhatNowCharacter, quests, cash = nil, {}, 100
    event = boot()
    local currentPlan
    local function trackPlan()
        local planner = app.Planner.plan
        app.Planner.plan = function(...)
            currentPlan = planner(...)
            return currentPlan
        end
    end
    trackPlan()
    event("MERCHANT_SHOW")
    assert(hud() == "Compare vendor gear" and currentPlan.current.title == goods[2].title and not detailsShown())
    assert(not currentPlan.reservations.cash and not WhatNowCharacter.vendorGearItem)
    SlashCmdList.WHATNOW("goal gear")
    SlashCmdList.WHATNOW("gearbudget 39")
    assert(hud() == "Compare vendor gear" and currentPlan.current.title == goods[2].title)
    SlashCmdList.WHATNOW("gearbudget 90")
    assert(hud() == "Buy equipment" and currentPlan.reservations.cash == 40 and WhatNowCharacter.vendorGearItem == cheap)

    goods[#goods + 1] = { id = 4496, price = 35, title = "Synthetic small pouch", usable = true }
    event("MERCHANT_UPDATE")
    SlashCmdList.WHATNOW("reserve 25")
    assert(currentPlan.next.label == "Buy larger bag" and currentPlan.reservations.cash == 75)
    SlashCmdList.WHATNOW("reserve 30")
    assert(hud() == "Buy equipment" and not currentPlan.next and currentPlan.reservations.cash == 40,
        "Two individually eligible purchases must leave the cash reserve available")
    local priorFlight = WhatNowCharacter.flight
    WhatNowCharacter.flight = { intent = "fixture", allowance = 15, spent = 0, totalSpent = 0,
        pending = { fare = 10, cashBefore = 100, point = { map = 99001, x = 0.4, y = 0.5 } } }
    SlashCmdList.WHATNOW("reserve 20")
    assert(not currentPlan.next and currentPlan.reservations.cash == 40)
    local ledger = WhatNowCharacter.flight
    ledger.pending.paid, ledger.spent, ledger.totalSpent, cash = true, 10, 10, 90
    SlashCmdList.WHATNOW("reserve 15")
    assert(currentPlan.next.label == "Buy larger bag" and currentPlan.reservations.cash == 75)
    assert(ledger.spent == 10 and ledger.totalSpent == 10)
    goods[#goods], WhatNowCharacter.flight, cash = nil, priorFlight, 100
    SlashCmdList.WHATNOW("reserve 0")
    print("PASS queued purchases protect cash and an unpaid fare without duplicating a paid cost")

    goods[2].stock = 0
    event("MERCHANT_UPDATE")
    assert(hud() == "Buy equipment" and currentPlan.reservations.cash == 85 and WhatNowCharacter.vendorGearItem == costly)
    goods[2].stock = -1
    goods[2].extended = true
    event("MERCHANT_UPDATE")
    assert(currentPlan.reservations.cash == 85)
    goods[2].extended = false
    SlashCmdList.WHATNOW("reserve 61")
    assert(hud() == "Compare vendor gear" and not currentPlan.reservations.cash)
    SlashCmdList.WHATNOW("reserve 0")
    WhatNowCharacter.flight = { intent = "fixture", allowance = 80, spent = 0, totalSpent = 0,
        pending = { fare = 70, cashBefore = 100, point = { map = 99001, x = 0.4, y = 0.5 } } }
    event("PLAYER_MONEY")
    assert(hud() == "Compare vendor gear" and not currentPlan.reservations.cash)
    SlashCmdList.WHATNOW("fare release")
    goods[2].affordable, space = false, 0
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Compare vendor gear" and not currentPlan.reservations.cash)
    space = 2
    event("BAG_UPDATE_DELAYED")
    assert(currentPlan.reservations.cash == 85, "A currently affordable alternative can replace the cheaper unavailable one")
    goods[2].affordable, openSlot = true, false
    event("MERCHANT_UPDATE")
    assert(hud() ~= "Buy equipment" and (not currentPlan.current or currentPlan.current.title ~= goods[2].title))
    openSlot = true
    event("PLAYER_EQUIPMENT_CHANGED", 15)
    assert(hud() == "Buy equipment" and WhatNowCharacter.vendorGearItem == cheap and not detailsShown())
    print("PASS usable merchant gear, coin-only prices, empty slot and available budget gate the cheaper choice")

    event("MERCHANT_CLOSED")
    assert(hud() ~= "Buy equipment" and not currentPlan.reservations.cash)
    event = boot()
    assert(WhatNowCharacter.vendorGearItem == cheap and hud() ~= "Review carried gear")
    carried = gearLink(cheap, 12)
    event("BAG_UPDATE_DELAYED")
    assert(hud() == "Review carried gear" and not detailsShown())
    assert(WhatNowCharacter.progress["vendor-gear:" .. cheap] == nil and WhatNowCharacter.flight.totalSpent == 0)
    event("MERCHANT_SHOW")
    assert(hud() == "Review carried gear", "The current carried variant prevents a duplicate purchase")
    event("MERCHANT_CLOSED")
    equipped, carried = carried, nil
    event("PLAYER_EQUIPMENT_CHANGED", 15)
    assert(hud() ~= "Review carried gear")
    print("PASS merchant advice advances after observed carried gear across closing and reload")

    do
        local itemLimit = C_Item.GetItemUniqueness
        local locked, reportedID, limited, rowReads = false, nil, false, 0
        C_Container.GetContainerItemInfo = function(bag, slot)
            assert(bag >= 0 and bag <= 4, "Only ordinary carried bags are in scope")
            rowReads = rowReads + 1
            if bag == 0 and slot == 1 and carried then
                local _, id = app.Gear.itemReference(carried)
                return { itemID = reportedID or id, hyperlink = carried, stackCount = 1, isLocked = locked }
            end
        end
        C_Item.GetItemUniqueness = function(link)
            if limited and gearInfo(link) == foundCape then return 12, 1 end
        end

        WhatNowCharacter, equipped, carried = nil, nil, gearLink(foundCape.id, 7)
        event = boot()
        trackPlan()
        SlashCmdList.WHATNOW("goal gear")
        SlashCmdList.WHATNOW("gearbudget 90")
        event("MERCHANT_SHOW")
        assert(hud() == "Review carried gear" and currentPlan.current.title == foundCape.title
            and not currentPlan.reservations.cash and not WhatNowCharacter.vendorGearItem and not detailsShown(),
            "A usable cape already carried must take precedence over buying another for the same slot")
        goods[#goods + 1] = { id = 4496, price = 35, title = "Synthetic small pouch", usable = true }
        event("MERCHANT_UPDATE")
        assert(hud() == "Review carried gear" and currentPlan.next.label == "Buy larger bag"
            and currentPlan.reservations.cash == 35, "A carried cape must leave an unrelated bag purchase available")
        goods[#goods] = nil
        event("MERCHANT_UPDATE")
        SlashCmdList.WHATNOW("compare " .. carried)
        assert(hud() == "Compare equipment" and not currentPlan.reservations.cash)
        SlashCmdList.WHATNOW("compare clear")
        assert(hud() == "Review carried gear")
        local firstKey = currentPlan.current.key
        assert(firstKey:find(tostring(foundCape.id) .. ":7", 1, true), "The cue must keep the observed item variant")
        local beforeMotion = rowReads
        event("PLAYER_STOPPED_MOVING")
        assert(rowReads - beforeMotion <= 2 and currentPlan.current.key == firstKey,
            "Movement can recheck the observed row without rescanning the bags")

        locked = true
        event("ITEM_LOCK_CHANGED", 0, 1)
        assert(hud() == "Buy equipment" and currentPlan.reservations.cash == 40)
        locked = secret
        event("ITEM_LOCK_CHANGED", 0, 1)
        assert(hud() == "Buy equipment")
        locked, reportedID = false, cheap
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Buy equipment", "A conflicting item ID cannot suppress the live offer")
        reportedID, limited = nil, true
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(hud() == "Buy equipment", "A known limited item needs the existing explicit comparison")
        limited = false
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(hud() == "Review carried gear" and not currentPlan.reservations.cash)

        equipped, goods[2].agility = gearLink(cheap), 4
        event("PLAYER_EQUIPMENT_CHANGED", 15)
        assert(hud() ~= "Review carried gear", "An occupied slot needs comparable data for its observed base stats")
        foundCape.agility = 3
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(hud() ~= "Review carried gear", "A known loss with a different gain requires an explicit comparison")
        foundCape.agility = 4
        SlashCmdList.WHATNOW("keep " .. cheap .. " 1")
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(hud() == "Review carried gear" and not currentPlan.reservations.cash)
        assert(currentPlan.current.reason:find("Stamina +3", 1, true), "Keep the verified stat difference in the details")
        assert(currentPlan.current.reason:find("marked this item type to keep", 1, true))

        goods[2].fireResistance, foundCape.fireResistance = 12, 8
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(hud() ~= "Review carried gear", "A stamina gain cannot ignore a reported resistance loss")
        foundCape.fireResistance = secret
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(hud() ~= "Review carried gear", "A restricted resistance stays unknown during comparison")
        foundCape.fireResistance = 15
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(hud() == "Review carried gear" and currentPlan.current.reason:find("Fire Resistance +3", 1, true))

        event("MERCHANT_CLOSED")
        SlashCmdList.WHATNOW("goal auto")
        assert(hud() == "Review carried gear" and currentPlan.current.fallback and not detailsShown())
        carried = gearLink(foundCape.id, 9)
        event("PLAYER_STOPPED_MOVING")
        assert(hud() ~= "Review carried gear", "An old exact link cannot authorize advice before the bag update")
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Review carried gear" and currentPlan.current.key ~= firstKey)
        event = boot()
        assert(hud() == "Review carried gear" and not detailsShown())
        equipped, carried = carried, nil
        event("PLAYER_EQUIPMENT_CHANGED", 15)
        assert(hud() ~= "Review carried gear", "Observed equipment changes remove the carried cue")

        local previousQuests, previousEquipped = quests, equipped
        local task = { id = 930095, title = "Synthetic active Auto quest", map = 90001, ready = false }
        WhatNowCharacter, equipped, quests = nil, nil, { task }
        event = boot()
        local saved = WhatNowCharacter
        local routine = saved.accepted[task.id].key
        assert(saved.current == routine and not saved.prefs.goal and not detailsShown())
        saved.flight.spent, saved.flight.totalSpent = 9, 19
        SlashCmdList.WHATNOW("pin")
        local upgrade = gearLink(foundCape.id, 7)
        carried = upgrade
        event("BAG_UPDATE_DELAYED")
        assert(saved.current == routine, "Auto cannot displace the pinned task")
        SlashCmdList.WHATNOW("pin")
        assert(hud() == "Review carried gear" and not saved.prefs.goal and not detailsShown(),
            "Auto should choose the confirmed empty-slot upgrade ahead of the ordinary routine")
        assert(equipped == nil and saved.flight.intent == routine and saved.flight.totalSpent == 19)
        SlashCmdList.WHATNOW("goal quests")
        assert(saved.current == routine, "Choosing Quests restores that scope")
        SlashCmdList.WHATNOW("goal auto")
        assert(hud() == "Review carried gear" and not detailsShown())
        SlashCmdList.WHATNOW("later")
        assert(saved.current == routine)
        SlashCmdList.WHATNOW("restore")
        assert(hud() == "Review carried gear")
        equipped, carried = upgrade, nil
        event("PLAYER_EQUIPMENT_CHANGED", 15)
        assert(saved.current == routine and not saved.progress[routine] and saved.flight.totalSpent == 19)
        quests, equipped = previousQuests, previousEquipped
        print("PASS Auto prefers a verified empty-slot upgrade and resumes the routine after observed equipment")

        C_Item.GetItemUniqueness = itemLimit
        goods[2].agility, foundCape.agility = nil, nil
        goods[2].fireResistance, foundCape.fireResistance = nil, nil
        print("PASS usable carried gear precedes spending and rechecks exact variants, slot gains and later changes")
    end

    do
        local previous, previousQuests, previousEquipped = WhatNowCharacter, quests, equipped
        local getInfo, getStats, equipmentSets = C_Item.GetItemInfo, C_Item.GetItemStats, C_EquipmentSet
        local wornBonus, carriedBonus, newSet = 4, 4, 0
        local setIDs, setItems = {}, {}
        C_Item.GetItemInfo = function(link)
            local item = gearInfo(link)
            if not item then return getInfo(link) end
            local setID = item == foundCape and newSet or 0
            return item.title, link, nil, nil, 10, nil, nil, nil, "INVTYPE_CLOAK",
                nil, nil, nil, nil, nil, nil, setID, false
        end
        C_Item.GetItemStats = function(link)
            local stats = getStats(link)
            if stats then
                stats.ITEM_MOD_HIT_RATING_SHORT = wornBonus
                if gearInfo(link) == foundCape then stats.ITEM_MOD_HIT_RATING_SHORT = carriedBonus end
            end
            return stats
        end
        C_EquipmentSet = {
            CanUseEquipmentSets = function() return true end,
            GetEquipmentSetIDs = function() return setIDs end,
            GetItemIDs = function() return setItems end,
        }
        local task = { id = 930096, title = "Synthetic endgame routine", map = 90001, ready = false }
        WhatNowCharacter, quests, equipped, carried = nil, {task}, gearLink(cheap), nil
        event = boot()
        trackPlan()
        local saved = WhatNowCharacter
        local routine = saved.accepted[task.id].key
        saved.flight.spent, saved.flight.totalSpent = 3, 13
        SlashCmdList.WHATNOW("pin")
        local upgrade = gearLink(foundCape.id, 7)
        carried = upgrade
        event("BAG_UPDATE_DELAYED")
        assert(currentPlan.current.key == routine, "A gear review cannot displace a pinned routine")
        SlashCmdList.WHATNOW("pin")
        assert(hud() == "Review stat gain" and not detailsShown(),
            "Endgame Auto should surface a carried stat gain for an occupied slot")
        assert(currentPlan.current.itemLink == upgrade and namedFrame("WhatNowObjectiveIcon").target.itemLink == upgrade
            and not next(currentPlan.reservations) and equipped == gearLink(cheap))
        assert(saved.current == routine and saved.flight.intent == routine and saved.flight.spent == 3)
        assert(currentPlan.current.reason:find("Stamina +3", 1, true)
            and currentPlan.current.reason:find("enhancements", 1, true))

        SlashCmdList.WHATNOW("goal quests")
        assert(currentPlan.current.key == routine)
        SlashCmdList.WHATNOW("goal auto")
        assert(hud() == "Review stat gain")
        local booked = { fare = 2, cashBefore = cash, point = { map = 90001, x = 0.4, y = 0.5 } }
        saved.flight.pending = booked
        event("PLAYER_MONEY")
        assert(currentPlan.current.key == routine and saved.flight.pending == booked,
            "A carried stat gain cannot displace committed travel")
        saved.flight.pending = nil
        carriedBonus = 3
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(currentPlan.current.key == routine, "A reported loss outside the display model blocks Auto priority")
        carriedBonus = nil
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(currentPlan.current.key == routine, "A missing counterpart leaves the worn stat unresolved")
        carriedBonus = secret
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(currentPlan.current.key == routine, "A restricted reported stat stays unknown")
        carriedBonus, newSet = 4, secret
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(currentPlan.current.key == routine, "Both set identities must be readable")
        newSet = 999999
        event("ITEM_DATA_LOAD_RESULT", foundCape.id, true)
        assert(currentPlan.current.key == routine, "A set change takes deliberate review")
        newSet, setIDs, setItems = 0, {1}, {[15] = cheap}
        event("EQUIPMENT_SETS_CHANGED")
        assert(currentPlan.current.key == routine, "Protect the worn item when it belongs to a saved set")
        setItems = secret
        event("EQUIPMENT_SETS_CHANGED")
        assert(currentPlan.current.key == routine, "Unknown saved-set membership cannot authorize priority")
        setItems = {[16] = costly}
        event("EQUIPMENT_SETS_CHANGED")
        assert(hud() == "Review stat gain")
        SlashCmdList.WHATNOW("keep " .. cheap .. " 1")
        assert(currentPlan.current.key == routine)
        SlashCmdList.WHATNOW("keep " .. cheap .. " 0")
        assert(hud() == "Review stat gain")
        SlashCmdList.WHATNOW("later")
        assert(currentPlan.current.key == routine)
        SlashCmdList.WHATNOW("restore")
        assert(hud() == "Review stat gain")
        equipped, carried = upgrade, nil
        event("PLAYER_EQUIPMENT_CHANGED", 15)
        assert(currentPlan.current.key == routine and not saved.progress[routine] and saved.flight.totalSpent == 13)

        WhatNowCharacter, quests, equipped = previous, previousQuests, previousEquipped
        C_Item.GetItemInfo, C_Item.GetItemStats, C_EquipmentSet = getInfo, getStats, equipmentSets
        print("PASS Auto reviews occupied-slot stat gains and preserves the routine, saved loadouts and spending")
    end

    do
        local trade, getLevel = C_TradeSkillUI, UnitLevel
        local recipe, cloth, thread = 2402, 2997, 2321
        local learned, linked, outputID, level = false, false, cape.id, 60
        local threadQuantity, records = 1, true
        local outputLink = gearLink(cape.id)
        C_TradeSkillUI = {
            IsTradeSkillLinked = function() return linked end,
            IsTradeSkillGuild = function() return false end,
            IsNPCCrafting = function() return false end,
            GetBaseProfessionInfo = function() return { professionID = 197 } end,
            IsRecipeInSkillLine = function(id, skill) return id == recipe and skill == 197 end,
            GetRecipeInfo = function() return { learned = learned, disabled = false, craftable = true } end,
            GetRecipeSchematic = function()
                return { outputItemID = cape.id, quantityMin = 1, quantityMax = 1,
                    reagentSlotSchematics = {
                        { required = true, quantityRequired = 1, reagents = {{ itemID = cloth }} },
                        { required = true, quantityRequired = threadQuantity, reagents = {{ itemID = thread }} },
                    } }
            end,
            GetRecipeOutputItemData = function(id)
                assert(id == recipe)
                if records then return { itemID = outputID, hyperlink = outputLink } end
            end,
        }
        UnitLevel = function() return level end
        materialStock[cloth], materialStock[thread] = 1, 1
        WhatNowCharacter, quests, equipped, carried = nil, {}, nil, nil
        event = boot()
        trackPlan()
        event("TRADE_SKILL_SHOW")
        assert(hud() ~= "Review craft option")
        learned = true
        event("TRADE_SKILL_DATA_SOURCE_CHANGED")
        assert(hud() == "Review craft option" and currentPlan.current.title == cape.title and not detailsShown())
        assert(currentPlan.current.fallback and next(currentPlan.reservations) == nil and not WhatNowCharacter.craft)
        assert(currentPlan.current.reason:find("/whatnow craft 2402 1", 1, true))

        linked = true
        event("TRADE_SKILL_DATA_SOURCE_CHANGED")
        assert(hud() ~= "Review craft option")
        linked, threadQuantity = false, 2
        event("TRADE_SKILL_LIST_UPDATE")
        assert(hud() ~= "Review craft option")
        threadQuantity, outputID = 1, cheap
        event("TRADE_SKILL_LIST_UPDATE")
        assert(hud() ~= "Review craft option")
        outputID, records = cape.id, false
        event("TRADE_SKILL_DETAILS_UPDATE")
        assert(hud() ~= "Review craft option")
        records, outputLink = true, gearLink(cheap)
        event("TRADE_SKILL_DETAILS_UPDATE")
        assert(hud() ~= "Review craft option")
        outputLink, openSlot = gearLink(cape.id), false
        event("PLAYER_EQUIPMENT_CHANGED", 15)
        assert(hud() ~= "Review craft option")
        openSlot, space = true, 0
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Check craft gear" and next(currentPlan.reservations) == nil)
        space = 2
        materialStock[thread] = secret
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Check craft gear" and next(currentPlan.reservations) == nil)
        materialStock[thread] = 1
        SlashCmdList.WHATNOW("keep 2997 1")
        assert(hud() == "Check craft gear" and next(currentPlan.reservations) == nil)
        SlashCmdList.WHATNOW("keep 2997 0")
        assert(hud() == "Review craft option" and next(currentPlan.reservations) == nil)
        carried = gearLink(foundCape.id)
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Review carried gear" and not currentPlan.next and next(currentPlan.reservations) == nil,
            "An unplanned same-slot craft should yield to a usable item already in the bags")
        carried = nil
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Review craft option")
        print("PASS crafted equipment uses an own learned recipe, exact current output, empty slot and accessible materials")

        SlashCmdList.WHATNOW("goal gear")
        SlashCmdList.WHATNOW("gearbudget 60")
        event("MERCHANT_SHOW")
        assert(hud() == "Buy equipment" and currentPlan.reservations.cash == 40)
        assert(currentPlan.next and currentPlan.next.label == "Review craft option" and not detailsShown())
        SlashCmdList.WHATNOW("gearbudget 39")
        assert(hud() == "Review craft option" and next(currentPlan.reservations) == nil)
        SlashCmdList.WHATNOW("craft 2402 1")
        local selected = assert(WhatNowCharacter.craft)
        assert(selected.gear and selected.target == 1 and WhatNowCharacter.prefs.goal == "gear")
        assert(hud() == "Craft equipment" and currentPlan.reservations["bag:2997"] == 1
            and currentPlan.reservations["bag:2321"] == 1 and not currentPlan.reservations.cash)
        carried = gearLink(foundCape.id)
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Craft equipment" and currentPlan.reservations["bag:2997"] == 1,
            "A passive comparison must respect a chosen equipment craft")
        carried = nil
        event("BAG_UPDATE_DELAYED")
        SlashCmdList.WHATNOW("gearbudget 60")
        assert(hud() == "Craft equipment" and not currentPlan.reservations.cash)
        SlashCmdList.WHATNOW("later")
        assert(hud() == "Buy equipment" and WhatNowCharacter.later[selected.key]
            and currentPlan.reservations.cash == 40 and not currentPlan.reservations["bag:2997"])
        SlashCmdList.WHATNOW("restore")
        assert(hud() == "Craft equipment" and not currentPlan.reservations.cash)
        carried = gearLink(cheap)
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Review carried gear" and not WhatNowCharacter.progress[selected.key]
            and not currentPlan.reservations["bag:2997"])
        carried = nil
        event("BAG_UPDATE_DELAYED")
        assert(hud() == "Craft equipment")
        SlashCmdList.WHATNOW("keep 2997 1")
        assert(hud() == "Check materials" and not currentPlan.reservations["bag:2997"])
        SlashCmdList.WHATNOW("keep 2997 0")
        equipped = gearLink(cheap)
        event("PLAYER_EQUIPMENT_CHANGED", 15)
        assert(hud() == "Check craft gear" and not WhatNowCharacter.progress[selected.key]
            and not currentPlan.reservations["bag:2997"])
        equipped = nil
        event("PLAYER_EQUIPMENT_CHANGED", 15)
        assert(hud() == "Craft equipment")
        print("PASS selected gear craft reserves only accessible materials and excludes a competing purchase for that slot")

        event("TRADE_SKILL_CLOSE")
        event = boot()
        trackPlan()
        assert(hud() == "Check craft gear" and WhatNowCharacter.craft.key == selected.key)
        assert(not WhatNowCharacter.progress[selected.key] and next(currentPlan.reservations) == nil)
        carried = gearLink(cape.id, 12)
        event("BAG_UPDATE_DELAYED")
        assert(WhatNowCharacter.progress[selected.key].client and hud() == "Review carried gear" and not detailsShown())
        assert(next(currentPlan.reservations) == nil)
        event("MERCHANT_SHOW")
        assert(hud() == "Review carried gear" and not currentPlan.reservations.cash)

        WhatNowCharacter, carried = nil, nil
        event = boot()
        event("TRADE_SKILL_SHOW")
        SlashCmdList.WHATNOW("craft 2402 1")
        selected = assert(WhatNowCharacter.craft)
        assert(selected.gear and not WhatNowCharacter.progress[selected.key])
        equipped = gearLink(cape.id)
        event("PLAYER_EQUIPMENT_CHANGED", 15)
        assert(WhatNowCharacter.progress[selected.key].client and hud() ~= "Review carried gear")
        print("PASS gear craft resumes after reload and advances only when the output is carried or equipped")

        C_TradeSkillUI, UnitLevel = trade, getLevel
    end

    C_Item, C_Container, C_MerchantFrame = itemAPI, containerAPI, merchantAPI
    Enum.BagIndex, ItemLocation = bagIndices, itemLocation
    GetMerchantNumItems, GetMerchantItemLink, CanAffordMerchantItem = merchantCount, merchantLink, merchantAffordable
    GetInventorySlotInfo, GetInventoryItemLink, cash = inventorySlot, inventoryLink, priorCash
end

do
    local oldMap, oldTaxi, oldItem = C_Map, C_TaxiMap, C_Item
    local oldGroup, oldQuests, oldCash, oldFees = GetNumGroupMembers, quests, cash, C_QuestLog.GetRequiredMoney
    local oldFlightFactions, oldCharacter = Enum.FlightPathFaction, WhatNowCharacter
    local nearMap, remoteMap, anotherMap = 93000, 93001, 93002
    local map, positionX, group = nearMap, 0.4, 0
    local hearth, cooldown, fees = false, false, {}
    local primary = { id = 930001, title = "Synthetic remote hand-in", map = remoteMap, ready = true }
    local other = { id = 930002, title = "Synthetic second remote hand-in", map = anotherMap, ready = true }
    local localQuest = { id = 930003, title = "Synthetic local objectives", map = nearMap, ready = false }
    local function position()
        if positionX then return { GetXY = function() return positionX, 0.5 end } end
    end
    C_Map = setmetatable({ GetBestMapForUnit = function() return map end, GetPlayerMapPosition = position },
        { __index = oldMap })
    C_TaxiMap = nil
    C_Item = {
        GetItemCount = function(item) return hearth and item == 6948 and 1 or 0 end,
        IsUsableItem = function() return true end,
        GetItemCooldown = function()
            if cooldown then return GetTime() - 60, 120, true end
            return 0, 0, true
        end,
    }
    C_QuestLog.GetRequiredMoney = function(id) return fees[id] or 0 end
    GetNumGroupMembers = function() return group end
    quests, cash, WhatNowCharacter = { primary, other, localQuest }, 800, nil
    local run = boot()
    assert(hud() == "Do quest objectives" and not detailsShown(),
        "Solo Auto should keep a usable same-frame quest visible while the remote route is unconfirmed. Got " .. hud())
    local saved = WhatNowCharacter
    local remoteKey, localKey = saved.accepted[primary.id].key, saved.accepted[localQuest.id].key
    assert(saved.current == remoteKey and saved.flight.intent == remoteKey and saved.flight.allowance == 80)
    saved.flight.spent, saved.flight.totalSpent = 25, 42
    assert(not saved.later[remoteKey] and not saved.progress[remoteKey] and not saved.progress[localKey])
    SlashCmdList.WHATNOW("details")
    local explainsRoute
    for _, object in ipairs(frames) do
        if object.text and object.text:find("while the route to " .. primary.title .. " is unconfirmed", 1, true) then
            explainsRoute = true
        end
    end
    assert(detailsShown() and explainsRoute)
    SlashCmdList.WHATNOW("details")

    positionX = 0.32
    run("ZONE_CHANGED")
    local label, destination = hud()
    assert(label == "Go to destination" and destination:match("^E  ") and not detailsShown())
    positionX = 0.4
    run("ZONE_CHANGED")
    assert(hud() == "Do quest objectives" and not saved.progress[localKey], "Arrival does not complete the local quest")

    SlashCmdList.WHATNOW("goal quests")
    assert(hud() == "Check route")
    SlashCmdList.WHATNOW("pin")
    SlashCmdList.WHATNOW("goal auto")
    assert(hud() == "Check route" and saved.pinned == remoteKey)
    SlashCmdList.WHATNOW("finish here")
    SlashCmdList.WHATNOW("pin")
    assert(hud() == "Check route" and saved.finish.anchor == remoteKey)
    SlashCmdList.WHATNOW("finish auto")
    SlashCmdList.WHATNOW("session 5")
    assert(hud() == "Check route")
    SlashCmdList.WHATNOW("session auto")

    positionX = nil
    run("ZONE_CHANGED")
    assert(hud() == "Check route", "An unreadable position cannot qualify a local quest")
    positionX, group = 0.4, secret
    run("GROUP_ROSTER_UPDATE")
    assert(hud() == "Check route", "An unreadable group size cannot establish solo Auto")
    group = 0
    fees[primary.id] = 3
    run("QUEST_LOG_UPDATE")
    assert(hud() == "Check route", "A paid hand-in keeps its own guidance")
    fees[primary.id] = nil
    saved.flight.pending = { fare = 10, cashBefore = 800, point = { map = remoteMap, x = 0.4, y = 0.5 } }
    run("QUEST_LOG_UPDATE")
    assert(hud() == "Check route", "A pending paid trip keeps its original focus")
    SlashCmdList.WHATNOW("fare release")
    assert(hud() == "Do quest objectives")

    Enum.FlightPathFaction = { Alliance = 1, Horde = 2, Neutral = 0 }
    C_TaxiMap = { GetTaxiNodesForMap = function(id)
        if id == nearMap then
            return {{ nodeID = 930010, faction = 1, name = "Synthetic flight master",
                position = position(), isUndiscovered = false }}
        end
    end }
    run("ZONE_CHANGED")
    assert(hud() == "Check flight", "A targeted check for the original route stays available")
    C_TaxiMap = nil
    map, hearth = remoteMap, true
    run("ZONE_CHANGED_NEW_AREA")
    SlashCmdList.WHATNOW("bind")
    map, cooldown = nearMap, true
    run("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check route", "The scheduled Hearthstone recheck retains the original quest")
    cooldown = false
    run("BAG_UPDATE_COOLDOWN")
    assert(hud() == "Use Hearthstone" and not saved.progress[remoteKey])

    hearth = false
    run = boot()
    saved = WhatNowCharacter
    assert(hud() == "Do quest objectives" and saved.current == remoteKey and not detailsShown())
    localQuest.ready, fees[localQuest.id] = true, 3
    run("QUEST_LOG_UPDATE")
    assert(hud() == "Check route", "A paid local step is not an automatic unpaid alternative")
    fees[localQuest.id] = nil
    run("QUEST_LOG_UPDATE")
    assert(hud() == "Turn in quest" and not saved.progress[localKey])
    run("QUEST_TURNED_IN", localQuest.id, 0, 100)
    assert(hud() == "Check route" and saved.progress[localKey].client and not saved.progress[remoteKey])
    assert(saved.flight.intent == remoteKey and saved.flight.allowance == 80 and saved.flight.spent == 25
        and saved.flight.totalSpent == 42 and not saved.flight.reservation and not saved.flight.pending)

    C_Map, C_TaxiMap, C_Item = oldMap, oldTaxi, oldItem
    GetNumGroupMembers, quests, cash = oldGroup, oldQuests, oldCash
    C_QuestLog.GetRequiredMoney, Enum.FlightPathFaction, WhatNowCharacter = oldFees, oldFlightFactions, oldCharacter
    print("PASS same-frame solo progress during an unconfirmed Auto route preserves explicit choices and flight history")
end

do
    local oldState, oldQuests, oldLog, oldMap = WhatNowCharacter, quests, C_QuestLog, C_Map
    local oldGroup, oldEnum, oldCash = GetNumGroupMembers, Enum, cash
    local nearMap, groupSize, primaryFee = 93060, 0, 0
    local primary = { id = 930061, title = "Synthetic current quest", map = nearMap, ready = false }
    local nearby = { id = 930062, title = "Synthetic available quest", map = nearMap, ready = false }
    quests, cash, WhatNowCharacter = {primary}, 800, nil
    Enum = setmetatable({ QuestFrequency = { Default = 0 } }, { __index = oldEnum or {} })
    GetNumGroupMembers = function() return groupSize end
    C_Map = setmetatable({
        GetBestMapForUnit = function() return nearMap end,
        GetPlayerMapPosition = function() return { GetXY = function() return 0.4, 0.5 end } end,
    }, { __index = oldMap })
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local info = oldLog.GetInfo(index)
            info.frequency = Enum.QuestFrequency.Default
            return info
        end,
        GetRequiredMoney = function(id) return id == primary.id and primaryFee or 0 end,
        ReadyForTurnIn = function(id) return questByID(id).ready end,
        IsComplete = function(id) return questByID(id).ready end,
    }, { __index = oldLog })
    local function title()
        local icon = assert(namedFrame("WhatNowObjectiveIcon"))
        return icon.target and icon.target.title
    end

    local run = boot()
    assert(title() == primary.title and hud() == "Do quest objectives")
    local saved = WhatNowCharacter
    local primaryKey = saved.accepted[primary.id].key
    saved.flight.spent, saved.flight.totalSpent = 20, 35
    quests, primary.map = {primary, nearby}, nil
    run("QUEST_LOG_UPDATE")
    assert(title() == nearby.title and hud() == "Do quest objectives",
        "Auto should offer a confirmed local quest while the current destination is unavailable")
    assert(saved.current == primaryKey and saved.flight.intent == primaryKey and saved.flight.allowance == 80
        and saved.flight.spent == 20 and saved.flight.totalSpent == 35 and not detailsShown())
    SlashCmdList.WHATNOW("details")
    local explainsCheck
    for _, object in ipairs(frames) do
        if object.text and object.text:find(primary.title .. " needs a check", 1, true) then
            explainsCheck = true
        end
    end
    assert(explainsCheck and detailsShown())
    SlashCmdList.WHATNOW("details")

    primary.map, primary.ready = nearMap, secret
    run("QUEST_LOG_UPDATE")
    assert(title() == nearby.title and hud() == "Do quest objectives" and not saved.progress[primaryKey],
        "Unreadable readiness should show local work. Got " .. tostring(title()) .. " / " .. hud())
    primary.ready = false
    run("QUEST_LOG_UPDATE")
    assert(title() == primary.title and hud() == "Do quest objectives")
    SlashCmdList.WHATNOW("pin")
    primary.map = nil
    run("QUEST_LOG_UPDATE")
    assert(title() == primary.title and hud() == "Check quest log" and saved.pinned == primaryKey)
    SlashCmdList.WHATNOW("pin")
    assert(title() == nearby.title)
    primary.ready, primaryFee = true, 3
    run("QUEST_LOG_UPDATE")
    assert(title() == primary.title and hud() == "Check quest log", "An unresolved paid hand-in retains its check")
    primary.ready, primaryFee = false, 0
    run = boot()
    saved = WhatNowCharacter
    assert(title() == nearby.title and saved.current == primaryKey and saved.flight.allowance == 80)
    nearby.ready = true
    run("QUEST_LOG_UPDATE")
    local nearbyKey = saved.accepted[nearby.id].key
    assert(hud() == "Turn in quest" and not saved.progress[nearbyKey])
    run("QUEST_TURNED_IN", nearby.id)
    assert(title() == primary.title and hud() == "Check quest log" and saved.progress[nearbyKey].client
        and not saved.progress[primaryKey] and saved.flight.spent == 20 and saved.flight.totalSpent == 35)

    quests, WhatNowCharacter, groupSize, primary.map, nearby.ready = {primary}, nil, 2, nearMap, false
    run = boot(nil, function(pack)
        pack.questChains[#pack.questChains + 1] = {
            id = "synthetic-group", title = "Synthetic group", minimumLevel = 1, factions = {"Alliance", "Horde"},
            stages = {{ quests = {{ id = primary.id, group = "group" }} }},
        }
    end)
    assert(hud() == "Prepare group")
    SlashCmdList.WHATNOW("group ready")
    assert(title() == primary.title and hud() == "Do quest objectives")
    quests = {primary, nearby}
    groupSize = 0
    run("GROUP_ROSTER_UPDATE")
    assert(title() == nearby.title and hud() == "Do quest objectives",
        "Leaving a party should keep confirmed local solo guidance available")
    assert(WhatNowCharacter.current == WhatNowCharacter.accepted[primary.id].key)
    groupSize = 2
    run("GROUP_ROSTER_UPDATE")
    assert(title() == primary.title and hud() == "Prepare group")
    SlashCmdList.WHATNOW("group ready")
    assert(hud() == "Do quest objectives")

    WhatNowCharacter, quests, C_QuestLog, C_Map = oldState, oldQuests, oldLog, oldMap
    GetNumGroupMembers, Enum, cash = oldGroup, oldEnum, oldCash
    print("PASS confirmed local Auto work during quest verification and party loss preserves the active quest")
end

do
    local oldState, oldQuests, oldLog, oldMap, oldClass = WhatNowCharacter, quests, C_QuestLog, C_Map, class
    local pvpAPI, tags, onQueue = C_PvP, Enum.QuestTag, GetBattlefieldStatus
    local slots, battlegrounds, group, inside = GetMaxBattlefieldID, GetNumBattlegroundTypes, GetNumGroupMembers, IsInInstance
    local originalServer = GetServerTime
    local queue, canEnter, partySize, instanced = "none", true, 0, false
    local field = { name = "Synthetic battleground", battlegroundID = 900001, isRandom = false, isTrainingGround = false }
    local story = { id = 930071, title = "Synthetic PvE hand-in", map = 90001, ready = true }
    local combatQuest = { id = 930072, title = "Synthetic PvP hand-in", map = 90001, ready = true }
    local unknown = { id = 930073, title = "Synthetic unreadable quest tag", map = 90001, ready = true }
    Enum.QuestTag = { PvP = 41, Dungeon = 81 }
    C_QuestLog = setmetatable({ GetQuestTagInfo = function(id)
        if id == combatQuest.id then return { tagID = Enum.QuestTag.PvP } end
        if id == unknown.id then return secret end
    end, GetNextWaypoint = function(id) return questByID(id).map, 0.4, 0.5 end }, { __index = oldLog })
    C_Map = setmetatable({ GetBestMapForUnit = function() return story.map end,
        GetPlayerMapPosition = function() return { GetXY = function() return 0.4, 0.5 end } end }, { __index = oldMap })
    C_PvP = {
        IsBattleground = function() return queue == "active" end,
        GetBattlegroundInfo = function(index)
            if index == 1 then field.canEnter = canEnter return field end
        end,
    }
    GetMaxBattlefieldID = function() return 2 end
    GetNumBattlegroundTypes = function() return 1 end
    GetBattlefieldStatus = function(index)
        if index == 1 then return queue, field.name end
        return "none"
    end
    GetNumGroupMembers = function() return partySize end
    IsInInstance = function() return instanced end
    GetServerTime = function() return 1800000000 end

    local classes = { "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }
    for _, token in ipairs(classes) do
        class, quests, WhatNowCharacter = token, { story }, nil
        boot()
        assert(hud() == "Turn in quest" and not WhatNowCharacter.prefs.goal and not detailsShown())
        local key = WhatNowCharacter.current
        WhatNowCharacter.flight.spent, WhatNowCharacter.flight.totalSpent = 3, 14
        SlashCmdList.WHATNOW("content pvp")
        local label, destination = hud()
        assert(label == "Review battleground" and destination == field.name and not detailsShown(),
            "PvP scope should show a confirmed battleground for " .. token)
        assert(WhatNowCharacter.flight.intent == key and WhatNowCharacter.flight.totalSpent == 14)
        SlashCmdList.WHATNOW("content both")
        assert(hud() == "Turn in quest" and WhatNowCharacter.current == key and not WhatNowCharacter.prefs.goal)
    end

    class, quests, WhatNowCharacter = "HUNTER", { story, combatQuest, unknown }, nil
    local event = boot()
    SlashCmdList.WHATNOW("content pve")
    local storyKey = WhatNowCharacter.accepted[story.id].key
    assert(WhatNowCharacter.current == storyKey)
    SlashCmdList.WHATNOW("details")
    local function detailContains(phrase)
        for _, control in ipairs(frames) do
            if control.kind == "FontString" and control.text and control.text:find(phrase, 1, true) then return true end
        end
    end
    assert(not detailContains("Next|r\n" .. combatQuest.title) and not detailContains("Next|r\n" .. unknown.title))
    SlashCmdList.WHATNOW("details")
    SlashCmdList.WHATNOW("pin")
    SlashCmdList.WHATNOW("content pvp")
    local pvpKey = WhatNowCharacter.accepted[combatQuest.id].key
    assert(WhatNowCharacter.current == pvpKey and WhatNowCharacter.pinned == storyKey)
    event = boot()
    assert(WhatNowCharacter.prefs.content == "pvp" and WhatNowCharacter.current == pvpKey and not detailsShown())
    queue = "confirm"
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Review match invite" and not detailsShown())
    queue = "queued"
    quests = {}
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "PvP queue active")
    queue = "active"
    event("PLAYER_JOINED_PVP_MATCH")
    assert(hud() == "Battleground active" and not WhatNowCharacter.progress[pvpKey])
    queue, canEnter = "none", secret
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Check PvP options")
    SlashCmdList.WHATNOW("details")
    assert(detailContains("Battlemaster in a capital city") and detailContains("Honor and Rank Points"))
    SlashCmdList.WHATNOW("details")
    queue, canEnter, partySize = secret, true, 0
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Check PvP options", "Unknown queue state does not establish a fresh opportunity")
    queue, partySize = "none", 2
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Check PvP options", "Solo eligibility is insufficient for party advice")
    partySize = 0
    event("GROUP_ROSTER_UPDATE")
    assert(hud() == "Review battleground")
    SlashCmdList.WHATNOW("details")
    assert(detailContains("Honor and Rank Points") and detailContains("Queue and match times are unknown"))
    SlashCmdList.WHATNOW("details")
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check match time")
    SlashCmdList.WHATNOW("session auto")
    SlashCmdList.WHATNOW("goal unlocks")
    assert(hud() == "No suitable task" and WhatNowCharacter.prefs.goal == "unlocks")
    SlashCmdList.WHATNOW("goal auto")
    quests = { story, combatQuest }
    SlashCmdList.WHATNOW("content both")
    assert(hud() == "Turn in quest" and WhatNowCharacter.current == storyKey)
    SlashCmdList.WHATNOW("details")
    assert(detailContains("Next|r\n" .. combatQuest.title), "Both admits verified PvP and PvE together")

    WhatNowCharacter, quests, C_QuestLog, C_Map, class = oldState, oldQuests, oldLog, oldMap, oldClass
    C_PvP, Enum.QuestTag, GetBattlefieldStatus = pvpAPI, tags, onQueue
    GetMaxBattlefieldID, GetNumBattlegroundTypes, GetNumGroupMembers, IsInInstance = slots, battlegrounds, group, inside
    GetServerTime = originalServer
    print("PASS content scope across nine classes, verified battleground eligibility, queue events and hidden Next")
end

do
    local saved, oldQuests, oldMap, oldFaction = WhatNowCharacter, quests, C_Map, UnitFactionGroup
    local oldRules, oldPvP, oldGroup, oldInstance = C_GameRules, C_PvP, GetNumGroupMembers, IsInInstance
    local oldStatus, oldSlots, oldCount, oldTime = GetBattlefieldStatus, GetMaxBattlefieldID, GetNumBattlegroundTypes, GetServerTime
    local oldFacing = GetPlayerFacing
    local city, faction, x, y = 1457, "Alliance", 0.83, 0.36
    local eligible, group, hardcore, queue, writes = false, 0, false, "none", 0
    local row = { battlegroundID = 2, name = "Warsong Gulch", isRandom = false, isTrainingGround = false }
    C_Map = setmetatable({ GetBestMapForUnit = function() return city end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
    }, { __index = oldMap })
    C_GameRules = setmetatable({ IsHardcoreActive = function() return hardcore end }, { __index = oldRules })
    C_PvP = {
        IsBattleground = function() return false end,
        GetBattlegroundInfo = function() row.canEnter = eligible return row end,
        JoinBattleground = function() writes = writes + 1 end,
    }
    UnitFactionGroup = function() return faction end
    GetPlayerFacing = function() return 0 end
    IsInInstance = function() return false end
    GetNumGroupMembers = function() return group end
    GetMaxBattlefieldID, GetNumBattlegroundTypes = function() return 1 end, function() return 1 end
    GetBattlefieldStatus = function() return queue, row.name end
    GetServerTime = function() return 1800020000 end
    quests, WhatNowCharacter = {}, nil
    local update = boot()
    assert(hud() == "No verified task", "An unconfirmed local queue should not direct a player with default Both scope")
    SlashCmdList.WHATNOW("content pvp")
    local cue, destination = hud()
    local arrow = assert(namedFrame("WhatNowDirectionArrow"))
    assert(cue == "Find Battlemaster" and destination == "Aethalas" and arrow:IsShown() and not detailsShown(),
        "PvP Auto should provide a named local Battlemaster and bearing before the first queue is readable")

    x, y = 0.588, 0.368
    update("PLAYER_STOPPED_MOVING")
    assert(hud() == "Check PvP queue" and not arrow:IsShown() and writes == 0 and not next(WhatNowCharacter.progress))
    eligible = true
    update("BATTLEFIELDS_SHOW", false, 2)
    assert(hud() == "Review battleground", "Opening the native queue must refresh its current eligibility")
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check match time", "A local stop does not establish queue or match duration")
    queue, eligible = "queued", false
    update("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "PvP queue active" and not arrow:IsShown())
    queue = "confirm"
    update("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Review match invite" and not arrow:IsShown())

    queue, city, faction, x, y = "none", 1454, "Horde", 0.58, 0.30
    SlashCmdList.WHATNOW("session auto")
    cue, destination = hud()
    assert(cue == "Find Battlemaster" and destination == "Deze Snowbane")
    group = 2
    update("GROUP_ROSTER_UPDATE")
    assert(hud() == "Check PvP options" and not arrow:IsShown())
    group, hardcore = 0, true
    update("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check PvP options" and not arrow:IsShown())
    hardcore, faction = false, "Alliance"
    update("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check PvP options" and not arrow:IsShown())
    city = 1446
    update("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check PvP options" and not arrow:IsShown() and writes == 0)

    WhatNowCharacter, quests, C_Map, UnitFactionGroup = saved, oldQuests, oldMap, oldFaction
    C_GameRules, C_PvP, GetNumGroupMembers, IsInInstance = oldRules, oldPvP, oldGroup, oldInstance
    GetBattlefieldStatus, GetMaxBattlefieldID, GetNumBattlegroundTypes, GetServerTime = oldStatus, oldSlots, oldCount, oldTime
    GetPlayerFacing = oldFacing
    print("PASS capital Battlemaster bearing, arrival, queue panel, time window and scope")
end

do
    local saved, oldQuests = WhatNowCharacter, quests
    local globals = {
        "C_Map", "C_GameRules", "C_PvP", "C_Timer", "Enum", "UnitFactionGroup", "GetNumGroupMembers",
        "IsInInstance", "GetRealZoneText", "GetTime", "GetServerTime", "GetBattlefieldStatus", "GetMaxBattlefieldID",
        "GetNumBattlegroundTypes", "GetBattlefieldTimeWaited",
    }
    local old = {}
    for _, name in ipairs(globals) do old[name] = _G[name] end
    local city, gulch, basin = 1457, 1460, 1461
    local now, server, mode, faction = 500, 1800020000, 123, "Alliance"
    local x, group, queueSlot, durationInQueue = 0.588, 0, 1, 1000
    local inside, matchMap, phase, grouped, otherQueue = false, gulch, 0, false, false
    local queued, ready, writes, basinFirst = "none", true, 0, false
    local rows = {
        { battlegroundID = 2, name = "Warsong Gulch", isRandom = false, isTrainingGround = false },
        { battlegroundID = 3, name = "Arathi Basin", isRandom = false, isTrainingGround = false, canEnter = false },
    }
    local worldMap = old.C_Map
    C_Map = setmetatable({
        GetBestMapForUnit = function() return inside and matchMap or city end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, 0.368 end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
    }, { __index = worldMap })
    C_GameRules = { GetActiveGameMode = function() return mode end, IsHardcoreActive = function() return false end }
    Enum = setmetatable({ PvPMatchState = { Inactive = 0, Waiting = 1, StartUp = 2, Engaged = 3, Complete = 5 } },
        { __index = old.Enum })
    C_PvP = {
        IsBattleground = function() return inside end,
        IsMatchActive = function() return phase == 3 end,
        GetActiveMatchState = function() return phase end,
        GetBattlegroundInfo = function(index)
            rows[1].canEnter, rows[2].canEnter = ready, basinFirst
            return rows[basinFirst and (#rows + 1 - index) or index]
        end,
        JoinBattlefield = function() writes = writes + 1 end,
    }
    UnitFactionGroup = function() return faction end
    GetNumGroupMembers = function() return group end
    IsInInstance = function() return inside, inside and "pvp" or "none" end
    GetRealZoneText = function() return rows[1].name end
    GetTime = function() return now end
    GetServerTime = function() return server + math.floor(now) end
    GetMaxBattlefieldID = function() return 2 end
    GetNumBattlegroundTypes = function() return #rows end
    GetBattlefieldStatus = function(slot)
        if slot == queueSlot then return queued, rows[1].name, nil, nil, false, nil, nil, nil, grouped end
        if otherQueue then return "queued", rows[2].name end
        return "none"
    end
    GetBattlefieldTimeWaited = function(slot) assert(slot == queueSlot) return durationInQueue end
    local wake, queueRetry
    C_Timer = {
        After = function(delay, callback)
            if delay == 0 then callback() else assert(delay == 1) queueRetry = callback end
        end,
        NewTimer = function(delay, callback)
            local timer = { delay = delay, callback = callback }
            function timer:Cancel() if wake == self then wake = nil end end
            wake = timer
            return timer
        end,
    }

    WhatNowCharacter, quests = nil, {}
    local event = boot()
    SlashCmdList.WHATNOW("content pvp")
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check match time")
    local function history(seconds, age, map, sampleFaction, sampleMode, sampleBuild)
        return { map = map or gulch, mode = sampleMode or mode, faction = sampleFaction or faction,
            build = sampleBuild or 71346, seconds = seconds, observedAt = GetServerTime() - (age or 5) }
    end
    local week = 7 * 86400
    local samples = {
        history(980), history(1120), history(1440),
        history(7200, week), history(7200, 5, basin), history(7200, 5, gulch, "Horde"),
        history(7200, 5, gulch, faction, 124), history(7200, 5, gulch, faction, mode, 70000),
        history(7200, -5),
    }
    WhatNowCharacter.battlegroundSamples = samples
    event("BATTLEFIELDS_SHOW", true, 2)
    assert(hud() == "Check match time")
    event("BATTLEFIELDS_SHOW", false, 3)
    assert(hud() == "Check match time")
    basinFirst = true
    event("BATTLEFIELDS_SHOW", false, 2)
    assert(hud() == "Review battleground" and not detailsShown() and wake.delay == 240,
        "A local native queue with three recent matching samples must qualify for a 30-minute window")
    assert(select(2, hud()) == "Warsong Gulch", "The matching open queue can qualify behind another listed offer")
    basinFirst = false
    local function detailContains(fragment)
        for _, widget in ipairs(frames) do
            if type(widget.text) == "string" and widget.text:find(fragment, 1, true) then return true end
        end
    end
    SlashCmdList.WHATNOW("details")
    assert(detailContains("16 min 20 sec to 24 min") and detailContains("plus two minutes fits"))
    SlashCmdList.WHATNOW("details")
    event("BATTLEFIELDS_CLOSED")
    assert(hud() == "Check match time")
    event("BATTLEFIELDS_SHOW", false, 2)
    assert(hud() == "Review battleground")
    local scopedSnapshot = app.Forever.capture(5, WhatNowCharacter.prefs, {})
    local review = app.Planner.battleground(scopedSnapshot, "pvp")
    app.Timing.describeBattleground(WhatNowCharacter, scopedSnapshot, { battlegroundPanel = 2 }, review)
    local nearby = { key = "synthetic-ready-pvp", goal = "quests", content = "pvp", phase = "turnIn", priority = -20,
        title = "Ready PvP reward", label = "Turn in quest", point = app.Evidence.value(scopedSnapshot, "position") }
    assert(app.Planner.plan(WhatNowCharacter, scopedSnapshot, {review, nearby}).current == nearby)
    WhatNowCharacter.finish = {}
    assert(app.Planner.plan(WhatNowCharacter, scopedSnapshot, {review}).status.label == "Check match time")
    WhatNowCharacter.finish = nil
    table.remove(samples) -- The deliberately future-dated row has served its scope check.
    local timer = wake
    now = now + timer.delay
    timer.callback()
    assert(hud() == "Check match time", "Recheck when remaining time equals the longest run plus the margin")
    assert(not detailsShown())

    -- A matching third sample can age out while there is still time.
    samples[3] = history(1440, week - 1)
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Review battleground" and wake.delay == 1)
    timer = wake
    now = now + 1
    timer.callback()
    assert(hud() == "Check match time")
    WhatNowCharacter.battlegroundSamples = nil
    event("BATTLEFIELDS_CLOSED")

    local function enterRound(options)
        if options.firstPhase then phase = options.firstPhase else phase = 1 end
        event("PLAYER_LEAVING_WORLD")
        now, inside, matchMap = now + 5, true, options.map or gulch
        queued, ready, group = "none", false, 10
        event("PLAYER_ENTERING_WORLD", false, false)
        event("PLAYER_JOINED_PVP_MATCH")
        event("GROUP_ROSTER_UPDATE")
        now, phase = now + 75, 3
        event("PVP_MATCH_ACTIVE")
    end

    local function completeRound(duration, options)
        queued, queueSlot, grouped, otherQueue = "queued", 1, options.grouped == true, options.ambiguous == true
        durationInQueue = options.delayed and 0 or 1000
        event("UPDATE_BATTLEFIELD_STATUS", 1)
        if options.delayed then
            assert(queueRetry, "Allow the real elapsed counter to start")
            now, durationInQueue = now + 1, 1000
            queueRetry()
            queueRetry = nil
        end
        now, queued = now + 45, "confirm"
        if options.newSlot then queueSlot = 2 end
        event("UPDATE_BATTLEFIELD_STATUS", queueSlot)
        assert(hud() == "Review match invite" and not detailsShown(), "Keep the live invite visible")
        if options.timeout then event("BATTLEFIELD_QUEUE_TIMEOUT") end
        enterRound(options)
        if options.interrupt then
            event("PLAYER_LEAVING_WORLD")
            event("PLAYER_ENTERING_WORLD", false, true)
        end
        now = now + (options.badClock and -1 or duration)
        if options.unknownTime then GetServerTime = function() return secret end end
        combat = true
        event("PVP_MATCH_COMPLETE", 1, options.invalidDuration and 7200 or duration)
        event("PVP_MATCH_COMPLETE", 1, duration)
        combat = false
        GetServerTime = function() return server + math.floor(now) end
        event("PLAYER_LEAVING_WORLD")
        inside, phase, group, ready, grouped, otherQueue = false, 0, 0, true, false, false
        event("PLAYER_ENTERING_WORLD", false, false)
        assert(writes == 0 and not next(WhatNowCharacter.progress))
    end

    for _, invalid in ipairs({
        { grouped = true }, { ambiguous = true }, { newSlot = true }, { timeout = true }, { map = basin },
        { firstPhase = 3 }, { interrupt = true }, { badClock = true }, { unknownTime = true }, { invalidDuration = true },
    }) do
        completeRound(480, invalid)
        assert(not WhatNowCharacter.battlegroundSamples, "Unconfirmed full runs cannot become history")
    end
    completeRound(600, { delayed = true })
    local learned = assert(WhatNowCharacter.battlegroundSamples)
    assert(#learned == 1 and learned[1].seconds == 726 and learned[1].map == gulch,
        "Record elapsed queue, transfer, ready room and the match once")
    assert(learned[1].faction == faction and learned[1].mode == mode and learned[1].build == 71346)
    completeRound(660, {})
    completeRound(720, {})
    learned = WhatNowCharacter.battlegroundSamples
    assert(#learned == 3 and learned[2].seconds == 786 and learned[3].seconds == 846)
    SlashCmdList.WHATNOW("session 30")
    event("BATTLEFIELDS_SHOW", false, 2)
    assert(hud() == "Review battleground" and wake.delay == 1800 - 966)
    x = 0.83
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Find Battlemaster", "A remote offer cannot yet use the local estimate")
    x = 0.588
    event = boot()
    assert(hud() == "Check match time" and #WhatNowCharacter.battlegroundSamples == 3)
    event("BATTLEFIELDS_SHOW", false, 2)
    assert(hud() == "Review battleground")
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.battlegroundSamples == learned, "Rollback preserves the additive history")
    end

    WhatNowCharacter, quests = saved, oldQuests
    for _, name in ipairs(globals) do _G[name] = old[name] end
    print("PASS observed battleground time qualifies a local queue and expires without moving the player")
end

do
    local saved, oldQuests, oldCash, oldClass = WhatNowCharacter, quests, cash, class
    local globals = { "C_Map", "C_GameRules", "C_PvP", "C_MajorFactions", "C_CurrencyInfo", "C_Item", "C_Container",
        "Enum", "UnitFactionGroup", "UnitGUID", "GetPlayerFacing", "GetNumGroupMembers", "GetServerTime",
        "GetMaxBattlefieldID", "GetNumBattlegroundTypes", "GetBattlefieldStatus", "MerchantFrame", "C_MerchantFrame",
        "GetMerchantNumItems", "GetMerchantItemLink", "GetMerchantItemCostInfo", "GetMerchantItemCostItem",
        "C_TooltipInfo", "CanAffordMerchantItem", "BuyMerchantItem", "C_EquipmentSet", "GetInventoryItemLink", "GetInventorySlotInfo",
        "ItemLocation" }
    local old = {}
    for _, name in ipairs(globals) do old[name] = _G[name] end
    local faction, map, x, y = "Alliance", 1457, 0.83, 0.36
    local rank, earned, cap, honor, count, equipped = 0, 25, 1, 200, 0, false
    local queue, inside, npc, visible, writes = "none", false, 12781, false, 0
    local slots, terms, currency, usesLink = 1, 1, 1792, false
    local offers = {}
    local token = { price = 15000, stackCount = 1, numAvailable = -1, hasExtendedCost = true,
        isPurchasable = true, isUsable = true }
    C_Map = setmetatable({ GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function() return 1000, 1000 end }, { __index = old.C_Map })
    C_GameRules = setmetatable({ IsHardcoreActive = function() return false end }, { __index = old.C_GameRules })
    C_PvP = { IsBattleground = function() return inside end, IsMatchActive = function() return inside end,
        GetBattlegroundInfo = function(index) return offers[index] end }
    C_MajorFactions = {
        GetMajorFactionProgressionInfo = function(id)
            assert(id == 2800)
            return { renownLevel = rank, renownReputationEarned = earned, currentWeekProgressiveMaxLevel = cap }
        end,
        GetTotalReputationForRenownLevel = function(id, level)
            assert(id == 2800)
            return ({ [0] = 0, [1] = 750, [2] = 1650 })[level]
        end,
    }
    C_CurrencyInfo = setmetatable({ GetCurrencyInfo = function(id)
        if id == 1792 then return { quantity = honor } end
        local get = old.C_CurrencyInfo and old.C_CurrencyInfo.GetCurrencyInfo
        if get then return get(id) end
    end }, { __index = old.C_CurrencyInfo })
    local function factionItem() return faction == "Alliance" and 274445 or 274444 end
    C_Item = setmetatable({ GetItemCount = function(id)
        if id == factionItem() then return count end
        return old.C_Item.GetItemCount(id)
    end, IsEquippedItem = function(id) if id == factionItem() then return equipped end end,
        GetItemIconByID = function(id) if id == factionItem() then return 134501 end end }, { __index = old.C_Item })
    Enum = setmetatable({ BagIndex = { Backpack = 0 }, TooltipDataType = { Item = 0, Currency = 4 } }, { __index = old.Enum })
    C_Container = { GetContainerNumFreeSlots = function() return slots, 0 end }
    UnitFactionGroup = function() return faction end
    UnitGUID = function(unit) if unit == "npc" then return "Creature-0-1-2-3-" .. npc .. "-4" end end
    GetPlayerFacing, GetNumGroupMembers = function() return 0 end, function() return 0 end
    GetServerTime = function() return 1800020000 end
    GetMaxBattlefieldID, GetNumBattlegroundTypes = function() return 1 end, function() return #offers end
    GetBattlefieldStatus = function() return queue, "Warsong Gulch" end
    MerchantFrame = { IsVisible = function() return visible end }
    C_MerchantFrame = { GetItemInfo = function() return token end }
    GetMerchantNumItems = function() return 1 end
    GetMerchantItemLink = function() return "|Hitem:" .. factionItem() .. ":0|h[Insignia]|h" end
    GetMerchantItemCostInfo = function() return terms end
    GetMerchantItemCostItem = function()
        return 132281, 5400, usesLink and ("|Hcurrency:" .. currency .. "|h[Currency]|h") or nil
    end
    C_TooltipInfo = { GetMerchantCostItem = function() return { type = 4, id = currency } end }
    CanAffordMerchantItem, BuyMerchantItem = function() return true end, function() writes = writes + 1 end
    WhatNowCharacter, quests, cash = nil, {}, 20000
    local update = boot()
    local icon = assert(namedFrame("WhatNowObjectiveIcon"))
    local arrow = assert(namedFrame("WhatNowDirectionArrow"))
    local function detailContains(phrase)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.text and object.text:find(phrase, 1, true) then return true end
        end
        return false
    end
    assert(hud() == "No verified task" and not icon.target)
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() == "Find Battlemaster" and icon.target and icon.target.item == 274445 and arrow:IsShown(),
        "The current Alliance PvP step should show the missing Insignia as an attainable gear milestone")
    assert(icon.art.texture == 134501 and not detailsShown())
    SlashCmdList.WHATNOW("details")
    assert(detailContains("removes movement impairments") and detailContains("1625 Rank Points to go")
        and detailContains("Honor 200 / 5250") and detailContains("This week's rank cap is 1"))
    SlashCmdList.WHATNOW("details")
    SlashCmdList.WHATNOW("goal unlocks")
    assert(hud() == "No suitable task" and not icon.target)
    SlashCmdList.WHATNOW("goal auto")

    local valley = { battlegroundID = 1, name = "Alterac Valley", canEnter = true, isHoliday = true,
        isRandom = false, isTrainingGround = false }
    local gulch = { battlegroundID = 2, name = "Warsong Gulch", canEnter = true, isHoliday = false,
        isRandom = false, isTrainingGround = false }
    local basin = { battlegroundID = 3, name = "Arathi Basin", canEnter = false, isHoliday = true,
        isRandom = false, isTrainingGround = false }
    offers = { valley, gulch, basin }
    update("BATTLEFIELDS_SHOW")
    assert(select(2, hud()) == "Aethalas" and arrow:IsShown(),
        "An eligible Warsong Gulch queue advances missing Rank even when Alterac Valley is listed first with bonus Honor")
    basin.canEnter = true
    update("PVPQUEUE_ANYWHERE_UPDATE_AVAILABLE")
    assert(select(2, hud()) == "Keras Wolfheart", "A confirmed bonus Honor flag breaks the tie between rank-earning options")
    basin.isHoliday = secret
    update("PVPQUEUE_ANYWHERE_UPDATE_AVAILABLE")
    assert(select(2, hud()) == "Aethalas", "Restricted holiday status cannot prove a bonus")
    basin.isHoliday = true
    offers[4] = { battlegroundID = 3, name = "Arathi Basin", canEnter = false, isHoliday = false,
        isRandom = false, isTrainingGround = false }
    update("PVPQUEUE_ANYWHERE_UPDATE_AVAILABLE")
    assert(select(2, hud()) == "Aethalas", "Conflicting rows for the same battleground cannot prove a preference")
    offers[4], x, y = nil, 0.58, 0.368
    update("PLAYER_STOPPED_MOVING")
    assert(hud() == "Review battleground" and select(2, hud()) == "Arathi Basin" and not arrow:IsShown())
    SlashCmdList.WHATNOW("details")
    assert(detailContains("bonus Honor for Arathi Basin") and detailContains("Rank Points toward the Insignia"))
    SlashCmdList.WHATNOW("details")
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check match time", "An active bonus does not establish queue or match length")
    SlashCmdList.WHATNOW("session auto")
    queue = "confirm"
    update("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Review match invite" and not arrow:IsShown())

    queue, rank, x, y = "none", 1, 0.83, 0.36
    offers = { gulch, valley }
    update("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2800)
    assert(select(2, hud()) == "Brogun Stoneshield" and icon.target.item == 274445,
        "At the weekly rank cap, a verified Honor bonus can advance the remaining Honor requirement")
    honor = 5250
    update("CURRENCY_DISPLAY_UPDATE", 1792)
    assert(select(2, hud()) == "Aethalas" and not icon.target, "A reached cap and sufficient Honor retire the match benefit")
    SlashCmdList.WHATNOW("details")
    assert(detailContains("This week's rank cap is 1"))
    SlashCmdList.WHATNOW("details")

    offers, cap = { valley }, 3
    update("UPDATE_FACTION")
    assert(select(2, hud()) == "Aethalas" and icon.target.item == 274445,
        "A reviewed local rank queue check is useful when the only confirmed queue would not help the remaining rank requirement")
    SlashCmdList.WHATNOW("content both")
    assert(select(2, hud()) == "Brogun Stoneshield" and not icon.target)
    SlashCmdList.WHATNOW("content pvp")
    offers, rank, cap = {}, 0, 1

    map, inside, honor = 1459, true, 5250
    update("PVP_MATCH_STATE_CHANGED")
    assert(hud() == "Battleground active" and not icon.target, "Alterac Valley match rewards cannot supply missing Rank Points")
    map = 1460
    update("PVP_MATCH_STATE_CHANGED")
    assert(hud() == "Battleground active" and icon.target.item == 274445)
    inside, map, rank, cap = false, 1453, 2, 3
    update("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2800)
    local cue, destination = hud()
    assert(cue == "Find PvP vendor" and destination == "Champion's Hall" and arrow:IsShown())
    honor = 0
    update("CURRENCY_DISPLAY_UPDATE", 1792)
    assert(hud() == "Find Battlemaster")
    queue, honor = "queued", 5250
    update("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "PvP queue active" and not arrow:IsShown())
    queue, x, y = "none", 0.751, 0.674
    update("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Check trinket price" and not arrow:IsShown())

    local plan, makePlan = nil, app.Planner.plan
    app.Planner.plan = function(...)
        plan = makePlan(...)
        return plan
    end
    visible = true
    update("MERCHANT_SHOW")
    SlashCmdList.WHATNOW("details")
    assert(detailContains("5400 Honor and 15000 copper") and hud() == "Check trinket price")
    assert(detailContains("You need 150 more Honor"))
    SlashCmdList.WHATNOW("gearbudget 18000")
    assert(hud() == "Check trinket price" and not next(plan.reservations), "The live quote can exceed the reviewed Honor target")
    honor = 5400
    update("CURRENCY_DISPLAY_UPDATE", 1792)
    assert(hud() == "Buy PvP trinket" and plan.reservations.pvpHonor == 5400 and plan.reservations.cash == 15000)
    SlashCmdList.WHATNOW("reserve 6000")
    assert(hud() == "Check trinket price" and not next(plan.reservations))
    SlashCmdList.WHATNOW("reserve 0")
    slots = 0
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check trinket price" and not next(plan.reservations) and detailContains("free slot in a general bag"))
    slots, token.numAvailable = 1, 0
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Check trinket price", "No stock withdraws the purchase cue even with free space")
    token.numAvailable, terms = 1, 2
    update("MERCHANT_UPDATE")
    assert(hud() == "Check trinket price" and not next(plan.reservations))
    terms, usesLink, currency = 1, true, 3402
    update("MERCHANT_UPDATE")
    assert(hud() == "Check trinket price" and not next(plan.reservations))
    currency, npc = 1792, 1323
    update("MERCHANT_UPDATE")
    assert(hud() == "Check trinket price" and not next(plan.reservations), "A different merchant cannot confirm this offer")
    npc = 12781
    update("MERCHANT_UPDATE")
    assert(hud() == "Buy PvP trinket", "The exact native currency hyperlink supplies the same cost evidence")
    honor = secret
    update("CURRENCY_DISPLAY_UPDATE", 1792)
    assert(hud() == "Check trinket price" and not next(plan.reservations))
    count = 1
    update("BAG_UPDATE_DELAYED")
    assert(hud() == "Find Battlemaster" and not icon.target and not next(WhatNowCharacter.progress) and writes == 0)

    visible, faction, map, x, y, count, honor = false, "Horde", 1454, 0.58, 0.30, 0, 5400
    update("MERCHANT_CLOSED")
    local hordeCue, hall = hud()
    assert(hordeCue == "Find PvP vendor" and hall == "Hall of Legends" and icon.target.item == 274444 and arrow:IsShown())
    for _, playable in ipairs(app.Pack.classes) do
        class = playable
        update("PLAYER_EQUIPMENT_CHANGED")
        assert(icon.target.item == 274444, "PvP trinkets apply to every supported class")
    end
    equipped = true
    update("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Find Battlemaster" and not icon.target and writes == 0)
    equipped = secret
    update("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Find Battlemaster" and not icon.target, "Restricted ownership cannot establish a missing item")
    print("PASS PvP trinket purpose, faction bearings, exact merchant costs and observed possession")

    local marks, ownedCloak, availableMarks = 4, nil, 11
    local wornID, protectedSet = 990027, false
    local wornStats = { ITEM_MOD_STAMINA_SHORT = 4, ITEM_MOD_AGILITY_SHORT = 3, RESISTANCE0_NAME = 40 }
    local cloakStats = { ITEM_MOD_STAMINA_SHORT = 8, ITEM_MOD_AGILITY_SHORT = 8, ITEM_MOD_INTELLECT_SHORT = 8,
        ITEM_MOD_STRENGTH_SHORT = 8, ITEM_MOD_SPIRIT_SHORT = 8, RESISTANCE0_NAME = 43 }
    local capeStats = { ITEM_MOD_STAMINA_SHORT = 16, RESISTANCE0_NAME = 43, ITEM_MOD_EXTRA_ARMOR_SHORT = 67 }
    local armor = { [272578] = cloakStats, [272698] = cloakStats, [272589] = capeStats, [272699] = capeStats }
    local function itemID(link) return tonumber(tostring(link):match("item:(%d+)")) end
    local getCount = C_Item.GetItemCount
    C_Item.GetItemCount = function(id)
        if id == 20559 then return marks end
        if armor[id] then return id == ownedCloak and 1 or 0 end
        return getCount(id)
    end
    C_Item.GetItemStats = function(link)
        local id = itemID(link)
        if id == wornID then return wornStats end
        return armor[id]
    end
    C_Item.GetItemInfo = function(link)
        if itemID(link) == wornID then
            return "Worn synthetic cloak", link, 3, 57, 55, "Armor", "Cloth", 1, "INVTYPE_CLOAK", 134501,
                10, 4, 1, 1, 9, nil, false
        end
    end
    C_EquipmentSet = {
        CanUseEquipmentSets = function() return true end,
        GetEquipmentSetIDs = function() return protectedSet and {1} or {} end,
        GetItemIDs = function() return { [15] = wornID } end,
    }
    GetInventorySlotInfo = function(slot) if slot == "BackSlot" then return 15 end end
    GetInventoryItemLink = function(unit, slot) if unit == "player" and slot == 15 then return "item:" .. wornID end end
    offers = { gulch, basin }
    rank, cap, honor, equipped = 2, 3, 4500, true
    update("PLAYER_EQUIPMENT_CHANGED")
    local cloakCue, master = hud()
    assert(cloakCue == "Find Battlemaster" and master == "Deze Snowbane" and icon.target and icon.target.item == 272578,
        "After acquiring the Insignia, the Horde's improving cloak should guide the exact queue for its missing marks")
    SlashCmdList.WHATNOW("details")
    assert(detailContains("Premier Sergeant's Cloak") and detailContains("Arathi Basin marks available 4 / 10")
        and detailContains("Agility +5") and detailContains("PvP Rank 2 / 3"))
    SlashCmdList.WHATNOW("details")
    rank = 3
    update("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2800)
    marks = 10
    SlashCmdList.WHATNOW("keep 20559 1")
    assert(select(2, hud()) == "Deze Snowbane", "A protected mark stays unavailable for the cloak")
    SlashCmdList.WHATNOW("keep 20559 0")
    assert(hud() == "Find PvP vendor" and select(2, hud()) == "Hall of Legends")

    x, y, visible, npc = 0.366, 0.659, true, 12793
    terms, token.price = 2, 0
    GetMerchantItemLink = function() return "|Hitem:272578:0|h[Cloak]|h" end
    local actualMarkItem = 20559
    GetMerchantItemCostItem = function(_, term)
        if term == 1 then return 134501, availableMarks, "|Hitem:" .. actualMarkItem .. ":0|h[Mark]|h" end
        return 132281, 4500, "|Hcurrency:1792|h[Honor]|h"
    end
    update("MERCHANT_SHOW")
    SlashCmdList.WHATNOW("gearbudget 0")
    assert(hud() == "Check cloak price" and not next(plan.reservations), "The exact live quote can require another mark")
    availableMarks, actualMarkItem = 10, 20558
    update("MERCHANT_UPDATE")
    assert(hud() == "Check cloak price" and not next(plan.reservations), "An unrelated mark cannot authorize the price")
    actualMarkItem = 20559
    cloakStats.ITEM_MOD_AGILITY_SHORT = 1
    update("MERCHANT_UPDATE")
    assert(hud() == "Check cloak price" and not next(plan.reservations), "The open cloak may cease to improve current stats")
    cloakStats.ITEM_MOD_AGILITY_SHORT = 8
    update("MERCHANT_UPDATE")
    assert(hud() == "Buy PvP cloak" and plan.reservations["bag:20559"] == 10 and plan.reservations.pvpHonor == 4500
        and plan.reservations.cash == 0 and writes == 0)
    ownedCloak = 272578
    update("BAG_UPDATE_DELAYED")
    assert(not icon.target and not next(plan.reservations), "Acquiring the cloak retires the pursuit and its reservations")

    faction, map, x, y, visible, marks, ownedCloak = "Alliance", 1453, 0.52, 0.46, false, 5, nil
    wornStats = { ITEM_MOD_STAMINA_SHORT = 10, RESISTANCE0_NAME = 40 }
    update("MERCHANT_CLOSED")
    assert(hud() == "Find Battlemaster" and select(2, hud()) == "Lady Hoteshem" and icon.target.item == 272699,
        "The Alliance Cape can preserve worn Stamina when the balanced cloak would lose it")
    for _, playable in ipairs(app.Pack.classes) do
        class = playable
        update("PLAYER_EQUIPMENT_CHANGED")
        assert(icon.target.item == 272699, "The observed gain can apply to every supported class")
    end
    wornStats.ITEM_MOD_STAMINA_SHORT = 4
    update("PLAYER_EQUIPMENT_CHANGED")
    SlashCmdList.WHATNOW("details")
    assert(icon.target.item == 272698 and detailContains("Also compare Premier Sergeant's Cape"),
        "A second safe option remains visible in Details")
    protectedSet = true
    update("EQUIPMENT_SETS_CHANGED")
    assert(not icon.target and writes == 0, "A protected worn set must not trigger an automatic cloak pursuit")
    print("PASS PvP cloak stat review, faction items, mark queues, actual purchase and acquired retirement")

    local darkspear = { battlegroundID = 1157, name = "Darkspear Islands", canEnter = true, isHoliday = false,
        isRandom = false, isTrainingGround = false }
    local necklace, otherNecklace, mark = 274969, 274968, 274895
    local darkMarks, ownedNecklace, wornNeck = 4, nil, 990028
    local neckStats = { ITEM_MOD_STAMINA_SHORT = 10, ITEM_MOD_SPIRIT_SHORT = 4 }
    local offeredStats = { ITEM_MOD_STAMINA_SHORT = 16, ITEM_MOD_SPIRIT_SHORT = 7 }
    local counts, stats, info = C_Item.GetItemCount, C_Item.GetItemStats, C_Item.GetItemInfo
    C_Item.GetItemCount = function(id)
        if id == mark then return darkMarks end
        if id == necklace or id == otherNecklace then return id == ownedNecklace and 1 or 0 end
        return counts(id)
    end
    C_Item.GetItemStats = function(link)
        local id = itemID(link)
        if id == wornNeck then return neckStats end
        if id == necklace or id == otherNecklace then return offeredStats end
        return stats(link)
    end
    C_Item.GetItemInfo = function(link)
        if wornNeck and itemID(link) == wornNeck then
            return "Synthetic pendant", link, 3, 56, 55, "Armor", "Miscellaneous", 1, "INVTYPE_NECK", 134501,
                10, 4, 0, 1, 9, nil, false
        end
        return info(link)
    end
    local equipmentSlots = { BackSlot = 15, NeckSlot = 2 }
    GetInventorySlotInfo = function(slot) return equipmentSlots[slot] end
    GetInventoryItemLink = function(unit, slot)
        if unit == "player" and slot == 2 then return wornNeck and "item:" .. wornNeck end
        if unit == "player" and slot == 15 then return "item:" .. wornID end
    end
    ItemLocation = { CreateFromEquipmentSlot = function(_, index) return { index = index } end }
    C_Item.DoesItemExist = function(location) return location.index == 2 and wornNeck ~= nil end
    C_EquipmentSet.GetItemIDs = function() return { [15] = wornID, [2] = wornNeck } end
    C_GameRules.GetActiveGameMode = function() return 123 end

    map, x, y, rank, cap, honor, protectedSet = 1453, 0.50, 0.56, 3, 4, 7500, false
    ownedCloak, offers = 272698, { gulch, basin, darkspear }
    update("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Find Battlemaster" and select(2, hud()) == "James Battlewing"
        and icon.target and icon.target.item == necklace and arrow:IsShown(),
        "A useful Rank 4 necklace with missing marks should navigate to the matching Darkspear Islands Battlemaster")
    SlashCmdList.WHATNOW("details")
    assert(detailContains("Darkspear Islands marks available 4 / 10") and detailContains("PvP Rank 3 / 4")
        and detailContains("Stamina +6") and detailContains("Spirit +3"))
    SlashCmdList.WHATNOW("details")
    ownedCloak = nil
    update("BAG_UPDATE_DELAYED")
    assert(icon.target.item == 272698 and select(2, hud()) == "Lady Hoteshem",
        "The earlier justified cloak still comes first")
    ownedCloak = 272698
    for _, stop in ipairs({
        {1455, "Alliance", 272698, necklace, "Sean Guardoff"},
        {1457, "Alliance", 272698, necklace, "Pherry Leftee"},
        {1454, "Horde", 272578, otherNecklace, "Gruga Bloodblade"},
        {1456, "Horde", 272578, otherNecklace, "Borook Gallfist"},
        {1458, "Horde", 272578, otherNecklace, "Rugbul Boomfirst"},
    }) do
        map, faction, ownedCloak = stop[1], stop[2], stop[3]
        update("ZONE_CHANGED_NEW_AREA")
        assert(hud() == "Find Battlemaster" and select(2, hud()) == stop[5]
            and icon.target.item == stop[4] and arrow:IsShown())
    end
    map, faction, ownedCloak = 1453, "Horde", 272578
    update("ZONE_CHANGED_NEW_AREA")
    assert(not arrow:IsShown(), "A reviewed Alliance stand does not guide a Horde character")
    map, faction, ownedCloak, x, y = 1455, "Alliance", 272698, 0.703, 0.888
    update("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Review battleground" and select(2, hud()) == "Darkspear Islands")
    for _, playable in ipairs(app.Pack.classes) do
        class = playable
        update("PLAYER_EQUIPMENT_CHANGED")
        assert(icon.target.item == necklace and not detailsShown())
    end
    SlashCmdList.WHATNOW("session 30")
    update("BATTLEFIELDS_SHOW", false, 1157)
    assert(hud() == "Check match time")
    local samples = {}
    for _, seconds in ipairs({820, 1140, 1500}) do
        samples[#samples + 1] = { map = 2524, mode = 123, faction = "Alliance", build = 71346,
            seconds = seconds, observedAt = GetServerTime() - 60 }
    end
    WhatNowCharacter.battlegroundSamples = samples
    update("BATTLEFIELDS_SHOW", false, 2)
    assert(hud() == "Check match time", "An unrelated open queue cannot use the Darkspear match estimate")
    update("BATTLEFIELDS_SHOW", false, 1157)
    assert(hud() == "Review battleground" and select(2, hud()) == "Darkspear Islands")
    queue = "confirm"
    update("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Review match invite" and not arrow:IsShown())
    queue, map, inside = "active", 2524, true
    update("PLAYER_JOINED_PVP_MATCH")
    assert(hud() == "Battleground active" and icon.target.item == necklace)
    queue, map, inside, rank, darkMarks = "none", 1453, false, 4, 10
    SlashCmdList.WHATNOW("session auto")
    SlashCmdList.WHATNOW("keep 274895 1")
    assert(select(2, hud()) == "James Battlewing", "Reserved marks remain unavailable for the necklace")
    SlashCmdList.WHATNOW("keep 274895 0")
    assert(hud() == "Find PvP vendor" and select(2, hud()) == "Champion's Hall")

    x, y, visible, npc, token.price = 0.751, 0.674, true, 12781, 100
    local quoteMark, quoteMarks = 20559, 10
    local listedNecklace = necklace
    GetMerchantItemLink = function() return "|Hitem:" .. listedNecklace .. ":0|h[Necklace]|h" end
    GetMerchantItemCostItem = function(_, term)
        if term == 1 then return 134501, quoteMarks, "|Hitem:" .. quoteMark .. ":0|h[Mark]|h" end
        return 132281, 7500, "|Hcurrency:1792|h[Honor]|h"
    end
    SlashCmdList.WHATNOW("gearbudget 100")
    update("MERCHANT_SHOW")
    assert(hud() == "Check necklace price" and not next(plan.reservations), "A different mark cannot fund this item")
    quoteMark, quoteMarks = mark, 11
    update("MERCHANT_UPDATE")
    assert(hud() == "Check necklace price" and not next(plan.reservations), "The current offer governs the mark requirement")
    quoteMarks, offeredStats.ITEM_MOD_STAMINA_SHORT = 10, 8
    update("MERCHANT_UPDATE")
    assert(hud() == "Check necklace price" and not next(plan.reservations), "The exact current item must still improve the slot")
    offeredStats.ITEM_MOD_STAMINA_SHORT = 16
    update("MERCHANT_UPDATE")
    assert(hud() == "Buy PvP necklace" and plan.reservations["bag:274895"] == 10
        and plan.reservations.pvpHonor == 7500 and plan.reservations.cash == 100 and writes == 0)
    protectedSet = true
    update("EQUIPMENT_SETS_CHANGED")
    assert(not icon.target and not next(plan.reservations), "A saved worn necklace must keep its protection")
    protectedSet, wornNeck = false, nil
    update("PLAYER_EQUIPMENT_CHANGED")
    assert(hud() == "Buy PvP necklace", "A verifiably empty neck slot can benefit")
    ownedNecklace = necklace
    update("BAG_UPDATE_DELAYED")
    assert(not icon.target and not next(plan.reservations) and writes == 0)

    faction, map, x, y, npc, ownedCloak = "Horde", 1454, 0.366, 0.659, 12793, 272578
    update("MERCHANT_SHOW")
    assert(hud() == "Check necklace price" and icon.target.item == otherNecklace and not next(plan.reservations))
    listedNecklace = otherNecklace
    update("MERCHANT_UPDATE")
    assert(hud() == "Buy PvP necklace" and icon.target.item == otherNecklace and plan.reservations["bag:274895"] == 10)
    ownedNecklace, visible = otherNecklace, false
    update("MERCHANT_CLOSED")
    WhatNowCharacter.flight.totalSpent = 21
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.flight.totalSpent == 21 and WhatNowCharacter.battlegroundSamples == samples)
    end
    boot()
    assert(WhatNowCharacter.flight.totalSpent == 21 and WhatNowCharacter.battlegroundSamples == samples
        and not namedFrame("WhatNowObjectiveIcon").target)
    print("PASS PvP necklaces, six Darkspear approaches, scoped play time, current vendor terms and rollback")

    WhatNowCharacter, quests, cash, class = saved, oldQuests, oldCash, oldClass
    for _, name in ipairs(globals) do _G[name] = old[name] end
end

do
    local saved, oldQuests, oldLog, oldMap = WhatNowCharacter, quests, C_QuestLog, C_Map
    local oldPvP, oldQueue, oldSlots, oldCount = C_PvP, GetBattlefieldStatus, GetMaxBattlefieldID, GetNumBattlegroundTypes
    local oldTime, oldEnum, oldConstants, oldGroup = GetServerTime, Enum, Constants, GetNumGroupMembers
    local oldGossip, oldFrame, oldDetail, oldAccept = C_GossipInfo, GossipFrame, QuestFrameDetailPanel, QuestFrameAcceptButton
    local oldID, oldTitle, oldAuto = GetQuestID, GetTitleText, QuestGetAutoAccept
    local oldInstance, oldRules, oldFaction, oldFacing = IsInInstance, C_GameRules, UnitFactionGroup, GetPlayerFacing
    local oldGUID, oldDate = UnitGUID, C_DateAndTime
    local journey = { id = 96913, title = "Field of Honor: Week 2", ready = false }
    local nextWeek = { id = 96914, title = "Field of Honor: Week 3", ready = false }
    local incidentalPvP = { id = 99002, title = "Synthetic unlocated PvP quest", ready = false }
    local duels = { id = 96912, title = "Field of Honor: Week 1", ready = false }
    local basinQuest = { id = 96915, title = "Field of Honor: Week 4", ready = false }
    local open, map, x, zone = "none", 1446, 0.4, "Tanaris"
    local y, npc, faction, noOffer, otherStagesDone, staleMatchPoint = 0.5, nil, "Alliance", false, false, false
    local week, duelHistory = 1799000000, false
    local serverNow, stages, conflicting = 1800000000, {}, false
    local eligible, inside, queue, matchActive = true, false, "none", true
    local indoorPositionReads = 0
    local warsongObjective = "Complete 3 Warsong Gulch Battlegrounds"
    local marker, complete, gameReward, objective = false, false, false, "0/3 " .. warsongObjective
    local fulfilled, required = 0, 3
    local writes = 0
    local row = { name = "Warsong Gulch", battlegroundID = 2, isRandom = false, isTrainingGround = false }
    local other = { name = "Arathi Basin", battlegroundID = 3, isRandom = false, isTrainingGround = false, canEnter = true }
    Enum = setmetatable({ QuestFrequency = { Default = 0, Daily = 1, Weekly = 2 }, QuestTag = { PvP = 41 } }, { __index = oldEnum })
    Constants = { QuestLogConsts = { MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 25 } }
    GetServerTime = function() return serverNow end
    C_DateAndTime = setmetatable({ GetWeeklyResetStartTime = function() return week end }, { __index = oldDate })
    GetNumGroupMembers = function() return 0 end
    IsInInstance = function() return inside, inside and "pvp" or "none" end
    C_GameRules = setmetatable({ IsHardcoreActive = function() return false end, GetActiveGameMode = function() return 123 end },
        { __index = oldRules })
    UnitFactionGroup = function() return faction end
    UnitGUID = function(unit)
        if unit == "npc" and npc then return "Creature-0-1-2-3-" .. npc .. "-4" end
        if oldGUID then return oldGUID(unit) end
    end
    GetPlayerFacing = function() return 0 end
    C_Map = setmetatable({ GetBestMapForUnit = function() return map end,
        GetMapInfo = function() return { name = zone } end,
        GetMapWorldSize = function() return 1000, 1000 end,
        GetPlayerMapPosition = function()
            if inside then indoorPositionReads = indoorPositionReads + 1 end
            return { GetXY = function() return x, y end }
        end,
    }, { __index = oldMap })
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local info = oldLog.GetInfo(index)
            info.frequency = 0
            return info
        end,
        GetQuestTagInfo = function(id) if id == incidentalPvP.id then return { tagID = Enum.QuestTag.PvP } end end,
        IsComplete = function() return complete end,
        GetQuestObjectives = function(id)
            if (id == journey.id or id == duels.id) and objective then
                return {{ text = objective, finished = complete, numFulfilled = fulfilled, numRequired = required }}
            end
            if id == basinQuest.id then
                return {{ text = "Complete Arathi Basin matches: 2/3", finished = false, numFulfilled = 2, numRequired = 3 }}
            end
            if id == nextWeek.id then
                return {{ text = "0/25 Defeat enemy players in Warsong Gulch", finished = false, numFulfilled = 0, numRequired = 25 }}
            end
        end,
        IsAccountQuest = function() return false end,
        IsQuestDisabledForSession = function() return false end,
        IsQuestTask = function() return false end,
        IsRepeatableQuest = function() return false end,
        IsQuestFlaggedCompleted = function(id)
            if stages[id] ~= nil then return stages[id] end
            if id == journey.id then return gameReward end
            if id == nextWeek.id or id == 96915 then return otherStagesDone end
            if id == duels.id then return duelHistory end
        end,
        GetTitleForQuestID = function(id) if id == journey.id then return journey.title end end,
        GetNextWaypoint = function(id)
            if id == journey.id and journey.ready then
                local objectiveMap = journey.id == 96917 and 2524 or 1460
                return staleMatchPoint and objectiveMap or 1446, 0.4, 0.5
            end
        end,
        GetQuestsOnMap = function()
            if marker then return {{ questID = journey.id, mapID = 1446, x = 0.5, y = 0.5, inProgress = false,
                isQuestStart = true, isDaily = true, isCombatAllyQuest = false, isMeta = false, isMapIndicatorQuest = false }} end
        end,
    }, { __index = oldLog })
    C_PvP = { IsBattleground = function() return inside end, IsMatchActive = function() return matchActive end,
        GetBattlegroundInfo = function(index)
            row.canEnter = eligible
            if index == 3 then return { name = row.name, battlegroundID = row.battlegroundID, canEnter = false,
                isRandom = false, isTrainingGround = false } end
            return index == 2 and row or other
        end,
        JoinBattleground = function() writes = writes + 1 end,
    }
    GetBattlefieldStatus = function() return queue, row.name end
    GetMaxBattlefieldID, GetNumBattlegroundTypes = function() return 1 end, function() return conflicting and 3 or 2 end
    GossipFrame = { IsVisible = function() return open == "gossip" end }
    local chosenOffer
    C_GossipInfo = { GetAvailableQuests = function()
        if noOffer then return {} end
        local offered = chosenOffer or (gameReward and nextWeek or journey)
        return {{ questID = offered.id, title = offered.title, frequency = 0, isIgnored = false, isTrivial = false,
            isLegendary = false, isMeta = false }}
    end }
    QuestFrameDetailPanel = { IsVisible = function() return open == "detail" end }
    QuestFrameAcceptButton = { IsVisible = function() return true end, IsEnabled = function() return true end,
        Click = function() writes = writes + 1 end }
    local detailID, paneChanged = journey.id, false
    GetQuestID = function() return detailID end
    GetTitleText = function()
        if paneChanged then detailID = nextWeek.id end
        return chosenOffer and chosenOffer.title or journey.title
    end
    QuestGetAutoAccept = function() return false end

    WhatNowCharacter, quests = nil, {journey}
    local event = boot()
    SlashCmdList.WHATNOW("content pve")
    local pveLabel = hud()
    assert(pveLabel == "No verified task", "Exact Field of Honor stages must stay out of PvE without a native PvP tag: " .. pveLabel)
    quests, marker = {}, true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "No verified task")
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() == "Check PvP giver" and namedFrame("WhatNowDirectionArrow"):IsShown(), "Use the current nearby PvP starter")
    marker, open = false, "gossip"
    event("GOSSIP_SHOW")
    assert(hud() == "Review PvP quest")
    open, paneChanged = "detail", true
    event("QUEST_DETAIL")
    assert(hud() == "Review battleground", "A changed quest pane cannot supply the old offer")
    paneChanged, detailID = false, journey.id
    event("QUEST_DETAIL")
    assert(hud() == "Accept PvP quest" and not detailsShown() and writes == 0)
    SlashCmdList.WHATNOW("pin")
    quests, open = {journey}, "none"
    event("QUEST_ACCEPTED", journey.id)
    local key = assert(WhatNowCharacter.accepted[journey.id].key)
    assert(not WhatNowCharacter.accepted[journey.id].calendar, "The week in a quest title does not establish a reset")
    local label, destination = hud()
    assert(label == "Review battleground" and destination == row.name and WhatNowCharacter.pinned == key)
    local badge = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(badge.art.texture == 236396, "The accepted Warsong Gulch objective should use its battleground icon")
    local card = assert(namedFrame("WhatNowPvPObjective"))
    assert(not card:IsShown() and not detailsShown())
    do
        local previousTooltip, tooltip = GameTooltip, frame("Tooltip")
        function tooltip:SetOwner(owner) self.owner = owner end
        function tooltip:GetOwner() return self.owner end
        function tooltip:ClearLines() self.text, self.line = nil, nil end
        function tooltip:AddLine(text) self.line = text end
        GameTooltip = tooltip
        badge.scripts.OnEnter(badge)
        assert(tooltip:IsShown() and tooltip.text == row.name and tooltip.line == warsongObjective .. "\n0/3"
            and not card:IsShown(), "Hover shows the observed objective and count without opening Details")
        objective, fulfilled = "1/3 " .. warsongObjective, 1
        event("QUEST_LOG_UPDATE")
        assert(tooltip.line == warsongObjective .. "\n1/3")
        badge.scripts.OnLeave(badge)
        assert(not tooltip:IsShown())
        GameTooltip = previousTooltip
        objective, fulfilled = "0/3 " .. warsongObjective, 0
        event("QUEST_LOG_UPDATE")
    end
    SlashCmdList.WHATNOW("details")
    local function detailsContain(phrase)
        for _, control in ipairs(frames) do
            if control.text and control.text:find(phrase, 1, true) then return true end
        end
    end
    assert(card:IsShown() and card.art.texture == 131883 and card.title:GetText() == row.name
        and card.badge.art.texture == 236396 and card.objective:GetText() == warsongObjective
        and card.progress:GetText() == "0/3" and detailsContain("Honor and Rank Points"))
    local summary, extra = namedFrame("WhatNowDetailsSummary"), namedFrame("WhatNowDetailsExtra")
    assert(summary.text:find("Current|r\nReview battleground", 1, true) and summary.text:find("Why|r\n", 1, true)
        and not summary.text:find("Evidence", 1, true) and not extra:IsShown())
    assert(summary.text:find("Field of Honor: Week 3", 1, true) and summary.text:find("Defeat 25 enemy players", 1, true)
        and summary.text:find("500 Rank Points", 1, true) and summary.text:find("Check the offer with Wizzik.", 1, true)
        and not WhatNowCharacter.accepted[nextWeek.id], "Preview the reviewed successor before the native offer")
    SlashCmdList.WHATNOW("detailmore")
    assert(extra:IsShown() and extra.text:find("Evidence", 1, true) and card:IsShown())
    SlashCmdList.WHATNOW("detailmore")
    assert(not extra:IsShown() and hud() == "Review battleground")
    assert(card.segments[1]:IsShown() and card.segments[3]:IsShown() and not card.segments[4]:IsShown()
        and card.segments[1].color[1] == card.segments[3].color[1] and not card.fill:IsShown())
    objective, fulfilled = warsongObjective .. ": 1/3", 1
    event("QUEST_LOG_UPDATE")
    assert(card.progress:GetText() == "1/3" and card.objective:GetText() == warsongObjective
        and card.segments[1].color[1] > card.segments[2].color[1] and not WhatNowCharacter.progress[key])
    fulfilled = secret
    event("QUEST_LOG_UPDATE")
    assert(card.progress:GetText() == "Progress unavailable" and not card.segments[1]:IsShown())
    fulfilled = 2
    event("QUEST_LOG_UPDATE")
    assert(card.progress:GetText() == "Progress unavailable" and not card.fill:IsShown(),
        "Conflicting objective text and native counters must not produce a progress meter")
    fulfilled = 1
    SlashCmdList.WHATNOW("settings")
    event("QUEST_LOG_UPDATE")
    assert(not card:IsShown(), "Settings should hide the objective card")
    SlashCmdList.WHATNOW("details")
    assert(card:IsShown() and card.progress:GetText() == "1/3")
    SlashCmdList.WHATNOW("details")
    assert(not card:IsShown())

    local plan, makePlan = nil, app.Planner.plan
    app.Planner.plan = function(...) plan = makePlan(...) return plan end
    map, x, y, zone = 1457, 0.588, 0.368, "Darnassus"
    SlashCmdList.WHATNOW("session 30")
    assert(not plan.current or plan.current.quest ~= journey.id)
    local function run(seconds, matchMap)
        return { map = matchMap or 1460, build = 71346, faction = "Alliance", mode = 123,
            observedAt = GetServerTime() - 10, seconds = seconds }
    end
    local runs = {run(1080), run(1200), run(1440)}
    WhatNowCharacter.battlegroundSamples = runs
    event("BATTLEFIELDS_SHOW", false, 2)
    assert(hud() == "Review battleground" and plan.current.quest == journey.id and plan.current.matchBudget == 1560
        and (not plan.next or plan.next.battleground ~= 2) and WhatNowCharacter.pinned == key,
        "Use measured time on the exact accepted Field of Honor step when the matching open local queue fits")
    SlashCmdList.WHATNOW("details")
    assert(card:IsShown() and card.objective:GetText() == warsongObjective and detailsContain("This estimate covers one match"))
    SlashCmdList.WHATNOW("details")
    event("BATTLEFIELDS_SHOW", false, 3)
    assert(not plan.current or plan.current.quest ~= journey.id)
    event("BATTLEFIELDS_SHOW", false, 2)
    assert(plan.current.quest == journey.id)
    conflicting = true
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(not plan.current or not (plan.current.quest == journey.id and plan.current.matchBudget))
    conflicting = false
    SlashCmdList.WHATNOW("session 15")
    assert(hud() == "Check match time" and plan.status.reason:find("Your remaining window is too short", 1, true))
    SlashCmdList.WHATNOW("details")
    assert(card:IsShown() and card.objective:GetText() == warsongObjective and card.progress:GetText() == "1/3")
    runs[4], runs[5], runs[6] = run(480, 1461), run(540, 1461), run(600, 1461)
    quests = {journey, basinQuest}
    event("BATTLEFIELDS_SHOW", false, 3)
    assert(plan.current and plan.current.quest == basinQuest.id and plan.current.matchBudget == 720
        and WhatNowCharacter.pinned == key, "A different measured weekly can fit even while the pinned quest stays pending")
    assert(card.title:GetText() == other.name and card.progress:GetText() == "2/3"
        and card.art.texture == 131820 and badge.art.texture == 236712)
    SlashCmdList.WHATNOW("details")
    quests, runs[4], runs[5], runs[6] = {journey}, nil, nil, nil
    event("BATTLEFIELDS_SHOW", false, 2)
    SlashCmdList.WHATNOW("session 30")
    runs[3].observedAt = GetServerTime() - 7 * 86400 + 1
    serverNow = serverNow + 1
    event("QUEST_LOG_UPDATE")
    assert(not plan.current or plan.current.quest ~= journey.id)
    assert(#WhatNowCharacter.battlegroundSamples == 3 and not WhatNowCharacter.progress[key] and writes == 0)
    WhatNowCharacter.battlegroundSamples = nil
    event("BATTLEFIELDS_CLOSED")
    SlashCmdList.WHATNOW("session auto")

    map, x, zone = 1457, 0.82, "Darnassus"
    eligible = false
    event("ZONE_CHANGED_NEW_AREA")
    label, destination = hud()
    assert(label == "Find Battlemaster" and destination == "Aethalas" and WhatNowCharacter.pinned == key,
        "A current Warsong quest needs the matching local Battlemaster")
    map, x, y, zone, eligible = 1446, 0.4, 0.5, "Tanaris", true
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check match time" and WhatNowCharacter.pinned == key)
    inside, map, zone = true, 1461, "Arathi Basin"
    event("PLAYER_JOINED_PVP_MATCH")
    assert(hud() == "Battleground active" and not WhatNowCharacter.progress[key])
    map, zone = 1460, "Warsong Gulch"
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Continue PvP objective" and not WhatNowCharacter.progress[key] and indoorPositionReads == 0,
        "An active native battleground map must match the quest while outdoor position remains suppressed")
    matchActive = false
    event("PVP_MATCH_STATE_CHANGED")
    assert(hud() == "Battleground active" and not WhatNowCharacter.progress[key])
    inside, map, zone, queue = false, 1446, "Tanaris", "confirm"
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Review match invite")
    queue, eligible = "none", false
    SlashCmdList.WHATNOW("session auto")
    label, destination = hud()
    assert(label == "Check PvP queue" and destination == row.name and not namedFrame("WhatNowDirectionArrow"):IsShown()
        and badge.art.texture == 236396, "Name the battleground in Tanaris without an eligible queue or a verified route")
    eligible, objective = true, nil
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check PvP objective", "An unreadable objective cannot authorize a queue")
    complete, journey.ready, objective, fulfilled = true, false, "3/3 " .. warsongObjective, 3
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Return to Wizzik" and not WhatNowCharacter.progress[key])
    journey.ready, x = true, 0.50
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Go to destination" and namedFrame("WhatNowDirectionArrow"):IsShown())
    x = 0.4
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Turn in quest")
    SlashCmdList.WHATNOW("details")
    assert(card:IsShown() and card.progress:GetText() == "3/3"
        and card.segments[1].color[1] == card.segments[3].color[1])
    assert(not WhatNowCharacter.progress[key])
    quests, gameReward = {}, true
    event("QUEST_TURNED_IN", journey.id)
    assert(WhatNowCharacter.progress[key].client and not WhatNowCharacter.progress["quest:96914:1"])
    assert(not card:IsShown(), "The quest receipt should retire this objective card")
    SlashCmdList.WHATNOW("details")

    do
        local arrow = assert(namedFrame("WhatNowDirectionArrow"))
        local oldPin = WhatNowCharacter.pinned
        SlashCmdList.WHATNOW("session auto")
        quests, gameReward, complete, x, y = {incidentalPvP}, false, false, 0.45, 0.272
        event("QUEST_LOG_UPDATE")
        local incidentalKey = assert(WhatNowCharacter.accepted[incidentalPvP.id].key)
        WhatNowCharacter.current = incidentalKey
        local function checkSuccessor()
            local followLabel, followDestination = hud()
            assert(followLabel == "Find Wizzik" and followDestination == "Wizzik Dustfizz" and arrow:IsShown(),
                "A verified Week 2 receipt should lead to the Week 3 offer check ahead of incidental journal work")
            assert(not detailsShown() and not WhatNowCharacter.accepted[nextWeek.id])
        end
        event("QUEST_LOG_UPDATE")
        checkSuccessor()
        SlashCmdList.WHATNOW("details")
        assert(summary.text:find("Defeat 25 enemy players in Warsong Gulch", 1, true)
            and summary.text:find("300 Honor", 1, true) and summary.text:find("500 Rank Points", 1, true)
            and summary.text:find("check whether Wizzik offers it", 1, true),
            "The pre-offer check explains the exact expected stage and its rewards")
        SlashCmdList.WHATNOW("details")

        faction = "Horde"
        event("QUEST_LOG_UPDATE")
        checkSuccessor()
        faction = "Alliance"
        WhatNowCharacter.pinned = incidentalKey
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check quest log" and not arrow:IsShown(), "An explicit quest pin wins")
        WhatNowCharacter.pinned = oldPin
        queue = "confirm"
        event("UPDATE_BATTLEFIELD_STATUS", 1)
        assert(hud() == "Review match invite" and not arrow:IsShown())
        queue, x = "none", 0.1
        event("UPDATE_BATTLEFIELD_STATUS", 1)
        SlashCmdList.WHATNOW("session 30")
        assert(hud() ~= "Find Wizzik" and not arrow:IsShown(), "A forecast cannot extend a timed travel window")
        x = 0.45
        event("PLAYER_STOPPED_MOVING")
        checkSuccessor()

        Constants.QuestLogConsts.MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 1
        event("QUEST_LOG_UPDATE")
        assert(hud() ~= "Find Wizzik", "A full quest log withholds the proactive visit")
        Constants.QuestLogConsts.MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 25
        x = 0.519
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check next quest" and not arrow:IsShown() and not WhatNowCharacter.accepted[nextWeek.id])
        open, npc, noOffer = "gossip", 267525, true
        event("GOSSIP_SHOW")
        open = "none"
        event("GOSSIP_CLOSED")
        assert(hud() ~= "Find Wizzik" and not WhatNowCharacter.accepted[nextWeek.id],
            "A readable empty offer retires this check without creating a quest")
        open, noOffer, chosenOffer, detailID = "detail", false, nextWeek, nextWeek.id
        event("QUEST_DETAIL")
        assert(hud() == "Accept PvP quest" and not arrow:IsShown() and not WhatNowCharacter.accepted[nextWeek.id])
        SlashCmdList.WHATNOW("details")
        assert(summary.text:find("Defeat 25 enemy players in Warsong Gulch", 1, true)
            and summary.text:find("500 Rank Points", 1, true) and writes == 0,
            "The live offer shows the known objective and reward before the player accepts")
        SlashCmdList.WHATNOW("details")
        quests, open, gameReward, chosenOffer = {}, "none", true, nil
        event("QUEST_FINISHED")
        print("PASS Field of Honor continuity from receipt to named giver check and verified offer")
    end

    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.progress[key].client and WhatNowCharacter.prefs.content == "pvp")
    end
    event = boot()
    open = "gossip"
    event("GOSSIP_SHOW")
    assert(hud() == "Review PvP quest" and WhatNowCharacter.progress[key].client and writes == 0 and not detailsShown())
    complete, open = false, "none"
    SlashCmdList.WHATNOW("session auto")
    for _, exchange in ipairs({
        { side = "Alliance", id = 8398, title = "Claiming Arathi Basin" },
        { side = "Horde", id = 8443, title = "Conquering Arathi Basin" },
    }) do
        faction = exchange.side
        local mark = { id = exchange.id, title = exchange.title, ready = false }
        quests = { mark, incidentalPvP, nextWeek }
        event("QUEST_ACCEPTED", nextWeek.id)
        WhatNowCharacter.current = WhatNowCharacter.accepted[incidentalPvP.id].key
        event("QUEST_LOG_UPDATE")
        local stageLabel, stageDestination = hud()
        assert(stageLabel == "Review battleground" and stageDestination == "Warsong Gulch", "Keep Week 3 above incidental PvP")
        SlashCmdList.WHATNOW("details")
        local currentCard = assert(namedFrame("WhatNowPvPObjective"))
        assert(currentCard.progress:GetText() == "0/25" and not WhatNowCharacter.progress[WhatNowCharacter.accepted[nextWeek.id].key])
        SlashCmdList.WHATNOW("details")
        quests = {mark}
        event("QUEST_LOG_UPDATE")
        SlashCmdList.WHATNOW("goal quests")
        assert(hud() == "Review PvP marks", "An explicit Quest focus can still inspect this faction's mark exchange")
        SlashCmdList.WHATNOW("goal auto")
    end
    faction = "Alliance"
    print("PASS reviewed Field of Honor preview, accepted Week 3 progression and both Arathi mark exchanges")
    print("PASS Field of Honor battleground art, hover, native progress, unknowns, stage changes and separate receipt")
    print("PASS current Field of Honor offers, objectives, match scope, time window and quest receipt")

    WhatNowCharacter, quests, open, x, y = nil, {}, "none", 0.40, 0.272
    complete, marker, journey.ready, otherStagesDone = false, false, false, true
    event = boot()
    SlashCmdList.WHATNOW("content pvp")
    local arrow = assert(namedFrame("WhatNowDirectionArrow"))
    label, destination = hud()
    assert(label == "Find Wizzik" and destination == "Wizzik Dustfizz" and arrow:IsShown(),
        "A covered uncompleted journey can lead to its verified quest giver before the game supplies a map marker")
    SlashCmdList.WHATNOW("details")
    assert(detailsContain("Gadgetzan") and detailsContain("Honor and Rank Points"))
    SlashCmdList.WHATNOW("details")
    SlashCmdList.WHATNOW("content pve")
    assert(hud() == "No verified task" and not arrow:IsShown())
    faction = "Horde"
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() == "Find Wizzik" and arrow:IsShown(), "The Gadgetzan giver is neutral")
    duelHistory = secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Review battleground", "A restricted completion value cannot establish an unfinished reviewed stage")
    duelHistory = false
    SlashCmdList.WHATNOW("goal unlocks")
    assert(hud() == "No suitable task" and not arrow:IsShown())
    SlashCmdList.WHATNOW("goal auto")
    x = 0.10
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check match time" and not arrow:IsShown(), "A finite window only qualifies nearby offer checks")
    x = 0.519
    event("PLAYER_STOPPED_MOVING")
    assert(hud() == "Check PvP quests" and not arrow:IsShown() and not next(WhatNowCharacter.progress))

    open, noOffer, npc = "gossip", true, 8131
    event("GOSSIP_SHOW")
    open = "none"
    event("GOSSIP_CLOSED")
    assert(hud() == "Check PvP quests", "An unrelated empty gossip menu cannot retire the giver check")
    open, npc = "gossip", 267525
    event("GOSSIP_SHOW")
    open = "none"
    event("GOSSIP_CLOSED")
    assert(hud() == "Check match time", "The same visit should not repeat an observed empty offer check")
    week = week + 604800
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check PvP quests", "The native week changing allows a new visit to be useful")
    open = "gossip"
    event("GOSSIP_SHOW")
    open = "none"
    event("GOSSIP_CLOSED")
    map = 1413
    event("ZONE_CHANGED_NEW_AREA")
    map = 1446
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check PvP quests", "A fresh visit can check for catch-up offers")

    open, noOffer, chosenOffer, detailID = "gossip", false, duels, duels.id
    event("GOSSIP_SHOW")
    assert(hud() == "Review PvP quest")
    open = "detail"
    event("QUEST_DETAIL")
    assert(hud() == "Accept PvP quest" and writes == 0)
    quests, open, objective, fulfilled, required = {duels}, "none", "Win 10 duels (1/10)", 1, 10
    event("QUEST_ACCEPTED", duels.id)
    assert(hud() == "Check PvP time", "The known objective does not establish duel duration")
    SlashCmdList.WHATNOW("session auto")
    assert(hud() == "Win duels" and not arrow:IsShown())
    SlashCmdList.WHATNOW("details")
    card = assert(namedFrame("WhatNowPvPObjective"))
    assert(card.title:GetText() == "Duels" and card.objective:GetText() == "Win 10 duels"
        and card.badge.art.texture == 136243 and not card.art:IsShown() and card.progress:GetText() == "1/10")
    assert(card.fill:IsShown() and card.segments[1]:IsShown() and not card.segments[2]:IsShown()
        and math.abs(card.fill.width / card.segments[1].width - 0.1) < 0.0001)
    SlashCmdList.WHATNOW("details")
    local duelKey = WhatNowCharacter.accepted[duels.id].key
    complete, duels.ready, x = true, true, 0.40
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Return to Wizzik" and select(2, hud()) == "Wizzik Dustfizz" and arrow:IsShown())
    inside, map, zone = true, 1460, "Warsong Gulch"
    event("PLAYER_JOINED_PVP_MATCH")
    assert(hud() == "Battleground active" and not arrow:IsShown(), "Current match guidance precedes a ready hand-in")
    inside, map, zone = false, 1446, "Tanaris"
    queue = "confirm"
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Review match invite" and not arrow:IsShown())
    queue, x = "none", 0.519
    event("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Turn in quest" and not WhatNowCharacter.progress[duelKey])
    quests = {}
    event("QUEST_TURNED_IN", duels.id)
    assert(WhatNowCharacter.progress[duelKey].client and hud() == "Review battleground",
        "The distinct reward receipt retires an unfinished-looking native completion flag")

    quests, journey.ready, gameReward, staleMatchPoint, x = {journey}, true, false, true, 0.40
    event("QUEST_ACCEPTED", journey.id)
    assert(hud() == "Return to Wizzik" and arrow:IsShown(), "A matching objective map can linger after a stage becomes ready")
    staleMatchPoint = false
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Go to destination" and arrow:IsShown() and writes == 0, "Keep a usable native hand-in waypoint")
    print("PASS Field of Honor giver check, current duel objective, reviewed return and native receipt")

    journey.id, journey.title, journey.ready = 96917, "Field of Honor: Week 6", false
    row.battlegroundID, row.name = 1157, "Darkspear Islands"
    complete, matchActive, eligible, objective = false, true, false, "Darkspear Islands matches 1/3"
    faction, map, x, zone = "Alliance", 1455, 0.40, "Ironforge"
    event("QUEST_ACCEPTED", journey.id)
    assert(hud() == "Find Battlemaster" and select(2, hud()) == "Sean Guardoff" and arrow:IsShown())
    inside, map, zone = true, 2524, row.name
    event("PLAYER_JOINED_PVP_MATCH")
    assert(hud() == "Continue PvP objective" and not arrow:IsShown()
        and not WhatNowCharacter.progress[WhatNowCharacter.accepted[journey.id].key] and writes == 0)
    print("PASS accepted Darkspear Field of Honor stage uses its capital approach and exact match")

    WhatNowCharacter, quests, inside, open, marker = nil, {}, false, "none", false
    map, x, y, zone, eligible = 1446, 0.40, 0.272, "Tanaris", true
    stages, gameReward, duelHistory, otherStagesDone = { [96913] = true, [96916] = true, [96918] = false }, false, true, true
    event = boot()
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() == "Find Wizzik" and select(2, hud()) == "Wizzik Dustfizz",
        "Week 6 can lead to Wizzik after the earlier covered stages are complete")
    SlashCmdList.WHATNOW("details")
    assert(namedFrame("WhatNowDetailsSummary").text:find("Complete three Darkspear Islands battles", 1, true),
        "Current character history also supports the exact successor without an addon receipt")
    SlashCmdList.WHATNOW("details")
    open, npc, chosenOffer, detailID = "gossip", 267525, journey, journey.id
    event("GOSSIP_SHOW")
    assert(hud() == "Review PvP quest")
    open = "detail"
    event("QUEST_DETAIL")
    assert(hud() == "Accept PvP quest" and writes == 0)
    open, quests, complete, journey.ready, staleMatchPoint = "none", {journey}, true, true, true
    event("QUEST_ACCEPTED", journey.id)
    assert(hud() == "Return to Wizzik" and namedFrame("WhatNowDirectionArrow"):IsShown(),
        "A ready Week 6 stage can use its reviewed turn-in when the objective map lingers")
    local lateKey = WhatNowCharacter.accepted[journey.id].key
    assert(not WhatNowCharacter.progress[lateKey])
    quests, gameReward = {}, true
    event("QUEST_TURNED_IN", journey.id)
    assert(WhatNowCharacter.progress[lateKey].client and select(2, hud()) ~= "Wizzik Dustfizz",
        "An unfinished stage with an unreviewed giver relationship cannot supply this fallback")
    stages[96916] = false
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Find Wizzik", "The reviewed Week 5 giver relationship is independent of Week 6")
    print("PASS current Week 5 and 6 Wizzik relationships, timely accepted quest goals and exact evidence")

    do
        local globals = { "C_TaxiMap", "GetTaxiMapID", "TaxiNodeCost", "C_Item", "GetTime",
            "GetBindLocation", "TakeTaxiNode", "hooksecurefunc", "UnitOnTaxi" }
        local old, previousCash, previousTaxi = {}, cash, onTaxi
        for _, name in ipairs(globals) do old[name] = _G[name] end
        local offered, fare, landingY, clock = 39, 30, 0.305, 1200
        local duplicate, wrongMap, hearth, locked, selectTaxi = false, false, false, false, nil
        local function vector(px, py) return { GetXY = function() return px, py end } end
        Enum.FlightPathFaction = { Alliance = 2, Horde = 1, Neutral = 0 }
        Enum.FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 }
        Enum.UIMapType = { Zone = 3, Micro = 5 }
        C_Map.GetMapInfoAtPosition = function()
            if wrongMap then return { mapID = 1452, mapType = Enum.UIMapType.Zone } end
        end
        GetTaxiMapID = function() return 90026 end
        TaxiNodeCost = function(slot) if slot == 6 or slot == 7 then return fare end end
        GetTime = function() return clock end
        UnitOnTaxi = function() return onTaxi end
        hooksecurefunc = function(name, callback) if name == "TakeTaxiNode" then selectTaxi = callback end end
        TakeTaxiNode = function(slot) writes = writes + 1 selectTaxi(slot) end
        local function offeredNode(slot)
            return { nodeID = offered, name = "Gadgetzan, Tanaris", state = Enum.FlightPathState.Reachable,
                slotIndex = slot, useSpecialIcon = false, isMapLayerTransition = false, position = vector(0.5, 0.5) }
        end
        C_TaxiMap = {
            GetAllTaxiNodes = function()
                local nodes = { { nodeID = 80, name = "Ratchet", state = Enum.FlightPathState.Current }, offeredNode(6) }
                if duplicate then nodes[3] = offeredNode(7) end
                return nodes
            end,
            GetTaxiNodesForMap = function(current)
                if current == 1413 then
                    return { { nodeID = 80, name = "Ratchet", faction = 0, isUndiscovered = false,
                        position = vector(0.63, 0.37) } }
                elseif current == 1446 then
                    return {
                        { nodeID = 39, name = "Gadgetzan", faction = 2, isUndiscovered = false, position = vector(0.51, landingY) },
                        { nodeID = 40, name = "Gadgetzan", faction = 1, isUndiscovered = false, position = vector(0.51, landingY) },
                    }
                end
            end,
        }
        C_Item = setmetatable({ GetItemCount = function(id) return id == 6948 and hearth and 1 or 0 end,
            IsUsableItem = function() return true end,
            GetItemCooldown = function() return locked and clock or 0, locked and 300 or 0, true end }, { __index = old.C_Item })
        GetBindLocation = function() return "Gadgetzan" end
        local function travelAt(whichMap, px, py, label)
            map, x, y, zone = whichMap, px, py, label
            event("ZONE_CHANGED_NEW_AREA")
        end

        WhatNowCharacter, quests, cash, onTaxi = nil, {}, 1000, false
        stages, duelHistory, otherStagesDone, complete, noOffer = {}, false, true, false, false
        duels.ready = false
        faction, map, x, y, zone, queue = "Alliance", 1413, 0.63, 0.37, "The Barrens", "none"
        open, objective, chosenOffer = "none", "Win 10 duels (0/10)", duels
        event = boot()
        SlashCmdList.WHATNOW("content pvp")
        assert(hud() == "Review battleground")
        event("TAXIMAP_OPENED")
        assert(hud() == "Take flight" and select(2, hud()) == "Gadgetzan, Tanaris" and not detailsShown(),
            "The current Alliance Gadgetzan offer should start Field of Honor from another zone")
        local ledger = assert(WhatNowCharacter.flight)
        local intent = ledger.intent
        assert(ledger.reservation.id == 39 and ledger.allowance == 100 and ledger.spent == 0)
        SlashCmdList.WHATNOW("details")
        assert(detailsContain("Field of Honor") and detailsContain("Honor and Rank Points"))
        SlashCmdList.WHATNOW("details")

        duplicate = true
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Review battleground" and not ledger.reservation)
        duplicate, wrongMap = false, true
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Review battleground", "A conflicting native map cannot be replaced by the catalog label")
        wrongMap, fare = false, 101
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Review battleground" and ledger.allowance == 100)
        fare, faction = 30, "Horde"
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Review battleground", "The other faction's identically named node cannot qualify")
        offered = 40
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Take flight" and ledger.reservation.id == 40 and ledger.intent == intent)
        queue = "confirm"
        event("UPDATE_BATTLEFIELD_STATUS", 1)
        assert(hud() == "Review match invite" and not ledger.reservation)
        queue = nil
        event("UPDATE_BATTLEFIELD_STATUS", 1)
        assert(hud() == "Check PvP options" and not ledger.reservation, "An unreadable queue cannot qualify a detour")
        queue = "none"
        SlashCmdList.WHATNOW("session 30")
        assert(hud() == "Check match time" and not ledger.reservation)
        local function flightRun(seconds)
            return { origin = 80, landing = 40, faction = "Horde", mode = 123, build = 71346,
                observedAt = serverNow - 100, seconds = seconds, fare = 30 }
        end
        WhatNowCharacter.flightSamples = { flightRun(180), flightRun(200) }
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check match time", "A flight measurement does not bound a farther walk to the giver")
        landingY = 0.272
        event("TAXI_NODE_STATUS_CHANGED")
        assert(hud() == "Take flight" and ledger.reservation.id == 40)
        serverNow, clock = serverNow + 1650, clock + 1650
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check match time" and not ledger.reservation)
        landingY = 0.305
        SlashCmdList.WHATNOW("session auto")
        assert(hud() == "Take flight" and ledger.reservation.id == 40 and writes == 0)
        TakeTaxiNode(6)
        cash, onTaxi, clock = cash - fare, true, clock + 1
        event("TAXIMAP_CLOSED")
        event("PLAYER_CONTROL_LOST")
        assert(hud() == "In transit" and ledger.spent == fare and not WhatNowCharacter.progress[intent])
        onTaxi, clock = false, clock + 190
        map, x, y, zone = 1446, 0.51, landingY, "Tanaris"
        event("PLAYER_CONTROL_GAINED")
        assert(hud() == "Find Wizzik" and ledger.totalSpent == fare and not WhatNowCharacter.progress[intent])
        open, npc, detailID = "detail", 267525, duels.id
        event("QUEST_DETAIL")
        assert(hud() == "Accept PvP quest" and not WhatNowCharacter.progress[intent])
        quests, open = {duels}, "none"
        event("QUEST_ACCEPTED", duels.id)
        assert(hud() == "Win duels" and not WhatNowCharacter.progress[intent])
        quests, duelHistory = {}, true
        event("QUEST_TURNED_IN", duels.id)
        assert(WhatNowCharacter.progress[intent].client and ledger.totalSpent == fare and writes == 1)
        if arg[2] then
            boot(arg[2])
            assert(WhatNowCharacter.progress[intent].client and WhatNowCharacter.flight.totalSpent == fare)
        end
        event = boot()
        assert(WhatNowCharacter.progress[intent].client and WhatNowCharacter.flight.totalSpent == fare)

        WhatNowCharacter, duelHistory, hearth = nil, false, true
        event = boot()
        SlashCmdList.WHATNOW("content pvp")
        event("HEARTHSTONE_BOUND")
        travelAt(1413, 0.63, 0.37, "The Barrens")
        assert(hud() == "Use Hearthstone" and select(2, hud()) == "Gadgetzan" and not detailsShown())
        SlashCmdList.WHATNOW("hearth save")
        assert(hud() == "Review battleground")
        SlashCmdList.WHATNOW("hearth auto")
        locked = true
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Review battleground")
        locked = false
        travelAt(1446, 0.519, 0.272, "Tanaris")
        open, noOffer = "gossip", true
        event("GOSSIP_SHOW")
        open = "none"
        event("GOSSIP_CLOSED")
        travelAt(1413, 0.63, 0.37, "The Barrens")
        assert(hud() == "Review battleground", "Leave a confirmed empty giver visit out of remote recommendations")
        assert(writes == 1)
        cash, onTaxi = previousCash, previousTaxi
        for _, name in ipairs(globals) do _G[name] = old[name] end
    end
    print("PASS evidence-scoped travel to begin Field of Honor, live fares, time, binds, quest receipts and rollback")

    WhatNowCharacter, quests, C_QuestLog, C_Map = saved, oldQuests, oldLog, oldMap
    C_PvP, GetBattlefieldStatus, GetMaxBattlefieldID, GetNumBattlegroundTypes = oldPvP, oldQueue, oldSlots, oldCount
    GetServerTime, Enum, Constants = oldTime, oldEnum, oldConstants
    GetNumGroupMembers = oldGroup
    C_GossipInfo, GossipFrame, QuestFrameDetailPanel, QuestFrameAcceptButton = oldGossip, oldFrame, oldDetail, oldAccept
    GetQuestID, GetTitleText, QuestGetAutoAccept = oldID, oldTitle, oldAuto
    UnitGUID, C_DateAndTime = oldGUID, oldDate
    IsInInstance, C_GameRules, UnitFactionGroup, GetPlayerFacing = oldInstance, oldRules, oldFaction, oldFacing
end

do
    local saved, oldQuests, oldRules, oldLog = WhatNowCharacter, quests, C_GameRules, C_QuestLog
    local oldTraits, oldFactions, oldAchievements = C_Traits, C_MajorFactions, C_AchievementInfo
    local oldCategories, oldCategoryCount, oldCategory = GetCategoryList, GetCategoryNumAchievements, GetCategoryInfo
    local oldAchievement, oldCriteriaCount, oldCriteria = GetAchievementInfo, GetAchievementNumCriteria, GetAchievementCriteriaInfo
    local oldProfessions, oldProfession, oldTrade, oldServer, oldEnum = GetProfessions, GetProfessionInfo, C_TradeSkillUI, GetServerTime, Enum
    local oldMap, oldGroup, oldConstants = C_Map, GetNumGroupMembers, Constants
    local rank, cap, spendable, earned, scans = 149, 150, 4, 12, 0
    local hardcore, unknownBalance = false, false
    local marker, rewarded = false, false
    local map, questID, ordinaryID = 1446, 96915, 900098
    local profile = { id = 62012, title = "Journeyman Alchemist", kind = 7, asset = 2937, required = 150, complete = false }
    local handedIn = { id = 63340, title = "Legacy Field of Honor", kind = 27, asset = questID, required = 1, complete = false }
    local account = { id = 62013, title = "Already earned by another character", complete = true }
    local unknown = { id = 62014, title = "Unreadable account completion", complete = secret }
    local ordinary = { id = 900099, title = "Ordinary achievement", points = 0, complete = false }
    local unavailable = { id = 62015, title = "Unlearned profession", kind = 7, asset = 2938, required = 150, complete = false }
    local other = { id = 62033, title = "Master Spelunker", complete = false }
    local rows = { profile, handedIn, account, unknown, ordinary, unavailable, other }
    local byID = {}
    for _, row in ipairs(rows) do byID[row.id] = row end
    C_GameRules = setmetatable({ IsHardcoreActive = function() return hardcore end }, { __index = oldRules })
    Enum = setmetatable({ QuestFrequency = { Default = 0, Daily = 1, Weekly = 2 } }, { __index = oldEnum })
    Constants = { QuestLogConsts = { MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT = 25 } }
    GetServerTime = function() return 1800010000 end
    GetNumGroupMembers = function() return 0 end
    C_Map = setmetatable({ GetBestMapForUnit = function() return map end,
        GetMapInfo = function() return { name = "Tanaris" } end,
        GetPlayerMapPosition = function() return { GetXY = function() return 0.4, 0.5 end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
    }, { __index = oldMap })
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local result = oldLog.GetInfo(index)
            result.frequency = 0
            return result
        end,
        GetQuestTagInfo = function() return nil end,
        IsAccountQuest = function() return false end,
        IsQuestDisabledForSession = function() return false end,
        IsQuestTask = function() return false end,
        IsRepeatableQuest = function() return false end,
        IsQuestTrivial = function() return false end,
        IsQuestFlaggedCompleted = function(id)
            if id == questID then return rewarded end
            if id == ordinaryID then return false end
        end,
        GetTitleForQuestID = function(id)
            if id == questID then return "Field of Honor: Week 4" end
            if id == ordinaryID then return "Ordinary quest" end
        end,
        GetQuestsOnMap = function()
            if marker then return {
                { questID = questID, mapID = map, x = 0.5, y = 0.5, inProgress = false, isQuestStart = true,
                    isDaily = true, isCombatAllyQuest = false, isMeta = false, isMapIndicatorQuest = false },
                { questID = ordinaryID, mapID = map, x = 0.41, y = 0.5, inProgress = false, isQuestStart = true,
                    isDaily = false, isCombatAllyQuest = false, isMeta = false, isMapIndicatorQuest = false },
            } end
        end,
    }, { __index = oldLog })
    C_Traits = {
        GetTraitCurrencyForAchievement = function(currency, id)
            assert(currency == 4225)
            return byID[id].points or 1
        end,
        GetConfigIDByTreeID = function(tree) assert(tree == 1187) return unknownBalance and secret or 12 end,
        GetTreeCurrencyInfo = function(config, tree, committed)
            assert(config == 12 and tree == 1187 and committed == true)
            return {{ traitCurrencyID = 4225, quantity = spendable }}
        end,
    }
    C_MajorFactions = { GetCurrentRenownLevel = function(track) assert(track == 2802) return earned end }
    C_AchievementInfo = { IsValidAchievement = function(id) return byID[id] ~= nil end }
    GetCategoryList = function() scans = scans + 1 return {15596} end
    GetCategoryNumAchievements = function() return #rows end
    GetCategoryInfo = function() return "Legacy" end
    GetAchievementInfo = function(_, index)
        local row = assert(rows[index])
        return row.id, row.title, 10, row.complete, nil, nil, nil, nil, 0, nil, nil, false, false
    end
    GetAchievementNumCriteria = function(id) return id == other.id and 4 or 1 end
    GetAchievementCriteriaInfo = function(id, index)
        local row = byID[id]
        if id == other.id then return "Synthetic dungeon", 0, index <= 3, 1, 1 end
        return row.title, row.kind, row.complete, id == profile.id and rank or 0, row.required,
            nil, 0, row.asset, nil, id, true
    end
    GetProfessions = function() return 7, nil end
    GetProfessionInfo = function(index)
        assert(index == 7)
        return "Alchemy", nil, rank, cap, nil, nil, 171
    end
    C_TradeSkillUI = { GetProfessionInfoBySkillLineID = function(skill)
        return { professionID = skill, parentProfessionID = skill == 2937 and 171 or 164,
            skillLevel = rank, maxSkillLevel = cap, isPrimaryProfession = true }
    end }

    quests, WhatNowCharacter = {}, nil
    local update = boot()
    assert(hud() == "Review skill gains" and not detailsShown(), "Auto should surface the reachable Legacy skill milestone")
    local priorScans = scans
    update("BAG_UPDATE_DELAYED")
    assert(scans == priorScans, "An unrelated bag update must reuse the last Legacy read")
    SlashCmdList.WHATNOW("legacy")
    local function visibleText(phrase)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.text and object.text:find(phrase, 1, true) then
                local parent = object
                while parent and parent ~= UIParent and parent:IsShown() do parent = parent.parent end
                if parent == UIParent then return true end
            end
        end
    end
    assert(detailsShown() and visibleText("Earned on your account  12") and visibleText("Available to spend  4"))
    assert(visibleText("Master Spelunker  3/4 objectives") and not visibleText(account.title)
        and not visibleText(unknown.title) and not visibleText(ordinary.title))
    unknownBalance = true
    update("TRAIT_TREE_CURRENCY_INFO_UPDATED", 1187)
    assert(visibleText("Available to spend  Unknown") and visibleText("Earned on your account  12"))
    SlashCmdList.WHATNOW("legacy")
    SlashCmdList.WHATNOW("goal legacy")
    cap = 149
    update("SKILL_LINES_CHANGED")
    assert(hud() == "Check Legacy points", "An owned profession with an insufficient cap cannot authorize the next skill milestone")

    marker = true
    update("QUEST_LOG_UPDATE")
    assert(hud() == "Check PvP giver", "An unrelated closer marker cannot hide the available Legacy start")
    local quest = { id = questID, title = "Field of Honor: Week 4", map = map, ready = true }
    quests, marker = {quest}, false
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Turn in quest")
    SlashCmdList.WHATNOW("details")
    assert(visibleText("This quest can earn a Legacy Point for " .. handedIn.title))
    SlashCmdList.WHATNOW("details")
    SlashCmdList.WHATNOW("content pve")
    assert(hud() == "Check Legacy points", "A PvP challenge must respect PvE focus")
    SlashCmdList.WHATNOW("content both")
    local key = WhatNowCharacter.accepted[quest.id].key
    quests, rewarded = {}, true
    update("QUEST_TURNED_IN", quest.id)
    SlashCmdList.WHATNOW("legacy")
    assert(WhatNowCharacter.progress[key].client and visibleText(handedIn.title) and visibleText("Earned on your account  12"),
        "A quest receipt is separate from the Legacy award")
    handedIn.complete, earned = true, 13
    update("ACHIEVEMENT_EARNED", handedIn.id)
    assert(not visibleText(handedIn.title) and visibleText("Earned on your account  13"))
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.progress[key].client and WhatNowCharacter.prefs.goal == "legacy")
    end
    update = boot()
    assert(not detailsShown() and WhatNowCharacter.progress[key].client)
    hardcore = true
    SlashCmdList.WHATNOW("legacy")
    assert(visibleText("Challenge progress is unavailable.") and not visibleText("Earned on your account  13"))

    WhatNowCharacter, quests, C_GameRules, C_QuestLog = saved, oldQuests, oldRules, oldLog
    C_Traits, C_MajorFactions, C_AchievementInfo = oldTraits, oldFactions, oldAchievements
    GetCategoryList, GetCategoryNumAchievements, GetCategoryInfo = oldCategories, oldCategoryCount, oldCategory
    GetAchievementInfo, GetAchievementNumCriteria, GetAchievementCriteriaInfo = oldAchievement, oldCriteriaCount, oldCriteria
    GetProfessions, GetProfessionInfo, C_TradeSkillUI, GetServerTime, Enum = oldProfessions, oldProfession, oldTrade, oldServer, oldEnum
    C_Map, GetNumGroupMembers, Constants = oldMap, oldGroup, oldConstants
    print("PASS Legacy point opportunities, account awards, spendable balance and exact progression")
end

do
    local saved, oldQuests, oldRules, oldPvP, oldMap = WhatNowCharacter, quests, C_GameRules, C_PvP, C_Map
    local oldTraits, oldRenown, oldAchievements, oldRep = C_Traits, C_MajorFactions, C_AchievementInfo, C_Reputation
    local oldCategories, oldCategoryCount, oldCategory = GetCategoryList, GetCategoryNumAchievements, GetCategoryInfo
    local oldAchievement, oldCriteriaCount, oldCriteria = GetAchievementInfo, GetAchievementNumCriteria, GetAchievementCriteriaInfo
    local oldQueue, oldSlots, oldCount = GetBattlefieldStatus, GetMaxBattlefieldID, GetNumBattlegroundTypes
    local oldGroup, oldTime, oldInstance, oldZone, oldFaction, oldFacing =
        GetNumGroupMembers, GetServerTime, IsInInstance, GetRealZoneText, UnitFactionGroup, GetPlayerFacing
    local rank, rankCap, faction, mode, earned = 1, 3, "Alliance", 123, 5
    local map, x, y, inside, queue, writes = 90001, 0.4, 0.5, false, "none", 0
    local rows = {
        { id = 62041, title = "Rank 3", rank = 3, mode = 123 },
        { id = 62042, title = "Rank 7", rank = 7, mode = 123 },
        { id = 62049, title = "Master of Darkspear Islands", mode = 123 },
        { id = 64021, title = "Rank 3", rank = 3, mode = 124 },
        { id = 64029, title = "Master of Darkspear Islands", mode = 124 },
    }
    local byID = {}
    for _, row in ipairs(rows) do byID[row.id] = row end
    local standings = {
        [2799] = { factionID = 2799, name = "Alliance test reputation", reaction = 7, currentStanding = 40000,
            currentReactionThreshold = 21000, nextReactionThreshold = 42000, isAccountWide = false, atWarWith = false },
        [2798] = { factionID = 2798, name = "Horde test reputation", reaction = 6, currentStanding = 16000,
            currentReactionThreshold = 9000, nextReactionThreshold = 21000, isAccountWide = false, atWarWith = false },
    }
    local function match(id, name, canEnter)
        return { battlegroundID = id, name = name, canEnter = canEnter, isRandom = false, isTrainingGround = false }
    end
    local valley, islands, gulch = match(1, "Alterac Valley", true), match(1157, "Darkspear Islands", false),
        match(2, "Warsong Gulch", true)
    local queues = { valley, islands, gulch }
    C_GameRules = setmetatable({ IsHardcoreActive = function() return false end,
        GetActiveGameMode = function() return mode end }, { __index = oldRules })
    C_Map = setmetatable({ GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
    }, { __index = oldMap })
    GetPlayerFacing, GetServerTime, GetNumGroupMembers = function() return 0 end,
        function() return 1800020000 end, function() return 0 end
    UnitFactionGroup, IsInInstance = function() return faction end, function() return inside end
    GetNumBattlegroundTypes, GetMaxBattlefieldID = function() return #queues end, function() return 1 end
    GetBattlefieldStatus, GetRealZoneText = function() return queue, valley.name end, function() return valley.name end
    C_PvP = { IsBattleground = IsInInstance, IsMatchActive = IsInInstance,
        GetBattlegroundInfo = function(index) return queues[index] end,
        JoinBattleground = function() writes = writes + 1 end }
    C_MajorFactions = {
        GetMajorFactionProgressionInfo = function(track)
            if track == 2800 then
                return { renownLevel = rank, currentWeekProgressiveMaxLevel = rankCap, renownReputationEarned = 120 }
            end
        end,
        GetTotalReputationForRenownLevel = function(track, level) assert(track == 2800) return level * 500 end,
        GetCurrentRenownLevel = function(track) assert(track == 2802) return earned end,
    }
    C_Traits = {
        GetTraitCurrencyForAchievement = function(currency, id) assert(currency == 4225) return byID[id].points or 1 end,
        GetConfigIDByTreeID = function() return 12 end,
        GetTreeCurrencyInfo = function() return {{ traitCurrencyID = 4225, quantity = 2 }} end,
    }
    C_Reputation = { GetFactionDataByID = function(id) return standings[id] end }
    C_AchievementInfo = { IsValidAchievement = function(id) return byID[id].mode == mode end }
    GetCategoryList = function() return {15596} end
    GetCategoryNumAchievements, GetCategoryInfo = function() return #rows end, function() return "Legacy PvP" end
    GetAchievementInfo = function(_, index)
        local row = rows[index]
        return row.id, row.title, 10, row.earned == true
    end
    GetAchievementNumCriteria = function(id) return byID[id].rank and 1 or 2 end
    GetAchievementCriteriaInfo = function(id, index)
        local row = byID[id]
        if row.rank then
            return row.title, 261, false, 1, row.rank, nil, 0, 3473, nil, id, true
        end
        local alliance = index == 2
        local eligible = row.eligible ~= false and (faction == "Alliance") == alliance
        return row.title, 243, false, 30000, 42000, nil, 0, alliance and 2799 or 2798, nil, id, eligible
    end
    local function visibleText(phrase)
        for _, widget in ipairs(frames) do
            if widget.kind == "FontString" and widget.text and widget.text:find(phrase, 1, true) then
                local parent = widget
                while parent and parent ~= UIParent and parent:IsShown() do parent = parent.parent end
                if parent == UIParent then return true end
            end
        end
    end

    quests, WhatNowCharacter = {}, nil
    local update = boot()
    SlashCmdList.WHATNOW("goal legacy")
    assert(hud() == "Review battleground" and select(2, hud()) == gulch.name and not detailsShown(),
        "A reachable Rank 3 Legacy point should prefer Warsong Gulch over Alterac Valley")
    SlashCmdList.WHATNOW("details")
    assert(visibleText("Reach PvP Rank 3 for a Legacy Point") and visibleText("880 more Rank Points")
        and not visibleText("Reach PvP Rank 7"))
    queue = "queued"
    update("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "PvP queue active" and select(2, hud()) == valley.name)
    queue = "confirm"
    update("UPDATE_BATTLEFIELD_STATUS", 1)
    assert(hud() == "Review match invite" and select(2, hud()) == valley.name)
    queue, inside, map = "active", true, 1459
    update("PLAYER_JOINED_PVP_MATCH")
    assert(hud() == "Battleground active" and not visibleText("Reach PvP Rank 3"))
    queue, inside, map = "none", false, 90001
    SlashCmdList.WHATNOW("session 30")
    assert(hud() == "Check match time" and visibleText("Reach PvP Rank 3 for a Legacy Point"))
    SlashCmdList.WHATNOW("details")

    rank, islands.canEnter, map, x, y = 3, true, 1455, 0.703, 0.888
    update("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2800, 3)
    update("BATTLEFIELDS_SHOW", false, 1157)
    assert(hud() == "Check match time", "A reachable point does not certify the session will fit")
    WhatNowCharacter.battlegroundSamples = {}
    for _, seconds in ipairs({600, 900, 1200}) do
        table.insert(WhatNowCharacter.battlegroundSamples, { map = 2524, build = 71346, mode = mode, faction = faction,
            seconds = seconds, observedAt = GetServerTime() - 30 })
    end
    update("BATTLEFIELDS_SHOW", false, 1157)
    assert(hud() == "Review battleground" and select(2, hud()) == islands.name)
    SlashCmdList.WHATNOW("legacy")
    assert(visibleText("Recommended  Master of Darkspear Islands") and visibleText("2000 more reputation")
        and visibleText("Earned on your account  5") and visibleText("Available to spend  2") and visibleText("Rank 3  1/3"))
    standings[2799].reaction = 8
    update("UPDATE_FACTION")
    assert(hud() == "Check Legacy points" and not visibleText("Recommended  Master of Darkspear Islands")
        and visibleText("Earned on your account  5") and not next(WhatNowCharacter.progress),
        "Exalted and achieved rank wait for the separate native award")
    rows[1].earned, earned, rankCap = true, 6, 7
    update("ACHIEVEMENT_EARNED", 62041)
    assert(visibleText("Earned on your account  6") and not visibleText("Rank 3  1/3"))
    SlashCmdList.WHATNOW("session auto")
    assert(select(2, hud()) == gulch.name and visibleText("Reach PvP Rank 7 for a Legacy Point"))
    rankCap = secret
    update("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", 2800)
    assert(hud() == "Check Legacy points", "Unknown rank cap cannot authorize a rank objective")
    SlashCmdList.WHATNOW("legacy")

    faction, mode, map, x, y = "Horde", 124, 1454, 0.5, 0.3
    queues = {}
    update("ZONE_CHANGED_NEW_AREA")
    local arrow = assert(namedFrame("WhatNowDirectionArrow"))
    assert(hud() == "Find Battlemaster" and select(2, hud()) == "Gruga Bloodblade" and arrow:IsShown())
    SlashCmdList.WHATNOW("details")
    assert(visibleText("Horde test reputation") and not visibleText("Alliance test reputation"))
    standings[2798].factionID = 2799
    update("UPDATE_FACTION")
    assert(hud() == "Check Legacy points")
    standings[2798].factionID, rows[5].eligible = 2798, false
    update("CRITERIA_UPDATE")
    assert(hud() == "Check Legacy points", "An ineligible criterion cannot reuse the alternate faction")
    rows[5].eligible, rows[5].points = true, 2
    update("CRITERIA_UPDATE")
    assert(hud() == "Check Legacy points", "The game must confirm the specific one-point award")
    rows[5].points = 1
    update("CRITERIA_UPDATE")
    SlashCmdList.WHATNOW("content pve")
    assert(hud() == "Check Legacy points" and not arrow:IsShown())
    SlashCmdList.WHATNOW("content pvp")
    SlashCmdList.WHATNOW("goal auto")
    assert(hud() == "Find Battlemaster" and select(2, hud()) == "Gruga Bloodblade"
        and visibleText("Horde test reputation"), "PvP Auto can use the same verified reputation opportunity")
    SlashCmdList.WHATNOW("goal legacy")
    local samples = WhatNowCharacter.battlegroundSamples
    assert(#samples == 3, "Changing focus and ruleset must preserve the earlier timing history")
    local progress = WhatNowCharacter.progress
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.prefs.goal == "legacy", "Rollback must preserve Legacy focus")
        assert(WhatNowCharacter.battlegroundSamples == samples and WhatNowCharacter.progress == progress,
            "Rollback must preserve the timing history and progress")
    end
    update = boot()
    assert(hud() == "Find Battlemaster" and select(2, hud()) == "Gruga Bloodblade" and not detailsShown() and writes == 0)

    WhatNowCharacter, quests, C_GameRules, C_PvP, C_Map = saved, oldQuests, oldRules, oldPvP, oldMap
    C_Traits, C_MajorFactions, C_AchievementInfo, C_Reputation = oldTraits, oldRenown, oldAchievements, oldRep
    GetCategoryList, GetCategoryNumAchievements, GetCategoryInfo = oldCategories, oldCategoryCount, oldCategory
    GetAchievementInfo, GetAchievementNumCriteria, GetAchievementCriteriaInfo = oldAchievement, oldCriteriaCount, oldCriteria
    GetBattlefieldStatus, GetMaxBattlefieldID, GetNumBattlegroundTypes = oldQueue, oldSlots, oldCount
    GetNumGroupMembers, GetServerTime, IsInInstance, GetRealZoneText, UnitFactionGroup, GetPlayerFacing =
        oldGroup, oldTime, oldInstance, oldZone, oldFaction, oldFacing
    print("PASS PvP Legacy rank cap, faction reputations, native award and timed queue guidance")
end

do
    local saved, oldQuests, oldRules = WhatNowCharacter, quests, C_GameRules
    local oldTraits, oldRenown, oldProfessions, oldProfession = C_Traits, C_MajorFactions, GetProfessions, GetProfessionInfo
    local hardcore, staged, unknownConfig, conflict, writes = false, false, false, false, 0
    local available, totalSpent, toward, skill, nodeReads = 3, 2, 2, 130, 0
    local nodes, entries, definitions = {}, {}, {}
    local function perk(tree, nodeID, entryID, definitionID, spellID, max, gated)
        local row = {tree = tree, node = nodeID, entry = entryID, definition = definitionID, spell = spellID, max = max,
            rank = 0, cost = 1, gated = gated, visible = true, eligible = true, error = false}
        nodes[nodeID], entries[entryID], definitions[definitionID] = row, row, row
        return row
    end
    local reinforcement = perk(1189, 110318, 136865, 141628, 1225497, 5)
    local honor = perk(1189, 110319, 136869, 141632, 1225501, 5, true)
    perk(1189, 110314, 136868, 141631, 1225485, 5, true)
    perk(1187, 110290, 136841, 141604, 1225451, 5)
    perk(1187, 110291, 136848, 141611, 1225435, 5)
    perk(1187, 110286, 136843, 141606, 1225459, 2)
    perk(1188, 110300, 136853, 141616, 1225490, 1)
    perk(1188, 110296, 136864, 141627, 1225472, 5)
    reinforcement.rank = 1
    local function canBuy(row)
        return row.eligible and row.rank < row.max and (not row.gated or toward >= 5)
    end
    local function write()
        writes = writes + 1
    end
    C_GameRules = setmetatable({ IsHardcoreActive = function() return hardcore end }, { __index = oldRules })
    C_MajorFactions = { GetCurrentRenownLevel = function(track) if track == 2802 then return 12 end end }
    GetProfessions = function() return 7, nil end
    GetProfessionInfo = function(index)
        if index == 7 then return "Alchemy", nil, skill, 150, nil, nil, 171 end
    end
    C_Traits = {
        GetConfigIDByTreeID = function(tree) return tree + 500 end,
        ConfigHasStagedChanges = function(config)
            if config == 1687 and unknownConfig then return secret end
            return config == 1687 and staged
        end,
        CanEditConfig = function() return true end,
        GetTreeCurrencyInfo = function(config, tree, committed)
            assert(config == tree + 500 and committed == true)
            local treeSpent = tree == 1189 and toward or (tree == 1187 and totalSpent - toward or 0)
            return {{ traitCurrencyID = 4225, quantity = conflict and tree == 1189 and available + 1 or available,
                spent = totalSpent, spentInTree = treeSpent, maxQuantity = 16 }}
        end,
        GetNodeInfo = function(config, id)
            local row = nodes[id]
            if not row then return end
            nodeReads = nodeReads + 1
            assert(config == row.tree + 500)
            return { ID = id, entryIDs = { row.entry }, currentRank = row.rank, isVisible = row.visible,
                canPurchaseRank = canBuy(row), isAvailable = canBuy(row), isDisplayError = row.error, meetsEdgeRequirements = true,
                groupIDs = row.tree == 1189 and {12450, row.gated and 12453 or 12451} or {},
                conditionIDs = row.gated and {49264} or {} }
        end,
        GetEntryInfo = function(config, id)
            local row = entries[id]
            assert(config == row.tree + 500)
            return { definitionID = row.definition, maxRanks = row.max, isAvailable = canBuy(row), isDisplayError = false,
                conditionIDs = {} }
        end,
        GetDefinitionInfo = function(id) return { spellID = definitions[id].spell } end,
        GetNodeCost = function(_, id) return {{ ID = 4225, amount = nodes[id].cost }} end,
        CanPurchaseRank = function(config, id, entry)
            local row = nodes[id]
            return config == row.tree + 500 and entry == row.entry and canBuy(row)
        end,
        GetConditionInfo = function(config, id)
            if config == 1689 and id == 49264 then
                return { condID = id, isMet = toward >= 5, traitCurrencyID = 4225, spentAmountRequired = 5 }
            end
        end,
        GetGroupCurrencyInfo = function(config, groups)
            assert(config == 1689 and #groups == 1 and groups[1] == 12450)
            return {{ traitNodeGroupID = 12450, currencyInfos = {{ traitCurrencyID = 4225, spent = toward }} }}
        end,
        PurchaseRank = write, CommitConfig = write, ResetTree = write,
    }
    local function visibleText(phrase)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.text and object.text:find(phrase, 1, true) then
                local parent = object
                while parent and parent ~= UIParent and parent:IsShown() do parent = parent.parent end
                if parent == UIParent then return true end
            end
        end
    end

    WhatNowCharacter, quests = nil, {}
    local update = boot()
    SlashCmdList.WHATNOW("content pvp")
    local originalCue = hud()
    update("TRAIT_NODE_CHANGED", 110318)
    assert(nodeReads == 0 and not detailsShown(), "The default UI does not read or show perk offers")
    SlashCmdList.WHATNOW("legacy")
    assert(visibleText("Suggested perk  Reinforce (Rank 2)") and visibleText("This rank costs 1 Legacy Point.")
        and visibleText("counts toward For Great Honor") and visibleText("2/5 qualifying points")
        and visibleText("Earned on your account  12") and visibleText("Available to spend  3") and hud() == originalCue,
        "PvP needs an eligible next rank toward the locked Honor perk, with its current cost and purpose")

    totalSpent, available = 14, 2
    update("TRAIT_TREE_CURRENCY_INFO_UPDATED", 1189)
    assert(not visibleText("Suggested perk") and visibleText("Available to spend  2"),
        "Do not start a prerequisite when the committed capacity cannot reach the target")
    totalSpent, available, toward = 5, 2, 5
    staged = true
    update("TRAIT_NODE_CHANGED_PARTIAL", 110290)
    assert(not visibleText("Suggested perk") and visibleText("Finish your pending Legacy changes"),
        "A staged change in another tree affects the shared budget")
    staged, unknownConfig = false, true
    update("TRAIT_CONFIG_UPDATED", 1687)
    assert(not visibleText("Suggested perk"))
    unknownConfig, honor.cost, available = false, 2, 1
    update("TRAIT_TREE_CURRENCY_INFO_UPDATED", 1189)
    assert(not visibleText("Suggested perk"), "Native eligibility does not replace an independent live cost check")
    available = 2
    update("TRAIT_TREE_CURRENCY_INFO_UPDATED", 1189)
    assert(visibleText("Suggested perk  For Great Honor (Rank 1)") and visibleText("This rank costs 2 Legacy Points.")
        and visibleText("Earn more Honor from PvP.") and not visibleText("counts toward For Great Honor"))
    honor.visible = false
    update("TRAIT_NODE_CHANGED", 110319)
    assert(not visibleText("Suggested perk"), "A hidden node cannot authorize a recommendation")
    honor.visible, honor.error = true, true
    update("TRAIT_NODE_CHANGED", 110319)
    assert(not visibleText("Suggested perk"))
    honor.error, conflict = false, true
    update("TRAIT_CONFIG_UPDATED", 1689)
    assert(not visibleText("Suggested perk"), "Conflicting committed balances cannot authorize advice")
    conflict, honor.rank, honor.cost, available, totalSpent, toward = false, 1, 1, 1, 6, 6
    update("TRAIT_CONFIG_UPDATED", 1689)
    assert(visibleText("Suggested perk  For Great Honor (Rank 2)") and visibleText("Available to spend  1"),
        "A current allocation refreshes the next rank when the game reports it")
    available = 0
    update("TRAIT_TREE_CURRENCY_INFO_UPDATED", 1189)
    assert(not visibleText("Suggested perk") and visibleText("Available to spend  0"))

    available = 2
    SlashCmdList.WHATNOW("content pve")
    assert(not visibleText("For Great Honor"))
    SlashCmdList.WHATNOW("goal reputation")
    assert(visibleText("Suggested perk  Diplomat (Rank 1)"))
    SlashCmdList.WHATNOW("goal professions")
    assert(visibleText("Suggested perk  Working Overtime (Rank 1)"))
    skill = 150
    update("SKILL_LINES_CHANGED")
    assert(not visibleText("Suggested perk"), "A capped known profession supplies no skill-up purpose")
    hardcore = true
    SlashCmdList.WHATNOW("goal reputation")
    assert(not visibleText("Suggested perk") and visibleText("Available to spend  Unknown"))
    hardcore = false
    update("ZONE_CHANGED_NEW_AREA")
    local snapshot = { legacySpendable = available }
    app.LegacyPerks.observe({ prefs = { content = "pve", goal = "professions" } }, snapshot, { gatherHerb = 13463 })
    assert(snapshot.legacyPerk.perk.name == "Bountiful Harvest", "An eligible herb objective can tip the purpose toward gathering")
    snapshot.legacyPerk = nil
    app.LegacyPerks.observe({ prefs = { content = "pve" }, flight = { reservation = { fare = 50 } } }, snapshot, nil)
    assert(snapshot.legacyPerk.perk.name == "Frequent Flier")
    snapshot.legacyPerk = nil
    app.LegacyPerks.observe({ prefs = { content = "pve" } }, snapshot, { phase = "buy", costs = { cash = 50 } })
    assert(snapshot.legacyPerk.perk.name == "Bartering")
    snapshot.legacyPerk, snapshot.timedFarm = nil, { site = "timed-farm" }
    app.LegacyPerks.observe({ prefs = { content = "pve" } }, snapshot, { key = "timed-farm" })
    assert(snapshot.legacyPerk.perk.name == "Thrill of Adventure")

    WhatNowCharacter.progress["existing-legacy-test"] = { client = true }
    SlashCmdList.WHATNOW("session 30")
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.prefs.goal == "reputation" and WhatNowCharacter.prefs.sessionSeconds == 1800
            and WhatNowCharacter.progress["existing-legacy-test"].client and not detailsShown())
    end
    boot()
    assert(not detailsShown() and WhatNowCharacter.progress["existing-legacy-test"].client and writes == 0)
    SlashCmdList.WHATNOW("legacy")
    assert(visibleText("Suggested perk  Diplomat (Rank 1)") and writes == 0)

    WhatNowCharacter, quests, C_GameRules = saved, oldQuests, oldRules
    C_Traits, C_MajorFactions, GetProfessions, GetProfessionInfo = oldTraits, oldRenown, oldProfessions, oldProfession
    print("PASS Legacy perk rank costs, staged allocations, focused recommendations and rollback")
end

do
    local globals = { "C_GameRules", "C_Spell", "C_SpellBook", "C_Container", "C_DateAndTime", "C_Timer", "Enum", "C_QuestLog", "C_Map",
        "GetProfessions", "GetProfessionInfo", "GetTime", "GetServerTime", "GameTooltip", "IsInInstance",
        "UnitCastingInfo", "UnitChannelInfo" }
    local old, saved, oldQuests, oldClass = {}, WhatNowCharacter, quests, class
    for _, name in ipairs(globals) do old[name] = _G[name] end
    local spell, texture, now, day = 1225469, 650601, 9800, 9895
    local start, duration, wake = 0, 0, nil
    local knows, usable, restricted, casting, inside, hardcore = true, true, false, false, false, false
    local unknown, fish, free = false, 4, 1
    local ranks, caps = {220, 221, 300, 75, 247}, {300, 300, 300, 150, 300}
    local names, lines = {"Blacksmithing", "Alchemy", "First Aid", "Fishing", "Cooking"}, {164, 171, 129, 356, 185}
    GetTime, GetServerTime = function() return now end, function() return 1800020000 + now end
    C_DateAndTime = { GetSecondsUntilDailyReset = function() return day - now end }
    C_Timer = {
        After = function(_, callback) callback() end,
        NewTimer = function(delay, callback)
            local timer = { at = now + delay, callback = callback }
            function timer:Cancel() if wake == self then wake = nil end end
            wake = timer
            return timer
        end,
    }
    IsInInstance = function() return inside, inside and "party" or "none" end
    C_GameRules = { GetActiveGameMode = function() return 123 end, IsHardcoreActive = function() return hardcore end }
    Enum = setmetatable({ SpellBookSpellBank = { Player = 0 }, BagIndex = { Backpack = 0 },
        QuestFrequency = { Default = 0, Daily = 1, Weekly = 2 } }, { __index = old.Enum })
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local row = old.C_QuestLog.GetInfo(index)
            row.frequency = 1
            return row
        end,
        GetQuestTagInfo = function() end,
        GetNextWaypoint = function() return 90001, 0.4, 0.5 end,
    }, { __index = old.C_QuestLog })
    C_Map = setmetatable({
        GetBestMapForUnit = function() return 90001 end,
        GetPlayerMapPosition = function() return { GetXY = function() return 0.4, 0.5 end } end,
        GetMapWorldSize = function() return 1000, 1000 end,
        GetMapInfo = function() return { name = "Synthetic study zone" } end,
    }, { __index = old.C_Map })
    C_SpellBook = {
        IsSpellKnown = function(id, bank) return knows and id == spell and bank == 0 end,
        IsSpellInSpellBook = function(id, bank) return id == spell and bank == 0 end,
    }
    C_Spell = {
        GetSpellCooldown = function(id)
            if id ~= spell then return end
            return { isEnabled = true, isActive = duration > 0, startTime = restricted and secret or start,
                duration = duration, modRate = 1 }
        end,
        GetSpellInfo = function(id) if id == spell then return { spellID = id, castTime = 25000, iconID = texture } end end,
        IsSpellUsable = function(id) return usable and id == spell, false end,
    }
    UnitCastingInfo = function() if casting then return "Dedicated Study", nil, nil, nil, nil, nil, nil, nil, spell end end
    UnitChannelInfo = function() end
    GetProfessions = function() return 1, 2, 3, fish, 5 end
    GetProfessionInfo = function(index)
        local rank = ranks[index]
        if index == fish and unknown then rank = secret end
        return names[index], nil, rank, caps[index], nil, nil, lines[index]
    end
    C_Container = { GetContainerNumFreeSlots = function(bag) if bag == 0 then return free, 0 end end }
    local tooltipSpell
    GameTooltip = {
        SetOwner = function(self, owner) self.owner = owner end, GetOwner = function(self) return self.owner end,
        ClearLines = function() tooltipSpell = nil end, SetSpellByID = function(_, id) tooltipSpell = id end,
        NumLines = function() return 1 end, Show = function() end, AddLine = function() end,
        Hide = function(self) self.owner = nil end,
    }

    local use = "Use Dedicated Study"
    WhatNowCharacter, quests, class = nil, {}, "WARRIOR"
    local event = boot()
    assert(hud() == use and not detailsShown(), "Auto can offer a learned ready solo study in a short visit")
    local icon = assert(namedFrame("WhatNowObjectiveIcon"))
    assert(icon.art.texture == texture and not namedFrame("WhatNowDirectionArrow"):IsShown())
    icon.scripts.OnEnter(icon)
    assert(tooltipSpell == spell)
    icon.scripts.OnLeave(icon)

    caps[4] = 75
    event("SKILL_LINES_CHANGED")
    assert(hud() ~= use, "Training the current lowest skill matters even though other skills have room")
    caps[4], ranks[1], caps[1] = 150, 75, 75
    event("SKILL_LINES_CHANGED")
    assert(hud() ~= use, "A capped lowest tie withholds the action")
    ranks[1], caps[1], unknown = 220, 300, true
    event("SKILL_LINES_CHANGED")
    assert(hud() ~= use, "Uncertain skills cannot authorize consuming the cooldown")
    unknown, fish = false, nil
    event("SKILL_LINES_CHANGED")
    assert(hud() == use, "A native empty slot is distinct from an unreadable skill")
    fish, restricted = 4, true
    event("SPELL_UPDATE_COOLDOWN")
    assert(hud() ~= use, "An unreadable ready clock withholds the action for a non-teleport class")
    restricted, usable = false, false
    event("SPELL_UPDATE_USABLE")
    assert(hud() ~= use)
    usable, inside = true, true
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() ~= use)
    inside, hardcore = false, true
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() ~= use)
    hardcore, knows = false, false
    event("SPELLS_CHANGED")
    assert(hud() ~= use)
    knows = true
    event("SPELLS_CHANGED")
    assert(hud() == use)
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() ~= use)
    SlashCmdList.WHATNOW("content pve")
    SlashCmdList.WHATNOW("goal gear")
    assert(hud() ~= use)
    SlashCmdList.WHATNOW("goal auto")
    SlashCmdList.WHATNOW("session 1")
    local daily = 953499
    day, quests = now + 54, {{ id = daily, title = "Synthetic daily hand-in", ready = true, map = 90001 }}
    event("QUEST_ACCEPTED", daily)
    local dailyKey = WhatNowCharacter.accepted[daily].key
    assert(hud() == "Turn in quest" and WhatNowCharacter.current == dailyKey, "A ready local daily retains priority")
    quests = {}
    event("QUEST_TURNED_IN", daily, 0, 0)
    local lastStart = assert(wake)
    assert(hud() == use and lastStart.at == now + 34 and WhatNowCharacter.current == dailyKey)
    now = lastStart.at
    lastStart.callback()
    assert(hud() ~= use, "A cast that no longer fits is withdrawn before the window ends")
    SlashCmdList.WHATNOW("session auto")
    assert(hud() == use)
    SlashCmdList.WHATNOW("pin")
    assert(WhatNowCharacter.pinned == "dedicated-study")

    local receipt = "dedicated-study:" .. GetServerTime()
    casting = true
    event("UNIT_SPELLCAST_START", "player", "synthetic-study", spell)
    assert(hud() == "Study in progress" and not WhatNowCharacter.progress[receipt])
    casting = false
    event("UNIT_SPELLCAST_INTERRUPTED", "player", "synthetic-study", spell)
    event("UNIT_SPELLCAST_SUCCEEDED", "party1", "synthetic-study", spell)
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "synthetic-other", 12345)
    assert(hud() == use and not WhatNowCharacter.progress[receipt])
    event("UNIT_SPELLCAST_SUCCEEDED", "player", "synthetic-study", spell)
    assert(hud() ~= use and not WhatNowCharacter.progress[receipt])
    start, duration = now, 82800
    event("SPELL_UPDATE_COOLDOWN")
    assert(WhatNowCharacter.progress[receipt].client and hud() ~= use and not WhatNowCharacter.pinned)
    local journal = WhatNowCharacter.progress[receipt].clientJournal
    assert(journal.action == "Used Dedicated Study" and not journal.item and ranks[4] == 75)

    now, day = day + 4, day + 86400
    event("QUEST_LOG_UPDATE")
    assert(hud() ~= use and wake.at == start + duration + 1, "The daily reset leaves the rolling cooldown intact")
    if arg[2] then
        boot(arg[2])
        assert(WhatNowCharacter.progress[receipt].client, "The predecessor preserves the observed use receipt")
    end
    event = boot()
    assert(hud() ~= use and not detailsShown())
    local expiry = assert(wake)
    now, start, duration = expiry.at, 0, 0
    expiry.callback()
    assert(hud() == use, "The current spell cooldown can wake a quiet routine")

    ranks, caps, free = {300, 300, 300, 300, 300}, {300, 300, 300, 300, 300}, 0
    event("SKILL_LINES_CHANGED")
    assert(hud() ~= use)
    free, fish = 1, nil
    event("BAG_UPDATE_DELAYED")
    assert(hud() ~= use, "All five ranks must agree before considering the random essence outcome")
    fish = 4
    event("SKILL_LINES_CHANGED")
    SlashCmdList.WHATNOW("goal gold")
    assert(hud() == use)
    SlashCmdList.WHATNOW("details")
    local purpose
    for _, object in ipairs(frames) do
        if type(object.text) == "string" and object.text:find("random Elemental Essences", 1, true) then purpose = true end
    end
    assert(purpose and not WhatNowCharacter.progress["dedicated-study"], "Purpose stays on request and repeats use separate receipts")
    WhatNowCharacter, quests, class = saved, oldQuests, oldClass
    for _, name in ipairs(globals) do _G[name] = old[name] end
    print("PASS Dedicated Study lowest skills, cast time, rolling cooldown, essence room, tooltip and rollback")
end

do
    local saved, oldQuests, oldLocale, oldCash = WhatNowCharacter, quests, GetLocale, GetMoney
    local oldProfessions, oldProfession = GetProfessions, GetProfessionInfo
    local oldTrade, oldItem, oldEquipped = C_TradeSkillUI, C_Item, GetInventoryItemLink
    local oldTime, oldTimers, oldHouse, oldAuction = GetTime, C_Timer, AuctionHouseFrame, C_AuctionHouse
    local oldTrainer, oldSteps, oldServices = C_Trainer, GetTrainerServiceStepIndex, GetNumTrainerServices
    local oldOffer, oldSkillLine, oldCost, oldTrainerEnum = GetTrainerServiceInfo, GetTrainerServiceSkillLine,
        GetTrainerServiceCost, Enum.TrainerType
    local recipes = {
        [17580] = { output = 13444, inputs = { [13463] = 3, [13467] = 2, [8925] = 1 } },
    }
    local first, second, alchemy = 7, 8, 290
    local tradeLinked, worn = true, true
    local coins, trainerPrice, availableService, trainerTitle = 300, 30, "unavailable", "Tailoring"
    local rocket = "|Hitem:10588|h[Goblin Rocket Helmet]|h"
    local bags = { [13494] = 1, [7068] = 1, [8925] = 1, [13463] = 1 }
    GetLocale, GetMoney = function() return "enUS" end, function() return coins end
    GetProfessions = function() return first, second end
    GetProfessionInfo = function(index)
        if index == 7 then return "Engineering", nil, 260, 300, nil, nil, 202 end
        if index == 8 then return "Alchemy", nil, alchemy, 300, nil, nil, 171 end
        if index == 9 then return "Mining", nil, 200, 225, nil, nil, 186 end
    end
    C_Item = setmetatable({
        GetItemCount = function(id) return bags[id] or 0 end,
        GetItemInfo = function(id)
            return id == rocket and "Goblin Rocket Helmet" or "Fixture item " .. tostring(id)
        end,
    }, { __index = oldItem })
    GetInventoryItemLink = function(unit, slot)
        if unit == "player" and slot == 1 and worn then return rocket end
    end
    C_TradeSkillUI = {
        IsTradeSkillLinked = function() return tradeLinked end,
        IsTradeSkillGuild = function() return false end,
        IsNPCCrafting = function() return false end,
        GetBaseProfessionInfo = function() return { professionID = 171 } end,
        IsRecipeInSkillLine = function(id, profession) return profession == 171 and recipes[id] ~= nil end,
        GetRecipeInfo = function() return { learned = true, disabled = false, craftable = false } end,
        GetRecipeSchematic = function(id)
            local recipe = recipes[id]
            local reagents = {}
            for item, quantity in pairs(recipe.inputs) do
                reagents[#reagents + 1] = { required = true, quantityRequired = quantity, reagents = {{ itemID = item }} }
            end
            return { outputItemID = recipe.output, quantityMin = 1, quantityMax = 1, reagentSlotSchematics = reagents }
        end,
    }
    Enum.TrainerType = { Pet = 9 }
    C_Trainer = { GetTrainerType = function() return 7 end }
    GetTrainerServiceStepIndex, GetNumTrainerServices = function() return 1 end, function() return 1 end
    GetTrainerServiceInfo = function() return "Fixture Apprentice", availableService end
    GetTrainerServiceSkillLine = function() return trainerTitle end
    GetTrainerServiceCost = function() return trainerPrice, true end

    local now, work = 1200, {}
    GetTime = function() return now end
    C_Timer = { After = function(delay, action) work[#work + 1] = { at = now + delay, action = action } end }
    local function pump(seconds)
        now = now + (seconds or 0)
        for turn = 1, 80 do
            local ready
            for index, job in ipairs(work) do
                if job.at <= now then ready = table.remove(work, index) break end
            end
            if not ready then return end
            assert(turn < 80, "The synthetic profession market must settle")
            ready.action()
        end
    end
    local function key(id, level)
        return {itemID = id, itemLevel = level or 5, itemSuffix = 0, battlePetSpeciesID = 0}
    end
    local bag = key(4238)
    local marketOpen, marketMode, priceItem, writes = false, "item", 13457, 0
    local buy = { itemKey = bag, IsVisible = function() return marketOpen and marketMode == "item" end }
    AuctionHouseFrame = {
        IsVisible = function() return marketOpen end,
        ItemBuyFrame = buy,
        CommoditiesBuyFrame = { GetItemID = function() return priceItem end, BuyDisplay = { resultsLoaded = true },
            IsVisible = function() return marketOpen and marketMode == "commodity" end },
    }
    local function row(resultKey, price, selfOwned, accountOwned)
        return { itemKey = resultKey, quantity = 1, buyoutAmount = price, containsOwnerItem = selfOwned == true,
            containsAccountItem = accountOwned == true }
    end
    local listings = { row(bag, 20, true), row(bag, 30, false, true), row(key(4238, 6), 40),
        row(bag, nil), row(bag, 200) }
    local function write() writes = writes + 1 end
    C_AuctionHouse = {
        GetNumItemSearchResults = function() return #listings end,
        GetItemSearchResultInfo = function(_, index) return listings[index] end,
        GetNumCommoditySearchResults = function(id) if id == priceItem then return 2 end end,
        GetCommoditySearchResultInfo = function(id, index)
            return { itemID = id, unitPrice = index == 1 and 10 or 175, quantity = 1,
                numOwnerItems = index == 1 and 1 or 0, containsOwnerItem = index == 1, containsAccountItem = index == 1 }
        end,
        SendSearchQuery = write, PlaceBid = write, StartCommoditiesPurchase = write, ConfirmCommoditiesPurchase = write,
    }
    local function visibleText(phrase)
        for _, object in ipairs(frames) do
            if object.kind == "FontString" and object.text and object.text:find(phrase, 1, true) then
                local parent = object
                while parent and parent ~= UIParent and parent:IsShown() do parent = parent.parent end
                if parent == UIParent then return true end
            end
        end
    end

    quests, WhatNowCharacter = {}, nil
    local update = boot()
    local function run(name, ...)
        update(name, ...)
        pump(0)
    end
    pump(0)
    local plan, planFunction = nil, app.Planner.plan
    app.Planner.plan = function(...)
        plan = planFunction(...)
        return plan
    end
    local stock = { id = 17580, output = 13444, target = 4, key = "retained-stock:1" }
    WhatNowCharacter.craft = stock
    SlashCmdList.WHATNOW("profession tailoring")
    assert(hud() == "Keep professions" and not detailsShown())
    SlashCmdList.WHATNOW("details")
    assert(visibleText("Equipped Goblin Rocket Helmet requires Engineering 235.")
        and visibleText("Your saved craft uses this profession.") and visibleText("Alchemy 290/300"),
        "The player needs the actual worn and saved-craft costs of replacing either full profession slot")
    run("TRAINER_SHOW")
    assert(visibleText("30 copper for the first rank.") and not plan.reservations.cash,
        "The listed first rank can inform a comparison while the trainer is unavailable")
    trainerTitle = "Blacksmithing"
    run("TRAINER_UPDATE")
    assert(not visibleText("30 copper for the first rank."))
    run("TRADE_SKILL_SHOW")
    assert(not visibleText("Recipes seen in your profession include Major Mana Potion"))
    tradeLinked = false
    run("TRADE_SKILL_DATA_SOURCE_CHANGED")
    assert(visibleText("Recipes seen in your profession include Major Mana Potion"))
    run("TRADE_SKILL_CLOSE")
    assert(visibleText("Recipes seen in your profession include Major Mana Potion"))
    alchemy, worn = 291, false
    run("SKILL_LINES_CHANGED")
    assert(visibleText("Alchemy 291/300") and not visibleText("Recipes seen in your profession include Major Mana Potion")
        and not visibleText("Goblin Rocket Helmet"))

    marketOpen = true
    run("AUCTION_HOUSE_SHOW")
    assert(not visibleText("200 copper"))
    run("ITEM_SEARCH_RESULTS_UPDATED", bag)
    assert(visibleText("Linen Bag for 200 copper in the open Auction House listing")
        and not plan.reservations.cash and WhatNowCharacter.craft == stock and hud() == "Keep professions")
    SlashCmdList.WHATNOW("materialbudget 225")
    assert(visibleText("fits your material cap and protected funds"))
    SlashCmdList.WHATNOW("reserve 101")
    assert(visibleText("cash reserve and any outstanding fare leave too little"))
    SlashCmdList.WHATNOW("reserve 0")
    buy.itemKey = key(4240)
    pump(1)
    assert(not visibleText("200 copper"))
    buy.itemKey = bag
    run("ITEM_SEARCH_RESULTS_ADDED", key(4238, 6))
    assert(not visibleText("200 copper"), "Different item keys supply no price even for the same base ID")
    run("ITEM_SEARCH_RESULTS_UPDATED", bag)
    assert(visibleText("200 copper"))
    pump(31)
    assert(not visibleText("200 copper"), "Old listing evidence expires while the panel stays open")

    second, marketMode, trainerTitle = 9, "commodity", "Alchemy"
    run("SKILL_LINES_CHANGED")
    SlashCmdList.WHATNOW("profession alchemy")
    run("COMMODITY_SEARCH_RESULTS_UPDATED", 13457)
    assert(visibleText("Alchemy 290 and its recipe item.") and visibleText("You carry the recipe item.")
        and visibleText("carried materials cover one craft") and visibleText("Greater Fire Protection Potion for 175 copper")
        and not plan.reservations.cash)
    bags[13457] = 1
    run("BAG_UPDATE_DELAYED")
    assert(visibleText("Greater Fire Protection Potion already available in your bags") and not visibleText("175 copper"))
    SlashCmdList.WHATNOW("keep 13457 1")
    assert(visibleText("175 copper"), "A protected potion cannot serve as available output for the comparison")
    marketOpen = false
    run("AUCTION_HOUSE_CLOSED")
    assert(not visibleText("175 copper") and not visibleText("already available in your bags"))
    second = nil
    SlashCmdList.WHATNOW("trainingbudget 30")
    run("SKILL_LINES_CHANGED")
    assert(hud() == "Check trainer" and not plan.reservations.cash,
        "A previously listed but unavailable training offer does not create a reservation")
    availableService = "available"
    run("TRAINER_UPDATE")
    assert(hud() == "Learn Alchemy" and plan.reservations.cash == 30)

    WhatNowCharacter.progress["retained-existing-progress"] = { client = true }
    if arg[2] then
        boot(arg[2])
        pump(0)
        assert(WhatNowCharacter.craft == stock and WhatNowCharacter.prefs.professionFocus == "alchemy"
            and WhatNowCharacter.progress["retained-existing-progress"].client)
    end
    boot()
    pump(0)
    assert(WhatNowCharacter.craft == stock and not detailsShown() and writes == 0)

    WhatNowCharacter, quests, GetLocale, GetMoney = saved, oldQuests, oldLocale, oldCash
    GetProfessions, GetProfessionInfo = oldProfessions, oldProfession
    C_TradeSkillUI, C_Item, GetInventoryItemLink = oldTrade, oldItem, oldEquipped
    GetTime, C_Timer, AuctionHouseFrame, C_AuctionHouse = oldTime, oldTimers, oldHouse, oldAuction
    C_Trainer, GetTrainerServiceStepIndex, GetNumTrainerServices = oldTrainer, oldSteps, oldServices
    GetTrainerServiceInfo, GetTrainerServiceSkillLine, GetTrainerServiceCost, Enum.TrainerType =
        oldOffer, oldSkillLine, oldCost, oldTrainerEnum
    print("PASS primary profession comparison, retained dependencies, current alternatives and rollback")
end

do
    local savedState, savedQuests, savedLog, savedMap = WhatNowCharacter, quests, C_QuestLog, C_Map
    local savedLevel, savedCombat, savedTimer = UnitLevel, combat, C_Timer
    local level, observed = 59, 0
    UnitLevel = function() return level end
    C_Map = setmetatable({
        GetBestMapForUnit = function() return 90001 end,
        GetPlayerMapPosition = function() return { GetXY = function() return 0.4, 0.5 end } end,
    }, { __index = savedMap })
    C_QuestLog = setmetatable({
        GetNumQuestLogEntries = function()
            observed = observed + 1
            return #quests, #quests
        end,
        GetNextWaypoint = function(id) return questByID(id).map, 0.4, 0.5 end,
        GetRequiredMoney = function() return 0 end,
    }, { __index = savedLog })
    local legacy = app.State.open(nil)
    legacy.prefs.goal, legacy.prefs.content, legacy.prefs.cashReserve = "quests", "pve", 15
    legacy.progress["existing:done"] = { client = true }
    legacy.flight = { intent = "existing:goal", allowance = 50, spent = 3, totalSpent = 8 }
    WhatNowCharacter, quests = legacy, {{ id = 943021, title = "Synthetic hand-in", map = 90001, ready = true }}
    local event = boot(nil, nil, true)
    event("QUEST_LOG_UPDATE")
    assert(WhatNowCharacter == legacy and observed == 0 and not namedFrame("WhatNowGuidance")
        and not frames[1].events.QUEST_LOG_UPDATE, "Below the cap, WhatNow leaves saves and gameplay alone")
    SlashCmdList.WHATNOW("settings")
    assert(messages[#messages]:find("Available at level 60", 1, true))
    assert(readDiagnostic():find("level=59/60", 1, true))

    level = secret
    event = boot(nil, nil, true)
    assert(readDiagnostic():find("level=unknown", 1, true))
    assert(not namedFrame("WhatNowWelcome") and observed == 0)
    local delayed
    C_Timer = { After = function(_, action) delayed = action end }
    event("PLAYER_LEVEL_UP", 60)
    assert(delayed and not namedFrame("WhatNowWelcome"), "Wait for the current player level to become readable")
    level, combat = 60, true
    event("UNIT_LEVEL", "target")
    assert(not namedFrame("WhatNowWelcome"))
    delayed()
    C_Timer = savedTimer
    assert(not namedFrame("WhatNowWelcome") and observed == 0, "The welcome waits while the character is in combat")
    combat = false
    event("PLAYER_REGEN_ENABLED")
    local welcome = assert(namedFrame("WhatNowWelcome"))
    assert(welcome:IsShown() and not namedFrame("WhatNowGuidance") and observed == 0)
    local greeting
    for _, control in ipairs(frames) do
        if control.text == "Congratulations on level 60!" then greeting = control end
    end
    assert(greeting and greeting.parent:IsShown())
    local function welcomeButton(label)
        for _, control in ipairs(frames) do
            local parent = control.parent
            if control.text == label and control.scripts.OnClick and parent
                and (parent == welcome or (parent.parent == welcome and parent:IsShown())) then
                return control
            end
        end
        error("Welcome button missing: " .. label)
    end
    welcomeButton("Continue").scripts.OnClick()
    assert(not welcomeButton("Quests").enabled and not welcomeButton("PvE").enabled, "The welcome prefills existing choices")
    welcomeButton("PvP").scripts.OnClick()
    welcomeButton("Auto").scripts.OnClick()
    welcomeButton("Back").scripts.OnClick()
    welcomeButton("Continue").scripts.OnClick()
    assert(not welcomeButton("Auto").enabled and not welcomeButton("PvP").enabled
        and WhatNowCharacter.prefs.goal == "quests" and WhatNowCharacter.prefs.content == "pve")
    welcomeButton("Later").scripts.OnClick()
    event("PLAYER_CONTROL_GAINED")
    assert(not welcome:IsShown() and not WhatNowCharacter.onboardingComplete and observed == 0)
    SlashCmdList.WHATNOW("")
    welcomeButton("Continue").scripts.OnClick()
    welcomeButton("Both").scripts.OnClick()
    welcomeButton("Start WhatNow").scripts.OnClick()
    assert(not welcome:IsShown() and WhatNowCharacter.onboardingComplete and WhatNowCharacter.prefs.goal == "quests"
        and not WhatNowCharacter.prefs.content and WhatNowCharacter.prefs.cashReserve == 15 and observed > 0)
    assert(hud() == "Turn in quest" and not detailsShown(), "The configured guide should start at the ready hand-in. Got " .. hud())
    assert(WhatNowCharacter.progress["existing:done"].client and WhatNowCharacter.flight.spent == 3
        and WhatNowCharacter.flight.totalSpent == 8)
    event = boot(nil, nil, true)
    assert(not namedFrame("WhatNowWelcome") and hud() == "Turn in quest" and not detailsShown())
    level = 59
    event("UNIT_LEVEL", "player")
    assert(not namedFrame("WhatNowGuidance"):IsShown())
    level = 60
    event("UNIT_LEVEL", "player")
    assert(namedFrame("WhatNowGuidance"):IsShown() and not namedFrame("WhatNowWelcome"))

    WhatNowCharacter = nil
    event = boot(nil, nil, true)
    welcome = assert(namedFrame("WhatNowWelcome"))
    welcomeButton("Continue").scripts.OnClick()
    assert(not welcomeButton("Auto").enabled and not welcomeButton("Both").enabled)
    welcomeButton("Start WhatNow").scripts.OnClick()
    assert(WhatNowCharacter.onboardingComplete and not WhatNowCharacter.prefs.goal and not WhatNowCharacter.prefs.content)
    assert(hud() == "Turn in quest" and not detailsShown())

    WhatNowCharacter, quests, C_QuestLog, C_Map = savedState, savedQuests, savedLog, savedMap
    UnitLevel, combat, C_Timer = savedLevel, savedCombat, savedTimer
    print("PASS cap-only activation, delayed first-use welcome, persistent choices, quiet reload and untouched progress")
end

do
    local savedState, savedQuests, savedMap, savedLog = WhatNowCharacter, quests, C_Map, C_QuestLog
    local savedFacing, savedTimer, savedParty, savedLocale = GetPlayerFacing, C_Timer, GetNumGroupMembers, GetLocale
    local savedFrequency, savedName = Enum.QuestFrequency, C_Item.GetItemNameByID
    local localQuest = { id = 943002, title = "Synthetic mapped work", ready = false, map = 90001 }
    local facing, map, x, y = nil, 90001, 0.4, 0.5
    GetPlayerFacing = function() return facing end
    GetNumGroupMembers = function() return 0 end
    GetLocale = function() return "enUS" end
    Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2 }
    C_Map = setmetatable({
        GetBestMapForUnit = function() return map end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        HasUserWaypoint = function() return waypoint end,
    }, { __index = savedMap })
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local info = savedLog.GetInfo(index)
            info.frequency = 0
            return info
        end,
        GetNextWaypoint = function(id) return questByID(id).map, 0.6, 0.5 end,
    }, { __index = savedLog })
    local sample
    C_Timer = { NewTicker = function(_, tick)
        sample = tick
        return { Cancel = function() sample = nil end }
    end }

    WhatNowCharacter, quests = nil, {localQuest}
    local event = boot()
    local character = WhatNowCharacter
    local arrow = assert(namedFrame("WhatNowDirectionArrow"))
    local card = assert(namedFrame("WhatNowGuidance"))
    local cardAnchor = card.points.CENTER
    assert(arrow.parent == UIParent and arrow.points.TOP and arrow.width >= 54,
        "The verified waypoint arrow must be anchored independently from the guidance card")
    assert(hud() == "Go to destination" and not detailsShown())

    arrow.scripts.OnDragStart(arrow)
    local arrowAnchor = arrow.points.TOP
    event("QUEST_LOG_UPDATE")
    assert(arrow.moving and arrow.points.TOP == arrowAnchor, "A routine refresh must respect an arrow drag")
    arrow.centerX, arrow.centerY = 615, 425
    arrow.scripts.OnDragStop(arrow)
    assert(not arrow.moving and character.prefs.arrowX == 135 and character.prefs.arrowY == 125)
    assert(arrow.points.CENTER[3] == 135 and arrow.points.CENTER[4] == 125 and card.points.CENTER == cardAnchor)
    event = boot()
    character = WhatNowCharacter
    arrow, card = assert(namedFrame("WhatNowDirectionArrow")), assert(namedFrame("WhatNowGuidance"))
    assert(arrow.points.CENTER[3] == 135 and arrow.points.CENTER[4] == 125)
    assert(card.points.CENTER[3] == 0 and card.points.CENTER[4] == -165 and arrow:IsShown())
    SlashCmdList.WHATNOW("settings")
    local function visibleButton(label)
        for _, current in ipairs(frames) do
            if current.kind == "Button" and current.text == label and current.enabled then
                local owner = current
                while owner ~= UIParent and owner and owner:IsShown() do owner = owner.parent end
                if owner == UIParent then return current end
            end
        end
    end
    local travelTab = assert(visibleButton("Travel"))
    travelTab.scripts.OnClick(travelTab)
    local resetArrow = assert(visibleButton("Reset position"))
    resetArrow.scripts.OnClick(resetArrow)
    SlashCmdList.WHATNOW("details")
    SlashCmdList.WHATNOW("details")
    assert(character.prefs.arrowX == nil and character.prefs.arrowY == nil and arrow.points.TOP[4] == -126)
    assert(card.points.CENTER[4] == -165 and not detailsShown())
    print("PASS floating waypoint arrow moves and resets independently across reloads")

    local pointer
    for _, object in ipairs(frames) do
        if object.kind == "Texture" and object.parent == arrow then pointer = object break end
    end
    assert(pointer and pointer.texture == "Interface\\AddOns\\WhatNow\\Media\\Waypoint.tga",
        "Use the faceted waypoint artwork")
    local media = assert(io.open(root .. "/Media/Waypoint.tga", "rb"), "The ZIP must include its waypoint artwork")
    media:close()
    assert(arrow:IsShown() and math.abs(pointer.rotation + math.pi / 2) < 0.001)
    facing = math.pi / 2
    arrow.scripts.OnUpdate(arrow, 0.2)
    assert(math.abs(pointer.rotation + math.pi) < 0.001,
        "An eastward destination is behind a west-facing player")
    assert(select(2, hud()) == "Synthetic zone 90001")
    facing = secret
    arrow.scripts.OnUpdate(arrow, 0.2)
    assert(select(2, hud()):match("^E  ") and math.abs(pointer.rotation + math.pi / 2) < 0.001)
    y = 0.48
    event("PLAYER_STARTED_MOVING")
    sample()
    assert(select(2, hud()):match("^E  ") and math.cos(pointer.rotation) < -0.025,
        "Movement inside the same compass band changes the displayed angle")
    x, y = 0.6, 0.5
    sample()
    assert(not arrow:IsShown() and not character.progress[character.current], "Arrival ends only the travel cue")
    event("PLAYER_STOPPED_MOVING")

    local savedVector, savedTypes = CreateVector2D, Enum.UIMapType
    Enum.UIMapType = { Zone = 3, Dungeon = 4 }
    CreateVector2D = function(u, v) return { GetXY = function() return u, v end } end
    local world, targetType, offset, translate = 0, Enum.UIMapType.Zone, 260, "exact"
    local transformations = 0
    C_Map.GetMapInfo = function(id)
        return { mapID = id, mapType = id == 90002 and targetType or Enum.UIMapType.Zone, name = "Synthetic zone " .. id }
    end
    C_Map.GetMapWorldSize = function(id)
        if id == 90002 then return 500, 500 end
        return 1000, 1000
    end
    C_Map.GetWorldPosFromMapPos = function(id, point)
        transformations = transformations + 1
        local u, v = point:GetXY()
        if id == 90002 then return world, CreateVector2D(-10250 - v * 500, 1500 - offset - u * 500) end
        return 0, CreateVector2D(-10000 - v * 1000, 1500 - u * 1000)
    end
    C_Map.GetMapPosFromWorldPos = function(continent, point, id)
        assert(continent == 0 and id == 90001)
        if translate == "restricted" then return id, secret end
        local north, west = point:GetXY()
        if translate == "wrong map" then return 90003, CreateVector2D(0.56, 0.5) end
        if translate == "inconsistent" then north = north + 25 end
        return id, CreateVector2D((1500 - west) / 1000, (-10000 - north) / 1000)
    end
    localQuest.map, x, y = 90002, 0.4, 0.5
    local key, ledger = character.current, character.flight
    ledger.spent, ledger.totalSpent = 3, 9
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Go to destination" and arrow:IsShown() and select(2, hud()) == "E  Synthetic zone 90002",
        "The verified nearby point should supply a bearing when its UI map differs")
    assert(not detailsShown() and character.current == key and character.flight == ledger and not ledger.reservation)
    SlashCmdList.WHATNOW("details")
    local hasBearingReason
    for _, control in ipairs(frames) do
        if type(control.text) == "string" and control.text:find("straight-line bearing", 1, true) then
            hasBearingReason = true
        end
    end
    assert(detailsShown() and hasBearingReason)
    SlashCmdList.WHATNOW("details")
    event("PLAYER_STARTED_MOVING")
    local observations = transformations
    y = 0.45
    sample()
    assert(arrow:IsShown() and math.cos(pointer.rotation) < -0.025 and transformations == observations,
        "During ordinary movement the arrow reuses the validated local point")
    x, y = 0.56, 0.5
    sample()
    assert(hud() == "Do quest objectives" and not arrow:IsShown() and not character.progress[key])
    x = 0.6
    sample()
    assert(arrow:IsShown() and select(2, hud()):match("^W  "))
    x = 0.2
    sample()
    assert(hud() == "Check route" and not arrow:IsShown(), "Leaving local range must recheck the route")
    event("PLAYER_STOPPED_MOVING")

    x = 0.4
    for _, failure in ipairs({ "restricted", "wrong map", "inconsistent" }) do
        translate = failure
        event("QUEST_LOG_UPDATE")
        assert(hud() == "Check route" and not arrow:IsShown(), failure)
    end
    translate, world = "exact", 1
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check route" and not arrow:IsShown(), "Matching numbers across continents are insufficient")
    world, targetType = 0, Enum.UIMapType.Dungeon
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check route" and not arrow:IsShown(), "An instance UI map cannot supply a projected outdoor bearing")
    targetType, offset = Enum.UIMapType.Zone, 1000
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check route" and not arrow:IsShown(), "A point outside the current map must not be clamped")
    offset = 260
    event("QUEST_LOG_UPDATE")
    assert(arrow:IsShown())

    local taxi, taxiMap, taxiFare, clock = C_TaxiMap, GetTaxiMapID, TaxiNodeCost, GetServerTime
    C_Map.GetMapInfoAtPosition = C_Map.GetMapInfo
    GetTaxiMapID = function() return 90002 end
    TaxiNodeCost = function() return 4 end
    C_TaxiMap = { GetAllTaxiNodes = function()
        return {
            { nodeID = 90101, name = "Synthetic departure", state = Enum.FlightPathState.Current },
            { nodeID = 90102, name = "Synthetic landing", state = Enum.FlightPathState.Reachable, slotIndex = 2,
                isMapLayerTransition = false, useSpecialIcon = false, position = CreateVector2D(0.6, 0.5) },
        }
    end }
    event("TAXIMAP_OPENED")
    assert(hud() == "Take flight" and ledger.reservation.fare == 4 and not arrow:IsShown(),
        "A usable native flight keeps its normal travel and fare checks")
    event("TAXIMAP_CLOSED")
    assert(arrow:IsShown() and not ledger.reservation)
    C_TaxiMap, GetTaxiMapID, TaxiNodeCost, C_Map.GetMapInfoAtPosition = taxi, taxiMap, taxiFare, nil

    GetServerTime = function() return 1796861800 end
    localQuest.ready = true
    SlashCmdList.WHATNOW("session 10")
    assert(hud() == "Check route" and not arrow:IsShown(), "Coordinate compatibility does not prove time for a hand-in")
    SlashCmdList.WHATNOW("session auto")
    localQuest.ready, GetServerTime = false, clock
    map, x = 90002, 0.7
    event("PLAYER_MAP_CHANGED", 90001, 90002)
    assert(arrow:IsShown() and select(2, hud()):match("^W  ") and not character.progress[key],
        "The map-change event must refresh the current geometry even while stationary")
    assert(ledger.spent == 3 and ledger.totalSpent == 9 and not ledger.reservation)
    quests = {}
    event("QUEST_TURNED_IN", localQuest.id, 0)
    assert(character.progress[key] and character.progress[key].client, "A native receipt still completes the quest")
    CreateVector2D, Enum.UIMapType = savedVector, savedTypes
    C_Map.GetMapInfo, C_Map.GetMapWorldSize, C_Map.GetWorldPosFromMapPos, C_Map.GetMapPosFromWorldPos = nil, nil, nil, nil
    print("PASS compatible outdoor map points guide a nearby destination and revalidate at the map and range boundaries")

    map, x, y = 1446, 0.52, 0.42
    local sticky = { id = 4504, title = "Super Sticky", ready = false }
    local item = "Super Sticky Tar"
    C_Item.GetItemNameByID = function(id)
        if id == 11834 then return "Super Sticky Tar" end
        if savedName then return savedName(id) end
    end
    C_QuestLog.GetQuestObjectives = function(id)
        if id == sticky.id then
            return {{ type = "item", text = item .. ": 2/12", numFulfilled = 2, numRequired = 12, finished = false }}
        end
    end
    WhatNowCharacter, quests = nil, {sticky}
    event = boot()
    arrow = assert(namedFrame("WhatNowDirectionArrow"))
    assert(hud() == "Reach zone road" and select(2, hud()):match("Road to Un'Goro") and arrow:IsShown())
    x, y = 0.276, 0.542
    event("ZONE_CHANGED")
    assert(hud() == "Follow zone road" and not arrow:IsShown())
    map, x, y = 1449, 0.6, 0.49
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Go to destination" and select(2, hud()):match("Lakkari Tar Pits"))
    sticky.map = 1449
    event("QUEST_LOG_UPDATE")
    assert(select(2, hud()) == "Synthetic zone 1449" and not arrow:IsShown(), "A usable native point wins")
    sticky.map, item = nil, "Different objective"
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Check quest log" and not arrow:IsShown())
    sticky.ready = true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Reach zone road" and select(2, hud()):match("Road to Tanaris") and arrow:IsShown())
    waypoint = true
    event("USER_WAYPOINT_UPDATED")
    assert(hud() == "Map marker active" and not arrow:IsShown())
    waypoint, map = false, 1446
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Go to destination" and select(2, hud()):match("Tran'rek") and arrow:IsShown())
    arrow.scripts.OnDragStart(arrow)
    combat = true
    event("PLAYER_REGEN_DISABLED")
    assert(hud() == "Waiting" and not arrow:IsShown() and not arrow.moving, "Suspending guidance ends the arrow drag")
    combat = false
    event("PLAYER_REGEN_ENABLED")
    assert(arrow:IsShown())
    event("PLAYER_LEAVING_WORLD")
    assert(not arrow:IsShown())
    WhatNowCharacter, quests, C_Map, C_QuestLog = savedState, savedQuests, savedMap, savedLog
    GetPlayerFacing, C_Timer, GetNumGroupMembers, GetLocale = savedFacing, savedTimer, savedParty, savedLocale
    C_Item.GetItemNameByID, Enum.QuestFrequency = savedName, savedFrequency
    print("PASS endgame quest arrows, direction changes, both Super Sticky road approaches and ownership")
end

do
    local savedState, savedQuests, savedMap, savedLog = WhatNowCharacter, quests, C_Map, C_QuestLog
    local savedWorldMap, savedMinimap, savedMiniAPI, savedCVars = WorldMapFrame, MinimapCluster, C_Minimap, C_CVar
    local savedTooltip = GameTooltip
    local savedProvider, savedMixins = MapCanvasDataProviderMixin, CreateFromMixins
    local savedFacing, savedTimer, savedGroup, savedFrequency = GetPlayerFacing, C_Timer, GetNumGroupMembers, Enum.QuestFrequency
    local mapID, x, targetX, y, targetY = 90001, 0.4, 0.6, 0.5, 0.5
    local shownMap, minimapID, radius = mapID, mapID, 320
    local rotate, facing, manualPin = false, nil, false
    local writes, sample = 0, nil
    C_Map = setmetatable({
        GetBestMapForUnit = function() return mapID end,
        GetMapInfo = function() return { name = "Synthetic waypoint zone" } end,
        GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end,
        HasUserWaypoint = function() return manualPin end,
        SetUserWaypoint = function() writes = writes + 1 end,
        ClearUserWaypoint = function() writes = writes + 1 end,
    }, { __index = savedMap })
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local info = savedLog.GetInfo(index)
            info.frequency = 0
            return info
        end,
        GetNextWaypoint = function() return mapID, targetX, targetY end,
    }, { __index = savedLog })
    C_Minimap = { GetViewRadius = function() return radius end, GetUiMapID = function() return minimapID end }
    C_CVar = { GetCVarBool = function(name) assert(name == "rotateMinimap") return rotate end }
    C_Timer = { NewTicker = function(_, tick)
        sample = tick
        return { Cancel = function() sample = nil end }
    end }
    GetPlayerFacing = function() return facing end
    GetNumGroupMembers = function() return 0 end
    Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2 }
    WorldMapFrame = nil
    local minimap = frame("Minimap", nil, UIParent)
    minimap:SetSize(160, 160)
    MinimapCluster = { MinimapContainer = { Minimap = minimap } }
    local tooltip = frame("Tooltip")
    function tooltip:SetOwner(owner) self.owner = owner end
    function tooltip:GetOwner() return self.owner end
    function tooltip:ClearLines() self.lines = {} end
    function tooltip:AddLine(text) self.lines[#self.lines + 1] = text end
    tooltip:Hide()
    GameTooltip = tooltip

    WhatNowCharacter, quests = nil, {{ id = 953011, title = "Synthetic map target", map = mapID, ready = false }}
    local event = boot()
    local arrow = assert(namedFrame("WhatNowDirectionArrow"))
    local distance
    for _, object in ipairs(frames) do
        if object.parent == arrow and object.kind == "FontString" then distance = object end
    end
    assert(distance and distance.text == "200 yd", "Show the verified distance below the floating arrow")
    assert(distance.points.TOP[1] == arrow and distance.points.TOP[2] == "BOTTOM" and arrow.clampInsets[4] < 0)
    local miniPin = assert(namedFrame("WhatNowMinimapWaypoint"), "Plot the active approach on the minimap")
    local driver = miniPin.parent
    local function updateMini() driver.scripts.OnUpdate(driver, 0.2) end
    local function at(pin, parent, anchor, x, y)
        local point = pin.points.CENTER
        return pin:IsShown() and point[1] == parent and point[2] == anchor
            and math.abs(point[3] - x) < 0.01 and math.abs(point[4] - y) < 0.01
    end
    assert(hud() == "Go to destination" and arrow:IsShown() and not detailsShown())
    assert(at(miniPin, minimap, "CENTER", 50, 0))

    local canvas = frame("MapCanvas", nil, UIParent)
    local shown = frame("WorldMapFrame", nil, UIParent)
    canvas:SetSize(800, 500)
    shown:Hide()
    shown.GetMapID, shown.GetCanvas = function() return shownMap end, function() return canvas end
    local provider
    shown.AddDataProvider = function(self, added)
        assert(not provider, "Attach one provider")
        provider = added
        added:OnAdded(self)
    end
    MapCanvasDataProviderMixin = {
        OnAdded = function(self, map) self.map = map end,
        GetMap = function(self) return self.map end,
        OnMapChanged = function(self) self:RefreshAllData() end,
    }
    CreateFromMixins = function(mixin) return setmetatable({}, { __index = mixin }) end
    WorldMapFrame = shown
    for _, object in ipairs(frames) do
        if object.events.ADDON_LOADED then object.scripts.OnEvent(object, "ADDON_LOADED", "Blizzard_WorldMap") end
    end
    assert(provider and not namedFrame("WhatNowWorldWaypoint"), "Register a late-loading world map and defer drawing")
    shown:Show()
    provider:RefreshAllData(true)
    local worldPin = assert(namedFrame("WhatNowWorldWaypoint"))
    assert(at(worldPin, canvas, "TOPLEFT", 480, -250))
    local function hover(pin)
        assert(pin.mouseClicks == false and pin.mouseMotion == true, "Map pins must preserve the underlying click targets")
        pin.scripts.OnEnter(pin)
        assert(tooltip:IsShown() and tooltip.owner == pin)
    end
    assert(not tooltip:IsShown())
    hover(worldPin)
    assert(tooltip.text == "Synthetic waypoint zone" and tooltip.lines[1] == "Do quest objectives"
        and tooltip.lines[2] == "Synthetic map target")
    worldPin.scripts.OnLeave(worldPin)
    assert(not tooltip:IsShown())
    event("QUEST_LOG_UPDATE")
    assert(not tooltip:IsShown(), "A planner refresh must not reopen a dismissed marker tooltip")
    hover(worldPin)
    shown:Hide()
    provider:OnHide()
    assert(not tooltip:IsShown() and not worldPin:IsShown())
    shown:Show()
    provider:RefreshAllData(true)
    hover(worldPin)
    tooltip:SetOwner(UIParent)
    worldPin.scripts.OnLeave(worldPin)
    assert(tooltip:IsShown() and tooltip.owner == UIParent, "Leaving a pin must preserve a different owner's tooltip")
    tooltip:Hide()
    canvas:SetSize(400, 250)
    provider:OnCanvasSizeChanged()
    assert(at(worldPin, canvas, "TOPLEFT", 240, -125))
    shownMap = 90002
    provider:OnMapChanged()
    assert(not worldPin:IsShown())
    shownMap = mapID
    provider:OnMapChanged()
    assert(at(worldPin, canvas, "TOPLEFT", 240, -125))
    local media = assert(io.open(root .. "/Media/Destination.tga", "rb"), "The ZIP must contain the map pin texture")
    media:close()

    event("PLAYER_STARTED_MOVING")
    x = 0.45
    sample()
    assert(at(miniPin, minimap, "CENTER", 37.5, 0), "Movement along the same bearing changes the pin distance")
    assert(distance.text == "150 yd", "Movement on a fixed bearing updates the yard reading")
    hover(miniPin)
    assert(tooltip.text == "Synthetic waypoint zone" and tooltip.lines[2] == "Synthetic map target")
    radius = 120
    updateMini()
    assert(not miniPin:IsShown() and worldPin:IsShown() and not tooltip:IsShown() and distance.text == "150 yd")
    radius, rotate, facing = 300, true, math.pi / 2
    updateMini()
    assert(at(miniPin, minimap, "CENTER", 0, -40), "Rotate the minimap position with the player")
    facing = secret
    updateMini()
    assert(not miniPin:IsShown())
    rotate, minimapID = false, 90002
    updateMini()
    assert(not miniPin:IsShown(), "A different minimap frame cannot display this pin")
    minimapID = mapID
    updateMini()
    assert(at(miniPin, minimap, "CENTER", 40, 0))

    hover(worldPin)
    targetX, quests[1].title = 0.65, "Synthetic replacement objective"
    event("QUEST_LOG_UPDATE")
    assert(at(worldPin, canvas, "TOPLEFT", 260, -125) and at(miniPin, minimap, "CENTER", 160 / 3, 0))
    assert(distance.text == "200 yd" and tooltip.lines[2] == "Synthetic replacement objective")
    x = targetX
    sample()
    assert(not worldPin:IsShown() and not miniPin:IsShown() and not driver:IsShown() and not arrow:IsShown(),
        "Arrival withdraws all three indications without completing the quest")
    assert(distance.text == "" and not tooltip:IsShown())
    assert(not WhatNowCharacter.progress[WhatNowCharacter.current])

    x = 0.45
    event("QUEST_LOG_UPDATE")
    assert(worldPin:IsShown() and miniPin:IsShown())
    x = secret
    sample()
    assert(not arrow:IsShown() and distance.text == "", "Restricted position cannot keep a stale distance")
    x = 0.45
    event("QUEST_LOG_UPDATE")
    hover(worldPin)
    manualPin = true
    event("USER_WAYPOINT_UPDATED")
    assert(hud() == "Map marker active" and not worldPin:IsShown() and not miniPin:IsShown() and writes == 0
        and not tooltip:IsShown() and distance.text == "")
    manualPin = false
    event("USER_WAYPOINT_UPDATED")
    assert(worldPin:IsShown() and miniPin:IsShown())
    combat = true
    event("PLAYER_REGEN_DISABLED")
    assert(not worldPin:IsShown() and not miniPin:IsShown())
    combat = false
    event("PLAYER_REGEN_ENABLED")
    assert(worldPin:IsShown() and miniPin:IsShown())
    SlashCmdList.WHATNOW("pause")
    assert(hud() == "Paused" and not worldPin:IsShown() and not miniPin:IsShown() and writes == 0)
    SlashCmdList.WHATNOW("pause")
    assert(worldPin:IsShown() and miniPin:IsShown())
    event("PLAYER_LEAVING_WORLD")
    assert(not worldPin:IsShown() and not miniPin:IsShown())

    WhatNowCharacter, quests, C_Map, C_QuestLog = savedState, savedQuests, savedMap, savedLog
    WorldMapFrame, MinimapCluster, C_Minimap, C_CVar = savedWorldMap, savedMinimap, savedMiniAPI, savedCVars
    GameTooltip = savedTooltip
    MapCanvasDataProviderMixin, CreateFromMixins = savedProvider, savedMixins
    GetPlayerFacing, C_Timer, GetNumGroupMembers, Enum.QuestFrequency = savedFacing, savedTimer, savedGroup, savedFrequency
    print("PASS world-map and minimap pins share the live approach and preserve the player's waypoint")
    print("PASS live waypoint yards and hover details follow the current stop without taking map clicks")
end

do
    local savedState, savedQuests, savedMap, savedRep = WhatNowCharacter, quests, C_Map, C_Reputation
    local savedDurability, savedSlot, savedLink = GetInventoryItemDurability, GetInventorySlotInfo, GetInventoryItemLink
    local savedMerchant, savedCapability, savedQuote = MerchantFrame, CanMerchantRepair, GetRepairAllCost
    local savedFaction, savedServer, savedCash, savedGUID = UnitFactionGroup, GetServerTime, cash, UnitGUID
    local map, x, y, faction = 1446, 0.43, 0.276, "Alliance"
    local broken, reputation, war, open, capable, quote, ready = 60, 4, false, false, true, 90, true
    local quest = { id = 953001, title = "Synthetic routine to resume", map = map, ready = false }
    WhatNowCharacter, quests, cash = nil, {quest}, 1000
    UnitFactionGroup = function() return faction end
    GetServerTime = function() return 1796861800 end
    UnitGUID = function(unit) if unit == "npc" then return "Creature-0-1-2-3-8131-00001" end end
    C_Map = {}
    for key, value in pairs(savedMap) do C_Map[key] = value end
    C_Map.GetBestMapForUnit = function() return map end
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return x, y end } end
    C_Map.GetMapWorldSize = function() return 1000, 1000 end
    C_Reputation = { GetFactionDataByID = function(id)
        return { factionID = id, reaction = reputation, atWarWith = war, isAccountWide = false }
    end }
    GetInventorySlotInfo = function(slot) if slot == "MainHandSlot" then return 16 end end
    GetInventoryItemDurability = function(slot)
        if slot == 16 then return broken, 60 end
        if slot == 20 then return 0, 60 end
    end
    GetInventoryItemLink = function(unit, slot)
        if unit == "player" and slot == 16 then return "|Hitem:953010:0|h[Synthetic weapon]|h" end
    end
    MerchantFrame = { IsVisible = function() return open end }
    CanMerchantRepair = function() return capable end
    GetRepairAllCost = function() return quote, ready end

    local event = boot()
    local character = WhatNowCharacter
    local key, flight = character.accepted[quest.id].key, character.flight
    local allowance, intent = flight.allowance, flight.intent
    flight.spent, flight.totalSpent = 8, 31
    assert(character.current == key and hud() == "Go to destination", "Broken bag stock cannot redirect Auto")
    broken = secret
    event("UPDATE_INVENTORY_DURABILITY")
    assert(hud() == "Go to destination", "Restricted durability cannot create a repair task")
    SlashCmdList.WHATNOW("pin")
    broken = 0
    event("UPDATE_INVENTORY_DURABILITY")
    assert(hud() == "Go to destination" and character.pinned == key)
    SlashCmdList.WHATNOW("pin")
    assert(hud() == "Find repair vendor" and select(2, hud()):match("Blizrik Buckshot") and character.current == key,
        "Broken equipped gear should take Auto to the reviewed nearby merchant")
    assert(namedFrame("WhatNowDirectionArrow"):IsShown() and namedFrame("WhatNowObjectiveIcon").target.item == 953010)
    SlashCmdList.WHATNOW("session 10")
    assert(hud() == "Go to destination", "A repair detour without confirmed time stays outside a limited session")
    SlashCmdList.WHATNOW("session auto")
    SlashCmdList.WHATNOW("goal quests")
    assert(hud() == "Go to destination", "Auto repair must respect a player-selected goal")
    SlashCmdList.WHATNOW("goal auto")
    SlashCmdList.WHATNOW("content pvp")
    assert(hud() == "Find repair vendor", "Equipment service also supports a PvP routine")
    SlashCmdList.WHATNOW("content both")
    reputation = 3
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Go to destination", "An unfriendly settlement cannot supply the mapped vendor")
    reputation, war = 4, true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Go to destination")
    war, map, x, y = false, 1454, 0.51, 0.727
    event("ZONE_CHANGED_NEW_AREA")
    assert(not (select(2, hud()) or ""):find("Sana", 1, true), "A Horde merchant is not offered to Alliance")
    faction = "Horde"
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Find repair vendor" and select(2, hud()):match("Sana"))
    map, x, y, faction = 1446, 0.508, 0.276, "Alliance"
    event("ZONE_CHANGED_NEW_AREA")
    assert(hud() == "Check repair cost" and not namedFrame("WhatNowDirectionArrow"):IsShown())
    open, quote = true, secret
    event("MERCHANT_SHOW")
    assert(hud() == "Check repair cost", "Unknown repair prices only support checking the offer")
    quote, ready = 90, false
    event("MERCHANT_UPDATE")
    assert(hud() == "Check repair cost", "The native control must confirm readiness")
    ready = true
    event("MERCHANT_UPDATE")
    assert(hud() == "Repair gear" and character.current == key)
    SlashCmdList.WHATNOW("gearbudget 70")
    assert(hud() == "Check repair budget")
    SlashCmdList.WHATNOW("gearbudget auto")
    SlashCmdList.WHATNOW("reserve 950")
    assert(hud() == "Check repair budget")
    SlashCmdList.WHATNOW("reserve 0")
    capable = false
    event("MERCHANT_UPDATE")
    assert(hud() == "Go to destination", "A known merchant reporting no repairs invalidates its local offer")
    capable = true
    event("MERCHANT_UPDATE")
    assert(hud() == "Repair gear")
    broken = 60
    event("UPDATE_INVENTORY_DURABILITY")
    assert(hud() == "Go to destination" and character.current == key and character.flight == flight)
    assert(flight.allowance == allowance and flight.intent == intent and flight.spent == 8 and flight.totalSpent == 31
        and not character.progress[key] and not character.progress["equipment:repair"])

    WhatNowCharacter, quests, C_Map, C_Reputation = savedState, savedQuests, savedMap, savedRep
    GetInventoryItemDurability, GetInventorySlotInfo, GetInventoryItemLink = savedDurability, savedSlot, savedLink
    MerchantFrame, CanMerchantRepair, GetRepairAllCost = savedMerchant, savedCapability, savedQuote
    UnitFactionGroup, GetServerTime, cash, UnitGUID = savedFaction, savedServer, savedCash, savedGUID
    print("PASS Auto uses equipped durability, verified repair vendors and the native quote before resuming the saved routine")
end

do
    local savedCharacter, savedQuests, savedLog, savedMap = WhatNowCharacter, quests, C_QuestLog, C_Map
    local savedReward, savedServer, savedFrequency = GetQuestLogRewardMoney, GetServerTime, Enum.QuestFrequency
    local savedGroup, savedMoney = GetNumGroupMembers, cash
    local here = 90001
    local previous = { id = 954001, title = "Synthetic old quest", ready = false, trivial = false }
    local reward = { id = 954002, title = "Synthetic quick reward", ready = true, trivial = true, money = 375 }
    local distant = { id = 954003, title = "Synthetic distant reward", ready = true, trivial = true, x = 0.8, money = 9999 }
    local fee = { id = 954004, title = "Synthetic paid hand-in", ready = true, trivial = true, fee = 10, money = 750 }
    local unfinished = { id = 954005, title = "Synthetic unfinished reward", ready = false, trivial = true, money = 850 }
    WhatNowCharacter, quests, cash = nil, { previous }, 1000
    GetNumGroupMembers = function() return 0 end
    GetServerTime = function() return 1796861800 end
    GetQuestLogRewardMoney = function(id) return questByID(id).money end
    Enum.QuestFrequency = { Default = 0, Daily = 1, Weekly = 2 }
    C_Map = setmetatable({ GetBestMapForUnit = function() return here end }, { __index = savedMap })
    C_QuestLog = setmetatable({
        GetInfo = function(index)
            local info = savedLog.GetInfo(index)
            info.frequency = 0
            return info
        end,
        IsQuestTrivial = function(id) return questByID(id).trivial end,
        GetRequiredMoney = function(id) return questByID(id).fee or 0 end,
        GetNextWaypoint = function(id)
            local quest = questByID(id)
            return here, quest.x or 0.4, 0.5
        end,
    }, { __index = savedLog })
    local event = boot()
    local character = WhatNowCharacter
    local oldKey = character.accepted[previous.id].key
    local ledger = character.flight
    ledger.spent, ledger.totalSpent = 8, 19
    assert(hud() == "Do quest objectives" and character.current == oldKey)
    SlashCmdList.WHATNOW("pin")
    previous.trivial = true
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Do quest objectives" and character.pinned == oldKey, "An explicit pin still qualifies")
    SlashCmdList.WHATNOW("pin")
    assert(hud() == "No verified task" and not detailsShown(), "Auto must stop following the now-trivial ordinary quest")
    assert(character.accepted[previous.id].key == oldKey and not character.progress[oldKey])
    SlashCmdList.WHATNOW("goal quests")
    assert(hud() == "Do quest objectives" and character.current == oldKey, "Explicit Quests may still select it")
    SlashCmdList.WHATNOW("goal auto")
    previous.trivial = secret
    event("QUEST_LOG_UPDATE")
    assert(hud() == "Do quest objectives" and character.current == oldKey, "A restricted flag does not classify a quest as trivial")

    previous.trivial = false
    quests = { previous, distant, fee, unfinished, reward }
    for index = 1, 20 do
        quests[#quests + 1] = { id = 954050 + index, title = "Synthetic journal clutter", ready = false, trivial = true }
    end
    event("QUEST_LOG_UPDATE")
    local rewardKey = character.accepted[reward.id].key
    assert(hud() == "Turn in quest" and character.current == rewardKey and not detailsShown(),
        "A nearby free hand-in with confirmed coin should outrank the retained ordinary routine")
    SlashCmdList.WHATNOW("details")
    local explanation
    for _, object in ipairs(frames) do
        if type(object.text) == "string" and object.text:find("375 copper", 1, true) then explanation = object.text end
    end
    assert(detailsShown() and explanation and not explanation:find("Synthetic journal clutter", 1, true)
        and not explanation:find(distant.title, 1, true) and not explanation:find(fee.title, 1, true))
    SlashCmdList.WHATNOW("details")
    assert(character.flight == ledger and ledger.spent == 8 and ledger.totalSpent == 19 and not ledger.reservation
        and not character.progress[rewardKey])

    reward.money = secret
    event("QUEST_LOG_UPDATE")
    assert(character.current == oldKey and hud() == "Do quest objectives", "Restricted coin cannot prioritize a reward")
    reward.money = 375
    SlashCmdList.WHATNOW("session 10")
    assert(character.current == rewardKey and hud() == "Turn in quest" and not detailsShown())
    event = boot()
    character = WhatNowCharacter
    assert(character.current == rewardKey and hud() == "Turn in quest" and not character.progress[rewardKey])
    table.remove(quests, 5)
    event("QUEST_TURNED_IN", reward.id, 0, 375)
    assert(character.progress[rewardKey].client and character.progress[rewardKey].cashAward == 375
        and not character.progress[oldKey] and character.current == oldKey)
    assert(character.flight.spent == 8 and character.flight.totalSpent == 19 and cash == 1000,
        "Reward guidance and quest receipts do not fabricate a purse movement or replenish the earlier fare allowance")

    local policyState = app.State.open()
    local point = { map = here, x = 0.4, y = 0.5, width = 1000, height = 1000 }
    local observed = app.Evidence.observed
    local snapshot = { compatible = true, revision = 29, facts = {
        unsafe = observed(false, "Synthetic safety", 29), position = observed(point, "Synthetic position", 29),
    } }
    local routine = { key = "quest:routine", goal = "quests", phase = "objectives", priority = 2 }
    local gear = { key = "quest:gear-reward", goal = "gear", phase = "turnIn", priority = 5, point = point }
    local weekly = { key = "quest:weekly-reward", goal = "dungeons", phase = "turnIn", priority = 5,
        point = point, resetKind = "weekly", resetIn = 57 }
    policyState.current = routine.key
    local plan = app.Planner.plan(policyState, snapshot, { routine, gear })
    assert(plan.current == gear, "A verified ready gear reward can interrupt ordinary work")
    plan = app.Planner.plan(policyState, snapshot, { routine, gear, weekly })
    assert(plan.current == weekly and plan.priorityNote:find("57 sec", 1, true), "A current reset deadline outranks the gear reward")
    routine.trivialQuest, routine.flightIntent = true, routine.key
    policyState.flight = { intent = routine.key, pending = { fare = 17 } }
    plan = app.Planner.plan(policyState, snapshot, { routine, gear })
    assert(plan.current == routine and policyState.flight.pending.fare == 17, "An existing trip keeps its own scoped objective")

    WhatNowCharacter, quests, C_QuestLog, C_Map = savedCharacter, savedQuests, savedLog, savedMap
    GetQuestLogRewardMoney, GetServerTime, Enum.QuestFrequency = savedReward, savedServer, savedFrequency
    GetNumGroupMembers, cash = savedGroup, savedMoney
    print("PASS endgame Auto filters trivial journal work and favors a confirmed local reward without losing player intent")
end

if arg[2] then
    quests, WhatNowCharacter, onTaxi = {}, nil, false
    boot(arg[2])
    local previous = app.Pack.revision
    WhatNowCharacter.prefs.paused = true
    boot()
    local revision = app.Pack.revision
    local upgraded = WhatNowCharacter
    assert(upgraded.packRevision == revision)
    upgraded.prefs.professionFocus, upgraded.prefs.trainingBudget = "firstaid", 30
    upgraded.prefs.materialBudget = 80
    upgraded.tradeFollowUp = { id = 900901, build = 71346 }
    upgraded.samples = {{map = 1436, seconds = 120, purseDelta = 12, linenDelta = 1,
        site = "farm:linen", subzone = "Jangolode Mine", mode = 123, faction = "Alliance", build = 71346,
        observedAt = 1796600000, level = 60, cashIn = 12, cashOut = 0, target = 3}}
    upgraded.felclothSamples = {{map = 1447, seconds = 120, purseDelta = 10, felclothDelta = 1,
        site = "farm:felcloth:legashi", mode = 123, faction = "Horde", build = 71346,
        observedAt = 1796600000, level = 60, cashIn = 10, cashOut = 0}}
    upgraded.gearLoot = { item = 16674, key = "loot:1", encounterSeen = true }
    upgraded.progress["loot:1"] = { client = true }
    upgraded.vendorGearItem = 900501
    upgraded.craft = { id = 2402, output = 2584, target = 1, key = "stock:100", gear = true }
    upgraded.currentHandIn = { key = "quest:900004:4", id = 900004, build = 71346, mode = 999 }
    upgraded.accepted[900004] = { key = upgraded.currentHandIn.key }
    upgraded.accepted[900005] = { key = "quest:900005:5", weeklyWindow = 1796700000,
        calendar = { kind = "weekly", boundary = 1796700000, observedAt = 1796800000, build = 71346, mode = 123 } }
    upgraded.finish = { kind = "bind", key = "finish:99", anchor = "finish:99:hand-ins",
        first = "quest:900001:1", second = "quest:900002:2", startedAt = 1796600000,
        handInHistory = { build = 71346, mode = 123, quests = { ["quest:900002:2"] = 900002 } } }
    upgraded.progress["quest:900001:1"] = { client = true, cashAward = 42 }
    upgraded.progress["quest:900003:3"] = { client = true, questFlag = true }
    upgraded.flight = {
        intent = "quest:900001:1", allowance = 40, spent = 12, totalSpent = 32,
        pending = { fare = 15, cashBefore = 123, point = { map = 90001, x = 0.4, y = 0.5 } },
    }
    boot(arg[2])
    local restored = WhatNowCharacter
    assert(restored.packRevision == previous and restored.prefs.paused and restored.onboardingComplete)
    assert(restored.prefs.professionFocus == "firstaid" and restored.prefs.trainingBudget == 30)
    assert(restored.prefs.materialBudget == 80)
    assert(restored.tradeFollowUp.id == 900901 and restored.tradeFollowUp.build == 71346)
    assert(restored.samples[1].subzone == "Jangolode Mine" and restored.samples[1].purseDelta == 12)
    assert(restored.felclothSamples[1].felclothDelta == 1 and restored.felclothSamples[1].purseDelta == 10)
    assert(restored.felclothSamples[1].level == 60 and restored.felclothSamples[1].observedAt == 1796600000)
    assert(restored.gearLoot.item == 16674 and restored.gearLoot.encounterSeen and restored.progress["loot:1"].client)
    assert(restored.vendorGearItem == 900501)
    assert(restored.craft.id == 2402 and restored.craft.output == 2584 and restored.craft.target == 1 and restored.craft.gear)
    assert(restored.currentHandIn.key == "quest:900004:4" and restored.currentHandIn.mode == 999)
    assert(restored.accepted[900005].calendar.boundary == 1796700000)
    local _, pendingOnRollback = app.Finish.candidate(restored, {}, nil)
    local expectedPending = app.Finish.hasPair and restored.finish.second or restored.finish.anchor
    assert(pendingOnRollback == expectedPending and not restored.progress[restored.finish.anchor])
    assert(restored.finish.handInHistory.quests[restored.finish.second] == 900002)
    assert(restored.progress["quest:900001:1"].client and restored.progress["quest:900001:1"].cashAward == 42)
    assert(restored.progress["quest:900003:3"].client and restored.progress["quest:900003:3"].questFlag)
    assert(restored.flight.allowance == 40 and restored.flight.spent == 12 and restored.flight.totalSpent == 32)
    assert(restored.flight.pending.fare == 15)
    boot(nil, nil, true)
    assert(WhatNowCharacter.packRevision == revision and WhatNowCharacter.progress["quest:900001:1"].client)
    assert(WhatNowCharacter.onboardingComplete and not namedFrame("WhatNowWelcome"))
    assert(WhatNowCharacter.flight.pending.fare == 15 and WhatNowCharacter.flight.totalSpent == 32)
    assert(WhatNowCharacter.tradeFollowUp.id == 900901 and WhatNowCharacter.tradeFollowUp.build == 71346)
    assert(WhatNowCharacter.samples[1].subzone == "Jangolode Mine" and WhatNowCharacter.samples[1].linenDelta == 1)
    assert(WhatNowCharacter.samples[1].target == 3)
    assert(WhatNowCharacter.felclothSamples[1].site == "farm:felcloth:legashi")
    assert(WhatNowCharacter.gearLoot.key == "loot:1" and WhatNowCharacter.progress["loot:1"].client
        and not WhatNowCharacter.progress["loot:1:equip"])
    assert(WhatNowCharacter.craft.id == 2402 and WhatNowCharacter.craft.gear)
    assert(WhatNowCharacter.currentHandIn.key == "quest:900004:4")
    assert(WhatNowCharacter.accepted[900005].calendar.kind == "weekly")
    local _, pendingOnUpgrade = app.Finish.candidate(WhatNowCharacter, {}, nil)
    assert(pendingOnUpgrade == WhatNowCharacter.finish.second
        and not WhatNowCharacter.progress[WhatNowCharacter.finish.anchor])
    print("PASS upgrade and rollback with both packaged runtimes")

    local savedCount = C_Item.GetItemCount
    C_Item.GetItemCount = function() return 0 end
    local save = WhatNowCharacter
    save.prefs.paused, save.prefs.professionFocus = nil, nil
    save.prefs.goal, save.finish, save.flight.pending = "professions", nil, nil
    SlashCmdList.WHATNOW("craft Greater Fire Protection Potion 3")
    local key = WhatNowCharacter.craft.key
    assert(WhatNowCharacter.craft.output == 13457 and WhatNowCharacter.craft.target == 3)
    boot(arg[2])
    assert(WhatNowCharacter.craft.key == key and WhatNowCharacter.craft.output == 13457)
    assert(WhatNowCharacter.flight.totalSpent == 32 and not WhatNowCharacter.progress[key])
    boot()
    assert(WhatNowCharacter.craft.key == key and WhatNowCharacter.craft.target == 3)
    assert(WhatNowCharacter.flight.totalSpent == 32 and not WhatNowCharacter.progress[key] and hud() == "Check materials")
    print("PASS the exact predecessor preserves a newly requested recipe and the earlier flight ledger")

    SlashCmdList.WHATNOW("craft Heavy Runecloth Bandage 2")
    local bandageKey = WhatNowCharacter.craft.key
    assert(WhatNowCharacter.craft.output == 14530 and WhatNowCharacter.craft.target == 2)
    boot(arg[2])
    local previousBandageCue = app.Professions.recipes[18630] and "Check materials" or "Check craft goal"
    assert(hud() == previousBandageCue and WhatNowCharacter.craft.key == bandageKey
        and WhatNowCharacter.craft.output == 14530 and not WhatNowCharacter.progress[bandageKey])
    boot()
    assert(hud() == "Check materials" and WhatNowCharacter.craft.key == bandageKey
        and WhatNowCharacter.craft.target == 2 and WhatNowCharacter.flight.totalSpent == 32)
    C_Item.GetItemCount = savedCount
    print("PASS an endgame First Aid goal survives rollback with or without its recipe")
end
