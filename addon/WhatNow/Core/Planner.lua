local _, app = ...
local Planner = {}
app.Planner = Planner
local Evidence = app.Evidence

local function status(label, reason)
    return { label = label, reason = reason }
end

local function blocked(state, snapshot)
    if not snapshot.compatible then
        return status("Unsupported client", "This client build is outside the data pack's coverage.")
    elseif not state then
        return status("Needs check", "Saved progress uses an unsupported or damaged format.")
    elseif app.State.isPaused(state) then
        return status("Paused", "Resume when you want guidance again.")
    elseif state.prefs.owner == "other" or Evidence.value(snapshot, "otherOwner") == true then
        return status("Other guide active", "Navigation is reserved for another guide or the current game waypoint.")
    elseif Evidence.value(snapshot, "unsafe") ~= false then
        return status("Waiting", "Guidance will refresh when the character is ready.")
    end
end

local function reserve(snapshot, ledger, costs, protectedCash)
    for resource, amount in pairs(costs or {}) do
        local available = Evidence.value(snapshot, resource)
        if not Evidence.integer(amount) or not Evidence.integer(available) then return false end
        if resource == "cash" then available = available - protectedCash end
        if amount + (ledger[resource] or 0) > available then return false end
    end
    for resource, amount in pairs(costs or {}) do
        ledger[resource] = (ledger[resource] or 0) + amount
    end
    return true
end

local function sharesQuestStop(first, nextStep)
    return first.shareable and nextStep.shareable and first.key ~= nextStep.key
        and first.goal == nextStep.goal and first.phase == nextStep.phase
        and not first.costs and not nextStep.costs and app.Routes.distance(first.point, nextStep.point) == 0
end

local function resumeAtQuestStop(previous, state, snapshot, candidates)
    if not previous or not previous.sharedQuestStop or state.current ~= previous.current.key then return end
    local current, companion = previous.current, previous.next
    local yards = app.Routes.distance(Evidence.value(snapshot, "position"), companion.point)
    if not yards or yards > app.Routes.arrivalRange then return end
    local history = state.progress[current.key]
    local finished = history and history.client
    local nextKey
    for _, step in ipairs(candidates) do
        if step.key == companion.key and sharesQuestStop(current, step) then
            nextKey = step.key
        elseif step.key == current.key and current.phase == "objectives" and not step.conflict
            and (step.phase == "turnIn" or step.phase == "completeObjectives") then
            finished = true
        end
    end
    if finished then return nextKey end
end

local function servesGoal(step, goal)
    return not goal or step.goal == goal or step.progressionGoal == goal
        or (goal == "quests" and step.quest ~= nil) or (goal == "dungeons" and step.dungeonQuest)
end

function Planner.servesContent(step, preference)
    if not preference or preference == "both" or step.finish or step.repair then return true end
    if step.content then return step.content == preference end
    return preference == "pve" and not step.quest
end

local battlegroundActions = {
    active = { "Battleground active", "You are in a PvP match. Follow your team's objectives in the game.", 8 },
    confirm = { "Review match invite", "The game has a match offer. Review it in the game's invite. Match duration is unknown.", 8 },
    queued = { "PvP queue active", "Your PvP queue is active. Check the game for its status or to leave. Wait time is unknown.", 2 },
    available = { "Review battleground", "The game lists this battleground as available. Review it in the PvP pane. "
        .. "Battlegrounds can award Honor and Rank Points. Queue and match times are unknown.", 0 },
}

function Planner.battleground(snapshot)
    local observed = snapshot.battleground
    if not observed then return end
    local action = battlegroundActions[observed.status]
    return {
        key = "pvp:" .. (observed.id or observed.status), goal = "pvp", content = "pvp",
        title = observed.name or "Battlegrounds", destination = observed.name,
        label = action[1], reason = action[2], priority = action[3],
        evidence = "Current battleground or queue state", fallback = observed.status ~= "active",
        matchInvite = observed.status == "confirm", sessionWork = observed.status == "available" and "match" or nil,
    }
end

local function clockText(seconds)
    local minutes = math.floor(seconds / 60)
    if minutes == 0 then return seconds .. " sec" end
    if seconds % 60 == 0 then return minutes .. " min" end
    return minutes .. " min " .. (seconds % 60) .. " sec"
end

local function levelingLevel(snapshot)
    local level = Evidence.value(snapshot, "level")
    if Evidence.integer(level) and level > 0 and level < app.Pack.levelCap then return level end
end

local function offersSoloXP(step)
    return step.soloQuest and not (step.conflict or step.costs or step.fallback)
        and Evidence.integer(step.experience) and step.experience > 0
end

local function levelingNote(level, step, action)
    return "You are level " .. level .. " of " .. app.Pack.levelCap .. ". The game lists "
        .. step.experience .. " XP for this quest. " .. action
end

function Planner.plan(state, snapshot, candidates, previous, pendingFinish, home)
    local plan = { revision = snapshot.revision, reservations = {}, queue = {} }
    local remaining, unknownTime
    if state then remaining, unknownTime = app.State.sessionRemaining(state, snapshot.serverTime) end
    if unknownTime then
        plan.sessionNote = "Your remaining play time is unavailable."
    elseif remaining then
        plan.sessionNote = remaining == 0 and "Your play window has ended."
            or (clockText(remaining) .. " remaining in your play window.")
    end
    plan.status = blocked(state, snapshot)
    if plan.status then return plan end
    if app.Finish.completed(state) then
        plan.status = status("Session complete", "You reached your chosen finish. Choose a new goal or use /whatnow finish auto to resume.")
        return plan
    end
    if remaining and remaining > 0 and Evidence.finite(snapshot.observedAt) then
        plan.sessionRecheckAt = snapshot.observedAt + remaining
    end
    local eligible, nearby, deadlines, experience = {}, {}, {}, {}
    local handInLimits, measured = {}, {}
    local preference = state.prefs.goal
    local itemGoal, itemProfile = app.Gear.lootGoal(state)
    local lootTarget = itemProfile and itemProfile.accessItem and itemGoal.key
    local canReviewUpgrade = not preference and not (pendingFinish or (state.flight and state.flight.pending))
    local timedAuto = remaining and remaining > 0 and canReviewUpgrade and not (state.finish or state.pinned)
    local limited = state.prefs.sessionSeconds ~= nil
    local position = Evidence.value(snapshot, "position")
    local level = canReviewUpgrade and levelingLevel(snapshot)
    local waitingHandIn = app.Finish.waitingHandIn(state, pendingFinish)
    local companion = resumeAtQuestStop(previous, state, snapshot, candidates)
    local function tier(step)
        if step.finish then return 0 end
        if step.key == state.pinned then return 1 end
        if pendingFinish and step.flightIntent == pendingFinish then return 2 end
        if step.matchInvite then return 3 end
        if deadlines[step] then return 3 end
        if step.key == companion then return 4 end
        if limited and nearby[step] then return 5 end
        if step.repair then return 6 end
        if measured[step] then return 7 end
        if preference or (canReviewUpgrade and step.fillsEmptySlot) then return 8 end
        if experience[step] then return 9 end
        if handInLimits[step] then return 12 end
        if step.key == state.current and not step.fallback then return 10 end
        return 11
    end
    local function ahead(col, other)
        local first, second = tier(col), tier(other)
        if first ~= second then return first < second end
        local expiry, otherExpiry = deadlines[col], deadlines[other]
        if expiry and otherExpiry and expiry ~= otherExpiry then return expiry < otherExpiry end
        if experience[col] and experience[other] then
            local ready, otherReady = col.phase == "turnIn", other.phase == "turnIn"
            if ready ~= otherReady then return ready end
            if col.experience ~= other.experience then return col.experience > other.experience end
        end
        if col.priority ~= other.priority then return col.priority > other.priority end
        return col.key < other.key
    end
    local deferred
    for _, step in ipairs(candidates) do
        local saved = state.progress[step.key]
        local finishing = step.finish or (pendingFinish and step.flightIntent == pendingFinish)
        local matchesTarget = not lootTarget or step.lootTarget == lootTarget
        if (finishing or (matchesTarget and servesGoal(step, preference))) and Planner.servesContent(step, state.prefs.content)
            and step.key ~= waitingHandIn and not state.later[step.key]
            and not (saved and (saved.client or (saved.manual and not step.conflict)))
            and Evidence.check(step.requires, snapshot) == true then
            if limited and step.sessionWork then
                if not deferred or ahead(step, deferred) then deferred = step end
            elseif remaining ~= 0 or step.finish then
                eligible[#eligible + 1] = step
                if level and offersSoloXP(step) then
                    local yards = app.Routes.distance(position, step.point)
                    local viaRoad = step.road and app.Routes.distance(position, step.road.point)
                    if (not limited and (yards or viaRoad))
                        or (step.phase == "turnIn" and yards and yards <= app.Routes.arrivalRange) then
                        experience[step] = true
                    end
                end
                if not pendingFinish and (limited or step.resetIn) and step.phase == "turnIn"
                    and not (step.conflict or step.costs or step.fallback) then
                    local yards = app.Routes.distance(position, step.point)
                    if yards and yards <= app.Routes.arrivalRange then
                        nearby[step] = true
                    elseif timedAuto and step.resetIn and step.point and position and step.point.map ~= position.map then
                        local limit = math.min(remaining, step.resetIn) - 1
                        handInLimits[step] = limit
                        measured[step] = app.Routes.measuredHandIn(state, snapshot, step, position, home, limit)
                    end
                    if (nearby[step] or measured[step]) and step.resetIn
                        and (not limited or (remaining and step.resetIn <= remaining)) then
                        deadlines[step] = step.resetIn
                    end
                end
            end
        end
    end
    table.sort(eligible, ahead)
    local used = {}
    local nextIndex
    local protectedCash = (state.prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    for index, step in ipairs(eligible) do
        local current = plan.queue[1]
        local sameUnlock = preference ~= "unlocks" or not current or not current.attunement
            or step.attunement == current.attunement
        if sameUnlock and not used[step.key] and reserve(snapshot, plan.reservations, step.costs, protectedCash) then
            plan.queue[#plan.queue + 1] = step
            used[step.key] = true
            if step.finish or (pendingFinish and step.flightIntent == pendingFinish) or (not current and measured[step]) then break end
            if #plan.queue == 2 then
                nextIndex = index
                break
            end
        end
    end
    plan.current, plan.next = plan.queue[1], plan.queue[2]
    if nextIndex and plan.current.shareable and not plan.next.costs and plan.next.goal == plan.current.goal then
        local nextTier, nextPriority, nextDeadline = tier(plan.next), plan.next.priority, deadlines[plan.next]
        for index = nextIndex, #eligible do
            local step = eligible[index]
            if tier(step) ~= nextTier or step.priority ~= nextPriority or deadlines[step] ~= nextDeadline then break end
            if sharesQuestStop(plan.current, step) then
                plan.next, plan.queue[2], plan.sharedQuestStop = step, step, true
                break
            end
        end
    end
    local current = plan.current
    if current then
        local reset = deadlines[current]
        plan.handInTravelLimit = handInLimits[current]
        if measured[current] then
            plan.priorityNote = "This " .. current.resetKind .. " hand-in is ready. Your measured travel to a nearby "
                .. "landing fits before the reset and the end of your play window. The reset is in "
                .. clockText(current.resetIn) .. ". Allow time to turn it in."
        elseif plan.handInTravelLimit then
            plan.priorityNote = "The " .. current.resetKind .. " window resets in " .. clockText(current.resetIn)
                .. ". Travel within the remaining time is unconfirmed."
        elseif reset then
            plan.priorityNote = "This hand-in is ready nearby. The current " .. current.resetKind .. " window resets in "
                .. clockText(reset) .. "."
        elseif limited and nearby[current] then
            plan.priorityNote = "This hand-in is ready nearby. You can turn it in before committing to longer work."
        elseif experience[current] then
            local action = current.phase == "turnIn" and "This quest is ready to turn in."
                or "This solo quest has a mapped next destination."
            plan.priorityNote = levelingNote(level, current, action)
            current.travelLabel = current.phase == "turnIn" and "Turn in quest" or "Earn quest XP"
        elseif level and current.questCheck and current.phase == "objectives" and not current.point
            and current.key ~= state.pinned then
            current.label = "Route unavailable"
            if current.key == state.current and not current.fallback then
                plan.priorityNote = "Auto kept the quest you were following while its route is unconfirmed."
            end
        end
    else
        if remaining == 0 then
            plan.status = status("Session time elapsed", "Start another play window in Settings or choose Auto for open-ended planning.")
        elseif deferred then
            local work = deferred.sessionWork
            plan.status = status("Check " .. work .. " time", "Time for " .. deferred.title
                .. " is unconfirmed. Allow for preparation, the activity and any travel or return before starting.")
            plan.status.lootPath = deferred.lootPath
        elseif preference == "gear" then
            plan.status = status("Check equipment", "Review the items you carry and the equipment you wear.")
        elseif preference then
            local reason = state.prefs.content == "pvp"
                and "No covered PvP step advances this goal. Choose Auto to review eligible battlegrounds and PvP quests."
                or "No covered task with current evidence advances your selected goal."
            plan.status = status("No suitable task", reason)
        elseif state.prefs.content == "pvp" then
            plan.status = status("Check PvP options", "Open the PvP pane to review your character's current eligibility.")
        elseif state.prefs.content == "pve" then
            plan.status = status("No verified task", "WhatNow has no verified PvE step for your current progress.")
        else
            plan.status = status("Check quest log", "No covered step with current evidence. You can review your quest log.")
        end
    end
    return plan
end

function Planner.commit(state, plan, currentRevision)
    if not state or plan.revision ~= currentRevision then return false end
    if plan.current and not plan.current.repair then state.current = plan.current.key end
    return true
end

function Planner.localQuest(state, snapshot, candidates, waiting)
    local current, prefs = waiting.current, state.prefs
    if not (current.soloQuest or current.questCheck) or current.costs or prefs.goal or state.pinned
        or state.finish or waiting.hearthRecheckAt or (state.flight and state.flight.pending)
        or Evidence.value(snapshot, "groupSize") ~= 0 then return end
    local position = Evidence.value(snapshot, "position")
    if not position or (not current.questCheck and (not current.point or position.map == current.point.map)) then return end
    local limited = prefs.sessionSeconds ~= nil
    local level
    if limited then
        local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
        level = levelingLevel(snapshot)
        if not (remaining and remaining > 0 and level) then return end
    end
    local nearby, offers = {}, {}
    for _, step in ipairs(candidates) do
        if step.key ~= current.key then
            if step.soloQuest and not step.questCheck and not step.costs then
                local yards = app.Routes.distance(position, step.point)
                if yards and (not limited or (yards <= app.Routes.arrivalRange and offersSoloXP(step))) then
                    nearby[#nearby + 1] = step
                end
            elseif not limited and step.ordinaryPickup and (not step.point or app.Routes.distance(position, step.point)) then
                offers[#offers + 1] = step
            end
        end
    end
    local plan = #nearby > 0 and Planner.plan(state, snapshot, nearby)
    if not (plan and plan.current) and #offers > 0 then plan = Planner.plan(state, snapshot, offers) end
    local step = plan and plan.current
    if not step then return end
    local reason = current.questCheck and (current.title .. " needs a check.\n" .. current.reason)
        or ("the route to " .. current.title .. " is unconfirmed.")
    local alternative = "This quest is available here while "
    if step.ordinaryPickup then
        alternative = "Auto can check this local quest while "
        step.travelLabel = "Find quest giver"
    end
    if limited then
        plan.priorityNote = levelingNote(level, step, "You are near its mapped objective. Time to finish is unknown.")
    end
    step.reason = step.reason .. "\n\n" .. alternative .. reason
    app.Routes.localGuidance(step, position)
    return plan
end
