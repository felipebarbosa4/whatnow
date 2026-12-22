local _, app = ...
local MapPins = {}
app.MapPins = MapPins

local E, F = app.Evidence, app.Forever
local texture = "Interface\\AddOns\\WhatNow\\Media\\Destination.tga"
local minimapPinSize = 16

local function createPin(name, parent, size, onEnter)
    local pin = CreateFrame("Frame", name, parent)
    pin:SetSize(size, size)
    pin:EnableMouse(false)
    if pin.SetMouseClickEnabled and pin.SetMouseMotionEnabled then
        pin:SetMouseClickEnabled(false)
        pin:SetMouseMotionEnabled(true)
        pin:SetScript("OnEnter", onEnter)
        pin:SetScript("OnLeave", app.GoalIcon.dismiss)
        pin:SetScript("OnHide", app.GoalIcon.dismiss)
    end
    pin:Hide()
    local art = pin:CreateTexture(nil, "OVERLAY")
    art:SetAllPoints()
    return pin, art:SetTexture(texture)
end

-- Native frames can be created after the taxi event and reused while the map is open.
-- Only the addon's own arrow moves. Never change a native control or select a node.
local function visible(frame)
    return frame and (not frame.IsForbidden or F.read(frame.IsForbidden, frame) == false)
        and F.read(frame.IsVisible, frame) == true
end

local function flightTarget(offer, mapID)
    local map = F.plain(FlightMapFrame)
    if visible(map) then
        if visible(TaxiFrame) or F.read(map.GetMapID, map) ~= mapID then return end
        local target, count = nil, 0
        for pin in map:EnumeratePinsByTemplate("FlightMap_FlightPointPinTemplate") do
            count = count + 1
            if count > 240 or not F.plain(pin) then return end
            local node = F.plain(pin.taxiNodeData)
            local id, slot = F.field(node, "nodeID", "number"), F.field(node, "slotIndex", "number")
            if not id or not slot then return end
            if id == offer.id or slot == offer.slot then
                if target or id ~= offer.id or slot ~= offer.slot or not visible(pin)
                    or F.field(node, "state", "number") ~= Enum.FlightPathState.Reachable
                    or F.name(F.field(node, "name", "string")) ~= offer.name then return end
                target = pin
            end
        end
        return target
    end
    local button = F.plain(_G["TaxiButton" .. offer.slot])
    if visible(TaxiFrame) and visible(TaxiRouteMap) and visible(button)
        and F.read(button.GetParent, button) == TaxiRouteMap and F.read(button.GetID, button) == offer.slot
        and F.read(TaxiNodeGetType, offer.slot) == "REACHABLE"
        and F.name(F.read(TaxiNodeName, offer.slot)) == offer.name then return button end
end

-- Measure visible native controls without anchoring the guide to them.
local function buttonPosition(button, arrow)
    if not visible(button) then return end
    local x, y, width, height = F.read(button.GetRect, button)
    local scale = F.read(button.GetEffectiveScale, button)
    local screen = F.read(UIParent.GetEffectiveScale, UIParent)
    local own = F.read(arrow.GetEffectiveScale, arrow)
    local right, top = F.read(UIParent.GetWidth, UIParent), F.read(UIParent.GetHeight, UIParent)
    if not E.finite(x) or not E.finite(y) or not E.finite(width) or not E.finite(height)
        or not E.finite(scale) or not E.finite(screen) or not E.finite(own)
        or not E.finite(right) or not E.finite(top) or width <= 0 or height <= 0
        or scale <= 0 or screen <= 0 or own <= 0 or x < 0 or y < 0
        or (x + width) * scale > right * screen or (y + height) * scale > top * screen then return end
    local center = (x + width / 2) * scale / own
    if center < 16 or center + 16 > right * screen / own then return end
    local above = (y + height) * scale / own
    if above + 32 <= top * screen / own then return center, above, "BOTTOM" end
    if y * scale / own >= 32 then return center, y * scale / own, "TOP" end
end

local function bagPosition(target, arrow)
    local button, container = F.read(ContainerFrameUtil_GetItemButtonAndContainer, target.bag, target.slot)
    if not visible(button) or not visible(container) or F.plain(button.containerFrame) ~= container
        or F.read(button.GetBagID, button) ~= target.bag or F.read(button.GetID, button) ~= target.slot then return end
    return buttonPosition(button, arrow)
end

function MapPins.flightPointer(hud, arrow, tip, label, showDestination)
    local anchor
    local function point(target)
        if anchor == target then return end
        arrow:ClearAllPoints()
        if target and pcall(arrow.SetPoint, arrow, "BOTTOM", target, "TOP", 0, 0) then
            arrow:SetFrameStrata("DIALOG")
            arrow:SetSize(36, 36)
            tip:SetRotation(math.pi)
            anchor = target
        else
            arrow:SetFrameStrata(F.read(hud.GetFrameStrata, hud) or "MEDIUM")
            arrow:SetSize(22, 22)
            tip:SetRotation(-math.pi / 2)
            arrow:SetPoint("RIGHT", label, "LEFT", -2, 0)
            anchor = nil
        end
    end
    local function stop()
        hud:SetScript("OnUpdate", nil)
        point(nil)
        arrow:Hide()
    end
    local function show(step, state, snapshot)
        stop()
        if not step then return end
        arrow:SetPoint("RIGHT", label, "LEFT", -2, 0)
        arrow:Show()
        if (step.mailTarget or step.bagTarget) and not step.weeklyJoin and not step.weeklyPartyButton then
            local target, elapsed = step.mailTarget or step.bagTarget, 0
            local lastX, lastY, lastSide
            local function follow(_, delta)
                elapsed = elapsed + delta
                if elapsed < 0.2 then return end
                elapsed = 0
                if F.travelState() ~= false then return stop() end
                local x, y, side
                if step.mailTarget then
                    local valid, button = F.read(app.Mail.patternButton, target)
                    if valid == false then
                        target.invalid, step.mailLocation = true, nil
                        showDestination(step)
                        return stop()
                    end
                    if valid and button then x, y, side = F.read(buttonPosition, button, arrow) end
                elseif not app.Character.matchesBagSlot(target) then
                    point(nil)
                    hud:SetScript("OnUpdate", nil)
                    step.bagTarget, step.bagLocation = nil, nil
                    showDestination(step)
                    return
                else
                    x, y, side = F.read(bagPosition, target, arrow)
                end
                if not side then
                    point(nil)
                elseif anchor ~= target or x ~= lastX or y ~= lastY or side ~= lastSide then
                    arrow:ClearAllPoints()
                    arrow:SetPoint(side, UIParent, "BOTTOMLEFT", x, y)
                    arrow:SetFrameStrata("DIALOG")
                    arrow:SetSize(32, 32)
                    tip:SetRotation(side == "BOTTOM" and math.pi or 0)
                    anchor, lastX, lastY, lastSide = target, x, y, side
                end
            end
            if step.mailTarget or type(ContainerFrameUtil_GetItemButtonAndContainer) == "function" then
                hud:SetScript("OnUpdate", follow)
                follow(nil, 0.2)
            end
            return
        end
        if step.label ~= "Take flight" and not step.weeklyFlight then return end
        local ledger = state and state.flight
        local quote = ledger and ledger.reservation
        local offer = quote and snapshot and F.selectedTaxiOffer(snapshot, snapshot.taxiSession, quote.slot)
        if not offer or offer.id ~= quote.id or offer.point ~= quote.point or offer.fare ~= quote.fare
            or offer.name ~= step.destination or not snapshot.taxiOpen then return stop() end
        local elapsed = 0
        local function refresh(_, delta)
            elapsed = elapsed + delta
            if elapsed < 0.2 then return end
            elapsed = 0
            if state.flight ~= ledger or ledger.reservation ~= quote or F.travelState() ~= false then return stop() end
            local mapID = snapshot.taxi.map
            if F.read(GetTaxiMapID) ~= mapID or F.read(TaxiNodeCost, offer.slot) ~= offer.fare then
                point(nil)
                arrow:Hide()
                return
            end
            point(F.read(flightTarget, offer, mapID))
            arrow:Show()
        end
        hud:SetScript("OnUpdate", refresh)
        refresh(nil, 0.2)
    end
    return show, stop
end

function MapPins.create()
    local point, distance, currentStep
    local provider, mapPin, mapArt
    local minimap, miniDriver, miniPin, miniArt
    local lastX, lastY
    local mapLoader

    local function showTooltip(pin)
        local tip, step = GameTooltip, currentStep
        if not (tip and step and pin:IsShown()) then return end
        local objective = F.name(step.title)
        local destination = F.name(step.destination) or objective or "WhatNow destination"
        local action = F.name(step.approachAction or step.label)
        local item = F.name(step.itemName)
        tip:SetOwner(pin, "ANCHOR_RIGHT")
        tip:ClearLines()
        tip:SetText(app.Locale.text(destination))
        if action and action ~= destination then tip:AddLine(app.Locale.text(action), 0.92, 0.94, 1, true) end
        if objective and objective ~= destination and objective ~= action then
            tip:AddLine(app.Locale.text(objective), 0.82, 0.87, 0.92, true)
        end
        if item and item ~= objective and item ~= destination and item ~= action then
            tip:AddLine(item, 0.82, 0.87, 0.92, true)
        end
        tip:Show()
    end

    local function refreshMap(self)
        local map = self:GetMap()
        local canvas = point and map:IsShown() and F.read(map.GetMapID, map) == point.map and map:GetCanvas()
        local width, height
        if canvas then width, height = F.read(canvas.GetSize, canvas) end
        if not (E.finite(width) and E.finite(height) and width > 0 and height > 0) then
            if mapPin then mapPin:Hide() end
            return
        end
        if not mapPin then mapPin, mapArt = createPin("WhatNowWorldWaypoint", canvas, 22, showTooltip) end
        if not mapArt then return end
        mapPin:SetParent(canvas)
        mapPin:SetFrameLevel(canvas:GetFrameLevel() + 12)
        mapPin:ClearAllPoints()
        mapPin:SetPoint("CENTER", canvas, "TOPLEFT", point.x * width, -point.y * height)
        mapPin:Show()
    end

    local function attachWorldMap()
        local map = WorldMapFrame
        if not (map and type(map.AddDataProvider) == "function" and type(map.GetCanvas) == "function"
            and MapCanvasDataProviderMixin and type(CreateFromMixins) == "function") then return end
        provider = CreateFromMixins(MapCanvasDataProviderMixin)
        provider.RefreshAllData = refreshMap
        provider.OnCanvasSizeChanged = refreshMap
        provider.OnHide = function()
            if mapPin then mapPin:Hide() end
        end
        map:AddDataProvider(provider)
        if mapLoader then mapLoader:UnregisterEvent("ADDON_LOADED") end
        refreshMap(provider)
    end

    local function refreshMinimap()
        local api = C_Minimap
        local radius = F.read(api and api.GetViewRadius)
        local map = F.read(api and api.GetUiMapID)
        local width, height = F.read(minimap.GetSize, minimap)
        local rotate = F.read(C_CVar and C_CVar.GetCVarBool, "rotateMinimap")
        local facing = rotate == true and F.read(GetPlayerFacing) or (rotate == false and 0 or nil)
        if not (point and distance and map == point.map and E.finite(radius) and radius > 0
            and E.finite(width) and width > 0 and E.finite(height) and height > 0
            and E.finite(facing) and facing >= 0 and facing <= 2 * math.pi) then
            miniPin:Hide()
            return
        end
        local mapRadius = math.min(width, height) / 2
        local offset = distance * mapRadius / radius
        if offset > mapRadius - minimapPinSize / 2 then
            miniPin:Hide()
            return
        end
        local angle = currentStep.bearing + facing
        local x, y = offset * math.sin(angle), offset * math.cos(angle)
        if x ~= lastX or y ~= lastY then
            miniPin:ClearAllPoints()
            miniPin:SetPoint("CENTER", minimap, "CENTER", x, y)
            lastX, lastY = x, y
        end
        miniPin:Show()
    end

    local function attachMinimap()
        local container = MinimapCluster and MinimapCluster.MinimapContainer
        minimap = container and container.Minimap or Minimap
        if not minimap then return end
        miniDriver = CreateFrame("Frame", nil, minimap)
        miniDriver:SetAllPoints()
        miniDriver:Hide()
        miniPin, miniArt = createPin("WhatNowMinimapWaypoint", miniDriver, minimapPinSize, showTooltip)
        miniPin:SetFrameLevel(minimap:GetFrameLevel() + 6)
        local elapsed = 0
        miniDriver:SetScript("OnUpdate", function(_, delta)
            elapsed = elapsed + delta
            if elapsed < 0.125 then return end
            elapsed = 0
            refreshMinimap()
        end)
    end

    return function(step, yards)
        local hasBearing = step and E.finite(step.bearing) and E.finite(yards)
        local target = hasBearing and step.approachPoint or step and step.worldPin
        if target and (target.frame or not E.point(target.map, target.x, target.y)) then target = nil end
        local previous = currentStep
        currentStep, distance = target and step or nil, target and hasBearing and yards or nil
        if target ~= point then
            point = target
            if provider then refreshMap(provider) end
        end
        if point and not provider then
            attachWorldMap()
            if not provider and not mapLoader then
                mapLoader = CreateFrame("Frame")
                mapLoader:SetScript("OnEvent", attachWorldMap)
                mapLoader:RegisterEvent("ADDON_LOADED")
            end
        end
        if point and not miniDriver then attachMinimap() end
        if miniArt then
            if distance then
                miniDriver:Show()
                refreshMinimap()
            else
                miniPin:Hide()
                miniDriver:Hide()
            end
        end
        if currentStep and currentStep ~= previous then
            local tip = GameTooltip
            local owner = tip and tip:IsShown() and F.read(tip.GetOwner, tip)
            if owner and (owner == mapPin or owner == miniPin) then showTooltip(owner) end
        end
    end
end
