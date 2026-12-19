local _, app = ...
local Raids = {}
app.Raids = Raids
local E = app.Evidence
local release = app.Pack.raidRelease
local hyjal = release.raids.hyjal
local hyjalStages = hyjal.reputationChain.stages
Raids.hyjalQuests = {}
for _, stage in ipairs(hyjalStages) do Raids.hyjalQuests[stage.id] = stage end

function Raids.target(state)
    if state and state.prefs.goal == "raids" then return release.raids[state.prefs.raid] end
end

function Raids.select(state, option)
    if option == "auto" then
        state.prefs.raid = nil
        if state.prefs.goal == "raids" then state.prefs.goal = nil end
        return true
    end
    if not release.raids[option] then return false end
    state.prefs.raid, state.prefs.goal = option, "raids"
    state.later["raid:" .. option] = nil
    return true
end

local function resetTime(seconds)
    if seconds < 60 then return "under 1 min" end
    local minutes = math.ceil(seconds / 60)
    if minutes < 60 then return "about " .. minutes .. " min" end
    local hours = math.ceil(minutes / 60)
    if hours < 24 then return "about " .. hours .. " hr" end
    return "about " .. math.floor(hours / 24) .. "d " .. (hours % 24) .. "h"
end

local function personalSave(step, snapshot, explain)
    step.raidRecheckAt = snapshot.raidSaveRecheckAt
    local save = snapshot.raidSave
    if not save then
        explain("Your current saved-instance state could not be confirmed.")
    elseif not save.active then
        explain("Your current saved-instance list shows no active personal save for this raid.")
    else
        explain("The client reports an active personal save for this raid.")
        if save.completed then
            explain("The client reports " .. save.completed .. " of " .. save.total .. " encounters completed in that save.")
        end
        if save.unique then
            explain("Personal reset in " .. resetTime(save.expiresAt - snapshot.observedAt) .. ".")
        end
        if save.encounters then
            local rows = { "Personal saved encounters" }
            for _, encounter in ipairs(save.encounters) do
                rows[#rows + 1] = (encounter.killed and "Defeated  " or "Remaining  ") .. encounter.name
            end
            step.raidProgress = table.concat(rows, "\n")
            return save.completed == save.total
        end
    end
end

-- The clock may expire inside the raid. Keep only read-only context
-- from the current instance. A time choice never becomes a raid task.
function Raids.sessionContext(status, snapshot)
    local raid = release.raids[snapshot.raidKey]
    if not raid or snapshot.raidInstance ~= raid.map then return end
    status.destination = raid.name
    personalSave(status, snapshot, function(line)
        status.reason = status.reason .. "\n" .. line
    end)
end

local function questProgress(stage)
    local F = app.Forever
    local rows = F.read(C_QuestLog and C_QuestLog.GetQuestObjectives, stage.id)
    if type(rows) ~= "table" or #rows ~= stage.objectiveCount then return end
    local text, done = {}, true
    for _, row in ipairs(rows) do
        local objective = F.name(F.field(row, "text", "string"))
        local finished = F.field(row, "finished", "boolean")
        if not objective or finished == nil then return end
        text[#text + 1] = (finished and "Done  " or "Remaining  ") .. objective
        done = done and finished
    end
    return table.concat(text, "\n"), done
end

function Raids.defeatedInSave(save, target)
    if not (save and save.unique and target) then return end
    for _, encounter in ipairs(save.encounters or {}) do
        if encounter.name == target then return encounter.killed end
    end
end

function Raids.hyjalQuest(state, snapshot)
    if snapshot.raidInstance ~= hyjal.map or snapshot.inRaid ~= true or state.prefs.content == "pvp" then return end
    local size = E.value(snapshot, "groupSize")
    if not E.integer(size) or size < 2 or size > hyjal.size then return end
    local seedGoal = state.prefs.goal == "seedpod"
    local seed = snapshot.seedPod
    if seedGoal and not (seed and seed.unlocked == false and seed.rank and seed.rank < app.Pack.tierOne.artisan.limit.rank
        and seed.carried == 0 and seed.stored == 0 and not state.seedPodAwaiting) then return end
    local F, active = app.Forever, nil
    for _, quest in ipairs(snapshot.quests) do
        if Raids.hyjalQuests[quest.id] then
            if active then return end
            active = quest
        end
    end
    local offer = snapshot.hyjalRaidOffer
    for _, stage in ipairs(hyjalStages) do
        local id, step = stage.id, {
            title = stage.name, quest = stage.id, goal = seedGoal and "seedpod" or "raids", content = "pve",
            priority = 7, destination = hyjal.name, inDungeon = true, raidRecheckAt = snapshot.raidSaveRecheckAt,
        }
        local quest, occurrence = active and active.id == id and active or nil, state.accepted[id]
        local complete = F.characterQuestCompletion(id, quest ~= nil)
        if complete == true and not quest and occurrence and app.Quests.recoverHandIn(state, occurrence.key, id) then
            app.State.record(state, occurrence.key, "client", app.Journal.entry({
                title = stage.name, label = "Quest turned in",
            }, snapshot.serverTime, snapshot.dailyWindow))
        end
        if complete == false and quest and occurrence and not (occurrence.rewarded or occurrence.removed)
            and quest.failed == false and quest.task == false and not quest.calendar then
            step.key = occurrence.key
            step.evidence = "Current raid instance and quest log"
            local progress, allDone = questProgress(stage)
            step.raidProgress, step.label, step.phase = progress, "Check raid quest", "verify"
            step.reason = stage.objective .. " The quest advances Guardians of Hyjal reputation."
            if quest.ready == true and quest.requiredMoney == 0 then
                step.label, step.phase = "Turn in quest", "turnIn"
                step.reason = "The quest log confirms readiness. Turn it in for Guardians of Hyjal reputation."
                local handIn = snapshot.hyjalRaidHandIn
                if handIn and handIn.id == id and handIn.giver then step.destination = handIn.giver end
            elseif quest.ready == true then
                app.Quests.deferCost(step)
            elseif quest.complete == true or allDone then
                step.label, step.reason = "Check turn-in", "The objectives are complete. Check readiness with your raid."
            elseif Raids.defeatedInSave(snapshot.raidSave, stage.encounter) then
                step.label, step.reason = "Check raid credit",
                    "Your personal save lists this boss as defeated. Check quest credit and the current group lockout."
            elseif quest.ready == false and quest.complete == false then
                step.label, step.phase = stage.action, "objectives"
            end
            local where = quest.location
            if step.phase ~= "verify" and where and where.questWaypoint and where.point then
                local position = F.dungeonPosition(hyjal.map, snapshot.raidListing, where.waypointMap, true)
                if app.Routes.distance(position, where.point) then
                    step.point, step.worldPin, step.travelLabel = where.point, where.point, step.label
                    step.indoor = { instance = hyjal.map, listing = snapshot.raidListing, position = position, raid = true }
                end
            end
            if step.phase == "turnIn" and not step.point and step.destination == hyjal.name then
                step.reason = step.reason .. " The game has no confirmed hand-in waypoint on this floor."
            end
            return step
        end
        if not active and complete == false and offer and offer.id == id
            and F.read(C_QuestLog and C_QuestLog.IsQuestDisabledForSession, id) == false then
            step.key, step.label, step.phase = "raid-offer:" .. id, "Review raid quest", "verify"
            step.evidence = "Current raid and visible quest offer"
            step.reason = stage.objective .. " This quest advances Guardians of Hyjal reputation."
            step.destination = offer.giver or hyjal.name
            local slots = E.value(snapshot, "questSlots")
            if slots == 0 then
                step.label = "Check quest space"
            elseif offer.ready and E.integer(slots) then
                step.label, step.phase, step.costs = "Accept raid quest", "pickup", { questSlots = 1 }
            end
            return step
        end
    end
end

function Raids.candidate(state, snapshot, requested)
    local chosen = Raids.target(state)
    local target = requested or (chosen and state.prefs.raid) or snapshot.raidKey
    local raid = release.raids[target]
    if not raid then return end
    local step = {
        key = "raid:" .. target, goal = "raids", content = "pve",
        priority = 1, label = "Prepare for raid", title = raid.name, autoRaid = not (chosen or requested),
        destination = raid.name, reason = raid.name .. " is a level " .. release.minimumLevel
            .. " raid for up to " .. raid.size .. " players in " .. raid.area .. ".",
        evidence = "Announced raid requirements and current character data",
    }
    local function explain(text)
        step.reason = step.reason .. "\n\n" .. text
    end
    if snapshot.raidInstance == raid.map then
        step.label = "Review encounters"
        explain("You are in this raid. Confirm the current encounters with your group.")
        if personalSave(step, snapshot, explain) then step.label = "Review lockout" end
        if raid == release.raids.barrow then
            local key = app.Watchers.chain
            local carried = snapshot.chainItems and snapshot.chainItems[key.rewardItem]
            step.attunement = key.id
            if carried and carried > 0 then
                step.label, step.destination = "Check prison door", app.Pack.watchers.prison
                step.item, step.itemName = key.rewardItem, key.rewardName
                explain("You have the Brooch of the Wardens. Confirm the prison door with your group.")
            else
                explain("The Brooch of the Wardens opens the inner prison. Review the group's current access.")
            end
        end
        return step
    end
    local approaches = {}
    for _, approach in ipairs(raid.approaches) do approaches[#approaches + 1] = approach.name end
    explain("Published approaches include " .. table.concat(approaches, ", ") .. ".")
    if raid.accessItem then
        local chain = app.Quests.attunementFor(raid.accessItem, snapshot)
        step.item, step.itemName, step.attunement = raid.accessItem, chain and chain.rewardName, chain and chain.id
        local carried = snapshot.chainItems and snapshot.chainItems[raid.accessItem]
        if carried == nil and requested then carried = app.Forever.itemCount(raid.accessItem) end
        if not E.integer(carried) or carried == 0 then
            step.label, step.priority = "Check amulet", -1
            explain("Carry the Drakefire Amulet to enter. Follow your faction's existing preparation if you still need it.")
            return step
        end
    end
    local level, now = E.value(snapshot, "level"), snapshot.raidServerTime or snapshot.serverTime
    if not E.integer(level) or level < release.minimumLevel then
        explain("Check your level and prepare before planning entry.")
    elseif not E.integer(now) or now == 0 then
        step.label = "Check raid opening"
        explain("The opening was announced for " .. release.openingLabel .. ". Current server time is unavailable.")
    elseif now < release.opensAt then
        explain("The announced opening is " .. release.openingLabel .. ".")
        if E.finite(snapshot.observedAt) then
            step.raidRecheckAt = snapshot.observedAt + math.min(3600, release.opensAt - now)
        end
    else
        step.label = "Check raid access"
        explain("The announced opening time has passed. Confirm entry with your group.")
        local size = E.value(snapshot, "groupSize")
        local save = snapshot.raidSave
        local completeSave = personalSave(step, snapshot, explain)
        if not completeSave then step.sessionWork = "raid" end
        if save and save.active then
            step.label = completeSave and "Await raid reset" or "Review lockout"
        end
        if E.integer(size) and size > raid.size then
            step.label = "Check raid size"
            explain("Your current group exceeds the advertised size.")
        elseif snapshot.inRaid == false and not (save and save.active) then
            step.label = "Form raid group"
            explain("Coordinate with your group and confirm its lockout before entering.")
        elseif snapshot.inRaid == true and E.integer(size) and size > 1 and save and not save.active
            and snapshot.raidApproach then
            local approach = snapshot.raidApproach
            step.label, step.point = "Check raid entrance", approach.point
            step.destination = approach.point and (raid.name .. " entrance") or approach.name
            if approach.point then
                step.evidence = "Current world map entrance and personal raid state"
                explain("Your current map marks this entrance. Confirm the route and entry with your group.")
            else
                explain("Your current area matches a published approach. Check the passage with your group.")
            end
        end
    end
    return step
end
