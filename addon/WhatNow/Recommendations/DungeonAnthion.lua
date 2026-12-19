local _, app = ...
local Anthion = {}
app.DungeonAnthion = Anthion

local E, Wrist = app.Evidence, app.DungeonWrist
local catalog = app.Pack.dungeonSets.anthionChain
local revealer = app.Pack.dungeonSets.beltChain.reveal
local places, approaches = catalog.places, catalog.approaches

local objectives = {
    rescue = {
        approach = approaches.stratholme, destination = "Baron Rivendare", label = "Rescue Ysida",
        reason = "Follow the game's 45-minute rescue timer. Clear the three ziggurats and Slaughter Square before engaging Rivendare. Speak to Ysida when the game confirms the rescue.",
    },
    beads = {
        approach = approaches.library, destination = "Dire Maul ogres", label = "Collect Ogre Warbeads",
        reason = "Collect 25 Warbeads from ogres in Dire Maul or Blackrock Spire, then return to Falrin in the Dire Maul library.",
    },
    essence = {
        approach = approaches.west, destination = "Dire Maul West", label = "Collect spectre essence",
        reason = "Look for Eldreth spirits in Dire Maul West. Return the essence, 4 Dark Runes and 8 Large Brilliant Shards to Falrin.",
    },
    arena = {
        approach = approaches.arena, destination = "Ring of the Law", label = "Defeat Theldren",
        reason = "Bring the Banner of Provocation to the Ring of the Law in Blackrock Depths. Coordinate its placement with your party before triggering the arena, then loot Theldren's amulet piece.",
    },
}

function Anthion.append(path, add, faction, class, home, items)
    local branch = catalog[faction]
    path[#path + 1] = add({ branch.intro }, "In Search of Anthion", home, places.anthion, {}, 0, "anthion")
    for _, row in ipairs(catalog.shared) do
        local stage = add({ row.id }, row.name, places[row.giver], places[row.handIn], row.items, 0, "anthion")
        stage.activity = row.activity
        path[#path + 1] = stage
    end
    local exchange = add(branch.quests[class], "Anthion's Parting Words", places.anthion, home, items, 0, "anthion")
    exchange.exchange = "anthion"
    path[#path + 1] = exchange
end

function Anthion.checkGroup(snapshot, step, approach, inside, needsCombat)
    local F = app.Forever
    local partySize = E.value(snapshot, "groupSize")
    local limit = approach.partyLimit or 5
    local allowed = snapshot.setRaid == false or (limit == 10 and snapshot.setRaid == true)
    local party = E.integer(partySize) and partySize > 1 and partySize <= limit and allowed
    local confirmed = party and snapshot.groupQuest == step.quest and snapshot.groupOccurrence == step.key
    if inside and not needsCombat then return true end
    if not inside and snapshot.setOutside ~= true then
        step.label = "Check dungeon wing"
        return false
    end
    if not inside then step.sessionWork = approach.instance and "dungeon" or "group" end
    if not party then
        step.label = "Gather a party"
        step.reason = (not approach.instance and "Arrange a group for this objective. "
            or limit == 10 and "Arrange your Blackrock Spire group and confirm quest credit. "
            or "Arrange a five-player dungeon party. ") .. step.reason
        return false
    end
    local key = approach.key
    if not inside and key then
        local count = F.itemCount(key.id)
        local equipped = key.id == 12344 and (app.Character.equippedItemID("Finger0Slot") == key.id
            or app.Character.equippedItemID("Finger1Slot") == key.id)
        if not (count and count > 0) and not equipped and not (confirmed and snapshot.groupEntrance == key.id) then
            step.label, step.entranceTarget = "Check dungeon entry", key.id
            step.reason = "Confirm who can use the " .. key.name .. ". Use /whatnow group access when your party confirms this entrance. " .. step.reason
            return false
        end
    end
    if not confirmed then
        step.label = "Confirm group"
        step.reason = "Use /whatnow group ready when your party has agreed to this step. " .. step.reason
        return false
    end
    return true
end

function Anthion.inInstance(snapshot, approach)
    local instance = snapshot.setParty
    if not instance or instance.map ~= approach.instance then return false end
    if not approach.listings then return true end
    for _, listing in ipairs(approach.listings) do if instance.listing == listing then return true end end
    return false
end

function Anthion.objective(state, snapshot, step, activity)
    local objective = objectives[activity]
    local approach, instance = objective.approach, snapshot.setParty
    local inside = Anthion.inInstance(snapshot, approach)
        or (activity == "beads" and instance and (instance.map == 229 or instance.map == approach.instance))
    step.destination, step.reason = objective.destination, objective.reason
    if activity == "beads" and instance and instance.map == 229 then step.destination = "Blackrock Spire ogres" end
    if activity == "arena" then
        local count = app.Forever.itemCount(catalog.banner.id)
        if not count or count == 0 then
            step.item, step.itemName = catalog.banner.id, catalog.banner.name
            step.label = inside and "Check arena event" or "Check arena banner"
            step.reason = "Check your banner and the current arena event with your party. " .. objective.reason
            return step
        end
    end
    if not Anthion.checkGroup(snapshot, step, approach, inside, true) then return step end
    if inside then
        step.label, step.phase, step.inDungeon, step.fallback = objective.label, "objectives", true, nil
    else
        step.label, step.destination = "Find dungeon entrance", approach.name
        Wrist.approach(state, snapshot, step, approach, step.label, "Check dungeon time")
    end
    return step
end

function Anthion.findGhost(state, snapshot, step, place, name, site)
    local count = app.Forever.itemCount(revealer.id)
    if not count or count == 0 then
        step.label, step.item, step.itemName = "Check ghost revealer", revealer.id, revealer.name
        step.reason = "Check your bags or bank for the Extra-Dimensional Ghost Revealer from Mux."
        return
    end
    step.reason = step.reason .. " Use the Ghost Revealer near " .. name .. " at " .. site .. "."
    step.label = "Find " .. name
    Wrist.approach(state, snapshot, step, place, step.label, "Travel time unknown")
    if (app.Routes.distance(E.value(snapshot, "position"), step.point) or math.huge) <= app.Routes.arrivalRange then
        step.label, step.item, step.itemName = "Reveal " .. name, revealer.id, revealer.name
    end
end

function Anthion.approach(state, snapshot, step, place)
    if place == places.anthion then
        Anthion.findGhost(state, snapshot, step, place, "Anthion", "the Stratholme main gate")
        return true
    end
    local approach = approaches[place.approach]
    if not approach then return false end
    local inside = Anthion.inInstance(snapshot, approach)
    step.destination = place.name
    step.reason = step.reason .. (place == places.falrin and " Speak to Falrin in the Dire Maul library."
        or " Speak to Ysida in Rivendare's area after the rescue.")
    if not Anthion.checkGroup(snapshot, step, approach, inside, false) then return true end
    if inside then
        step.label = place == places.falrin and "Find Falrin" or "Find Ysida"
    else
        step.label, step.destination = "Find dungeon entrance", approach.name
        Wrist.approach(state, snapshot, step, approach, step.label, "Check dungeon time")
    end
    return true
end
