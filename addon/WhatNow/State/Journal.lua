local _, app = ...
local Journal = {}
app.Journal = Journal
local F, E = app.Forever, app.Evidence

-- Session-only evidence for the most recent hand-in report. The ring
-- holds occurrence keys and first sightings of fixed categories only.
local stages, ring, cursor = {}, {}, 0
local function track(occurrence)
    if not occurrence or occurrence.removed or occurrence.rewarded then return end
    local key = occurrence.key
    if not stages[key] then
        cursor = cursor % 64 + 1
        if ring[cursor] then stages[ring[cursor]] = nil end
        ring[cursor], stages[key] = key, {}
    end
    return stages[key]
end

function Journal.accepted(occurrence)
    local seen = track(occurrence)
    if seen and not seen.accepted then
        seen.accepted, seen[#seen + 1] = true, "accepted"
    end
end

-- A single refresh cannot establish an order between its observations.
local function add(seen, group, label)
    if seen[label] then return group end
    seen[label] = true
    return group and (group .. " + " .. label) or label
end

function Journal.observeQuests(state, snapshot, current)
    local active = current and current.quest and state.accepted[current.quest]
    if active and active.key == current.key then track(active) end
    if not next(stages) then return end
    local position = E.value(snapshot, "position")
    for _, quest in ipairs(snapshot.quests) do
        local occurrence = state.accepted[quest.id]
        local seen = occurrence and stages[occurrence.key]
        if seen and not (occurrence.removed or occurrence.rewarded) then
            local group
            local objective = quest.ready == false and quest.complete == false
            if objective and current and current.key == occurrence.key and current.phase == "objectives" then
                group = add(seen, group, "objective cue")
            end
            if quest.complete == true then group = add(seen, group, "complete flag") end
            if quest.ready == true then group = add(seen, group, "ready") end
            local location = quest.location
            local near = objective and "near objective" or quest.ready == true and "near hand-in"
            if near and not seen[near] and position and location and (location.questWaypoint or location.mapPin) then
                local distance = app.Routes.distance(position, location.point)
                if distance and distance <= app.Routes.arrivalRange then group = add(seen, group, near) end
            end
            if group then seen[#seen + 1] = group end
        end
    end
end

function Journal.rewardStages(key)
    local seen = stages[key]
    if not seen then return "reward" end
    stages[key] = nil
    seen[#seen + 1] = "reward"
    return table.concat(seen, " > ")
end

local function positive(value)
    if E.integer(value) and value > 0 then return value end
end

local function label(value)
    if type(value) == "string" and #value <= 240 then return F.name(value) end
end

function Journal.entry(step, at, day)
    at = positive(at)
    local period
    if at and day and day.boundary and at >= day.observedAt
        and day.boundary - at > app.QuestCalendar.dailyClockMargin then
        period = { kind = "daily", build = day.build, mode = day.mode, boundary = day.boundary, observedAt = at }
    end
    return {
        title = label(step.title or step.itemName),
        action = label(step.label),
        quest = positive(step.quest),
        item = positive(step.item),
        at = at,
        day = period,
    }
end

function Journal.questReceipt(id, snapshot)
    local step = { quest = id, label = "Quest turned in" }
    for _, quest in ipairs(snapshot and snapshot.quests or {}) do
        if quest.id == id then
            step.title = quest.title
            break
        end
    end
    if not step.title and app.Twilight.quests[id] then step.title = app.Twilight.quests[id].title end
    step.title = step.title or app.Reputation.moteQuests[id]
    return Journal.entry(step, F.read(GetServerTime), snapshot and snapshot.dailyWindow)
end

function Journal.records(state, today, onlyToday)
    local records = {}
    if not state or (onlyToday and not (today and today.boundary)) then return records end
    for key, record in pairs(state.progress) do
        local origin = record.client == true and "client" or (record.manual == true and "manual")
        -- These receipts mirror existing quest completions for the flight ledger.
        if origin and not key:match("^pvp%-journey:") and not key:match("^finish:%d+:hand%-ins$") then
            local entry = record[origin .. "Journal"]
            if type(entry) ~= "table" then entry = {} end
            if not onlyToday or app.QuestCalendar.matches({ calendar = entry.day }, today) then
                records[#records + 1] = { key = key, origin = origin, entry = entry, at = positive(entry.at) }
            end
        end
    end
    table.sort(records, function(a, b)
        if a.at ~= b.at then return (a.at or 0) > (b.at or 0) end
        return a.key < b.key
    end)
    return records
end

function Journal.describe(record)
    local key, entry = record.key, record.entry
    local offer = key:match("^offer:(%d+)$")
    local questID = positive(entry.quest) or positive(tonumber(offer or key:match("^quest:(%d+):%d+$")))
    local item = positive(entry.item) or positive(tonumber(key:match("^item:(%d+)$")))
    local title = label(entry.title)
    if questID and not title then
        local quest = app.Quests.chainByID[questID]
        title = label(F.read(C_QuestLog and C_QuestLog.GetTitleForQuestID, questID))
            or quest and quest.quest.title or ("Quest " .. questID)
    end
    if item and not title then
        title = label(F.read(C_Item and C_Item.GetItemNameByID, item)) or ("Item " .. item)
    end
    local chainID = not title and key:match("^quest%-chain:(.+)$")
    if chainID then
        for _, chain in ipairs(app.Pack.questChains) do
            if chain.id == chainID then
                title = chain.title
                break
            end
        end
    end
    title = title or label(entry.action) or "Earlier step"
    local stage = questID and app.Quests.pvpJourney[questID]
    local status = record.origin == "client" and "Game confirmed" or "Marked done"
    local action = label(entry.action) or (offer and "Quest accepted" or (questID and "Quest completed"))
    local stamp = record.at and F.read(date, "%Y-%m-%d", record.at)
    return {
        title = title,
        detail = action ~= title and action or nil,
        status = status,
        date = stamp or "Undated",
        icon = {
            title = title, item = item, itemName = title, texture = stage and stage.icon,
            quest = questID ~= nil, description = action or status,
        },
    }
end
