local _, app = ...
local Reals = {}
app.DailyReals = Reals

local E, F = app.Evidence, app.Forever
local profile = app.Pack.undermineGear.daily
local encounters, byEncounter = {}, {}
for _, entry in ipairs(app.Pack.dungeonTiming.encounters) do encounters[entry.id] = entry end
for _, entry in ipairs(profile.encounters) do byEncounter[entry.encounter] = entry end

local function bossStatus(snapshot, encounter, day)
    local row = byEncounter[encounter]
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

function Reals.status(snapshot, encounter)
    return bossStatus(snapshot, encounter, snapshot.dailyWindow)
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

-- Match the catalog's named boss and instance, never a weekly item, to
-- the separate daily record. No receipt or active group is implied.
local searches = {}
for _, quest in ipairs(app.Pack.weeklyDungeons.quests) do
    for _, target in ipairs(quest.targets) do
        for _, entry in ipairs(profile.encounters) do
            local boss = encounters[entry.encounter]
            if boss and boss.map == target.map and boss.name == target.boss then
                searches[#searches + 1] = {target=target, encounter=boss.id}
            end
        end
    end
end

-- The live, read-only search can use today's native clock even if the
-- client omits its mode. Never save or qualify timing with this window.
local function searchDay(snapshot)
    local day = snapshot.dailyWindow
    if not day or day.mode ~= nil or day.boundary then return day end
    local now = F.read(GetServerTime)
    local left = F.read(C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset)
    if E.integer(now) and now > 0 and now == snapshot.serverTime and now == F.read(GetServerTime)
        and E.integer(left) and left > app.QuestCalendar.dailyClockMargin then
        return {build=snapshot.build, boundary=now + left, resetIn=left}
    end
end

local function preferred(option, best, limited)
    if not best then return true end
    if limited and option.total ~= best.total then return (option.total or math.huge) < (best.total or math.huge) end
    return (option.distance or math.huge) < (best.distance or math.huge)
end

local function selectionReason(best, second, limited)
    if not second then return "Only eligible boss found." end
    if limited and best.total ~= second.total then
        return second.total and "Shortest measured visit including the approach."
            or "Only visit with an approach and run estimate."
    end
    if best.distance ~= second.distance then
        return second.distance and "Nearest mapped approach among comparable runs."
            or "Only comparable approach with a known distance."
    end
    return "First eligible match. No clear advantage over the other options."
end

-- A public search is a proposal, never an agreement. Keep party identity
-- only in the current session and check it again on every refresh.
local function partyCue(plan, snapshot, state, context, post, best, day, window, daily, reason, recheck)
    local roster, size, raid = app.DungeonTiming.party()
    if not roster or raid or size ~= E.value(snapshot, "groupSize") or F.otherWaypoint(state.prefs) then return end
    local target = best.target
    local loadout = E.value(snapshot, "loadout") or {}
    local action = {mode="daily", key=post.encounter, item=target.item, week=post.week,
        size=size, roster=roster, proposal=post.day, group=loadout.group, config=loadout.config}
    local agreed = post.agreement
    local cue = {title=target.dungeon, destination=target.dungeon, reason=reason, dailyReal=daily}
    if agreed and agreed.roster == roster and agreed.config == action.config and agreed.group == action.group then
        local source = {target=target, week=post.week, resetIn=day.resetIn,
            remaining=window - (best.allowance or 0), key="daily:" .. post.encounter}
        local wake = app.Planner.weeklySource(plan, snapshot, state, source, cue)
        if not wake then return end
        recheck = math.min(wake, recheck)
    else
        post.agreement = nil
        cue.label, cue.weeklyPartyButton = "Confirm party", true
        cue.reason = "Confirm only if the party agreed to run " .. target.dungeon .. ".\n" .. reason
        snapshot.weeklyPartyAction = action
    end
    plan.status, context.dailyPost = cue, post
    return recheck
end

function Reals.interruptedPost(snapshot, state, post)
    if not post or not post.agreement or not state or state.pinned or state.finish
        or state.prefs.goal or state.prefs.content == "pvp" or not snapshot.compatible then return end
    local reads = snapshot.worldReads
    if reads == "combat" or reads == "taxi flight" or reads == "dead or ghost" then return post end
    if not snapshot.outdoorGroup or snapshot.groupQuest or post.mode ~= E.value(snapshot, "gameMode")
        or (snapshot.weeklyWindow and snapshot.weeklyWindow ~= post.week) then return end
    local missing = snapshot.positionIssue
    if state.prefs.paused or missing == "map" or missing == "coordinates" or missing == "map scale"
        or snapshot.weeklyPickupState == "partial log" or snapshot.weeklyPickupState == "reset" then
        return post
    end
end

local function wallet()
    local amount, info = F.characterCurrency(app.Pack.undermineGear.currency)
    local cap = F.field(info, "maxQuantity", "number")
    if not E.integer(amount) or not E.integer(cap) or cap == 0
        or F.field(info, "useTotalEarnedForMaxQty", "boolean") ~= false then
        return nil, "Room for more Tarnished Undermine Reals is unconfirmed."
    end
    if amount >= cap then return nil, "Your Tarnished Undermine Reals are capped." end
    return amount, info
end

local function agreedTarget(post, party)
    local agreed = post and post.agreement
    if not agreed or agreed.key ~= post.encounter then return end
    for _, row in ipairs(searches) do
        if row.encounter == post.encounter and row.target.item == agreed.item
            and app.Quests.inDungeonWing(row.target, party) then return row.target end
    end
end

function Reals.encounterEnded(context, id, mode, result)
    local post = context.dailyPost
    if not post or id ~= post.encounter or result ~= 1 or not E.integer(mode) then return end
    local map, listing = F.partyMap()
    local _, _, difficulty = F.read(GetInstanceInfo)
    if difficulty == mode and agreedTarget(post, {map=map, dungeon=listing}) then
        -- Retire the direction only. Loot and the daily flag arrive independently.
        context.dailyPost = nil
        return true
    end
end

function Reals.inside(plan, snapshot, state, context, post)
    local party, agreed = snapshot.weeklyParty, post.agreement
    local target = agreedTarget(post, party)
    if not target or not state or not snapshot.compatible or not E.finite(snapshot.observedAt)
        or state.pinned or state.finish or state.prefs.goal or state.prefs.content == "pvp"
        or snapshot.worldReads ~= "enabled" or snapshot.groupQuest
        or post.week ~= snapshot.weeklyWindow or post.mode ~= E.value(snapshot, "gameMode") then return end
    local roster, size, raid = app.DungeonTiming.party()
    local loadout = E.value(snapshot, "loadout") or {}
    if not roster or raid or roster ~= agreed.roster or size ~= agreed.size
        or loadout.group ~= agreed.group or loadout.config ~= agreed.config then return end
    local remaining, unavailable = app.State.sessionRemaining(state, snapshot.serverTime)
    local day = searchDay(snapshot)
    if unavailable or (remaining and remaining <= 0) or not day or day.boundary ~= post.day
        or bossStatus(snapshot, post.encounter, day) ~= "clear" then return end
    local amount, info = wallet()
    if not amount then return end
    context.dailyPost = post
    if plan.current or not plan.status or (plan.status.label ~= "No verified task" and not plan.status.deferredCharge)
        or state.prefs.paused or snapshot.questDialogue or F.otherWaypoint(state.prefs) then return end
    local texture = F.field(info, "iconFileID", "number")
    local cue = {dailyInside=true, title=target.dungeon, label="No boss marker", destination=target.dungeon,
        reason=target.boss .. " can drop Tarnished Undermine Reals for gear.\n",
        dailyReal={boss=target.boss, zone=target.dungeon, balance=amount,
            texture=E.integer(texture) and texture > 0 and texture or nil}}
    local position, point = F.dungeonBossMarker(party.map, party.dungeon, post.encounter)
    if position and app.Routes.distance(position, point) then
        cue.indoor = {instance=party.map, listing=party.dungeon, position=position}
        cue.label, cue.travelLabel = "At boss marker", "Reach boss marker"
        app.Routes.localGuidance(cue, position, point)
        cue.reason = cue.reason .. "The map marks the boss on this floor. The arrow cannot follow corridors."
        plan.weeklyMeeting = cue
    else
        cue.reason = cue.reason .. "No unique direction on this floor. WhatNow will recheck as you move."
    end
    if not cue.bearing then cue.destination = cue.label end
    plan.status = cue
    return snapshot.observedAt + math.min(remaining or math.huge, day.resetIn)
end

function Reals.afterWeekly(plan, snapshot, state, context, post)
    local grouped = E.value(snapshot, "groupSize") ~= 0
    if grouped and not (post and snapshot.outdoorGroup and not snapshot.groupQuest
        and post.week == snapshot.weeklyWindow and post.mode == E.value(snapshot, "gameMode")) then return end
    if state.prefs.paused or state.prefs.content == "pvp" or plan.itinerary or snapshot.weeklyListing
        or snapshot.worldReads ~= "enabled" or snapshot.questCoverage ~= "visible log"
        or not snapshot.weeklyWindow
        or F.read(IsInInstance) ~= false or (state.flight and (state.flight.pending or state.flight.reservation))
        or not E.finite(snapshot.observedAt) then return end
    for _, quest in ipairs(snapshot.quests) do if app.Quests.weeklyDungeon[quest.id] then return end end
    local function idle(reason)
        plan.status.reason = "In Demand is complete. " .. reason .. " Auto will keep checking for other work."
    end
    local remaining, unavailable = app.State.sessionRemaining(state, snapshot.serverTime)
    local day = searchDay(snapshot)
    if unavailable or not (day and day.resetIn and day.boundary) then
        return idle("Today's boss rewards are unconfirmed.")
    end
    -- Five minutes is a search cutoff, never a promise that a run fits.
    local window = math.min(remaining or math.huge, day.resetIn)
    if window <= 300 then return idle("There is little time to form a dungeon group before reset or session end.") end
    local amount, info = wallet()
    if not amount then return idle(info) end
    local estimate = day.mode and app.DungeonTiming.weeklyEstimates(state, snapshot)
    local best, encounter, late, second
    local covered
    if grouped then
        if post.day ~= day.boundary then return end
    else
        local targets = {}
        for _, row in ipairs(searches) do targets[#targets + 1] = row.target end
        covered = F.postedDailyTargets(targets)
    end
    for _, row in ipairs(searches) do
        if (not grouped or post.encounter == row.encounter) and (not covered or covered[row.target.item])
            and bossStatus(snapshot, row.encounter, day) == "clear" then
            local option = app.Planner.dungeonSearchOption(snapshot, row.target, estimate)
            if option then
                if (option.total or option.allowance or 0) >= window then
                    late = true
                elseif preferred(option, best, remaining) then
                    second, best, encounter = best, option, row.encounter
                elseif preferred(option, second, remaining) then
                    second = option
                end
            end
        end
    end
    if not best then
        if covered then return idle("No eligible daily boss matched your current listing.") end
        return idle(late and "The measured dungeon visits exceed your available time."
            or "No accessible dungeon boss has a confirmed open daily reward.")
    end
    local target = best.target
    local time = best.total and ("Estimated approach and visit: " .. math.ceil(best.total / 60) .. " min. Group search time varies.")
        or "Group search and full run time are unknown."
    local texture = F.field(info, "iconFileID", "number")
    local daily = { boss=target.boss, zone=target.dungeon, balance=amount,
        texture=E.integer(texture) and texture > 0 and texture or nil, choice=selectionReason(best, second, remaining) }
    if best.total then daily.minutes = math.ceil(best.total / 60) end
    if grouped or covered then daily.choice = "Matches your posted dungeon search." end
    local reason = target.boss .. " can drop Tarnished Undermine Reals for gear.\n"
        .. "Weekly complete. Daily reward open. " .. daily.choice
    local cutoff = math.max(300, best.total or best.allowance or 0)
    local left = window - cutoff
    if best.timing then left = math.min(left, best.timing.expiresAt - snapshot.serverTime) end
    local recheck = snapshot.observedAt + math.max(1, left)
    if grouped then return partyCue(plan, snapshot, state, context, post, best, day, window, daily, reason, recheck) end
    local listing, why = F.weeklyListing(snapshot, state, {
        daily=day.boundary, encounter=encounter, week=snapshot.weeklyWindow, targets={target},
    })
    if not listing or (covered and not listing.search) then
        return idle(why == "no match" and "Your group listing covers another activity."
            or "Group Finder is unavailable for this dungeon.")
    end
    if context and listing.search then
        context.dailyPost = {week=snapshot.weeklyWindow, day=day.boundary, mode=day.mode, encounter=encounter}
    end
    snapshot.weeklyListing, snapshot.weeklyLFGState = listing, why
    plan.status = {label="Earn Reals", title=target.dungeon, destination=target.dungeon,
        reason=reason .. "\n" .. time, dailyReal=daily, weeklyJoin=true}
    return recheck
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
