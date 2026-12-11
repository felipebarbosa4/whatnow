local _, app = ...
local Raids = {}
app.Raids = Raids
local E = app.Evidence
local release = app.Pack.raidRelease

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

function Raids.candidate(state, snapshot)
    local chosen = Raids.target(state)
    local raid = chosen or release.raids[snapshot.raidKey]
    if not raid then return end
    local step = {
        key = "raid:" .. (chosen and state.prefs.raid or snapshot.raidKey), goal = "raids", content = "pve",
        priority = 1, label = "Prepare for raid", title = raid.name, autoRaid = not chosen,
        destination = raid.name, reason = raid.name .. " is a level " .. release.minimumLevel
            .. " raid for up to " .. raid.size .. " players in " .. raid.area .. ".",
        evidence = "Announced raid requirements and current character data",
    }
    local function explain(text)
        step.reason = step.reason .. "\n\n" .. text
    end
    if snapshot.raidInstance == raid.map then
        step.inRaid = true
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
        if not E.integer(carried) or carried == 0 then
            step.label, step.priority = "Check amulet", -1
            explain("Carry the Drakefire Amulet to enter. Follow your faction's existing preparation if you still need it.")
            return step
        end
    end
    local level, now = E.value(snapshot, "level"), snapshot.serverTime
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
