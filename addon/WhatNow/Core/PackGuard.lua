local addon, app = ...

local function keyLess(first, second)
    local kind = type(first)
    if kind ~= type(second) then return kind == "number" end
    if kind == "number" then return first < second end
    -- Sort strings by their bytes so the client locale cannot change the checksum.
    for index = 1, math.min(#first, #second) do
        local a, b = first:byte(index), second:byte(index)
        if a ~= b then return a < b end
    end
    return #first < #second
end

local function checksum(pack)
    local result, visiting = 0, {}
    local function mix(data)
        for index = 1, #data do
            result = (result * 131 + data:byte(index)) % 2147483647
        end
    end

    local function visit(value)
        local kind = type(value)
        if kind == "boolean" then
            mix(value and "T" or "F")
        elseif kind == "number" then
            assert(value == value and math.abs(value) < math.huge)
            local mantissa, exponent = math.frexp(value)
            mix(("N%.0f:%d;"):format(mantissa == 0 and 0 or mantissa * 2^53, exponent))
        elseif kind == "string" then
            mix("S" .. #value .. ":")
            mix(value)
        else
            assert(kind == "table" and not visiting[value] and not getmetatable(value))
            visiting[value] = true
            local keys = {}
            for key in pairs(value) do
                assert(type(key) == "string" or type(key) == "number")
                keys[#keys + 1] = key
            end
            table.sort(keys, keyLess)
            mix("{")
            for _, key in ipairs(keys) do
                visit(key)
                visit(value[key])
            end
            mix("}")
            visiting[value] = nil
        end
    end
    visit(pack)
    return result
end

-- The archive is verified separately. This one-time check binds the installed data to this runtime.
if type(app.Pack) == "table" and type(app.PackExpectedChecksum) == "number" then
    local valid, actual = pcall(checksum, app.Pack)
    if valid and actual == app.PackExpectedChecksum then
        app.PackReady = true
        return
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, name)
    if event ~= "ADDON_LOADED" or name ~= addon then return end
    events:UnregisterEvent("ADDON_LOADED")
    SLASH_WHATNOW1 = "/whatnow"
    SlashCmdList.WHATNOW = function()
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("WhatNow: Needs check. Reinstall WhatNow from the verified archive.")
        end
    end
end)
