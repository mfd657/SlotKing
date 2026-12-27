-- Gear Compare: virtual loadout, bag/bank scans, slot matching, AtlasLoot search, and stat math.
local _, ns = ...

local GearCompare = {
    loadout = {},
    selectedSlotID = 1,
    bagItems = {},
    bankOpen = false,
    atlasIndex = nil,
    atlasDetected = false,
    initialized = false,
}
ns.GearCompare = GearCompare

local COMPARE_SLOT_IDS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
GearCompare.COMPARE_SLOT_IDS = COMPARE_SLOT_IDS

local SLOT_ID_TO_KEY = {
    [1] = "HEAD", [2] = "NECK", [3] = "SHOULDER", [15] = "BACK", [5] = "CHEST",
    [9] = "WRIST", [10] = "HANDS", [6] = "WAIST", [7] = "LEGS", [8] = "FEET",
    [11] = "FINGER", [12] = "FINGER", [13] = "TRINKET", [14] = "TRINKET",
    [16] = "MAINHAND", [17] = "OFFHAND", [18] = "RANGED",
}
GearCompare.SLOT_ID_TO_KEY = SLOT_ID_TO_KEY

local SLOT_EQUIP_LOCS = {
    [1] = { INVTYPE_HEAD = true },
    [2] = { INVTYPE_NECK = true },
    [3] = { INVTYPE_SHOULDER = true },
    [15] = { INVTYPE_CLOAK = true },
    [5] = { INVTYPE_CHEST = true, INVTYPE_ROBE = true },
    [9] = { INVTYPE_WRIST = true },
    [10] = { INVTYPE_HAND = true },
    [6] = { INVTYPE_WAIST = true },
    [7] = { INVTYPE_LEGS = true },
    [8] = { INVTYPE_FEET = true },
    [11] = { INVTYPE_FINGER = true },
    [12] = { INVTYPE_FINGER = true },
    [13] = { INVTYPE_TRINKET = true },
    [14] = { INVTYPE_TRINKET = true },
    [16] = {
        INVTYPE_WEAPON = true,
        INVTYPE_2HWEAPON = true,
        INVTYPE_WEAPONMAINHAND = true,
    },
    [17] = {
        INVTYPE_WEAPON = true,
        INVTYPE_WEAPONOFFHAND = true,
        INVTYPE_SHIELD = true,
        INVTYPE_HOLDABLE = true,
    },
    [18] = {
        INVTYPE_RANGED = true,
        INVTYPE_RANGEDRIGHT = true,
        INVTYPE_THROWN = true,
        INVTYPE_RELIC = true,
    },
}

local STAT_DEFS = {
    { key = "STRENGTH", label = "Strength" },
    { key = "AGILITY", label = "Agility" },
    { key = "STAMINA", label = "Stamina" },
    { key = "INTELLECT", label = "Intellect" },
    { key = "SPIRIT", label = "Spirit" },
    { key = "ARMOR", label = "Armor" },
    { key = "ATTACK_POWER", label = "Attack Power" },
    { key = "RANGED_ATTACK_POWER", label = "Ranged Attack Power" },
    { key = "SPELL_POWER", label = "Spell Power" },
    { key = "HEALING", label = "Healing Power" },
    { key = "HIT", label = "Hit", percent = true },
    { key = "CRIT", label = "Crit", percent = true },
    { key = "SPELL_HIT", label = "Spell Hit", percent = true },
    { key = "SPELL_CRIT", label = "Spell Crit", percent = true },
    { key = "HASTE", label = "Haste", percent = true },
    { key = "DEFENSE", label = "Defense" },
    { key = "DODGE", label = "Dodge", percent = true },
    { key = "PARRY", label = "Parry", percent = true },
    { key = "BLOCK", label = "Block" },
    { key = "BLOCK_VALUE", label = "Block Value" },
    { key = "MP5", label = "MP5" },
    { key = "HP5", label = "HP5" },
    { key = "ARMOR_PEN", label = "Armor Penetration" },
    { key = "WEAPON_SKILL", label = "Weapon Skill" },
    { key = "WEAPON_DPS", label = "Weapon DPS", decimal = true },
    { key = "WEAPON_SPEED", label = "Weapon Speed", decimal = true },
    { key = "FIRE_RES", label = "Fire Resistance" },
    { key = "NATURE_RES", label = "Nature Resistance" },
    { key = "FROST_RES", label = "Frost Resistance" },
    { key = "SHADOW_RES", label = "Shadow Resistance" },
    { key = "ARCANE_RES", label = "Arcane Resistance" },
}
GearCompare.STAT_DEFS = STAT_DEFS

local GETITEMSTATS_MAP = {
    ITEM_MOD_STRENGTH_SHORT = "STRENGTH",
    ITEM_MOD_STRENGTH = "STRENGTH",
    ITEM_MOD_AGILITY_SHORT = "AGILITY",
    ITEM_MOD_AGILITY = "AGILITY",
    ITEM_MOD_STAMINA_SHORT = "STAMINA",
    ITEM_MOD_STAMINA = "STAMINA",
    ITEM_MOD_INTELLECT_SHORT = "INTELLECT",
    ITEM_MOD_INTELLECT = "INTELLECT",
    ITEM_MOD_SPIRIT_SHORT = "SPIRIT",
    ITEM_MOD_SPIRIT = "SPIRIT",
    RESISTANCE0_NAME = "ARMOR",
    ARMOR = "ARMOR",
    ITEM_MOD_ATTACK_POWER_SHORT = "ATTACK_POWER",
    ITEM_MOD_ATTACK_POWER = "ATTACK_POWER",
    ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RANGED_ATTACK_POWER",
    ITEM_MOD_SPELL_POWER_SHORT = "SPELL_POWER",
    ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SPELL_POWER",
    ITEM_MOD_SPELL_DAMAGE_DONE = "SPELL_POWER",
    ITEM_MOD_SPELL_HEALING_DONE_SHORT = "HEALING",
    ITEM_MOD_SPELL_HEALING_DONE = "HEALING",
    ITEM_MOD_HIT_RATING_SHORT = "HIT",
    ITEM_MOD_HIT_SPELL_RATING_SHORT = "SPELL_HIT",
    ITEM_MOD_CRIT_RATING_SHORT = "CRIT",
    ITEM_MOD_CRIT_SPELL_RATING_SHORT = "SPELL_CRIT",
    ITEM_MOD_HASTE_RATING_SHORT = "HASTE",
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEFENSE",
    ITEM_MOD_DODGE_RATING_SHORT = "DODGE",
    ITEM_MOD_PARRY_RATING_SHORT = "PARRY",
    ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK",
    ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCK_VALUE",
    ITEM_MOD_MANA_REGENERATION_SHORT = "MP5",
    ITEM_MOD_MANA_REGENERATION = "MP5",
    ITEM_MOD_HEALTH_REGENERATION_SHORT = "HP5",
    ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT = "ARMOR_PEN",
    ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "ATTACK_POWER",
    RESISTANCE2_NAME = "FIRE_RES",
    RESISTANCE3_NAME = "NATURE_RES",
    RESISTANCE4_NAME = "FROST_RES",
    RESISTANCE5_NAME = "SHADOW_RES",
    RESISTANCE6_NAME = "ARCANE_RES",
}

local function Log(level, fmt, ...)
    if ns.Debug then
        ns.Debug:Log(level, "GearCompare", fmt, ...)
    end
end

local function Trim(s)
    if type(s) ~= "string" then
        return ""
    end
    if strtrim then
        return strtrim(s)
    end
    return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function Lower(s)
    return string.lower(tostring(s or ""))
end

function GearCompare.ParseItemID(item)
    if type(item) == "number" then
        return item
    end
    if type(item) ~= "string" or item == "" then
        return nil
    end
    local id = string.match(item, "item:(%-?%d+)")
    return id and tonumber(id) or tonumber(item)
end

function GearCompare.GetCharacterKey()
    local name = (UnitName and UnitName("player")) or "Unknown"
    local realm = (GetRealmName and GetRealmName()) or "Unknown"
    return tostring(name) .. "-" .. tostring(realm)
end

local function ContainerNumSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        local n = C_Container.GetContainerNumSlots(bag)
        if n then
            return n
        end
    end
    if GetContainerNumSlots then
        return GetContainerNumSlots(bag) or 0
    end
    return 0
end

local function ContainerItemLink(bag, slot)
    if C_Container and C_Container.GetContainerItemLink then
        local link = C_Container.GetContainerItemLink(bag, slot)
        if link then
            return link
        end
    end
    if GetContainerItemLink then
        local link = GetContainerItemLink(bag, slot)
        if link then
            return link
        end
    end
    return nil
end

local function ContainerItemID(bag, slot)
    if C_Container and C_Container.GetContainerItemID then
        local id = C_Container.GetContainerItemID(bag, slot)
        if id then
            return id
        end
    end
    if GetContainerItemID then
        local id = GetContainerItemID(bag, slot)
        if id then
            return id
        end
    end
    return GearCompare.ParseItemID(ContainerItemLink(bag, slot))
end

function GearCompare.GetItemInfo(item)
    if not item then
        return nil
    end
    if C_Item and C_Item.GetItemInfo then
        local name, link, quality, ilvl, minLvl, itemType, subType, stack, equipLoc, texture = C_Item.GetItemInfo(item)
        if name then
            return name, link, quality, ilvl, itemType, subType, equipLoc, texture
        end
    end
    if GetItemInfo then
        local name, link, quality, ilvl, minLvl, itemType, subType, stack, equipLoc, texture = GetItemInfo(item)
        if name then
            return name, link, quality, ilvl, itemType, subType, equipLoc, texture
        end
    end
    return nil
end

function GearCompare.GetItemEquipLoc(item)
    if not item then
        return nil
    end
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, _, _, _, equipLoc = pcall(C_Item.GetItemInfoInstant, item)
        if ok and equipLoc and equipLoc ~= "" then
            return equipLoc
        end
    end
    local _, _, _, _, _, _, equipLoc = GearCompare.GetItemInfo(item)
    if equipLoc and equipLoc ~= "" then
        return equipLoc
    end
    local id = GearCompare.ParseItemID(item)
    local loc = id and ns.Data and ns.Data.ItemLocations and ns.Data.ItemLocations[id]
    return loc and loc.equipLoc or nil
end

function GearCompare.GetItemName(itemID)
    if not itemID then
        return nil
    end
    local name = GearCompare.GetItemInfo(itemID)
    if name then
        return name
    end
    local loc = ns.Data and ns.Data.ItemLocations and ns.Data.ItemLocations[itemID]
    if loc and loc.name then
        return loc.name
    end
    return "Item #" .. tostring(itemID)
end

function GearCompare.GetItemQuality(itemID)
    if not itemID then
        return 1
    end
    local _, _, quality = GearCompare.GetItemInfo(itemID)
    if quality then
        return quality
    end
    local loc = ns.Data and ns.Data.ItemLocations and ns.Data.ItemLocations[itemID]
    return (loc and loc.quality) or 1
end

function GearCompare.GetItemIcon(itemID)
    if not itemID then
        return "Interface\\Icons\\INV_Misc_QuestionMark"
    end
    local _, _, _, _, _, _, _, texture = GearCompare.GetItemInfo(itemID)
    if texture then
        return texture
    end
    if C_Item and C_Item.GetItemIconByID then
        local icon = C_Item.GetItemIconByID(itemID)
        if icon then
            return icon
        end
    end
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, _, _, _, _, icon = pcall(C_Item.GetItemInfoInstant, itemID)
        if ok and icon then
            return icon
        end
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end

function GearCompare.ItemFitsSlot(equipLoc, slotID)
    if not equipLoc or not slotID then
        return false
    end
    local allowed = SLOT_EQUIP_LOCS[slotID]
    return allowed and allowed[equipLoc] == true
end

function GearCompare.ItemFitsSlotID(item, slotID)
    local equipLoc = GearCompare.GetItemEquipLoc(item)
    if not equipLoc then
        return false
    end
    return GearCompare.ItemFitsSlot(equipLoc, slotID)
end

function GearCompare.GetSlotKey(slotID)
    return SLOT_ID_TO_KEY[slotID]
end

function GearCompare.GetSlotLabel(slotID, classFile)
    if slotID == 11 then
        return "Ring 1"
    end
    if slotID == 12 then
        return "Ring 2"
    end
    if slotID == 13 then
        return "Trinket 1"
    end
    if slotID == 14 then
        return "Trinket 2"
    end
    local key = SLOT_ID_TO_KEY[slotID]
    if key and ns.GetSlotLabel then
        return ns.GetSlotLabel(key, classFile)
    end
    return key or ("Slot " .. tostring(slotID))
end

local function ScanContainerRange(bagFrom, bagTo, dest)
    for bag = bagFrom, bagTo do
        local numSlots = ContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            local itemID = ContainerItemID(bag, slot)
            if itemID then
                local link = ContainerItemLink(bag, slot)
                dest[#dest + 1] = {
                    id = itemID,
                    link = link,
                    bag = bag,
                    slot = slot,
                }
            end
        end
    end
end

function GearCompare:ScanBags()
    wipe(self.bagItems)
    local maxBag = NUM_BAG_SLOTS or 4
    ScanContainerRange(0, maxBag, self.bagItems)
    return self.bagItems
end

local function BankCacheTable()
    SlotKingDB = SlotKingDB or {}
    if type(SlotKingDB.bankByChar) ~= "table" then
        SlotKingDB.bankByChar = {}
    end
    return SlotKingDB.bankByChar
end

function GearCompare:GetBankCache()
    local cache = BankCacheTable()[self.GetCharacterKey()]
    if type(cache) ~= "table" then
        return nil
    end
    return cache
end

function GearCompare:HasBankScan()
    local cache = self:GetBankCache()
    return cache and cache.scanned == true
end

function GearCompare:GetBankItems()
    local cache = self:GetBankCache()
    if cache and type(cache.items) == "table" then
        return cache.items
    end
    return {}
end

function GearCompare:ScanBank()
    local items = {}
    local bankBag = BANK_CONTAINER or -1
    ScanContainerRange(bankBag, bankBag, items)
    local firstBankBag = (NUM_BAG_SLOTS or 4) + 1
    local lastBankBag = (NUM_BAG_SLOTS or 4) + (NUM_BANKBAGSLOTS or 6)
    ScanContainerRange(firstBankBag, lastBankBag, items)

    local key = self.GetCharacterKey()
    BankCacheTable()[key] = {
        scanned = true,
        items = items,
    }
    self.bankOpen = true
    Log("INFO", "Bank scanned for %s: %d items", key, #items)
    return items
end

function GearCompare:OnBankOpened()
    self.bankOpen = true
    return self:ScanBank()
end

function GearCompare:OnBankClosed()
    self.bankOpen = false
end

function GearCompare:OnBankSlotsChanged()
    if self.bankOpen then
        return self:ScanBank()
    end
    return nil
end

local function CopyLoadoutEntry(itemID, itemLink, source)
    if not itemID then
        return nil
    end
    return {
        itemID = itemID,
        itemLink = itemLink,
        source = source or "VIRTUAL",
    }
end

function GearCompare:ResetToEquipped()
    wipe(self.loadout)
    for _, slotID in ipairs(COMPARE_SLOT_IDS) do
        local itemID = GetInventoryItemID and GetInventoryItemID("player", slotID)
        local link = GetInventoryItemLink and GetInventoryItemLink("player", slotID)
        if not itemID and link then
            itemID = self.ParseItemID(link)
        end
        if itemID then
            self.loadout[slotID] = CopyLoadoutEntry(itemID, link, "EQUIPPED")
        end
    end
    self.initialized = true
    return self.loadout
end

function GearCompare:EnsureLoadout()
    if not self.initialized then
        self:ResetToEquipped()
    end
end

function GearCompare:GetSlotItem(slotID)
    self:EnsureLoadout()
    return self.loadout[slotID]
end

function GearCompare:IsSlotChanged(slotID)
    local virt = self.loadout[slotID]
    local equippedID = GetInventoryItemID and GetInventoryItemID("player", slotID) or nil
    local virtID = virt and virt.itemID or nil
    return virtID ~= equippedID
end

function GearCompare:SetSlotItem(slotID, itemID, itemLink, source)
    if not SLOT_ID_TO_KEY[slotID] then
        return false
    end
    self:EnsureLoadout()
    if not itemID then
        self.loadout[slotID] = nil
        return true
    end
    itemID = tonumber(itemID) or self.ParseItemID(itemLink)
    if not itemID then
        return false
    end
    self.loadout[slotID] = CopyLoadoutEntry(itemID, itemLink, source or "VIRTUAL")

    local equipLoc = self.GetItemEquipLoc(itemLink or itemID)
    if slotID == 16 and equipLoc == "INVTYPE_2HWEAPON" then
        self.loadout[17] = nil
    elseif slotID == 17 then
        local mh = self.loadout[16]
        if mh then
            local mhLoc = self.GetItemEquipLoc(mh.itemLink or mh.itemID)
            if mhLoc == "INVTYPE_2HWEAPON" then
                self.loadout[16] = nil
            end
        end
    end
    return true
end

function GearCompare:SelectSlot(slotID)
    if SLOT_ID_TO_KEY[slotID] then
        self.selectedSlotID = slotID
        return true
    end
    return false
end

local function ItemMatchesQuery(itemID, query)
    if not query or query == "" then
        return true
    end
    local q = Lower(query)
    if tostring(itemID) == q or string.find(tostring(itemID), q, 1, true) then
        return true
    end
    local name = GearCompare.GetItemName(itemID)
    if name and string.find(Lower(name), q, 1, true) then
        return true
    end
    local loc = ns.Data and ns.Data.ItemLocations and ns.Data.ItemLocations[itemID]
    if loc and loc.name and string.find(Lower(loc.name), q, 1, true) then
        return true
    end
    return false
end

local function PushUnique(list, seen, entry)
    if not entry or not entry.id then
        return
    end
    local key = tostring(entry.id) .. ":" .. tostring(entry.source or "")
    if seen[key] then
        return
    end
    seen[key] = true
    list[#list + 1] = entry
end

function GearCompare:GetBiSItemsForSlot(slotID, classFile, specKey, sourceID, phaseID)
    local slotKey = SLOT_ID_TO_KEY[slotID]
    if not slotKey or not ns.PlayerState then
        return {}
    end
    local entries = ns.PlayerState:GetFilteredSlotEntries(classFile, specKey, sourceID, phaseID, slotKey) or {}
    local out = {}
    for i, entry in ipairs(entries) do
        out[#out + 1] = {
            id = entry.id,
            rank = entry.rank,
            source = "BIS",
            bisIndex = i,
            faction = entry.faction,
        }
    end
    return out
end

function GearCompare:FilterOwnedItems(items, slotID, sourceTag)
    local out = {}
    for _, item in ipairs(items or {}) do
        if item.id and self.ItemFitsSlotID(item.link or item.id, slotID) then
            out[#out + 1] = {
                id = item.id,
                link = item.link,
                source = sourceTag,
                bag = item.bag,
                slot = item.slot,
            }
        end
    end
    return out
end

-- AtlasLoot adapters -------------------------------------------------------

local function IsAtlasLootPresent()
    if _G.AtlasLoot or _G.AtlasLootClassic or _G.AtlasLoot_Data or _G.AtlasLootItems then
        return true
    end
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local names = { "AtlasLoot", "AtlasLootClassic", "AtlasLootClassic_DungeonsAndRaids" }
        for _, name in ipairs(names) do
            local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, name)
            if ok and loaded then
                return true
            end
        end
    elseif IsAddOnLoaded then
        local names = { "AtlasLoot", "AtlasLootClassic" }
        for _, name in ipairs(names) do
            local ok, loaded = pcall(IsAddOnLoaded, name)
            if ok and loaded then
                return true
            end
        end
    end
    return false
end

local function ConsiderAtlasRow(tbl, seen, out)
    if type(tbl) ~= "table" then
        return
    end
    local a, b = tbl[1], tbl[2]
    -- AtlasLoot Classic / Forever: { slotIndex, itemID, ... }
    if type(a) == "number" and type(b) == "number" and a >= 1 and a <= 40 and b > 40 then
        if not seen[b] then
            seen[b] = true
            out[#out + 1] = b
        end
        return
    end
    -- Legacy AtlasLoot_Data: { itemID, "texture", "=q4=Name", ... }
    if type(a) == "number" and a > 40 and (type(b) == "string" or b == nil) then
        if not seen[a] then
            seen[a] = true
            out[#out + 1] = a
        end
    end
end

local function WalkAtlasTable(tbl, seenItems, out, visited, depth)
    if type(tbl) ~= "table" or visited[tbl] or depth > 14 then
        return
    end
    visited[tbl] = true
    ConsiderAtlasRow(tbl, seenItems, out)
    for k, v in pairs(tbl) do
        if type(v) == "table" and k ~= "__atlaslootdata" then
            WalkAtlasTable(v, seenItems, out, visited, depth + 1)
        end
    end
end

function GearCompare:BuildAtlasIndex()
    self.atlasDetected = IsAtlasLootPresent()
    local out = {}
    local seenItems = {}
    local visited = {}

    local roots = {}
    if _G.AtlasLoot then
        roots[#roots + 1] = _G.AtlasLoot.ItemDB
        roots[#roots + 1] = _G.AtlasLoot.ItemDB and _G.AtlasLoot.ItemDB.Storage
        roots[#roots + 1] = _G.AtlasLoot.Data
    end
    roots[#roots + 1] = _G.AtlasLootClassic
    roots[#roots + 1] = _G.AtlasLoot_Data
    roots[#roots + 1] = _G.AtlasLootItems

    for _, root in ipairs(roots) do
        if type(root) == "table" then
            local ok = pcall(WalkAtlasTable, root, seenItems, out, visited, 0)
            if not ok then
                Log("WARN", "AtlasLoot walk failed on a root table")
            end
        end
    end

    self.atlasIndex = out
    Log("INFO", "AtlasLoot index: detected=%s items=%d", tostring(self.atlasDetected), #out)
    return out
end

function GearCompare:IsAtlasLootDetected()
    if self.atlasIndex == nil then
        self:BuildAtlasIndex()
    end
    return self.atlasDetected
end

function GearCompare:SearchAtlasLoot(query, slotID, limit)
    query = Trim(query or "")
    if query == "" then
        return {}
    end
    if self.atlasIndex == nil then
        self:BuildAtlasIndex()
    end
    if not self.atlasDetected then
        return {}
    end
    limit = limit or 40
    local matched = {}
    local unmatchedSlot = {}
    for _, itemID in ipairs(self.atlasIndex) do
        if ItemMatchesQuery(itemID, query) then
            local entry = { id = itemID, source = "ATLASLOOT" }
            if not slotID or self.ItemFitsSlotID(itemID, slotID) then
                matched[#matched + 1] = entry
            else
                unmatchedSlot[#unmatchedSlot + 1] = entry
            end
            if #matched >= limit then
                break
            end
        end
    end
    -- Prefer slot-matched items; fill remaining slots with other name hits.
    if #matched < limit then
        for _, entry in ipairs(unmatchedSlot) do
            matched[#matched + 1] = entry
            if #matched >= limit then
                break
            end
        end
    end
    return matched
end

function GearCompare:GetPickerGroups(slotID, query, state)
    slotID = slotID or self.selectedSlotID or 1
    query = Trim(query or "")
    state = state or (ns.MainFrame and ns.MainFrame.state) or {}
    self:ScanBags()

    local groups = {}
    local seen = {}

    local equippedID = GetInventoryItemID and GetInventoryItemID("player", slotID)
    local equippedLink = GetInventoryItemLink and GetInventoryItemLink("player", slotID)
    if equippedID and ItemMatchesQuery(equippedID, query) then
        groups[#groups + 1] = {
            key = "EQUIPPED",
            label = "Equipped",
            items = {
                { id = equippedID, link = equippedLink, source = "EQUIPPED" },
            },
        }
        seen[tostring(equippedID) .. ":EQUIPPED"] = true
    end

    local bisItems = {}
    for _, entry in ipairs(self:GetBiSItemsForSlot(slotID, state.selectedClass, state.selectedSpec, state.selectedSource, state.selectedPhase)) do
        if ItemMatchesQuery(entry.id, query) then
            PushUnique(bisItems, seen, entry)
        end
    end
    if #bisItems > 0 then
        groups[#groups + 1] = { key = "BIS", label = "BiS List Items", items = bisItems }
    end

    local bagItems = {}
    for _, entry in ipairs(self:FilterOwnedItems(self.bagItems, slotID, "BAGS")) do
        if ItemMatchesQuery(entry.id, query) then
            PushUnique(bagItems, seen, entry)
        end
    end
    if #bagItems > 0 then
        groups[#groups + 1] = { key = "BAGS", label = "Bags", items = bagItems }
    end

    local bankHint = nil
    if not self:HasBankScan() then
        bankHint = "Open your bank once to scan bank items"
        groups[#groups + 1] = { key = "BANK", label = "Bank", items = {}, hint = bankHint }
    else
        local bankItems = {}
        for _, entry in ipairs(self:FilterOwnedItems(self:GetBankItems(), slotID, "BANK")) do
            if ItemMatchesQuery(entry.id, query) then
                PushUnique(bankItems, seen, entry)
            end
        end
        groups[#groups + 1] = { key = "BANK", label = "Bank", items = bankItems }
    end

    local atlasStatus = nil
    if not self:IsAtlasLootDetected() then
        atlasStatus = "AtlasLoot not detected"
    end
    if query ~= "" then
        local atlasItems = self:SearchAtlasLoot(query, slotID, 40)
        if #atlasItems > 0 then
            groups[#groups + 1] = { key = "ATLASLOOT", label = "AtlasLoot", items = atlasItems }
        elseif self.atlasDetected then
            groups[#groups + 1] = { key = "ATLASLOOT", label = "AtlasLoot", items = {}, hint = "No AtlasLoot matches for this search" }
        end
    end

    return groups, {
        bankHint = bankHint,
        atlasStatus = atlasStatus,
        bankScanned = self:HasBankScan(),
        atlasDetected = self.atlasDetected,
    }
end

-- Stat parsing -------------------------------------------------------------

local function AddStat(stats, key, value)
    if not key or not value or value == 0 then
        return
    end
    stats[key] = (stats[key] or 0) + value
end

local function StripColors(text)
    if type(text) ~= "string" then
        return ""
    end
    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|r", "")
    text = string.gsub(text, "|T.-|t", "")
    return Trim(text)
end

function GearCompare.ParseTooltipLine(line)
    local text = StripColors(line)
    if text == "" then
        return nil
    end
    local n, rest

    n = string.match(text, "^%+(%d+) Strength$")
    if n then return "STRENGTH", tonumber(n) end
    n = string.match(text, "^%+(%d+) Agility$")
    if n then return "AGILITY", tonumber(n) end
    n = string.match(text, "^%+(%d+) Stamina$")
    if n then return "STAMINA", tonumber(n) end
    n = string.match(text, "^%+(%d+) Intellect$")
    if n then return "INTELLECT", tonumber(n) end
    n = string.match(text, "^%+(%d+) Spirit$")
    if n then return "SPIRIT", tonumber(n) end

    n = string.match(text, "^(%d+) Armor$")
    if n then return "ARMOR", tonumber(n) end

    n = string.match(text, "chance to hit by (%d+)%%")
    if n and not string.find(text, "spell", 1, true) then
        return "HIT", tonumber(n)
    end
    n = string.match(text, "chance to hit with spells by (%d+)%%")
    if n then return "SPELL_HIT", tonumber(n) end
    n = string.match(text, "critical strike with spells by (%d+)%%")
    if n then return "SPELL_CRIT", tonumber(n) end
    n = string.match(text, "critical strike by (%d+)%%")
    if n then return "CRIT", tonumber(n) end

    n = string.match(text, "%+(%d+) Attack Power")
    if n and not string.find(Lower(text), "ranged", 1, true) then
        return "ATTACK_POWER", tonumber(n)
    end
    n = string.match(text, "%+(%d+) ranged Attack Power")
    if n then return "RANGED_ATTACK_POWER", tonumber(n) end

    n = string.match(text, "magical spells and effects by up to (%d+)")
    if n then return "SPELL_POWER", tonumber(n) end
    n = string.match(text, "damage and healing done by magical spells and effects by up to (%d+)")
    if n then return "SPELL_POWER", tonumber(n) end
    n = string.match(text, "healing done by spells and effects by up to (%d+)")
    if n then return "HEALING", tonumber(n) end
    n = string.match(text, "Increases healing done by up to (%d+)")
    if n then return "HEALING", tonumber(n) end
    n = string.match(text, "%+(%d+) Spell Power")
    if n then return "SPELL_POWER", tonumber(n) end
    n = string.match(text, "%+(%d+) Healing")
    if n then return "HEALING", tonumber(n) end

    n = string.match(text, "Restores (%d+) mana per 5 sec")
    if n then return "MP5", tonumber(n) end
    n = string.match(text, "(%d+) mana per 5 sec")
    if n then return "MP5", tonumber(n) end
    n = string.match(text, "Restores (%d+) health per 5 sec")
    if n then return "HP5", tonumber(n) end

    n = string.match(text, "Increased Defense %+(%d+)")
    if n then return "DEFENSE", tonumber(n) end
    n = string.match(text, "%+(%d+) Defense")
    if n then return "DEFENSE", tonumber(n) end
    n = string.match(text, "Defense %+(%d+)")
    if n then return "DEFENSE", tonumber(n) end

    n = string.match(text, "chance to dodge an attack by (%d+)%%")
    if n then return "DODGE", tonumber(n) end
    n = string.match(text, "chance to parry an attack by (%d+)%%")
    if n then return "PARRY", tonumber(n) end
    n = string.match(text, "%+(%d+) Block Value")
    if n then return "BLOCK_VALUE", tonumber(n) end
    n = string.match(text, "(%d+) Block$")
    if n then return "BLOCK", tonumber(n) end

    n = string.match(text, "ignore (%d+) of .* armor")
    if n then return "ARMOR_PEN", tonumber(n) end
    n = string.match(text, "%+(%d+) Armor Penetration")
    if n then return "ARMOR_PEN", tonumber(n) end

    n, rest = string.match(text, "Increased (.+) %+(%d+)")
    if n and rest and not string.find(n, "Defense", 1, true) then
        return "WEAPON_SKILL", tonumber(rest)
    end
    n, rest = string.match(text, "%+(%d+) (.+) Skill")
    if n then return "WEAPON_SKILL", tonumber(n) end

    n = string.match(text, "%(([%d%.]+) damage per second%)")
    if n then return "WEAPON_DPS", tonumber(n) end
    n = string.match(text, "^Speed (%d+%.?%d*)$")
    if n then return "WEAPON_SPEED", tonumber(n) end

    n = string.match(text, "%+(%d+) Fire Resistance")
    if n then return "FIRE_RES", tonumber(n) end
    n = string.match(text, "%+(%d+) Nature Resistance")
    if n then return "NATURE_RES", tonumber(n) end
    n = string.match(text, "%+(%d+) Frost Resistance")
    if n then return "FROST_RES", tonumber(n) end
    n = string.match(text, "%+(%d+) Shadow Resistance")
    if n then return "SHADOW_RES", tonumber(n) end
    n = string.match(text, "%+(%d+) Arcane Resistance")
    if n then return "ARCANE_RES", tonumber(n) end

    n = string.match(text, "Improves your chance to hit by (%d+)%%")
    if n then return "HIT", tonumber(n) end

    return nil
end

function GearCompare.ParseTooltipLines(lines)
    local stats = {}
    if type(lines) ~= "table" then
        return stats
    end
    for _, line in ipairs(lines) do
        local key, value = GearCompare.ParseTooltipLine(line)
        if key and value then
            -- Weapon DPS/speed should replace rather than stack from duplicate lines
            if key == "WEAPON_DPS" or key == "WEAPON_SPEED" then
                stats[key] = value
            else
                AddStat(stats, key, value)
            end
        end
    end
    return stats
end

local scanTooltip = nil

local function EnsureScanTooltip()
    if scanTooltip then
        return scanTooltip
    end
    if not CreateFrame then
        return nil
    end
    local ok, tip = pcall(CreateFrame, "GameTooltip", "SlotKingScanTooltip", UIParent, "GameTooltipTemplate")
    if not ok or not tip then
        ok, tip = pcall(CreateFrame, "GameTooltip", "SlotKingScanTooltip", nil, "GameTooltipTemplate")
    end
    if not ok or not tip then
        return nil
    end
    scanTooltip = tip
    if tip.SetOwner and UIParent then
        pcall(tip.SetOwner, tip, UIParent, "ANCHOR_NONE")
    end
    return scanTooltip
end

function GearCompare.ScanTooltipStats(item)
    local tip = EnsureScanTooltip()
    if not tip then
        return {}
    end
    pcall(function()
        if tip.ClearLines then tip:ClearLines() end
        if tip.SetOwner and UIParent then tip:SetOwner(UIParent, "ANCHOR_NONE") end
        if type(item) == "string" and tip.SetHyperlink then
            tip:SetHyperlink(item)
        elseif tip.SetItemByID then
            tip:SetItemByID(GearCompare.ParseItemID(item) or item)
        elseif type(item) == "string" and tip.SetHyperlink then
            tip:SetHyperlink(item)
        end
    end)

    local lines = {}
    local count = 0
    if tip.NumLines then
        count = tip:NumLines() or 0
    end
    for i = 1, count do
        local fs = _G["SlotKingScanTooltipTextLeft" .. i]
        local text = fs and fs.GetText and fs:GetText()
        if text then
            lines[#lines + 1] = text
        end
        local fsR = _G["SlotKingScanTooltipTextRight" .. i]
        local textR = fsR and fsR.GetText and fsR:GetText()
        if textR then
            lines[#lines + 1] = textR
        end
    end
    if tip.Hide then
        pcall(tip.Hide, tip)
    end
    return GearCompare.ParseTooltipLines(lines)
end

local function CollectGetItemStats(item)
    local collected = {}
    local raw = nil
    if GetItemStats then
        local dest = {}
        local ok, result = pcall(GetItemStats, item, dest)
        if ok then
            if type(result) == "table" then
                raw = result
            else
                raw = dest
            end
        end
    end
    if (not raw or not next(raw)) and C_Item and C_Item.GetItemStats then
        local ok, result = pcall(C_Item.GetItemStats, item)
        if ok and type(result) == "table" then
            raw = result
        end
    end
    if type(raw) ~= "table" then
        return collected
    end
    for statKey, value in pairs(raw) do
        local mapped = GETITEMSTATS_MAP[statKey]
        if mapped and type(value) == "number" then
            AddStat(collected, mapped, value)
        end
    end
    return collected
end

function GearCompare.GetItemStatsTable(itemID, itemLink)
    local item = itemLink or itemID
    if not item then
        return {}, false
    end
    local stats = CollectGetItemStats(item)
    local tipStats = GearCompare.ScanTooltipStats(item)
    for key, value in pairs(tipStats) do
        if stats[key] == nil then
            stats[key] = value
        end
    end
    local cached = GearCompare.GetItemInfo(item) ~= nil
    if not cached and itemID then
        cached = GearCompare.GetItemInfo(itemID) ~= nil
    end
    return stats, cached
end

local function SumLoadout(loadout)
    local totals = {}
    local pending = false
    for _, slotID in ipairs(COMPARE_SLOT_IDS) do
        local entry = loadout and loadout[slotID]
        if entry and entry.itemID then
            local stats, cached = GearCompare.GetItemStatsTable(entry.itemID, entry.itemLink)
            if not cached then
                pending = true
            end
            for key, value in pairs(stats) do
                AddStat(totals, key, value)
            end
        end
    end
    return totals, pending
end

function GearCompare:GetEquippedLoadout()
    local loadout = {}
    for _, slotID in ipairs(COMPARE_SLOT_IDS) do
        local itemID = GetInventoryItemID and GetInventoryItemID("player", slotID)
        local link = GetInventoryItemLink and GetInventoryItemLink("player", slotID)
        if not itemID and link then
            itemID = self.ParseItemID(link)
        end
        if itemID then
            loadout[slotID] = CopyLoadoutEntry(itemID, link, "EQUIPPED")
        end
    end
    return loadout
end

function GearCompare:GetStatComparison()
    self:EnsureLoadout()
    local compareTotals, pendingA = SumLoadout(self.loadout)
    local equippedTotals, pendingB = SumLoadout(self:GetEquippedLoadout())
    local lines = {}
    for _, def in ipairs(STAT_DEFS) do
        local value = compareTotals[def.key] or 0
        local equipped = equippedTotals[def.key] or 0
        local delta = value - equipped
        if value ~= 0 or equipped ~= 0 or delta ~= 0 then
            lines[#lines + 1] = {
                key = def.key,
                label = def.label,
                value = value,
                equipped = equipped,
                delta = delta,
                percent = def.percent,
                decimal = def.decimal,
            }
        end
    end
    return {
        compare = compareTotals,
        equipped = equippedTotals,
        lines = lines,
        pending = pendingA or pendingB,
    }
end

function GearCompare.FormatStatValue(line, field)
    local value = line[field or "value"] or 0
    if line.decimal then
        return string.format("%.1f", value)
    end
    if line.percent then
        return string.format("%d%%", value)
    end
    if math.floor(value) == value then
        return tostring(value)
    end
    return string.format("%.1f", value)
end

function GearCompare.FormatStatDelta(line)
    local delta = line.delta or 0
    if delta == 0 then
        return "0"
    end
    local sign = delta > 0 and "+" or ""
    if line.decimal then
        return sign .. string.format("%.1f", delta)
    end
    if line.percent then
        return sign .. string.format("%d%%", delta)
    end
    if math.floor(delta) == delta then
        return sign .. tostring(delta)
    end
    return sign .. string.format("%.1f", delta)
end

function GearCompare:RequestItemLoad(itemID)
    if not itemID or not Item or not Item.CreateFromItemID then
        return
    end
    local item = Item:CreateFromItemID(itemID)
    if item and item.ContinueOnItemLoad then
        item:ContinueOnItemLoad(function()
            if self.onItemLoaded then
                self.onItemLoaded(itemID)
            end
        end)
    end
end
