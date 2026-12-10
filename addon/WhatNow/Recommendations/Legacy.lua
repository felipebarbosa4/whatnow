local _, app = ...
local Legacy = {}
app.Legacy = Legacy
local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local data = app.Pack.legacy

local function criteria(challenge)
    local count = read(GetAchievementNumCriteria, challenge.id)
    if not E.integer(count) or count == 0 or count > 80 then return end
    local finished, readable = 0, true
    for index = 1, count do
        local _, kind, complete, quantity, required, _, _, asset, _, _, eligible =
            read(GetAchievementCriteriaInfo, challenge.id, index)
        if type(complete) ~= "boolean" then readable = false end
        if complete then finished = finished + 1 end
        if count == 1 and E.integer(quantity) and E.integer(required) and required > 0 then
            challenge.progress = quantity .. "/" .. required
            if complete == false and eligible == true and quantity < required and E.integer(asset) and asset > 0 then
                if kind == data.questCriterion and required == 1 then challenge.quest = asset end
                if kind == data.skillCriterion then challenge.skill, challenge.required = asset, required end
            end
        end
    end
    if count > 1 and readable then challenge.progress = finished .. "/" .. count .. " objectives" end
end

local function challenges()
    local categories = read(GetCategoryList)
    local traits = C_Traits
    if type(categories) ~= "table" or #categories == 0 or #categories > 64
        or not traits or type(traits.GetTraitCurrencyForAchievement) ~= "function" then return end
    local result, seen = { rows = {}, quests = {} }, {}
    local scanned = 0
    local achievements = C_AchievementInfo
    for _, category in ipairs(categories) do
        category = F.plain(category)
        local count = E.integer(category) and read(GetCategoryNumAchievements, category)
        if not E.integer(count) or count > 512 - scanned then
            result.partial = true
        else
            scanned = scanned + count
            local group = F.name(read(GetCategoryInfo, category))
            for index = 1, count do
                local id, title, _, complete = read(GetAchievementInfo, category, index)
                if E.integer(id) and id > 0 and not seen[id] then
                    seen[id] = true
                    local points = read(traits.GetTraitCurrencyForAchievement, data.currency, id)
                    if not E.integer(points) then result.partial = true end
                    if points == 1 then
                        title = F.name(title)
                        local valid = read(achievements and achievements.IsValidAchievement, id)
                        if not title or type(complete) ~= "boolean" or valid == nil then
                            result.partial = true
                        elseif valid == true and not complete then
                            local challenge = { id = id, title = title, category = group }
                            criteria(challenge)
                            if challenge.quest then
                                local duplicate = result.quests[challenge.quest] ~= nil
                                result.quests[challenge.quest] = not duplicate and challenge or false
                            end
                            result.rows[#result.rows + 1] = challenge
                        end
                    end
                elseif not E.integer(id) or id == 0 then
                    result.partial = true
                end
            end
        end
    end
    if scanned > 0 then return result end
end

local function balances()
    local factions = C_MajorFactions
    local total = read(factions and factions.GetCurrentRenownLevel, data.rewardTrack)
    local traits = C_Traits
    local config = read(traits and traits.GetConfigIDByTreeID, data.professionTree)
    local currency = E.integer(config) and config > 0 and read(traits.GetTreeCurrencyInfo, config, data.professionTree, true)
    local available
    if type(currency) == "table" and #currency <= 10 then
        for _, record in ipairs(currency) do
            record = F.plain(record)
            if field(record, "traitCurrencyID", "number") == data.currency then
                available = field(record, "quantity", "number")
                break
            end
        end
    end
    return E.integer(total) and total or nil, E.integer(available) and available or nil
end

local function professionMilestone(challenge, slots)
    local api = C_TradeSkillUI
    local info = read(api and api.GetProfessionInfoBySkillLineID, challenge.skill)
    if field(info, "professionID", "number") ~= challenge.skill
        or field(info, "isPrimaryProfession", "boolean") ~= true then return end
    local parent = field(info, "parentProfessionID", "number")
    local rank, cap = field(info, "skillLevel", "number"), field(info, "maxSkillLevel", "number")
    if not E.integer(rank) or not E.integer(cap) or rank < 1 or rank >= challenge.required or cap < challenge.required then return end
    for index = 1, 2 do
        local slot = slots[index]
        if slot and (slot.id == challenge.skill or slot.id == parent) then
            return { challenge = challenge, name = slot.name, rank = rank, need = challenge.required - rank }
        end
    end
end

function Legacy.observe(snapshot, context, reviewing)
    if E.value(snapshot, "unsafe") ~= false or read(C_GameRules and C_GameRules.IsHardcoreActive) ~= false then return end
    local mode = E.value(snapshot, "gameMode")
    if context.legacyMode ~= mode then context.legacy, context.legacyMode = nil, mode end
    if context.legacy == nil then context.legacy = challenges() or false end
    snapshot.legacy = context.legacy or nil
    if reviewing then snapshot.legacyEarned, snapshot.legacySpendable = balances() end
end

function Legacy.candidates(state, snapshot, candidates, reviewing)
    if not snapshot.legacy then return end
    local questRewards, best = snapshot.legacy.quests, nil
    local wantsSkill = state.prefs.content ~= "pvp" and (not state.prefs.goal or state.prefs.goal == "legacy" or reviewing)
    local slots = wantsSkill and (snapshot.professionSlots or app.Character.professionSlots()) or nil
    if slots then
        for _, challenge in ipairs(snapshot.legacy.rows) do
            if challenge.skill then
                local skill = professionMilestone(challenge, slots)
                if skill and (not best or skill.need < best.need or (skill.need == best.need and challenge.id < best.challenge.id)) then
                    best = skill
                end
            end
        end
    end
    for _, step in ipairs(candidates) do
        local reward = questRewards[step.quest]
        if reward and not step.conflict and (step.ordinaryPickup or step.phase == "objectives" or step.phase == "turnIn") then
            step.legacyPoint = reward
            step.reason = "This quest can earn a Legacy Point for " .. reward.title .. ".\n\n" .. step.reason
        end
    end
    if best then
        snapshot.legacyMilestone = best
        if not state.prefs.goal or state.prefs.goal == "legacy" then
            local challenge = best.challenge
            candidates[#candidates + 1] = {
                key = "legacy:" .. challenge.id, goal = "legacy", content = "pve", legacyPoint = challenge,
                label = "Review skill gains", destination = best.name, title = challenge.title,
                priority = 1, fallback = true, evidence = "Current profession and Legacy challenge",
                reason = "Your " .. best.name .. " skill is " .. best.rank .. "/" .. challenge.required
                    .. ". This milestone can earn a Legacy Point. Review your learned recipes for skill gains.",
            }
        end
    end
end
