-- Runtime helpers for BiS enchant lookup, item-link parsing, and box state.
local _, ns = ...

local EnchantLogic = {}
ns.EnchantLogic = EnchantLogic

-- Classic / Forever item links: item:itemId:enchantId:...
-- Also accepts the full |Hitem:...|h wrapped chat link.
function EnchantLogic.ParseEnchantIdFromLink(link)
    if type(link) ~= "string" or link == "" then
        return nil
    end
    local itemId, enchantId = string.match(link, "item:(%-?%d+):(%-?%d+)")
    if not itemId then
        return nil
    end
    local id = tonumber(enchantId)
    if not id or id == 0 then
        return nil
    end
    return id
end

function EnchantLogic.GetCatalogEntry(catalogId)
    local catalog = ns.Data and ns.Data.Enchants
    if not catalog or not catalogId then
        return nil
    end
    return catalog[catalogId]
end

function EnchantLogic.GetCatalogEntryByEnchantId(enchantId)
    if not enchantId then
        return nil
    end
    local catalog = ns.Data and ns.Data.Enchants
    if type(catalog) ~= "table" then
        return nil
    end
    for _, entry in pairs(catalog) do
        if entry.enchantId == enchantId then
            return entry
        end
        if type(entry.enchantIds) == "table" then
            for _, id in ipairs(entry.enchantIds) do
                if id == enchantId then
                    return entry
                end
            end
        end
    end
    return nil
end

function EnchantLogic.EnchantIdMatches(entry, enchantId)
    if not entry or not enchantId then
        return false
    end
    if entry.enchantId and entry.enchantId == enchantId then
        return true
    end
    if type(entry.enchantIds) == "table" then
        for _, id in ipairs(entry.enchantIds) do
            if id == enchantId then
                return true
            end
        end
    end
    return false
end

function EnchantLogic.GetSlotRecommendation(classFile, specKey, sourceID, phaseID, slotKey)
    if not classFile or not specKey or not sourceID or not phaseID or not slotKey then
        return nil
    end
    local recs = ns.Data and ns.Data.EnchantRecs
    local rec = recs
        and recs[classFile]
        and recs[classFile][specKey]
        and recs[classFile][specKey][sourceID]
        and recs[classFile][specKey][sourceID][phaseID]
        and recs[classFile][specKey][sourceID][phaseID][slotKey]
    if type(rec) ~= "table" or not rec.id then
        return nil
    end
    return rec
end

function EnchantLogic.GetEquippedEnchantId(slotID)
    if not slotID then
        return nil
    end
    local PS = ns.PlayerState
    if PS and PS.equippedEnchantBySlot then
        local cached = PS.equippedEnchantBySlot[slotID]
        if cached ~= nil then
            return cached ~= 0 and cached or nil
        end
    end
    if not GetInventoryItemLink then
        return nil
    end
    local link = GetInventoryItemLink("player", slotID)
    return EnchantLogic.ParseEnchantIdFromLink(link)
end

-- Returns nil when the slot has no recommended enchant.
-- Otherwise: { rec, bis, alts, status, equippedEnchantId, equippedEntry, slotKey, slotID }
-- status is "BIS", "MISSING", or "DIFFERENT".
function EnchantLogic.GetBoxState(slotID, slotKey, classFile, specKey, sourceID, phaseID)
    local rec = EnchantLogic.GetSlotRecommendation(classFile, specKey, sourceID, phaseID, slotKey)
    if not rec then
        return nil
    end
    local bis = EnchantLogic.GetCatalogEntry(rec.id)
    if not bis then
        return nil
    end
    local alts = {}
    if type(rec.alts) == "table" then
        for _, altId in ipairs(rec.alts) do
            local alt = EnchantLogic.GetCatalogEntry(altId)
            if alt then
                alts[#alts + 1] = alt
            end
        end
    end

    local equippedItemID = nil
    if ns.PlayerState and ns.PlayerState.GetEquippedItemID then
        equippedItemID = ns.PlayerState:GetEquippedItemID(slotID)
    elseif GetInventoryItemID then
        equippedItemID = GetInventoryItemID("player", slotID)
    end

    local equippedEnchantId = nil
    if equippedItemID then
        equippedEnchantId = EnchantLogic.GetEquippedEnchantId(slotID)
    end

    local status = "MISSING"
    if equippedEnchantId then
        if EnchantLogic.EnchantIdMatches(bis, equippedEnchantId) then
            status = "BIS"
        else
            status = "DIFFERENT"
        end
    end

    return {
        rec = rec,
        bis = bis,
        alts = alts,
        status = status,
        equippedItemID = equippedItemID,
        equippedEnchantId = equippedEnchantId,
        equippedEntry = EnchantLogic.GetCatalogEntryByEnchantId(equippedEnchantId),
        slotKey = slotKey,
        slotID = slotID,
    }
end

function EnchantLogic.StatusLabel(status)
    if status == "BIS" then
        return "BiS Enchanted"
    end
    if status == "DIFFERENT" then
        return "Different Enchant"
    end
    return "Missing Enchant"
end
