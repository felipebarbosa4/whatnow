local _, app = ...
local Attunements = {}
app.Attunements = Attunements
local Icon, F, Theme = app.GoalIcon, app.Forever, app.Theme

local groupNotes = {
    group = "Group objective",
    dungeon = "Dungeon objective",
    escort = "Group escort",
}

local function stepTooltip(entry)
    local lines = { entry.status }
    if entry.pickup then lines[#lines + 1] = "Pickup at " .. entry.pickup end
    if entry.starter then lines[#lines + 1] = "Starts with " .. entry.starter end
    if entry.objectives then lines[#lines + 1] = "Objectives in " .. entry.objectives end
    if entry.handIn then lines[#lines + 1] = "Turn in at " .. entry.handIn end
    if groupNotes[entry.group] then lines[#lines + 1] = groupNotes[entry.group] end
    if entry.tip then lines[#lines + 1] = entry.tip end
    if entry.timingNote then lines[#lines + 1] = entry.timingNote end
    return table.concat(lines, "\n")
end

local function font(parent, template)
    local text = parent:CreateFontString(nil, "OVERLAY", template)
    text:SetJustifyH("LEFT")
    return text
end

local function questTitle(id)
    return F.name(F.read(C_QuestLog and C_QuestLog.GetTitleForQuestID, id))
end

local function renderMaterials(row, requirements)
    requirements = requirements or {}
    for index, requirement in ipairs(requirements) do
        local material = row.materials[index]
        if not material then
            local icon = Icon.create(row, nil, 28)
            icon:SetPoint("TOPLEFT", 42 + (index - 1) * 34, -40)
            local quantity = font(row, "GameFontHighlightSmall")
            quantity:SetPoint("TOP", icon, "BOTTOM", 0, -2)
            material = { icon = icon, quantity = quantity }
            row.materials[index] = material
        end
        local description, quantity = requirement.note, ""
        if requirement.count ~= nil then
            quantity = tostring(requirement.count)
            description = description .. "\nIn your bags  " .. quantity
        elseif requirement.checked then
            quantity = "?"
            description = description .. "\nBag count unavailable"
        end
        if requirement.quantity and requirement.quantity > 1 then
            description = description .. "\nRequired  " .. requirement.quantity
            if quantity ~= "" then quantity = quantity .. "/" .. requirement.quantity end
        end
        Icon.render(material.icon, { item = requirement.id, itemName = requirement.name, description = description })
        material.quantity:SetText(app.Locale.text(quantity))
    end
    for index = #requirements + 1, #row.materials do
        local material = row.materials[index]
        Icon.render(material.icon, nil)
        material.quantity:SetText("")
    end
end

function Attunements.create(dispatch)
    local panel = CreateFrame("Frame", "WhatNowAttunements", UIParent)
    panel:SetPoint("CENTER", UIParent, "CENTER")
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    Theme.panel(panel)
    panel:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "WhatNowAttunements") end

    local heading = font(panel, "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 18, -15)
    heading:SetText(app.Locale.text("Attunements"))
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -5, -5)
    close:SetScript("OnClick", function() panel:Hide() end)
    local follow = CreateFrame("Button", "WhatNowFollowAttunement", panel, "UIPanelButtonTemplate")
    follow:SetPoint("BOTTOMRIGHT", -18, 10)
    follow:SetSize(106, 24)
    follow:SetText(app.Locale.text("Follow key"))
    follow:SetScript("OnClick", function(button)
        if not button.track then return end
        panel:Hide()
        dispatch("key", button.track)
    end)

    local summary = font(panel, "GameFontHighlight")
    summary:SetWordWrap(true)
    summary:SetMaxLines(2)

    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("BOTTOMRIGHT", -36, 16)
    local canvas = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(canvas)
    local timing = font(canvas, "GameFontHighlight")
    timing:SetPoint("TOPLEFT", 0, 0)
    timing:SetPoint("TOPRIGHT", -8, 0)
    timing:SetWordWrap(true)
    local connector = canvas:CreateTexture(nil, "BACKGROUND")
    connector:SetColorTexture(unpack(Theme.border))

    local timeline, tabs, rows, headings = {}, {}, {}, {}
    local requestedTitles, rowByQuest = {}, {}
    local selected, lastRendered, tracks, notice, activeQuest
    local render

    local function choose(button)
        selected = button.track
        render()
    end

    local function addTab()
        local button = CreateFrame("Button", nil, panel)
        button.background = Theme.fill(button, Theme.inset)
        button.icon = Icon.create(button, nil, 32)
        button.icon:SetPoint("LEFT", 6, 0)
        button.icon:SetScript("OnClick", function() choose(button) end)
        button.text = font(button, "GameFontHighlight")
        button.text:SetPoint("LEFT", 46, 0)
        button.text:SetPoint("RIGHT", -7, 0)
        button.text:SetWordWrap(true)
        button.text:SetMaxLines(2)
        button:SetScript("OnClick", choose)
        return button
    end

    local function addRow()
        local row = CreateFrame("Frame", nil, canvas)
        row.background = Theme.fill(row, Theme.inset)
        row.icon = Icon.create(row, nil, 30)
        row.icon:SetPoint("TOPLEFT", 0, -5)
        row.materials = {}
        row.title = font(row, "GameFontHighlight")
        row.title:SetPoint("TOPLEFT", 42, -7)
        row.title:SetPoint("TOPRIGHT", -8, -7)
        row.title:SetMaxLines(1)
        row.status = font(row, "GameFontHighlightSmall")
        row.status:SetPoint("TOPLEFT", 42, -23)
        return row
    end

    render = function()
        local width = math.min(552, UIParent:GetWidth() - 24)
        panel:SetSize(width, math.min(520, UIParent:GetHeight() - 24))
        canvas:SetWidth(width - 54)
        local chosen, recheckAt
        for _, track in ipairs(tracks) do
            if track.id == selected then chosen = track end
            if track.timingRecheckAt then recheckAt = math.min(recheckAt or track.timingRecheckAt, track.timingRecheckAt) end
        end
        chosen = chosen or tracks[1]
        selected = chosen and chosen.id
        follow.track = chosen and chosen.followKey
        if follow.track then follow:Show() else follow:Hide() end
        scroll:SetPoint("BOTTOMRIGHT", -36, follow.track and 42 or 16)
        if lastRendered ~= selected then scroll:SetVerticalScroll(0) end
        lastRendered = selected
        local columns = math.max(1, math.min(#tracks, math.floor((width - 28) / 128)))
        local tabWidth = (width - 36 - 8 * (columns - 1)) / columns
        local tabsHeight = math.max(1, math.ceil(#tracks / columns)) * 52
        summary:SetPoint("TOPLEFT", 18, -48 - tabsHeight)
        summary:SetPoint("TOPRIGHT", -18, -48 - tabsHeight)
        scroll:SetPoint("TOPLEFT", 18, -85 - tabsHeight)
        for i, track in ipairs(tracks) do
            local tab = tabs[i] or addTab()
            tabs[i], tab.track = tab, track.id
            local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
            tab:SetPoint("TOPLEFT", 18 + column * (tabWidth + 8), -45 - row * 52)
            tab:SetSize(tabWidth, 44)
            tab.background:SetColorTexture(unpack(track == chosen and Theme.selected or Theme.inset))
            tab.text:SetText(app.Locale.text(app.Locale.unlockTitle(track.name)))
            Icon.render(tab.icon, { item = track.item, itemName = track.itemName, description = track.summary })
            tab:Show()
        end
        for i = #tracks + 1, #tabs do
            Icon.render(tabs[i].icon, nil)
            tabs[i]:Hide()
        end
        summary:SetText(app.Locale.text(chosen and chosen.summary or notice))
        local timingHeight = 0
        if chosen and chosen.timingNote then
            timing:SetText(app.Locale.text(chosen.timingNote))
            timing:Show()
            timingHeight = timing:GetStringHeight() + 12
        else
            timing:Hide()
        end
        local height, rowCount, headingCount = timingHeight, 0, 0
        rowByQuest = {}
        for _, stage in ipairs(chosen and chosen.stages or {}) do
            if stage.rule then
                headingCount = headingCount + 1
                local label = headings[headingCount] or font(canvas, "GameFontNormal")
                headings[headingCount] = label
                label:SetPoint("TOPLEFT", 42, -height - 4)
                label:SetText(app.Locale.text(stage.rule))
                label:Show()
                height = height + 22
            end
            for _, entry in ipairs(stage.steps or stage.quests) do
                rowCount = rowCount + 1
                local row = rows[rowCount] or addRow()
                local quest = entry.id
                rows[rowCount] = row
                row:SetPoint("TOPLEFT", 0, -height)
                row:SetPoint("TOPRIGHT", -1, -height)
                local rowHeight = entry.items and 84 or 39
                row:SetHeight(rowHeight)
                if quest then rowByQuest[quest] = row end
                row.background:SetColorTexture(unpack(quest and quest == activeQuest and Theme.selected or Theme.inset))
                local title = entry.title or (quest and questTitle(quest))
                row.title:SetText(app.Locale.text(title or ("Quest " .. quest)))
                row.status:SetText(app.Locale.text(entry.status))
                row.status:SetTextColor(unpack(entry.status == "Completed" and Theme.cream or Theme.muted))
                Icon.render(row.icon, { quest = quest ~= nil, item = entry.item, itemName = entry.itemName,
                    title = row.title:GetText(), description = stepTooltip(entry),
                    turnIn = entry.status == "Ready to turn in" or entry.status == "Completed" })
                renderMaterials(row, entry.items)
                row:Show()
                if quest and not title and not requestedTitles[quest] then
                    requestedTitles[quest] = true
                    F.read(C_QuestLog and C_QuestLog.RequestLoadQuestByID, quest)
                end
                height = height + rowHeight + 5
            end
        end
        for i = rowCount + 1, #rows do
            Icon.render(rows[i].icon, nil)
            renderMaterials(rows[i])
            rows[i]:Hide()
        end
        for i = headingCount + 1, #headings do headings[i]:Hide() end
        canvas:SetHeight(math.max(1, height))
        connector:SetPoint("TOPLEFT", 14, -timingHeight - 14)
        connector:SetSize(2, math.max(1, height - timingHeight - 30))
        if rowCount > 1 then connector:Show() else connector:Hide() end
        return recheckAt
    end

    pcall(panel.RegisterEvent, panel, "QUEST_DATA_LOAD_RESULT")
    panel:SetScript("OnEvent", function(_, _, questID, success)
        local id = F.eventQuestID(questID)
        if not id or not panel:IsShown() or F.plain(success) ~= true or not requestedTitles[id] then return end
        local row = rowByQuest[id]
        local title = row and questTitle(id)
        if title then
            row.title:SetText(app.Locale.text(title))
            row.icon.target.title = title
            Icon.render(row.icon, row.icon.target)
        end
    end)
    panel:SetScript("OnHide", function()
        for _, tab in ipairs(tabs) do Icon.dismiss(tab.icon) end
        for _, row in ipairs(rows) do
            Icon.dismiss(row.icon)
            for _, material in ipairs(row.materials) do Icon.dismiss(material.icon) end
        end
    end)
    function timeline.visible() return panel:IsShown() end
    function timeline.hide() panel:Hide() end
    function timeline.toggle(track)
        if panel:IsShown() and (not track or track == selected) then
            panel:Hide()
        else
            selected, lastRendered = track or selected, nil
            panel:Show()
        end
    end
    function timeline.render(list, message, quest)
        tracks, notice, activeQuest = list, message, quest
        return render()
    end
    return timeline
end
