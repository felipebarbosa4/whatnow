-- Appended to the shared synthetic client in replay.lua, in a fresh Lua VM
-- for each case. Expectations are independent of the ZIP under test.
local token, faction = arg[2], arg[3]
class, build = token, arg[4]
local records = {
    -- book, quest, reward, Lorekeeper, talent tree, ordered {group, skill, expected comparison}
    DRUID = {18364,7506,18470,14381,1089, {11328,574,"Caster"}, {11347,134,"Unassigned"}, {11340,573,"Healer"}},
    HUNTER = {18361,7503,18473,14382,1091, {11372,50,"Unassigned"}, {11371,163,"Ranged"}, {11370,51,"Unassigned"}},
    MAGE = {18358,7500,18468,14383,1112, {11582,237,"Caster"}, {11594,8,"Caster"}, {11601,6,"Caster"}},
    PALADIN = {18359,7501,18472,14382,1100, {11486,594,"Unassigned"}, {11541,267,"Tank"}, {11559,184,"Melee"}},
    PRIEST = {18362,7504,18469,14381,1114, {11608,613,"Unassigned"}, {11615,56,"Healer"}, {11622,78,"Caster"}},
    ROGUE = {18356,7498,18465,14383,1111, {11580,253,"Melee"}, {11573,38,"Melee"}, {11572,39,"Melee"}},
    SHAMAN = {18363,7505,18471,14381,1082, {11326,375,"Caster"}, {11363,373,"Melee"}, {11362,374,"Healer"}},
    WARLOCK = {18360,7502,18467,14382,1116, {11629,355,"Caster"}, {11636,354,"Caster"}, {11637,593,"Caster"}},
    WARRIOR = {18357,7499,18466,14383,1117, {11650,26,"Melee"}, {11657,256,"Melee"}, {11670,257,"Tank"}},
}
local row = assert(records[token])
local book, id, reward, keeper, tree = unpack(row)
local level, clock, group, dominant, staged = 59, 1900010000, 1, 1, false
local x, area, instance, wing, npc, offer, history = 0.4, 90001, nil, nil, nil, nil, false
local stock = {}
local first, second = quests[1], quests[2]
UnitLevel = function() return level end
UnitClass = function() return "Cosmetic", token == "MAGE" and "HUNTER" or "MAGE" end
UnitFactionGroup = function() return faction end
GetServerTime = function() return clock end
GetNumGroupMembers = function() return 0 end
GetUnitSpeed = function() return 0, 5 end
GetPlayerFacing = function() return 0 end
GetQuestLogRewardMoney = function(q) if q == first.id or q == 900003 then return 300 end end
C_Map.GetBestMapForUnit = function() return area end
C_Map.GetPlayerMapPosition = function() return { GetXY = function() return x, 0.5 end } end
C_Map.GetMapInfo = function(map) return {name="Synthetic zone", mapType=map == 90014 and 4 or 3} end
Constants = {QuestLogConsts={MAXIMUM_NUM_QUESTS_LOG_CAN_ACCEPT=35}}
Enum = {QuestFrequency={Default=0,Daily=1,Weekly=2},UIMapType={Dungeon=4,Micro=5}}
local info = C_QuestLog.GetInfo
C_QuestLog.GetInfo = function(index)
    local q = info(index)
    q.frequency = 0
    return q
end
C_QuestLog.IsAccountQuest = function() return false end
C_QuestLog.IsRepeatableQuest = function() return false end
C_QuestLog.IsQuestFlaggedCompleted = function(q) return q == id and history or false end
C_QuestLog.IsQuestDisabledForSession = function() return false end
C_QuestLog.IsQuestTask = function() return false end
C_QuestLog.GetQuestTagInfo = function(q) if q == id then return {tagID=81} end end
C_Item = {
    GetItemCount = function(item) return stock[item] or 0 end,
    DoesItemExist = function() return false end,
}
GetInventorySlotInfo = function(slot) return ({Trinket0Slot=13,Trinket1Slot=14})[slot] end
ItemLocation = {CreateFromEquipmentSlot = function(_, index) return {index=index} end}
C_SpecializationInfo = {
    GetActiveSpecGroup = function() return group end,
    GetCombatConfigIDForSpecGroup = function(index) return 98000 + index end,
}
C_Traits = {
    GetConfigInfo = function(config) return {ID=config,treeIDs={tree}} end,
    ConfigHasStagedChanges = function() return staged end,
    GetGroupDisplayInfoByTreeID = function(t)
        local rows = {}
        for i=1,3 do
            rows[i] = {treeID=t,groupID=row[i+5][1],skillLineID=row[i+5][2],displayName="Group "..i,orderIndex=i-1}
        end
        return rows
    end,
    GetGroupCurrencyInfo = function(config, ids)
        local rows = {}
        for i=1,3 do
            rows[4-i] = {traitNodeGroupID=ids[i],currencyInfos={{spent=dominant == 0 and 17 or dominant == i and 31 or 10}}}
        end
        return rows
    end,
}

local function click(parent, label)
    assert(parent and parent:IsShown(), label)
    for _, button in ipairs(frames) do
        local owner = button.parent
        if button.text == label and button.scripts.OnClick and button:IsShown() and owner
            and (owner == parent or (owner.parent == parent and owner:IsShown())) then
            button.scripts.OnClick(button)
            return
        end
    end
    error("Missing button " .. label)
end

local function expect(action)
    assert(hud() == action, "Expected " .. action .. ", got " .. hud())
    assert(not detailsShown())
end

local event = boot(nil,nil,true,nil,{true,false})
assert(not namedFrame("WhatNowGuidance") and not namedFrame("WhatNowWelcome"))
level = 60
event("UNIT_LEVEL","player")
click(namedFrame("WhatNowWelcome"), "Start WhatNow")
local state = WhatNowCharacter
assert(state.onboardingComplete and not state.prefs.goal and not state.prefs.content)
local timer = namedFrame("WhatNowPlayTime")
click(timer, "Skip timer")
assert(not timer:IsShown() and not state.playWindow and not state.prefs.sessionSeconds)
expect("Turn in quest")
SlashCmdList.WHATNOW("session")
click(timer, "30 min")
assert(app.State.sessionRemaining(state,clock) == 1800)
local function snapshot()
    local input = app.Forever.capture(12, state.prefs, {})
    app.Character.capture(input, state, {})
    return input
end
local facts = snapshot()
local value = app.Evidence.value
assert(facts.compatible and tostring(facts.build) == build and value(facts,"level") == 60)
assert(value(facts,"class") == token and value(facts,"faction") == faction)
assert(state.lastPlannerRelease == arg[5] .. "/" .. build .. "/" .. app.Pack.revision)
local roles = {}
for i=1,3 do
    dominant = i
    local input = snapshot()
    local role = app.GearPlan.currentAutoRole(state,input)
    assert(value(input,"talentPoints").dominant.skill == row[i+5][2] and role == row[i+5][3], role)
    roles[i] = row[i+5][2] .. "=" .. role
end
dominant = 0
assert(app.GearPlan.currentAutoRole(state,snapshot()) == "Unassigned")
dominant, staged = 1, true
assert(app.GearPlan.currentAutoRole(state,snapshot()) == "Unassigned")
staged = false
app.GearPlan.change(state,snapshot(),"role")
assert(app.GearPlan.currentAutoRole(state,snapshot()) == "Tank")
group = 2
assert(app.GearPlan.currentAutoRole(state,snapshot()) == row[6][3])

-- Confirm reward receipt independently from arrival. A hidden base class
-- must not select a cosmetic class or suppress the generic quest.
class = secret
event("QUEST_LOG_UPDATE")
assert(value(snapshot(),"class") == nil)
expect("Turn in quest")
class = token
SlashCmdList.WHATNOW("settings")
assert(detailsShown())
click(namedFrame("WhatNowDetails"), "Close")
SlashCmdList.WHATNOW("goal quests")
assert(state.prefs.goal == "quests")
expect("Turn in quest")
SlashCmdList.WHATNOW("goal auto")
assert(not state.prefs.goal)
event("PLAYER_LEAVING_WORLD")
clock = clock + 60
event = boot(nil,nil,true,nil,{false,true})
state = WhatNowCharacter
assert(app.State.sessionRemaining(state,clock) == 1740)
expect("Turn in quest")
event("PLAYER_LEAVING_WORLD")
event("PLAYER_LOGOUT")
clock = clock + 30
event = boot(nil,nil,true,nil,{true,false})
state = WhatNowCharacter
assert(app.State.sessionToResume(state) == 1740)
click(namedFrame("WhatNowPlayTime"), "Skip timer")
assert(not state.playWindow and not state.prefs.sessionSeconds)
event = boot(nil,nil,true,nil,{false,true})
state = WhatNowCharacter
assert(not namedFrame("WhatNowPlayTime") and not state.playWindow)
expect("Turn in quest")
local key = assert(state.current)
quests = {second}
event("QUEST_TURNED_IN",first.id,0,300)
event("QUEST_TURNED_IN",first.id,0,300)
assert(state.progress[key].client and state.progress[key].cashAward == 300)
expect("Do quest objectives")
local nextKey = assert(state.current)
assert(nextKey ~= key and not state.progress[nextKey])
SlashCmdList.WHATNOW("pause")
clock = clock + 60
event = boot(nil,nil,true,nil,{false,true})
state = WhatNowCharacter
expect("Paused")
assert(not namedFrame("WhatNowWelcome") and state.progress[key].client)
group = 1
assert(app.GearPlan.currentAutoRole(state,snapshot()) == "Tank")
SlashCmdList.WHATNOW("pause")
expect("Do quest objectives")
assert(state.current == nextKey and not state.progress[nextKey])
quests = {}
event("QUEST_REMOVED",second.id)
assert(not state.progress[nextKey])

-- Independently check each class starter, destination and receipt.
area, x = 1444, 0.47
C_Map.GetPlayerMapPosition = function() return {GetXY=function() return x,0.249 end} end
local marked = false
C_QuestLog.GetNextWaypoint = function(q)
    if q == 900003 then return area,x,0.249 end
    if q == id and marked then return 90014,0.55,0.249 end
end
IsInInstance = function() return instance ~= nil, instance and "party" or "none" end
GetInstanceInfo = function() return "Dire Maul","party",1,nil,nil,nil,nil,instance,nil,wing end
UnitGUID = function(unit) if unit == "npc" and npc then return "Creature-0-1-2-3-" .. npc .. "-4" end end
QuestFrameDetailPanel = {IsVisible=function() return offer ~= nil end}
QuestFrameAcceptButton = {IsVisible=function() return offer ~= nil end, IsEnabled=function() return true end}
QuestGetAutoAccept = function() return false end
GetQuestID = function() return offer end
GetTitleText = function() return "Synthetic class book" end
for other, target in pairs(records) do
    if other ~= token then stock[target[1]] = 1 end
end
event("ZONE_CHANGED_NEW_AREA")
assert(hud() ~= "Open class book")
stock[book] = 1
class = secret
event("BAG_UPDATE_DELAYED")
assert(hud() ~= "Open class book")
class = token
event("BAG_UPDATE_DELAYED")
expect("Open class book")
assert(namedFrame("WhatNowObjectiveIcon").target.item == book)
-- Only a live carried copy is a local target. No native control is moved.
local panel, pointer = namedFrame("WhatNowGuidance"), namedFrame("WhatNowActionArrow")
local bag, slot, locked, link = 1, 3, false, "item:" .. book
local shown, buttonBag, buttonSlot, top, forbidden = false, 1, 3, 60, false
local scans = 0
local box = { IsVisible=function() return shown end }
local button = {
    containerFrame=box, GetBagID=function() return buttonBag end, GetID=function() return buttonSlot end,
    IsVisible=function() return true end, IsForbidden=function() return forbidden end,
    GetRect=function() return 100,top,40,40 end, GetEffectiveScale=function() return 1 end,
}
UIParent.GetEffectiveScale = function() return 1 end
pointer.GetEffectiveScale = function() return 0.8 end
Enum.BagIndex = {Backpack=0, Bag_1=1}
C_Container = {
    GetContainerNumSlots = function() scans = scans + 1 return 6 end,
    GetContainerItemID = function(b,s) if b == bag and s == slot then return book end end,
    GetContainerItemInfo = function(b,s)
        if b == bag and s == slot then return {itemID=book,stackCount=1,isLocked=locked,hyperlink=link} end
    end,
}
ContainerFrameUtil_GetItemButtonAndContainer = function() return button, box end
event("BAG_UPDATE_DELAYED")
local function located(expected)
    expect("Open class book")
    assert(select(2,hud()) == expected, "Incorrect bag location")
    assert(pointer:IsShown() and not namedFrame("WhatNowDirectionArrow"):IsShown())
end
local function update()
    local before = scans
    assert(panel.scripts.OnUpdate)(panel,0.21)
    assert(before == scans, "Pointer updates must not rescan all bags")
end
located("Bag 1  ·  Slot 3")
assert(pointer.points.RIGHT and pointer.width == 22)
shown = true
update()
local pos = assert(pointer.points.BOTTOM)
assert(pos[1] == UIParent and pos[2] == "BOTTOMLEFT" and pos[3] == 150 and pos[4] == 125)
top = 560
update()
assert(pointer.points.TOP[4] == 700 and not pointer.points.BOTTOM)
buttonSlot = 4
update()
assert(pointer.points.RIGHT and pointer.width == 22)
buttonSlot, forbidden = slot, true
update()
assert(pointer.points.RIGHT)
forbidden, top = false, secret
update()
assert(pointer.points.RIGHT)
top = 60
update()
assert(pointer.points.BOTTOM)
shown = false
update()
assert(pointer.points.RIGHT)
shown, locked = true, true
update()
located(nil)
assert(pointer.points.RIGHT and not panel.scripts.OnUpdate)
locked, bag, slot, buttonBag, buttonSlot = false, 0, 2, 0, 2
event("BAG_UPDATE_DELAYED")
located("Backpack  ·  Slot 2")
assert(pointer.points.BOTTOM)
link = "item:" .. book .. ":1"
update()
located(nil)
link = "item:" .. reward
event("BAG_UPDATE_DELAYED")
located(nil)
link = "item:" .. book
event("BAG_UPDATE_DELAYED")
located("Backpack  ·  Slot 2")
SlashCmdList.WHATNOW("pause")
assert(not pointer:IsShown() and not panel.scripts.OnUpdate)
SlashCmdList.WHATNOW("pause")
located("Backpack  ·  Slot 2")
combat = true
update()
assert(not pointer:IsShown() and not panel.scripts.OnUpdate)
combat = false
event("PLAYER_REGEN_ENABLED")
located("Backpack  ·  Slot 2")
offer = id
event("QUEST_DETAIL")
expect("Accept book quest")
assert(not panel.scripts.OnUpdate and not pointer.points.BOTTOM and not select(2,hud()))
ContainerFrameUtil_GetItemButtonAndContainer, C_Container, Enum.BagIndex = nil, nil, nil
UIParent.GetEffectiveScale, pointer.GetEffectiveScale = nil, nil
assert(not state.accepted[id])
offer, quests = nil, {{id=id,title="Synthetic class book",ready=true}}
event("QUEST_FINISHED")
event("QUEST_ACCEPTED",id)
local occurrence = assert(state.accepted[id]).key
local arrow = namedFrame("WhatNowDirectionArrow")
local function held()
    expect("Book on hold")
    assert(not arrow:IsShown() and not state.progress[occurrence])
    assert(state.accepted[id].key == occurrence and not state.accepted[id].rewarded)
end
held()
stock[18249] = secret
event("BAG_UPDATE_DELAYED")
held()
stock[18249] = 0
quests[2] = {id=900003,title="Synthetic alternative",ready=true,map=area}
event("QUEST_LOG_UPDATE")
expect("Turn in quest")
assert(state.current ~= occurrence and not state.progress[occurrence])
quests[2] = nil
event("QUEST_REMOVED",900003)
held()
SlashCmdList.WHATNOW("goal gear")
expect("Check library access")
SlashCmdList.WHATNOW("goal auto")
held()
stock[18249] = 1
stock[book] = 0
event("BAG_UPDATE_DELAYED")
held()
stock[book] = 1
quests[1].ready = false
event("QUEST_LOG_UPDATE")
held()
quests[1].ready = true
local money = C_QuestLog.GetRequiredMoney
C_QuestLog.GetRequiredMoney = function() return secret end
event("QUEST_LOG_UPDATE")
held()
C_QuestLog.GetRequiredMoney = money
x = 0.125
SlashCmdList.WHATNOW("session 30")
held()
x = 0.47
event("PLAYER_STOPPED_MOVING")
expect("Reach Dire Maul")
assert(arrow:IsShown())
SlashCmdList.WHATNOW("session auto")
event("BAG_UPDATE_DELAYED")
expect("Reach Dire Maul")
assert(arrow:IsShown() and select(2,hud()) == "Dire Maul North entrance")
assert(namedFrame("WhatNowObjectiveIcon").target.item == reward)
area, instance, wing = 90014, 429, 34
event("ZONE_CHANGED_NEW_AREA")
assert(hud() ~= "Find Lorekeeper" and not arrow:IsShown() and not state.progress[occurrence])
wing = 37
event("ZONE_CHANGED_NEW_AREA")
held()
marked = true
event("QUEST_LOG_UPDATE")
expect("Find Lorekeeper")
assert(arrow:IsShown())
marked = false
event("QUEST_LOG_UPDATE")
held()
npc = keeper == 14381 and 14382 or 14381
event("QUEST_PROGRESS")
assert(hud() ~= "Turn in book" and not state.progress[occurrence])
npc = keeper
event("QUEST_PROGRESS")
expect("Turn in book")
assert(not state.progress[occurrence])
quests, stock[book], stock[reward], history = {}, 0, 1, true
event("QUEST_TURNED_IN",id,0,0)
assert(state.progress[occurrence].client and state.accepted[id].rewarded and hud() ~= "Turn in book")
local previous = state.lastPlannerRelease
build = "99999"
boot(nil,nil,true)
expect("Unsupported client")
assert(WhatNowCharacter == state and state.lastPlannerRelease == previous and state.progress[occurrence].client)
print(table.concat({facts.build,value(facts,"class"),value(facts,"faction"),value(facts,"level"),
    table.concat(roles,","),book,id,reward}, "|"))
