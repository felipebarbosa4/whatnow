local _, app = ...
local State = {}
app.State = State

function State.open(saved)
    if saved == nil then
        return {
            schema = 1, edition = app.Pack.edition, prefs = {}, progress = {},
            accepted = {}, later = {}, serial = 0,
        }, true
    end
    if type(saved) ~= "table" or saved.schema ~= 1 or saved.edition ~= app.Pack.edition
        or type(saved.prefs) ~= "table" or type(saved.progress) ~= "table"
        or type(saved.accepted) ~= "table" or type(saved.later) ~= "table"
        or not app.Evidence.integer(saved.serial) then
        return nil, false
    end
    for id, occurrence in pairs(saved.accepted) do
        if not app.Evidence.integer(id) or type(occurrence) ~= "table" or type(occurrence.key) ~= "string" then
            return nil, false
        end
    end
    for key, record in pairs(saved.progress) do
        if type(key) ~= "string" or type(record) ~= "table" then return nil, false end
    end
    return saved, true
end

function State.accept(state, questID)
    local previous = state.accepted[questID]
    if not previous or previous.rewarded or previous.removed then
        state.serial = state.serial + 1
        local occurrence = { key = "quest:" .. questID .. ":" .. state.serial }
        state.accepted[questID] = occurrence
        return occurrence
    end
    return previous
end

function State.syncQuest(state, questID, weeklyWindow)
    local entry = state.accepted[questID] or State.accept(state, questID)
    if weeklyWindow and entry.weeklyWindow and weeklyWindow > entry.weeklyWindow then
        entry.removed = true
        entry = State.accept(state, questID)
    end
    if weeklyWindow and not entry.weeklyWindow then entry.weeklyWindow = weeklyWindow end
    return entry
end

function State.removeQuest(state, questID)
    local occurrence = state.accepted[questID]
    if occurrence then occurrence.removed = true end
end

function State.record(state, key, origin)
    local history = state.progress[key] or {}
    state.progress[key] = history
    history[origin] = true
end

function State.rewardQuest(state, questID, money)
    local occurrence = state.accepted[questID]
    if occurrence and not occurrence.rewarded then
        occurrence.rewarded = true
        State.record(state, occurrence.key, "client")
        if app.Evidence.integer(money) then state.progress[occurrence.key].cashAward = money end
        return true
    end
    return false
end

function State.undo(state)
    local key = state.lastManual
    local entry = key and state.progress[key]
    if entry then
        entry.manual = nil
        entry.manualPhase = nil
        if not entry.client then state.progress[key] = nil end
    end
    state.lastManual = nil
end
