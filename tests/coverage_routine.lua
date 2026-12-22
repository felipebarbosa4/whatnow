-- Independent from the book scenario. Drive the same character through
-- changes in equipment, local gathering, crafting and travel evidence.
class, build = arg[2], arg[4]
local faction = arg[3]
local zone = faction == "Alliance" and 1436 or 1413
local source = faction == "Alliance" and "Jangolode Mine" or "The Merchant Coast"
local area, free, clock = 90001, 2, 247
local contents = {}
local worn, first, better = "item:970271:0:0:0", "item:970272:0:0:0", "item:970273:0:0:0"
local agility = { [worn] = 3, [first] = 5, [better] = 8 }
local function itemID(link) return tonumber(tostring(link):match("^item:(%d+)")) end
local function put(slot, link, count)
    contents[slot] = link and {itemID=itemID(link), hyperlink=link, stackCount=count or 1, isLocked=false, isBound=false}
end
put(1, first)
put(2, better)
quests, cash = {}, 5000
GetTime = function() return clock end
GetServerTime = function() return 1800000000 + clock end
GetNumGroupMembers = function() return 0 end
UnitFactionGroup = function() return faction end
GetInventorySlotInfo = function(key) if key == "BackSlot" then return 15 end end
GetInventoryItemLink = function(_, slot) if slot == 15 then return worn end end
C_Map.GetBestMapForUnit = function() return area end
C_Map.GetMapInfo = function() return {name="Synthetic zone", mapType=3} end
Enum = {
    BagIndex={Backpack=0}, TooltipDataType={Item=0}, TooltipDataLineType={ItemSpellTriggerOnUse=1,
        ItemSpellTriggerOnEquip=2, ItemSpellTriggerOnProc=3},
    QuestFrequency={Default=0}, UIMapType={Zone=3, Micro=5},
    FlightPathState={Current=0, Reachable=1, Unreachable=2},
}
C_TooltipInfo = { GetHyperlink=function(link)
    return {hyperlink=link, id=itemID(link), type=0, lines={{type=0}}}
end }
C_EquipmentSet = {
    CanUseEquipmentSets=function() return true end,
    GetEquipmentSetIDs=function() return {} end,
    GetItemIDs=function() return {} end,
}
C_Container = {
    GetContainerNumSlots=function(bag) return bag == 0 and 4 or 0 end,
    GetContainerNumFreeSlots=function(bag) return bag == 0 and free or 0, 0 end,
    GetContainerItemInfo=function(bag, slot) if bag == 0 then return contents[slot] end end,
}
C_Item = {
    GetItemInfoInstant=function(link) if agility[link] then return itemID(link), nil, nil, "INVTYPE_CLOAK" end end,
    GetItemInfo=function(link)
        if agility[link] then
            return "Synthetic cloak", link, 2, 52, 10, nil, nil, nil, "INVTYPE_CLOAK", nil, nil, nil, nil, nil, nil, 0, false
        end
        return "Synthetic material", nil, nil, nil, nil, nil, nil, nil, nil, nil, 5
    end,
    IsEquippableItem=function(link) return agility[link] ~= nil end,
    IsUsableItem=function() return true end,
    GetItemStats=function(link)
        if agility[link] then return {ITEM_MOD_AGILITY_SHORT=agility[link], ITEM_MOD_STAMINA_SHORT=4} end
    end,
    GetItemCount=function(id)
        for _, item in pairs(contents) do
            if item.itemID == id then return item.stackCount end
        end
        return 0
    end,
    GetItemFamily=function() return 0 end,
    GetItemMaxStackSizeByID=function() return 20 end,
}
local function expect(action)
    assert(hud() == action, "Expected " .. action .. ", got " .. hud())
    assert(not detailsShown())
end
local event = boot()
local state = WhatNowCharacter
local snapshot = app.Forever.capture(1, state.prefs, {})
local value = app.Evidence.value
assert(snapshot.compatible and tostring(snapshot.build) == build and value(snapshot,"class") == class
    and value(snapshot,"faction") == faction and value(snapshot,"level") == 60)
assert(state.lastPlannerRelease == arg[5] .. "/" .. build .. "/" .. app.Pack.revision)
assert(not state.prefs.goal)
expect("Review stat gain")
local card, icon = namedFrame("WhatNowStepCard"), namedFrame("WhatNowObjectiveIcon")
assert(icon.target.itemLink == better and select(2,hud()):find("Slot 2",1,true))
local gain = card.count.text:match("%+(%d+) Agility")
assert(gain == "5" and namedFrame("WhatNowActionArrow"):IsShown())
local old = worn
worn = better
put(2, old)
event("PLAYER_EQUIPMENT_CHANGED", 15)
assert(hud() ~= "Review stat gain")
area = zone
event("ZONE_CHANGED_NEW_AREA")
expect("Gather linen")
local farm = assert(select(2,hud()):match(source), select(2,hud()))
assert(icon.target.item == 2589)
free = 0
put(3, "item:2589", 20)
put(4, "item:910628", 1)
event("BAG_UPDATE_DELAYED")
assert(hud() ~= "Gather linen")
put(3, "item:2589", 8)
event("BAG_UPDATE_DELAYED")
expect("Gather linen")

-- A protected stack cannot be spent, even with a learned recipe open.
put(4, nil)
free = 1
C_TradeSkillUI = {
    IsTradeSkillLinked=function() return false end,
    IsTradeSkillGuild=function() return false end,
    IsNPCCrafting=function() return false end,
    GetBaseProfessionInfo=function() return {professionID=123} end,
    IsRecipeInSkillLine=function(id) return id == 3275 end,
    GetRecipeInfo=function() return {learned=true, disabled=false, craftable=true} end,
    GetRecipeSchematic=function()
        return {outputItemID=1251, quantityMin=1, quantityMax=1,
            reagentSlotSchematics={{reagents={{itemID=2589}}, quantityRequired=1, required=true}}}
    end,
}
local plan
local planner = app.Planner.plan
app.Planner.plan = function(...)
    plan = planner(...)
    return plan
end
SlashCmdList.WHATNOW("keep 2589 8")
SlashCmdList.WHATNOW("craft 3275 3")
local order = state.craft.key
event("TRADE_SKILL_SHOW")
expect("Gather linen")
assert(not plan.reservations["bag:2589"] and not state.progress[order])
put(3, "item:2589", 11)
event("BAG_UPDATE_DELAYED")
expect("Craft items")
local reserved = plan.reservations["bag:2589"]
assert(reserved == 3 and not plan.reservations.cash and not state.progress[order])
event("TRADE_SKILL_LIST_UPDATE")
assert(not state.progress[order])
free = 0
put(3, "item:2589", 8)
put(4, "item:1251", 3)
event("BAG_UPDATE_DELAYED")
assert(state.progress[order].client and state.prefs.materialReserve[2589] == C_Item.GetItemCount(2589))
event("TRADE_SKILL_CLOSE")
SlashCmdList.WHATNOW("goal auto")

-- The cast and taxi controls remain player actions. A reserved fare is
-- neither a payment nor an arrival. A known bind alone is not readiness.
local origin, destination = 90001, 90002
local target = {id=900004, title="Synthetic return", map=destination, ready=true}
area, quests = destination, {target}
C_Item.GetItemCooldown = function() return 200, 60, true end
put(1, "item:6948")
C_QuestLog.IsAccountQuest = function() return false end
C_QuestLog.IsRepeatableQuest = function() return false end
C_QuestLog.IsQuestFlaggedCompleted = function() return false end
GetQuestLogRewardMoney = function() return 300 end
local info = C_QuestLog.GetInfo
C_QuestLog.GetInfo = function(index)
    local quest = info(index)
    quest.frequency = 0
    return quest
end
event("HEARTHSTONE_BOUND")
area = origin
event("ZONE_CHANGED_NEW_AREA")
local active = assert(state.accepted[target.id].key)
assert(hud() ~= "Use Hearthstone" and not state.progress[active])
clock = 265
event("BAG_UPDATE_COOLDOWN")
expect("Use Hearthstone")
assert(select(2,hud()) == "Synthetic inn")
SlashCmdList.WHATNOW("hearth save")
assert(hud() ~= "Use Hearthstone")

local fare = 40
GetTaxiMapID = function() return 90005 end
TaxiNodeCost = function(index) if index == 4 then return fare end end
C_Map.GetMapInfoAtPosition = function() return {mapID=destination, mapType=3} end
C_Map.GetWorldPosFromMapPos = function(_, vector) return 1, vector end
C_Map.GetMapPosFromWorldPos = function(_, vector, map) return map, vector end
C_TaxiMap = { GetAllTaxiNodes=function()
    return {
        {nodeID=9001, name="Origin", state=0, slotIndex=1},
        {nodeID=9002, name="Offered stop", state=1, slotIndex=4,
            position={GetXY=function() return 0.4, 0.5 end}, isMapLayerTransition=false, useSpecialIcon=false},
        {nodeID=9003, name="Locked stop", state=2, slotIndex=5},
    }
end }
event("TAXIMAP_OPENED")
expect("Take flight")
local initialFare = state.flight.reservation.fare
assert(initialFare == 40 and state.flight.totalSpent == 0)
fare = secret
event("TAXIMAP_OPENED")
assert(hud() ~= "Take flight" and not state.flight.reservation)
fare = 55
event("TAXIMAP_OPENED")
expect("Take flight")
local revisedFare = state.flight.reservation.fare
assert(revisedFare == 55 and not state.flight.pending)
event("TAXIMAP_CLOSED")
assert(hud() ~= "Take flight" and not state.flight.reservation and state.flight.totalSpent == 0)
SlashCmdList.WHATNOW("hearth auto")
expect("Use Hearthstone")
local homeAction = hud()
area = destination
event("ZONE_CHANGED_NEW_AREA")
expect("Turn in quest")
assert(not state.progress[active] and state.progress[order].client)
quests = {}
event("QUEST_TURNED_IN",target.id,0,0)
assert(state.progress[active].client and state.progress[order].client)
print(table.concat({snapshot.build,value(snapshot,"class"),value(snapshot,"faction"),value(snapshot,"level"),
    gain,farm,reserved,C_Item.GetItemCount(2589),homeAction,initialFare,revisedFare,state.flight.totalSpent,
    tostring(state.progress[order].client),tostring(state.progress[active].client)}, "|"))
