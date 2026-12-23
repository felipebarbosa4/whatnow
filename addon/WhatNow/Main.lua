local plannerRelease = "@WHATNOW_RELEASE@"
local addon, app = ...
local state, view, snapshot, plan
local revision, scheduled, inWorld = 0, false, false
local level, welcome, welcomeOffered
local playTimePrompt, playTimePending, activePlayWindow
local worldExitClock, pendingEntry
local context = {}
local home
-- These three events can also change the active Mage teleport cue.
local castEvents = {
    UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_INTERRUPTED = true,
    UNIT_SPELLCAST_FAILED = false, UNIT_SPELLCAST_FAILED_QUIET = false, UNIT_SPELLCAST_SUCCEEDED = false,
}
local farmComparisonEvents = {
    QUEST_TURNED_IN = true, GROUP_ROSTER_UPDATE = true, PLAYER_LEVEL_UP = true,
    ACTIVE_TALENT_GROUP_CHANGED = true, TRAIT_CONFIG_UPDATED = true, PLAYER_TALENT_UPDATE = true,
    PLAYER_EQUIPMENT_CHANGED = true, TRADE_SKILL_ITEM_CRAFTED_RESULT = true,
    MERCHANT_SHOW = true, AUCTION_HOUSE_SHOW = true, MAIL_SHOW = true, TRADE_SHOW = true,
    ZONE_CHANGED = true, ZONE_CHANGED_INDOORS = true,
}
local function within(value, low, high)
    return app.Evidence.integer(value) and value >= low and value <= high
end
local refresh, schedule, openPlayTime
local cooldownCheck
local playerMoving, movementTicker = false, nil
local performanceSample
-- These summaries last one UI load. Never export the occurrence key or raw ledger fields.
local lastRewardKey, lastFlightReport, rewardStages, firstAfterReward
local performanceSeconds, performanceLimit = 30, 24

local function canGuide()
    return inWorld and level and level >= app.Pack.levelCap
end

local function startPerformanceSample()
    local now = inWorld and state and snapshot.compatible and app.Forever.read(GetTimePreciseSec)
    if app.Evidence.finite(now) and now >= 0 then
        performanceSample = {
            status = "collecting", start = now, last = now, count = 0,
            total = 0, peak = 0, quests = 0, candidates = 0, queued = 0,
        }
    else
        performanceSample = { status = "unavailable", count = 0 }
    end
end

local function performanceTime(sample)
    if sample.status ~= "collecting" then return end
    local now = app.Forever.read(GetTimePreciseSec)
    if not app.Evidence.finite(now) or now < sample.last then
        sample.status = "unavailable"
    elseif now - sample.start >= performanceSeconds then
        sample.status = "complete"
    else
        sample.last = now
        return now
    end
end

local function recordPerformance(sample, started, candidates)
    local ended = performanceTime(sample)
    if not ended then return end
    local elapsed = (ended - started) * 1000
    sample.count = sample.count + 1
    sample.total = sample.total + elapsed
    sample.peak = math.max(sample.peak, elapsed)
    sample.quests = math.max(sample.quests, #snapshot.quests)
    sample.candidates = math.max(sample.candidates, #candidates)
    sample.queued = math.max(sample.queued, #plan.queue)
    if sample.count == performanceLimit then sample.status = "complete" end
end

local function formatMeasurement(value, pattern)
    if app.Evidence.finite(value) and value >= 0 then return pattern:format(value) end
    return "unknown"
end

local function performanceReport()
    local sample = performanceSample
    if not sample then return "" end
    performanceTime(sample)
    local observed = sample.count > 0
    local usage = snapshot.compatible and app.Forever.performanceUsage(addon) or {}
    return "\nperformance sample=" .. sample.status
        .. "\nrefreshes=" .. sample.count
        .. "\nrefresh mean=" .. formatMeasurement(observed and sample.total / sample.count, "%.2f ms")
        .. "\nrefresh peak=" .. formatMeasurement(observed and sample.peak, "%.2f ms")
        .. "\npeak visible quests=" .. formatMeasurement(observed and sample.quests, "%d")
        .. "\npeak candidates=" .. formatMeasurement(observed and sample.candidates, "%d")
        .. "\npeak queued steps=" .. formatMeasurement(observed and sample.queued, "%d")
        .. "\naddon average tick=" .. formatMeasurement(usage.averageTick, "%.3f ms")
        .. "\naddon peak tick=" .. formatMeasurement(usage.peakTick, "%.3f ms")
        .. "\naddon memory=" .. formatMeasurement(usage.memory, "%.1f KB")
end

local function watchRecheck(at)
    if cooldownCheck then
        if cooldownCheck.at == at then return end
        cooldownCheck.timer:Cancel()
        cooldownCheck = nil
    end
    if not at or not C_Timer or type(C_Timer.NewTimer) ~= "function" then return end
    local now = app.Forever.read(GetTime)
    if not app.Evidence.finite(now) then return end
    local pending = { at = at }
    pending.timer = C_Timer.NewTimer(math.max(0.05, at - now), function()
        if cooldownCheck == pending then
            cooldownCheck = nil
            schedule()
        end
    end)
    cooldownCheck = pending
end

local function boundedRetry(start, now)
    local elapsed = now - start
    if elapsed >= 5 then
        snapshot.autoRetry = "events"
        return
    end
    snapshot.autoRetry = "pending"
    return start + (elapsed < 1 and 1 or elapsed < 2 and 2 or 5)
end

-- A control event can precede the updated travel flags. It only requests
-- another capture. The adapter still gates every world read and action.
local function recoveryRecheck()
    local now, status = snapshot.observedAt, not plan.current and plan.status
    local waiting = status and status.label == "Waiting" and snapshot.awaitingTravelState
    -- The events can arrive in either order. Retire only the signal that
    -- cleared, even when the other one has priority in the displayed status.
    if snapshot.combatActive == false then context.combatReleased = nil end
    if app.Evidence.value(snapshot, "flying") == false then context.controlRegained = nil end
    local stale = status and (status.label == "In transit" or status.label == "In combat")
        and (context.combatReleased or context.controlRegained)
    if not ((waiting or stale) and app.Evidence.finite(now) and C_Timer and type(C_Timer.NewTimer) == "function") then
        context.combatReleased, context.controlRegained, context.recoverySince = nil, nil, nil
        return
    end
    if not context.recoverySince or now < context.recoverySince then context.recoverySince = now end
    return boundedRetry(context.recoverySince, now)
end

-- Loading a zone can leave an idle plan without a position or a price.
-- Allow one fixed retry window per outdoor map during a continuous wait.
-- Trust the sampled player map, never a zone event or its payload.
local function idleRecheck()
    local status, now = plan.status, snapshot.observedAt
    local missing = snapshot.positionIssue
    local pickup = snapshot.weeklyPickupState
    local charge = status and status.chargeState
    local idle = status and not plan.current and (status.label == "No verified task" or status.groupIdle or status.deferredCharge)
    local step = plan.current
    local waiting = step and step.quest and step.questWaypoint and step.point and step.label == "No confirmed route"
    if not (state and (idle or waiting)
        and not (state.prefs.goal or state.prefs.paused or state.pinned or state.finish)
        and snapshot.worldReads == "enabled" and app.Evidence.finite(now)
        and C_Timer and type(C_Timer.NewTimer) == "function"
        and (missing == "map" or missing == "coordinates" or missing == "map scale"
            or pickup == "map" or pickup == "partial log" or pickup == "capacity" or pickup == "reset"
            or charge == "unknown" or charge == "balance unknown" or charge == "conflict")) then
        context.idleSince, context.idleMaps = nil, nil
        return
    end
    if not context.idleSince or now < context.idleSince then
        context.idleSince, context.idleMaps = now, {}
    end
    local map = snapshot.playerMap
    if map and not context.idleMaps[map] then
        context.idleMaps[map] = true
        if missing == "coordinates" or missing == "map scale" then
            context.idleSince = now
        end
    end
    local start = context.idleSince
    local elapsed = now - start
    if waiting then
        step.label = elapsed < 5 and "Finding route" or "Waiting for position"
        step.reason = "Your outdoor position is unavailable. WhatNow will update the route automatically."
    end
    return boundedRetry(start, now)
end

local function watchMovement()
    local step = plan and (plan.current or plan.weeklyMeeting)
    local search = context.farm and context.farm.searchPoint
    local tracking = (step and (step.approachPoint or step.activeObjectiveTiming)) or search
        or (snapshot and snapshot.farmRunWatch)
        or (plan and (plan.questRanges or plan.missedRuns or plan.farmWalks or plan.tripWalks or plan.queueWalks
            or plan.dungeonApproach or plan.weeklyOptions or plan.goldRanges))
    if not (canGuide() and playerMoving and tracking) then
        if movementTicker then
            movementTicker:Cancel()
            movementTicker = nil
        end
        return
    end
    if movementTicker or not C_Timer or type(C_Timer.NewTicker) ~= "function" then return end
    local ticker
    ticker = C_Timer.NewTicker(0.4, function()
        if movementTicker ~= ticker or scheduled then return end
        local current = plan.current or plan.weeklyMeeting
        local F = app.Forever
        local changed, position, guideBearing
        local farm = context.farm
        local boundary = farm and farm.searchPoint
        local farmRun = snapshot.farmRunWatch
        local objective = current and current.activeObjectiveTiming
        local approachPoint = current and current.approachPoint
        local ranges = plan.questRanges
        local idleWatch = ranges or plan.missedRuns or plan.weeklyOptions or (not current and (plan.queueWalks or plan.dungeonApproach))
        if F.travelState() == false then
            guideBearing = approachPoint and not F.otherWaypoint(state.prefs)
            if boundary or farmRun or plan.goldRanges or objective or guideBearing or idleWatch or plan.farmWalks or plan.tripWalks then
                local indoor = current and current.indoor
                if indoor then
                    position = F.dungeonPosition(indoor.instance, indoor.listing, indoor.position.map, indoor.raid)
                else
                    position = F.playerPosition(F.playerMap())
                end
            end
        end
        local movement = {}
        if farmRun and app.Economy.searchRunChanged(snapshot, position, movement) then
            schedule()
            return
        end
        if boundary then
            local distance = app.Routes.distance(position, boundary)
            if not distance or distance > app.Routes.serviceRange then
                farm.interrupted = true
                schedule()
                return
            end
            if not (approachPoint or objective or idleWatch) then return end
        end
        if objective then
            local distance = app.Routes.distance(position, objective.origin)
            if not distance or distance > objective.radius then
                schedule()
                return
            end
            if not approachPoint then return end
        end
        if app.Planner.localRunChanged(state, snapshot, plan, position, movement) then
            schedule()
            return
        end
        if (plan.farmWalks or plan.tripWalks) and not approachPoint then return end
        if (farmRun or plan.goldRanges) and not approachPoint and not idleWatch then return end
        if idleWatch then
            -- A radius crossing also needs fresh costs and quest evidence.
            if ranges and position then
                for _, point in ipairs(ranges) do
                    local yards = app.Routes.distance(position, point)
                    if yards and yards <= app.Routes.serviceRange then
                        schedule()
                        return
                    end
                end
            end
            if not plan.weeklyBearing and not (current and current.indoor) then return end
        end
        if position and guideBearing then
            local approach = context.questApproach
            if approach and approach.phase == "pickup" then
                local distance = app.Routes.distance(position, approach.target)
                if distance and distance <= app.Routes.arrivalRange then
                    schedule()
                    return
                end
            end
            if current.weeklyCompass then
                local mapped = plan.weeklyBearing and current.weeklyCompass or F.weeklyPosition(position, current.weeklyCompass.map)
                if not mapped then schedule() return end
                position = mapped
            end
            changed = app.Routes.updateBearing(current, position)
        end
        if changed == nil then
            schedule()
        else
            view.updateDirection(current, position, nil, nil, movement)
        end
    end)
    movementTicker = ticker
end

local function line(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("WhatNow: " .. app.Locale.text(message)) end
end

local function diagnosticLanguage(separator)
    local locale = app.Locale
    return separator .. "game language=" .. (locale.client or "unknown")
        .. separator .. "addon language=" .. locale.language .. separator .. "language mode=" .. (locale.mode or "auto")
end

local function languageCommand(option)
    local names = { enus = "enUS", ptbr = "ptBR" }
    local selected = names[option]
    if option == "" then
        local preferred = state and state.prefs.language
        local mode = (preferred == "ptBR" or preferred == "enUS") and preferred or "Auto"
        line("Display language: " .. app.Locale.language .. ". Setting: " .. mode .. ".")
    elseif not selected and option ~= "auto" then
        line("Use /whatnow language enUS, ptBR or auto.")
    elseif state then
        state.prefs.language = selected
        line("Language setting saved. Use /reload to apply it.")
    else
        line("Set the language on a supported level-60 character.")
    end
end

local function addonVersion(separator)
    local version = app.Forever.read(C_AddOns and C_AddOns.GetAddOnMetadata, addon, "Version")
    if type(version) ~= "string" or #version > 40 or not version:match("^%d+%.%d+%.%d+[A-Za-z0-9.%-]*$") then
        version = "unknown"
    end
    if version ~= plannerRelease then
        return version .. (separator or "\n") .. "planner release=" .. plannerRelease
    end
    return version
end

local function rejectedClientReport(rejection, reported)
    app.Guidance.diagnose("WhatNow diagnostic\nbuild=" .. tostring(reported or "unknown")
        .. "\ncompatibility=" .. rejection .. "\nsupported builds=" .. table.concat(app.Pack.builds, ", ")
        .. "\npack=" .. app.Pack.revision .. "\naddon=" .. addonVersion()
        .. diagnosticLanguage("\n") .. "\nworld reads=disabled")
end

local function startFarm(target, minutes, item)
    if context.farm then
        line("A local farm measurement is already running.")
        return
    elseif app.State.isPaused(state) then
        line("Resume WhatNow before starting a farm measurement.")
        return
    elseif app.Bank.isOpen() then
        line("Close the bank before measuring local stock.")
        return
    elseif not inWorld then
        return
    end
    if target and (context.merchant or context.auction or context.mail or context.playerTrade) then
        line("Close the trade, merchant, mail or auction pane before starting a timed farm.")
        return
    elseif target and state.prefs.content == "pvp" then
        line("Choose PvE or Both under Content to start a timed outdoor farm.")
        return
    end
    if target and state.prefs.sessionSeconds then
        local remaining = app.State.sessionRemaining(state, app.Forever.read(GetServerTime))
        if not remaining or remaining == 0 then
            line("Start or confirm a play window before starting a timed farm.")
            return
        end
    end
    state.prefs.goal = "gold"
    context.farmRequest = item
    refresh()
    context.farmRequest = nil
    local current = plan and plan.current
    if not item and current and current.localFarm then item = current.item end
    local sample, reason = app.Economy.readSample(snapshot, item)
    if not sample then
        line(reason or "Current data is unreadable.")
        return
    end
    local profile = app.Economy.byItem[sample.item]
    if sample.searchPoint then
        if state.prefs.sessionSeconds and (app.State.sessionRemaining(state, snapshot.serverTime) or 0) == 0 then
            line("Start a play window before measuring this source.")
            return
        end
        local room = profile.mining and snapshot.miningRoom or snapshot.herbRoom
        if not (room or {})[sample.item] then
            line("Confirm room in a compatible bag or stack before measuring.")
            return
        end
    end
    if target and (not sample.subzone or sample.groupSize ~= 0 or not app.Evidence.integer(sample.level)) then
        line("Start a timed target solo at a covered source with readable stock and location.")
        return
    end
    if target then
        sample.target, sample.endsAt = target, sample.monotonic + minutes * 60
    elseif context.merchant or context.auction or context.mail or context.playerTrade then
        sample.comparisonBlocked = true
    end
    context.farm, context.farmReview = sample, nil
    line("Started a local " .. profile.term .. " and purse measurement.")
end

local function closeFarm()
    refresh()
    local finished = app.Economy.close(state, context.farm, snapshot)
    context.farm = nil
    return finished
end

-- Only fixed categories belong in the copyable report. Titles, IDs and coordinates stay private.
local function diagnosticGuidance(step)
    if not step then return " | guidance=status" end
    if not step.quest then return " | guidance=other" end
    local action = step.unconfirmedQuestItems and "items" or step.mapMarker and "marker" or step.phase == "turnIn" and "hand-in"
        or step.phase == "objectives" and "objective" or "other"
    local source = step.mapMarker and "current map" or (step.point and step.questMapPin and "map pin")
        or (step.questWaypoint and step.point and "waypoint") or (step.databasePoint and step.point and "questiedb")
        or (step.point and "other") or "unknown"
    return " | guidance=quest " .. action .. " | quest point=" .. source
        .. (step.conversationHandIn and " | quest interaction=open hand-in" or "")
end

local function flightReport(ledger, trip, settlement)
    local stage = trip.arrived and "landed" or trip.departed and "departed" or "selected"
    local payment = settlement or (trip.paid and "matched" or "unresolved")
    local arrival = trip.arrived and (ledger.lastArrival == "expected destination" and "expected" or "unverified")
        or "unknown"
    return " | tracked flight=" .. stage .. " | fare=" .. payment .. " | landing=" .. arrival
end

local function diagnosticOutcomes(step)
    if not state then return "" end
    local report = ""
    if lastRewardKey then
        local current = not step and "no task" or step.key == lastRewardKey and "same occurrence" or "other task"
        report = " | quest reward=confirmed | current vs reward=" .. current
            .. " | reward stages=" .. rewardStages .. " | first after reward=" .. (firstAfterReward or "waiting")
    end
    local hearth = context.hearthTiming
    local result = hearth and (hearth.landing and "awaiting cooldown" or hearth.succeededAt and "awaiting arrival" or "casting")
        or context.hearthResult
    if result then report = report .. " | hearth trip=" .. result end
    local ledger = state.flight
    if ledger and ledger.reservation and context.taxi and snapshot.taxi
        and snapshot.taxiSession == context.taxiSession then
        report = report .. " | flight quote=reserved"
    elseif step and step.flightObstacle and context.taxi and snapshot.taxi
        and snapshot.taxiSession == context.taxiSession then
        report = report .. " | flight route=" .. step.flightObstacle
    end
    if ledger and ledger.pending then return report .. flightReport(ledger, ledger.pending) end
    return report .. (lastFlightReport or "")
end

-- Freeze only fixed categories at the time of the request. The plan may change while the picker is open.
-- One comparison per combat interval, held only until the next interval or world exit.
-- A later plan can change before the player asks for the diagnostic.
local function observeRecovery(current)
    local key = current and current.key
    if snapshot.worldReads == "combat" then
        if not context.awaitingRecovery then
            context.awaitingRecovery, context.combatKey = true, context.lastSafeKey
            context.combatResult = nil
        end
    elseif snapshot.worldReads == "enabled" then
        if context.awaitingRecovery then
            context.combatResult = not current and "no task"
                or not (key and context.combatKey) and "task without comparison"
                or key == context.combatKey and "same task" or "different task"
            context.awaitingRecovery, context.combatKey = nil, nil
        end
        context.lastSafeKey = key
    elseif not snapshot.awaitingTravelState then
        context.lastSafeKey = nil
    end
end

local activities = {
    gear = "gear", gold = "gold", professions = "profession", skill = "profession",
    dungeons = "dungeon", raids = "raid", pvp = "pvp", legacy = "legacy", unlocks = "unlock",
    reputation = "reputation", sets = "gear set", tier = "tier", tierpattern = "pattern", seedpod = "seed pod",
    quests = "quest",
}
local function activityKind(step)
    if not step then return "status" end
    return step.finish and "session finish" or step.attunement and "unlock"
        or step.sessionWork == "match" and "battleground"
        or (step.sessionWork == "dungeon" or step.dungeonVisit) and "dungeon"
        or step.sessionWork == "raid" and "raid" or activities[step.goal]
        or step.quest and "quest" or step.sessionWork == "travel" and "travel" or "other"
end

local waitReasons = {
    ["In combat"] = "combat", ["Awaiting revival"] = "dead or ghost",
    ["Waiting"] = "readiness unknown", ["In transit"] = "taxi flight",
    ["Map marker active"] = "map marker", ["TomTom route active"] = "TomTom",
    ["Other guide selected"] = "other guide", ["Choose play time"] = "session choice",
    ["Add play time"] = "session expired", ["Session complete"] = "session complete",
    ["No verified task"] = "no verified task", ["No suitable task"] = "no suitable task",
    ["Hand-in pending"] = "hand-in pending", ["Match won't fit"] = "match time limit",
}

local function decisionEvidence(step)
    local cue = step or plan.status
    if cue and cue.weeklySource then return "dungeon source" end
    if cue and cue.weeklyPartyButton then return "weekly party" end
    if cue and cue.dailyInside then return cue.bearing and "daily boss marker" or "daily boss floor" end
    if cue and cue.dailyReal then return "daily Real LFG" end
    if cue and cue.weeklyWait then return "weekly pickup" end
    if cue and cue.indoor and cue.weekly then return "weekly marker" end
    if cue and cue.weeklyDeadlineAt then return step and "weekly return" or "weekly meeting" end
    if cue and cue.weeklyJoin then return "weekly LFG" end
    if not step then
        local label = plan.status and plan.status.label
        if plan.status and plan.status.skippedQuest then return plan.status.skippedQuest end
        if label == "Paused" then return state and state.prefs.paused and "manual pause" or "login hold" end
        return waitReasons[label] or "unknown"
    end
    if step.measuredAutoFarm then return step.farmTravel and "measured farm trip" or "measured local farm" end
    if step.autoRoleStats then return "carried role stats" end
    if step.gearComparison then return "gear comparison" end
    if (plan.runReturn and plan.runReturn.step == step) or (plan.payout and plan.payout.walk and plan.payout.step == step) then
        return "local quest return"
    end
    if plan.payout and plan.payout.step == step then return plan.payout.lead and "higher nearby payout" or "nearby payout" end
    if step.queueVisit then return "timed Battlemaster visit" end
    if step.matchBudget or step.dungeonBudget or step.questBudget then return "activity timing" end
    if step.attunement then return "unlock stage" end
    if step.recipeCard then return "recipe" end
    if step.collectionItem then return "collection item" end
    if step.conversationHandIn then return "open hand-in" end
    if step.phase == "turnIn" then return "hand-in" end
    if step.countedObjective then return "objective count" end
    if step.mapMarker then return "quest marker" end
    if step.questWaypoint and step.point then return "quest waypoint" end
    if step.questMapPin and step.point then return "quest map pin" end
    if step.bearing then return "mapped direction" end
    return "unknown"
end

local function diagnosticDecision(step)
    local recovery = context.awaitingRecovery and "waiting" or context.combatResult
    local activity = plan.status and (plan.status.weeklySource or plan.status.dailyReal) and "dungeon" or activityKind(step)
    return " | activity=" .. activity .. " | decision evidence=" .. decisionEvidence(step)
        .. (recovery and " | first after combat=" .. recovery or "")
end

local function feedbackContext(step)
    local activity = "status"
    if step then
        activity = step.attunement and "unlock" or step.sessionWork == "match" and "battleground"
            or (step.sessionWork == "dungeon" or step.dungeonVisit) and "dungeon" or step.goal == "gold" and "gold"
            or step.goal == "professions" and "profession" or step.goal == "gear" and "gear"
            or step.quest and "quest" or "other"
    end
    local prefs = state and state.prefs
    local remaining = state and app.State.sessionRemaining(state, snapshot.serverTime)
    local window = not prefs and "unknown" or not prefs.sessionSeconds and "open"
        or not remaining and "unknown" or remaining == 0 and "expired" or "active"
    local timing = step and (step.activeObjectiveTiming and "objective" or step.readyHandIn and "hand-in"
        or step.questBudget and "quest" or step.inviteBudget and "invitation" or step.matchBudget and "match"
        or step.dungeonBudget and "dungeon") or "unconfirmed"
    local group = app.Evidence.value(snapshot, "groupSize")
    local cue = step or plan.weeklyMeeting
    local route = "\ndirection=" .. (cue and cue.bearing and "mapped" or "none")
        .. "\ndestination=" .. (cue and cue.destination and "named" or "unconfirmed")
        .. "\nmap target=" .. (step and step.worldPin and "available" or "unconfirmed")
    return {
        header = "\nbuild=" .. tostring(snapshot.build or "unknown") .. "\npack=" .. app.Pack.revision
            .. "\naddon=" .. addonVersion() .. "\nactivity=" .. activity .. diagnosticGuidance(step):gsub(" | ", "\n"),
        location = route,
        access = route .. "\nparty=" .. (not app.Evidence.integer(group) and "unknown" or group == 0 and "solo" or "group"),
        done = "\nlast confirmed quest reward=" .. (not (lastRewardKey and step and step.quest) and "unknown"
            or step.key == lastRewardKey and "same occurrence" or "other occurrence"),
        time = "\nplay window=" .. window .. "\nactivity timing=" .. timing,
        interest = "\nfocus=" .. (not prefs and "unknown" or prefs.goal and "selected" or "auto")
            .. "\npinned=" .. (not (state and step and step.key) and "unknown" or state.pinned == step.key and "yes" or "no"),
    }
end

local function dispatch(command, arg, extra)
    if not (canGuide() and view and plan) then return end
    local step = plan.current
    local dungeonInside = context.dungeonVisit and context.dungeonVisit.phase == "inside"
    local movingReturn = (plan.status and plan.status.label == "Match won't fit")
        or (playerMoving and (plan.weeklyMeeting or plan.dungeonApproach or plan.runReturn or plan.handInWalks
            or (step and (step.timedDirectRun or step.queueVisit))))
    if command == "weeklyParty" then
        local previous = snapshot.weeklyPartyAction
        refresh()
        local action = snapshot.weeklyPartyAction
        if not previous or not action or action.mode ~= previous.mode or action.key ~= previous.key
            or action.item ~= previous.item or action.week ~= previous.week or action.size ~= previous.size
            or action.proposal ~= previous.proposal
            or action.group ~= previous.group or action.config ~= previous.config
            or action.instance ~= previous.instance or action.listing ~= previous.listing then return end
        if action.mode == "daily" then
            if not context.dailyPost or not action.roster or previous.roster ~= action.roster then return end
            context.dailyPost.agreement = action
            return refresh()
        end
        return dispatch("group", action.mode, action)
    end
    if command == "weeklyLFG" then
        local previous = snapshot.weeklyListing
        refresh()
        local listing = snapshot.weeklyListing
        if listing and previous and listing.id == previous.id and listing.week == previous.week
            and listing.daily == previous.daily and listing.encounter == previous.encounter
            and listing.openOnly == previous.openOnly and listing.posted == previous.posted
            and listing.reviewKey == previous.reviewKey
            and (listing.search and listing.search.key) == (previous.search and previous.search.key) then
            local ok, message = pcall(app.Forever.openWeeklyListing, listing)
            line(ok and message or "Group Finder is unavailable.")
        end
        return
    end
    if command == "group" and not step then step = plan.deferredDungeon end
    if command == "details" then
        view.toggle("details")
        if view.detailsVisible() and (dungeonInside or movingReturn
            or (step and (step.craftRecipe or step.legacyPoint or step.inBattleground))) then
            refresh()
            return
        end
    elseif command == "detailmore" then
        view.toggleMore()
    elseif command == "journal" or command == "history" or command == "sets" or command == "writs"
        or command == "tier" or command == "reals" or command == "gearplan" then
        view.toggleJournal(command == "journal" and "today" or command)
        if view.setsVisible() or view.writsVisible() or view.tierVisible() or view.realsVisible()
            or view.gearPlanVisible() then refresh() return end
    elseif command == "gearplanoption" and view.gearPlanVisible() then
        app.GearPlan.change(state, snapshot, arg, extra)
        refresh()
        return
    elseif command == "tiervariant" and view.tierVisible() and snapshot.tierSet then
        local set = snapshot.tierSet
        context.tierVariant = set.variant % set.variants + 1
        refresh()
        return
    elseif command == "rewards" then
        if step and step.questRewards then view.toggle("rewards") end
    elseif command == "settings" then
        view.toggle(view.mode == "settings" and "details" or "settings")
        if view.settingsVisible() then refresh() return end
        if view.detailsVisible() and (dungeonInside or movingReturn or (step and (step.craftRecipe or step.legacyPoint))) then
            refresh()
            return
        end
    elseif command == "legacy" then
        view.toggle("legacy")
        if view.legacyVisible() then
            context.legacy = nil
            refresh()
            return
        end
    elseif command == "attune" then
        view.toggleAttunements(arg and arg ~= "" and arg or (step and step.attunement))
    elseif command == "report" then
        app.Guidance.feedback(feedbackContext(step), arg)
        return
    elseif command == "diagnose" then
        if snapshot.rejection then return rejectedClientReport(snapshot.rejection, snapshot.reportedBuild) end
        if arg == "performance" then startPerformanceSample() end
        local loadout = app.Evidence.value(snapshot, "loadout")
        local recall = app.Evidence.value(snapshot, "astralRecall")
        local teleport = snapshot.mageTeleport
        local moonglade = snapshot.druidTeleport
        local market = snapshot.commodityMarket
        local profile = market and app.Economy.byItem[market.item]
        local marketLabel = profile and (profile.term .. " market") or (market and "material market" or "linen market")
        local confirmedBind = app.Timing.currentHearthHome(home, snapshot)
        local level = app.Evidence.value(snapshot, "level")
        local class = app.Evidence.value(snapshot, "class")
        local mapWaypoint = app.Evidence.value(snapshot, "mapWaypoint")
        local owner = state and state.prefs.owner
        local navigation = owner == "whatnow" and "WhatNow" or owner == "other" and "Other guide" or "Auto"
        local bindPosition = confirmedBind and confirmedBind.bind == app.Evidence.value(snapshot, "bind")
            and (confirmedBind.origin == "arrival" and "observed arrival"
                or confirmedBind.origin == "client" and "observed binding" or "manual") or "unknown"
        local cue = step or plan.weeklyMeeting
        local report = "build=" .. tostring(snapshot.build or "outside coverage")
            .. " | pack=" .. app.Pack.revision
            .. " | addon=" .. addonVersion(" | ")
            .. " | level=" .. (level and (level .. "/" .. app.Pack.levelCap) or "unknown")
            .. " | class=" .. (class or (snapshot.classOutsideCoverage and "outside coverage" or "unknown"))
            .. diagnosticLanguage(" | ")
            .. " | direction=" .. (cue and cue.bearing and "mapped" or "none")
            .. (state and " | navigation=" .. navigation or "")
            .. " | map waypoint=" .. (mapWaypoint == true and "active" or mapWaypoint == false and "clear" or "unknown")
            .. (state and (" | focus=" .. (state.prefs.goal and "selected" or "auto")
                .. " | content=" .. (state.prefs.content == "pvp" and "pvp" or state.prefs.content == "pve" and "pve" or "both")
                .. " | pinned=" .. (state.pinned and "yes" or "no")) or "")
            .. diagnosticGuidance(step) .. diagnosticDecision(step)
            .. (plan and plan.status and plan.status.unconfirmedQuestItems and " | quest items=unconfirmed" or "")
            .. diagnosticOutcomes(step)
            .. " | talent config=" .. (loadout and loadout.config and "readable" or "unknown")
            .. " | quest coverage=" .. (snapshot.questCoverage or "unknown")
            .. " | quest offer=" .. (snapshot.ordinaryOffers and next(snapshot.ordinaryOffers) and "observed" or "unknown")
            .. " | weekly window=" .. (snapshot.weeklyWindow and "readable" or "unknown")
            .. (snapshot.weeklyPickupState and " | weekly pickup=" .. snapshot.weeklyPickupState or "")
            .. (snapshot.weeklyLFGState and " | weekly LFG=" .. snapshot.weeklyLFGState or "")
            .. (view and view.weeklyLayout() or "")
            .. (snapshot.weeklySourceState and " | dungeon source=" .. snapshot.weeklySourceState or "")
            .. (state and state.prefs.sessionSeconds and (" | play window="
                .. (app.State.sessionRemaining(state, snapshot.serverTime) and "readable" or "unknown")) or "")
            .. (state and state.prefs.content == "pvp" and (" | PvP options="
                .. (snapshot.battleground and snapshot.battleground.status or "unknown")) or "")
            .. " | chain history=" .. (next(snapshot.completedQuests or {}) and "readable" or "unknown")
            .. " | position=" .. (app.Evidence.value(snapshot, "position") and "readable" or "unknown")
            .. (snapshot.positionIssue and " | position reason=" .. snapshot.positionIssue or "")
            .. (plan.status and plan.status.chargeState and " | hand-in charge=" .. plan.status.chargeState or "")
            .. (plan.status and plan.status.groupIdle and " | group guidance=outdoor wait" or "")
            .. (plan.status and plan.status.chargeRead and " | charge read=" .. plan.status.chargeRead or "")
            .. (plan.current and plan.current.chargeRead == "selected" and " | charge read=selected" or "")
            .. (snapshot.autoRetry and " | auto recheck=" .. snapshot.autoRetry or "")
            .. " | cash=" .. (app.Evidence.value(snapshot, "cash") and "readable" or "unknown")
            .. " | bind name=" .. (app.Evidence.value(snapshot, "bind") and "readable" or "unknown")
            .. " | bind position=" .. bindPosition
            .. " | hearth=" .. (app.Evidence.value(snapshot, "hearth") and "readable" or "unknown")
            .. (recall and " | Astral Recall=" .. (recall.ready == true and "ready"
                or recall.ready == false and "unavailable" or "unknown") or "")
            .. (class == app.Pack.mageTeleports.class and
                (" | mage travel=" .. (teleport and (teleport.casting and "casting" or "ready") or "unknown")) or "")
            .. (class == app.Pack.druidTeleport.class and
                (" | druid travel=" .. (moonglade and (moonglade.casting and "casting" or "ready") or "unknown")) or "")
            .. (snapshot.facts.tradeStanding and " | trade standing="
                .. (app.Evidence.value(snapshot, "tradeStanding") and "readable" or "unknown")
                .. " | favor=" .. (app.Evidence.value(snapshot, "tradeFavor") and "readable" or "unknown") or "")
            .. " | taxi=" .. (snapshot.taxi and "open flight map" or "unknown")
            .. " | world reads=" .. (snapshot.worldReads or "unknown")
            .. " | bag capacity=" .. (snapshot.smallestBag and "readable" or "unknown")
            .. " | quest equipment=" .. (snapshot.questGear and "observed" or "unknown")
            .. " | recipe view=" .. (snapshot.recipes and "open" or "unknown")
            .. (snapshot.legacyMilestone and (" | Legacy skill recipes=" .. (snapshot.skillRecipeCoverage or "unknown")) or "")
            .. " | merchant materials=" .. (snapshot.materialMerchant and "observed" or "unknown")
            .. " | " .. marketLabel .. "=" .. (market and (market.rows or market.quote) and "observed" or "unknown")
            .. " | sale invoice=" .. (snapshot.saleInvoice and "observed" or "unknown")
            .. (app.Raids.target(state) and (" | raid entrance=" .. (snapshot.raidApproach
                and (snapshot.raidApproach.point and "map pin" or "published approach") or "unknown")) or "")
            .. ((snapshot.raidInstance or app.Raids.target(state)) and
                (" | raid instance=" .. (snapshot.raidInstance and "confirmed" or "unconfirmed")
                    .. " | personal raid save=" .. (snapshot.raidSave
                        and (snapshot.raidSave.active and "active" or "none observed") or "unknown")
                    .. " | saved encounters=" .. (snapshot.raidSave and snapshot.raidSave.encounters
                        and "readable" or "unknown")) or "")
            .. (state and state.prefs.goal == "professions" and
                (" | profession slots=" .. (next(snapshot.professionSlots or {}) and "observed" or "unknown")
                    .. " | trainer step=" .. (snapshot.training and "matching offer" or "unknown")) or "")
        app.Guidance.diagnose("WhatNow diagnostic\n" .. (report:gsub(" | ", "\n")) .. performanceReport())
    elseif state then
        if command == "ingredient" then
            app.Professions.selectShopping(step, context, tonumber(arg), extra == "alternate")
        elseif command == "recipelearning" then
            app.Professions.selectRecipeLearning(step, context, arg, extra)
        elseif command == "nextlearningoption" then
            app.Professions.nextLearningOption(step, context, arg, extra)
        elseif command == "clearpatterndelivery" then
            app.Professions.clearPatternDelivery(step, state, context, tonumber(arg))
        elseif command == "nextskilloption" then
            app.Professions.nextSkillOption(step, context)
        elseif command == "approveenchant" and view.detailsVisible() then
            app.Enchanting.approve(step, context)
        elseif command == "nextskillbatch" and step and step.skillBatch and step.skillBatch.remaining == 0 then
            context.skillBatches[step.skillBatch.recipe] = nil
        elseif command == "pause" then
            if context.farm and not context.farm.target and not app.State.isPaused(state) then
                local finished = closeFarm()
                line(finished and "Recorded the local sample at pause."
                    or "Farm measurement ended at pause. The closing data was unavailable.")
            end
            app.State.togglePause(state)
            if app.State.isPaused(state) then
                context.questTiming, context.attunementHandoff, context.questApproach = nil, nil, nil
                context.tramTiming = nil
            end
        elseif command == "later" and step and not (step.finish or step.realLoot or step.gearPlanPinned) then
            state.later[step.key] = true
            app.State.releasePin(state, step.key)
        elseif command == "restore" then
            state.later = {}
        elseif command == "pin" and step and not (step.finish or step.repair or step.realLoot or step.gearHandPair or step.gearRecipeReview or step.trainerReview) then
            local key = step.realFunding or step.key
            if step.gearPlanPinned then
                app.GearPlan.change(state, snapshot, "pin", step.realFunding or step.gearAcquisition or step.key)
            elseif not app.State.releasePin(state, key) then
                state.pinned, state.undermineTarget = key, step.undermineQuote
                state.pinnedFarm = step.localFarm and { site = key, item = step.item } or nil
            end
        elseif command == "done" and step and step.manual then
            app.State.record(state, step.key, "manual",
                app.Journal.entry(step, app.Forever.read(GetServerTime), snapshot.dailyWindow))
            state.progress[step.key].manualPhase = step.phase
            state.lastManual = step.key
        elseif command == "undo" then
            app.State.undo(state)
        elseif command == "goal" and (arg == "auto" or arg == "quests" or arg == "dungeons" or arg == "unlocks"
            or arg == "reputation" or arg == "professions" or arg == "gear" or arg == "gold" or arg == "legacy") then
            if state.prefs.goal == "tier" then app.TierSets.clear(state) end
            if state.prefs.goal == "seedpod" then app.TierSets.selectSeed(state, snapshot, "clear") end
            if state.prefs.goal == "tierpattern" then app.TierSets.selectPattern(state, snapshot, "clear") end
            if state.prefs.goal == "skill" then app.Professions.chooseSkill(state, "clear") end
            state.prefs.goal = arg ~= "auto" and arg or nil
            if app.Finish.completed(state) then state.finish = nil end
        elseif command == "content" and (arg == "both" or arg == "pve" or arg == "pvp") then
            if arg == "pvp" and state.prefs.goal == "tier" then app.TierSets.clear(state) end
            if arg == "pvp" and state.prefs.goal == "seedpod" then app.TierSets.selectSeed(state, snapshot, "clear") end
            if arg == "pvp" and state.prefs.goal == "tierpattern" then app.TierSets.selectPattern(state, snapshot, "clear") end
            if arg == "pvp" and state.prefs.goal == "skill" then app.Professions.chooseSkill(state, "clear") end
            state.prefs.content = arg ~= "both" and arg or nil
        elseif command == "raid" then
            if app.Raids.select(state, arg) then
                if arg == "hyjal" and state.hyjalAccess == false then state.hyjalAccess = nil end
                if app.Finish.completed(state) then state.finish = nil end
            else
                line("Use /whatnow raid barrow, hyjal, onyxia or auto.")
            end
        elseif command == "hyjal" and (arg == "" or arg == "clear") then
            app.Hyjal.select(state, arg ~= "clear")
        elseif command == "buff" then
            if state.prefs.content == "pvp" and arg ~= "clear" then
                line("Choose PvE or Both to prepare a Blasted Lands consumable.")
            elseif not app.Blasted.select(state, arg == "" and "auto" or arg) then
                line("Use /whatnow buff auto, strength, stamina, agility, intellect, spirit or clear.")
            end
        elseif command == "key" then
            if app.Quests.selectKey(state, arg) then
                if arg ~= "clear" and app.Finish.completed(state) then state.finish = nil end
            else
                line("Use /whatnow key crescent, shadowforge or clear.")
            end
        elseif command == "group" and app.DungeonSets.confirm(context, snapshot, step, arg) then
            -- The confirmation applies to this dungeon and current party.
        elseif command == "group" and app.LegacyDungeons.confirm(context, state, snapshot, step, arg) then
            -- The confirmation applies to the selected Legacy dungeon and this roster.
        elseif command == "group" and arg == "access" and step and step.groupAccessKey
            and (app.Evidence.value(snapshot, "groupSize") or 0) > 1 then
            context.gearGroupAccess = step.groupAccessKey
        elseif command == "group" and step and step.quest
            and (arg == "ready" or (arg == "access" and step.entranceTarget))
            and step.groupConfirmation ~= false
            and (app.Evidence.value(snapshot, "groupSize") or 0) > 1 then
            context.groupQuest = step.quest
            context.groupOccurrence = step.key
            context.weeklyPartyItem = extra and extra == snapshot.weeklyPartyAction and extra.item or step.weeklyAutoItem
            context.groupEntrance = arg == "access" and step.entranceTarget or nil
            context.groupLoadout = app.Evidence.value(snapshot, "loadout")
            context.confirmedGroupSize = app.Evidence.value(snapshot, "groupSize")
            context.weeklyGate = nil
        elseif command == "group" and arg == "solo" then
            context.groupQuest, context.gearGroupAccess, context.setGroup = nil, nil, nil
            context.spelunkerGroup = nil
            context.spelunkerSolo = app.DungeonTiming.party()
            context.dungeonVisit = nil
        elseif command == "owner" and (arg == "auto" or arg == "whatnow" or arg == "other") then
            state.prefs.owner = arg ~= "auto" and arg or nil
        elseif command == "scale" and app.Evidence.finite(tonumber(arg)) then
            state.prefs.scale = math.max(0.8, math.min(tonumber(arg), 1.6))
        elseif command == "resume" and (arg == "on" or arg == "off") then
            app.State.setResume(state, arg == "on")
        elseif command == "position" then
            state.prefs.x, state.prefs.y = arg, extra
        elseif command == "detailsposition" and app.Evidence.finite(arg) and app.Evidence.finite(extra) then
            state.prefs.detailsX, state.prefs.detailsY = arg, extra
        elseif command == "arrow" then
            if arg == "reset" then
                state.prefs.arrowX, state.prefs.arrowY = nil, nil
            elseif app.Evidence.finite(arg) and app.Evidence.finite(extra) then
                state.prefs.arrowX, state.prefs.arrowY = arg, extra
            end
        elseif command == "bind" then
            local point = app.Evidence.value(snapshot, "position")
            local bind = app.Evidence.value(snapshot, "bind")
            if point and bind then home = { point = point, bind = bind, origin = "manual" } end
        elseif command == "hearth" and (arg == "save" or arg == "auto") then
            state.prefs.saveHearth = arg == "save"
        elseif command == "finish" and (arg == "bind" or arg == "bind next" or arg == "here" or arg == "now" or arg == "auto") then
            if arg == "bind" or arg == "bind next" or arg == "here" then
                if not inWorld then return end
                context.finishChoosing = arg == "bind next"
                refresh()
                context.finishChoosing = nil
                step = plan.current
            end
            if not app.Finish.choose(state, snapshot, step, arg, plan.next) then
                if arg == "bind next" then
                    line("Choose two solo quests with readable, ready hand-ins in your current plan.")
                else
                    line(arg == "here" and "Choose a finish at a readable outdoor location."
                        or "Choose a finish with /whatnow finish bind or /whatnow finish here first.")
                end
            end
        elseif command == "flightbudget" and (arg == "auto" or app.Evidence.integer(tonumber(arg))) then
            app.Budget.replace(state, tonumber(arg))
        elseif command == "flightpercent" and app.Evidence.integer(tonumber(arg)) and tonumber(arg) <= 100 then
            state.prefs.flightPercent = tonumber(arg)
        elseif command == "reserve" and app.Evidence.integer(tonumber(arg)) then
            state.prefs.cashReserve = tonumber(arg)
        elseif command == "session" and arg == "" then
            playTimePending = true
            openPlayTime()
            return
        elseif command == "session" and (arg == "auto" or arg == "skip" or within(tonumber(arg), 1, 600)) then
            playTimePending = false
            if playTimePrompt then playTimePrompt.hide() end
            if context.farm and context.farm.target then refresh() end
            local seconds = tonumber(arg) and tonumber(arg) * 60 or nil
            if not seconds then activePlayWindow = nil end
            app.State.setSessionTime(state, seconds, seconds and app.Forever.read(GetServerTime))
        elseif command == "role" and (arg == "auto" or arg == "tank" or arg == "healer" or arg == "damage") then
            local role = arg ~= "auto" and arg or nil
            if role ~= state.prefs.role then context.groupQuest, context.setGroup, context.dungeonVisit = nil, nil, nil end
            state.prefs.role = role
        elseif command == "gearbudget" and (arg == "auto" or app.Evidence.integer(tonumber(arg))) then
            state.prefs.gearBudget = tonumber(arg)
        elseif command == "trainingbudget" and (arg == "auto" or app.Evidence.integer(tonumber(arg))) then
            state.prefs.trainingBudget = tonumber(arg)
        elseif command == "materialbudget" and (arg == "auto" or app.Evidence.integer(tonumber(arg))) then
            state.prefs.materialBudget = tonumber(arg)
        elseif command == "skill" then
            local option, rank = arg:match("^(%a+)%s+(%d+)$")
            if app.Professions.chooseSkill(state, option or arg, tonumber(rank) or 300) then
                if arg ~= "clear" and app.Finish.completed(state) then state.finish = nil end
            else
                line("Choose a Skill goal in PvE or Both. Use /whatnow skill tailoring 225 to set a rank or /whatnow skill clear to stop.")
            end
        elseif command == "profession" and (arg == "auto" or app.Professions.choices[arg]) then
            state.prefs.goal = "professions"
            state.prefs.professionFocus = arg ~= "auto" and arg or nil
        elseif command == "compare" then
            local ref, linkedID = app.Gear.itemReference(arg)
            local item = linkedID or tonumber(arg)
            if arg:lower() == "clear" then
                state.prefs.compareItem, state.prefs.compareRef = nil, nil
            elseif within(item, 1, 99999999) then
                state.prefs.compareItem, state.prefs.compareRef = item, ref
                state.prefs.goal = "gear"
            else
                line("Use /whatnow compare followed by an item ID or a carried item link.")
            end
        elseif command == "seek" then
            if app.Gear.chooseLoot(state, arg) then
                if arg ~= "clear" and app.Finish.completed(state) then state.finish = nil end
            else
                line("Choose a Gear target in Settings, or use /whatnow seek followed by its item ID.")
            end
        elseif command == "followset" then
            if app.DungeonSets.select(state, snapshot, arg) then
                if app.Finish.completed(state) then state.finish = nil end
            else
                line("Open /whatnow sets to follow a piece or a set upgrade with PvE or Both selected.")
            end
        elseif command == "followtier" then
            if app.TierSets.select(state, snapshot, arg) then
                if arg ~= "clear" and app.Finish.completed(state) then state.finish = nil end
            else
                line("Open /whatnow tier and choose a missing piece with a known token source or exchange. Choose PvE or Both.")
            end
        elseif command == "followseed" then
            if app.TierSets.selectSeed(state, snapshot, arg) then
                if arg ~= "clear" and app.Finish.completed(state) then state.finish = nil end
            else
                line("Choose PvE or Both and review the Seed Pod in the crafted Tier 1 Journal.")
            end
        elseif command == "followartisan" then
            context.craftRequest = true
            refresh()
            context.craftRequest = nil
            if app.TierSets.requestCraft(state, snapshot, arg) then
                if app.Finish.completed(state) then state.finish = nil end
            else
                line("Choose a missing crafted piece in /whatnow tier and select its learned recipe in your own profession window.")
            end
        elseif command == "followpattern" then
            if app.TierSets.selectPattern(state, snapshot, arg) then
                if arg ~= "clear" and app.Finish.completed(state) then state.finish = nil end
            else
                line("Choose a missing piece in the Crafted Tier 1 Journal and confirm the required profession at 300.")
            end
        elseif command == "cenarion" then
            if app.Cenarion.request(state, snapshot, arg) then
                if app.Finish.completed(state) then state.finish = nil end
            else
                line("Choose a Cenarion gear recipe for a learned profession in Settings under Stock. Use PvE or Both.")
            end
        elseif command == "craft" and arg == "clear" then
            if state.prefs.goal == "professions" and state.craft and state.craft.artisanReturn ~= nil then
                state.prefs.goal = state.craft.artisanReturn or nil
            end
            state.craft = nil
        elseif command == "craft" then
            local input, quantity = arg:match("^(.-)%s+(%d+)$")
            quantity = tonumber(quantity)
            if input and input ~= "" and within(quantity, 1, 10) then
                context.craftRequest = true
                refresh()
                context.craftRequest = nil
            end
            local recipe = app.Professions.recipeForRequest(input, snapshot.selectedRecipe)
            if extra == "stock" and recipe and not (snapshot.recipes and snapshot.recipes[recipe.id]) then
                line("Open your own profession window to confirm this recipe.")
            elseif not recipe or not app.Professions.request(state, snapshot, recipe.id, quantity) then
                line("Choose a verified recipe in Settings or use its ID with 1–10 additional items.")
            end
        elseif command == "keep" then
            local item, quantity = arg:match("^(%d+)%s+(%d+)$")
            item, quantity = tonumber(item), tonumber(quantity)
            if within(item, 1, 99999999) and within(quantity, 0, 999999) then
                state.prefs.materialReserve = state.prefs.materialReserve or {}
                state.prefs.materialReserve[item] = quantity > 0 and quantity or nil
            end
        elseif command == "farm" then
            local target, minutes, chosenItem = arg:match("^start%s+(%d+)%s+(%d+)%s+(%d+)$")
            if not target then target, minutes = arg:match("^start%s+(%d+)%s+(%d+)$") end
            target, minutes = tonumber(target), tonumber(minutes)
            local item = tonumber(chosenItem)
            if arg == "start" or (within(target, 1, 999999) and within(minutes, 1, 600)
                and (not chosenItem or (item and app.Economy.byItem[item]))) then
                startFarm(target, minutes, item)
            elseif arg == "clear" then
                context.farmReview = nil
            elseif arg == "stop" then
                local finished = closeFarm()
                line(finished and "Recorded the local sample."
                    or context.farmReview and "The timed run has ended." or "The sample could not be compared.")
            elseif arg == "settle" or arg:match("^settle%s") then
                if context.mail then context.mail.farmSettlement = nil end
                refresh()
                local review, reason = app.Economy.farmSettlement(state, snapshot, arg:sub(7))
                if review then
                    context.mail.farmSettlement = { invoice = snapshot.saleInvoice, reason = review }
                    if not view.detailsVisible() then view.toggle("details") end
                else
                    line(reason)
                end
            else
                line("Use /whatnow farm start, /whatnow farm start 12 5 for a timed target, or /whatnow farm stop."
                    .. " Add a supported item ID after minutes to choose the material.")
            end
        elseif command == "fare" and (arg == "paid" or arg == "release") then
            refresh()
            if app.Evidence.value(snapshot, "flying") ~= false then
                line("Wait until WhatNow can confirm you are off the flight.")
                return
            end
            local ledger = state.flight
            local trip = ledger and ledger.pending
            if not app.Budget.reconcile(state, arg == "paid") then return end
            lastFlightReport = flightReport(ledger, trip, arg == "paid" and "manual paid" or "manual release")
        else
            line("Use /whatnow for details or /whatnow settings for controls.")
        end
        refresh()
        return
    end
    local forecastRecheck = view.render(plan, state, snapshot)
    if forecastRecheck and (not cooldownCheck or forecastRecheck < cooldownCheck.at) then watchRecheck(forecastRecheck) end
end

openPlayTime = function()
    if not (state and canGuide() and snapshot.compatible) or app.Forever.travelState() ~= false then return end
    playTimePending = false
    playTimePrompt = playTimePrompt or app.Guidance.createPlayTime(function(value)
        if not canGuide() or app.Forever.travelState() ~= false then return end
        if value == "resume" then
            if not app.State.resumeSession(state, app.Forever.read(GetServerTime)) then
                line("Your remaining play time is unavailable.")
                return
            end
            refresh()
            return true
        elseif value == "new" then
            app.State.setSessionTime(state)
            playTimePrompt.hide()
            playTimePending = true
            refresh()
            return
        end
        dispatch("session", value)
        return true
    end)
    local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
    if remaining == 0 then
        activePlayWindow = nil
        if playTimePrompt.visible() then playTimePrompt.expire() end
    end
    playTimePrompt.show(state.prefs.sessionSeconds ~= nil, remaining,
        app.State.sessionToResume(state))
end

local function suspendPlayTime()
    if playTimePrompt and playTimePrompt.visible() then
        playTimePrompt.hide()
        playTimePending = true
    end
end

refresh = function()
    if not (canGuide() and view) then return end
    local sample = performanceSample
    local started = sample and performanceTime(sample)
    scheduled = false
    revision = revision + 1
    context.flightHistory = state and type(state.flightSamples) == "table" and #state.flightSamples > 0
    context.hearthHistory = state and state.hearthSamples and home ~= nil
    context.questStopContinuation = state and (state.handInContinuation ~= nil or state.pickupContinuation ~= nil)
    context.battlegroundHistory = state and type(state.battlegroundSamples) == "table" and #state.battlegroundSamples > 0
    context.dungeonHistory = state and type(state.dungeonSamples) == "table" and #state.dungeonSamples > 0
    context.questTimingHistory = state and type(state.questTimingSamples) == "table"
    context.attunementHandoffHistory = state and type(state.attunementHandoffSamples) == "table"
    context.finishTiming = context.finishChoosing or app.Finish.hasPair(state)
    context.hyjalTrip = app.Hyjal.enabled(state)
    context.blastedChoice = state and state.blastedBuff
    context.fishingSkill = app.Professions.skillChoice(state) == app.Pack.fishingSkill
    context.skillSettings = view.settingsVisible()
    context.savedPvpGiverEmpty = state and state.pvpGiverEmpty
    context.autoPlayWindow = state and state.playWindow
    context.pinnedQuestOffer = state and tonumber((state.pinned or ""):match("^quest%-offer:(%d+)$"))
    snapshot = app.Forever.capture(revision, state and state.prefs or {}, context, home)
    snapshot.playerMoving = playerMoving
    -- A move can become visible before BAG_UPDATE_DELAYED. Forget only the
    -- active item's lookup, so recovery locates it once on a safe snapshot.
    if plan and plan.current and plan.current.bagLocation and snapshot.worldReads ~= "enabled" then
        if plan.current.gearCarried then context.carriedGearLocations = nil end
        if plan.current.bagAction then context.localItemSlot = nil end
    end
    app.Timing.observeQuestProgress(context, snapshot)
    if state and snapshot.pvpGiverEmptyUpdate ~= nil then state.pvpGiverEmpty = snapshot.pvpGiverEmptyUpdate or nil end
    if state then app.DungeonTiming.arrive(state, context, snapshot) end
    if state and (snapshot.ordinaryOffers or snapshot.hyjalRaidOffer or snapshot.hyjalRaidHandIn
        or snapshot.writOffer or snapshot.attunementQuestPane or snapshot.collectionRequirements
        or snapshot.wristDialogue or snapshot.setDialogue
        or (snapshot.timbermaw and snapshot.timbermaw.panel) or (snapshot.argentDawn and snapshot.argentDawn.panel)
        or (snapshot.barkskin and snapshot.barkskin.panel) or (snapshot.hyjalAccess and snapshot.hyjalAccess.panel)
        or (snapshot.twilight and snapshot.twilight.panel) or (snapshot.unstableMagic and snapshot.unstableMagic.panel)
        or (snapshot.blastedBuff and snapshot.blastedBuff.panel)) then
        app.Forever.watchQuestPanes(schedule)
    end
    context.reviewRecipeLearning = view.detailsVisible() or context.recipeLearning ~= nil
    local skill = app.Professions.skillChoice(state)
    app.Enchanting.watchForm(context, context.trade and skill and skill.skill == app.Enchanting.skill, schedule)
    local candidates = {}
    local transitArrival, departed
    local marketReview, saleReview, pendingFinish, currentHome
    if state then
        local legacyStart = app.Finish.hasPair(state) and state.finish.startedAt
        if snapshot.compatible then app.State.observeSessionTime(state, snapshot.serverTime, legacyStart) end
        app.Auction.capture(snapshot, state, context, schedule)
        app.Mail.capture(snapshot, state, context, schedule)
        app.Character.capture(snapshot, state, context)
        local reviewingGear = view.gearPlanVisible()
        local raidGear = (reviewingGear or state.prefs.goal == "gear") and app.GearPlan.focus(state, snapshot) == "raid"
        local pvpGear = state.prefs.goal == "gear" and app.GearPlan.focus(state, snapshot) == "pvp"
        if pvpGear then app.Forever.captureGearPvP(snapshot, state.prefs, context, home) end
        local autoEquipment = not state.prefs.goal and snapshot.carriedEquipment and #snapshot.carriedEquipment > 0
        if view.settingsVisible() or view.tierVisible() or reviewingGear or raidGear or autoEquipment then
            app.Character.captureTalentProfile(snapshot)
        end
        app.Cenarion.capture(state, snapshot, context)
        app.Writs.capture(snapshot, state, context, view.writsVisible())
        app.DungeonSets.capture(state, snapshot, context, view.setsVisible() or reviewingGear)
        local tierVisible = view.tierVisible()
        app.TierSets.capture(state, snapshot, context, tierVisible or raidGear, raidGear and not tierVisible)
        app.Bank.capture(snapshot, state, context, schedule)
        app.PvPRewards.observeFlightAcquisition(state, snapshot)
        local tier = snapshot.tierPursuit
        if tier and tier.profile and tier.counts then app.Forever.captureSetParty(snapshot, true) end
        app.RaidInfo.capture(state, snapshot, context, tier and tier.raidKey)
        app.Quests.reconcileHandIns(state, snapshot)
        local E = app.Evidence
        local position = E.value(snapshot, "position")
        local flight, attempt = state.flight, context.flightAttempt
        if flight and not snapshot.taxiOpen then flight.reservation = nil end
        local pending = flight and flight.pending
        local selected = pending and attempt and attempt.trip == pending
        local refused = selected and context.taxiRefusal == pending and attempt.session == context.taxiSession
        context.taxiRefusal = nil
        if app.Budget.observe(flight, E.value(snapshot, "flying"), position, E.value(snapshot, "cash"), selected, refused) then
            lastFlightReport = " | tracked flight=refused"
            context.flightTiming = nil
        elseif pending and not flight.pending and pending.arrived then
            lastFlightReport = flightReport(flight, pending)
        end
        if not (selected and flight.pending == pending) then context.flightAttempt = nil end
        local flightArrival, flightGoal = app.Timing.observeFlight(state, context, snapshot)
        local learnedHome, hearthArrival, hearthGoal = app.Timing.observeHearth(state, context, snapshot, home)
        home = learnedHome or home
        if flightArrival then
            transitArrival, departed = flightArrival, flightGoal
        else
            transitArrival, departed = hearthArrival, hearthGoal
        end
        app.FarmTravel.observeApproach(state, snapshot, context, transitArrival)
        local tramArrival, tramGoal = app.Timing.observeTram(state, context, snapshot, plan and plan.current, transitArrival)
        if tramArrival then transitArrival, departed = tramArrival, tramGoal end
        local changed
        currentHome, changed = app.Timing.currentHearthHome(home, snapshot)
        if changed then home = nil end
        local reviewingLegacy = view.legacyVisible()
        app.Legacy.observe(snapshot, context, reviewingLegacy)
        app.LegacyDungeons.recordCredit(state, snapshot)
        app.Reputation.observeArgentHandIn(state, snapshot, context)
        app.Reputation.observeMoteHandIn(state, snapshot, context)
        app.Twilight.observe(state, snapshot, context)
        app.Barkskin.observe(state, snapshot, context)
        app.Hyjal.observe(state, snapshot, context)
        app.Blasted.observe(state, snapshot, context)
        candidates = app.Quests.candidates(state, snapshot, currentHome)
        local barkskin = app.Barkskin.candidate(state, snapshot, context)
        if barkskin then candidates[#candidates + 1] = barkskin end
        local hyjal = app.Hyjal.candidate(state, snapshot, currentHome)
        if hyjal then candidates[#candidates + 1] = hyjal end
        local buff = app.Blasted.candidate(state, snapshot)
        if buff then candidates[#candidates + 1] = buff end
        local raidQuest = app.Raids.hyjalQuest(state, snapshot)
        if raidQuest then candidates[#candidates + 1] = raidQuest end
        app.Quests.observeCollection(state, snapshot, context)
        app.Quests.reserveHandIns(candidates, state, snapshot, context.questCollections)
        app.Economy.observeAutoFarm(state, snapshot, context)
        local raid = app.Raids.candidate(state, snapshot)
        if raid then candidates[#candidates + 1] = raid end
        local farm = context.farm
        if farm then
            local searchDistance = farm.searchPoint and app.Routes.distance(position, farm.searchPoint)
            local leftSite = position and (position.map ~= farm.map or (farm.subzone and
                ((not (farm.wholeMap or farm.searchPoint) and snapshot.subzone ~= farm.subzone)
                    or E.value(snapshot, "gameMode") ~= farm.mode
                    or E.value(snapshot, "faction") ~= farm.faction)))
            if farm.searchPoint then
                local area = app.Economy.materialArea(snapshot, farm.item, true)
                leftSite = leftSite or not searchDistance or searchDistance > app.Routes.serviceRange
                    or not area or area.id ~= farm.site
            end
            if leftSite or E.value(snapshot, "flying") == true then farm.interrupted = true end
            if farm.target then
                if state.prefs.goal ~= "gold" or state.prefs.content == "pvp" then
                    context.farm = nil
                else
                    context.farmReview, snapshot.farmGain = app.Economy.checkFarm(state, snapshot, farm)
                    if context.farmReview then context.farm = nil end
                end
                snapshot.farmActive = context.farm ~= nil
                snapshot.timedFarm = context.farm
            end
        end
        app.Merchant.capture(snapshot, state, context)
        local farmReview = context.farmReview
        if farmReview and farmReview.bagLimited and (snapshot.goldBagRoom == true
            or (snapshot.herbRoom or {})[farmReview.item] or (snapshot.miningRoom or {})[farmReview.item]) then
            context.farmReview = nil
        end
        if state.prefs.goal == "gold" then snapshot.farmReview = context.farmReview end
        local profession = app.Professions.candidate(state, snapshot, context)
        if profession then candidates[#candidates + 1] = profession end
        local transmute = app.Professions.transmuteCandidate(state, snapshot)
        if transmute then candidates[#candidates + 1] = transmute end
        local salt = app.Professions.saltCandidate(state, snapshot)
        if salt then candidates[#candidates + 1] = salt end
        local study = app.Professions.studyCandidate(state, snapshot)
        if study then candidates[#candidates + 1] = study end
        local fishing = app.FishingTournament.candidate(state, snapshot, context)
        if fishing then candidates[#candidates + 1] = fishing end
        local faire = app.Darkmoon.candidate(state, snapshot, context)
        if faire then candidates[#candidates + 1] = faire end
        local economy = app.Economy.candidate(state, snapshot)
        if economy then candidates[#candidates + 1] = economy end
        saleReview = app.Economy.saleReview(state, snapshot)
        if saleReview then candidates[#candidates + 1] = saleReview end
        if not (context.merchant or context.auction or context.mail or context.playerTrade or context.trainer
            or snapshot.questDialogue or app.Bank.isOpen()) then
            local farmTravel = app.FarmTravel.candidate(state, snapshot, currentHome, economy)
            if farmTravel then candidates[#candidates + 1] = farmTravel end
        end
        marketReview = app.Economy.marketReview(state, snapshot)
        if marketReview then candidates[#candidates + 1] = marketReview end
        app.Gear.candidates(state, snapshot, candidates, reviewingGear)
        local setStep = app.DungeonSets.candidate(state, snapshot)
        if setStep then candidates[#candidates + 1] = setStep end
        app.DungeonSets.gearCandidates(state, snapshot, candidates, reviewingGear)
        local tierStep = app.TierSets.candidate(state, snapshot)
        if tierStep then candidates[#candidates + 1] = tierStep end
        if raidGear then app.TierSets.gearCandidates(state, snapshot, candidates) end
        local legacyDungeon = app.LegacyDungeons.candidate(state, snapshot, context)
        if legacyDungeon then candidates[#candidates + 1] = legacyDungeon end
        if state.prefs.content or state.prefs.sessionSeconds or state.prefs.goal == "seedpod" or state.prefs.goal == "tierpattern" then
            app.Forever.captureQuestContent(candidates)
        end
        local seed = app.TierSets.seedCandidate(state, snapshot, candidates)
        if seed then candidates[#candidates + 1] = seed end
        local pattern = app.TierSets.patternCandidate(state, snapshot, candidates)
        if pattern then candidates[#candidates + 1] = pattern end
        for _, step in ipairs(candidates) do
            if step.pvpJourney and (step.battleground or step.battlegroundMap or step.inQueue) then
                app.Timing.describeBattleground(state, snapshot, context, step)
            end
            if step.dungeonVisit then app.DungeonTiming.describe(state, snapshot, step) end
            if step.timingKind and (context.questTimingHistory or (context.questTiming and context.questTiming[step.quest])) then
                app.Timing.describeQuest(state, snapshot, step, context)
            end
        end
        app.DailyReals.describeSetRoutes(snapshot, candidates)
        local realLoot = app.DailyReals.lootCandidate(state, snapshot)
        if realLoot then candidates[#candidates + 1] = realLoot end
        app.Gear.followPinnedReal(state, snapshot, candidates)
        app.Gear.followPinnedCoin(state, snapshot, candidates)
        local pvpReward = app.PvPRewards.observe(state, snapshot, context, currentHome)
        local armor, pursuit = app.PvPArmor.candidate(state, snapshot, context)
        local seal, epic
        if not (pvpReward or pursuit) then seal, epic = app.PvPArmor.epicCandidate(state, snapshot, context) end
        local armorProgress = epic and (epic.rankOpen or epic.needsHonor)
        local weapon, weaponProgress = app.PvPWeapons.candidate(state, snapshot, context,
            not (pvpReward or pursuit or armor or seal or armorProgress))
        local legacyPvP = app.Legacy.pvpOpportunities(state, snapshot)
        local panel = state.prefs.sessionSeconds and context.battlegroundPanel
        local liveBattleground = snapshot.battleground and snapshot.battleground.status ~= "available"
        local preferred, checkBattlemaster, visit
        if not liveBattleground then
            if pursuit then
                preferred, checkBattlemaster = app.PvPArmor.queue(snapshot, pursuit)
            else
                local target = pvpReward or weaponProgress or epic
                preferred, checkBattlemaster = app.PvPRewards.preferredQueue(snapshot, target, panel)
                if context.battlegroundHistory and not (context.battlefieldVisible or checkBattlemaster or legacyPvP) then
                    visit = app.Planner.battlemasterVisit(state, snapshot, target, preferred)
                    if visit then preferred, checkBattlemaster = nil, visit.stop end
                end
                if not (preferred or checkBattlemaster) then
                    preferred, checkBattlemaster = app.Legacy.preferredPvPQueue(snapshot, legacyPvP, panel)
                end
            end
        end
        local awaitingQueue = not liveBattleground and pursuit and not (preferred or checkBattlemaster)
        if not (liveBattleground or awaitingQueue) and panel and not (preferred or checkBattlemaster) and snapshot.battlegroundOffers then
            local stop = snapshot.battlemasters and snapshot.battlemasters[panel]
            if stop and stop.distance <= app.Routes.arrivalRange then
                preferred = snapshot.battlegroundOffers[panel] or nil
            end
        end
        local battleground = not awaitingQueue and app.Planner.battleground(snapshot,
            pvpGear and "pvp" or state.prefs.content, preferred, checkBattlemaster)
        if battleground then
            local observed = snapshot.battleground
            if state.prefs.goal == "legacy" and observed and observed.status ~= "available" then
                battleground.progressionGoal = "legacy"
            elseif pvpGear and observed and observed.status ~= "available" then
                battleground.progressionGoal = "gear"
            end
            app.Legacy.describeBattleground(snapshot, legacyPvP, battleground)
            if visit then app.Planner.describeVisit(battleground, visit)
            else app.Timing.describeBattleground(state, snapshot, context, battleground) end
            candidates[#candidates + 1] = battleground
        end
        app.Legacy.candidates(state, snapshot, candidates, reviewingLegacy, context)
        app.PvPArmor.describeProgress(candidates, pursuit)
        app.PvPRewards.candidates(state, snapshot, pvpReward, candidates)
        app.PvPRewards.describeProgress(candidates, weaponProgress or epic)
        if armor then candidates[#candidates + 1] = armor end
        if seal then candidates[#candidates + 1] = seal end
        if weapon then candidates[#candidates + 1] = weapon end
        local finish
        finish, pendingFinish = app.Finish.candidate(state, snapshot, currentHome)
        if finish then candidates[#candidates + 1] = finish end
    end
    if state and app.Evidence.value(snapshot, "unsafe") == false then
        candidates = app.GearPlan.prepare(state, snapshot, candidates, view.gearPlanVisible())
        app.Timing.continueQuestStops(state, snapshot, candidates, departed, transitArrival)
        if state.prefs.sessionSeconds or view.detailsVisible() then
            snapshot.dungeonRemainder = app.DungeonTiming.describeRemaining(state, snapshot, context, playerMoving)
        end
    end
    plan = app.Planner.plan(state, snapshot, candidates, plan, pendingFinish, currentHome)
    if app.Finish.arrive(state, snapshot, plan.current) then
        plan = app.Planner.plan(state, snapshot, {})
    elseif pendingFinish then
        app.Finish.update(state, snapshot, plan, pendingFinish, currentHome, candidates)
    end
    if marketReview and plan.current and plan.current.goal == "gold" and plan.current ~= marketReview then
        plan.marketComparison = marketReview.reason
    end
    if saleReview and saleReview.pendingSale and plan.current and plan.current.goal == "gold"
        and plan.current ~= saleReview and not state.later[saleReview.key] then
        plan.saleNote = saleReview.reason
    end
    local committed = app.Planner.commit(state, plan, revision)
    if plan.current then
        local label = plan.current.label
        local needsShopping = label == "Gather craft materials" and state.prefs.sessionSeconds == nil
        local skillBank = plan.current.skillBatch and (label == "Gather craft materials" or label == "Check material cost"
            or label == "Open profession" or label == "Open Leatherworking" or label == "Craft recipe")
            and app.Bank.isOpen()
        if view.detailsVisible() or context.recipeShopping or needsShopping or skillBank then
            app.Professions.describeRecipe(plan.current, state, snapshot, context.recipeShopping)
        end
        if not pendingFinish and not (state.flight and state.flight.pending)
            and not app.Professions.guideRecipeLearning(plan.current, context, snapshot, schedule) then
            local card = skillBank and plan.current.recipeCard
            local bank = card and app.Bank.skillMaterials(card.reagents, schedule)
            if not app.Professions.guideSkillBank(plan.current, bank) then
                app.Professions.shoppingGuidance(plan, context, snapshot, state)
            end
        end
        if committed then
            app.Quests.trackCurrentHandIn(state, snapshot, plan.current)
            app.Blasted.track(state, plan.current)
            if plan.current.setItem then context.setPending = plan.current.setItem end
            if plan.current.vendorGearItem then state.vendorGearItem = plan.current.vendorGearItem end
            local offer = plan.current.undermineGearOffer
            if offer then
                state.undermineGearItems = state.undermineGearItems or {}
                state.undermineGearItems[offer.id] = { reference = app.Gear.itemReference(offer.link), slot = offer.slot }
            end
            if plan.current.pvpArmorItem then state.pvpArmorItem = plan.current.pvpArmorItem end
            if plan.current.pvpArmorPlan then state.pvpArmorTarget = plan.current.pvpArmorPlan end
        end
        app.Character.captureMageTeleport(snapshot, state, plan.current.point)
        app.Character.captureDruidTeleport(snapshot, plan.current.point)
        -- Preserve the objective before routing adds a temporary travel instruction.
        plan.objectiveLabel, plan.objectiveDestination = plan.current.label, plan.current.destination
        plan.objectiveKey = plan.current.key
        if not plan.current.giverFlightNode then
            app.FlightNetwork.priceApproaches(state, plan, snapshot)
            app.Forever.captureFlightApproach(snapshot, plan.current.point, plan.current.journeyReturn,
                state.prefs.sessionSeconds ~= nil or plan.handInTravelLimit ~= nil
                    or (plan.itinerary and plan.itinerary.secondResetLimit ~= nil))
        end
    end
    local routeUnconfirmed = app.Routes.guidance(state, plan, snapshot, currentHome)
    -- Local guidance can also change the label on a direct walk. Only
    -- replace a separate travel leg with the objective behind it.
    local routed = plan.current
    plan.travelLeg = not routeUnconfirmed and routed and routed.point and routed.approachPoint ~= routed.point
        and not (routed.questCheck or routed.mapMarker or routed.flightBlocked)
        and (routed.farmTravel ~= nil or routed.label ~= plan.objectiveLabel)
    if routeUnconfirmed and app.Forever.weeklyFallback(snapshot, state.prefs, plan.current) then
        routeUnconfirmed = false
    end
    if committed and not routeUnconfirmed and plan.current and plan.current.farmTravel then
        state.farmTravel = plan.current.farmTravel
    elseif committed and not routeUnconfirmed and ((plan.runReturn and plan.runReturn.farm) or plan.delivery) then
        app.FarmTravel.withdraw(state, snapshot)
    end
    if routeUnconfirmed or (plan.current and plan.current.questCheck) then
        local localPlan = app.Planner.localQuest(state, snapshot, candidates, plan)
        if localPlan then
            -- Keep the saved focus and flight intent during a temporary local step.
            localPlan.dungeonObservation = plan.dungeonObservation
            plan = localPlan
            if committed and plan.current then app.Quests.trackCurrentHandIn(state, snapshot, plan.current) end
        end
    end
    local current = plan.current
    observeRecovery(current)
    if state and snapshot.worldReads == "enabled" then
        if lastRewardKey and not firstAfterReward then
            firstAfterReward = not current and "no task"
                or current.key == lastRewardKey and "same occurrence" or ("other task (" .. activityKind(current) .. ")")
        end
        app.Journal.observeQuests(state, snapshot, current)
    end
    if state then app.Timing.observeQuestApproach(state, context, snapshot, current, departed, transitArrival) end
    if plan.status and (plan.status.label == "Check PvP options" or plan.status.label == "Check match time") then
        plan.status.pvpMilestone = snapshot.pvpMilestone
    end
    if snapshot.farmReview and not (current and current.farmReview) then plan.farmNote = snapshot.farmReview.reason end
    plan.farmSettlement = snapshot.farmSettlement
    plan.merchantNote = app.Economy.merchantNote(state, snapshot)
    app.Quests.decorateCollection(current, snapshot, context.questCollections)
    app.Quests.describeUnlock(current)
    local recovery = recoveryRecheck()
    local retry = idleRecheck() or recovery
    app.Planner.describeQuest(plan, snapshot)
    local taskRecheck = current and (current.questRecheckAt or current.recipeRecheckAt or current.raidRecheckAt
        or current.fishingSkillRecheckAt or current.enchantRecheckAt)
        or (plan.status and plan.status.raidRecheckAt)
    local recheck = plan.hearthRecheckAt
    if retry and (not recheck or retry < recheck) then recheck = retry end
    if snapshot.hearthArrivalRecheck then
        recheck = math.min(recheck or math.huge, snapshot.hearthArrivalRecheck)
    end
    if taskRecheck and (not recheck or taskRecheck < recheck) then recheck = taskRecheck end
    local attunementRecheck = current and current.attunementForecast and current.attunementForecast.recheckAt
    if attunementRecheck and (not recheck or attunementRecheck < recheck) then recheck = attunementRecheck end
    local travelRecheck = current and current.travelRecheckAt
    if plan.travelEvidenceExpiresAt and app.Evidence.finite(snapshot.observedAt) and app.Evidence.integer(snapshot.serverTime) then
        local evidenceRecheck = snapshot.observedAt + plan.travelEvidenceExpiresAt - snapshot.serverTime
        travelRecheck = math.min(travelRecheck or evidenceRecheck, evidenceRecheck)
    end
    if travelRecheck and (not recheck or travelRecheck < recheck) then recheck = travelRecheck end
    local endOfSession = plan.sessionRecheckAt
    if endOfSession and (not recheck or endOfSession < recheck) then recheck = endOfSession end
    local endOfFarm = snapshot.timedFarm and snapshot.timedFarm.endsAt
    if endOfFarm and (not recheck or endOfFarm < recheck) then recheck = endOfFarm end
    local farmComparison = snapshot.farmComparisonRecheck
    if farmComparison and (not recheck or farmComparison < recheck) then recheck = farmComparison end
    local weeklyGiverRecheck = snapshot.weeklyGiverRecheck
    if weeklyGiverRecheck and (not recheck or weeklyGiverRecheck < recheck) then recheck = weeklyGiverRecheck end
    local pvpGiverRecheck = snapshot.pvpGiverRecheck
    if pvpGiverRecheck and (not recheck or pvpGiverRecheck < recheck) then recheck = pvpGiverRecheck end
    local dailyRecheck = snapshot.dailyWindow and snapshot.dailyWindow.recheckAt
    if dailyRecheck and (not recheck or dailyRecheck < recheck) then recheck = dailyRecheck end
    local merchantRecheck = snapshot.merchantRecheckAt
    if merchantRecheck and (not recheck or merchantRecheck < recheck) then recheck = merchantRecheck end
    local studyRecheck = snapshot.studyRecheckAt
    if studyRecheck and (not recheck or studyRecheck < recheck) then recheck = studyRecheck end
    local transmuteRecheck = snapshot.transmuteRecheckAt
    if transmuteRecheck and (not recheck or transmuteRecheck < recheck) then recheck = transmuteRecheck end
    local saltRecheck = snapshot.saltRecheckAt
    if saltRecheck and (not recheck or saltRecheck < recheck) then recheck = saltRecheck end
    local fishingRecheck = snapshot.fishingRecheckAt
    if fishingRecheck and (not recheck or fishingRecheck < recheck) then recheck = fishingRecheck end
    local darkmoonRecheck = snapshot.darkmoonRecheckAt
    if darkmoonRecheck and (not recheck or darkmoonRecheck < recheck) then recheck = darkmoonRecheck end
    local gearRecheck = snapshot.gearPlan and snapshot.gearPlan.recheckAt
    if gearRecheck and (not recheck or gearRecheck < recheck) then recheck = gearRecheck end
    if state and view.legacyVisible() then app.LegacyPerks.observe(state, snapshot, current) end
    if state then app.DungeonTiming.arm(state, context, snapshot, current, plan.dungeonObservation) end
    local dungeon = snapshot.dungeonRemainder
    if dungeon then
        plan.dungeonRemainderNote = app.Planner.dungeonRemainderNote(dungeon)
        if dungeon.recheckAt and (not recheck or dungeon.recheckAt < recheck) then recheck = dungeon.recheckAt end
    end
    local blockedListing
    snapshot.weeklySource = app.Forever.weeklySource(snapshot, state, plan, context)
    snapshot.weeklyListing, snapshot.weeklyLFGState, blockedListing = app.Forever.weeklyListing(snapshot, state)
    app.Quests.describeWeeklyListing(plan, snapshot.weeklyListing or blockedListing,
        blockedListing and snapshot.weeklyLFGState)
    local meetingRecheck
    snapshot.weeklyPartyAction, meetingRecheck = app.Quests.describeWeeklyParty(plan, snapshot, state)
    local sourceRecheck = app.Quests.describeWeeklySource(plan, snapshot, state)
        or (snapshot.weeklySource and snapshot.weeklySource.recheckAt)
    if sourceRecheck then recheck = math.min(recheck or math.huge, sourceRecheck) end
    local finderRecheck = app.Quests.describeWeeklyWait(plan, snapshot, state, context)
    if finderRecheck then recheck = math.min(recheck or math.huge, finderRecheck) end
    if meetingRecheck then recheck = math.min(recheck or math.huge, meetingRecheck) end
    app.Character.locateBagAction(plan.current, context)
    local forecastRecheck = view.render(plan, state, snapshot)
    if forecastRecheck and (not recheck or forecastRecheck < recheck) then recheck = forecastRecheck end
    watchRecheck(recheck)
    local remaining = state and app.State.sessionRemaining(state, snapshot.serverTime)
    if remaining and remaining > 0 then activePlayWindow = state.playWindow end
    local offerMoreTime = remaining == 0 and activePlayWindow == state.playWindow
        and plan.status and plan.status.choosePlayTime
    if app.Evidence.value(snapshot, "unsafe") ~= false then
        suspendPlayTime()
    elseif playTimePending or offerMoreTime then
        openPlayTime()
    elseif remaining == 0 and playTimePrompt and playTimePrompt.visible() then
        playTimePrompt.expire()
    end
    watchMovement()
    if started then recordPerformance(sample, started, candidates) end
    -- Historical evidence only. Never consult it for compatibility or planning.
    if not context.releaseRecorded and state and state == WhatNowCharacter and state.onboardingComplete
        and snapshot.compatible and snapshot.worldReads == "enabled" and canGuide() then
        state.lastPlannerRelease = plannerRelease .. "/" .. snapshot.build .. "/" .. app.Pack.revision
        context.releaseRecorded = true
    end
end

schedule = function()
    if scheduled or not (canGuide() and view) then return end
    scheduled = true
    if C_Timer and C_Timer.After then
        local queuedRevision = revision
        C_Timer.After(0, function()
            if scheduled and revision == queuedRevision then refresh() end
        end)
    else
        refresh()
    end
end

local function observeBattlefieldQueue()
    if not app.Timing.observeBattlegroundQueue(context) or context.battlegroundRecheck
        or not C_Timer or type(C_Timer.After) ~= "function" then return end
    local pending = context
    pending.battlegroundRecheck = true
    -- The first queue event can arrive before the elapsed counter moves.
    C_Timer.After(1, function()
        if context ~= pending or not canGuide() then return end
        pending.battlegroundRecheck = nil
        app.Timing.observeBattlegroundQueue(pending)
        if pending.battlegroundTiming and not pending.battlegroundTiming.invitedAt then schedule() end
    end)
end

local function observeTaxiRefusal(errorIndex)
    local flight, session = state.flight, context.taxiSession
    if not (inWorld and flight and session) then return end
    local quote = flight.pending or flight.reservation
    if not quote or quote.departed or quote.paid then return end
    if flight.pending then
        local attempt = context.flightAttempt
        if not (attempt and attempt.trip == quote and attempt.session == session) then return end
    elseif not (snapshot and snapshot.taxiSession == session) then
        return
    end
    if app.Forever.isTaxiRefusal(errorIndex) then
        context.taxiRefusal = quote
        return true
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LEAVING_WORLD")

local activationEvents = {
    PLAYER_LEVEL_UP = true, UNIT_LEVEL = true, PLAYER_REGEN_ENABLED = true,
    PLAYER_ALIVE = true, PLAYER_UNGHOST = true, PLAYER_CONTROL_GAINED = true,
}
for event in pairs(activationEvents) do pcall(events.RegisterEvent, events, event) end

local function startRuntime()
    app.State.beginSession(state)
    view = app.Guidance.create(dispatch, state and state.prefs or {})
    app.TomTom.watch(schedule)
    local observedEvents = {
        "QUEST_ACCEPTED", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_POI_UPDATE",
        "QUEST_ITEM_UPDATE", "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CHANGED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED",
        "CALENDAR_UPDATE_EVENT_LIST",
        "PLAYER_MAP_CHANGED", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_MONEY",
        "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_FLAGS_CHANGED",
        "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "USER_WAYPOINT_UPDATED",
        "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED",
        "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "TAXIMAP_OPENED", "TAXIMAP_CLOSED", "TAXI_NODE_STATUS_CHANGED",
        "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
        "UI_ERROR_MESSAGE",
        "HEARTHSTONE_BOUND", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "UNIT_AURA",
        "GOSSIP_SHOW", "GOSSIP_OPTIONS_REFRESHED", "GOSSIP_CLOSED", "QUEST_DETAIL", "QUEST_FINISHED", "QUEST_GREETING",
        "QUEST_PROGRESS", "QUEST_COMPLETE", "GROUP_ROSTER_UPDATE", "LFG_LIST_ACTIVE_ENTRY_UPDATE", "LFG_LIST_AVAILABILITY_UPDATE",
        "UPDATE_BATTLEFIELD_STATUS", "PVPQUEUE_ANYWHERE_UPDATE_AVAILABLE", "PLAYER_JOINED_PVP_MATCH", "PVP_MATCH_STATE_CHANGED",
        "BATTLEFIELDS_SHOW", "BATTLEFIELDS_CLOSED", "BATTLEFIELD_QUEUE_TIMEOUT", "BATTLEFIELD_AUTO_QUEUE_EJECT",
        "PVP_MATCH_ACTIVE", "PVP_MATCH_COMPLETE", "PVP_MATCH_INACTIVE",
        "ACHIEVEMENT_EARNED", "CRITERIA_UPDATE", "RECEIVED_ACHIEVEMENT_LIST", "TRAIT_TREE_CURRENCY_INFO_UPDATED",
        "TRAIT_NODE_CHANGED", "TRAIT_NODE_CHANGED_PARTIAL",
        "UPDATE_INSTANCE_INFO",
        "ENCOUNTER_START", "ENCOUNTER_END", "UNIT_DIED",
        "ACTIVE_TALENT_GROUP_CHANGED", "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE", "SPELLS_CHANGED",
        "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "UPDATE_SHAPESHIFT_FORM",
        "UPDATE_FACTION", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "CURRENCY_DISPLAY_UPDATE",
        "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE", "MERCHANT_SHOW", "MERCHANT_CLOSED",
        "TRADE_SHOW", "TRADE_CLOSED",
        "TRADE_SKILL_DETAILS_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_ITEM_CRAFTED_RESULT",
        "TRADE_SKILL_ITEM_UPDATE",
        "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED", "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED",
        "MERCHANT_UPDATE", "MERCHANT_FILTER_ITEM_UPDATE", "PLAYER_EQUIPMENT_CHANGED", "EQUIPMENT_SETS_CHANGED",
        "UPDATE_INVENTORY_DURABILITY",
        "ITEM_DATA_LOAD_RESULT",
        "PLAYER_TARGET_CHANGED", "UNIT_FLAGS", "UNIT_HEALTH",
    }
    for _, name in ipairs(observedEvents) do
        pcall(events.RegisterEvent, events, name)
    end
    local registry = EventRegistry
    if registry and type(registry.RegisterCallback) == "function" then
        pcall(registry.RegisterCallback, registry, "Professions.RecipeSelected", function()
            if context.trade and state then schedule() end
        end, events)
    end
    if state then
        for name in pairs(castEvents) do pcall(events.RegisterEvent, events, name) end
        for name in pairs(app.Auction.events) do pcall(events.RegisterEvent, events, name) end
        for name in pairs(app.Mail.events) do pcall(events.RegisterEvent, events, name) end
        for name in pairs(app.Bank.events) do pcall(events.RegisterEvent, events, name) end
        app.Forever.observeTaxiSelection(function(slot)
            if view then view.clearFlight() end
            lastFlightReport = nil
            if not canGuide() then return end
            local flight = state.flight
            if flight and flight.pending then context.flightAttempt, context.taxiRefusal = nil, nil end
            local offer = app.Forever.selectedTaxiOffer(snapshot, context.taxiSession, slot)
            if not offer then
                context.taxiRefusal = nil
                return
            end
            local cash = app.Evidence.value(snapshot, "cash")
            app.Timing.beginFlight(context, snapshot, offer, app.Forever.read(GetTime), plan and plan.current)
            if app.Budget.book(flight, offer, cash) then
                view.boardFlight()
                context.flightAttempt = { trip = flight.pending, session = context.taxiSession }
            else
                context.taxiRefusal = nil
            end
            schedule()
        end)
    end
end

local function suspendWelcome()
    if welcome and welcome.suspend() then welcomeOffered = false end
end

local function startIfEligible()
    level = app.Forever.playerLevel()
    if not canGuide() then
        scheduled = false
        suspendWelcome()
        suspendPlayTime()
        if view then view.hide() end
        watchMovement()
        watchRecheck(nil)
        return
    end
    if not view and not state and app.Forever.compatibility() then
        local writable
        state, writable = app.State.open(WhatNowCharacter)
        if writable then
            WhatNowCharacter = state
            app.Locale.use(app.Forever.read(GetLocale), state.prefs.language)
        end
    end
    -- The level may first become readable after the world entry event.
    if state and pendingEntry then
        app.State.prepareSessionEntry(state, pendingEntry.login)
        if app.State.sessionToResume(state) then playTimePending = true end
        if pendingEntry.login and app.Finish.completed(state) then state.finish = nil end
        pendingEntry = nil
    end
    if view then return true end
    if state and state.onboardingComplete ~= true then
        if not welcomeOffered and app.Forever.travelState() == false then
            welcome = welcome or app.Guidance.createWelcome(function(draft)
                if view then return end
                level = app.Forever.playerLevel()
                if not canGuide() or app.Forever.travelState() ~= false then return end
                if state.prefs.goal ~= draft.goal and app.Finish.completed(state) then state.finish = nil end
                state.prefs.goal, state.prefs.content = draft.goal, draft.content
                state.onboardingComplete = true
                welcome.hide()
                startRuntime()
                refresh()
            end)
            welcome.show(state.prefs)
            welcomeOffered = true
        end
        return
    end
    startRuntime()
    return true
end

local function inactiveMessage()
    if canGuide() then return "Finish setup to start WhatNow." end
    if level then return "Available at level " .. app.Pack.levelCap .. "." end
    return "Waiting for your character level."
end

events:SetScript("OnEvent", function(_, event, value, ...)
    if event == "UNIT_LEVEL" and app.Forever.plain(value) ~= "player" then return end
    if event == "ADDON_LOADED" then
        if value == "TomTom" and view then
            app.TomTom.watch(schedule)
            schedule()
        end
        if value ~= addon then return end
        app.Locale.use(app.Forever.read(GetLocale))
        SLASH_WHATNOW1 = "/whatnow"
        SlashCmdList.WHATNOW = function(input)
            local command, arg = input:match("^%s*(%S*)%s*(.-)%s*$")
            command = command:lower()
            if command ~= "compare" then arg = arg:lower() end
            if command == "" then command = "details" end
            if command == "language" or command == "lang" then
                languageCommand(arg)
            elseif canGuide() and view and plan then
                dispatch(command, arg)
            elseif command == "diagnose" then
                local _, build, rejection, reported = app.Forever.compatibility()
                if rejection then return rejectedClientReport(rejection, reported) end
                app.Guidance.diagnose("WhatNow diagnostic\nbuild=" .. tostring(build or "outside coverage")
                    .. "\npack=" .. app.Pack.revision .. "\naddon=" .. addonVersion()
                    .. "\nlevel=" .. (level and (level .. "/" .. app.Pack.levelCap) or "unknown")
                    .. diagnosticLanguage("\n")
                    .. "\n" .. inactiveMessage())
            elseif canGuide() then
                if welcome and welcome.visible() then return end
                welcomeOffered = false
                if startIfEligible() then
                    refresh()
                    dispatch(command, arg)
                end
            else
                line(inactiveMessage())
            end
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        inWorld = true
        worldExitClock = nil
        local initialLogin, reload = app.Forever.plain(value), app.Forever.plain(...)
        if initialLogin == true and reload == false then playTimePending = true end
        if initialLogin == true or reload == true then
            pendingEntry = { login = initialLogin == true and reload == false }
            context.weeklyLogin, context.dailyPost = true, nil
            context.lastSafeKey, context.combatKey, context.awaitingRecovery, context.combatResult = nil, nil, nil, nil
            context.hearthTiming, context.hearthResult = nil, nil
            context.tramTiming = nil
            context.battlegroundTiming = nil
            context.dungeonVisit = nil
            context.questTiming, context.attunementHandoff = nil, nil
            if home and home.origin == "arrival" then home = nil end
        end
        if not startIfEligible() then
            if not level and pendingEntry and (initialLogin == true or reload == true)
                and C_Timer and type(C_Timer.After) == "function" then
                local entry = pendingEntry
                C_Timer.After(0, function()
                    if inWorld and pendingEntry == entry and startIfEligible() then refresh() end
                end)
            end
            return
        end
        context.carriedGearLocations, context.writBags, context.localItemSlot = nil, nil, nil
        app.Timing.observeBattlegroundEntry(context, true)
        local speed = app.Forever.read(GetUnitSpeed, "player")
        playerMoving = app.Evidence.finite(speed) and speed > 0
        refresh()
    elseif event == "PLAYER_LEAVING_WORLD" then
        context.activeQuestPage = nil
        local dungeonVisit = app.DungeonTiming.leave(context, canGuide() and state, snapshot)
        if state and state.prefs.sessionSeconds then worldExitClock = app.Forever.read(GetServerTime) end
        inWorld = false
        suspendWelcome()
        suspendPlayTime()
        if view then view.updateDirection() end
        scheduled = false
        playerMoving = false
        watchMovement()
        watchRecheck(nil)
        context.auction, context.mail = nil, nil
        context.lootEncounter = nil
        local attempt = context.flightAttempt
        local pending = state and state.flight and state.flight.pending
        if attempt and attempt.trip == pending and not pending.arrived
            and (pending.departed or app.Forever.read(UnitOnTaxi, "player") == true) then
            pending.departed = true
        else
            attempt = nil
        end
        local match = context.battlegroundTiming
        if match and match.invitedAt and not match.inMatch and not match.transferred then
            match.transferred = true
        else
            match = nil
        end
        if context.hearthTiming and context.hearthTiming.landing then app.Timing.cancelHearth(context) end
        context = {
            weeklyLogin = context.weeklyLogin, emptyWeeklyGiver = context.emptyWeeklyGiver,
            dailyPost = context.dailyPost and context.dailyPost.agreement and context.dailyPost or nil,
            hearthTiming = context.hearthTiming, hearthResult = context.hearthResult,
            flightAttempt = attempt, battlegroundTiming = match,
            dungeonVisit = dungeonVisit, tramTiming = context.tramTiming,
        }
    elseif event == "PLAYER_LOGOUT" then
        if state and state.prefs.sessionSeconds then
            local now = app.Forever.read(GetServerTime)
            app.State.recordSessionExit(state, app.Evidence.integer(now) and now > 0 and now or worldExitClock)
        end
    elseif inWorld and activationEvents[event] and (not view or not canGuide()
        or event == "PLAYER_LEVEL_UP" or event == "UNIT_LEVEL") then
        if startIfEligible() then
            if event == "PLAYER_LEVEL_UP" and context.farm then context.farm.comparisonBlocked = true end
            refresh()
        elseif event == "PLAYER_LEVEL_UP" and not canGuide() and app.Forever.plain(value) == app.Pack.levelCap
            and C_Timer and type(C_Timer.After) == "function" then
            -- The synchronous event can arrive before the player-level read updates.
            C_Timer.After(0, function()
                if inWorld and startIfEligible() then refresh() end
            end)
        end
    elseif event == "PLAYER_STARTED_MOVING" or event == "PLAYER_STOPPED_MOVING" then
        playerMoving = event == "PLAYER_STARTED_MOVING"
        if playerMoving and context.hearthTiming and context.hearthTiming.landing then app.Timing.cancelHearth(context) end
        watchMovement()
        if state then
            local forecast = plan and plan.current and plan.current.attunementForecast
            local activeQuestTiming = plan and (plan.runReturn or plan.deferredActiveQuest
                or (plan.current and (plan.current.readyHandIn or plan.current.activeObjectiveTiming)))
            if not playerMoving or (plan and plan.current and plan.current.plannedDungeon)
                or (snapshot and snapshot.dungeonRemainder and snapshot.dungeonRemainder.defeated)
                or activeQuestTiming or (forecast and forecast.fromReady)
                or (context.questTimingHistory and view and view.attunementsVisible()) then
                schedule()
            end
        end
    elseif event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
        if view and canGuide() then
            local unit = app.Forever.plain(value)
            if event == "NAME_PLATE_UNIT_ADDED" then app.DungeonTiming.observeCreature(context, unit) end
            view.nameplateChanged(unit, event == "NAME_PLATE_UNIT_REMOVED")
        end
    elseif view and state and canGuide() then
        if event == "PLAYER_REGEN_ENABLED" then
            context.combatReleased = true
        elseif event == "PLAYER_CONTROL_GAINED" then
            context.controlRegained = true
        elseif event == "PLAYER_REGEN_DISABLED" then
            context.combatReleased = nil
        elseif event == "PLAYER_CONTROL_LOST" then
            context.controlRegained = nil
        end
        if context.autoFarm or context.autoLoot then
            local inventory = event == "BAG_UPDATE_DELAYED" or event == "PLAYER_MONEY"
            local observed = inventory and app.Forever.read(GetTime)
            if farmComparisonEvents[event] or event == "PLAYER_DEAD" or event == "ZONE_CHANGED_NEW_AREA"
                or (inventory and (not context.autoLoot or not app.Evidence.finite(observed)
                    or observed < context.autoLoot or observed - context.autoLoot > 5))
                or event == "TRADE_SKILL_SHOW" or event == "TAXIMAP_OPENED" or event == "QUEST_ACCEPTED"
                or event == "COMMODITY_PURCHASE_SUCCEEDED" or app.Bank.opened(event, value)
                or (event == "PLAYER_FLAGS_CHANGED" and app.Forever.read(UnitIsAFK, "player") ~= false) then
                context.autoFarm, context.autoLoot = nil, nil
            end
        end
        if event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
            view.reflowCue()
            return
        elseif event == "UNIT_AURA" then
            local position = snapshot.playerMap
            local hyjal = context.hyjalTrip and position == app.Pack.hyjalAccess.giver.map
            local blasted = snapshot.blastedBuff and position == snapshot.blastedBuff.giver.map
            if app.Forever.plain(value) ~= "player" or not (hyjal or blasted or app.Forever.moteAuraChanged(snapshot)) then return end
        elseif event == "UPDATE_BATTLEFIELD_STATUS" or event == "GROUP_ROSTER_UPDATE" then
            observeBattlefieldQueue()
        elseif event == "PLAYER_FLAGS_CHANGED" then
            if (context.questTiming or context.attunementHandoff or context.questApproach or context.tramTiming)
                and app.Forever.plain(value) == "player"
                and app.Forever.read(UnitIsAFK, "player") ~= false then
                context.questTiming, context.attunementHandoff, context.questApproach = nil, nil, nil
                context.tramTiming = nil
            end
            return
        elseif event == "PLAYER_REGEN_DISABLED" then
            context.attunementHandoff, context.questApproach = nil, nil
            context.tramTiming = nil
            app.Timing.interruptQuestReady(context)
        elseif event == "BATTLEFIELDS_SHOW" then
            context.battlefieldVisible = true
            app.Timing.battlegroundPanel(context, app.Forever.plain(value), app.Forever.plain(...))
        elseif event == "BATTLEFIELDS_CLOSED" then
            context.battlefieldVisible, context.battlegroundPanel = nil, nil
        elseif event == "PLAYER_JOINED_PVP_MATCH" or event == "PVP_MATCH_ACTIVE" or event == "PVP_MATCH_STATE_CHANGED" then
            app.Timing.observeBattlegroundEntry(context)
        elseif event == "PVP_MATCH_COMPLETE" then
            app.Timing.completeBattleground(state, context, app.Forever.plain(...))
        elseif event == "BATTLEFIELD_QUEUE_TIMEOUT" or event == "BATTLEFIELD_AUTO_QUEUE_EJECT" then
            if context.battlegroundTiming and not context.battlegroundTiming.inMatch then context.battlegroundTiming = nil end
        elseif event == "PVP_MATCH_INACTIVE" and context.battlegroundTiming and context.battlegroundTiming.inMatch then
            context.battlegroundTiming = nil
        end
        if event == "PLAYER_EQUIPMENT_CHANGED" or event == "EQUIPMENT_SETS_CHANGED" or event == "TRAIT_CONFIG_UPDATED" then
            view.forgetGearGain(false)
        elseif event == "BAG_UPDATE_DELAYED" then
            view.forgetGearGain(true)
        end
        if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" or event == "ITEM_DATA_LOAD_RESULT" then
            if event == "PLAYER_EQUIPMENT_CHANGED" then context.spelunkerGroup = nil end
            context.carriedGearLocations, context.localItemSlot = nil, nil
            if event == "BAG_UPDATE_DELAYED" then context.writBags = nil end
        elseif event == "ITEM_LOCK_CHANGED" and plan and plan.current and plan.current.bagAction then
            context.localItemSlot = nil
        end
        if event == "MERCHANT_SHOW" or event == "MERCHANT_CLOSED" or event == "MERCHANT_UPDATE"
            or event == "MERCHANT_FILTER_ITEM_UPDATE" or event == "ITEM_DATA_LOAD_RESULT" then
            context.pvpArmorIndex = nil
        end
        if event == "QUEST_TURNED_IN" then context.merchantBaseline = nil end
        if context.farm then
            if farmComparisonEvents[event] then context.farm.comparisonBlocked = true end
            if app.Bank.opened(event, value) then context.farm.interrupted = true end
        end
        local id = app.Forever.eventQuestID(value)
        if id and context.weeklyProof and (event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED"
            or event == "QUEST_TURNED_IN") then
            context.weeklyProof[id] = nil
        end
        if id and event == "QUEST_ACCEPTED" then
            context.questDetail = false
            app.TierSets.observeQuest(state, snapshot, id, false)
            local weekly = app.Quests.weeklyDungeon[id]
            local prior = state.accepted[id]
            local period, ordinary
            if weekly then
                local week = app.Forever.weeklyWindow()
                if week or not (prior and prior.rewarded) then
                    local occurrence = app.State.accept(state, id, week)
                    if occurrence.weeklyWindow == week and not (occurrence.rewarded or occurrence.removed) then
                        app.Forever.rememberWeekly(context, snapshot, id, week)
                    end
                end
            else
                period, ordinary = app.Forever.eventQuestCalendar(id, prior, true)
                if period then
                    app.QuestCalendar.observe(state, id, period, true)
                elseif ordinary and prior and prior.calendar then
                    app.State.newQuestOccurrence(state, id)
                else
                    app.State.accept(state, id)
                end
            end
            app.Journal.accepted(state.accepted[id])
            if context.attunementHandoff then app.Timing.completeAttunementHandoff(state, context, id, ordinary) end
            if not weekly then app.Timing.beginQuest(state, context, snapshot, id, period, ordinary) end
            local entry = app.Quests.chainByID[id]
            if entry and not entry.chain.rewardItem and not entry.chain.reputation then
                app.State.record(state, "offer:" .. id, "client")
            end
        elseif id and event == "QUEST_REMOVED" then
            view.forgetQuest(id)
            app.State.removeQuest(state, id, app.Forever.questActive(id))
            app.Timing.removeQuest(context, id)
            if context.attunementHandoff and context.attunementHandoff.fromQuest ~= id then context.attunementHandoff = nil end
            if context.groupQuest == id then context.groupQuest = nil end
        elseif event == "QUEST_LOG_UPDATE" then
            app.State.recheckQuestRemovals(state, app.Forever.questActive)
        elseif id and event == "QUEST_TURNED_IN" then
            view.forgetQuest(id)
            app.TierSets.observeQuest(state, snapshot, id, true)
            local _, money = ...
            local cashAward = app.Forever.eventCash(money)
            local weekly = app.Quests.weeklyDungeon[id]
            local rewarded
            if weekly then
                local week = app.Forever.weeklyWindow()
                if week then rewarded = app.State.rewardQuest(state, id, cashAward, week) end
            else
                local prior = state.accepted[id]
                local period = app.Forever.eventQuestCalendar(id, prior)
                if period then
                    rewarded = app.QuestCalendar.reward(state, id, cashAward, period)
                elseif not (prior and prior.calendar) then
                    rewarded = app.State.rewardQuest(state, id, cashAward)
                end
            end
            if rewarded then
                local occurrence = state.accepted[id]
                lastRewardKey = occurrence.key
                rewardStages, firstAfterReward = app.Journal.rewardStages(lastRewardKey), nil
                app.State.record(state, occurrence.key, "client", app.Journal.questReceipt(id, snapshot))
                app.Writs.record(state, id, occurrence)
            end
            app.Timing.completeQuest(state, context, id, rewarded)
            app.Timing.beginAttunementHandoff(state, context, snapshot, id, rewarded)
            app.FishingTournament.reward(state, snapshot, context, id, cashAward, rewarded)
            app.Darkmoon.reward(state, snapshot, context, id, rewarded)
            if context.farm and cashAward and cashAward > 0 then context.farm.externalCash = true end
            if context.groupQuest == id then context.groupQuest = nil end
        elseif event == "PLAYER_MONEY" and context.farm then
            app.Economy.observePurse(context.farm, app.Forever.read(GetMoney), context.mail ~= nil)
        elseif event == "UI_ERROR_MESSAGE" then
            if not observeTaxiRefusal(value) then return end
        elseif event == "TAXIMAP_OPENED" or event == "TAXI_NODE_STATUS_CHANGED" then
            if view then view.clearFlight() end
            if event == "TAXIMAP_OPENED" then context.taxi, context.flightTiming = true, nil end
            if context.taxi then
                context.taxiSession, context.taxiRefusal = {}, nil
                if state.flight then state.flight.reservation = nil end
            end
        elseif event == "TAXIMAP_CLOSED" then
            if view then view.clearFlight() end
            -- A native selection post-hook can follow the close in the same action.
            context.taxi = false
        elseif event == "PLAYER_DEAD" then
            context.flightTiming = nil
            app.Timing.cancelHearth(context)
            context.questTiming, context.attunementHandoff, context.questApproach = nil, nil, nil
            context.tramTiming = nil
            context.flightAttempt, context.taxiRefusal = nil, nil
            context.setGroup, context.dungeonVisit = nil, nil
            if context.farm then context.farm.interrupted = true end
        elseif event == "HEARTHSTONE_BOUND" then
            -- Use the event's position before the next refresh can observe another zone.
            home = inWorld and app.Forever.boundHome() or nil
            app.Timing.cancelHearth(context)
        elseif event == "UPDATE_INSTANCE_INFO" then
            if not inWorld or not app.RaidInfo.observe(context) then return end
        elseif event == "ENCOUNTER_START" or event == "ENCOUNTER_END" then
            local _, difficulty, _, success = ...
            if not inWorld then return end
            local F = app.Forever
            local id, mode, result = F.plain(value), F.plain(difficulty), F.plain(success)
            local daily = event == "ENCOUNTER_END" and app.DailyReals.encounterEnded(context, id, mode, result)
            local raid = event == "ENCOUNTER_END" and app.RaidInfo.encounterEnded(context, id, mode, result)
            local measured = app.DungeonTiming.encounter(context, event, id, mode, result)
            local set = app.DungeonSets.observeEncounter(state, snapshot, context, event, id, mode, result)
            if not app.Character.observeGearEncounter(state, context, event, value, difficulty, success)
                and not (raid or measured or set or daily) then return end
        elseif event == "UNIT_DIED" then
            local guid = app.Forever.plain(value)
            if not app.DungeonTiming.creatureDied(context, guid) then return end
            app.DungeonSets.observeCreatureDefeat(state, snapshot, context, guid)
        elseif event == "LOOT_READY" then
            if not app.DungeonSets.observeLoot(state, snapshot, context, event) and not context.realLoot then return end
        elseif event == "LOOT_OPENED" then
            local F, goal = app.Forever, state.prefs.goal
            local fromItem = F.plain(...)
            if fromItem ~= false then
                context.autoFarm, context.autoLoot = nil, nil
            elseif not goal and state.prefs.sessionSeconds and state.prefs.content ~= "pvp"
                and not context.farm and not app.State.isPaused(state) then
                local now = F.read(GetTime)
                if app.Evidence.finite(now) then context.autoLoot = now end
            end
            local observed = app.DungeonSets.observeLoot(state, snapshot, context, event, fromItem)
            local previousLoot = context.realLoot
            local dungeonLoot
            if fromItem == false and state.prefs.content ~= "pvp" and (not goal or goal == "gear" or goal == "dungeons") then
                local inside, kind = F.read(IsInInstance)
                dungeonLoot = inside == true and kind == "party"
            end
            local realTarget = snapshot and app.Gear.pinnedReal(state, snapshot)
            context.realLoot = (realTarget or dungeonLoot) and { cleared = {}, fromItem = fromItem } or nil
            if not (context.realLoot or previousLoot or observed) then return end
        elseif event == "LOOT_SLOT_CHANGED" then
            if not context.realLoot then return end
        elseif event == "LOOT_SLOT_CLEARED" then
            if not context.realLoot or not id then return end
            context.realLoot.cleared[id] = true
        elseif event == "LOOT_CLOSED" then
            local quiet = context.autoFarm and context.autoLoot and context.autoLoot ~= context.autoFarm.last
            if not app.DungeonSets.observeLoot(state, snapshot, context, event) and not (context.realLoot or quiet) then return end
            context.realLoot = nil
        elseif event == "GOSSIP_SHOW" then
            context.gossip = true
            context.activeQuestPage = true
            context.questDetail = false
            context.weeklyMenu = nil
        elseif event == "GOSSIP_OPTIONS_REFRESHED" then
            if context.gossip then context.weeklyMenu = nil end
        elseif event == "GOSSIP_CLOSED" then
            context.gossip = false
            context.activeQuestPage = nil
            if app.Forever.plain(value) ~= true then context.weeklyMenu = nil end
        elseif event == "QUEST_DETAIL" then
            context.activeQuestPage = nil
            context.questDetail = true
            context.gossip = false
        elseif event == "QUEST_FINISHED" or event == "QUEST_GREETING"
            or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then
            context.activeQuestPage = nil
            context.questDetail = false
            context.weeklyMenu = nil
        elseif event == "GROUP_ROSTER_UPDATE" or event == "ACTIVE_TALENT_GROUP_CHANGED" then
            context.groupQuest, context.setGroup = nil, nil
            context.spelunkerGroup = nil
            if event == "GROUP_ROSTER_UPDATE" then
                context.gearGroupAccess = nil
                app.DungeonTiming.rosterChanged(context)
                if (context.questTiming or context.attunementHandoff or context.questApproach or context.tramTiming)
                    and app.Forever.read(GetNumGroupMembers) ~= 0 then
                    context.questTiming, context.attunementHandoff, context.questApproach = nil, nil, nil
                    context.tramTiming = nil
                end
            else
                context.dungeonVisit = nil
            end
        elseif event == "TRAIT_CONFIG_UPDATED" then
            local config = context.groupLoadout and context.groupLoadout.config
            if not id or not config or config == id then context.groupQuest = nil end
            context.setGroup, context.dungeonVisit = nil, nil
            context.spelunkerGroup = nil
        elseif castEvents[event] ~= nil then
            if not snapshot or app.Forever.plain(value) ~= "player" then return end
            if event == "UNIT_SPELLCAST_START" and not inWorld then return end
            local castID, spell = ...
            castID, spell = app.Forever.plain(castID), app.Forever.plain(spell)
            local studyCast = snapshot.studyLearned and spell == app.Pack.legacy.study.spell
            if studyCast and event == "UNIT_SPELLCAST_SUCCEEDED" then
                local clock, at = app.Forever.read(GetTime), app.Forever.read(GetServerTime)
                if app.Evidence.finite(clock) and app.Evidence.integer(at) and at > 0 then
                    context.studyCast = { clock = clock, server = at, expiresAt = clock + 5 }
                end
            end
            local saltCast = app.Character.saltCast(snapshot, context, event, castID, spell)
            local step = plan and plan.current
            local tracked = app.Timing.hearthCast(context, snapshot, home, event, castID, spell, step)
            local seedCast = event == "UNIT_SPELLCAST_SUCCEEDED" and app.TierSets.observeSeedCast(state, spell)
            local crafted = context.trade and (app.Enchanting.observeCast(step, context, event, castID, spell)
                or event == "UNIT_SPELLCAST_SUCCEEDED" and app.Professions.observeSkillCraft(step, context, castID, spell))
            local class = app.Evidence.value(snapshot, "class")
            local travelCast = (castEvents[event] and class == app.Pack.mageTeleports.class)
                or (class == app.Pack.druidTeleport.class and spell == app.Pack.druidTeleport.spell)
            if context.tramTiming and event == "UNIT_SPELLCAST_SUCCEEDED" then
                if tracked or spell == app.Forever.hearthSpell() or spell == app.Pack.druidTeleport.spell then
                    context.tramTiming = nil
                elseif class == app.Pack.mageTeleports.class then
                    for _, destination in ipairs(app.Pack.mageTeleports.destinations) do
                        if spell == destination.spell then context.tramTiming = nil break end
                    end
                end
            end
            if not tracked and not travelCast and not studyCast and not saltCast and not crafted and not seedCast then return end
        elseif event == "SPELL_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_USABLE" then
            local class = snapshot and app.Evidence.value(snapshot, "class")
            if class ~= app.Pack.astralRecall.class and class ~= app.Pack.mageTeleports.class
                and class ~= app.Pack.druidTeleport.class and not (snapshot and snapshot.studyLearned) then return end
        elseif event == "UPDATE_SHAPESHIFT_FORM" then
            local class = snapshot and app.Evidence.value(snapshot, "class")
            if class ~= app.Pack.astralRecall.class and class ~= app.Pack.druidTeleport.class then return end
        elseif event == "CURRENCY_DISPLAY_UPDATE" and id and id ~= app.Pack.tradeCurrency
            and id ~= app.Pack.undermineGear.currency
            and id ~= app.Pack.darkmoonFaire.currency
            and (id ~= app.Pack.pvpInsignia.honorCurrency or (state.prefs.goal and state.prefs.goal ~= "gear")
                or state.prefs.content == "pve" or (app.GearPlan.focus(state, snapshot) ~= "pvp" and not context.merchant
                    and not app.PvPRewards.insigniaScope(state, snapshot))) then
            return
        elseif event == "TRADE_SKILL_SHOW" then
            context.trade = true
        elseif event == "TRADE_SKILL_CLOSE" then
            context.trade = false
        elseif event == "TRADE_SKILL_DETAILS_UPDATE" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED"
            or event == "TRADE_SKILL_ITEM_CRAFTED_RESULT" or event == "TRADE_SKILL_ITEM_UPDATE" then
            if event == "TRADE_SKILL_ITEM_CRAFTED_RESULT" then app.Enchanting.observeResult(context, app.Forever.plain(value)) end
            if event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then context.nativeRecipe = nil end
            if event ~= "TRADE_SKILL_DETAILS_UPDATE" then context.skillRecipeView = nil end
            local goal = state.prefs.goal
            if not context.trade or (not state.craft and goal and goal ~= "gear" and goal ~= "legacy" and goal ~= "skill"
                and goal ~= "tierpattern"
                and not state.prefs.professionFocus and not view.settingsVisible()) then return end
        elseif event == "TRAINER_SHOW" then
            context.trainer = true
        elseif event == "TRAINER_CLOSED" then
            context.trainer = false
        elseif event == "TRAINER_UPDATE" and state.prefs.goal and state.prefs.goal ~= "professions"
            and state.prefs.goal ~= "skill" and state.prefs.goal ~= "legacy" then
            return
        elseif event == "ACHIEVEMENT_EARNED" or event == "CRITERIA_UPDATE" or event == "RECEIVED_ACHIEVEMENT_LIST" then
            context.legacy = nil
        elseif event == "TRAIT_TREE_CURRENCY_INFO_UPDATED" or event == "TRAIT_NODE_CHANGED" or event == "TRAIT_NODE_CHANGED_PARTIAL" then
            if not view.legacyVisible() then return end
        elseif event == "NEW_RECIPE_LEARNED" then
            context.skillRecipeView = nil
            context.skillRecipeLearned = id
            if state.craft and state.craft.cenarion then app.Cenarion.learned(state.craft, context, id) end
            app.TierSets.patternLearned(state, context, id)
            context.nativeRecipe = nil
            if not context.trade and state.prefs.goal and state.prefs.goal ~= "legacy" and state.prefs.goal ~= "skill"
                and state.prefs.goal ~= "tierpattern" and not (state.craft and state.craft.cenarion) then return end
        elseif event == "SKILL_LINES_CHANGED" then
            context.materialRecipes, context.nativeRecipe, context.retainedProfessionRecipes = nil, nil, nil
            context.cenarionKnowledge = nil
            context.skillRecipeView = nil
            context.tierPatternKnowledge = nil
            if state.prefs.goal and state.prefs.goal ~= "professions" and state.prefs.goal ~= "gear" and state.prefs.goal ~= "skill"
                and state.prefs.goal ~= "legacy" and state.prefs.goal ~= "gold" and state.prefs.goal ~= "tierpattern"
                and not view.legacyVisible() then return end
        elseif event == "MERCHANT_SHOW" then
            context.merchant, context.merchantBaseline = true, nil
        elseif event == "MERCHANT_CLOSED" then
            context.merchant, context.merchantBaseline = false, nil
        elseif event == "TRADE_SHOW" or event == "TRADE_CLOSED" then
            context.playerTrade = event == "TRADE_SHOW"
        elseif event == "PLAYER_TARGET_CHANGED" or event == "UNIT_FLAGS" or event == "UNIT_HEALTH" then
            if event == "PLAYER_TARGET_CHANGED" or event == "UNIT_FLAGS" and app.Forever.plain(value) == "target" then
                app.DungeonTiming.observeCreature(context, "target")
            elseif context.dungeonVisit and context.dungeonVisit.fight then
                app.DungeonTiming.observeCreature(context, app.Forever.plain(value))
            end
            local dungeonTargetChanged = event == "PLAYER_TARGET_CHANGED"
                and (snapshot.weeklyTargetWatch or snapshot.spelunkerTargetWatch or (snapshot.tierPursuit and snapshot.setParty))
            local currentSetRun = snapshot.dungeonSet and snapshot.dungeonSet.instance
            local ironfelRun = plan and plan.current and plan.current.quest == app.Pack.shadowforge.quest and plan.current.inDungeon
            if state.prefs.goal ~= "gear" and not app.Quests.keyTarget(state.prefs)
                and not (dungeonTargetChanged or currentSetRun or ironfelRun) then return end
            if event ~= "PLAYER_TARGET_CHANGED" and app.Forever.plain(value) ~= "target" then return end
            if event == "UNIT_HEALTH" and app.Forever.read(UnitIsDeadOrGhost, "target") == false then return end
        elseif app.Auction.events[event] then
            if app.Auction.observe(state, context, event, value, ...) == false then return end
            if event == "COMMODITY_PURCHASE_SUCCEEDED" and context.farm then context.farm.interrupted = true end
        elseif app.Mail.events[event] then
            app.Mail.observe(context, event)
        elseif app.Bank.events[event] and not app.Bank.relevantEvent(state, snapshot, event, value, plan and plan.current)
            and not (state.prefs.goal == "gold" and (event == "BANKFRAME_OPENED" or event == "BANKFRAME_CLOSED"))
            and not ((snapshot.tierPursuit or snapshot.tierPattern) and (event == "BANKFRAME_OPENED" or event == "BANKFRAME_CLOSED"
                or event == "PLAYERBANKSLOTS_CHANGED"))
            and not (event == "ITEM_LOCK_CHANGED" and (((context.merchant or context.trade) and state.craft)
                or (plan and plan.current and plan.current.bagAction)
                or (context.merchant and context.recipeShopping)
                or (plan and plan.current and plan.current.skillBatch and plan.current.craftRecipe.output)
                or context.enchantForm
                or (snapshot and (snapshot.herbGathering or snapshot.herbRoom or snapshot.farmRoom
                    or snapshot.miningRoom or snapshot.merchantValues or snapshot.goldBagRoom == false))
                or (snapshot and (snapshot.pinnedCoin or snapshot.pinnedReal)
                    and app.Character.isCarriedBag(app.Forever.plain(value)))
                or (context.carriedGearLocations and #context.carriedGearLocations > 0))) then
            return
        elseif event == "ZONE_CHANGED_NEW_AREA" then
            context.realLoot = nil
            context.weeklyMenu = nil
            if context.farm then context.farm.interrupted = true end
        end
        schedule()
    end
end)
