-- Saved Loadouts: up to 3 per-character wishlists of items + enchants.
local _, ns = ...

local SavedLoadouts = {
    MAX_LOADOUTS = 3,
    activeIndex = 1,
    selectedSlotID = 1,
    editor = {},
    editorName = "Loadout 1",
    dirty = false,
}
ns.SavedLoadouts = SavedLoadouts

local COMPARE_SLOT_IDS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
SavedLoadouts.SLOT_IDS = COMPARE_SLOT_IDS

local SLOT_ID_TO_KEY = {
    [1] = "HEAD", [2] = "NECK", [3] = "SHOULDER", [15] = "BACK", [5] = "CHEST",
    [9] = "WRIST", [10] = "HANDS", [6] = "WAIST", [7] = "LEGS", [8] = "FEET",
    [11] = "FINGER", [12] = "FINGER", [13] = "TRINKET", [14] = "TRINKET",
    [16] = "MAINHAND", [17] = "OFFHAND", [18] = "RANGED",
}

local function Log(level, fmt, ...)
    if ns.Debug then
        ns.Debug:Log(level, "SavedLoadouts", fmt, ...)
    end
end

local function Trim(s)
    if not s then
        return ""
    end
    if strtrim then
        return strtrim(s)
    end
    return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

function SavedLoadouts.ApplyEnchantToLink(itemLink, itemID, enchantID)
    itemID = tonumber(itemID)
    enchantID = tonumber(enchantID) or 0
    if type(itemLink) == "string" and itemLink ~= "" then
        local replaced, count = string.gsub(itemLink, "(item:%-?%d+:)%-?%d+", "%1" .. tostring(enchantID), 1)
        if count and count > 0 then
            return replaced
        end
    end
    if not itemID then
        return itemLink
    end
    return string.format("item:%d:%d:0:0:0:0:0:0", itemID, enchantID)
end

local function NormalizeEnchantID(enchantID)
    enchantID = tonumber(enchantID)
    if not enchantID or enchantID == 0 then
        return nil
    end
    return enchantID
end

local function CopySlot(entry)
    if not entry or not entry.itemID then
        return nil
    end
    local itemID = tonumber(entry.itemID)
    local enchantID = NormalizeEnchantID(entry.enchantID)
    -- Older saves may have stored the source link's enchant while enchantID
    -- held the displayed/default value. enchantID is the source of truth.
    if not enchantID and entry.itemLink and ns.EnchantLogic then
        enchantID = NormalizeEnchantID(ns.EnchantLogic.ParseEnchantIdFromLink(entry.itemLink))
    end
    return {
        itemID = itemID,
        enchantID = enchantID,
        itemLink = SavedLoadouts.ApplyEnchantToLink(entry.itemLink, itemID, enchantID),
    }
end

local function CopySlots(src)
    local out = {}
    if type(src) ~= "table" then
        return out
    end
    for _, slotID in ipairs(COMPARE_SLOT_IDS) do
        local entry = src[slotID] or src[tostring(slotID)]
        local copied = CopySlot(entry)
        if copied then
            out[slotID] = copied
        end
    end
    return out
end

local function DefaultName(index)
    return "Loadout " .. tostring(index)
end

function SavedLoadouts.GetCharacterKey()
    if ns.GearCompare and ns.GearCompare.GetCharacterKey then
        return ns.GearCompare.GetCharacterKey()
    end
    local name = (UnitName and UnitName("player")) or "Unknown"
    local realm = (GetRealmName and GetRealmName()) or "Unknown"
    return tostring(name) .. "-" .. tostring(realm)
end

local function EnsureDB()
    SlotKingDB = SlotKingDB or {}
    SlotKingDB.savedLoadouts = SlotKingDB.savedLoadouts or {}
    local key = SavedLoadouts.GetCharacterKey()
    local store = SlotKingDB.savedLoadouts[key]
    if type(store) ~= "table" then
        store = {}
        SlotKingDB.savedLoadouts[key] = store
    end
    for i = 1, SavedLoadouts.MAX_LOADOUTS do
        if type(store[i]) ~= "table" then
            store[i] = { name = DefaultName(i), slots = {} }
        else
            store[i].name = store[i].name or DefaultName(i)
            store[i].slots = CopySlots(store[i].slots or {})
        end
    end
    return store
end

function SavedLoadouts.GetStore()
    return EnsureDB()
end

function SavedLoadouts.GetSaved(index)
    index = tonumber(index)
    if not index or index < 1 or index > SavedLoadouts.MAX_LOADOUTS then
        return nil
    end
    return EnsureDB()[index]
end

function SavedLoadouts.IsValidIndex(index)
    index = tonumber(index)
    return index ~= nil and index >= 1 and index <= SavedLoadouts.MAX_LOADOUTS
end

function SavedLoadouts.GetDefaultEnchantID(slotID, state)
    local slotKey = SLOT_ID_TO_KEY[slotID]
    if not slotKey or not ns.EnchantLogic then
        return nil
    end
    state = state or (ns.MainFrame and ns.MainFrame.state) or {}
    local classFile = state.selectedClass
    if (not classFile) and ns.GearCompare and ns.GearCompare.GetActiveClassFile then
        classFile = ns.GearCompare.GetActiveClassFile(state)
    end
    local specKey = state.selectedSpec
    local sourceID = state.selectedSource or "wowtbc"
    local phaseID = state.selectedPhase or "phase1"
    local rec = ns.EnchantLogic.GetSlotRecommendation(classFile, specKey, sourceID, phaseID, slotKey)
    if not rec then
        return nil
    end
    local entry = ns.EnchantLogic.GetCatalogEntry(rec.id)
    return entry and entry.enchantId or nil
end

function SavedLoadouts.GetEnchantsForSlot(slotID, state)
    local slotKey = SLOT_ID_TO_KEY[slotID]
    local list = {}
    if not slotKey then
        return list
    end
    local catalog = ns.Data and ns.Data.Enchants
    if type(catalog) ~= "table" then
        return list
    end
    local bisID = SavedLoadouts.GetDefaultEnchantID(slotID, state)
    local seen = {}
    for catalogId, entry in pairs(catalog) do
        if type(entry) == "table" and entry.enchantId and type(entry.slots) == "table" then
            local fits = false
            for _, key in ipairs(entry.slots) do
                if key == slotKey then
                    fits = true
                    break
                end
            end
            if fits and not seen[entry.enchantId] then
                seen[entry.enchantId] = true
                list[#list + 1] = {
                    catalogId = catalogId,
                    enchantId = entry.enchantId,
                    name = entry.name or ("Enchant " .. tostring(entry.enchantId)),
                    text = entry.text,
                    isBis = bisID ~= nil and ns.EnchantLogic and ns.EnchantLogic.EnchantIdMatches(entry, bisID),
                }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.isBis ~= b.isBis then
            return a.isBis
        end
        return tostring(a.name) < tostring(b.name)
    end)
    return list
end

function SavedLoadouts.GetEnchantName(enchantID)
    if not enchantID or not ns.EnchantLogic then
        return nil
    end
    local entry = ns.EnchantLogic.GetCatalogEntryByEnchantId(enchantID)
    return entry and entry.name or ("Enchant " .. tostring(enchantID))
end

function SavedLoadouts.MakeItemLink(itemID, enchantID)
    return SavedLoadouts.ApplyEnchantToLink(nil, itemID, enchantID)
end

function SavedLoadouts:GetEditorSlot(slotID)
    return self.editor[slotID]
end

function SavedLoadouts:SetEditorSlot(slotID, itemID, itemLink, enchantID, state)
    slotID = tonumber(slotID)
    if not SLOT_ID_TO_KEY[slotID] then
        return false
    end
    if not itemID then
        self.editor[slotID] = nil
        self.dirty = true
        return true
    end
    itemID = tonumber(itemID)
    if not itemID and ns.GearCompare then
        itemID = ns.GearCompare.ParseItemID(itemLink)
    end
    if not itemID then
        return false
    end
    if enchantID == nil then
        -- Keep an already-enchanted owned item's current enchant. Unenchanted
        -- picks (BiS list, AtlasLoot, empty bags) default to the slot BiS enchant.
        local existing = itemLink and ns.EnchantLogic and ns.EnchantLogic.ParseEnchantIdFromLink(itemLink)
        if existing then
            enchantID = existing
        else
            enchantID = SavedLoadouts.GetDefaultEnchantID(slotID, state)
        end
    end
    enchantID = NormalizeEnchantID(enchantID)
    self.editor[slotID] = {
        itemID = itemID,
        enchantID = enchantID,
        itemLink = SavedLoadouts.ApplyEnchantToLink(itemLink, itemID, enchantID),
    }

    local gc = ns.GearCompare
    if gc and gc.GetItemEquipLoc then
        local equipLoc = gc.GetItemEquipLoc(itemLink or itemID)
        if slotID == 16 and equipLoc == "INVTYPE_2HWEAPON" then
            self.editor[17] = nil
        elseif slotID == 17 then
            local mh = self.editor[16]
            if mh then
                local mhLoc = gc.GetItemEquipLoc(mh.itemLink or mh.itemID)
                if mhLoc == "INVTYPE_2HWEAPON" then
                    self.editor[16] = nil
                end
            end
        end
    end
    self.dirty = true
    return true
end

function SavedLoadouts:SetEditorEnchant(slotID, enchantID)
    local entry = self.editor[slotID]
    if not entry then
        return false
    end
    enchantID = NormalizeEnchantID(enchantID)
    entry.enchantID = enchantID
    entry.itemLink = SavedLoadouts.ApplyEnchantToLink(entry.itemLink, entry.itemID, enchantID)
    self.dirty = true
    return true
end

function SavedLoadouts:SelectSlot(slotID)
    if SLOT_ID_TO_KEY[slotID] then
        self.selectedSlotID = slotID
        return true
    end
    return false
end

function SavedLoadouts:LoadEditor(index)
    index = tonumber(index) or self.activeIndex or 1
    if not SavedLoadouts.IsValidIndex(index) then
        return false
    end
    local saved = SavedLoadouts.GetSaved(index)
    self.activeIndex = index
    self.editor = CopySlots(saved and saved.slots)
    self.editorName = (saved and saved.name) or DefaultName(index)
    self.dirty = false
    Log("INFO", "Loaded editor from loadout %d (%s)", index, tostring(self.editorName))
    return true
end

function SavedLoadouts:Save(index)
    index = tonumber(index) or self.activeIndex or 1
    if not SavedLoadouts.IsValidIndex(index) then
        Log("WARN", "Save rejected: index %s exceeds max %d", tostring(index), SavedLoadouts.MAX_LOADOUTS)
        return false, "max"
    end
    local store = EnsureDB()
    local name = Trim(self.editorName or "")
    if name == "" then
        name = DefaultName(index)
    end
    store[index] = {
        name = name,
        slots = CopySlots(self.editor),
    }
    self.activeIndex = index
    self.editorName = name
    self.dirty = false
    Log("INFO", "Saved loadout %d (%s)", index, name)
    return true
end

function SavedLoadouts:Rename(index, newName)
    index = tonumber(index) or self.activeIndex or 1
    if not SavedLoadouts.IsValidIndex(index) then
        return false
    end
    newName = Trim(newName or "")
    if newName == "" then
        newName = DefaultName(index)
    end
    if #newName > 32 then
        newName = string.sub(newName, 1, 32)
    end
    local store = EnsureDB()
    store[index].name = newName
    if self.activeIndex == index then
        self.editorName = newName
    end
    Log("INFO", "Renamed loadout %d to %s", index, newName)
    return true, newName
end

function SavedLoadouts:Clear(index)
    index = tonumber(index) or self.activeIndex or 1
    if not SavedLoadouts.IsValidIndex(index) then
        return false
    end
    local store = EnsureDB()
    store[index] = { name = DefaultName(index), slots = {} }
    if self.activeIndex == index then
        self.editor = {}
        self.editorName = DefaultName(index)
        self.dirty = false
    end
    Log("INFO", "Cleared loadout %d", index)
    return true
end

function SavedLoadouts:LoadIntoGearCompare(index)
    index = tonumber(index) or self.activeIndex or 1
    local gc = ns.GearCompare
    if not gc then
        return false
    end
    local sourceSlots
    if index == self.activeIndex then
        sourceSlots = self.editor
    else
        local saved = SavedLoadouts.GetSaved(index)
        sourceSlots = saved and saved.slots or {}
    end
    gc:ResetToEquipped()
    for _, slotID in ipairs(COMPARE_SLOT_IDS) do
        local entry = sourceSlots[slotID] or sourceSlots[tostring(slotID)]
        if entry and entry.itemID then
            local normalized = CopySlot(entry)
            local link = SavedLoadouts.ApplyEnchantToLink(normalized.itemLink, normalized.itemID, normalized.enchantID)
            gc:SetSlotItem(slotID, normalized.itemID, link, "LOADOUT")
        end
    end
    Log("INFO", "Loaded loadout %d into Gear Compare", index)
    return true
end

function SavedLoadouts.FindLoadoutsForItem(itemID)
    itemID = tonumber(itemID)
    local hits = {}
    if not itemID then
        return hits
    end
    local store = EnsureDB()
    for i = 1, SavedLoadouts.MAX_LOADOUTS do
        local saved = store[i]
        local slots = saved and saved.slots
        if type(slots) == "table" then
            for _, slotID in ipairs(COMPARE_SLOT_IDS) do
                local entry = slots[slotID] or slots[tostring(slotID)]
                if entry and tonumber(entry.itemID) == itemID then
                    hits[#hits + 1] = i
                    break
                end
            end
        end
    end
    return hits
end

function SavedLoadouts.FormatLoadoutList(indices)
    if type(indices) ~= "table" or #indices == 0 then
        return ""
    end
    if #indices == 1 then
        return "Loadout " .. tostring(indices[1])
    end
    local parts = {}
    for i, n in ipairs(indices) do
        if i == 1 then
            parts[#parts + 1] = "Loadout " .. tostring(n)
        else
            parts[#parts + 1] = tostring(n)
        end
    end
    if #indices == 2 then
        return parts[1] .. " & " .. parts[2]
    end
    local last = table.remove(parts)
    return table.concat(parts, ", ") .. " & " .. last
end

function SavedLoadouts.AlertMessage(indices)
    local label = SavedLoadouts.FormatLoadoutList(indices)
    if label == "" then
        return nil
    end
    return "This item is on " .. label .. ", roll need for it!"
end

function SavedLoadouts.GetAlertEnabled()
    SlotKingDB = SlotKingDB or {}
    if SlotKingDB.lootAlertEnabled == nil then
        return true
    end
    return SlotKingDB.lootAlertEnabled == true
end

function SavedLoadouts.SetAlertEnabled(enabled)
    SlotKingDB = SlotKingDB or {}
    SlotKingDB.lootAlertEnabled = enabled and true or false
    return SlotKingDB.lootAlertEnabled
end

function SavedLoadouts.GetAlertSoundEnabled()
    SlotKingDB = SlotKingDB or {}
    if SlotKingDB.lootAlertSound == nil then
        return true
    end
    return SlotKingDB.lootAlertSound == true
end

function SavedLoadouts.SetAlertSoundEnabled(enabled)
    SlotKingDB = SlotKingDB or {}
    SlotKingDB.lootAlertSound = enabled and true or false
    return SlotKingDB.lootAlertSound
end

function SavedLoadouts:EnsureEditor()
    if not self._editorReady then
        self:LoadEditor(self.activeIndex or 1)
        self._editorReady = true
    end
end
