local _, app = ...
local TierSets = {}
app.TierSets = TierSets
local E = app.Evidence
local catalog = app.Pack.tierOne
local giver = catalog.giver
local byItem = {}

for class, entry in pairs(catalog.classes) do
    for index, profile in ipairs(entry.variants) do
        for slotIndex, piece in ipairs(profile.pieces) do
            local slot = catalog.slots[slotIndex]
            byItem[piece.item] = { class = class, variant = index, piece = piece, slot = slot, token = slot.tokens[entry.group] }
        end
    end
end

local function key(item)
    return "tier:" .. item
end

local function inspect(target)
    local status, owned = app.Character.itemOwnership(target.slot.slot, target.piece.item)
    return { target = target, status = status, owned = owned, tokens = app.Forever.itemCount(target.token.item) }
end

local function canFollow(row)
    return row.owned == false and E.integer(row.tokens) and row.tokens > 0
end

function TierSets.clear(state)
    local item = state.prefs.tierItem
    if state.prefs.goal == "tier" then state.prefs.goal = nil end
    if item and state.pinned == key(item) then state.pinned = nil end
    state.prefs.tierItem = nil
end

function TierSets.select(state, snapshot, option)
    if option == "clear" then TierSets.clear(state) return true end
    local target = byItem[tonumber(option)]
    if not (target and snapshot.compatible and E.value(snapshot, "unsafe") == false
        and target.class == E.value(snapshot, "class") and state.prefs.content ~= "pvp" and canFollow(inspect(target))) then
        return false
    end
    TierSets.clear(state)
    state.prefs.goal, state.prefs.tierItem = "tier", target.piece.item
    state.later[key(target.piece.item)] = nil
    return true
end

function TierSets.capture(state, snapshot, context, reviewing)
    if not (reviewing or state.prefs.goal == "tier") or not snapshot.compatible
        or E.value(snapshot, "unsafe") ~= false then return end
    local class = E.value(snapshot, "class")
    local entry = catalog.classes[class]
    if not entry then return end
    local active = byItem[state.prefs.tierItem]
    local tracked
    if state.prefs.goal == "tier" and state.prefs.content ~= "pvp" and active and active.class == class then
        tracked = inspect(active)
        if tracked.owned then
            local item = active.piece
            app.State.record(state, key(item.item) .. ":found", "client",
                app.Journal.entry({ title = item.name, item = item.item, label = "Tier piece acquired" },
                    snapshot.serverTime, snapshot.dailyWindow))
            TierSets.clear(state)
        else
            snapshot.tierPursuit = tracked
        end
    end
    if not reviewing then return end

    local index = context.tierVariant or (tracked and active.variant) or 1
    local profile = entry.variants[index]
    if not profile then index, profile = 1, entry.variants[1] end
    local set = { profile = profile, count = 0, variant = index, variants = #entry.variants, rows = {} }
    for _, piece in ipairs(profile.pieces) do
        local target = byItem[piece.item]
        local row = tracked and target == active and tracked or inspect(target)
        row.selectable = state.prefs.content ~= "pvp" and canFollow(row)
        if row.owned then set.count = set.count + 1 end
        set.rows[#set.rows + 1] = row
    end
    snapshot.tierSet = set
end

function TierSets.describe(row)
    local slot, token = row.target.slot, row.target.token
    local drop = slot.drop
    local location = drop and drop.boss .. " · " .. app.Pack.raidRelease.raids[drop.raid].name
    local source = location and ("Token from " .. location .. ".") or "The token's drop source is unconfirmed."
    local stock = row.tokens == nil and "Token count unavailable."
        or row.tokens > 0 and "Token in your bags." or "No matching token in your bags."
    local description = token.name .. "\n" .. source .. "\n" .. stock
    if slot.exchange then description = description .. "\n\n" .. slot.exchange end
    return row.tokens and row.tokens > 0 and "Token in bags" or location or "Source unconfirmed", description
end

function TierSets.candidate(snapshot)
    local row = snapshot.tierPursuit
    if not row then return end
    local target = row.target
    local piece, token = target.piece, target.token
    local step = {
        key = key(piece.item), title = piece.name, item = piece.item, itemName = piece.name, itemTexture = piece.icon,
        goal = "tier", content = "pve", priority = 50, label = "Check tier token", evidence = "Current equipment and item counts",
    }
    if row.owned == nil then
        step.label, step.reason = "Check tier piece", "The game could not confirm whether you already have " .. piece.name .. "."
    elseif row.tokens == nil then
        step.reason = "The game could not read your carried " .. token.name .. " count."
    elseif row.tokens == 0 then
        step.reason = "There is no " .. token.name .. " in your bags. If you already started the exchange, review the quest Loren offered."
    else
        step.label, step.travelLabel, step.destination = "Check tier exchange", "Visit Loren", giver.name
        step.point = app.Forever.mapPoint(giver.map, giver.x, giver.y)
        step.worldPin = step.point
        step.evidence = "Matching carried token and reviewed Forever giver location"
        step.reason = "Bring your " .. token.name .. " to Loren at the tower mailbox in Mount Hyjal. "
            .. "Check the offered quest and confirm that the reward is " .. piece.name .. " before choosing."
        if target.slot.exchange then step.reason = step.reason .. "\n\n" .. target.slot.exchange end
    end
    return step
end
