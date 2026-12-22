local _, app = ...
local Cenarion = { byOutput = {} }
app.Cenarion = Cenarion

local E, F, data = app.Evidence, app.Forever, app.Pack.cenarionGear
local professionNames = { [164] = "Blacksmithing", [165] = "Leatherworking", [197] = "Tailoring" }
local standings = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local faction = app.Pack.silithusTwilight.faction
for _, row in ipairs(data.recipes) do Cenarion.byOutput[row.output] = row end

function Cenarion.profile(wanted)
    local row = wanted and wanted.cenarion == true and Cenarion.byOutput[wanted.output]
    if row and wanted.id == row.spell and wanted.profession == row.skill and wanted.target == 1 then return row end
end

function Cenarion.eligibleProfiles(snapshot)
    local skills = {}
    for _, skill in pairs(snapshot.professionSlots or app.Character.professionSlots() or {}) do
        if skill then skills[skill.id] = skill end
    end
    local result = {}
    for _, row in ipairs(data.recipes) do
        if skills[row.skill] then result[#result + 1] = row end
    end
    return result
end

function Cenarion.requirements(row)
    return standings[row.standing] .. " with Cenarion Circle and " .. professionNames[row.skill] .. " " .. row.rank
end

function Cenarion.path(row)
    local vendor = data.vendors[row.vendor]
    return "Cenarion Circle " .. standings[row.standing] .. " > " .. vendor.name .. " > " .. row.name
end

function Cenarion.request(state, snapshot, item)
    local row = Cenarion.byOutput[tonumber(item)]
    if not row or not snapshot.compatible or E.value(snapshot, "unsafe") ~= false or state.prefs.content == "pvp" then return false end
    local eligible
    for _, option in ipairs(Cenarion.eligibleProfiles(snapshot)) do
        if option == row then eligible = true break end
    end
    if not eligible then return false end
    local wanted = state.craft
    if Cenarion.profile(wanted) ~= row or (state.progress[wanted.key] or {}).client then
        state.serial = state.serial + 1
        state.craft = {
            id = row.spell, output = row.output, target = 1, profession = row.skill, key = "stock:" .. state.serial,
            cenarion = true,
        }
    end
    state.prefs.goal, state.prefs.professionFocus = "professions", nil
    return true
end

function Cenarion.matchesCraft(wanted, recipe)
    local row = Cenarion.profile(wanted)
    if not row or not recipe.native or recipe.id ~= row.spell or recipe.output ~= row.output
        or recipe.profession ~= row.skill or recipe.outputPerCraft ~= 1 then return false end
    for item, quantity in pairs(row.inputs) do if recipe.inputs[item] ~= quantity then return false end end
    for item in pairs(recipe.inputs) do if not row.inputs[item] then return false end end
    return true
end

local function learnedRecipe(snapshot, wanted, row, context)
    if snapshot.nativeRecipe and Cenarion.matchesCraft(wanted, snapshot.nativeRecipe) then return true end
    local cached = context.cenarionKnowledge
    if cached and cached.key == wanted.key and cached.receipt then return true end
    local api = C_TradeSkillUI
    if context.trade then
        context.cenarionKnowledge = nil
        if not api or F.read(api.IsTradeSkillLinked) ~= false or F.read(api.IsTradeSkillGuild) ~= false
            or F.read(api.IsNPCCrafting) ~= false
            or F.field(F.read(api.GetBaseProfessionInfo), "professionID", "number") ~= row.skill
            or F.read(api.IsRecipeInSkillLine, row.spell, row.skill) ~= true then return end
        local info = F.read(api.GetRecipeInfo, row.spell)
        if F.field(info, "recipeID", "number") ~= row.spell then return end
        local learned = F.field(info, "learned", "boolean")
        if learned ~= nil and E.finite(snapshot.observedAt) then
            context.cenarionKnowledge = { key = wanted.key, learned = learned, at = snapshot.observedAt }
        end
        return learned
    end
    local now = snapshot.observedAt
    if cached and cached.key == wanted.key and E.finite(now) and now >= cached.at and now - cached.at < 300 then
        snapshot.cenarionRecipeRecheckAt = cached.at + 300
        return cached.learned
    end
end

function Cenarion.learned(wanted, context, id)
    local row = Cenarion.profile(wanted)
    context.cenarionKnowledge = row and row.spell == id and { key = wanted.key, receipt = true } or nil
end

function Cenarion.capture(state, snapshot, context)
    local wanted = state.craft
    local row = Cenarion.profile(wanted)
    if not row or (state.progress[wanted.key] or {}).client or state.prefs.goal ~= "professions"
        or state.prefs.content == "pvp" or E.value(snapshot, "unsafe") ~= false then return end
    local _, owned = app.Character.itemOwnership(row.slot, row.output)
    local seen = { row = row, owned = owned, vendor = data.vendors[row.vendor] }
    for _, skill in pairs(snapshot.professionSlots or app.Character.professionSlots() or {}) do
        if skill and skill.id == row.skill then seen.skill = skill.rank break end
    end
    if owned == true then
        app.State.record(state, wanted.key, "client", app.Journal.entry({
            title = row.name, item = row.output, label = "Gear acquired",
        }, snapshot.serverTime, snapshot.dailyWindow))
        return
    end
    seen.learned = learnedRecipe(snapshot, wanted, row, context)
    seen.standing, seen.remaining = F.reputationStanding(faction)
    seen.carried, seen.total = F.itemCount(row.pattern), F.itemCount(row.pattern, true)
    seen.needsReputation = seen.learned ~= true and seen.skill and seen.skill >= row.rank
        and seen.standing and seen.standing < row.standing
    if context.merchant and seen.learned == false and seen.carried == 0 and seen.total == 0
        and seen.skill and seen.skill >= row.rank and seen.standing and seen.standing >= row.standing then
        seen.offer = app.Character.merchantItemQuote(snapshot, seen.vendor, row.pattern)
    end
    snapshot.cenarionCraft = seen
end

function Cenarion.candidate(state, snapshot, wanted)
    local seen = snapshot.cenarionCraft
    if not seen then return nil, true end
    local row, vendor = seen.row, seen.vendor
    if seen.learned == true and snapshot.nativeRecipe and Cenarion.matchesCraft(wanted, snapshot.nativeRecipe) then return nil, false end
    local step = {
        key = wanted.key, goal = "professions", content = "pve", priority = 3, title = row.name, item = row.output,
        itemName = row.name, phase = "verify", fallback = true, unlockSummary = Cenarion.path(row),
        evidence = "Reviewed Forever pattern and current character evidence",
        recipeRecheckAt = snapshot.cenarionRecipeRecheckAt, flightIntent = wanted.key,
    }
    local function check(label, reason)
        step.label, step.reason = label, reason
        return step, true
    end
    if seen.learned == true then
        return check("Select learned recipe", "Select " .. row.name .. " in your own profession window to check its tools and materials.")
    end
    if not seen.skill or seen.skill < row.rank then
        return check("Check profession skill", "Learning this pattern needs " .. professionNames[row.skill] .. " " .. row.rank
            .. (seen.skill and (". Your current rank is " .. seen.skill .. ".") or ". Check your learned profession in the game."))
    end
    if not seen.standing then
        return check("Check faction standing", "The pattern requires " .. standings[row.standing] .. " standing with Cenarion Circle.")
    end
    if seen.needsReputation then
        step.priority = 0
        return check("Earn Cenarion reputation", "You are " .. standings[seen.standing] .. ". Reach " .. standings[row.standing]
            .. " to unlock the recipe for " .. row.name .. "."
            .. (seen.remaining and (" Your next standing is " .. seen.remaining .. " reputation away.") or ""))
    end
    if seen.learned ~= false then
        return check("Check known recipe", "Open your own profession window and check whether you already know this recipe.")
    end
    if seen.carried and seen.carried > 0 then
        step.item, step.itemName = row.pattern, nil
        step.bagAction = row.pattern
        return check("Learn carried recipe", "You carry the pattern. Learn it in the game to make " .. row.name .. ".")
    end
    if seen.total and seen.total > 0 then
        step.item, step.itemName = row.pattern, nil
        return check("Check stored recipe", "You already own the pattern. Check your stored items before looking for another.")
    end
    if seen.carried ~= 0 or seen.total ~= 0 or seen.owned ~= false then
        return check("Check owned items", "Check your current equipment, bags and bank before buying this pattern.")
    end
    local quote = seen.offer
    if quote then
        step.item, step.itemName, step.itemLink, step.destination = row.pattern, nil, quote.link, vendor.name
        if not quote.room then return check("Check bag space", "Free a regular bag slot for the pattern.") end
        local cash, cap = E.value(snapshot, "cash"), state.prefs.gearBudget
        local reserve = (state.prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
        local reason = "The merchant currently asks " .. quote.price .. " copper for the pattern for " .. row.name .. "."
        if not quote.affordable or not cap or cap < quote.price or not E.integer(cash) or cash - reserve < quote.price then
            return check("Review pattern price", reason .. " Check your Equipment cap, cash reserve and any outstanding fare.")
        end
        step.phase, step.fallback, step.costs = "acquire", nil, { cash = quote.price }
        return check("Buy recipe pattern", reason)
    end
    step.point = F.mapPoint(vendor.map, vendor.x, vendor.y, vendor.id)
    step.destination, step.travelLabel = vendor.name, "Find recipe vendor"
    if (app.Routes.distance(E.value(snapshot, "position"), step.point) or math.huge) > app.Routes.arrivalRange then
        step.sessionWork = "travel"
    end
    return check("Check recipe stock", "Ask " .. vendor.name .. " about the pattern for " .. row.name .. ".")
end
