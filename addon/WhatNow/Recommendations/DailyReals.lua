local _, app = ...
local Reals = {}
app.DailyReals = Reals

local E, F = app.Evidence, app.Forever
local profile = app.Pack.undermineGear.daily
local encounters, byEncounter = {}, {}
for _, entry in ipairs(app.Pack.dungeonTiming.encounters) do encounters[entry.id] = entry end
for _, entry in ipairs(profile.encounters) do byEncounter[entry.encounter] = entry end

function Reals.status(snapshot, encounter)
    local row, day = byEncounter[encounter], snapshot.dailyWindow
    if not row or not snapshot.compatible or not (day and day.boundary and day.resetIn)
        or day.build ~= snapshot.build or day.mode ~= E.value(snapshot, "gameMode")
        or E.value(snapshot, "unsafe") ~= false then return "unknown" end
    local observations = snapshot.dailyRealFlags
    if not observations then
        observations = {}
        snapshot.dailyRealFlags = observations
    end
    if observations[encounter] then return observations[encounter] end
    local api = C_QuestLog
    local flag
    if api and F.read(api.IsAccountQuest, row.flag) == false then
        flag = F.read(api.IsQuestFlaggedCompleted, row.flag)
    end
    local status = flag == true and "recorded" or (flag == false and "clear" or "unknown")
    observations[encounter] = status
    return status
end

local function openBeforeReset(snapshot, encounter, budget)
    return Reals.status(snapshot, encounter) == "clear" and (not budget or budget < snapshot.dailyWindow.resetIn)
end

function Reals.fundsVisit(snapshot, step)
    if step.setEncounter then return step.setRealBoss ~= nil end
    local visit = step.dungeonVisit
    return visit and openBeforeReset(snapshot, visit.encounter, step.dungeonBudget)
end

function Reals.describeSetRoutes(snapshot, candidates)
    local room
    for _, step in ipairs(candidates) do
        if step.setEncounter and not (step.gearPlanReviewOnly or step.conflict)
            and openBeforeReset(snapshot, step.setEncounter, step.dungeonBudget) then
            if room == nil then
                local balance, info = F.characterCurrency(app.Pack.undermineGear.currency)
                local cap = F.field(info, "maxQuantity", "number")
                room = E.integer(balance) and E.integer(cap) and cap > balance
                    and F.field(info, "useTotalEarnedForMaxQty", "boolean") == false
            end
            if not room then return end
            step.setRealBoss = encounters[step.setEncounter].name
            step.reason = step.reason .. "\nThis boss can also drop today's Tarnished Undermine Reals."
        end
    end
end

local labels = { clear = "Still open", recorded = "Recorded today", unknown = "Check status" }

function Reals.rows(snapshot)
    local rows = {}
    local _, currency = F.characterCurrency(app.Pack.undermineGear.currency)
    local texture = F.field(currency, "iconFileID", "number")
    local icon = E.integer(texture) and texture > 0 and {
        texture = texture, title = "Tarnished Undermine Real",
        description = "The daily record and actual currency loot are tracked separately.",
    } or nil
    for _, entry in ipairs(profile.encounters) do
        local encounter = encounters[entry.encounter]
        local status = labels[Reals.status(snapshot, entry.encounter)]
        rows[#rows + 1] = {
            title = encounter.name, detail = profile.instances[tostring(encounter.map)], status = status, icon = icon,
        }
    end
    return rows
end

function Reals.lootCandidate(state, snapshot)
    local goal = state.prefs.goal
    if not snapshot.visibleReals or not snapshot.realLootDungeon or snapshot.realLootFromItem ~= false or snapshot.pinnedReal
        or state.prefs.content == "pvp" or (goal and goal ~= "gear" and goal ~= "dungeons") then return end
    local balance, info = F.characterCurrency(app.Pack.undermineGear.currency)
    local cap = F.field(info, "maxQuantity", "number")
    if E.integer(balance) and E.integer(cap) and cap > 0 and balance >= cap
        and F.field(info, "useTotalEarnedForMaxQty", "boolean") == false then return end
    return {
        key = "loot:current-reals", goal = goal or "gear", content = "pve", priority = 12, inDungeon = true, realLoot = true,
        title = "Tarnished Undermine Real", label = "Loot Reals",
        reason = "The current loot window shows a Tarnished Undermine Real ready to loot.",
        evidence = "Current native loot slot",
    }
end
