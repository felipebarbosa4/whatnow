local _, app = ...
local Bodley = {}
app.DungeonBodley = Bodley

local E, Wrist, Anthion = app.Evidence, app.DungeonWrist, app.DungeonAnthion
local data = app.Pack.dungeonSets.bodleyChain
local bodley, spirit = data.bodley, data.spirit

local function spire(listings, key)
    return { name = "Blackrock Spire entrance", map = bodley.map, x = bodley.x, y = bodley.y, alternate = bodley.alternate,
        instance = spirit.instance, listings = listings, partyLimit = 10, key = key }
end

local seal = app.Quests.weeklyEntrances["Upper Blackrock Spire"]
local routes = {
    lower = spire({ 31 }), upper = spire({ 43 }, { id = seal.item, name = seal.name }), spire = spire({ 31, 43 }),
    depths = data.approaches.depths, direMaul = data.approaches.direMaul,
    stratholme = data.approaches.stratholme, scholomance = data.approaches.scholomance,
}

local objectives = {
    incendius = { route = routes.depths, place = "Lord Incendius", label = "Collect Incendicite",
        reason = "Find Lord Incendius in Blackrock Depths and collect the Incendicite." },
    emberseer = { route = routes.upper, place = "Pyroguard Emberseer", label = "Collect Ember",
        reason = "Collect the Ember from Pyroguard Emberseer in Upper Blackrock Spire." },
    bracers = { route = routes.spire, place = "Blackrock Spire orcs", label = "Collect Blackrock Bracers",
        reason = "Collect the bracers from orcs in Lower or Upper Blackrock Spire." },
    valthalak = { route = routes.upper, place = "The Beast's room", label = "Summon Lord Valthalak",
        reason = "In Upper Blackrock Spire, clear The Beast's room and use the Brazier of Beckoning there. After defeating Lord Valthalak, use his amulet on his corpse and speak to his spirit." },
}

local function brazier(id)
    return { id = id, name = "Brazier of Beckoning", quantity = 1 }
end

local function variants(add, rows, title, field)
    local ids, choices = {}, {}
    for _, row in ipairs(rows) do
        local id = row[field]
        ids[#ids + 1] = id
        local items = row.item and { row.item } or { field == "left" and data.leftPiece or data.amulet, brazier(row.brazier) }
        local step = add({ id }, title, bodley, bodley, items, 0, "bodley")
        if row.brazier then
            step.tool, step.assemble = items[2], field == "right"
            step.objective = { route = routes[row.route], place = row.room, label = "Find summon room",
                reason = "Use this quest's Brazier of Beckoning in " .. row.room .. " and defeat " .. row.boss .. "." }
        end
        choices[id] = step
    end
    local stage = add(ids, title, bodley, bodley, {}, 0, "bodley")
    stage.variants = choices
    return stage
end

local shared
function Bodley.append(path, add, faction, class, home, gear)
    local branch = data[faction]
    if not shared then
        local lord = add({ data.valthalak.quest }, "Mea Culpa, Lord Valthalak", bodley, spirit, { data.amulet }, 0, "bodley")
        lord.objective, lord.tool = objectives.valthalak, brazier(data.valthalak.brazier)
        shared = {
            add({ data.kings.id }, "Three Kings of Flame", bodley, bodley, data.kings.items, 0, "bodley"),
            variants(add, data.components, "Components of Importance", "first"),
            variants(add, data.summons, "The Left Piece of Lord Valthalak's Amulet", "left"),
            add({ data.alcaz.id }, "I See Alcaz Island In Your Future...", bodley, bodley, data.alcaz.items, 0, "bodley"),
            variants(add, data.components, "More Components of Importance", "second"),
            variants(add, data.summons, "The Right Piece of Lord Valthalak's Amulet", "right"),
            add({ data.finalPreparations.id }, "Final Preparations", bodley, bodley, data.finalPreparations.items, 0, "bodley"),
            lord, add({ data.valthalak.returnQuest }, "Return to Bodley", spirit, bodley, { lord.tool }, 0, "bodley"),
        }
    end
    path[#path + 1] = add({ branch.intro }, "Bodley's Unfortunate Fate", home, bodley, {}, 0, "bodley")
    for _, entry in ipairs(shared) do path[#path + 1] = entry end
    path[#path + 1] = add({ branch.back }, "Back to the Beginning", bodley, home, {}, 0, "bodley")
    local exchange = add(branch.quests[class], "Saving the Best for Last", home, home, gear, 0, "bodley")
    exchange.exchange = "bodley"
    path[#path + 1] = exchange
end

function Bodley.quartermaster(snapshot)
    local faction = E.value(snapshot, "faction")
    for _, vendor in ipairs(data.argentVendors) do
        if vendor.map == snapshot.playerMap and (vendor.faction == faction or vendor.faction == "Both") then return vendor end
    end
    return data.argentVendors[3]
end

function Bodley.localItem(snapshot, item)
    local objective = item.activity and objectives[item.activity]
    return (objective and Anthion.inInstance(snapshot, objective.route))
        or (item.merchant == "argent" and Bodley.quartermaster(snapshot).map == snapshot.playerMap)
end

local function currentApproach(snapshot, route)
    return route.alternate and snapshot.playerMap == route.alternate.map and route.alternate or route
end

local function guideDungeon(state, snapshot, step, objective, combat)
    local route = objective.route
    local inside = Anthion.inInstance(snapshot, route)
    step.destination, step.label = objective.place, objective.label
    if not Anthion.checkGroup(snapshot, step, route, inside, combat) then return end
    if inside then
        if combat then step.phase, step.inDungeon, step.fallback = "objectives", true, nil end
    else
        local approach = currentApproach(snapshot, route)
        step.label, step.destination = "Find dungeon entrance", approach.name
        Wrist.approach(state, snapshot, step, approach, step.label, "Check dungeon time")
    end
end

function Bodley.approach(state, snapshot, step, place)
    if place == bodley then
        Anthion.findGhost(state, snapshot, step, currentApproach(snapshot, place), "Bodley", "the Blackrock Spire entrance")
        return true
    elseif place == spirit then
        step.reason = step.reason .. " Find Lord Valthalak's spirit in The Beast's room."
        guideDungeon(state, snapshot, step, { route = routes.upper, place = spirit.name, label = "Find the spirit" }, false)
        return true
    end
    return false
end

function Bodley.collect(state, snapshot, step, item)
    local objective = objectives[item.activity]
    if objective then
        step.reason = objective.reason
        guideDungeon(state, snapshot, step, objective, true)
    else
        step.label, step.destination, step.reason = item.label, item.point.name, item.hint
        if Anthion.checkGroup(snapshot, step, item.point, false, true) then
            Wrist.approach(state, snapshot, step, item.point, item.label, "Check group time")
        end
    end
end

local function carried(item)
    local count = app.Forever.itemCount(item.id)
    return count and count > 0
end

local function assemble(state, snapshot, step)
    local costs = {}
    for _, item in ipairs({ data.leftPiece, data.rightPiece, data.topPiece }) do
        local available, resource = app.Forever.handInStock(snapshot, state.prefs, item.id)
        if not available or available < 1 then
            step.label, step.item, step.itemName = "Check item reserve", item.id, item.name
            step.reason = "Check the protected amulet pieces before combining them."
            return
        end
        costs[resource] = 1
    end
    step.label, step.item, step.itemName = "Assemble the amulet", data.rightPiece.id, data.rightPiece.name
    step.reason = "Use the right piece with the other pieces in your bags, then review the current quest objectives. " .. step.reason
    step.costs = costs
end

function Bodley.objective(state, snapshot, step, entry)
    local F, objective = app.Forever, entry.objective
    step.reason = objective.reason
    if entry.assemble and carried(data.rightPiece) and carried(data.leftPiece) and carried(data.topPiece) and not carried(data.amulet) then
        assemble(state, snapshot, step)
    elseif objective == objectives.valthalak and Anthion.inInstance(snapshot, routes.upper) and carried(data.amulet)
        and F.creatureID("target") == data.valthalak.npc and F.read(UnitIsDead, "target") == true then
        step.label, step.item, step.itemName = "Use the amulet", data.amulet.id, data.amulet.name
        step.destination = "Lord Valthalak"
    elseif not carried(entry.tool) then
        step.label, step.item, step.itemName = "Check summoning brazier", entry.tool.id, entry.tool.name
        step.reason = "Check the specific brazier supplied for this quest and your group's current encounter. " .. step.reason
    else
        guideDungeon(state, snapshot, step, objective, true)
    end
end
