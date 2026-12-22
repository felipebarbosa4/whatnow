local _, app = ...
local GoalIcon = {}
app.GoalIcon = GoalIcon
local E, F, Theme = app.Evidence, app.Forever, app.Theme

local unknownIcon = "Interface/Icons/INV_Misc_QuestionMark"
local questIcon = "Interface/GossipFrame/AvailableQuestIcon"
local turnInIcon = "Interface/GossipFrame/ActiveQuestIcon"

local function ownedTooltip(button)
    local tip = GameTooltip
    if tip and F.read(tip.GetOwner, tip) == button then return tip end
end

local function hideTooltip(button)
    local tip = ownedTooltip(button)
    if tip then tip:Hide() end
end
GoalIcon.dismiss = hideTooltip

local function itemLink(target)
    local _, id = app.Gear.itemReference(target.itemLink)
    if id and id == target.item then return target.itemLink end
end

local function showTooltip(button)
    local tip, target = GameTooltip, button.target
    if not tip or not target then return end
    tip:SetOwner(button, "ANCHOR_RIGHT")
    tip:ClearLines()
    local item, link = target.item, itemLink(target)
    local title = target.title
    local hasTooltip
    if item then
        if link then
            F.read(tip.SetHyperlink, tip, link)
        elseif type(tip.SetItemByID) == "function" then
            F.read(tip.SetItemByID, tip, item)
        else
            F.read(tip.SetHyperlink, tip, "item:" .. item)
        end
        local count = F.read(tip.NumLines, tip)
        hasTooltip = E.integer(count) and count > 0
        title = F.name(F.read(C_Item and C_Item.GetItemNameByID, link or item))
            or target.itemName or ("Item " .. item)
    elseif target.spell then
        F.read(tip.SetSpellByID, tip, target.spell)
        local count = F.read(tip.NumLines, tip)
        hasTooltip = E.integer(count) and count > 0
    end
    if not hasTooltip then
        tip:ClearLines()
        tip:SetText(app.Locale.text(title or "Current objective"))
    end
    local r, g, b = unpack(Theme.cream)
    if target.description and target.description ~= title then
        local description = target.nativeDescription and target.description or app.Locale.text(target.description)
        tip:AddLine(description, r, g, b, true)
    end
    if target.attunement then tip:AddLine(app.Locale.text("Click for attunement steps."), r, g, b, true) end
    tip:Show()
end

function GoalIcon.create(parent, name, size)
    local button = CreateFrame("Button", name, parent)
    button:SetSize(size, size)
    Theme.fill(button, Theme.border)
    local art = button:CreateTexture(nil, "ARTWORK")
    art:SetPoint("TOPLEFT", 2, -2)
    art:SetPoint("BOTTOMRIGHT", -2, 2)
    button.art = art
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", hideTooltip)
    button:SetScript("OnHide", hideTooltip)
    return button
end

function GoalIcon.render(button, target)
    if not target then
        button.target = nil
        button:Hide()
        return
    end
    button.target = target
    local icon = target.texture
    if target.item then
        icon = target.itemTexture or F.read(C_Item and C_Item.GetItemIconByID, itemLink(target) or target.item)
    end
    if E.integer(icon) and icon > 0 then
        button.art:SetTexture(icon)
        button.art:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    else
        button.art:SetTexture(target.quest and (target.turnIn and turnInIcon or questIcon) or unknownIcon)
        button.art:SetTexCoord(0, 1, 0, 1)
    end
    button:Show()
    if ownedTooltip(button) then showTooltip(button) end
    return icon
end
