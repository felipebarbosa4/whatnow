local _, app = ...
local GearPlan = {}
app.GearPlan = GearPlan

local E = app.Evidence
local Gear = app.Gear
local weaponDPSToken = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT"
local roles = { "Unassigned", "Tank", "Healer", "Melee", "Ranged", "Caster", "Hybrid" }
local labels = { any = "Any activity", pvp = "PvP", solo = "Solo PvE", dungeon = "Group dungeons", raid = "Raids" }
local focuses = { "any", "pvp", "solo", "dungeon", "raid" }
-- Committed skill lines verified by Character against the 71346 talent groups.
local autoRoles = {
    DRUID = { [574] = "Caster", [573] = "Healer" },
    HUNTER = { [163] = "Ranged" },
    MAGE = { [237] = "Caster", [8] = "Caster", [6] = "Caster" },
    PALADIN = { [267] = "Tank", [184] = "Melee" },
    PRIEST = { [56] = "Healer", [78] = "Caster" },
    ROGUE = { [253] = "Melee", [38] = "Melee", [39] = "Melee" },
    SHAMAN = { [375] = "Caster", [373] = "Melee", [374] = "Healer" },
    WARLOCK = { [355] = "Caster", [354] = "Caster", [593] = "Caster" },
    WARRIOR = { [26] = "Melee", [256] = "Melee", [257] = "Tank" },
}
local statsByRole = {
    Tank = { "ITEM_MOD_STAMINA_SHORT", "RESISTANCE0_NAME", "ITEM_MOD_EXTRA_ARMOR_SHORT",
        "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", "ITEM_MOD_DODGE_RATING_SHORT", "ITEM_MOD_PARRY_RATING_SHORT",
        "ITEM_MOD_BLOCK_RATING_SHORT", "ITEM_MOD_BLOCK_VALUE_SHORT" },
    Healer = { "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPIRIT_SHORT", "ITEM_MOD_SPELL_HEALING_DONE_SHORT",
        "ITEM_MOD_SPELL_POWER_SHORT", "ITEM_MOD_MANA_REGENERATION_SHORT", "ITEM_MOD_CRIT_RATING_SHORT",
        "ITEM_MOD_HASTE_RATING_SHORT" },
    Melee = { "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_ATTACK_POWER_SHORT",
        "ITEM_MOD_MELEE_ATTACK_POWER_SHORT", "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_CRIT_RATING_SHORT",
        "ITEM_MOD_HASTE_RATING_SHORT", "ITEM_MOD_EXPERTISE_RATING_SHORT" },
    Ranged = { "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_RANGED_ATTACK_POWER_SHORT",
        "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_HASTE_RATING_SHORT" },
    Caster = { "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPELL_POWER_SHORT", "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT",
        "ITEM_MOD_HIT_RATING_SHORT", "ITEM_MOD_CRIT_RATING_SHORT", "ITEM_MOD_HASTE_RATING_SHORT" },
}

local function loadoutKey(snapshot)
    local loadout = snapshot and E.value(snapshot, "loadout")
    if loadout and loadout.group and loadout.config then return loadout.group .. ":" .. loadout.config end
    return "unconfirmed"
end

local function profile(state, snapshot, create)
    if type(state.gearProfiles) ~= "table" then
        if not create then return {}, roles[1] end
        state.gearProfiles = {}
    end
    local key = loadoutKey(snapshot)
    local entry = state.gearProfiles[key]
    if type(entry) ~= "table" then
        if not create then return {}, roles[1] end
        entry = {}
        state.gearProfiles[key] = entry
    end
    local role = roles[entry.role] or roles[1]
    if type(entry[role]) ~= "table" and create then entry[role] = {} end
    return type(entry[role]) == "table" and entry[role] or {}, role, entry
end

function GearPlan.focus(state, snapshot)
    local selected = profile(state, snapshot).focus
    if state.prefs.content == "pvp" then return "pvp" end
    if selected == "pvp" and state.prefs.content == "pve" then return "any" end
    return labels[selected] and selected or "any"
end

function GearPlan.role(state, snapshot)
    local _, role = profile(state, snapshot)
    return role
end

function GearPlan.hasRoleStatGain(role, before, after)
    for _, token in ipairs(statsByRole[role] or {}) do
        local prior = Gear.statValue(before, token)
        local candidate = Gear.statValue(after, token)
        if prior ~= nil and candidate ~= nil and candidate > prior then return true end
    end
end

function GearPlan.realPin(state, snapshot)
    if state.prefs.goal ~= "gear" or GearPlan.focus(state, snapshot) == "pvp" then return end
    local saved = profile(state, snapshot)
    if type(saved.realTarget) == "table" then return saved.realTarget, saved.pin, saved end
end

function GearPlan.coinPin(state, snapshot)
    local saved = profile(state, snapshot)
    if type(saved.coinTarget) == "table" then return saved.coinTarget, saved.pin, saved end
end

function GearPlan.tierPin(state, snapshot)
    if state.prefs.goal ~= "gear" or GearPlan.focus(state, snapshot) ~= "raid" then return end
    local saved = profile(state, snapshot)
    local item = type(saved.pin) == "string" and tonumber(saved.pin:match("^tier:(%d+)$"))
    if item then return item, saved end
end

function GearPlan.dungeonPin(state, snapshot)
    if state.prefs.goal ~= "gear" or GearPlan.focus(state, snapshot) ~= "dungeon" then return end
    local saved = profile(state, snapshot)
    local item = type(saved.pin) == "string" and tonumber(saved.pin:match("^set:(%d+)$"))
    if item then return item, saved end
end

local function statusOf(step)
    if step.gearStatus then return step.gearStatus end
    if step.gearOffer and step.gearOffer.status then return step.gearOffer.status end
    if step.gearCarried or step.fillsEmptySlot or step.carriedStatGain or step.carriedWeapon or step.carriedAccessory then
        return "Carried"
    end
    if step.readyBankGear then return "In bank" end
    if step.setAccess or step.attunement then return "Prerequisite" end
    if step.fallback or step.phase == "verify" then return "Review" end
    return "Actionable"
end

local function contentOf(step)
    if step.content == "pvp" then return "pvp" end
    if step.goal == "tier" or step.raid or step.raidTarget then return "raid" end
    if step.setDungeon or step.dungeonVisit or step.lootTarget or step.dungeonQuest then return "dungeon" end
    if step.soloQuest or step.craftRecipe or (step.content == "pve" and not step.quest) then return "solo" end
end

local function matches(step, focus, content)
    local activity = contentOf(step)
    if content == "pve" and activity == "pvp" then return false end
    if content == "pvp" and activity and activity ~= "pvp" then return false end
    return focus == "any" or activity == nil or activity == focus
end

local function statEvidence(item, role, snapshot)
    local stats = statsByRole[role]
    local worn = item.worn
    local comparableLayout = worn and (#worn == 1 or (item.replaceBoth and #worn == 2 and worn[2].empty))
    if not stats or not comparableLayout or item.check or worn[1].limitUnknown or worn[1].limitConflict then return end
    local tankDruid = role == "Tank" and snapshot.facts and E.value(snapshot, "class") == "DRUID"
    local gains, losses, missing, fields, deltas = {}, {}, {}, {}, {}
    for _, token in ipairs(stats) do
        local requiresParryOrBlock = token == "ITEM_MOD_PARRY_RATING_SHORT" or token == "ITEM_MOD_BLOCK_RATING_SHORT"
            or token == "ITEM_MOD_BLOCK_VALUE_SHORT"
        if not (tankDruid and requiresParryOrBlock) then
            local before, beforeUnknown = Gear.statValue(worn[1].stats, token)
            if worn[1].empty then before, beforeUnknown = 0, nil end
            local after, afterUnknown = Gear.statValue(item.stats, token)
            local name = app.Locale.text(Gear.statNames[token])
            if before ~= nil and after ~= nil then
                local delta = after - before
                fields[#fields + 1], deltas[token] = token, delta
                if delta > 0 then gains[#gains + 1] = name
                elseif delta < 0 then losses[#losses + 1] = name end
            elseif beforeUnknown or afterUnknown or after ~= nil or (before ~= nil and not worn[1].empty) then
                missing[#missing + 1] = name
            end
        end
    end
    if Gear.weaponAttack(item, snapshot, role) then
        local dps, name = item.weaponDPS, app.Locale.text(Gear.statNames[weaponDPSToken])
        local delta = dps and dps.after - dps.before
        if worn[1].empty then
            -- Only the listed contribution of the item is known here.
            delta = Gear.statValue(item.stats, weaponDPSToken)
        end
        if delta then
            fields[#fields + 1], deltas[weaponDPSToken] = weaponDPSToken, delta
            if delta > 0 then gains[#gains + 1] = name
            elseif delta < 0 then losses[#losses + 1] = name end
        else
            missing[#missing + 1] = name
        end
    end
    local lines = {}
    if #gains > 0 then lines[#lines + 1] = role .. " gains  " .. table.concat(gains, ", ") .. "." end
    if #losses > 0 then lines[#lines + 1] = role .. " losses  " .. table.concat(losses, ", ") .. "." end
    if #missing > 0 then lines[#lines + 1] = "Check both items for " .. table.concat(missing, ", ") .. "." end
    if #lines == 0 and #fields == 0 then return end
    local weight
    if #losses > 0 and #gains == 0 then weight = -3
    elseif #gains > 0 and #losses == 0 and #missing == 0 then weight = 3 end
    local reference = worn[1].empty and "empty" or Gear.itemReference(worn[1].link)
    local comparable
    if #missing == 0 and #losses == 0 and #fields > 0 and reference and item.inventorySlot then
        if item.replaceBoth then reference = reference .. "&empty-offhand" end
        comparable = { deltas = deltas, fields = fields, slot = item.inventorySlot, worn = reference }
    end
    return weight, table.concat(lines, "\n"), comparable
end

function GearPlan.compare(row, item, snapshot, prefs, role)
    if not item or not item.worn or item.check then return end
    row.comparison = app.Gear.equipmentDetails(item, snapshot, prefs)
    row.roleWeight, row.roleNote, row.roleStats = statEvidence(item, role, snapshot)
    if item.replaceBoth or #item.worn == 1 then
        row.effectReview = app.Gear.effectReview(item, item.worn, snapshot)
    else
        local checked, clear
        for _, slot in ipairs(item.worn) do
            if not (slot.limitUnknown or slot.limitConflict) then
                checked = true
                if not app.Gear.effectReview(item, { slot }, snapshot) then clear = true end
            end
        end
        row.effectReview = checked and not clear
    end
    if row.effectReview and (row.roleWeight or 0) > 0 then row.roleWeight = nil end
    local worn = #item.worn == 1 and item.worn[1]
    if not worn or worn.limitUnknown or worn.limitConflict then return end
    if worn.title then row.comparison = "Equipped  " .. worn.title .. "\n" .. row.comparison end
    local impact = app.Gear.setImpact({ item }, item.worn, snapshot)
    row.setReview = impact.reviewLoss or impact.unknown
    row.setGain = not (row.setReview or row.effectReview) and next(impact.gains) ~= nil
    if app.Gear.armorSets[item.setID] and item.inventorySlot and not item.limited
        and not app.TierSets.isCraftedPiece(item.id)
        and (worn.empty or (worn.setID ~= nil and worn.setID ~= item.setID))
        and type(snapshot.wornArmorSets) == "table" then
        row.setSwap = item
        row.setThreshold = impact.gains[item.setID] or 0
    end
end

local function roleComparisonGroup(row)
    local comparison = row.roleStats
    if not comparison or row.owned or row.setReview or row.effectReview then return end
    local offer, availability = row.offer
    if offer and offer.ready and E.integer(offer.amount) and offer.resource then
        availability = offer.resource .. "@" .. offer.amount
    elseif row.action.gearCarried then
        availability = "carried"
    end
    if availability then
        return table.concat({ comparison.slot, comparison.worn, table.concat(comparison.fields, ","),
            availability, row.status, row.action.priority or 0, row.setGain and "set" or "ordinary" }, "|")
    end
end

local function strongerStat(better, worse)
    local strongest
    for _, field in ipairs(worse.fields) do
        local difference = better.deltas[field] - worse.deltas[field]
        if difference < 0 then return end
        if difference > 0 and not strongest then strongest = field end
    end
    return strongest
end

local function clearEffects(link, snapshot)
    local report = app.Character.equipmentEffects(link, snapshot)
    return report and report.complete and not report.restricted and #report.effects == 0
end

local function plainCarriedStats(item)
    if type(item.stats) ~= "table" then return false end
    for token, raw in pairs(item.stats) do
        local key, value = app.Forever.plain(token), app.Forever.plain(raw)
        if type(key) ~= "string" or not Gear.statNames[key] or not E.finite(value) or value < 0 then return false end
    end
    return true
end

function GearPlan.clearCarriedGain(step, snapshot)
    local worn = step.gearComparison.worn[1]
    if worn.empty then
        local item = step.source or step.gearComparison
        if worn.empty ~= true or item.setID ~= false or item.limited or not plainCarriedStats(item)
            or snapshot.savedSetsReadable ~= true or (snapshot.savedSetItems or {})[item.id]
            or (snapshot.questHandInItems or {})[item.id] then return false end
        return Gear.permanentEnchant(step.itemLink) == 0 and clearEffects(step.itemLink, snapshot)
    end
    return Gear.permanentEnchant(step.itemLink) == 0 and Gear.permanentEnchant(worn.link) == 0
        and clearEffects(step.itemLink, snapshot) and clearEffects(worn.link, snapshot)
end

local function freeCarriedItem(state, snapshot, step)
    local item = step.gearComparison
    if not (step.gearCarried and item and item.id
        and (step.carriedStatGain or step.fillsEmptySlot))
        or step.costs or step.gearPlanReviewOnly or item.setID ~= false or item.limited
        or (snapshot.savedSetItems or {})[item.id] or (snapshot.questHandInItems or {})[item.id]
        or ((state.prefs.materialReserve or {})[item.id] or 0) > 0 then return end
    if step.carriedStatGain and not plainCarriedStats(item) then return end
    return GearPlan.clearCarriedGain(step, snapshot)
end

-- Reordering a trip additionally requires a comparison for the active role.
function GearPlan.freeCarriedUpgrade(state, snapshot, step)
    if step.autoRoleStats then return freeCarriedItem(state, snapshot, step) end
end

-- Neutral armor can break a tie within bag reviews. Keep this evidence
-- separate from role gains so it cannot admit a PvP task or displace a trip.
local function neutralArmorStats(state, snapshot, step)
    local item = step.gearComparison
    if not (step.carriedStatGain and item and step.gearSlot and item.inventorySlot == step.gearSlot
        and item.worn and #item.worn == 1 and (item.slot == "INVTYPE_CLOAK" or app.Character.isPvPArmorSlot(item.slot))
        and freeCarriedItem(state, snapshot, step)) then return end
    local worn = item.worn[1]
    if worn.empty or worn.limitUnknown or worn.limitConflict or not Gear.itemReference(step.itemLink)
        or not plainCarriedStats(worn) then return end
    local reference = Gear.itemReference(worn.link)
    if not reference then return end
    local fields, deltas, gain = {}, {}, false
    for key, raw in pairs(item.stats) do
        local before = Gear.statValue(worn.stats, key)
        local after = app.Forever.plain(raw)
        if key == weaponDPSToken or not before or after < before then return end
        fields[#fields + 1], deltas[key] = key, after - before
        gain = gain or after > before
    end
    for key in pairs(worn.stats) do
        if deltas[key] == nil then return end
    end
    if not gain then return end
    table.sort(fields)
    return { deltas = deltas, fields = fields, slot = step.gearSlot, worn = reference }
end

local function strongerRoleItem(better, worse, snapshot, a, b)
    if not a or not b or a.slot ~= b.slot or a.worn ~= b.worn or #a.fields ~= #b.fields then return end
    for index, field in ipairs(a.fields) do
        if b.fields[index] ~= field then return end
    end
    local field = strongerStat(a, b)
    if not field then return end
    if Gear.permanentEnchant(better.itemLink) ~= 0 or Gear.permanentEnchant(worse.itemLink) ~= 0
        or not clearEffects(better.itemLink, snapshot) or not clearEffects(worse.itemLink, snapshot) then return end
    -- A larger role gain cannot offset another loss or an unmatched stat.
    local left, right = better.gearComparison.stats, worse.gearComparison.stats
    if type(left) ~= "table" or type(right) ~= "table" then return end
    -- Listed DPS only belongs to an applicable attack. statEvidence already
    -- compares it there, including pairs read from exact tooltip lines.
    local weapons = better.carriedWeapon and worse.carriedWeapon
    if weapons and better.gearComparison.worn[1].empty then
        local one, two = better.gearComparison, worse.gearComparison
        if one.slot ~= two.slot or (one.weaponSkill and one.weaponSkill.family) ~= (two.weaponSkill and two.weaponSkill.family)
            or (not a.deltas[weaponDPSToken] and left[weaponDPSToken] ~= right[weaponDPSToken]) then return end
    end
    for token in pairs(left) do
        local key = app.Forever.plain(token)
        if type(key) ~= "string" then return end
        if not (weapons and key == weaponDPSToken) then
            local value, other = Gear.statValue(left, key), Gear.statValue(right, key)
            if value == nil or other == nil or value < other or (value ~= other and not Gear.statNames[key]) then return end
        end
    end
    for token in pairs(right) do
        local key = app.Forever.plain(token)
        if type(key) ~= "string" or (left[key] == nil and not (weapons and key == weaponDPSToken)) then return end
    end
    return field
end

-- Scan only for a slot about to enter the queue. A mixed comparison keeps the
-- stable choice, without introducing a partial order into table.sort.
function GearPlan.bestCarried(eligible, index, priorityOrder, snapshot)
    local first, best, advantage = eligible[index], eligible[index]
    local comparison = first.autoRoleStats and "autoRoleStats" or "neutralArmorStats"
    for other = index + 1, #eligible do
        local candidate = eligible[other]
        if priorityOrder and priorityOrder(first, candidate) ~= nil then break end
        local gain = strongerRoleItem(candidate, best, snapshot, candidate[comparison], best[comparison])
        if gain then
            best, advantage = candidate, gain
        elseif candidate[comparison] and not advantage then
            advantage = strongerRoleItem(best, candidate, snapshot, best[comparison], candidate[comparison])
        end
    end
    if advantage == weaponDPSToken then
        return best, "Higher listed DPS than another weapon in your bags for the same slot.", advantage
    end
    if advantage then
        return best, "More " .. Gear.statNames[advantage] .. " than another item in your bags for the same slot.", advantage
    end
    return best
end

local function compareRoleOptions(rows, active)
    local groups = {}
    for _, row in ipairs(rows) do
        local key = roleComparisonGroup(row)
        if key then
            local options = groups[key] or {}
            options[#options + 1], groups[key] = row, options
        end
    end
    for _, options in pairs(groups) do
        for _, row in ipairs(options) do
            local better, field
            for _, other in ipairs(options) do
                if not better or other.key < better.key then
                    local advantage = other.item ~= row.item and strongerStat(other.roleStats, row.roleStats)
                    if advantage then better, field = other, advantage end
                end
            end
            if better then
                row.roleDominated = true
                local detail = better.title .. " offers more " .. Gear.statNames[field] .. " among these comparable choices."
                row.roleNote = row.roleNote ~= "" and (row.roleNote .. "\n" .. detail) or detail
                if active then row.action.gearRoleDominated = true end
            end
        end
    end
end

local function pairAcquisition(row)
    if row.action.gearCarried then
        return {}, true
    end
    local offer = row.offer
    if offer and E.integer(offer.amount) and (offer.resource == "cash" or offer.resource == "undermineReals") then
        return { [offer.resource] = offer.amount }, offer.ready == true and not row.claimFirst
    end
end

local function pairFunding(left, right, state, snapshot)
    local first, firstReady = pairAcquisition(left)
    local second, secondReady = pairAcquisition(right)
    if not first or not second then return nil, "Confirm both acquisition costs or requirements." end
    local costs = {}
    for resource, amount in pairs(first) do costs[resource] = amount end
    for resource, amount in pairs(second) do costs[resource] = (costs[resource] or 0) + amount end
    local labels = {}
    if costs.cash then labels[#labels + 1] = costs.cash .. " copper" end
    if costs.undermineReals then labels[#labels + 1] = costs.undermineReals .. " Tarnished Undermine Reals" end
    if #labels == 0 then return true, "Both pieces are carried." end
    local priced = "Combined quoted cost  " .. table.concat(labels, " + ") .. "."
    local protected = (state.prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    if firstReady and secondReady then
        if app.Planner.reserve(snapshot, {}, costs, protected) then return true, priced end
        return false, priced .. " Check combined funds after reserves."
    end
    return false, priced .. " Confirm both offers."
end

local function notePair(row, other, impact, rank, funding)
    local best = row.setCompanion
    if best and (best.rank > rank or (best.rank == rank
        and (best.score > other.score or (best.score == other.score and best.key < other.key)))) then return end
    row.setCompanion = { key = other.key, rank = rank, score = other.score }
    local worn = other.setSwap.worn[1]
    local replacement = worn.title and ("Also replaces " .. worn.title .. ".\n") or ""
    row.setNote = "With " .. other.title .. " (" .. other.status .. ")\n"
        .. replacement .. table.concat(impact.lines, "\n") .. "\n" .. funding
end

local function comparePairs(rows, state, snapshot)
    local bySet = {}
    for _, row in ipairs(rows) do
        local item = row.setSwap
        if item then
            local same = bySet[item.setID] or {}
            for _, other in ipairs(same) do
                local second = other.setSwap
                if item.inventorySlot ~= second.inventorySlot and row.item ~= other.item then
                    local impact = app.Gear.setImpact({ item, second }, { item.worn[1], second.worn[1] }, snapshot)
                    if (impact.gains[item.setID] or 0) > math.max(row.setThreshold, other.setThreshold) then
                        local ready, cost = pairFunding(row, other, state, snapshot)
                        local effectReview = row.effectReview or other.effectReview
                        if effectReview then cost = cost .. " Review the item effects in both comparisons." end
                        local rank = (impact.reviewLoss or impact.unknown or effectReview) and 0 or (ready and 2 or 1)
                        notePair(row, other, impact, rank, cost)
                        notePair(other, row, impact, rank, cost)
                    end
                end
            end
            same[#same + 1], bySet[item.setID] = row, same
        end
    end
    for _, row in ipairs(rows) do
        if row.setCompanion and row.setCompanion.rank == 2 then row.score = row.score + 2 end
    end
end

local function readyQuestRewards(rows, state, snapshot)
    local position = E.value(snapshot, "position")
    local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
    local rewards, room = {}, {}
    for _, row in ipairs(rows) do
        local step = row.action
        local needed = step and step.gearRewardSlots
        local saved = needed and state.progress[step.key]
        if needed and needed > 0 and step.phase == "turnIn" and step.shareable and not (step.conflict or step.fallback)
            and not (step.costs and next(step.costs)) and not state.later[step.key]
            and not (saved and (saved.client or saved.manual)) and remaining ~= 0
            and app.Planner.servesContent(step, state.prefs.content) and E.check(step.requires, snapshot) == true
            and (app.Routes.distance(position, step.point) or math.huge) <= app.Routes.arrivalRange then
            if room[needed] == nil then room[needed] = app.Character.hasGeneralBagSpace(needed) == true end
            if room[needed] then
                row.status = "Ready quest reward"
                local same = rewards[row.slot] or {}
                same[#same + 1], rewards[row.slot] = row, same
            end
        end
    end
    return rewards
end

local function compareQuestRewards(rows, state, snapshot, saved)
    if state.finish or (state.flight and state.flight.pending) or state.undermineTarget or Gear.lootGoal(state) then return end
    local rewards = readyQuestRewards(rows, state, snapshot)
    local deferred
    for _, row in ipairs(rows) do
        local offer = row.offer
        if offer and offer.ready and E.integer(offer.amount) and offer.amount > 0 and offer.comparison
            and saved.pin ~= row.key and state.pinned ~= row.action.key then
            local best
            for _, reward in ipairs(rewards[row.slot] or {}) do
                if (not best or reward.score > best.score or (reward.score == best.score and reward.key < best.key))
                    and Gear.questCoversOffer(reward.action.gearComparison, offer.comparison, snapshot) then best = reward end
            end
            if best then
                row.claimFirst, row.action.gearClaimFirst = best, true
                row.costs, row.status = nil, "Compare after quest"
                row.blocker = best.title .. " is a ready reward for the same slot. Claim it before spending on this offer."
                best.score = math.max(best.score, row.score + 1)
                best.savesPurchase = true
                deferred = true
            end
        end
    end
    if not deferred then return end
    for _, row in ipairs(rows) do
        if row.savesPurchase then
            local reason = "The ready reward covers an open gear offer for the same slot and saves the purchase cost."
            row.reason = row.reason .. "\n" .. reason
            row.action.reason = row.action.reason .. "\n" .. reason
        end
    end
    return deferred
end

local function autoRole(snapshot, role, entry)
    local classRoles = autoRoles[E.value(snapshot, "class")]
    local talents = E.value(snapshot, "talentPoints")
    local inferred = not (entry and roles[entry.role]) and classRoles
        and talents and talents.dominant and classRoles[talents.dominant.skill]
    return inferred or role, inferred
end

function GearPlan.currentAutoRole(state, snapshot)
    local _, role, entry = profile(state, snapshot)
    if not (entry and roles[entry.role]) and not snapshot.facts.talentPoints then
        app.Character.captureTalentProfile(snapshot)
    end
    return autoRole(snapshot, role, entry)
end

-- Reduce paired slots to one review. Never compare replacing different items
-- or trade the effect of a retained piece for a larger reported number.
function GearPlan.bestAccessory(state, snapshot, choices)
    local first = choices[1]
    if state.prefs.goal or first.enchant or first.effect
        or not snapshot.facts then return first end
    local selected, inferred = GearPlan.currentAutoRole(state, snapshot)
    if not statsByRole[selected] then return first end
    local tied, target = {}, nil
    for _, choice in ipairs(choices) do
        if target and choice.priority ~= tied[1].priority then break end
        local comparison = choice.gearComparison
        local samePair = not target or (comparison.worn[1] == target.worn[1]
            and comparison.retained == target.retained and comparison.inventorySlot == target.inventorySlot)
        if samePair and comparison.inventorySlot and not (choice.enchant or choice.effect)
            and GearPlan.clearCarriedGain(choice, snapshot) then
            local weight, changes, stats = statEvidence(comparison, selected, snapshot)
            if weight == 3 and stats then
                target = target or comparison
                choice.autoRoleStats, choice.gearRoleWeight, choice.changes = stats, weight, changes
                tied[#tied + 1] = choice
            end
        end
    end
    if not target then return first end
    local best, note, field = GearPlan.bestCarried(tied, 1, nil, snapshot)
    local reason = inferred and "Your committed talents favor these stats.\n" or ""
    return best, reason .. best.changes .. (note and ("\n" .. note) or ""), field
end

function GearPlan.previewGain(state, snapshot, step)
    if not GearPlan.clearCarriedGain(step, snapshot) then return end
    local role = GearPlan.currentAutoRole(state, snapshot)
    local weight, _, stats = statEvidence(step.gearComparison, role, snapshot)
    return weight == 3 and stats ~= nil
end

function GearPlan.readyRoleGain(state, snapshot, step)
    local item = step.gearComparison
    if item.setID ~= false or #item.worn ~= 1 or item.worn[1].empty
        or not app.Character.hasGeneralBagSpace(1) or not GearPlan.clearCarriedGain(step, snapshot) then return end
    local role = GearPlan.currentAutoRole(state, snapshot)
    local weight, _, stats = statEvidence(item, role, snapshot)
    return weight == 3 and stats ~= nil, stats
end

-- Each reward already passed readyRoleGain. Its comparison must remain
-- valid after any other hand-in here, without equipping or selling first.
function GearPlan.independentRewards(state, snapshot, group, runs, count)
    if not app.Character.hasGeneralBagSpace(count) or snapshot.savedSetsReadable ~= true then return end
    local saved, reserved = snapshot.savedSetItems or {}, state.prefs.materialReserve or {}
    local slots, items = {}, {}
    for _, step in ipairs(group) do
        if runs[step] then
            local item = step.gearComparison
            local worn = item.worn[1]
            local slot = app.Character.singleEquipmentSlot(item.slot)
            local _, prior = Gear.itemReference(worn.link)
            if not slot or slots[slot] or slot ~= item.inventorySlot or slot ~= worn.inventorySlot
                or worn.setID ~= false or not prior or not item.id or item.id == prior
                or items[item.id] or items[prior] or saved[item.id] or saved[prior]
                or (reserved[item.id] or 0) > 0 or (reserved[prior] or 0) > 0
                or (snapshot.questHandInItems or {})[item.id] then return end
            slots[slot], items[item.id], items[prior] = true, true, true
        end
    end
    return true
end

-- Absence of an upgrade is insufficient. Confirm a role loss with the
-- same complete stat keys and no compensating gain on the reward.
function GearPlan.wornBeatsReward(state, snapshot, item)
    if not item.ordinaryQuestGear or item.limited or item.setID ~= false or not item.inventorySlot
        or item.weaponSkill or item.replaceBoth or not item.worn or #item.worn ~= 1 then return end
    local worn = item.worn[1]
    if not worn.link or worn.empty or worn.setID ~= false or worn.inventorySlot ~= item.inventorySlot
        or worn.kind ~= item.slot or worn.incompleteStats or type(worn.stats) ~= "table"
        or type(item.stats) ~= "table" or snapshot.savedSetsReadable ~= true then return end
    local _, id = Gear.itemReference(worn.link)
    local reserved, saved = state.prefs.materialReserve or {}, snapshot.savedSetItems or {}
    if not id or saved[id] or saved[item.id] or (reserved[id] or 0) > 0 or (reserved[item.id] or 0) > 0
        or (snapshot.questHandInItems or {})[item.id] then return end
    for token in pairs(item.stats) do
        local key = app.Forever.plain(token)
        if type(key) ~= "string" or not Gear.statNames[key] or key == weaponDPSToken then return end
        local before, after = Gear.statValue(worn.stats, key), Gear.statValue(item.stats, key)
        if not before or not after or after < 0 or after > before then return end
    end
    for token in pairs(worn.stats) do
        local key = app.Forever.plain(token)
        if type(key) ~= "string" or item.stats[key] == nil then return end
    end
    return statEvidence(item, GearPlan.currentAutoRole(state, snapshot), snapshot) == -3
        and Gear.permanentEnchant(item.link) == 0 and Gear.permanentEnchant(worn.link) == 0
        and clearEffects(item.link, snapshot) and clearEffects(worn.link, snapshot)
end

function GearPlan.carriedRewardAdvantage(state, snapshot, carried, reward, travel)
    if carried.gearComparison.setID ~= false or not GearPlan.clearCarriedGain(carried, snapshot) then return end
    local ready, other = GearPlan.readyRoleGain(state, snapshot, reward)
    if not ready then return end
    local owned = carried.autoRoleStats
    local field = strongerRoleItem(carried, reward, snapshot, owned, other)
    if field then
        return Gear.statNames[field] .. " +" .. owned.deltas[field] .. " in your bags vs +" .. other.deltas[field]
            .. (travel and " from the quest. Both replace the same item." or " from the nearby quest. Both replace the same item."), field
    end
end

function GearPlan.applyListedReward(state, snapshot, step)
    local quest = app.Character.listedQuestReward(step.listedReward, snapshot)
    if not quest then return end
    local trial = { priority = step.priority, title = step.title, reason = step.reason }
    Gear.decorateQuest(trial, quest, snapshot, state.prefs)
    if not trial.gearComparison or not GearPlan.readyRoleGain(state, snapshot, trial) then return end
    for key, value in pairs(trial) do step[key] = value end
    step.travelLabel = "Claim gear upgrade"
    return true
end

-- A role gain cannot price a currency or spell. Read each reward once
-- so both passes compare the same evidence, even at a shared stop.
function GearPlan.bestReadyReward(state, snapshot, rewards, times, stops, showGain)
    if #rewards < 2 or not app.Character.hasGeneralBagSpace(1) then return end
    local selected = GearPlan.currentAutoRole(state, snapshot)
    if not statsByRole[selected] then return end
    local proofs = {}
    for _, step in ipairs(rewards) do
        local item = step.gearComparison
        if item.setID == nil or item.setID ~= rewards[1].gearComparison.setID then return end
        local weight, _, stats = statEvidence(item, selected, snapshot)
        if not stats or (times and (weight ~= 3 or item.worn[1].empty)) then return end
        if not app.Character.emptyQuestExtras(step.quest) then return end
        proofs[step] = stats
    end
    local function noWorse(a, b)
        local moneyA = stops and stops[a].total or a.gearRewardMoney
        local moneyB = stops and stops[b].total or b.gearRewardMoney
        return moneyA >= moneyB and (not times or times[a] <= times[b])
    end
    local alternative, compared
    local best, stats, index, gain = rewards[1], proofs[rewards[1]], 1
    for i = 2, #rewards do
        local candidate = rewards[i]
        local other = proofs[candidate]
        if noWorse(candidate, best) then
            local field = strongerRoleItem(candidate, best, snapshot, other, stats)
            if field then
                alternative, compared = best, stats
                best, stats, index, gain = candidate, other, i, field
            end
        end
        if not gain and noWorse(best, candidate) then
            gain = strongerRoleItem(best, candidate, snapshot, stats, other)
            if gain then alternative, compared = candidate, other end
        end
    end
    -- Beating one item does not settle a trade-off with a third.
    if gain and #rewards > 2 then
        for _, other in ipairs(rewards) do
            if other ~= best and (not noWorse(best, other)
                or not strongerRoleItem(best, other, snapshot, stats, proofs[other])) then return end
        end
    end
    if gain then
        if times or showGain then
            local note = Gear.statNames[gain] .. " +" .. stats.deltas[gain] .. " vs +" .. compared.deltas[gain]
            return index, note, alternative, gain
        end
        return index, "More " .. Gear.statNames[gain] .. " than another ready reward for the same slot here."
    end
end

function GearPlan.applyCarriedRole(step, snapshot, comparisonRole, inferred)
    local weight, changes, stats = statEvidence(step.gearComparison, comparisonRole, snapshot)
    if weight == 3 then
        step.gearRoleWeight = weight
        if stats and not step.costs and step.gearSlot == stats.slot and Gear.itemReference(step.itemLink) then
            step.autoRoleStats = stats
        end
        if step.carriedWeapon and step.fillsEmptySlot then
            step.reason = "This carried item fits an empty slot.\n" .. step.reason
        end
        if inferred then step.reason = step.reason .. "\nYour committed talents favor these stats." end
        step.reason = step.reason .. "\n" .. changes
    end
end

function GearPlan.prepare(state, snapshot, candidates, review)
    local active = state.prefs.goal == "gear"
    local saved, role, entry = profile(state, snapshot)
    if not state.prefs.goal then
        local comparisonRole, inferred = autoRole(snapshot, role, entry)
        if statsByRole[comparisonRole] then
            for _, step in ipairs(candidates) do
                local empty = step.fillsEmptySlot and step.gearComparison and step.gearComparison.simpleLimit
                    and GearPlan.clearCarriedGain(step, snapshot)
                if (empty or step.carriedStatGain) and step.gearCarried and step.gearComparison then
                    GearPlan.applyCarriedRole(step, snapshot, comparisonRole, inferred)
                end
            end
        elseif state.prefs.content ~= "pvp" then
            for _, step in ipairs(candidates) do
                step.neutralArmorStats = neutralArmorStats(state, snapshot, step)
            end
        end
    end
    if not (active or review or snapshot.insigniaAcquisition) then
        local reward, offer
        for _, step in ipairs(candidates) do
            reward = reward or step.gearRewardSlots
            offer = offer or (step.gearOffer and step.gearOffer.ready)
        end
        if not (reward and offer) then return candidates end
    end
    local focus, content = GearPlan.focus(state, snapshot), state.prefs.content
    local now = snapshot.serverTime or app.Forever.read(GetServerTime)
    now = E.integer(now) and now > 0 and now or nil
    local hidden = type(saved.hidden) == "table" and saved.hidden
    local nextExpiry
    local function suppressed(key, trackExpiry)
        local mark = hidden and hidden[key]
        if mark == true then return true end
        if not E.integer(mark) or (now and mark <= now) then return false end
        if trackExpiry and now and (not nextExpiry or mark < nextExpiry) then nextExpiry = mark end
        return true
    end
    if (review or snapshot.insigniaAcquisition) and E.value(snapshot, "undermineReals") == nil then
        local balance = app.Forever.characterCurrency(app.Pack.undermineGear.currency)
        snapshot.facts.undermineReals = E.observed(balance, "Current character Undermine Real balance", snapshot.revision)
    end
    local rows, seen, result = {}, {}, {}
    local insignia = snapshot.insigniaAcquisition
    if insignia and matches(insignia, focus, content) and not suppressed(insignia.key, true) then
        if review then
            local trinkets = {}
            for _, slot in ipairs({ "Trinket0Slot", "Trinket1Slot" }) do
                local worn = app.Character.pvpEquipmentSlot(snapshot, slot)
                trinkets[#trinkets + 1] = worn and (worn.title or (worn.empty and "Empty slot")) or "Unknown trinket"
            end
            insignia.comparison = "Trinket slots: " .. table.concat(trinkets, " / ") .. ". Choose which slot to replace."
        end
        rows[1], seen[insignia.key] = insignia, insignia
        insignia.score = insignia.owned and -10 or 30
    end
    for _, step in ipairs(candidates) do
        step.gearRoleDominated = nil
        step.gearClaimFirst = nil
        local gear = step.item and (step.goal == "gear" or step.progressionGoal == "gear" or step.goal == "sets"
            or step.goal == "tier") and not step.repair and not step.realLoot
        local key = step.gearAcquisition or step.key
        local funding = active and saved.pin ~= nil and step.gearProfileFunding == saved.pin
        local pinnedAcquisition = active and step.gearProfileTarget and key == saved.pin
        local needsCoinCheck = active and step.key == saved.pin and saved.coinTarget and not pinnedAcquisition
        local allowed = (not gear and not funding) or pinnedAcquisition
            or (not needsCoinCheck and matches(step, focus, content) and not suppressed(key, active or review))
        local auto = not active and not (step.pvpPurchase and suppressed(key, true))
        if active and allowed and saved.pin == key and step.coinQuote and saved.coinTarget == nil
            and not step.gearPlanReviewOnly then
            saved.coinTarget = step.coinQuote
            step.costs, step.vendorGearItem = nil, nil
            step.label, step.phase, step.fallback = "Check ownership", "verify", true
            step.gearOffer.status, step.gearOffer.ready = "Check ownership", false
            step.reason = "Check your bags and personal bank before buying this item."
        end
        if not step.gearPlanReviewOnly and (allowed or auto or step.key == state.pinned) then
            result[#result + 1] = step
        end
        if allowed and funding then step.gearPlanPinned = true end
        if gear and allowed and not funding then
            local existing = seen[key]
            if existing then
                if step.point and (key ~= step.key or not existing.point) then existing.action = step end
            else
                local target = step.gearTarget or step
                local row = { key = key, item = target.item, title = target.itemName or step.title, label = step.label,
                    point = step.worldPin or step.point, destination = step.destination, reason = step.gearReason or step.reason,
                    evidence = step.evidence, costs = step.costs, action = step, status = statusOf(step),
                    progress = step.pvpMilestone, activity = step.gearActivity
                        or (step.dungeonVisit and step.dungeonVisit.name),
                    offer = step.gearOffer, offerOrder = step.gearOfferOrder or 0,
                    slot = step.gearSlot or (step.gearRewardSlots and step.gearComparison.inventorySlot),
                    owned = step.gearOwned, pinnable = step.gearPinnable,
                    score = step.priority or 0 }
                if review or (active and (row.offer or statsByRole[role] or step.setItem or step.goal == "tier")) then
                    local item = step.gearComparison or (row.offer and row.offer.comparison)
                        or app.Character.reviewGear(target, snapshot)
                    GearPlan.compare(row, item, snapshot, state.prefs, role)
                end
                if active and step.phase ~= "buy" and (not step.fallback or step.setItem or step.gearCarried) then
                    step.gearRoleWeight = (step.gearRoleWeight or row.roleWeight or 0) + (row.setGain and 3 or 0)
                        - (row.setReview and 5 or 0) - (row.effectReview and 3 or 0)
                end
                if row.setReview then
                    row.status = "Review set bonus"
                elseif row.effectReview and not (row.offer and row.offer.status and not row.offer.ready) then
                    row.status = "Review item effects"
                end
                seen[key], rows[#rows + 1] = row, row
            end
            if active and saved.pin == key then step.gearPlanPinned = true end
        end
    end
    for _, row in ipairs(rows) do
        row.pinned = saved.pin == row.key
        row.score = row.score + (row.roleWeight or 0) + (row.setGain and 3 or 0)
            + (row.offer and (row.offer.ready and 3 or -2) or 0)
            - (row.setReview and 5 or 0) - (row.effectReview and 3 or 0)
    end
    if (not state.prefs.goal or active) and compareQuestRewards(rows, state, snapshot, saved) then
        local actionable = {}
        for _, step in ipairs(result) do
            if not step.gearClaimFirst then actionable[#actionable + 1] = step end
        end
        result = actionable
    end
    if review then comparePairs(rows, state, snapshot) end
    if statsByRole[role] then compareRoleOptions(rows, active) end
    table.sort(rows, function(left, right)
        if left.pinned ~= right.pinned then return left.pinned end
        if left.score ~= right.score then return left.score > right.score end
        if (left.roleDominated == true) ~= (right.roleDominated == true) then return not left.roleDominated end
        local leftReals = left.action ~= nil and left.action.setRealBoss ~= nil
        local rightReals = right.action ~= nil and right.action.setRealBoss ~= nil
        if leftReals ~= rightReals then return leftReals end
        local first, second = left.offerOrder or 0, right.offerOrder or 0
        if first ~= second then return first < second end
        return left.key < right.key
    end)
    local byActivity = {}
    local bySlot = {}
    for _, row in ipairs(rows) do
        if row.activity then
            local same = byActivity[row.activity] or {}
            same[#same + 1], byActivity[row.activity] = row, same
        end
        if row.slot and (row.offer or (row.action and row.action.gearRewardSlots)) then
            local same = bySlot[row.slot] or {}
            same[#same + 1], bySlot[row.slot] = row, same
        end
    end
    for _, same in pairs(bySlot) do
        for _, row in ipairs(same) do
            for _, other in ipairs(same) do
                if other ~= row and (other.item ~= row.item or (other.offer == nil) ~= (row.offer == nil))
                    and (not row.claimFirst or other == row.claimFirst) then
                    row.alternative = { key = other.key, title = other.title, status = other.status, offer = other.offer }
                    break
                end
            end
        end
    end
    for _, same in pairs(byActivity) do
        if #same > 1 then
            for _, row in ipairs(same) do
                local names = {}
                for _, other in ipairs(same) do
                    if other ~= row and other.item ~= row.item then names[#names + 1] = other.title end
                    if #names == 2 then break end
                end
                if #names > 0 then row.sameActivity = "Also in " .. row.activity .. " · " .. table.concat(names, " / ") end
            end
        end
    end
    local selection = E.value(snapshot, "talentPoints")
    local loadout = loadoutKey(snapshot)
    local recheckAt = nextExpiry and E.finite(snapshot.observedAt) and (snapshot.observedAt + (nextExpiry - now))
    snapshot.gearPlan = { rows = rows, role = role, focus = labels[focus], unconfirmed = loadout == "unconfirmed",
        pinned = saved.pin, active = active, talents = selection and selection.groups, fixedFocus = content == "pvp",
        recheckAt = recheckAt or nil }
    return result
end

function GearPlan.change(state, snapshot, action, key)
    local model = snapshot.gearPlan
    if E.value(snapshot, "unsafe") ~= false then return end
    local saved, _, entry = profile(state, snapshot, true)
    if action == "role" then
        entry.role = (roles[entry.role] and entry.role or 1) % #roles + 1
    elseif action == "focus" then
        local index = 1
        for i, focus in ipairs(focuses) do
            if focus == saved.focus then index = i end
        end
        repeat
            index = index % #focuses + 1
        until focuses[index] ~= "pvp" or state.prefs.content ~= "pve"
        saved.focus = focuses[index]
    elseif action == "follow" then
        state.prefs.goal = "gear"
    elseif action == "restore" then
        saved.hidden = nil
    else
        for _, row in ipairs(model and model.rows or {}) do
            if row.key == key then
                if action == "pin" then
                    if saved.pin == key then
                        saved.pin, saved.realTarget, saved.coinTarget = nil, nil, nil
                        saved.tierExchange = nil
                    elseif not row.owned and row.pinnable ~= false then
                        saved.pin = key
                        saved.realTarget = row.action and row.action.undermineQuote
                        saved.coinTarget = row.action and row.action.coinQuote
                        saved.tierExchange = nil
                    end
                elseif action == "ignore" or action == "later" then
                    if row.pinned then return end
                    local mark = true
                    if action == "later" then
                        local now = app.Forever.read(GetServerTime)
                        if not E.integer(now) or now == 0 then return end
                        mark = now + 3600
                    end
                    if type(saved.hidden) ~= "table" then saved.hidden = {} end
                    saved.hidden[key] = mark
                end
                break
            end
        end
    end
end

function GearPlan.waypoint(row)
    local point = row and row.point
    if not point or not E.point(point.map, point.x, point.y) then return end
    local command = string.format("/way #%d %.2f %.2f %s", point.map, point.x * 100, point.y * 100,
        row.destination or row.title)
    app.Guidance.diagnose(command)
end
