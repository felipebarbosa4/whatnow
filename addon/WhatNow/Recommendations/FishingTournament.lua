local _, app = ...
local Contest = {}
app.FishingTournament = Contest

local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local pack = app.Pack.fishingTournament

local function calendarMinute(value)
    local year, month = field(value, "year", "number"), field(value, "month", "number")
    local day = field(value, "monthDay", "number")
    local hour, minute = field(value, "hour", "number"), field(value, "minute", "number")
    if E.integer(year) and year >= 2000 and E.integer(month) and month >= 1 and month <= 12
        and E.integer(day) and day >= 1 and day <= 31 and E.integer(hour) and hour < 24
        and E.integer(minute) and minute < 60 then
        return year * 10000 + month * 100 + day, hour * 60 + minute, year, month, day
    end
end

local function activeWindow(snapshot)
    local calendar, clock = C_Calendar, C_DateAndTime
    if not calendar or not clock then return end
    local day, minute, year, month, dayOfMonth = calendarMinute(read(clock.GetCurrentCalendarTime))
    local mode = E.value(snapshot, "gameMode")
    if not day or not E.integer(mode) then return end
    local view = read(calendar.GetMonthInfo, 0)
    local viewMonth, viewYear = field(view, "month", "number"), field(view, "year", "number")
    if not E.integer(viewMonth) or viewMonth < 1 or viewMonth > 12 or not E.integer(viewYear) then return end
    local offset = (year - viewYear) * 12 + month - viewMonth
    local count = read(calendar.GetNumDayEvents, offset, dayOfMonth)
    if not E.integer(count) or count > 64 then return end

    local opens, closes
    for index = 1, count do
        local event = read(calendar.GetDayEvent, offset, dayOfMonth, index)
        if field(event, "calendarType", "string") == "HOLIDAY" then
            local texture = field(event, "iconTexture", "number")
            if not texture then
                texture = field(read(calendar.GetHolidayInfo, offset, dayOfMonth, index), "texture", "number")
            end
            if texture == pack.texture then
                local startDay, start = calendarMinute(field(event, "startTime", "table"))
                local endDay, finish = calendarMinute(field(event, "endTime", "table"))
                if startDay ~= day or endDay ~= day or finish <= start
                    or (opens and (opens ~= start or closes ~= finish)) then return end
                opens, closes = start, finish
            end
        end
    end
    if not opens or minute >= closes then return end
    local nextChange = (minute < opens and opens or closes) - minute
    if E.finite(snapshot.observedAt) then
        snapshot.fishingRecheckAt = snapshot.observedAt + math.max(15, (nextChange - 1) * 60)
    end
    if minute >= opens then
        return { key = table.concat({"fishing", snapshot.build, mode, pack.holiday, day, opens}, ":"),
            remaining = math.max(0, (closes - minute - 1) * 60), minutes = closes - minute }
    end
end

local function excludesOffer(rows, quest)
    if type(rows) ~= "table" or #rows > 50 then return false end
    for _, row in ipairs(rows) do
        local id = field(F.plain(row), "questID", "number")
        if not E.integer(id) or id == 0 or id == quest then return false end
    end
    return true
end

function Contest.capture(snapshot, prefs, context, gossip, rows, detail, inProgress)
    local goal = prefs.goal
    if snapshot.playerMap ~= pack.map or prefs.content == "pvp"
        or (goal and goal ~= "quests" and goal ~= "professions" and goal ~= "gold") then
        context.fishingClosed = nil
        return
    end
    local window = activeWindow(snapshot)
    local npc = (snapshot.questDialogue or context.merchant) and F.creatureID("npc")
    local venue = (npc == pack.winner.npc and pack.winner) or (npc == pack.spare.npc and pack.spare)
    if not window and not venue then return end

    local offer = venue and F.currentQuestOffer(gossip, rows, detail, venue.quest)
    local progress = venue and inProgress and F.questProgress(venue.quest, 1)
    local requirement = progress and progress.items and progress.items[1]
    local ready = progress and progress.ready and progress.cost == 0 and requirement
        and requirement.id == pack.fish and requirement.quantity == venue.quantity
    if window and venue == pack.winner then
        if offer or progress then
            context.fishingClosed = nil
        elseif gossip and excludesOffer(rows, pack.winner.quest) then
            context.fishingClosed = window.key
        end
    end
    local count = F.itemCount(pack.fish)
    if E.integer(count) then
        local reserved = (prefs.materialReserve or {})[pack.fish] or 0
        snapshot.facts[app.Professions.resource(pack.fish)] = E.observed(math.max(0, count - reserved),
            "Current carried Tastyfish after the protected reserve", snapshot.revision)
    end
    return {
        window = window, closed = window and context.fishingClosed == window.key,
        count = count, coin = F.itemCount(pack.coin), venue = venue,
        offer = offer, progress = progress, ready = ready, cash = progress and read(GetQuestMoneyToGet),
        merchant = venue == pack.spare and context.merchant,
    }
end

local function nearby(snapshot, stop, limit)
    local position = E.value(snapshot, "position")
    local point = F.mapPoint(stop.map, stop.x, stop.y)
    local distance = app.Routes.distance(position, point)
    if distance and (not limit or distance <= limit) then return point end
end

local function prepared(count)
    for _, skill in pairs(app.Character.professionSlots() or {}) do
        if skill and skill.id == pack.skill and skill.rank > 0 then
            local free, stacks = app.Character.reagentBagRoom({ [pack.fish] = true }, { [pack.fish] = count })
            return free or next(stacks) ~= nil
        end
    end
end

local function watchHandIn(snapshot, context, event, step)
    local previous = context.fishingHandIn
    local windowKey = event.window and event.window.key
    if previous and previous.quest == event.venue.quest and previous.count == event.count
        and previous.windowKey == windowKey then return end
    context.fishingHandIn = {
        key = step.key, quest = event.venue.quest, count = event.count, windowKey = windowKey,
        title = step.title, build = snapshot.build, mode = E.value(snapshot, "gameMode"),
    }
end

function Contest.candidate(state, snapshot, context)
    local event = snapshot.fishingTournament
    local pending = context.fishingHandIn
    if snapshot.playerMap ~= pack.map or (pending and event and event.window and pending.windowKey ~= event.window.key)
        or (pending and pending.rewarded and not snapshot.questDialogue) then
        context.fishingHandIn, pending = nil, nil
    end
    if not event or state.finish or snapshot.timedFarm or (state.flight and state.flight.pending) then return end
    local window = event.window
    local remaining, unknownTime = app.State.sessionRemaining(state, snapshot.serverTime)
    if unknownTime or remaining == 0 then return end
    local key = window and window.key or "fishing:current"
    local win = state.progress[key .. ":winner"]
    local venue = (event.offer or event.progress) and event.venue
    local available = E.value(snapshot, app.Professions.resource(pack.fish))
    local winnerClosed = event.closed or (win and win.client)
    local goal = state.prefs.goal
    local step = {
        key = key, title = pack.name, goal = goal or "professions", content = "pve",
        item = pack.fish, itemName = pack.fishName, priority = 4, fishingTournament = true,
        evidence = "Current tournament calendar and carried Tastyfish",
    }
    if venue and E.integer(available) then
        if venue == pack.winner and win and win.client then return end
        if pending and pending.rewarded and pending.quest == venue.quest and pending.count == event.count then return end
        step.key = key .. (venue == pack.winner and ":winner" or ":spare")
        step.quest, step.point, step.destination = venue.quest, nearby(snapshot, venue), venue.name
        step.phase, step.label = "verify", "Check fish hand-in"
        step.reason = "You have " .. available .. " unprotected Tastyfish. Check the current exchange for "
            .. venue.quantity .. "."
        if event.ready and available >= venue.quantity then
            step.phase, step.label = "turnIn", "Hand in Tastyfish"
            step.costs = { [app.Professions.resource(pack.fish)] = venue.quantity }
            step.evidence = "Current matching quest hand-in and carried Tastyfish"
            if E.integer(event.cash) and event.cash > 0 then step.coinReward = event.cash end
            if venue == pack.winner and window and window.remaining > 0 then
                step.resetKind, step.resetIn = "tournament", window.remaining
            end
            watchHandIn(snapshot, context, event, step)
        end
        return step
    end
    if snapshot.questDialogue then return end
    if E.integer(event.coin) and event.coin > 0 and (event.merchant or window) then
        step.point = nearby(snapshot, pack.spare, remaining and app.Routes.serviceRange or nil)
        if not step.point and not event.merchant then return end
        step.item, step.destination = pack.coin, pack.spare.name
        step.label, step.travelLabel, step.key = "Review fishing prizes", "Find Jang", key .. ":prize"
        step.reason = "You carry a winner's token. Jang's shop shows the current prize choices."
        return step
    end
    if not window or not E.integer(available) then return end
    local enoughTime = not remaining or (remaining >= 60 and window.remaining >= 60)
    local chosen = winnerClosed and pack.spare or pack.winner
    if available >= chosen.quantity then
        step.point = nearby(snapshot, chosen, remaining and app.Routes.serviceRange or nil)
        if not step.point or (not enoughTime and app.Routes.distance(E.value(snapshot, "position"), step.point)
            > app.Routes.arrivalRange) then return end
        step.label = winnerClosed and "Check spare fish" or "Check contest"
        step.travelLabel, step.destination = winnerClosed and "Find Jang" or "Find Riggle", chosen.name
        step.reason = "You carry " .. available .. " of the " .. chosen.quantity
            .. " unprotected Tastyfish needed. Check the current offer with " .. chosen.name .. "."
    elseif enoughTime and prepared(event.count) then
        step.point = nearby(snapshot, pack.coast, remaining and app.Routes.serviceRange or nil)
        if not step.point then return end
        step.label, step.travelLabel, step.destination = "Find Tastyfish pools", "Find Tastyfish pools", pack.coast.name
        step.reason = "You carry " .. available .. " of " .. chosen.quantity .. " Tastyfish for this goal."
            .. " Bring a fishing pole and look for current schools along the shore."
    else
        return
    end
    step.reason = step.reason .. "\nThe game calendar shows about " .. window.minutes .. " minutes left."
    return step
end

function Contest.reward(state, snapshot, context, id, cash, alreadyRecorded)
    local pending = context.fishingHandIn
    if not pending or pending.rewarded or pending.quest ~= id or not snapshot or snapshot.playerMap ~= pack.map
        or pending.build ~= snapshot.build or pending.mode ~= E.value(snapshot, "gameMode") then return end
    pending.rewarded = true
    local key
    if id == pack.winner.quest and pending.windowKey then
        key = pending.windowKey .. ":winner"
    elseif not alreadyRecorded then
        state.serial = state.serial + 1
        key = "fishing-hand-in:" .. state.serial
    end
    if key then
        local entry = not alreadyRecorded and app.Journal.entry({
            title = pending.title, label = "Handed in Tastyfish", quest = id,
        },
            read(GetServerTime), snapshot.dailyWindow)
        app.State.record(state, key, "client", entry or nil)
        if not alreadyRecorded and E.integer(cash) then state.progress[key].cashAward = cash end
    end
    if state.pinned == pending.key then state.pinned = nil end
end
