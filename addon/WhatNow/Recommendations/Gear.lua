local _, app = ...
local Gear = {}
app.Gear = Gear
local E = app.Evidence
Gear.vendorItem, Gear.questReward = {}, {}
for _, bag in ipairs(app.Pack.bagOptions) do
    if bag.vendor then Gear.vendorItem[bag.item] = true end
    if bag.quest then Gear.questReward[bag.quest] = true end
end

function Gear.decorateQuest(step, quest, snapshot)
    if not snapshot.smallestBag then return end
    for _, bag in ipairs(app.Pack.bagOptions) do
        if bag.quest == quest.id and (quest.rewardItems or {})[bag.item] and bag.slots > snapshot.smallestBag then
            step.goal, step.priority = "gear", step.priority + 2
            step.reason = step.reason .. " The current reward offers a " .. bag.slots
                .. "-slot general bag. Your smallest general-purpose slot holds " .. snapshot.smallestBag .. "."
            if step.label == "Do quest objectives" then step.label = "Earn bag space" end
            return
        end
    end
end

local stats = {
    { "ITEM_MOD_STRENGTH_SHORT", "Strength" }, { "ITEM_MOD_AGILITY_SHORT", "Agility" },
    { "ITEM_MOD_STAMINA_SHORT", "Stamina" }, { "ITEM_MOD_INTELLECT_SHORT", "Intellect" },
    { "ITEM_MOD_SPIRIT_SHORT", "Spirit" },
}

local function comparison(state, snapshot)
    local item = snapshot.gearComparison
    local summary = {}
    if item then
        for _, stat in ipairs(stats) do
            local before = app.Forever.plain(item.worn[stat[1]])
            local after = app.Forever.plain(item.stats[stat[1]])
            if E.finite(before) and E.finite(after) and before ~= after then
                summary[#summary + 1] = stat[2] .. " " .. string.format("%+g", after - before)
            end
        end
    end
    local reason = item and "Comparable base stats: " or "The current slot, item or equip requirements are unreadable."
    if item then
        reason = reason .. (#summary > 0 and table.concat(summary, ", ") or "no confirmed differences")
            .. ". Effects, set bonuses and role-specific value are unmodeled."
        if state.prefs.role then reason = reason .. "\nChosen role: " .. state.prefs.role .. "." end
    end
    return {
        key = "comparison:" .. state.prefs.compareItem, goal = "gear", title = item and item.title,
        label = "Compare equipment", priority = 4, reason = reason,
        evidence = "Current character, carried item and equipped slot",
    }
end

function Gear.candidates(state, snapshot, candidates)
    if state.prefs.goal ~= "gear" then return end
    if state.prefs.compareItem then candidates[#candidates + 1] = comparison(state, snapshot) end
    if not E.integer(snapshot.smallestBag) then return end
    local cash = E.value(snapshot, "cash")
    local protected = state.prefs.cashReserve or 0
    local activeFare = state.flight and (state.flight.pending or state.flight.reservation)
    local reserve = activeFare and not activeFare.paid and activeFare.fare or 0
    for _, bag in ipairs(app.Pack.bagOptions) do
        if bag.slots > snapshot.smallestBag then
            local offer = snapshot.vendor and snapshot.vendor[bag.item]
            if bag.vendor and offer and E.integer(cash) and offer.price + protected + reserve <= cash then
                local cap = state.prefs.gearBudget
                local affordable = E.integer(cap) and offer.price <= cap
                candidates[#candidates + 1] = {
                    key = "vendor:" .. bag.item, goal = "gear", title = bag.name,
                    label = affordable and "Buy larger bag" or "Compare vendor bag",
                    costs = affordable and { cash = offer.price } or nil, priority = 2,
                    reason = bag.slots .. " slots for " .. offer.price .. " copper at the open vendor. "
                        .. (affordable and "This fits your selected gear budget."
                            or "Set a gear budget to consider a purchase."),
                    evidence = "Current merchant offer and bag capacity",
                }
            elseif bag.recipe and snapshot.recipes and snapshot.recipes[bag.recipe] then
                candidates[#candidates + 1] = {
                    key = "craft-option:" .. bag.item, goal = "gear", title = bag.name,
                    label = "Review craft option", priority = 1,
                    reason = "Your learned " .. bag.name .. " recipe offers " .. bag.slots
                        .. " slots. Select the recipe goal to check and reserve its materials.",
                    evidence = "Current recipe and bag capacity",
                }
            end
        end
    end
end
