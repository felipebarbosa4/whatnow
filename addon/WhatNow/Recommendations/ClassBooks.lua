local _, app = ...
local Books = {}
app.ClassBooks = Books

local E, F = app.Evidence, app.Forever
local catalog = app.Pack.classBooks
local library = app.Pack.dungeonSets.anthionChain.approaches.library
Books.quests = {}
for _, row in pairs(catalog.classes) do Books.quests[row.quest] = true end

local function classBook(state, snapshot)
    local focus = state.prefs.goal
    if not snapshot.compatible or E.value(snapshot, "unsafe") ~= false or state.prefs.content == "pvp"
        or (focus and focus ~= "gear" and focus ~= "quests") then return end
    local row = catalog.classes[E.value(snapshot, "class")]
    if not row then return end
    return row, catalog.keepers[row.keeper]
end

local function hasReward(row)
    local first = app.Character.equippedItemID("Trinket0Slot")
    local second = app.Character.equippedItemID("Trinket1Slot")
    local owned = F.itemCount(row.reward, true)
    return first == row.reward or second == row.reward or (owned and owned > 0), first == 0 or second == 0
end

local function baseStep(row, keeper, title)
    return {
        quest = row.quest, goal = "gear", progressionGoal = "quests", content = "pve", priority = 4,
        title = title or row.name, item = row.book, itemName = row.name,
        reason = "This book is for your class. Return it to " .. keeper.name .. " in the Dire Maul library to earn the "
            .. catalog.rewardName .. ", a trinket with Nature Resistance and a class bonus.",
        evidence = "Reviewed Forever book quest and class reward",
    }
end

function Books.pickup(state, snapshot)
    local row, keeper = classBook(state, snapshot)
    if not row or (state.accepted[row.quest] or {}).rewarded then return end
    local count = F.itemCount(row.book)
    if not E.integer(count) or (count == 0 and (state.prefs.goal ~= "gear" or F.partyMap() ~= library.instance)) then return end
    if F.characterQuestCompletion(row.quest, false) ~= false then return end
    local api = C_QuestLog
    if F.read(api.IsQuestDisabledForSession, row.quest) ~= false or F.read(api.IsQuestTask, row.quest) ~= false then return end
    local owned, empty = hasReward(row)
    if owned then return end
    local step = baseStep(row, keeper)
    step.key, step.fallback, step.phase = "quest-offer:" .. row.quest, true, "verify"
    if count == 0 then
        step.label, step.destination, step.priority = "Find class book", "Dire Maul", 1
        step.reason = "Dire Maul bosses or a Dusty Tome can yield this tradeable book. " .. step.reason
        return step
    end
    local offer = snapshot.classBookOffer
    if offer and offer.id ~= row.quest then offer = nil end
    if snapshot.questDialogue and not offer then return end
    local slots = E.value(snapshot, "questSlots")
    if not E.integer(slots) or slots == 0 then
        step.bookHold = "A free quest slot is unconfirmed."
        step.label, step.reason = "Check quest space", "Check for a free quest log slot. " .. step.reason
    elseif offer and offer.ready then
        step.label, step.phase, step.costs = "Accept book quest", "pickup", { questSlots = 1 }
        step.evidence, step.fillsEmptySlot = "Current native quest offer and carried book", empty
    elseif offer then
        step.bookHold = "The open offer is not ready to accept."
        step.label, step.reason = "Review book quest", "Check the current quest offer. " .. step.reason
    else
        step.label, step.fillsEmptySlot = "Open class book", empty
        step.bagAction = row.book
        step.reason = "Right-click this book in your bags to open the quest. " .. step.reason
        step.evidence = "Current carried class book and reviewed starter"
    end
    return step
end

function Books.handIn(state, snapshot, quest, occurrence)
    local row, keeper = classBook(state, snapshot)
    if not row or row.quest ~= quest.id or occurrence.removed or occurrence.rewarded or quest.failed ~= false
        or quest.task ~= false or not quest.ordinaryFrequency or F.characterQuestCompletion(row.quest, true) ~= false
        or hasReward(row) then return end
    local step = baseStep(row, keeper, quest.title)
    step.key, step.phase, step.fallback = occurrence.key, "verify", true
    step.label = "Check book quest"
    local count = F.itemCount(row.book)
    if not E.integer(count) or count == 0 then
        step.bookHold = "Auto needs the matching class book in your bags."
        step.label, step.reason = "Check carried book", "Confirm your class book is still in your bags. " .. step.reason
        return step
    end
    if quest.ready ~= true or quest.requiredMoney ~= 0 then
        step.bookHold = "The quest has not confirmed a ready, free hand-in."
        return step
    end
    step.item, step.itemName = row.reward, catalog.rewardName
    local map, listing = F.partyMap()
    local inside = map == library.instance
    local atKeeper = inside and F.creatureID("npc") == keeper.id
    if inside and (atKeeper or listing == library.listings[1] or listing == library.listings[2]) then
        step.destination, step.phase, step.label = keeper.name, "turnIn", atKeeper and "Turn in book" or "Find Lorekeeper"
        step.flightIntent, step.fallback, step.inDungeon = step.key, false, true
        local where = not atKeeper and quest.location
        if where and where.questWaypoint and where.point and where.waypointMap ~= library.map then
            local position = F.dungeonPosition(map, listing, where.waypointMap)
            if app.Routes.distance(position, where.point) then
                step.point, step.travelLabel, step.questWaypoint = where.point, "Find Lorekeeper", true
                step.indoor = { instance = map, listing = listing, position = position }
            end
        end
        if not atKeeper and listing == library.listings[1] then
            step.reason = step.reason .. " From the first North courtyard, take the west door to the Athenaeum."
        end
        if not atKeeper and not step.point then
            step.bookHold = "Waiting for a floor marker or a conversation with " .. keeper.name .. "."
        end
        step.evidence = "Current quest readiness and verified Dire Maul approach"
        return step
    end
    if F.read(IsInInstance) ~= false then return end
    local key = F.itemCount(library.key.id)
    if not E.integer(key) or key == 0 then
        step.bookHold = key == 0 and "No Crescent Key in your bags for the North entrance."
            or "Auto cannot confirm a carried Crescent Key yet."
        step.label, step.destination = "Check library access", library.key.name
        step.reason = "The North shortcut uses the Crescent Key. Pusillin in Dire Maul East can drop it. " .. step.reason
        return step
    end
    local point = F.mapPoint(library.map, library.x, library.y)
    local distance = app.Routes.distance(E.value(snapshot, "position"), point)
    if not point or (state.prefs.sessionSeconds and (not distance or distance > app.Routes.serviceRange)) then
        step.bookHold = "Auto cannot confirm a route to the library within this session."
        step.label, step.destination = "Check library route", library.name
        local reason = point and "Travel to the library within your play window is unconfirmed. "
            or "The current map did not supply a usable entrance point. "
        step.reason = reason .. step.reason
        return step
    end
    step.label, step.travelLabel, step.destination = "Enter Dire Maul", "Reach Dire Maul", library.name
    if not distance then step.bookHold = "No confirmed bearing to the North entrance." end
    step.point, step.flightIntent, step.phase, step.fallback = point, step.key, "objectives", false
    step.reason = "You carry the Crescent Key for the North approach. " .. step.reason
    return step
end
