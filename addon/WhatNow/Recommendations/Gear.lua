local _, app = ...
local Gear = {}
app.Gear = Gear
local E = app.Evidence
local weaponDPSToken = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT"
Gear.vendorItem, Gear.questReward = {}, {}
for _, bag in ipairs(app.Pack.bagOptions) do
    if bag.vendor then Gear.vendorItem[bag.item] = true end
    if bag.quest then Gear.questReward[bag.quest] = true end
end
Gear.armorSets = {}
for _, profile in ipairs(app.Pack.dungeonSets.sets) do Gear.armorSets[profile.id] = profile end
for _, class in pairs(app.Pack.tierOne.classes) do
    for _, profile in ipairs(class.variants) do Gear.armorSets[profile.id] = profile end
end

function Gear.itemReference(link)
    if type(link) ~= "string" then return end
    local ref = link:match("|H(item:[^|]+)|h") or link:match("^(item:[%d:%-]+)$")
    if ref and #ref <= 512 and not ref:find("%c") then
        local id = ref:match("^item:(%d+):") or ref:match("^item:(%d+)$")
        if id then return ref, tonumber(id) end
    end
end

local function equipmentQuote(item, price, snapshot, source)
    local mode, faction = E.value(snapshot, "gameMode"), E.value(snapshot, "faction")
    local reference, id = Gear.itemReference(item.link)
    if id == item.id and reference and E.integer(snapshot.build) and E.integer(mode)
        and (faction == "Alliance" or faction == "Horde") then
        return {
            id = id, reference = reference, link = item.link, name = item.title, slot = item.slot, source = source,
            price = price, build = snapshot.build, mode = mode, faction = faction,
        }
    end
end

local function decorateQuestBag(step, quest, snapshot)
    if not snapshot.smallestBag then return end
    for _, bag in ipairs(app.Pack.bagOptions) do
        if bag.quest == quest.id and (quest.rewardItems or {})[bag.item] and bag.slots > snapshot.smallestBag then
            step.goal, step.priority = "gear", step.priority + 2
            step.item, step.itemName = bag.item, bag.name
            step.reason = step.reason .. " The current reward offers a " .. bag.slots
                .. "-slot general bag. Your smallest general-purpose slot holds " .. snapshot.smallestBag .. "."
            if step.label == "Do quest objectives" then step.label = "Earn bag space" end
            return true
        end
    end
end

local stats = {
    { "ITEM_MOD_STRENGTH_SHORT", "Strength" }, { "ITEM_MOD_AGILITY_SHORT", "Agility" },
    { "ITEM_MOD_STAMINA_SHORT", "Stamina" }, { "ITEM_MOD_INTELLECT_SHORT", "Intellect" },
    { "ITEM_MOD_SPIRIT_SHORT", "Spirit" },
    { "ITEM_MOD_ATTACK_POWER_SHORT", "Attack Power", guarded = true },
    { "ITEM_MOD_MELEE_ATTACK_POWER_SHORT", "Melee Attack Power", guarded = true },
    { "ITEM_MOD_RANGED_ATTACK_POWER_SHORT", "Ranged Attack Power", guarded = true },
    { "ITEM_MOD_SPELL_POWER_SHORT", "Spell Power", guarded = true },
    { "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT", "Spell Damage", guarded = true },
    { "ITEM_MOD_SPELL_HEALING_DONE_SHORT", "Spell Healing", guarded = true },
    { "ITEM_MOD_MANA_REGENERATION_SHORT", "Mana Regeneration", guarded = true },
    { "ITEM_MOD_HIT_RATING_SHORT", "Hit Rating", guarded = true },
    { "ITEM_MOD_CRIT_RATING_SHORT", "Critical Strike Rating", guarded = true },
    { "ITEM_MOD_HASTE_RATING_SHORT", "Haste Rating", guarded = true },
    { "ITEM_MOD_EXPERTISE_RATING_SHORT", "Expertise Rating", guarded = true },
    { "ITEM_MOD_HOLY_DAMAGE_DONE_SHORT", "Holy Damage", guarded = true },
    { "ITEM_MOD_FIRE_DAMAGE_DONE_SHORT", "Fire Damage", guarded = true },
    { "ITEM_MOD_NATURE_DAMAGE_DONE_SHORT", "Nature Damage", guarded = true },
    { "ITEM_MOD_FROST_DAMAGE_DONE_SHORT", "Frost Damage", guarded = true },
    { "ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT", "Shadow Damage", guarded = true },
    { "ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT", "Arcane Damage", guarded = true },
    { "RESISTANCE0_NAME", "Armor", guarded = true },
    { "ITEM_MOD_EXTRA_ARMOR_SHORT", "Bonus Armor", guarded = true },
    { "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", "Defense", guarded = true },
    { "ITEM_MOD_DODGE_RATING_SHORT", "Dodge Rating", guarded = true },
    { "ITEM_MOD_PARRY_RATING_SHORT", "Parry Rating", guarded = true },
    { "ITEM_MOD_BLOCK_RATING_SHORT", "Block Rating", guarded = true },
    { "ITEM_MOD_BLOCK_VALUE_SHORT", "Block Value", guarded = true },
    { "RESISTANCE1_NAME", "Holy Resistance", guarded = true },
    { "RESISTANCE2_NAME", "Fire Resistance", guarded = true },
    { "RESISTANCE3_NAME", "Nature Resistance", guarded = true },
    { "RESISTANCE4_NAME", "Frost Resistance", guarded = true },
    { "RESISTANCE5_NAME", "Shadow Resistance", guarded = true },
    { "RESISTANCE6_NAME", "Arcane Resistance", guarded = true },
}

Gear.statNames = {}
for _, stat in ipairs(stats) do Gear.statNames[stat[1]] = stat[2] end
Gear.statNames[weaponDPSToken] = "Listed weapon DPS"

local function statValue(attributes, key)
    if type(attributes) ~= "table" then return end
    local raw = attributes[key]
    local number = app.Forever.plain(raw)
    if E.finite(number) then return number end
    return nil, type(raw) ~= "nil"
end
Gear.statValue = statValue

local function baseStats(candidate, worn, subject)
    local translate = app.Locale.text
    local wornUnavailable = type(worn) ~= "table" and "Worn stats are unavailable."
    local summary = {}
    local paired = false
    for _, stat in ipairs(stats) do
        local before, beforeUnknown = statValue(worn, stat[1])
        local after, afterUnknown = statValue(candidate, stat[1])
        if before ~= nil and after ~= nil then
            paired = true
            if before ~= after then
                summary[#summary + 1] = translate(stat[2]) .. " " .. string.format("%+g", after - before)
            end
        elseif after ~= nil then
            summary[#summary + 1] = translate(stat[2]) .. " " .. after .. " " .. translate(subject or "carried")
        elseif before ~= nil then
            summary[#summary + 1] = translate(stat[2]) .. " " .. before .. " " .. translate("worn")
        elseif stat.guarded and (beforeUnknown or afterUnknown) then
            summary[#summary + 1] = translate(stat[2]) .. " " .. translate("unavailable")
        end
    end
    if #summary > 0 then
        local prefix = wornUnavailable and (translate(wornUnavailable) .. " ") or ""
        return prefix .. table.concat(summary, ", ") .. "."
    end
    return translate(wornUnavailable or (paired and "Compared item stats are equal." or "Item stat comparison is unavailable."))
end

local function observedStat(slot, key)
    if slot.empty then return 0 end
    return statValue(slot.stats, key)
end

local function combinedHands(main, off)
    local total, partial = {}, {}
    for _, stat in ipairs(stats) do
        local key = stat[1]
        local mainValue, mainUnknown = observedStat(main, key)
        local offValue, offUnknown = observedStat(off, key)
        if mainValue ~= nil and offValue ~= nil then
            total[key] = mainValue + offValue
        elseif stat.guarded then
            local knownValue = mainValue or offValue
            if knownValue and knownValue ~= 0 then
                local hand = mainValue and "main hand" or "off hand"
                partial[#partial + 1] = app.Locale.text(stat[2]) .. " " .. knownValue .. " " .. app.Locale.text(hand)
            elseif mainUnknown or offUnknown then
                partial[#partial + 1] = app.Locale.text(stat[2]) .. " " .. app.Locale.text("unavailable")
            end
        end
    end
    return total, partial
end

local function gainsInSlot(item, slot, requireComparable)
    if slot.limitConflict or slot.limitUnknown or slot.incompleteStats then return end
    local gains = {}
    for _, stat in ipairs(stats) do
        local before, beforeUnknown = observedStat(slot, stat[1])
        local after, afterUnknown = statValue(item.stats, stat[1])
        if before ~= nil and after ~= nil then
            if after < before then return end
            if after > before then
                gains[#gains + 1] = app.Locale.text(stat[2]) .. " " .. string.format("%+g", after - before)
            end
        elseif (requireComparable or stat.guarded)
            and (beforeUnknown or afterUnknown or (not slot.empty and (before ~= nil or after ~= nil))) then
            return
        end
    end
    if #gains > 0 then
        local prefix = slot.label and (slot.label .. "  ") or ""
        return prefix .. table.concat(gains, ", ")
    end
end

local function slotName(slot)
    return slot.title or (slot.empty and "empty") or (slot.link and "equipped item") or "unreadable"
end

function Gear.permanentEnchant(link)
    local reference = Gear.itemReference(app.Forever.plain(link))
    -- Require the separator after the enchant field. A shorthand item reference may omit it.
    local field = reference and reference:match("^item:%d+:(%d*):")
    if field == "" then return 0 end
    local id = field and tonumber(field)
    if E.integer(id) then return id end
end

local function enchantChange(link, worn, displacedOffHand)
    local before = Gear.permanentEnchant(worn.link)
    if not before or before == 0 then return end
    local after = displacedOffHand and 0 or Gear.permanentEnchant(link)
    if after == before then return end
    local target = slotName(worn)
    if after == 0 then
        return "Replacing " .. target .. " removes its permanent enchant from your equipped gear."
    elseif after == nil then
        return "Check whether the replacement preserves the permanent enchant on " .. target .. "."
    end
    return "The permanent enchant differs from the one on " .. target .. ". Compare both item tooltips."
end

local function keepReason(slot, snapshot, prefs)
    local reserved, saved = prefs.materialReserve or {}, snapshot.savedSetItems or {}
    local _, id = Gear.itemReference(slot.link)
    if E.integer(reserved[id]) and reserved[id] > 0 then
        return "You marked this item type to keep."
    elseif saved[id] then
        return "A saved equipment set uses this item type. Check which copy it uses."
    end
end

local function retentionNotes(slots, snapshot, prefs)
    local lines = {}
    for _, slot in ipairs(slots) do
        local note = keepReason(slot, snapshot, prefs)
        if note then lines[#lines + 1] = "\nKeep " .. slotName(slot) .. " if replaced. " .. note end
    end
    return table.concat(lines)
end

local function losesItemEffect(item, worn, snapshot, removed)
    if worn.empty or not worn.link then return end
    local reference = Gear.itemReference(worn.link)
    if reference and not removed and Gear.itemReference(item.link) == reference then return end
    local before = app.Character.equipmentEffects(worn.link, snapshot)
    if not before then return end
    if before.restricted then return true end
    if #before.effects == 0 then return end
    if removed or #before.effects ~= 1 or before.uses ~= 1 or not before.spell then return true end
    local after = app.Character.equipmentEffects(item.link, snapshot)
    if not after or after.restricted or after.uses ~= 1 or after.spell ~= before.spell then return true end
    for _, effect in ipairs(after.effects) do
        if effect.trigger == "use" then
            local previous = before.effects[1]
            return previous.fallback or effect.fallback or previous.text ~= effect.text
        end
    end
    return true
end

function Gear.effectReview(item, slots, snapshot)
    for index, worn in ipairs(slots) do
        if losesItemEffect(item, worn, snapshot, item.replaceBoth and index == 2) then return true end
    end
end

local function effectLines(prefix, link, snapshot)
    local report = app.Character.equipmentEffects(link, snapshot)
    if not report then return "" end
    local lines = {}
    for _, effect in ipairs(report.effects) do lines[#lines + 1] = "\n" .. prefix .. "  " .. effect.text end
    if report.restricted then lines[#lines + 1] = "\n" .. prefix .. " details incomplete." end
    return table.concat(lines)
end

local function effectDetails(item, worn, snapshot, removed)
    local text = effectLines("Equipped effect", worn.link, snapshot)
    if losesItemEffect(item, worn, snapshot, removed) then
        text = text .. "\nReview the effects on " .. slotName(worn) .. " before replacing it."
        local replacement = not removed and app.Character.equipmentEffects(item.link, snapshot)
        if not removed and not (replacement and replacement.complete and not replacement.restricted) then
            text = text .. " The replacement's full effect tooltip is unavailable."
        end
    end
    return text
end

local function canReviewBaseStatGain(item, worn, snapshot, prefs, allowNewSet)
    local keepsSets = worn.setID ~= nil and (worn.setID == item.setID
        or (allowNewSet and worn.setID == false and E.integer(item.setID)))
    if not keepsSets or snapshot.savedSetsReadable ~= true
        or keepReason(worn, snapshot, prefs) or type(worn.stats) ~= "table" then return false end
    -- Guard the whole reported table, including stats the details panel does not display.
    for token, raw in pairs(worn.stats) do
        local key = app.Forever.plain(token)
        if not (item.weaponSkill and key == weaponDPSToken) then
            local before = app.Forever.plain(raw)
            local after = type(key) == "string" and statValue(item.stats, key) or nil
            if not (E.finite(before) and after ~= nil and after >= before) then return false end
        end
    end
    for token, raw in pairs(item.stats) do
        local key = app.Forever.plain(token)
        if not (item.weaponSkill and key == weaponDPSToken)
            and (type(key) ~= "string" or not E.finite(app.Forever.plain(raw))) then return false end
    end
    return true
end

local function canReviewStatGain(item, worn, snapshot, prefs, allowNewSet)
    return canReviewBaseStatGain(item, worn, snapshot, prefs, allowNewSet)
        and not losesItemEffect(item, worn, snapshot)
end

function Gear.reviewPvPAccessory(attributes, worn, snapshot, prefs, slot)
    if type(attributes) ~= "table" then return end
    if worn.empty then
        for _, stat in ipairs(stats) do
            local amount = statValue(attributes, stat[1])
            if amount and amount > 0 then
                return "Your " .. slot.label .. " slot is empty. " .. baseStats(attributes, {}, "on this item")
            end
        end
    elseif worn.link and worn.kind == slot.kind and not enchantChange(nil, worn)
        and canReviewStatGain({ stats = attributes, setID = false }, worn, snapshot, prefs) then
        for _, stat in ipairs(stats) do
            local before, after = statValue(worn.stats, stat[1]), statValue(attributes, stat[1])
            if before and after and after > before then
                return "Compared with " .. slotName(worn) .. ", the " .. slot.noun .. " offers "
                    .. baseStats(attributes, worn.stats, "on this item")
            end
        end
    end
end

function Gear.setImpact(items, slots, snapshot)
    local changes, unknownItem, unknownWorn = {}, false, false
    for _, item in ipairs(items) do
        if item.setID then
            changes[item.setID] = (changes[item.setID] or 0) + 1
        elseif item.setID == nil then
            unknownItem = true
        end
    end
    for _, slot in ipairs(slots) do
        if slot.setID then
            changes[slot.setID] = (changes[slot.setID] or 0) - 1
        elseif not slot.empty and slot.setID == nil then
            unknownWorn = true
        end
    end
    local affected = {}
    for id, delta in pairs(changes) do
        if delta ~= 0 then affected[#affected + 1] = id end
    end
    table.sort(affected)

    local impact = { lines = {}, gains = {} }
    local lines = impact.lines
    local counts = snapshot.wornArmorSets
    for _, id in ipairs(affected) do
        local delta, profile = changes[id], Gear.armorSets[id]
        if profile then
            local before = type(counts) == "table" and (counts[id] or 0)
            local after = before and before + delta
            if not after or after < 0 or after > 8 or unknownItem or unknownWorn then
                lines[#lines + 1] = "Check current " .. profile.name .. " pieces and set bonuses."
                impact.unknown = true
                impact.reviewLoss = impact.reviewLoss or delta < 0 or unknownWorn
            else
                for _, threshold in ipairs(profile.thresholds) do
                    local bonus = " the " .. threshold .. "-piece " .. profile.name .. " bonus."
                    if before >= threshold and after < threshold then
                        lines[#lines + 1] = "Loses" .. bonus
                        impact.reviewLoss = true
                    elseif before < threshold and after >= threshold then
                        lines[#lines + 1] = "Reaches" .. bonus
                        impact.gains[id] = threshold
                    end
                end
            end
        elseif delta < 0 then
            lines[#lines + 1] = "Check the worn item's set bonus."
            impact.reviewLoss, impact.unknown = true, true
        end
    end
    return impact
end

local function setChanges(item, slots, snapshot)
    local impact = Gear.setImpact({ item }, slots, snapshot)
    local lines = impact.lines
    return #lines > 0 and ("\n" .. table.concat(lines, "\n")) or "", impact.reviewLoss, next(impact.gains) ~= nil
end

local function rewardGains(comparisons, snapshot, prefs)
    local first, description
    for _, item in ipairs(comparisons or {}) do
        local slots = item.worn
        if item.replaceBoth then
            local main, off = slots[1], slots[2]
            local total, partial = combinedHands(main, off)
            slots = { { label = "Both hands", stats = total, empty = main.empty and off.empty,
                incompleteStats = #partial > 0 } }
        end
        for _, slot in ipairs(slots) do
            local gains = gainsInSlot(item, slot)
            if gains then
                local replaced = item.replaceBoth and item.worn or { slot }
                local sets, reviewLoss = setChanges(item, replaced, snapshot)
                local enchant = enchantChange(item.link, replaced[1])
                    or (item.replaceBoth and enchantChange(item.link, replaced[2], true))
                if not reviewLoss and not enchant and not Gear.effectReview(item, replaced, snapshot) then
                    if first and first.link ~= item.link then return description, first, true end
                    if not first then
                        first = item
                        description = item.title .. "\n" .. gains .. sets .. retentionNotes(replaced, snapshot, prefs)
                    end
                    break
                end
            end
        end
    end
    return description, first
end

function Gear.decorateQuest(step, quest, snapshot, prefs)
    if quest.fixedGear or quest.choiceGear then
        step.questRewards = { fixed = quest.fixedGear, choices = quest.choiceGear }
    end
    local goal = prefs and prefs.goal
    if goal and goal ~= "gear" and goal ~= "quests" then return end
    if decorateQuestBag(step, quest, snapshot) then return end
    local fixed, fixedReward = rewardGains(quest.fixedGear, snapshot, prefs)
    local choice, choiceReward, multipleChoices = rewardGains(quest.choiceGear, snapshot, prefs)
    if not (fixed or choice) then
        if not goal and step.phase == "turnIn" and quest.requiredMoney == 0 and E.integer(quest.money)
            and quest.gearRewardSlots == 1 and quest.gearRewardChoices == 0
            and quest.fixedGear and #quest.fixedGear == 1 then
            step.fixedReplacement = quest.fixedGear[1]
        end
        return
    end
    step.goal, step.priority = "gear", step.priority + 1
    if step.label == "Do quest objectives" then step.label = fixed and "Earn quest gear" or "Seek quest gear" end
    local reward = fixedReward or (not multipleChoices and choiceReward)
    if reward then step.item, step.itemLink, step.itemName = reward.id, reward.link, reward.title end
    if reward and reward.ordinaryQuestGear and not reward.limited and quest.requiredMoney == 0
        and (fixedReward == reward or quest.gearRewardChoices == 1)
        and Gear.merchantStatGain(reward, snapshot, prefs, true) then
        step.gearComparison = reward
        step.gearRewardSlots = quest.gearRewardSlots
        step.gearRewardMoney = E.integer(quest.money) and quest.money or nil
        step.gearStatus = "Quest reward"
        step.gearActivity = quest.title
    end
    if fixed then step.reason = step.reason .. "\nFixed reward  " .. fixed end
    if multipleChoices then
        step.reason = step.reason .. "\nMore than one reward choice has a readable stat gain."
    elseif choice then
        step.reason = step.reason .. "\nReward choice  " .. choice
    end
end

local equipmentChecks = {
    skill = { "Check weapon skill", "Confirm your current training for this carried weapon." },
    ranged = { "Check ranged slot", "Verify this character's current ranged slot before comparing." },
    offHand = { "Check weapon setup", "Confirm a compatible one-handed main weapon and dual wield when the off hand is a weapon." },
    mainHand = { "Check weapon setup", "Check the current off hand and whether it can stay in the new setup." },
    itemLimit = { "Check item limit", "This setup would keep another item in the same one-item category." },
    itemLimitUnknown = { "Check item limit", "Check the retained item's limit before equipping." },
}

function Gear.equipmentDetails(item, snapshot, prefs, subject)
    local reason
    if item.replaceBoth then
        local main, off = item.worn[1], item.worn[2]
        local total, partial = combinedHands(main, off)
        reason = "Compare replacing both hands.\nMain hand  " .. slotName(main)
            .. "\nOff hand  " .. slotName(off)
            .. "\nReported stats  " .. baseStats(item.stats, total, subject)
        if #partial > 0 then
            reason = reason .. "\nSome worn totals are incomplete. " .. table.concat(partial, ", ") .. "."
        end
        reason = reason .. setChanges(item, item.worn, snapshot)
        local mainEnchant, offEnchant = enchantChange(item.link, main), enchantChange(item.link, off, true)
        if mainEnchant then reason = reason .. "\n" .. mainEnchant end
        if offEnchant then reason = reason .. "\n" .. offEnchant end
        reason = reason .. effectDetails(item, main, snapshot) .. effectDetails(item, off, snapshot, true)
    else
        local lines = {}
        for _, current in ipairs(item.worn) do
            local summary
            if current.limitConflict then
                summary = "Check the one-item limit before retaining the other item."
            elseif current.empty then
                summary = "This slot is empty. " .. baseStats(item.stats, {}, subject)
            else
                summary = baseStats(item.stats, current.stats, subject)
            end
            if current.limitUnknown then
                summary = summary .. " Check the retained item's limit before equipping."
            elseif not current.limitConflict then
                summary = summary .. setChanges(item, { current }, snapshot)
            end
            local enchant = enchantChange(item.link, current)
            if enchant then summary = summary .. "\n" .. enchant end
            summary = summary .. effectDetails(item, current, snapshot)
            lines[#lines + 1] = current.label and (current.label .. "\n" .. summary) or summary
        end
        reason = table.concat(lines, "\n\n")
        if item.retained then reason = reason .. "\nRetained " .. item.retained.label:lower() .. "  " .. slotName(item.retained) end
    end
    reason = reason .. effectLines("Candidate effect", item.link, snapshot) .. retentionNotes(item.worn, snapshot, prefs)
    if item.weaponDPS then
        reason = reason .. "\n" .. string.format("Listed weapon DPS %.1f to %.1f.", item.weaponDPS.before, item.weaponDPS.after)
    end
    if item.weaponSkill then
        reason = reason .. "\n" .. (item.weaponSkill.name or app.Locale.text("Weapon skill")) .. "  " .. item.weaponSkill.rank
    end
    return reason
end

local function comparison(state, snapshot)
    local item = snapshot.gearComparison
    local label, reason = "Check equipment", "The carried item, current slot or equip requirements could not be confirmed."
    if item and item.ambiguous then
        label = "Compare variants"
        reason = "Multiple variants are in your bags. Use /whatnow compare followed by the link to your chosen item."
    elseif item and item.check then
        label, reason = unpack(equipmentChecks[item.check])
    elseif item then
        label = item.weaponSkill and "Compare weapons" or "Compare equipment"
        reason = Gear.equipmentDetails(item, snapshot, state.prefs) .. "\nEffect strength and role-specific value are unmodeled."
        if snapshot.groupRole then reason = reason .. "\nYour planned role is " .. snapshot.groupRole .. "." end
    end
    return {
        key = "comparison:" .. state.prefs.compareItem, goal = "gear", title = item and item.title,
        item = state.prefs.compareItem, itemLink = item and item.link, itemName = item and item.title,
        label = label, priority = 4, reason = reason,
        evidence = "Current character, carried item and equipped slot",
    }
end

local function dropBag(bag, observation, smallest)
    local step = { goal = "gear", title = bag.name, item = bag.item, itemName = bag.name }
    if observation == "carried" then
        step.key, step.label, step.priority = "bag-upgrade:" .. bag.item, "Review bag upgrade", 3
        step.reason = bag.name .. " in your bags has " .. bag.slots .. " slots. Your smallest general bag slot holds "
            .. smallest .. ". Choose where to equip it."
        step.evidence = "Verified item and current bags"
    else
        step.key, step.label, step.priority = "bag-drop:" .. bag.item, "Check bag drop", 0
        step.destination, step.fallback = bag.drop.creature, true
        step.reason = "Your current target can drop the " .. bag.slots .. "-slot " .. bag.name
            .. ". Drop chance and encounter time are unknown."
        step.evidence = "Recorded Forever drop and current target"
    end
    return step
end

local function carriedEquipment(state, snapshot, candidates, reservedSlot, reviewing)
    local filled, carriedSlots = {}, {}
    local owned = snapshot.ownedVendorGear
    for _, item in ipairs(snapshot.carriedEquipment or {}) do
        local key = "carried-gear:" .. item.reference
        local saved = state.progress[key]
        local reserved = not state.prefs.goal and item.worn[1].empty
            and ((snapshot.questHandInItems or {})[item.id] or ((state.prefs.materialReserve or {})[item.id] or 0) > 0)
        if not reserved and item.slot ~= reservedSlot and (not owned or owned.item.inventorySlot ~= item.inventorySlot)
            and not state.later[key] and not (saved and (saved.client or saved.manual)) then
            local worn = item.worn[1]
            local gains = (worn.empty or worn.link) and gainsInSlot(item, worn, true)
            local sets, reviewLoss, setGain = setChanges(item, { worn }, snapshot)
            local enchant = enchantChange(item.link, worn)
            local effectReview = (gains or setGain) and losesItemEffect(item, worn, snapshot)
            local review = enchant or reviewLoss or effectReview or not gains
            local actionable = (gains or setGain) and (not review or state.prefs.goal == "gear")
            local compareSet = reviewing and Gear.armorSets[item.setID] and worn.setID ~= item.setID
            local autoGain = actionable and not state.prefs.goal and not worn.empty and not review
                and canReviewStatGain(item, worn, snapshot, state.prefs)
            local deliberate = not state.prefs.goal and not worn.empty and not autoGain and key ~= state.pinned
            if actionable and not review then carriedSlots[item.inventorySlot] = true end
            if (actionable and (not deliberate or reviewing)) or compareSet then
                if actionable and worn.empty then filled[item.inventorySlot] = true end
                local detail = worn.empty and "This carried item fits an empty slot. "
                    or "Compare with " .. slotName(worn) .. ". "
                local priority = state.prefs.goal == "gear" and (worn.empty and 4 or 2) or 1
                local label = "Review carried gear"
                if enchant then
                    label, priority = "Review enchant change", 1
                elseif effectReview then
                    label, priority = "Review item effects", 1
                elseif review then
                    label, priority = "Review set bonus", 1
                elseif autoGain then
                    label, priority = "Review stat gain", 0
                end
                local caveat = autoGain and "Review enhancements, effects and role-specific value before changing gear."
                    or "Effects and role-specific value need review."
                local reason = detail .. (gains and (gains .. ".") or "Compare the item stats.") .. sets
                    .. (enchant and ("\n" .. enchant) or "")
                    .. "\n" .. caveat .. retentionNotes(item.worn, snapshot, state.prefs)
                candidates[#candidates + 1] = {
                    key = key, goal = "gear", title = item.title,
                    label = label, priority = priority,
                    item = item.id, itemLink = item.link, itemName = item.title,
                    gearSlot = not review and item.inventorySlot or nil,
                    fillsEmptySlot = actionable and worn.empty and not review, carriedStatGain = autoGain,
                    gearCarried = true, gearComparison = item, gearPlanReviewOnly = not actionable or deliberate,
                    gearPinnable = actionable == true,
                    fallback = true, evidence = "Current carried variant and equipped slot",
                    reason = reason .. (effectReview and effectDetails(item, worn, snapshot)
                        .. effectLines("Candidate effect", item.link, snapshot) or ""),
                    gearReason = effectReview and reason or nil,
                }
            end
        end
    end
    return filled, carriedSlots
end

local function appendMerchantChoices(candidates, choices, showAlternatives, active)
    table.sort(choices, function(left, right)
        if left.priority ~= right.priority then return left.priority > right.priority end
        local leftEmpty, rightEmpty = left.gearOffer.fillsSlot == true, right.gearOffer.fillsSlot == true
        if leftEmpty ~= rightEmpty then return leftEmpty end
        if left.gearOffer.amount ~= right.gearOffer.amount then return left.gearOffer.amount < right.gearOffer.amount end
        return left.key < right.key
    end)
    for index, step in ipairs(choices) do
        step.gearOfferOrder = index
        if index == 1 or showAlternatives then
            step.gearPlanReviewOnly = step.gearPlanReviewOnly or (index > 1 and not active) or nil
            candidates[#candidates + 1] = step
        end
    end
end

local function coinBlocker(offer, snapshot, cap, cash, protected, carried)
    if carried then return "Use carried gear", "A verified carried or banked option already covers this slot." end
    if not E.integer(cap) then return "Set gear cap", "Set an equipment cap in Settings to consider this purchase." end
    if offer.price > cap then return "Above gear cap", "This exceeds your equipment cap." end
    if not E.integer(cash) then return "Check coin balance", "Your current coin balance is unavailable." end
    local available = math.max(0, cash - protected)
    if offer.price > available then
        return "Needs coin", "You need " .. (offer.price - available) .. " more copper after the reserve and committed fare."
    end
    if snapshot.gearBagSpace ~= true then return "Check bag space", "Check for room in a general bag." end
    if offer.affordable ~= true then return "Check live offer", "The game has not confirmed the purchase at this merchant." end
end

local function vendorEquipment(state, snapshot, reservedSlot, covered, candidates, showAlternatives, reviewing)
    local owned = snapshot.ownedVendorGear
    local gains = owned and gainsInSlot(owned.item, owned.item.worn[1])
    if gains then
        candidates[#candidates + 1] = {
            key = "carried-vendor-gear:" .. owned.id, goal = "gear", title = owned.item.title,
            item = owned.id, itemLink = owned.item.link, itemName = owned.item.title,
            label = "Review carried gear", priority = 3, gearSlot = owned.item.inventorySlot,
            reason = "The item is in your bags and fits an empty slot. " .. gains .. "."
                .. setChanges(owned.item, owned.item.worn, snapshot),
            evidence = "Current carried variant and confirmed empty slot",
        }
        covered[owned.item.inventorySlot] = true
        if not showAlternatives then return end
    end
    local prefs = state.prefs
    local cap, cash = prefs.gearBudget, E.value(snapshot, "cash")
    local protected = (prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    local active = prefs.goal == "gear"
    local choices, unique = {}, {}
    for _, offer in ipairs(snapshot.vendorEquipment or {}) do
        local old = unique[offer.id]
        if old == nil then
            unique[offer.id] = offer
        elseif old and old.item.link == offer.item.link and old.price == offer.price then
            if offer.affordable == true then unique[offer.id] = offer end
        else
            unique[offer.id] = false
        end
    end
    for id, offer in pairs(unique) do
        local key = "vendor-gear:" .. id
        if offer and offer.item.slot ~= reservedSlot and not state.later[key] then
            local item = offer.item
            local alreadyCovered = covered[item.inventorySlot]
            local benefit, empty
            local worn = item.worn[1]
            if worn.empty then
                local gain = gainsInSlot(item, worn)
                benefit, empty = gain and ("It fits a confirmed empty slot. " .. gain .. "."), true
            elseif active and Gear.permanentEnchant(worn.link) ~= nil then
                benefit = Gear.merchantStatGain(item, snapshot, prefs)
            end
            local effectReview = not benefit and reviewing and gainsInSlot(item, worn, true)
                and losesItemEffect(item, worn, snapshot)
            if effectReview then benefit = "Review the equipped effect before spending." end
            if benefit and (not alreadyCovered or showAlternatives) then
                local status, blocker = coinBlocker(offer, snapshot, cap, cash, protected, alreadyCovered)
                local ready = active and not blocker and not effectReview
                local quote = equipmentQuote(item, offer.price, snapshot, snapshot.gearMerchant)
                local reason = "The open merchant offers this item for " .. offer.price .. " copper. " .. benefit
                    .. (blocker and (" " .. blocker) or (ready and " This fits your gear budget and reserve." or ""))
                choices[#choices + 1] = {
                    key = key, goal = "gear", title = item.title, gearSlot = item.inventorySlot,
                    destination = snapshot.gearMerchant, item = id, itemLink = item.link, itemName = item.title,
                    label = effectReview and "Review item effects"
                        or (ready and (empty and "Buy equipment" or "Review vendor upgrade") or "Compare vendor gear"),
                    priority = ready and 3 or 1, phase = ready and "buy" or "verify",
                    gearOffer = { resource = "cash", amount = offer.price, status = ready and "Within budget" or status,
                        ready = ready, fillsSlot = empty, comparison = item },
                    costs = ready and { cash = offer.price } or nil, fallback = not ready,
                    gearPlanReviewOnly = effectReview, gearPinnable = not effectReview and quote ~= nil,
                    coinQuote = quote,
                    vendorGearItem = ready and empty and id or nil,
                    reason = reason .. " Review other effects in the game." .. setChanges(item, item.worn, snapshot),
                    evidence = "Current merchant offer, usable item and observed equipment slot",
                }
            end
        end
    end
    appendMerchantChoices(candidates, choices, showAlternatives, active)
end

function Gear.merchantStatGain(item, snapshot, prefs, allowNewSet)
    for _, worn in ipairs(item.worn) do
        if worn.empty then
            local gains = gainsInSlot(item, worn, true)
            if gains then return gains .. ".", true end
        end
    end
    for _, worn in ipairs(item.worn) do
        if worn.link and not enchantChange(item.link, worn) and canReviewStatGain(item, worn, snapshot, prefs, allowNewSet) then
            local gains = gainsInSlot(item, worn, true)
            if gains then return "Compared with " .. slotName(worn) .. ", " .. gains .. ".", false end
        end
    end
end

function Gear.questCoversOffer(reward, offer, snapshot)
    if not (reward.worn and #reward.worn == 1 and offer.worn and #offer.worn == 1)
        or reward.inventorySlot ~= offer.inventorySlot
        or reward.setID == nil or reward.setID ~= offer.setID then return end
    local before, other = reward.worn[1], offer.worn[1]
    if before.limitConflict or before.limitUnknown or other.limitConflict or other.limitUnknown then return end
    if not (before.empty and other.empty) then
        local baseline = Gear.itemReference(before.link)
        if not baseline or baseline ~= Gear.itemReference(other.link) then return end
    end
    local reference = Gear.itemReference(reward.link)
    if reference and reference == Gear.itemReference(offer.link) then return true end
    local enchant = Gear.permanentEnchant(reward.link)
    if enchant == nil or enchant ~= Gear.permanentEnchant(offer.link) then return end
    for _, item in ipairs({ reward, offer }) do
        local effects = app.Character.equipmentEffects(item.link, snapshot)
        if not effects or not effects.complete or effects.restricted or #effects.effects > 0 then return end
    end
    if type(offer.stats) ~= "table" or not next(offer.stats) then return end
    for token, value in pairs(offer.stats) do
        local key, paid = app.Forever.plain(token), app.Forever.plain(value)
        local free = type(key) == "string" and statValue(reward.stats, key)
        if not (E.finite(paid) and E.finite(free) and free >= paid) then return end
    end
    return true
end

local function bankedEquipment(state, snapshot, reservedSlot, carriedSlots)
    local best, description, empty, key
    local owned = snapshot.ownedVendorGear
    for _, item in ipairs(snapshot.bankedEquipment or {}) do
        local option = "bank-gear:" .. item.reference
        local saved = state.progress[option]
        if item.slot ~= reservedSlot and not carriedSlots[item.inventorySlot]
            and (not owned or owned.item.inventorySlot ~= item.inventorySlot)
            and not state.later[option] and not (saved and (saved.manual or saved.client)) then
            local gains, fillsSlot = Gear.merchantStatGain(item, snapshot, state.prefs)
            if gains and (not best or (fillsSlot and not empty) or (fillsSlot == empty and option < key)) then
                best, description, empty, key = item, gains, fillsSlot, option
            end
        end
    end
    if not best then return end
    local space = snapshot.bankGearRoom == true
    local location = best.bankTab and (best.bankTab .. ", slot " .. best.bankSlot .. ".") or "your open personal bank."
    return {
        key = key, goal = "gear", title = best.title, item = best.id, itemLink = best.link, itemName = best.title,
        label = space and "Withdraw equipment" or "Check bag space", destination = "Personal bank",
        priority = space and (empty and 3 or 1.5) or 0, bankedGear = true, readyBankGear = space,
        phase = "verify", fallback = true, evidence = "Current personal bank variant and equipped slot",
        reason = "The item is in " .. location .. (empty and " It fits an empty slot. " or " ") .. description
            .. (space and " Review item effects before equipping." or " Make room in a general bag to withdraw it."),
    }, empty and space and best.inventorySlot
end

local function canReviewCarriedUpgrade(state, allowPvPRole)
    if (state.prefs.content == "pvp" and not allowPvPRole) or state.undermineTarget or Gear.lootGoal(state) then return end
    local craft = state.craft
    if craft and craft.gear and not state.later[craft.key] and not (state.progress[craft.key] or {}).client then return end
    return true
end

local hunterRanged = { Bows = true, Guns = true, Crossbow = true }
local meleeClasses = { WARRIOR = true, ROGUE = true, HUNTER = true, PALADIN = true, SHAMAN = true }

function Gear.weaponAttack(item, snapshot, role)
    if not item.weaponSkill or not item.inventorySlot or not snapshot.facts then return end
    local class = E.value(snapshot, "class")
    local automatic = not role or role == "Unassigned"
    local group = automatic and snapshot.groupRole
    if group == "healer" then return end
    if item.inventorySlot == "RangedSlot" then
        if class == "HUNTER" and (role == "Ranged" or automatic) and hunterRanged[item.weaponSkill.subclass] then
            return "Hunter ranged attacks"
        end
    elseif class == "DRUID" then
        local form = snapshot.feralWeaponForm
        if form == "Cat Form" and (role == "Melee" or (automatic and group ~= "tank")) then return form end
        if (form == "Bear Form" or form == "Dire Bear Form") and (role == "Tank" or automatic) then return form end
    elseif (role == "Melee" and meleeClasses[class])
        or (automatic and group ~= "tank" and (class == "WARRIOR" or class == "ROGUE")) then
        return "Melee attacks"
    end
end

local function carriedWeapons(state, snapshot, candidates, reviewing)
    local auto = not state.prefs.goal
    if not snapshot.carriedWeapons or not canReviewCarriedUpgrade(state, auto) then return end
    local role, inferred
    if auto and snapshot.facts then
        role, inferred = app.GearPlan.currentAutoRole(state, snapshot)
    else
        role = app.GearPlan.role(state, snapshot)
    end
    local kept, questItems = state.prefs.materialReserve or {}, snapshot.questHandInItems or {}
    for _, item in ipairs(snapshot.carriedWeapons or {}) do
        local key = "carried-weapon:" .. item.reference .. ":" .. item.inventorySlot
        local saved = state.progress[key]
        local worn, dps = item.worn[1], item.weaponDPS
        local enchant = enchantChange(item.link, worn)
        if not state.later[key] and not (saved and (saved.manual or saved.client))
            and not questItems[item.id] and (kept[item.id] or 0) == 0 then
            local attack = Gear.weaponAttack(item, snapshot, role)
            local statGain = gainsInSlot(item, worn, true)
            local useful = not attack and statGain or attack and dps and dps.after >= dps.before
                and (dps.after > dps.before or statGain)
            local actionable = (not enchant or state.prefs.goal == "gear")
                and (worn.empty or (useful and canReviewStatGain(item, worn, snapshot, state.prefs)))
            if actionable or (reviewing and (statGain or dps)) then
                local priority = worn.empty and (item.inventorySlot == "MainHandSlot" and 6 or 5) or (enchant and 1 or 2.5)
                if actionable and key == state.pinned then priority = 7 end
                local label = "Compare carried weapon"
                if actionable then
                    label = enchant and "Review enchant change" or (item.weaponSkill and "Review carried weapon" or "Review off-hand")
                end
                local reason = Gear.equipmentDetails(item, snapshot, state.prefs, "on the carried item")
                if attack and not worn.empty then
                    reason = reason .. (dps and ("\nAttack context  " .. attack .. ".")
                        or "\nCheck comparable weapon DPS for this attack.")
                end
                local step = {
                    key = key, goal = "gear", title = item.title, item = item.id, itemLink = item.link, itemName = item.title,
                    label = label, priority = actionable and priority or 0, fallback = true, phase = "verify",
                    carriedWeapon = actionable and not enchant, fillsEmptySlot = actionable and worn.empty,
                    gearCarried = true, gearSlot = item.inventorySlot, gearComparison = item,
                    gearPlanReviewOnly = not actionable, gearPinnable = actionable == true,
                    reason = reason .. "\nReview weapon speed and effects before changing gear.",
                    evidence = "Exact carried variant, current weapon layout and reported item data",
                }
                -- Only a confirmed gain can displace a hand-in or enter PvP Auto.
                if auto and step.carriedWeapon and app.GearPlan.clearCarriedGain(step, snapshot) then
                    app.GearPlan.applyCarriedRole(step, snapshot, role, inferred)
                end
                if state.prefs.content ~= "pvp" or step.autoRoleStats then
                    candidates[#candidates + 1] = step
                end
            end
        end
    end
end

local function handPairStats(main, off)
    local total, restricted = {}, false
    for token, raw in pairs(main.stats) do
        local key = app.Forever.plain(token)
        if key ~= weaponDPSToken then
            local value = app.Forever.plain(raw)
            local other, unknown = statValue(off.stats, key)
            if type(key) ~= "string" or not E.finite(value) or unknown then
                restricted = true
            elseif other ~= nil then
                local combined = value + other
                if E.finite(combined) then total[key] = combined else restricted = true end
            end
        end
    end
    for token, raw in pairs(off.stats) do
        if type(app.Forever.plain(token)) ~= "string" or not E.finite(app.Forever.plain(raw)) then restricted = true end
    end
    return total, restricted
end

local function pairDominates(stats, previous)
    local gain
    for token, value in pairs(previous) do
        if not stats[token] or stats[token] < value then return false end
        gain = gain or stats[token] > value
    end
    return gain
end

local function carriedHandPair(state, snapshot, reviewing)
    local layout = snapshot.carriedHandLayout
    if not layout or not canReviewCarriedUpgrade(state) then return end
    local role = app.GearPlan.role(state, snapshot)
    local class = E.value(snapshot, "class")
    if role == "Unassigned" and snapshot.groupRole == "healer" then role = "Healer" end
    local spellRole = class and (role == "Caster" or role == "Healer")
    local worn = layout.worn
    local wornEffect
    if spellRole and worn.setID == false and type(worn.stats) == "table"
        and not keepReason(worn, snapshot, state.prefs) and Gear.permanentEnchant(worn.link) == 0 then
        wornEffect = app.Character.equipmentEffects(worn.link, snapshot)
    end
    local canSuggest = wornEffect and wornEffect.complete and not wornEffect.restricted and #wornEffect.effects == 0
    if not canSuggest and not reviewing then return end
    local kept, questItems = state.prefs.materialReserve or {}, snapshot.questHandInItems or {}
    local selected
    for _, main in ipairs(layout.main) do
        if (kept[main.id] or 0) == 0 and not questItems[main.id] then
            for _, off in ipairs(layout.off) do
                if off.id ~= main.id and (kept[off.id] or 0) == 0 and not questItems[off.id] then
                    local key = "carried-hands:" .. main.reference .. ":" .. off.reference
                    if not state.later[key] then
                        local total, restricted = handPairStats(main, off)
                        local combined = { stats = total, setID = false, weaponSkill = main.weaponSkill }
                        local ready = canSuggest and not restricted and not off.weaponSkill and main.setID == false
                            and off.setID == false and app.GearPlan.hasRoleStatGain(role, worn.stats, total)
                            and canReviewBaseStatGain(combined, worn, snapshot, state.prefs)
                        if ready then
                            local mainEffects = app.Character.equipmentEffects(main.link, snapshot)
                            local offEffects = app.Character.equipmentEffects(off.link, snapshot)
                            ready = mainEffects and mainEffects.complete and not mainEffects.restricted
                                and offEffects and offEffects.complete and not offEffects.restricted
                        end
                        if (ready or reviewing) and (not selected or (ready and not selected.ready)
                            or ((ready == true) == selected.ready and (pairDominates(total, selected.stats)
                                or (not pairDominates(selected.stats, total) and key < selected.key)))) then
                            selected = { key = key, main = main, off = off, stats = total, ready = ready == true }
                        end
                    end
                end
            end
        end
    end
    if not selected then return end
    local main, off = selected.main, selected.off
    local translate = app.Locale.text
    local note = translate("Equipped two-handed item") .. "  " .. slotName(worn)
        .. "\n" .. translate("Main hand") .. "  " .. main.title .. "\n" .. translate("Off hand") .. "  " .. off.title
        .. "\n" .. translate("Combined reported stats") .. "  " .. baseStats(selected.stats, worn.stats, "in the pair")
        .. "\nTotals use stats readable on both carried items. Weapon damage is compared in the item tooltips."
        .. "\nEquip the main-hand item before using the off hand."
    local enchant = enchantChange(main.link, worn)
    if enchant then note = note .. "\n" .. enchant end
    if worn.setID ~= false or main.setID ~= false or off.setID ~= false then
        note = note .. "\nReview the set bonuses before changing hands."
    end
    note = note .. retentionNotes({ worn }, snapshot, state.prefs) .. effectLines(translate("Equipped effect"), worn.link, snapshot)
        .. effectLines(translate("Main hand effect"), main.link, snapshot) .. effectLines(translate("Off hand effect"), off.link, snapshot)
    return {
        key = selected.key, goal = "gear", title = main.title .. " + " .. off.title, item = main.id, itemLink = main.link,
        label = "Review hand pair", priority = selected.ready and 3 or 0, fallback = true, phase = "verify",
        carriedWeapon = selected.ready, gearCarried = true, gearHandPair = true, gearSlot = "MainHandSlot",
        gearPlanReviewOnly = not selected.ready, gearPinnable = false, reason = note,
        evidence = "Two exact carried variants and the current two-handed setup",
    }
end

local function accessorySlotPriority(item, worn, retained, snapshot, prefs, reviewing)
    local _, retainedID = Gear.itemReference(retained.link)
    if item.unique and retainedID == item.id then return end
    local gains = gainsInSlot(item, worn, true)
    if worn.empty then
        if gains or item.slot == "INVTYPE_TRINKET" then return 4.5 end
    elseif gains and canReviewBaseStatGain(item, worn, snapshot, prefs) then
        if losesItemEffect(item, worn, snapshot) then
            if reviewing or prefs.goal == "gear" then return 1, nil, true end
            return
        end
        local enchant = enchantChange(item.link, worn)
        if enchant then
            if prefs.goal == "gear" then return 1, enchant end
            return
        end
        return 2.25
    end
end

local function carriedAccessory(state, snapshot, reviewing)
    if not snapshot.carriedAccessories or not canReviewCarriedUpgrade(state, not state.prefs.goal) then return end
    local choices, bestPriority = {}, nil
    local pvp = state.prefs.content == "pvp"
    local kept, questItems = state.prefs.materialReserve or {}, snapshot.questHandInItems or {}
    for _, item in ipairs(snapshot.carriedAccessories) do
        if not (questItems[item.id] or (kept[item.id] or 0) > 0) then
            for index, worn in ipairs(item.worn) do
                local key = "carried-accessory:" .. item.reference .. ":" .. index
                local saved, retained = state.progress[key], item.worn[3 - index]
                if not state.later[key] and not (saved and (saved.manual or saved.client)) then
                    local priority, enchant, effect = accessorySlotPriority(item, worn, retained, snapshot, state.prefs, reviewing)
                    -- Retain occupied alternatives until a vacancy has passed the PvP role checks.
                    if pvp and ((not worn.empty and retained.empty) or enchant or effect) then priority = nil end
                    if priority and key == state.pinned then priority = 7 end
                    if priority and (pvp or not bestPriority or priority >= bestPriority) then
                        if not pvp and priority ~= bestPriority then choices = {} end
                        bestPriority = priority
                        choices[#choices + 1] = {
                            key = key, priority = priority, source = item, itemLink = item.link, enchant = enchant, effect = effect,
                            gearComparison = { worn = { worn }, retained = retained, inventorySlot = worn.inventorySlot,
                                id = item.id, link = item.link, stats = item.stats, setID = item.setID },
                        }
                    end
                end
            end
        end
    end
    if not bestPriority then return end
    table.sort(choices, function(a, b)
        if a.priority ~= b.priority then return a.priority > b.priority end
        return a.key < b.key
    end)
    local choice, note, field = app.GearPlan.bestAccessory(state, snapshot, choices)
    if pvp and not choice.autoRoleStats then return end
    local best, bestEnchant, bestEffect = choice.source, choice.enchant, choice.effect
    local comparison = choice.gearComparison
    local bestSlot = comparison.worn[1]
    local reason = Gear.equipmentDetails(comparison, snapshot, state.prefs, "on the carried item")
    if not bestSlot.empty then
        reason = "Compare with " .. slotName(bestSlot) .. ".\n" .. reason
    elseif choice.autoRoleStats then
        reason = "This carried item fits an empty slot.\n" .. reason
    end
    if note then reason = note .. "\n" .. reason end
    return {
        key = choice.key, goal = "gear", title = best.title, item = best.id, itemLink = best.link, itemName = best.title,
        gearSlot = comparison.inventorySlot, autoRoleStats = choice.autoRoleStats, gearRoleWeight = choice.gearRoleWeight,
        advantageField = field,
        label = bestEffect and "Review item effects" or bestEnchant and "Review enchant change"
            or (choice.autoRoleStats and (best.slot == "INVTYPE_TRINKET" and "Trinket stat gain" or "Ring stat gain"))
            or (best.slot == "INVTYPE_TRINKET" and "Review carried trinket" or "Review carried ring"),
        priority = choice.priority, carriedAccessory = not (bestEnchant or bestEffect), fillsEmptySlot = bestSlot.empty,
        gearCarried = true, gearComparison = comparison, gearPlanReviewOnly = bestEffect and state.prefs.goal ~= "gear",
        gearPinnable = not bestEffect or state.prefs.goal == "gear",
        fallback = true, phase = "verify",
        reason = choice.autoRoleStats and reason or reason .. "\nReview item effects and role fit before changing gear.",
        evidence = "Exact carried variant and both current equipment slots",
    }
end

function Gear.pvpWeaponGain(item, snapshot, prefs, role)
    if snapshot.savedSetsReadable ~= true or Gear.effectReview(item, item.worn, snapshot) then return end
    for index, worn in ipairs(item.worn) do
        if not (worn.empty or (worn.link and worn.setID ~= nil and not keepReason(worn, snapshot, prefs)))
            or enchantChange(item.link, worn, item.replaceBoth and index == 2) then return end
    end
    local worn, other = item.worn[1], item.worn[2]
    if worn.empty and (not other or other.empty) then return 3, "This fits your empty " .. worn.label:lower() .. "." end
    if not worn.link then return end
    local actualLevel = app.Forever.read(C_Item and C_Item.GetDetailedItemLevelInfo, worn.link)
    local itemLevel = app.Pack.pvpWeapons.itemLevel
    local delta = E.integer(actualLevel) and itemLevel > actualLevel
    local attack, dps = Gear.weaponAttack(item, snapshot, role), item.weaponDPS
    local damageGain = dps and dps.after > dps.before
    local gains = gainsInSlot(item, worn, true)
    if worn.kind == item.slot and (not other or other.empty)
        and canReviewStatGain(item, worn, snapshot, prefs) then
        if attack and dps and dps.after >= dps.before and (damageGain or gains) then
            return 2, "Attack context  " .. attack .. "." .. (gains and (" " .. gains .. ".") or "")
        elseif not attack and (not item.weaponSkill or item.comparableWeapon) and gains then
            return 2, gains .. "."
        end
    end
    if delta or damageGain or gains then
        local reason = delta and ("Item level " .. actualLevel .. " to " .. itemLevel .. ". ")
            or gains and (gains .. ". ") or ""
        return 1, reason .. "Compare the full equipment setup."
    end
end

local function exactEquipmentQuote(target, key, snapshot, prefix)
    if type(target) ~= "table" or not E.integer(target.id) or target.id == 0
        or key ~= prefix .. target.id or not E.integer(target.price) or target.price == 0
        or type(target.slot) ~= "string" or type(target.name) ~= "string"
        or target.build ~= snapshot.build or not E.integer(target.mode) or target.mode ~= E.value(snapshot, "gameMode")
        or (target.faction ~= "Alliance" and target.faction ~= "Horde")
        or target.faction ~= E.value(snapshot, "faction") then return end
    local reference, id = Gear.itemReference(target.link)
    return id == target.id and reference == target.reference
end

function Gear.pinnedReal(state, snapshot)
    local prefs = state.prefs
    if prefs.content == "pvp" or prefs.compareItem or (prefs.goal and prefs.goal ~= "gear") then return end
    local target, key, profile = state.undermineTarget, state.pinned
    if exactEquipmentQuote(target, key, snapshot, "undermine-real:") then return target, key end
    target, key, profile = app.GearPlan.realPin(state, snapshot)
    if exactEquipmentQuote(target, key, snapshot, "undermine-real:") then return target, key, profile end
end

function Gear.pinnedCoin(state, snapshot)
    if state.prefs.goal ~= "gear" or state.prefs.compareItem then return end
    local target, key, profile = app.GearPlan.coinPin(state, snapshot)
    if exactEquipmentQuote(target, key, snapshot, "vendor-gear:") then return target, key, profile end
end

local function undermineEquipment(state, snapshot, covered, candidates, showAlternatives, reviewing)
    local best, bestGain, empty
    local pinned = Gear.pinnedReal(state, snapshot)
    local selected = snapshot.pinnedReal
    if pinned and selected and (selected.equipped or selected.carried or selected.carriedUnconfirmed
        or selected.banked or selected.bankCopies) then return end
    if not pinned then
        for _, item in ipairs(snapshot.undermineOwned or {}) do
            local gain, fillsSlot = Gear.merchantStatGain(item, snapshot, state.prefs)
            if gain and (not best or (fillsSlot and not empty) or (fillsSlot == empty and item.id < best.id)) then
                best, bestGain, empty = item, gain, fillsSlot
            end
        end
    end
    if best then
        candidates[#candidates + 1] = {
            key = "carried-real-gear:" .. best.id, goal = "gear", content = "pve", title = best.title,
            item = best.id, itemName = best.title, itemLink = best.link, label = "Review carried gear",
            gearSlot = best.inventorySlot or best.slot,
            priority = 5, merchantGearReview = true,
            reason = "The matching item is in your bags. " .. bestGain .. " Review its other effects before equipping.",
            evidence = "Current carried variant and equipped slots",
        }
        if not showAlternatives then return end
        covered[best.inventorySlot or best.slot] = true
    end

    local shop = snapshot.undermineGear
    if not shop then return end
    local vendor = app.Pack.weeklyDungeons
    local balance = E.value(snapshot, "undermineReals")
    if shop.point and not pinned then
        candidates[#candidates + 1] = {
            key = "undermine-real-vendor", goal = "gear", content = "pve", title = "Undermine equipment",
            destination = vendor.giver, point = shop.point, localRange = app.Routes.serviceRange,
            label = "Review Real gear", travelLabel = "Find Pix Xizzix", phase = "verify",
            priority = 2, fallback = true,
            reason = "Your Tarnished Undermine Reals are at their holding limit of " .. shop.cap .. ". "
                .. "Check Pix Xizzix in Booty Bay for an equipment improvement.",
            evidence = "Current character wallet and reviewed merchant location",
        }
        return
    end
    local choices, active = {}, state.prefs.goal == "gear"
    for id, offer in pairs(shop.offers or {}) do
        local key = "undermine-real:" .. id
        if offer and not state.later[key] and (not pinned
            or (offer.item.id == pinned.id and Gear.itemReference(offer.item.link) == pinned.reference)) then
            local gain, fillsSlot = Gear.merchantStatGain(offer.item, snapshot, state.prefs)
            local item = offer.item
            local slot = item.inventorySlot or item.slot
            local alreadyCovered = covered[slot]
            local effectReview = not gain and (reviewing or pinned) and Gear.effectReview(item, item.worn, snapshot)
            local ready = not (alreadyCovered or effectReview) and offer.available
                and shop.bagSpace == true and balance >= offer.price
            if (gain or effectReview) and (ready or pinned or showAlternatives) then
                local status, blocker
                if alreadyCovered then
                    status, blocker = "Use carried gear", " A verified carried or banked option already covers this slot."
                elseif balance < offer.price then
                    status, blocker = "Needs Reals", " You need " .. (offer.price - balance) .. " more Reals."
                elseif shop.bagSpace ~= true then
                    status, blocker = "Check bag space", " Check for room in a general bag."
                elseif not ready and not effectReview then
                    status, blocker = "Check live offer", " Check current stock and purchase requirements at the merchant."
                end
                choices[#choices + 1] = {
                    key = key, goal = "gear", content = "pve", title = item.title, gearSlot = slot,
                    destination = vendor.giver, item = item.id, itemName = item.title, itemLink = item.link,
                    label = effectReview and "Review item effects" or "Compare Real gear",
                    priority = ready and 4 or 1, phase = ready and "buy" or "verify",
                    fallback = not ready, merchantGearReview = ready, undermineGearOffer = ready and item or nil,
                    undermineQuote = equipmentQuote(item, offer.price, snapshot),
                    gearPlanReviewOnly = effectReview and not pinned,
                    gearOffer = { resource = "undermineReals", amount = offer.price, status = ready and "Within balance" or status,
                        ready = ready, fillsSlot = fillsSlot, comparison = item },
                    costs = ready and { undermineReals = offer.price } or nil,
                    reason = vendor.giver .. " offers this for " .. offer.price .. " Tarnished Undermine Reals. You have " .. balance
                        .. ". " .. (fillsSlot and "This fits an empty slot. " or "")
                        .. (gain or "Review the equipped effect before spending.") .. (blocker or "")
                        .. " Review its other effects before buying.",
                    evidence = "Current Pix Xizzix offer, character wallet and equipped slots",
                }
            end
        end
    end
    appendMerchantChoices(candidates, choices, showAlternatives, active)
end

local function bankedSelection(step, observed)
    if observed.banked then
        local bank = observed.banked
        local location = bank.tab and (bank.tab .. ", slot " .. bank.slot .. ".") or "your open personal bank."
        step.label, step.destination = bank.room and "Withdraw equipment" or "Check bag space", "Personal bank"
        step.gearStatus, step.gearOwned, step.itemLink = "In bank", true, bank.link
        step.reason = "Your selected item is in " .. location
            .. (bank.room and " Move it to your bags in the bank window." or " Make room in a general bag to withdraw it.")
        step.evidence = "Current personal bank and exact item variant"
    elseif observed.bankCopies then
        step.label, step.destination, step.gearStatus = "Check personal bank", "Personal bank", "Check bank"
        step.reason = "The game counts a copy of this item in your personal bank. Check its exact version in the bank window."
        step.evidence = "Character item count including personal bank"
    else
        return
    end
    return true
end

local function ownedSelection(step, state, snapshot, target, observed)
    local journal = app.Journal.entry({ title = target.name, item = target.id, label = "Acquire gear" },
        snapshot.serverTime, snapshot.dailyWindow)
    app.State.record(state, step.key .. ":acquired:" .. target.reference, "client", journal)
    if observed.carried then
        step.label, step.reason, step.itemLink = "Review carried gear", "You carry the exact upgrade you selected.", observed.carried
        step.gearStatus, step.gearOwned = "Carried", true
        step.evidence = "Exact carried item variant"
    end
end

function Gear.followPinnedReal(state, snapshot, candidates)
    local target, key, profile = Gear.pinnedReal(state, snapshot)
    local observed = snapshot.pinnedReal
    if not target or not observed then return end
    for _, candidate in ipairs(candidates) do
        if candidate.key == key and candidate.undermineQuote then
            if profile then
                profile.realTarget = candidate.undermineQuote
                candidate.gearProfileTarget = true
            else
                state.undermineTarget = candidate.undermineQuote
            end
            return
        end
    end

    local step = {
        key = key, goal = "gear", content = "pve", title = target.name, gearProfileTarget = profile ~= nil,
        item = target.id, itemName = target.name, itemLink = target.link,
        phase = "verify", priority = -2, fallback = true,
        evidence = "Chosen Pix Xizzix equipment offer",
    }
    local receiptKey = step.key .. ":acquired:" .. target.reference
    local vendor, balance = app.Pack.weeklyDungeons, E.value(snapshot, "undermineReals")
    if observed.carried or observed.equipped then
        ownedSelection(step, state, snapshot, target, observed)
        if observed.equipped then
            if profile then profile.pin, profile.realTarget = nil, nil
            else state.pinned, state.undermineTarget = nil, nil end
            return
        end
    elseif bankedSelection(step, observed) then
        candidates[#candidates + 1] = step
        return
    elseif observed.carriedUnconfirmed then
        step.label, step.gearStatus = "Check ownership", "Check ownership"
        step.reason = "Check the exact item in your bags. Its current slot is locked or could not be verified."
    elseif snapshot.undermineGear and snapshot.undermineGear.open then
        step.label, step.destination = "Check Real offer", vendor.giver
        step.gearStatus = "Check live offer"
        step.reason = "Check the current offer for " .. target.name .. " and compare it with your equipped gear."
    elseif balance == nil then
        step.label, step.reason = "Check Real balance", "Check your Tarnished Undermine Real balance in the currency window."
        step.gearStatus = "Check balance"
    elseif balance >= target.price then
        local stop = vendor.giverApproach
        step.point = app.Forever.mapPoint(stop.map, stop.x, stop.y, stop.id)
        step.label, step.destination, step.travelLabel = "Review Real offer", vendor.giver, "Find Pix Xizzix"
        step.gearStatus = "Return to Pix"
        step.flightIntent = step.point and receiptKey or nil
        step.reason = "Your " .. balance .. " Reals cover the last quote of " .. target.price
            .. ". Check the current offer and equipment comparison in Booty Bay."
    elseif observed.loot then
        step.label, step.reason, step.priority = "Loot Reals", "Your open loot window shows Tarnished Undermine Reals.", 12
        step.gearStatus = "Reals in loot"
        step.evidence = "Current dungeon loot window and wallet"
    else
        step.label = "Earn Undermine Reals"
        step.gearStatus = "Needs Reals"
        step.reason = "You have " .. balance .. " Reals and the last quote was " .. target.price
            .. ". An eligible dungeon boss or an Undermine Satchel can provide Reals."
        for _, work in ipairs(candidates) do
            local weeklyReward = work.quest and app.Quests.weeklyDungeon[work.quest] and work.phase == "turnIn" and work.point
            if not (work.conflict or work.fallback) and (weeklyReward or app.DailyReals.fundsVisit(snapshot, work)) then
                work.realFunding, work.progressionGoal = step.key, "gear"
                if profile then work.gearProfileFunding = key end
                local source = weeklyReward and "The Undermine Satchel can contain Reals."
                    or (work.setRealBoss and "This boss can help fund the selected upgrade."
                        or "Today's Real opportunity for this boss is still open. Check its loot during the visit.")
                work.reason = work.reason .. "\n\n" .. source .. " Your last quote was " .. target.price
                    .. " Reals for " .. target.name .. "."
            end
        end
    end
    candidates[#candidates + 1] = step
end

function Gear.followPinnedCoin(state, snapshot, candidates)
    local target, key, profile = Gear.pinnedCoin(state, snapshot)
    local observed = snapshot.pinnedCoin
    if not (target and observed) then return end
    if state.vendorGearItem == target.id then state.vendorGearItem = nil end
    local missing = observed.stockReadable and observed.carriedCount == 0 and not (observed.carried
        or observed.equipped or observed.banked or observed.bankCopies)
    for index = #candidates, 1, -1 do
        local candidate = candidates[index]
        if candidate.key == key then
            if missing and not candidate.gearPlanReviewOnly and candidate.coinQuote
                and candidate.coinQuote.reference == target.reference then
                profile.coinTarget = candidate.coinQuote
                candidate.gearProfileTarget, candidate.vendorGearItem = true, nil
                return
            end
            table.remove(candidates, index)
        end
    end

    local step = {
        key = key, goal = "gear", title = target.name, item = target.id, itemName = target.name, itemLink = target.link,
        phase = "verify", priority = -2, fallback = true, gearProfileTarget = true, evidence = "Chosen coin offer",
    }
    if observed.carried or observed.equipped then
        ownedSelection(step, state, snapshot, target, observed)
        if observed.equipped then
            profile.pin, profile.coinTarget = nil, nil
            return
        end
    elseif not bankedSelection(step, observed) then
        if missing then
            step.label, step.gearStatus = "Check vendor offer", "Check live offer"
            step.destination = app.Forever.name(target.source)
            step.reason = "The last quote for this item was " .. target.price
                .. " copper. Check the matching version and current terms at the vendor."
        else
            step.label, step.gearStatus = "Check ownership", "Check ownership"
            step.reason = "Confirm whether you already have the exact version of " .. target.name .. "."
        end
    end
    candidates[#candidates + 1] = step
end

local function selectedCraftReview(state, snapshot, item, candidates)
    local recipe = snapshot.selectedRecipe
    if snapshot.carried[item.id] ~= 0 or snapshot.questCoverage ~= "visible log"
        or (snapshot.questHandInItems or {})[item.id] or (snapshot.uncertainDeliveries or {})[item.id]
        or ((state.prefs.materialReserve or {})[item.id] or 0) > 0 then return end
    -- Don't compete with a free ready reward for this slot.
    for _, other in ipairs(candidates) do
        if other.phase == "turnIn" and other.gearRewardSlots and other.gearComparison
            and other.gearComparison.inventorySlot == item.inventorySlot and not other.costs
            and not (other.conflict or other.fallback or state.later[other.key]) then return end
    end
    local gains = Gear.merchantStatGain(item, snapshot, state.prefs)
    if not gains then return end
    local step = {
        key = "recipe-gear:" .. recipe.id .. ":" .. item.id, goal = "gear", title = item.title,
        item = item.id, itemName = item.title, itemLink = item.link, gearSlot = item.inventorySlot,
        gearComparison = item, craftRecipe = recipe, gearRecipeReview = true,
        label = "Review crafted upgrade", destination = item.title, priority = 2, fallback = true,
        reason = "Recipe preview  " .. gains .. " Compare the finished item before equipping it.",
        evidence = "Current learned recipe, preview and equipment",
    }
    if app.GearPlan.previewGain(state, snapshot, step) then
        return app.Professions.gearPreview(state, snapshot, step)
    end
end

local function craftEquipment(state, snapshot)
    local offer = snapshot.craftEquipment
    if not offer then return end
    local item, recipe = offer.item, offer.recipe
    local gains = gainsInSlot(item, item.worn[1])
    if not gains then return end
    if offer.owned then
        return {
            key = "carried-craft-gear:" .. recipe.output, goal = "gear", title = item.title,
            item = recipe.output, itemLink = item.link, itemName = item.title,
            label = "Review carried gear", priority = 3,
            reason = "The item is in your bags and fits an empty slot. " .. gains .. "."
                .. setChanges(item, item.worn, snapshot),
            evidence = "Current carried variant and confirmed empty slot",
        }
    end
    local ownedVendor = snapshot.ownedVendorGear
    if ownedVendor and ownedVendor.item.slot == item.slot then return end
    local craft = state.craft
    local active = craft and state.progress[craft.key]
    if craft and (craft.profession or app.Professions.stockRecipe(craft)) and not (active and active.client) then return end
    local _, missing = app.Professions.stockCosts(state, snapshot, recipe, 1)
    local ready = offer.ready and offer.bagSpace == true and missing and #missing == 0
    local reason = item.title .. " fits an empty slot. " .. gains .. ". Your learned recipe makes one."
    if ready then
        reason = reason .. " Your available materials cover the craft. Use /whatnow craft " .. recipe.id .. " 1 to plan it."
    elseif offer.bagSpace ~= true then
        reason = reason .. " Confirm space in a general bag."
    elseif missing and #missing > 0 then
        reason = reason .. " Check for more materials outside your reserved stock."
    else
        reason = reason .. " Check readiness and carried materials in your own recipe window."
    end
    return {
        key = "craft-gear:" .. recipe.output, goal = "gear", title = item.title,
        craftRecipe = recipe,
        item = recipe.output, itemLink = item.link, itemName = item.title,
        label = ready and "Review craft option" or "Check craft gear", priority = ready and 2 or 0,
        fallback = true, reason = reason .. " Review other item effects in the game."
            .. setChanges(item, item.worn, snapshot),
        evidence = "Current learned recipe, exact output and confirmed empty slot",
    }
end

local dungeonGear = app.Pack.dungeonGear
local lootProfiles = { [dungeonGear.item] = dungeonGear }
for _, profile in ipairs(dungeonGear.accessTargets or {}) do lootProfiles[profile.item] = profile end

function Gear.lootGoal(state)
    local goal = state.gearLoot
    local profile = type(goal) == "table" and lootProfiles[goal.item]
    if state.prefs.goal == "gear" and profile and (not profile.accessItem or not state.prefs.compareItem)
        and type(goal.key) == "string" and goal.key:match("^loot:%d+$") then
        local received = state.progress[goal.key]
        local equipped = state.progress[goal.key .. ":equip"]
        if not (received and received.client) or (profile.accessItem and not (equipped and equipped.client)) then
            return goal, profile
        end
    end
end

function Gear.chooseLoot(state, option)
    if option == "clear" then
        state.gearLoot = nil
        return true
    end
    local item = tonumber(option)
    local profile = lootProfiles[item]
    if not profile then return false end
    state.prefs.goal = "gear"
    if profile.accessItem then state.prefs.compareItem, state.prefs.compareRef = nil, nil end
    local current = Gear.lootGoal(state)
    if not current or current.item ~= item then
        state.serial = state.serial + 1
        state.gearLoot = { item = item, key = "loot:" .. state.serial }
    end
    return true
end

local function dungeonLoot(state, snapshot, wanted, profile)
    local observed = snapshot.gearLoot
    local access = profile.accessItem and app.Quests.weeklyEntrances[profile.instance]
    local path = access and table.concat({ access.name, profile.instance, profile.boss, profile.name }, " > ")
    if observed and observed.owned then
        app.State.record(state, wanted.key, "client", { title = profile.name, item = profile.item, action = "Item acquired" })
        if not access then return end
        if observed.equipped then
            app.State.record(state, wanted.key .. ":equip", "client",
                { title = profile.name, item = profile.item, action = "Item equipped" })
            return
        end
        return {
            key = wanted.key .. ":equip", lootTarget = wanted.key, goal = "gear", priority = 9,
            title = profile.name, item = profile.item, itemName = profile.name,
            label = "Compare chest gear", reason = "You have " .. profile.name .. ". Compare it with your equipped chest item.",
            evidence = "Observed carried item", lootPath = path,
        }
    end
    local step = {
        key = wanted.key, title = profile.name, goal = "gear", priority = 9, flightIntent = wanted.key,
        item = profile.item, itemName = profile.name,
        lootTarget = access and wanted.key, lootPath = path,
        label = "Prepare dungeon", destination = profile.instance,
        reason = profile.boss .. " can drop the " .. profile.name
            .. ". Review the route and loot with your group. Drop chance and run time are unknown.",
        evidence = "Forever encounter and current character observations",
    }
    local level = E.value(snapshot, "level")
    if profile.class and E.value(snapshot, "class") ~= profile.class then
        step.label = "Check item class"
        step.destination, step.flightIntent = nil, nil
        step.reason = "This route covers the Hunter set objective. Check your character and selected target."
    elseif not E.integer(level) then
        step.label = "Check level"
    elseif level < profile.minimumLevel then
        step.label = "Gain levels"
        step.reason = "The " .. profile.name .. " requires level " .. profile.minimumLevel .. "."
    elseif access and (state.progress[wanted.key] or {}).client then
        step.key, step.flightIntent = wanted.key .. ":equip", nil
        step.label = "Check carried gear"
        step.reason = "You previously acquired " .. profile.name .. ". Check your current carried and equipped items."
    elseif not (observed and observed.stockReadable) then
        step.label = "Check bag stock"
        step.reason = "Check your carried and equipped items for the " .. profile.name .. "."
    elseif access and not observed.hasAccess then
        step.label, step.priority, step.fallback = "Check Spire access", -1, true
        step.item, step.itemName = access.item, access.name
        step.groupAccessKey = wanted.key
        local chain = app.Quests.attunementFor(access.item, snapshot)
        step.attunement = chain and chain.id
        step.reason = "Carry the " .. access.name .. " or enter with a group that can open the Upper Spire gate. "
            .. "If someone in this group can open it, use /whatnow group access."
        if observed.needsAccess then
            step.reason = "The key is missing from your carried and equipped items. " .. step.reason
        else
            step.reason = "Your key or group access could not be confirmed. " .. step.reason
        end
    elseif observed.instance then
        step.destination = profile.boss
        if observed.targetDead == true or (observed.encounter and observed.encounter.defeated) then
            step.label = "Check loot"
            step.reason = profile.boss .. " is defeated in this visit. Check the loot for " .. profile.name
                .. ". Obtaining it needs its own confirmation."
        elseif wanted.encounterSeen and not observed.encounter then
            step.label = "Check encounter"
            step.reason = "An earlier defeat is recorded. Check the encounter and loot for this visit."
        elseif access and not (observed.inWing or observed.encounter or observed.targetDead == false) then
            step.label, step.destination = "Check dungeon wing", profile.instance
            step.reason = "Blackrock Spire has two wings. Check your group's current wing for this objective."
        else
            step.label = "Find dungeon boss"
            local size = E.value(snapshot, "groupSize")
            if E.integer(size) and size > 1 then
                step.inDungeon = true
                step.reason = "You are already inside " .. profile.instance .. ". " .. profile.boss .. " can drop the "
                    .. profile.name .. ". Time to finish and drop chance are unknown."
            else
                step.sessionWork = "dungeon"
            end
        end
    else
        step.sessionWork = "dungeon"
        if access then
            step.reason = (observed.groupAccess and "You confirmed that your current group can open the gate. "
                or "You have the Seal of Ascension. ") .. step.reason
        end
        if wanted.encounterSeen then
            step.reason = step.reason .. " A previous defeat is recorded. The item remains a separate goal."
        end
    end
    return step
end

local function repairCandidate(state, snapshot)
    local service = snapshot.repair
    if not service then return end
    local step = {
        key = "equipment:repair", goal = "gear", repair = true, title = "Broken equipment",
        destination = service.name, point = service.point, localRange = service.range,
        item = service.item, itemLink = service.itemLink, priority = 8,
        label = "Check repair cost", travelLabel = "Find repair vendor",
        evidence = "Current equipment durability", fallback = true, phase = "verify",
        reason = "An equipped item has 0 of " .. service.maximum .. " durability.",
    }
    if not service.open then
        step.reason = step.reason .. " This nearby merchant offers repairs. Open the merchant to see the current price."
        return step
    end
    local quote, cash = service.quote, E.value(snapshot, "cash")
    if not E.integer(quote) then
        step.reason = step.reason .. " Check the price in the current repair window."
        return step
    end
    step.evidence = "Current equipment durability and repair offer"
    step.reason = step.reason .. " Repair All currently costs " .. quote .. " copper for eligible items in your equipment and bags."
    local reserve = (state.prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    if quote > 0 and (not E.integer(cash) or cash - reserve < quote) then
        step.label = "Check repair budget"
        step.reason = step.reason .. " Review the coin available after your reserve and outstanding fare."
    elseif state.prefs.gearBudget and quote > state.prefs.gearBudget then
        step.label = "Check repair budget"
        step.reason = step.reason .. " The total exceeds your equipment cap."
    elseif service.ready == true then
        step.label = "Repair gear"
        if quote > 0 then step.costs = { cash = quote } end
    end
    return step
end

function Gear.candidates(state, snapshot, candidates, reviewing)
    local repair = repairCandidate(state, snapshot)
    if repair then candidates[#candidates + 1] = repair end
    if not state.prefs.compareItem and (not state.prefs.goal or state.prefs.goal == "gear") then
        local craft = snapshot.craftEquipment
        local reservedSlot = craft and craft.owned and craft.item.slot
        local wanted = state.craft
        if wanted and wanted.gear and not state.later[wanted.key] and not (state.progress[wanted.key] or {}).client then
            local recipe = app.Professions.stockRecipe(wanted)
            reservedSlot = recipe and recipe.equipmentSlot or reservedSlot
        end
        local filled, carriedSlots = carriedEquipment(state, snapshot, candidates, reservedSlot, reviewing)
        carriedWeapons(state, snapshot, candidates, reviewing)
        local pair = carriedHandPair(state, snapshot, reviewing)
        if pair then candidates[#candidates + 1] = pair end
        local accessory = carriedAccessory(state, snapshot, reviewing)
        if accessory then candidates[#candidates + 1] = accessory end
        local banked, bankSlot = bankedEquipment(state, snapshot, reservedSlot, carriedSlots)
        if banked then candidates[#candidates + 1] = banked end
        if bankSlot then filled[bankSlot] = true end
        local alternatives = reviewing or state.prefs.goal == "gear"
        for slot in pairs(filled) do carriedSlots[slot] = true end
        if snapshot.vendorEquipment or snapshot.ownedVendorGear then
            vendorEquipment(state, snapshot, reservedSlot, carriedSlots, candidates, alternatives, reviewing)
        end
        undermineEquipment(state, snapshot, carriedSlots, candidates, alternatives, reviewing)
        local preview = snapshot.selectedCraftGear
        local craftStep = preview and not carriedSlots[preview.inventorySlot]
            and selectedCraftReview(state, snapshot, preview, candidates)
        if not craftStep and craft and not filled[craft.item.inventorySlot] then
            craftStep = craftEquipment(state, snapshot)
        end
        if craftStep then candidates[#candidates + 1] = craftStep end
    end
    if state.prefs.goal ~= "gear" then return end
    local wanted, profile = Gear.lootGoal(state)
    local loot = wanted and dungeonLoot(state, snapshot, wanted, profile)
    if loot then
        local observed = snapshot.gearLoot
        if profile.accessItem and observed and observed.needsAccess and loot.attunement then
            for _, step in ipairs(candidates) do
                if step.goal == "gear" and step.attunement == loot.attunement then
                    step.lootTarget, step.lootPath, step.groupAccessKey = wanted.key, loot.lootPath, wanted.key
                end
            end
        end
        candidates[#candidates + 1] = loot
    end
    if state.prefs.compareItem then candidates[#candidates + 1] = comparison(state, snapshot) end
    if not E.integer(snapshot.smallestBag) then return end
    local cash = E.value(snapshot, "cash")
    local protected = state.prefs.cashReserve or 0
    local reserve = app.Budget.outstandingFare(state.flight)
    for _, bag in ipairs(app.Pack.bagOptions) do
        if bag.slots > snapshot.smallestBag then
            local offer = snapshot.vendor and snapshot.vendor[bag.item]
            local acquisition = (snapshot.bagAcquisitions or {})[bag.item]
            if bag.vendor and offer and E.integer(cash) and offer.price + protected + reserve <= cash then
                local cap = state.prefs.gearBudget
                local withinCap = E.integer(cap) and offer.price <= cap
                local overCap = E.integer(cap) and offer.price > cap
                candidates[#candidates + 1] = {
                    key = "vendor:" .. bag.item, goal = "gear", title = bag.name,
                    item = bag.item, itemName = bag.name,
                    label = withinCap and "Buy larger bag" or "Compare vendor bag",
                    costs = withinCap and { cash = offer.price } or nil, priority = overCap and -1 or 2,
                    reason = bag.slots .. " slots for " .. offer.price .. " copper at the open vendor. "
                        .. (withinCap and "This fits your selected gear budget."
                            or overCap and "This exceeds your selected gear budget."
                            or "Set a gear budget to consider a purchase."),
                    evidence = "Current merchant offer and bag capacity",
                }
            elseif bag.recipe and snapshot.recipes and snapshot.recipes[bag.recipe] then
                candidates[#candidates + 1] = {
                    key = "craft-option:" .. bag.item, goal = "gear", title = bag.name,
                    item = bag.item, itemName = bag.name,
                    label = "Review craft option", priority = 1,
                    reason = "Your learned " .. bag.name .. " recipe offers " .. bag.slots
                        .. " slots. Select the recipe goal to check and reserve its materials.",
                    evidence = "Current recipe and bag capacity",
                }
            elseif acquisition then
                candidates[#candidates + 1] = dropBag(bag, acquisition, snapshot.smallestBag)
            end
        end
    end
end
