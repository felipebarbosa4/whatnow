local _, app = ...
local PvPObjective = {}
app.PvPObjective = PvPObjective
local Icon, Theme = app.GoalIcon, app.Theme
local maxSegments, gap = 6, 4

local function progressText(objective)
    if objective.count ~= nil then return objective.count .. "/" .. objective.total end
end

function PvPObjective.target(objective, turnIn)
    local text = objective.text or "Objective unavailable"
    local progress = progressText(objective)
    if progress then text = text .. "\n" .. progress end
    return {
        title = objective.title, texture = objective.icon, description = text, nativeDescription = objective.nativeText,
        quest = true, turnIn = turnIn,
    }
end

function PvPObjective.create(parent)
    local card = CreateFrame("Frame", "WhatNowPvPObjective", parent)
    card:SetPoint("TOPLEFT")
    card:SetPoint("TOPRIGHT")
    Theme.fill(card, Theme.inset)

    local banner = CreateFrame("Frame", nil, card)
    banner:SetPoint("TOPLEFT")
    banner:SetPoint("TOPRIGHT")
    banner:SetHeight(56)
    card.art = banner:CreateTexture(nil, "BACKGROUND")
    card.art:SetAllPoints()
    card.art:SetTexCoord(0.04, 0.96, 0.25, 0.65)
    local shade = banner:CreateTexture(nil, "ARTWORK")
    shade:SetAllPoints()
    shade:SetColorTexture(Theme.base[1], Theme.base[2], Theme.base[3], 0.72)
    local trim = banner:CreateTexture(nil, "OVERLAY")
    trim:SetPoint("BOTTOMLEFT")
    trim:SetPoint("BOTTOMRIGHT")
    trim:SetHeight(1)
    trim:SetColorTexture(unpack(Theme.border))

    card.badge = Icon.create(banner, "WhatNowPvPObjectiveIcon", 38)
    card.badge:SetPoint("LEFT", 12, 0)
    card.title = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    card.title:SetPoint("LEFT", 60, 0)
    card.title:SetPoint("RIGHT", -12, 0)
    card.title:SetJustifyH("LEFT")
    card.title:SetMaxLines(2)

    card.objective = Theme.readable(card:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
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
    card.fill:SetColorTexture(unpack(Theme.gold))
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
    card.title:SetText(app.Locale.text(target.title))
    local text = objective.text or target.description
    card.objective:SetText(objective.nativeText and text or app.Locale.text(text))

    local progress = progressText(objective)
    card.progress:SetText(app.Locale.text(progress or (objective.text and "Progress unavailable") or ""))
    local total, count = objective.total, objective.count
    local segmented = progress and total <= maxSegments
    local segments = progress and (segmented and total or 1) or 0
    local barWidth = math.max(1, width - 88)
    for index, segment in ipairs(card.segments) do
        if index <= segments then
            local segmentWidth = math.max(1, (barWidth - gap * (segments - 1)) / segments)
            segment:SetPoint("BOTTOMLEFT", 12 + (index - 1) * (segmentWidth + gap), 13)
            segment:SetWidth(segmentWidth)
            segment:SetColorTexture(unpack(segmented and index <= count and Theme.gold or Theme.selected))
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

local rewardTypes = {
    { key = "honor", name = "Honor", frame = "WhatNowFieldHonorRewardHonor" },
    { key = "rankPoints", name = "Rank Points", frame = "WhatNowFieldHonorRewardRank" },
}

local function hideReward(tile)
    Icon.render(tile.badge)
    tile.amount:SetText("")
    tile:Hide()
end

function PvPObjective.createJourney(parent)
    local card = CreateFrame("Frame", "WhatNowFieldHonorSummary", parent)
    Theme.fill(card, Theme.inset)
    card.badge = Icon.create(card, "WhatNowFieldHonorActionIcon", 30)
    card.badge:SetPoint("TOPLEFT", 10, -10)
    card.action = Theme.readable(card:CreateFontString("WhatNowFieldHonorAction", "OVERLAY", "GameFontNormal"), 15)
    card.action:SetPoint("TOPLEFT", 50, -9)
    card.action:SetPoint("TOPRIGHT", -10, -9)
    card.action:SetJustifyH("LEFT")
    card.destination = card:CreateFontString("WhatNowFieldHonorDestination", "OVERLAY", "GameFontHighlightSmall")
    card.destination:SetPoint("TOPLEFT", 50, -28)
    card.destination:SetPoint("TOPRIGHT", -10, -28)
    card.destination:SetJustifyH("LEFT")
    card.destination:SetWordWrap(true)
    card.fee = card:CreateFontString("WhatNowFieldHonorFee", "OVERLAY", "GameFontHighlightSmall")
    card.fee:SetPoint("TOPLEFT", card.destination, "BOTTOMLEFT", 0, -3)
    card.purchase = Theme.readable(card:CreateFontString("WhatNowPvPPurchaseSummary", "OVERLAY", "GameFontHighlight"), 13)
    card.purchase:SetJustifyH("LEFT")
    card.purchase:SetWordWrap(true)
    card.rewards = {}
    for index, kind in ipairs(rewardTypes) do
        local tile = CreateFrame("Frame", kind.frame, card)
        Theme.fill(tile, Theme.selected)
        tile:SetHeight(34)
        tile.badge = Icon.create(tile, kind.frame .. "Icon", 22)
        tile.badge:SetPoint("LEFT", 7, 0)
        tile.amount = Theme.readable(tile:CreateFontString(kind.frame .. "Amount", "OVERLAY", "GameFontHighlight"), 14)
        tile.caption = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tile.amount:SetPoint("TOPRIGHT", -6, -3)
        tile.caption:SetPoint("BOTTOMRIGHT", -6, 4)
        tile.amount:SetJustifyH("LEFT")
        tile.caption:SetJustifyH("LEFT")
        tile.caption:SetText(app.Locale.text(kind.name))
        card.rewards[index] = tile
    end
    card:Hide()
    return card
end

local function coinText(copper)
    local cash = math.floor(copper / 10000) .. "g " .. math.floor(copper % 10000 / 100) .. "s"
    if copper % 100 > 0 then cash = cash .. " " .. copper % 100 .. "c" end
    return cash
end

function PvPObjective.renderJourney(card, step, width, offset)
    if not step then
        Icon.render(card.badge)
        for _, tile in ipairs(card.rewards) do hideReward(tile) end
        card:Hide()
        return 0
    end
    card:SetPoint("TOPLEFT", 0, -offset)
    card:SetPoint("TOPRIGHT", 0, -offset)
    local action = step.phase == "turnIn" and "Turn in quest" or (step.journeyReturn and "Check turn-in" or step.label)
    if step.journeyReturn and (step.flightBlocked or step.label == "Check flight" or step.label == "Fare unknown"
        or step.label == "Travel time unknown" or step.label == "Take flight") then
        action = step.label
    end
    local destination = step.handInPlace or step.destination
    local giver = app.Pack.pvpJourney.giver
    if destination == giver.name then destination = giver.name .. " · " .. giver.site end
    local purchase = step.pvpPurchase
    Icon.render(card.badge, { title = action, quest = not purchase, turnIn = step.phase == "turnIn" or step.handInPlace ~= nil,
        item = purchase and step.item, itemLink = purchase and step.itemLink, itemName = purchase and step.itemName,
        description = purchase and "Breaks movement impairments and crowd control." or destination })
    card.action:SetText(app.Locale.text(action))
    card.destination:SetText(app.Locale.text(destination or ""))
    local fee = step.journeyFee and step.journeyFee > 0 and ("Cost " .. step.journeyFee .. " copper")
    card.fee:SetText(app.Locale.text(fee or ""))
    local height = math.max(50, 37 + card.destination:GetStringHeight() + (fee and 13 or 0))
    card.purchase:SetText("")
    if purchase then
        local amounts = (purchase.quoted and "Current price" or "Base price")
            .. " · " .. purchase.honorCost .. " Honor + " .. coinText(purchase.coin)
        if purchase.honor and purchase.honor >= purchase.honorCost then
            amounts = amounts .. "\n" .. purchase.honor .. " Honor available · " .. (purchase.honor - purchase.honorCost) .. " left"
        end
        if purchase.cash then amounts = amounts .. " · " .. coinText(purchase.cash) .. " in bags" end
        card.purchase:SetPoint("TOPLEFT", 10, -height)
        card.purchase:SetPoint("TOPRIGHT", -10, -height)
        card.purchase:SetText(app.Locale.text(purchase.vendor .. " · " .. purchase.city .. "\n" .. amounts .. "\n" .. purchase.reason))
        height = height + card.purchase:GetStringHeight() + 9
    end
    local columns = width >= 236 and 2 or 1
    local tileWidth = (width - 20 - (columns - 1) * 6) / columns
    local shown = 0
    for index, kind in ipairs(rewardTypes) do
        local tile = card.rewards[index]
        local amount = step.journeyRewards and step.journeyRewards[kind.key]
        if amount then
            local icon = step.journeyRewards[kind.key .. "Icon"]
            Icon.render(tile.badge, icon and { texture = icon, title = kind.name,
                description = amount .. " " .. kind.name })
            local inset = icon and 36 or 7
            tile.amount:SetPoint("TOPLEFT", inset, -3)
            tile.caption:SetPoint("BOTTOMLEFT", inset, 4)
            tile.amount:SetText(app.Locale.text(tostring(amount)))
            tile:SetWidth(tileWidth)
            tile:SetPoint("TOPLEFT", 10 + (shown % columns) * (tileWidth + 6), -height - math.floor(shown / columns) * 40)
            tile:Show()
            shown = shown + 1
        else
            hideReward(tile)
        end
    end
    if shown > 0 then height = height + math.ceil(shown / columns) * 40 + 4 end
    card:SetHeight(height)
    card:Show()
    return height
end
