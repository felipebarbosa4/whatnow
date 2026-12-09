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

function Evidence.check(expression, snapshot)
    if expression == nil then return true end
    local op = expression.op
    if op == "all" or op == "any" then
        local decisive = op == "any"
        local unknown = false
        for _, term in ipairs(expression.terms) do
            local result = Evidence.check(term, snapshot)
            if result == decisive then return decisive end
            if result == nil then unknown = true end
        end
        if not unknown then return not decisive end
    elseif op == "not" then
        local result = Evidence.check(expression.term, snapshot)
        if result ~= nil then return not result end
    else
        local value = Evidence.value(snapshot, expression.fact)
        if value == nil then return nil end
        if op == "eq" then return value == expression.value end
        if op == "gte" and Evidence.finite(value) and Evidence.finite(expression.value) then
            return value >= expression.value
        end
    end
end

function Evidence.point(map, x, y)
    if not Evidence.integer(map) or map == 0 or not Evidence.finite(x) or not Evidence.finite(y)
        or x < 0 or x > 1 or y < 0 or y > 1 or (x == 0 and y == 0) then
        return nil
    end
    return { map = map, x = x, y = y }
end
