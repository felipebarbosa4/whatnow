local _, app = ...
local Settings = {}
app.Settings = Settings
local E = app.Evidence

Settings.goalChoices = {
    { "Auto", "auto" }, { "Quests", "quests" }, { "Unlocks", "unlocks" },
    { "Dungeons", "dungeons" }, { "Reputation", "reputation" }, { "Professions", "professions" },
    { "Gear", "gear" }, { "Gold", "gold" }, { "Legacy", "legacy" },
}
Settings.contentChoices = { { "Both", "both" }, { "PvE", "pve" }, { "PvP", "pvp" } }
local goalHelp = {
    auto = "WhatNow chooses useful progress from your character and the time you have. Picking a goal is optional.",
    quests = "Follow eligible quests and turn-ins confirmed by the journal or quest giver.",
    unlocks = "Work toward keys and attunements. Details shows the access granted and the current requirements.",
    dungeons = "Prepare supported dungeon objectives and confirm access with your group.",
    reputation = "Advance a supported faction through available introductions and repeatable exchanges.",
    professions = "Review your skills, learned recipes and ways to get the materials you need.",
    skill = "Raise the selected profession. Your previous goal resumes when the game confirms the target rank.",
    gear = "Compare usable equipment and find a supported way to get an upgrade.",
    sets = "Follow the missing pieces of your class's Dungeon Set 1. Open Dungeon Set to see your pieces and sources.",
    tier = "Follow a carried raid token or an accepted exchange. Open Tier 1 in the Journal to review or stop the route.",
    tierpattern = "Follow the recipe for your selected crafted Tier 1 piece. Open the Crafted Journal to review or stop the route.",
    seedpod = "Follow the Rousing Seed Pod to unlock a second Artisan Tier piece. Review the current requirement in Details.",
    gold = "Find verified coin rewards and supported ways to gather or sell materials.",
    legacy = "Earn points through eligible quests, profession milestones and PvP challenges. Review available perk ranks in Legacy Points.",
    raids = "Prepare the selected raid using current access requirements and lockout evidence.",
}
local contentHelp = {
    both = "Consider both PvE progress and available PvP activities. Auto picks from the options the game confirms.",
    pve = "Focus on PvE quests, dungeons, gear and other character progression.",
    pvp = "Focus on flagged PvP quests and available battlegrounds. Choose the Auto goal to see eligible PvP options.",
}
local pages = { "Goals", "Stock", "Travel", "Spending", "Commands" }

local function setEnabled(widget, enabled)
    if enabled then widget:Enable() else widget:Disable() end
end

local function preference(key, default)
    return function(state)
        local value = state.prefs[key]
        if value == nil then return default end
        return value
    end
end

local function line(page, value, height, template)
    local label = page.frame:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    label:SetPoint("TOPLEFT", 0, -page.offset)
    label:SetPoint("TOPRIGHT", 0, -page.offset)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(true)
    label:SetText(app.Locale.text(value))
    page.offset = page.offset + height
    return label
end

local function inputValue(field, text)
    local value = text:match("^%s*(.-)%s*$"):lower()
    if field.reset and (value == "" or value == field.reset:lower() or value == "auto") then return "auto" end
    if not value:match("^%d+$") then return end
    local number = tonumber(value)
    if E.integer(number) and number >= field.minimum and number <= field.maximum then
        return string.format("%.0f", number)
    end
end

local function selectedGroup(group, state)
    local active = state and group.read and group.read(state)
    local current
    for _, choice in ipairs(group.buttons) do
        if choice.value == active then current = choice.label end
    end
    if current and group.command == "skill" and active ~= "clear" then
        local _, target = app.Professions.skillChoice(state)
        current = current .. " to " .. target.rank
    end
    if active == "raids" and group.command == "goal" then current = "Raids" end
    if active == "sets" and group.command == "goal" then current = "Dungeon Set" end
    if active == "tier" and group.command == "goal" then current = "Tier 1" end
    return active, current
end

local function availableForGroup(_, plan, snapshot, option)
    if option == "solo" then return true end
    local step = plan.current or plan.deferredDungeon
    if not step or (E.value(snapshot, "groupSize") or 0) <= 1 then return false end
    if step.setDungeon then return app.DungeonSets.canConfirm(snapshot, step, option) end
    if step.spelunkerDungeon then return app.LegacyDungeons.canConfirm(snapshot, step, option) end
    if option == "access" and step.groupAccessKey then return true end
    return step.quest and step.groupConfirmation ~= false and (option ~= "access" or step.entranceTarget ~= nil)
end

function Settings.create(parent, dispatch, makeButton)
    local container = CreateFrame("Frame", "WhatNowSettings", parent)
    container:SetPoint("TOPLEFT", 16, -47)
    container:SetPoint("BOTTOMRIGHT", -16, 78)
    container:Hide()
    local scroll = CreateFrame("ScrollFrame", nil, container, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -34)
    scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    local canvas = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(canvas)
    local controls, tabButtons = {}, {}
    local selected = "Goals"
    for _, name in ipairs(pages) do
        local frame = CreateFrame("Frame", nil, canvas)
        frame:SetAllPoints(canvas)
        frame:Hide()
        controls[name] = { frame = frame, offset = 3, groups = {}, fields = {} }
    end

    local function choices(page, title, command, options, read, available, columns)
        local label = line(page, title, 19, "GameFontNormal")
        local group = { title = title, command = command, read = read, available = available,
            label = label, buttons = {}, offset = page.offset, columns = math.min(columns or 3, #options) }
        for _, option in ipairs(options) do
            local value = option[2]
            local button = makeButton(page.frame, option[1], 84, function() dispatch(command, value) end)
            button.command, button.value = command, value
            group.buttons[#group.buttons + 1] = { button = button, label = option[1], value = value }
        end
        page.groups[#page.groups + 1] = group
        page.offset = page.offset + math.ceil(#options / group.columns) * 29 + 9
    end

    local function numberField(page, label, command, key, reset, minimum, maximum, divisor)
        local field = { key = key, reset = reset, minimum = minimum or 0,
            maximum = maximum or 9007199254740991, divisor = divisor or 1, saved = reset or "0" }
        local offset = page.offset
        local caption = line(page, label, 33)
        caption:SetPoint("TOPRIGHT", -152, -offset)
        caption:SetMaxLines(2)
        local edit = CreateFrame("EditBox", nil, page.frame, "InputBoxTemplate")
        edit.command = command
        edit:SetSize(91, 22)
        edit:SetPoint("TOPRIGHT", -53, -offset)
        edit:SetAutoFocus(false)
        edit:SetMaxLetters(22)
        edit:EnableMouse(true)
        field.edit = edit
        local function apply()
            if not field.enabled then return end
            local value = inputValue(field, edit:GetText())
            if not value then
                local message = command == "session" and "Enter 1 to 600 minutes or Auto."
                    or ("Use whole copper" .. (field.reset and (" or " .. field.reset) or "") .. ".")
                page.error:SetText(app.Locale.text(message))
                return
            end
            field.dirty = false
            edit:ClearFocus()
            page.error:SetText("")
            if command == "session" or value ~= inputValue(field, field.saved) then
                dispatch(command, value)
            else
                edit:SetText(field.saved)
            end
        end
        edit:SetScript("OnEnterPressed", apply)
        edit:SetScript("OnEscapePressed", function()
            field.dirty = false
            edit:SetText(field.saved)
            edit:ClearFocus()
            page.error:SetText("")
        end)
        edit:SetScript("OnTextChanged", function(_, userInput)
            if userInput then field.dirty = true end
        end)
        local index = #page.fields + 1
        edit:SetScript("OnTabPressed", function()
            local direction = app.Forever.read(IsShiftKeyDown) == true and -1 or 1
            local nextField = page.fields[(index - 1 + direction) % #page.fields + 1]
            nextField.edit:SetFocus()
        end)
        field.apply = makeButton(page.frame, command == "session" and "Start" or "Apply", 46, apply)
        field.apply:SetPoint("TOPRIGHT", 0, -offset + 1)
        page.fields[#page.fields + 1] = field
    end

    local goals = controls.Goals
    choices(goals, "Goal", "goal", Settings.goalChoices, preference("goal", "auto"))
    local goalDescription = line(goals, "", 48, "GameFontHighlightSmall")
    choices(goals, "Content", "content", Settings.contentChoices, preference("content", "both"))
    local contentDescription = line(goals, "", 45, "GameFontHighlightSmall")
    local legacy = makeButton(goals.frame, "Legacy Points", 114, function() dispatch("legacy") end)
    legacy:SetPoint("TOPLEFT", 0, -goals.offset)
    local dungeonSet = makeButton(goals.frame, "Dungeon Set", 104, function() dispatch("sets") end)
    dungeonSet:SetPoint("LEFT", legacy, "RIGHT", 8, 0)
    goals.offset = goals.offset + 35
    local dungeonGear = app.Pack.dungeonGear
    local itemChoices = { { "None", "clear" }, { dungeonGear.name, tostring(dungeonGear.item) } }
    for _, profile in ipairs(dungeonGear.accessTargets or {}) do
        itemChoices[#itemChoices + 1] = { profile.name, tostring(profile.item) }
    end
    choices(goals, "Gear target", "seek", itemChoices, function(state)
        local target = state.prefs.goal == "gear" and not state.prefs.compareItem and state.gearLoot
        return target and tostring(target.item) or "clear"
    end, nil, 2)
    choices(goals, "Profession", "profession",
        { { "Any", "auto" }, { "Tailoring", "tailoring" }, { "First Aid", "firstaid" },
            { "Alchemy", "alchemy" }, { "Cooking", "cooking" }, { "Engineering", "engineering" } },
        function(state)
            if state.prefs.goal == "professions" then return state.prefs.professionFocus or "auto" end
        end)
    choices(goals, "Skill goal", "skill",
        { { "Alchemy", "alchemy" }, { "Blacksmithing", "blacksmithing" }, { "Enchanting", "enchanting" },
            { "Engineering", "engineering" }, { "Leatherworking", "leatherworking" }, { "Tailoring", "tailoring" },
            { "Herbalism", "herbalism" }, { "Mining", "mining" }, { "Skinning", "skinning" },
            { "Cooking", "cooking" }, { "First Aid", "firstaid" }, { "Fishing", "fishing" }, { "Off", "clear" } },
        function(state)
            local _, target = app.Professions.skillChoice(state)
            return target and target.profession or "clear"
        end, function(state, _, snapshot, option) return app.Professions.skillGoalAvailable(state, snapshot, option) end)
    choices(goals, "Raid focus", "raid",
        { { "Barrow Deeps", "barrow" }, { "Hyjal Summit", "hyjal" }, { "Onyxia", "onyxia" }, { "Off", "auto" } },
        function(state) return state.prefs.goal == "raids" and state.prefs.raid or "auto" end)
    choices(goals, "Blasted Lands consumable", "buff",
        { { "Auto nearby", "clear" }, { "Strength", "strength" }, { "Stamina", "stamina" },
            { "Agility", "agility" }, { "Intellect", "intellect" }, { "Spirit", "spirit" } },
        function(state) return state.blastedBuff or "clear" end,
        function(state) return state.prefs.content ~= "pvp" end)

    local stock = controls.Stock
    local stockTarget = line(stock, "", 35, "GameFontNormal")
    stockTarget:SetPoint("TOPRIGHT", -90, -3)
    local clearStock = makeButton(stock.frame, "Clear goal", 82, function() dispatch("craft", "clear") end)
    clearStock:SetPoint("TOPRIGHT", 0, -3)
    local stockHelp = line(stock, "", 42, "GameFontHighlightSmall")
    local render, showCenarion
    local cenarionOffset = stock.offset
    local cenarionToggle = makeButton(stock.frame, "Cenarion gear", 134, function()
        showCenarion = not showCenarion
        render()
    end)
    cenarionToggle:SetPoint("TOPLEFT", 0, -cenarionOffset)
    stock.offset = stock.offset + 32
    local stockStatusHeight = stock.offset
    local quantityLabel = line(stock, "Additional items (1–10)", 30)
    quantityLabel:SetPoint("TOPRIGHT", -80, -stockStatusHeight)
    local stockAmount = CreateFrame("EditBox", "WhatNowStockAmount", stock.frame, "InputBoxTemplate")
    stockAmount:SetSize(66, 22)
    stockAmount:SetPoint("TOPRIGHT", 0, -stockStatusHeight)
    stockAmount:SetAutoFocus(false)
    stockAmount:SetMaxLetters(2)
    stockAmount:SetText("1")
    stockAmount:EnableMouse(true)
    stock.error = line(stock, "", 24, "GameFontHighlightSmall")
    stockAmount:SetScript("OnEnterPressed", function() stockAmount:ClearFocus() end)
    stockAmount:SetScript("OnTextChanged", function(_, userInput)
        if userInput then stock.error:SetText("") end
    end)
    stockAmount:SetScript("OnEscapePressed", function()
        stockAmount:ClearFocus()
        stock.error:SetText("")
    end)
    local stockLimits, stockChoices, cenarionChoices = { minimum = 1, maximum = 10 }, {}, {}
    local cenarionHelp = stock.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cenarionHelp:SetJustifyH("LEFT")
    cenarionHelp:SetWordWrap(true)
    cenarionHelp:Hide()

    local travel = controls.Travel
    line(travel, "Drag the waypoint arrow to move it.", 25, "GameFontHighlightSmall")
    choices(travel, "Waypoint arrow", "arrow", { { "Reset position", "reset" } })
    choices(travel, "Navigation", "owner",
        { { "Auto", "auto" }, { "WhatNow", "whatnow" }, { "Other guide", "other" } }, preference("owner", "auto"))
    line(travel, "Auto waits while a map waypoint is active. Choose WhatNow to follow its route or Other guide to pause its navigation.",
        43, "GameFontHighlightSmall")
    choices(travel, "Hearthstone", "hearth", { { "Auto", "auto" }, { "Save", "save" } },
        function(state) return state.prefs.saveHearth and "save" or "auto" end)
    choices(travel, "Resume on login", "resume", { { "On", "on" }, { "Off", "off" } },
        function(state) return state.prefs.resume == false and "off" or "on" end)
    choices(travel, "Group role", "role",
        { { "Auto", "auto" }, { "Tank", "tank" }, { "Healer", "healer" }, { "Damage", "damage" } },
        preference("role", "auto"))
    local talentContext = line(travel, "", 43, "GameFontHighlightSmall")
    choices(travel, "Current group", "group", { { "Ready", "ready" }, { "Access", "access" }, { "Solo", "solo" } },
        nil, availableForGroup)
    choices(travel, "Session finish", "finish",
        { { "Use bind", "bind" }, { "Finish here", "here" }, { "Clear finish", "auto" } })
    choices(travel, "Mount Hyjal", "hyjal", { { "Guide trip", "" }, { "Clear trip", "clear" } })
    numberField(travel, "Play time (minutes)", "session", "sessionSeconds", "Auto", 1, 600, 60)
    local sessionDescription = line(travel, "", 35, "GameFontHighlightSmall")
    line(travel, "Start counts down through reloads. Enter Auto for open-ended planning. Choose a finish to include the trip back.",
        43, "GameFontHighlightSmall")
    travel.error = line(travel, "", 29, "GameFontHighlightSmall")

    local spending = controls.Spending
    line(spending, "Choose how much coin to keep and which purchases WhatNow can suggest.", 33, "GameFontHighlightSmall")
    numberField(spending, "Cash reserve (copper)", "reserve", "cashReserve")
    numberField(spending, "Flight cap (copper)", "flightbudget", "flightBudget", "Auto")
    numberField(spending, "Material cap (copper)", "materialbudget", "materialBudget", "Unset")
    numberField(spending, "Equipment cap (copper)", "gearbudget", "gearBudget", "Unset")
    numberField(spending, "Training cap (copper)", "trainingbudget", "trainingBudget", "Unset")
    line(spending, "Flight cap applies to the active goal. Auto starts at 10% of unreserved coin by default.", 43,
        "GameFontHighlightSmall")
    line(spending, "Equipment cap also covers Repair All. Unset keeps purchases at review. 10,000 copper equals 1 gold.", 43,
        "GameFontHighlightSmall")
    spending.error = line(spending, "", 29, "GameFontHighlightSmall")

    local commands = controls.Commands
    line(commands,
        "Shift-drag to move the cue.\n"
        .. "Resize the cue  /whatnow scale 0.8–1.6\n"
        .. "Set Auto flight percent  /whatnow flightpercent 0–100\n"
        .. "Finish after two hand-ins  /whatnow finish bind next\n"
        .. "Start the planned return  /whatnow finish now\n"
        .. "Set a stock goal  /whatnow craft name or ID amount\n"
        .. "Protect carried stock  /whatnow keep item ID amount\n"
        .. "Review gear  /whatnow compare item ID or link\n"
        .. "Choose the addon language  /whatnow language auto\n"
        .. "Review raid sets  /whatnow tier\n"
        .. "Measure gathering  /whatnow farm start or stop\n"
        .. "Time a gathering target  /whatnow farm start 12 5\n"
        .. "Enter additional items, minutes and an optional item ID.", 300)
    local diagnostic = makeButton(commands.frame, "Diagnostics", 104, function() dispatch("diagnose") end)
    diagnostic:SetPoint("TOPLEFT", 0, -commands.offset)
    local report = makeButton(commands.frame, "Report", 85, function() dispatch("report") end)
    report:SetPoint("LEFT", diagnostic, "RIGHT", 6, 0)
    commands.offset = commands.offset + 28

    local activePage, width, plan, state, snapshot
    local function renderCenarion(contentWidth, wanted)
        local canChoose = state and state.prefs.content ~= "pvp"
        local available = canChoose and app.Cenarion.eligibleProfiles(snapshot) or {}
        stockHelp:SetText(app.Locale.text("Choose the finished piece to follow its pattern, reputation and materials."))
        cenarionHelp:SetPoint("TOPLEFT", 0, -stockStatusHeight)
        cenarionHelp:SetPoint("TOPRIGHT", 0, -stockStatusHeight)
        cenarionHelp:SetText(app.Locale.text(canChoose and "Available for learned Tailoring, Leatherworking or Blacksmithing."
            or "Choose PvE or Both to follow these recipes."))
        if #available == 0 then cenarionHelp:Show() else cenarionHelp:Hide() end
        for index, recipe in ipairs(available) do
            local option = cenarionChoices[index]
            if not option then
                option = {}
                option.icon = app.GoalIcon.create(stock.frame, nil, 24)
                option.button = makeButton(stock.frame, recipe.name, contentWidth - 30, function()
                    if option.recipe then dispatch("cenarion", tostring(option.recipe.output)) end
                end)
                option.button.command = "cenarion"
                cenarionChoices[index] = option
            end
            local offset = -stockStatusHeight - (index - 1) * 29
            option.recipe, option.button.value = recipe, tostring(recipe.output)
            option.icon:SetPoint("TOPLEFT", 0, offset)
            app.GoalIcon.render(option.icon, { item = recipe.output, itemName = recipe.name,
                description = app.Cenarion.requirements(recipe) })
            option.button:SetPoint("TOPLEFT", 30, offset)
            option.button:SetWidth(contentWidth - 30)
            option.button:SetText(app.Locale.text(recipe.name))
            setEnabled(option.button, app.Cenarion.profile(wanted) ~= recipe or (state.progress[wanted.key] or {}).client == true)
            option.button:Show()
        end
        for index = #available + 1, #cenarionChoices do
            local option = cenarionChoices[index]
            option.recipe = nil
            option.button:Hide()
            app.GoalIcon.render(option.icon)
        end
        return stockStatusHeight + math.max(42, #available * 29)
    end

    local function renderStock(contentWidth)
        local wanted = state and state.craft
        local active = app.Professions.stockRecipe(wanted, snapshot.nativeRecipe)
        if wanted then
            local carried = snapshot.carried and snapshot.carried[wanted.output]
            local progress = E.integer(carried) and (carried .. "/" .. wanted.target) or (wanted.target .. " target")
            local recipe = active or app.Cenarion.profile(wanted)
            if wanted.cenarion and (state.progress[wanted.key] or {}).client then progress = "Acquired" end
            local name = (recipe and recipe.name) or (snapshot.itemNames or {})[wanted.output] or "Saved stock goal"
            stockTarget:SetText(app.Locale.text(name .. "  " .. progress))
            clearStock:Enable()
            clearStock:Show()
        else
            stockTarget:SetText(app.Locale.text("No stock goal"))
            clearStock:Hide()
        end

        cenarionToggle:SetText(app.Locale.text(showCenarion and "Learned recipes" or "Cenarion gear"))
        if showCenarion then
            for _, option in ipairs(stockChoices) do option.recipe = nil option.button:Hide() end
            quantityLabel:Hide()
            stockAmount:ClearFocus()
            stockAmount:Hide()
            stock.error:Hide()
            return renderCenarion(contentWidth, wanted)
        end
        cenarionHelp:Hide()
        for _, option in ipairs(cenarionChoices) do
            option.recipe = nil
            option.button:Hide()
            app.GoalIcon.render(option.icon)
        end
        local available = {}
        local live = state and snapshot.recipes
        if live then
            if snapshot.selectedRecipe then available[#available + 1] = snapshot.selectedRecipe end
            for _, recipe in ipairs(app.Pack.recipes) do
                if live[recipe.id] then available[#available + 1] = recipe end
            end
        end
        for index, recipe in ipairs(available) do
            local option = stockChoices[index]
            if not option then
                option = {}
                option.button = makeButton(stock.frame, recipe.name, contentWidth, function()
                    local chosen = option.recipe
                    if not chosen then return end
                    local amount = inputValue(stockLimits, stockAmount:GetText())
                    if not amount then
                        stock.error:SetText(app.Locale.text("Enter a whole number from 1 to 10."))
                        return
                    end
                    stock.error:SetText("")
                    stockAmount:ClearFocus()
                    dispatch("craft", chosen.id .. " " .. amount, "stock")
                end)
                stockChoices[index] = option
            end
            option.recipe = recipe
            option.button:SetText(app.Locale.text(recipe.name))
            option.button:SetWidth(contentWidth)
            option.button:SetPoint("TOPLEFT", 0, -stock.offset - (index - 1) * 29)
            option.button:Enable()
            option.button:Show()
        end
        local count = #available
        for index = count + 1, #stockChoices do
            local option = stockChoices[index]
            option.recipe = nil
            option.button:Hide()
        end
        if count > 0 then
            stockHelp:SetText(app.Locale.text(live[app.Pack.saltShaker.recipe]
                and "Choose a learned recipe or a carried tool to plan more items."
                or "Choose a learned recipe to plan more items."))
            quantityLabel:Show()
            stockAmount:Show()
            stock.error:Show()
            return stock.offset + count * 29
        end
        stockHelp:SetText(app.Locale.text(live and "Select a learned item recipe in your profession window."
            or "Open your own profession window and select a recipe."))
        quantityLabel:Hide()
        stockAmount:ClearFocus()
        stockAmount:Hide()
        stock.error:Hide()
        return stockStatusHeight
    end

    render = function()
        local page = controls[selected]
        if page ~= activePage then
            if activePage then
                for _, field in ipairs(activePage.fields) do field.edit:ClearFocus() end
                if activePage == stock then stockAmount:ClearFocus() end
                activePage.frame:Hide()
            end
            activePage = page
            page.frame:Show()
            scroll:SetVerticalScroll(0)
        end
        local columns = width < 346 and 3 or #pages
        local tabWidth = (width - 6 * (columns - 1)) / columns
        local tabRows = math.ceil(#pages / columns)
        scroll:SetPoint("TOPLEFT", 0, -34 - (tabRows - 1) * 30)
        for index, name in ipairs(pages) do
            local tab = tabButtons[name]
            tab:SetSize(tabWidth, 24)
            local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
            tab:SetPoint("TOPLEFT", column * (tabWidth + 6), -row * 30)
            setEnabled(tab, name ~= selected)
        end
        local contentWidth = width - 24
        local contentHeight = page.offset
        if page == goals then
            local focus = state and state.prefs.goal or "auto"
            goalDescription:SetText(app.Locale.text(goalHelp[focus]))
            local content = state and state.prefs.content or "both"
            contentDescription:SetText(app.Locale.text(contentHelp[content] or contentHelp.both))
        elseif page == travel then
            local talents = app.Evidence.value(snapshot, "talentPoints")
            if talents then
                local groups = {}
                for _, branch in ipairs(talents.groups) do groups[#groups + 1] = branch.name .. " " .. branch.points end
                talentContext:SetText(app.Locale.text("Active talents  " .. table.concat(groups, "  ·  ")))
            else
                talentContext:SetText(app.Locale.text("Active talent points unavailable."))
            end
            sessionDescription:SetText(app.Locale.text(plan.sessionNote or "Open-ended planning."))
        elseif page == stock then
            contentHeight = renderStock(contentWidth)
        end
        canvas:SetSize(contentWidth, contentHeight)
        for _, group in ipairs(page.groups) do
            local active, current = selectedGroup(group, state)
            local label = app.Locale.text(group.title)
            if current then label = label .. "  " .. app.Locale.text(current) end
            group.label:SetText(label)
            local buttonWidth = (contentWidth - 6 * (group.columns - 1)) / group.columns
            for index, option in ipairs(group.buttons) do
                local column, row = (index - 1) % group.columns, math.floor((index - 1) / group.columns)
                option.button:SetSize(buttonWidth, 24)
                option.button:SetPoint("TOPLEFT", column * (buttonWidth + 6), -group.offset - row * 29)
                local allowed = state and option.value ~= active
                    and (not group.available or group.available(state, plan, snapshot, option.value))
                setEnabled(option.button, allowed)
            end
        end
        for _, field in ipairs(page.fields) do
            local value = state and state.prefs[field.key]
            local amount = value and value / field.divisor
            local formatted = E.integer(amount) and string.format("%.0f", amount) or (amount and tostring(amount))
            field.saved = formatted or field.reset or "0"
            field.enabled = state ~= nil
            if not field.dirty and field.edit:GetText() ~= field.saved then field.edit:SetText(field.saved) end
            setEnabled(field.edit, field.enabled)
            setEnabled(field.apply, field.enabled)
        end
    end
    for _, name in ipairs(pages) do
        tabButtons[name] = makeButton(container, name, 76, function()
            selected = name
            render()
        end)
    end

    return {
        render = function(availableWidth, latestPlan, character, observed)
            width, plan, state, snapshot = availableWidth, latestPlan, character, observed
            container:Show()
            render()
        end,
        hide = function()
            if not container:IsShown() then return end
            container:Hide()
            stockAmount:ClearFocus()
            for _, page in pairs(controls) do
                if page.error then page.error:SetText("") end
                for _, field in ipairs(page.fields) do
                    field.dirty = false
                    field.edit:ClearFocus()
                end
            end
        end,
    }
end
