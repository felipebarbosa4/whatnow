local _, app = ...
local Guidance = {}
app.Guidance = Guidance

function Guidance.model(plan)
    local step = plan.current or plan.status
    return {
        label = step.label,
        destination = step.direction and (step.direction .. "  " .. step.destination) or step.destination,
    }
end

local function button(parent, label, width, action)
    local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    control:SetSize(width, 24)
    control:SetText(label)
    control:SetScript("OnClick", action)
    return control
end

local function surface(frame, r, g, b)
    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints(frame)
    texture:SetColorTexture(r, g, b, 0.96)
end

function Guidance.create(dispatch, prefs)
    local view = {}
    local hud = CreateFrame("Button", "WhatNowGuidance", UIParent)
    hud:SetSize(232, 59)
    local x = app.Evidence.finite(prefs.x) and prefs.x or 0
    local y = app.Evidence.finite(prefs.y) and prefs.y or -165
    hud:SetPoint("CENTER", UIParent, "CENTER", x, y)
    hud:SetClampedToScreen(true)
    hud:SetMovable(true)
    hud:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    hud:RegisterForDrag("LeftButton")
    hud:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() then self:StartMoving() end
    end)
    hud:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local cx, cy = UIParent:GetCenter()
        if x and y and cx and cy then
            local parentUnits = UIParent:GetEffectiveScale() / self:GetEffectiveScale()
            dispatch("position", x - cx * parentUnits, y - cy * parentUnits)
        end
    end)
    surface(hud, 0.051, 0.075, 0.11)
    local accent = hud:CreateTexture(nil, "ARTWORK")
    accent:SetColorTexture(0.34, 0.76, 0.93, 1)
    accent:SetPoint("TOPLEFT", 0, 0)
    accent:SetPoint("BOTTOMLEFT", 0, 0)
    accent:SetWidth(3)

    local destination = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    destination:SetPoint("TOPLEFT", 12, -8)
    destination:SetPoint("TOPRIGHT", -12, -8)
    destination:SetJustifyH("LEFT")
    destination:SetWordWrap(true)
    destination:SetMaxLines(2)
    local label = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    label:SetPoint("BOTTOMLEFT", 12, 8)
    label:SetPoint("BOTTOMRIGHT", -12, 8)
    label:SetJustifyH("LEFT")
    label:SetTextColor(0.73, 0.91, 1)

    local details = CreateFrame("Frame", nil, UIParent)
    details:SetSize(394, 365)
    details:SetPoint("CENTER", UIParent, "CENTER", 0, 75)
    details:SetFrameStrata("DIALOG")
    details:SetClampedToScreen(true)
    details:EnableMouse(true)
    surface(details, 0.05, 0.075, 0.11)
    details:Hide()
    local heading = details:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 17, -16)
    heading:SetPoint("TOPRIGHT", -50, -16)
    heading:SetJustifyH("LEFT")
    heading:SetMaxLines(1)
    local close = button(details, "Close", 60, function() details:Hide() end)
    close:SetPoint("TOPRIGHT", -10, -10)
    local body = details:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    body:SetPoint("TOPLEFT", 17, -49)
    body:SetPoint("TOPRIGHT", -17, -49)
    body:SetJustifyH("LEFT")
    body:SetWordWrap(true)
    body:SetMaxLines(16)

    local actions = {
        { "Settings", "settings", 75 }, { "Later", "later", 57 },
        { "Pin", "pin", 60 }, { "Pause", "pause", 68 },
        { "Mark done", "done", 88 }, { "Undo done", "undo", 88 },
    }
    local controls = {}
    for index, spec in ipairs(actions) do
        local command = spec[2]
        local control = button(details, spec[1], spec[3], function() dispatch(command) end)
        controls[command] = control
        local row = index <= 4 and 1 or 2
        if index == 1 or index == 5 then
            control:SetPoint("BOTTOMLEFT", 16, row == 1 and 13 or 45)
        else
            control:SetPoint("LEFT", controls[actions[index - 1][2]], "RIGHT", 6, 0)
        end
    end
    hud:SetScript("OnClick", function() dispatch("details") end)

    local function setEnabled(control, enabled)
        if enabled then control:Enable() else control:Disable() end
    end

    function view.render(plan, state)
        local model = Guidance.model(plan)
        local size = state and state.prefs.scale
        hud:SetScale(type(size) == "number" and math.max(0.8, math.min(size, 1.6)) or 1)
        hud:SetHeight(model.destination and 63 or 38)
        destination:SetText(model.destination or "")
        label:SetText(model.label)
        if not details:IsShown() then return end
        local step = plan.current or plan.status
        local settings = view.mode == "settings"
        heading:SetText(settings and "Settings" or (step.title or step.label))
        if settings then
            body:SetText(
                "/whatnow goal auto|quests|unlocks|dungeons|reputation\n"
                .. "/whatnow goal professions|gear|gold\n"
                .. "/whatnow raid barrow|hyjal|onyxia|auto\n"
                .. "/whatnow owner auto|whatnow|other\n"
                .. "/whatnow scale 0.8–1.6. Shift-drag to move.\n"
                .. "/whatnow resume on|off\n"
                .. "/whatnow flightbudget copper|auto\n"
                .. "/whatnow reserve copper\n"
                .. "/whatnow hearth save|auto\n"
                .. "/whatnow finish bind|here|now|auto\n"
                .. "/whatnow finish bind next\n"
                .. "/whatnow group ready|access|solo\n"
                .. "/whatnow role auto|tank|healer|damage\n"
                .. "/whatnow craft name or ID amount\n"
                .. "/whatnow compare item ID or link\n"
                .. "/whatnow farm start|stop\n"
                .. "/whatnow diagnose"
            )
        else
            local text = step.reason
            local handInCost = step.phase == "turnIn" and step.costs and step.costs.cash
            if handInCost then text = text .. "\n\nThe hand-in costs " .. handInCost .. " copper." end
            if step.evidence then text = text .. "\n\nEvidence  " .. step.evidence end
            if plan.linenComparison then text = text .. "\n\n" .. plan.linenComparison end
            if plan.finishNote then text = text .. "\n\n" .. plan.finishNote end
            if plan.next then
                text = text .. "\n\nNext  " .. (plan.next.title or plan.next.label)
                if plan.sharedQuestStop then text = text .. "\nSame quest destination." end
            end
            body:SetText(text)
        end
        controls.settings:SetText(settings and "Details" or "Settings")
        controls.pause:SetText(state and state.prefs.paused and "Resume" or "Pause")
        controls.pin:SetText(state and plan.current and state.pinned == step.key and "Unpin" or "Pin")
        setEnabled(controls.pause, state ~= nil)
        setEnabled(controls.pin, plan.current and not plan.current.finish)
        setEnabled(controls.later, plan.current and not plan.current.finish)
        setEnabled(controls.done, plan.current and plan.current.manual)
        setEnabled(controls.undo, state and state.lastManual ~= nil)
    end

    function view.toggle(mode)
        if details:IsShown() and view.mode == mode then
            details:Hide()
        else
            view.mode = mode
            details:Show()
        end
    end
    return view
end
