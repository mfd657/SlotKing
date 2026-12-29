-- Watches dungeon/raid loot and alerts when a saved-loadout item drops.
-- Never rolls automatically.
local _, ns = ...

local LootMonitor = {
    recent = {},
    seenKeys = {},
    DEDUPE_SECONDS = 12,
}
ns.LootMonitor = LootMonitor

local function Log(level, fmt, ...)
    if ns.Debug then
        ns.Debug:Log(level, "LootMonitor", fmt, ...)
    end
end

local function Now()
    if GetTime then
        local t = GetTime()
        if type(t) == "number" then
            return t
        end
    end
    return 0
end

function LootMonitor.ParseItemID(linkOrId)
    if ns.GearCompare and ns.GearCompare.ParseItemID then
        return ns.GearCompare.ParseItemID(linkOrId)
    end
    if type(linkOrId) == "number" then
        return linkOrId
    end
    if type(linkOrId) ~= "string" then
        return nil
    end
    local id = string.match(linkOrId, "item:(%-?%d+)")
    return id and tonumber(id) or tonumber(linkOrId)
end

function LootMonitor.IsDungeonOrRaid()
    if not IsInInstance then
        return false
    end
    local ok, inInstance, instanceType = pcall(IsInInstance)
    if not ok then
        return false
    end
    if not inInstance then
        return false
    end
    return instanceType == "party" or instanceType == "raid"
end

function LootMonitor:ResetDedupe()
    wipe(self.recent)
    wipe(self.seenKeys)
end

function LootMonitor:ExpireDedupe()
    local now = Now()
    local window = self.DEDUPE_SECONDS or 12
    for itemID, stamped in pairs(self.recent) do
        if type(stamped) ~= "number" or (now - stamped) >= window then
            self.recent[itemID] = nil
        end
    end
    for key, stamped in pairs(self.seenKeys) do
        if type(stamped) ~= "number" or (now - stamped) >= window then
            self.seenKeys[key] = nil
        end
    end
end

function LootMonitor:ClearLootWindowKeys()
    for key in pairs(self.seenKeys) do
        if type(key) == "string" and (string.find(key, "^LOOT_", 1) or string.find(key, "^loot:", 1)) then
            self.seenKeys[key] = nil
        end
    end
end

function LootMonitor:WasRecentlyAlerted(itemID, key)
    self:ExpireDedupe()
    local now = Now()
    local window = self.DEDUPE_SECONDS or 12
    if key then
        local stamped = self.seenKeys[key]
        if type(stamped) == "number" and (now - stamped) < window then
            return true
        end
    end
    local last = itemID and self.recent[itemID]
    if type(last) == "number" and (now - last) < window then
        return true
    end
    return false
end

function LootMonitor:MarkAlerted(itemID, key)
    local now = Now()
    if itemID then
        self.recent[itemID] = now
    end
    if key then
        self.seenKeys[key] = now
    end
end

local function ExtractItemIDsFromText(text)
    local ids = {}
    local seen = {}
    if type(text) ~= "string" then
        return ids
    end
    for id in string.gmatch(text, "item:(%-?%d+)") do
        local n = tonumber(id)
        if n and not seen[n] then
            seen[n] = true
            ids[#ids + 1] = n
        end
    end
    return ids
end

function LootMonitor:HandleItem(itemID, itemLink, source, key, opts)
    opts = opts or {}
    itemID = tonumber(itemID) or self.ParseItemID(itemLink)
    if not itemID then
        return false
    end
    if not opts.force then
        if not ns.SavedLoadouts or not ns.SavedLoadouts.GetAlertEnabled() then
            return false
        end
        if not self.IsDungeonOrRaid() then
            return false
        end
    end
    local loadouts = ns.SavedLoadouts and ns.SavedLoadouts.FindLoadoutsForItem(itemID) or {}
    if #loadouts == 0 and not opts.force then
        return false
    end
    if not opts.force and self:WasRecentlyAlerted(itemID, key) then
        Log("INFO", "Dedupe skip item %s source=%s key=%s", tostring(itemID), tostring(source), tostring(key))
        return false
    end
    if not opts.force then
        self:MarkAlerted(itemID, key)
    end
    if #loadouts == 0 and opts.force then
        loadouts = { 1 }
    end
    local message = ns.SavedLoadouts.AlertMessage(loadouts)
    Log("INFO", "Alert item=%s loadouts=%s source=%s", tostring(itemID), table.concat(loadouts, ","), tostring(source))
    if ns.LootAlert and ns.LootAlert.Show then
        ns.LootAlert:Show({
            itemID = itemID,
            itemLink = itemLink,
            loadouts = loadouts,
            message = message,
            source = source,
            playSound = opts.playSound,
        })
    end
    return true, message, loadouts
end

local function SafeCall(fn, ...)
    if not fn then
        return nil
    end
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then
        return nil
    end
    return a, b, c, d
end

function LootMonitor:ScanLootWindow(source)
    local getNum = GetNumLootItems
    local getLink = GetLootSlotLink
    if not getNum or not getLink then
        return 0
    end
    local count = SafeCall(getNum) or 0
    local alerted = 0
    for slot = 1, count do
        local link = SafeCall(getLink, slot)
        local itemID = self.ParseItemID(link)
        if itemID then
            local key = string.format("%s:%d:%d", tostring(source or "loot"), slot, itemID)
            if self:HandleItem(itemID, link, source or "LOOT_WINDOW", key) then
                alerted = alerted + 1
            end
        end
    end
    return alerted
end

function LootMonitor:OnLootRoll(rollID)
    rollID = tonumber(rollID)
    if not rollID then
        return false
    end
    local link = nil
    if GetLootRollItemLink then
        link = SafeCall(GetLootRollItemLink, rollID)
    end
    local itemID = self.ParseItemID(link)
    if not itemID and GetLootRollItemInfo then
        -- texture, name, count, quality, bindOnPickUp, canNeed, canGreed, canDisenchant, reason, deSkillRequired, canTransmog
        local _, name = SafeCall(GetLootRollItemInfo, rollID)
        if type(name) == "string" then
            itemID = self.ParseItemID(name)
        end
    end
    if not itemID then
        return false
    end
    return self:HandleItem(itemID, link, "START_LOOT_ROLL", "roll:" .. tostring(rollID))
end

function LootMonitor:OnChatLoot(message)
    if type(message) ~= "string" or message == "" then
        return 0
    end
    local lower = string.lower(message)
    if string.find(lower, "creates", 1, true) then
        return 0
    end
    local ids = ExtractItemIDsFromText(message)
    local alerted = 0
    for _, itemID in ipairs(ids) do
        local link = string.match(message, "(|c%x+|Hitem:" .. tostring(itemID) .. ":[^|]+|h%[[^%]]+%]|h|r)")
            or string.match(message, "(|Hitem:" .. tostring(itemID) .. ":[^|]+|h%[[^%]]+%]|h)")
        local key = "chat:" .. tostring(itemID) .. ":" .. tostring(#message)
        if self:HandleItem(itemID, link, "CHAT_MSG_LOOT", key) then
            alerted = alerted + 1
        end
    end
    return alerted
end

function LootMonitor:OnEncounterLoot(itemID, itemLink)
    itemID = tonumber(itemID) or self.ParseItemID(itemLink)
    if not itemID then
        return false
    end
    return self:HandleItem(itemID, itemLink, "ENCOUNTER_LOOT_RECEIVED", "encounter:" .. tostring(itemID))
end

function LootMonitor:OnEvent(event, arg1, arg2, arg3)
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        if not self.IsDungeonOrRaid() then
            self:ResetDedupe()
        end
        return
    end
    if event == "START_LOOT_ROLL" then
        self:OnLootRoll(arg1)
    elseif event == "LOOT_OPENED" or event == "LOOT_READY" or event == "LOOT_SLOT_CHANGED" then
        self:ScanLootWindow(event)
    elseif event == "LOOT_CLOSED" then
        self:ClearLootWindowKeys()
    elseif event == "CHAT_MSG_LOOT" then
        self:OnChatLoot(arg1)
    elseif event == "ENCOUNTER_LOOT_RECEIVED" then
        -- encounterID, itemID, itemLink
        self:OnEncounterLoot(arg2, arg3)
    elseif event == "LOOT_ITEM_ROLL_WON" then
        local itemID = self.ParseItemID(arg1)
        if itemID then
            self:HandleItem(itemID, arg1, "LOOT_ITEM_ROLL_WON", "won:" .. tostring(itemID))
        end
    end
end

function LootMonitor:RegisterEvents(frame)
    if not frame or not frame.RegisterEvent then
        return
    end
    local events = {
        "START_LOOT_ROLL",
        "LOOT_OPENED",
        "LOOT_READY",
        "LOOT_SLOT_CHANGED",
        "LOOT_CLOSED",
        "CHAT_MSG_LOOT",
        "ENCOUNTER_LOOT_RECEIVED",
        "LOOT_ITEM_ROLL_WON",
        "PLAYER_ENTERING_WORLD",
        "ZONE_CHANGED_NEW_AREA",
    }
    for _, event in ipairs(events) do
        local ok = pcall(frame.RegisterEvent, frame, event)
        if not ok then
            Log("WARN", "Event %s is unavailable on this client", event)
        end
    end
end

function LootMonitor:ShowTestAlert(itemID)
    itemID = tonumber(itemID)
    if not itemID then
        local store = ns.SavedLoadouts and ns.SavedLoadouts.GetStore()
        if store then
            for i = 1, 3 do
                local slots = store[i] and store[i].slots
                if type(slots) == "table" then
                    for _, slotID in ipairs(ns.SavedLoadouts.SLOT_IDS) do
                        local entry = slots[slotID]
                        if entry and entry.itemID then
                            itemID = entry.itemID
                            break
                        end
                    end
                end
                if itemID then
                    break
                end
            end
        end
    end
    itemID = itemID or 19019 -- Thunderfury as a visible fallback sample
    local link = "|cffff8000|Hitem:" .. tostring(itemID) .. ":0:0:0:0:0:0:0|h[Sample Loadout Item]|h|r"
    if ns.GearCompare and ns.GearCompare.GetItemName then
        local name = ns.GearCompare.GetItemName(itemID)
        if name then
            link = "|cffa335ee|Hitem:" .. tostring(itemID) .. ":0:0:0:0:0:0:0|h[" .. name .. "]|h|r"
        end
    end
    return self:HandleItem(itemID, link, "TEST", "test:" .. tostring(itemID), { force = true, playSound = true })
end
