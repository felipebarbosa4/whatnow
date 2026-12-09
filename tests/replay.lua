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
    "StartMoving", "StopMovingOrSizing", "SetAllPoints", "SetColorTexture", "SetWidth", "SetHeight",
    "SetJustifyH", "SetWordWrap", "SetMaxLines", "SetTextColor", "SetFrameStrata", "EnableMouse", "SetScale",
}) do
    widget[method] = function() end
end
function widget:SetScript(event, script) self.scripts[event] = script end
function widget:RegisterEvent(event) self.events[event] = true end
function widget:UnregisterEvent(event) self.events[event] = nil end
function widget:CreateTexture() return frame("Texture", nil, self) end
function widget:CreateFontString() return frame("FontString", nil, self) end
function widget:Hide() self.shown = false end
function widget:Show() self.shown = true end
function widget:IsShown() return self.shown end
function widget:Enable() self.enabled = true end
function widget:Disable() self.enabled = false end
function widget:SetText(text) self.text = text end
CreateFrame = frame
UIParent = {}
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
    IsComplete = function(id) return questByID(id).ready end,
    GetNextWaypoint = function(id) return questByID(id).map, 0.4, 0.5 end,
}

local function boot()
    frames, app = {}, {}
    for path in io.lines(root .. "/WhatNow.toc") do
        if path:match("%.lua$") then
            assert(loadfile(root .. "/" .. path))("WhatNow", app)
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

local function hud()
    local cue
    for _, object in ipairs(frames) do
        if object.name == "WhatNowGuidance" then cue = object end
    end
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
    return phrase
end

local function detailsShown()
    for _, object in ipairs(frames) do
        if object.parent == UIParent and object.kind == "Frame" then return object.shown end
    end
end

local event = boot()
assert(hud() == "Turn in quest")
assert(not detailsShown() and #messages == 0)
SlashCmdList.WHATNOW("")
assert(detailsShown())
SlashCmdList.WHATNOW("")
assert(not detailsShown())
print("PASS packaged Lua startup and one-cue interface")

event("QUEST_LOG_UPDATE")
assert(hud() == "Turn in quest", "Position and log refresh cannot award a quest")
event("QUEST_TURNED_IN", 900001)
event("QUEST_TURNED_IN", 900001)
assert(hud() == "Do quest objectives")
assert(WhatNowCharacter.progress["quest:900001:1"].client)
assert(not WhatNowCharacter.progress[WhatNowCharacter.current])
SlashCmdList.WHATNOW("done")
assert(hud() == "Check quest log")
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
assert(hud() == "Other guide active")
SlashCmdList.WHATNOW("owner whatnow")
assert(hud() == "Do quest objectives")
print("PASS reload, pause, and explicit navigation ownership")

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

for _, token in ipairs(app.Pack.classes) do
    class = token
    fresh = app.Forever.capture(11, {})
    assert(E.value(fresh, "class") == class)
    assert(#app.Quests.candidates(WhatNowCharacter, fresh) == 1)
end
local save = WhatNowCharacter
build = "99999"
event = boot()
assert(hud() == "Unsupported client" and WhatNowCharacter == save)
build = "71346"
WhatNowCharacter = { schema = 99, untouched = true }
event = boot()
assert(hud() == "Needs check" and WhatNowCharacter.untouched)
print("PASS generic classes, unsupported build and save preservation")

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

state = app.State.open(nil)
state.prefs.cashReserve = 100
fresh.facts.cash = E.observed(1100, "fixture", fresh.revision)
local budget = Budget.open(state, {key = "goal1"}, fresh, 100)
assert(budget.allowance == 90 and budget.spent == 0)
assert(Budget.canReserve(budget, state.prefs, 80, 1100, 100))
assert(not Budget.canReserve(budget, state.prefs, 80, 150, 0))
assert(not Budget.canReserve(budget, state.prefs, 91, 1100, 0))
budget.reservation = { id = 99, slot = 4, fare = 80, point = point(2, 0.3) }
assert(not Budget.book(budget, 7, 1100))
assert(Budget.book(budget, 4, 1100))
Budget.observe(budget, true, nil, 1020, true)
Budget.observe(budget, true, nil, 1020, true)
assert(budget.spent == 80)
Budget.observe(budget, false, point(3, 0.3), 1020, true)
assert(budget.lastArrival == "different or unreadable destination" and not budget.pending)
assert(Budget.open(state, {key = "substitution"}, fresh, 0) == budget)
assert(not Budget.canReserve(budget, state.prefs, 15, 1000, 0))
app.State.record(state, "goal1", "client")
local renewed = Budget.open(state, {key = "goal2"}, fresh, 0)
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
    record.frequency = 2
    return record
end
state = app.State.open(nil)
fresh = capture(15, {}, {})
local weekly = Q.candidates(state, fresh)[1]
assert(weekly.label == "Prepare dungeon" and weekly.weekly == week and not weekly.point)
fresh = capture(16, {}, {groupQuest = 96088})
assert(Q.candidates(state, fresh)[1].label == "Do quest objectives")
groups = 0
fresh = capture(17, {}, {groupQuest = 96088})
assert(Q.candidates(state, fresh)[1].label == "Prepare dungeon")
app.State.rewardQuest(state, 96088)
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
