local _, app = ...
local Professions = {}
app.Professions = Professions
local E = app.Evidence
local recipes, producers = {}, {}
for _, recipe in ipairs(app.Pack.recipes) do
    recipes[recipe.id], producers[recipe.output] = recipe, recipe
end
Professions.recipes = recipes
Professions.choices = app.Pack.professionChoices

function Professions.resource(id)
    return "bag:" .. id
end

function Professions.request(state, snapshot, id, quantity)
    local recipe = recipes[id]
    if not recipe or not E.integer(quantity) or quantity < 1 or quantity > 10 then return false end
    local present = snapshot.carried and snapshot.carried[recipe.output]
    if not E.integer(present) then return false end
    state.serial = state.serial + 1
    state.craft = { id = id, target = present + quantity, key = "stock:" .. state.serial }
    state.prefs.goal = "professions"
    state.prefs.professionFocus = nil
    return true
end

local function stockCosts(snapshot, recipe, quantity)
    local costs, deficit = {}, {}
    for id, input in pairs(recipe.inputs) do
        local key = Professions.resource(id)
        local available = E.value(snapshot, key)
        if not E.integer(available) then return end
        local count = input * quantity
        if count > available then deficit[#deficit + 1] = { id = tonumber(id), count = count - available } end
        costs[key] = count
    end
    table.sort(deficit, function(a, b) return a.id < b.id end)
    return costs, deficit
end

local function skillForChoice(choice, slots, english)
    if not choice.primary then return slots[choice.rosterSlot] end
    if not english then return end
    for slot = 1, 2 do
        local skill = slots[slot]
        if skill and skill.name == choice.name then return skill end
    end
    if slots[1] ~= nil and slots[2] ~= nil then return false end
end

local function describeTraining(step, state, snapshot, choice, learning)
    local offer = snapshot.training
    if not offer or offer.opensPrimary ~= (learning and choice.primary) then
        step.reason = step.reason .. "\nVisit the appropriate trainer to check its current rank offer."
        return
    end
    local prefs = state.prefs
    local price = offer.cost
    step.reason = step.reason .. "\nThe open trainer offers the rank for " .. price .. " copper."
    local cash = E.value(snapshot, "cash")
    local protected = (prefs.cashReserve or 0) + app.Budget.outstandingFare(state.flight)
    if not E.integer(cash) then
        step.reason = step.reason .. " Check your current cash."
    elseif price + protected > cash then
        step.reason = step.reason .. " Your cash reserve and any outstanding fare leave too little to train."
    elseif not E.integer(prefs.trainingBudget) or price > prefs.trainingBudget then
        step.reason = step.reason .. " Set or review your cap with /whatnow trainingbudget copper."
    else
        step.label = (learning and "Learn " or "Train ") .. choice.name
        step.costs = { cash = price }
        step.reason = step.reason .. " This fits your training cap and cash reserve."
    end
end

local function assessment(state, snapshot)
    local choices, slots = Professions.choices, snapshot.professionSlots or {}
    local focus = state.prefs.professionFocus
    local choice = choices[focus]
    local summary = {}
    for slot = 1, 7 do
        local skill = slots[slot]
        if skill then summary[#summary + 1] = skill.title .. " " .. skill.rank .. "/" .. skill.cap end
    end
    local step = {
        key = choice and ("profession:" .. focus) or "profession:assessment",
        goal = "professions", title = choice and choice.name, label = "Review professions", priority = 0,
        reason = #summary > 0 and ("Current skills include " .. table.concat(summary, ", ") .. ".")
            or "Open your profession book to check current skills.",
        evidence = "Current profession slots and trainer availability",
    }
    if not choice then
        step.reason = step.reason .. "\nUse /whatnow profession tailoring or /whatnow profession firstaid to compare a choice."
        return step
    end
    local skill = skillForChoice(choice, slots, snapshot.englishProfessionNames)
    local recipe = recipes[choice.recipe]
    if skill == nil then
        step.label = "Check professions"
        step.reason = step.reason .. "\nConfirm your " .. choice.name .. " skill and profession slots."
    elseif skill == false and choice.primary and slots[1] and slots[2] then
        step.label = "Keep professions"
        step.reason = step.reason .. "\nTraining " .. choice.name .. " for " .. recipe.name .. " uses a primary slot."
            .. " Replacing either skill gives up current rank and learned recipe access. Consider future training and recipe costs."
        if snapshot.training and snapshot.training.opensPrimary then
            step.reason = step.reason .. " The trainer lists " .. snapshot.training.cost .. " copper for the first rank."
        end
    elseif skill == false then
        step.label = "Check trainer"
        step.reason = step.reason .. "\n" .. (choice.primary and "A primary slot is available." or choice.name .. " uses its own secondary slot.")
            .. " This path supports " .. recipe.name .. " after the recipe and materials are confirmed."
        describeTraining(step, state, snapshot, choice, true)
    else
        step.reason = step.reason .. "\nKeep " .. choice.name .. " and review " .. recipe.name .. " in your own recipe book."
        local observed = snapshot.recipes and snapshot.recipes[recipe.id]
        if observed and observed.ready then
            local costs, deficits = stockCosts(snapshot, recipe, 1)
            if costs and #deficits == 0 then
                step.reason = step.reason .. " Current bag stock covers one craft after protected materials."
            end
        end
        if skill.rank == skill.cap then
            step.label = "Review training"
            describeTraining(step, state, snapshot, choice, false)
        end
    end
    return step
end

function Professions.candidate(state, snapshot)
    local wanted = state.craft
    if state.prefs.goal == "professions" and state.prefs.professionFocus then return assessment(state, snapshot) end
    if not wanted and state.prefs.goal ~= "professions" then return end
    local recipe = wanted and recipes[wanted.id]
    if not recipe then return assessment(state, snapshot) end
    if state.progress[wanted.key] and state.progress[wanted.key].client then return end
    local amount = snapshot.carried and snapshot.carried[recipe.output]
    if E.integer(amount) and amount >= wanted.target then
        app.State.record(state, wanted.key, "client")
        return
    end
    local goal = {
        key = wanted.key, goal = "professions", title = recipe.name, label = "Check materials",
        flightIntent = wanted.key,
        priority = 6, reason = "Open your own profession window to verify the recipe and accessible materials.",
        evidence = "Current schematic, learned recipe and bag inventory",
    }
    if not E.integer(amount) or not (snapshot.recipes and snapshot.recipes[recipe.id]) then return goal end
    local quantity = math.min(10, wanted.target - amount)
    local costs, deficit = stockCosts(snapshot, recipe, quantity)
    if not costs then return goal end
    if #deficit == 0 then
        if snapshot.recipes[recipe.id].ready then
            goal.label, goal.costs = "Craft items", costs
            goal.reason = "Your current recipe and bag stock support " .. quantity .. " craft(s). "
                .. "Reserved materials remain protected, and used stock has value."
        else
            goal.reason = "The materials are present. The current profession view still reports the recipe unavailable."
        end
        return goal
    end
    local first = deficit[1]
    local source = producers[first.id]
    if #deficit == 1 and source and snapshot.recipes[source.id] then
        local intermediate, missing = stockCosts(snapshot, source, first.count)
        if intermediate and #missing == 0 and snapshot.recipes[source.id].ready and first.count <= 10 then
            goal.label, goal.costs = "Craft materials", intermediate
            goal.reason = "Prepare " .. first.count .. " " .. source.name
                .. " before the final recipe. Output counts will be read again."
            return goal
        elseif missing and #missing == 1 then
            first = missing[1]
        end
    end
    local area = first.id == app.Pack.linen.item and app.Economy.localLinenArea(snapshot)
    if area then
        goal.label, goal.destination = "Gather linen", area.destination
        goal.reason = "Collect " .. first.count .. " more linen. " .. area.targets .. " in " .. area.zone
            .. " can drop it. The next step uses your updated bag count."
    else
        goal.reason = "The requested batch needs more accessible materials. First shortage: "
            .. first.count .. " × " .. ((snapshot.itemNames or {})[first.id] or ("item " .. first.id)) .. "."
    end
    return goal
end
