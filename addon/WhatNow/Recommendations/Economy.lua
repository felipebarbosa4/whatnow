local _, app = ...
local Economy = {}
app.Economy = Economy
local E = app.Evidence

function Economy.readSample(snapshot)
    local position = E.value(snapshot, "position")
    local cash = E.value(snapshot, "cash")
    local stock = snapshot.linenStock
    if position and E.integer(cash) and E.integer(stock) and E.finite(snapshot.observedAt) then
        return { map = position.map, cash = cash, linen = stock, monotonic = snapshot.observedAt }
    end
end

function Economy.close(state, start, snapshot)
    local finish = Economy.readSample(snapshot)
    if not start or not finish or start.interrupted or start.map ~= finish.map
        or finish.monotonic <= start.monotonic then return false end
    local seconds = finish.monotonic - start.monotonic
    local linen = finish.linen - start.linen
    local vendor
    if E.integer(snapshot.linenVendor) and linen > 0 then
        local protected = (state.prefs.materialReserve or {})[app.Pack.linen.item] or 0
        if state.craft and not state.progress[state.craft.key] then
            protected = finish.linen
        end
        vendor = math.min(linen, math.max(0, finish.linen - protected)) * snapshot.linenVendor
    end
    local samples = state.samples or {}
    if #samples == 6 then table.remove(samples, 1) end
    samples[#samples + 1] = {
        map = start.map, seconds = seconds, purseDelta = finish.cash - start.cash,
        linenDelta = linen, unsoldVendorValue = vendor,
    }
    state.samples = samples
    return true
end

function Economy.decorateQuest(step, quest, prefs)
    if prefs.goal == "gold" and E.integer(quest.money) and quest.money > 0 then
        step.goal = "gold"
        step.reason = step.reason .. " The quest log shows a " .. quest.money .. "-copper reward."
        if step.label == "Do quest objectives" then step.label = "Earn quest gold" end
    end
end

function Economy.candidate(state, snapshot)
    if state.prefs.goal ~= "gold" then return end
    local samples = state.samples or {}
    local sample = samples[#samples]
    if not app.Professions.inLinenArea(snapshot) then return end
    local details = "Gather linen as a quantity-based alternative. Vendor value and actual purse changes are separate."
    if sample and sample.map == (E.value(snapshot, "position") or {}).map then
        details = details .. "\nLast sample: " .. sample.linenDelta .. " linen and "
            .. sample.purseDelta .. " copper purse change over " .. math.floor(sample.seconds) .. " seconds."
        if sample.unsoldVendorValue then
            details = details .. " Unreserved unsold linen had " .. sample.unsoldVendorValue .. " copper vendor value."
        end
        if sample.linenDelta <= 0 then return end
    end
    return {
        key = "farm:linen", goal = "gold", label = "Gather linen", priority = 0, destination = snapshot.zone,
        reason = details, evidence = "Forever linen source, current character and optional local sample",
    }
end
