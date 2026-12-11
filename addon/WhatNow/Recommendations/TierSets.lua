local _, app = ...
local TierSets = {}
app.TierSets = TierSets
local E = app.Evidence
local Quests, Anthion = app.Quests, app.DungeonAnthion
local catalog = app.Pack.tierOne
local giver, artisan = catalog.giver, catalog.artisan
local byItem, byCraft, venues = {}, {}, {}
TierSets.quests = {}

for _, slot in ipairs(catalog.slots) do
    for class, id in pairs(slot.exchange.quests) do TierSets.quests[id] = { class = class, slot = slot } end
end
for _, quest in ipairs(app.Pack.weeklyDungeons.quests) do
    for _, target in ipairs(quest.targets) do venues[target.dungeon] = target end
end
local dungeonSets = app.Pack.dungeonSets
local approaches = {
    ["Upper Blackrock Spire"] = dungeonSets.bodleyChain.bodley.alternate,
    ["Dire Maul North"] = dungeonSets.anthionChain.approaches.library,
    ["Dire Maul West"] = dungeonSets.anthionChain.approaches.west,
    ["Scholomance"] = dungeonSets.acquisition.locations.scholo.approach,
    ["The Shaper's Terrace"] = catalog.shaperApproach,
}

for class, entry in pairs(catalog.classes) do
    for index, profile in ipairs(entry.variants) do
        for slotIndex, piece in ipairs(profile.pieces) do
            local slot = catalog.slots[slotIndex]
            local target = { class = class, variant = index, piece = piece, slot = slot, token = slot.tokens[entry.group] }
            byItem[piece.item] = target
            if piece.crafted then byCraft[piece.crafted.item] = target end
        end
    end
end

local function key(item)
    return "tier:" .. item
end

local function receiptKey(item)
    return key(item) .. ":found"
end

local function acceptedExchanges(snapshot)
    local accepted = {}
    local class = E.value(snapshot, "class")
    for _, quest in ipairs(snapshot.quests or {}) do
        local branch = TierSets.quests[quest.id]
        if branch and branch.class == class then
            local slot = branch.slot
            if accepted[slot] ~= nil then accepted[slot] = false else accepted[slot] = quest end
        end
    end
    return accepted
end

local function inspect(target, accepted)
    local status, owned = app.Character.itemOwnership(target.slot.slot, target.piece.item)
    local quest = accepted[target.slot]
    local counts = quest and quest.failed == false and quest.task == false
        and app.Forever.exchangeObjectives(quest.id, target.slot.exchange.items, target.token)
    return { target = target, status = status, owned = owned, tokens = app.Forever.itemCount(target.token.item),
        quest = quest, counts = counts }
end

local function canFollow(row)
    return row.owned == false and (row.counts or (E.integer(row.tokens) and row.tokens > 0))
end

local function usesItem(stepKey, item)
    local base = key(item)
    return stepKey == base or (type(stepKey) == "string" and stepKey:sub(1, #base + 1) == base .. ":")
end

function TierSets.clear(state)
    local item = state.prefs.tierItem
    if state.prefs.goal == "tier" then state.prefs.goal = nil end
    if item and usesItem(state.pinned, item) then state.pinned = nil end
    state.prefs.tierItem, state.prefs.tierQuest, state.prefs.tierRewardPending = nil, nil, nil
end

function TierSets.select(state, snapshot, option)
    if option == "clear" then TierSets.clear(state) return true end
    local target = byItem[tonumber(option)]
    if not (target and snapshot.compatible and E.value(snapshot, "unsafe") == false
        and target.class == E.value(snapshot, "class") and state.prefs.content ~= "pvp"
        and canFollow(inspect(target, acceptedExchanges(snapshot)))) then
        return false
    end
    TierSets.clear(state)
    state.prefs.goal, state.prefs.tierItem = "tier", target.piece.item
    for deferred in pairs(state.later) do
        if usesItem(deferred, target.piece.item) then state.later[deferred] = nil end
    end
    return true
end

function TierSets.observeQuest(state, id, rewarded)
    if state.prefs.goal == "tier" and state.prefs.tierQuest == id then state.prefs.tierRewardPending = rewarded or nil end
end

function TierSets.matchesCraft(recipe)
    local target = byCraft[recipe.output]
    local craft = target and target.piece.crafted
    if not craft or not recipe.native or recipe.id ~= craft.spell or recipe.profession ~= craft.profession
        or recipe.outputPerCraft ~= 1 then return false end
    for id, count in pairs(craft.inputs) do
        if recipe.inputs[id] ~= count then return false end
    end
    for id in pairs(recipe.inputs) do
        if not craft.inputs[id] then return false end
    end
    return true
end

local function readyCraft(snapshot, item)
    local recipe = snapshot.selectedRecipe
    if recipe and recipe.output == item and snapshot.recipes and snapshot.recipes[recipe.id]
        and TierSets.matchesCraft(recipe) then return recipe end
end

function TierSets.requestCraft(state, snapshot, option)
    local item = tonumber(option)
    local target = byCraft[item]
    if not (target and snapshot.compatible and E.value(snapshot, "unsafe") == false
        and target.class == E.value(snapshot, "class") and state.prefs.content ~= "pvp") then return false end
    local recipe = readyCraft(snapshot, item)
    local _, owned = app.Character.itemOwnership(target.slot.slot, item)
    if not recipe or owned ~= false or not snapshot.carried or snapshot.carried[item] ~= 0 then return false end
    local wanted = state.craft
    if wanted and wanted.artisan and wanted.id == recipe.id and wanted.output == item
        and state.prefs.goal == "professions" and not (state.progress[wanted.key] or {}).client then return true end
    if not app.Professions.request(state, snapshot, recipe.id, 1) then return false end
    state.craft.artisan = true
    return true
end

local function reconcileCraft(state, snapshot, class, wanted)
    local target = byCraft[wanted.output]
    if not target or target.class ~= class or wanted.id ~= target.piece.crafted.spell or wanted.target ~= 1 then return end
    local _, owned = app.Character.itemOwnership(target.slot.slot, wanted.output)
    if owned then
        app.State.record(state, wanted.key, "client",
            app.Journal.entry({ title = target.piece.name, item = wanted.output, label = "Crafted piece acquired" },
                snapshot.serverTime, snapshot.dailyWindow))
    end
end

local function suggestedVariant(entry, profile, role, talents)
    if #entry.variants == 1 then return end
    local branches = talents and talents.dominant
    local roleSets = role and profile.roles[role]
    if role and not roleSets then return nil, "Browse variants for your chosen " .. role .. " role." end

    local allowed, choices = {}, {}
    for _, id in ipairs(roleSets or {}) do allowed[id] = true end
    for _, id in ipairs(branches and branches.sets or {}) do
        if not role or allowed[id] then choices[#choices + 1] = id end
    end

    local target = #choices == 1 and choices[1] or (roleSets and #roleSets == 1 and roleSets[1])
    if target then
        local reason = role and ("Chosen " .. role .. " role") or (branches.points .. " " .. branches.name .. " points")
        if role and branches and #choices == 0 then reason = reason .. " · active " .. branches.name .. " talents" end
        for index, variant in ipairs(entry.variants) do
            if variant.id == target then return index, reason end
        end
    end
    if branches and role then return nil, "Active " .. branches.name .. " talents. Browse " .. role .. " variants." end
    if branches then return nil, branches.name .. " has multiple set options. Browse variants." end
    if talents then return nil, "Mixed talents. Browse variants for your build." end
    return nil, "Talent points unavailable. Browse variants."
end

function TierSets.capture(state, snapshot, context, reviewing)
    local wanted = state.craft
    local activeCraft = wanted and wanted.artisan and state.prefs.goal == "professions" and state.prefs.content ~= "pvp"
        and not (state.progress[wanted.key] or {}).client
    if not (reviewing or state.prefs.goal == "tier" or activeCraft) or not snapshot.compatible
        or E.value(snapshot, "unsafe") ~= false then return end
    local class = E.value(snapshot, "class")
    local entry = catalog.classes[class]
    if not entry then return end
    if activeCraft then reconcileCraft(state, snapshot, class, wanted) end
    if not (reviewing or state.prefs.goal == "tier") then return end
    local accepted = acceptedExchanges(snapshot)
    local active = byItem[state.prefs.tierItem]
    local tracked
    if state.prefs.goal == "tier" and state.prefs.content ~= "pvp" and active and active.class == class then
        tracked = inspect(active, accepted)
        if tracked.owned then
            local item = active.piece
            app.State.record(state, receiptKey(item.item), "client",
                app.Journal.entry({ title = item.name, item = item.item, label = "Tier piece acquired" },
                    snapshot.serverTime, snapshot.dailyWindow))
            TierSets.clear(state)
        else
            snapshot.tierPursuit = tracked
            if tracked.counts then
                if state.prefs.tierQuest ~= tracked.quest.id then state.prefs.tierRewardPending = nil end
                state.prefs.tierQuest = tracked.quest.id
            end
        end
    end
    if not reviewing then return end

    local reviewed = context.tierVariant or (tracked and active.variant)
    local suggestion, basis
    if not reviewed then
        suggestion, basis = suggestedVariant(entry, app.Pack.classTalents.classes[class], snapshot.groupRole,
            E.value(snapshot, "talentPoints"))
    end
    local index = reviewed or suggestion or 1
    local profile = entry.variants[index]
    if not profile then index, profile = 1, entry.variants[1] end
    local set = { profile = profile, count = 0, variant = index, variants = #entry.variants, rows = {}, crafted = {},
        craftedCount = 0, suggested = suggestion ~= nil, basis = basis }
    for _, piece in ipairs(profile.pieces) do
        local target = byItem[piece.item]
        local row = tracked and target == active and tracked or inspect(target, accepted)
        row.selectable = state.prefs.content ~= "pvp" and canFollow(row)
        if row.owned then set.count = set.count + 1 end
        set.rows[#set.rows + 1] = row
        local craft = piece.crafted
        if craft then
            local status, owned = app.Character.itemOwnership(target.slot.slot, craft.item)
            if owned then set.craftedCount = set.craftedCount + 1 end
            set.crafted[#set.crafted + 1] = { target = target, status = status,
                selectable = owned == false and state.prefs.content ~= "pvp" and readyCraft(snapshot, craft.item) ~= nil }
        end
    end
    snapshot.tierSet = set
end

local function exchangeDetails(row)
    local exchange = row.target.slot.exchange
    local text = { exchange.title }
    for _, part in ipairs(exchange.items) do
        local count = row.counts and (row.counts[part.item] and " 1/1" or " 0/1") or ""
        text[#text + 1] = part.name .. count .. " · " .. (part.boss or "Gordok Tribute") .. " · " .. part.dungeon
    end
    return table.concat(text, "\n")
end

function TierSets.describe(row)
    local slot, token = row.target.slot, row.target.token
    local drop = slot.drop
    local location = drop and drop.boss .. " · " .. app.Pack.raidRelease.raids[drop.raid].name
    local source = location and ("Token from " .. location .. ".") or "The token's drop source is unconfirmed."
    local stock = row.tokens == nil and "Token count unavailable."
        or row.tokens > 0 and "Token in your bags." or "No matching token in your bags."
    local description = token.name .. "\n" .. source .. "\n" .. stock .. "\n\n" .. exchangeDetails(row)
    local detail = row.quest and "Exchange accepted" or row.tokens and row.tokens > 0 and "Token in bags" or location
    return detail or "Source unconfirmed", description
end

function TierSets.describeCraft(row)
    local craft = row.target.piece.crafted
    local skill = artisan.professions[tostring(craft.profession)] .. " " .. artisan.skill
    local materials = {}
    for id, count in pairs(craft.inputs) do
        materials[#materials + 1] = artisan.materials[id] .. " × " .. count
    end
    table.sort(materials)
    return skill, craft.patternName .. "\n" .. skill .. "\nCheck the recipe with " .. artisan.vendor .. " in " .. artisan.zone
        .. ". A crafter who knows the recipe can also make this piece.\n\nMaterials\n" .. table.concat(materials, "\n")
end

local function visitGiver(step, label, travelLabel)
    step.label, step.travelLabel, step.destination = label, travelLabel, giver.name
    step.point = app.Forever.mapPoint(giver.map, giver.x, giver.y)
    step.worldPin = step.point
end

local function readyReward(state, snapshot, step, row)
    local F, target = app.Forever, row.target
    local items, costs = target.slot.exchange.items, {}
    local function reserve(id, name, icon)
        local count, resource = F.handInStock(snapshot, state.prefs, id)
        if row.counts[id] == true and count and count >= 1 then costs[resource] = 1 return true end
        step.label, step.item, step.itemName, step.itemTexture = "Check turn-in items", id, name, icon
        step.reason = "Check the quest count, bags and protected stock for " .. name .. ".\n\n" .. step.reason
    end
    for _, item in ipairs(items) do if not reserve(item.item, item.name, item.icon) then return end end
    local token = target.token
    if row.counts[token.item] ~= nil and not reserve(token.item, token.name, token.icon) then return end
    visitGiver(step, "Review tier reward", "Return to Loren")
    step.phase, step.costs = "turnIn", costs
    step.reason = "The quest log reports this exchange ready. At Loren, check the reward for " .. target.piece.name
        .. " before choosing.\n\n" .. step.reason
end

local function missingObjective(row, snapshot)
    local instance = snapshot.setParty
    local party = instance and { map = instance.map, dungeon = instance.listing, creature = instance.creature }
    local first
    for _, part in ipairs(row.target.slot.exchange.items) do
        if row.counts[part.item] == false then
            local venue = venues[part.dungeon]
            if Quests.inDungeonWing(venue, party) or (party and party.map == venue.map
                and (not party.dungeon or party.dungeon == venue.dungeonID) and part.creature and party.creature == part.creature) then
                return part, true
            end
            first = first or part
        end
    end
    return first
end

local function guideObjective(snapshot, step, part, inside)
    local F, venue = app.Forever, venues[part.dungeon]
    local gate = Quests.weeklyEntrances[part.dungeon]
    local group = { instance = venue.map, partyLimit = venue.map == app.Pack.weeklyDungeons.commonPortal.map and 10 or 5,
        key = gate and { id = gate.item, name = gate.name } }
    step.key = step.key .. ":" .. part.dungeon
    step.groupConfirmation = true
    step.item, step.itemName, step.itemTexture = part.item, part.name, part.icon
    step.destination = part.dungeon
    if not part.boss then
        step.reason = "Review the Gordok Tribute with your party. The exact jewel loot point is unconfirmed.\n\n" .. step.reason
    end
    if not Anthion.checkGroup(snapshot, step, group, inside, true) then
        if step.entranceTarget and gate then
            local chain = Quests.attunementFor(gate.item, snapshot)
            step.item, step.itemName, step.itemTexture = gate.item, gate.name, nil
            step.attunement = gate.acquisition and gate.acquisition.id or (chain and chain.id)
        end
        return
    end
    if inside then
        step.label = part.boss and "Collect quest item" or "Check Gordok Tribute"
        step.destination = part.boss or "Gordok Tribute"
        step.phase, step.inDungeon = "objectives", true
        return
    end

    local position = E.value(snapshot, "position")
    local point, approachName, sharedGate
    if position and venue.map == app.Pack.weeklyDungeons.commonPortal.map then
        point = F.instanceEntrance(position, venue.map)
    end
    local approach = approaches[part.dungeon]
    if not point and approach then
        point, approachName = F.mapPoint(approach.map, approach.x, approach.y), approach.name
    elseif not point then
        point, approachName = F.publicDungeonApproach(venue.map)
        sharedGate = approachName ~= nil
    end
    step.dungeonVisit = app.DungeonTiming.target(venue.map, part.dungeon, venue.dungeonID, part.boss, point)
    step.label = point and (sharedGate and "Find dungeon wing" or "Enter dungeon") or "Check dungeon route"
    step.destination, step.point, step.travelLabel = approachName or part.dungeon, point, "Reach dungeon gate"
end

function TierSets.candidate(state, snapshot)
    local row = snapshot.tierPursuit
    if not row then return end
    local target = row.target
    local piece, token = target.piece, target.token
    local step = {
        key = key(piece.item), title = piece.name, item = piece.item, itemName = piece.name, itemTexture = piece.icon,
        goal = "tier", content = "pve", priority = 50, label = "Check tier token", evidence = "Current equipment and item counts",
        flightIntent = receiptKey(piece.item), groupConfirmation = false,
    }
    if row.owned == nil then
        step.label, step.reason = "Check tier piece", "The game could not confirm whether you already have " .. piece.name .. "."
    elseif state.prefs.tierRewardPending then
        step.label = "Check tier reward"
        step.reason = "The exchange was turned in. Check for " .. piece.name .. " in your equipment or inventory."
    elseif row.quest ~= nil then
        step.label, step.reason = "Check tier quest", exchangeDetails(row)
        if row.quest and row.counts then
            local quest = row.quest
            step.key, step.quest = step.key .. ":" .. quest.id, quest.id
            step.evidence = "Current quest log and matching Forever quest items"
            if quest.ready == true then
                readyReward(state, snapshot, step, row)
            elseif quest.ready == false and quest.complete == false then
                local part, inside = missingObjective(row, snapshot)
                if part then
                    guideObjective(snapshot, step, part, inside)
                elseif row.counts[token.item] == false then
                    step.label, step.item, step.itemName, step.itemTexture = "Check tier token", token.item, token.name, token.icon
                end
            end
        else
            step.reason = "Check the active exchange and its current item requirements in the quest log.\n\n" .. step.reason
        end
    elseif row.tokens == nil then
        step.reason = "The game could not read your carried " .. token.name .. " count."
    elseif row.tokens == 0 then
        step.reason = "There is no " .. token.name .. " in your bags. Check your current offer with Loren."
    else
        visitGiver(step, "Check tier exchange", "Visit Loren")
        step.evidence = "Matching carried token and reviewed Forever giver location"
        step.reason = "Bring your " .. token.name .. " to Loren at the tower mailbox in Mount Hyjal. "
            .. "Check the offered quest and confirm that the reward is " .. piece.name .. " before choosing."
        step.reason = step.reason .. "\n\n" .. exchangeDetails(row)
    end
    return step
end
