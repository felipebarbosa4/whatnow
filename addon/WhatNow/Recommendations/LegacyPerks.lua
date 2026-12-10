local _, app = ...
local LegacyPerks = {}
app.LegacyPerks = LegacyPerks

local E, F = app.Evidence, app.Forever
local read, field, plain = F.read, F.field, F.plain
local data = app.Pack.legacy
local perks = data.perks
local choices, gate = perks.choices, perks.resourcefulnessGate
local trees = { data.professionTree, perks.adventureTree, perks.resourcefulnessTree }

local function hasID(ids, wanted)
    if type(ids) ~= "table" or #ids > 16 then return false end
    for _, value in ipairs(ids) do
        if plain(value) == wanted then return true end
    end
    return false
end

local function currentConfigs(api)
    local configs = {}
    for _, tree in ipairs(trees) do
        local config = read(api.GetConfigIDByTreeID, tree)
        if not E.integer(config) or config == 0 then return end
        local staged = read(api.ConfigHasStagedChanges, config)
        if staged == true then return nil, "Finish your pending Legacy changes to refresh perk advice." end
        if staged ~= false then return end
        configs[tree] = config
    end
    return configs
end

local function nextRank(api, config, perk)
    local node = read(api.GetNodeInfo, config, perk.node)
    local entries = field(node, "entryIDs", "table")
    local rank = field(node, "currentRank", "number")
    if field(node, "ID", "number") ~= perk.node or field(node, "isVisible", "boolean") ~= true
        or not (entries and #entries == 1 and plain(entries[1]) == perk.entry)
        or not E.integer(rank) or rank >= perk.ranks then return end
    local entry = read(api.GetEntryInfo, config, perk.entry)
    if field(entry, "definitionID", "number") ~= perk.definition or field(entry, "maxRanks", "number") ~= perk.ranks then return end
    local definition = read(api.GetDefinitionInfo, perk.definition)
    if field(definition, "spellID", "number") ~= perk.spell then return end

    local costs = read(api.GetNodeCost, config, perk.node)
    local term = type(costs) == "table" and #costs == 1 and plain(costs[1])
    local cost = field(term, "amount", "number")
    local allowed = field(node, "canPurchaseRank", "boolean")
    local ready = field(term, "ID", "number") == data.currency and E.integer(cost) and cost > 0
        and allowed == true and field(node, "isAvailable", "boolean") == true
        and field(entry, "isAvailable", "boolean") == true and field(node, "isDisplayError", "boolean") == false
        and field(entry, "isDisplayError", "boolean") == false
        and read(api.CanPurchaseRank, config, perk.node, perk.entry) == true
    return { perk = perk, node = node, entry = entry, rank = rank + 1,
        cost = ready and cost or nil, blocked = allowed == false }
end

local function otherConditionsMet(api, config, ids)
    if type(ids) ~= "table" or #ids > 16 then return false end
    for _, value in ipairs(ids) do
        local id = plain(value)
        if not E.integer(id) or id == 0 then return false end
        if id ~= gate.condition then
            local condition = read(api.GetConditionInfo, config, id)
            if field(condition, "condID", "number") ~= id or field(condition, "isMet", "boolean") ~= true then return false end
        end
    end
    return true
end

local function remainingCapacity(api, configs, tree, balance)
    local cap = field(balance, "maxQuantity", "number")
    if not E.integer(cap) then return end
    local total, available = 0, field(balance, "quantity", "number")
    for _, otherTree in ipairs(trees) do
        local currency = otherTree == tree and balance
            or app.Legacy.currency(read(api.GetTreeCurrencyInfo, configs[otherTree], otherTree, true))
        local spent = field(currency, "spentInTree", "number")
        if not E.integer(spent) or field(currency, "quantity", "number") ~= available then return end
        total = total + spent
    end
    if total + available <= cap then return cap - total end
end

local function starterRank(api, configs, target, balance)
    local tree = target.perk.tree
    local config = configs[tree]
    local targetGroup = field(target.node, "groupIDs", "table")
    if not target.blocked or not hasID(targetGroup, gate.perkGroup)
        or field(target.node, "meetsEdgeRequirements", "boolean") ~= true then return end
    local condition = read(api.GetConditionInfo, config, gate.condition)
    if field(condition, "condID", "number") ~= gate.condition or field(condition, "isMet", "boolean") ~= false
        or field(condition, "traitCurrencyID", "number") ~= data.currency
        or field(condition, "spentAmountRequired", "number") ~= gate.required
        or not otherConditionsMet(api, config, field(target.node, "conditionIDs", "table"))
        or not otherConditionsMet(api, config, field(target.entry, "conditionIDs", "table")) then return end

    local groups = read(api.GetGroupCurrencyInfo, config, { gate.qualifyingGroup })
    local group = type(groups) == "table" and #groups == 1 and plain(groups[1])
    if field(group, "traitNodeGroupID", "number") ~= gate.qualifyingGroup then return end
    local groupCurrency = app.Legacy.currency(field(group, "currencyInfos", "table"))
    local toward = field(groupCurrency, "spent", "number")
    local treeSpent = field(balance, "spentInTree", "number")
    if not (E.integer(toward) and E.integer(treeSpent) and toward <= treeSpent and toward < gate.required) then return end
    local needed = gate.required - toward
    local capacity = remainingCapacity(api, configs, tree, balance)
    if not capacity or needed + gate.rankCost > capacity then return end

    local first = nextRank(api, config, choices.reinforce)
    if not (first and first.cost == gate.rankCost and needed <= (first.perk.ranks - first.rank + 1) * first.cost
        and hasID(field(first.node, "groupIDs", "table"), gate.qualifyingGroup)) then return end
    first.purpose = "This rank counts toward " .. target.perk.name .. ". The game shows " .. toward .. "/"
        .. gate.required .. " qualifying points in Resourcefulness."
    return first
end

local function canGainSkill(snapshot)
    local slots = snapshot.professionSlots or app.Character.professionSlots()
    for index = 1, 7 do
        local slot = slots and slots[index]
        if slot and slot.rank > 0 and slot.rank < slot.cap then return true end
    end
    return false
end

local function desiredPerk(state, snapshot, step)
    local goal, content = state.prefs.goal, state.prefs.content
    local challenge = step and step.legacyPoint
    if goal == "reputation" or (step and step.goal == "reputation") or (challenge and challenge.pvpStandings) then
        return choices.reputation
    end
    if content == "pvp" or (content ~= "pve" and step and step.content == "pvp") then return choices.honor end
    if step and step.gatherHerb then return choices.gather end
    if (goal == "professions" or (step and step.goal == "professions") or (challenge and challenge.skill))
        and canGainSkill(snapshot) then return choices.skill end
    local flight = state.flight and state.flight.reservation
    if flight and flight.fare > 0 then return choices.flying end
    if step and step.phase == "buy" and step.costs and step.costs.cash and step.costs.cash > 0 then return choices.discount end
    if step and snapshot.timedFarm and step.key == snapshot.timedFarm.site and not snapshot.timedFarm.interrupted then
        return choices.outdoors
    end
end

function LegacyPerks.observe(state, snapshot, step)
    local available, api = snapshot.legacySpendable, C_Traits
    if not (api and available and available > 0) then return end
    local perk = desiredPerk(state, snapshot, step)
    if not perk then return end
    local configs, note = currentConfigs(api)
    snapshot.legacyPerkNote = note
    if not configs then return end
    local config = configs[perk.tree]
    if read(api.CanEditConfig, config) ~= true then return end
    local balance = app.Legacy.currency(read(api.GetTreeCurrencyInfo, config, perk.tree, true))
    if field(balance, "quantity", "number") ~= available then return end
    local offer = nextRank(api, config, perk)
    if offer and not offer.cost and (perk == choices.honor or perk == choices.reputation) then
        offer = starterRank(api, configs, offer, balance)
    end
    if offer and offer.cost and offer.cost <= available then snapshot.legacyPerk = offer end
end
