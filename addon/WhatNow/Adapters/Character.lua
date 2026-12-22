local _, app = ...
local Character = {}
app.Character = Character
local E = app.Evidence
local F = app.Forever
local read, field, bagCount = F.read, F.field, F.itemCount
local study = app.Pack.legacy.study
local shaker = app.Pack.saltShaker
local skinning, mining, herbalism = app.Pack.skinning, app.Pack.mining, app.Pack.herbalism
local gatheringProfiles = {
    { catalog = skinning, items = { skinning.leather, skinning.hide } },
    { catalog = mining, items = { mining.ore, mining.crystal, mining.heavyOre } },
}
local refinedSalt = app.Professions.recipes[shaker.recipe]
local rawSalt = tonumber((next(refinedSalt.inputs)))
local roles = { tank = "tank", healer = "healer", damage = "damage" }

local function activeLoadout()
    local api = C_SpecializationInfo
    if not api then return end
    local group = read(api.GetActiveSpecGroup)
    if not E.integer(group) or group == 0 then return end
    local id = read(api.GetCombatConfigIDForSpecGroup, group)
    if not E.integer(id) or id == 0 then return { group = group } end
    local config = read(C_Traits and C_Traits.GetConfigInfo, id)
    return { group = group, config = field(config, "ID", "number") == id and id or nil }
end

local function talentPoints(api, profile, configID)
    if read(api.ConfigHasStagedChanges, configID) ~= false then return end
    local config = read(api.GetConfigInfo, configID)
    local trees = field(config, "treeIDs", "table")
    if field(config, "ID", "number") ~= configID or not trees or #trees > 8 then return end
    local matchingTree
    for _, tree in ipairs(trees) do
        if F.plain(tree) == profile.tree then matchingTree = tree end
    end
    if not matchingTree then return end

    local nativeGroups = read(api.GetGroupDisplayInfoByTreeID, profile.tree)
    if type(nativeGroups) ~= "table" or #nativeGroups ~= #profile.groups then return end
    local groupIDs, rows = {}, {}
    for index, expected in ipairs(profile.groups) do
        local native = F.plain(nativeGroups[index])
        local displayName = F.name(field(native, "displayName", "string"))
        if not displayName or field(native, "treeID", "number") ~= profile.tree
            or field(native, "groupID", "number") ~= expected.id or field(native, "skillLineID", "number") ~= expected.skill
            or field(native, "orderIndex", "number") ~= index - 1 then return end
        groupIDs[index] = expected.id
        rows[expected.id] = { name = displayName, sets = expected.sets, skill = expected.skill }
    end

    local spent = read(api.GetGroupCurrencyInfo, configID, groupIDs)
    if type(spent) ~= "table" or #spent ~= #groupIDs then return end
    for _, observed in ipairs(spent) do
        local id = field(observed, "traitNodeGroupID", "number")
        local currencies = field(observed, "currencyInfos", "table")
        local points = currencies and #currencies == 1 and field(currencies[1], "spent", "number")
        local row = rows[id]
        if not (row and row.points == nil and E.integer(points) and points >= 0 and points <= 100) then return end
        row.points = points
    end
    local ordered, total, top = {}, 0, nil
    for _, id in ipairs(groupIDs) do
        local row = rows[id]
        if row.points == nil then return end
        ordered[#ordered + 1] = row
        total = total + row.points
        if not top or row.points > top.points then top = row end
    end
    return { groups = ordered, dominant = top.points >= 26 and top.points * 2 > total and top or nil }
end

function Character.captureTalentProfile(snapshot)
    local profile = app.Pack.classTalents.classes[E.value(snapshot, "class")]
    local loadout = E.value(snapshot, "loadout")
    local api = C_Traits
    if not (profile and loadout and loadout.config and api) then return end
    local points = talentPoints(api, profile, loadout.config)
    snapshot.facts.talentPoints = E.observed(points, "Current committed Camelot talent group currency", snapshot.revision)
end

local function learnedSpell(spell, includeFlyouts)
    local bank = Enum and Enum.SpellBookSpellBank and F.plain(Enum.SpellBookSpellBank.Player)
    local book = C_SpellBook
    if not book or not E.integer(bank) then return end
    local known = read(book.IsSpellKnown, spell, bank)
    if known == false then return false end
    local inBook = read(book.IsSpellInSpellBook, spell, bank, false)
    if known == true and inBook ~= true and includeFlyouts then
        local slot, slotBank = read(book.FindSpellBookSlotForSpell, spell, false, true, false, false)
        if E.integer(slot) and slot > 0 and slotBank == bank then return true end
    end
    if inBook == false then return false end
    if known == true and inBook == true then return true end
end

local function spellCooldownClear(spell)
    local cooldown = read(C_Spell and C_Spell.GetSpellCooldown, spell)
    local enabled = field(cooldown, "isEnabled", "boolean")
    local active = field(cooldown, "isActive", "boolean")
    if enabled == false or active == true then return false, cooldown end
    if enabled == true and active == false and field(cooldown, "startTime", "number") == 0
        and field(cooldown, "duration", "number") == 0 then return true, cooldown end
end

local function astralRecall()
    local spell = app.Pack.astralRecall.spell
    local learned = learnedSpell(spell)
    if learned == nil then return end
    if not learned then return { learned = false, ready = false } end

    local result = { learned = true }
    local usable = read(C_Spell and C_Spell.IsSpellUsable, spell)
    local form = read(GetShapeshiftForm)
    local ready = spellCooldownClear(spell)
    if usable == false or ready == false or (E.integer(form) and form > 0) then
        result.ready = false
    elseif usable == true and form == 0 and ready then
        result.ready = true
    end
    return result
end

local function crossMapGoal(snapshot, goal, class)
    local position = E.value(snapshot, "position")
    return goal and goal.frame == nil and position and position.map ~= goal.map and E.value(snapshot, "class") == class
end

local function teleportState(spell, includeFlyouts)
    local castingName, _, _, _, _, _, _, _, castingID = read(UnitCastingInfo, "player")
    if castingID == spell then return "casting" end
    if castingName or learnedSpell(spell, includeFlyouts) ~= true or spellCooldownClear(spell) ~= true then return end
    local usable, lacksPower = read(C_Spell and C_Spell.IsSpellUsable, spell)
    if usable == true and lacksPower == false then return "ready" end
end

function Character.captureMageTeleport(snapshot, state, goal)
    local profile = app.Pack.mageTeleports
    if not crossMapGoal(snapshot, goal, profile.class) then return end

    local faction, level = E.value(snapshot, "faction"), E.value(snapshot, "level")
    local city
    for _, destination in ipairs(profile.destinations) do
        if destination.map == goal.map and destination.faction == faction then
            city = destination
            break
        end
    end
    if not city or not E.integer(level) or level < city.level then return end

    local activity = teleportState(city.spell, true)
    if activity == "casting" then
        snapshot.mageTeleport = { city = city, casting = true }
        return
    end
    if activity ~= "ready" then return end

    local casts = read(C_Spell and C_Spell.GetSpellCastCount, city.spell)
    local carried = bagCount(profile.reagent)
    local protected = (state.prefs.materialReserve or {})[profile.reagent] or 0
    if E.integer(casts) and casts > 0
        and E.integer(carried) and carried - protected >= profile.reagentCount then
        snapshot.mageTeleport = { city = city, runes = carried - protected }
    end
end

function Character.captureDruidTeleport(snapshot, goal)
    local profile = app.Pack.druidTeleport
    local level = E.value(snapshot, "level")
    if not crossMapGoal(snapshot, goal, profile.class) or goal.map ~= profile.map
        or not E.integer(level) or level < profile.level then return end
    local activity = teleportState(profile.spell)
    if activity == "casting" then
        snapshot.druidTeleport = { destination = profile, casting = true }
    elseif activity == "ready" and read(GetShapeshiftForm) == 0 then
        snapshot.druidTeleport = { destination = profile }
    end
end

local function professionSlot(index)
    -- GetProfessions uses nil for an empty slot. An unreadable index stays unknown.
    if type(index) == "nil" then return false end
    index = F.plain(index)
    if not E.integer(index) or index < 1 then return end
    local title, texture, rank, cap, _, _, lineID, modifier, _, _, baseName = read(GetProfessionInfo, index)
    title = F.name(title)
    if title and E.integer(lineID) and lineID > 0 and E.integer(rank) and E.integer(cap) and cap > 0 and rank <= cap then
        return { title = title, name = F.name(baseName) or title, rank = rank, cap = cap, id = lineID,
            texture = E.integer(texture) and texture > 0 and texture or nil,
            modifier = E.integer(modifier) and modifier or nil }
    end
end

local function professionSlots(ok, ...)
    if not ok then return end
    local slots = {}
    for slot = 1, math.min(7, select("#", ...)) do
        slots[slot] = professionSlot(select(slot, ...))
    end
    if slots[1] and slots[2] and slots[1].id == slots[2].id then slots[2] = nil end
    return slots
end

function Character.professionSlots()
    if type(GetProfessions) == "function" then return professionSlots(pcall(GetProfessions)) end
end

function Character.gatheringTool(catalog)
    if not catalog.tools then return true end
    local readable = true
    for _, tool in ipairs(catalog.tools) do
        local count = bagCount(tool)
        if E.integer(count) then
            if count > 0 then return true end
        else
            readable = false
        end
    end
    if readable then return false end
end

function Character.gatheringRank(slots, catalog)
    for _, skill in pairs(slots) do
        if skill and skill.id == catalog.skill and Character.gatheringTool(catalog) then return skill.rank end
    end
end

function Character.saltCast(snapshot, context, event, castID, spell)
    if spell ~= shaker.recipe or type(castID) ~= "string" or castID == "" then return end
    local attempt = context.saltCast
    local now = read(GetTime)
    if not E.finite(now) then return end
    if event == "UNIT_SPELLCAST_START" then
        if attempt and attempt.id == castID then return true end
        local observed = snapshot.recipes and snapshot.recipes[refinedSalt.id]
        local input, output = bagCount(rawSalt), bagCount(refinedSalt.output)
        if observed and observed.cooldown == 0 and E.integer(input) and input > 0 and E.integer(output) then
            context.saltCast = { id = castID, started = now, expiresAt = now + shaker.castSeconds + 5,
                input = input, output = output }
            return true
        end
    elseif attempt and attempt.id == castID and now >= attempt.started and now < attempt.expiresAt then
        if event == "UNIT_SPELLCAST_SUCCEEDED" and not attempt.succeeded then
            local server = read(GetServerTime)
            if E.integer(server) and server > 0 then
                attempt.succeeded, attempt.server, attempt.expiresAt = now, server, now + 5
            end
        elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED"
            or event == "UNIT_SPELLCAST_FAILED_QUIET" then
            context.saltCast = nil
        end
        return true
    end
end

local function confirmSalt(snapshot, state, context, now, start, duration)
    local attempt = context.saltCast
    if not attempt then return end
    if now >= attempt.expiresAt or now < attempt.started then
        context.saltCast = nil
        return
    end
    if not attempt.succeeded then return end
    if duration == shaker.cooldownHours * 3600 and start >= attempt.started - 1
        and bagCount(rawSalt) == attempt.input - 1 and bagCount(refinedSalt.output) == attempt.output + 1 then
        local receipt = app.Journal.entry({ title = refinedSalt.name, label = "Refined salt", item = refinedSalt.output },
            attempt.server, snapshot.dailyWindow)
        app.State.record(state, "salt-shaker:" .. attempt.server, "client", receipt)
        context.saltCast = nil
        state.later["review-salt"] = nil
        if state.pinned == "review-salt" then state.pinned = nil end
    else
        local retry = attempt.succeeded + 2
        snapshot.saltRecheckAt = now < retry and retry or attempt.expiresAt
    end
end

local function captureSalt(snapshot, state, context, activeCraft)
    local prefs, now = state.prefs, snapshot.observedAt
    local target = activeCraft and app.Professions.stockRecipe(state.craft, snapshot.nativeRecipe)
    local review = not activeCraft and (not prefs.goal or prefs.goal == "gold"
        or (prefs.goal == "professions" and not prefs.professionFocus))
    local relevant = prefs.content ~= "pvp" and (review or context.craftRequest
        or (target and (target == refinedSalt or target.inputs[tostring(refinedSalt.output)])))
    if not (relevant or context.saltCast) or not E.finite(now) or read(IsInInstance) ~= false then return end
    local count = bagCount(shaker.item)
    if not E.integer(count) or count == 0 then return end
    local trained
    for _, skill in pairs(snapshot.professionSlots or Character.professionSlots() or {}) do
        if skill and skill.id == refinedSalt.profession and skill.rank >= shaker.minimumSkill then trained = true end
    end
    local api = C_Item
    local _, spell = read(api and api.GetItemSpell, shaker.item)
    if not trained or spell ~= refinedSalt.id then return end
    local observed = {}
    local start, duration, enabled = read(api.GetItemCooldown, shaker.item)
    if enabled == true and E.finite(start) and start <= now and E.finite(duration)
        and duration >= 0 and duration <= shaker.cooldownHours * 3600 then
        local readyAt = start + duration
        observed.cooldown = math.max(0, readyAt - now)
        if observed.cooldown > 0 then snapshot.saltRecheckAt = readyAt end
        confirmSalt(snapshot, state, context, now, start, duration)
        observed.ready = observed.cooldown == 0 and not context.saltCast and read(api.IsUsableItem, shaker.item) == true
            and not read(UnitCastingInfo, "player") and not read(UnitChannelInfo, "player")
    else
        confirmSalt(snapshot, state, context, now)
    end
    if not relevant then return end
    snapshot.recipes = snapshot.recipes or {}
    snapshot.recipes[refinedSalt.id] = observed
    snapshot.reviewSalt = review and observed.ready
end

local function studyOutcome(slots)
    if not slots then return end
    local lowest, tied, capped, learned = nil, false, false, 0
    local seen = {}
    -- Camelot exposes the two primary and three secondary professions in its first five slots.
    for index = 1, 5 do
        local slot = slots[index]
        if slot == nil then return end
        if slot then
            if slot.rank < 1 or slot.rank > study.maxSkill or seen[slot.id] then return end
            seen[slot.id], learned = true, learned + 1
            if not lowest or slot.rank < lowest.rank then
                lowest, tied, capped = slot, false, slot.rank == slot.cap
            elseif slot.rank == lowest.rank then
                tied, capped = true, capped or slot.rank == slot.cap
            end
        end
    end
    if not lowest then return end
    if lowest.rank == study.maxSkill then
        if learned == 5 and Character.hasGeneralBagSpace() then return { essences = true } end
    elseif not capped then
        return { skill = lowest, tied = tied }
    end
end

local function captureStudy(snapshot, state, context)
    local prefs, cast = state.prefs, context.studyCast
    local relevant = prefs.content ~= "pvp" and (not prefs.goal or prefs.goal == "professions" or prefs.goal == "gold")
    if not (relevant or cast) or read(C_GameRules and C_GameRules.IsHardcoreActive) ~= false
        or read(IsInInstance) ~= false or learnedSpell(study.spell) ~= true then return end
    snapshot.studyLearned = true
    local ready, cooldown = spellCooldownClear(study.spell)
    local now = snapshot.observedAt
    local start = field(cooldown, "startTime", "number")
    local duration = field(cooldown, "duration", "number")
    local active = field(cooldown, "isEnabled", "boolean") == true and field(cooldown, "isActive", "boolean") == true
        and E.finite(start) and start > 0 and E.finite(duration) and duration > 0
    if active and E.finite(now) and start <= now and start + duration > now
        and field(cooldown, "modRate", "number") == 1 then
        snapshot.studyRecheckAt = start + duration + 1
    end
    if cast then
        if E.finite(now) and now >= cast.clock and now < cast.expiresAt then
            if active and duration == study.cooldownSeconds and start >= cast.clock - 2 and start <= now then
                local receipt = app.Journal.entry({ title = "Dedicated Study", label = "Used Dedicated Study" },
                    cast.server, snapshot.dailyWindow)
                app.State.record(state, "dedicated-study:" .. cast.server, "client", receipt)
                state.later["dedicated-study"] = nil
                if state.pinned == "dedicated-study" then state.pinned = nil end
                context.studyCast = nil
            else
                local confirmation = cast.clock + 2
                snapshot.studyRecheckAt = now < confirmation and confirmation or cast.expiresAt
            end
            return
        end
        context.studyCast = nil
    end
    if not relevant or ready ~= true then return end
    local api = C_Spell
    local info = read(api and api.GetSpellInfo, study.spell)
    local milliseconds = field(info, "castTime", "number")
    if field(info, "spellID", "number") ~= study.spell or not E.integer(milliseconds) or milliseconds == 0 then return end
    local outcome = studyOutcome(snapshot.professionSlots or Character.professionSlots())
    if not outcome or (prefs.goal == "gold" and not outcome.essences) then return end
    local casting, _, _, _, _, _, _, _, castingID = read(UnitCastingInfo, "player")
    if casting and castingID ~= study.spell then return end
    if castingID ~= study.spell then
        local usable, lacksPower = read(api.IsSpellUsable, study.spell)
        if usable ~= true or lacksPower ~= false or read(UnitChannelInfo, "player") then return end
    end
    outcome.seconds, outcome.texture = math.ceil(milliseconds / 1000), field(info, "iconID", "number")
    outcome.casting = castingID == study.spell
    snapshot.study = outcome
end

function Character.trainerOffer(choice)
    local pet = Enum and Enum.TrainerType and F.plain(Enum.TrainerType.Pet)
    local kind = read(C_Trainer and C_Trainer.GetTrainerType)
    if not E.integer(pet) or not E.integer(kind) or kind == pet then return end
    local index = read(GetTrainerServiceStepIndex)
    local count = read(GetNumTrainerServices)
    if not E.integer(index) or index < 1 or not E.integer(count) or index > count then return end
    local service, status = read(GetTrainerServiceInfo, index)
    if not F.name(service) or (status ~= "available" and status ~= "unavailable") then return end
    local line = read(GetTrainerServiceSkillLine, index)
    if not F.name(line) or (choice and line ~= choice.name) then return end
    local cost, opensPrimary = read(GetTrainerServiceCost, index)
    if E.integer(cost) and type(opensPrimary) == "boolean" then
        return { cost = cost, line = line, opensPrimary = opensPrimary, unavailable = status ~= "available" }
    end
end

local function professionContext(snapshot, state, context)
    local prefs = state.prefs
    snapshot.professionSlots = Character.professionSlots()
    local locale = read(GetLocale)
    snapshot.englishProfessionNames = locale == "enUS" or locale == "enGB"
    local choice = app.Professions.skillChoice(state) or (prefs.professionFocus and app.Pack.professionChoices[prefs.professionFocus])
    if context.trainer and snapshot.englishProfessionNames then
        if not prefs.goal then
            snapshot.rankOffer = Character.trainerOffer()
        elseif choice then
            snapshot.training = Character.trainerOffer(choice)
        end
    end
end

local function recipeRequirements(api, id, requiredKind, toolCount)
    local requirements = read(api.GetRecipeRequirements, id)
    local kinds = Enum and F.plain(Enum.RecipeRequirementType)
    local expected = requiredKind and field(kinds, requiredKind, "number")
    local toolKind = toolCount and field(kinds, "Totem", "number")
    if type(requirements) ~= "table" or #requirements > 10 or (requiredKind and not E.integer(expected))
        or (toolCount and not E.integer(toolKind)) then return end
    local found, allMet, missing = requiredKind == nil, true
    local tools, seen = 0, toolCount and {}
    for _, requirement in ipairs(requirements) do
        requirement = F.plain(requirement)
        local kind = field(requirement, "type", "number")
        local met = field(requirement, "met", "boolean")
        if not E.integer(kind) or met == nil then return end
        if kind == expected then found = true end
        if not met and not missing then missing = F.name(field(requirement, "name", "string")) end
        if toolCount and kind == toolKind then
            local name = F.name(field(requirement, "name", "string"))
            if not name or seen[name] then return end
            seen[name], tools = true, tools + 1
        end
        allMet = allMet and met
    end
    if found and (not toolCount or tools >= toolCount) then return allMet, missing end
end

local function recipeCooldown(api, id)
    -- A successful nil remaining time differs from an unavailable or restricted read.
    if type(api.GetRecipeCooldown) ~= "function" then return end
    local ok, remaining, daily, charges, maximum = pcall(api.GetRecipeCooldown, id)
    if not ok or (issecretvalue and (issecretvalue(remaining) or issecretvalue(daily)
        or issecretvalue(charges) or issecretvalue(maximum))) then return end
    if daily ~= nil and type(daily) ~= "boolean" then return end
    if remaining == nil then remaining = 0 end
    if E.finite(remaining) and remaining >= 0 then return remaining, daily, charges, maximum end
end

local function recipeInputs(scheme, ordinary)
    local slots = field(scheme, "reagentSlotSchematics", "table")
    if not slots or #slots > 10 then return end
    local basic = field(Enum and F.plain(Enum.CraftingReagentType), "Basic", "number")
    local itemSlot = field(Enum and F.plain(Enum.TradeskillSlotDataType), "Reagent", "number")
    if ordinary and (#slots == 0 or not basic or not itemSlot) then return end
    local requirements = {}
    for index = 1, #slots do
        local slot = F.plain(slots[index])
        local reagents = field(slot, "reagents", "table")
        if not reagents or #reagents ~= 1 or field(slot, "required", "boolean") ~= true then return end
        local reagent = F.plain(reagents[1])
        local id = field(reagent, "itemID", "number")
        local count = field(slot, "quantityRequired", "number")
        if not E.integer(id) or id == 0 or not E.integer(count) or count < 1 then return end
        if ordinary then
            local quantities = field(slot, "variableQuantities", "table")
            if field(slot, "reagentType", "number") ~= basic or field(slot, "dataSlotType", "number") ~= itemSlot
                or field(slot, "hiddenInCraftingForm", "boolean") ~= false or not quantities or next(quantities)
                or type(reagent.currencyID) ~= "nil" then return end
        end
        local key = tostring(id)
        requirements[key] = (requirements[key] or 0) + count
    end
    return requirements
end

local function recipeSkillColor(info, requireSkillUp)
    local canSkillUp = field(info, "canSkillUp", "boolean")
    if canSkillUp == false or (requireSkillUp and canSkillUp ~= true) then return end
    local difficulty = field(info, "relativeDifficulty", "number")
    if difficulty == nil then return end
    local colors = F.plain(Enum and Enum.TradeskillRelativeDifficulty)
    if difficulty == field(colors, "Optimal", "number") then return "Orange" end
    if difficulty == field(colors, "Medium", "number") then return "Yellow" end
    if difficulty == field(colors, "Easy", "number") then return "Green" end
end

local function checkedSchematic(api, recipe, profession)
    if recipe.profession and recipe.profession ~= profession then return end
    if read(api.IsRecipeInSkillLine, recipe.id, profession) ~= true then return end
    local info = read(api.GetRecipeInfo, recipe.id)
    local disabled = field(info, "disabled", "boolean")
    if field(info, "learned", "boolean") ~= true or disabled == nil or (disabled and not recipe.station) then return end
    local scheme = read(api.GetRecipeSchematic, recipe.id, false)
    local amount = recipe.outputPerCraft or 1
    if field(scheme, "outputItemID", "number") ~= recipe.output
        or field(scheme, "quantityMin", "number") ~= amount or field(scheme, "quantityMax", "number") ~= amount then return end
    local requirements = recipeInputs(scheme)
    if not requirements then return end
    for id, count in pairs(recipe.inputs) do
        if count ~= requirements[id] then return end
        requirements[id] = nil
    end
    if next(requirements) then return end
    local result = { ready = not disabled and field(info, "craftable", "boolean") == true,
        skillColor = not disabled and recipeSkillColor(info, true) or nil }
    if recipe.rollingCooldown then
        local remaining, daily = recipeCooldown(api, recipe.id)
        result.cooldown = not daily and remaining or nil
        result.ready = result.ready and result.cooldown == 0
    end
    if recipe.station or app.Professions.transmutes[recipe.id] then
        result.requirements = recipeRequirements(api, recipe.id, recipe.station and "SpellFocus" or "Totem",
            recipe.tools and #recipe.tools)
        result.ready = result.ready and result.requirements == true
    end
    return result
end

local function selectedRecipeID()
    local page = field(F.plain(ProfessionsFrame), "CraftingPage", "table")
    local form = field(page, "SchematicForm", "table")
    if read(field(form, "IsVisible", "function"), form) ~= true then return end
    local transaction = read(field(form, "GetTransaction", "function"), form)
    if read(field(transaction, "IsRecraft", "function"), transaction) ~= false then return end
    local id = field(read(field(form, "GetRecipeInfo", "function"), form), "recipeID", "number")
    if E.integer(id) and id > 0 then return id, transaction, form end
end

Character.selectedRecipe = selectedRecipeID

local function selectedRecipe(api, profession, id, info, skillLine, unlearned, allowBase, showBlocked, allowEnchant, requiredKind)
    if read(api.IsRecipeInSkillLine, id, skillLine or profession) ~= true
        and not (allowBase and read(api.IsRecipeInSkillLine, id, profession) == true) then return end
    info = info or read(api.GetRecipeInfo, id)
    local name = F.name(field(info, "name", "string"))
    local disabled = field(info, "disabled", "boolean")
    if not name or field(info, "recipeID", "number") ~= id or field(info, "learned", "boolean") ~= (not unlearned)
        or disabled == nil or (disabled and not showBlocked) or field(info, "supportsQualities", "boolean") ~= false
        or field(info, "supportsCraftingStats", "boolean") ~= false or type(info.unlockedRecipeLevel) ~= "nil" then return end
    local scheme = read(api.GetRecipeSchematic, id, false)
    local types = Enum and F.plain(Enum.TradeskillRecipeType)
    local item, enchant = field(types, "Item", "number"), field(types, "Enchant", "number")
    local output = field(scheme, "outputItemID", "number")
    local perCraft = field(scheme, "quantityMin", "number")
    local kind = field(scheme, "recipeType", "number")
    if not kind or field(scheme, "recipeID", "number") ~= id or field(scheme, "isRecraft", "boolean") ~= false then return end
    local equipmentEnchant = allowEnchant and kind == enchant
        and field(info, "isEnchantingRecipe", "boolean") == true and type(scheme.outputItemID) == "nil"
    if not equipmentEnchant and (kind ~= item or not E.integer(output) or output == 0
        or not E.integer(perCraft) or perCraft == 0 or perCraft ~= field(scheme, "quantityMax", "number")) then return end
    local inputs = recipeInputs(scheme, true)
    if not inputs or inputs[tostring(output)] then return end

    local requirements, missing = recipeRequirements(api, id, requiredKind)
    if disabled and requirements ~= false then return end
    local result = { requirements = requirements, missing = missing, skillColor = recipeSkillColor(info, true) }
    local remaining, daily, charges, maximum = recipeCooldown(api, id)
    if E.integer(maximum) and maximum > 0 and E.integer(charges) and charges <= maximum then
        result.craftLimit = charges
        if charges > 0 then result.cooldown = 0
        elseif remaining and remaining > 0 then result.cooldown = remaining end
    elseif (maximum == nil or maximum == 0) and (charges == nil or charges == 0) then
        result.cooldown = remaining
        if daily then result.craftLimit = 1 end
    end
    result.ready = field(info, "craftable", "boolean") == true and result.requirements == true and result.cooldown == 0
    return { id = id, name = name, output = output, outputPerCraft = perCraft,
        profession = profession, inputs = inputs, native = true, equipmentEnchant = equipmentEnchant or nil }, result
end

local function ownTradeSkillAPI()
    local api = C_TradeSkillUI
    if api and read(api.IsTradeSkillLinked) == false and read(api.IsTradeSkillGuild) == false
        and read(api.IsNPCCrafting) == false then return api end
end

function Character.ownRecipeKnowledge(profession, id)
    local api = ownTradeSkillAPI()
    if not api or field(read(api.GetBaseProfessionInfo), "professionID", "number") ~= profession then return end
    local recipe = read(api.GetRecipeInfo, id)
    if field(recipe, "recipeID", "number") == id then return field(recipe, "learned", "boolean") end
end

function Character.openProfession(context)
    local api = context.trade and ownTradeSkillAPI()
    return api and field(read(api.GetBaseProfessionInfo), "professionID", "number") or nil
end

-- Read the player's full recipe list without changing the profession UI or its filters.
function Character.skillRecipes(snapshot, context, milestone, route)
    local profession, rank = milestone.profession, milestone.rank
    local challenge = milestone.challenge
    local last = context.skillRecipeView
    if not context.trade then
        if last and last.profession == profession and last.challenge == challenge.id and last.rank == rank then
            return last.recipes, last.knowledge, false, last.opportunities
        end
        return
    end
    context.skillRecipeView = nil
    local api = ownTradeSkillAPI()
    local open = api and field(read(api.GetBaseProfessionInfo), "professionID", "number")
    if not api or (open ~= profession and not (milestone.standalone and open == challenge.skill)) then return end
    local ids = read(api.GetAllRecipeIDs)
    local result, seen, knowledge = {}, {}, {}
    local allowEnchant = milestone.standalone and profession == app.Enchanting.skill

    local function observe(id, reviewed)
        if not E.integer(id) or id == 0 or seen[id] then return end
        seen[id] = true
        local info = read(api.GetRecipeInfo, id)
        if field(info, "recipeID", "number") ~= id then return end
        local learned = field(info, "learned", "boolean")
        if reviewed then knowledge[id] = learned end
        if learned ~= true then return end
        local color = recipeSkillColor(info, not route)
        if not color then return end
        local recipe, observed
        if reviewed then
            recipe, observed = reviewed, (snapshot.recipes or {})[id]
            if observed and recipeRequirements(api, id) ~= true then observed = nil end
        else
            recipe, observed = selectedRecipe(api, profession, id, info, challenge.skill, false,
                route ~= nil or milestone.standalone, milestone.standalone, allowEnchant,
                milestone.mining and "SpellFocus" or nil)
            if observed and (observed.cooldown ~= 0 or observed.craftLimit
                or (observed.requirements ~= true and not (milestone.standalone and observed.requirements == false))) then
                observed = nil
            end
        end
        if not observed then return end
        local spell = read(C_Spell and C_Spell.GetSpellInfo, id)
        local ms = field(spell, "castTime", "number")
        local seconds = E.finite(ms) and ms > 0 and ms / 1000 or recipe.castSeconds
        local skillUps = field(info, "numSkillUps", "number")
        result[#result + 1] = { recipe = recipe, ready = observed.ready, color = color, seconds = seconds,
            texture = field(spell, "iconID", "number"),
            blocked = observed.requirements == false, requirement = observed.missing,
            skillUps = E.integer(skillUps) and skillUps > 0 and skillUps or nil }
    end
    if route then
        for _, stage in ipairs(route.stages) do observe(stage.recipe, app.Professions.recipes[stage.recipe]) end
        for _, stage in ipairs(route.alternatives) do observe(stage.recipe, app.Professions.recipes[stage.recipe]) end
        for _, id in ipairs(route.comparisonRecipes) do observe(id, app.Professions.recipes[id]) end
    end
    if type(ids) == "table" and #ids <= 1200 then
        for _, id in ipairs(ids) do observe(F.plain(id)) end
        snapshot.skillRecipeCoverage = #result .. " eligible"
    elseif route and #result > 0 then
        snapshot.skillRecipeCoverage = #result .. " reviewed"
    end
    local opportunities = {}
    if context.reviewRecipeLearning then
        local observed = {}
        for _, pattern in ipairs(app.Pack.recipeItems[tostring(profession)] or {}) do
            local id = pattern.recipe
            if pattern.rank <= rank and rank < pattern.gray then
                if observed[id] == nil then
                    local info = read(api.GetRecipeInfo, id)
                    local color = recipeSkillColor(info, true)
                    -- Before the pinned yellow threshold, the learning item's skill band also proves an orange craft.
                    if not color and rank < pattern.yellow
                        and field(info, "relativeDifficulty", "number") == nil then color = "Orange" end
                    local recipe, status
                    if color == "Orange" or color == "Yellow" then
                        recipe, status = selectedRecipe(api, profession, id, info, challenge.skill, true, true)
                    end
                    local spell = recipe and read(C_Spell and C_Spell.GetSpellInfo, id)
                    local ms = field(spell, "castTime", "number")
                    local skillUps = field(info, "numSkillUps", "number")
                    observed[id] = status and status.requirements == true and status.cooldown == 0
                        and not status.craftLimit and {
                            recipe = recipe, color = color, seconds = E.finite(ms) and ms > 0 and ms / 1000 or nil,
                            skillUps = E.integer(skillUps) and skillUps > 0 and skillUps or 1,
                        } or false
                end
                local row = observed[id]
                if row and row.recipe.output == pattern.output then
                    opportunities[#opportunities + 1] = { craft = row, pattern = pattern }
                end
            end
        end
    end
    context.skillRecipeView = { profession = profession, challenge = challenge.id, rank = rank, recipes = result,
        knowledge = knowledge, opportunities = opportunities }
    return result, knowledge, true, opportunities
end

local function activeRecipes()
    local result, api = {}, ownTradeSkillAPI()
    local profession, id
    if api then
        profession = field(read(api.GetBaseProfessionInfo), "professionID", "number")
        if E.integer(profession) and profession > 0 then
            for _, recipe in ipairs(app.Pack.recipes) do
                if recipe.id ~= shaker.recipe then result[recipe.id] = checkedSchematic(api, recipe, profession) end
            end
            id = selectedRecipeID()
            if id and not app.Professions.recipes[id] then
                local recipe, observation = selectedRecipe(api, profession, id)
                if recipe then
                    result[id] = observation
                    return result, recipe, profession
                end
            end
        end
    end
    return result, nil, profession, id
end

local function checkSharedTransmutes(snapshot)
    local ids = app.Pack.alchemyTransmutes.recipes
    local knownWait, ready
    for _, id in ipairs(ids) do
        local observation = snapshot.recipes[id]
        local remaining = observation and observation.cooldown
        if remaining and remaining > 0 then knownWait = math.min(knownWait or remaining, remaining) end
        if observation and observation.ready then ready = true end
    end
    if not knownWait then return ready end
    for _, id in ipairs(ids) do
        local observation = snapshot.recipes[id]
        if observation and observation.cooldown == 0 then
            observation.ready, observation.cooldown = false, nil
        end
    end
    if knownWait <= 300 and E.finite(snapshot.observedAt) then
        snapshot.transmuteRecheckAt = snapshot.observedAt + knownWait
    end
end

local professionGear = {}
for _, group in ipairs(app.Pack.professionReview.equippedRequirements) do
    for id, rank in pairs(group.ranks) do
        professionGear[tonumber(id)] = { skill = group.skill, rank = rank }
    end
end

local function captureProfessionReplacement(snapshot, prefs, context, openProfession)
    local choice = app.Professions.replacementChoice(prefs, snapshot)
    if not choice or E.value(snapshot, "unsafe") ~= false then return end
    local retained, roster = {}, {}
    local samples = context.retainedProfessionRecipes or {}
    context.retainedProfessionRecipes = samples
    for index = 1, 2 do
        local slot = snapshot.professionSlots[index]
        roster[slot.id] = slot
        if openProfession == slot.id then
            local reviewed = {}
            for _, recipe in ipairs(app.Pack.recipes) do
                if snapshot.recipes[recipe.id] then reviewed[#reviewed + 1] = recipe end
            end
            local selected = snapshot.selectedRecipe
            if selected and selected.profession == slot.id then reviewed[#reviewed + 1] = selected end
            samples[slot.id] = { rank = slot.rank, cap = slot.cap, recipes = reviewed }
        end
        local sample = samples[slot.id]
        local recipes = sample and sample.rank == slot.rank and sample.cap == slot.cap and sample.recipes
        if sample and not recipes then samples[slot.id] = nil end
        retained[slot.id] = { recipes = recipes or nil, gear = {} }
    end
    for slot = 1, 19 do
        local link = read(GetInventoryItemLink, "player", slot)
        local _, id = app.Gear.itemReference(link)
        local requirement = professionGear[id]
        local learned = requirement and roster[requirement.skill]
        if learned and learned.rank >= requirement.rank and type(link) == "string" then
            local name = F.name(read(C_Item and C_Item.GetItemInfo, link)) or F.name(link:match("|h%[(.-)%]|h"))
            if name then
                local gear = retained[learned.id].gear
                gear[#gear + 1] = { name = name, rank = requirement.rank }
            end
        end
    end
    snapshot.professionReplacement = { choice = choice, retained = retained }
end

local function smallestBag()
    local api = C_Container
    local bagIndex = Enum and Enum.BagIndex
    if not api or not bagIndex then return end
    local smallest
    for _, key in ipairs({ "Bag_1", "Bag_2", "Bag_3", "Bag_4" }) do
        local bag = bagIndex[key]
        if E.integer(bag) then
            local slots = read(api.GetContainerNumSlots, bag)
            local _, family = read(api.GetContainerNumFreeSlots, bag)
            if E.integer(slots) and (slots == 0 or family == 0) then
                smallest = math.min(smallest or slots, slots)
            end
        end
    end
    return smallest
end

local singleSlots = {
    INVTYPE_HEAD = "HeadSlot", INVTYPE_NECK = "NeckSlot", INVTYPE_SHOULDER = "ShoulderSlot",
    INVTYPE_CHEST = "ChestSlot", INVTYPE_ROBE = "ChestSlot", INVTYPE_WAIST = "WaistSlot",
    INVTYPE_LEGS = "LegsSlot", INVTYPE_FEET = "FeetSlot", INVTYPE_WRIST = "WristSlot",
    INVTYPE_HAND = "HandsSlot", INVTYPE_CLOAK = "BackSlot",
}
local armorSlots = {
    HeadSlot = true, ShoulderSlot = true, ChestSlot = true, WristSlot = true,
    HandsSlot = true, WaistSlot = true, LegsSlot = true, FeetSlot = true,
}

local pairedSlots = {
    INVTYPE_FINGER = {{ key = "Finger0Slot", label = "First ring" }, { key = "Finger1Slot", label = "Second ring" }},
    INVTYPE_TRINKET = {{ key = "Trinket0Slot", label = "First trinket" }, { key = "Trinket1Slot", label = "Second trinket" }},
}
local handSlots = {
    main = { key = "MainHandSlot", label = "Main hand" },
    off = { key = "SecondaryHandSlot", label = "Off hand" },
    ranged = { key = "RangedSlot", label = "Ranged slot" },
}
local handModes = {
    INVTYPE_WEAPON = "main", INVTYPE_WEAPONMAINHAND = "main", INVTYPE_2HWEAPON = "both",
    INVTYPE_WEAPONOFFHAND = "off", INVTYPE_SHIELD = "off", INVTYPE_HOLDABLE = "off",
    INVTYPE_RANGED = "ranged", INVTYPE_RANGEDRIGHT = "ranged", INVTYPE_THROWN = "ranged",
}
local carriedBags = { "Backpack", "Bag_1", "Bag_2", "Bag_3", "Bag_4" }

-- A location can decorate an existing action. It never proves that action
-- is eligible. Match the original hyperlink too, including gear variants.
local function unlockedLink(api, bag, slot, item)
    local row = read(api.GetContainerItemInfo, bag, slot)
    local quantity = field(row, "stackCount", "number")
    if not E.integer(quantity) or quantity < 1 or field(row, "isLocked", "boolean") ~= false
        or field(row, "itemID", "number") ~= item then return end
    local link = field(row, "hyperlink", "string")
    local _, id = app.Gear.itemReference(link)
    if id == item then return link end
end

function Character.matchesBagSlot(target)
    local api = C_Container
    local indexes = Enum and F.plain(Enum.BagIndex)
    return api and target and target.link and field(indexes, target.bagKey, "number") == target.bag
        and unlockedLink(api, target.bag, target.slot, target.id) == target.link
end

local function findBagSlot(item)
    local api, indexes = C_Container, Enum and F.plain(Enum.BagIndex)
    if not (api and indexes and api.GetContainerItemInfo) then return end
    for _, key in ipairs(carriedBags) do
        local bag = field(indexes, key, "number")
        local slots = E.integer(bag) and read(api.GetContainerNumSlots, bag)
        if E.integer(slots) and slots <= 100 then
            for slot = 1, slots do
                if not api.GetContainerItemID or read(api.GetContainerItemID, bag, slot) == item then
                    local link = unlockedLink(api, bag, slot, item)
                    if link then return { bag = bag, bagKey = key, slot = slot, id = item, link = link } end
                end
            end
        end
    end
end

function Character.locateBagAction(step, context)
    if not step or not step.bagAction or step.bagAction ~= step.item or step.point or step.bearing
        or step.flightBlocked or step.conflict then return end
    -- Cache hits and misses until bag, item or lock evidence changes.
    local cached = context.localItemSlot
    if not cached or cached.id ~= step.item then
        cached = findBagSlot(step.item) or { id = step.item }
        context.localItemSlot = cached
    end
    if Character.matchesBagSlot(cached) and (not step.itemLink or step.itemLink == cached.link) then
        step.bagTarget = cached
        step.bagLocation = cached.bagKey:gsub("_", " ") .. "  ·  Slot " .. cached.slot
    end
end

function Character.isCarriedBag(bag)
    local indexes = Enum and F.plain(Enum.BagIndex)
    if E.integer(bag) and indexes then
        for _, key in ipairs(carriedBags) do
            if field(indexes, key, "number") == bag then return true end
        end
    end
end

function Character.carriedMatches(index)
    local api, indexes = C_Container, Enum and Enum.BagIndex
    if not (api and indexes) then return end
    local found = {}
    for _, key in ipairs(carriedBags) do
        local bag = F.plain(indexes[key])
        local slots = E.integer(bag) and read(api.GetContainerNumSlots, bag)
        if not E.integer(slots) or slots > 100 then return end
        for slot = 1, slots do
            local item = read(api.GetContainerItemID, bag, slot)
            if index[item] then found[item] = true end
        end
    end
    return found
end

function Character.saleBagRoom()
    local api, indexes = C_Container, Enum and Enum.BagIndex
    if not (api and indexes) then return end
    local ordinary = {}
    for _, key in ipairs(carriedBags) do
        local bag = F.plain(indexes[key])
        local slots = E.integer(bag) and read(api.GetContainerNumSlots, bag)
        if not E.integer(slots) or slots > 100 then return end
        if slots > 0 then
            local free, family = read(api.GetContainerNumFreeSlots, bag)
            if not E.integer(family) or not E.integer(free) or free > slots then return end
            if family == 0 then
                if free > 0 then return true end
                ordinary[bag] = true
            end
        end
    end
    if next(ordinary) then return false, ordinary end
end

function Character.vendorStock(materials, ordinaryBags)
    local api, indexes = C_Container, Enum and Enum.BagIndex
    if not (api and indexes) then return end
    local stock = {}
    for id in pairs(materials) do stock[id] = { total = 0, sellable = 0 } end
    for _, key in ipairs(carriedBags) do
        local bag = F.plain(indexes[key])
        local slots = E.integer(bag) and read(api.GetContainerNumSlots, bag)
        if not E.integer(slots) or slots > 100 then return end
        for slot = 1, slots do
            local id = read(api.GetContainerItemID, bag, slot)
            local material = stock[id]
            if material then
                local row = read(api.GetContainerItemInfo, bag, slot)
                local count = field(row, "stackCount", "number")
                local _, linked = app.Gear.itemReference(field(row, "hyperlink", "string"))
                if not E.integer(count) or count < 1 or linked ~= id or field(row, "itemID", "number") ~= id then return end
                material.total = material.total + count
                if field(row, "hasNoValue", "boolean") == false and field(row, "isLocked", "boolean") == false
                    and field(row, "isBound", "boolean") == false then
                    material.sellable = material.sellable + count
                    if ordinaryBags and ordinaryBags[bag] and (not material.smallestStack or count < material.smallestStack) then
                        material.smallestStack = count
                    end
                end
            end
        end
    end
    for id, material in pairs(stock) do
        if material.total ~= bagCount(id) then return end
        if material.sellable > 0 then
            local _, _, _, _, _, _, _, _, _, _, value = read(C_Item and C_Item.GetItemInfo, id)
            if E.integer(value) and value > 0 then material.value = value end
        end
    end
    return stock
end

local function carriedLink(id, wanted, requireUnlocked)
    local api = C_Container
    local indexes = Enum and Enum.BagIndex
    if not api or not indexes then return end
    local found, foundRef, unconfirmed
    for _, key in ipairs(carriedBags) do
        local bag = F.plain(indexes[key])
        if not E.integer(bag) then return nil, unconfirmed end
        local slots = read(api.GetContainerNumSlots, bag)
        if not E.integer(slots) or slots > 100 then return nil, unconfirmed end
        for slot = 1, slots do
            if read(api.GetContainerItemID, bag, slot) == id then
                local link = read(api.GetContainerItemLink, bag, slot)
                local ref, linkID = app.Gear.itemReference(link)
                if wanted then
                    if ref == wanted and linkID == id then
                        local row = requireUnlocked and read(api.GetContainerItemInfo, bag, slot)
                        if not requireUnlocked or (field(row, "isLocked", "boolean") == false
                            and field(row, "itemID", "number") == id and field(row, "stackCount", "number") == 1
                            and field(row, "hyperlink", "string") == link) then return link end
                        unconfirmed = true
                    elseif requireUnlocked and (not ref or linkID ~= id) then
                        unconfirmed = true
                    end
                else
                    if not ref or linkID ~= id then return end
                    if foundRef and foundRef ~= ref then return nil, true end
                    found, foundRef = link, ref
                end
            end
        end
    end
    return found, unconfirmed
end

function Character.carriedItemLink(id)
    return carriedLink(id)
end

local function currentBagDrop(drop, snapshot)
    local position = E.value(snapshot, "position")
    local level = E.value(snapshot, "level")
    return position and position.map == drop.map and E.integer(level) and level >= drop.level
        and read(UnitName, "target") == drop.creature and read(UnitLevel, "target") == drop.level
        and read(UnitIsPlayer, "target") == false and read(UnitIsVisible, "target") == true
        and read(UnitIsDeadOrGhost, "target") == false and read(UnitCanAttack, "player", "target") == true
        and read(UnitIsTapDenied, "target") == false
end

local function captureBagAcquisitions(snapshot)
    if not E.integer(snapshot.smallestBag) then return end
    local options = {}
    for _, bag in ipairs(app.Pack.bagOptions) do
        if bag.drop and bag.slots > snapshot.smallestBag then
            local count = bagCount(bag.item)
            if E.integer(count) and count > 0 and carriedLink(bag.item) then
                options[bag.item] = "carried"
            elseif count == 0 and currentBagDrop(bag.drop, snapshot) then
                options[bag.item] = "target"
            end
        end
    end
    snapshot.bagAcquisitions = options
end

local function equipmentInfo(api, link)
    return read(function()
        local title, returned, quality, _, level, _, _, _, kind, _, sell, _, _, _, _, set, reagent = api.GetItemInfo(link)
        local setID, reagentFlag = F.plain(set), F.plain(reagent)
        local expected, expectedID = app.Gear.itemReference(link)
        local actual, returnedID = app.Gear.itemReference(F.plain(returned))
        if expectedID and returnedID == expectedID then
            if E.integer(setID) and setID > 0 then return title, level, kind, setID, quality end
            if (type(set) == "nil" or setID == 0) and type(reagentFlag) == "boolean"
                and not (issecretvalue and issecretvalue(set)) then
                -- A base ID match alone cannot price a particular reward.
                local price = expected == actual and F.plain(sell)
                return title, level, kind, false, quality, E.integer(price) and price or nil
            end
        end
        return title, level, kind
    end)
end

local function equipmentLink(api, key)
    local index = read(GetInventorySlotInfo, key)
    if not E.integer(index) or index < 1 then return end
    local link = read(GetInventoryItemLink, "player", index)
    if app.Gear.itemReference(link) then return link end
    local location = read(ItemLocation and ItemLocation.CreateFromEquipmentSlot, ItemLocation, index)
    if location and read(api.DoesItemExist, location) == false then return nil, true end
end

function Character.equippedItemID(slot)
    local link, empty = equipmentLink(C_Item or {}, slot)
    local _, item = app.Gear.itemReference(link)
    return item or (empty and 0)
end

function Character.itemOwnership(slot, item)
    local equipped = Character.equippedItemID(slot)
    if equipped == item then return "Equipped", true end
    local carried = F.itemCount(item)
    if carried and carried > 0 then return "Carried", true end
    local total = F.itemCount(item, true)
    if total and total > 0 then return carried == 0 and "In bank" or "Owned", true end
    if total == 0 and carried == 0 and equipped ~= nil then return "Not found", false end
    return "Unknown"
end

local function equipmentSlot(api, native)
    local link, empty = equipmentLink(api, native.key)
    local observed = { label = native.label, empty = empty, inventorySlot = native.key }
    if link then
        local title, _, kind, setID, quality = equipmentInfo(api, link)
        observed.link, observed.title, observed.kind, observed.setID = link, F.name(title), kind, setID
        observed.quality = quality
        observed.stats = read(api.GetItemStats, link)
    end
    return observed
end

local function observedEquipmentSlot(api, native, slots)
    local observed = slots and slots[native.key]
    if not observed then
        observed = equipmentSlot(api, native)
        if slots then slots[native.key] = observed end
    end
    return observed
end

local armorSetSlots = {
    "HeadSlot", "ShoulderSlot", "ChestSlot", "WristSlot", "HandsSlot", "WaistSlot", "LegsSlot", "FeetSlot",
}

local function wornArmorSets(api)
    local counts = {}
    for _, key in ipairs(armorSetSlots) do
        local link, empty = equipmentLink(api, key)
        if link then
            local _, _, _, setID = equipmentInfo(api, link)
            if setID == nil then return end
            if app.Gear.armorSets[setID] then counts[setID] = (counts[setID] or 0) + 1 end
        elseif not empty then
            return
        end
    end
    return counts
end

local function observeArmorSets(api, item, snapshot)
    if snapshot.wornArmorSets == nil and item.worn and not item.check then
        local relevant = app.Gear.armorSets[item.setID] ~= nil
        for _, worn in ipairs(item.worn) do
            relevant = relevant or app.Gear.armorSets[worn.setID] ~= nil
        end
        if relevant then snapshot.wornArmorSets = wornArmorSets(api) or false end
    end
    return item
end

local function learnedWeaponSkill(api, link, kind)
    local itemClasses = Enum and Enum.ItemClass
    local subclasses = Enum and Enum.ItemWeaponSubclass
    if not itemClasses or not subclasses then return end
    local id, _, _, observedKind, _, itemClass, subclass = read(api.GetItemInfoInstant, link)
    local _, carriedID = app.Gear.itemReference(link)
    if id ~= carriedID or observedKind ~= kind or not E.integer(itemClass)
        or itemClass ~= F.plain(itemClasses.Weapon) or not E.integer(subclass) then return end
    for family, id in pairs(app.Pack.weaponProficiencies.skills) do
        if F.plain(subclasses[family]) == subclass then
            local info = read(C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID, id)
            local rank = field(info, "rank", "number")
            if field(info, "skillID", "number") == id and E.integer(rank) and rank > 0 then
                return { rank = rank, name = F.name(field(info, "name", "string")), family = subclass, subclass = family }
            end
            return
        end
    end
end

local function simpleItemLimit(api, link)
    return read(function()
        local unique, name, maximum, category = api.GetItemUniquenessByID(link)
        if issecretvalue and (issecretvalue(name) or issecretvalue(maximum) or issecretvalue(category)) then return end
        return type(F.plain(unique)) == "boolean" and name == nil
            and (maximum == nil or maximum == 0) and (category == nil or category == 0), unique, category
    end)
end

local function sharesItemLimit(api, category, retained)
    if retained.empty then return false end
    if not retained.link then return end
    local direct = read(api.GetItemUniqueness, retained.link)
    if E.integer(direct) then return direct == category end
    local simple, unique, otherCategory = simpleItemLimit(api, retained.link)
    if type(unique) == "boolean" and E.integer(otherCategory) and otherCategory > 0 then
        return otherCategory == category
    end
    if simple == true then return false end
end

local function handComparison(api, item, link, kind, mode, category, slots)
    if kind ~= "INVTYPE_SHIELD" and kind ~= "INVTYPE_HOLDABLE" then
        item.weaponSkill = learnedWeaponSkill(api, link, kind)
        if not item.weaponSkill then
            item.check = "skill"
            return item
        end
    end
    if mode == "ranged" then
        if read(C_PaperDollInfo and C_PaperDollInfo.IsRangedSlotShown) ~= true then
            item.check = "ranged"
        else
            item.worn = { observedEquipmentSlot(api, handSlots.ranged, slots) }
        end
        return item
    end
    local main = observedEquipmentSlot(api, handSlots.main, slots)
    local off = observedEquipmentSlot(api, handSlots.off, slots)
    if mode == "both" then
        item.worn, item.replaceBoth = { main, off }, true
        return item
    end

    local dual = read(CanDualWield) == true
    if mode == "off" then
        if handModes[main.kind] ~= "main" or (kind == "INVTYPE_WEAPONOFFHAND" and not dual) then
            item.check = "offHand"
        else
            item.worn, item.retained = { off }, main
        end
    else
        local offKind = off.kind
        local knownOff = off.empty or offKind == "INVTYPE_SHIELD" or offKind == "INVTYPE_HOLDABLE"
            or (dual and (offKind == "INVTYPE_WEAPON" or offKind == "INVTYPE_WEAPONOFFHAND"))
        if knownOff then
            item.worn, item.retained = { main }, off
        else
            item.check = "mainHand"
        end
    end
    if item.retained and category then
        local conflict = sharesItemLimit(api, category, item.retained)
        if conflict == true then
            item.check = "itemLimit"
        elseif conflict == nil then
            item.check = "itemLimitUnknown"
        end
    end
    return item
end

local function compareEquipment(link, snapshot, slotCache, useOffHand, allowTrinketReview)
    local api = C_Item
    if not api then return end
    local title, required, slot, setID, quality, vendorPrice = equipmentInfo(api, link)
    local level = E.value(snapshot, "level")
    local mode = handModes[slot]
    local nativeSlots = pairedSlots[slot] or (singleSlots[slot] and {{ key = singleSlots[slot] }})
    if useOffHand then
        if slot ~= "INVTYPE_WEAPON" or read(CanDualWield) ~= true then return end
        mode = "off"
    end
    if not (nativeSlots or mode) or not E.integer(required) or not E.integer(level) or required > level
        or read(api.IsEquippableItem, link) ~= true or read(api.IsUsableItem, link) ~= true then return end
    local stats = read(api.GetItemStats, link)
    if type(stats) ~= "table" then
        if not allowTrinketReview or slot ~= "INVTYPE_TRINKET" then return end
        local effects = Character.equipmentEffects(link, snapshot)
        if not effects or #effects.effects == 0 then return end
    end
    local reference, id = app.Gear.itemReference(link)
    local item = { title = F.name(title), stats = stats, slot = slot, inventorySlot = singleSlots[slot],
        id = id, link = reference and link or nil, setID = setID, quality = quality, requiredLevel = required,
        vendorPrice = vendorPrice }
    local category, limit = read(api.GetItemUniqueness, link)
    item.limited = E.integer(category) and category > 0
    if not E.integer(category) or category < 1 or limit ~= 1 then category = nil end
    if mode then
        return observeArmorSets(api, handComparison(api, item, link, slot, mode, category, slotCache), snapshot)
    end
    local worn = {}
    for _, native in ipairs(nativeSlots) do
        worn[#worn + 1] = observedEquipmentSlot(api, native, slotCache)
    end
    if #worn == 2 and category then
        for index, slot in ipairs(worn) do
            local retained = worn[3 - index]
            local comparison = {}
            for key, value in pairs(slot) do comparison[key] = value end
            local conflict = sharesItemLimit(api, category, retained)
            comparison.limitConflict = conflict == true
            comparison.limitUnknown = conflict == nil
            worn[index] = comparison
        end
    end
    item.worn = worn
    return observeArmorSets(api, item, snapshot)
end

local function carriedComparison(id, wanted, snapshot)
    if (bagCount(id) or 0) < 1 then return end
    local link, ambiguous = carriedLink(id, wanted)
    if ambiguous then return { ambiguous = true } end
    if link then return compareEquipment(link, snapshot, nil, false, true) end
end

local function carriedAccessory(entry, snapshot, slots)
    local item = compareEquipment(entry.link, snapshot, slots, false, true)
    if not item or not item.title or item.setID == nil or item.slot ~= entry.kind or item.limited then return end
    local simple, unique = simpleItemLimit(C_Item, entry.link)
    if simple ~= true then return end
    local first, second = item.worn[1], item.worn[2]
    if not (first.empty or first.kind == entry.kind) or not (second.empty or second.kind == entry.kind) then return end
    item.reference, item.unique = entry.reference, unique
    return item
end

local weaponDPSToken = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT"

local function equipmentTooltipLines(link)
    local reference, id = app.Gear.itemReference(link)
    if not reference then return end
    local tooltip = read(C_TooltipInfo and C_TooltipInfo.GetHyperlink, link)
    local foundRef, foundID = app.Gear.itemReference(field(tooltip, "hyperlink", "string"))
    local types = Enum and F.plain(Enum.TooltipDataType)
    local itemType = types and F.plain(types.Item)
    local lines = field(tooltip, "lines", "table")
    if not lines or #lines > 64 or foundRef ~= reference or foundID ~= id
        or field(tooltip, "id", "number") ~= id or not E.integer(itemType)
        or field(tooltip, "type", "number") ~= itemType then return end
    return lines
end

local function effectText(text)
    if type(text) ~= "string" or #text > 400 then return end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    text = text:match("^%s*(.-)%s*$")
    if text ~= "" and not text:find("[|%c]") then return text end
end

function Character.equipmentEffects(link, snapshot)
    link = F.plain(link)
    local reference = app.Gear.itemReference(link)
    if not reference then return end
    local cache = snapshot.equipmentEffects
    if not cache then
        cache = { observed = {}, reads = 0 }
        snapshot.equipmentEffects = cache
    end
    if cache.observed[reference] then return cache.observed[reference] end
    if cache.reads >= 128 then return end
    cache.reads = cache.reads + 1
    local report = { effects = {}, uses = 0 }
    cache.observed[reference] = report
    local enums = Enum and F.plain(Enum.TooltipDataLineType)
    local use = field(enums, "ItemSpellTriggerOnUse", "number")
    local equip = field(enums, "ItemSpellTriggerOnEquip", "number")
    local proc = field(enums, "ItemSpellTriggerOnProc", "number")
    if E.integer(use) and E.integer(equip) and E.integer(proc) then
        local lines = equipmentTooltipLines(link)
        report.complete = lines ~= nil and #lines > 0
        for _, native in ipairs(lines or {}) do
            local kind = field(F.plain(native), "type", "number")
            if not E.integer(kind) then report.restricted = true end
            if kind == use or kind == equip or kind == proc then
                local text = effectText(field(F.plain(native), "leftText", "string"))
                if not text or #report.effects >= 6 then
                    report.restricted = true
                else
                    local trigger = kind == use and "use" or kind == equip and "equip" or "proc"
                    report.effects[#report.effects + 1] = { trigger = trigger, text = text }
                    if kind == use then report.uses = report.uses + 1 end
                end
            end
        end
    end
    local name, spell = read(C_Item and C_Item.GetItemSpell, link)
    name = effectText(name)
    if name and E.integer(spell) and spell > 0 then
        report.spell = spell
        if report.uses == 0 then
            if #report.effects < 6 then
                report.effects[#report.effects + 1] = { trigger = "use", text = "Item spell  " .. name, fallback = true }
                report.uses = 1
            else
                report.restricted = true
            end
        end
    end
    return report
end

local function tooltipWeaponDPS(link)
    local locale = read(GetLocale)
    if (locale ~= "enUS" and locale ~= "enGB") or F.plain(DPS_TEMPLATE) ~= "(%s damage per second)" then return end
    local lines = equipmentTooltipLines(link)
    if not lines then return end
    local dps
    for _, line in ipairs(lines) do
        local left = field(F.plain(line), "leftText", "string")
        if left then
            local value = left:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%((%d+%.?%d*) damage per second%)$")
            if value then
                local amount = tonumber(value)
                if dps or not E.finite(amount) or amount <= 0 then return end
                dps = amount
            end
        end
    end
    return dps
end

local function observeWeaponDPS(item, slot)
    local worn, second = item.worn[1], item.worn[2]
    item.inventorySlot = slot.key
    if not item.weaponSkill or not worn.link or (second and not second.empty) then return end

    local wantedMode, wornMode = handModes[item.slot], handModes[worn.kind]
    local equivalent = wornMode == wantedMode or (slot == handSlots.off and (wornMode == "main" or wornMode == "off"))
    local wornID, _, _, wornKind, _, class, family = read(C_Item.GetItemInfoInstant, worn.link)
    local _, expectedID = app.Gear.itemReference(worn.link)
    local classes = Enum and F.plain(Enum.ItemClass)
    if not equivalent or wornID ~= expectedID or wornKind ~= worn.kind or not classes
        or class ~= F.plain(classes.Weapon) or family ~= item.weaponSkill.family then return end
    item.comparableWeapon = true
    local before = field(worn.stats, weaponDPSToken, "number")
    local after = field(item.stats, weaponDPSToken, "number")
    if not before or not after then
        before, after = tooltipWeaponDPS(worn.link), tooltipWeaponDPS(item.link)
    end
    if E.finite(before) and E.finite(after) and before > 0 and after > 0 then
        item.weaponDPS = { before = before, after = after }
    end
end

local function carriedWeaponComparison(item, kind, slot, unique)
    if not item or item.slot ~= kind or item.check or item.limited or not item.title
        or item.setID == nil or not item.worn then return end
    local worn, second = item.worn[1], item.worn[2]
    if second and not second.empty then return end
    if item.retained and unique then
        local _, keptID = app.Gear.itemReference(item.retained.link)
        if keptID == item.id then return end
    end
    observeWeaponDPS(item, slot)
    if worn.empty or item.comparableWeapon or (not item.weaponSkill and worn.kind == item.slot) then return item end
end

local function observeHandLayout(layout, slots, item, entry, hand)
    if not (item and item.id == entry.id and item.slot == entry.kind and item.title and item.link
        and item.setID ~= nil and not item.limited) then return end
    local worn, empty = slots.MainHandSlot, slots.SecondaryHandSlot
    if not (worn and worn.kind == "INVTYPE_2HWEAPON" and worn.link and empty and empty.empty) then return end
    if hand == "off" then
        if item.check ~= "offHand" or (item.weaponSkill and read(CanDualWield) ~= true) then return end
    elseif hand ~= "main" or item.check then
        return
    end
    item.reference = entry.reference
    layout.worn = worn
    layout[hand][#layout[hand] + 1] = item
end

local function discoverCarriedEquipment(container, indexes)
    local entries = {}
    for _, key in ipairs(carriedBags) do
        local bag = F.plain(indexes[key])
        local count = E.integer(bag) and read(container.GetContainerNumSlots, bag)
        if E.integer(count) and count <= 100 then
            for slot = 1, count do
                local row = read(container.GetContainerItemInfo, bag, slot)
                local link = field(row, "hyperlink", "string")
                local reference, id = app.Gear.itemReference(link)
                if id and field(row, "itemID", "number") == id then
                    local itemID, _, _, kind = read(C_Item.GetItemInfoInstant, link)
                    if itemID == id and (singleSlots[kind] or pairedSlots[kind] or handModes[kind]) then
                        entries[#entries + 1] = { bag = bag, bagKey = key, slot = slot, link = link,
                            id = id, reference = reference, kind = kind }
                    end
                end
            end
        end
    end
    return entries
end

local function captureCarriedEquipment(snapshot, context)
    local container, indexes = C_Container, Enum and Enum.BagIndex
    if not C_Item or type(C_Item.GetItemInfoInstant) ~= "function" or not container or not indexes
        or type(container.GetContainerItemInfo) ~= "function" then return end
    -- The cache locates potential items. The row and equipment checks below govern each new cue.
    if not context.carriedGearLocations then context.carriedGearLocations = discoverCarriedEquipment(container, indexes) end
    local items, weapons, accessories, seen, slots = {}, {}, {}, {}, {}
    local layout = { main = {}, off = {} }
    for _, entry in ipairs(context.carriedGearLocations) do
        if not seen[entry.reference] then
            local row = read(container.GetContainerItemInfo, entry.bag, entry.slot)
            local quantity = field(row, "stackCount", "number")
            if field(row, "itemID", "number") == entry.id and field(row, "hyperlink", "string") == entry.link
                and field(row, "isLocked", "boolean") == false and E.integer(quantity) and quantity > 0 then
                seen[entry.reference] = entry
                local mode = handModes[entry.kind]
                if mode then
                    local simple, unique = simpleItemLimit(C_Item, entry.link)
                    if simple == true then
                        local slot = mode == "both" and handSlots.main or handSlots[mode]
                        local compared = compareEquipment(entry.link, snapshot, slots)
                        observeHandLayout(layout, slots, compared, entry, mode)
                        local normal = carriedWeaponComparison(compared, entry.kind, slot, unique)
                        if normal then
                            normal.reference = entry.reference
                            weapons[#weapons + 1] = normal
                        end
                        if entry.kind == "INVTYPE_WEAPON" and read(CanDualWield) == true then
                            local comparedOff = compareEquipment(entry.link, snapshot, slots, true)
                            observeHandLayout(layout, slots, comparedOff, entry, "off")
                            local off = carriedWeaponComparison(comparedOff, entry.kind, handSlots.off, unique)
                            if off then
                                off.reference = entry.reference
                                weapons[#weapons + 1] = off
                            end
                        end
                    end
                elseif pairedSlots[entry.kind] then
                    local item = carriedAccessory(entry, snapshot, slots)
                    if item then accessories[#accessories + 1] = item end
                else
                    local item = compareEquipment(entry.link, snapshot, slots)
                    if item and item.title and item.inventorySlot and not item.limited then
                        item.reference = entry.reference
                        if item.worn[1].empty then item.simpleLimit = simpleItemLimit(C_Item, entry.link) end
                        items[#items + 1] = item
                    end
                end
            end
        end
    end
    -- The cached search alone cannot locate an item. Only expose rows
    -- that matched the unlocked, positive stack on this refresh.
    snapshot.carriedByReference = seen
    if #items > 0 then snapshot.carriedEquipment = items end
    if #weapons > 0 then snapshot.carriedWeapons = weapons end
    if #layout.main > 0 and #layout.off > 0 then snapshot.carriedHandLayout = layout end
    if #accessories > 0 then snapshot.carriedAccessories = accessories end
end

local function coinOffer(row)
    if type(row) ~= "table" or type(row.currencyID) ~= "nil" or type(row.spellID) ~= "nil" then return end
    local price, stock = field(row, "price", "number"), field(row, "numAvailable", "number")
    local bundle = field(row, "stackCount", "number")
    if E.integer(price) and field(row, "isPurchasable", "boolean") == true
        and field(row, "isUsable", "boolean") == true and field(row, "hasExtendedCost", "boolean") == false
        and E.integer(bundle) and bundle > 0 and (stock == -1 or (E.integer(stock) and stock >= bundle)) then
        return price, bundle, stock
    end
end

Character.coinOffer = coinOffer

local realCurrency = app.Pack.undermineGear.currency

local function ordinaryEquipment(link, snapshot, slots, observed)
    local api = C_Item
    local item = observed or compareEquipment(link, snapshot, slots)
    if not (item and item.id and item.title and item.link and item.worn
        and (singleSlots[item.slot] or pairedSlots[item.slot])) then return end
    -- A shared limit can include items in other slots. Leave those offers for manual review.
    local simpleLimit, unique = simpleItemLimit(api, link)
    if simpleLimit ~= true or item.limited then return end
    for _, worn in ipairs(item.worn) do
        local _, existing = app.Gear.itemReference(worn.link)
        if existing == item.id or not (existing or worn.empty) then return end
    end
    return item, unique
end

local function singleEquipment(id, link, snapshot, slots)
    local api = C_Item
    local itemID, _, _, kind = read(api and api.GetItemInfoInstant, link)
    if itemID ~= id or not singleSlots[kind] then return end
    local item, unique = ordinaryEquipment(link, snapshot, slots)
    if item and item.slot == kind and item.inventorySlot and item.setID ~= nil
        and (not unique or bagCount(id) == 0) then return item, unique end
end

function Character.compareBankEquipment(id, link, snapshot, slots)
    return (singleEquipment(id, link, snapshot, slots))
end

function Character.singleEquipmentSlot(kind)
    return singleSlots[kind]
end

function Character.isPvPArmorSlot(kind)
    return armorSlots[singleSlots[kind]] == true
end

function Character.comparePvPArmor(link, snapshot, slots)
    local item, unique = ordinaryEquipment(link, snapshot, slots)
    local armor = app.Pack.pvpArmor
    if item and armorSlots[item.inventorySlot] and item.quality == armor.quality
        and item.requiredLevel == armor.minimumLevel then return item, unique end
end

function Character.carriedPvPArmor(record, snapshot)
    if (bagCount(record.id) or 0) == 0 then return end
    local link = carriedLink(record.id, record.reference)
    if link then return Character.comparePvPArmor(link, snapshot) end
end

function Character.pvpWeapon(link, snapshot, slots, offHand)
    local item = compareEquipment(link, snapshot, slots, offHand)
    local profile = app.Pack.pvpWeapons
    if item and handModes[item.slot] and item.title and item.link and item.worn and not item.check and not item.limited
        and item.quality == 4 and item.requiredLevel == app.Pack.levelCap
        and read(C_Item.GetDetailedItemLevelInfo, link) == profile.itemLevel then
        local mode = offHand and "off" or handModes[item.slot]
        observeWeaponDPS(item, handSlots[mode == "both" and "main" or mode])
        return item
    end
end

function Character.carriedPvPWeapon(id)
    local link, ambiguous = carriedLink(id)
    if not ambiguous then return link end
end

local function realOffer(index, row, link, snapshot)
    if type(row) ~= "table" or type(row.currencyID) ~= "nil" or type(row.spellID) ~= "nil"
        or field(row, "price", "number") ~= 0 or field(row, "stackCount", "number") ~= 1
        or field(row, "isUsable", "boolean") ~= true or field(row, "hasExtendedCost", "boolean") ~= true
        or read(GetMerchantItemCostInfo, index) ~= 1 then return end
    local kind, currency, amount = F.merchantCostTerm(index, 1)
    if kind ~= "Currency" or currency ~= realCurrency or read(GetMerchantItemLink, index) ~= link then return end
    local item, unique = ordinaryEquipment(link, snapshot)
    if not item or (unique and read(C_Item.GetItemCount, item.id, true, false, false, false) ~= 0) then return end
    local stock = field(row, "numAvailable", "number")
    local available = (stock == -1 or (E.integer(stock) and stock > 0))
        and field(row, "isPurchasable", "boolean") == true and read(CanAffordMerchantItem, index) == true
    return { item = item, price = amount, available = available }
end

local function fillsEmptySlot(item)
    local slot = item and item.worn and item.worn[1]
    return slot and slot.empty == true and item.title and singleSlots[item.slot] and not item.limited
end

local function generalBags(itemFamily)
    local api, indexes = C_Container, Enum and Enum.BagIndex
    if not api or not indexes then return end
    local freeSlots, bags = 0, {}
    for _, key in ipairs(carriedBags) do
        local bag = F.plain(indexes[key])
        if E.integer(bag) then
            local free, family = read(api.GetContainerNumFreeSlots, bag)
            local compatible = E.integer(family) and E.integer(itemFamily) and itemFamily > 0
                and read(bit and bit.band, family, itemFamily)
            if family == 0 or (type(compatible) == "number" and compatible ~= 0) then
                if E.integer(free) then freeSlots = freeSlots + free end
                bags[#bags + 1] = bag
            end
        end
    end
    return freeSlots, bags
end

function Character.hasGeneralBagSpace(required)
    local free = generalBags()
    return free and free >= (required or 1) or nil
end

local function openMerchant(snapshot, vendor)
    if not vendor or snapshot.playerMap ~= vendor.map then return end
    local npc = F.creatureID("npc")
    if not npc then return end
    local matches = vendor.npc == npc
    for _, id in ipairs(vendor.npcs or {}) do if id == npc then matches = true break end end
    local frame = F.plain(MerchantFrame)
    if matches and read(field(frame, "IsVisible", "function"), frame) == true then return npc end
end

local function merchantSlot(item)
    local count = read(GetMerchantNumItems)
    if not E.integer(count) or count > 80 then return end
    local match, link
    for index = 1, count do
        local entry = read(GetMerchantItemLink, index)
        local _, id = app.Gear.itemReference(entry)
        if id == item then
            if match then return end
            match, link = index, entry
        end
    end
    return match, link
end

function Character.merchantItemQuote(snapshot, vendor, item)
    local npc, api = openMerchant(snapshot, vendor), C_MerchantFrame
    if not npc then return end
    local match, link = merchantSlot(item)
    local quote, status
    if match and api then
        local row = read(api.GetItemInfo, match)
        local price, bundle, stock = coinOffer(row)
        if price and price > 0 and bundle == 1 then
            quote = { price = price, stock = stock, link = link, affordable = read(CanAffordMerchantItem, match) == true,
                room = Character.hasGeneralBagSpace() }
            status = "available"
        elseif field(row, "numAvailable", "number") == 0 then
            status = "soldOut"
        end
        if read(GetMerchantItemLink, match) ~= link then quote, status = nil, nil end
    end
    if openMerchant(snapshot, vendor) == npc then return quote, status or "unknown" end
end

local function farmBagsFull(item, stock, itemFamily)
    local api, indexes = C_Container, Enum and Enum.BagIndex
    if not api or not indexes or not E.integer(stock) then return end
    local full = {}
    for _, key in ipairs(carriedBags) do
        local bag = F.plain(indexes[key])
        if not E.integer(bag) then return end
        local free, family = read(api.GetContainerNumFreeSlots, bag)
        if itemFamily == nil then
            if free ~= 0 then return end
            full[#full + 1] = bag
        else
            local slots = read(api.GetContainerNumSlots, bag)
            if not E.integer(slots) or slots > 100 then return end
            if slots > 0 then
                if not E.integer(free) or free > slots or not E.integer(family) then return end
                local compatible = family == 0 or (itemFamily > 0 and read(bit and bit.band, family, itemFamily))
                if compatible == nil then return end
                if compatible == true or (type(compatible) == "number" and compatible ~= 0) then
                    if free > 0 then return end
                    full[#full + 1] = bag
                end
            end
        end
    end
    if #full == 0 then return end
    if stock == 0 then return true end
    local maximum = read(C_Item and C_Item.GetItemMaxStackSizeByID, item)
    if not E.integer(maximum) or maximum == 0 then return end
    local counted = 0
    for _, bag in ipairs(full) do
        local slots = read(api.GetContainerNumSlots, bag)
        if not E.integer(slots) or slots > 100 then return end
        for slot = 1, slots do
            local entry = read(api.GetContainerItemInfo, bag, slot)
            if field(entry, "itemID", "number") == item then
                local count = field(entry, "stackCount", "number")
                if count ~= maximum then return end
                counted = counted + count
            end
        end
    end
    if counted == stock then return true end
end

local function reagentStack(row, materials, carried)
    local id = field(row, "itemID", "number")
    local count = field(row, "stackCount", "number")
    if not materials[id] or not E.integer(count) or count == 0
        or not E.integer(carried[id]) or count > carried[id]
        or field(row, "isBound", "boolean") ~= false or field(row, "isLocked", "boolean") ~= false then return end
    local link = field(row, "hyperlink", "string")
    local reference, linkedID = app.Gear.itemReference(link)
    if linkedID ~= id then return end
    local limit = read(C_Item and C_Item.GetItemMaxStackSizeByID, link)
    if E.integer(limit) and limit > count then return reference, limit - count, limit end
end

function Character.reagentBagRoom(materials, carried, itemFamily)
    local free, bags = generalBags(itemFamily)
    local partial = {}
    if free and free > 0 then return true, partial end
    if not bags or not carried then return nil, partial end
    local api = C_Container
    for _, bag in ipairs(bags) do
        local count = read(api.GetContainerNumSlots, bag)
        if E.integer(count) and count <= 100 then
            for slot = 1, count do
                local row = read(api.GetContainerItemInfo, bag, slot)
                local reference, room, limit = reagentStack(row, materials, carried)
                if reference and (not partial[reference] or room > partial[reference].room) then
                    partial[reference] = { room = room, limit = limit }
                end
            end
        end
    end
    return nil, partial
end

function Character.materialRoom(item, count)
    if not E.integer(count) then return end
    local family = read(C_Item and C_Item.GetItemFamily, item)
    local free, partial = Character.reagentBagRoom({ [item] = true }, { [item] = count }, family)
    return free == true or next(partial) ~= nil
end

local function gatheringRecipeKnown(snapshot, context, recipe)
    if context.trade or recipe.id == shaker.recipe then return (snapshot.recipes or {})[recipe.id] ~= nil end
    if context.materialRecipes and context.materialRecipes[recipe.id] then return true end
    local api = not recipe.native and ownTradeSkillAPI()
    return api and checkedSchematic(api, recipe, recipe.profession) ~= nil
end

local function captureHerbGathering(snapshot, state, context)
    local wanted, prefs = state.craft, state.prefs
    if not wanted or wanted.gear or prefs.goal ~= "professions" or prefs.professionFocus or prefs.content == "pvp"
        or state.progress[wanted.key] or state.later[wanted.key] or app.State.isPaused(state)
        or context.merchant or context.auction or context.mail or context.playerTrade or app.Bank.isOpen() then return end
    local recipe = app.Professions.stockRecipe(wanted, snapshot.nativeRecipe)
    local output = recipe and snapshot.carried[recipe.output]
    if not recipe or not recipe.profession or not E.integer(output) or output >= wanted.target then return end
    local position = E.value(snapshot, "position")
    if not position or read(IsInInstance) ~= false then return end
    if prefs.sessionSeconds then
        local remaining = app.State.sessionRemaining(state, snapshot.serverTime)
        if not remaining or remaining == 0 then return end
    end

    local profile = app.Pack.herbalism
    local approaches = {}
    for _, herb in ipairs(profile.herbs) do
        if E.integer(snapshot.carried[herb.item]) and app.Professions.usesMaterial(recipe, herb.item) then
            for _, site in ipairs(herb.sites) do
                if site.map == position.map then
                    local point = F.mapPoint(site.map, site.x, site.y)
                    local distance = app.Routes.distance(position, point)
                    if distance and distance <= app.Routes.serviceRange then
                        approaches[herb.item] = { herb = herb, point = point, name = site.name }
                    end
                end
            end
        end
    end
    if not next(approaches) then return end

    local herbalism, hasProfession
    for _, skill in pairs(snapshot.professionSlots or Character.professionSlots() or {}) do
        if skill.id == profile.skill then herbalism = skill.rank end
        if skill.id == recipe.profession and skill.rank > 0 then hasProfession = true end
    end
    if not (herbalism and hasProfession and gatheringRecipeKnown(snapshot, context, recipe)) then return end
    for id, option in pairs(approaches) do
        if herbalism >= option.herb.minimumSkill then
            local family = read(C_Item and C_Item.GetItemFamily, id)
            local empty, stacks = Character.reagentBagRoom({ [id] = true }, snapshot.carried, family)
            option.space, option.rank = empty == true or next(stacks) ~= nil, herbalism
            snapshot.herbGathering = snapshot.herbGathering or {}
            snapshot.herbGathering[id] = option
        end
    end
end

-- Only the open, selected schematic can support this preview. Do not
-- attach it to craftEquipment, which changes explicit Stock requests.
local function selectedCraftGear(snapshot)
    local recipe = snapshot.selectedRecipe
    local observed = recipe and snapshot.recipes[recipe.id]
    if not observed or not observed.ready or recipe.outputPerCraft ~= 1 then return end
    local output = read(C_TradeSkillUI.GetRecipeOutputItemData, recipe.id)
    local link = field(output, "hyperlink", "string")
    local _, id = app.Gear.itemReference(link)
    if id ~= recipe.output or field(output, "itemID", "number") ~= id then return end
    local item, unique = singleEquipment(id, link, snapshot)
    if item and not unique and item.setID == false and bagCount(id) == 0
        and Character.hasGeneralBagSpace() then return item end
end

local function captureCraftEquipment(snapshot, wanted)
    local selected = wanted and wanted.gear and app.Professions.stockRecipe(wanted)
    for _, recipe in ipairs(app.Pack.recipes) do
        local slotKey = singleSlots[recipe.equipmentSlot]
        local live = snapshot.recipes and snapshot.recipes[recipe.id]
        if slotKey and (selected == recipe or live) then
            if selected == recipe then
                local slot = equipmentSlot(C_Item or {}, { key = slotKey })
                local _, worn = app.Gear.itemReference(slot.link)
                if worn == recipe.output then
                    snapshot.equippedCraftEquipment = worn
                    return
                end
            end
            local count = bagCount(recipe.output)
            local owned = E.integer(count) and count > 0
            local item
            if owned then
                item = carriedComparison(recipe.output, nil, snapshot)
            elseif count == 0 and live then
                local output = read(C_TradeSkillUI.GetRecipeOutputItemData, recipe.id, nil, nil, nil, nil)
                local link = field(output, "hyperlink", "string")
                local _, id = app.Gear.itemReference(link)
                local reportedID = field(output, "itemID", "number")
                if id == recipe.output and (reportedID == nil or reportedID == id) then
                    item = compareEquipment(link, snapshot)
                end
            end
            if item and item.slot == recipe.equipmentSlot and fillsEmptySlot(item) then
                snapshot.craftEquipment = { recipe = recipe, item = item, owned = owned,
                    ready = live and live.ready, bagSpace = not owned and Character.hasGeneralBagSpace() or nil }
                return
            end
        end
    end
end

local function itemStackAndBinding(link)
    if not C_Item or type(C_Item.GetItemInfo) ~= "function" then return end
    local _, _, _, _, _, _, _, stack, _, _, _, _, _, binding = C_Item.GetItemInfo(link)
    return stack, binding
end

local function craftBagStacks(bags, output)
    local stacks, api = {}, C_Container
    for _, bag in ipairs(bags) do
        local slots = read(api.GetContainerNumSlots, bag)
        if E.integer(slots) and slots <= 100 then
            for slot = 1, slots do
                local row = read(api.GetContainerItemInfo, bag, slot)
                local id = field(row, "itemID", "number")
                if E.integer(id) and (not output or output == id) then
                    local matching = stacks[id] or {}
                    matching[#matching + 1] = row
                    stacks[id] = matching
                end
            end
        end
    end
    return stacks
end

local function craftOutputRoom(recipe, carried, free, bags, wanted, observation)
    if free >= wanted then return wanted end
    local id = recipe.output
    local maximum = read(C_Item and C_Item.GetItemMaxStackSizeByID, id)
    -- A confirmed empty normal slot holds at least one output even before stack metadata loads.
    if not E.integer(maximum) or maximum == 0 then maximum = 1 end
    local room = math.min(wanted, free * maximum)
    if room >= wanted then return room end
    if observation and carried[id] == nil then carried[id] = F.itemCount(id) or false end
    if not E.integer(carried[id]) or carried[id] == 0 then return room end

    local output = read(C_TradeSkillUI and C_TradeSkillUI.GetRecipeOutputItemData, recipe.id)
    local link = field(output, "hyperlink", "string")
    local reference, linkedID = app.Gear.itemReference(link)
    local outputID = field(output, "itemID", "number")
    if linkedID ~= id or (outputID and outputID ~= id) then return room end
    local _, binding = read(itemStackAndBinding, link)
    local unbound = F.plain(Enum and Enum.ItemBind and Enum.ItemBind.None)
    if not E.integer(unbound) or binding ~= unbound then return room end

    local stacks
    if observation then
        observation.stacks = observation.stacks or craftBagStacks(bags)
        stacks = observation.stacks
    else
        stacks = craftBagStacks(bags, id)
    end
    local materials = { [id] = true }
    local headroom, counted = 0, 0
    for _, row in ipairs(stacks[id] or {}) do
        local ref, roomInStack, limit = reagentStack(row, materials, carried)
        if ref == reference then
            headroom = headroom + roomInStack
            counted = counted + limit - roomInStack
        end
    end
    if counted > carried[id] then return room end
    return math.min(wanted, room + headroom)
end

function Character.skillOutputRoom(recipe, wanted, observation)
    if not observation.scanned then
        observation.free, observation.bags = generalBags()
        observation.carried = {}
        observation.scanned = true
    end
    if not observation.bags then return end
    return craftOutputRoom(recipe, observation.carried, observation.free, observation.bags, wanted, observation)
end

function Character.captureCraftOutputRoom(snapshot, craft)
    local selected = app.Professions.stockRecipe(craft, snapshot.nativeRecipe)
    local carried, live = snapshot.carried, snapshot.recipes
    local amount = selected and carried and carried[selected.output]
    if not live then return end
    local free, bags = generalBags()
    if not bags then return end
    local function measure(recipe, needed)
        local observed = live[recipe.id]
        if observed and observed.ready and E.integer(carried[recipe.output]) then
            local perCraft = recipe.outputPerCraft or 1
            local wanted = app.Professions.craftCount(recipe, needed) * perCraft
            local room = craftOutputRoom(recipe, carried, free, bags, wanted)
            if room > 0 then observed.outputRoom = room end
        end
    end
    if snapshot.reviewTransmute then
        for _, id in ipairs(app.Pack.alchemyTransmutes.recipes) do measure(app.Professions.transmutes[id], 1) end
    end
    if snapshot.reviewSalt then measure(refinedSalt, 1) end
    if E.integer(amount) and amount < craft.target then
        measure(selected, craft.target - amount)
        for _, recipe in ipairs(app.Pack.recipes) do
            if recipe ~= selected and selected.inputs[tostring(recipe.output)] then measure(recipe, 10) end
        end
    end
end

local function merchantMaterial(index, row, link, reference, price, bundle, stock)
    local title = F.name(field(row, "name", "string"))
    if not title or field(row, "isQuestStartItem", "boolean") ~= false then return end
    local maximum = read(GetMerchantItemMaxStack, index)
    local stack, binding = read(itemStackAndBinding, link)
    if not E.integer(maximum) or not E.integer(stack) then return end
    local limit = stock == -1 and math.min(maximum, stack) or math.min(maximum, stack, stock)
    local bundles = math.floor(limit / bundle)
    if bundles < 1 then return end
    local unbound = Enum and Enum.ItemBind and F.plain(Enum.ItemBind.None)
    return { name = title, link = link, price = price, bundle = bundle, bundles = bundles,
        stock = stock,
        reference = E.integer(unbound) and binding == unbound and reference or nil, stackLimit = stack,
        affordable = read(CanAffordMerchantItem, index) == true }
end

local function fitMerchantMaterials(materials, emptySlot, partial)
    for _, offers in pairs(materials) do
        for _, offer in ipairs(offers) do
            local matching = partial[offer.reference]
            if emptySlot then
                offer.fittingBundles = offer.bundles
            elseif matching and matching.limit == offer.stackLimit and matching.room >= offer.bundle then
                offer.fittingBundles = math.min(offer.bundles, math.floor(matching.room / offer.bundle))
                offer.usesCarriedStack = true
            end
        end
    end
end

function Character.merchantReagentQuote(snapshot, vendor, item)
    local npc, api = openMerchant(snapshot, vendor), C_MerchantFrame
    if not npc then return end
    local index, link = merchantSlot(item)
    if not (index and api) then return nil, "unknown" end
    local row = read(api.GetItemInfo, index)
    local price, bundle, stock = coinOffer(row)
    local quote
    if price then
        local reference = app.Gear.itemReference(link)
        quote = merchantMaterial(index, row, link, reference, price, bundle, stock)
        if quote then
            local offers = { [item] = { quote } }
            local empty, partial = Character.reagentBagRoom(offers, { [item] = F.itemCount(item) })
            fitMerchantMaterials(offers, empty, partial)
        end
    end
    if openMerchant(snapshot, vendor) ~= npc then return end
    if read(GetMerchantItemLink, index) ~= link then return nil, "unknown" end
    if quote then return quote, "available" end
    return nil, field(row, "numAvailable", "number") == 0 and "soldOut" or "unknown"
end

local function captureMerchant(snapshot, prefs, recipe, undermine)
    local count, api = read(GetMerchantNumItems), C_MerchantFrame
    if not E.integer(count) or not api then return end
    local bags, equipment, materials = {}, {}, {}
    local realOffers = undermine and undermine.open and count <= 80 and {} or nil
    local gear = not prefs.goal or prefs.goal == "gear"
    local comparedSlots = {}
    for index = 1, math.min(count, 80) do
        local link = read(GetMerchantItemLink, index)
        local reference, id = app.Gear.itemReference(link)
        local reagent = id and recipe and app.Professions.usesMaterial(recipe, id)
        local bag, piece, realPiece = id and gear and app.Gear.vendorItem[id], false, false
        if id and gear and not bag and not prefs.compareItem then
            local itemID, _, _, kind = read(C_Item and C_Item.GetItemInfoInstant, link)
            if itemID == id and (singleSlots[kind] or (realOffers and pairedSlots[kind])) and bagCount(id) == 0 then
                piece = singleSlots[kind]
                realPiece = realOffers ~= nil
            end
        end
        if reagent or bag or piece or realPiece then
            local row = read(api.GetItemInfo, index)
            if realPiece then
                if realOffers[id] == nil then realOffers[id] = realOffer(index, row, link, snapshot) or false
                else realOffers[id] = false end
            end
            local price, bundle, stock = coinOffer(row)
            if price and reagent then
                local offer = merchantMaterial(index, row, link, reference, price, bundle, stock)
                if offer then
                    materials[id] = materials[id] or {}
                    table.insert(materials[id], offer)
                end
            end
            if bundle == 1 and bag then
                bags[id] = { price = price }
            elseif bundle == 1 and piece then
                local item = compareEquipment(link, snapshot, comparedSlots)
                local suitable = item and fillsEmptySlot(item)
                if item and not suitable and prefs.goal == "gear" then
                    local candidate, unique = ordinaryEquipment(link, snapshot, comparedSlots, item)
                    suitable = candidate and unique == false and (candidate.setID == false or E.integer(candidate.setID))
                end
                if suitable and read(GetMerchantItemLink, index) == link then
                    equipment[#equipment + 1] = {
                        id = id, item = item, price = price, affordable = read(CanAffordMerchantItem, index),
                    }
                end
            end
        end
    end
    snapshot.vendor, snapshot.vendorEquipment = bags, equipment
    if #equipment > 0 then
        snapshot.gearMerchant = F.name(read(UnitName, "npc"))
    end
    local emptySlot
    if next(materials) then
        local partial
        emptySlot, partial = Character.reagentBagRoom(materials, snapshot.carried)
        fitMerchantMaterials(materials, emptySlot, partial)
        snapshot.materialMerchant = { offers = materials }
    elseif #equipment > 0 then
        emptySlot = Character.hasGeneralBagSpace()
    end
    if #equipment > 0 then snapshot.gearBagSpace = emptySlot end
    if realOffers then
        undermine.offers = realOffers
        undermine.bagSpace = Character.hasGeneralBagSpace()
    end
end

local function questEquipment(quest, snapshot, kind, countRewards, getReward)
    local count = read(countRewards, quest.id)
    if not E.integer(count) then return end
    if count == 0 then return nil, 0 end
    local itemType = Enum and Enum.TooltipDataType and F.plain(Enum.TooltipDataType.Item)
    if not E.integer(itemType) then return end
    local comparisons = {}
    for index = 1, math.min(count, 12) do
        local _, _, quantity, _, usable, id = read(getReward, index, quest.id)
        if quantity == 1 and usable == true and E.integer(id) and id > 0 then
            local data = read(C_TooltipInfo.GetQuestLogItem, kind, index, quest.id, false)
            if field(data, "type", "number") == itemType and field(data, "id", "number") == id then
                local link = field(data, "hyperlink", "string")
                local _, linkID = app.Gear.itemReference(link)
                if linkID == id then
                    local comparison = compareEquipment(link, snapshot)
                    if comparison and comparison.title and comparison.worn and not comparison.check then
                        if (quest.shareable or quest.listedGearKind) and comparison.inventorySlot and #comparison.worn == 1 then
                            local simple, unique = simpleItemLimit(C_Item, link)
                            comparison.ordinaryQuestGear = simple == true and not unique
                        end
                        comparisons[#comparisons + 1] = comparison
                    end
                end
            end
        end
    end
    return #comparisons > 0 and comparisons or nil, count
end

-- Read these only for otherwise eligible coin comparisons. Unknown or
-- nonempty reward lists cannot establish a coin-only hand-in.
function Character.emptyQuestExtras(id)
    local currencies = read(C_QuestLog and C_QuestLog.GetQuestRewardCurrencies, id)
    local spells = read(C_QuestInfoSystem and C_QuestInfoSystem.GetQuestRewardSpells, id)
    return type(currencies) == "table" and type(spells) == "table"
        and read(function() return next(currencies) == nil and next(spells) == nil end) == true
end

-- Inspect only the single reward of an eligible local delivery. Keep it
-- separate from native shared waypoints and merchant planning.
function Character.listedQuestReward(quest, snapshot)
    if not C_TooltipInfo or type(C_TooltipInfo.GetQuestLogItem) ~= "function" then return end
    local kind = quest.listedGearKind
    local choices = kind == "choice"
    local items, count
    if choices then
        items, count = questEquipment(quest, snapshot, kind, GetNumQuestLogChoices, GetQuestLogChoiceInfo)
        quest.choiceGear = items
    else
        items, count = questEquipment(quest, snapshot, kind, GetNumQuestLogRewards, GetQuestLogRewardInfo)
        quest.fixedGear = items
    end
    if count == 1 and items then
        Character.captureSavedGear(snapshot)
        snapshot.questGear = true
        quest.gearRewardSlots, quest.gearRewardChoices = 1, choices and 1 or 0
        return quest
    end
end

local function captureQuestEquipment(snapshot, wristQuest)
    if not C_QuestLog or not C_TooltipInfo or type(C_TooltipInfo.GetQuestLogItem) ~= "function" then return end
    for _, quest in ipairs(snapshot.quests) do
        if (wristQuest == quest.id or (not wristQuest and quest.shareable))
            and read(C_QuestLog.ShouldShowQuestRewards, quest.id) == true then
            local fixed, choices
            quest.fixedGear, fixed = questEquipment(quest, snapshot, "reward", GetNumQuestLogRewards, GetQuestLogRewardInfo)
            quest.choiceGear, choices = questEquipment(quest, snapshot, "choice", GetNumQuestLogChoices, GetQuestLogChoiceInfo)
            if fixed ~= nil and choices ~= nil then quest.gearRewardSlots = fixed + math.min(1, choices) end
            quest.gearRewardChoices = choices
            if quest.fixedGear or quest.choiceGear then snapshot.questGear = true end
        end
    end
end

local function savedSetItems()
    local api = C_EquipmentSet
    if read(api and api.CanUseEquipmentSets) ~= true then return end
    local sets = read(api.GetEquipmentSetIDs)
    if type(sets) ~= "table" then return end
    local result = {}
    -- The 71346 Equipment Manager allows ten saved sets.
    local readable = #sets <= 10
    for index = 1, math.min(#sets, 10) do
        local id = F.plain(sets[index])
        local items = E.integer(id) and read(api.GetItemIDs, id)
        if type(items) == "table" then
            for _, item in pairs(items) do
                item = F.plain(item)
                if not E.integer(item) then
                    readable = false
                elseif item > 0 then
                    result[item] = true
                end
            end
        else
            readable = false
        end
    end
    return result, readable
end

local function lootDifficulty(profile)
    local inside, kind = read(IsInInstance)
    if inside ~= true or kind ~= "party" then return end
    local _, instanceKind, difficulty, _, _, _, _, map, _, dungeon = read(GetInstanceInfo)
    if instanceKind ~= "party" or map ~= profile.map or not E.integer(difficulty) or difficulty == 0 then return end
    if profile.dungeonID and E.integer(dungeon) and dungeon > 0 then
        if dungeon == profile.dungeonID then return difficulty, true end
        return
    end
    return difficulty
end

local function equippedLoot(item, kind, reference)
    local slots = pairedSlots[kind] or (singleSlots[kind] and {{ key = singleSlots[kind] }}) or {}
    for _, slot in ipairs(slots) do
        local index = read(GetInventorySlotInfo, slot.key)
        if E.integer(index) and index > 0 then
            local ref, id = app.Gear.itemReference(read(GetInventoryItemLink, "player", index))
            if id == item and (not reference or reference == ref) then return true end
        end
    end
end

local function observeGearPossession(target, requireUnlocked)
    local carried, unconfirmed = carriedLink(target.id, target.reference, requireUnlocked)
    local observed = {
        equipped = equippedLoot(target.id, target.slot, target.reference),
        carried = carried, carriedUnconfirmed = unconfirmed,
    }
    if not (observed.equipped or observed.carried) then
        local carried, total = bagCount(target.id), F.itemCount(target.id, true)
        observed.carriedCount = carried
        observed.stockReadable = carried ~= nil and total ~= nil and total >= carried
        if observed.stockReadable and total > carried then observed.bankCopies = total - carried end
    end
    return observed
end

local function visibleRealLoot(open)
    if not open then return end
    local api = Enum and Enum.LootSlotType
    local currencyType = api and F.plain(api.Currency)
    local inside, kind = read(IsInInstance)
    if not E.integer(currencyType) or inside ~= true or (kind ~= "party" and kind ~= "raid") then return end
    local slots = read(GetNumLootItems)
    if not E.integer(slots) or slots == 0 or slots > 80 then return end
    for index = 1, slots do
        if not open.cleared[index] and read(GetLootSlotType, index) == currencyType then
            local _, _, count, currency, _, locked = read(GetLootSlotInfo, index)
            if currency == realCurrency and E.integer(count) and count > 0 and locked == false then
                return true, kind == "party"
            end
        end
    end
end

local function captureUndermineGear(snapshot, state, context, loot)
    local prefs, craft = state.prefs, state.craft
    local giver = app.Pack.weeklyDungeons.giverApproach
    if snapshot.playerMap ~= giver.map then context.undermineReviewed = nil end
    if prefs.content == "pvp" or (prefs.goal and prefs.goal ~= "gear") or prefs.compareItem or loot
        or (craft and craft.gear and not (state.progress[craft.key] or {}).client) then return end

    local items = {}
    for id, record in pairs(state.undermineGearItems or {}) do
        if equippedLoot(id, record.slot, record.reference) then
            state.undermineGearItems[id] = nil
        elseif (bagCount(id) or 0) > 0 then
            local link = carriedLink(id, record.reference)
            local item = link and ordinaryEquipment(link, snapshot)
            if item then items[#items + 1] = item end
        end
    end
    if #items > 0 then snapshot.undermineOwned = items end

    local target = app.Gear.pinnedReal(state, snapshot)
    if target then
        snapshot.pinnedReal = observeGearPossession(target, true)
        snapshot.pinnedReal.loot = snapshot.visibleReals
    end
    local position = E.value(snapshot, "position")
    local point = position and position.map == giver.map and F.mapPoint(giver.map, giver.x, giver.y, giver.id)
    local distance = app.Routes.distance(position, point)
    local nearby = distance and distance <= app.Routes.serviceRange
    if not (target or nearby) then return end
    local balance, info = F.characterCurrency(realCurrency)
    if balance == nil then return end
    if context.undermineReviewed ~= balance then context.undermineReviewed = nil end
    snapshot.facts.undermineReals = E.observed(balance, "Current character Undermine Real balance", snapshot.revision)
    if not nearby then return end
    local merchant = F.plain(MerchantFrame)
    if context.merchant and read(field(merchant, "IsVisible", "function"), merchant) == true
        and F.creatureID("npc") == giver.id then
        context.undermineReviewed = balance
        snapshot.undermineGear = { open = true }
        return
    end
    local cap = field(info, "maxQuantity", "number")
    if E.integer(cap) and cap > 0 and balance == cap and field(info, "useTotalEarnedForMaxQty", "boolean") == false
        and context.undermineReviewed ~= balance and not (context.merchant or snapshot.questDialogue) then
        snapshot.undermineGear = { point = point, cap = cap }
    end
end

function Character.observeGearEncounter(state, context, event, id, difficulty, success)
    local wanted, profile = app.Gear.lootGoal(state)
    if not wanted or F.plain(id) ~= profile.encounter then return false end
    local current = lootDifficulty(profile)
    if not current or F.plain(difficulty) ~= current then return false end
    success = F.plain(success)
    if event == "ENCOUNTER_START" or success == 0 or success == 1 then
        context.lootEncounter = { key = wanted.key, difficulty = current, defeated = success == 1 }
        if success == 1 then wanted.encounterSeen = true end
    end
    return true
end

local repairSlots = {
    "MainHandSlot", "SecondaryHandSlot", "RangedSlot", "HeadSlot", "ShoulderSlot", "ChestSlot",
    "WristSlot", "HandsSlot", "WaistSlot", "LegsSlot", "FeetSlot", "BackSlot",
}

function Character.nearbyVendor(snapshot, venues, range, refusedVendor)
    local position = E.value(snapshot, "position")
    if not position then return end
    local faction = E.value(snapshot, "faction")
    if faction ~= "Alliance" and faction ~= "Horde" then return end
    local best, bestDistance
    for _, vendor in ipairs(venues) do
        if vendor.map == position.map and vendor.id ~= refusedVendor and (not vendor.faction or vendor.faction == faction) then
            local data = read(C_Reputation and C_Reputation.GetFactionDataByID, vendor.reputation)
            local rank = field(data, "reaction", "number")
            if field(data, "factionID", "number") == vendor.reputation and field(data, "atWarWith", "boolean") == false
                and field(data, "isAccountWide", "boolean") == false and E.integer(rank) and rank >= 4 and rank <= 8 then
                local point = E.point(vendor.map, vendor.x, vendor.y)
                point.width, point.height, point.npc = position.width, position.height, vendor.id
                local distance = app.Routes.distance(position, point)
                if distance and distance <= range and (not best or distance < bestDistance) then
                    best, bestDistance = { name = vendor.name, point = point, range = range }, distance
                end
            end
        end
    end
    return best
end

local function repairLocation(snapshot, prefs, context)
    local refusedVendor
    local frame = F.plain(MerchantFrame)
    if context.merchant and read(field(frame, "IsVisible", "function"), frame) == true then
        local service = read(CanMerchantRepair)
        if service == true then return { name = F.name(read(UnitName, "npc")) or "Repair vendor", open = true } end
        if service == false then
            refusedVendor = F.creatureID("npc")
            if not refusedVendor then return end
        end
    end
    local range = prefs.sessionSeconds and app.Routes.arrivalRange or app.Routes.serviceRange
    return Character.nearbyVendor(snapshot, app.Pack.repairVendors.venues, range, refusedVendor)
end

local function repairSnapshot(snapshot, state, context)
    local prefs = state.prefs
    local flight = state.flight
    if prefs.goal or state.pinned or state.finish or (flight and (flight.pending or (flight.reservation and snapshot.taxiOpen)))
        or type(GetInventoryItemDurability) ~= "function" then return end
    local repair = repairLocation(snapshot, prefs, context)
    if not repair then return end
    for _, name in ipairs(repairSlots) do
        local slot = read(GetInventorySlotInfo, name)
        if E.integer(slot) and slot > 0 then
            local current, maximum = read(GetInventoryItemDurability, slot)
            if current == 0 and E.integer(maximum) and maximum > 0 then
                repair.maximum = maximum
                local link = read(GetInventoryItemLink, "player", slot)
                local _, item = app.Gear.itemReference(link)
                if item then repair.item, repair.itemLink = item, link end
                if repair.open then repair.quote, repair.ready = read(GetRepairAllCost) end
                return repair
            end
        end
    end
end

function Character.captureSavedGear(snapshot)
    if snapshot.savedSetsReadable == nil then
        snapshot.savedSetItems, snapshot.savedSetsReadable = savedSetItems()
    end
end

function Character.pvpEquipmentSlot(snapshot, key)
    if not C_Item then return end
    local worn = equipmentSlot(C_Item, { key = key })
    if worn.link then Character.captureSavedGear(snapshot) end
    return worn
end

function Character.reviewGear(item, snapshot)
    local link = item.itemLink
    if not link then
        local _, cached = read(C_Item and C_Item.GetItemInfo, item.item)
        link = cached
    end
    local _, id = app.Gear.itemReference(link)
    if id == item.item and C_Item then return compareEquipment(link, snapshot, {}, false, true) end
end

function Character.insigniaEquivalent(item, snapshot, context)
    local api, container, indexes = C_Item, C_Container, Enum and Enum.BagIndex
    local _, spell = read(api and api.GetItemSpell, item)
    if not E.integer(spell) or spell == 0 then return end
    for _, native in ipairs(pairedSlots.INVTYPE_TRINKET) do
        local slot = equipmentSlot(api, native)
        if slot.link then
            local _, equippedSpell = read(api.GetItemSpell, slot.link)
            if equippedSpell == spell then return slot.title or native.label end
        end
    end
    if not (container and indexes and api.GetItemInfoInstant) then return end
    if not context.carriedGearLocations then context.carriedGearLocations = discoverCarriedEquipment(container, indexes) end
    for _, entry in ipairs(context.carriedGearLocations) do
        if entry.kind == "INVTYPE_TRINKET" then
            local row = read(container.GetContainerItemInfo, entry.bag, entry.slot)
            local link = field(row, "hyperlink", "string")
            local _, carriedSpell = read(api.GetItemSpell, link)
            if field(row, "itemID", "number") == entry.id and carriedSpell == spell then
                local observed = compareEquipment(link, snapshot, {})
                if observed and observed.worn and not observed.check then return observed.title end
            end
        end
    end
end

function Character.capture(snapshot, state, context)
    if E.value(snapshot, "unsafe") ~= false then return end
    if context.realLoot then
        snapshot.visibleReals, snapshot.realLootDungeon = visibleRealLoot(context.realLoot)
        snapshot.realLootFromItem = context.realLoot.fromItem
    end
    local prefs = state.prefs
    local class = E.value(snapshot, "class")
    local loadout = class and activeLoadout() or nil
    snapshot.facts.loadout = E.observed(loadout, "Camelot active talent group and combat configuration", snapshot.revision)
    if class == "DRUID" then
        local form = read(GetShapeshiftFormID)
        if E.integer(form) then snapshot.feralWeaponForm = app.Pack.weaponProficiencies.feralForms[tostring(form)] end
    end
    if snapshot.groupQuest then
        local confirmed, current = context.groupLoadout or {}, loadout or {}
        if confirmed.group ~= current.group or confirmed.config ~= current.config then
            snapshot.groupQuest, context.groupQuest = nil, nil
        end
    end
    snapshot.groupRole = roles[prefs.role]
    if class == app.Pack.astralRecall.class then
        snapshot.facts.astralRecall = E.observed(astralRecall(), "Player spellbook, form, usability and cooldown", snapshot.revision)
    end
    snapshot.smallestBag = smallestBag()
    snapshot.repair = repairSnapshot(snapshot, state, context)
    local craft = state.craft
    local activeCraft = craft and not (state.progress[craft.key] or {}).client
    if prefs.goal == "professions" or prefs.goal == "skill" or context.skillSettings
        or (context.trainer and not prefs.goal and prefs.content ~= "pvp") then
        professionContext(snapshot, state, context)
    end
    captureStudy(snapshot, state, context)
    local openProfession
    if context.trade then
        snapshot.recipes, snapshot.selectedRecipe, openProfession, snapshot.selectedTransmute = activeRecipes()
        local readyTransmute = checkSharedTransmutes(snapshot)
        if prefs.sessionSeconds ~= nil then
            for id, recipe in pairs(snapshot.recipes) do
                if recipe.ready then
                    local spell = read(C_Spell and C_Spell.GetSpellInfo, id)
                    local milliseconds = field(spell, "castTime", "number")
                    if field(spell, "spellID", "number") == id and E.integer(milliseconds) then
                        recipe.castSeconds = milliseconds / 1000
                    end
                end
            end
        end
        snapshot.reviewTransmute = readyTransmute and not prefs.goal and prefs.content ~= "pvp" and not activeCraft
        context.materialRecipes = {}
        for id in pairs(snapshot.recipes) do context.materialRecipes[id] = true end
        local native = craft and craft.profession and app.Professions.stockRecipe(craft, snapshot.selectedRecipe)
        local observation = native and snapshot.recipes[native.id]
        context.nativeRecipe = observation and observation.requirements == true and observation.cooldown ~= nil and native or nil
    end
    captureProfessionReplacement(snapshot, prefs, context, openProfession)
    if craft and craft.profession then
        snapshot.nativeRecipe = app.Professions.stockRecipe(craft, snapshot.selectedRecipe or context.nativeRecipe)
    end
    captureSalt(snapshot, state, context, activeCraft)
    if (craft and craft.gear) or (snapshot.recipes and not prefs.compareItem and (not prefs.goal or prefs.goal == "gear")) then
        captureCraftEquipment(snapshot, craft)
        if not activeCraft and not (state.finish or state.pinned or context.craftRequest)
            and prefs.content ~= "pvp" and not (state.flight and (state.flight.pending or state.flight.reservation
                or (state.flight.spent or 0) > 0)) then
            snapshot.selectedCraftGear = selectedCraftGear(snapshot)
        end
    end
    if snapshot.commodityMarket then snapshot.materialRecipes = context.materialRecipes end
    if prefs.goal == "gear" and not prefs.compareItem and E.integer(state.vendorGearItem) then
        local item = carriedComparison(state.vendorGearItem, nil, snapshot)
        if fillsEmptySlot(item) then snapshot.ownedVendorGear = { id = state.vendorGearItem, item = item } end
    end
    if prefs.goal == "gear" then captureBagAcquisitions(snapshot) end
    local loot, profile = app.Gear.lootGoal(state)
    if loot then
        local count = bagCount(profile.item)
        local equipped = equippedLoot(profile.item, profile.slot or "INVTYPE_FINGER")
        local instance, inWing = lootDifficulty(profile)
        local encounter = context.lootEncounter
        if encounter and encounter.difficulty ~= instance then
            context.lootEncounter, encounter = nil, nil
        end
        local current = encounter and encounter.key == loot.key and encounter
        local observed = {
            owned = (E.integer(count) and count > 0) or equipped, equipped = equipped,
            stockReadable = E.integer(count), instance = instance, inWing = inWing, encounter = current,
        }
        if profile.accessItem then
            local keyCount = (snapshot.chainItems or {})[profile.accessItem]
            local group = E.value(snapshot, "groupSize")
            local level = E.value(snapshot, "level")
            observed.accessItem = profile.accessItem
            if instance and F.creatureID("target") == profile.creature then
                observed.inWing = true
                local dead = read(UnitIsDeadOrGhost, "target")
                if type(dead) == "boolean" then observed.targetDead = dead end
            end
            observed.groupAccess = context.gearGroupAccess == loot.key and E.integer(group) and group > 1
            observed.hasAccess = observed.inWing or current or observed.groupAccess
                or (keyCount and keyCount > 0) or equippedLoot(profile.accessItem, "INVTYPE_FINGER")
            observed.needsAccess = keyCount == 0 and not (observed.hasAccess or observed.owned or state.progress[loot.key])
                and observed.stockReadable and class == profile.class and E.integer(level) and level >= profile.minimumLevel
        end
        snapshot.gearLoot = observed
    end
    if prefs.compareItem and prefs.goal == "gear" then
        snapshot.gearComparison = carriedComparison(prefs.compareItem, prefs.compareRef, snapshot)
    elseif not prefs.goal or prefs.goal == "gear" then
        captureQuestEquipment(snapshot)
        if not app.State.isPaused(state) then captureCarriedEquipment(snapshot, context) end
    elseif snapshot.wristDialogue and snapshot.wristDialogue.progress then
        captureQuestEquipment(snapshot, snapshot.wristDialogue.progress)
    elseif snapshot.setDialogue and snapshot.setDialogue.progress then
        captureQuestEquipment(snapshot, snapshot.setDialogue.progress)
    end
    captureUndermineGear(snapshot, state, context, loot)
    local coin = app.Gear.pinnedCoin(state, snapshot)
    if coin then snapshot.pinnedCoin = observeGearPossession(coin, true) end
    if craft or prefs.goal == "professions" or prefs.goal == "tierpattern" or context.craftRequest or snapshot.reviewTransmute or snapshot.reviewSalt
        or snapshot.selectedCraftGear or (snapshot.craftEquipment and not snapshot.craftEquipment.owned) then
        snapshot.carried = {}
        snapshot.itemNames = {}
        snapshot.materialVendor = {}
        local protected = prefs.materialReserve or {}
        local function item(id)
            local key = app.Professions.resource(id)
            if snapshot.facts[key] then return end
            local count = bagCount(id)
            local available = count and math.max(0, count - (protected[id] or 0))
            snapshot.carried[id] = count
            snapshot.facts[key] = E.observed(available, "Accessible carried items after protected reserve", snapshot.revision)
            local title, _, _, _, _, _, _, _, _, _, vendor = read(C_Item and C_Item.GetItemInfo, id)
            snapshot.itemNames[id] = F.name(title)
            if E.integer(vendor) then snapshot.materialVendor[id] = vendor end
        end
        for _, recipe in ipairs(app.Pack.recipes) do
            item(recipe.output)
            for id in pairs(recipe.inputs) do item(tonumber(id)) end
        end
        if craft and craft.profession then item(craft.output) end
        local replacement = snapshot.professionReplacement
        if replacement and replacement.choice.pattern then item(replacement.choice.pattern) end
        local native = snapshot.nativeRecipe or snapshot.selectedRecipe
        if native then
            item(native.output)
            for id in pairs(native.inputs) do item(tonumber(id)) end
        end
        if snapshot.selectedRecipe and snapshot.selectedRecipe ~= native then item(snapshot.selectedRecipe.output) end
    end
    if craft then captureHerbGathering(snapshot, state, context) end
    if activeCraft or snapshot.reviewTransmute or snapshot.reviewSalt then
        Character.captureCraftOutputRoom(snapshot, craft)
    end
    if context.merchant then
        local recipe
        local focused = prefs.goal == "professions" and not prefs.professionFocus
            or prefs.goal == "gear" and craft and craft.gear
        if focused and craft and not (state.progress[craft.key] and state.progress[craft.key].client)
            and context.materialRecipes and context.materialRecipes[craft.id] then
            recipe = app.Professions.stockRecipe(craft, snapshot.nativeRecipe)
            local amount = recipe and snapshot.carried[recipe.output]
            if not E.integer(amount) or amount >= craft.target then recipe = nil end
        end
        if recipe or not prefs.goal or prefs.goal == "gear" then
            captureMerchant(snapshot, prefs, recipe, snapshot.undermineGear)
            if recipe then snapshot.materialRecipes = context.materialRecipes end
        end
    end
    local comparison = snapshot.gearComparison
    if snapshot.selectedCraftGear or snapshot.questGear or snapshot.carriedEquipment or snapshot.carriedWeapons
        or snapshot.carriedHandLayout or snapshot.carriedAccessories
        or snapshot.undermineOwned or (prefs.goal == "gear" and snapshot.vendorEquipment and #snapshot.vendorEquipment > 0)
        or (snapshot.undermineGear and next(snapshot.undermineGear.offers or {}))
        or (comparison and comparison.worn and not comparison.check) then
        snapshot.savedSetItems, snapshot.savedSetsReadable = savedSetItems()
    end
    local farm = context.farm
    snapshot.farmActive = farm ~= nil
    snapshot.farmItem = farm and farm.item
    snapshot.farmTarget = app.FarmTravel.active(state, snapshot)
    snapshot.autoFarmWindow, snapshot.openFarmRates = app.Economy.autoFarmWindow(state, snapshot)
    if snapshot.openFarmRates and not snapshot.serverTime then
        local now = read(GetServerTime)
        if E.integer(now) and now > 0 then snapshot.serverTime = now end
    end
    local observing = context.autoLoot and E.finite(snapshot.observedAt)
        and snapshot.observedAt >= context.autoLoot and snapshot.observedAt - context.autoLoot <= 5
    local farming = not prefs.goal or prefs.goal == "gold" or snapshot.farmActive
    local position = E.value(snapshot, "position")
    local recipe = activeCraft and app.Professions.stockRecipe(craft, snapshot.nativeRecipe)
    if prefs.content ~= "pvp" and position and (farming or activeCraft) then
        snapshot.gatheringRanks = {}
        local slots
        for _, profile in ipairs(gatheringProfiles) do
            local catalog, relevant = profile.catalog, false
            for _, site in ipairs(catalog.areas) do
                if site.map == position.map then relevant = true break end
            end
            if not relevant and recipe then
                for _, item in ipairs(profile.items) do
                    if app.Professions.usesMaterial(recipe, item) then relevant = true break end
                end
            end
            if relevant and (catalog ~= mining or read(IsInInstance) == false) then
                slots = slots or snapshot.professionSlots or Character.professionSlots() or {}
                snapshot.gatheringRanks[catalog.skill] = Character.gatheringRank(slots, catalog)
            end
        end
        if (prefs.goal == "gold" or snapshot.autoFarmWindow or snapshot.openFarmRates or observing or (snapshot.farmTarget and snapshot.farmTarget.autoDeadline))
            and E.value(snapshot, "groupSize") == 0 and read(IsInInstance) == false then
            for _, herb in ipairs(herbalism.herbs) do
                for _, site in ipairs(herb.sites) do
                    if site.map == position.map then
                        slots = slots or snapshot.professionSlots or Character.professionSlots() or {}
                        snapshot.gatheringRanks[herbalism.skill] = Character.gatheringRank(slots, herbalism)
                        break
                    end
                end
            end
        end
        local needsMining = recipe and (app.Professions.usesMaterial(recipe, mining.ore)
            or app.Professions.usesMaterial(recipe, mining.crystal) or app.Professions.usesMaterial(recipe, mining.heavyOre))
        if snapshot.gatheringRanks[mining.skill] and needsMining and (prefs.goal == "professions" or prefs.goal == "gear")
            and not prefs.professionFocus and not state.later[craft.key] and not app.State.isPaused(state)
            and (not prefs.sessionSeconds or (app.State.sessionRemaining(state, snapshot.serverTime) or 0) > 0)
            and gatheringRecipeKnown(snapshot, context, recipe) then
            for _, skill in pairs(slots) do
                if skill and skill.id == recipe.profession and skill.rank > 0 then
                    snapshot.miningForRecipe = true
                    break
                end
            end
        end
    end
    if (snapshot.gatheringRanks or {})[herbalism.skill] then
        snapshot.herbRoom = {}
        for _, herb in ipairs(herbalism.herbs) do
            local id = herb.item
            if app.Economy.materialArea(snapshot, id, true) then
                local profile, count = app.Economy.byItem[id], bagCount(id)
                snapshot[profile.stockField] = count
                if E.integer(count) then
                    snapshot.herbRoom[id] = Character.materialRoom(id, count)
                end
            end
        end
    end
    local area, localMaterial
    if farming or craft then area, localMaterial = app.Economy.localSource(snapshot) end
    local goldAreas = {}
    if (prefs.goal == "gold" or snapshot.autoFarmWindow or snapshot.openFarmRates or observing) and position then
        for _, profile in ipairs(app.Economy.materials) do
            goldAreas[profile.item] = app.Economy.materialArea(snapshot, profile.item, true)
        end
    end
    local sampleItem = farm and farm.item or context.farmRequest
    if sampleItem then area = app.Economy.materialArea(snapshot, sampleItem, true) or area end
    if position and area and position.map == (area.measurementMap or area.map) then
        local subzone = F.name(read(GetSubZoneText))
        if area.areaID then
            local name = F.name(read(C_Map and C_Map.GetAreaInfo, area.areaID))
            if subzone and name == subzone then snapshot.subzone = area.destination end
        else
            local locale = read(GetLocale)
            if locale == "enUS" or locale == "enGB" then snapshot.subzone = subzone end
        end
        if not snapshot.subzone and subzone then
            for _, source in ipairs(app.Economy.materials) do
                local nearby = goldAreas[source.item]
                if nearby and nearby.areaID and nearby ~= area
                    and F.name(read(C_Map and C_Map.GetAreaInfo, nearby.areaID)) == subzone then
                    snapshot.subzone = nearby.destination
                    break
                end
            end
        end
    end
    local market = snapshot.commodityMarket
    for _, profile in ipairs(app.Economy.materials) do
        local item = profile.item
        local goldStock = prefs.goal == "gold" and (profile.key == "linen" or (market and market.item == item)
            or (snapshot.commoditySale and snapshot.commoditySale.item == item))
        local localGathering = profile.gathering and localMaterial and profile.gathering == localMaterial.gathering
        local localMine = profile.mining and (farming or snapshot.miningForRecipe)
            and app.Economy.materialArea(snapshot, item, true)
        if (farming and (profile == localMaterial or localGathering)) or goldStock
            or goldAreas[item] or sampleItem == item or localMine then
            snapshot[profile.stockField] = snapshot[profile.stockField] or (snapshot.carried and snapshot.carried[item]) or bagCount(item)
            local _, _, _, _, _, _, _, _, _, _, vendor = read(C_Item and C_Item.GetItemInfo, item)
            snapshot[profile.vendorField] = E.integer(vendor) and vendor or nil
        end
        local count = snapshot[profile.stockField]
        if localMine and E.integer(count) then
            snapshot.miningRoom = snapshot.miningRoom or {}
            snapshot.miningRoom[item] = Character.materialRoom(item, count)
        elseif not (profile.mining or profile.herb or snapshot.farmActive) then
            local forCraft = activeCraft and snapshot.carried and snapshot.carried[item]
                and app.Economy.materialArea(snapshot, item, true)
            if forCraft or (farming and (profile == localMaterial or localGathering or goldAreas[item])) then
                snapshot.farmRoom = snapshot.farmRoom or {}
                snapshot.farmRoom[item] = Character.materialRoom(item, count or snapshot.carried and snapshot.carried[item])
            end
        end
    end
    local measured = farm and farm.target and app.Economy.byItem[farm.item]
    if measured then
        local usesFamily = measured.herb or measured.mining
        local family = usesFamily and read(C_Item and C_Item.GetItemFamily, measured.item)
        if not usesFamily or E.integer(family) then
            snapshot.farmBagsFull = farmBagsFull(measured.item, snapshot[measured.stockField], usesFamily and family or nil)
        end
    end
end
