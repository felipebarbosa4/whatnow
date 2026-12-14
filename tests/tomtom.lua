-- WN-T17. Only run_tomtom.py supplies these reviewed provider modules.
local modules, toc = ...
local version = assert(toc:match("## Version: (%S+)"))
local function noop() end

local function loadProvider()
    local profile = { arrow = { enable = true } }
    local provider = {
        profile = profile, db = { profile = profile }, L = {},
        private = { AddModule = noop, AddSettingsSection = noop, ShouldSetClosest = function() return false end },
        CrazyArrowThemeHandler = { active = true, ResetColor = noop },
    }
    local original = C_AddOns.GetAddOnMetadata
    C_AddOns.GetAddOnMetadata = function(name, key)
        if name == "TomTom" and key == "Version" then return version end
        return original(name, key)
    end

    -- Keep the publisher's own message bus and CallbackHandler. Synthetic WoW
    -- calls propagate errors so a failed listener cannot silently pass the test.
    local env = {
        assert = assert, error = error, ipairs = ipairs, pairs = pairs, next = next,
        select = select, type = type, tostring = tostring, tonumber = tonumber,
        setmetatable = setmetatable, rawget = rawget, rawset = rawset, unpack = unpack,
        string = string, math = math, table = table, C_AddOns = C_AddOns,
        UIParent = UIParent, GetBuildInfo = GetBuildInfo, InCombatLockdown = InCombatLockdown,
        WOW_PROJECT_ID = WOW_PROJECT_ID, WOW_PROJECT_CAMELOT = WOW_PROJECT_CAMELOT,
        geterrorhandler = function() return error end,
        securecallfunction = function(fn, ...) return fn(...) end,
        xpcall = function(fn, _, ...) return true, fn(...) end,
        Mixin = function(target, mixin)
            for key, value in pairs(mixin) do target[key] = value end
            return target
        end,
    }
    env._G = env
    env.CreateFrame = function(kind, name, parent)
        local frame = CreateFrame(kind, name, parent)
        if name then env[name] = frame end
        frame.IsVisible = frame.IsShown
        function frame:Show()
            if self.shown then return end
            self.shown = true
            if self.scripts.OnShow then self.scripts.OnShow(self) end
        end
        return frame
    end
    for _, module in ipairs(modules) do setfenv(module, env)("TomTom", provider) end
    TomTom = assert(env.TomTom)
    return assert(env.TomTomCrazyArrow)
end

return function(boot, hud, detailsShown, namedFrame)
    local arrow = loadProvider()
    local pending = {}
    C_Timer = { After = function(delay, callback)
        assert(delay == 0)
        pending[#pending + 1] = callback
    end }
    local function expect(phrase, target, controlled)
        local queued = pending
        pending = {}
        for _, callback in ipairs(queued) do callback() end
        assert(#pending == 0, "Navigation refresh loop")
        local actual, destination = hud()
        assert(actual == phrase, "Expected " .. phrase .. ", got " .. actual)
        if phrase == "TomTom route active" then
            assert(not destination and not namedFrame("WhatNowDirectionArrow"):IsShown(),
                "Competing guidance while the provider owns the route")
        end
        assert(TomTom.private.GetCrazyArrowTarget() == target, "Provider target changed")
        assert((TomTom:CrazyArrowIsHijacked() == true) == controlled, "Arrow control changed")
        assert(not C_Map.HasUserWaypoint())
    end

    local first, second = {}, {}
    TomTom:SetCrazyArrow(first, 10, "First synthetic stop")
    boot()
    assert(not detailsShown())
    expect("TomTom route active", first, false)
    arrow:Hide()
    expect("TomTom route active", first, false)
    SlashCmdList.WHATNOW("owner whatnow")
    expect("Turn in quest", first, false)
    SlashCmdList.WHATNOW("owner auto")
    expect("TomTom route active", first, false)
    TomTom:ClearCrazyArrowPoint(false)
    expect("Turn in quest", nil, false)
    print("PASS TomTom active at boot, hidden target, deliberate handoff and release")

    TomTom:SetCrazyArrow(first, 10, "First synthetic stop")
    TomTom:ClearCrazyArrowPoint(false)
    TomTom:SetCrazyArrow(second, 10, "Second synthetic stop")
    assert(#pending == 1, "A same-frame retarget should queue one refresh")
    expect("TomTom route active", second, false)
    TomTom:ClearCrazyArrowPoint(false)
    expect("Turn in quest", nil, false)
    TomTom:HijackCrazyArrow(noop)
    expect("TomTom route active", nil, true)
    TomTom:ReleaseCrazyArrow()
    expect("Turn in quest", nil, false)
    SlashCmdList.WHATNOW("pause")
    TomTom:HijackCrazyArrow(noop)
    expect("Paused", nil, true)
    SlashCmdList.WHATNOW("pause")
    expect("TomTom route active", nil, true)
    SlashCmdList.WHATNOW("pause")
    TomTom:ReleaseCrazyArrow()
    expect("Paused", nil, false)
    SlashCmdList.WHATNOW("pause")
    expect("Turn in quest", nil, false)
    print("PASS TomTom retarget, external arrow control, Pause and resume")
end
