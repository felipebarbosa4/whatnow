-- Synthetic interfaces. The production modules and TOC are loaded from the tested ZIP.
local root = assert(arg[1])
local app, frames, messages = {}, {}, {}
local combat, onTaxi, dead, waypoint = false, false, false, false
local class, build, cash = "MAGE", "71346", 123
local secret = {}
local quests = {
    { id = 900001, title = "Synthetic first quest", map = 90001, ready = true },
    { id = 900002, title = "Synthetic next quest", map = 90002, ready = false },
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
issecretvalue = function(value) return value == secret end
C_GameRules = { GetActiveGameMode = function() return 123 end }
C_Map = {
    GetBestMapForUnit = function() return 90001 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end,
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
