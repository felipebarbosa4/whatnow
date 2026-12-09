local _, app = ...
local Quests = {}
app.Quests = Quests
local E = app.Evidence
local byID, weeklyDungeon = {}, {}
for _, chain in ipairs(app.Pack.questChains) do
    for index, id in ipairs(chain.questIDs) do
        byID[id] = { chain = chain, previous = chain.questIDs[index - 1] }
    end
end
for _, id in ipairs(app.Pack.weeklyDungeonQuests) do weeklyDungeon[id] = true end
Quests.chainByID, Quests.weeklyDungeon = byID, weeklyDungeon

local function candidate(quest, occurrence, snapshot, state)
    if occurrence.removed or occurrence.rewarded or quest.failed ~= false or quest.task ~= false then return end
    local ready = quest.ready == true
    local solo = (quest.groupSize == 0 or quest.groupSize == 1) and quest.elite == false and not weeklyDungeon[quest.id]
    local phase, label, detail, priority = "verify", "Check quest log", "The quest log cannot confirm the next action.", 0
    local location = quest.location
    if ready then
        phase, label, priority = "turnIn", "Turn in quest", 5
        detail = "The game reports this accepted quest is ready to turn in."
    elseif quest.complete == true then
        phase, label, priority = "completeObjectives", "Check turn-in", 3
        detail = "Objectives are complete. The game has yet to confirm readiness to turn in."
        location = nil
    elseif quest.ready == false and quest.complete == false and (solo or snapshot.groupQuest == quest.id) then
        phase, label, priority = "objectives", "Do quest objectives", 2
        detail = solo and "This is a solo-eligible quest in your current log."
            or "You confirmed that your current group is ready for this quest."
    elseif weeklyDungeon[quest.id] then
        phase, label, priority = "prepare", "Prepare dungeon", 1
        detail = "Review the required dungeon objectives and confirm your group before planning travel."
        if not occurrence.weeklyWindow then detail = detail .. " This reset window is unknown." end
        location = nil
    else
        location = nil
    end
    local saved = state.progress[occurrence.key]
    local conflict = saved and saved.manual and saved.manualPhase and saved.manualPhase ~= phase
    if conflict then
        label, detail, location = "Check quest status",
            "The current quest state differs from the manual confirmation. Undo it to resume guidance.", nil
    elseif not location and (phase == "turnIn" or phase == "objectives") then
        label = "Check quest log"
        detail = detail .. " A usable destination is unavailable."
    end
    local goal = weeklyDungeon[quest.id] and "dungeons" or "quests"
    local step = {
        key = occurrence.key, quest = quest.id, goal = goal, title = quest.title,
        destination = location and location.name, point = location and location.point,
        label = label, priority = priority + (location and 1 or 0), reason = detail,
        evidence = "Client quest log", phase = phase, manual = not conflict, conflict = conflict,
        weekly = occurrence.weeklyWindow,
    }
    if phase == "objectives" or phase == "turnIn" then
        app.Gear.decorateQuest(step, quest, snapshot)
        app.Economy.decorateQuest(step, quest, state.prefs)
    end
    return step
end

local function offered(candidateList, snapshot)
    for _, offer in ipairs(snapshot.offers or {}) do
        local entry = byID[offer.id]
        if entry and snapshot.completedQuests[offer.id] == false then
            local chain = entry.chain
            local faction, level = E.value(snapshot, "faction"), E.value(snapshot, "level")
            local applicable = false
            for _, allowed in ipairs(chain.factions) do if allowed == faction then applicable = true end end
            if applicable and E.finite(level) and level >= chain.minimumLevel then
                local prerequisite = not entry.previous or snapshot.completedQuests[entry.previous] == true
                local room = E.value(snapshot, "questLogRoom")
                local ready = prerequisite and room == true
                local reason = "The NPC is offering the next supported quest in the mail chain."
                if not prerequisite then
                    reason = "Confirm the preceding quest in the mail chain before taking this offer."
                elseif not room then
                    reason = "The quest log has no confirmed free slot. Review it before accepting more work."
                end
                candidateList[#candidateList + 1] = {
                    key = "offer:" .. offer.id, title = offer.title, goal = "quests",
                    label = ready and "Accept quest" or "Check quest log", priority = ready and 5 or 0,
                    reason = reason, evidence = "Current NPC offer and character quest history",
                    phase = "offer",
                }
            end
        end
    end
end

function Quests.candidates(state, snapshot)
    local candidates = {}
    if not state then return candidates end
    for _, quest in ipairs(snapshot.quests) do
        local occurrence = app.State.syncQuest(state, quest.id, quest.weeklyWindow)
        local step = candidate(quest, occurrence, snapshot, state)
        if step then candidates[#candidates + 1] = step end
    end
    offered(candidates, snapshot)
    return candidates
end
