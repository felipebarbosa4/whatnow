local _, app = ...
local JournalView = {}
app.JournalView = JournalView
local Icon, Journal, Theme = app.GoalIcon, app.Journal, app.Theme
local pageSize = 20

local function font(parent, template)
    return parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
end

local function stepRow(step, current)
    local model = app.Guidance.model({ current = step })
    local objective = step.pvpObjective
    local status = current and "Now" or "Next"
    if objective and objective.count ~= nil then
        status = status .. "  " .. objective.count .. "/" .. objective.total
    end
    local title, detail = step.title or model.label, model.label
    if step.destination and step.destination ~= step.title then detail = detail .. "  ·  " .. step.destination end
    return { title = title, detail = detail ~= title and detail or nil, status = status, icon = model.icon, current = current }
end

local function createRow(parent, openDetails)
    local frame = CreateFrame("Button", nil, parent)
    frame:SetHeight(50)
    frame.background = Theme.fill(frame, Theme.inset)
    frame.icon = Icon.create(frame, nil, 33)
    frame.icon:SetPoint("LEFT", 9, 0)
    frame.title = font(frame, "GameFontHighlight")
    frame.title:SetPoint("TOPLEFT", 53, -8)
    frame.title:SetPoint("TOPRIGHT", -10, -8)
    frame.title:SetJustifyH("LEFT")
    frame.title:SetMaxLines(1)
    frame.detail = font(frame)
    frame.detail:SetPoint("BOTTOMLEFT", 53, 8)
    frame.detail:SetPoint("BOTTOMRIGHT", -94, 8)
    frame.detail:SetJustifyH("LEFT")
    frame.detail:SetMaxLines(1)
    frame.detail:SetTextColor(unpack(Theme.muted))
    frame.status = font(frame)
    frame.status:SetPoint("BOTTOMRIGHT", -10, 8)
    frame.status:SetJustifyH("RIGHT")
    frame.status:SetTextColor(unpack(Theme.cream))
    frame:SetScript("OnClick", function(self)
        if self.select then self.select() elseif self.current then openDetails() end
    end)
    frame.icon:SetScript("OnClick", function()
        if frame.select then frame.select() elseif frame.current then openDetails() end
    end)
    return frame
end

function JournalView.create(openDetails, dispatch)
    local panel = CreateFrame("Frame", "WhatNowJournal", UIParent)
    panel:SetPoint("CENTER")
    panel:SetClampedToScreen(true)
    panel:SetFrameStrata("DIALOG")
    panel:EnableMouse(true)
    Theme.panel(panel)
    panel:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "WhatNowJournal") end

    local heading = font(panel, "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 16, -16)
    heading:SetText(app.Locale.text("WhatNow Journal"))
    local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -5, -4)
    close:SetScript("OnClick", function() panel:Hide() end)

    local scroll = CreateFrame("ScrollFrame", "WhatNowJournalScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -85)
    scroll:SetPoint("BOTTOMRIGHT", -34, 47)
    local content = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(content)
    local subtitle = font(content, "GameFontNormal")
    Theme.readable(subtitle, 14)
    subtitle:SetPoint("TOPLEFT", 0, 0)
    subtitle:SetPoint("TOPRIGHT", 0, 0)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetWordWrap(true)
    local rows, tabs = {}, {}
    local tabLabels = { { "Today", "today" }, { "History", "history" }, { "Reals", "reals" },
        { "Sets", "sets" }, { "Tier 1", "tier" }, { "Writs", "writs" }, { "Gear", "gearplan" } }
    local mode, page = "today", 1
    local selected, craftedView, selectedPattern
    local gearSelection
    local seedItem = app.Pack.tierOne.artisan.limit.item
    local currentPlan, character, currentSnapshot, width
    local previous, following, render

    local function control(name, label, size, click)
        local button = CreateFrame("Button", name, panel, "UIPanelButtonTemplate")
        button:SetSize(size, 23)
        button:SetText(app.Locale.text(label))
        button:SetScript("OnClick", click)
        return button
    end

    local pagination = font(panel)
    pagination:SetPoint("BOTTOM", 0, 17)
    local follow = control("WhatNowJournalFollowSet", "Follow set", 105, function()
        if mode == "tier" then
            if craftedView then
                if selected == seedItem then
                    dispatch("followseed")
                elseif selected then
                    dispatch(selectedPattern and "followpattern" or "followartisan", tostring(selected))
                elseif character.prefs.goal == "seedpod" then
                    dispatch("followseed", "clear")
                elseif character.prefs.goal == "tierpattern" then
                    dispatch("followpattern", "clear")
                else
                    dispatch("craft", "clear")
                end
            else
                dispatch("followtier", selected and tostring(selected) or "clear")
            end
        else
            dispatch("followset", selected and tostring(selected) or "all")
        end
    end)
    follow:SetPoint("BOTTOMRIGHT", -16, 11)
    local upgrade = control("WhatNowJournalFollowWrist", "Follow wrist upgrade", 135, function() dispatch("followset", "upgrade") end)
    upgrade:SetPoint("BOTTOMLEFT", 16, 11)
    local variant = control("WhatNowJournalTierVariant", "Next variant", 102, function()
        selected = nil
        scroll:SetVerticalScroll(0)
        dispatch("tiervariant")
    end)
    variant:SetPoint("BOTTOMLEFT", 16, 11)
    local switchTier = control("WhatNowJournalTierCraft", "Crafted", 88, function()
        craftedView, selected = not craftedView, nil
        scroll:SetVerticalScroll(0)
        render()
    end)
    switchTier:SetPoint("TOPRIGHT", -42, -11)
    local gearControls = {}
    for index, option in ipairs({ { "Follow", "follow" }, { "Pin", "pin" }, { "Later", "later" },
        { "Ignore", "ignore" }, { "Restore", "restore" }, { "/way", "waypoint" } }) do
        local action = option[2]
        local button = control("WhatNowGearPlan" .. action, option[1], 59, function()
            if action == "waypoint" then
                for _, row in ipairs(currentSnapshot.gearPlan.rows) do
                    if row.key == gearSelection then app.GearPlan.waypoint(row) break end
                end
            else
                dispatch("gearplanoption", action, gearSelection)
            end
        end)
        button:SetPoint("BOTTOMLEFT", 16 + (index - 1) * 62, 11)
        gearControls[action] = button
    end
    local gearRole = control("WhatNowGearPlanRole", "", 148, function() dispatch("gearplanoption", "role") end)
    gearRole:SetPoint("TOPLEFT", 16, -78)
    local gearFocus = control("WhatNowGearPlanFocus", "", 187, function()
        if currentSnapshot.gearPlan.fixedFocus then dispatch("settings") else dispatch("gearplanoption", "focus") end
    end)
    gearFocus:SetPoint("LEFT", gearRole, "RIGHT", 6, 0)

    local function gearDetails(row)
        local lines = { row.title, row.status .. " · " .. row.label }
        if row.destination then lines[#lines + 1] = row.destination end
        for _, line in ipairs({ row.reason or "", row.comparison or "", row.roleNote or "", row.setNote or "",
            row.progress or "", row.blocker or "", row.sameActivity or "" }) do
            if line ~= "" then lines[#lines + 1] = line end
        end
        if row.alternative then
            local other = row.alternative
            local cost = ""
            if other.offer then
                local resource = other.offer.resource == "cash" and "copper" or "Tarnished Undermine Reals"
                cost = " · " .. other.offer.amount .. " " .. resource
            end
            lines[#lines + 1] = "Same slot · " .. other.title .. cost .. " · " .. other.status
        end
        if row.costs then
            local names = { cash = "copper", undermineReals = "Tarnished Undermine Reals", pvpHonor = "Honor" }
            local cost = {}
            for resource, quantity in pairs(row.costs) do
                if names[resource] then cost[#cost + 1] = quantity .. " " .. names[resource] end
            end
            table.sort(cost)
            if #cost > 0 then lines[#lines + 1] = "Reserved for this step · " .. table.concat(cost, " · ") end
        end
        if row.evidence then lines[#lines + 1] = "Source · " .. row.evidence end
        return table.concat(lines, "\n")
    end

    local function enable(button, allowed)
        if allowed then button:Enable() else button:Disable() end
    end

    render = function()
        local data, title = {}, ""
        local today = currentSnapshot.dailyWindow
        content:SetWidth(width - 50)
        follow:Hide()
        follow:Enable()
        upgrade:Hide()
        variant:Hide()
        switchTier:Hide()
        gearRole:Hide()
        gearFocus:Hide()
        for _, button in pairs(gearControls) do button:Hide() end
        scroll:SetPoint("TOPLEFT", 16, mode == "gearplan" and -114 or -85)
        if mode == "today" then
            if currentPlan.current then
                data[#data + 1] = stepRow(currentPlan.current, true)
                if currentPlan.next then data[#data + 1] = stepRow(currentPlan.next, false) end
            else
                title = currentPlan.status.label
            end
            local done = Journal.records(character, today, true)
            if #done > 0 then
                data[#data + 1] = { heading = "Completed today" }
                for index = 1, math.min(3, #done) do data[#data + 1] = Journal.describe(done[index]) end
            end
            previous:Hide()
            following:Hide()
            pagination:SetText("")
        elseif mode == "gearplan" then
            previous:Hide()
            following:Hide()
            pagination:SetText("")
            local model = currentSnapshot.gearPlan
            if model then
                gearRole:SetText(app.Locale.text("Role: " .. model.role))
                gearFocus:SetText(app.Locale.text("Focus: " .. model.focus .. (model.fixedFocus and " (Settings)" or "")))
                gearRole:Show()
                gearFocus:Show()
                local selectedRow
                for _, row in ipairs(model.rows) do
                    if row.key == gearSelection then selectedRow = row break end
                end
                local reals = app.Evidence.value(currentSnapshot, "undermineReals")
                local wallet = reals and ("Tarnished Undermine Reals " .. reals) or "Tarnished Undermine Reals unknown"
                title = model.unconfirmed and ("Talent loadout unavailable · General profile\n" .. wallet) or wallet
                if model.talents then
                    local talents = {}
                    for _, group in ipairs(model.talents) do talents[#talents + 1] = group.name .. " " .. group.points end
                    title = table.concat(talents, " / ") .. "\n" .. title
                end
                if selectedRow then title = title .. "\n\n" .. gearDetails(selectedRow) end
                local selectedAlternative = selectedRow and selectedRow.alternative
                local selectedCompanion = selectedRow and selectedRow.setCompanion
                local related = (selectedAlternative and 1 or 0)
                    + (selectedCompanion and (not selectedAlternative or selectedCompanion.key ~= selectedAlternative.key) and 1 or 0)
                local visible = 0
                for index, row in ipairs(model.rows) do
                    if (index <= 4 and visible < 4 - related) or row == selectedRow
                        or (selectedAlternative and row.key == selectedAlternative.key)
                        or (selectedCompanion and row.key == selectedCompanion.key) then
                        local detail = row.label
                        if row.activity then detail = detail .. " · " .. row.activity end
                        data[#data + 1] = { title = row.title, detail = detail,
                            status = row.pinned and "Pinned" or row.status, gearKey = row.key,
                            icon = { item = row.item, itemName = row.title, itemLink = row.action and row.action.itemLink } }
                        visible = visible + 1
                    end
                end
                if #model.rows == 0 then title = title .. "\nNo verified opportunities for this focus. Try another focus or check your gear." end
                for _, button in pairs(gearControls) do button:Show() end
                enable(gearControls.follow, not model.active)
                enable(gearControls.pin, selectedRow ~= nil
                    and (selectedRow.pinned or (not selectedRow.owned and selectedRow.pinnable ~= false)))
                gearControls.pin:SetText(app.Locale.text(selectedRow and selectedRow.pinned and "Unpin" or "Pin"))
                enable(gearControls.later, selectedRow ~= nil and not selectedRow.pinned)
                enable(gearControls.ignore, selectedRow ~= nil and not selectedRow.pinned)
                enable(gearControls.waypoint, selectedRow ~= nil and selectedRow.point ~= nil)
            else
                title = "Gear information updates when the game is ready."
            end
        elseif mode == "reals" then
            local items = app.DailyReals.rows(currentSnapshot)
            local first, last = (page - 1) * pageSize + 1, math.min(page * pageSize, #items)
            title = "Daily dungeon Reals"
            if today and today.boundary then
                title = title .. "\nRecorded today means the boss triggered its daily entry. Check the loot window for unclaimed Reals."
            else
                title = title .. "\nWaiting for the current daily reset."
            end
            for index = first, last do data[#data + 1] = items[index] end
            pagination:SetText(app.Locale.text(first .. "–" .. last .. " of " .. #items))
            if first > 1 then previous:Show() else previous:Hide() end
            if last < #items then following:Show() else following:Hide() end
        elseif mode == "sets" then
            previous:Hide()
            following:Hide()
            local set = currentSnapshot.dungeonSet
            local canFollow = character and character.prefs.content ~= "pvp"
            local hasTarget, selectionAvailable
            if set then
                title = set.name .. "  ·  " .. set.count .. "/" .. #set.rows .. " found"
                for _, entry in ipairs(set.rows) do
                    local piece = entry.piece
                    local drop, tooltip = app.DungeonSets.describe(entry)
                    local selectable = canFollow and entry.owned == false
                    hasTarget = hasTarget or selectable
                    if selectable and selected == piece.item then selectionAvailable = true end
                    data[#data + 1] = {
                        title = piece.name, detail = drop, status = entry.status,
                        item = selectable and piece.item or nil, setPiece = true,
                        icon = { item = piece.item, itemName = piece.name, itemTexture = piece.icon,
                            title = piece.name, description = tooltip },
                        current = currentPlan.current and currentPlan.current.setItem == piece.item,
                    }
                end
            else
                title = "Set information is unavailable. Check again when your character is ready."
            end
            if not selectionAvailable then selected = nil end
            if set and canFollow then
                if set.upgrade and not set.upgrade.complete then
                    local chain = set.upgrade.entry.chain
                    upgrade:SetWidth(chain == "anthion" and 205 or chain == "bodley" and 157 or 135)
                    upgrade:SetText(app.Locale.text(chain == "anthion" and "Upgrade boots, legs & shoulders"
                        or chain == "bodley" and "Upgrade helm & chest" or "Follow belt & gloves"))
                    upgrade:Show()
                elseif not set.upgrade and set.wrist and not set.wrist.complete then
                    upgrade:SetWidth(135)
                    upgrade:SetText(app.Locale.text("Follow wrist upgrade"))
                    upgrade:Show()
                end
            end
            if set and canFollow and hasTarget then
                follow:SetText(app.Locale.text(selected and "Follow piece" or "Follow set"))
                follow:Show()
                pagination:SetText("")
            else
                pagination:SetText(app.Locale.text(set and not canFollow and "Choose PvE or Both to follow a set." or ""))
            end
        elseif mode == "tier" then
            previous:Hide()
            following:Hide()
            local set = currentSnapshot.tierSet
            local active
            selectedPattern = nil
            if craftedView then
                local craft = character.craft
                if character.prefs.goal == "seedpod" then
                    active = seedItem
                elseif character.prefs.goal == "tierpattern" and character.tierPattern then
                    active = character.tierPattern.item
                elseif craft and craft.artisan and character.prefs.goal == "professions" and character.prefs.content ~= "pvp"
                    and not (character.progress[craft.key] or {}).client then active = craft.output end
            else
                active = character.prefs.goal == "tier" and character.prefs.tierItem
            end
            local hasTarget, selectionAvailable, selectedExchange
            if set then
                switchTier:SetText(app.Locale.text(craftedView and "Raid" or "Crafted"))
                switchTier:Show()
                local profile = set.profile
                local entries = craftedView and set.crafted or set.rows
                local count = craftedView and set.craftedCount or set.count
                title = profile.name .. "  ·  " .. count .. "/" .. #entries .. (craftedView and " crafted pieces found" or " raid pieces found")
                if profile.role then title = title .. "\n" .. profile.role end
                if set.basis then title = title .. "\n" .. (set.suggested and "Suggested  " or "") .. app.Locale.text(set.basis) end
                if set.variants > 1 then variant:Show() end
                for _, entry in ipairs(entries) do
                    local reward = entry.target.piece
                    local piece = craftedView and reward.crafted or reward
                    local describe = craftedView and app.TierSets.describeCraft or app.TierSets.describe
                    local detail, tooltip = describe(entry)
                    local selectable = entry.selectable and active ~= piece.item
                    hasTarget = hasTarget or selectable
                    if selectable and selected == piece.item then
                        selectionAvailable, selectedExchange = true, entry.counts
                        selectedPattern = entry.pattern
                    end
                    data[#data + 1] = {
                        title = reward.name, detail = detail, status = active == piece.item and "Following" or entry.status,
                        item = selectable and piece.item or nil, setPiece = true, current = active == piece.item,
                        icon = { item = piece.item, itemName = reward.name, itemTexture = piece.icon,
                            title = reward.name, description = tooltip },
                    }
                end
                if craftedView then
                    local limit = app.Pack.tierOne.artisan.limit
                    local seen = currentSnapshot.seedPod or {}
                    local selectable = not seen.unlocked and active ~= seedItem and character.prefs.content ~= "pvp"
                    if selectable and selected == seedItem then selectionAvailable = true end
                    local description = "Artisan's Tier allows " .. limit.base .. " crafted piece by default. "
                        .. "Using " .. limit.name .. " raises the limit to " .. limit.unlocked .. ".\n"
                        .. "Requires " .. limit.standing .. " with " .. limit.faction .. "."
                    hasTarget = hasTarget or selectable
                    data[#data + 1] = { title = limit.name, detail = "Equip a second crafted piece", setPiece = true,
                        item = selectable and seedItem or nil, current = active == seedItem,
                        status = seen.unlocked and "Unlocked" or (active == seedItem and "Following" or
                            (seen.carried and seen.carried > 0 and "In bags" or (seen.rank and seen.rank >= limit.rank
                                and "Standing met" or ("Requires " .. limit.standing)))),
                        icon = { item = limit.item, itemName = limit.name, itemTexture = limit.icon, description = description } }
                end
            else
                title = "Tier 1 information is unavailable while the character is being checked."
            end
            if not selectionAvailable then selected = nil end
            if selected or active or hasTarget then
                follow:SetText(app.Locale.text(selected and (selected == seedItem and "Follow unlock"
                    or selectedPattern and "Follow pattern" or craftedView and "Follow craft"
                    or selectedExchange and "Follow exchange" or "Follow token")
                    or active and "Stop following" or "Select a piece"))
                if not (selected or active) then follow:Disable() end
                follow:Show()
            end
            pagination:SetText(app.Locale.text(set and character.prefs.content == "pvp" and "Choose PvE or Both to follow a piece." or ""))
        else
            local writs = mode == "writs" and currentSnapshot.writs
            local items = mode == "writs" and (writs and writs.journal or {}) or Journal.records(character)
            page = math.min(page, math.max(1, math.ceil(#items / pageSize)))
            local first, last = (page - 1) * pageSize + 1, math.min(page * pageSize, #items)
            if writs and writs.remaining then title = "Special Deliveries  ·  " .. writs.remaining .. " remaining" end
            if last == 0 and title == "" then
                title = mode == "writs" and "No carried, accepted or completed writs could be confirmed."
                    or "No completed steps recorded."
            end
            for index = first, last do data[#data + 1] = mode == "writs" and items[index] or Journal.describe(items[index]) end
            pagination:SetText(app.Locale.text(#items > pageSize and (first .. "–" .. last .. " of " .. #items) or ""))
            if first > 1 then previous:Show() else previous:Hide() end
            if last < #items then following:Show() else following:Hide() end
        end
        for key, tab in pairs(tabs) do
            tab.background:SetColorTexture(unpack(key == mode and Theme.selected or Theme.inset))
            tab.label:SetTextColor(unpack(key == mode and Theme.cream or Theme.muted))
        end
        subtitle:SetText(app.Locale.text(title))
        local offset = title ~= "" and math.max(25, subtitle:GetStringHeight() + 9) or 0
        for index, view in ipairs(data) do
            local row = rows[index]
            if not row then
                row = createRow(content, openDetails)
                rows[index] = row
            end
            local item = view.item
            row.current = view.current and not view.setPiece
            local gearKey = view.gearKey
            row.select = (item or gearKey) and function()
                if gearKey then
                    gearSelection = gearSelection ~= gearKey and gearKey or nil
                    scroll:SetVerticalScroll(0)
                    render()
                    return
                end
                selected = selected ~= item and item or nil
                render()
            end or nil
            row:SetPoint("TOPLEFT", 0, -offset)
            row:SetPoint("TOPRIGHT", 0, -offset)
            local height = view.heading and 28 or (view.setPiece and 57 or 50)
            row:SetHeight(height)
            local highlight = view.current or (item and selected == item) or (gearKey and gearSelection == gearKey)
            row.background:SetColorTexture(unpack(highlight and Theme.selected or Theme.inset))
            local inset = view.icon and 53 or 10
            row.title:SetPoint("TOPLEFT", inset, -8)
            row.detail:SetPoint("BOTTOMLEFT", inset, 8)
            row.detail:SetMaxLines(view.setPiece and 2 or 1)
            row.detail:SetWordWrap(view.setPiece == true)
            row.title:SetText(app.Locale.text(view.heading or view.title))
            row.title:SetTextColor(unpack((view.date or view.heading) and Theme.muted or Theme.cream))
            row.detail:SetText(app.Locale.text(view.date and (view.status .. (view.detail and "  ·  " .. view.detail or "")) or (view.detail or "")))
            row.status:SetText(app.Locale.text(view.date or view.status or ""))
            Icon.render(row.icon, view.icon)
            row:Show()
            offset = offset + height + 4
        end
        for index = #data + 1, #rows do
            Icon.render(rows[index].icon)
            rows[index]:Hide()
        end
        content:SetHeight(math.max(1, offset))
    end

    local function selectTab(tab)
        mode, page, selected = tab, 1, nil
        scroll:SetVerticalScroll(0)
        if currentPlan then render() end
    end
    for _, tab in ipairs(tabLabels) do
        local label, key = tab[1], tab[2]
        local button = CreateFrame("Button", "WhatNowJournal" .. key:gsub("^%l", string.upper), panel)
        button.background = Theme.fill(button, Theme.inset)
        button.label = font(button, "GameFontHighlight")
        button.label:SetAllPoints()
        button.label:SetText(app.Locale.text(label))
        button:SetScript("OnClick", function()
            if key == "sets" or key == "writs" or key == "tier" or key == "reals" or key == "gearplan" then
                if mode ~= key then dispatch(key) end
            else
                selectTab(key)
            end
        end)
        tabs[key] = button
    end
    previous = control("WhatNowJournalPrevious", "Previous", 76, function()
        page = page - 1
        scroll:SetVerticalScroll(0)
        render()
    end)
    previous:SetPoint("BOTTOMLEFT", 16, 11)
    following = control("WhatNowJournalMore", "More", 76, function()
        page = page + 1
        scroll:SetVerticalScroll(0)
        render()
    end)
    following:SetPoint("BOTTOMRIGHT", -16, 11)
    panel:SetScript("OnHide", function()
        for _, row in ipairs(rows) do Icon.render(row.icon) end
        currentPlan, character, currentSnapshot = nil, nil, nil
    end)

    return {
        toggle = function(tab)
            if panel:IsShown() and mode == tab then panel:Hide() return end
            selectTab(tab)
            panel:Show()
        end,
        hide = function() panel:Hide() end,
        visible = function() return panel:IsShown() end,
        setsVisible = function() return panel:IsShown() and mode == "sets" end,
        writsVisible = function() return panel:IsShown() and mode == "writs" end,
        tierVisible = function() return panel:IsShown() and mode == "tier" end,
        realsVisible = function() return panel:IsShown() and mode == "reals" end,
        gearPlanVisible = function() return panel:IsShown() and mode == "gearplan" end,
        render = function(plan, state, snapshot)
            currentPlan, character, currentSnapshot = plan, state, snapshot
            local panelWidth = math.min(430, UIParent:GetWidth() - 20)
            if width ~= panelWidth then
                width = panelWidth
                local gap = 6
                local tabWidth = math.floor((width - 32 - (#tabLabels - 1) * gap) / #tabLabels)
                for index, tab in ipairs(tabLabels) do
                    local button = tabs[tab[2]]
                    button:SetSize(tabWidth, 25)
                    button:ClearAllPoints()
                    button:SetPoint("TOPLEFT", 16 + (index - 1) * (tabWidth + gap), -47)
                end
            end
            panel:SetSize(width, math.min(430, UIParent:GetHeight() - 20))
            render()
        end,
    }
end
