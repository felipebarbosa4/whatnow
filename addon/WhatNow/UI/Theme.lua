local _, app = ...
local Theme = {
    base = { 0.095, 0.061, 0.038, 0.97 },
    inset = { 0.136, 0.090, 0.055, 1 },
    selected = { 0.252, 0.166, 0.083, 1 },
    border = { 0.48, 0.33, 0.17, 1 },
    gold = { 0.95, 0.72, 0.37, 1 },
    cream = { 0.98, 0.89, 0.73 },
    muted = { 0.80, 0.71, 0.59 },
}
app.Theme = Theme

function Theme.fill(frame, color)
    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(unpack(color))
    return texture
end

function Theme.panel(frame)
    Theme.fill(frame, Theme.border)
    local face = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    face:SetPoint("TOPLEFT", 1, -1)
    face:SetPoint("BOTTOMRIGHT", -1, 1)
    face:SetColorTexture(unpack(Theme.base))
end

function Theme.readable(font, size)
    font:SetFontHeight(size or 14)
    font:SetSpacing(3)
    return font
end
