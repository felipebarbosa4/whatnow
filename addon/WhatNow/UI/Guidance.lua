local _, app = ...
local Guidance = {}
app.Guidance = Guidance
local Icon, Theme = app.GoalIcon, app.Theme
local PvPObjective = app.PvPObjective
local RecipeCard = app.RecipeCard

local function destinationText(step, playerRelative)
    if not step then return end
    if not playerRelative and step.direction and step.destination then
        return app.Locale.direction(step.direction) .. "  " .. app.Locale.text(step.destination)
    end
    return step.mailLocation or step.bagLocation or step.destination
end

function Guidance.model(plan)
    local step = plan.current or plan.status
    local item = app.Evidence.integer(step.item) and step.item > 0 and step.item or nil
    local icon
    if step.pvpObjective and not item then
        icon = PvPObjective.target(step.pvpObjective, step.phase == "turnIn")
    elseif plan.current and (item or step.quest or step.attunement or step.spell or step.objectiveTexture) then
        icon = {
            item = item, itemLink = step.itemLink, itemName = step.itemName, itemTexture = step.itemTexture,
            spell = step.spell, texture = step.objectiveTexture or step.spellTexture,
            title = step.title or step.label, description = step.label,
            quest = step.quest ~= nil, turnIn = step.phase == "turnIn", attunement = step.attunement,
        }
    end
    return {
        label = step.label,
        destination = destinationText(step),
        icon = icon,
    }
end

-- A listing beside a different reward must never replace that reward's item.
local function weeklyDrop(plan, snapshot)
    if not snapshot then return end
    local source = snapshot.weeklySource
    if source and not source.issue and not source.listingOnly then
        local inside = source.inside
        local target = source.collected or (inside and inside.weeklyTarget) or source.target
        if target then
            return target, not source.stock and (source.counts or (inside and inside.weeklyObjectives)),
                source.targets, source.collected ~= nil
        end
    end
    local work = plan.current or plan.deferredDungeon
    local weekly = work and app.Quests.weeklyDungeon[work.quest]
    if not weekly or not (plan.current or snapshot.weeklyPartyAction or plan.weeklyMeeting) then return end
    for _, quest in ipairs(snapshot.quests or {}) do
        local target = quest.weeklyTarget
        if quest.id == work.quest and target and target.item == work.item then
            return target, quest.weeklyObjectives, weekly.targets
        end
    end
end

-- Display the winning comparison, never the wallet balance or an hourly extrapolation.
local function farmValue(estimate, rate)
    if not estimate or not app.Evidence.integer(estimate.low) or estimate.low == 0
        or not app.Evidence.integer(estimate.window) or estimate.window == 0 then return end
    local coins, seconds = estimate.low, estimate.window
    local gold, silver, copper = math.floor(coins / 10000), math.floor(coins / 100) % 100, coins % 100
    local amount = (gold > 0 and gold .. "g " or "") .. (silver > 0 and silver .. "s " or "")
        .. (copper > 0 and copper .. "c" or "")
    local window = seconds % 60 == 0 and (seconds / 60) .. " min" or seconds .. " sec"
    return (rate and "Vendor rate\n" or "Vendor est.\n") .. amount:gsub(" $", "") .. " / " .. window
end

local function rewardValue(gain, seconds)
    if not seconds or seconds <= 0 then return gain end
    local time = seconds < 60 and (seconds .. "s") or string.format("%dm %02ds", math.floor(seconds / 60), seconds % 60)
    return gain .. "\n~" .. time .. " run"
end

local function coinAmount(amount)
    if amount == 0 then return "0c" end
    local units = {}
    local gold, silver, copper = math.floor(amount / 10000), math.floor(amount / 100) % 100, amount % 100
    if gold > 0 then units[#units + 1] = "|cffffd36a" .. gold .. "g|r" end
    if silver > 0 then units[#units + 1] = "|cffd6e3ee" .. silver .. "s|r" end
    if copper > 0 then units[#units + 1] = "|cffffb683" .. copper .. "c|r" end
    return table.concat(units, " ")
end

local function objectiveCard(plan, snapshot, model)
    local step, icon = plan.current or plan.status, model.icon
    local drop, counts, targets, collected = weeklyDrop(plan, snapshot)
    local tab, mob, zone, have, need = app.Locale.text("Now")
    local shortage, estimate, walk, gain
    local unlock = step.unlockCard
    if step.spelunkerDungeon and step.inDungeon then
        local goal = step.legacyPoint
        local art = goal.icon and ("|T" .. goal.icon .. ":12:12|t ") or ""
        return {tab="Legacy", action="Goal", link=art .. "[1 Legacy Point]",
            zone=step.spelunkerDungeon.name, bossFirst=true, title=goal.title,
            count=goal.dungeonDone .. "/" .. goal.dungeonTotal}
    end
    local daily = step.dailyReal
    if daily then
        local art = daily.texture and ("|T" .. daily.texture .. ":12:12|t ") or ""
        model.icon = {texture=daily.texture, title="Tarnished Undermine Reals",
            description="Today's boss reward is open. The number is your current balance."}
        return {tab="Daily", action=step.dailyInside and not step.bearing and "Reward" or "Farm", link=art .. "[Tarnished Undermine Reals]",
            mob=daily.boss, zone=daily.zone, title="Reals for gear", count=daily.balance .. " held"}
    end
    -- Show this quest's confirmed reward. Stop totals and fare comparisons
    -- belong in Details. Never cache a payout while reads are suspended.
    if not drop and plan.current and step.phase == "turnIn" and step.goal == "quests"
        and step.oneTimeQuest and step.ordinaryQuest and step.soloQuest
        and (step.noRewardItems or step.listedCoinOnly) and not (step.costs or step.fallback or step.conflict)
        and app.Evidence.integer(step.coinReward) and step.coinReward > 0 then
        local walking = step.label == "Collect quest gold" and step.approachPoint == step.point
            and app.Evidence.finite(step.bearing)
        local here = step.label == "Turn in quest" and plan.payout and plan.payout.step == step and not plan.payout.walk
        local quest = (walking or here) and app.Forever.name(step.title)
        if quest then
            return { tab = app.Locale.text("Gold"), title = quest, estimate = coinAmount(step.coinReward), payment = true }
        end
    end
    -- Keep the actual quest visible when a travel instruction replaces
    -- its action. The same card can then be held without a live tooltip.
    if plan.travelLeg and plan.current and not drop and step.goal == "quests" and step.quest
        and icon and not icon.item and not unlock then
        local quest = app.Forever.name(step.title)
        if quest and quest ~= step.destination and quest ~= plan.objectiveDestination then
            return { tab = tab, title = quest }
        end
    end
    if drop then
        mob, zone = drop.boss, drop.dungeon
        if not icon or icon.item ~= drop.item then
            icon = {item=drop.item, title=step.title, description=mob}
            model.icon = icon
        end
        if collected then
            have, need = 1, 1
        elseif counts and counts[drop.item] == false then
            have, need = 0, 1
            local index = 1
            for _, entry in ipairs(targets) do
                if counts[entry.item] == true then index = index + 1
                elseif counts[entry.item] ~= false then index = nil break end
            end
            if index then tab = "Step " .. index end
        end
    elseif not icon or not icon.item then
        return
    elseif unlock then
        tab, mob, zone = "Step " .. unlock.stage, unlock.source, unlock.place
        have, need = unlock.have, unlock.need
    elseif step.setItem == icon.item then
        tab, mob, zone = app.Locale.text("Gear"), step.setBoss, step.gearActivity
        have, need = 0, 1
    elseif step.collectionItem and step.collectionItem.id == icon.item then
        have, need = step.collectionItem.count, step.collectionItem.required
    elseif step.bagLocation and step.item == icon.item then
        if step.gearCarried then tab = app.Locale.text("Gear") end
        -- A neutral comparison has no preferred stat outside a proven tie-break.
        local stats = step.autoRoleStats or (step.advantageField and step.neutralArmorStats)
        if stats then
            for _, field in ipairs(stats.fields) do
                if stats.deltas[field] > 0 and (not step.advantageField or step.advantageField == field) then
                    gain = "|cff83e89b+" .. stats.deltas[field] .. " " .. app.Locale.text(app.Gear.statNames[field]) .. "|r"
                    estimate = gain
                    break
                end
            end
        end
    elseif plan.upgradeWalk and plan.upgradeWalk.step == step and step.label == "Claim gear upgrade"
        and step.item == icon.item and step.approachPoint == step.point and app.Evidence.finite(step.bearing) then
        walk, tab = plan.upgradeWalk, app.Locale.text("Gear")
        if step.gearActivity ~= step.destination then mob = step.gearActivity end
        gain = "|cff83e89b+" .. walk.gain .. " " .. app.Locale.text(walk.stat) .. "|r"
        estimate = rewardValue(gain, walk.seconds)
    elseif not step.farmReview and not step.flightBlocked and step.label ~= "Check farm route"
        and (step.materialSource or step.materialNeed) then
        local area = step.materialSource
        if area then mob, zone = area.targets, area.destination end
        if app.Evidence.integer(step.materialNeed) and step.materialNeed > 0 then
            tab, shortage = "Stock", step.materialNeed .. " left"
        else
            tab, have, need = "Farm", step.farmGain, step.farmGoal
            if step.measuredAutoFarm then estimate = farmValue(step.farmEstimate or step.openFarmRate, step.openFarmRate) end
        end
    end
    local F = app.Forever
    local title = (unlock and unlock.name) or F.name(icon.itemName) or F.name(F.read(C_Item and C_Item.GetItemNameByID, icon.item))
        or (drop and "Weekly item")
    if not title then return end
    local progress = app.Evidence.integer(have) and app.Evidence.integer(need) and need > 0 and have <= need
    local link
    if progress and (unlock or drop or step.setItem == icon.item) then
        local texture = icon.itemTexture or F.read(C_Item and C_Item.GetItemIconByID, icon.item)
        local art = app.Evidence.integer(texture) and texture > 0 and ("|T" .. texture .. ":12:12|t ") or ""
        link = art .. "[" .. title .. "]"
        if unlock and unlock.materials then title = "Materials" end
    end
    if unlock and mob and app.Locale.language == "enUS" then
        if step.label == "Check quest pickup" then model.label = "Ask about"
        elseif unlock.item and step.label == "Do quest objectives" then model.label = "Collect" end
    elseif step.setItem == icon.item and step.label == "Find set boss" and app.Locale.language == "enUS" then
        model.label = "Obtain"
    end
    return {title=title, link=link, unlock=unlock, tab=tab, mob=mob, zone=zone, bossFirst=mob and step.destination == mob,
        count=shortage or (progress and (have .. "/" .. need)), checked=progress and have == need,
        estimate=estimate, walk=walk, gain=gain, seconds=walk and walk.seconds}
end

-- Keep warnings, fares and special instructions in the regular detail view.
local function compactDetails(step, model)
    if step.dailyReal and (step.weeklyPartyButton or step.weeklyJoin) then
        local daily = step.dailyReal
        local prompt = step.weeklyPartyButton and "Confirm only if your party agreed to this dungeon.\n" or ""
        return prompt .. "|cffff7933" .. daily.boss .. "|r can drop |cff52dbffReals|r for gear.\n"
            .. "Weekly complete. Daily reward open.\n" .. daily.choice
            .. (daily.minutes and ("\n~" .. daily.minutes .. " min excluding group search.") or "")
    end
    local card = step.unlockCard
    if not card or not card.stage or step.flightBlocked or step.conflict or app.Locale.language ~= "enUS" then return end
    local pickup = step.label == "Check quest pickup"
    if not (pickup or step.label == "Accept quest" or step.label == "Review quest offer"
        or (card.item and step.label == "Do quest objectives")) then return end
    local lines = {"|cffffcc52Step " .. card.stage .. "/" .. card.stages .. "|r   Opens " .. step.unlockDestination .. "."}
    if card.name then
        lines[#lines+1] = "|cff52dbff" .. card.name .. "|r  " .. card.have .. "/" .. card.need
    end
    local place = card.place or model.destination
    if card.source or place then
        lines[#lines+1] = (card.source and ("|cffff7933" .. card.source .. "|r  ") or "")
            .. (place and ("|cffffcc52" .. place .. "|r") or "")
    end
    if pickup then lines[#lines+1] = "Offer unconfirmed." end
    return table.concat(lines, "\n")
end

-- The checkbox is an indicator. Only the game can confirm a receipt.
local function createCard(hud)
    local card = CreateFrame("Frame", "WhatNowStepCard", hud)
    card:SetAllPoints()
    card:EnableMouse(false)
    local function text(name, r, g, b)
        local line = card:CreateFontString(name, "OVERLAY", "GameFontHighlightSmall")
        line:SetJustifyH("LEFT")
        line:SetWordWrap(true)
        line:SetTextColor(r, g, b)
        return line
    end
    local function fill(top, left, width, height, r, g, b, layer)
        local block = card:CreateTexture(nil, layer or "BACKGROUND")
        block:SetPoint("TOPLEFT", left, -top)
        block:SetSize(width, height)
        block:SetColorTexture(r, g, b, 1)
        return block
    end
    fill(0, 7, 50, 15, .32,.42,.63)
    fill(1, 8, 48, 13, .07,.11,.24, "ARTWORK")
    card.tab = text("WhatNowStepTab", .20,.90,1)
    card.tab:SetPoint("TOPLEFT", 8, -2)
    card.tab:SetWidth(48)
    card.tab:SetJustifyH("CENTER")
    card.extra = text("WhatNowStepSource", 1,.47,.20)
    card.link = text("WhatNowStepLink", .20,.90,1)
    card.item = text("WhatNowStepItem", .30,.87,1)
    card.count = text("WhatNowStepCount", .96,.97,1)
    card.count:SetJustifyH("RIGHT")
    card.box = fill(0, 0, 10, 10, .45,.55,.77)
    card.inset = fill(0, 0, 8, 8, .034,.05,.14, "ARTWORK")
    card.tick = card:CreateTexture(nil, "OVERLAY")
    card.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    card.tick:SetPoint("CENTER", card.box, "CENTER", 0, 0)
    card.tick:SetSize(16, 16)
    card:Hide()
    return card
end

local function button(parent, label, width, action, primary)
    local control = CreateFrame("Button", nil, parent)
    Theme.button(control, primary)
    control:SetSize(width, 24)
    control:SetText(app.Locale.text(label))
    control:SetScript("OnClick", action)
    return control
end

local function settingsButtonText(label)
    if label == "Settings" and app.Locale.language == "ptBR" then return "Config." end
    return app.Locale.text(label)
end

local function journeyStageDetails(stage, currentRewards, objectiveShown)
    local details, rewards = {}, {}
    if not objectiveShown then
        local activity = app.Quests.pvpJourney[stage.quest]
        local area = activity.battlemasters or activity.outdoor
        details[#details + 1] = stage.objective or (area and area.name)
    end
    local amounts = currentRewards or (not objectiveShown and stage)
    if amounts and amounts.honor then rewards[#rewards + 1] = amounts.honor .. " Honor" end
    if amounts and amounts.rankPoints then rewards[#rewards + 1] = amounts.rankPoints .. " Rank Points" end
    if #rewards > 0 then
        local heading = currentRewards and "Current rewards" or "Published rewards"
        details[#details + 1] = heading .. "  ·  " .. table.concat(rewards, " · ")
    end
    if stage.legacy then details[#details + 1] = "Legacy challenge  ·  " .. stage.legacy .. " Legacy Point" end
    if #details > 0 then return "\n" .. table.concat(details, "\n") end
    return ""
end

local function stepTitle(step)
    if step.attunement and not step.quest and step.title then return app.Locale.unlockTitle(step.title) end
    return step.title or step.label
end

local function stopAmount(amount, count)
    return coinAmount(amount) .. (count > 1 and (" across " .. count .. " hand-ins") or "")
end

local function farmTripText(travel, mode, fare)
    if not travel then return " here" end
    if mode == "run" then return " after about " .. travel .. " of running" end
    return " after " .. travel .. " of travel"
        .. (mode == "hearth" and " by Hearthstone" or " and a " .. coinAmount(fare) .. " fare")
end

local function detailText(step, plan, marketNote, compactJourney, expanded)
    local payout = plan.payout and plan.payout.step == step and step.phase == "turnIn" and plan.payout
    local rationale = step.reason or ""
    local run = plan.runReturn and plan.runReturn.step == step and plan.runReturn
        or plan.localFarmReturn and plan.localFarmReturn.step == step and plan.localFarmReturn
    local offer = plan.gearOffer and plan.gearOffer.step == step and plan.gearOffer
    if (payout or run or offer) and rationale == app.Quests.readyReason then rationale = "" end
    local reason, rest
    if step.pvpObjective then reason, rest = rationale:match("^(.-)\n\n(.+)$") end
    reason = reason or rationale
    if step.unlockSummary then reason = step.unlockSummary .. "\n" .. reason end
    if expanded and step.unlockStock then reason = reason .. "\n" .. step.unlockStock end
    if plan.selectionNote then
        reason = (plan.sessionNote and (plan.sessionNote .. "\n") or "") .. plan.selectionNote
            .. (reason ~= "" and ("\n" .. reason) or "")
    end
    if plan.priorityNote then reason = (reason ~= "" and (reason .. "\n") or "") .. plan.priorityNote end
    if plan.dungeonRemainderNote then reason = reason .. "\n" .. plan.dungeonRemainderNote end
    if plan.sameSetVisit then reason = reason .. "\nThis wing can also drop " .. table.concat(plan.sameSetVisit, " / ") .. "." end
    if plan.sameSetRealBoss then reason = reason .. "\nCheck " .. plan.sameSetRealBoss .. " for today's Tarnished Undermine Reals." end
    local fee = step.phase == "turnIn" and step.costs and step.costs.cash
    if fee then reason = reason .. "\nThe hand-in costs " .. fee .. " copper." end

    local gain = run and run.statComparison and (run.statComparison .. " for the same slot.\n") or ""
    local benefit = run and run.gear and ((run.gearCount or 1) > 1
        and (run.gearCount .. " role upgrades and ") or "Role upgrade and ") or "Collect "
    -- A local reward can beat the farm after the farm displaced the
    -- trip, or clear both thresholds while the trip still leads.
    local comparison = run and (run.trip and run or (run.farm and plan.localFarmReturn))
    if comparison then
        local trip = comparison.trip
        local mode = trip.mode == "taxi" and "flight" or (trip.mode == "hearth" and "Hearthstone" or "tram")
        local payout = stopAmount(trip.gross, trip.count)
        if trip.fare > 0 then
            payout = payout .. ". After the " .. coinAmount(trip.fare) .. " fare, you "
                .. (trip.net < 0 and ("lose " .. coinAmount(-trip.net)) or ("keep " .. coinAmount(trip.net)))
        end
        local choice
        if run.low and run.journey then
            local farm = run.journey
            choice = farm.material .. " over " .. run.time .. " could yield " .. coinAmount(run.low)
                .. " at the low observed rate" .. farmTripText(farm.travel, farm.mode, farm.fare)
                .. ". Includes unsold drops at vendor prices. Drops vary."
        elseif run.low then
            choice = "Stay here. Low estimate for " .. run.time .. " is " .. coinAmount(run.low)
                .. ", including unsold drops at vendor value. Actual drops vary."
        else
            choice = benefit .. stopAmount(run.amount, run.count)
                .. " after about " .. run.time .. " of running."
                .. (run.count > 1 and (" This quest pays " .. coinAmount(step.gearRewardMoney or step.coinReward) .. ".") or "")
        end
        local other = trip.count > 1 and "Other stop by " or "Other hand-in by "
        if run.farm then
            choice = choice .. "\n" .. run.material .. " over " .. (run.farmTime or run.otherTime)
                .. " could yield up to " .. coinAmount(run.farm.high) .. farmTripText(run.travelTime, run.mode, run.farm.fare)
                .. " at the best observed rate."
                .. " Includes wallet changes and unsold drops at vendor prices. Drops vary. Supplies and return costs are unknown."
        end
        reason = gain .. choice .. "\n" .. other .. mode .. " pays " .. payout .. ". Fastest measured travel " .. comparison.otherTime
            .. ". No hand-in fees. Terrain and hand-ins can add time.\n" .. reason
    elseif run and run.farm then
        local estimate = run.farm
        local trip = farmTripText(run.travelTime, run.mode, estimate.fare)
        local shared = run.count > 1
        reason = gain .. benefit .. stopAmount(run.amount, run.count)
            .. " after about " .. run.time .. " of running. No hand-in fee."
            .. (shared and (" This quest pays " .. coinAmount(run.gear and step.gearRewardMoney or step.coinReward) .. ".") or "")
            .. "\n" .. run.material .. " over " .. run.otherTime .. " could yield up to " .. coinAmount(estimate.high)
            .. trip .. " at the best observed rate. Includes wallet changes and unsold drops at vendor prices."
            .. " Drops vary. Supplies and return costs are unknown. Terrain and the hand-in can add time.\n" .. reason
    elseif run and run.gear then
        local shared = run.count > 1 or run.otherCount > 1
        reason = gain .. benefit .. stopAmount(run.amount, run.count) .. " in about " .. run.time .. " of running."
            .. (run.count > 1 and (" This quest pays " .. coinAmount(step.gearRewardMoney) .. ".") or "")
            .. (shared and "\nThe other stop pays " or " The other hand-in pays ")
            .. stopAmount(run.alternative, run.otherCount) .. " in about " .. run.otherTime
            .. (shared and ". No hand-in fees." or ". Both hand-ins are free.")
            .. (run.listedAlternative and " The other run uses a listed turn-in." or "")
            .. (shared and " Terrain and hand-ins can add time.\n" or " Terrain can add time.\n") .. reason
    elseif run then
        local shared = run.count > 1 or run.otherCount > 1
        local total = stopAmount(run.amount, run.count)
        local comparison = "The other hand-in lists no coin or items. Estimated run "
        if not run.emptyAlternative then
            comparison = (run.tied and "Same return per second as " or "Better return per second than ")
                .. stopAmount(run.alternative, run.otherCount)
                .. " in about "
        end
        local summary = "Collect " .. total .. " after about " .. run.time .. " of running."
            .. (run.count > 1 and (" This quest pays " .. coinAmount(step.coinReward) .. ".") or "")
            .. "\n" .. comparison .. run.otherTime .. "."
            .. (shared and "\nNo coin required at either stop." or "\nBoth hand-ins are free.")
            .. (run.listedAlternative and " The other run uses a listed turn-in." or "")
            .. " Estimates exclude terrain and time at the NPC."
        reason = summary .. (reason ~= "" and ("\n" .. reason) or "")
    elseif offer then
        local summary = "Role upgrade" .. (offer.amount > 0 and (" and " .. stopAmount(offer.amount, offer.count)) or "")
            .. " in about " .. offer.time .. " of running."
        if offer.count > 1 then summary = summary .. " This quest pays " .. coinAmount(step.gearRewardMoney) .. "." end
        if offer.alternative then
            summary = summary .. "\nThe other stop pays " .. stopAmount(offer.alternative, offer.otherCount)
                .. " in about " .. offer.otherTime .. " without the upgrade."
                .. (offer.listedAlternative and " The other run uses a listed turn-in." or "")
        end
        reason = summary .. " No hand-in fees. Terrain can add time.\n" .. reason
    elseif payout and payout.walk then
        local best, other = payout.walk.best, payout.walk.second
        local summary = "Collect " .. stopAmount(best.total, best.count) .. " in " .. best.yards .. " yd. No hand-in fee."
        if best.count > 1 then summary = summary .. " This quest pays " .. coinAmount(step.coinReward) .. "." end
        if other then
            local tied = best.total * other.yards == other.total * best.yards
            summary = summary .. "\n" .. (tied and "Same gold per yard as " or "More gold per yard than ")
                .. stopAmount(other.total, other.count) .. " in " .. other.yards .. " yd."
            if other.lead.databasePoint then summary = summary .. " The other stop is listed." end
        end
        reason = summary .. (reason ~= "" and ("\n" .. reason) or "")
    elseif payout then
        local summary = "Collect " .. coinAmount(payout.amount) .. " nearby. No coin required."
        if payout.lead then
            summary = summary .. "\n" .. coinAmount(payout.lead) .. " more than the next comparable quest here."
        end
        if reason ~= "" then summary = summary .. "\n" .. reason end
        reason = summary
    end
    local deferred = plan.gearBeforeTrip
    if deferred then
        local mode = deferred.mode == "taxi" and "flight" or (deferred.mode == "hearth" and "Hearthstone trip" or "tram ride")
        local time = deferred.minimum
        if time ~= deferred.maximum then time = time .. " to " .. deferred.maximum end
        local net = deferred.fare > 0 and (" after the " .. coinAmount(deferred.fare) .. " fare") or " with no fare"
        reason = "This role upgrade is already in your bags. No purchase or travel needed.\n"
            .. (deferred.count > 1 and "The stop pays " or "The quest pays ") .. stopAmount(deferred.net, deferred.count) .. net .. ". The " .. mode .. " took " .. time
            .. " before hand-in. Auto will check the route again.\n" .. reason
    end
    local delivery = plan.delivery
    if delivery and delivery.fare then
        local net = delivery.gross - delivery.fare
        local summary = (delivery.count > 1 and "Stop pays " or "Quest pays ") .. stopAmount(delivery.gross, delivery.count) .. ". "
        if delivery.offered ~= delivery.fare then
            summary = summary .. "Skip the " .. coinAmount(delivery.offered) .. " flight. "
        end
        if delivery.vendor then
            summary = summary .. "The weaker item has a vendor value of " .. coinAmount(delivery.vendor)
                .. ", separate from the cash reward. "
        end
        local other = delivery.comparison
        if delivery.otherSeconds and delivery.fare < delivery.offered then
            local price = delivery.fare == 0 and "No fare." or ("Fare " .. coinAmount(delivery.fare) .. ".")
            summary = summary .. price .. "\nAllow " .. delivery.seconds .. " to keep " .. coinAmount(net)
                .. " instead of " .. coinAmount(delivery.gross - delivery.offered)
                .. " in " .. delivery.otherSeconds .. " on the faster flight."
        elseif other then
            summary = summary .. (delivery.fare == 0 and "No fare." or ("Fare " .. coinAmount(delivery.fare) .. "."))
                .. "\nYou keep " .. coinAmount(net) .. " in " .. other.time .. "."
        else
            summary = summary .. (delivery.fare == 0 and "No fare on this route."
                or ("After the " .. coinAmount(delivery.fare) .. " fare, you keep " .. coinAmount(net) .. "."))
        end
        if other then
            local choice = other.tied and (other.cheaper and "Same rate, lower fare." or "Both pay the same rate.")
                or "More gold for your time."
            summary = summary .. "\n" .. (other.title or "The other stop") .. " would leave "
                .. stopAmount(other.net, other.count) .. " in " .. other.otherTime .. ". " .. choice
        end
        local farm = plan.farmTripComparison
        if farm and farm.step == step then
            if farm.low and farm.low > 0 then
                summary = summary .. "\n" .. farm.material .. " over " .. farm.time .. " could yield "
                    .. coinAmount(farm.low) .. " at the low observed rate" .. farmTripText(farm.travel, farm.mode, farm.fare)
                    .. ". Including unsold drops at vendor prices, this misses the 50% margin over "
                    .. (farm.high > net and ("the local farm estimate of " .. coinAmount(farm.high)) or "the quest payout") .. "."
            else
                summary = summary .. "\nNo qualifying " .. farm.material .. " return after travel within " .. farm.time .. "."
            end
        end
        reason = summary .. "\n" .. reason
    end
    local sale = plan.resale
    if sale then
        reason = "The flight costs " .. coinAmount(sale.offered) .. " and the quest pays " .. coinAmount(sale.gross)
            .. ". The reward is weaker than your gear. Selling it to a vendor for " .. coinAmount(sale.vendor)
            .. " would leave " .. coinAmount(sale.gross + sale.vendor - sale.offered) .. " after the fare.\n" .. reason
    end
    local skipped = plan.skippedFare
    if skipped then
        local loss = skipped.offered - skipped.gross - (skipped.vendor or 0)
        local name = skipped.count > 1 and (skipped.count .. " hand-ins at the same stop") or skipped.title or "a delivery"
        local note = "Skipped " .. name .. ". Reward " .. coinAmount(skipped.gross)
            .. (skipped.vendor and (" plus a weaker item worth " .. coinAmount(skipped.vendor) .. " at a vendor") or "")
            .. ", flight " .. coinAmount(skipped.offered) .. ". "
            .. (skipped.vendor and "Even after selling it, you" or "You")
            .. (loss > 0 and (" would lose " .. coinAmount(loss) .. ".") or " would break even.")
        reason = plan.current and (reason .. "\n" .. note) or (note .. "\n" .. reason)
    end
    local text = "|cfff2b85eWhy|r\n" .. reason
    if not compactJourney then
        local place = step.mailLocation or step.bagLocation or step.destination
        local action = step.label .. (place and ("  ·  " .. place) or "")
        if step.recipeCard and step.destination == step.recipeCard.name then action = step.label end
        if step.shopping then action = action .. "\n" .. step.shopping end
        if step.lootPath then action = action .. "\n" .. step.lootPath end
        if step.handInPlace then action = action .. "\nHand in to " .. step.handInPlace end
        if step.exchangeRequirements then action = action .. "\n" .. step.exchangeRequirements end
        text = "|cfff2b85eCurrent|r\n" .. action .. "\n\n" .. text
    end
    local nextStage = step.nextStage
    if nextStage then
        text = text .. "\n\n|cfff2b85eNext in Field of Honor|r\n" .. nextStage.title
            .. journeyStageDetails(nextStage) .. "\nCheck the offer with Wizzik."
    elseif step.chainNext then
        text = text .. "\n\n|cfff2b85eNext in the chain|r\n" .. step.chainNext
    elseif plan.next then
        text = text .. "\n\n|cfff2b85eNext|r\n" .. stepTitle(plan.next)
        if plan.sharedQuestStop then text = text .. "\nSame quest destination." end
        if plan.timedFollowUp then
            text = text .. "\nBoth activities fit by recorded time. Travel and requirements will be checked again."
        end
    end
    local extra = {}
    local function add(value)
        if value then extra[#extra + 1] = value end
    end
    if compactJourney then
        if step.journeyStage then
            local stage = journeyStageDetails(step.journeyStage, nil, step.pvpObjective ~= nil)
            if stage ~= "" then add(stage:sub(2)) end
        end
        add(text)
        text = ""
    end
    add(rest)
    add(step.pvpMilestone)
    add(step.craftComparison)
    add(step.raidProgress)
    if not plan.selectionNote then add(plan.sessionNote) end
    add(plan.marketComparison)
    add(plan.saleNote)
    add(marketNote)
    add(plan.farmNote)
    add(plan.farmSettlement)
    add(plan.merchantNote)
    add(plan.finishNote)
    if step.evidence then add("Evidence  " .. step.evidence) end
    return text, #extra > 0 and table.concat(extra, "\n\n") or nil
end

local function diagnosticWindow()
    local dialog = CreateFrame("Frame", "WhatNowDiagnostic", UIParent)
    dialog:SetPoint("CENTER", UIParent, "CENTER")
    dialog:SetFrameStrata("FULLSCREEN_DIALOG")
    dialog:SetClampedToScreen(true)
    dialog:EnableMouse(true)
    Theme.panel(dialog)
    dialog:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "WhatNowDiagnostic") end

    local title = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    local close = button(dialog, "Close", 60, function() dialog:Hide() end)
    close:SetPoint("TOPRIGHT", -10, -10)

    local scroll = CreateFrame("ScrollFrame", nil, dialog, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -51)
    scroll:SetPoint("BOTTOMRIGHT", -33, 46)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetFontObject(GameFontHighlight)
    edit:SetMultiLine(true)
    edit:SetMaxLetters(0)
    edit:SetAutoFocus(false)
    edit:EnableMouse(true)
    scroll:SetScrollChild(edit)

    local report
    local function selectAll()
        edit:SetFocus()
        edit:HighlightText(0, -1)
    end
    edit:SetScript("OnEscapePressed", function() dialog:Hide() end)
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput and self:GetText() ~= report then
            self:SetText(report)
            self:HighlightText(0, -1)
        end
    end)
    dialog:SetScript("OnHide", function() edit:ClearFocus() end)
    local select = button(dialog, "Select all", 112, selectAll)
    select:SetPoint("BOTTOMRIGHT", -12, 10)
    local hint = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    hint:SetPoint("LEFT", dialog, "BOTTOMLEFT", 16, 22)
    hint:SetPoint("RIGHT", select, "LEFT", -6, 0)
    hint:SetJustifyH("LEFT")
    local shortcut = app.Forever.read(IsMacClient) == true and "Command+C" or "Ctrl+C"
    hint:SetText(app.Locale.text("Press " .. shortcut .. " to copy the report."))

    return function(text, heading)
        if not text then dialog:Hide() return end
        title:SetText(app.Locale.text(heading or "WhatNow diagnostic"))
        report = text
        local width = 465
        dialog:SetSize(width, 430)
        dialog:SetScale(math.min(1, (UIParent:GetWidth() - 24) / width, (UIParent:GetHeight() - 24) / 430))
        edit:SetWidth(width - 49)
        local _, breaks = text:gsub("\n", "")
        edit:SetHeight((breaks + 2) * 18)
        edit:SetText(text)
        edit:SetCursorPosition(0)
        scroll:SetVerticalScroll(0)
        dialog:Show()
        if C_Timer and type(C_Timer.After) == "function" then
            -- Let the chat command finish before taking edit focus.
            C_Timer.After(0, function()
                if dialog:IsShown() and report == text then selectAll() end
            end)
        else
            selectAll()
        end
    end
end

local showDiagnostic, feedbackPicker
function Guidance.diagnose(text, heading)
    if feedbackPicker then feedbackPicker:Hide() end
    showDiagnostic = showDiagnostic or diagnosticWindow()
    showDiagnostic(text, heading)
end

local feedbackReasons = {
    { "location", "Wrong location" }, { "access", "Cannot access" }, { "done", "Already done" },
    { "time", "Bad estimate" }, { "interest", "Not interested" },
}

local function showFeedback(fields, choice)
    local text = "WhatNow feedback\nreason=" .. choice[2] .. fields.header .. fields[choice[1]]
    Guidance.diagnose(text, "Review feedback")
end

function Guidance.feedback(fields, reason)
    for _, choice in ipairs(feedbackReasons) do
        if reason == choice[1] then return showFeedback(fields, choice) end
    end
    if showDiagnostic then showDiagnostic(nil) end
    if not feedbackPicker then
        local picker = CreateFrame("Frame", "WhatNowFeedback", UIParent)
        feedbackPicker = picker
        picker:SetSize(340, 254)
        picker:SetPoint("CENTER", UIParent, "CENTER")
        picker:SetFrameStrata("FULLSCREEN_DIALOG")
        picker:SetClampedToScreen(true)
        picker:EnableMouse(true)
        Theme.panel(picker)
        picker:SetScript("OnHide", function() picker.fields = nil end)
        if UISpecialFrames then table.insert(UISpecialFrames, "WhatNowFeedback") end
        local title = picker:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 16, -16)
        title:SetText(app.Locale.text("Report a suggestion"))
        local close = button(picker, "Close", 60, function() picker:Hide() end)
        close:SetPoint("TOPRIGHT", -10, -10)
        local note = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        note:SetPoint("TOPLEFT", 16, -48)
        note:SetPoint("TOPRIGHT", -16, -48)
        note:SetText(app.Locale.text("Choose a reason to review the report. Nothing is sent automatically."))
        for index, choice in ipairs(feedbackReasons) do
            local control = button(picker, choice[2], 252, function()
                if picker.fields then showFeedback(picker.fields, choice) end
            end)
            control:SetPoint("TOP", 0, -86 - (index - 1) * 30)
        end
    end
    feedbackPicker.fields = fields
    feedbackPicker:SetScale(math.min(1, (UIParent:GetWidth() - 24) / 340, (UIParent:GetHeight() - 24) / 254))
    feedbackPicker:Show()
end

function Guidance.createPlayTime(onChoose)
    local width, height = 376, 228
    local frame = CreateFrame("Frame", "WhatNowPlayTime", UIParent)
    frame:SetSize(width, height)
    frame:SetPoint("CENTER", UIParent, "CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    Theme.panel(frame)
    frame:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "WhatNowPlayTime") end

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    Theme.compass(frame, 30):SetPoint("TOP", 0, -12)
    title:SetPoint("TOP", 0, -47)
    title:SetTextColor(unpack(Theme.cream))
    title:SetText(app.Locale.text("How long will you play?"))
    Theme.divider(frame, 69)
    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 24, -140)
    label:SetTextColor(unpack(Theme.muted))
    label:SetText(app.Locale.text("Minutes"))
    local note = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    note:SetJustifyH("CENTER")
    note:SetTextColor(unpack(Theme.gold))

    local edit = CreateFrame("EditBox", "WhatNowPlayTimeMinutes", frame, "InputBoxTemplate")
    edit:SetSize(106, 22)
    edit:SetPoint("TOPLEFT", 113, -134)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(3)
    local function choose(value)
        if onChoose(value) then frame:Hide() end
    end
    local function startCustom()
        local input = edit:GetText()
        local minutes = input and input:match("^%d+$") and tonumber(input)
        if not minutes or minutes < 1 or minutes > 600 then
            note:SetText(app.Locale.text("Enter 1 to 600 minutes."))
            return
        end
        choose(tostring(minutes))
    end
    local durationControls = { label, edit }
    for index, minutes in ipairs({ 15, 30, 60 }) do
        local preset = button(frame, minutes .. " min", 104, function() choose(tostring(minutes)) end, true)
        preset:SetHeight(36)
        preset:SetPoint("TOPLEFT", 22 + (index - 1) * 114, -87)
        durationControls[#durationControls + 1] = preset
    end
    local start = button(frame, "Start", 104, startCustom)
    start:SetPoint("TOPLEFT", 250, -133)
    durationControls[#durationControls + 1] = start
    local keep = button(frame, "Keep window", 160, function() frame:Hide() end)
    keep:SetPoint("BOTTOMLEFT", 22, 17)
    local auto = button(frame, "No time limit", 160, function() choose("auto") end)
    auto:SetHeight(31)
    local resume = button(frame, "Continue", 160, function() choose("resume") end, true)
    resume:SetSize(160, 31)
    resume:SetPoint("TOPLEFT", 22, -110)
    local new = button(frame, "New session", 160, function() choose("new") end)
    new:SetSize(160, 31)
    new:SetPoint("TOPRIGHT", -22, -110)
    edit:SetScript("OnEnterPressed", startCustom)
    edit:SetScript("OnEscapePressed", function() frame:Hide() end)
    frame:SetScript("OnHide", function() edit:ClearFocus() end)

    local canKeep
    local function expire()
        if not canKeep then return end
        canKeep = false
        title:SetText(app.Locale.text("Add play time"))
        start:SetText(app.Locale.text("Add time"))
        keep:SetText(app.Locale.text("Close"))
        note:SetText(app.Locale.text("Your previous window ended."))
    end
    return {
        expire = expire,
        show = function(hasWindow, remaining, resumeSeconds)
            if frame:IsShown() then return end
            canKeep = hasWindow and not resumeSeconds
            frame:SetHeight(resumeSeconds and 200 or height)
            note:SetPoint("TOP", 0, resumeSeconds and -87 or -166)
            auto:SetText(app.Locale.language == "ptBR" and app.Locale.text("No time limit") or "Skip timer")
            auto:ClearAllPoints()
            if canKeep then
                keep:SetText(app.Locale.text("Keep window"))
                keep:Show()
                auto:SetWidth(160)
                auto:SetPoint("BOTTOMRIGHT", -22, 17)
            else
                keep:Hide()
                auto:SetWidth(width - 44)
                auto:SetPoint("BOTTOM", 0, 17)
            end
            edit:SetText("")
            start:SetText(app.Locale.text("Start"))
            for _, control in ipairs(durationControls) do
                if resumeSeconds then control:Hide() else control:Show() end
            end
            if resumeSeconds then
                title:SetText(app.Locale.text("Continue previous session?"))
                note:SetText(app.Locale.text("Time left: " .. math.floor(resumeSeconds / 60)
                    .. " min " .. resumeSeconds % 60 .. " sec."))
                resume:Show()
                new:Show()
            else
                title:SetText(app.Locale.text("How long will you play?"))
                resume:Hide()
                new:Hide()
            end
            if not resumeSeconds and remaining == 0 then
                expire()
            elseif not resumeSeconds and remaining and remaining > 0 then
                note:SetText(app.Locale.text("Current window: " .. math.ceil(remaining / 60) .. " min left."))
            elseif not resumeSeconds then
                note:SetText("")
            end
            frame:SetScale(math.min(1, (UIParent:GetWidth() - 24) / width, (UIParent:GetHeight() - 24) / height))
            frame:Show()
        end,
        hide = function() frame:Hide() end,
        visible = function() return frame:IsShown() end,
    }
end

function Guidance.createWelcome(onStart)
    local frame = CreateFrame("Frame", "WhatNowWelcome", UIParent)
    frame:SetSize(440, 332)
    frame:SetPoint("CENTER", UIParent, "CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    Theme.panel(frame)
    frame:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "WhatNowWelcome") end

    local intro = CreateFrame("Frame", nil, frame)
    local setup = CreateFrame("Frame", nil, frame)
    intro:SetAllPoints(frame)
    setup:SetAllPoints(frame)
    local function text(parent, value, y, font)
        local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
        label:SetPoint("TOPLEFT", 21, -y)
        label:SetPoint("TOPRIGHT", -21, -y)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(true)
        label:SetText(app.Locale.text(value))
        return label
    end
    Theme.compass(intro, 38):SetPoint("TOP", 0, -15)
    Theme.divider(intro, 81)
    local greeting = text(intro, "Congratulations on level " .. app.Pack.levelCap .. "!", 58, "GameFontNormalLarge")
    greeting:SetJustifyH("CENTER")
    greeting:SetTextColor(unpack(Theme.cream))
    text(intro, "Let's get started. WhatNow shows one next action and an arrow when there is a verified direction.", 101)
    text(intro, "WhatNow chooses your next step. Click the cue to see why.", 151)
    text(setup, "Your preferences", 24, "GameFontNormalLarge")
    text(setup, "These choices apply to this character. Change them or set today's play time in Settings.", 55)

    local draft, groups = {}, {}
    local suspended = false
    local function updateChoices()
        for _, group in ipairs(groups) do
            local selected
            for _, choice in ipairs(group.choices) do
                if choice.value == draft[group.key] then
                    selected = choice.label
                    choice.button:Disable()
                else
                    choice.button:Enable()
                end
            end
            group.heading:SetText(app.Locale.text(selected and (group.title .. "   " .. selected) or group.title))
        end
    end
    local function choices(title, key, options, default, y)
        local group = { title = title, key = key, heading = text(setup, title, y, "GameFontNormal"), choices = {} }
        for index, option in ipairs(options) do
            local value = option[2] ~= default and option[2] or nil
            local control = button(setup, option[1], 126, function()
                draft[key] = value
                updateChoices()
            end)
            control:SetPoint("TOPLEFT", 21 + ((index - 1) % 3) * 136, -y - 21 - math.floor((index - 1) / 3) * 28)
            group.choices[index] = { button = control, value = value, label = option[1] }
        end
        groups[#groups + 1] = group
        return group
    end
    choices("Content", "content", app.Settings.contentChoices, "both", 98)
    local goals = { unpack(app.Settings.goalChoices) }
    goals[#goals + 1] = { "Current raid", "raids" }
    local raidButton = choices("Focus", "goal", goals, "auto", 154).choices[#goals].button

    local function page(preferences)
        frame:SetHeight(preferences and 332 or 238)
        if preferences then
            intro:Hide()
            setup:Show()
        else
            setup:Hide()
            intro:Show()
        end
    end
    button(intro, "Start WhatNow", 126, function() onStart(draft) end, true):SetPoint("BOTTOMRIGHT", -21, 17)
    button(intro, "Preferences", 108, function() page(true) end):SetPoint("BOTTOMRIGHT", -154, 17)
    button(setup, "Start WhatNow", 126, function() onStart(draft) end, true):SetPoint("BOTTOMRIGHT", -21, 17)
    button(setup, "Back", 75, function() page(false) end):SetPoint("BOTTOMRIGHT", -154, 17)
    button(frame, "Later", 75, function() frame:Hide() end):SetPoint("BOTTOMLEFT", 21, 17)

    return {
        show = function(prefs)
            if not suspended then
                draft = { goal = prefs.goal, content = prefs.content }
                if prefs.goal == "raids" then raidButton:Show() else raidButton:Hide() end
                updateChoices()
                page(false)
            end
            suspended = false
            frame:SetScale(math.min(1, (UIParent:GetWidth() - 24) / 440, (UIParent:GetHeight() - 24) / 332))
            frame:Show()
        end,
        suspend = function()
            if not frame:IsShown() then return false end
            suspended = true
            frame:Hide()
            return true
        end,
        hide = function() frame:Hide() end,
        visible = function() return frame:IsShown() end,
    }
end

-- Describe the current leg only. A later queue entry can change before arrival.
local function arrowLines(step)
    local target = app.Locale.text(step.destination)
    local action = step.approachAction or step.label
    if step.label == "Check flight" or step.label == "Learn flight path" or step.label == "Reach flight master" then
        if step.approachPoint and step.approachPoint.npc then target = "Talk to " .. target end
        if step.flightLanding and step.label ~= "Learn flight path" then
            -- The landing is the intended connection. Only the open map can confirm the offer.
            return target, "Flight to " .. app.Locale.text(step.flightLanding)
        end
        action = step.label
    elseif step.crossingTarget and step.crossingMode then
        return target, step.crossingMode .. " to " .. app.Locale.text(step.crossingTarget)
    elseif step.label == "Claim gear upgrade" or step.label == "Collect quest gold"
        or action == "At meeting point" or action == "At the docks" then
        action = step.label
    elseif step.quest and step.title and step.title ~= step.destination
        and (action == "Do quest objectives" or action == "Continue quest" or action == "Finish objective") then
        return target, step.title
    end
    local line = app.Locale.cue(action)
    if line == target or action == "Go to destination" then line = "" end
    return target, line
end

local function arrowCaption(arrow, pointer)
    if pointer.SetVertexColor then pointer:SetVertexColor(1, .38, .41) end
    local function line(name)
        local text = arrow:CreateFontString(name, "OVERLAY", "GameFontHighlight")
        text:SetJustifyH("CENTER")
        text:SetWordWrap(true)
        if text.SetShadowOffset and text.SetShadowColor then
            text:SetShadowOffset(1, -1)
            text:SetShadowColor(0, 0, 0, 1)
        end
        return text
    end
    local target = line("WhatNowArrowTarget")
    local action = line("WhatNowArrowAction")
    local distance = line("WhatNowArrowDistance")
    target:SetPoint("TOP", arrow, "BOTTOM", 0, 2)
    local lastTarget, lastAction, lastWidth, lastDistance
    return function(step, yards, sample)
        local title, nextAction = "", ""
        if step then title, nextAction = arrowLines(step) end
        local width = math.min(300, math.max(64, UIParent:GetWidth() - 16))
        if title ~= lastTarget or nextAction ~= lastAction or width ~= lastWidth then
            target:SetWidth(width)
            action:SetWidth(width)
            target:SetText(title)
            action:SetText(nextAction)
            local offset = math.ceil(target:GetStringHeight())
            action:SetPoint("TOP", arrow, "BOTTOM", 0, 1 - offset)
            if nextAction ~= "" then offset = offset + math.ceil(action:GetStringHeight()) + 1 end
            distance:SetPoint("TOP", arrow, "BOTTOM", 0, -offset - 1)
            local margin = (width - 64) / 2
            arrow:SetClampRectInsets(-margin, margin, 0, -offset - 22)
            lastTarget, lastAction, lastWidth = title, nextAction, width
        end
        local value = ""
        if step and app.Evidence.finite(yards) then
            value = app.Locale.text(string.format("%.0f yd", yards))
            local seconds = app.Planner.runSeconds(yards, sample)
            if seconds then
                value = value .. string.format("  |cffffcf45~%d:%02d|r", math.floor(seconds / 60), seconds % 60)
            end
        end
        if lastDistance ~= value then distance:SetText(value) lastDistance = value end
    end
end

-- Compare in UIParent units only for an explicit report. Never persist or
-- print coordinates. Frame bounds cannot prove occlusion or clickability.
local function frameBounds(frame)
    local read, finite = app.Forever.read, app.Evidence.finite
    local visible = read(frame.IsVisible, frame)
    if visible == false then return "hidden" end
    if visible ~= true then return "unknown" end
    local x, y, width, height = read(frame.GetRect, frame)
    local scale = read(frame.GetEffectiveScale, frame)
    local parentScale = read(UIParent.GetEffectiveScale, UIParent)
    if not finite(x) or not finite(y) or not finite(width) or width <= 0 or not finite(height) or height <= 0
        or not finite(scale) or scale <= 0 or not finite(parentScale) or parentScale <= 0 then return "unknown" end
    local ratio = scale / parentScale
    if x < 0 or y < 0 or (x + width) * ratio > UIParent:GetWidth()
        or (y + height) * ratio > UIParent:GetHeight() then return "clipped" end
    return "inside"
end

function Guidance.create(dispatch, prefs)
    local view = {}
    local timeline, preferences, rewards, journal

    local hud = CreateFrame("Button", "WhatNowGuidance", UIParent)
    hud:SetSize(232, 59)
    local x = app.Evidence.finite(prefs.x) and prefs.x or 0
    local y = app.Evidence.finite(prefs.y) and prefs.y or -165
    hud:SetPoint("CENTER", UIParent, "CENTER", x, y)
    hud:SetClampedToScreen(true)
    hud:SetMovable(true)
    hud:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    hud:RegisterForDrag("LeftButton")
    local function startDrag()
        if IsShiftKeyDown() then hud:StartMoving() end
    end
    local function stopDrag()
        hud:StopMovingOrSizing()
        local x, y = hud:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if x and y and cx and cy then
            local parentUnits = UIParent:GetEffectiveScale() / hud:GetEffectiveScale()
            dispatch("position", x - cx * parentUnits, y - cy * parentUnits)
        end
    end
    hud:SetScript("OnDragStart", startDrag)
    hud:SetScript("OnDragStop", stopDrag)
    Theme.cue(hud)
    local card, data = createCard(hud)
    local partyAction
    local join = button(hud, "Join LFG", 90, function() dispatch(partyAction and "weeklyParty" or "weeklyLFG") end, true)
    local joinGap = 2
    join:SetPoint("TOPRIGHT", hud, "BOTTOMRIGHT", 0, -joinGap)
    join:Hide()
    local compass = Theme.compass(hud, 24)
    compass:SetPoint("LEFT", 10, 0)

    local objective = Icon.create(hud, "WhatNowObjectiveIcon", 36)
    objective:SetPoint("LEFT", 10, 0)
    objective:RegisterForDrag("LeftButton")
    objective:SetScript("OnDragStart", startDrag)
    objective:SetScript("OnDragStop", stopDrag)
    objective:SetScript("OnClick", function(self)
        Icon.dismiss(self)
        local track = self.target and self.target.attunement
        if track then dispatch("attune", track) else dispatch("details") end
    end)
    objective:Hide()

    local destination = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    destination:SetTextColor(unpack(Theme.gold))
    destination:SetJustifyH("LEFT")
    destination:SetWordWrap(true)
    local arrow = CreateFrame("Frame", "WhatNowDirectionArrow", UIParent)
    arrow:SetSize(64, 64)
    arrow:SetClampedToScreen(true)
    arrow:SetClampRectInsets(0, 0, 0, -16)
    arrow:SetMovable(true)
    arrow:EnableMouse(true)
    arrow:RegisterForDrag("LeftButton")
    arrow:Hide()
    local pointer = arrow:CreateTexture(nil, "ARTWORK")
    pointer:SetAllPoints()
    local pointerLoaded = pointer:SetTexture("Interface\\AddOns\\WhatNow\\Media\\Waypoint.tga")
    -- A local action has no world heading. Point at its text, inside
    -- the cue, with no compass rotation, yardage or map waypoint.
    local actionArrow = CreateFrame("Frame", "WhatNowActionArrow", hud)
    actionArrow:SetSize(22, 22)
    actionArrow:EnableMouse(false)
    local actionTip = actionArrow:CreateTexture(nil, "ARTWORK")
    actionTip:SetAllPoints()
    actionTip:SetTexture("Interface\\AddOns\\WhatNow\\Media\\Waypoint.tga")
    actionTip:SetRotation(-math.pi / 2)
    actionArrow:Hide()
    local caption = arrowCaption(arrow, pointer)
    local updatePins = app.MapPins.create()
    local npcMarker = app.NpcMarker.create(actionArrow)
    view.nameplateChanged = npcMarker.changed
    local arrowPlaced, draggingArrow, placedX, placedY
    local function placeArrow(x, y)
        if not (app.Evidence.finite(x) and app.Evidence.finite(y)) then x, y = nil, nil end
        if draggingArrow or (arrowPlaced and placedX == x and placedY == y) then return end
        arrow:ClearAllPoints()
        if x then
            arrow:SetPoint("CENTER", UIParent, "CENTER", x, y)
        else
            arrow:SetPoint("TOP", UIParent, "TOP", 0, -126)
        end
        arrowPlaced, placedX, placedY = true, x, y
    end
    arrow:SetScript("OnDragStart", function(self)
        draggingArrow = true
        self:StartMoving()
    end)
    local function stopArrow(self)
        if not draggingArrow then return end
        self:StopMovingOrSizing()
        draggingArrow, arrowPlaced = false, false
        return true
    end
    arrow:SetScript("OnDragStop", function(self)
        if not stopArrow(self) then return end
        local x, y = app.Forever.read(self.GetCenter, self)
        local cx, cy = app.Forever.read(UIParent.GetCenter, UIParent)
        if app.Evidence.finite(x) and app.Evidence.finite(y) and app.Evidence.finite(cx) and app.Evidence.finite(cy) then
            dispatch("arrow", x - cx, y - cy)
        else
            placeArrow(placedX, placedY)
        end
    end)
    arrow:SetScript("OnHide", stopArrow)
    placeArrow(prefs.arrowX, prefs.arrowY)
    local label = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    label:SetJustifyH("LEFT")
    label:SetWordWrap(true)
    label:SetTextColor(unpack(Theme.cream))

    local directedStep, drawnAngle, displayedDestination, displayedLanguage
    local preferredScale, minimumCueHeight, textInset = 1, 38, 42
    local function sizeCue(width, height)
        -- The weekly shortcut and its pointer sit outside the parent frame.
        local _, buttonHeight = join:GetSize()
        local below = join:IsShown() and buttonHeight + joinGap or 0
        hud:SetHeight(height)
        hud:SetClampRectInsets(0, 0, 0, -below)
        hud:SetScale(math.min(preferredScale, math.max(1, UIParent:GetWidth() - 16) / width,
            math.max(1, UIParent:GetHeight() - 16) / (height + below)))
    end
    function view.reflowCue()
        local width = hud:GetSize()
        local hasDestination = displayedDestination and displayedDestination ~= ""
        if data then
            local left = data.link and 24 or 10
            local top = data.link and 17 + math.ceil(math.max(label:GetStringHeight(), card.link:GetStringHeight()))
                or math.max(18, 5 + math.ceil(label:GetStringHeight()))
            local extra = data.bossFirst and data.zone or data.mob
            if not data.bossFirst and data.zone and (extra or data.link)
                and not (displayedDestination or ""):find(data.zone, 1, true) then
                extra = (extra and (extra .. "  ") or "") .. "|cffffcc52" .. data.zone .. "|r"
            end
            card.extra:SetWidth(width - left - 8)
            card.extra:SetText(extra or "")
            card.extra:SetTextColor(1, data.bossFirst and .80 or .47, data.bossFirst and .32 or .20)
            destination:SetTextColor(1, data.bossFirst and .47 or .80, data.bossFirst and .20 or .32)
            if extra and not data.bossFirst then
                card.extra:SetPoint("TOPLEFT", left, -top)
                top = top + math.ceil(card.extra:GetStringHeight()) + 1
            end
            destination:SetPoint("TOPLEFT", left, -top)
            destination:SetPoint("TOPRIGHT", -8, -top)
            if hasDestination then top = top + math.ceil(destination:GetStringHeight()) + 1 end
            if data.bossFirst then
                card.extra:SetPoint("TOPLEFT", left, -top)
                top = top + math.ceil(card.extra:GetStringHeight()) + 1
            end
            local rows = math.ceil(math.max(14, card.item:GetStringHeight(), card.count:GetStringHeight()))
            local center = math.floor(top + 3 + rows / 2)
            card.box:SetPoint("TOPLEFT", 8, 5-center)
            card.inset:SetPoint("TOPLEFT", 9, 4-center)
            objective:SetPoint("LEFT", hud, "TOPLEFT", data.count and 23 or 9, -center)
            card.item:SetPoint("LEFT", hud, "TOPLEFT", data.count and 42 or 28, -center)
            card.count:SetPoint("RIGHT", hud, "TOPRIGHT", -9, -center)
            sizeCue(width, top + rows + 8)
            return
        end
        local rows = label:GetStringHeight()
        if hasDestination then rows = rows + destination:GetStringHeight() + 4 end
        local height = math.max(minimumCueHeight, math.ceil(rows + 16))
        local pad = math.floor((height - rows) / 2)
        destination:SetPoint("TOPLEFT", textInset, -pad)
        destination:SetPoint("TOPRIGHT", -26, -pad)
        label:SetPoint("BOTTOMLEFT", textInset, pad)
        label:SetPoint("BOTTOMRIGHT", -26, pad)
        sizeCue(width, height)
    end

    local function showDestination(step, playerRelative)
        local text = destinationText(step, playerRelative) or ""
        if text ~= displayedDestination or displayedLanguage ~= app.Locale.language then
            destination:SetText(app.Locale.text(text))
            displayedDestination, displayedLanguage = text, app.Locale.language
            view.reflowCue()
        end
    end
    local function orientArrow()
        local facing = app.Forever.read(GetPlayerFacing)
        local relative = app.Evidence.finite(facing) and facing >= 0 and facing <= 2 * math.pi
        -- Bearings increase clockwise. Player facing and texture rotation increase counterclockwise.
        local angle = directedStep.bearing + (relative and facing or 0)
        if angle ~= drawnAngle then
            pointer:SetRotation(-angle)
            drawnAngle = angle
        end
        showDestination(directedStep, relative)
    end
    local facingElapsed = 0
    arrow:SetScript("OnUpdate", function(_, elapsed)
        facingElapsed = facingElapsed + elapsed
        if facingElapsed < 0.125 then return end
        facingElapsed = 0
        if directedStep then orientArrow() end
    end)

    local details = CreateFrame("Frame", "WhatNowDetails", UIParent)
    details:SetSize(394, 365)
    details:SetFrameStrata("DIALOG")
    details:SetClampedToScreen(true)
    details:SetMovable(true)
    details:EnableMouse(true)
    Theme.panel(details)
    details:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "WhatNowDetails") end
    local detailKey, moreInfo
    local heading = details:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 17, -16)
    heading:SetPoint("TOPRIGHT", -50, -16)
    heading:SetJustifyH("LEFT")
    heading:SetTextColor(unpack(Theme.cream))
    heading:SetMaxLines(2)
    local divider = Theme.divider(details, 39)
    local drag = CreateFrame("Button", "WhatNowDetailsTitleDrag", details)
    drag:SetPoint("TOPLEFT", 8, -6)
    drag:SetHeight(34)
    drag:RegisterForDrag("LeftButton")
    local draggingDetails, detailX, detailY
    local function placeDetails(settings)
        if draggingDetails then return end
        local x, y = settings.detailsX, settings.detailsY
        if not (app.Evidence.finite(x) and app.Evidence.finite(y)) then x, y = 0, 75 end
        local width, height = details:GetSize()
        local maxX = math.max(0, (UIParent:GetWidth() - width) / 2)
        local maxY = math.max(0, (UIParent:GetHeight() - height) / 2)
        x, y = math.max(-maxX, math.min(x, maxX)), math.max(-maxY, math.min(y, maxY))
        if x == detailX and y == detailY then return end
        detailX, detailY = x, y
        details:ClearAllPoints()
        details:SetPoint("CENTER", UIParent, "CENTER", x, y)
    end
    local function stopDetailsDrag()
        if not draggingDetails then return end
        details:StopMovingOrSizing()
        draggingDetails, detailX, detailY = nil, nil, nil
        return true
    end
    drag:SetScript("OnDragStart", function()
        if app.Forever.read(IsShiftKeyDown) ~= true then return end
        draggingDetails = true
        details:StartMoving()
    end)
    drag:SetScript("OnDragStop", function()
        if not stopDetailsDrag() then return end
        local x, y = details:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if x and y and cx and cy then dispatch("detailsposition", x - cx, y - cy) end
    end)
    placeDetails(prefs)
    local close = button(details, "Close", 60, function() details:Hide() end)
    close:SetPoint("TOPRIGHT", -16, -12)
    local rewardsButton = button(details, "Rewards", 72, function()
        dispatch(view.mode == "rewards" and "details" or "rewards")
    end)
    rewardsButton:SetPoint("RIGHT", close, "LEFT", -6, 0)
    rewardsButton:Hide()
    local bodyScroll = CreateFrame("ScrollFrame", "WhatNowDetailsText", details, "UIPanelScrollFrameTemplate")
    bodyScroll:SetPoint("TOPLEFT", 17, -49)
    bodyScroll:SetPoint("BOTTOMRIGHT", -34, 82)
    local bodyContent = CreateFrame("Frame", nil, bodyScroll)
    local learningOffset
    local learningButton = button(details, "Learn recipes", 94, function()
        if learningOffset then bodyScroll:SetVerticalScroll(learningOffset) end
    end)
    learningButton:SetPoint("RIGHT", close, "LEFT", -6, 0)
    learningButton:Hide()
    bodyScroll:SetScrollChild(bodyContent)
    local pvpCard = PvPObjective.create(bodyContent)
    local journeyCard = PvPObjective.createJourney(bodyContent)
    local craftCard = RecipeCard.create(bodyContent, button, dispatch)
    local learningCard = RecipeCard.createLearning(bodyContent, button, dispatch)
    local body = Theme.readable(bodyContent:CreateFontString("WhatNowDetailsSummary", "OVERLAY", "GameFontHighlight"))
    body:SetPoint("TOPLEFT")
    body:SetPoint("TOPRIGHT")
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetTextColor(0.94, 0.92, 0.86)
    body:SetWordWrap(true)
    local extra = Theme.readable(bodyContent:CreateFontString("WhatNowDetailsExtra", "OVERLAY", "GameFontHighlight"))
    extra:SetJustifyH("LEFT")
    extra:SetTextColor(unpack(Theme.muted))
    extra:SetWordWrap(true)
    extra:Hide()
    details:SetScript("OnHide", function()
        stopDetailsDrag()
        if preferences then preferences.hide() end
        if rewards then rewards.hide() end
        PvPObjective.render(pvpCard)
        PvPObjective.renderJourney(journeyCard)
        RecipeCard.render(craftCard)
        RecipeCard.renderLearning(learningCard)
        detailKey, moreInfo = nil, false
        view.mode = nil
    end)
    local legacyRows = {}
    local function renderLegacy(snapshot, step)
        local earned, available = snapshot.legacyEarned, snapshot.legacySpendable
        local text = "Earned on your account  " .. (earned or "Unknown")
            .. "\nAvailable to spend  " .. (available or "Unknown")
        local offer = snapshot.legacyPerk
        if offer then
            local costUnit = offer.cost == 1 and " Legacy Point." or " Legacy Points."
            text = text .. "\n\nSuggested perk  " .. offer.perk.name .. " (Rank " .. offer.rank .. ")"
                .. "\n" .. offer.perk.benefit .. " This rank costs " .. offer.cost .. costUnit
            if offer.purpose then text = text .. "\n" .. offer.purpose end
        elseif snapshot.legacyPerkNote then
            text = text .. "\n\n" .. snapshot.legacyPerkNote
        end
        if step.legacyPoint then
            text = text .. "\n\nRecommended  " .. step.legacyPoint.title .. "\n" .. step.reason
        else
            if snapshot.legacyPvPMilestone then
                local milestone = snapshot.legacyPvPMilestone
                text = text .. "\n\nPvP opportunity  " .. milestone.title .. "\n" .. milestone.reason
            end
            if snapshot.legacyMilestone then
                local milestone = snapshot.legacyMilestone
                local title = milestone.training and "Training prerequisite" or "Reachable skill milestone"
                local cap = milestone.training and ("  ·  Current cap " .. milestone.cap) or ""
                text = text .. "\n\n" .. title .. "  " .. milestone.name .. " " .. milestone.rank .. "/" .. milestone.challenge.required .. cap
            end
        end
        local challenges = snapshot.legacy
        if not challenges then
            text = text .. "\n\nChallenge progress is unavailable."
        elseif #challenges.rows > 0 then
            text = text .. "\n\nUnfinished challenges"
        elseif not challenges.partial then
            text = text .. "\n\nThe game reports no unfinished Legacy Challenges."
        end
        if challenges and challenges.partial then text = text .. "\nSome Legacy Challenges could not be read." end
        body:SetText(app.Locale.text(text))
        local height = math.max(1, body:GetStringHeight())
        for index, challenge in ipairs(challenges and challenges.rows or {}) do
            local row = legacyRows[index]
            if not row then
                row = bodyContent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row:SetJustifyH("LEFT")
                row:SetWordWrap(true)
                legacyRows[index] = row
            end
            row:SetPoint("TOPLEFT", 0, -height - 7)
            row:SetPoint("TOPRIGHT", 0, -height - 7)
            local label = challenge.title .. (challenge.progress and ("  " .. challenge.progress) or "")
            if challenge.dungeons then
                local open, check = {}, {}
                for _, dungeon in ipairs(challenge.dungeons) do
                    if dungeon.status == "open" then open[#open + 1] = dungeon.place.name
                    elseif dungeon.status ~= "done" then check[#check + 1] = dungeon.place.name end
                end
                if #open > 0 then label = label .. "\nRemaining  " .. table.concat(open, ", ") end
                if #check > 0 then label = label .. "\nCheck credit  " .. table.concat(check, ", ") end
            end
            row:SetText(app.Locale.text(label))
            row:Show()
            height = height + math.max(1, row:GetStringHeight()) + 7
        end
        bodyContent:SetHeight(height)
    end

    local actions = {
        { "Settings", "settings", 75 }, { "Later", "later", 57 },
        { "Pin", "pin", 60 }, { "Pause", "pause", 68 },
        { "Mark done", "done", 88 }, { "Undo done", "undo", 88 },
        { "Attunements", "attune", 108 }, { "Journal", "journal", 63 },
    }
    local controls = {}
    for index, spec in ipairs(actions) do
        local command = spec[2]
        local label = command == "settings" and settingsButtonText(spec[1]) or spec[1]
        local control = button(details, label, spec[3], function() dispatch(command) end)
        controls[command] = control
        local row = index <= 4 and 1 or 2
        if index == 1 or index == 5 then
            control:SetPoint("BOTTOMLEFT", 16, row == 1 and 13 or 45)
        else
            control:SetPoint("LEFT", controls[actions[index - 1][2]], "RIGHT", 6, 0)
        end
    end
    local follow = button(details, "Follow WhatNow", 123, function() dispatch("owner", "whatnow") end)
    follow:SetPoint("LEFT", controls.settings, "RIGHT", 6, 0)
    follow:Hide()
    local more = button(details, "More", 53, function() dispatch("detailmore") end)
    more:SetPoint("BOTTOMRIGHT", -16, 13)
    more:Hide()
    local choosePlayTime
    hud:SetScript("OnClick", function(_, button)
        if choosePlayTime and button == "LeftButton" then
            dispatch("session", "")
        else
            dispatch("details")
        end
    end)

    local function setEnabled(control, enabled)
        if enabled then control:Enable() else control:Disable() end
    end

    local actionStep
    function view.weeklyLayout()
        if not join:IsShown() then return "" end
        local pointer = "none"
        if arrow:IsShown() then
            pointer = "mapped " .. frameBounds(arrow)
        elseif actionArrow:IsShown() then
            local shortcut = actionStep and (actionStep.weeklyJoin or actionStep.weeklyPartyButton)
            pointer = (shortcut and "button " or "action ") .. frameBounds(actionArrow)
        end
        return " | weekly button=" .. frameBounds(join) .. " | cue arrow=" .. pointer
    end
    local showAction, stopAction = app.MapPins.flightPointer(hud, actionArrow, actionTip, label, showDestination)
    function view.clearFlight()
        if actionStep and (actionStep.label == "Take flight" or actionStep.weeklyFlight) then stopAction() end
    end
    function view.updateDirection(step, position, state, snapshot, movement)
        if data and data.walk and data.walk.step == step and data.seconds ~= data.walk.seconds then
            data.seconds = data.walk.seconds
            card.count:SetText(rewardValue(data.gain, data.seconds))
            view.reflowCue()
        end
        local localStep = step and step == actionStep and not app.Evidence.finite(step.bearing) and step
        showAction(localStep, state, snapshot)
        if localStep and (localStep.weeklyJoin or localStep.weeklyPartyButton) then
            actionArrow:ClearAllPoints()
            actionArrow:SetPoint("RIGHT", join, "LEFT", -2, 0)
        end
        local distance = step and app.Evidence.finite(step.bearing)
            and (step.routeYards or app.Routes.distance(position, step.approachPoint))
        if pointerLoaded and step and step.destination and app.Evidence.finite(step.bearing) then
            directedStep = step
            orientArrow()
            arrow:Show()
        else
            arrow:Hide()
            directedStep = nil
            showDestination(step)
        end
        caption(directedStep, distance, movement or snapshot)
        updatePins(step, distance)
        local approach = step and step.label ~= "Take flight" and not step.interacting and step.approachPoint
        npcMarker.update(approach, position, localStep)
    end

    -- Only display fields survive an interruption. Never feed a previous step,
    -- item query, bearing or action handler back to the planner or the map.
    local lastTask, boarded
    function view.boardFlight()
        -- Booking may cause a grounded refresh before UnitOnTaxi becomes true.
        boarded = lastTask
    end

    function view.forgetQuest(id)
        if lastTask and lastTask.quest == id then lastTask = nil end
        if boarded and boarded.quest == id then boarded = nil end
    end

    -- The same display snapshot may be referenced by both a booking and
    -- the current task. Drop the comparison without reading any items.
    local function clearGain(task, bagsOnly)
        if not (task and task.card and task.card.estimate) or (bagsOnly and not task.carried) then return end
        task.card.estimate = nil
        task.label = task.carried and "Review gear" or task.objectiveLabel or task.label
    end

    function view.forgetGearGain(bagsOnly)
        clearGain(lastTask, bagsOnly)
        clearGain(boarded, bagsOnly)
    end

    local function rememberedTask(plan, state, snapshot, model, cardData)
        local step = plan.current or plan.status
        if not (state and snapshot and snapshot.worldReads == "enabled" and step
            and (plan.current or step.dailyReal or step.weeklySource or step.weeklyJoin or step.weeklyPartyButton)) then return end
        local task = {
            label = model.label, destination = step.destination or step.title, title = step.title,
            key = step.key, quest = step.quest, icon = model.icon ~= nil,
            goal = state.prefs.goal, content = state.prefs.content, owner = state.prefs.owner,
        }
        if plan.current and step.key == plan.objectiveKey and plan.objectiveLabel then
            local farm = step.farmTravel and app.Economy.byItem[step.item]
            task.travelLeg = plan.travelLeg
            task.objectiveLabel = farm and ("Find " .. farm.term) or plan.objectiveLabel
            task.objectiveDestination = plan.objectiveDestination or step.title
        end
        if cardData then
            if cardData.gain and step.bagLocation then
                -- The card already names the item. Do not repeat its title
                -- or point at an unverified slot while reads are suspended.
                task.carried, task.destination, task.objectiveDestination = true, nil, nil
            end
            task.card = {
                -- Keep the confirmed stat alone, never a run time or farm estimate.
                estimate = cardData.gain,
                action = cardData.action, link = cardData.link, tab = cardData.tab, title = cardData.title,
                count = not step.dailyReal and cardData.count or nil, checked = cardData.checked, zone = cardData.zone,
                mob = cardData.mob, bossFirst = cardData.bossFirst,
            }
        end
        return task
    end

    function view.taskModel(plan, state, snapshot)
        local model = Guidance.model(plan)
        local status = not plan.current and plan.status
        local waiting = status and status.label == "Waiting" and snapshot and snapshot.awaitingTravelState
        local interruption = waiting and lastTask and lastTask.interruption or (status and status.label)
        local riding = interruption == "In transit"
        local held
        local trip = state and state.flight and state.flight.pending
        if not trip or trip.arrived or app.State.isPaused(state) or not snapshot or snapshot.worldReads == "dead or ghost"
            or (snapshot.worldReads == "unknown" and not waiting) then
            boarded = nil
        elseif riding and boarded then
            lastTask = boarded
        end
        local matches = lastTask and state and lastTask.goal == state.prefs.goal
            and lastTask.content == state.prefs.content and lastTask.owner == state.prefs.owner
            and not (state.progress and state.progress[lastTask.key])
        if matches and (riding or interruption == "In combat") then
            lastTask.interruption = interruption
            local underlying = (riding or lastTask.travelLeg) and not lastTask.carried
                and not (lastTask.card and lastTask.card.estimate) and lastTask.objectiveLabel
            held = {
                label = underlying or lastTask.label, title = lastTask.title, reason = status.reason,
                destination = underlying and lastTask.objectiveDestination or lastTask.destination,
            }
            model.label, model.icon, data = held.label, lastTask.icon, lastTask.card
        else
            data = objectiveCard(plan, snapshot, model)
            -- Before the first confirmed interruption keep the normal Waiting
            -- status, but preserve the display fields for the next safe decision.
            if not (waiting and matches) then
                lastTask = rememberedTask(plan, state, snapshot, model, data)
            end
        end
        return model, held
    end

    function view.render(plan, state, snapshot)
        local model, held = view.taskModel(plan, state, snapshot)
        choosePlayTime = not plan.current and plan.status and plan.status.choosePlayTime
        hud:Show()
        local size = state and state.prefs.scale
        preferredScale = type(size) == "number" and math.max(0.8, math.min(size, 1.6)) or 1
        local listing = snapshot and snapshot.weeklyListing
        partyAction = snapshot and snapshot.weeklyPartyAction
        if partyAction then
            join:SetWidth(142)
            join:SetText(app.Locale.text(partyAction.mode == "access" and "We have access" or "Party ready"))
            join:Show()
        elseif listing then
            join:SetWidth(listing.search and 112 or 90)
            join:SetText(app.Locale.text(listing.openOnly and "Open LFG" or listing.search and "Browse LFG" or "Join LFG"))
            join:Show()
        else join:Hide() end
        minimumCueHeight = model.icon and 52 or 38
        local current = plan.current or (plan.weeklyMeeting and plan.weeklyMeeting.weeklyFlight and plan.weeklyMeeting)
        local localAction = current and not (current.spelunkerDungeon and current.inDungeon)
            and not current.flightBlocked and not app.Evidence.finite(current.bearing)
            and not (current.label == "No confirmed route" or current.label == "Travel time unknown"
                or current.label == "Fare unknown" or current.label == "Entrance unknown")
        local cue = current or plan.status
        local shortcut = cue and (cue.weeklyJoin or cue.weeklyPartyButton)
        actionStep = shortcut and cue or (localAction and current or nil)
        local arrowInset = localAction and not shortcut and model.icon and 22 or 0
        local cardWidth = data and (data.estimate and 328 or 260)
        hud:SetWidth(cardWidth or model.icon and 276 + arrowInset or 250)
        if model.icon or localAction then compass:Hide() else compass:Show() end
        textInset = model.icon and 56 + arrowInset or 42
        -- Establish both wrapping widths before measuring either line.
        label:ClearAllPoints()
        label:SetText(app.Locale.cue(data and data.action or model.label))
        objective:ClearAllPoints()
        destination:SetFontObject(data and GameFontHighlightSmall or GameFontHighlight)
        card.link:SetText(data and data.link or "")
        if data then
            card.tab:SetText(data.tab)
            local valueWidth = data.payment and 96 or data.estimate and 134 or data.action and 78 or 50
            card.count:SetWidth(valueWidth)
            -- Leave a gap even when the count or value wraps on a narrow card.
            card.item:SetWidth(cardWidth - ((data.count or data.estimate) and 51 + valueWidth + 6 or 37))
            card.item:SetText(data.title)
            card.count:SetText(data.count or data.estimate or "")
            if data.count then card.box:Show() card.inset:Show() else card.box:Hide() card.inset:Hide() end
            if data.checked then card.tick:Show() else card.tick:Hide() end
            card:Show()
            objective:SetSize(14, 14)
            label:SetFontObject(GameFontHighlightSmall)
            if data.link then
                label:SetPoint("TOPLEFT", 24, -16)
                card.link:SetPoint("TOPLEFT", label, "TOPRIGHT", 4, 0)
                card.link:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -8, -16)
            else
                label:SetPoint("TOPLEFT", 62 + arrowInset, -4)
                label:SetPoint("TOPRIGHT", -8, -4)
            end
        else
            card:Hide()
            objective:SetSize(36, 36)
            objective:SetPoint("LEFT", 10, 0)
            destination:SetTextColor(unpack(Theme.gold))
            label:SetFontObject(GameFontNormalLarge)
            label:SetPoint("BOTTOMLEFT", textInset, 0)
            label:SetPoint("BOTTOMRIGHT", -26, 0)
        end
        destination:SetPoint("TOPLEFT", data and 13 or textInset, 0)
        destination:SetPoint("TOPRIGHT", data and -13 or -26, 0)
        if state then placeArrow(state.prefs.arrowX, state.prefs.arrowY) end
        local indoor = cue and cue.indoor
        view.updateDirection(held or cue, indoor and indoor.position or (cue and cue.weeklyCompass) or app.Evidence.value(snapshot, "position"), state, snapshot)
        view.reflowCue()
        if held then
            Icon.dismiss(objective)
            Icon.render(objective, lastTask.art)
            objective.target = nil
        else
            local texture = Icon.render(objective, model.icon)
            if lastTask and model.icon then
                lastTask.art = {texture=texture, quest=model.icon.quest, turnIn=model.icon.turnIn}
            end
        end
        local forecastRecheck
        if timeline and timeline.visible() then
            local tracks, notice = app.Quests.attunements(state, snapshot, plan.current or plan.deferredDungeon)
            forecastRecheck = timeline.render(tracks, notice, plan.current and plan.current.quest)
        end
        if journal and journal.visible() then journal.render(plan, state, snapshot) end
        if not details:IsShown() then return forecastRecheck end
        local step = held or plan.current or plan.status
        if view.mode == "rewards" and not step.questRewards then view.mode = "details" end
        local settings = view.mode == "settings"
        local comparing = view.mode == "rewards"
        local reviewingLegacy = view.mode == "legacy"
        local currentKey = reviewingLegacy and "legacy" or (step.key or step.label)
        if detailKey ~= currentKey then
            detailKey, moreInfo = currentKey, false
            bodyScroll:SetVerticalScroll(0)
        end
        local short = view.mode == "details" and not moreInfo and compactDetails(step, model)
        local compactJourney = not (settings or comparing or reviewingLegacy) and (step.journeyStage or step.pvpPurchase)
        local showRewardsButton = not settings and not reviewingLegacy and step.questRewards ~= nil
        local showLearningButton = view.mode == "details" and step.recipeLearning ~= nil and not showRewardsButton
        local headerInset = showLearningButton and 186 or (showRewardsButton and 164 or 88)
        heading:SetPoint("TOPRIGHT", -headerInset, -16)
        drag:SetPoint("TOPRIGHT", 6 - headerInset, -6)
        if showLearningButton then learningButton:Show() else learningButton:Hide() end
        heading:SetText(app.Locale.text(settings and "Settings" or comparing and "Quest rewards"
            or reviewingLegacy and "Legacy Points" or stepTitle(step)))
        if showRewardsButton then
            rewardsButton:SetText(app.Locale.text(comparing and "Details" or "Rewards"))
            rewardsButton:Show()
        else
            rewardsButton:Hide()
        end
        if not comparing and rewards then rewards.hide() end
        for _, row in ipairs(legacyRows) do row:Hide() end
        if settings or comparing or reviewingLegacy then
            PvPObjective.render(pvpCard)
            PvPObjective.renderJourney(journeyCard)
            RecipeCard.render(craftCard)
            RecipeCard.renderLearning(learningCard)
            extra:Hide()
            more:Hide()
        end
        local controlScale = 1
        if settings or comparing then
            divider:Hide()
            heading:SetMaxLines(1)
        else
            divider:Show()
            heading:SetMaxLines(2)
        end
        if settings then
            local width = math.min(460, UIParent:GetWidth() - 20)
            details:SetSize(width, math.min(480, UIParent:GetHeight() - 20))
            body:SetText("")
            bodyScroll:Hide()
            preferences = preferences or app.Settings.create(details, dispatch, button)
            preferences.render(width - 32, plan, state, snapshot)
        elseif comparing then
            if preferences then preferences.hide() end
            local width = math.min(440, UIParent:GetWidth() - 20)
            details:SetSize(width, math.min(425, UIParent:GetHeight() - 20))
            body:SetText("")
            bodyScroll:Hide()
            rewards = rewards or app.QuestRewards.create(details)
            rewards.render(step, width - 53, state, snapshot)
        else
            if preferences then preferences.hide() end
            local width = math.min(short and 302 or 394, UIParent:GetWidth() - 20)
            local limit = math.min((step.recipeCard or step.recipeLearning) and not reviewingLegacy and 490 or 379,
                UIParent:GetHeight() - 20)
            details:SetWidth(width)
            local top = math.max(56, math.ceil(heading:GetStringHeight()) + 38)
            divider:SetPoint("TOPLEFT", 14, 18 - top)
            divider:SetPoint("TOPRIGHT", -14, 18 - top)
            bodyScroll:SetPoint("TOPLEFT", 17, -top)
            controlScale = math.min(1, (width - 44) / (88 + 88 + 108 + 63))
            bodyScroll:Show()
            local bodyWidth = width - 51
            bodyContent:SetWidth(bodyWidth)
            local offset = 0
            if not reviewingLegacy then
                local cardHeight = PvPObjective.render(pvpCard, step.pvpObjective, bodyWidth, step.phase == "turnIn")
                cardHeight = math.max(cardHeight, RecipeCard.render(craftCard, step.recipeCard))
                if cardHeight > 0 then offset = cardHeight + 12 end
                local journeyHeight = PvPObjective.renderJourney(journeyCard, compactJourney and step or nil, bodyWidth, offset)
                if journeyHeight > 0 then offset = offset + journeyHeight + 12 end
                learningOffset = offset
                local learningHeight = RecipeCard.renderLearning(learningCard, step.recipeLearning, offset)
                if learningHeight > 0 then offset = offset + learningHeight + 12 end
            end
            body:SetPoint("TOPLEFT", 0, -offset)
            body:SetPoint("TOPRIGHT", 0, -offset)
            if reviewingLegacy then
                renderLegacy(snapshot, step)
            else
                local text, notes = short
                if not text then
                    text, notes = detailText(step, plan, state and app.Economy.cachedMarketNote(state, snapshot, step),
                        compactJourney, moreInfo)
                end
                local trip = state and state.flight and state.flight.pending
                if trip and not trip.paid and app.Evidence.value(snapshot, "flying") == false then
                    text = text .. "\n\nCheck the pending flight fare. Use /whatnow fare paid if you paid,"
                        .. " or /whatnow fare release if no charge was made."
                end
                text = app.Locale.text(text)
                local progress = not short and app.Forever.objectiveProgress(step)
                if progress then
                    -- The objective description already follows the game locale.
                    text = progress.done .. "/" .. progress.required .. "  " .. progress.text .. "\n\n" .. text
                end
                body:SetText(text)
                local height = offset + math.max(1, body:GetStringHeight())
                extra:SetText(app.Locale.text(notes and ("|cfff2b85eAdditional details|r\n" .. notes) or ""))
                if notes and moreInfo then
                    extra:SetPoint("TOPLEFT", 0, -height - 16)
                    extra:SetPoint("TOPRIGHT", 0, -height - 16)
                    extra:Show()
                    height = height + extra:GetStringHeight() + 16
                else
                    extra:Hide()
                end
                more:SetText(app.Locale.text(moreInfo and "Less" or "More"))
                if view.mode == "details" then more:Show() else more:Hide() end
                bodyContent:SetHeight(math.ceil(height) + 6)
            end
            local bottom = moreInfo and 82 or 50
            bodyScroll:SetPoint("BOTTOMRIGHT", -34, bottom)
            local _, contentHeight = bodyContent:GetSize()
            local needed = top + contentHeight + bottom
            details:SetHeight(math.min(limit, math.max(short and 132 or 166, needed)))
            if bodyScroll.ScrollBar then
                if needed > limit then bodyScroll.ScrollBar:Show() else bodyScroll.ScrollBar:Hide() end
            end
        end
        placeDetails(state and state.prefs or prefs)
        local canFollow = view.mode == "details" and step.canFollowWhatNow
        local compactAuto = short or (view.mode == "details" and not moreInfo and state and not state.prefs.goal)
        controls.pause:ClearAllPoints()
        if compactAuto and not canFollow then
            controls.pause:SetPoint("BOTTOMLEFT", 16, 13)
        else
            controls.pause:SetPoint("LEFT", controls.pin, "RIGHT", 6, 0)
        end
        for _, spec in ipairs(actions) do
            local action = spec[2]
            local control = controls[action]
            control:SetWidth(spec[3] * controlScale)
            if comparing or ((settings or reviewingLegacy) and action ~= "settings" and action ~= "pause")
                or (view.mode == "details" and not moreInfo and action ~= "settings" and action ~= "pause")
                or (compactAuto and not canFollow and action == "settings")
                or (canFollow and (action == "later" or action == "pin")) then
                control:Hide()
            else
                control:Show()
            end
        end
        follow:SetWidth(123 * controlScale)
        more:SetWidth((moreInfo and 53 or 68) * controlScale)
        if canFollow then follow:Show() else follow:Hide() end
        controls.settings:SetText(settingsButtonText(settings and "Details" or "Settings"))
        controls.pause:SetText(app.Locale.text(app.State.isPaused(state) and "Resume" or "Pause"))
        local pinned = plan.current and (step.gearPlanPinned
            or (state and state.pinned == (step.realFunding or step.key)))
        controls.pin:SetText(app.Locale.text(pinned and "Unpin" or "Pin"))
        setEnabled(controls.pause, state ~= nil)
        setEnabled(controls.pin, plan.current
            and not (plan.current.finish or plan.current.repair or plan.current.realLoot or plan.current.gearHandPair
                or plan.current.gearRecipeReview or plan.current.trainerReview))
        setEnabled(controls.later, plan.current and not (step.finish or step.realLoot or step.gearPlanPinned))
        setEnabled(controls.done, plan.current and plan.current.manual)
        setEnabled(controls.undo, state and state.lastManual ~= nil)
        if view.mode == "details" and step.attunementForecast then return step.attunementForecast.recheckAt end
    end

    function view.settingsVisible()
        return details:IsShown() and view.mode == "settings"
    end

    function view.detailsVisible()
        return details:IsShown() and view.mode == "details"
    end

    function view.attunementsVisible()
        return timeline and timeline.visible()
    end

    function view.legacyVisible()
        return details:IsShown() and view.mode == "legacy"
    end

    function view.toggleMore()
        if details:IsShown() and view.mode == "details" then
            moreInfo = not moreInfo
            if not moreInfo then bodyScroll:SetVerticalScroll(0) end
        end
    end

    function view.toggle(mode)
        if timeline then timeline.hide() end
        if journal then journal.hide() end
        if details:IsShown() and view.mode == mode then
            details:Hide()
        else
            if mode == "details" and not details:IsShown() and data and data.unlock then
                moreInfo = false
                bodyScroll:SetVerticalScroll(0)
            end
            view.mode = mode
            details:Show()
        end
    end
    function view.toggleAttunements(track)
        details:Hide()
        if journal then journal.hide() end
        timeline = timeline or app.Attunements.create(dispatch)
        timeline.toggle(track)
    end
    function view.toggleJournal(tab)
        details:Hide()
        if timeline then timeline.hide() end
        journal = journal or app.JournalView.create(function() dispatch("details") end, dispatch)
        journal.toggle(tab)
    end
    function view.setsVisible()
        return journal and journal.setsVisible()
    end
    function view.writsVisible()
        return journal and journal.writsVisible()
    end
    function view.tierVisible()
        return journal and journal.tierVisible()
    end
    function view.realsVisible()
        return journal and journal.realsVisible()
    end
    function view.gearPlanVisible()
        return journal and journal.gearPlanVisible()
    end
    function view.hide()
        lastTask, boarded = nil, nil
        hud:Hide()
        view.updateDirection()
        details:Hide()
        if timeline then timeline.hide() end
        if journal then journal.hide() end
    end
    return view
end
