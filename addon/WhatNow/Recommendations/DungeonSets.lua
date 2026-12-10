local _, app = ...
local Sets = {}
app.DungeonSets = Sets
local E = app.Evidence
local catalog = app.Pack.dungeonSets.acquisition
local Wrist, Upgrades = app.DungeonWrist, app.DungeonUpgrades

local function wantsSets(prefs)
    return prefs.content ~= "pvp" and (prefs.goal == "sets" or (not prefs.goal and prefs.content == "pve"))
end

local function key(item)
    return "set:" .. item
end

local function stock(piece)
    local F = app.Forever
    local equipped = app.Character.equippedItemID(piece.slot)
    if equipped == piece.item then return "Equipped", true end
    local carried = F.itemCount(piece.item)
    if carried and carried > 0 then return "Carried", true end
    local total = F.itemCount(piece.item, true)
    if total and total > 0 then return carried == 0 and "In bank" or "Owned", true end
    if total == 0 and carried == 0 and equipped ~= nil then return "Not found", false end
    return "Unknown"
end

local function observeInstance()
    local F = app.Forever
    local inside, kind = F.read(IsInInstance)
    if inside == true and (kind == "party" or kind == "raid") then
        local _, instanceKind, _, _, _, _, _, map, _, listing = F.read(GetInstanceInfo)
        if instanceKind == kind and E.integer(map) and map > 0 then
            return { map = map, listing = F.plain(listing), creature = F.creatureID("target") }
        end
    end
end

function Sets.capture(state, snapshot, context, reviewing)
    local pursuing = wantsSets(state.prefs)
    if not pursuing then context.setPending = nil end
    if not (pursuing or reviewing) or E.value(snapshot, "unsafe") ~= false then return end
    local faction = E.value(snapshot, "faction")
    local class = catalog.classes[E.value(snapshot, "class")]
    if not class or (faction ~= "Alliance" and faction ~= "Horde") then return end

    local model = { name = app.Gear.dungeonSets[class.set].name, count = 0, missing = 0, exchanged = 0, rows = {}, byItem = {} }
    local wristRow
    for _, piece in ipairs(class.pieces) do
        local status, owned = stock(piece)
        local row = { piece = piece, status = status, owned = owned }
        model.rows[#model.rows + 1] = row
        model.byItem[piece.item] = row
        if piece.slot == "WristSlot" then wristRow = row end
        if owned then
            model.count = model.count + 1
            if state.prefs.setItem == piece.item then state.prefs.setItem = nil end
            if context.setPending == piece.item then
                local entry = app.Journal.entry({ title = piece.name, item = piece.item, label = "Set piece found" },
                    app.Forever.read(GetServerTime), snapshot.dailyWindow)
                app.State.record(state, key(piece.item) .. ":found", "client", entry)
                context.setPending = nil
            end
        elseif owned == false then
            model.missing = model.missing + 1
        end
    end
    model.wrist = Wrist.capture(state, snapshot, context, wristRow)
    model.upgrade = Upgrades.capture(state, snapshot, context, model)
    local wristDone = model.wrist and model.wrist.complete
    local completed = model.upgrade and model.upgrade.exchanges or {}
    for _, row in ipairs(model.rows) do
        local slot = row.piece.slot
        local exchanged = (wristDone and slot == "WristSlot")
            or (completed.belt and (slot == "WaistSlot" or slot == "HandsSlot"))
            or (completed.anthion and (slot == "FeetSlot" or slot == "LegsSlot" or slot == "ShoulderSlot"))
            or (completed.bodley and (slot == "HeadSlot" or slot == "ChestSlot"))
        if exchanged and row.owned == false then
            row.status, row.exchanged = "Exchanged", true
            model.missing, model.exchanged = model.missing - 1, model.exchanged + 1
        end
    end
    snapshot.dungeonSet = model
    if not pursuing then return end
    local size = E.value(snapshot, "groupSize")
    model.size = E.integer(size) and size > 1 and size or nil
    model.raid = app.Forever.read(IsInRaid)
    model.instance = model.size and observeInstance() or nil
    local group = context.setGroup
    if not model.size or (group and group.size ~= model.size) then context.setGroup = nil end
    model.group = context.setGroup
end

local function partyFits(model, location)
    return model.size and model.size <= location.partyLimit and (location.partyLimit > 5 or model.raid == false)
end

local function routeFor(model, snapshot, piece, id)
    local location = catalog.locations[id]
    local instance = model.instance
    local targeted = piece.creature and instance and piece.creature == instance.creature
    local sameMap = instance and instance.map == location.map
    local inside = sameMap and (targeted or (not location.sharedWing
        and (not location.listing or instance.listing == location.listing)))
    local fits = partyFits(model, location)
    local group = fits and model.group and model.group.location == id and model.group
    local gate = app.Quests.weeklyEntrances[location.name]
    local keyCount = gate and app.Forever.itemCount(gate.item)
    local access = not gate or (group and group.access) or (keyCount and keyCount > 0)
        or (gate.item == 12344 and app.Character.equippedItemID("Finger0Slot") == gate.item)
        or (gate.item == 12344 and app.Character.equippedItemID("Finger1Slot") == gate.item)
    local position = E.value(snapshot, "position")
    local point, approach
    if not instance and position then
        local entry = model.approaches[location.map]
        if not entry then
            local reviewed = location.approach
            if reviewed then
                point, approach = app.Forever.mapPoint(reviewed.map, reviewed.x, reviewed.y), reviewed.name
            else
                point, approach = app.Forever.publicDungeonApproach(location.map)
            end
            if not approach then point = app.Forever.instanceEntrance(position, location.map) end
            entry = { point = point, name = approach }
            model.approaches[location.map] = entry
        end
        point, approach = entry.point, entry.name
    end
    local score = inside and fits and 60 or sameMap and 40 or group and access and 30 or group and 25
        or point and position.map == point.map and 10 or 0
    if access then score = score + 2 end
    if piece.boss then score = score + 1 end
    return {
        id = id, location = location, gate = gate, access = access, fits = fits, group = group,
        point = point, approach = approach, inside = inside and fits, sameMap = sameMap, targeted = targeted,
        score = score,
    }
end

local function bestRoute(state, model, snapshot, prerequisite)
    local selected, best
    local requested = prerequisite or (state.prefs.goal == "sets" and state.prefs.setItem)
    for _, row in ipairs(model.rows) do
        local piece = row.piece
        if row.owned == false and (not prerequisite or piece.item == prerequisite)
            and (not row.exchanged or piece.item == requested) and not state.later[key(piece.item)] then
            for _, id in ipairs(piece.locations) do
                local route = routeFor(model, snapshot, piece, id)
                if state.current == key(piece.item) then route.score = route.score + 5 end
                if requested == piece.item then route.score = route.score + 100 end
                if state.pinned == key(piece.item) then route.score = route.score + 200 end
                if not best or route.score > best.score then selected, best = piece, route end
            end
        end
    end
    return selected, best
end

function Sets.candidate(state, snapshot)
    local model = snapshot.dungeonSet
    if not model or not wantsSets(state.prefs) then return end
    local following = state.prefs.goal == "sets"
    local prerequisite
    if Wrist.selected(state.prefs) then
        local upgrade, needsBase
        if model.upgrade then
            upgrade, prerequisite = Upgrades.candidate(state, snapshot, model)
        else
            upgrade, needsBase = Wrist.candidate(state, snapshot, model.wrist)
            prerequisite = needsBase and model.wrist.base.piece.item
        end
        if not prerequisite then return upgrade end
    end
    local piece, route
    if following or model.instance or model.group then
        model.approaches = {}
        piece, route = bestRoute(state, model, snapshot, prerequisite)
    end
    if not (following or (route and (route.inside or route.group))) then
        if model.missing == 0 then return end
        return {
            key = "sets:review", goal = "sets", content = "pve", label = "Review dungeon set", title = model.name,
            reason = "See your " .. model.count .. " of " .. #model.rows .. " confirmed pieces and their sources in Journal > Dungeon Set.",
            priority = -2, fallback = true,
        }
    end
    if not piece then
        local complete = model.count == #model.rows
        local exchanged = model.exchanged > 0 and model.count + model.exchanged == #model.rows
        return {
            key = "sets:review", goal = "sets", content = "pve", title = model.name, priority = 0, fallback = true,
            label = complete and "Dungeon set collected" or exchanged and "Set route complete" or "Check set items",
            reason = complete and "All eight pieces are confirmed. You can choose your next goal in Settings."
                or exchanged and "Every original slot has a confirmed piece or upgrade exchange."
                or "Open Journal > Dungeon Set to check unreadable items or restore skipped pieces.",
        }
    end

    local location = route.location
    local why = (piece.boss or "Dungeon enemies") .. " can drop this piece of " .. model.name .. "."
    local step = {
        key = key(piece.item), goal = "sets", content = "pve", title = piece.name, item = piece.item,
        itemName = piece.name, itemTexture = piece.icon, setItem = piece.item, setDungeon = route.id,
        destination = location.name, priority = 2, fallback = true, label = "Prepare dungeon group",
        reason = "Agree on the dungeon and wing with your group. " .. why,
        evidence = "Reviewed Forever drop source and current equipment and inventory",
    }
    if route.inside then
        local dead = route.targeted and app.Forever.read(UnitIsDeadOrGhost, "target") == true
        step.label = dead and "Check set loot" or (piece.boss and "Find set boss" or "Find set drops")
        step.destination = piece.boss or location.name
        step.inDungeon, step.fallback, step.reason = true, false, why
    elseif route.sameMap then
        step.label = "Check dungeon wing"
        step.reason = "Confirm your group and the wing for this piece. " .. why
    elseif not route.access then
        step.label, step.setAccess = "Check dungeon entry", true
        local chain = app.Quests.attunementFor(route.gate.item, snapshot)
        step.attunement = chain and chain.id
        step.reason = route.gate.name .. " opens access for this run. If your group can open it, use /whatnow group access. " .. why
    elseif route.group then
        step.sessionWork, step.flightIntent = "dungeon", step.key
        step.label = "Enter dungeon"
        step.point = route.point
        step.dungeonVisit = app.DungeonTiming.target(location.map, location.name, location.listing, piece.boss, route.point)
        if route.approach then
            step.destination = route.approach
            if route.id == "scholo" then
                step.travelLabel = "Reach Scholomance"
            else
                step.travelLabel, step.label = "Reach main gate", "Find dungeon wing"
            end
        end
        step.reason = why .. (route.id == "undead" and " Your group can cross from the main gate to the Undead wing."
            or " Follow the route agreed with your group.")
    elseif route.fits then
        step.reason = "Use /whatnow group ready after your group agrees on this route. " .. why
    end
    if piece.note then step.reason = step.reason .. " " .. piece.note end
    if prerequisite then
        local title = model.upgrade and model.upgrade.entry.name or "An Earnest Proposition"
        step.reason = "The original set piece is needed for " .. title .. ". " .. step.reason
        step.dungeonSetUpgrade = true
    end
    return step
end

function Sets.canConfirm(snapshot, step, option)
    local model = snapshot.dungeonSet
    return step and step.setDungeon and model and (option == "ready" or (option == "access" and step.setAccess))
        and partyFits(model, catalog.locations[step.setDungeon])
end

function Sets.confirm(context, snapshot, step, option)
    if not Sets.canConfirm(snapshot, step, option) then return end
    local model = snapshot.dungeonSet
    local previous = model.group
    context.setGroup = { size = model.size, location = step.setDungeon, access = option == "access"
        or (previous and previous.location == step.setDungeon and previous.access) }
    return true
end

function Sets.select(state, snapshot, option)
    if state.prefs.content == "pvp" then return false end
    local model = snapshot.dungeonSet
    if not model then return false end
    local upgrade = option == "upgrade"
    local selected
    if upgrade then
        local wrist = model.wrist
        if model.upgrade then
            if model.upgrade.complete then return false end
            local entry = model.upgrade.entry
            state.later[entry.key] = nil
            for _, item in ipairs(entry.items) do if item.gear then state.later[key(item.id)] = nil end end
        else
            if not wrist or wrist.complete then return false end
            state.later[wrist.key], state.later[key(wrist.base.piece.item)] = nil, nil
        end
    elseif option ~= "all" then
        local item = tonumber(option)
        for _, row in ipairs(model.rows) do
            if row.piece.item == item and row.owned == false then selected = item break end
        end
        if not selected then return false end
        state.later[key(selected)] = nil
    end
    state.prefs.goal, state.prefs.setItem, state.prefs.setUpgrade = "sets", selected, upgrade or nil
    if type(state.pinned) == "string" and (state.pinned:match("^set:%d+$") or state.pinned:match("^set:wrist:")
        or state.pinned:match("^set:belt:") or state.pinned:match("^set:anthion:") or state.pinned:match("^set:bodley:")) then
        state.pinned = nil
    end
    return true
end

function Sets.describe(row)
    local piece = row.piece
    local places, description = {}, {}
    for _, id in ipairs(piece.locations) do
        local location = catalog.locations[id]
        places[#places + 1] = location.name
        local entrance = app.Quests.weeklyEntrances[location.name]
        if entrance then description[#description + 1] = "Access: " .. entrance.name .. " or confirmed group access." end
        if id == "undead" then
            description[#description + 1] = "Enter at the main gate or open the Service Gate with the Key to the City."
        end
    end
    local drop = (piece.boss or "Dungeon enemies") .. " · " .. table.concat(places, " / ")
    local note = piece.note
    if note then description[#description + 1] = note end
    return drop, table.concat({ drop, row.status, unpack(description) }, "\n")
end
