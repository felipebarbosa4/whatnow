local _, app = ...
local Budget = {}
app.Budget = Budget
local E = app.Evidence

function Budget.open(state, step, snapshot, protected)
    local budget = state.flight
    if not step or (budget and (budget.pending or budget.reservation)) then return budget end
    local history = budget and state.progress[budget.intent]
    if budget and (budget.intent == step.key or not (history and history.client)) then return budget end
    local prefs = state.prefs
    local cash = E.value(snapshot, "cash")
    local reserve = prefs.cashReserve or 0
    local allowance = prefs.flightBudget
    if allowance == nil and E.integer(cash) and E.integer(protected) and E.integer(reserve) then
        local unreserved = math.max(0, cash - protected - reserve)
        allowance = math.floor(unreserved * (prefs.flightPercent or 10) / 100)
    end
    budget = {
        intent = step.key, allowance = allowance, spent = 0,
        totalSpent = budget and budget.totalSpent or 0,
    }
    state.flight = budget
    return budget
end

function Budget.canReserve(budget, prefs, fare, cash, protected)
    if not budget or budget.pending or not E.integer(budget.allowance) or not E.integer(fare)
        or not E.integer(cash) or not E.integer(protected) or not E.integer(prefs.cashReserve or 0) then
        return false
    end
    return budget.spent + fare <= budget.allowance and fare + protected + (prefs.cashReserve or 0) <= cash
end

function Budget.book(budget, slot, cash)
    local quote = budget and budget.reservation
    if not quote or quote.slot ~= slot or not E.integer(cash) or budget.pending then return false end
    budget.reservation = nil
    budget.pending = quote
    quote.cashBefore = cash
    return true
end

function Budget.observe(budget, flying, position, cash, observedSelection)
    local trip = budget and budget.pending
    if not trip then return end
    if flying == true then
        trip.departed = true
        if not trip.paid and observedSelection and E.integer(cash) and trip.cashBefore - cash == trip.fare then
            budget.spent = budget.spent + trip.fare
            budget.totalSpent = budget.totalSpent + trip.fare
            trip.paid = true
        end
    elseif flying == false and trip.departed and not trip.arrived and position then
        local yards = app.Routes.distance(position, trip.point)
        budget.lastArrival = yards and yards <= 80 and "expected destination" or "different or unreadable destination"
        trip.arrived = true
        if trip.paid then budget.pending = nil end
    end
end

function Budget.reconcile(state, paid)
    local budget = state.flight
    local trip = budget and budget.pending
    if not trip or trip.paid then return end
    if paid then
        budget.spent = budget.spent + trip.fare
        budget.totalSpent = budget.totalSpent + trip.fare
        budget.manualPayment = true
    end
    budget.pending = nil
end

function Budget.replace(state, cap)
    state.prefs.flightBudget = cap
    if state.flight and cap ~= nil then state.flight.allowance = cap end
end
