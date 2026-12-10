local _, app = ...
local PvPObjective = {}
app.PvPObjective = PvPObjective
local Icon = app.GoalIcon
local maxSegments, gap = 6, 4

local function progressText(objective)
    if objective.count ~= nil then return objective.count .. "/" .. objective.total end
end

function PvPObjective.target(objective, turnIn)
    local text = objective.text or "Objective unavailable"
    local progress = progressText(objective)
    if progress then text = text .. "\n" .. progress end
    return {
        title = objective.title, texture = objective.icon, description = text, quest = true, turnIn = turnIn,
    }
end

function PvPObjective.create(parent)
    local card = CreateFrame("Frame", "WhatNowPvPObjective", parent)
    card:SetPoint("TOPLEFT")
    card:SetPoint("TOPRIGHT")
    local background = card:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0.09, 0.14, 0.20, 1)

    local banner = CreateFrame("Frame", nil, card)
    banner:SetPoint("TOPLEFT")
    banner:SetPoint("TOPRIGHT")
    banner:SetHeight(56)
    card.art = banner:CreateTexture(nil, "BACKGROUND")
    card.art:SetAllPoints()
    card.art:SetTexCoord(0.04, 0.96, 0.25, 0.65)
    local shade = banner:CreateTexture(nil, "ARTWORK")
    shade:SetAllPoints()
    shade:SetColorTexture(0.04, 0.07, 0.12, 0.72)
    local trim = banner:CreateTexture(nil, "OVERLAY")
    trim:SetPoint("BOTTOMLEFT")
    trim:SetPoint("BOTTOMRIGHT")
    trim:SetHeight(1)
    trim:SetColorTexture(0.61, 0.44, 0.25, 1)

    card.badge = Icon.create(banner, "WhatNowPvPObjectiveIcon", 38)
    card.badge:SetPoint("LEFT", 12, 0)
    card.title = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    card.title:SetPoint("LEFT", 60, 0)
    card.title:SetPoint("RIGHT", -12, 0)
    card.title:SetJustifyH("LEFT")
    card.title:SetMaxLines(2)

    card.objective = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    card.objective:SetPoint("TOPLEFT", 12, -67)
    card.objective:SetPoint("TOPRIGHT", -12, -67)
    card.objective:SetJustifyH("LEFT")
    card.objective:SetWordWrap(true)
    card.progress = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.progress:SetPoint("BOTTOMRIGHT", -12, 11)
    card.progress:SetJustifyH("RIGHT")

    card.segments = {}
    for index = 1, maxSegments do
        local segment = card:CreateTexture(nil, "ARTWORK")
        segment:SetHeight(8)
        card.segments[index] = segment
    end
    card.fill = card:CreateTexture(nil, "OVERLAY")
    card.fill:SetHeight(8)
    card.fill:SetColorTexture(0.94, 0.65, 0.31, 1)
    card.fill:SetPoint("BOTTOMLEFT", 12, 13)
    card:Hide()
    return card
end

function PvPObjective.render(card, objective, width, turnIn)
    if not objective then
        Icon.render(card.badge)
        card:Hide()
        return 0
    end
    local hasArt = objective.art and card.art:SetTexture(objective.art)
    if hasArt then card.art:Show() else card.art:Hide() end
    local target = PvPObjective.target(objective, turnIn)
    Icon.render(card.badge, target)
    card.title:SetText(target.title)
    card.objective:SetText(objective.text or target.description)

    local progress = progressText(objective)
    card.progress:SetText(progress or (objective.text and "Progress unavailable") or "")
    local total, count = objective.total, objective.count
    local segmented = progress and total <= maxSegments
    local segments = progress and (segmented and total or 1) or 0
    local barWidth = math.max(1, width - 88)
    for index, segment in ipairs(card.segments) do
        if index <= segments then
            local segmentWidth = math.max(1, (barWidth - gap * (segments - 1)) / segments)
            segment:SetPoint("BOTTOMLEFT", 12 + (index - 1) * (segmentWidth + gap), 13)
            segment:SetWidth(segmentWidth)
            if segmented and index <= count then
                segment:SetColorTexture(0.94, 0.65, 0.31, 1)
            else
                segment:SetColorTexture(0.23, 0.30, 0.39, 1)
            end
            segment:Show()
        else
            segment:Hide()
        end
    end
    if progress and not segmented and count > 0 then
        card.fill:SetWidth(barWidth * (count / total))
        card.fill:Show()
    else
        card.fill:Hide()
    end
    card:Show()
    local height = 67 + card.objective:GetStringHeight() + (objective.text and 33 or 12)
    card:SetHeight(height)
    return height
end
