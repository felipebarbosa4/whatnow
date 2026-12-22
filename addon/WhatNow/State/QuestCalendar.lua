local _, app = ...
local Calendar = {}
app.QuestCalendar = Calendar
local E = app.Evidence
Calendar.dailyClockMargin = 2

local function known(period)
    return type(period) == "table" and E.integer(period.build) and E.integer(period.mode)
        and E.integer(period.boundary) and period.boundary > 0
        and E.integer(period.observedAt) and period.observedAt > 0
        and ((period.kind == "weekly" and period.boundary <= period.observedAt)
            or (period.kind == "daily" and period.boundary - period.observedAt > Calendar.dailyClockMargin))
end

local function changedScope(previous, current)
    return previous.kind ~= current.kind
        or (E.integer(previous.build) and E.integer(current.build) and previous.build ~= current.build)
        or (E.integer(previous.mode) and E.integer(current.mode) and previous.mode ~= current.mode)
end

-- Only visible log entries can bridge these reviewed Forever patches.
-- Receipts, journal filters and duration samples still require the exact build.
local calendarBuilds = { [71346] = true, [71427] = true, [71542] = true, [71619] = true }
local function reviewedPatch(previous, current)
    return previous.kind == current.kind and previous.mode == current.mode
        and previous.build ~= current.build and calendarBuilds[previous.build] and calendarBuilds[current.build]
end

local function order(previous, current, patch)
    if not known(previous) or not known(current) or (not patch and changedScope(previous, current))
        or current.observedAt < previous.observedAt then return end
    local delta = current.boundary - previous.boundary
    if current.kind == "weekly" then
        if patch and delta > 0 and current.boundary <= previous.observedAt then return end
        if delta >= 0 then return delta == 0 and 0 or 1 end
        return
    end

    -- Both daily clock reads have whole-second resolution.
    local margin = Calendar.dailyClockMargin
    local past = current.observedAt - previous.boundary
    if math.abs(delta) <= margin and past < -margin then return 0 end
    if delta > margin and past > margin then return 1 end
end

local function attach(occurrence, period)
    occurrence.calendar = { kind = period.kind, boundary = period.boundary,
        observedAt = period.observedAt, build = period.build, mode = period.mode }
    if period.kind == "weekly" then occurrence.weeklyWindow = period.boundary end
    return occurrence
end

function Calendar.observe(state, id, period, accepted)
    local previous = state.accepted[id]
    local confirmed = known(period)
    if not previous then return attach(app.State.newQuestOccurrence(state, id), period) end
    local older = previous.calendar
    local reaccepted = confirmed and app.State.canRecoverReacceptedQuest(state, id)
    if older == nil then
        if not previous.weeklyWindow and not previous.rewarded and not previous.removed then
            return attach(previous, period)
        end
        if (accepted and confirmed) or reaccepted then return attach(app.State.newQuestOccurrence(state, id), period) end
        return previous
    end
    if type(older) ~= "table" then return previous end

    local patch = confirmed and reviewedPatch(older, period)
    local relation = order(older, period, patch)
    if patch and relation == 0 and not previous.removed and not previous.rewarded then
        return attach(previous, period)
    end
    local newPeriod = relation == 1 and (not previous.removed or previous.rewarded or accepted or reaccepted)
    if newPeriod or (relation == 0 and reaccepted) or (accepted and confirmed and not patch and changedScope(older, period))
        or (accepted and previous.removed and not previous.rewarded and (relation == 0 or not confirmed)) then
        return attach(app.State.newQuestOccurrence(state, id), period)
    end
    if confirmed and not known(older) and not changedScope(older, period)
        and not previous.rewarded and not previous.removed then
        return attach(previous, period)
    end
    return previous
end

function Calendar.matches(occurrence, period)
    return occurrence and order(occurrence.calendar, period) == 0
end

function Calendar.reward(state, id, money, period)
    local occurrence = state.accepted[id]
    if Calendar.matches(occurrence, period) then
        return app.State.rewardQuest(state, id, money, occurrence.weeklyWindow)
    end
    return false
end
