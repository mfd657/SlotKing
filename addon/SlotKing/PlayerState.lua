local _, ns = ...

local PlayerState = {
    equippedByID = {},
    equippedBySlot = {},
    equippedEnchantBySlot = {},
    inBagsByID = {},
    detectedClass = nil,
    detectedSpec = nil,
    detectedFaction = nil,
    lastTreeDebug = {},
}
ns.PlayerState = PlayerState

function PlayerState:GetPlayerClass()
    local className, classFile, classID = UnitClass("player")
    self.detectedClass = classFile or "PALADIN"
    return className or "Paladin", self.detectedClass, classID
end

function PlayerState:GetPlayerFaction()
    local faction = UnitFactionGroup("player")
    self.detectedFaction = faction
    return faction
end

-- Maps a Classic talent tree (display name + tree order 1-3) to a canonical spec key.
-- Build variants (autoDetect = false, e.g. Shockadin, Survival Melee, Feral Tank) are never
-- auto-selected; the user picks them from the spec bar.
local function MatchSpecKey(classFile, displayName, orderIndex)
    local classInfo = ns.CLASSES[classFile]
    if not classInfo or not classInfo.specs then
        return nil
    end
    local function detectable(spec)
        return spec.autoDetect ~= false
    end
    if displayName and displayName ~= "" then
        local low = string.lower(displayName)
        for _, spec in ipairs(classInfo.specs) do
            if detectable(spec) then
                if string.lower(spec.name) == low or string.lower(spec.key) == low then
                    return spec.key
                end
                if spec.treeNames then
                    for _, tn in ipairs(spec.treeNames) do
                        if string.lower(tn) == low then
                            return spec.key
                        end
                    end
                end
            end
        end
        for _, spec in ipairs(classInfo.specs) do
            if detectable(spec) then
                if string.find(low, string.lower(spec.name), 1, true) then
                    return spec.key
                end
                if spec.treeNames then
                    for _, tn in ipairs(spec.treeNames) do
                        if string.find(low, string.lower(tn), 1, true) then
                            return spec.key
                        end
                    end
                end
            end
        end
    end
    if orderIndex then
        for _, spec in ipairs(classInfo.specs) do
            if detectable(spec) and spec.treeIndex == orderIndex then
                return spec.key
            end
        end
        -- Fallback for specs without treeIndex: Nth detectable spec
        local n = 0
        for _, spec in ipairs(classInfo.specs) do
            if detectable(spec) then
                n = n + 1
                if n == orderIndex and not spec.treeIndex then
                    return spec.key
                end
            end
        end
    end
    return classInfo.specs[1] and classInfo.specs[1].key or nil
end
PlayerState.MatchSpecKey = MatchSpecKey

-- WoW: Forever (Camelot 1.60.1) uses Classic-style talent trees via C_ClassTalents + C_Traits.
-- Infer active spec from the talent tree with the most points spent.
function PlayerState:DetectPlayerSpec()
    local _, classFile = self:GetPlayerClass()
    local debugInfo = {
        classFile = classFile,
        configID = nil,
        treeID = nil,
        trees = {},
        method = "fallback",
    }

    local bestSpecKey = nil
    local bestSpent = -1

    local ok = pcall(function()
        if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo) then
            return
        end
        local configID = C_ClassTalents.GetActiveConfigID()
        debugInfo.configID = configID
        if not configID then
            return
        end

        local configInfo = C_Traits.GetConfigInfo(configID)
        local treeID = configInfo and configInfo.treeIDs and configInfo.treeIDs[1]
        debugInfo.treeID = treeID
        if not treeID or not C_Traits.GetGroupDisplayInfoByTreeID then
            return
        end

        local displayInfos = C_Traits.GetGroupDisplayInfoByTreeID(treeID)
        if not displayInfos or #displayInfos == 0 then
            return
        end

        local groupIDs = {}
        for _, info in ipairs(displayInfos) do
            if info.groupID then
                table.insert(groupIDs, info.groupID)
            end
        end

        local groupCurrencyInfos = nil
        if C_Traits.GetGroupCurrencyInfo and #groupIDs > 0 then
            groupCurrencyInfos = C_Traits.GetGroupCurrencyInfo(configID, groupIDs)
        end

        local function getSpentForGroup(gid)
            if not groupCurrencyInfos then
                return 0
            end
            for _, gInfo in ipairs(groupCurrencyInfos) do
                if gInfo.groupID == gid then
                    local cInfo = gInfo.currencyInfos and gInfo.currencyInfos[1]
                    return (cInfo and cInfo.spent) or 0
                end
            end
            return 0
        end

        for idx, info in ipairs(displayInfos) do
            local spent = getSpentForGroup(info.groupID)
            local orderIdx = (info.orderIndex and info.orderIndex >= 1 and info.orderIndex <= 3) and info.orderIndex or idx
            local matchedKey = MatchSpecKey(classFile, info.displayName, orderIdx)
            table.insert(debugInfo.trees, {
                name = info.displayName or ("Tree " .. idx),
                groupID = info.groupID,
                orderIndex = info.orderIndex,
                spent = spent,
                specKey = matchedKey,
            })
            if spent > bestSpent then
                bestSpent = spent
                bestSpecKey = matchedKey
            end
        end

        if bestSpent > 0 and bestSpecKey then
            debugInfo.method = "C_Traits_MostPoints"
        else
            bestSpecKey = nil
            debugInfo.method = "C_Traits_ZeroPoints"
        end
    end)

    if not ok then
        debugInfo.method = "pcall_error"
    end
    if not ok then
        debugInfo.reason = "error while reading talents"
    elseif not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo) then
        debugInfo.reason = "C_ClassTalents/C_Traits API missing"
    elseif not debugInfo.configID then
        debugInfo.reason = "no active talent configID"
    elseif not debugInfo.treeID then
        debugInfo.reason = "no treeID in config"
    elseif #debugInfo.trees == 0 then
        debugInfo.reason = "no talent group display info"
    elseif debugInfo.method == "C_Traits_ZeroPoints" then
        debugInfo.reason = "zero points spent in all trees"
    end

    if not bestSpecKey then
        local classInfo = ns.CLASSES[classFile]
        bestSpecKey = classInfo and classInfo.specs[1] and classInfo.specs[1].key or "Holy"
    end

    self.detectedSpec = bestSpecKey
    self.lastTreeDebug = debugInfo

    if ns.Debug then
        local treeParts = {}
        for _, t in ipairs(debugInfo.trees) do
            treeParts[#treeParts + 1] = string.format("%s=%s", tostring(t.name), tostring(t.spent or 0))
        end
        local signature = table.concat({ tostring(classFile), tostring(bestSpecKey), tostring(debugInfo.method), tostring(debugInfo.configID), table.concat(treeParts, ",") }, "|")
        if signature ~= self.lastLoggedSpecSignature then
            self.lastLoggedSpecSignature = signature
            local level = (debugInfo.method == "C_Traits_MostPoints") and "INFO" or "WARN"
            ns.Debug:Log(level, "PlayerState", "Spec detect: class=%s spec=%s method=%s configID=%s treeID=%s trees=[%s]%s",
                tostring(classFile), tostring(bestSpecKey), tostring(debugInfo.method), tostring(debugInfo.configID), tostring(debugInfo.treeID),
                table.concat(treeParts, ", "), debugInfo.reason and (" fallback: " .. debugInfo.reason) or "")
        end
    end
    return bestSpecKey, debugInfo
end

function PlayerState:ScanInventory()
    wipe(self.equippedByID)
    wipe(self.equippedBySlot)
    wipe(self.equippedEnchantBySlot)
    wipe(self.inBagsByID)

    for slotID = 1, 19 do
        local itemID = GetInventoryItemID("player", slotID)
        if itemID then
            self.equippedBySlot[slotID] = itemID
            self.equippedByID[itemID] = slotID
            local enchantId = 0
            if GetInventoryItemLink and ns.EnchantLogic then
                local link = GetInventoryItemLink("player", slotID)
                enchantId = ns.EnchantLogic.ParseEnchantIdFromLink(link) or 0
            end
            self.equippedEnchantBySlot[slotID] = enchantId
        end
    end

    local maxBag = NUM_BAG_SLOTS or 4
    local bagAPI = C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID
    if not bagAPI and ns.Debug and not self.warnedNoBagAPI then
        self.warnedNoBagAPI = true
        ns.Debug:Log("WARN", "PlayerState", "C_Container bag API unavailable; bag ownership will not be detected")
    end
    if bagAPI then
        for bag = 0, maxBag do
            local numSlots = C_Container.GetContainerNumSlots(bag) or 0
            for slot = 1, numSlots do
                local itemID = C_Container.GetContainerItemID(bag, slot)
                if itemID then
                    self.inBagsByID[itemID] = true
                end
            end
        end
    end
end

function PlayerState:GetOwnership(itemID)
    if not itemID then
        return nil
    end
    if self.equippedByID[itemID] then
        return "EQUIPPED"
    end
    if self.inBagsByID[itemID] then
        return "BAGS"
    end
    return nil
end

function PlayerState:GetEquippedItemID(slotID)
    return self.equippedBySlot[slotID]
end

function PlayerState:GetEquippedEnchantId(slotID)
    local id = self.equippedEnchantBySlot[slotID]
    if not id or id == 0 then
        return nil
    end
    return id
end

function PlayerState:GetFilteredSlotEntries(classFile, specKey, sourceID, phaseID, slotKey)
    local rankings = ns.Data and ns.Data.Rankings
    local slotEntries = rankings
        and rankings[classFile]
        and rankings[classFile][specKey]
        and rankings[classFile][specKey][sourceID]
        and rankings[classFile][specKey][sourceID][phaseID]
        and rankings[classFile][specKey][sourceID][phaseID][slotKey]

    if not slotEntries then
        return nil
    end

    local playerFaction = self:GetPlayerFaction()
    local filtered = {}
    for _, entry in ipairs(slotEntries) do
        if not entry.faction or not playerFaction or entry.faction == playerFaction then
            table.insert(filtered, entry)
        end
    end
    return filtered
end

-- Returns "BiS", "NextBiS", or nil for the item currently equipped in slotID
function PlayerState:GetEquippedSlotStatus(slotID, slotKey, classFile, specKey, sourceID, phaseID)
    local itemID = self.equippedBySlot[slotID]
    if not itemID or not slotKey then
        return nil
    end
    local entries = self:GetFilteredSlotEntries(classFile, specKey, sourceID, phaseID, slotKey)
    if not entries then
        return nil
    end
    for _, entry in ipairs(entries) do
        if entry.id == itemID then
            if entry.rank == "BiS" then
                return "BiS"
            else
                return "NextBiS"
            end
        end
    end
    return nil
end

function PlayerState:GetProgressSummary(classFile, specKey, sourceID, phaseID)
    local bisCount = 0
    local nextCount = 0
    local totalSlots = 0
    local allPaperDoll = { ns.PAPERDOLL_LEFT, ns.PAPERDOLL_RIGHT, ns.PAPERDOLL_BOTTOM }
    for _, group in ipairs(allPaperDoll) do
        for _, slotDef in ipairs(group) do
            if slotDef.key and not slotDef.dimmed then
                totalSlots = totalSlots + 1
                local st = self:GetEquippedSlotStatus(slotDef.slotID, slotDef.key, classFile, specKey, sourceID, phaseID)
                if st == "BiS" then
                    bisCount = bisCount + 1
                elseif st == "NextBiS" then
                    nextCount = nextCount + 1
                end
            end
        end
    end
    return bisCount, nextCount, totalSlots
end
