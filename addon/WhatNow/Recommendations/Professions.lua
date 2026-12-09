local _, app = ...
local Professions = {}
app.Professions = Professions
local E = app.Evidence
local recipes, producers = {}, {}
for _, recipe in ipairs(app.Pack.recipes) do
    recipes[recipe.id], producers[recipe.output] = recipe, recipe
end
Professions.recipes = recipes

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

function Professions.inLinenArea(snapshot)
    local source = app.Pack.linen
    local level = E.value(snapshot, "level")
    return snapshot.zone == source.zone and E.value(snapshot, "faction") == source.faction
        and E.integer(level) and level >= source.minimumLevel
end

function Professions.candidate(state, snapshot)
    local wanted = state.craft
    if not wanted and state.prefs.goal ~= "professions" then return end
    local recipe = wanted and recipes[wanted.id]
    if not recipe then
        return {
            key = "profession:assessment", goal = "professions", label = "Review professions", priority = 0,
            reason = (snapshot.professionSummary or "Current skills are unreadable.")
                .. "\nKeep your current skills. A new profession would require its own training and may lose learned recipes.",
            evidence = "Current character profession reads",
        }
    end
    if state.progress[wanted.key] and state.progress[wanted.key].client then return end
    local amount = snapshot.carried and snapshot.carried[recipe.output]
    if E.integer(amount) and amount >= wanted.target then
        app.State.record(state, wanted.key, "client")
        return
    end
    local goal = {
        key = wanted.key, goal = "professions", title = recipe.name, label = "Check materials",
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
    if first.id == app.Pack.linen.item and Professions.inLinenArea(snapshot) then
        goal.label, goal.destination = "Gather linen", snapshot.zone
        goal.reason = "Defias Trappers in Westfall are a reviewed linen source. Recheck bag counts after gathering."
    else
        goal.reason = "The requested batch needs more accessible materials. First shortage: "
            .. first.count .. " × " .. ((snapshot.itemNames or {})[first.id] or ("item " .. first.id)) .. "."
    end
    return goal
end
