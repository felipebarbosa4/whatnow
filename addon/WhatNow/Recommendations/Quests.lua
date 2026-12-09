local _, app = ...
local Quests = {}
app.Quests = Quests

function Quests.candidates(state, snapshot)
    local candidates = {}
    if not state then return candidates end
    for _, quest in ipairs(snapshot.quests) do
        local occurrence = app.State.syncQuest(state, quest.id)
        if not occurrence.rewarded and not occurrence.removed and quest.failed == false and quest.task == false then
            local ready = quest.ready == true
            local solo = quest.groupSize == 0 or quest.groupSize == 1
            if ready or (quest.ready == false and solo and quest.elite == false) then
                local location = quest.location
                local label = ready and "Turn in quest" or "Do quest objectives"
                if not location then label = "Check quest log" end
                candidates[#candidates + 1] = {
                    key = occurrence.key,
                    goal = "quests",
                    title = quest.title,
                    destination = location and location.name,
                    point = location and location.point,
                    label = label,
                    priority = (ready and 4 or 2) + (location and 1 or 0),
                    reason = ready and "The game reports this accepted quest is ready to turn in."
                        or "This is an accepted quest in your current log.",
                    evidence = "Client quest log",
                    phase = ready and "turnIn" or "objectives",
                    manual = true,
                }
            end
        end
    end
    return candidates
end
