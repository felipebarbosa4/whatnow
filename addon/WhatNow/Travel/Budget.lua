local _, app = ...
local Budget = {}
app.Budget = Budget
local E = app.Evidence

local function passiveLegacyIntent(intent)
    return intent == "profession:assessment" or intent:match("^comparison:%d+$")
        or intent:match("^vendor:%d+$") or intent:match("^craft%-option:%d+$")
        or intent:match("^item:%d+$") or intent:match("^farm:") or intent:match("^review:farm:")
end

local function automaticAllowance(prefs, snapshot, protected)
    local cash = E.value(snapshot, "cash")
    local reserve = prefs.cashReserve or 0
    if E.integer(cash) and E.integer(protected) and E.integer(reserve) then
        return math.floor(math.max(0, cash - protected - reserve) * (prefs.flightPercent or 10) / 100)
    end
end

function Budget.open(state, intent, snapshot, protected)
    local budget = state.flight
    if budget and (budget.pending or budget.reservation) then return budget end
    local prefs = state.prefs
    if budget and prefs.flightBudget == nil and (budget.automaticAllowance ~= nil or budget.allowance == nil) then
        budget.automaticAllowance = budget.automaticAllowance or automaticAllowance(prefs, snapshot, protected)
        budget.allowance = budget.automaticAllowance
    end
    if not intent then return budget end
    local completion = state.progress[intent]
    if completion and completion.client then return budget end
    if budget then
        budget.intent = app.Quests.scopedFlightIntent(budget.intent) or budget.intent
        if budget.intent == intent then return budget end
        local history = state.progress[budget.intent]
        if budget.completed ~= true and not (history and history.client) then
            -- Older passive cues have no completion receipt. Adopt the new identity with the existing funds.
            if passiveLegacyIntent(budget.intent) then budget.intent = intent end
            return budget
        end
    end
    local initial = automaticAllowance(prefs, snapshot, protected)
    budget = {
        intent = intent, allowance = prefs.flightBudget or initial, automaticAllowance = initial, spent = 0,
        totalSpent = budget and budget.totalSpent or 0,
    }
    state.flight = budget
    return budget
end

function Budget.preview(state, intent, snapshot, protected)
    local current = state.flight
    -- Guidance revalidates an unbooked offer. Keep confirmed spending and pending trips in the preview.
    local flight = current and {
        intent = current.intent, allowance = current.allowance, automaticAllowance = current.automaticAllowance, spent = current.spent,
        totalSpent = current.totalSpent, pending = current.pending, completed = current.completed,
    }
    return Budget.open({ flight = flight, prefs = state.prefs, progress = state.progress }, intent, snapshot, protected or 0)
end

function Budget.reserveObstacle(budget, prefs, fare, cash, protected)
    if not E.integer(fare) then return "unknown fare" end
    if not E.integer(cash) then return "unknown cash" end
    if not budget or budget.pending or not E.integer(budget.allowance)
        or not E.integer(protected) or not E.integer(prefs.cashReserve or 0) then return "unconfirmed" end
    if fare > cash then return "insufficient cash" end
    if fare + protected + (prefs.cashReserve or 0) > cash then return "protected funds" end
    if budget.spent + fare > budget.allowance then return "over allowance" end
end

function Budget.canReserve(budget, prefs, fare, cash, protected)
    return Budget.reserveObstacle(budget, prefs, fare, cash, protected) == nil
end

-- The selected delivery may change while the original allowance lives on.
-- Only an outstanding quote for the current open map is reversible.
function Budget.deliveryOffer(state, snapshot)
    local ledger = state.flight
    local quote = ledger and ledger.reservation
    return quote and quote.deliveryIntent and quote.deliveryIntent == state.current
        and snapshot.taxiOpen and not ledger.pending and (ledger.spent or 0) == 0
end

function Budget.outstandingFare(ledger)
    local trip = ledger and (ledger.pending or ledger.reservation)
    return trip and not trip.paid and trip.fare or 0
end

function Budget.book(budget, offer, cash)
    local quote = budget and budget.reservation
    if not quote or quote.slot ~= offer.slot or quote.id ~= offer.id or quote.fare ~= offer.fare
        or not E.integer(cash) or budget.pending then return false end
    budget.reservation = nil
    budget.pending = quote
    quote.cashBefore = cash
    return true
end

function Budget.observeTrip(trip, flying, position, cash, observedSelection)
    if trip.arrived then return end
    if flying == true then
        trip.departed = true
        if not trip.paid and observedSelection and E.integer(cash) and trip.cashBefore - cash == trip.fare then
            trip.paid = true
            return true
        end
    elseif flying == false and trip.departed and position then
        local yards = app.Routes.distance(position, trip.point)
        trip.arrived = true
        return nil, yards ~= nil and yards <= 80
    end
end

function Budget.observe(budget, flying, position, cash, observedSelection, refused)
    local trip = budget and budget.pending
    if not trip then return end
    if refused and observedSelection and flying == false and not trip.departed and not trip.paid
        and E.integer(cash) and cash == trip.cashBefore then
        budget.pending = nil
        return true
    end
    if not (observedSelection or trip.departed or trip.paid) then return end
    local paid, arrived = Budget.observeTrip(trip, flying, position, cash, observedSelection)
    if paid then
        budget.spent = budget.spent + trip.fare
        budget.totalSpent = budget.totalSpent + trip.fare
    end
    if arrived ~= nil then
        budget.lastArrival = arrived and "expected destination" or "different or unreadable destination"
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
    return true
end

function Budget.replace(state, cap)
    local budget = state.flight
    if budget then
        if cap ~= nil and state.prefs.flightBudget == nil and budget.automaticAllowance == nil then
            budget.automaticAllowance = budget.allowance
        end
        budget.allowance = cap or budget.automaticAllowance
        budget.reservation = nil
    end
    state.prefs.flightBudget = cap
end
