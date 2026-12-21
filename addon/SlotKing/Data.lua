-- SlotKing data helpers (runtime lookups over the generated Data/*.lua tables).
local _, ns = ...
ns.Data = ns.Data or {}

-- Returns the per-spec "BIS List Last Updated" date string for a source/class/spec,
-- e.g. "Dec 17, 2026", or "Unknown" when no date is recorded.
-- sourceKey: "wowtbc" or "wowhead"; classToken: e.g. "DRUID"; specKey: e.g. "Balance".
function ns.GetSpecLastUpdated(sourceKey, classToken, specKey)
    local lu = ns.Data and ns.Data.LastUpdated
    if type(lu) ~= "table" or not sourceKey or not classToken or not specKey then
        return "Unknown"
    end
    local bySource = lu[sourceKey]
    if type(bySource) ~= "table" then
        return "Unknown"
    end
    local value = bySource[classToken .. ":" .. specKey]
    if type(value) ~= "string" or value == "" then
        return "Unknown"
    end
    return value
end
