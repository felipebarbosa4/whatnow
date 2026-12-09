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
    elseif state.prefs.paused then
        return status("Paused", "Resume when you want guidance again.")
    elseif state.prefs.owner == "other" or Evidence.value(snapshot, "otherOwner") == true then
        return status("Other guide active", "Navigation is reserved for another guide or the current game waypoint.")
    elseif Evidence.value(snapshot, "unsafe") ~= false then
        return status("Waiting", "Guidance will refresh when the character is ready.")
    end
end

local function reserve(snapshot, ledger, costs)
    for resource, amount in pairs(costs or {}) do
        local available = Evidence.value(snapshot, resource)
        if not Evidence.integer(amount) or not Evidence.integer(available)
            or amount + (ledger[resource] or 0) > available then
            return false
        end
    end
    for resource, amount in pairs(costs or {}) do
        ledger[resource] = (ledger[resource] or 0) + amount
    end
    return true
end

function Planner.plan(state, snapshot, candidates)
    local plan = { revision = snapshot.revision, reservations = {}, queue = {} }
    plan.status = blocked(state, snapshot)
    if plan.status then return plan end
    local eligible = {}
    local preference = state.prefs.goal
    local function tier(step)
        if step.key == state.pinned then return 0 end
        if preference and preference == step.goal then return 1 end
        if step.key == state.current and not step.fallback then return 2 end
        return 3
    end
    for _, step in ipairs(candidates) do
        local saved = state.progress[step.key]
        if not state.later[step.key] and not (saved and (saved.client or (saved.manual and not step.conflict)))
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
    for _, step in ipairs(eligible) do
        if not used[step.key] and reserve(snapshot, plan.reservations, step.costs) then
            plan.queue[#plan.queue + 1] = step
            used[step.key] = true
            if #plan.queue == 2 then break end
        end
    end
    plan.current, plan.next = plan.queue[1], plan.queue[2]
    if not plan.current then
        plan.status = status("Check quest log", "No covered step with current evidence. You can review your quest log.")
    end
    return plan
end

function Planner.commit(state, plan, currentRevision)
    if not state or plan.revision ~= currentRevision then return false end
    if plan.current then state.current = plan.current.key end
    return true
end
