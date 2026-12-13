local _, app = ...
local Evidence = {}
app.Evidence = Evidence

function Evidence.finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

function Evidence.integer(value)
    return Evidence.finite(value) and value >= 0 and value % 1 == 0
end

function Evidence.observed(value, source, revision)
    return {
        value = value,
        availability = value == nil and "unknown" or "readable",
        origin = "client",
        source = source,
        revision = revision,
    }
end

function Evidence.value(snapshot, key)
    local fact = snapshot.facts[key]
    if fact and fact.revision == snapshot.revision and fact.availability == "readable"
        and fact.origin == "client" then
        return fact.value
    end
end

local function unresolved(expression, snapshot, value)
    local fact = snapshot.facts[expression.fact]
    local cause = "incompatible"
    if not fact then
        cause = "missing"
    elseif fact.revision ~= snapshot.revision then
        cause = "stale"
    elseif fact.origin ~= "client" then
        cause = "unconfirmed"
    elseif value == nil then
        cause = "unreadable"
    end
    return nil, { { key = expression.fact, cause = cause, reason = expression.reason } }
end

function Evidence.check(expression, snapshot)
    if expression == nil then return true end
    local op = expression.op
    if op == "all" or op == "any" then
        local decisive = op == "any"
        local unknown
        for _, term in ipairs(expression.terms) do
            local result, reasons = Evidence.check(term, snapshot)
            if result == decisive then return decisive end
            if result == nil then
                if unknown then
                    for _, reason in ipairs(reasons) do unknown[#unknown + 1] = reason end
                else
                    unknown = reasons
                end
            end
        end
        if unknown then return nil, unknown end
        return not decisive
    elseif op == "not" then
        local result, reasons = Evidence.check(expression.term, snapshot)
        if result ~= nil then return not result end
        return nil, reasons
    else
        local value = Evidence.value(snapshot, expression.fact)
        if op == "eq" and value ~= nil then return value == expression.value end
        if op == "gte" and Evidence.finite(value) and Evidence.finite(expression.value) then
            return value >= expression.value
        end
        return unresolved(expression, snapshot, value)
    end
end

function Evidence.point(map, x, y)
    if not Evidence.integer(map) or map == 0 or not Evidence.finite(x) or not Evidence.finite(y)
        or x < 0 or x > 1 or y < 0 or y > 1 or (x == 0 and y == 0) then
        return nil
    end
    return { map = map, x = x, y = y }
end
