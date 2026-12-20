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

local function plateIdentity(plate, ids, removed)
    if F.read(F.field(plate, "IsForbidden", "function"), plate) ~= false
        or F.read(F.field(plate, "IsVisible", "function"), plate) ~= true then return end
    local unit = F.read(F.field(plate, "GetUnit", "function"), plate)
    if not plateToken(unit) or removed[unit] then return end
    local guid = F.read(UnitGUID, unit)
    if matches(ids, F.creatureFromGUID(guid))
        and F.read(C_NamePlate and C_NamePlate.GetNamePlateForUnit, unit) == plate then
        return unit, guid
    end
end

local function matchingPlate(ids, removed)
    local plates = F.read(C_NamePlate and C_NamePlate.GetNamePlates)
    if type(plates) ~= "table" then return end
    local match, matchUnit, matchGUID
    for _, frame in pairs(plates) do
        local plate = F.plain(frame)
        local unit, guid = F.read(plateIdentity, plate, ids, removed)
        if unit then
            if match then return end
            match, matchUnit, matchGUID = plate, unit, guid
        end
    end
    return match, matchUnit, matchGUID
end

function NpcMarker.create(actionArrow)
    local marker = CreateFrame("Frame", "WhatNowNpcMarker", UIParent)
    marker:SetFrameStrata("HIGH")
    marker:EnableMouse(false)
    marker:Hide()
    local art = marker:CreateTexture(nil, "OVERLAY")
    art:SetAllPoints()
    local loaded = art:SetTexture("Interface\\AddOns\\WhatNow\\Media\\Destination.tga")
    local tip = marker:CreateTexture(nil, "OVERLAY")
    tip:SetAllPoints()
    local tipLoaded = tip:SetTexture("Interface\\AddOns\\WhatNow\\Media\\Waypoint.tga")
    tip:SetRotation(math.pi)
    local ids, attached, attachedUnit, attachedGUID, atStop
    local removed, retryQueued = {}, false

    local function detach(safe)
        marker:Hide()
        marker:ClearAllPoints()
        attached, attachedUnit, attachedGUID = nil, nil, nil
        if atStop and safe then actionArrow:Show() end
    end

    local function refresh()
        if not ids and not attached then return end
        local safe = F.travelState() == false
        local plate, unit, guid
        if loaded and ids and safe then
            plate, unit, guid = matchingPlate(ids, removed)
        end
        if plate ~= attached or unit ~= attachedUnit or guid ~= attachedGUID then
            detach(safe)
            if plate and pcall(marker.SetPoint, marker, "BOTTOM", plate, "TOP", 0, 5) then
                attached, attachedUnit, attachedGUID = plate, unit, guid
            end
        end
        -- Reaching the stop can change the cue without changing the plate.
        if not attached then return end
        if atStop and tipLoaded then
            marker:SetSize(36, 36)
            art:Hide()
            tip:Show()
            actionArrow:Hide()
        else
            marker:SetSize(25, 25)
            tip:Hide()
            art:Show()
        end
        marker:Show()
    end

    -- A native frame can disappear or change units without a movement refresh.
    -- Only validate the attached plate while visible. Discovery stays event-driven.
    local elapsed = 0
    marker:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed < 0.2 or not attached then return end
        elapsed = 0
        local safe = F.travelState() == false
        local unit, guid
        if safe then unit, guid = F.read(plateIdentity, attached, ids, removed) end
        if unit ~= attachedUnit or guid ~= attachedGUID then detach(safe) end
    end)

    return {
        update = function(point, position, localAction)
            local distance = point and point.npc and app.Routes.distance(position, point)
            ids = distance and distance <= highlightRange and point.npc or nil
            atStop = localAction and distance and distance <= app.Routes.arrivalRadius(point)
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
