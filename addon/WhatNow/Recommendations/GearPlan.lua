local _, app = ...
local GearPlan = {}
app.GearPlan = GearPlan

local E = app.Evidence
local roles = { "Unassigned", "Tank", "Healer", "Melee", "Ranged", "Caster", "Hybrid" }
local labels = { any = "Any activity", pvp = "PvP", solo = "Solo PvE", dungeon = "Group dungeons", raid = "Raids" }
local focuses = { "any", "pvp", "solo", "dungeon", "raid" }
local statsByRole = {
    Tank = { "ITEM_MOD_STAMINA_SHORT", "RESISTANCE0_NAME", "ITEM_MOD_EXTRA_ARMOR_SHORT", "ITEM_MOD_BLOCK_VALUE_SHORT" },
    Healer = { "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPIRIT_SHORT", "ITEM_MOD_SPELL_HEALING_DONE_SHORT" },
    Melee = { "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_MELEE_ATTACK_POWER_SHORT" },
    Ranged = { "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_ATTACK_POWER_SHORT", "ITEM_MOD_RANGED_ATTACK_POWER_SHORT" },
    Caster = { "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPELL_POWER_SHORT", "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT" },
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

function GearPlan.realPin(state, snapshot)
    if state.prefs.goal ~= "gear" or GearPlan.focus(state, snapshot) == "pvp" then return end
    local saved = profile(state, snapshot)
    if type(saved.realTarget) == "table" then return saved.realTarget, saved.pin, saved end
end

function GearPlan.tierPin(state, snapshot)
    if state.prefs.goal ~= "gear" or GearPlan.focus(state, snapshot) ~= "raid" then return end
    local saved = profile(state, snapshot)
    local item = type(saved.pin) == "string" and tonumber(saved.pin:match("^tier:(%d+)$"))
    if item then return item, saved end
end

local function statusOf(step)
    if step.gearStatus then return step.gearStatus end
    if step.gearOffer and step.gearOffer.status then return step.gearOffer.status end
    if step.fillsEmptySlot or step.carriedStatGain or step.carriedWeapon or step.carriedAccessory then return "Carried" end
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

local function suppressed(saved, key, now)
    local mark = type(saved.hidden) == "table" and saved.hidden[key]
    return mark == true or (E.integer(mark) and (not now or now < mark))
end

local function statEvidence(item, role)
    local stats = statsByRole[role]
    local worn = item.worn
    if not stats or not worn or #worn ~= 1 or item.check or worn[1].limitUnknown or worn[1].limitConflict then return end
    local gain, loss
    for _, token in ipairs(stats) do
        local before = worn[1].empty and 0 or app.Forever.field(worn[1].stats, token, "number")
        local after = app.Forever.field(item.stats, token, "number")
        if E.finite(before) and E.finite(after) then
            if after > before then gain = true elseif after < before then loss = true end
        end
    end
    if gain and not loss then return 3, "A reported stat improves for your selected " .. role .. " role."
    elseif loss and not gain then return -3, "A reported trade-off affects your selected " .. role .. " role." end
end

function GearPlan.compare(row, item, snapshot, prefs, role)
    if not item or not item.worn or item.check then return end
    row.comparison = app.Gear.equipmentDetails(item, snapshot, prefs)
    row.roleWeight, row.roleNote = statEvidence(item, role)
    local set = app.Gear.armorSets[item.setID]
    if set and set.thresholds[1] == 2 and type(snapshot.wornArmorSets) == "table" and #item.worn == 1 then
        local worn = item.worn[1]
        if worn.empty or worn.setID ~= nil then
            local counts = snapshot.wornArmorSets
            local losing = app.Gear.armorSets[worn.setID]
            local before = worn.setID and counts[worn.setID] or 0
            for _, threshold in ipairs(losing and losing.thresholds or {}) do
                if before == threshold and worn.setID ~= item.setID then row.preservesSet = false end
            end
            if worn.setID ~= item.setID and (counts[item.setID] or 0) < 2 and row.preservesSet ~= false then
                row.setID, row.setSlot = item.setID, item.inventorySlot
                if counts[item.setID] == 1 then row.setNote = "Equipping this piece reaches the two-piece bonus." end
            end
        end
    end
end

function GearPlan.prepare(state, snapshot, candidates, review)
    local active = state.prefs.goal == "gear"
    local saved, role = profile(state, snapshot)
    if not (active or review or snapshot.insigniaAcquisition) then return candidates end
    local focus, content = GearPlan.focus(state, snapshot), state.prefs.content
    local now = snapshot.serverTime or app.Forever.read(GetServerTime)
    snapshot.gearPlanTime = E.integer(now) and now > 0 and now or nil
    if (review or snapshot.insigniaAcquisition) and E.value(snapshot, "undermineReals") == nil then
        local balance = app.Forever.characterCurrency(app.Pack.undermineGear.currency)
        snapshot.facts.undermineReals = E.observed(balance, "Current character Undermine Real balance", snapshot.revision)
    end
    local rows, seen, result = {}, {}, {}
    local insignia = snapshot.insigniaAcquisition
    if insignia and matches(insignia, focus, content) and not suppressed(saved, insignia.key, snapshot.gearPlanTime) then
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
        local gear = step.item and (step.goal == "gear" or step.progressionGoal == "gear" or step.goal == "sets"
            or step.goal == "tier") and not step.repair and not step.realLoot
        local key = step.gearAcquisition or step.key
        local funding = active and saved.pin ~= nil and step.gearProfileFunding == saved.pin
        local pinnedAcquisition = active and step.gearProfileTarget and key == saved.pin
        local allowed = (not gear and not funding) or pinnedAcquisition
            or (matches(step, focus, content) and not suppressed(saved, key, snapshot.gearPlanTime))
        if not step.gearPlanReviewOnly and (allowed or not active or step.key == state.pinned) then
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
                    point = step.worldPin or step.point, destination = step.destination, reason = step.reason,
                    evidence = step.evidence, costs = step.costs, action = step, status = statusOf(step),
                    progress = step.pvpMilestone, activity = step.gearActivity
                        or (step.dungeonVisit and step.dungeonVisit.name),
                    offer = step.gearOffer, slot = step.gearSlot, offerOrder = step.gearOfferOrder or 0,
                    owned = step.gearOwned, pinnable = step.gearPinnable,
                    score = step.priority or 0 }
                if review or (active and (statsByRole[role] or step.setItem or step.goal == "tier")) then
                    local item = row.offer and row.offer.comparison or app.Character.reviewGear(target, snapshot)
                    GearPlan.compare(row, item, snapshot, state.prefs, role)
                end
                if active and step.phase ~= "buy" and (not step.fallback or step.setItem) then
                    step.gearRoleWeight = (row.roleWeight or 0) + (row.setNote and 3 or 0)
                        - (row.preservesSet == false and 5 or 0)
                end
                if row.preservesSet == false then row.status = "Review set bonus" end
                seen[key], rows[#rows + 1] = row, row
            end
            if active and saved.pin == key then step.gearPlanPinned = true end
        end
    end
    for _, row in ipairs(rows) do
        row.pinned = saved.pin == row.key
        row.score = row.score + (row.roleWeight or 0) + (row.setNote and 3 or 0)
            + (row.offer and (row.offer.ready and 3 or -2) or 0)
            - (row.preservesSet == false and 5 or 0)
    end
    table.sort(rows, function(left, right)
        if left.pinned ~= right.pinned then return left.pinned end
        if left.score ~= right.score then return left.score > right.score end
        local first, second = left.offerOrder or 0, right.offerOrder or 0
        if first ~= second then return first < second end
        return left.key < right.key
    end)
    local pairsBySet = {}
    local byActivity = {}
    local bySlot = {}
    for _, row in ipairs(rows) do
        if row.setID and row.setSlot and not row.setNote then
            local partner = pairsBySet[row.setID]
            if not partner then pairsBySet[row.setID] = row
            elseif partner.setSlot ~= row.setSlot then
                row.setNote = "With " .. partner.title .. ", this can reach the two-piece bonus."
                partner.setNote = "With " .. row.title .. ", this can reach the two-piece bonus."
                pairsBySet[row.setID] = nil
            end
        end
        if row.activity then
            local same = byActivity[row.activity] or {}
            same[#same + 1], byActivity[row.activity] = row, same
        end
        if row.offer and row.slot then
            local same = bySlot[row.slot] or {}
            same[#same + 1], bySlot[row.slot] = row, same
        end
    end
    for _, same in pairs(bySlot) do
        for _, row in ipairs(same) do
            for _, other in ipairs(same) do
                if other ~= row and other.item ~= row.item then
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
    snapshot.gearPlan = { rows = rows, role = role, focus = labels[focus], unconfirmed = loadout == "unconfirmed",
        pinned = saved.pin, active = active, talents = selection and selection.groups, fixedFocus = content == "pvp" }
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
                        saved.pin, saved.realTarget = nil, nil
                        saved.tierExchange = nil
                    elseif not row.owned and row.pinnable ~= false then
                        saved.pin, saved.realTarget = key, row.action and row.action.undermineQuote
                        saved.tierExchange = nil
                    end
                elseif action == "ignore" or action == "later" then
                    if row.pinned then return end
                    local expiry = snapshot.gearPlanTime and snapshot.gearPlanTime + 3600
                    if action == "later" and not expiry then return end
                    if type(saved.hidden) ~= "table" then saved.hidden = {} end
                    saved.hidden[key] = action == "ignore" or expiry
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
