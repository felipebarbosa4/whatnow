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
        tip:SetText(app.Locale.text(self.color .. " skill-up"))
        tip:AddLine(app.Locale.text("Current profession difficulty"), unpack(Theme.cream))
        tip:Show()
    end)
    badge:SetScript("OnLeave", Icon.dismiss)
    badge:SetScript("OnHide", Icon.dismiss)
    local totals = text(frame, "WhatNowRecipeTotals", 12, Theme.muted)
    local alternativeName = text(frame, "WhatNowNextRecipeName", 12, Theme.cream)
    alternativeName:SetPoint("TOPLEFT", 10, -56)
    alternativeName:SetPoint("TOPRIGHT", -105, -56)
    local alternativeCash = text(frame, "WhatNowNextRecipeCash", 11, Theme.muted)
    alternativeCash:SetPoint("TOPLEFT", 10, -71)
    alternativeCash:SetPoint("TOPRIGHT", -105, -71)
    local alternative = button(frame, "Next option", 88, function() dispatch("nextskilloption") end)
    alternative:SetPoint("TOPRIGHT", -9, -56)
    alternative:SetScript("OnEnter", function(self)
        local tip = GameTooltip
        local option = self.option
        if not (tip and option) then return end
        tip:SetOwner(self, "ANCHOR_RIGHT")
        tip:ClearLines()
        tip:SetText(app.Locale.text(option.name))
        tip:AddLine(app.Locale.text("Estimated purchase for one craft  " .. option.cost), unpack(Theme.cream))
        tip:Show()
    end)
    alternative:SetScript("OnLeave", Icon.dismiss)
    alternative:SetScript("OnHide", Icon.dismiss)
    alternative:Hide()
    local nextBatch = button(frame, "Plan next batch", 119, function() dispatch("nextskillbatch") end)
    nextBatch:Hide()
    local target = CreateFrame("Frame", "WhatNowEnchantTarget", frame)
    target:SetHeight(38)
    Theme.fill(target, Theme.base)
    target.icon = Icon.create(target, "WhatNowEnchantTargetIcon", 28)
    target.icon:SetPoint("LEFT", 5, 0)
    target.itemName = text(target, "WhatNowEnchantTargetName", 12, Theme.cream)
    target.itemName:SetPoint("TOPLEFT", 40, -5)
    target.itemName:SetPoint("TOPRIGHT", -6, -5)
    target.location = text(target, nil, 11, Theme.muted)
    target.location:SetPoint("BOTTOMLEFT", 40, 5)
    target.replace = button(target, "Confirm replacement", 142, function() dispatch("approveenchant") end)
    target.replace:SetPoint("BOTTOMRIGHT", -5, 1)
    target:Hide()
    frame:Hide()
    return { frame = frame, icon = icon, title = title, caption = caption, badge = badge, totals = totals,
        nextBatch = nextBatch, target = target,
        alternative = alternative, alternativeName = alternativeName, alternativeCash = alternativeCash,
        rows = {}, button = button, dispatch = dispatch }
end

local function reagentRow(card, index)
    local row = CreateFrame("Frame", nil, card.frame)
    row:SetHeight(43)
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
    local alternate = card.button(row, "Auction", 71, function()
        card.dispatch("ingredient", row.item, "alternate")
    end)
    alternate:SetPoint("RIGHT", route, "LEFT", -5, 0)
    card.rows[index] = { frame = row, icon = icon, title = title, quantity = quantity, shortage = shortage,
        route = route, alternate = alternate }
    return card.rows[index]
end

function RecipeCard.render(card, recipe)
    if not recipe then
        Icon.render(card.icon)
        Icon.render(card.target.icon)
        card.target:Hide()
        card.badge:Hide()
        card.alternative:Hide()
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
    Icon.render(card.icon, { item = recipe.item, itemName = recipe.name, spell = recipe.spell, texture = recipe.texture,
        title = recipe.name })
    card.title:SetText(app.Locale.text(recipe.name))
    local batchText = recipe.spaceBlocked and "Check bag space" or recipe.batch == 0 and "Batch complete"
        or (recipe.batch .. (recipe.batch == 1 and " craft" or " crafts") .. (recipe.skillBatch and " left" or ""))
    card.caption:SetText(app.Locale.text((recipe.rank and (recipe.rank .. "  ·  ") or "") .. batchText .. "  ·  Bags / 1 craft"))
    local color = skillColors[recipe.color]
    card.badge.color = recipe.color
    if color then
        card.badge.art:SetColorTexture(unpack(color))
        card.badge:Show()
    else
        card.badge:Hide()
    end
    local alternativeHeight = recipe.alternative and 37 or 0
    local target = recipe.enchantTarget
    local targetHeight = target and 43 or 0
    if target then
        card.target:SetPoint("TOPLEFT", 8, -55 - alternativeHeight)
        card.target:SetPoint("TOPRIGHT", -8, -55 - alternativeHeight)
        Icon.render(card.target.icon, { item = target.item, itemLink = target.itemLink, itemName = target.name })
        card.target.itemName:SetText(app.Locale.text(target.name))
        card.target.location:SetText(app.Locale.text(target.equipped and "Equipped" or "In your bags"))
        if recipe.enchantReplace then card.target.replace:Show() else card.target.replace:Hide() end
        card.target:Show()
    else
        Icon.render(card.target.icon)
        card.target:Hide()
    end
    local reagentHeight = 0
    for index, reagent in ipairs(recipe.reagents) do
        local row = card.rows[index] or reagentRow(card, index)
        local expanded = reagent.alternateStop ~= nil
        local rowHeight = expanded and 65 or 43
        local y = -55 - alternativeHeight - targetHeight - reagentHeight
        reagentHeight = reagentHeight + rowHeight + 4
        row.frame:SetHeight(rowHeight)
        row.frame:SetPoint("TOPLEFT", 8, y)
        row.frame:SetPoint("TOPRIGHT", -8, y)
        row.frame.item = reagent.item
        row.shortage:SetPoint("BOTTOMLEFT", 43, expanded and 27 or 4)
        row.shortage:SetPoint("BOTTOMRIGHT", expanded and -7 or -55, expanded and 27 or 4)
        Icon.render(row.icon, { item = reagent.item, itemName = reagent.name,
            description = reagent.each .. " per craft" .. (recipe.batch > 1 and (" · " .. reagent.required .. " for this batch") or "")
                .. (reagent.bundle and reagent.bundle > 1 and (" · Vendor bundle " .. reagent.bundle) or "")
                .. (reagent.stop and (" · " .. reagent.stop.name) or "") })
        row.title:SetText(app.Locale.text(reagent.name))
        row.quantity:SetText(app.Locale.text((reagent.available or "?") .. " / " .. reagent.each))
        local missing = reagent.missing
        local shortage = recipe.batch > 1 and ("Batch " .. reagent.required) or ""
        if missing and missing > 0 then
            local acquisition
            if reagent.bank then
                local quantity = reagent.bank.quantity
                acquisition = quantity and ("Take +" .. quantity .. "  ·  Bank") or "Bank  ·  Check space"
            else
                local source = reagent.live or (reagent.stop and reagent.stop.vendor and reagent.stop.name) or reagent.channel
                local action = reagent.channel and "Buy +" or "Need +"
                if reagent.live then action = reagent.shopReady and "Buy +" or (reagent.buyQuantity and "Shop +" or "Need +") end
                acquisition = action .. (reagent.buyQuantity or missing) .. (source and ("  ·  " .. source) or "")
            end
            shortage = (shortage ~= "" and (shortage .. "  ·  ") or "") .. acquisition
        end
        row.shortage:SetText(app.Locale.text(shortage))
        if reagent.stop then
            row.route:SetText(app.Locale.text(recipe.shoppingItem == reagent.item and "Clear" or "Map"))
            row.route:Show()
        else
            row.route:Hide()
        end
        if expanded then
            row.alternate:SetText(app.Locale.text(reagent.alternateStop.vendor and "Vendor" or "Auction"))
            row.alternate:Show()
        else
            row.alternate:Hide()
        end
        row.frame:Show()
    end
    local height = 58 + alternativeHeight + targetHeight + reagentHeight
    local amounts = {}
    if recipe.outlay then amounts[#amounts + 1] = "Est. outlay " .. recipe.outlay end
    if recipe.cost then amounts[#amounts + 1] = "Est. materials " .. recipe.cost end
    if recipe.spread then amounts[#amounts + 1] = "Est. spread " .. recipe.spread .. " before fees" end
    card.totals:SetPoint("TOPLEFT", 10, -height)
    card.alternative.option = recipe.alternative
    if recipe.alternative then
        card.alternativeName:SetText(app.Locale.text(recipe.alternative.name))
        card.alternativeCash:SetText(app.Locale.text("Est. " .. recipe.alternative.cost .. " for one craft"))
        card.alternativeName:Show()
        card.alternativeCash:Show()
        card.alternative:Show()
    else
        card.alternativeName:Hide()
        card.alternativeCash:Hide()
        card.alternative:Hide()
    end
    if #amounts > 0 then
        card.totals:SetMaxLines(3)
        card.totals:SetPoint("TOPRIGHT", -10, -height)
        card.totals:SetText(app.Locale.text(table.concat(amounts, "\n")))
        height = height + math.max(12, card.totals:GetStringHeight()) + 8
    else
        card.totals:SetText("")
    end
    if recipe.batch == 0 and not recipe.spaceBlocked then
        card.nextBatch:SetPoint("TOPLEFT", 10, -height)
        card.nextBatch:Show()
        height = height + 34
    else
        card.nextBatch:Hide()
    end
    card.frame:SetHeight(height)
    card.frame:Show()
    return height
end

local function recoveryText(offer)
    local count = offer.recoveryCrafts
    if count then
        local window = offer.recoveryBeyondBatch and " · Beyond batch" or ""
        return "Break-even " .. count .. (count == 1 and " craft sold" or " crafts sold") .. window
    elseif offer.noRecovery then
        return "No break-even at estimated prices"
    end
end

function RecipeCard.createLearning(parent, button, dispatch)
    local frame = CreateFrame("Frame", "WhatNowRecipeLearning", parent)
    local heading = text(frame, nil, 14, Theme.gold)
    heading:SetPoint("TOPLEFT", 6, -5)
    heading:SetText(app.Locale.text("Recipes to learn"))
    local labels = { auction = "Auction House", vendor = "Find vendor", bags = "Learn pattern" }
    local rows = {}
    for index = 1, 3 do
        local row = CreateFrame("Frame", nil, frame)
        Theme.fill(row, Theme.inset)
        local icon = Icon.create(row, "WhatNowLearningPattern" .. index, 33)
        icon:SetPoint("TOPLEFT", 8, -7)
        local title = text(row, "WhatNowLearningName" .. index, 14, Theme.cream)
        title:SetPoint("TOPLEFT", 50, -7)
        title:SetPoint("TOPRIGHT", -8, -7)
        local summary = text(row, "WhatNowLearningValue" .. index, 12, Theme.cream)
        summary:SetPoint("TOPLEFT", 50, -26)
        summary:SetPoint("TOPRIGHT", -8, -26)
        summary:SetMaxLines(4)
        local spread = text(row, "WhatNowLearningSpread" .. index, 12, Theme.gold)
        local recovery = text(row, "WhatNowLearningRecovery" .. index, 12, Theme.muted)
        local cash = text(row, "WhatNowLearningCashDiff" .. index, 12, Theme.muted)
        local source = text(row, "WhatNowLearningSource" .. index, 12, Theme.muted)
        source:SetPoint("BOTTOMLEFT", 8, 10)
        source:SetPoint("BOTTOMRIGHT", -121, 10)
        local option = button(row, "Map", 112, function()
            if row.offer and row.offer.pending then
                dispatch("clearpatterndelivery", row.offer.pattern)
            elseif row.offer and (not row.offer.review or row.offer.selected) then
                dispatch("recipelearning", row.offer.channel, row.offer.pattern)
            end
        end)
        option:SetPoint("BOTTOMRIGHT", -5, 4)
        local nextOption = button(row, "Next option", 88, function()
            if row.offer then dispatch("nextlearningoption", row.offer.channel, row.offer.pattern) end
        end)
        nextOption:SetPoint("RIGHT", option, "LEFT", -4, 0)
        nextOption:SetScript("OnEnter", function(self)
            local tip = GameTooltip
            local nextOffer = row.offer and row.offer.nextPattern
            if not (tip and nextOffer) then return end
            tip:SetOwner(self, "ANCHOR_RIGHT")
            tip:ClearLines()
            tip:SetText(app.Locale.text(nextOffer.name))
            tip:AddLine(app.Locale.text("Pattern " .. nextOffer.price), unpack(Theme.cream))
            tip:AddLine(app.Locale.text("Est. first craft outlay " .. (nextOffer.firstCash or "unknown")), unpack(Theme.cream))
            if nextOffer.batch > 1 then tip:AddLine(app.Locale.text("Est. batch outlay " .. nextOffer.upfront), unpack(Theme.cream)) end
            local breakEven = recoveryText(nextOffer)
            if breakEven then
                tip:AddLine(app.Locale.text(breakEven), unpack(Theme.cream))
                tip:AddLine(app.Locale.text("At estimated sale prices, before fees"), unpack(Theme.muted))
            end
            if nextOffer.cashComparison then tip:AddLine(app.Locale.text(nextOffer.cashComparison), unpack(Theme.cream)) end
            tip:Show()
        end)
        nextOption:SetScript("OnLeave", Icon.dismiss)
        nextOption:SetScript("OnHide", Icon.dismiss)
        local nextName = text(row, "WhatNowNextPatternName" .. index, 12, Theme.cream)
        nextName:SetPoint("BOTTOMLEFT", 8, 31)
        nextName:SetPoint("BOTTOMRIGHT", -8, 31)
        rows[index] = { frame = row, icon = icon, title = title, summary = summary, spread = spread,
            recovery = recovery, cash = cash, source = source,
            option = option, nextOption = nextOption, nextName = nextName }
    end
    frame:Hide()
    return { frame = frame, rows = rows, labels = labels }
end

function RecipeCard.renderLearning(card, offers, offset)
    local count = offers and #offers or 0
    local height = 25
    for index, row in ipairs(card.rows) do
        local offer = offers and offers[index]
        row.frame.offer = offer
        if offer then
            row.frame:SetPoint("TOPLEFT", 0, -height)
            row.frame:SetPoint("TOPRIGHT", 0, -height)
            local batchHeight = offer.batch and offer.batch > 1 and 14 or 0
            local recovery = recoveryText(offer)
            local recoveryHeight = recovery and 15 or 0
            local rowHeight = (offer.pending and 90 or (offer.review and 130 or 112))
                + (offer.nextPattern and 16 or 0) + batchHeight + recoveryHeight + (offer.cashComparison and 15 or 0)
            row.frame:SetHeight(rowHeight)
            height = height + rowHeight + 6
            Icon.render(row.icon, { item = offer.pattern, itemName = offer.patternName, itemLink = offer.live and offer.live.link,
                description = offer.color and (offer.color .. " skill-up for " .. offer.name .. ".") or nil })
            row.title:SetTextColor(unpack(skillColors[offer.color] or { 1, 0.88, 0.67 }))
            row.title:SetText(app.Locale.text(offer.name))
            if offer.pending then
                row.summary:SetText(app.Locale.text("Purchase confirmed"))
            else
                local text = app.Locale.text
                local count = text(offer.batch .. (offer.batch == 1 and " craft" or " crafts"))
                local lines = { count .. "   " .. text("Pattern " .. offer.price) }
                if offer.batch > 1 then
                    lines[#lines + 1] = text("First craft est.") .. " " .. text(offer.firstCash or "unknown")
                        .. " " .. text("incl. pattern")
                end
                lines[#lines + 1] = text("Est. outlay " .. (offer.upfront or "unknown"))
                lines[#lines + 1] = text("Materials") .. " " .. text(offer.materials or "unknown")
                    .. "   " .. text("Sale est.") .. " " .. text(offer.sale or "unknown")
                row.summary:SetText(table.concat(lines, "\n"))
            end
            row.spread:SetPoint("TOPLEFT", 50, -66 - batchHeight)
            row.spread:SetPoint("TOPRIGHT", -8, -66 - batchHeight)
            row.spread:SetText(app.Locale.text(offer.net and ("Est. " .. offer.net .. " after pattern, before fees") or ""))
            row.recovery:SetPoint("TOPLEFT", 50, -81 - batchHeight)
            row.recovery:SetPoint("TOPRIGHT", -8, -81 - batchHeight)
            row.recovery:SetText(app.Locale.text(recovery or ""))
            row.cash:SetPoint("TOPLEFT", 50, -81 - batchHeight - recoveryHeight)
            row.cash:SetPoint("TOPRIGHT", -8, -81 - batchHeight - recoveryHeight)
            row.cash:SetText(app.Locale.text(offer.cashComparison or ""))
            if offer.review then
                row.source:SetText(app.Locale.text(offer.review))
                if offer.pending then
                    row.option:SetText(app.Locale.text("Clear delivery"))
                    row.option:Enable()
                elseif offer.selected then
                    row.option:SetText(app.Locale.text("Clear route"))
                    row.option:Enable()
                else
                    row.option:SetText(app.Locale.text("Compare only"))
                    row.option:Disable()
                end
            else
                row.source:SetText(app.Locale.text(offer.source or "In your bags"))
                row.option:SetText(app.Locale.text(offer.selected and "Clear route" or (offer.live and "Review offer" or card.labels[offer.channel])))
                row.option:Enable()
            end
            local sourceY = offer.review and (offer.nextPattern and 49 or 29) or 10
            local sourceRight = offer.review and -8 or (offer.nextPattern and -211 or -121)
            row.source:SetPoint("BOTTOMLEFT", 8, sourceY)
            row.source:SetPoint("BOTTOMRIGHT", sourceRight, sourceY)
            if offer.nextPattern then
                local nextOffer = offer.nextPattern
                local estimate = nextOffer.firstCash and ("Est. " .. nextOffer.firstCash) or "Outlay unknown"
                row.nextName:SetText(app.Locale.text(nextOffer.name .. "  ·  " .. estimate))
                row.nextName:Show()
                row.nextOption:Show()
            else
                row.nextName:Hide()
                row.nextOption:Hide()
            end
            row.frame:Show()
        else
            Icon.render(row.icon)
            row.frame:Hide()
        end
    end
    if count == 0 then card.frame:Hide() return 0 end
    card.frame:SetPoint("TOPLEFT", 0, -offset)
    card.frame:SetPoint("TOPRIGHT", 0, -offset)
    card.frame:SetHeight(height)
    card.frame:Show()
    return height
end
