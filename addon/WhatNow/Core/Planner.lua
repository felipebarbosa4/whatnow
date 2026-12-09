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

function Planner.plan(state, snapshot, candidates, previous, pendingFinish)
    local plan = { revision = snapshot.revision, reservations = {}, queue = {} }
    plan.status = blocked(state, snapshot)
    if plan.status then return plan end
    if app.Finish.completed(state) then
        plan.status = status("Session complete", "You reached your chosen finish. Choose a new goal or use /whatnow finish auto to resume.")
        return plan
    end
    local eligible = {}
    local preference = state.prefs.goal
    local waitingHandIn = app.Finish.waitingHandIn(state, pendingFinish)
    local companion = resumeAtQuestStop(previous, state, snapshot, candidates)
    local function tier(step)
        if step.finish then return 0 end
        if step.key == state.pinned then return 1 end
        if pendingFinish and step.flightIntent == pendingFinish then return 2 end
        if step.key == companion and servesGoal(step, preference) then return 3 end
        if preference and servesGoal(step, preference) then return 4 end
        if step.key == state.current and not step.fallback then return 5 end
        return 6
    end
    for _, step in ipairs(candidates) do
        local saved = state.progress[step.key]
        local finishing = step.finish or (pendingFinish and step.flightIntent == pendingFinish)
        if (finishing or servesGoal(step, preference)) and step.key ~= waitingHandIn and not state.later[step.key]
            and not (saved and (saved.client or (saved.manual and not step.conflict)))
            and Evidence.check(step.requires, snapshot) == true then
            eligible[#eligible + 1] = step
        end
    end
    table.sort(eligible, function(col, other)
        local first, second = tier(col), tier(other)
        if first ~= second then return first < second end
        if col.priority ~= other.priority then return col.priority > other.priority end
        return col.key < other.key
    end)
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
            if step.finish or (pendingFinish and step.flightIntent == pendingFinish) then break end
            if #plan.queue == 2 then
                nextIndex = index
                break
            end
        end
    end
    plan.current, plan.next = plan.queue[1], plan.queue[2]
    if nextIndex and plan.current.shareable and not plan.next.costs and plan.next.goal == plan.current.goal then
        local nextTier, nextPriority = tier(plan.next), plan.next.priority
        for index = nextIndex, #eligible do
            local step = eligible[index]
            if tier(step) ~= nextTier or step.priority ~= nextPriority then break end
            if sharesQuestStop(plan.current, step) then
                plan.next, plan.queue[2], plan.sharedQuestStop = step, step, true
                break
            end
        end
    end
    if not plan.current then
        if preference == "gear" then
            plan.status = status("Check equipment", "Review the items you carry and the equipment you wear.")
        elseif preference then
            plan.status = status("No suitable task", "No covered task with current evidence advances your selected goal.")
        else
            plan.status = status("Check quest log", "No covered step with current evidence. You can review your quest log.")
        end
    end
    return plan
end

function Planner.commit(state, plan, currentRevision)
    if not state or plan.revision ~= currentRevision then return false end
    if plan.current then state.current = plan.current.key end
    return true
end

function Planner.localQuest(state, snapshot, candidates, waiting)
    local current, prefs = waiting.current, state.prefs
    if not (current.soloQuest or current.questCheck) or current.costs or prefs.goal or prefs.sessionSeconds or state.pinned
        or state.finish or waiting.hearthRecheckAt or (state.flight and state.flight.pending)
        or Evidence.value(snapshot, "groupSize") ~= 0 then return end
    local position = Evidence.value(snapshot, "position")
    if not position or (not current.questCheck and (not current.point or position.map == current.point.map)) then return end
    local nearby = {}
    for _, step in ipairs(candidates) do
        if step.key ~= current.key and step.soloQuest and not step.questCheck and not step.costs
            and app.Routes.distance(position, step.point) then
            nearby[#nearby + 1] = step
        end
    end
    if #nearby == 0 then return end
    local plan = Planner.plan(state, snapshot, nearby)
    local step = plan.current
    if not step then return end
    local reason = current.questCheck and (current.title .. " needs a check.\n" .. current.reason)
        or ("the route to " .. current.title .. " is unconfirmed.")
    step.reason = step.reason .. "\n\nThis quest is available here while " .. reason
    app.Routes.localGuidance(step, position)
    return plan
end
