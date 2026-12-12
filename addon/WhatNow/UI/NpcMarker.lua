local _, app = ...
local NpcMarker = {}
app.NpcMarker = NpcMarker

local F = app.Forever
local highlightRange = 35

local function matches(ids, id)
    if not id then return false end
    if id == ids then return true end
    if type(ids) == "table" then
        for _, candidate in ipairs(ids) do
            if candidate == id then return true end
        end
    end
    return false
end

local function plateToken(unit)
    return type(unit) == "string" and unit:match("^nameplate%d+$") ~= nil
end

local function matchingPlate(ids, removed)
    local api = C_NamePlate
    local plates = F.read(api and api.GetNamePlates)
    if type(plates) ~= "table" then return end
    local match, matchUnit
    for _, frame in pairs(plates) do
        local plate = F.plain(frame)
        if F.read(F.field(plate, "IsForbidden", "function"), plate) == false
            and F.read(F.field(plate, "IsVisible", "function"), plate) == true then
            local unit = F.read(F.field(plate, "GetUnit", "function"), plate)
            if plateToken(unit) and not removed[unit]
                and matches(ids, F.creatureID(unit)) and F.read(api.GetNamePlateForUnit, unit) == plate then
                if match then return end
                match, matchUnit = plate, unit
            end
        end
    end
    return match, matchUnit
end

function NpcMarker.create()
    local marker = CreateFrame("Frame", "WhatNowNpcMarker", UIParent)
    marker:SetSize(25, 25)
    marker:SetFrameStrata("HIGH")
    marker:EnableMouse(false)
    marker:Hide()
    local art = marker:CreateTexture(nil, "OVERLAY")
    art:SetAllPoints()
    local loaded = art:SetTexture("Interface\\AddOns\\WhatNow\\Media\\Destination.tga")
    local ids, attached, attachedUnit
    local removed, retryQueued = {}, false

    local function refresh()
        local plate, unit
        if loaded and ids and F.travelState() == false then
            plate, unit = matchingPlate(ids, removed)
        end
        if plate == attached and unit == attachedUnit then return end
        marker:Hide()
        marker:ClearAllPoints()
        attached, attachedUnit = nil, nil
        if plate and pcall(marker.SetPoint, marker, "BOTTOM", plate, "TOP", 0, 5) then
            attached, attachedUnit = plate, unit
            marker:Show()
        end
    end

    return {
        update = function(point, position)
            local distance = point and point.npc and app.Routes.distance(position, point)
            ids = distance and distance <= highlightRange and point.npc or nil
            refresh()
        end,
        changed = function(unit, leaving)
            if not plateToken(unit) then return end
            -- The native list can still contain the old unit while its frame is being released.
            removed[unit] = leaving and true or nil
            if not ids then return end
            local after = C_Timer and C_Timer.After
            if type(after) ~= "function" then
                refresh()
                return
            end
            if unit == attachedUnit or (not leaving and matches(ids, F.creatureID(unit))) then refresh() end
            if not retryQueued then
                retryQueued = true
                -- Retry once after the client finishes assigning frames for this event batch.
                after(0, function()
                    retryQueued = false
                    refresh()
                end)
            end
        end,
    }
end
