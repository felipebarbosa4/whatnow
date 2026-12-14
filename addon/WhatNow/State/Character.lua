local _, app = ...
local State = {}
app.State = State
local E = app.Evidence
local DOMAINS_SCHEMA = 1
local loginHold
local pendingQuestRemovals = {}

function State.beginSession(state)
    loginHold = state and state.prefs.resume == false and state or nil
end

function State.isPaused(state)
    return state ~= nil and (state.prefs.paused or loginHold == state)
end

function State.setResume(state, enabled)
    state.prefs.resume = enabled
    if enabled and loginHold == state then loginHold = nil end
end

function State.togglePause(state)
    state.prefs.paused = not State.isPaused(state)
    if loginHold == state then loginHold = nil end
end

local function serverClock(value)
    return E.integer(value) and value > 0
end

local function sessionWindow(state)
    local window = state.playWindow
    if type(window) == "table" and window.seconds == state.prefs.sessionSeconds then return window end
end

function State.setSessionTime(state, seconds, now)
    state.prefs.sessionSeconds = seconds
    local start = serverClock(now) and now or nil
    state.playWindow = seconds and { seconds = seconds, start = start, latest = start } or nil
end

function State.observeSessionTime(state, now, legacyStart)
    local seconds = state.prefs.sessionSeconds
    if not seconds or not serverClock(now) then return end
    local window = sessionWindow(state)
    if window and window.resume then return end
    if not window then
        local start = serverClock(legacyStart) and legacyStart <= now and legacyStart or now
        state.playWindow = { seconds = seconds, start = start, latest = now }
    elseif not serverClock(window.start) then
        window.start, window.latest = now, now
    elseif not serverClock(window.latest) or now > window.latest then
        window.latest = now
    end
end

function State.sessionRemaining(state, now)
    local window = sessionWindow(state)
    if not state.prefs.sessionSeconds then return end
    if window and window.resume then return nil, true end
    if not window or not serverClock(window.start) or not serverClock(window.latest)
        or window.latest < window.start then return nil, true end
    local deadline = window.start + window.seconds
    if window.latest >= deadline then return 0, nil, deadline end
    if not serverClock(now) or now < window.latest then return nil, true end
    return math.max(0, deadline - now), nil, deadline
end

function State.recordSessionExit(state, now)
    local window = sessionWindow(state)
    if not window or window.resume then return end
    local remaining = State.sessionRemaining(state, now)
    window.stoppedAt = remaining and remaining > 0 and now or nil
end

function State.prepareSessionEntry(state, initialLogin)
    local window = sessionWindow(state)
    if not window or State.sessionToResume(state) then return end
    window.resume = nil
    local stoppedAt = window.stoppedAt
    window.stoppedAt = nil
    if initialLogin and serverClock(stoppedAt) then
        local remaining = State.sessionRemaining(state, stoppedAt)
        if remaining and remaining > 0 then window.resume = stoppedAt end
    end
end

function State.sessionToResume(state)
    local window = sessionWindow(state)
    if not window or not serverClock(window.resume) or not serverClock(window.start)
        or not serverClock(window.latest) or window.latest < window.start or window.resume < window.latest then return end
    local remaining = window.start + window.seconds - window.resume
    if E.integer(remaining) and remaining > 0 then return remaining end
end

function State.resumeSession(state, now)
    local remaining = State.sessionToResume(state)
    if not remaining or not serverClock(now) or now < state.playWindow.resume then return false end
    local window = state.playWindow
    window.start, window.latest, window.resume = now - (window.seconds - remaining), now, nil
    return true
end

local function count(value)
    return value == nil or E.integer(value)
end

local function optionalBoolean(value)
    return value == nil or type(value) == "boolean"
end

local function preferences(prefs)
    if not count(prefs.flightBudget) or not count(prefs.cashReserve) or not count(prefs.gearBudget)
        or not count(prefs.trainingBudget) or not count(prefs.materialBudget)
        or not count(prefs.sessionSeconds) or not count(prefs.compareItem) or not count(prefs.setItem)
        or not count(prefs.tierItem) or not count(prefs.tierQuest)
        or not count(prefs.flightPercent) or (prefs.flightPercent and prefs.flightPercent > 100) then return false end
    if prefs.professionFocus ~= nil and type(prefs.professionFocus) ~= "string" then return false end
    if prefs.setUpgrade ~= nil and type(prefs.setUpgrade) ~= "boolean" then return false end
    if prefs.tierRewardPending ~= nil and type(prefs.tierRewardPending) ~= "boolean" then return false end
    local ref = prefs.compareRef
    if ref ~= nil and (not prefs.compareItem or type(ref) ~= "string" or #ref > 512) then return false end
    local reserve = prefs.materialReserve
    if reserve ~= nil then
        if type(reserve) ~= "table" then return false end
        for item, quantity in pairs(reserve) do
            if not E.integer(item) or not E.integer(quantity) then return false end
        end
    end
    return true
end

local function travel(ledger)
    if ledger == nil then return true end
    if type(ledger) ~= "table" or type(ledger.intent) ~= "string" or not E.integer(ledger.spent)
        or not E.integer(ledger.totalSpent) or not count(ledger.allowance) or not count(ledger.automaticAllowance) then return false end
    if not optionalBoolean(ledger.completed) then return false end
    local trip = ledger.pending
    return trip == nil or (type(trip) == "table" and E.integer(trip.fare) and E.integer(trip.cashBefore)
        and type(trip.point) == "table" and E.point(trip.point.map, trip.point.x, trip.point.y) ~= nil
        and optionalBoolean(trip.paid) and optionalBoolean(trip.departed) and optionalBoolean(trip.arrived))
end

local function domains(saved)
    if saved.domainsSchema ~= nil and saved.domainsSchema ~= DOMAINS_SCHEMA then return false end
    local craft = saved.craft
    if craft ~= nil and (type(craft) ~= "table" or not E.integer(craft.id)
        or not count(craft.output) or craft.output == 0
        or (craft.profession ~= nil and (not E.integer(craft.profession) or craft.profession == 0))
        or not E.integer(craft.target) or type(craft.key) ~= "string") then return false end
    if saved.samples ~= nil then
        if type(saved.samples) ~= "table" or #saved.samples > 6 then return false end
        for _, sample in ipairs(saved.samples) do
            if type(sample) ~= "table" or not E.integer(sample.map) or not E.finite(sample.seconds)
                or not E.finite(sample.purseDelta) or not E.finite(sample.linenDelta)
                or not count(sample.unsoldVendorValue) or not count(sample.build)
                or (sample.site ~= nil and type(sample.site) ~= "string") then return false end
        end
    end
    return true
end

local function copy(record)
    local result = {}
    for key, value in pairs(record) do result[key] = value end
    return result
end

function State.releasePin(state, key)
    if key and state.pinned == key then
        state.pinned, state.undermineTarget, state.pinnedFarm = nil, nil, nil
        return true
    end
end

local function releaseRetiredQuestPin(state)
    local pin = state.pinned
    if type(pin) ~= "string" then return end
    local id, serial = pin:match("^quest:(%d+):(%d+)$")
    if not id then return end
    local receipt, occurrence = state.progress[pin], state.accepted[tonumber(id)]
    local newerSerial = occurrence and tonumber(occurrence.key:match("^quest:" .. id .. ":(%d+)$"))
    if (receipt and receipt.client == true)
        or (occurrence and occurrence.key == pin and (occurrence.rewarded == true or occurrence.removed == true))
        or (E.integer(newerSerial) and newerSerial > tonumber(serial)) then
        State.releasePin(state, pin)
    end
end

function State.open(saved)
    if saved == nil then
        return {
            schema = 1, edition = app.Pack.edition, prefs = {}, progress = {},
            accepted = {}, later = {}, serial = 0, domainsSchema = DOMAINS_SCHEMA, packRevision = app.Pack.revision,
        }, true
    end
    if type(saved) ~= "table" or saved.schema ~= 1 or saved.edition ~= app.Pack.edition
        or type(saved.prefs) ~= "table" or type(saved.progress) ~= "table"
        or type(saved.accepted) ~= "table" or type(saved.later) ~= "table"
        or not E.integer(saved.serial) or not preferences(saved.prefs) or not travel(saved.flight)
        or not domains(saved) then
        return nil, false
    end
    for id, occurrence in pairs(saved.accepted) do
        if not E.integer(id) or type(occurrence) ~= "table" or type(occurrence.key) ~= "string"
            or not count(occurrence.weeklyWindow) or not optionalBoolean(occurrence.rewarded)
            or not optionalBoolean(occurrence.removed) then
            return nil, false
        end
    end
    for key, record in pairs(saved.progress) do
        if type(key) ~= "string" or type(record) ~= "table" or not optionalBoolean(record.client)
            or not optionalBoolean(record.manual) or not optionalBoolean(record.questFlag) then
            return nil, false
        end
    end
    -- Older candidates understand the character envelope and preserve newer, additive fields.
    local migrated = copy(saved)
    migrated.domainsSchema = DOMAINS_SCHEMA
    migrated.packRevision = app.Pack.revision
    if saved.flight then
        migrated.flight = copy(saved.flight)
        migrated.flight.reservation = nil
    end
    releaseRetiredQuestPin(migrated)
    return migrated, true
end

function State.newQuestOccurrence(state, questID, weeklyWindow)
    local previous = state.accepted[questID]
    State.releasePin(state, previous and previous.key)
    pendingQuestRemovals[questID] = nil
    state.serial = state.serial + 1
    local occurrence = { key = "quest:" .. questID .. ":" .. state.serial, weeklyWindow = weeklyWindow }
    state.accepted[questID] = occurrence
    return occurrence
end

function State.accept(state, questID, weeklyWindow)
    local previous = state.accepted[questID]
    local previousWindow = previous and previous.weeklyWindow
    if weeklyWindow and previousWindow and (weeklyWindow < previousWindow
        or (weeklyWindow == previousWindow and previous.rewarded)) then return previous end
    local newWeek = weeklyWindow and previousWindow and weeklyWindow > previousWindow
    if not previous or newWeek or previous.rewarded or previous.removed then
        return State.newQuestOccurrence(state, questID, weeklyWindow)
    end
    if weeklyWindow and not previousWindow then previous.weeklyWindow = weeklyWindow end
    return previous
end

function State.canRecoverReacceptedQuest(state, questID)
    local entry = state.accepted[questID]
    if not (entry and entry.removed and not entry.rewarded and pendingQuestRemovals[questID] ~= entry.key) then return false end
    local history = state.progress[entry.key]
    return not (history and history.client)
end

function State.syncQuest(state, questID, weeklyWindow, ordinary)
    local entry = state.accepted[questID]
    local newWeek = entry and weeklyWindow and entry.weeklyWindow and weeklyWindow > entry.weeklyWindow
        and pendingQuestRemovals[questID] ~= entry.key
    local reaccepted = entry and (weeklyWindow or (ordinary and not entry.weeklyWindow and not entry.calendar))
        and State.canRecoverReacceptedQuest(state, questID)
    if not entry or newWeek or reaccepted then
        return State.accept(state, questID, weeklyWindow)
    end
    if weeklyWindow and not entry.weeklyWindow and not entry.rewarded and not entry.removed then
        entry.weeklyWindow = weeklyWindow
    end
    return entry
end

function State.removeQuest(state, questID, active)
    local occurrence = state.accepted[questID]
    if occurrence then
        if not occurrence.removed or active == false then
            pendingQuestRemovals[questID] = active ~= false and occurrence.key or nil
        end
        occurrence.removed = true
        State.releasePin(state, occurrence.key)
    end
end

function State.recheckQuestRemovals(state, activeQuest)
    for questID, key in pairs(pendingQuestRemovals) do
        local occurrence = state.accepted[questID]
        if not occurrence or occurrence.key ~= key or occurrence.rewarded or activeQuest(questID) == false then
            pendingQuestRemovals[questID] = nil
        end
    end
end

function State.record(state, key, origin, entry)
    local history = state.progress[key] or {}
    local field = origin .. "Journal"
    if entry and (not history[origin] or not history[field]) then history[field] = entry end
    state.progress[key] = history
    history[origin] = true
end

function State.rewardQuest(state, questID, money, weeklyWindow)
    local occurrence = state.accepted[questID]
    if not occurrence or occurrence.weeklyWindow ~= weeklyWindow then return false end
    local receipt = state.progress[occurrence.key]
    if occurrence.rewarded and not (receipt and receipt.questFlag == true) then return false end
    occurrence.rewarded = true
    State.record(state, occurrence.key, "client")
    receipt = state.progress[occurrence.key]
    -- A later turn-in event can supply cash for an already confirmed one-time quest.
    receipt.questFlag = nil
    if E.integer(money) then receipt.cashAward = money end
    State.releasePin(state, occurrence.key)
    return true
end

function State.undo(state)
    local key = state.lastManual
    local entry = key and state.progress[key]
    if entry then
        entry.manual = nil
        entry.manualPhase = nil
        entry.manualJournal = nil
        if not entry.client then state.progress[key] = nil end
    end
    state.lastManual = nil
end
