local _, app = ...
local GoalIcon = {}
app.GoalIcon = GoalIcon
local E, F = app.Evidence, app.Forever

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
    local hasItem
    if item then
        if link then
            F.read(tip.SetHyperlink, tip, link)
        elseif type(tip.SetItemByID) == "function" then
            F.read(tip.SetItemByID, tip, item)
        else
            F.read(tip.SetHyperlink, tip, "item:" .. item)
        end
        local count = F.read(tip.NumLines, tip)
        hasItem = E.integer(count) and count > 0
        title = F.name(F.read(C_Item and C_Item.GetItemNameByID, link or item))
            or target.itemName or ("Item " .. item)
    end
    if not hasItem then
        tip:ClearLines()
        tip:SetText(title or "Current objective")
    end
    if target.description and target.description ~= title then
        tip:AddLine(target.description, 0.84, 0.90, 0.95, true)
    end
    if target.attunement then tip:AddLine("Click for attunement steps.", 0.57, 0.83, 0.98, true) end
    tip:Show()
end

function GoalIcon.create(parent, name, size)
    local button = CreateFrame("Button", name, parent)
    button:SetSize(size, size)
    local border = button:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints(button)
    border:SetColorTexture(0.19, 0.35, 0.43, 1)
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
end
