local _, app = ...
local RaidInfo = {}
app.RaidInfo = RaidInfo
local E = app.Evidence
local read = app.Forever.read
local release = app.Pack.raidRelease
local refreshSeconds = 120
local knownMaps = {}
for _, raid in pairs(release.raids) do knownMaps[raid.map] = true end

local function savedInstance(index)
    local _, _, reset, _, locked, extended, _, isRaid, _, _, total, completed, _, map = GetSavedInstanceInfo(index)
    return map, isRaid, locked, extended, reset, total, completed
end

function RaidInfo.observe(context)
    context.raidReport = nil
    local clock, count = read(GetTime), read(GetNumSavedInstances)
    if not E.finite(clock) or not E.integer(count) or count > 64 then return end
    local report = { at = clock, complete = true, uncertain = {}, active = {} }
    for index = 1, count do
        local map, raid, locked, extended, reset, total, completed = read(savedInstance, index)
        if raid ~= false then
            if not E.integer(map) or map == 0 then
                report.complete = false
            elseif knownMaps[map] then
                if raid == true and locked == true and E.finite(reset) and reset > 0 then
                    local prior = report.active[map]
                    local expires = clock + reset
                    local row = { active = true, expiresAt = prior and math.min(prior.expiresAt, expires) or expires }
                    if not prior and E.integer(total) and total > 0
                        and E.integer(completed) and completed <= total then
                        row.total, row.completed = total, completed
                    end
                    report.active[map] = row
                elseif raid ~= true or locked ~= false or extended ~= false then
                    report.uncertain[map] = true
                end
            end
        end
    end
    context.raidReport = report
end

local function currentApproach(raid, snapshot, partyMap)
    local position = E.value(snapshot, "position")
    for _, approach in ipairs(raid.approaches) do
        if position and position.map == approach.uiMap then
            return { name = approach.name, point = app.Forever.instanceEntrance(position, raid.map) }
        elseif partyMap and partyMap == approach.instanceMap then
            return { name = approach.name }
        end
    end
end

function RaidInfo.capture(state, snapshot, context)
    local raid = app.Raids.target(state)
    if not raid or app.State.isPaused(state) or E.value(snapshot, "unsafe") ~= false then return end
    local inside, kind = read(IsInInstance)
    local partyMap
    if inside == true and (kind == "raid" or kind == "party") then
        local _, _, _, _, _, _, _, map = read(GetInstanceInfo)
        if kind == "party" then
            partyMap = map
        elseif map == raid.map then
            snapshot.raidInstance = map
        end
    end
    snapshot.inRaid = read(IsInRaid)
    local level, now, clock = E.value(snapshot, "level"), snapshot.serverTime, snapshot.observedAt
    if not E.integer(level) or level < release.minimumLevel or not E.integer(now)
        or now < release.opensAt or not E.finite(clock) then return end
    snapshot.raidApproach = currentApproach(raid, snapshot, partyMap)
    local report = context.raidReport
    local active = report and report.active[raid.map]
    local previous = context.raidRequestedAt
    local expired = active and clock >= active.expiresAt and (not previous or previous <= report.at)
    if report and clock >= report.at and clock - report.at < refreshSeconds then
        local expires = report.at + refreshSeconds
        if active and clock < active.expiresAt then
            snapshot.raidSave = active
            snapshot.raidSaveRecheckAt = math.min(expires, active.expiresAt)
        elseif not active and report.complete and not report.uncertain[raid.map] then
            snapshot.raidSave = { active = false }
            snapshot.raidSaveRecheckAt = expires
        end
    end
    if not previous or expired or clock < previous or clock - previous >= refreshSeconds then
        context.raidRequestedAt = clock
        read(RequestRaidInfo)
    end
end
