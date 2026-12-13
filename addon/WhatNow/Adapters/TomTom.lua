local _, app = ...
local Adapter = {}
app.TomTom = Adapter
local F = app.Forever
local provider, callbackOwner = nil, {}

function Adapter.watch(onChange)
    local candidate = F.plain(TomTom)
    if type(candidate) ~= "table" or candidate == provider then return end
    local version = F.read(F.field(C_AddOns, "GetAddOnMetadata", "function"), "TomTom", "Version")
    if version ~= "v4.5.0-release" then return end
    local register = F.field(candidate, "RegisterCallback", "function")
    if not register or not F.field(candidate, "IsCrazyArrowEmpty", "function")
        or not F.field(candidate, "CrazyArrowIsHijacked", "function") then return end
    local function changed()
        if provider == candidate then onChange() end
    end
    local ok = pcall(function()
        register(callbackOwner, "ArrowTargetChanged", changed)
        register(callbackOwner, "ArrowVisibilityChanged", changed)
    end)
    if ok then provider = candidate end
end

function Adapter.active()
    if not provider or F.plain(TomTom) ~= provider then return end
    local empty = F.read(F.field(provider, "IsCrazyArrowEmpty", "function"), provider)
    local hijacked = F.read(F.field(provider, "CrazyArrowIsHijacked", "function"), provider)
    if empty == false or hijacked == true then return true end
end
