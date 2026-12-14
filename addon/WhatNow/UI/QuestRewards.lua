local _, app = ...
local QuestRewards = {}
app.QuestRewards = QuestRewards
local Icon = app.GoalIcon

local function text(parent, template)
    local font = parent:CreateFontString(nil, "OVERLAY", template)
    font:SetJustifyH("LEFT")
    return font
end

local function rewardRow(canvas)
    local frame = CreateFrame("Frame", nil, canvas)
    local icon = Icon.create(frame, nil, 32)
    icon:SetPoint("TOPLEFT", 0, 0)
    local name = text(frame, "GameFontHighlight")
    name:SetPoint("TOPLEFT", 42, -1)
    name:SetPoint("TOPRIGHT", -3, -1)
    name:SetMaxLines(1)
    local comparison = text(frame, "GameFontHighlightSmall")
    comparison:SetPoint("TOPLEFT", 42, -22)
    comparison:SetPoint("TOPRIGHT", -3, -22)
    comparison:SetWordWrap(true)
    return { frame = frame, icon = icon, name = name, comparison = comparison }
end

function QuestRewards.create(parent)
    local note = text(parent, "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", 17, -48)
    note:SetPoint("TOPRIGHT", -17, -48)
    note:SetWordWrap(true)
    local scroll = CreateFrame("ScrollFrame", "WhatNowQuestRewards", parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("BOTTOMRIGHT", -36, 16)
    local canvas = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(canvas)

    local groups = {
        { key = "fixed", label = "Fixed rewards", heading = text(canvas, "GameFontNormal") },
        { key = "choices", label = "Choose one", heading = text(canvas, "GameFontNormal") },
    }
    local rows, questKey = {}, nil
    local function clearRows(start)
        for index = start, #rows do
            local row = rows[index]
            Icon.render(row.icon, nil)
            row.frame:Hide()
        end
    end

    local view = {}
    function view.render(step, width, state, snapshot)
        if questKey ~= step.key then
            clearRows(1)
            scroll:SetVerticalScroll(0)
            questKey = step.key
        end
        local message = "Effects and role-specific performance need review."
        if snapshot.groupRole then message = "Planned role  " .. snapshot.groupRole .. ". " .. message end
        note:SetText(app.Locale.text(message))
        note:Show()
        scroll:SetPoint("TOPLEFT", 17, -58 - note:GetStringHeight())
        scroll:Show()
        canvas:SetWidth(width)
        local index, y = 0, 2
        for _, group in ipairs(groups) do
            local items, heading = step.questRewards[group.key], group.heading
            if items then
                heading:SetPoint("TOPLEFT", 0, -y)
                heading:SetText(app.Locale.text(group.label))
                heading:Show()
                y = y + 23
                for _, item in ipairs(items) do
                    index = index + 1
                    local row = rows[index] or rewardRow(canvas)
                    rows[index] = row
                    row.frame:SetWidth(width)
                    row.frame:SetPoint("TOPLEFT", 0, -y)
                    row.name:SetText(app.Locale.text(item.title))
                    row.comparison:SetText(app.Locale.text(app.Gear.equipmentDetails(item, snapshot, state.prefs, "on reward")))
                    Icon.render(row.icon, { item = item.id, itemLink = item.link, itemName = item.title })
                    row.frame:Show()
                    local height = math.max(36, 22 + row.comparison:GetStringHeight())
                    row.frame:SetHeight(height)
                    y = y + height + 13
                end
            else
                heading:Hide()
            end
        end
        clearRows(index + 1)
        canvas:SetHeight(y)
    end

    function view.hide()
        if not questKey then return end
        clearRows(1)
        note:Hide()
        scroll:Hide()
        questKey = nil
    end
    return view
end
