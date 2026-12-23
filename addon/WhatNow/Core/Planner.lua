local _, app = ...
local Planner = {}
app.Planner = Planner
local Evidence = app.Evidence
local localStartMinimum = 5 * 60
local evidenceCheckTier = 14

local function status(label, reason, canFollowWhatNow)
    return { label = label, reason = reason, canFollowWhatNow = canFollowWhatNow }
end

local function timeChoice(label, reason)
    return { label = label, reason = reason, choosePlayTime = true }
end

local function blocked(state, snapshot)
    if not snapshot.compatible then
        local reason
        if snapshot.rejection == "unlisted" then
            reason = "This build needs a WhatNow update."
        elseif snapshot.rejection == "project" or snapshot.rejection == "version" then
            reason = "Check that you launched WoW Forever 1.60.1."
        elseif snapshot.rejection == "interface" then
            reason = "This game interface needs a compatible WhatNow release."
        elseif snapshot.rejection == "pack" then
            reason = "Reinstall the complete WhatNow folder for Forever."
        else
            reason = "WhatNow could not read the client version. Try /reload after login."
        end
        if snapshot.reportedBuild then reason = reason .. "\nClient build  " .. snapshot.reportedBuild end
        reason = reason .. "\nSupported builds  " .. table.concat(app.Pack.builds, ", ")
        if snapshot.rejection == "unlisted" or snapshot.rejection == "interface" then
            reason = reason .. "\nInstall a release that lists your build, then use /reload."
        end
        return status("Unsupported client", reason .. "\nYour saved progress is unchanged.")
    elseif not state then
        return status("Needs check", "Saved progress uses an unsupported or damaged format.")
    elseif app.State.isPaused(state) then
        return status("Paused", "Resume when you want guidance again.")
    elseif state.prefs.owner == "other" then
        return status("Other guide selected", "Navigation is set to Other guide in Travel settings. "
            .. "Choose Follow WhatNow to use its arrow when a route is available.", true)
    elseif state.prefs.owner ~= "whatnow" and Evidence.value(snapshot, "mapWaypoint") == true then
        return status("Map marker active", "The game has an active map waypoint. Auto hides the WhatNow arrow while it is active. "
            .. "Choose Follow WhatNow to use its arrow when a route is available.", true)
    elseif state.prefs.owner ~= "whatnow" and Evidence.value(snapshot, "tomTomNavigation") == true then
        return status("TomTom route active", "TomTom has a target or another addon controls its arrow. "
            .. "Choose Follow WhatNow to use its arrow when a route is available.", true)
    elseif Evidence.value(snapshot, "unsafe") ~= false then
        if snapshot.worldReads == "combat" then
            return status("In combat", "WhatNow will check your next step automatically after combat.")
        elseif snapshot.worldReads == "dead or ghost" then
            return status("Awaiting revival", "WhatNow will check your next step when you return to life.")
        end
        return status("Waiting", "Guidance will refresh when the character is ready.")
    elseif app.State.sessionToResume(state) then
        return timeChoice("Choose play time", "Continue your saved play window or choose a new one.")
    end
end

function Planner.reserve(snapshot, ledger, costs, protectedCash)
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
        and not (first.costs and first.costs.cash) and not (nextStep.costs and nextStep.costs.cash)
        and app.Routes.distance(first.point, nextStep.point) == 0
end

-- Only move a tied local turn-in to the front. A pairwise exception in the
-- general sort would be inconsistent with unrelated tasks between the keys.
local function preferLocalDeadline(eligible, deadlines, nearby, measured, priorityOrder, state)
    local first = eligible[1]
    if not (first and deadlines[first] and (nearby[first] or measured[first])) then return end
    local function comparable(step)
        return step.soloQuest and step.phase == "turnIn" and step.goal == "quests"
            and not (step.costs or step.attunement or step.progressionGoal or step.legacyPoint
                or step.handInContinuation or (state.flight and state.flight.intent == step.flightIntent
                    and (state.flight.spent or 0) > 0))
    end
    if not comparable(first) then return end
    for index = 2, #eligible do
        local step = eligible[index]
        if priorityOrder(first, step) ~= nil then break end
        if step.resetKind == first.resetKind and comparable(step) then
            if nearby[first] and measured[step] then return first end
            if measured[first] and nearby[step] then
                table.insert(eligible, 1, table.remove(eligible, index))
                return step
            end
        end
    end
end

-- Only ordinary hand-ins can wait for a free upgrade or an exceptional
-- local farm. Interactions, deadlines and commitments retain their priority.
local function preferImmediateBenefit(eligible, ranks, snapshot, solo)
    local routine
    for _, step in ipairs(eligible) do
        if ranks[step] < 8 then
            if ranks[step] ~= 5 or step.goal ~= "quests" or step.phase ~= "turnIn"
                or not (step.oneTimeQuest and step.soloQuest and step.shareable and step.point)
                or step.costs or step.coinReward or step.gearComparison or step.progressionGoal
                or step.attunement or step.legacyPoint or step.tradeFollowUp or step.resetKind
                or step.questTiming or step.conversationHandIn then return end
            routine = true
        end
    end
    if not routine then return end
    local promoted, farm, competing
    for _, step in ipairs(eligible) do
        if ranks[step] == 8 then
            if step.autoRoleStats and app.GearPlan.clearCarriedGain(step, snapshot) then
                -- Keep same-slot gear comparisons together.
                ranks[step], promoted = 4, true
            elseif step.exceptionalLocalFarm and not (step.farmTravel or step.costs) then
                farm = step
            else
                competing = true
            end
        end
    end
    if promoted or competing or not farm or not solo then return promoted end
    for _, step in ipairs(eligible) do
        if ranks[step] == 5 and (not step.noCoinOrItems or step.questRewards or step.chainNext
            or not app.Character.emptyQuestExtras(step.quest)) then return end
    end
    ranks[farm] = 4
    return false, farm
end

local function unmeasuredOrdinaryObjective(step)
    return step.soloQuest and (step.questWaypoint or step.questMapPin)
        and step.goal == "quests" and step.phase == "objectives" and step.point
        and not (step.costs or step.resetKind or step.questTiming or step.progressionGoal or step.legacyPoint
            or step.attunement or step.tradeFollowUp or step.conflict or step.fallback or step.trivialQuest)
end

local function plainObjective(step)
    return step.ordinaryObjective and unmeasuredOrdinaryObjective(step)
end

local function sameMapObjectiveDistance(step, position, snapshot)
    local routes = app.Routes
    if not routes.requiresApproach(position, step.point, snapshot) then
        return routes.distance(position, step.point)
    end
end

local function nearbyObjectiveDistance(step, position, snapshot)
    local yards = sameMapObjectiveDistance(step, position, snapshot)
    if yards and yards <= app.Routes.serviceRange then return yards end
end

-- Only break ties among ordinary objectives. Index the points within this
-- scan so a shared stop never depends on the order of the journal.
local function preferLocalObjectives(eligible, ranks, position, snapshot, state)
    local first = eligible[1]
    if #eligible < 2 or not position or not plainObjective(first)
        or (ranks[first] ~= 10 and ranks[first] ~= 11) or Evidence.value(snapshot, "groupSize") ~= 0
        or (state.flight and (state.flight.reservation or (state.flight.spent or 0) > 0)) then return end
    local routes = app.Routes
    -- Keep a live local choice stable as the player moves. Only a timed
    -- window can replace a distant automatic selection from an earlier scan.
    if ranks[first] == 10 then
        if nearbyObjectiveDistance(first, position, snapshot) then return first end
        if not state.prefs.sessionSeconds then return end
    end
    local stops = {}
    local winner, partner, bestBand, bestDistance
    for index, step in ipairs(eligible) do
        if index > 1 and (ranks[step] ~= 11 or step.priority ~= first.priority) then break end
        if plainObjective(step) then
            local yards = nearbyObjectiveDistance(step, position, snapshot)
            if yards then
                local match
                if step.shareable then
                    local point = step.point
                    local column = stops[point.x]
                    if not column then
                        column = {}
                        stops[point.x] = column
                    end
                    local other = column[point.y]
                    if not other then
                        column[point.y] = index
                    elseif sharesQuestStop(eligible[other], step) then
                        match = other
                    end
                end
                -- An arrived stop beats any walk. Prefer a pair within either band.
                local band = (yards <= routes.arrivalRange and 0 or 2) + (match and 0 or 1)
                local candidate = match or index
                if not winner or band < bestBand or (band == bestBand and (yards < bestDistance
                    or (yards == bestDistance and candidate < winner))) then
                    winner, partner = candidate, match and index or nil
                    bestBand, bestDistance = band, yards
                end
            end
        end
    end
    if winner == 1 and (not partner or partner == 2) then return first end
    if winner then
        local second = partner and table.remove(eligible, partner)
        local chosen = table.remove(eligible, winner)
        table.insert(eligible, 1, chosen)
        if second then table.insert(eligible, 2, second) end
        return chosen
    end
end

local function comparableObjective(first, other)
    if first.priority ~= other.priority or not plainObjective(other) or not sharesQuestStop(first, other)
        or first.objectiveTotal ~= other.objectiveTotal then return end
    local a, b = app.Forever.objectiveProgress(first), app.Forever.objectiveProgress(other)
    return a and b and a.text == b.text
end

-- Break only the ID tie at the selected stop. Keep active work stable.
local function preferProgress(eligible, ranks, first)
    if ranks[first] ~= 11 or not first.objectiveTotal then return first end
    local best = 1
    for index = 2, #eligible do
        local step = eligible[index]
        if ranks[step] ~= 11 or step.priority ~= first.priority then break end
        if comparableObjective(first, step) and step.countedObjective.done > eligible[best].countedObjective.done then
            best = index
        end
    end
    if best > 1 then table.insert(eligible, 1, table.remove(eligible, best)) end
    return eligible[1]
end

local function sharesSetEntrance(first, other)
    return first and first.setDungeon and first.setDungeon == other.setDungeon
        and first.sessionWork == "dungeon" and other.sessionWork == "dungeon"
        and app.Routes.distance(first.point, other.point) == 0
end

local function questSpaceRecovery(snapshot, eligible, position)
    local ready = {}
    for _, quest in ipairs(snapshot.quests) do
        if quest.ready == true and quest.requiredMoney == 0 then ready[quest.id] = true end
    end
    local best, nearest
    for _, step in ipairs(eligible) do
        if ready[step.quest] and step.phase == "turnIn" and not (step.fallback or step.conflict or step.costs) then
            local distance = app.Routes.distance(position, step.point)
            if distance and distance <= app.Quests.pickupRange and (not nearest or distance < nearest) then
                best, nearest = step, distance
            end
        end
    end
    return best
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
        or (goal == "legacy" and step.legacyPoint ~= nil)
end

function Planner.servesContent(step, preference)
    if not preference or preference == "both" or step.finish or step.repair then return true end
    if step.content then return step.content == preference end
    return preference == "pve" and not step.quest
end

local battlegroundActions = {
    active = { "Battleground active", "You are in a PvP match. Follow your team's objectives in the game.", 0 },
    confirm = { "Review match invite", "The game has a match offer. Review it in the game's invite. Match duration is unknown.", 8 },
    queued = { "PvP queue active", "A PvP queue is active. Check its current battleground and status in the game.", 2 },
    available = { "Review battleground", "The game lists this battleground as available. Review its queue with a Battlemaster. "
        .. "Battlegrounds can award Honor and Rank Points. Queue and match times are unknown.", 0 },
}

function Planner.battleground(snapshot, content, preferred, checkBattlemaster)
    local observed = preferred or snapshot.battleground
    local holiday = preferred and preferred.holiday == true
    local stop, nearby
    if checkBattlemaster or (not observed and content == "pvp") then
        stop = checkBattlemaster or snapshot.nearestBattlemaster
    elseif observed and observed.status == "available" then
        stop = (snapshot.battlemasters or {})[observed.id]
        if stop and stop.distance <= app.Routes.arrivalRange then nearby, stop = stop, nil end
    end
    if stop then
        local reward = stop.rankPoints and "Honor and Rank Points" or "Honor"
        return {
            key = "pvp-battlemaster:" .. stop.id, goal = "pvp", content = "pvp", phase = "verify",
            title = stop.queue, destination = stop.name, point = stop.point,
            label = "Check PvP queue", travelLabel = "Find Battlemaster", priority = -1, fallback = true,
            reason = "Speak with " .. stop.name .. " to check the " .. stop.queue .. " queue. It can award " .. reward .. ".",
            evidence = "Current map and reviewed Battlemaster location", battleground = stop.battleground, holidayHonor = holiday,
        }
    end
    if not observed then return end
    local action = battlegroundActions[observed.status]
    return {
        key = "pvp:" .. (observed.id or observed.status), goal = "pvp", content = "pvp",
        title = observed.name or "Battlegrounds", destination = observed.name,
        npcApproach = nearby and nearby.point,
        label = action[1], reason = action[2], priority = action[3],
        evidence = "Current battleground or queue state", fallback = observed.status ~= "active",
        battleground = observed.id, battlegroundMap = observed.inside and observed.map or nil, holidayHonor = holiday,
        inBattleground = observed.status == "active",
        inQueue = observed.status == "queued",
        matchInvite = observed.status == "confirm", sessionWork = observed.status == "available" and "match" or nil,
    }
end

local function clockText(seconds)
    seconds = math.floor(seconds + 0.5)
    local minutes = math.floor(seconds / 60)
    if minutes == 0 then return seconds .. " sec" end
    if seconds % 60 == 0 then return minutes .. " min" end
    return minutes .. " min " .. (seconds % 60) .. " sec"
end

-- This is a distance estimate for one local leg. Never treat it as a
-- measured path, a flight quote, or the time needed to complete a quest.
function Planner.runSeconds(yards, sample)
    if not Evidence.finite(yards) or yards <= 0 then return end
    sample = sample or {}
    if sample.questRunSpeed == nil then
        local _, speed = app.Forever.read(GetUnitSpeed, "player")
        sample.questRunSpeed = Evidence.finite(speed) and speed > 0 and speed or false
    end
    if sample.questRunSpeed then
        local seconds = math.ceil(yards / sample.questRunSpeed)
        if Evidence.integer(seconds) then return seconds end
    end
end

local function directRun(snapshot, point, position, sample, limit)
    position = position or Evidence.value(snapshot, "position")
    local yards = app.Routes.distance(position, point)
    if not yards or (limit and yards > limit) or app.Routes.requiresApproach(position, point, snapshot) then return end
    if yards <= app.Routes.arrivalRadius(point) then return 0 end
    return Planner.runSeconds(yards, sample or snapshot)
end

local function visitFits(visit, walk, now, remaining)
    return walk and now + walk < visit.timing.expiresAt and walk + visit.allowance < remaining
end

-- Use one comparison for a fresh plan and for a moving character. Leave
-- equal scores alone until another observation warrants a full refresh.
local function visitAhead(visit, walk, other, otherWalk)
    if visit.priority ~= other.priority then return visit.priority > other.priority end
    local total, rival = walk + visit.allowance, otherWalk + other.allowance
    if total ~= rival then return total < rival end
    return walk + visit.timing.mean < otherWalk + other.timing.mean
end

-- Pick the NPC to consult. Only the open local panel can establish a
-- match budget. A direct walk here never reserves time or enters a queue.
function Planner.battlemasterVisit(state, snapshot, target, preferred)
    local offers, stops = snapshot.battlegroundOffers, snapshot.battlemasters
    local current, flight = preferred or snapshot.battleground, state.flight
    if not (offers and stops and current and current.status == "available" and state.prefs.sessionSeconds)
        or state.prefs.goal or state.finish or not Evidence.finite(snapshot.observedAt)
        or (flight and (flight.pending or flight.reservation or (flight.spent or 0) > 0)) then return end
    local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
    if not remaining or remaining <= 0 then return end
    local required = target and app.PvPRewards.queuePriority(target, current)
    local options, best, second, late = {}
    for _, match in ipairs(app.Pack.pvpJourney.battlegrounds) do
        local offer, stop = offers[match.id], stops[match.id]
        local key = stop and ("pvp-battlemaster:" .. stop.id)
        if offer and stop and (not required or app.PvPRewards.queuePriority(target, offer) == required)
            and not state.later[key] and (not state.pinned or state.pinned == key) then
            if state.pinned then return { stop = stop, offer = offer, pinned = true } end
            local timing = app.Timing.recentBattleground(state, snapshot, match.id)
            if timing then
                local expiry = snapshot.observedAt + (timing.expiresAt - snapshot.serverTime)
                snapshot.queueVisitExpiry = math.min(snapshot.queueVisitExpiry or expiry, expiry)
            end
            local allowance = app.Timing.segmentAllowance(timing, snapshot.serverTime, true)
            if allowance then
                local priority = required or ((match.rankPoints and 2 or 0) + (offer.holiday and 1 or 0))
                local visit = { stop = stop, offer = offer, timing = timing, priority = priority, allowance = allowance }
                options[#options + 1] = visit
                local walk = directRun(snapshot, stop.point)
                if walk and snapshot.serverTime + walk < timing.expiresAt then
                    visit.walk, visit.total = walk, walk + allowance
                    if visitFits(visit, walk, snapshot.serverTime, remaining) then
                        if not best or visitAhead(visit, walk, best, best.walk) then
                            second, best = best, visit
                        elseif not second or visitAhead(visit, walk, second, second.walk) then
                            second = visit
                        end
                    else
                        visit.late = true
                        if not late or visit.total < late.total then late = visit end
                    end
                end
            end
        end
    end
    if best then
        best.other = second or late
    elseif late then
        -- An unmeasured default is still a manual queue check. A long
        -- alternative alone cannot establish that the default is too long.
        for _, option in ipairs(options) do
            if option.late and option.offer.id == current.id then best = late break end
        end
    end
    if best then snapshot.queueWalks = options end
    return best
end

local function queueWalkChanged(state, snapshot, plan, position, sample)
    local now = app.Forever.read(GetServerTime)
    local left = app.State.sessionRemaining(state, now)
    if not left then return end
    if left == 0 then return true end
    local active = plan.current and plan.current.queueVisit
    local seconds
    if active then
        seconds = directRun(snapshot, active.stop.point, position, sample)
        if not seconds then return end
        if not visitFits(active, seconds, now, left) then return true end
    end
    for _, visit in ipairs(plan.queueWalks) do
        if visit ~= active then
            local walk = directRun(snapshot, visit.stop.point, position, sample)
            if visitFits(visit, walk, now, left) and (not active or visitAhead(visit, walk, active, seconds)) then
                return true
            end
        end
    end
end

function Planner.describeVisit(step, visit)
    step.holidayHonor = visit.offer.holiday == true
    if visit.pinned then return end
    step.matchTiming = visit.timing
    if visit.late then
        step.sessionWork, step.matchName, step.missedVisit = "match", visit.offer.name, visit
        return
    end
    step.queueVisit, step.label = visit, "Talk to Battlemaster"
    local approach = visit.walk > 0 and (" The direct run takes about " .. clockText(visit.walk) .. ".") or ""
    local bonus = visit.offer.holiday and " The game lists bonus Honor." or ""
    step.reason = step.reason .. bonus .. "\nAllow " .. clockText(visit.total) .. " including your longest recent queue"
        .. " and match plus two minutes." .. approach .. " Terrain and the next wait can vary."
    local other = visit.other
    if other then
        local note = other.offer.name .. " needs about " .. clockText(other.total) .. " including travel."
        if other.late then
            note = note .. " That leaves no time to spare."
        elseif visit.priority > other.priority then
            note = note .. (visit.stop.rankPoints and not other.stop.rankPoints
                and " This choice can earn Rank Points." or " Bonus Honor takes priority.")
        elseif other.total == visit.total and visit.walk + visit.timing.mean < other.walk + other.timing.mean then
            note = note .. " This trip has the lower average including travel."
        end
        step.reason = step.reason .. "\n" .. note
    end
end

-- Gear can beat another hand-in at equal travel time. Keep the two
-- directions separate so a tie can enable either same-slot upgrade.
local function watchHandInWalks(plan, eligible, ranks, gear, coin, empty, missedRuns, tier, routine)
    local lead = eligible[1]
    local seconds = gear[lead] or coin[lead] or (empty and empty[lead])
    if not seconds then return end
    local rank = ranks[lead] or tier(lead)
    if rank ~= 10 and rank ~= 11 then return end
    local alternatives = {}
    local bound = routine and empty[routine]
    for i = 2, #eligible do
        local step = eligible[i]
        local travel = gear[step] or coin[step] or (empty and empty[step])
        local bounded = bound and (coin[step] or gear[step])
        local distance = travel and (bounded or gear[step] or gear[lead]) and app.Routes.distance(lead.point, step.point)
        if distance and distance > 0 and (ranks[step] == 10 or ranks[step] == 11)
            and (not gear[step] or not gear[lead]
                or step.gearComparison.inventorySlot == lead.gearComparison.inventorySlot) then
            alternatives[#alternatives + 1] = {
                point = step.point, localRange = step.localRange,
                currentGear = gear[lead] ~= nil, otherGear = gear[step] ~= nil,
                currentFits = seconds <= travel, otherFits = travel <= seconds,
                bounded = bounded and true, fits = bounded and travel <= bound,
            }
        end
    end
    -- A walk excluded on time can enter the comparison during this leg.
    if missedRuns then
        for _, missed in ipairs(missedRuns) do
            if missed.handIn then
                alternatives[#alternatives + 1] = missed
            end
        end
    end
    if #alternatives > 0 or bound then
        plan.handInWalks = { step = lead, alternatives = alternatives, routine = routine,
            leadFits = bound and seconds <= bound }
    end
end

-- The observed farming period can end well before the play window.
-- A change here requests a fresh decision, never a booking or receipt.
local function farmWalkChanged(snapshot, watch, position, sample, remaining)
    local window = math.min(remaining, watch.window)
    local lead = watch.lead
    local seconds
    if lead then
        seconds = directRun(snapshot, lead.point, position, sample)
        if not seconds then return end
        if seconds == 0 or seconds >= window then return true end
    end
    for _, other in ipairs(watch.stops) do
        if other ~= lead then
            local travel = directRun(snapshot, other.point, position, sample, other.localRange)
            if travel then
                if travel == 0 or (travel < window) ~= other.fits then return true end
                if lead and other.fits then
                    local earned, current = other.amount * seconds, lead.amount * travel
                    if earned > current or (other.gear and (earned == current) ~= other.tied) then return true end
                end
            end
        end
    end
end

-- A bearing bounds the approach only, never a visit or a crossing.
local function weeklyRun(snapshot, point, position, sample, left, remote)
    -- The island is separated by water for every character, even when
    -- faction or ferry availability cannot be established.
    if position.map == app.Pack.feathermoonFerry.map then
        local origin, atSea = app.Routes.ferryPlayerShore(position)
        local destination = app.Routes.ferryShore(point)
        if atSea or (origin and destination and origin ~= destination) then return end
    end
    local limit = not remote and app.Routes.serviceRange or nil
    local run = directRun(snapshot, point, position, sample, limit)
    if run and run < left then return run end
end

-- Compare verified approaches independently of the time inside. The caller
-- decides whether a missing comparison permits a default destination.
local function weeklyWalkChoice(snapshot, targets, counts, position, left, covered, watch)
    local seen, best, bestTime, localStop, crossing, comparable = {}, nil, nil, false, false, 0
    for _, target in ipairs(targets) do
        if counts[target.item] == false and not seen[target.map] and (not covered or covered[target.item]) then
            seen[target.map] = true
            local point, origin, kind = app.Forever.weeklyWalkPoints(position, target, snapshot.weeklyWindow)
            local nearby = kind == "zone"
            if kind == "crossing" then crossing = true end
            local seconds = point and weeklyRun(snapshot, point, origin, snapshot, left, true)
            if watch and point then
                watch[#watch+1] = { point=point, seconds=seconds, projected=not nearby }
            end
            if seconds and (nearby or seconds > 0) then
                comparable = comparable + 1
                if not best or (nearby and not localStop) or (localStop == nearby and seconds < bestTime) then
                    best, bestTime, localStop = target, seconds, nearby
                end
            end
        end
    end
    if not best then return end
    if localStop then return best, bestTime, "This meeting point is in your current zone." end
    if crossing then return best, bestTime, "This stop avoids a boat crossing." end
    if comparable > 1 then return best, bestTime, "Shortest straight-line approach among the remaining mapped stops." end
    return best, bestTime, "Only this stop has a direct approach within the time left."
end

function Planner.weeklyTarget(snapshot, targets, counts, first, remaining, resetIn, covered)
    local position = Evidence.value(snapshot, "position")
    if not position or not resetIn or remaining == 0 then return first end
    for _, target in ipairs(targets) do
        if counts[target.item] == false and target.map ~= first.map and (not covered or covered[target.item]) then
            local best, _, reason = weeklyWalkChoice(snapshot, targets, counts, position,
                math.min(remaining or resetIn, resetIn), covered)
            return best or first, reason
        end
    end
    return first
end

-- Highlight a real connection for the agreed meeting. The clock here
-- covers only the ride and the straight run from the landing, never entry.
local function weeklyFlight(plan, snapshot, state, step, cue, option, left)
    local offer = option.offer
    local run = weeklyRun(snapshot, option.goal, offer.point, snapshot, left, true)
    if not run then return end
    local timing = app.Timing.flightEstimate(state, snapshot, snapshot.taxi.origin, offer.id, offer.point)
    local seconds, note = run, "Flight time unknown."
    local recheck = left
    if timing then
        seconds = seconds + timing.maximum
        recheck = math.min(left, timing.expiresAt - snapshot.serverTime)
        if seconds >= recheck then return end
        note = "Longest observed flight: " .. clockText(timing.maximum) .. "."
    end
    if not app.Routes.weeklyQuote(state, snapshot, step.flightIntent or step.key,
        (plan.reservations and plan.reservations.cash or 0) + (step.destinationCash or 0), offer) then return end
    cue.weeklyFlight, cue.label, cue.destination = true, "Flight available", offer.name
    cue.reason = "Fare: " .. offer.fare .. " copper. " .. note .. "\n" .. cue.reason
    plan.weeklyMeeting = cue
    return snapshot.observedAt + recheck - seconds
end

local function weeklyBearing(plan, snapshot, remaining, state, route, step, cue, meetingLimit)
    local position = Evidence.value(snapshot, "position")
    local resetIn = step.resetIn or meetingLimit
    if not position or not remaining or not resetIn or not snapshot.observedAt or step.dungeonBudget then return end
    local left = math.min(remaining, resetIn)
    local agreed = not plan.current and step == plan.deferredDungeon and cue == plan.status
    if step.dungeonAllowance then
        if not agreed or plan.dungeonApproach ~= step or not step.dungeonTiming or not snapshot.serverTime then return end
        -- A remote leg can guide the party to the gate. Only the local
        -- planner can give the visit a budget or start observing it.
        left = math.min(left - step.dungeonAllowance, step.dungeonTiming.expiresAt - snapshot.serverTime)
        if left <= 0 then
            cue.reason = "No travel time remains after allowing " .. clockText(step.dungeonAllowance)
                .. " for the visit.\n" .. cue.reason
            return
        end
        cue.reason = "Allow " .. clockText(step.dungeonAllowance)
            .. " for the visit including two extra minutes. Travel is separate.\n" .. cue.reason
    end
    local leg, option = app.Forever.weeklyTravelLeg(snapshot, state, step, position, route, agreed)
    if option then
        local recheck = weeklyFlight(plan, snapshot, state, step, cue, option, left)
        if recheck then return recheck end
    end
    if not leg then return end
    local origin = leg.compass or position
    local yards = app.Routes.distance(origin, leg.point)
    if not yards then return end
    local remote = leg.compass ~= nil or yards > app.Routes.serviceRange
    local run = weeklyRun(snapshot, leg.point, origin, snapshot, left, remote)
    if step.dungeonAllowance and not run and remote then
        plan.weeklyWait = { point=leg.point, projected=leg.compass ~= nil, deadline=snapshot.serverTime + left }
        cue.reason = "No confirmed approach within the travel allowance.\n" .. cue.reason
    end
    if not run or (run == 0 and leg.compass) then return end
    cue.destination, cue.weeklyCompass, cue.remoteMeeting = leg.destination, leg.compass, remote
    if not remote then cue.localRange = app.Routes.serviceRange end
    local stop = app.Pack.weeklyDungeons.giver
    if cue == step or step.returnPoint then
        cue.travelLabel = "Return to Pix"
    else
        cue.label, cue.travelLabel = "At meeting point", leg.landmark and "Meet outside" or "Meet at entrance"
        stop = leg.landmark and "the meeting point" or "the entrance"
        plan.weeklyMeeting = cue
    end
    if leg.crossing then
        cue.crossingMode, cue.crossingTarget = "Boat", leg.crossing
        cue.label, cue.travelLabel, stop = "At the docks", "Reach the docks", "the docks"
        cue.reason = "Boat to " .. leg.crossing .. ". Crossing and onward travel times are unknown.\n" .. cue.reason
    elseif leg.via then
        cue.flightLanding = leg.via
        cue.label, cue.travelLabel, stop = "At flight master", "Reach flight master", "the flight master"
        cue.reason = "Possible flight to " .. leg.via .. ". Availability, fare and travel time are unconfirmed.\n" .. cue.reason
    elseif leg.landmark then
        cue.reason = "Outdoor meeting point only. The portal is unconfirmed.\n" .. cue.reason
    end
    app.Routes.localGuidance(cue, origin, leg.point)
    if remote then
        cue.reason = "Direction only. At current speed, " .. clockText(run) .. " in a straight line. Actual route time unknown.\n" .. cue.reason
    elseif run > 0 then
        cue.reason = "About " .. clockText(run) .. " to " .. stop .. " in a straight line.\n" .. cue.reason
    end
    cue.weeklyDeadlineAt = snapshot.serverTime + left
    plan.weeklyBearing = cue
    return snapshot.observedAt + left - run
end

function Planner.weeklyMeeting(plan, snapshot, remaining, state, route, meetingLimit)
    return weeklyBearing(plan, snapshot, remaining, state, route, plan.deferredDungeon, plan.status, meetingLimit)
end

function Planner.weeklySource(plan, snapshot, state, source, cue)
    if source.returnPoint then
        local point = source.returnPoint
        local recheck = weeklyBearing(plan, snapshot, source.remaining or source.resetIn, state,
            { gate = point, point = point }, source, cue)
        if recheck then plan.weeklyMeeting = cue end
        return recheck
    end
    local route = app.Forever.weeklySourceRoute(snapshot, source)
    if not route then return end
    source.destination = source.target.dungeon
    local recheck = weeklyBearing(plan, snapshot, source.remaining or source.resetIn, state, route, source, cue)
    if not recheck then return end
    if cue.travelLabel == "Meet outside" or cue.travelLabel == "Meet at entrance" then
        if cue.destination ~= source.destination then
            cue.reason = cue.destination .. "\n" .. cue.reason
        end
        cue.destination = source.destination
        if cue.bearing then cue.label = route.meetingPoint and "Reach meeting point" or "Reach entrance" end
    else
        cue.destination = cue.destination .. "  ·  " .. source.destination
    end
    return recheck
end

-- Only after ordinary travel failed. Keep the quest point and receipt
-- separate from the departure or projected point used by the compass.
function Planner.weeklyReturn(plan, snapshot, state, limit)
    local step = plan.current
    if step.phase ~= "turnIn" or not app.Quests.weeklyDungeon[step.quest]
        or not step.weekly or step.weekly ~= snapshot.weeklyWindow or step.conflict
        or step.point.map ~= app.Pack.weeklyDungeons.handInMap or state.finish or plan.itinerary
        or state.prefs.content == "pvp" or (state.flight and state.flight.pending)
        or app.Forever.otherWaypoint(state.prefs) then return end
    local saved = state.accepted[step.quest]
    if not saved or saved.key ~= step.key or saved.weeklyWindow ~= step.weekly or saved.rewarded or saved.removed then return end
    local recheck = weeklyBearing(plan, snapshot, limit or step.resetIn, state,
        { gate = step.point, point = step.point }, step, step)
    if recheck then
        step.travelRecheckAt = math.min(step.travelRecheckAt or recheck, recheck)
        return true
    end
end

local function gateRun(snapshot, step, position, sample, now)
    local run = directRun(snapshot, step.point, position, sample, app.Routes.serviceRange)
    if run and now + run < (step.dungeonTiming or step.timing).expiresAt then return run end
end

local function weeklyWalk(snapshot, option, position, sample, now)
    local origin = position
    if option.projected then origin = app.Forever.weeklyPosition(position, option.projected.map) end
    if not origin then return end
    local walk = weeklyRun(snapshot, option.projected or option.point, origin, sample, math.huge, true)
    if not walk or (option.projected and walk == 0) or now + walk >= option.timing.expiresAt then return end
    return walk, option.projected ~= nil or app.Routes.distance(position, option.point) > app.Routes.serviceRange
end

local function weeklyOption(snapshot, target, week, position, estimate)
    local keys = app.Forever.weeklyKeyCount(snapshot, target)
    if app.Quests.weeklyEntrances[target.dungeon] and not (keys and keys > 0) then return end
    local option = { target=target, keys=keys }
    local route = app.Forever.weeklySourceRoute(snapshot, { target=target, week=week })
    local gate = route and route.gate
    option.distance = route and app.Routes.distance(position, gate or route.meetingPoint)
    if not estimate then return option end
    local visit = gate and app.DungeonTiming.target(
        target.map, target.dungeon, target.dungeonID, target.boss, gate)
    if not visit then return option end
    local timing, allowance = estimate(visit)
    if not allowance then return option end
    option.timing, option.allowance, option.point = timing, allowance, gate
    if position.map ~= gate.map then
        local projected, _, kind = app.Forever.weeklyWalkPoints(position, target, week)
        if kind == "continent" then option.projected = projected end
    end
    option.walk, option.remote = weeklyWalk(snapshot, option, position, snapshot, snapshot.serverTime)
    if option.walk then option.total = option.walk + allowance end
    return option
end

-- Also used for a daily boss search. A search never starts a timed visit.
function Planner.dungeonSearchOption(snapshot, target, estimate)
    local position = Evidence.value(snapshot, "position")
    if not position then return end
    return weeklyOption(snapshot, target, snapshot.weeklyWindow, position, estimate)
end

local function weeklyCost(option)
    local travel = option.remote and " with a straight-line approach" or " with travel"
    return option.target.dungeon .. " needs about " .. clockText(option.total or option.allowance)
        .. (option.total and travel or " before travel") .. " (two extra minutes included)."
end

-- A missing measurement for one drop cannot make another run affordable.
-- Limit the proposal to reaching an accessible meeting point.

local function weeklyMeetingChoice(snapshot, quest, targets, choices, position, left, late, allLate, deadline)
    local skipped = weeklyCost(late) .. " That leaves no time to spare before " .. deadline .. "."
    if allLate then
        choices.blocked, choices.reason = "No run fits", "Even the shortest run takes too long. " .. skipped
        return
    end
    local eligible = {}
    for _, option in ipairs(choices) do
        if not option.overrun then eligible[option.target.item] = option end
    end
    choices.approaches, choices.deadline = {}, snapshot.serverTime + left
    local target, walk = weeklyWalkChoice(snapshot, targets, quest.weeklyObjectives, position, left,
        eligible, choices.approaches)
    if not target then
        choices.blocked, choices.reason = "No timed route", skipped
            .. "\nNo other meeting point has confirmed access and travel within the time left."
        return
    end
    choices.kind = "meeting"
    choices.recheckAt = math.min(choices.recheckAt, snapshot.observedAt + left - walk)
    quest.weeklyTarget, quest.weeklyAutoItem = target, target.item
    quest.weeklyKeyCount = eligible[target.item].keys
    local approach = walk == 0 and "At the meeting point." or "About " .. clockText(walk) .. " to the meeting point."
    quest.weeklyAdvantage = approach .. " Visit time unknown.\n" .. skipped
end

-- Compare one outstanding drop per visit. Use the same gate and timing
-- evidence as an agreed run, but leave confirmation and entry to the party.
function Planner.weeklyProposal(state, snapshot, quest, definition)
    local flight, period = state.flight, quest.weeklyGuidance
    if not snapshot.outdoorGroup or snapshot.weeklyPartyQuest ~= quest.id or snapshot.groupQuest
        or state.prefs.goal or state.prefs.paused or state.prefs.content == "pvp" or state.pinned or state.finish
        or (flight and (flight.pending or flight.reservation or (flight.spent or 0) > 0))
        or not quest.weeklyTarget or not quest.weeklyObjectives or quest.failed ~= false or quest.task
        or quest.ready ~= false or quest.complete ~= false or not quest.weeklyWindow
        or not period or period.boundary ~= quest.weeklyWindow or not period.resetIn
        or not Evidence.finite(snapshot.observedAt) then return end
    local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
    local position = Evidence.value(snapshot, "position")
    if not remaining or remaining <= 0 or not position then return end
    local estimate = app.DungeonTiming.weeklyEstimates(state, snapshot)
    if not estimate then return end
    local now, left = snapshot.serverTime, math.min(remaining, period.resetIn)
    local choices, missing, overruns, best, other, late = {}, 0, 0
    local measured = false
    local refreshIn = left
    for _, target in ipairs(definition.targets) do
        if quest.weeklyObjectives[target.item] == false then
            missing = missing + 1
            local option = weeklyOption(snapshot, target, quest.weeklyWindow, position, estimate)
            if option then
                choices[#choices+1] = option
                if option.timing then measured = true end
            end
        end
    end
    if not measured then return end
    for _, option in ipairs(choices) do
        if option.timing then
            refreshIn = math.min(refreshIn, option.timing.expiresAt - now - (option.walk or 0))
            -- With no comparable approach the visit alone can rule a wing
            -- out. It cannot establish a zero-cost walk or a positive fit.
            local cost = option.total or option.allowance
            if cost < left then refreshIn = math.min(refreshIn, left - cost) end
            if cost >= left then
                option.overrun = true
                overruns = overruns + 1
                if not late or cost < (late.total or late.allowance) then late = option end
            elseif option.total then
                if not best or visitAhead(option, option.walk, best, best.walk) then
                    other, best = best, option
                elseif not other or visitAhead(option, option.walk, other, other.walk) then
                    other = option
                end
            end
        end
    end
    quest.weeklyOptions = choices
    choices.recheckAt = snapshot.observedAt + refreshIn
    if not best then
        if late then
            local deadline = remaining <= period.resetIn and "your session ends" or "the weekly resets"
            weeklyMeetingChoice(snapshot, quest, definition.targets, choices, position, left, late, overruns == missing, deadline)
        end
        return
    end
    choices.kind = best.remote and "approach" or "visit"
    local note = "Allow " .. clockText(best.total) .. " including the direct approach (" .. clockText(best.walk)
        .. "), your longest visit and two extra minutes. Average gate to gate " .. clockText(best.timing.mean)
        .. " over " .. best.timing.count .. " visits."
    other = other or late
    if other then
        note = note .. "\n" .. weeklyCost(other)
        if other == late then note = note .. " That leaves no time to spare."
        elseif other.total == best.total and best.walk + best.timing.mean < other.walk + other.timing.mean then
            note = note .. " This choice has a shorter average with travel."
        end
    end
    if best.remote then note = "Straight-line estimate only. Actual route time unknown.\n" .. note end
    quest.weeklyTarget, quest.weeklyAutoItem = best.target, best.target.item
    quest.weeklyKeyCount, quest.weeklyAdvantage = best.keys, note
end

local function gateChanged(state, snapshot, plan, position, sample)
    local step, now = plan.dungeonApproach, app.Forever.read(GetServerTime)
    local left = app.State.sessionRemaining(state, now)
    if not left then return end
    local run = gateRun(snapshot, step, position, sample, now)
    if not run then return step.dungeonRun ~= nil end
    if not step.dungeonRun or run == 0 then return true end
    local reset = step.weekly and step.resetIn and step.resetIn - (now - snapshot.serverTime)
    local fits = math.min(left, reset or left) > step.dungeonAllowance + run
    return fits ~= (step == plan.current)
end

-- Never turn a stat into coin. A walk must match both trip bounds and
-- improve at least one of time, net coin or equipment.
-- Both trip and farm comparisons rank the whole stop by coin per
-- running second. Keep the complete top gear tie for the role check.
local function rankWalk(stop, seconds, best, duration, tied)
    if not best then return stop, seconds end
    local payout, leader = stop.total * duration, best.total * seconds
    if payout > leader or (payout == leader and stop.gear and not best.gear) then
        return stop, seconds
    end
    if payout == leader and stop.gear then
        tied = tied or { best }
        tied[#tied + 1] = stop
    end
    return best, duration, tied
end

local function bestTripWalk(watch, snapshot, position, sample)
    local best, duration, tied
    for _, stop in ipairs(watch) do
        local seconds = stop.seconds
        if position then
            -- Once in reach this is an immediate reward, even if the
            -- payout did not justify walking away from the trip.
            seconds = directRun(snapshot, stop.lead.point, position, sample)
            if seconds == 0 then return nil, true end
        end
        if stop.total >= watch.net and seconds and seconds > 0 and seconds <= watch.minimum
            and (not watch.farmWindow or seconds < watch.farmWindow)
            and (seconds < watch.minimum or stop.total > watch.net or stop.gear) then
            best, duration, tied = rankWalk(stop, seconds, best, duration, tied)
        end
    end
    return best, false, tied
end

-- Skip timer removes the deadline. Compare the gold per direct yard
-- without assuming a running speed, route duration or session length.
local function localGoldLeaders(stops, position, snapshot)
    local best, second
    local function better(a, b)
        if not b then return true end
        local left, right = a.total * b.yards, b.total * a.yards
        if left ~= right then return left > right end
        if a.yards ~= b.yards then return a.yards < b.yards end
        if a.lead.databasePoint ~= b.lead.databasePoint then return not a.lead.databasePoint end
        return a.lead.key < b.lead.key
    end
    for _, stop in ipairs(stops) do
        local point = stop.lead.point
        local yards = app.Routes.distance(position, point)
        if yards and yards <= app.Routes.serviceRange and not app.Routes.requiresApproach(position, point, snapshot) then
            if yards <= app.Routes.arrivalRange then return end
            stop.yards = math.floor(yards + 0.5)
            if better(stop, best) then
                best, second = stop, best
            elseif better(stop, second) then
                second = stop
            end
        end
    end
    return best, second
end

-- Movement can cross a time boundary without crossing the search or
-- arrival radius. Share one fresh speed read across this tick only.
function Planner.localRunChanged(state, snapshot, plan, position, sample)
    if position and plan.goldRanges then
        for _, point in ipairs(plan.goldRanges) do
            local yards = app.Routes.distance(position, point)
            if yards and yards <= app.Routes.serviceRange then return true end
        end
    end
    local gold = plan.payout and plan.payout.walk
    if gold and plan.current == gold.best.lead then
        local best, second = localGoldLeaders(gold.stops, position, snapshot)
        if best ~= gold.best or second ~= gold.second then return true end
    end
    sample = sample or {}
    local options = plan.weeklyOptions
    if options then
        local now = app.Forever.read(GetServerTime)
        if not position or not Evidence.integer(now) then return true end
        for _, option in ipairs(options) do
            if option.timing then
                local walk, remote = weeklyWalk(snapshot, option, position, sample, now)
                if walk ~= option.walk or remote ~= option.remote then return true end
            end
        end
        if options.approaches then
            for _, leg in ipairs(options.approaches) do
                local origin = position
                if leg.projected then origin = app.Forever.weeklyPosition(position, leg.point.map) end
                if not origin or weeklyRun(snapshot, leg.point, origin, sample, options.deadline - now, true)
                    ~= leg.seconds then return true end
            end
        end
    end
    if plan.weeklyWait and position then
        local wait, now = plan.weeklyWait, app.Forever.read(GetServerTime)
        local origin = position
        if wait.projected then origin = app.Forever.weeklyPosition(position, wait.point.map) end
        if origin and Evidence.integer(now) then
            local run = weeklyRun(snapshot, wait.point, origin, sample, wait.deadline - now, true)
            if run and (run > 0 or not wait.projected) then return true end
        end
    end
    if plan.weeklyBearing then
        local cue, now = plan.weeklyBearing, app.Forever.read(GetServerTime)
        if not position or not Evidence.integer(now) then return true end
        local origin = position
        if cue.weeklyCompass then origin = app.Forever.weeklyPosition(position, cue.weeklyCompass.map) end
        if not origin or not weeklyRun(snapshot, cue.approachPoint, origin, sample, cue.weeklyDeadlineAt - now, cue.remoteMeeting) then return true end
        if cue.weeklyCompass then cue.weeklyCompass = origin end
        if cue.remoteMeeting and not cue.weeklyCompass
            and app.Routes.distance(origin, cue.approachPoint) <= app.Routes.serviceRange then return true end
    end
    local step = plan.current
    if position and plan.dungeonApproach then return gateChanged(state, snapshot, plan, position, sample) end
    if position and plan.queueWalks and (not step or (step.queueVisit and step.point == step.approachPoint)) then
        return queueWalkChanged(state, snapshot, plan, position, sample)
    end
    local active = step and step.timedDirectRun and step.point == step.approachPoint
    local trip = plan.tripWalks
    local watch = plan.farmWalks
    if not position or not (active or plan.missedRuns or (watch and watch.step == step)
        or (trip and trip.step == step)) then return end
    local remaining = app.State.sessionRemaining(state, app.Forever.read(GetServerTime))
    if not remaining then return end
    if remaining == 0 then return true end
    -- Update the cue from the same speed sample as the comparison. Equipment
    -- and bag evidence belongs to the plan, never to the movement ticker.
    if plan.upgradeWalk and plan.upgradeWalk.step == step then
        plan.upgradeWalk.seconds = active and directRun(snapshot, step.point, position, sample) or nil
    end
    if trip and trip.step == step then
        local best, arrived, tied = bestTripWalk(trip, snapshot, position, sample)
        if arrived or best ~= trip.rateLeader then return true end
        -- A stronger item may join or leave a tie without changing the
        -- first stop. No item or inventory reads on the movement ticker.
        if tied or trip.tied then
            if not tied or not trip.tied or #tied ~= #trip.tied then return true end
            for i, stop in ipairs(tied) do
                if stop ~= trip.tied[i] then return true end
            end
        end
        if trip.missed then
            for _, missed in ipairs(trip.missed) do
                local seconds = directRun(snapshot, missed.point, position, sample, missed.localRange)
                if seconds and seconds < remaining then return true end
            end
        end
    end
    if watch and watch.step == step then
        return farmWalkChanged(snapshot, watch, position, sample, remaining)
    end
    if active then
        local seconds = directRun(snapshot, step.point, position, sample)
        if not seconds or seconds == 0 then return end
        if seconds >= remaining then return true end
        local walks = plan.handInWalks
        if walks and walks.step == step then
            -- The empty walk can be a third stop. Its current duration
            -- bounds every reward, including those excluded at plan time.
            local bound
            if walks.routine then
                local stepLimit = walks.routine
                bound = stepLimit == step and seconds or directRun(snapshot, stepLimit.point, position, sample, stepLimit.localRange)
                if bound and (bound == 0 or bound >= remaining or (seconds <= bound) ~= walks.leadFits) then return true end
            end
            for _, other in ipairs(walks.alternatives) do
                local travel = directRun(snapshot, other.point, position, sample, other.localRange)
                if travel then
                    if other.handIn then
                        if travel < remaining then return true end
                    elseif travel >= remaining or travel == 0
                        or (bound and other.bounded and (travel <= bound) ~= other.fits)
                        or (other.currentGear and (seconds <= travel) ~= other.currentFits)
                        or (other.otherGear and (travel <= seconds) ~= other.otherFits) then
                        return true
                    end
                end
            end
        end
        -- The best coin alternative can change even if every gold stop
        -- stays farther away than the upgrade. Keep the original tie order.
        local gold = plan.gearAlternatives
        if gold then
            local best, duration
            for _, stop in ipairs(gold.stops) do
                local target = stop.lead
                local travel = directRun(snapshot, target.point, position, sample, target.localRange)
                if travel and (not best or stop.total * duration > best.total * travel) then
                    best, duration = stop, travel
                end
            end
            if best and best ~= gold.best then return true end
        end
        -- A third stop can overtake both leaders. Reuse only the points and
        -- totals that qualified together. A crossing requests a fresh plan.
        local run = plan.runReturn
        if run and run.step == step and run.coinAlternatives then
            for _, other in ipairs(run.coinAlternatives) do
                local travel = directRun(snapshot, other.point, position, sample, other.localRange)
                if travel and (travel >= remaining or other.amount * seconds > run.amount * travel) then
                    return true
                end
            end
        end
        return
    end
    if not plan.missedRuns then return end
    for _, missed in ipairs(plan.missedRuns) do
        local seconds = directRun(snapshot, missed.point, position, sample, missed.localRange)
        if seconds and seconds < remaining then return true end
    end
end

-- Keep the confirmed upgrade first, then the largest individual payout.
local function addCoin(stop, step)
    stop.total = stop.total + step.coinReward
    if not stop.lead or (not stop.gear and step.coinReward > stop.lead.coinReward) then
        stop.follow, stop.lead = stop.lead, step
    elseif not stop.follow or step.coinReward > stop.follow.coinReward then
        stop.follow = step
    end
end

-- Compare the walking cost once per exact destination. Keep the complete
-- stop out of the comparison if even one shared delivery is uncertain.
local function coinStops(eligible, ranks, runs, limit, first)
    if not runs[first] or (ranks[first] ~= 10 and ranks[first] ~= 11) then return end
    local stops, ordered, seen = {}, {}, {}
    for _, step in ipairs(eligible) do
        local point = step.point
        if (step.shareable or runs[step]) and step.phase == "turnIn" and (step.goal == "quests" or step.goal == "gear")
            and app.Routes.distance(first.point, point) and not (step.costs and step.costs.cash) then
            local column = stops[point.x] or {}
            stops[point.x] = column
            local stop = column[point.y]
            if not stop then
                stop = { total = 0, count = 0 }
                column[point.y] = stop
                ordered[#ordered + 1] = stop
            end
            if not step.quest or seen[step.quest] then return end
            seen[step.quest] = true
            if runs[step] and step.priority == first.priority and (ranks[step] == 10 or ranks[step] == 11)
                and app.Character.emptyQuestExtras(step.quest) then
                if stop.seconds and stop.seconds ~= runs[step] then return end
                stop.seconds = runs[step]
                stop.count = stop.count + 1
                addCoin(stop, step)
            elseif step == first then
                return
            else
                stop.incomplete = true
            end
        end
    end
    local best, second
    for _, stop in ipairs(ordered) do
        if stop.lead and (not limit or stop.seconds <= limit) then
            if stop.incomplete then return end
            if not best or stop.total * best.seconds > best.total * stop.seconds then
                best, second = stop, best
            elseif not second or stop.total * second.seconds > second.total * stop.seconds then
                second = stop
            end
        end
    end
    return best, second, ordered
end

local function promoteStop(eligible, best)
    -- Keep one current cue and one follow-up. Further receipts trigger a
    -- fresh plan, never automatic completion of the other quests here.
    local function promote(choice, slot)
        for index = slot, #eligible do
            if eligible[index] == choice then
                if index ~= slot then table.insert(eligible, slot, table.remove(eligible, index)) end
                return
            end
        end
    end
    promote(best.lead, 1)
    if best.follow then promote(best.follow, 2) end
end

local function compareRuns(eligible, ranks, runs, limit)
    local best, second, stops = coinStops(eligible, ranks, runs, limit, eligible[1])
    if not second then return end
    local alternatives = {}
    for _, stop in ipairs(stops) do
        if stop ~= best and stop.lead and (not limit or stop.seconds <= limit) then
            alternatives[#alternatives + 1] = {
                point = stop.lead.point, localRange = stop.lead.localRange, amount = stop.total,
            }
        end
    end
    promoteStop(eligible, best)
    return { step = best.lead, amount = best.total, count = best.count, time = clockText(best.seconds),
        coinAlternatives = alternatives,
        alternative = second.total, otherCount = second.count, otherTime = clockText(second.seconds),
        listedAlternative = second.lead.databasePoint,
        tied = best.total * second.seconds == second.total * best.seconds }
end

local function groupHandIns(eligible, point)
    local seen, stops, ordered = {}, {}, {}
    for _, step in ipairs(eligible) do
        local destination = step.point
        if step.phase == "turnIn" and step.quest and app.Routes.distance(point, destination) then
            if seen[step.quest] then return end
            seen[step.quest] = true
            local column = stops[destination.x] or {}
            stops[destination.x] = column
            local group = column[destination.y]
            if not group then
                group = {}
                column[destination.y] = group
                ordered[#ordered + 1] = group
            end
            group[#group + 1] = step
        end
    end
    return stops, ordered
end

-- A listed destination proves no shared stop. Only total complete,
-- independent native payments at exactly the same point.
local function openGoldWalk(eligible, snapshot, position, companion, plan)
    local _, groups = groupHandIns(eligible, position)
    if not groups then return end
    local stops = {}
    for _, group in ipairs(groups) do
        local stop = { total = 0, count = #group }
        local remote = app.Routes.distance(position, group[1].point) > app.Routes.serviceRange
        for _, step in ipairs(group) do
            local native = step.questWaypoint and step.shareable and step.noRewardItems and not step.travelLabel
            local listed = #group == 1 and step.databasePoint and step.listedCoinOnly and step.localRange
            if not ((native or listed) and step.goal == "quests" and step.ordinaryQuest and step.oneTimeQuest
                and step.soloQuest and step.coinReward and step.coinReward > 0)
                or step.key == companion or step.fallback or step.conflict or step.costs or step.progressionGoal
                or step.attunement or step.resetKind or step.legacyPoint or step.handInContinuation or step.conversationHandIn
                or step.road or step.sessionWork or step.npcApproach or step.inDungeon or step.trivialQuest
                or step.item or step.questRewards or step.gearComparison or step.chainNext or step.tradeFollowUp
                or step.readyHandIn or (not remote and not app.Character.emptyQuestExtras(step.quest)) then
                stop.lead = nil
                break
            end
            addCoin(stop, step)
        end
        if stop.lead and remote then
            plan.goldRanges = plan.goldRanges or {}
            plan.goldRanges[#plan.goldRanges + 1] = stop.lead.point
        elseif stop.lead then
            stops[#stops + 1] = stop
        end
    end
    local best, second = localGoldLeaders(stops, position, snapshot)
    if best then return { best = best, second = second, stops = stops } end
end

-- Without a play window, a direct walk needs a destination but no speed
-- sample. Only compare free personal upgrades with no other obligations.
local function openUpgrades(state, snapshot, eligible, position, companion)
    local gains, listed, measuredFarm = {}, nil, false
    for _, step in ipairs(eligible) do
        if step.openFarmRate or step.measuredAutoFarm then measuredFarm = true end
        if step.phase == "turnIn" and step.ordinaryQuest and step.oneTimeQuest and step.soloQuest and step.point
            and not (step.fallback or step.conflict or step.costs or step.progressionGoal or step.resetKind
                or step.attunement or step.legacyPoint or step.handInContinuation or step.conversationHandIn
                or step.key == companion or step.road or step.sessionWork or step.npcApproach) then
            if step.shareable and step.questWaypoint and not step.travelLabel and step.goal == "gear"
                and step.gearComparison and step.gearRewardSlots == 1 and step.gearRewardMoney ~= nil
                and app.Routes.distance(position, step.point)
                and not app.Routes.requiresApproach(position, step.point, snapshot)
                and app.GearPlan.readyRoleGain(state, snapshot, step) and app.Character.emptyQuestExtras(step.quest) then
                gains[step] = true
            elseif step.listedReward and step.databasePoint and step.localRange and step.goal == "quests"
                and not (step.questTiming or step.item or step.questRewards or step.gearComparison or step.chainNext
                    or step.tradeFollowUp or step.readyHandIn or step.trivialQuest or step.inDungeon) then
                listed = listed or {}
                listed[#listed + 1] = step
            end
        end
    end
    -- A provider point can locate one reward. Never bundle it, use it
    -- as timing evidence, or replace a measured farm on its authority.
    if listed and not measuredFarm then
        local stops = groupHandIns(eligible, position)
        for _, step in ipairs(listed) do
            local point = step.point
            local group = stops and point and stops[point.x] and stops[point.x][point.y]
            if group and #group == 1 and group[1] == step and app.Character.emptyQuestExtras(step.quest)
                and app.GearPlan.applyListedReward(state, snapshot, step) then
                gains[step] = true
            end
        end
    end
    return gains
end

-- A different destination adds a time trade-off. Compare only unbundled
-- deliveries with a direct run and the same priority and equipment slot.
local function compareGearRuns(state, snapshot, eligible, ranks, times, first, limit)
    if not times[first] or (ranks[first] ~= 10 and ranks[first] ~= 11) then return end
    local stops = groupHandIns(eligible, first.point)
    if not stops then return end
    local rewards = {}
    for _, step in ipairs(eligible) do
        if times[step] and (not limit or times[step] <= limit) and step.quest
            and (ranks[step] == 10 or ranks[step] == 11)
            and step.priority == first.priority and app.Routes.distance(first.point, step.point)
            and step.gearComparison.inventorySlot == first.gearComparison.inventorySlot then
            if #stops[step.point.x][step.point.y] ~= 1 then return end
            rewards[#rewards + 1] = step
        end
    end
    local index, stat, alternative, field = app.GearPlan.bestReadyReward(state, snapshot, rewards, times)
    if not index then return end
    local winner = rewards[index]
    return winner, stat .. " for the same slot. No hand-in fee. Estimated direct run "
        .. clockText(times[winner]) .. " vs " .. clockText(times[alternative]) .. "."
        .. (alternative.databasePoint and " The other run uses a listed turn-in." or "") .. " Terrain can add time.", field
end

local function questTrip(snapshot, point)
    local seconds = directRun(snapshot, point)
    if seconds == 0 then return "Already within arrival range." end
    if seconds then
        return "Direct run  about " .. clockText(seconds) .. ". Terrain and quest work can add time."
    end
end

local function questBenefit(step, snapshot, payout)
    local note = not step.chainNext and app.Questie and app.Questie.benefit(step.quest, snapshot.observedAt)
    if not payout and Evidence.integer(step.coinReward) and step.coinReward > 0 then
        local coin = "Quest reward  " .. step.coinReward .. " copper before travel."
        note = note and (coin .. "\n" .. note) or coin
    end
    return note
end

local function sameQuestSlot(carried, reward)
    return carried.gearCarried and carried.autoRoleStats and reward.quest and reward.phase == "turnIn"
        and reward.gearRewardSlots == 1 and reward.gearComparison and carried.gearSlot
        and carried.gearSlot == reward.gearComparison.inventorySlot
end

-- A trip can be reconsidered only before commitment and for a single
-- ordinary stop. Keep any other benefit or incomplete reward evidence.
local function ordinaryDelivery(remote)
    return remote.phase == "turnIn" and remote.ordinaryQuest and remote.soloQuest
        and remote.oneTimeQuest and remote.shareable and remote.questWaypoint and remote.point
        and not (remote.costs or remote.progressionGoal or remote.resetKind or remote.attunement
            or remote.legacyPoint or remote.conversationHandIn or remote.road or remote.sessionWork
            or remote.npcApproach or remote.conflict or remote.questTiming or remote.chainNext
            or remote.tradeFollowUp or remote.readyHandIn or remote.trivialQuest
            or remote.handInContinuation or remote.databasePoint or remote.travelLabel)
end

local function singleDeliveryTrip(state, snapshot, eligible, remote)
    local ledger = state.flight
    if not ordinaryDelivery(remote)
        or (ledger and ((ledger.spent or 0) > 0 or (ledger.reservation and ledger.intent ~= remote.flightIntent))) then return end
    local destinations = groupHandIns(eligible, remote.point)
    return destinations and #destinations[remote.point.x][remote.point.y] == 1
        and app.Character.emptyQuestExtras(remote.quest) and not questBenefit(remote, snapshot, true)
end

local function watchTrip(plan, snapshot, remaining, timing)
    plan.sessionRecheckAt = math.min(plan.sessionRecheckAt,
        snapshot.observedAt + math.min(remaining - timing.maximum, timing.expiresAt - snapshot.serverTime))
end

local function sameJourney(edge, timing, other, sample)
    return other and sample and edge.mode == other.mode and edge.fare == other.fare
        and edge.landing == other.landing and timing.minimum == sample.minimum
        and timing.maximum == sample.maximum and timing.travelMaximum == sample.travelMaximum
end

-- Price the complete native stop before removing anything from eligibility.
-- One unknown, protected or differently routed member invalidates the sum.
local function priceDelivery(state, snapshot, group, measured, plan, home, limits, remaining, personal)
    local step, ledger = group[1], state.flight
    local edge, gross, vendor = step.handInEdge, 0
    if not edge or not measured[step] or (ledger and (ledger.pending or (ledger.spent or 0) > 0)) then return end
    for _, member in ipairs(group) do
        if not ordinaryDelivery(member) or member.goal ~= "quests" or member.item or member.gearComparison
            or limits[member] ~= limits[step] or not sameJourney(edge, measured[step], member.handInEdge, measured[member])
            or not app.Character.emptyQuestExtras(member.quest) or questBenefit(member, snapshot, true) then return end
        local amount = member.noRewardItems and member.coinReward or (member.noCoinOrItems and not member.questRewards and 0)
        -- A weaker item can still have resale value. Compare cheaper
        -- routes on quest coin alone before considering a possible sale.
        local item = member.fixedReplacement
        if not amount and personal and #group == 1 and item and item.vendorPrice and member.coinReward
            and edge.mode == "taxi" and edge.fare >= member.coinReward
            and not (ledger and ledger.reservation and ledger.intent ~= member.flightIntent)
            and app.GearPlan.wornBeatsReward(state, snapshot, item) then
            amount, vendor = member.coinReward, item.vendorPrice
        end
        if not amount then return end
        gross = gross + amount
    end
    if gross == 0 and edge.mode ~= "taxi" then return end
    local quote = { title = step.title, count = #group, gross = gross, offered = edge.fare, vendor = vendor }
    -- Even a profitable fast flight may cost most of the reward. Price
    -- alternatives only after verifying every delivery at this stop.
    if edge.mode == "taxi" and (edge.fare > 0 or gross == 0) then
        if plan.sessionRecheckAt then
            watchTrip(plan, snapshot, remaining, measured[step])
        end
        local timing, alternative
        if gross > 0 then
            for _, member in ipairs(group) do
                local sample, route = app.Routes.measuredApproach(state, snapshot, member,
                    Evidence.value(snapshot, "position"), home, limits[member], gross)
                if member == step then
                    timing, alternative = sample, route
                elseif (alternative and not sameJourney(alternative, timing, route, sample))
                    or (not alternative and route) then return end
            end
        end
        if not timing then
            if edge.fare < gross then return end
            if vendor and gross + vendor > edge.fare then
                step.resale = quote
                return
            end
            quote.skipped, plan.skippedFare = true, quote
        else
            if edge.fare < gross and alternative.fare < edge.fare then
                quote.otherSeconds = clockText(measured[step].maximum)
                quote.seconds = clockText(timing.maximum)
            end
            for _, member in ipairs(group) do
                measured[member], member.handInEdge = timing, alternative
            end
        end
    end
    -- A better route still carries an item. Keep it out of cash-only rankings.
    if vendor and not quote.skipped then
        step.gearDelivery = quote
        return
    end
    plan.deliveryQuotes = plan.deliveryQuotes or {}
    for _, member in ipairs(group) do plan.deliveryQuotes[member] = quote end
end

local function priceDeliveries(state, snapshot, eligible, measured, plan, home, limits, remaining, personal)
    local visited = {}
    local function price(step)
        if visited[step] or not measured[step] or not step.handInEdge
            or step.goal ~= "quests" or not ordinaryDelivery(step) then return end
        local stops = groupHandIns(eligible, step.point)
        local column = stops and stops[step.point.x]
        local group = column and column[step.point.y]
        if not group then return end
        for _, member in ipairs(group) do visited[member] = true end
        priceDelivery(state, snapshot, group, measured, plan, home, limits, remaining, personal)
    end

    -- Current unbooked Auto farm and personal delivery quotes can compete
    -- again. Keep unrelated commitments unless their stop split.
    local ledger = state.flight
    if ledger and ledger.reservation and not app.Budget.deliveryOffer(state, snapshot)
        and not (snapshot.taxiOpen and app.Economy.farmQuote(state)) then
        for _, step in ipairs(eligible) do
            if step.flightIntent == ledger.intent then
                price(step)
                break
            end
        end
        if not plan.skippedFare then return end
    end
    for _, step in ipairs(eligible) do price(step) end
end

-- Compare complete, equally ranked cash stops before considering gear or
-- local work. The remaining queue only needs the best remote alternative.
local function compareDestinations(eligible, ranks, plan, measured, priorityOrder, snapshot, remaining)
    local quotes, first = plan.deliveryQuotes, eligible[1]
    if not quotes or not quotes[first] or ranks[first] ~= 7 then return end
    if #eligible <= quotes[first].count then return end
    local stops, limit = {}, 0
    for i, step in ipairs(eligible) do
        local quote = quotes[step]
        if not quote or priorityOrder(first, step) ~= nil then break end
        if not stops[quote] then
            stops[quote] = { lead = step, count = 0, net = quote.gross - step.handInEdge.fare,
                time = measured[step].maximum, fare = step.handInEdge.fare }
        end
        stops[quote].count = stops[quote].count + 1
        limit = i
    end
    if limit <= quotes[first].count then return end
    local function better(a, b)
        if not b then return true end
        local left, right = a.net * b.time, b.net * a.time
        if left ~= right then return left > right end
        return a.fare < b.fare
    end
    local best, second
    for i = 1, limit do
        local step = eligible[i]
        local quote = quotes[step]
        local stop = stops[quote]
        if stop.count ~= quote.count or stop.net <= 0 then return end
        if step == stop.lead then
            if better(stop, best) then
                second, best = best, stop
            elseif better(stop, second) then
                second = stop
            end
        end
    end
    if not second then return end
    local winner = quotes[best.lead]
    winner.comparison = { time = clockText(best.time), otherTime = clockText(second.time),
        title = second.lead.title, net = second.net, count = second.count,
        tied = best.net * second.time == second.net * best.time, cheaper = best.fare < second.fare }
    local keep = 0
    for i, step in ipairs(eligible) do
        if i <= limit then watchTrip(plan, snapshot, remaining, measured[step]) end
        if i > limit or quotes[step] == winner then
            keep = keep + 1
            eligible[keep] = step
        end
    end
    for i = #eligible, keep + 1, -1 do eligible[i] = nil end
end

-- Compare against the first independent alternative only when the entire
-- stop leads the ranking. Never jump over an unrelated commitment.
local function leadingDelivery(eligible, ranks, plan)
    local quote = plan.deliveryQuotes and plan.deliveryQuotes[eligible[1]]
    if not quote or quote.gross <= 0 then return end
    for i = 1, quote.count do
        local member = eligible[i]
        if ranks[member] ~= 7 or plan.deliveryQuotes[member] ~= quote then return end
    end
    return quote
end

-- A free upgrade can be reviewed before departure without pricing stats
-- in copper. Keep comparable items together for the usual slot comparison.
local function preferGearBeforeCashTrip(state, snapshot, eligible, ranks, plan, timing)
    local quote = leadingDelivery(eligible, ranks, plan)
    if not quote then return end
    local promoted
    for i = quote.count + 1, #eligible do
        local step = eligible[i]
        if ranks[step] ~= 8 then break end
        if app.GearPlan.freeCarriedUpgrade(state, snapshot, step) then
            ranks[step], promoted = 4, true
        end
    end
    if not promoted then return end
    local edge = eligible[1].handInEdge
    plan.gearBeforeTrip = { mode = edge.mode, fare = edge.fare, net = quote.gross - edge.fare, count = quote.count,
        minimum = clockText(timing.minimum), maximum = clockText(timing.measuredMaximum or timing.travelMaximum or timing.maximum) }
    plan.preserveCurrent = true
    return true
end

-- An item just received may already beat the reward at the next stop.
local function preferOwnedReward(state, snapshot, eligible, ranks, timing)
    local reward = eligible[1]
    if not reward or ranks[reward] ~= (timing and 7 or 5) or not reward.gearComparison
        or not Evidence.integer(reward.gearRewardMoney) or (not timing and reward.gearRewardMoney ~= 0)
        or not (reward.soloQuest and reward.oneTimeQuest and reward.shareable and reward.questWaypoint)
        or reward.costs or reward.progressionGoal or reward.attunement or reward.resetKind
        or reward.legacyPoint or reward.tradeFollowUp or reward.chainNext or reward.trivialQuest
        or reward.questTiming or reward.conversationHandIn or reward.readyHandIn then return end
    local options = {}
    for i = 2, #eligible do
        local step = eligible[i]
        if ranks[step] < 8 then return end
        if ranks[step] == 8 and step.carriedStatGain and sameQuestSlot(step, reward)
            and app.GearPlan.freeCarriedUpgrade(state, snapshot, step) then
            options[#options + 1] = step
        end
    end
    if #options == 0 then return end
    if timing then
        if not singleDeliveryTrip(state, snapshot, eligible, reward) then return end
    elseif not app.Character.emptyQuestExtras(reward.quest) or questBenefit(reward, snapshot) then return end
    local carried = app.GearPlan.bestCarried(options, 1, nil, snapshot)
    local note, field = app.GearPlan.carriedRewardAdvantage(state, snapshot, carried, reward, timing)
    if note then
        if timing then
            local edge = reward.handInEdge
            local travel = edge.mode == "taxi" and ("flight for " .. edge.fare .. " copper")
                or (edge.mode == "hearth" and "Hearthstone trip" or "tram ride")
            note = note .. "\nNo trip needed for this upgrade. The " .. travel .. " took " .. clockText(timing.minimum)
                .. " at best before the hand-in."
            if reward.gearRewardMoney > 0 then
                note = note .. "\nThe quest still pays " .. reward.gearRewardMoney
                    .. " copper before travel. Auto will recheck the trip after a gear change."
            end
        end
        promoteStop(eligible, { lead = carried })
        return { step = carried, note = note, field = field }
    end
end

-- Every delivery at the exact point must qualify. Keep a second upgrade
-- separate until all coin companions have been ranked.
local function rewardStop(state, snapshot, group, ranks, gear, runs, window)
    local stop = { total = 0, count = #group, gearCount = 0 }
    local second
    for _, step in ipairs(group) do
        -- A listed point can only stand alone against another destination.
        -- Never pool its rewards or use it to displace a measured farm.
        if step.databasePoint and (window or #group ~= 1) then return end
        local seconds = gear[step] or runs[step]
        if not seconds or (stop.seconds and seconds ~= stop.seconds)
            or (ranks[step] ~= 10 and ranks[step] ~= 11) or step.chainNext or step.tradeFollowUp
            or step.readyHandIn or step.trivialQuest or not app.Character.emptyQuestExtras(step.quest) then return end
        if not window and runs[step] and questBenefit(step, snapshot, true) then return end
        stop.seconds = seconds
        if gear[step] then
            if not app.GearPlan.readyRoleGain(state, snapshot, step) then return end
            stop.total = stop.total + step.gearRewardMoney
            stop.gearCount = stop.gearCount + 1
            if stop.gear then
                second = second or step
            else
                stop.gear, stop.follow, stop.lead = true, stop.lead, step
            end
        else
            if stop.priority and stop.priority ~= step.priority then return end
            stop.priority = step.priority
            addCoin(stop, step)
        end
    end
    if second then
        if not app.GearPlan.independentRewards(state, snapshot, group, gear, stop.gearCount) then return end
        stop.follow = second
    end
    if stop.total > 0 or (stop.gear and not window) then return stop end
end

local function bestUpgradeStop(state, snapshot, upgrades, gear, stops)
    local base = upgrades[1]
    for _, step in ipairs(upgrades) do
        if stops[step].gearCount > 1 or step.priority ~= base.priority
            or step.gearComparison.inventorySlot ~= base.gearComparison.inventorySlot then return end
    end
    local index, advantage, other, field = app.GearPlan.bestReadyReward(state, snapshot, upgrades, gear, stops)
    if index then
        local winner = stops[upgrades[index]]
        winner.statField = field
        return winner, advantage, stops[other]
    end
end

-- Compare complete destinations. Never compare a gear delivery against
-- its own coin companion or give a stat an invented cash value.
local function gearWithCoin(state, snapshot, eligible, ranks, gear, runs, limit, plan)
    local first = eligible[1]
    if not (runs[first] or gear[first]) or (ranks[first] ~= 10 and ranks[first] ~= 11) then return end
    local _, groups = groupHandIns(eligible, first.point)
    if not groups then return end
    local coin, shared, upgrades, stops, gold = nil, false, {}, {}, {}
    for _, group in ipairs(groups) do
        local relevant
        for _, step in ipairs(group) do
            local seconds = runs[step] or gear[step]
            if seconds and (not limit or seconds <= limit) then relevant = true break end
        end
        if relevant then
            local stop = rewardStop(state, snapshot, group, ranks, gear, runs)
            if not stop then return end
            if stop.gear then
                upgrades[#upgrades + 1] = stop.lead
                stops[stop.lead] = stop
                shared = shared or stop.count > 1
            else
                if coin and coin.priority ~= stop.priority then return end
                gold[#gold + 1] = stop
                if not coin or stop.total * coin.seconds > coin.total * stop.seconds then coin = stop end
            end
        end
    end
    if #upgrades > 0 and #gold > 1 then
        plan.gearAlternatives = { stops = gold, best = coin }
    end
    local best, alternative, stat, note
    if shared and #upgrades > 1 then
        best, stat, alternative = bestUpgradeStop(state, snapshot, upgrades, gear, stops)
        if not best then return end
        if coin and (best.seconds > coin.seconds or best.total < coin.total) then return end
    elseif coin then
        for _, step in ipairs(upgrades) do
            local stop = stops[step]
            if (not gear[first] or first == step) and stop.seconds <= coin.seconds and stop.total >= coin.total then
                best, alternative = stop, coin
                break
            end
        end
    end
    if not best then
        -- A longer upgrade run cannot displace the current coin stop. Keep
        -- either incumbent's concrete benefit visible during the trade-off.
        local upgrade = #upgrades == 1 and stops[upgrades[1]]
        if upgrade and coin and first == upgrade.lead and upgrade.total < coin.total then
            plan.gearOffer = { step = first, amount = upgrade.total, count = upgrade.count,
                time = clockText(upgrade.seconds), alternative = coin.total, otherCount = coin.count,
                otherTime = clockText(coin.seconds), listedAlternative = coin.lead.databasePoint }
        elseif upgrade and coin and upgrade.total >= coin.total and upgrade.seconds > coin.seconds then
            if first == coin.lead then
                first.travelLabel = "Collect quest gold"
                first.reason = "The gear upgrade takes a longer run of about " .. clockText(upgrade.seconds)
                    .. ".\n" .. (first.reason or "")
            elseif first == upgrade.lead then
                first.travelLabel = "Claim gear upgrade"
                first.reason = "The coin-only stop is closer at about " .. clockText(coin.seconds)
                    .. ", but this stop also improves your gear.\n" .. (first.reason or "")
            end
        end
        return
    end
    -- When coin leads, the first upgrade that beats it is only a baseline.
    -- Apply the same comparison as on the next refresh with gear leading.
    if not shared and coin and not gear[first] and #upgrades > 1 then
        local winner, reason, field = compareGearRuns(state, snapshot, eligible, ranks, gear, best.lead, limit)
        if winner then
            best, note = stops[winner], reason
            best.statField = field
        end
    end
    promoteStop(eligible, best)
    return { step = best.lead, gear = true, gearCount = best.gearCount, amount = best.total, count = best.count, follow = best.follow,
        time = clockText(best.seconds), alternative = alternative.total, otherCount = alternative.count,
        otherTime = clockText(alternative.seconds), listedAlternative = alternative.lead.databasePoint,
        statComparison = stat, statField = best.statField }, note
end

local function resolveWalkTie(state, snapshot, gear, best, tied)
    if tied then
        local upgrades, stops = {}, {}
        for i, stop in ipairs(tied) do
            upgrades[i], stops[stop.lead] = stop.lead, stop
        end
        local winner, advantage = bestUpgradeStop(state, snapshot, upgrades, gear, stops)
        if winner then return winner, advantage end
    end
    return best
end

local function compareFarmTrip(snapshot, eligible, ranks, plan, timing, remaining)
    local quote = leadingDelivery(eligible, ranks, plan)
    if not quote or not plan.sessionRecheckAt then return end
    local index = quote.count + 1
    local remote, farm = eligible[1], eligible[index]
    if not (farm and ranks[farm] == 8 and farm.measuredAutoFarm and farm.farmEstimate)
        or farm.costs or not (farm.exceptionalLocalFarm or farm.farmTravel) then return end
    for i = index + 1, #eligible do
        if ranks[eligible[i]] < 10 then return end
    end
    local edge = remote.handInEdge
    local net = quote.gross - edge.fare
    local estimate = farm.farmEstimate
    local low, seconds
    if farm.farmTravel then
        -- Only compare distinct destination maps. A shared landing
        -- may support both objectives with a single fare.
        if not estimate.longest or not snapshot.autoFarmBaseline or remote.point.map == farm.point.map then return end
        seconds = math.floor(math.min(timing.minimum, estimate.window))
        local high
        low, high = app.Economy.autoTripValue(snapshot.autoFarmBaseline, { vendorLow = estimate.lowRate },
            estimate.longest, estimate.fare, seconds)
        plan.farmTripComparison = { step = remote, material = farm.itemName, time = clockText(seconds), high = high,
            low = low, travel = clockText(estimate.longest), fare = estimate.fare, mode = estimate.mode }
        plan.sessionRecheckAt = math.min(plan.sessionRecheckAt, farm.travelRecheckAt)
        if not low or low <= 0 or low < math.max(net, high) * 1.5 then low = nil end
    else
        low, seconds = app.Economy.localFarmPremium(estimate, timing.minimum, net)
    end
    -- A farm that loses to the trip is still a benchmark for a walk.
    -- Only pass through the one fully qualified alternative checked above.
    if not low then return farm end
    watchTrip(plan, snapshot, remaining, timing)
    eligible[1], eligible[index] = farm, remote
    plan.localFarmReturn = { step = farm, low = low, time = clockText(seconds), otherTime = clockText(timing.minimum),
        journey = plan.farmTripComparison,
        trip = { mode = edge.mode, fare = edge.fare, gross = quote.gross, count = quote.count, net = net } }
end

-- A measured journey proves the trip fits, not that its reward pays
-- better. Use the chosen edge's current price, never a sample's fare.
local function compareHandInTrip(state, snapshot, eligible, ranks, gear, runs, plan, timing, remaining, missedRuns, farm)
    local quote = leadingDelivery(eligible, ranks, plan)
    if not quote or not plan.sessionRecheckAt then return end
    local remote = eligible[1]
    local edge = remote.handInEdge
    for i = quote.count + 1, #eligible do
        if eligible[i] ~= farm and ranks[eligible[i]] < 10 then return end
    end
    local _, groups = groupHandIns(eligible, Evidence.value(snapshot, "position"))
    if not groups then return end
    local estimate = farm and farm.farmEstimate
    local watch = { minimum = timing.minimum, net = quote.gross - edge.fare,
        farmWindow = estimate and estimate.window }
    for _, group in ipairs(groups) do
        local stop = rewardStop(state, snapshot, group, ranks, gear, runs)
        if stop and not stop.lead.databasePoint and (not estimate
            or app.Economy.beatsFarm(snapshot, estimate, stop.total, stop.gear)) then
            watch[#watch + 1] = stop
        end
    end
    -- A missed walk must qualify again from scratch. Its old point
    -- can trigger a refresh, never a reward or an assumed saving.
    for _, missed in ipairs(missedRuns or {}) do
        if missed.handIn then
            watch.missed = watch.missed or {}
            watch.missed[#watch.missed + 1] = missed
        end
    end
    if #watch == 0 and not watch.missed then return end
    local leader, _, tied = bestTripWalk(watch)
    local best, stat = resolveWalkTie(state, snapshot, gear, leader, tied)
    watch.step, watch.rateLeader, watch.tied = best and best.lead or remote, leader, tied
    plan.tripWalks = watch
    if not best then return end
    watchTrip(plan, snapshot, remaining, timing)
    promoteStop(eligible, best)
    return { step = best.lead, gear = best.gear, gearCount = best.gearCount, statComparison = stat, statField = best.statField, count = best.count, follow = best.follow,
        time = clockText(best.seconds), amount = best.total, otherTime = clockText(timing.minimum),
        farm = estimate, material = farm and farm.itemName, farmTime = estimate and clockText(estimate.window),
        mode = estimate and estimate.mode, travelTime = estimate and estimate.mode and clockText(estimate.travel),
        trip = { mode = edge.mode, fare = edge.fare, gross = quote.gross, count = quote.count, net = watch.net } }
end

-- Compare one walk against the high observed rate and fastest measured
-- trip. Reconsider the farm only after fresh quest and fare observations.
local function preferPayoutToFarm(state, snapshot, eligible, ranks, gear, runs, plan, missedRuns, tier)
    local farm = eligible[1]
    local estimate = farm.farmEstimate
    if not estimate or (ranks[farm] or tier(farm)) ~= 8 or not plan.sessionRecheckAt then return end
    if farm.travelRecheckAt then
        plan.sessionRecheckAt = math.min(plan.sessionRecheckAt, farm.travelRecheckAt)
    end
    local _, groups = groupHandIns(eligible, Evidence.value(snapshot, "position"))
    if not groups then return end
    local best, duration, tied, stat
    local watch = { window = estimate.window, stops = {} }
    for _, missed in ipairs(missedRuns or {}) do
        if missed.handIn then
            watch.stops[#watch.stops + 1] = { point = missed.point, localRange = missed.localRange, fits = false }
        end
    end
    for _, group in ipairs(groups) do
        local stop = rewardStop(state, snapshot, group, ranks, gear, runs, estimate.window)
        if stop and app.Economy.beatsFarm(snapshot, estimate, stop.total, stop.gear) then
            stop.walk = { point = stop.lead.point, localRange = stop.lead.localRange,
                amount = stop.total, gear = stop.gear, fits = stop.seconds < estimate.window, seconds = stop.seconds }
            watch.stops[#watch.stops + 1] = stop.walk
        end
        if stop and stop.walk and stop.walk.fits then
            best, duration, tied = rankWalk(stop, stop.seconds, best, duration, tied)
        end
    end
    if #watch.stops > 0 then
        watch.step, plan.farmWalks = farm, watch
    end
    if not best then return end
    -- Resolve only the best rate. Equal rates can still trade more
    -- travel for more coin, so require dominance on both as well.
    best, stat = resolveWalkTie(state, snapshot, gear, best, tied)
    watch.step, watch.lead = best.lead, best.walk
    for _, other in ipairs(watch.stops) do
        if other.gear then other.tied = other.amount * best.seconds == best.total * other.seconds end
    end
    promoteStop(eligible, best)
    return { step = best.lead, gear = best.gear, gearCount = best.gearCount, statComparison = stat, statField = best.statField, amount = best.total, time = clockText(best.seconds),
        count = best.count, follow = best.follow,
        farm = estimate, otherTime = clockText(estimate.window), material = farm.itemName, mode = farm.farmTravelMode,
        travelTime = estimate.travel > 0 and clockText(estimate.travel) or nil }
end

-- A saved Auto choice is not a commitment. Reconsider an ordinary walk
-- only when the log positively reports empty reward lists. Never take
-- away a shared stop or a known unlock, reputation gain or paid trip.
local function preferRewardedRun(state, snapshot, eligible, ranks, empty, gear, coin)
    local first = eligible[1]
    if not (empty[first] or gear[first] or coin[first]) then return end
    if ranks[first] ~= 10 and ranks[first] ~= 11 then return end
    -- Keep the explanation after the winning task becomes the current task.
    local routine = empty[first] and first
    if not routine then
        for _, step in ipairs(eligible) do
            if empty[step] and app.Routes.distance(first.point, step.point)
                and (not routine or empty[step] < empty[routine]) then routine = step end
        end
    end
    if not routine or not app.Character.emptyQuestExtras(routine.quest) or questBenefit(routine, snapshot) then return end
    local counts = groupHandIns(eligible, routine.point)
    if not counts or #counts[routine.point.x][routine.point.y] ~= 1 then return end
    local limit, choice = empty[routine]
    for i, step in ipairs(eligible) do
        local seconds = gear[step] or coin[step]
        if seconds and seconds <= limit and (ranks[step] == 10 or ranks[step] == 11)
            and app.Routes.distance(first.point, step.point) and app.Character.emptyQuestExtras(step.quest) then
            if gear[step] and app.GearPlan.readyRoleGain(state, snapshot, step) then
                choice = i
                break
            elseif coin[step] and not choice then
                choice = i
            end
        end
        if first ~= routine then break end
    end
    if not choice then return nil, routine end
    if choice > 1 then table.insert(eligible, 1, table.remove(eligible, choice)) end
    return limit, routine
end

function Planner.describeQuest(plan, snapshot)
    local step = plan.current
    if not step or not step.quest or step.conflict or step.fallback then return end
    local run = (plan.runReturn and plan.runReturn.step == step) or (plan.gearOffer and plan.gearOffer.step == step)
    local note = questBenefit(step, snapshot, plan.payout or run or (plan.delivery and plan.delivery.fare))
    local travel = not run and not plan.gearRun and step.approachPoint and step.bearing and questTrip(snapshot, step.approachPoint)
    if travel then note = (note and (note .. "\n") or "") .. travel end
    if note then step.reason = note .. "\n" .. (step.reason or "") end
end

local function skippedQuest(step, snapshot, cost)
    local note = questBenefit(step, snapshot)
    local point = step.point or (step.databaseStop and step.databaseStop.point)
    local travel = point and questTrip(snapshot, point)
    local reason = "Skipped " .. (step.title or "this quest") .. ". "
    if cost then
        reason = reason .. (step.chargeReason or "The hand-in cost is unconfirmed.")
    elseif step.runTooLong then
        reason = reason .. "The estimated run leaves no time to finish."
    else
        reason = reason .. "No usable route to the hand-in is confirmed."
    end
    reason = reason .. "\n" .. (note or "No confirmed return for this trip.")
    if not travel then
        local position = Evidence.value(snapshot, "position")
        if point and position and point.map == position.map and app.Routes.distance(position, point)
            and not app.Routes.requiresApproach(position, point, snapshot) then
            travel = "Run time unknown. No usable speed reading."
        end
    end
    reason = reason .. "\n" .. (travel or "Travel time unknown. No confirmed route from your position.")
    if step.databaseStop then reason = reason .. "\nListed stop  " .. step.databaseStop.text .. "." end
    local result = status("No verified task", reason)
    result.chargeState = cost and step.chargeState or nil
    result.chargeRead = cost and step.chargeRead or nil
    result.skippedQuest = cost and "quest charge" or (step.runTooLong and "quest time" or "quest route")
    return result
end

function Planner.handInResetNote(step)
    if step.resetIn then
        local kind = step.resetKind and (step.resetKind .. " ") or ""
        return "The " .. kind .. "reset is in " .. clockText(step.resetIn) .. "."
    end
end

function Planner.timingSummary(timing)
    local range = clockText(timing.minimum)
    if timing.maximum ~= timing.minimum then range = range .. " to " .. clockText(timing.maximum) end
    local samples = timing.count == 1 and "1 recent visit" or (timing.count .. " recent visits")
    return "Average " .. clockText(timing.mean) .. " (" .. range .. ", " .. samples .. ")."
end

function Planner.attunementTimingSummary(total, forecast, remaining)
    local notes = {}
    if forecast then
        if forecast.fromReady then
            notes[#notes + 1] = "From your current position with this quest ready to turn in."
            if forecast.quests > 1 then
                notes[#notes + 1] = forecast.complete and "Through the final turn-in."
                    or ("Includes " .. forecast.quests .. " quests and their handoffs.")
            end
        elseif forecast.complete then
            notes[#notes + 1] = "From the current offer through the final turn-in."
        elseif forecast.quests == 1 then
            notes[#notes + 1] = "From the current offer through 1 quest."
        else
            notes[#notes + 1] = "From the current offer through " .. forecast.quests .. " quests and their handoffs."
        end
        local range = clockText(forecast.minimum)
        if forecast.maximum ~= forecast.minimum then range = range .. " to " .. clockText(forecast.maximum) end
        notes[#notes + 1] = "Combined average " .. clockText(forecast.mean) .. " (range " .. range .. ")."
        notes[#notes + 1] = "Allow " .. clockText(forecast.allowance) .. " with the planning margin."
        if forecast.quests > 1 then notes[#notes + 1] = "Recheck each later quest offer and its requirements." end
        if forecast.nextMaterials then notes[#notes + 1] = "Confirm materials for the next delivery." end
        if not forecast.complete then
            notes[#notes + 1] = "Time to finish the full attunement is unconfirmed."
        elseif remaining then
            notes[#notes + 1] = remaining > forecast.allowance and "This estimate fits your remaining play time."
                or "This estimate needs a longer play window."
        end
        return table.concat(notes, "\n")
    end
    local count, seconds, unmeasured = total.quests, total.workSeconds, total.unknownQuests
    if count == 1 then
        notes[#notes + 1] = "Recorded average time for 1 upcoming quest is " .. clockText(seconds) .. "."
    elseif count > 1 then
        notes[#notes + 1] = "Recorded average times add up to " .. clockText(seconds) .. " for " .. count .. " upcoming quests."
    end
    if unmeasured > 0 then
        notes[#notes + 1] = unmeasured .. (unmeasured == 1 and " quest without a remaining-time estimate."
            or " quests without remaining-time estimates.")
    end
    if total.handoffs > 0 then
        local basis = count > 0 and "Recorded quest and handoff time adds up to " or "Recorded handoff time adds up to "
        notes[#notes + 1] = basis .. clockText(seconds + total.handoffSeconds) .. "."
    end
    if total.approachSeconds then
        notes[#notes + 1] = "Allow up to " .. clockText(total.approachSeconds)
            .. " for the selected route to the current pickup. Allow time to interact."
    end
    if #notes > 0 then
        notes[#notes + 1] = "Allow for any other travel between steps. Time to finish the full attunement is unconfirmed."
        return table.concat(notes, "\n")
    end
end

local function matchTimeNote(step)
    local timing = step.matchTiming
    if not timing then return end
    local range = clockText(timing.minimum)
    if timing.maximum ~= timing.minimum then range = range .. " to " .. clockText(timing.maximum) end
    local subject = timing.count == 1 and "Your recent solo run took "
        or ("Your " .. timing.count .. " recent solo runs took ")
    local average = " Average " .. clockText(timing.mean) .. " including the queue."
    if timing.matchMean then
        average = average .. " Match time averaged " .. clockText(timing.matchMean) .. " across "
            .. timing.matchCount .. (timing.matchCount == 1 and " recorded match." or " recorded matches.")
    end
    return subject .. range .. " from queue to match completion." .. average
end

local moreMatches = "More matching visits are needed to plan what comes next."

local function inviteTimeNote(step, remaining)
    local note = "Recorded time from invite to match completion. " .. Planner.timingSummary(step.inviteTiming)
    if step.inviteBudget then
        note = note .. " Allow " .. clockText(step.inviteBudget) .. " from the invite with the planning margin."
        if remaining then
            note = note .. (remaining > step.inviteBudget and " This estimate fits your remaining play time."
                or " This estimate needs a longer play window.")
        end
    else
        note = note .. " " .. moreMatches
    end
    return note
end

local function activeMatchTimeNote(match, remaining, queued)
    local note = queued and ("You have waited " .. clockText(match.elapsed) .. ".")
        or ("Observed " .. clockText(match.elapsed) .. " since this match began.")
    if not match.timing then
        return note .. (queued and " The remaining queue and match time is unknown." or " Remaining match time is unconfirmed.")
    end
    note = note .. (queued and " Recorded time from this point in the queue to match completion. "
        or " Recorded time remaining at this point. ") .. Planner.timingSummary(match.timing)
    if match.allowance then
        note = note .. " Allow " .. clockText(match.allowance) .. (queued
            and " for the remaining wait and match with the planning margin." or " for the rest of the match with the planning margin.")
        if remaining then
            note = note .. (remaining > match.allowance and " This estimate fits your remaining play time."
                or " This estimate needs a longer play window.")
        end
    else
        note = note .. " " .. moreMatches
    end
    return note
end

local function gateBudget(step)
    return "Allow " .. clockText(step.dungeonBudget) .. " including about "
        .. clockText(step.dungeonRun) .. " to reach the entrance, your longest visit and two extra minutes."
end

local function dungeonTimeNote(step)
    local timing = step.dungeonTiming
    if not timing then return end
    local duration = clockText(timing.minimum)
    if timing.maximum ~= timing.minimum then duration = duration .. " to " .. clockText(timing.maximum) end
    local past = timing.count == 1 and "Your last visit to " or ("Your " .. timing.count .. " recent visits to ")
    return past .. (step.dungeonVisit or step.plannedDungeon).boss .. " took " .. duration .. " from this gate and back. Average "
        .. clockText(timing.mean) .. "."
end

function Planner.dungeonRemainderNote(result)
    local note, allowanceText
    if result.defeated then
        if not result.timing then return "Time to return from your current position is unconfirmed." end
        note = "Recorded returns after defeating " .. result.boss .. "."
        allowanceText = " to reach this entrance with the planning margin."
    else
        note = "Observed " .. clockText(result.elapsed) .. " since starting the visit at the entrance. Waiting for a confirmed defeat of "
            .. result.boss .. "."
        if not result.timing then return note .. " Time to defeat the boss and return is unconfirmed." end
        note = note .. " Comparable visits were also before the boss defeat at this elapsed time."
        allowanceText = " for the rest of the visit, including the return and planning margin."
    end
    note = note .. " " .. Planner.timingSummary(result.timing)
    if result.allowance then
        note = note .. " Allow " .. clockText(result.allowance) .. allowanceText
        if result.remaining then
            note = note .. (result.remaining > result.allowance and " This estimate fits your remaining play time."
                or " This estimate needs a longer play window.")
        end
    end
    return note
end

function Planner.questElapsedNote(step)
    if step.questElapsed then
        local elapsed = "Observed " .. clockText(step.questElapsed) .. " since accepting this quest."
        if step.attunementForecast and step.attunementForecast.fromReady then return elapsed end
        return elapsed .. " Time left on the current quest is unknown."
    end
end

local function activeQuestTiming(step)
    return step.readyHandIn or step.activeObjectiveTiming
end

local function questTimeNote(step, remaining, deferred)
    local active = activeQuestTiming(step)
    if active and not active.moving then
        local forecast = step.attunementForecast
        if not deferred and forecast and forecast.fromReady and forecast.complete and forecast.quests == 1 then return end
        local segment = active.done and (" From " .. active.done .. " of " .. active.required
            .. " objective kills through turn-in.") or " From a ready quest through turn-in."
        local note = Planner.timingSummary(active.timing) .. segment
        local allowance = active.allowance
        if allowance then
            note = note .. " Allow " .. clockText(allowance) .. " with the planning margin."
            if deferred then return note end
            if not step.resetIn and step.timingKind ~= "attunement" then
                note = note .. " The reset time is unconfirmed."
            elseif step.resetIn and step.resetIn <= allowance then
                note = note .. " The reset leaves too little time for this allowance."
            elseif remaining then
                note = note .. (remaining > allowance and " This estimate fits your remaining play time."
                    or " This estimate needs a longer play window.")
            end
        end
        return note
    end
    local elapsed = Planner.questElapsedNote(step)
    if not step.questTiming then
        if step.timingOffer then return "Time to finish the quest is unknown." end
        return elapsed
    end
    local duration = Planner.timingSummary(step.questTiming) .. " From solo acceptance through turn-in."
    if not step.timingOffer then
        if step.attunementForecast and step.attunementForecast.fromReady then
            return elapsed and (duration .. " " .. elapsed) or duration
        end
        return duration .. " " .. (elapsed or "Time left on the current quest is unknown.")
    elseif (step.phase == "pickup" or step.attunementStage) and not step.questBudget then
        return duration .. " Time to finish under current conditions is unconfirmed."
    end
    return duration
end

local function activeQuestBudget(step)
    local active = activeQuestTiming(step)
    return active and (step.resetIn or step.timingKind == "attunement") and active.allowance
end

local function plannedTime(step, travel)
    if step.matchBudget then return step.matchTiming.mean end
    if step.dungeonBudget then return step.dungeonTiming.mean + (step.dungeonRun or 0) end
    if step.questBudget then return step.questTiming.mean + (travel and travel.maximum or 0) end
    if activeQuestBudget(step) then return activeQuestTiming(step).timing.mean end
    return math.huge
end

local function liveMatchBudget(step)
    if step.inviteBudget then return step.inviteBudget, step.inviteTiming.expiresAt end
    local match = step.activeMatch or step.queueRemainder
    if match and match.allowance then return match.allowance, match.timing.expiresAt end
end

local function measuredWork(step, travel)
    local matchBudget, matchExpires = liveMatchBudget(step)
    if matchBudget then return matchBudget, matchExpires end
    if step.matchBudget then return step.matchBudget, step.matchTiming.expiresAt end
    if step.dungeonBudget then
        return step.dungeonBudget, step.dungeonTiming.expiresAt - (step.dungeonRun or 0), step.resetIn
    end
    if step.questBudget then
        local expiresAt = step.questTiming.expiresAt
        if travel then
            return step.questBudget + travel.maximum, math.min(expiresAt - travel.maximum, travel.expiresAt), step.timingResetIn
        end
        return step.questBudget, expiresAt, step.timingResetIn
    end
    local allowance = activeQuestBudget(step)
    if allowance then return allowance, activeQuestTiming(step).timing.expiresAt, step.resetIn end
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
        plan.sessionRecheckAt = math.min(snapshot.observedAt + remaining, snapshot.queueVisitExpiry or math.huge)
    end
    local eligible, nearby, deadlines = {}, {}, {}
    local handInLimits, measured, immediateRewards, timedFit, pickupTravel = {}, {}, {}, {}, {}
    local lateActiveQuests, runs, runCount, listedRuns = {}, {}, 0
    local gearRuns, gearCount, emptyRuns = {}, 0
    local preference = state.prefs.goal
    local selectedKey = app.Shadowforge.selected(state.prefs) and app.Pack.shadowforge.id
    local keyTarget = state.prefs.sessionSeconds and app.Quests.keyTarget(state.prefs)
    if keyTarget then
        local id = keyTarget.acquisition.id
        local observed = (snapshot.dungeonKeys or {})[id]
        if not (observed and observed.count and observed.count > 0) then selectedKey = id end
    end
    local pvpAuto = state.prefs.content == "pvp"
    local itemGoal, itemProfile = app.Gear.lootGoal(state)
    local lootTarget = itemProfile and itemProfile.accessItem and itemGoal.key
    local ongoingFlight = state.flight and state.flight.pending
    local committedTravel = pendingFinish or ongoingFlight
    local canImproveRoutine = not preference and not committedTravel
    local timedTravel = remaining and remaining > 0 and not (committedTravel or state.finish or state.pinned)
    local limited = state.prefs.sessionSeconds ~= nil
    local position = Evidence.value(snapshot, "position")
    local waitingHandIn = app.Finish.waitingHandIn(state, pendingFinish)
    local companion = resumeAtQuestStop(previous, state, snapshot, candidates)
    local continuingQuestStop
    local function activeActivity(step)
        if step.matchInvite or step.inDungeon or step.inBattleground or step.autoRaid then return true end
    end
    local function evidenceCheck(step)
        return step.phase == "verify" and not (step.point or step.ordinaryPickup)
            and (not step.item or step.label == "Check quest log" or step.label == "Check quest space")
            or (step.phase == "review" and step.fallback and not step.point)
            or (step.phase == "prepare" and step.attunement and not step.point)
    end
    local openGains, openGold
    local function tier(step)
        if step.finish then return 0 end
        if state.pinned and (step.key == state.pinned or step.realFunding == state.pinned) then return 1 end
        if step.pendingSale then return 13 end
        if pendingFinish and step.flightIntent == pendingFinish then return 2 end
        if activeActivity(step) then return 3 end
        if step.weeklyLogin and not committedTravel then return step.partyPickup and 14 or 3.5 end
        if deadlines[step] then return 3 end
        if step.handInContinuation or step.pickupContinuation or step.key == companion then return 4 end
        if step.conversationHandIn and canImproveRoutine then return 5 end
        if limited and nearby[step] then return 5 end
        if limited and step.inQueue and canImproveRoutine then return 6 end
        if step.gearPlanPinned and not committedTravel then return 6 end
        if step.insigniaPriority and not committedTravel then return 6 end
        if step.repair then return 6 end
        if measured[step] then return 7 end
        if handInLimits[step] then return 12 end
        if step.journeyReturn and canImproveRoutine then return 7 end
        if step.hyjalTravel or step.blastedFocus then return 7 end
        -- A historical rate has no session total to compare against a ready reward or gear gain.
        if canImproveRoutine and step.openFarmRate then
            for _, other in ipairs(eligible) do
                if other.phase == "turnIn" and (other.coinReward or 0) > 0
                    and not (other.costs or other.fallback or other.conflict)
                    and (app.Routes.distance(position, other.point) or math.huge) <= app.Routes.serviceRange then
                    return 11
                end
            end
            return 9.5
        end
        local knownGear = step.goal == "gear" and step.gearComparison
        if preference or (canImproveRoutine
            and (step.fillsEmptySlot or step.carriedStatGain or step.carriedWeapon or step.carriedAccessory
                or (timedFit[step] and knownGear) or step.measuredAutoFarm)) then return 8 end
        if openGains and openGains[step] then return 8.5 end
        if immediateRewards[step] or (canImproveRoutine
            and (step.merchantGearReview or step.readyBankGear or step.gearRecipeReview or step.trainerReview or step.study or step.transmuteReview or step.saltReview
                or step.argentReward or step.blastedReady
                or step.fishingTournament or step.darkmoonReady or (limited and step.readyAttunementOffer)
                or (step.writForDelivery and not step.fallback))) then return 9 end
        if openGold and openGold.best.lead == step then return 9.25 end
        if canImproveRoutine and step.plannedDungeon then return 10 end
        if canImproveRoutine and (timedFit[step] or (limited and remaining and knownGear and step.phase == "objectives"
            and nearbyObjectiveDistance(step, position, snapshot))) then return 9 end
        if pvpAuto and canImproveRoutine and step.quest and not step.conflict and app.Quests.pvpJourney[step.quest]
            and (step.ordinaryPickup or step.journeyCheck or (step.pvpObjective and step.phase == "objectives")) then return 9 end
        if canImproveRoutine and evidenceCheck(step) then return evidenceCheckTier end
        -- A new time limit must price the walk afresh. Do not let a
        -- provisional untimed winner break the timed comparison.
        if step.key == state.current and not step.fallback
            and not (limited and previous and previous.openUpgrade) then return 10 end
        return 11
    end
    local ranks = {}
    local function priorityOrder(col, other)
        local first, second = ranks[col] or tier(col), ranks[other] or tier(other)
        if first ~= second then return first < second end
        -- Start with native evidence. A stronger listed same-slot item
        -- still has to win the normal role and payout comparison.
        if first == 8.5 and (col.databasePoint == true) ~= (other.databasePoint == true) then
            return not col.databasePoint
        end
        if first == 8 and (col.measuredAutoFarm == true) ~= (other.measuredAutoFarm == true) then
            return not col.measuredAutoFarm
        end
        if col.measuredAutoFarm and other.measuredAutoFarm and (col.farmTravel ~= nil) ~= (other.farmTravel ~= nil) then
            return col.farmTravel ~= nil
        end
        if continuingQuestStop and first == 3 then
            local active, otherActive = activeActivity(col), activeActivity(other)
            if active ~= otherActive then return active == true end
        end
        -- Within the same tier, untimed options sort after confirmed deadlines.
        local expiry, otherExpiry = deadlines[col] or math.huge, deadlines[other] or math.huge
        if expiry ~= otherExpiry then return expiry < otherExpiry end
        if col.handInContinuation ~= other.handInContinuation then return col.handInContinuation == true end
        if immediateRewards[col] ~= immediateRewards[other] then return immediateRewards[col] == true end
        if canImproveRoutine and timedFit[col] ~= timedFit[other] then return timedFit[col] == true end
        local firstPriority = col.priority + (col.gearRoleWeight or 0) * 0.1
        local secondPriority = other.priority + (other.gearRoleWeight or 0) * 0.1
        if firstPriority ~= secondPriority then return firstPriority > secondPriority end
        if limited and first >= 8 and first ~= 10 then
            local firstTime, secondTime = plannedTime(col, pickupTravel[col]), plannedTime(other, pickupTravel[other])
            if firstTime ~= secondTime then return firstTime < secondTime end
        end
        if (col.gearRoleDominated == true) ~= (other.gearRoleDominated == true) then return not col.gearRoleDominated end
        local firstSetPin = col.setDungeon ~= nil and col.gearPlanPinned == true
        local secondSetPin = other.setDungeon ~= nil and other.gearPlanPinned == true
        if firstSetPin ~= secondSetPin then return firstSetPin end
        if (col.setRealBoss ~= nil) ~= (other.setRealBoss ~= nil) then return col.setRealBoss ~= nil end
        local firstOffer, secondOffer = col.gearOfferOrder or 0, other.gearOfferOrder or 0
        if firstOffer ~= secondOffer then return firstOffer < secondOffer end
    end
    local function ahead(col, other)
        local order = priorityOrder(col, other)
        if order ~= nil then return order end
        return col.key < other.key
    end
    local deferred, needsEvidence, missingEvidence, missingDestination, retainedDestination, retainedPaidCheck, dungeonObservation
    local missingStage, localStart, blockedItems, blockedCost, untimedObjective, heldBook, heldUnlock
    local questMarker, markerDistance, pendingHandIn, deferredQuest, listedTurnIn, missedRun
    local questRanges, missedRuns
    local function qualifies(step)
        local allowed, reasons = Evidence.check(step.requires, snapshot)
        if allowed == nil and (not needsEvidence or ahead(step, needsEvidence)) then
            needsEvidence, missingEvidence = step, reasons
        end
        return allowed == true
    end
    for _, step in ipairs(candidates) do
        local saved = state.progress[step.key]
        local finishing = step.finish or (pendingFinish and step.flightIntent == pendingFinish)
        local matchesTarget = (not lootTarget or step.lootTarget == lootTarget or step.explicitHyjal or step.blastedFocus)
            and (not selectedKey or step.attunement == selectedKey or step.inBattleground or step.matchInvite
                or step.key == state.pinned)
        local currentFlight = ongoingFlight and step.flightIntent and step.flightIntent == state.flight.intent
        local hasPaidRoute = state.flight and step.flightIntent == state.flight.intent and (state.flight.spent or 0) > 0
        local retainedQuest = step.key == state.current and (state.currentQuestDestination == step.key or hasPaidRoute)
        local routeMissing = step.missingOrdinaryDestination and (limited or (not preference and not hasPaidRoute))
            or (not preference and step.missingAttunementDestination and not hasPaidRoute)
        local nearbySetHandIn = preference == "sets" and limited and step.resetIn and step.phase == "turnIn"
            and not (step.fallback or step.conflict or (step.costs and step.costs.cash))
            and (app.Routes.distance(position, step.point) or math.huge) <= app.Routes.arrivalRange
        -- Check the action independently of frequency, solo flags and saved Auto selection.
        local skipQuest = not preference and step.key ~= state.pinned and not (finishing or currentFlight)
            and (step.weeklyPending or step.bookHold or step.unlockWait
                or (step.unresolvedQuest and (step.label == "Check quest log" or step.label == "Check turn-in"))
                or (step.needsQuestBenefit and step.goal == "quests" and not (step.progressionGoal
                    or step.legacyPoint or step.gearComparison or step.resetKind or step.questTiming
                    or step.tradeFollowUp or step.attunement or hasPaidRoute or step.key == companion)))
        local journalCheck = step.ordinaryCheck and step.label == "Check quest log"
        local pickupCheck = step.phase == "pickup" and step.fallback and not (step.point or step.ordinaryPickup)
        local unpreparedGroup = step.quest and step.goal == "quests" and step.phase == "prepare" and not step.resetKind
        local unqualified = not preference and (journalCheck or pickupCheck or unpreparedGroup)
            and step.key ~= state.pinned
            and not (itemGoal or finishing or currentFlight or retainedQuest or step.progressionGoal or step.legacyPoint)
        local marker = limited and step.ordinaryPickup and step.fallback and step.point and step.key ~= state.pinned
        local markerYards = marker and app.Routes.distance(position, step.point)
        local pvpReview = pvpAuto and canImproveRoutine and not step.content and step.autoRoleStats
            and not (snapshot.battleground and snapshot.battleground.status ~= "available")
        if (finishing or nearbySetHandIn or (matchesTarget and servesGoal(step, preference)))
            and (pvpReview or step.explicitHyjal or Planner.servesContent(step, state.prefs.content))
            and (skipQuest or not unqualified) and not (step.autoRaid and committedTravel)
            and step.key ~= waitingHandIn and not state.later[step.key]
            and not (saved and (saved.client or (saved.manual and not step.conflict)))
            and (step.requires == nil or qualifies(step)) then
            local handIn = not pendingFinish and step.phase == "turnIn" and not (step.conflict or step.fallback)
            local reward = canImproveRoutine and (step.coinReward ~= nil or step.goal == "gear" or step.pvpJourney or step.legacyPoint)
            local yards = handIn and (limited or step.resetIn or reward) and app.Routes.distance(position, step.point)
            local close = yards and yards <= app.Routes.arrivalRange and not (step.costs and step.costs.cash)
            local incidental = step.trivialQuest and not (preference or step.progressionGoal or step.goal ~= "quests" or step.legacyPoint
                or step.key == state.pinned or finishing or currentFlight or (close and reward))
            local untimedWalk = limited and timedTravel and canImproveRoutine and step.questMapPin
                and not (hasPaidRoute or step.key == companion)
                and unmeasuredOrdinaryObjective(step) and sameMapObjectiveDistance(step, position, snapshot)
            if routeMissing and step.listedHandIn and step.phase == "turnIn" and not incidental
                and not (step.conflict or step.costs or step.pendingQuestCost or listedTurnIn) then
                listedTurnIn = step
            end
            local run = timedTravel and canImproveRoutine and step.ordinaryQuest and step.point
                and (handIn or step.phase == "objectives") and not (step.fallback or step.conflict or hasPaidRoute
                    or step.handInContinuation or step.key == companion or step.inDungeon or step.questTiming)
                and directRun(snapshot, step.point)
            if not (incidental or step.pendingQuestCost or step.unconfirmedQuestItems) then
                local point = step.rangePoint
                if untimedWalk and not skipQuest then
                    if untimedWalk > app.Routes.serviceRange then
                        point = step.point
                    else
                        step.localRange = app.Routes.serviceRange
                    end
                end
                if point then
                    questRanges = questRanges or {}
                    questRanges[#questRanges + 1] = point
                end
            end
            if run and run >= remaining and not (skipQuest or incidental) then
                step.runTooLong = true
                if not (step.pendingQuestCost or step.unconfirmedQuestItems
                    or (untimedWalk and untimedWalk > app.Routes.serviceRange)) then
                    missedRuns = missedRuns or {}
                    local delivery = handIn and step.oneTimeQuest and step.soloQuest and not step.costs
                    missedRuns[#missedRuns + 1] = {
                        point = step.point, localRange = step.localRange, handIn = delivery,
                    }
                end
                if not missedRun or ahead(step, missedRun) then missedRun = step end
            elseif skipQuest then
                deferredQuest = true
                if step.bookHold then heldBook = step end
                -- Group readiness permits a route, never an unconfirmed hand-in.
                if step.unlockWait and (not heldUnlock or ahead(step, heldUnlock)) then heldUnlock = step end
                if retainedQuest and hasPaidRoute then retainedPaidCheck = step end
                if retainedQuest then retainedDestination = true end
                if step.incompleteHandIn then pendingHandIn = true end
            elseif step.mapMarker then
                local distance = app.Routes.distance(position, step.mapMarker)
                if distance and canImproveRoutine and (not limited or (remaining and remaining > 0
                    and (distance <= app.Routes.arrivalRange or remaining >= localStartMinimum)))
                    and (not questMarker or distance < markerDistance
                        or (distance == markerDistance and step.key < questMarker.key)) then
                    questMarker, markerDistance = step, distance
                end
            elseif step.pendingQuestCost and not (preference or step.key == state.pinned or finishing) then
                -- A missing quote or unavailable balance is not a job for the player.
                -- Keep this out of both slots and re-evaluate on the next quest or money update.
                if not blockedCost or ahead(step, blockedCost) then blockedCost = step end
            elseif step.unconfirmedQuestItems and not (preference or step.key == state.pinned or finishing
                or currentFlight or hasPaidRoute or itemGoal
                or (snapshot.groupQuest == step.quest and snapshot.groupOccurrence == step.key)) then
                -- An inventory check cannot displace a usable route or even a nearby map lead.
                if not blockedItems or ahead(step, blockedItems) then blockedItems = step end
            elseif step.unconfirmedStage and not (preference or step.key == state.pinned or finishing or currentFlight or hasPaidRoute) then
                missingStage = true
            elseif marker and (not markerYards or markerYards > app.Routes.arrivalRange) then
                -- Reserve a short local check only as a last resort. This is no estimate of quest duration.
                if canImproveRoutine and timedTravel and remaining >= localStartMinimum and markerYards and step.localRange
                    and markerYards <= step.localRange and position.map == step.point.map
                    and not (state.flight and (state.flight.spent or 0) > 0) then
                    localStart = step
                end
            elseif routeMissing and not (step.key == state.pinned or finishing or currentFlight) then
                missingDestination = true
                if step.incompleteHandIn then pendingHandIn = true end
                if retainedQuest then retainedDestination = true end
            elseif untimedWalk and untimedWalk > app.Routes.serviceRange then
                untimedObjective = true
            elseif not incidental then
                if canImproveRoutine and retainedQuest and hasPaidRoute and evidenceCheck(step) then
                    retainedPaidCheck = step
                end
                if step.dungeonVisit and remaining ~= 0 and not (state.finish or committedTravel) then
                    dungeonObservation = app.DungeonTiming.gateCandidate(dungeonObservation, step.dungeonVisit, position)
                end
                if step.pickupContinuation then
                    pickupTravel[step] = step.pickupWalk
                elseif limited and step.attunementStage and step.questBudget and step.phase == "pickup"
                    and (app.Routes.distance(position, step.point) or math.huge) > app.Routes.arrivalRange then
                    pickupTravel[step] = false
                    if not (state.finish or committedTravel) and remaining and app.Routes.requiresApproach(position, step.point, snapshot) then
                        local window = math.min(remaining, step.timingResetIn or remaining)
                        local limit = math.min(window - step.questBudget, step.questTiming.expiresAt - snapshot.serverTime) - 1
                        pickupTravel[step] = app.Routes.measuredApproach(state, snapshot, step, position, home, limit) or false
                    end
                end
                if step.dungeonAllowance then
                    step.dungeonRun, step.dungeonBudget = nil, nil
                    if limited and remaining and remaining > 0 and not (state.finish or committedTravel)
                        and (not step.weekly or step.resetIn) then
                        step.dungeonRun = gateRun(snapshot, step, position, snapshot, snapshot.serverTime)
                        step.dungeonBudget = step.dungeonRun and step.dungeonAllowance + step.dungeonRun
                    end
                end
                local workBudget, evidenceUntil = measuredWork(step, pickupTravel[step])
                local activeBudget = activeQuestBudget(step)
                local resetIn = step.dungeonVisit and step.weekly and (step.resetIn or 0)
                    or (activeBudget and step.resetIn) or step.timingResetIn
                local resetFits = not resetIn or (workBudget and resetIn > workBudget)
                local freshWork = not (step.attunementStage or activeBudget)
                    or (evidenceUntil and snapshot.serverTime and evidenceUntil > snapshot.serverTime)
                local workFits = limited and workBudget and remaining and remaining > workBudget and resetFits
                    and pickupTravel[step] ~= false and freshWork
                    and not (state.finish or committedTravel)
                local lateQuest = limited and activeBudget and freshWork
                    and (not resetFits or (remaining and remaining <= activeBudget))
                lateActiveQuests[step] = lateQuest or nil
                if lateQuest and plan.sessionRecheckAt then
                    local expiry = snapshot.observedAt + evidenceUntil - snapshot.serverTime
                    if step.resetIn and step.resetIn > 0 then expiry = math.min(expiry, snapshot.observedAt + step.resetIn) end
                    plan.sessionRecheckAt = math.min(plan.sessionRecheckAt, expiry)
                end
                local keepActiveQuest = step.key == state.pinned or state.finish or committedTravel or hasPaidRoute
                    or step.handInContinuation or step.key == companion
                -- A ready delivery can have measured travel even when the full quest cannot be timed.
                if timedTravel and not close and (step.journeyReturn or (handIn and (step.resetIn or step.oneTimeQuest)))
                    and app.Routes.requiresApproach(position, step.point, snapshot) then
                    local limit = math.min(remaining, step.resetIn or remaining) - 1
                    handInLimits[step] = limit
                    measured[step], step.handInEdge = app.Routes.measuredApproach(state, snapshot, step, position, home, limit)
                end
                if (handInLimits[step] or pickupTravel[step] ~= nil) and step.questRecheckAt and plan.sessionRecheckAt then
                    plan.sessionRecheckAt = math.min(plan.sessionRecheckAt, step.questRecheckAt)
                end
                local deliveryFits = handIn and step.sessionWork == "quest" and step.oneTimeQuest
                    and (measured[step] or step.handInContinuation)
                if (limited and (step.sessionWork or step.timedPickupOnly) and not workFits and not deliveryFits)
                    or (lateQuest and not keepActiveQuest) then
                    if (step.sessionWork or lateQuest) and (not deferred or ahead(step, deferred)) then deferred = step end
                elseif remaining ~= 0 or step.finish or step.matchInvite then
                    timedFit[step] = workFits and true or nil
                    eligible[#eligible + 1] = step
                    if run and (run > 0 or step.listedReward) and run < remaining then
                        step.timedDirectRun = true
                        if run > 0 and plan.sessionRecheckAt then
                            plan.sessionRecheckAt = math.min(plan.sessionRecheckAt, snapshot.observedAt + remaining - run)
                        end
                        local native = step.shareable and step.questWaypoint and not step.travelLabel
                        if handIn and step.oneTimeQuest and step.soloQuest and (native or step.listedCoinOnly or step.listedReward)
                            and not (step.costs or step.progressionGoal or step.resetKind or step.attunement
                                or step.legacyPoint or step.conversationHandIn or step.road
                                or step.sessionWork or step.npcApproach) then
                            if step.listedCoinOnly or step.listedReward then
                                if step.goal == "quests" and not step.questRewards and not (step.item or step.gearComparison
                                    or step.chainNext or step.tradeFollowUp or step.readyHandIn or step.trivialQuest) then
                                    listedRuns = listedRuns or {}
                                    listedRuns[step] = run
                                end
                            elseif step.goal == "gear" and step.gearComparison and step.gearRewardSlots == 1
                                and step.gearRewardMoney ~= nil then
                                gearRuns[step], gearCount = run, gearCount + 1
                            elseif step.goal == "quests" and step.coinReward and step.noRewardItems
                                and not (step.gearComparison or step.item) then
                                runs[step], runCount = run, runCount + 1
                            elseif step.goal == "quests" and step.noCoinOrItems and step.quest
                                and not (step.item or step.questRewards or step.chainNext or step.tradeFollowUp
                                    or step.gearComparison or step.trivialQuest or step.readyHandIn) then
                                emptyRuns = emptyRuns or {}
                                emptyRuns[step] = run
                            end
                        end
                    end
                    continuingQuestStop = continuingQuestStop or step.handInContinuation or step.pickupContinuation
                    if close then
                        nearby[step], immediateRewards[step] = true, reward or nil
                    end
                    if (nearby[step] or measured[step] or step.handInContinuation or (activeBudget and workFits)) and step.resetIn
                        and (not limited or (remaining and step.resetIn <= remaining)) then deadlines[step] = step.resetIn end
                end
            end
        end
    end
    -- Own gear, personal stops and the player's run speed still apply
    -- outdoors in a party. Keep solo farm estimates separate.
    local solo = Evidence.value(snapshot, "groupSize") == 0
    -- A party alone changes neither the equipped item nor the player's
    -- own walking time. Keep an agreed group activity out of these comparisons.
    local personal = solo or (snapshot.outdoorGroup and snapshot.questCoverage == "visible log"
        and not (snapshot.groupQuest or snapshot.groupEntrance or snapshot.confirmedGroupSize))
    if not limited and canImproveRoutine and personal and position and snapshot.questCoverage == "visible log"
        and not (state.pinned or state.finish or itemGoal or selectedKey or snapshot.questDialogue or continuingQuestStop
            or (state.flight and (state.flight.reservation or (state.flight.spent or 0) > 0))) then
        openGains = openUpgrades(state, snapshot, eligible, position, companion)
        if not next(openGains) then openGold = openGoldWalk(eligible, snapshot, position, companion, plan) end
    end
    local priceTrips = timedTravel and canImproveRoutine and next(handInLimits)
        and not (itemGoal or selectedKey or snapshot.questDialogue or continuingQuestStop)
        and snapshot.questCoverage == "visible log" and (solo or snapshot.outdoorGroup)
    local compareGearTrips = priceTrips and personal
    if priceTrips then
        priceDeliveries(state, snapshot, eligible, measured, plan, home, handInLimits, remaining, personal)
        for i = #eligible, 1, -1 do
            local step = eligible[i]
            local quote = plan.deliveryQuotes and plan.deliveryQuotes[step]
            if quote and quote.skipped then
                table.remove(eligible, i)
            elseif compareGearTrips and handInLimits[step] and step.fixedReplacement and not step.coinReward
                and step.goal == "quests" and not step.item
                and singleDeliveryTrip(state, snapshot, eligible, step)
                and app.GearPlan.wornBeatsReward(state, snapshot, step.fixedReplacement) then
                table.remove(eligible, i)
                plan.skippedGearTrip = true
            end
        end
    end
    local pinnedMarker = questMarker and questMarker.key == state.pinned
    local localLead = questMarker or localStart
    local preferLead = localLead ~= nil
    if preferLead and not pinnedMarker then
        -- A blocked check should not prevent a useful local lead from being shown.
        for _, step in ipairs(eligible) do
            if tier(step) ~= evidenceCheckTier or step == retainedPaidCheck then
                preferLead = false
                break
            end
        end
    end
    if pinnedMarker or preferLead then
        if pinnedMarker then
            eligible[#eligible + 1] = localLead
        else
            eligible = { localLead }
        end
        if questMarker and not pinnedMarker then plan.preserveCurrent = true end
        if plan.sessionRecheckAt and (not questMarker or markerDistance > app.Routes.arrivalRange) then
            plan.sessionRecheckAt = math.min(plan.sessionRecheckAt, snapshot.observedAt + remaining - localStartMinimum + 1)
        end
    end
    -- Only now are deadline, travel and timing decisions final for this plan.
    local carriedFirst, farmFirst, ownedNote
    if #eligible > 1 then
        for _, step in ipairs(eligible) do ranks[step] = tier(step) end
        local compareNearby = next(nearby) and timedTravel and canImproveRoutine and not (itemGoal or selectedKey or snapshot.questDialogue)
            and personal and not (state.flight and (state.flight.reservation or (state.flight.spent or 0) > 0))
        if compareNearby then carriedFirst, farmFirst = preferImmediateBenefit(eligible, ranks, snapshot, solo) end
        table.sort(eligible, ahead)
        if priceTrips and plan.sessionRecheckAt then
            compareDestinations(eligible, ranks, plan, measured, priorityOrder, snapshot, remaining)
        end
        local timing = measured[eligible[1]]
        if timing and priceTrips and plan.sessionRecheckAt then
            if preferGearBeforeCashTrip(state, snapshot, eligible, ranks, plan, timing) then
                table.sort(eligible, ahead)
            elseif compareGearTrips then
                ownedNote = preferOwnedReward(state, snapshot, eligible, ranks, timing)
            end
            if ownedNote or plan.gearBeforeTrip then watchTrip(plan, snapshot, remaining, timing) end
        elseif compareNearby then
            ownedNote = preferOwnedReward(state, snapshot, eligible, ranks)
        end
    end
    local localDeadline = timedTravel and canImproveRoutine and not (itemGoal or selectedKey)
        and preferLocalDeadline(eligible, deadlines, nearby, measured, priorityOrder, state)
    local localObjective = canImproveRoutine and not (state.pinned or state.finish or itemGoal or selectedKey)
        and (not limited or (remaining and remaining > 0))
        and preferLocalObjectives(eligible, ranks, position, snapshot, state)
    if localObjective then localObjective = preferProgress(eligible, ranks, localObjective) end
    -- Comparing rewards pairwise inside ahead would give conflicting orders when
    -- an unrelated stop falls between two keys. Reorder only the matching slots.
    local function comparableReward(step)
        return step and immediateRewards[step] and step.coinReward and step.soloQuest
            and step.goal == "quests" and step.shareable and not (step.costs or step.progressionGoal
                or (step.readyHandIn and not activeQuestBudget(step))
                or (state.flight and state.flight.intent == step.flightIntent and (state.flight.spent or 0) > 0)
                or step.legacyPoint or step.attunement or step.handInContinuation or step.key == companion)
    end
    local function comparableGear(step)
        return step and immediateRewards[step] and step.soloQuest and step.shareable and step.goal == "gear"
            and step.gearComparison and step.gearRewardSlots == 1 and step.gearRewardMoney ~= nil
            and not (step.costs or step.progressionGoal or step.attunement or step.legacyPoint
                or step.handInContinuation or step.conversationHandIn or step.key == companion)
    end
    local firstReward, payoutLeader, runnerUp, gearWinner, gearNote, gearField = eligible[1]
    if openGold and openGold.best.lead == firstReward then
        promoteStop(eligible, openGold.best)
    elseif openGains and openGains[firstReward] then
        local rewards = {}
        for _, step in ipairs(eligible) do
            if openGains[step] and step.gearComparison.inventorySlot == firstReward.gearComparison.inventorySlot then
                rewards[#rewards + 1] = step
            end
        end
        local index, note, _, field = app.GearPlan.bestReadyReward(state, snapshot, rewards, nil, nil, true)
        gearField = field
        gearWinner, gearNote = rewards[index or 1], note or "This improves your role stats. No hand-in fee."
        promoteStop(eligible, { lead = gearWinner })
        firstReward = gearWinner
    end
    local gearTie = timedTravel and canImproveRoutine and not (itemGoal or selectedKey
        or (state.flight and (state.flight.reservation or (state.flight.spent or 0) > 0))) and comparableGear(firstReward)
    if (gearTie or comparableReward(firstReward)) and firstReward.key ~= state.pinned and not state.finish then
        local slots, rewards = { 1 }, { firstReward }
        for index = 2, #eligible do
            local step = eligible[index]
            if priorityOrder(firstReward, step) ~= nil then break end
            if ((gearTie and comparableGear(step) and step.gearComparison.inventorySlot == firstReward.gearComparison.inventorySlot)
                or (not gearTie and comparableReward(step))) and sharesQuestStop(firstReward, step)
                and step.resetKind == firstReward.resetKind and step.resetIn == firstReward.resetIn
                and activeQuestBudget(step) == activeQuestBudget(firstReward)
                and plannedTime(step) == plannedTime(firstReward) then
                slots[#slots + 1], rewards[#rewards + 1] = index, step
            end
        end
        if gearTie then
            local index, note = app.GearPlan.bestReadyReward(state, snapshot, rewards)
            if index then
                gearWinner, gearNote = rewards[index], note
                eligible[1], eligible[slots[index]] = gearWinner, firstReward
            end
        elseif #rewards > 1 then
            table.sort(rewards, function(a, b)
                if a.coinReward ~= b.coinReward then return a.coinReward > b.coinReward end
                return a.key < b.key
            end)
            for index, slot in ipairs(slots) do eligible[slot] = rewards[index] end
            if rewards[1].coinReward > rewards[2].coinReward then
                payoutLeader, runnerUp = rewards[1], rewards[2]
            end
        end
    end
    -- Count a listed point only as a single independent walk. Never add
    -- it to a bundle, or replace a measured farm on a listed location.
    if listedRuns and eligible[1] and not (eligible[1].farmEstimate or itemGoal or selectedKey
        or snapshot.questDialogue or continuingQuestStop) and personal
        and not (state.flight and (state.flight.reservation or (state.flight.spent or 0) > 0)) then
        local stops = groupHandIns(eligible, position)
        if stops then
            for step, seconds in pairs(listedRuns) do
                local group = stops[step.point.x] and stops[step.point.x][step.point.y]
                if group and #group == 1 and group[1] == step and app.Character.emptyQuestExtras(step.quest) then
                    if step.listedReward then
                        if app.GearPlan.applyListedReward(state, snapshot, step) and seconds > 0 then
                            gearRuns[step], gearCount = seconds, gearCount + 1
                        end
                    elseif step.coinReward then
                        runs[step], runCount = seconds, runCount + 1
                    end
                end
            end
        end
    end
    local runReturn
    local competingFarm
    if priceTrips and solo and measured[eligible[1]] then
        competingFarm = compareFarmTrip(snapshot, eligible, ranks, plan, measured[eligible[1]], remaining)
    end
    if priceTrips and (runCount + gearCount > 0 or missedRuns) and measured[eligible[1]] then
        -- A missed walk can leave just one trip, which skipped sorting.
        local lead = eligible[1]
        if not ranks[lead] then ranks[lead] = tier(lead) end
        runReturn = compareHandInTrip(state, snapshot, eligible, ranks, gearRuns, runs, plan,
            measured[eligible[1]], remaining, missedRuns, competingFarm)
        if runReturn and runReturn.gear then gearWinner = runReturn.step end
    end
    local watchFarm = missedRuns and eligible[1] and eligible[1].farmEstimate
    if not runReturn and (watchFarm or (emptyRuns and missedRuns)
        or (runCount + gearCount > 0 and (runCount + gearCount > 1 or emptyRuns or missedRuns or eligible[1].farmEstimate)))
        and not (itemGoal or selectedKey or snapshot.questDialogue or continuingQuestStop)
        and snapshot.questCoverage == "visible log" and personal and (solo or not eligible[1].farmEstimate)
        and not (state.flight and ((state.flight.spent or 0) > 0 or (state.flight.reservation
            and not (eligible[1].farmEstimate and (plan.localFarmReturn or app.Economy.farmQuote(state)
                or app.Budget.deliveryOffer(state, snapshot)))))) then
        local limit, routine
        if emptyRuns then limit, routine = preferRewardedRun(state, snapshot, eligible, ranks, emptyRuns, gearRuns, runs) end
        if eligible[1].farmEstimate then
            runReturn = preferPayoutToFarm(state, snapshot, eligible, ranks, gearRuns, runs, plan, missedRuns, tier)
            if runReturn and runReturn.gear then gearWinner = runReturn.step end
        elseif gearRuns[eligible[1]] then
            if gearCount > 1 then
                gearWinner, gearNote, gearField = compareGearRuns(state, snapshot, eligible, ranks, gearRuns, eligible[1], limit)
                if gearWinner then promoteStop(eligible, { lead = gearWinner }) end
            end
        elseif runs[eligible[1]] then
            if runCount > 1 then runReturn = compareRuns(eligible, ranks, runs, limit) end
            if limit and not runReturn then
                local winner = eligible[1]
                runReturn = { step = winner, amount = winner.coinReward, count = 1, time = clockText(runs[winner]),
                    emptyAlternative = true, otherCount = 1, otherTime = clockText(limit) }
            end
        end
        -- A free walk with no reward sets an upper bound. Still compare the
        -- complete stops inside it, replacing any provisional walk explanation.
        if not (runReturn and runReturn.farm) and runCount > 0 and gearCount > 0 then
            local mixed, note = gearWithCoin(state, snapshot, eligible, ranks, gearRuns, runs, limit, plan)
            if mixed then
                if not note and gearWinner == mixed.step then note = gearNote else gearField = nil end
                runReturn, gearWinner, gearNote = mixed, mixed.step, note
            end
        end
        if (gearCount > 0 or missedRuns or routine) and not (runReturn and runReturn.farm) then
            watchHandInWalks(plan, eligible, ranks, gearRuns, runs, emptyRuns, missedRuns, tier, routine)
        end
        if limit and gearRuns[eligible[1]] and not gearWinner then
            gearWinner = eligible[1]
            gearNote = "This improves your role stats. Estimated direct run " .. clockText(gearRuns[gearWinner])
                .. " vs " .. clockText(limit) .. " for a hand-in with no listed coin or items."
                .. " Both hand-ins are free. Terrain can add time."
        end
    end
    local function followUpSlack(first, second)
        if not (first and timedFit[second]) or second.inQueue then return end
        local commitment = liveMatchBudget(first)
        if (first.inQueue or first.matchInvite or first.inBattleground) and not commitment then return 0 end
        if first.inDungeon and not second.inDungeon then
            local dungeon = snapshot.dungeonRemainder
            if not (dungeon and dungeon.allowance and ((dungeon.key and dungeon.key == first.key)
                or (dungeon.encounter and dungeon.encounter == first.setEncounter))) then return 0 end
            commitment = dungeon.allowance
        end
        if not (timedFit[first] or commitment) then return end
        local firstBudget = commitment or measuredWork(first, pickupTravel[first])
        local secondBudget, expiresAt, resetIn = measuredWork(second, pickupTravel[second])
        local finishSlack = math.min(remaining, resetIn or remaining) - firstBudget - secondBudget
        local startSlack = expiresAt - snapshot.serverTime - firstBudget
        return math.min(finishSlack, startSlack)
    end
    local used = {}
    local nextIndex
    local protectedCash = (state.prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    for index, step in ipairs(eligible) do
        local current = plan.queue[1]
        local sameUnlock = preference ~= "unlocks" or not current or not current.attunement
            or step.attunement == current.attunement
        local sameMatch = current and current.sessionWork == "match" and step.sessionWork == "match"
            and current.battleground and current.battleground == step.battleground
        local sameQueue = current and current.inQueue and (step.inQueue or step.label == "PvP queue active")
        local firstVisit, otherVisit = current and current.dungeonVisit, step.dungeonVisit
        local sameVisit = firstVisit and otherVisit and firstVisit.encounter == otherVisit.encounter
            and firstVisit.wing == otherVisit.wing and app.Routes.distance(firstVisit.gate, otherVisit.gate) == 0
        local sameGearSlot = current and (current.gearOffer or step.gearOffer or (current.carriedWeapon and step.carriedWeapon)
            or (current.gearCarried and step.gearCarried))
            and current.gearSlot
            and current.gearSlot == step.gearSlot
        if current and current == gearWinner and ((gearRuns[current] and gearRuns[step])
            or (openGains and openGains[current] and openGains[step]))
            and current.gearComparison.inventorySlot == step.gearComparison.inventorySlot then
            sameGearSlot = true
        end
        if current and timedTravel and canImproveRoutine and (sameQuestSlot(current, step) or sameQuestSlot(step, current)) then
            sameGearSlot = true
        end
        local pairConflict = current and ((current.gearHandPair and step.gearSlot == "SecondaryHandSlot")
            or (step.gearHandPair and current.gearSlot == "SecondaryHandSlot"))
        local slack = followUpSlack(current, step)
        local positionDependentTime = current and timedFit[step]
            and (step.dungeonRun or current.dungeonRun or step.activeObjectiveTiming
                or (current.activeObjectiveTiming and timedFit[current]))
        if sameUnlock and not (current and (step.trainerReview or current.trainerReview or current.plannedDungeon or step.plannedDungeon
            or step.pendingSale or pickupTravel[step] or lateActiveQuests[step]
            or ranks[step] == evidenceCheckTier))
            and not (positionDependentTime or sameQueue or sameMatch or sameVisit or sameGearSlot or pairConflict
            or sharesSetEntrance(current, step)) and not used[step.key]
            and (not slack or slack > 0)
            and Planner.reserve(snapshot, plan.reservations, step.costs, protectedCash) then
            if canImproveRoutine and (step.autoRoleStats or step.neutralArmorStats) and step.key ~= state.pinned then
                local reason, field
                step, reason, field = app.GearPlan.bestCarried(eligible, index, priorityOrder, snapshot)
                if not current and reason then
                    plan.selectionNote, step.advantageField = reason, field
                end
            end
            plan.queue[#plan.queue + 1] = step
            used[step.key] = true
            if plan.gearBeforeTrip or (plan.localFarmReturn and step == plan.localFarmReturn.step) then break end
            if runReturn and (runReturn.farm or runReturn.trip) and step == runReturn.step and not runReturn.follow then break end
            if step.finish or lateActiveQuests[step] or (pendingFinish and step.flightIntent == pendingFinish)
                or (not current and (measured[step] or step.giverFlightNode or step.timedVendorTrip or pickupTravel[step])) then break end
            if #plan.queue == 2 then
                nextIndex = index
                break
            end
        end
    end
    plan.current, plan.next = plan.queue[1], plan.queue[2]
    if nextIndex and (sharesQuestStop(plan.current, plan.next)
        or (runReturn and runReturn.step == plan.current and runReturn.follow == plan.next)) then
        plan.sharedQuestStop = true
    elseif nextIndex and plan.current.shareable and not plan.current.costs and not plan.next.costs
        and plan.next.goal == plan.current.goal then
        local nextTier, nextPriority, nextDeadline = ranks[plan.next], plan.next.priority, deadlines[plan.next]
        for index = nextIndex, #eligible do
            local step = eligible[index]
            if ranks[step] ~= nextTier or step.priority ~= nextPriority or deadlines[step] ~= nextDeadline then break end
            local slack = followUpSlack(plan.current, step)
            if not step.costs and not pickupTravel[step] and (not slack or slack > 0) and sharesQuestStop(plan.current, step) then
                plan.next, plan.queue[2], plan.sharedQuestStop = step, step, true
                break
            end
        end
    end
    local current = plan.current
    local followUpRecheck = followUpSlack(current, plan.next)
    plan.timedFollowUp = followUpRecheck ~= nil
    if current and current.setDungeon and current.item then
        local pieces, seen = {}, { [current.item] = true }
        for _, step in ipairs(eligible) do
            if step.item and not seen[step.item] and step.setDungeon == current.setDungeon
                and ((current.inDungeon and step.inDungeon) or sharesSetEntrance(current, step)) then
                pieces[#pieces + 1], seen[step.item] = step.title, true
                if not plan.sameSetRealBoss and step.setRealBoss ~= current.setRealBoss then
                    plan.sameSetRealBoss = step.setRealBoss
                end
                if #pieces == 2 then break end
            end
        end
        if #pieces > 0 then plan.sameSetVisit = pieces end
    end
    if plan.sessionRecheckAt then
        if followUpRecheck then
            plan.sessionRecheckAt = math.min(plan.sessionRecheckAt, snapshot.observedAt + followUpRecheck)
        end
        for _, step in ipairs(plan.queue) do
            local budget, expiresAt, resetIn = measuredWork(step, pickupTravel[step])
            if budget and (not activeQuestBudget(step) or timedFit[step]) then
                local recheckIn = math.min(remaining, resetIn or remaining) - budget
                if liveMatchBudget(step) and recheckIn <= 0 then recheckIn = math.huge end
                recheckIn = math.min(recheckIn, expiresAt - snapshot.serverTime)
                plan.sessionRecheckAt = math.min(plan.sessionRecheckAt, snapshot.observedAt + recheckIn)
            end
        end
    end
    if current then
        if current.dungeonRun then
            plan.dungeonApproach = current
            current.travelLabel = current.travelLabel or "Reach dungeon"
        end
        if current.queueVisit and plan.sessionRecheckAt then
            plan.queueWalks = snapshot.queueWalks
            local function recheckVisit(visit)
                local freshness = visit.timing.expiresAt - snapshot.serverTime - visit.walk
                local fit = visit.late and math.huge or remaining - visit.total
                plan.sessionRecheckAt = math.min(plan.sessionRecheckAt, snapshot.observedAt + math.min(fit, freshness))
            end
            recheckVisit(current.queueVisit)
            if current.queueVisit.other then recheckVisit(current.queueVisit.other) end
        end
        if runReturn and current == runReturn.step then
            plan.runReturn = runReturn
            current.travelLabel = runReturn.gear and "Claim gear upgrade" or "Collect quest gold"
            if runReturn.gear then plan.gearRun = true end
        elseif gearRuns[current] and not (gearWinner or current.travelLabel) then
            -- Identify the selected benefit without awarding a comparison win.
            if gearCount == 1 and runCount == 0 and personal and snapshot.questCoverage == "visible log"
                and not (itemGoal or selectedKey or snapshot.questDialogue or continuingQuestStop)
                and not (state.flight and (state.flight.reservation or (state.flight.spent or 0) > 0)) then
                local groups = groupHandIns(eligible, current.point)
                local group = groups and groups[current.point.x] and groups[current.point.x][current.point.y]
                if group and #group == 1 then
                    ranks[current] = ranks[current] or tier(current)
                    local stop = rewardStop(state, snapshot, group, ranks, gearRuns, runs)
                    if stop then
                        plan.gearOffer = { step = current, amount = stop.total, count = 1, time = clockText(stop.seconds) }
                    end
                end
            end
            if plan.gearOffer and plan.gearOffer.step == current then current.travelLabel = "Claim gear upgrade" end
        elseif runs[current] and (not current.travelLabel or current.listedCoinOnly) then
            current.travelLabel = "Collect quest gold"
        end
        if openGold and openGold.best.lead == current then
            current.travelLabel = "Collect quest gold"
            plan.payout = { step = current, amount = openGold.best.total, walk = openGold }
        end
        -- Keep the benefit behind the route when a taxi hides the walking leg.
        if current.travelLabel == "Collect quest gold" then current.label = current.travelLabel end
        local payout = immediateRewards[current] and current.coinReward
        if payout then
            plan.payout = { step = current, amount = payout,
                lead = current == payoutLeader and payout - runnerUp.coinReward or nil }
        end
        local nearbyDaily = current.soloQuest and current.resetIn
            and (app.Routes.distance(position, current.point) or math.huge) <= app.Routes.arrivalRange
        -- Do not let a temporary objective outrank a ready hand-in when its map becomes readable again.
        if (pendingHandIn and state.current and canImproveRoutine and current.goal == "quests" and current.phase == "objectives"
            and not (current.key == state.pinned or current.finish or current.progressionGoal))
            or current.conversationHandIn or (retainedDestination and (current.fallback or nearbyDaily))
            or (retainedPaidCheck and current ~= retainedPaidCheck and current.key ~= state.pinned and not current.finish) then
            plan.preserveCurrent = true
        end
        if retainedPaidCheck and retainedPaidCheck.unresolvedQuest and plan.preserveCurrent then
            if current.ordinaryPickup and current.point and not current.dailyPickup then
                current.travelLabel = "Find quest giver"
            end
            current.reason = current.reason .. "\nYour paid route is saved until the next step is confirmed."
        end
        if current.questSpace then
            local handIn = questSpaceRecovery(snapshot, eligible, position)
            if handIn then
                current.reason = current.reason .. " You can turn in " .. handIn.title
                    .. (handIn.destination and (" at " .. handIn.destination) or " nearby") .. "."
            end
        end
        local reset = deadlines[current]
        if limited and remaining and remaining > 0 and not (current.finish or current.key == state.pinned
            or committedTravel or activeActivity(current) or current.inQueue or lateActiveQuests[current]) then
            if current == localDeadline then
                plan.selectionNote = "Turn this in nearby before traveling. Both quests reset together and there may not be time for both."
            elseif timedFit[current] and activeQuestBudget(current) then
                plan.selectionNote = "Your recorded time supports choosing this activity within the current window."
            elseif reset and nearby[current] then
                if not payout then plan.selectionNote = "The reward is ready nearby and its reset is approaching." end
            elseif nearby[current] then
                if not payout then plan.selectionNote = "This is a nearby hand-in you can complete now." end
            elseif timedFit[current] then
                plan.selectionNote = "Your recorded time supports choosing this activity within the current window."
            elseif current.readyAttunementOffer then
                plan.selectionNote = "The giver is offering this required quest and you carry its delivery items."
            elseif measured[current] then
                plan.selectionNote = "The measured travel fits. The time to turn in the quest is unconfirmed."
            elseif current.ordinaryPickup then
                plan.selectionNote = "You can check this nearby quest offer. Its completion time is unconfirmed."
            elseif canImproveRoutine and unmeasuredOrdinaryObjective(current)
                and nearbyObjectiveDistance(current, position, snapshot) then
                plan.selectionNote = "This nearby objective is within 250 yards on your map. Completion time is unknown."
            elseif current.quest and not current.fallback and current.phase == "objectives" and not current.questTiming then
                plan.selectionNote = "This is a confirmed next step. The time to finish the quest is unknown."
            end
        end
        if current == localObjective then
            plan.selectionNote = plan.sharedQuestStop
                and "Two solo quests have objectives at the same nearby waypoint. Completion time is unknown."
                or "This nearby objective is within 250 yards on your map. Completion time is unknown."
            if plan.sharedQuestStop and comparableObjective(current, plan.next)
                and current.countedObjective.done > plan.next.countedObjective.done then
                local a, b = current.countedObjective, plan.next.countedObjective
                plan.selectionNote = "Both quests list the same objective here. This one needs less progress ("
                    .. (a.required - a.done) .. " left vs " .. (b.required - b.done) .. "). Completion time is unknown."
            end
        end
        if not payout and not plan.selectionNote and canImproveRoutine and nearby[current] then
            plan.selectionNote = reset and "The reward is ready nearby and its reset is approaching."
                or "This is a nearby hand-in you can complete now."
        end
        plan.handInTravelLimit = handInLimits[current]
        plan.delivery = current.gearDelivery or (plan.deliveryQuotes and plan.deliveryQuotes[current])
        if not current.pickupContinuation and pickupTravel[current] then
            plan.pickupTravelLimit = pickupTravel[current].maximum
        end
        if current.handInContinuationUntil then
            plan.sessionRecheckAt = math.min(plan.sessionRecheckAt or math.huge, current.handInContinuationUntil)
        end
        if current.pickupWalk and Evidence.finite(snapshot.observedAt) then
            local windowEnd = snapshot.observedAt + current.pickupWalk.maximum
            plan.sessionRecheckAt = math.min(plan.sessionRecheckAt or math.huge, windowEnd)
        end
        local match = current.activeMatch or current.queueRemainder
        if match then
            plan.priorityNote = activeMatchTimeNote(match, remaining, current.inQueue)
            if match.recheckAt then
                plan.sessionRecheckAt = math.min(plan.sessionRecheckAt or math.huge, match.recheckAt)
            end
        elseif current.inQueue then
            plan.priorityNote = "The remaining queue and match time is unknown."
        elseif current.inviteTiming then
            plan.priorityNote = inviteTimeNote(current, remaining)
            if Evidence.finite(snapshot.observedAt) then
                local expiry = snapshot.observedAt + current.inviteTiming.expiresAt - snapshot.serverTime
                plan.sessionRecheckAt = math.min(plan.sessionRecheckAt or math.huge, expiry)
            end
        elseif current.inBattleground then
            plan.priorityNote = "Remaining match time is unconfirmed."
        elseif current.matchTiming then
            plan.priorityNote = matchTimeNote(current)
            if timedFit[current] and current.matchBudget then
                plan.priorityNote = plan.priorityNote .. " The longest run plus two minutes fits your remaining play time."
                if current.quest then plan.priorityNote = plan.priorityNote .. " This estimate covers one match." end
            end
        elseif current.dungeonTiming then
            plan.priorityNote = dungeonTimeNote(current)
            if timedFit[current] and current.dungeonBudget then
                if current.dungeonRun then
                    plan.priorityNote = gateBudget(current) .. " Terrain can slow the run. " .. plan.priorityNote
                        .. (current.spelunkerDungeon and " The game confirms dungeon credit."
                            or " The visit does not guarantee a drop.")
                elseif current.spelunkerDungeon then
                    plan.priorityNote = plan.priorityNote .. " Allow " .. clockText(current.dungeonBudget)
                        .. " including a two-minute margin. The game confirms dungeon credit."
                else
                    plan.priorityNote = plan.priorityNote .. " The longest visit plus two minutes fits. Current loot still determines progress."
                end
            end
        elseif current.fishingTournament and current.resetIn then
            plan.priorityNote = "The tournament has at least " .. clockText(current.resetIn)
                .. " left on the current game calendar."
        elseif current.timedVendorTrip then
            plan.priorityNote = "Your measured travel fits the remaining play window. Allow time to check the live offer."
        elseif current.handInContinuation then
            plan.priorityNote = "This is the hand-in you traveled here for."
        elseif current.pickupContinuation then
            plan.priorityNote = "This is the quest pickup you traveled here for."
        elseif measured[current] and measured[current].tram then
            plan.priorityNote = "Your measured tram trip fits the remaining play window. Allow time to turn it in."
        elseif measured[current] and measured[current].ground then
            plan.priorityNote = "Your measured travel to the hand-in fits the remaining play window."
            if current.resetIn then
                plan.priorityNote = plan.priorityNote .. " The " .. current.resetKind .. " reset is in "
                    .. clockText(current.resetIn) .. "."
            end
            plan.priorityNote = plan.priorityNote .. " Allow time to turn it in."
        elseif measured[current] and current.resetIn then
            plan.priorityNote = "This " .. current.resetKind .. " hand-in is ready. Your measured travel to a nearby "
                .. "landing fits before the reset and the end of your play window. The reset is in "
                .. clockText(current.resetIn) .. ". Allow time to turn it in."
        elseif measured[current] then
            plan.priorityNote = "This hand-in is ready. Your measured travel to a nearby landing fits the remaining play window."
                .. " Allow time to turn it in."
        elseif plan.handInTravelLimit and current.resetIn then
            plan.priorityNote = "The " .. current.resetKind .. " window resets in " .. clockText(current.resetIn)
                .. ". Travel within the remaining time is unconfirmed."
        elseif plan.handInTravelLimit then
            plan.priorityNote = "Travel to this hand-in within your remaining time is unconfirmed."
        elseif reset and nearby[current] then
            plan.priorityNote = "This hand-in is ready nearby. The current " .. current.resetKind .. " window resets in "
                .. clockText(reset) .. "."
        elseif current.phase == "turnIn" and current.resetIn then
            plan.priorityNote = "The " .. current.resetKind .. " window resets in " .. clockText(current.resetIn)
                .. ". Allow time to turn it in before the reset."
        elseif immediateRewards[current] then
            if not payout then plan.priorityNote = "The reward is ready nearby and the hand-in costs no coin." end
        elseif limited and nearby[current] then
            plan.priorityNote = "This hand-in is ready nearby. You can turn it in before committing to longer work."
        end
        local timing = questTimeNote(current, remaining)
        if timing then
            if timedFit[current] and current.attunementStage then
                local budget = measuredWork(current, pickupTravel[current])
                timing = timing .. " Allow " .. clockText(budget) .. (pickupTravel[current] and " for travel and this stage with the planning margin."
                    or " for this stage with the planning margin.")
            elseif timedFit[current] and current.questBudget then
                timing = timing .. " The longest visit plus two minutes fits the time and reset windows."
            end
            plan.priorityNote = plan.priorityNote and (plan.priorityNote .. " " .. timing) or timing
        end
        local forecast = current.attunementForecast
        if current.attunement and (limited or (forecast and forecast.fromReady)) then
            local note = forecast and Planner.attunementTimingSummary(nil, forecast, remaining)
                or "Time to finish the full attunement is unconfirmed."
            plan.priorityNote = plan.priorityNote and (plan.priorityNote .. " " .. note) or note
        end
        if current == farmFirst then
            plan.priorityNote = "Stay here for the higher estimated return. The nearby hand-in lists no coin or items and can wait."
        elseif ownedNote and current == ownedNote.step then
            plan.priorityNote, current.advantageField = ownedNote.note, ownedNote.field
        elseif carriedFirst and current.autoRoleStats then
            plan.priorityNote = "No purchase or travel needed. This item in your bags improves your role stats. You can turn in the quest afterward."
        end
        if gearNote and current == gearWinner then
            plan.openUpgrade = openGains and openGains[current]
            if gearRuns[current] then
                plan.gearRun, current.travelLabel = true, "Claim gear upgrade"
            elseif openGains and openGains[current] and not immediateRewards[current] then
                current.travelLabel = "Claim gear upgrade"
            end
            plan.priorityNote = plan.priorityNote and (plan.priorityNote .. " " .. gearNote) or gearNote
        end
        if current.gearCarried and not (current.gearHandPair or current.point or current.destination)
            and snapshot.carriedByReference then
            local row = snapshot.carriedByReference[app.Gear.itemReference(current.itemLink)]
            if row and row.id == current.item and row.link == current.itemLink then
                current.bagTarget = row
                current.bagLocation = row.bagKey:gsub("_", " ") .. "  ·  Slot " .. row.slot
            end
        end
        if (gearRuns[current] or (openGains and openGains[current])) and current.travelLabel == "Claim gear upgrade"
            and app.Character.emptyQuestExtras(current.quest) then
            -- The reason compares two rewards. The card uses the same
            -- field but measures it against the equipped item.
            local deciding = (plan.runReturn and plan.runReturn.statField) or (current == gearWinner and gearField)
            local valid, stats = app.GearPlan.readyRoleGain(state, snapshot, current)
            if valid then
                for _, field in ipairs(stats.fields) do
                    if stats.deltas[field] > 0 and (not deciding or field == deciding) then
                        plan.upgradeWalk = { step = current, seconds = gearRuns[current],
                            stat = app.Gear.statNames[field], gain = stats.deltas[field] }
                        break
                    end
                end
            end
        end
    else
        if remaining == 0 then
            plan.status = timeChoice("Add play time", "Click the cue to choose a new duration or play without a time limit.")
            plan.status.title = "Session time elapsed"
            if snapshot.raidKey and not (preference or state.pinned or pvpAuto or state.finish or committedTravel) then
                app.Raids.sessionContext(plan.status, snapshot)
            end
        elseif deferred then
            local work = deferred.sessionWork or "quest"
            local activity = work == "match" and (deferred.matchName or deferred.destination) or deferred.title
            local reason = "Time for " .. activity
                .. " is unconfirmed. Allow for preparation, the activity and any travel or return before starting."
            if lateActiveQuests[deferred] then
                reason = deferred.resetIn and deferred.resetIn <= activeQuestBudget(deferred)
                    and "The reset leaves too little time for this allowance."
                    or "This estimate needs a longer play window."
            elseif deferred.missedVisit then
                local visit = deferred.missedVisit
                plan.queueWalks = snapshot.queueWalks
                reason = "Allow " .. clockText(visit.total) .. " for " .. activity .. " including "
                    .. clockText(visit.walk) .. " of running, your longest recent queue and match, and two extra minutes."
            elseif deferred.matchBudget then
                local budget = "Allow " .. clockText(deferred.matchBudget) .. " based on your longest recent run plus two minutes."
                if state.finish or committedTravel then
                    reason = budget .. " Keep time for your current finish or travel."
                elseif remaining then
                    reason = deferred.quest and (budget .. " Your remaining window is too short.") or budget
                else
                    reason = budget .. " Your remaining time is unavailable."
                end
            elseif deferred.dungeonBudget then
                local budget = "Allow " .. clockText(deferred.dungeonBudget) .. " for the gate-to-gate visit with the planning margin."
                if deferred.dungeonRun then budget = gateBudget(deferred) end
                if state.finish or committedTravel then
                    reason = budget .. " Keep time for your current finish or travel."
                elseif deferred.weekly and (not deferred.resetIn or deferred.resetIn <= deferred.dungeonBudget) then
                    reason = budget .. " The current reset leaves insufficient confirmed time."
                elseif remaining then
                    reason = budget .. " Your remaining window is too short."
                else
                    reason = budget .. " Your remaining time is unavailable."
                end
            elseif deferred.questBudget then
                reason = "Allow " .. clockText(deferred.questBudget) .. " for acceptance through turn-in with the planning margin."
                if deferred.timingResetIn and deferred.timingResetIn <= deferred.questBudget then
                    reason = reason .. " The current reset leaves insufficient confirmed time."
                elseif state.finish or committedTravel then
                    reason = reason .. " Keep time for your current finish or travel."
                elseif pickupTravel[deferred] == false and remaining and remaining > deferred.questBudget then
                    reason = reason .. " A matching route must fit before the quest timing expires and leave enough play time for the work."
                elseif remaining then
                    reason = reason .. " Your remaining window is too short."
                else
                    reason = reason .. " Your remaining time is unavailable."
                end
            elseif deferred.matchConfirmation then
                reason = "Open " .. deferred.matchConfirmation .. "'s " .. activity
                    .. " queue to compare your recent runs with your play window."
            end
            if deferred.timedDestination then reason = reason .. "\nQuest destination  " .. deferred.timedDestination end
            if work == "match" and deferred.quest then reason = reason .. "\n\n" .. deferred.reason end
            if (deferred.goal == "sets" and deferred.chainNext) or deferred.goal == "tier" then
                reason = reason .. "\n\n" .. deferred.reason
            end
            if deferred.legacyPvPReason then reason = reason .. "\n\n" .. deferred.legacyPvPReason end
            local label = work == "travel" and "Travel time unknown" or ("Check " .. work .. " time")
            local needed = deferred.missedVisit and deferred.missedVisit.total or deferred.matchBudget
            if needed and remaining and remaining <= needed and not (state.finish or committedTravel or deferred.quest) then
                label = "Match won't fit"
                reason = reason .. " You have " .. clockText(remaining) .. " left"
                    .. (needed == remaining and " with no time to spare."
                        or (", about " .. clockText(needed - remaining) .. " short."))
            end
            if deferred.dungeonRun then label = "Dungeon won't fit" end
            plan.status = status(label, reason)
            plan.status.lootPath = deferred.lootPath
            plan.status.pvpObjective = deferred.pvpObjective
            plan.deferredActiveQuest = lateActiveQuests[deferred]
            plan.priorityNote = matchTimeNote(deferred) or dungeonTimeNote(deferred)
                or questTimeNote(deferred, remaining, lateActiveQuests[deferred])
            if work == "dungeon" and (deferred.weekly or deferred.dungeonVisit or deferred.goal == "tier") then
                plan.deferredDungeon = deferred
                if deferred.dungeonAllowance and remaining and not (state.finish or committedTravel)
                    and (not deferred.weekly or deferred.resetIn) and plan.sessionRecheckAt then
                    plan.dungeonApproach = deferred
                    local expiry = deferred.dungeonTiming.expiresAt - snapshot.serverTime - (deferred.dungeonRun or 0)
                    plan.sessionRecheckAt = math.min(plan.sessionRecheckAt, snapshot.observedAt + expiry)
                end
            end
        elseif needsEvidence then
            local reason = "Some requirements for " .. (needsEvidence.title or needsEvidence.label) .. " are unconfirmed."
            local shown = {}
            for _, entry in ipairs(missingEvidence) do
                local text = entry.reason
                if type(text) == "string" and text ~= "" and not shown[text] then
                    reason = reason .. " " .. text
                    shown[text] = true
                end
            end
            plan.status = status("Check requirements", reason)
        elseif missedRun then
            plan.status = skippedQuest(missedRun, snapshot)
        elseif heldUnlock and not state.pinned then
            plan.status = status(heldUnlock.unlockWait.label, heldUnlock.unlockWait.reason)
            plan.status.title = heldUnlock.title
        elseif heldBook and not state.pinned then
            plan.status = status("Book on hold", heldBook.bookHold .. " WhatNow will retry automatically.")
            plan.status.title = heldBook.title
        elseif blockedCost and blockedCost.ordinaryQuest and not preference then
            plan.status = skippedQuest(blockedCost, snapshot, true)
        elseif blockedCost then
            plan.status = status("Hand-in pending", blockedCost.reason)
            plan.status.title = blockedCost.title
            -- A specialized hand-in can be idle too. Keep charge evidence for
            -- recovery without treating this status as a player commitment.
            if not (preference or state.pinned or state.finish or committedTravel or itemGoal
                or selectedKey or snapshot.questDialogue) then
                plan.status.deferredCharge = true
                plan.status.chargeState, plan.status.chargeRead = blockedCost.chargeState, blockedCost.chargeRead
            end
        elseif listedTurnIn and not (state.pinned or preference) then
            plan.status = skippedQuest(listedTurnIn, snapshot)
        elseif listedTurnIn then
            plan.status = status("Turn-in location", "Listed turn-in  " .. listedTurnIn.databaseStop.text
                .. ". A route to this stop is unconfirmed.")
            plan.status.title, plan.status.destination = listedTurnIn.title, listedTurnIn.databaseStop.name
        elseif blockedItems then
            local reason = "Auto could not confirm the required items are available. It will check again when your bags or quest log change."
            if blockedItems.title then reason = reason .. "\n" .. blockedItems.title end
            if blockedItems.itemName then reason = reason .. "\n" .. blockedItems.itemName end
            if blockedItems.conditionalHandIn then reason = reason .. "\nOnce ready, turn in to " .. blockedItems.conditionalHandIn end
            plan.status = status("No verified task", reason)
            plan.status.unconfirmedQuestItems = true
        elseif missingStage then
            plan.status = status("No verified task", "The next quest for this unlock is unclear. Auto will check again when a quest marker or offer appears.")
        elseif deferredQuest and state.prefs.content ~= "pvp" then
            plan.status = status("No verified task", "Auto is waiting for a clear action with a reward or progress to finish. It will retry automatically.")
        elseif missingDestination then
            plan.status = status("No verified task", "There is no confirmed destination for this quest. The planner will check for other work.")
        elseif untimedObjective then
            plan.status = status("No verified task", "Auto could not confirm a nearby objective or a time estimate for this quest.")
        elseif preference == "gear" then
            plan.status = status("Check equipment", "Review the items you carry and the equipment you wear.")
        elseif preference == "legacy" then
            plan.status = status("Check Legacy points", "Open Legacy Points in Settings to review the current challenges.")
        elseif preference then
            local reason = state.prefs.content == "pvp"
                and "No covered PvP step advances this goal. Choose Auto to review eligible battlegrounds and PvP quests."
                or "No covered task with current evidence advances your selected goal."
            plan.status = status("No suitable task", reason)
        elseif state.prefs.content == "pvp" then
            plan.status = status("Check PvP options", "Visit a Battlemaster in a capital city to check available queues. "
                .. "Battlegrounds award Honor and Rank Points.")
        elseif plan.skippedFare then
            plan.status = status("No verified task", "The quest stays in your log. Auto will reconsider it when travel options change.")
            plan.status.skippedQuest = "flight cost"
        elseif plan.skippedGearTrip then
            plan.status = status("No verified task", "Auto skipped a trip because the quest gear is weaker for your role than what you wear. The quest stays in your log.")
            plan.status.skippedQuest = "weaker quest gear"
        elseif snapshot.deferredFarmTrip then
            plan.status = status("No verified task", "Auto skipped a farming detour because it cannot confirm the earnings justify the trip. It will check again as you play.")
        else
            plan.status = status("No verified task", "No covered step currently matches your progress and content choices.")
        end
    end
    -- priceDeliveries only drops an existing quote after repricing its own
    -- stop. Routes.guidance releases it later in this same refresh.
    local heldFare = state.flight and ((state.flight.spent or 0) > 0 or (state.flight.reservation and not plan.skippedFare))
    if (questRanges or missedRuns) and canImproveRoutine
        and not (state.pinned or state.finish or itemGoal or selectedKey or snapshot.questDialogue)
        and snapshot.questCoverage == "visible log" and snapshot.worldReads == "enabled" then
        if not heldFare and not plan.current and plan.status and plan.status.label == "No verified task" then
            plan.questRanges, plan.missedRuns = questRanges, missedRuns
        elseif plan.handInTravelLimit then
            -- Only arm these if routing later yields an idle plan and releases the quote.
            plan.routeWatch = { ranges = questRanges, runs = missedRuns }
        end
    end
    -- This is an idle cue only. Keep movement watches, accepted quests and
    -- flight intent intact so a real alternative can take over immediately.
    local idle = plan.status
    if not plan.current and idle and snapshot.outdoorGroup and not idle.deferredCharge
        and (idle.chargeState == "unknown" or idle.skippedQuest == "flight cost" or idle.skippedQuest == "weaker quest gear")
        and position and not (preference or state.pinned or state.finish or committedTravel or itemGoal or selectedKey
            or snapshot.questDialogue or heldFare) then
        idle.label, idle.groupIdle = "Stay with group", true
        if idle.chargeState == "unknown" then
            idle.reason = "Auto found no clear upgrade or worthwhile detour. "
                .. "A quest has an unknown hand-in cost. Auto will check again when your group or quest log changes."
        end
    end
    plan.dungeonObservation = dungeonObservation or nil
    return plan
end

function Planner.commit(state, plan, currentRevision)
    if not state or plan.revision ~= currentRevision then return false end
    local current = plan.current
    local temporary = current and (current.study or current.transmuteReview or current.saltReview or current.argentReward or current.carriedStatGain
        or current.fishingTournament or current.blasted or current.realLoot or current.bankedGear or current.carriedWeapon
        or current.carriedAccessory or current.autoRaid or current.saleReview or current.gearRecipeReview or current.trainerReview
        or (not state.prefs.goal and (current.merchantGearReview or current.pvpPurchase)))
    if current and not plan.preserveCurrent and not current.repair and (not temporary or state.pinned == current.key) then
        if current.key ~= state.current then state.currentQuestDestination = nil end
        if current.quest and current.point and current.flightIntent == current.key then
            state.currentQuestDestination = current.key
        end
        state.current = current.key
    end
    return true
end

-- Once nearby alternatives have been tried, a destination alone still
-- does not tell the player how to reach it. Keep the saved quest intact.
local function missingTransport(state, snapshot, waiting)
    local step, ledger = waiting.current, state.flight
    if not (waiting.handInTravelLimit and step.noTransport and step.ordinaryQuest and step.soloQuest
        and step.oneTimeQuest and step.questWaypoint and step.phase == "turnIn" and step.goal == "quests")
        or snapshot.positionIssue or snapshot.taxiOpen or snapshot.questCoverage ~= "visible log"
        or step.costs or step.conflict or step.progressionGoal or step.resetKind or step.attunement
        or step.handInContinuation or step.journeyReturn or step.legacyPoint or step.tradeFollowUp
        or step.chainNext or step.questTiming or waiting.ferryOrigin or waiting.itinerary
        or (ledger and (ledger.reservation or (ledger.spent or 0) > 0)) then return end
    local reason = "Auto will reconsider " .. (step.title or "this hand-in")
        .. " when a route from here is available. Travel time is unknown."
    local note = questBenefit(step, snapshot)
    local idle = status("No confirmed route", note and (reason .. "\n" .. note) or reason)
    idle.skippedQuest = "quest route"
    if snapshot.outdoorGroup then
        idle.label, idle.groupIdle = "Stay with group", true
        idle.reason = "There is no confirmed route to a ready hand-in. Auto will check again when a route or nearby task becomes available."
    end
    local watch = waiting.routeWatch
    return { revision = waiting.revision, status = idle, queue = {}, reservations = {},
        questRanges = watch and watch.ranges, missedRuns = watch and watch.runs,
        sessionNote = waiting.sessionNote, sessionRecheckAt = waiting.sessionRecheckAt,
        travelEvidenceExpiresAt = waiting.travelEvidenceExpiresAt }
end

function Planner.localQuest(state, snapshot, candidates, waiting)
    local current, prefs = waiting.current, state.prefs
    if not (current.soloQuest or current.questCheck or waiting.handInTravelLimit)
        or (current.costs and current.costs.cash) or prefs.goal or state.pinned
        or state.finish or waiting.hearthRecheckAt or (state.flight and state.flight.pending) then return end
    local timed = prefs.sessionSeconds ~= nil
    local remaining = timed and app.State.sessionRemaining(state, snapshot.serverTime)
    if timed and (not remaining or remaining <= 0) then return end
    local position = Evidence.value(snapshot, "position")
    local ferryOrigin = waiting.ferryOrigin
    if not position or (not current.questCheck and (not current.point or (position.map == current.point.map and not ferryOrigin))) then return end
    -- The main ranking already considered personal rewards in reach.
    -- Never substitute a solo detour or pickup for a party's activity.
    if Evidence.value(snapshot, "groupSize") ~= 0 then
        if snapshot.outdoorGroup and not snapshot.questDialogue then
            return missingTransport(state, snapshot, waiting)
        end
        return
    end
    local nearby, offers, objectives = {}, {}, {}
    for _, step in ipairs(candidates) do
        if step.key ~= current.key and (not ferryOrigin or app.Routes.ferryShore(step.point) == ferryOrigin) then
            local yards = app.Routes.distance(position, step.point)
            local withinReach = yards and (not timed or yards <= app.Routes.arrivalRange)
            local shortAction = not timed or step.phase == "turnIn" or (step.resetIn and step.resetIn > 0)
            if step.soloQuest and not step.questCheck and not (step.costs and step.costs.cash) and withinReach and shortAction then
                nearby[#nearby + 1] = step
            elseif (step.ordinaryPickup or step.weeklyPickup) and (not step.point or withinReach) then
                offers[#offers + 1] = step
            elseif timed and withinReach and step.soloQuest and plainObjective(step)
                and not app.Routes.requiresApproach(position, step.point, snapshot) then
                objectives[#objectives + 1] = step
            end
        end
    end
    local plan = #nearby > 0 and Planner.plan(state, snapshot, nearby)
    if not (plan and plan.current) and #offers > 0 then plan = Planner.plan(state, snapshot, offers) end
    -- Preserve local hand-ins, recurring work and offers before using an
    -- ordinary objective already in reach. Never commit this temporary plan.
    if not (plan and plan.current) and #objectives > 0 then
        plan = Planner.plan(state, snapshot, objectives)
        local objective = plan.current
        if not objective then return missingTransport(state, snapshot, waiting) end
        if not plan.sharedQuestStop then
            plan.selectionNote = "This quest waypoint is within " .. app.Routes.arrivalRange
                .. " yards on your map. Completion time is unknown."
        end
        local why = current.questCheck and (current.title .. " still needs a check.")
            or ("The route to " .. current.title .. " is unconfirmed.")
        objective.reason = objective.reason .. "\n" .. why
        app.Routes.localGuidance(objective, position)
        return plan
    end
    local step = plan and plan.current
    if not step then return missingTransport(state, snapshot, waiting) end
    local reason = current.questCheck and (current.title .. " needs a check.\n" .. current.reason)
        or ("the route to " .. current.title .. " is unconfirmed.")
    local alternative = "This quest is available here while "
    if step.weeklyPickup then
        alternative = "Auto can review the nearby weekly while "
    elseif step.ordinaryPickup then
        alternative = "Auto can check this local quest while "
        if not step.dailyPickup then step.travelLabel = "Find quest giver" end
    end
    step.reason = step.reason .. "\n\n" .. alternative .. reason
    if timed and step.phase ~= "turnIn" and not step.timingKind then
        step.reason = step.reason .. "\nTime to finish the quest is unknown."
    end
    app.Routes.localGuidance(step, position)
    return plan
end
