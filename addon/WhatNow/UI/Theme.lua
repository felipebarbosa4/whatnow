local _, app = ...
local Theme = {
    base = { 0.08, 0.10, 0.12, 0.97 },
    inset = { 0.12, 0.15, 0.17, 1 },
    selected = { 0.27, 0.20, 0.12, 1 },
    border = { 0.62, 0.47, 0.28, 1 },
    gold = { 0.95, 0.72, 0.37, 1 },
    cream = { 1, 0.95, 0.84 },
    muted = { 0.79, 0.76, 0.70 },
}
app.Theme = Theme

function Theme.fill(frame, color)
    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(unpack(color))
    return texture
end

-- Pixel bounds in the original 512 x 512 atlas (tools/draw_folio.cjs).
local function region(frame, x, y, w, h, layer)
    local art = frame:CreateTexture(nil, layer or "BACKGROUND")
    art:SetTexture("Interface\\AddOns\\WhatNow\\Media\\Folio.tga")
    art:SetTexCoord(x / 512, (x + w) / 512, y / 512, (y + h) / 512)
    return art
end

-- Keep text readable while the client loads the art. Leave the cut corners
-- and the trailing edge of the cue transparent.
local function backing(frame, trailing)
    local ink = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    ink:SetPoint("TOPLEFT", 4, -4)
    ink:SetPoint("BOTTOMRIGHT", -trailing, 4)
    ink:SetColorTexture(unpack(Theme.base))
end

function Theme.panel(frame)
    backing(frame, 4)
    region(frame, 2, 2, 508, 332):SetAllPoints()
end

function Theme.cue(frame)
    backing(frame, 26)
    region(frame, 2, 338, 326, 72):SetAllPoints()
    -- Let a hint of the folio grain come through the indigo panel.
    for i, color in ipairs({{0.035,0.045,0.095,1}, {0.29,0.34,0.51,1}, {0.105,0.12,0.215,0.98}}) do
        local edge = frame:CreateTexture(nil, "BORDER", nil, i)
        edge:SetPoint("TOPLEFT", i-1, 1-i)
        edge:SetPoint("BOTTOMRIGHT", 1-i, i-1)
        edge:SetColorTexture(unpack(color))
    end
end

function Theme.compass(frame, size)
    local rose = region(frame, 338, 340, 64, 64, "ARTWORK")
    rose:SetSize(size, size)
    return rose
end

function Theme.divider(frame, y)
    local line = region(frame, 2, 496, 508, 14, "ARTWORK")
    line:SetPoint("TOPLEFT", 14, -y)
    line:SetPoint("TOPRIGHT", -14, -y)
    line:SetHeight(12)
    return line
end

function Theme.button(control, primary)
    local function plate(x, y)
        local art = region(control, x, y, 164, 36)
        art:SetAllPoints()
        return art
    end
    control:SetNormalTexture(plate(primary and 170 or 2, 414))
    control:SetPushedTexture(plate(338, 414))
    control:SetDisabledTexture(plate(2, 454))
    control:SetHighlightTexture(plate(170, 454), "BLEND")
    control:SetNormalFontObject(primary and GameFontNormal or GameFontHighlight)
    control:SetHighlightFontObject(GameFontNormal)
    control:SetDisabledFontObject(GameFontDisable)
    control:SetPushedTextOffset(0, -1)
end

function Theme.readable(font, size)
    font:SetFontHeight(size or 14)
    font:SetSpacing(3)
    return font
end
