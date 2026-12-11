local _, app = ...
local Journal = {}
app.Journal = Journal
local F, E = app.Forever, app.Evidence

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
