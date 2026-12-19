local _, app = ...
local Legacy = {}
app.Legacy = Legacy
local E, F = app.Evidence, app.Forever
local Dungeons = app.LegacyDungeons
local read, field = F.read, F.field
local data, pvp = app.Pack.legacy, app.Pack.legacy.pvp
local profiles, matchByMap, dungeonSetAchievements = {}, {}, {}
local professionProfiles = {}
for _, profile in pairs(app.Pack.primarySkillGoals.profiles) do professionProfiles[profile.skillLine] = profile end
for _, id in ipairs(data.dungeonSetAchievements) do dungeonSetAchievements[id] = true end
for _, rows in ipairs({ pvp.ranks, pvp.reputations }) do
    for _, profile in ipairs(rows) do
        for _, id in ipairs(profile.achievements) do profiles[id] = profile end
    end
end
for _, match in ipairs(app.Pack.pvpJourney.battlegrounds) do matchByMap[match.map] = match.id end

local function criteria(challenge, profile, setQuest)
    local count = read(GetAchievementNumCriteria, challenge.id)
    if not E.integer(count) or count == 0 or count > 80 then return end
    local finished, readable = 0, true
    local standings = profile and profile.factions and count <= 2 and {} or nil
    for index = 1, count do
        local _, kind, complete, quantity, required, _, _, asset, _, _, eligible =
            read(GetAchievementCriteriaInfo, challenge.id, index)
        if type(complete) ~= "boolean" then readable = false end
        if complete then finished = finished + 1 end
        local measured = E.integer(quantity) and E.integer(required) and required > 0
        local open = measured and complete == false and eligible == true and quantity < required
        if setQuest and open and asset == setQuest and required == 1 and kind == data.questCriterion then
            challenge.setQuest = asset
        end
        if count == 1 and measured then
            challenge.progress = quantity .. "/" .. required
            if open and E.integer(asset) and asset > 0 then
                if kind == data.questCriterion and required == 1 then challenge.quest = asset end
                if kind == data.skillCriterion then challenge.skill, challenge.required = asset, required end
                if profile and kind == pvp.rankCriterion and asset == pvp.rankAsset and required == profile.rank then
                    challenge.pvpRank = true
                end
            end
        end
        if standings then
            local factions = profile.factions
            if kind == pvp.reputationCriterion and required == pvp.exaltedAmount
                and (asset == factions.Alliance or asset == factions.Horde) and standings[asset] == nil then
                standings[asset] = open
            else
                standings = nil
            end
        end
    end
    if challenge.setQuest then
        challenge.progress = "Finish Saving the Best for Last"
    elseif count > 1 and readable and not dungeonSetAchievements[challenge.id] then
        challenge.progress = finished .. "/" .. count .. " objectives"
    end
    challenge.pvpStandings = standings
end

local function challenges(snapshot)
    local categories = read(GetCategoryList)
    local traits = C_Traits
    if type(categories) ~= "table" or #categories == 0 or #categories > 64
        or not traits or type(traits.GetTraitCurrencyForAchievement) ~= "function" then return end
    local result, seen = { rows = {}, quests = {}, pvp = {}, spelunker = {} }, {}
    local scanned = 0
    local achievements = C_AchievementInfo
    local faction = E.value(snapshot, "faction")
    local branch = app.Pack.dungeonSets.bodleyChain[faction]
    local aliases = branch and branch.quests[E.value(snapshot, "class")]
    for _, category in ipairs(categories) do
        category = F.plain(category)
        local count = E.integer(category) and read(GetCategoryNumAchievements, category)
        if not E.integer(count) or count > 512 - scanned then
            result.partial = true
        else
            scanned = scanned + count
            local group = F.name(read(GetCategoryInfo, category))
            for index = 1, count do
                local id, title, _, complete, _, _, _, _, _, icon = read(GetAchievementInfo, category, index)
                if E.integer(id) and id > 0 and not seen[id] then
                    seen[id] = true
                    local points = read(traits.GetTraitCurrencyForAchievement, data.currency, id)
                    if not E.integer(points) then result.partial = true end
                    if points == 1 then
                        title = F.name(title)
                        local valid = read(achievements and achievements.IsValidAchievement, id)
                        local profile, challenge = profiles[id]
                        local band = Dungeons.byAchievement[id]
                        if not title or type(complete) ~= "boolean" or valid == nil then
                            result.partial = true
                        elseif valid == true and band then
                            challenge = { id = id, title = title, category = group, complete = complete,
                                icon = E.integer(icon) and icon > 0 and icon or nil }
                            Dungeons.progress(challenge, band, faction)
                        elseif valid == true and not complete then
                            challenge = { id = id, title = title, category = group }
                            criteria(challenge, profile, dungeonSetAchievements[id] and aliases and aliases[1])
                            if challenge.quest then
                                local duplicate = result.quests[challenge.quest] ~= nil
                                result.quests[challenge.quest] = not duplicate and challenge or false
                            end
                            result.rows[#result.rows + 1] = challenge
                        end
                        if band and valid ~= false then
                            if result.spelunker[band] ~= nil then
                                result.spelunker[band], result.partial = false, true
                            else
                                result.spelunker[band] = challenge or false
                            end
                        end
                        if profile and valid ~= false then
                            -- The native validity check selects the achievement set. An ambiguous pair cannot guide a point.
                            result.pvp[profile] = result.pvp[profile] == nil and challenge or false
                        end
                        if dungeonSetAchievements[id] and valid ~= false then
                            result.dungeonSet = result.dungeonSet == nil and challenge and challenge.setQuest and challenge or false
                        end
                    end
                elseif not E.integer(id) or id == 0 then
                    result.partial = true
                end
            end
        end
    end
    for _, band in ipairs(Dungeons.bands) do
        local row = result.spelunker[band]
        if row and not row.complete then result.rows[#result.rows + 1] = row end
    end
    if scanned > 0 then return result end
end

function Legacy.currency(rows)
    if type(rows) ~= "table" or #rows > 10 then return end
    local found
    for _, record in ipairs(rows) do
        record = F.plain(record)
        if field(record, "traitCurrencyID", "number") == data.currency then
            if found then return end
            found = record
        end
    end
    return found
end

local function balances()
    local factions, traits = C_MajorFactions, C_Traits
    local total = read(factions and factions.GetCurrentRenownLevel, data.rewardTrack)
    local config = read(traits and traits.GetConfigIDByTreeID, data.professionTree)
    local rows = E.integer(config) and config > 0 and read(traits.GetTreeCurrencyInfo, config, data.professionTree, true)
    local available = field(Legacy.currency(rows), "quantity", "number")
    return E.integer(total) and total or nil, E.integer(available) and available or nil
end

local function professionMilestone(challenge, slots, faction)
    local api = C_TradeSkillUI
    local info = read(api and api.GetProfessionInfoBySkillLineID, challenge.skill)
    if field(info, "professionID", "number") ~= challenge.skill
        or field(info, "isPrimaryProfession", "boolean") ~= true then return end
    local parent = field(info, "parentProfessionID", "number")
    local rank, cap = field(info, "skillLevel", "number"), field(info, "maxSkillLevel", "number")
    if not E.integer(rank) or not E.integer(cap) or rank < 1 or rank > cap or rank >= challenge.required then return end
    local profile = professionProfiles[challenge.skill]
    if profile and parent ~= profile.skill then profile = nil end
    local training
    if cap < challenge.required then
        local trainers = profile and profile.trainers[tostring(cap)]
        if not trainers or (faction ~= "Alliance" and faction ~= "Horde") or not (trainers[faction] or trainers.Both) then return end
        training = profile
    end
    for index = 1, 2 do
        local slot = slots[index]
        if slot and (slot.id == challenge.skill or slot.id == parent)
            and (not training or (slot.rank == rank and slot.cap == cap)) then
            return { challenge = challenge, profession = profile and profile.skill or slot.id, name = slot.name,
                rank = rank, cap = cap, training = training, need = challenge.required - rank, key = "legacy:" .. challenge.id }
        end
    end
end

local function ownProfession(milestone, opened)
    return milestone.profession == opened or milestone.challenge.skill == opened
end

local function preferProfession(skill, best, opened, pin)
    if not best or skill.key == pin then return true end
    if best.key == pin then return false end
    if (skill.training ~= nil) ~= (best.training ~= nil) then return skill.training == nil end
    local own, otherOwn = ownProfession(skill, opened), ownProfession(best, opened)
    if own ~= otherOwn then return own end
    return skill.need < best.need or (skill.need == best.need and skill.challenge.id < best.challenge.id)
end

function Legacy.observe(snapshot, context, reviewing)
    if E.value(snapshot, "unsafe") ~= false or read(C_GameRules and C_GameRules.IsHardcoreActive) ~= false then return end
    local mode, faction = E.value(snapshot, "gameMode"), E.value(snapshot, "faction")
    if context.legacyMode ~= mode or context.legacyFaction ~= faction then
        context.legacy, context.legacyMode, context.legacyFaction = nil, mode, faction
    end
    if context.legacy == nil then context.legacy = challenges(snapshot) or false end
    snapshot.legacy = context.legacy or nil
    if reviewing then snapshot.legacyEarned, snapshot.legacySpendable = balances() end
end

local function rankOpportunity(challenges)
    local rank, _, cap = app.PvPRewards.rankProgress(0)
    if not cap or rank >= cap then return end
    local target, challenge
    for _, profile in ipairs(pvp.ranks) do
        local row = challenges[profile]
        if row and row.pvpRank and profile.rank > rank and profile.rank <= cap
            and (not target or profile.rank < target) then
            target, challenge = profile.rank, row
        end
    end
    if not challenge then return end
    local current, points, limit = app.PvPRewards.rankProgress(target)
    if current ~= rank or limit ~= cap then return end
    local reason = "Reach PvP Rank " .. target .. " for a Legacy Point. Your rank is " .. rank
        .. " and this week's cap is " .. cap .. "."
    if points then reason = reason .. " You need " .. points .. " more Rank Points." end
    return { challenge = challenge, reason = reason }
end

local standingNames = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered" }
local function reputationOpportunity(profile, challenge, faction)
    local id = profile.factions[faction]
    if not (challenge and challenge.pvpStandings and challenge.pvpStandings[id]) then return end
    local standing = read(C_Reputation and C_Reputation.GetFactionDataByID, id)
    local reaction = field(standing, "reaction", "number")
    local name = F.name(field(standing, "name", "string"))
    if not (name and standingNames[reaction] and field(standing, "factionID", "number") == id
        and field(standing, "isAccountWide", "boolean") == false and field(standing, "atWarWith", "boolean") == false) then return end
    local reason = "Reach Exalted with " .. name .. " for a Legacy Point. Your standing is " .. standingNames[reaction] .. "."
    local current = field(standing, "currentStanding", "number")
    local lower = field(standing, "currentReactionThreshold", "number")
    local upper = field(standing, "nextReactionThreshold", "number")
    local fraction
    if E.finite(current) and E.finite(lower) and E.finite(upper) and current >= lower and current < upper then
        fraction = (current - lower) / (upper - lower)
        if reaction == #standingNames then reason = reason .. " You need " .. (upper - current) .. " more reputation." end
    end
    return { challenge = challenge, reason = reason, reaction = reaction, fraction = fraction }
end

function Legacy.pvpOpportunities(state, snapshot)
    local goal, content = state.prefs.goal, state.prefs.content
    local challenges = snapshot.legacy and snapshot.legacy.pvp
    if not challenges or not next(challenges) or content == "pve"
        or (goal ~= "legacy" and (goal or content ~= "pvp")) then return end
    local rank, reputations = rankOpportunity(challenges), {}
    local faction = E.value(snapshot, "faction")
    for _, profile in ipairs(pvp.reputations) do
        reputations[profile.battleground] = reputationOpportunity(profile, challenges[profile], faction)
    end
    if not rank and not next(reputations) then return end
    local opportunities = {}
    for _, match in ipairs(app.Pack.pvpJourney.battlegrounds) do
        local rankHere, reputation = match.rankPoints and rank or nil, reputations[match.id]
        if rankHere or reputation then opportunities[match.id] = { rank = rankHere, reputation = reputation } end
    end
    return opportunities
end

local function advancesMore(current, other)
    if not other then return true end
    if current.rank ~= other.rank then return current.rank ~= nil end
    local rep, previous = current.reputation, other.reputation
    if not rep or not previous then return rep ~= nil and previous == nil end
    if rep.reaction ~= previous.reaction then return rep.reaction > previous.reaction end
    return rep.fraction and previous.fraction and rep.fraction > previous.fraction
end

function Legacy.preferredPvPQueue(snapshot, opportunities, panel)
    local observed = snapshot.battleground
    if not opportunities or (observed and observed.status ~= "available") then return end
    local offers, stops = snapshot.battlegroundOffers or {}, snapshot.battlemasters or {}
    if panel and opportunities[panel] and offers[panel] and stops[panel]
        and stops[panel].distance <= app.Routes.arrivalRange then return offers[panel] end
    local bestOffer, bestStop
    for _, match in ipairs(app.Pack.pvpJourney.battlegrounds) do
        local id = match.id
        local opportunity, offer, stop = opportunities[id], offers[id], stops[id]
        if opportunity then
            if offer and advancesMore(opportunity, bestOffer and opportunities[bestOffer.id]) then bestOffer = offer end
            if stop and offer ~= false then
                local previous = bestStop and opportunities[bestStop.battleground]
                if advancesMore(opportunity, previous)
                    or (previous and not advancesMore(previous, opportunity) and stop.distance < bestStop.distance) then
                    bestStop = stop
                end
            end
        end
    end
    if bestOffer then return bestOffer end
    return nil, bestStop
end

function Legacy.describeBattleground(snapshot, opportunities, step)
    if not opportunities then return end
    local id = matchByMap[step.battlegroundMap] or step.battleground
    local advancement = opportunities[id]
    local offers = snapshot.battlegroundOffers or {}
    if not advancement or (step.sessionWork and not offers[id])
        or (step.phase == "verify" and offers[id] == false) then return end
    local primary, additional = advancement.rank or advancement.reputation, advancement.rank and advancement.reputation
    step.legacyPoint = primary.challenge
    step.legacyPvPReason = primary.reason .. (additional and (" " .. additional.reason) or "")
    step.reason = step.reason .. "\n\n" .. step.legacyPvPReason
    snapshot.legacyPvPMilestone = { title = primary.challenge.title, reason = step.legacyPvPReason }
end

function Legacy.candidates(state, snapshot, candidates, reviewing, context)
    if not snapshot.legacy then return end
    local questRewards, best = snapshot.legacy.quests, nil
    local wantsSkill = state.prefs.content ~= "pvp" and (not state.prefs.goal or state.prefs.goal == "legacy" or reviewing)
    local slots = wantsSkill and (snapshot.professionSlots or app.Character.professionSlots()) or nil
    local opened
    if slots then
        opened = app.Character.openProfession(context)
        local faction = E.value(snapshot, "faction")
        for _, challenge in ipairs(snapshot.legacy.rows) do
            if challenge.skill then
                local skill = professionMilestone(challenge, slots, faction)
                local review = snapshot.trainerReview
                if review and skill and skill.training and skill.rank == skill.cap
                    and skill.training.name == review.destination then
                    if not review.legacyPoint or challenge.required < review.legacyPoint.required then
                        review.legacyPoint = challenge
                    end
                end
                if skill and preferProfession(skill, best, opened, state.pinned) then best = skill end
            end
        end
    end
    for _, step in ipairs(candidates) do
        local reward = questRewards[step.quest]
        local setPoint = snapshot.legacy.dungeonSet
        if step.dungeonSetUpgrade and setPoint and not step.conflict then
            step.legacyPoint = setPoint
            step.reason = "The game lists a Legacy Point for finishing this set chain.\n\n" .. step.reason
        elseif reward and not dungeonSetAchievements[reward.id] and not step.conflict
            and (step.ordinaryPickup or step.phase == "objectives" or step.phase == "turnIn") then
            step.legacyPoint = reward
            step.reason = "This quest can earn a Legacy Point for " .. reward.title .. ".\n\n" .. step.reason
        end
    end
    local review = snapshot.trainerReview
    if review and review.legacyPoint then
        local point = review.legacyPoint
        review.reason = review.reason .. "\nThis unlocks progress toward " .. point.title
            .. " at skill " .. point.required .. ". The game confirms the Legacy Point separately."
    end
    if best then
        snapshot.legacyMilestone = best
        local goal = state.prefs.goal
        local planned = not best.training or goal == "legacy" or state.pinned == best.key
        local currentCraft = best.training and best.rank < best.cap and ownProfession(best, opened)
        if (not goal or goal == "legacy") and (planned or currentCraft) then
            local challenge = best.challenge
            local step = {
                key = best.key, goal = "legacy", content = "pve", legacyPoint = challenge,
                label = "Review skill gains", destination = best.name, title = challenge.title,
                priority = best.training and 0 or 1, fallback = true, evidence = "Current profession and Legacy challenge",
                reason = "Your " .. best.name .. " skill is " .. best.rank .. "/" .. challenge.required
                    .. ". This milestone can earn a Legacy Point.",
            }
            app.Professions.guideSkillMilestone(step, best, state, snapshot, context)
            candidates[#candidates + 1] = step
        end
    end
end
