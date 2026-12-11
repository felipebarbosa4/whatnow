local _, app = ...
local RecipeCard = {}
app.RecipeCard = RecipeCard
local Theme, Icon = app.Theme, app.GoalIcon

local skillColors = {
    Orange = { 1, 0.57, 0.23, 1 },
    Yellow = { 1, 0.83, 0.31, 1 },
    Green = { 0.58, 0.82, 0.39, 1 },
}

local function text(parent, name, size, color)
    local label = Theme.readable(parent:CreateFontString(name, "OVERLAY", "GameFontHighlight"), size)
    label:SetTextColor(unpack(color))
    label:SetJustifyH("LEFT")
    label:SetMaxLines(1)
    return label
end

function RecipeCard.create(parent, button, dispatch)
    local frame = CreateFrame("Frame", "WhatNowRecipeCard", parent)
    frame:SetPoint("TOPLEFT")
    frame:SetPoint("TOPRIGHT")
    Theme.fill(frame, Theme.inset)
    local icon = Icon.create(frame, "WhatNowRecipeOutput", 40)
    icon:SetPoint("TOPLEFT", 10, -10)
    local title = text(frame, "WhatNowRecipeName", 16, Theme.cream)
    title:SetPoint("TOPLEFT", 58, -11)
    title:SetPoint("TOPRIGHT", -40, -11)
    local caption = text(frame, "WhatNowRecipeBatch", 12, Theme.muted)
    caption:SetPoint("TOPLEFT", 58, -33)
    caption:SetPoint("TOPRIGHT", -13, -33)
    local badge = CreateFrame("Button", "WhatNowRecipeSkill", frame)
    badge:SetSize(18, 18)
    badge:SetPoint("TOPRIGHT", -13, -10)
    badge.art = Theme.fill(badge, Theme.gold)
    badge:SetScript("OnEnter", function(self)
        local tip = GameTooltip
        if not tip or not self.color then return end
        tip:SetOwner(self, "ANCHOR_RIGHT")
        tip:ClearLines()
        tip:SetText(self.color .. " skill-up")
        tip:AddLine("Current profession difficulty", unpack(Theme.cream))
        tip:Show()
    end)
    badge:SetScript("OnLeave", Icon.dismiss)
    badge:SetScript("OnHide", Icon.dismiss)
    local totals = text(frame, "WhatNowRecipeTotals", 12, Theme.muted)
    frame:Hide()
    return { frame = frame, icon = icon, title = title, caption = caption, badge = badge, totals = totals,
        rows = {}, button = button, dispatch = dispatch }
end

local function reagentRow(card, index)
    local row = CreateFrame("Frame", nil, card.frame)
    row:SetHeight(43)
    row:SetPoint("TOPLEFT", 8, -55 - (index - 1) * 47)
    row:SetPoint("TOPRIGHT", -8, -55 - (index - 1) * 47)
    Theme.fill(row, Theme.base)
    local icon = Icon.create(row, "WhatNowReagentIcon" .. index, 32)
    icon:SetPoint("LEFT", 4, 0)
    local title = text(row, "WhatNowReagentName" .. index, 13, Theme.cream)
    title:SetPoint("TOPLEFT", 43, -5)
    title:SetPoint("TOPRIGHT", -92, -5)
    local quantity = text(row, "WhatNowReagentQuantity" .. index, 14, Theme.cream)
    quantity:SetPoint("TOPRIGHT", -10, -4)
    local shortage = text(row, "WhatNowReagentShortage" .. index, 12, Theme.gold)
    shortage:SetPoint("BOTTOMLEFT", 43, 4)
    shortage:SetPoint("BOTTOMRIGHT", -55, 4)
    local route = card.button(row, "Map", 45, function()
        card.dispatch("ingredient", row.item)
    end)
    route:SetPoint("BOTTOMRIGHT", -5, 1)
    card.rows[index] = { frame = row, icon = icon, title = title, quantity = quantity, shortage = shortage, route = route }
    return card.rows[index]
end

function RecipeCard.render(card, recipe)
    if not recipe then
        Icon.render(card.icon)
        card.badge:Hide()
        for _, row in ipairs(card.rows) do Icon.render(row.icon) row.frame:Hide() end
        card.frame:Hide()
        return 0
    end
    local count = #recipe.reagents
    for index = count + 1, #card.rows do
        local row = card.rows[index]
        Icon.render(row.icon)
        row.frame:Hide()
    end
    Icon.render(card.icon, { item = recipe.item, itemName = recipe.name })
    card.title:SetText(recipe.name)
    card.caption:SetText((recipe.rank and (recipe.rank .. "  ·  ") or "")
        .. recipe.batch .. (recipe.batch == 1 and " craft  ·  Bags / needed" or " crafts  ·  Bags / needed"))
    local color = skillColors[recipe.color]
    card.badge.color = recipe.color
    if color then
        card.badge.art:SetColorTexture(unpack(color))
        card.badge:Show()
    else
        card.badge:Hide()
    end
    for index, reagent in ipairs(recipe.reagents) do
        local row = card.rows[index] or reagentRow(card, index)
        row.frame.item = reagent.item
        Icon.render(row.icon, { item = reagent.item, itemName = reagent.name,
            description = reagent.each .. " per craft." .. (reagent.stop and (" " .. reagent.stop.name) or "") })
        row.title:SetText(reagent.name)
        row.quantity:SetText((reagent.available or "?") .. " / " .. reagent.required)
        local missing = reagent.missing
        local shortage = ""
        if missing and missing > 0 then
            local source = reagent.stop and reagent.stop.vendor and reagent.stop.name or reagent.channel
            shortage = (reagent.channel and "Buy +" or "Need +") .. missing
                .. (source and ("  ·  " .. source) or "")
        end
        row.shortage:SetText(shortage)
        if reagent.stop then
            row.route:SetText(recipe.shoppingItem == reagent.item and "Clear" or "Map")
            row.route:Show()
        else
            row.route:Hide()
        end
        row.frame:Show()
    end
    local height = 58 + count * 47
    local amounts = {}
    if recipe.outlay then amounts[#amounts + 1] = "Est. outlay " .. recipe.outlay end
    if recipe.cost then amounts[#amounts + 1] = "Materials " .. recipe.cost end
    if recipe.spread then amounts[#amounts + 1] = "Spread " .. recipe.spread .. " before fees" end
    card.totals:SetPoint("TOPLEFT", 10, -height)
    if #amounts > 0 then
        card.totals:SetMaxLines(3)
        card.totals:SetPoint("TOPRIGHT", -10, -height)
        card.totals:SetText(table.concat(amounts, "\n"))
        height = height + math.max(12, card.totals:GetStringHeight()) + 8
    else
        card.totals:SetText("")
    end
    card.frame:SetHeight(height)
    card.frame:Show()
    return height
end
