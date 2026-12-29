-- Gear Compare: virtual loadout, bag/bank scans, slot matching, AtlasLoot search, and stat math.
local _, ns = ...

local GearCompare = {
    loadout = {},
    selectedSlotID = 1,
    bagItems = {},
    bankOpen = false,
    atlasIndex = nil,
    atlasDetected = false,
    atlasIndexBuilding = false,
    atlasMeta = {},
    itemMetaCache = {},
    itemClassRestrictions = {},
    searchResults = {},
    searchPending = false,
    submittedQuery = "",
    initialized = false,
}
ns.GearCompare = GearCompare

GearCompare.SEARCH_MIN_CHARS = 2
GearCompare.SEARCH_PAGE_SIZE = 15
GearCompare.ATLAS_FRAME_BUDGET = 80
GearCompare.ATLAS_FRAME_MS = 4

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

-- Classic / Forever level-60 armor: highest wearable armor subclass per class.
-- 1 Cloth, 2 Leather, 3 Mail, 4 Plate. Miscellaneous (cloaks/jewelry) is unrestricted.
local CLASS_MAX_ARMOR = {
    MAGE = 1, PRIEST = 1, WARLOCK = 1,
    DRUID = 2, ROGUE = 2,
    HUNTER = 3, SHAMAN = 3,
    PALADIN = 4, WARRIOR = 4,
}

local CLASS_CAN_SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local CLASS_DUAL_WIELD = { WARRIOR = true, HUNTER = true, ROGUE = true, SHAMAN = true }
local CLASS_RELIC_SUBCLASS = {
    PALADIN = 7, -- Librams
    DRUID = 8,   -- Idols
    SHAMAN = 9,  -- Totems
}
local CLASS_RELIC_NAME = {
    PALADIN = "Librams",
    DRUID = "Idols",
    SHAMAN = "Totems",
}

-- Weapon subclass IDs from GetItemInfoInstant (classID 2).
local WEAPON_SUBCLASS = {
    AXE1H = 0, AXE2H = 1, BOW = 2, GUN = 3, MACE1H = 4, MACE2H = 5,
    POLEARM = 6, SWORD1H = 7, SWORD2H = 8, STAFF = 10, FIST = 13,
    DAGGER = 15, THROWN = 16, CROSSBOW = 18, WAND = 19, FISHING = 20,
}

local CLASS_WEAPONS = {
    WARRIOR = {
        [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true,
        [6] = true, [7] = true, [8] = true, [10] = true, [13] = true, [15] = true,
        [16] = true, [18] = true,
    },
    PALADIN = {
        [0] = true, [1] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true,
    },
    HUNTER = {
        [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true,
        [6] = true, [7] = true, [8] = true, [10] = true, [13] = true, [15] = true,
        [16] = true, [18] = true,
    },
    ROGUE = {
        [0] = true, [2] = true, [3] = true, [4] = true, [7] = true, [13] = true,
        [15] = true, [16] = true, [18] = true,
    },
    PRIEST = { [4] = true, [10] = true, [15] = true, [19] = true },
    SHAMAN = {
        [0] = true, [1] = true, [4] = true, [5] = true, [10] = true, [13] = true, [15] = true,
    },
    MAGE = { [7] = true, [10] = true, [15] = true, [19] = true },
    WARLOCK = { [7] = true, [10] = true, [15] = true, [19] = true },
    DRUID = { [4] = true, [5] = true, [6] = true, [10] = true, [13] = true, [15] = true },
}

local WEAPON_SUBTYPE_TO_ID = {
    ["One-Handed Axes"] = 0, ["Two-Handed Axes"] = 1, ["Bows"] = 2, ["Guns"] = 3,
    ["One-Handed Maces"] = 4, ["Two-Handed Maces"] = 5, ["Polearms"] = 6,
    ["One-Handed Swords"] = 7, ["Two-Handed Swords"] = 8, ["Staves"] = 10,
    ["Fist Weapons"] = 13, ["Daggers"] = 15, ["Thrown"] = 16, ["Crossbows"] = 18,
    ["Wands"] = 19, ["Fishing Poles"] = 20,
}

local ARMOR_SUBTYPE_TO_ID = {
    ["Miscellaneous"] = 0, ["Cloth"] = 1, ["Leather"] = 2, ["Mail"] = 3, ["Plate"] = 4,
    ["Shields"] = 6, ["Librams"] = 7, ["Idols"] = 8, ["Totems"] = 9,
}

local CLASS_KEY_ALIASES = {
    WARRIOR = "WARRIOR", Warrior = "WARRIOR",
    PALADIN = "PALADIN", Paladin = "PALADIN",
    HUNTER = "HUNTER", Hunter = "HUNTER",
    ROGUE = "ROGUE", Rogue = "ROGUE",
    PRIEST = "PRIEST", Priest = "PRIEST",
    SHAMAN = "SHAMAN", Shaman = "SHAMAN",
    MAGE = "MAGE", Mage = "MAGE",
    WARLOCK = "WARLOCK", Warlock = "WARLOCK",
    DRUID = "DRUID", Druid = "DRUID",
}

local STAT_DEFS = {
    { key = "STRENGTH", label = "Strength" },
    { key = "AGILITY", label = "Agility" },
    { key = "STAMINA", label = "Stamina" },
    { key = "INTELLECT", label = "Intellect" },
    { key = "SPIRIT", label = "Spirit" },
    { key = "HEALTH", label = "Health" },
    { key = "MANA", label = "Mana" },
    { key = "ARMOR", label = "Armor" },
    { key = "ATTACK_POWER", label = "Attack Power" },
    { key = "RANGED_ATTACK_POWER", label = "Ranged Attack Power" },
    { key = "SPELL_POWER", label = "Spell Power" },
    { key = "HEALING", label = "Healing Power" },
    { key = "HIT", label = "Hit", percent = true },
    { key = "EXPERTISE", label = "Expertise", percent = true, decimal = true },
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
    ITEM_MOD_HIT_MELEE_RATING_SHORT = "HIT",
    ITEM_MOD_HIT_SPELL_RATING_SHORT = "SPELL_HIT",
    ITEM_MOD_CRIT_RATING_SHORT = "CRIT",
    ITEM_MOD_CRIT_MELEE_RATING_SHORT = "CRIT",
    ITEM_MOD_CRIT_SPELL_RATING_SHORT = "SPELL_CRIT",
    ITEM_MOD_HASTE_RATING_SHORT = "HASTE",
    ITEM_MOD_HASTE_MELEE_RATING_SHORT = "HASTE",
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEFENSE",
    ITEM_MOD_DODGE_RATING_SHORT = "DODGE",
    ITEM_MOD_PARRY_RATING_SHORT = "PARRY",
    ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK",
    ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCK_VALUE",
    ITEM_MOD_MANA_REGENERATION_SHORT = "MP5",
    ITEM_MOD_MANA_REGENERATION = "MP5",
    ITEM_MOD_HEALTH_REGENERATION_SHORT = "HP5",
    ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT = "ARMOR_PEN",
    ITEM_MOD_EXPERTISE_RATING_SHORT = "EXPERTISE",
    ITEM_MOD_EXPERTISE_RATING = "EXPERTISE",
    ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "FERAL_AP",
    ITEM_MOD_HEALTH_SHORT = "HEALTH",
    ITEM_MOD_MANA_SHORT = "MANA",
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
    local meta = GearCompare.itemMetaCache and GearCompare.itemMetaCache[itemID]
    if meta and meta.name then
        return meta.name
    end
    local name = GearCompare.GetItemInfo(itemID)
    if name then
        return name
    end
    local loc = ns.Data and ns.Data.ItemLocations and ns.Data.ItemLocations[itemID]
    if loc and loc.name then
        return loc.name
    end
    if meta and meta.atlasName then
        return meta.atlasName
    end
    return "Item #" .. tostring(itemID)
end

function GearCompare.GetItemQuality(itemID)
    if not itemID then
        return 1
    end
    local meta = GearCompare.GetItemMeta(itemID)
    if meta and meta.quality then
        return meta.quality
    end
    local _, _, quality = GearCompare.GetItemInfo(itemID)
    if quality then
        return quality
    end
    local loc = ns.Data and ns.Data.ItemLocations and ns.Data.ItemLocations[itemID]
    return (loc and loc.quality) or 1
end

function GearCompare.GetItemLevel(itemID)
    if not itemID then
        return 0
    end
    local meta = GearCompare.GetItemMeta(itemID)
    if meta and meta.ilvl then
        return meta.ilvl
    end
    local _, _, _, ilvl = GearCompare.GetItemInfo(itemID)
    if ilvl then
        return ilvl
    end
    local loc = ns.Data and ns.Data.ItemLocations and ns.Data.ItemLocations[itemID]
    return (loc and loc.ilvl) or 0
end

local function IsItemDataCached(itemID)
    if not itemID then
        return false
    end
    if C_Item and C_Item.IsItemDataCachedByID then
        local ok, cached = pcall(C_Item.IsItemDataCachedByID, itemID)
        if ok then
            return cached and true or false
        end
    end
    -- Mock / clients without the cache API: GetItemInfo is local and cheap.
    if not C_Item or not C_Item.IsItemDataCachedByID then
        return true
    end
    return false
end

local function InstantItemInfo(item)
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, itemID, itemType, itemSubType, equipLoc, icon, classID, subclassID = pcall(C_Item.GetItemInfoInstant, item)
        if ok and itemID then
            return itemID, itemType, itemSubType, equipLoc, icon, classID, subclassID
        end
    end
    if GetItemInfoInstant then
        local ok, itemID, itemType, itemSubType, equipLoc, icon, classID, subclassID = pcall(GetItemInfoInstant, item)
        if ok and itemID then
            return itemID, itemType, itemSubType, equipLoc, icon, classID, subclassID
        end
    end
    return nil
end

function GearCompare.GetItemMeta(item, atlasHint)
    local itemID = GearCompare.ParseItemID(item) or (type(item) == "number" and item) or nil
    if not itemID then
        return nil
    end
    local cache = GearCompare.itemMetaCache
    local meta = cache[itemID]
    if not meta then
        meta = { id = itemID }
        cache[itemID] = meta
    end
    if atlasHint then
        if atlasHint.name and not meta.name then
            meta.name = atlasHint.name
        end
        if atlasHint.quality and not meta.quality then
            meta.quality = atlasHint.quality
        end
        if atlasHint.classes then
            meta.classes = atlasHint.classes
        end
        if atlasHint.seenUnrestricted then
            meta.seenUnrestricted = true
        end
    end

    local _, itemType, itemSubType, equipLoc, icon, classID, subclassID = InstantItemInfo(itemID)
    if itemType then meta.itemType = itemType end
    if itemSubType then meta.subType = itemSubType end
    if equipLoc and equipLoc ~= "" then meta.equipLoc = equipLoc end
    if icon then meta.icon = icon end
    if classID then meta.classID = classID end
    if subclassID then meta.subclassID = subclassID end

    local loc = ns.Data and ns.Data.ItemLocations and ns.Data.ItemLocations[itemID]
    if loc then
        meta.name = meta.name or loc.name
        meta.quality = meta.quality or loc.quality
        meta.ilvl = meta.ilvl or loc.ilvl
        meta.equipLoc = meta.equipLoc or loc.equipLoc
        if loc.classes then
            meta.classes = meta.classes or loc.classes
        end
    end
    if GearCompare.itemClassRestrictions and GearCompare.itemClassRestrictions[itemID] then
        meta.classes = GearCompare.itemClassRestrictions[itemID]
    end

    if (not meta.quality or not meta.name or not meta.ilvl or not meta.itemType) and IsItemDataCached(itemID) then
        local name, _, quality, ilvl, cachedType, cachedSub, cachedLoc, texture = GearCompare.GetItemInfo(itemID)
        if name then
            meta.name = name
            meta.quality = quality or meta.quality
            meta.ilvl = ilvl or meta.ilvl
            meta.itemType = cachedType or meta.itemType
            meta.subType = cachedSub or meta.subType
            meta.equipLoc = (cachedLoc and cachedLoc ~= "" and cachedLoc) or meta.equipLoc
            meta.icon = texture or meta.icon
            meta.cached = true
        end
    end

    if meta.classID == nil and meta.itemType == "Weapon" then
        meta.classID = 2
    elseif meta.classID == nil and meta.itemType == "Armor" then
        meta.classID = 4
    end
    if meta.subclassID == nil and meta.subType then
        if meta.classID == 2 or meta.itemType == "Weapon" then
            meta.subclassID = WEAPON_SUBTYPE_TO_ID[meta.subType]
        elseif meta.classID == 4 or meta.itemType == "Armor" then
            meta.subclassID = ARMOR_SUBTYPE_TO_ID[meta.subType]
        end
    end
    return meta
end

function GearCompare.IsSearchQuality(quality)
    return quality == 3 or quality == 4
end

local function ResolveClassFile(classFile)
    if classFile and CLASS_MAX_ARMOR[classFile] then
        return classFile
    end
    if ns.PlayerState and ns.PlayerState.GetPlayerClass then
        local _, detected = ns.PlayerState:GetPlayerClass()
        if detected and CLASS_MAX_ARMOR[detected] then
            return detected
        end
    end
    return classFile or "PALADIN"
end

function GearCompare.GetActiveClassFile(state)
    if ns.PlayerState and ns.PlayerState.GetPlayerClass then
        local _, classFile = ns.PlayerState:GetPlayerClass()
        if classFile then
            return classFile
        end
    end
    return (state and state.selectedClass) or "PALADIN"
end

local function ClassListAllows(classes, classFile)
    if type(classes) ~= "table" then
        return true
    end
    if classes[classFile] then
        return true
    end
    local info = ns.CLASSES and ns.CLASSES[classFile]
    if info and info.name and classes[info.name] then
        return true
    end
    for key, allowed in pairs(classes) do
        if allowed == classFile or key == classFile then
            return true
        end
        if type(allowed) == "string" and (allowed == classFile or (info and allowed == info.name)) then
            return true
        end
    end
    -- Empty restriction table means unrestricted.
    if next(classes) == nil then
        return true
    end
    return false
end

function GearCompare.ItemUsableByClass(item, classFile, slotID)
    classFile = ResolveClassFile(classFile)
    local meta = type(item) == "table" and item.id and GearCompare.GetItemMeta(item.id) or GearCompare.GetItemMeta(item)
    if not meta then
        return false
    end
    if meta.classes and not ClassListAllows(meta.classes, classFile) then
        return false
    end
    if meta.atlasClasses and not meta.seenUnrestricted and not ClassListAllows(meta.atlasClasses, classFile) then
        return false
    end

    local equipLoc = meta.equipLoc
    local classID = meta.classID
    local subclassID = meta.subclassID
    local subType = meta.subType

    if equipLoc == "INVTYPE_CLOAK" or equipLoc == "INVTYPE_NECK" or equipLoc == "INVTYPE_FINGER" or equipLoc == "INVTYPE_TRINKET" then
        return true
    end

    if classID == 4 or meta.itemType == "Armor" then
        if subclassID == 6 or subType == "Shields" or equipLoc == "INVTYPE_SHIELD" then
            return CLASS_CAN_SHIELD[classFile] == true
        end
        if subclassID == 7 or subclassID == 8 or subclassID == 9
            or subType == "Librams" or subType == "Idols" or subType == "Totems"
            or equipLoc == "INVTYPE_RELIC" then
            local wantID = CLASS_RELIC_SUBCLASS[classFile]
            local wantName = CLASS_RELIC_NAME[classFile]
            if not wantID then
                return false
            end
            if subclassID then
                return subclassID == wantID
            end
            if subType then
                return subType == wantName
            end
            return true
        end
        if subclassID and subclassID >= 1 and subclassID <= 4 then
            return subclassID <= (CLASS_MAX_ARMOR[classFile] or 1)
        end
        if subType and ARMOR_SUBTYPE_TO_ID[subType] and ARMOR_SUBTYPE_TO_ID[subType] >= 1 then
            return ARMOR_SUBTYPE_TO_ID[subType] <= (CLASS_MAX_ARMOR[classFile] or 1)
        end
        -- Miscellaneous armor (cloaks already handled) is wearable.
        return true
    end

    if classID == 2 or meta.itemType == "Weapon" or (equipLoc and string.find(equipLoc, "WEAPON", 1, true))
        or equipLoc == "INVTYPE_RANGED" or equipLoc == "INVTYPE_RANGEDRIGHT" or equipLoc == "INVTYPE_THROWN" then
        local weapons = CLASS_WEAPONS[classFile]
        if not weapons then
            return false
        end
        if subclassID == WEAPON_SUBCLASS.FISHING or subType == "Fishing Poles" then
            return false
        end
        if subclassID and not weapons[subclassID] then
            return false
        end
        if not subclassID and subType and WEAPON_SUBTYPE_TO_ID[subType] then
            if not weapons[WEAPON_SUBTYPE_TO_ID[subType]] then
                return false
            end
        end
        if slotID == 17 or equipLoc == "INVTYPE_WEAPONOFFHAND" then
            if equipLoc == "INVTYPE_HOLDABLE" then
                return true
            end
            if equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONOFFHAND" then
                return CLASS_DUAL_WIELD[classFile] == true
            end
        end
        if slotID == 18 then
            if subclassID == WEAPON_SUBCLASS.WAND or subType == "Wands" then
                return classFile == "MAGE" or classFile == "PRIEST" or classFile == "WARLOCK"
            end
        end
        return true
    end

    if equipLoc == "INVTYPE_HOLDABLE" then
        return true
    end
    if equipLoc == "INVTYPE_SHIELD" then
        return CLASS_CAN_SHIELD[classFile] == true
    end
    if equipLoc == "INVTYPE_RELIC" then
        return CLASS_RELIC_SUBCLASS[classFile] ~= nil
    end
    return true
end

function GearCompare.ItemPassesSearchFilters(item, slotID, classFile)
    local itemID = type(item) == "table" and item.id or GearCompare.ParseItemID(item) or item
    local meta = GearCompare.GetItemMeta(itemID)
    if not meta then
        return false
    end
    if not GearCompare.IsSearchQuality(meta.quality) then
        return false
    end
    if slotID and not GearCompare.ItemFitsSlot(meta.equipLoc, slotID) then
        return false
    end
    if not GearCompare.ItemUsableByClass(meta.id, classFile, slotID) then
        return false
    end
    return true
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
    local meta = GearCompare.GetItemMeta(itemID)
    local name = meta and meta.name
    if name and string.find(Lower(name), q, 1, true) then
        return true
    end
    local loc = ns.Data and ns.Data.ItemLocations and ns.Data.ItemLocations[itemID]
    if loc and loc.name and string.find(Lower(loc.name), q, 1, true) then
        return true
    end
    return false
end

function GearCompare.SortSearchResults(results)
    table.sort(results, function(a, b)
        local aLvl = a.ilvl or GearCompare.GetItemLevel(a.id) or 0
        local bLvl = b.ilvl or GearCompare.GetItemLevel(b.id) or 0
        if aLvl ~= bLvl then
            return aLvl > bLvl
        end
        local aName = Lower(a.name or GearCompare.GetItemName(a.id) or "")
        local bName = Lower(b.name or GearCompare.GetItemName(b.id) or "")
        if aName ~= bName then
            return aName < bName
        end
        return (a.id or 0) < (b.id or 0)
    end)
    return results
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

function GearCompare:FilterOwnedItems(items, slotID, sourceTag, classFile, searchMode)
    local out = {}
    classFile = classFile or self.GetActiveClassFile()
    for _, item in ipairs(items or {}) do
        if item.id and self.ItemFitsSlotID(item.link or item.id, slotID) then
            local usable = self.ItemUsableByClass(item.link or item.id, classFile, slotID)
            local qualityOK = true
            if searchMode then
                local meta = self.GetItemMeta(item.id)
                qualityOK = meta and self.IsSearchQuality(meta.quality)
            end
            if usable and qualityOK then
                local meta = self.GetItemMeta(item.id)
                out[#out + 1] = {
                    id = item.id,
                    link = item.link,
                    source = sourceTag,
                    bag = item.bag,
                    slot = item.slot,
                    ilvl = meta and meta.ilvl or 0,
                    name = meta and meta.name,
                    quality = meta and meta.quality,
                }
            end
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

local function ParseAtlasQualityName(tbl)
    for i = 1, 8 do
        local v = tbl[i]
        if type(v) == "string" then
            local q, name = string.match(v, "^=q(%d+)=(.*)$")
            if name and name ~= "" then
                return tonumber(q), name
            end
        end
    end
    return nil, nil
end

local function RememberAtlasItem(itemID, hint, seen, out, meta)
    if not itemID or seen[itemID] then
        if itemID and hint and meta[itemID] then
            local existing = meta[itemID]
            if hint.classFile then
                existing.atlasClasses = existing.atlasClasses or {}
                existing.atlasClasses[hint.classFile] = true
            elseif hint.seenUnrestricted then
                existing.seenUnrestricted = true
            end
        end
        return
    end
    seen[itemID] = true
    out[#out + 1] = itemID
    local entry = meta[itemID] or { id = itemID }
    if hint then
        if hint.name then entry.name = hint.name end
        if hint.quality then entry.quality = hint.quality end
        if hint.classFile then
            entry.atlasClasses = entry.atlasClasses or {}
            entry.atlasClasses[hint.classFile] = true
        elseif hint.seenUnrestricted then
            entry.seenUnrestricted = true
        end
    end
    meta[itemID] = entry
end

local function ConsiderAtlasRow(tbl, seen, out, meta, classFile)
    if type(tbl) ~= "table" then
        return
    end
    local a, b = tbl[1], tbl[2]
    local quality, name = ParseAtlasQualityName(tbl)
    local hint = {
        name = name,
        quality = quality,
        classFile = classFile,
        seenUnrestricted = classFile == nil,
    }
    -- AtlasLoot Classic / Forever: { slotIndex, itemID, ... }
    if type(a) == "number" and type(b) == "number" and a >= 1 and a <= 40 and b > 40 then
        RememberAtlasItem(b, hint, seen, out, meta)
        return
    end
    -- Legacy AtlasLoot_Data: { itemID, "texture", "=q4=Name", ... }
    if type(a) == "number" and a > 40 and (type(b) == "string" or b == nil) then
        RememberAtlasItem(a, hint, seen, out, meta)
    end
end

local function AtlasRoots()
    local roots = {}
    if _G.AtlasLoot then
        roots[#roots + 1] = _G.AtlasLoot.ItemDB
        roots[#roots + 1] = _G.AtlasLoot.ItemDB and _G.AtlasLoot.ItemDB.Storage
        roots[#roots + 1] = _G.AtlasLoot.Data
    end
    roots[#roots + 1] = _G.AtlasLootClassic
    roots[#roots + 1] = _G.AtlasLoot_Data
    roots[#roots + 1] = _G.AtlasLootItems
    return roots
end

function GearCompare:EnsureAtlasWorker()
    if self.atlasWorker or not CreateFrame then
        return self.atlasWorker
    end
    local worker = CreateFrame("Frame", "SlotKingGearCompareAtlasWorker")
    worker:Hide()
    worker:SetScript("OnUpdate", function(_, elapsed)
        GearCompare:OnAtlasWorkerUpdate(elapsed)
    end)
    self.atlasWorker = worker
    return worker
end

function GearCompare:StartAtlasIndexBuild()
    if self.atlasIndex ~= nil and not self.atlasIndexBuilding then
        return self.atlasIndex
    end
    if self.atlasIndexBuilding then
        return nil
    end
    self.atlasDetected = IsAtlasLootPresent()
    self.atlasIndexBuilding = true
    self.atlasIndex = nil
    local stack = {}
    local roots = AtlasRoots()
    for i = #roots, 1, -1 do
        if type(roots[i]) == "table" then
            stack[#stack + 1] = { tbl = roots[i], depth = 0, classFile = nil }
        end
    end
    self.atlasBuild = {
        stack = stack,
        visited = {},
        seen = {},
        out = {},
        meta = {},
        tablesVisited = 0,
    }
    self:EnsureAtlasWorker()
    if self.atlasWorker then
        self.atlasWorker:Show()
    end
    return nil
end

function GearCompare:StepAtlasIndex(budget)
    local build = self.atlasBuild
    if not self.atlasIndexBuilding or not build then
        return true
    end
    budget = budget or self.ATLAS_FRAME_BUDGET
    local processed = 0
    local start = debugprofilestop and debugprofilestop() or nil
    while processed < budget and #build.stack > 0 do
        local node = build.stack[#build.stack]
        build.stack[#build.stack] = nil
        local tbl = node.tbl
        if type(tbl) == "table" and not build.visited[tbl] and (node.depth or 0) <= 14 then
            build.visited[tbl] = true
            ConsiderAtlasRow(tbl, build.seen, build.out, build.meta, node.classFile)
            for k, v in pairs(tbl) do
                if type(v) == "table" and k ~= "__atlaslootdata" then
                    local childClass = node.classFile
                    if type(k) == "string" and CLASS_KEY_ALIASES[k] then
                        childClass = CLASS_KEY_ALIASES[k]
                    end
                    build.stack[#build.stack + 1] = {
                        tbl = v,
                        depth = (node.depth or 0) + 1,
                        classFile = childClass,
                    }
                end
            end
        end
        processed = processed + 1
        build.tablesVisited = build.tablesVisited + 1
        if start and debugprofilestop and (debugprofilestop() - start) >= self.ATLAS_FRAME_MS then
            break
        end
    end
    if #build.stack == 0 then
        self.atlasIndex = build.out
        self.atlasMeta = build.meta
        for itemID, hint in pairs(build.meta) do
            self.GetItemMeta(itemID, hint)
            local cached = self.itemMetaCache[itemID]
            if cached then
                cached.atlasClasses = hint.atlasClasses
                cached.seenUnrestricted = hint.seenUnrestricted
                if hint.name and not cached.name then
                    cached.name = hint.name
                    cached.atlasName = hint.name
                end
                if hint.quality and not cached.quality then
                    cached.quality = hint.quality
                end
            end
        end
        self.atlasIndexBuilding = false
        self.atlasBuild = nil
        Log("INFO", "AtlasLoot index: detected=%s items=%d", tostring(self.atlasDetected), #self.atlasIndex)
        return true
    end
    return false
end

function GearCompare:BuildAtlasIndex()
    self:StartAtlasIndexBuild()
    self:FlushAtlasWork()
    return self.atlasIndex or {}
end

function GearCompare:IsAtlasLootDetected()
    if self.atlasIndex == nil and not self.atlasIndexBuilding then
        self.atlasDetected = IsAtlasLootPresent()
        if self.atlasDetected then
            self:StartAtlasIndexBuild()
        end
    end
    return self.atlasDetected
end

local function MakeSearchEntry(itemID, source, extra)
    local meta = GearCompare.GetItemMeta(itemID)
    local entry = {
        id = itemID,
        source = source,
        ilvl = meta and meta.ilvl or 0,
        name = meta and meta.name,
        quality = meta and meta.quality,
    }
    if extra then
        for k, v in pairs(extra) do
            entry[k] = v
        end
    end
    return entry
end

function GearCompare:CollectLocalSearchResults(query, slotID, classFile, state)
    query = Trim(query or "")
    slotID = slotID or self.selectedSlotID or 1
    classFile = classFile or self.GetActiveClassFile(state)
    state = state or (ns.MainFrame and ns.MainFrame.state) or {}
    self:ScanBags()

    local results = {}
    local seen = {}

    local function consider(itemID, source, extra)
        if not itemID or seen[itemID] then
            return
        end
        if not ItemMatchesQuery(itemID, query) then
            return
        end
        if not self.ItemPassesSearchFilters(itemID, slotID, classFile) then
            return
        end
        seen[itemID] = true
        results[#results + 1] = MakeSearchEntry(itemID, source, extra)
    end

    local equippedID = GetInventoryItemID and GetInventoryItemID("player", slotID)
    local equippedLink = GetInventoryItemLink and GetInventoryItemLink("player", slotID)
    consider(equippedID, "EQUIPPED", { link = equippedLink })

    for _, entry in ipairs(self:GetBiSItemsForSlot(slotID, state.selectedClass, state.selectedSpec, state.selectedSource, state.selectedPhase)) do
        consider(entry.id, "BIS", { rank = entry.rank, faction = entry.faction })
    end
    for _, entry in ipairs(self:FilterOwnedItems(self.bagItems, slotID, "BAGS", classFile, true)) do
        consider(entry.id, "BAGS", { link = entry.link, bag = entry.bag, slot = entry.slot })
    end
    if self:HasBankScan() then
        for _, entry in ipairs(self:FilterOwnedItems(self:GetBankItems(), slotID, "BANK", classFile, true)) do
            consider(entry.id, "BANK", { link = entry.link, bag = entry.bag, slot = entry.slot })
        end
    end
    return results, seen
end

function GearCompare:StartAtlasSearch(query, slotID, classFile)
    query = Trim(query or "")
    self.atlasSearch = {
        query = query,
        slotID = slotID or self.selectedSlotID or 1,
        classFile = classFile or self.GetActiveClassFile(),
        index = 1,
        matched = {},
        seen = {},
        scanned = 0,
    }
    self.searchPending = true
    self:EnsureAtlasWorker()
    if self.atlasWorker then
        self.atlasWorker:Show()
    end
end

function GearCompare:StepAtlasSearch(budget)
    local search = self.atlasSearch
    if not search then
        return true
    end
    if self.atlasIndexBuilding then
        return false
    end
    if self.atlasIndex == nil then
        self:StartAtlasIndexBuild()
        return false
    end
    if not self.atlasDetected then
        self.atlasSearch = nil
        return true
    end
    budget = budget or self.ATLAS_FRAME_BUDGET
    local processed = 0
    local start = debugprofilestop and debugprofilestop() or nil
    local index = self.atlasIndex
    while processed < budget and search.index <= #index do
        local itemID = index[search.index]
        search.index = search.index + 1
        processed = processed + 1
        search.scanned = search.scanned + 1
        if itemID and not search.seen[itemID] and ItemMatchesQuery(itemID, search.query) then
            if self.ItemPassesSearchFilters(itemID, search.slotID, search.classFile) then
                search.seen[itemID] = true
                search.matched[#search.matched + 1] = MakeSearchEntry(itemID, "ATLASLOOT")
            end
        end
        if start and debugprofilestop and (debugprofilestop() - start) >= self.ATLAS_FRAME_MS then
            break
        end
    end
    if search.index > #index then
        self.atlasSearch = nil
        return true, search.matched
    end
    return false
end

function GearCompare:OnAtlasWorkerUpdate()
    local budget = self.ATLAS_FRAME_BUDGET
    if self.atlasIndexBuilding then
        self:StepAtlasIndex(budget)
    end
    local searchDone, atlasMatched = false, nil
    if self.atlasSearch and not self.atlasIndexBuilding then
        searchDone, atlasMatched = self:StepAtlasSearch(budget)
    end
    if searchDone and self.searchPending then
        self:FinishGearSearch(atlasMatched)
    end
    if not self.atlasIndexBuilding and not self.atlasSearch and self.atlasWorker then
        self.atlasWorker:Hide()
    end
    if self.onSearchUpdated then
        self.onSearchUpdated(self.searchPending)
    end
end

function GearCompare:FlushAtlasWork()
    local guard = 0
    while (self.atlasIndexBuilding or self.atlasSearch) and guard < 100000 do
        if self.atlasIndexBuilding then
            self:StepAtlasIndex(self.ATLAS_FRAME_BUDGET)
        end
        if self.atlasSearch and not self.atlasIndexBuilding then
            local done, matched = self:StepAtlasSearch(self.ATLAS_FRAME_BUDGET)
            if done and self.searchPending then
                self:FinishGearSearch(matched)
            end
        end
        guard = guard + 1
    end
    if self.atlasWorker then
        self.atlasWorker:Hide()
    end
end

function GearCompare:FinishGearSearch(atlasMatched)
    local results = self.searchLocalResults or {}
    local seen = {}
    for _, entry in ipairs(results) do
        seen[entry.id] = true
    end
    for _, entry in ipairs(atlasMatched or {}) do
        if not seen[entry.id] then
            seen[entry.id] = true
            results[#results + 1] = entry
        end
    end
    self.SortSearchResults(results)
    self.searchResults = results
    self.searchLocalResults = nil
    self.searchPending = false
    self.atlasSearch = nil
end

function GearCompare:ClearGearSearch()
    self.submittedQuery = ""
    self.searchResults = {}
    self.searchPending = false
    self.searchLocalResults = nil
    self.atlasSearch = nil
end

function GearCompare:BeginGearSearch(query, slotID, classFile, state)
    query = Trim(query or "")
    self.submittedQuery = query
    if query == "" then
        self:ClearGearSearch()
        return {}, false
    end
    classFile = classFile or self.GetActiveClassFile(state)
    slotID = slotID or self.selectedSlotID or 1
    local localResults = self:CollectLocalSearchResults(query, slotID, classFile, state)
    self.searchLocalResults = localResults
    self.searchResults = localResults
    self.SortSearchResults(self.searchResults)

    local atlasReady = self:IsAtlasLootDetected()
    if atlasReady and #query >= self.SEARCH_MIN_CHARS then
        self.searchPending = true
        if self.atlasIndex == nil then
            self:StartAtlasIndexBuild()
        end
        self:StartAtlasSearch(query, slotID, classFile)
        -- Local matches are ready immediately; AtlasLoot continues in chunks.
        return self.searchResults, true
    end

    self.searchPending = false
    self.searchLocalResults = nil
    return self.searchResults, false
end

function GearCompare:SearchAtlasLoot(query, slotID, limit, classFile)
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
    classFile = classFile or self.GetActiveClassFile()
    slotID = slotID or self.selectedSlotID or 1
    self:StartAtlasSearch(query, slotID, classFile)
    self.searchPending = false
    local matched = {}
    local guard = 0
    while self.atlasSearch and guard < 100000 do
        local done, chunkMatched = self:StepAtlasSearch(self.ATLAS_FRAME_BUDGET)
        if done then
            matched = chunkMatched or matched
            break
        end
        guard = guard + 1
    end
    self.SortSearchResults(matched)
    if limit and #matched > limit then
        local trimmed = {}
        for i = 1, limit do
            trimmed[i] = matched[i]
        end
        return trimmed
    end
    return matched
end

function GearCompare:GetPickerGroups(slotID, query, state)
    slotID = slotID or self.selectedSlotID or 1
    query = Trim(query or "")
    state = state or (ns.MainFrame and ns.MainFrame.state) or {}
    local classFile = self.GetActiveClassFile(state)
    self:ScanBags()

    -- Submitted searches use the dedicated sorted result list, not live typing.
    if query ~= "" and self.submittedQuery == query then
        local atlasStatus = nil
        if not self.atlasDetected and not IsAtlasLootPresent() then
            atlasStatus = "AtlasLoot not detected"
        elseif self.searchPending then
            atlasStatus = "Searching..."
        end
        return {
            {
                key = "SEARCH",
                label = "Search Results",
                items = self.searchResults or {},
                hint = (#(self.searchResults or {}) == 0 and not self.searchPending) and "No matching blue or purple items" or nil,
            },
        }, {
            bankHint = (not self:HasBankScan()) and "Open your bank once to scan bank items" or nil,
            atlasStatus = atlasStatus,
            bankScanned = self:HasBankScan(),
            atlasDetected = self.atlasDetected or IsAtlasLootPresent(),
            searching = self.searchPending,
            searchCount = #(self.searchResults or {}),
        }
    end

    local groups = {}
    local seen = {}

    local equippedID = GetInventoryItemID and GetInventoryItemID("player", slotID)
    local equippedLink = GetInventoryItemLink and GetInventoryItemLink("player", slotID)
    if equippedID then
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
        PushUnique(bisItems, seen, entry)
    end
    if #bisItems > 0 then
        groups[#groups + 1] = { key = "BIS", label = "BiS List Items", items = bisItems }
    end

    local bagItems = {}
    for _, entry in ipairs(self:FilterOwnedItems(self.bagItems, slotID, "BAGS", classFile, false)) do
        PushUnique(bagItems, seen, entry)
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
        for _, entry in ipairs(self:FilterOwnedItems(self:GetBankItems(), slotID, "BANK", classFile, false)) do
            PushUnique(bankItems, seen, entry)
        end
        groups[#groups + 1] = { key = "BANK", label = "Bank", items = bankItems }
    end

    local atlasStatus = nil
    if not IsAtlasLootPresent() then
        atlasStatus = "AtlasLoot not detected"
        self.atlasDetected = false
    end

    return groups, {
        bankHint = bankHint,
        atlasStatus = atlasStatus,
        bankScanned = self:HasBankScan(),
        atlasDetected = self.atlasDetected or IsAtlasLootPresent(),
        searching = false,
        searchCount = 0,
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

    n = string.match(text, "[Rr]educes chance to be [Dd]odged or [Pp]arried by ([%d%.]+)%%")
    if n then return "EXPERTISE", tonumber(n) end
    n = string.match(text, "[Ee]xpertise by ([%d%.]+)%%")
    if n then return "EXPERTISE", tonumber(n) end

    n = string.match(text, "^%+(%d+) Health$")
    if n then return "HEALTH", tonumber(n) end
    n = string.match(text, "^(%d+) Health$")
    if n then return "HEALTH", tonumber(n) end
    n = string.match(text, "^HP %+(%d+)$")
    if n then return "HEALTH", tonumber(n) end
    n = string.match(text, "^%+(%d+) Mana$")
    if n then return "MANA", tonumber(n) end
    n = string.match(text, "^Mana %+(%d+)$")
    if n then return "MANA", tonumber(n) end

    return nil
end

local function ParseCombinedStatLine(text)
    local stats = {}
    local found = false
    for amount, name in string.gmatch(text, "%+?(%d+) (%a+)") do
        local key = ({
            Strength = "STRENGTH", Agility = "AGILITY", Stamina = "STAMINA",
            Intellect = "INTELLECT", Spirit = "SPIRIT", Armor = "ARMOR",
            Health = "HEALTH", Mana = "MANA",
        })[name]
        if key then
            AddStat(stats, key, tonumber(amount))
            found = true
        end
    end
    if string.find(text, "All Stats", 1, true) then
        local n = string.match(text, "%+(%d+) All Stats") or string.match(text, "All Stats %+(%d+)")
        if n then
            n = tonumber(n)
            AddStat(stats, "STRENGTH", n)
            AddStat(stats, "AGILITY", n)
            AddStat(stats, "STAMINA", n)
            AddStat(stats, "INTELLECT", n)
            AddStat(stats, "SPIRIT", n)
            found = true
        end
    end
    if string.find(text, "All Resistances", 1, true) then
        local n = string.match(text, "%+(%d+) All Resistances")
        if n then
            n = tonumber(n)
            AddStat(stats, "FIRE_RES", n)
            AddStat(stats, "NATURE_RES", n)
            AddStat(stats, "FROST_RES", n)
            AddStat(stats, "SHADOW_RES", n)
            AddStat(stats, "ARCANE_RES", n)
            found = true
        end
    end
    return found and stats or nil
end

function GearCompare.ParseTooltipLines(lines)
    local stats = {}
    if type(lines) ~= "table" then
        return stats
    end
    for _, line in ipairs(lines) do
        local text = StripColors(line)
        -- Set bonus lines are applied once per set in SumLoadout, not per item tooltip.
        if string.find(text, "Set:", 1, true) or string.match(text, "^%(%d+%)%s*Set:") then
            -- skip
        elseif string.match(text, "^Socket Bonus:") and string.find(tostring(line), "|cff808080", 1, true) then
            -- Inactive socket bonus: empty socket or wrong gem color.
        else
        local socket = string.match(text, "^Socket Bonus:%s*(.+)$")
        if socket then
            text = socket
        end
        local key, value = GearCompare.ParseTooltipLine(text)
        if key and value then
            -- Weapon DPS/speed should replace rather than stack from duplicate lines
            if key == "WEAPON_DPS" or key == "WEAPON_SPEED" then
                stats[key] = value
            else
                AddStat(stats, key, value)
            end
        else
            local combined = ParseCombinedStatLine(text)
            if combined then
                for cKey, cValue in pairs(combined) do
                    AddStat(stats, cKey, cValue)
                end
            end
        end
        end
    end
    return stats
end

function GearCompare.ParseEnchantText(text)
    if type(text) ~= "string" or text == "" then
        return {}
    end
    -- Proc enchants such as Crusader have no static sheet stats.
    if string.find(text, "Crusader", 1, true) or string.find(text, "for 15 sec", 1, true) then
        return {}
    end
    local stats = GearCompare.ParseTooltipLines({ text })
    local function takeMax(key, value)
        value = tonumber(value)
        if key and value then
            stats[key] = math.max(stats[key] or 0, value)
        end
    end
    takeMax("STRENGTH", string.match(text, "Strength %+(%d+)"))
    takeMax("AGILITY", string.match(text, "Agility %+(%d+)"))
    takeMax("STAMINA", string.match(text, "Stamina %+(%d+)"))
    takeMax("INTELLECT", string.match(text, "Intellect %+(%d+)"))
    takeMax("SPIRIT", string.match(text, "Spirit %+(%d+)"))
    takeMax("ARMOR", string.match(text, "Armor %+(%d+)"))
    takeMax("ARMOR", string.match(text, "^%+(%d+) Armor"))
    takeMax("SPELL_POWER", string.match(text, "Spell Power %+(%d+)"))
    takeMax("SPELL_POWER", string.match(text, "%+(%d+) Spell Power"))
    takeMax("HEALING", string.match(text, "Healing Spells %+(%d+)"))
    takeMax("SPELL_POWER", string.match(text, "Healing and Spell Damage %+(%d+)"))
    takeMax("HEALING", string.match(text, "Healing and Spell Damage %+(%d+)"))
    takeMax("SPELL_POWER", string.match(text, "Damage Spells %+(%d+)"))
    takeMax("HASTE", string.match(text, "Haste %+(%d+)%%"))
    takeMax("DODGE", string.match(text, "Dodge %+(%d+)%%"))
    takeMax("DEFENSE", string.match(text, "Defense %+(%d+)"))
    takeMax("MP5", string.match(text, "Mana Regen (%d+) per 5"))
    takeMax("CRIT", string.match(text, "%+(%d+)%% Critical Strike"))
    takeMax("HEALTH", string.match(text, "HP %+(%d+)"))
    takeMax("MANA", string.match(text, "Mana %+(%d+)"))
    takeMax("ATTACK_POWER", string.match(text, "Attack Power %+(%d+)"))
    takeMax("FIRE_RES", string.match(text, "%+(%d+) Fire Resistance"))
    takeMax("NATURE_RES", string.match(text, "%+(%d+) Nature Resistance"))
    takeMax("FROST_RES", string.match(text, "%+(%d+) Frost Resistance"))
    takeMax("SHADOW_RES", string.match(text, "%+(%d+) Shadow Resistance"))
    takeMax("ARCANE_RES", string.match(text, "%+(%d+) Arcane Resistance"))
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
        GearCompare._lastTooltipLines = {}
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
        if text and not (issecretvalue and issecretvalue(text)) then
            lines[#lines + 1] = text
        end
        local fsR = _G["SlotKingScanTooltipTextRight" .. i]
        local textR = fsR and fsR.GetText and fsR:GetText()
        if textR and not (issecretvalue and issecretvalue(textR)) then
            lines[#lines + 1] = textR
        end
    end
    if tip.Hide then
        pcall(tip.Hide, tip)
    end
    GearCompare._lastTooltipLines = lines
    return GearCompare.ParseTooltipLines(lines)
end

function GearCompare.ScanTooltipLines(item)
    GearCompare.ScanTooltipStats(item)
    return GearCompare._lastTooltipLines or {}
end

function GearCompare.ParseSetFromLines(lines)
    local setName, bonuses, setHave = nil, {}, nil
    if type(lines) ~= "table" then
        return nil, bonuses
    end
    for _, line in ipairs(lines) do
        local text = StripColors(line)
        local name, have = string.match(text, "^(.-) %((%d+)/%d+%)$")
        if name and name ~= "" and not string.find(name, "Set", 1, true) then
            setName = name
            setHave = tonumber(have)
        end
        local threshold, bonus = string.match(text, "^%((%d+)%) Set:%s*(.+)$")
        if threshold and bonus then
            bonuses[#bonuses + 1] = { threshold = tonumber(threshold), text = bonus }
        else
            -- ForeverGearScale: an active bonus can show as "Set: ..." without "(N)".
            local active = string.match(text, "^Set:%s*(.+)$")
            if active and active ~= "" then
                bonuses[#bonuses + 1] = { threshold = setHave or 2, text = active }
            end
        end
    end
    return setName, bonuses
end

function GearCompare.SetBonusStatsForLoadout(loadout)
    local sets = {}
    for _, slotID in ipairs(COMPARE_SLOT_IDS) do
        local entry = loadout and loadout[slotID]
        if entry and entry.itemID then
            local lines = GearCompare.ScanTooltipLines(entry.itemLink or entry.itemID)
            local setName, bonuses = GearCompare.ParseSetFromLines(lines)
            if setName then
                local info = sets[setName] or { count = 0, bonuses = bonuses }
                info.count = info.count + 1
                if #bonuses > #(info.bonuses or {}) then
                    info.bonuses = bonuses
                end
                sets[setName] = info
            end
        end
    end
    local totals = {}
    for _, info in pairs(sets) do
        for _, bonus in ipairs(info.bonuses or {}) do
            if bonus.threshold and info.count >= bonus.threshold then
                local parsed = GearCompare.ParseTooltipLines({ bonus.text })
                -- ParseTooltipLines skips Set: lines; bonus.text is the payload only.
                if not next(parsed) then
                    local key, value = GearCompare.ParseTooltipLine(bonus.text)
                    if key and value then
                        parsed = { [key] = value }
                    else
                        parsed = ParseCombinedStatLine(bonus.text) or {}
                    end
                end
                for key, value in pairs(parsed) do
                    AddStat(totals, key, value)
                end
            end
        end
    end
    return totals
end

-- Forever tooltips show hit/crit/haste/expertise as percents, but GetItemStats
-- keys are still named *_RATING. Convert whole-number ratings; leave values that
-- already look like percents alone.
local RATING_PER_PERCENT = {
    HIT = 10, SPELL_HIT = 10, CRIT = 14, SPELL_CRIT = 14, HASTE = 10,
    DODGE = 10, PARRY = 10, EXPERTISE = 10,
}
local PERCENT_STATS = {
    HIT = true, SPELL_HIT = true, CRIT = true, SPELL_CRIT = true, HASTE = true,
    DODGE = true, PARRY = true, BLOCK = true, EXPERTISE = true,
}

function GearCompare.NormalizeApiStat(key, value)
    local per = RATING_PER_PERCENT[key]
    if not per or type(value) ~= "number" then
        return value
    end
    if value >= 3 and math.floor(value) == value then
        return value / per
    end
    return value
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
            value = GearCompare.NormalizeApiStat(mapped, value)
            -- Generic and melee rating keys can both appear; keep the larger, do not sum.
            if collected[mapped] and value < collected[mapped] then
                value = collected[mapped]
            elseif collected[mapped] then
                collected[mapped] = nil
            end
            AddStat(collected, mapped, value)
        end
    end
    return collected
end

function GearCompare.ParseItemLinkParts(link)
    local parts = { gems = {} }
    if type(link) ~= "string" or link == "" then
        return parts
    end
    local itemString = string.match(link, "item:([%-?%d:]+)") or link
    local fields = {}
    for field in string.gmatch(itemString .. ":", "([^:]*):") do
        fields[#fields + 1] = field
    end
    parts.itemID = tonumber(fields[1])
    local enchantId = tonumber(fields[2])
    if enchantId and enchantId ~= 0 then
        parts.enchantId = enchantId
    end
    for i = 3, 6 do
        local gemID = tonumber(fields[i])
        if gemID and gemID ~= 0 then
            parts.gems[#parts.gems + 1] = gemID
        end
    end
    return parts
end

local function MergePreferHigher(dest, src)
    if type(src) ~= "table" then
        return dest
    end
    for key, value in pairs(src) do
        if type(value) == "number" then
            if dest[key] == nil or value > dest[key] then
                dest[key] = value
            end
        end
    end
    return dest
end

local function AddStats(dest, src)
    if type(src) ~= "table" then
        return dest
    end
    for key, value in pairs(src) do
        if type(value) == "number" then
            AddStat(dest, key, value)
        end
    end
    return dest
end

function GearCompare.GetEnchantStats(enchantId)
    if not enchantId then
        return {}
    end
    local entry = ns.EnchantLogic and ns.EnchantLogic.GetCatalogEntryByEnchantId and ns.EnchantLogic.GetCatalogEntryByEnchantId(enchantId)
    if not entry then
        return {}
    end
    return GearCompare.ParseEnchantText(entry.text or entry.name or "")
end

function GearCompare.GetApplyBisEnchants()
    SlotKingDB = SlotKingDB or {}
    return SlotKingDB.applyBisEnchants == true
end

function GearCompare.SetApplyBisEnchants(enabled)
    SlotKingDB = SlotKingDB or {}
    SlotKingDB.applyBisEnchants = enabled and true or false
    return SlotKingDB.applyBisEnchants
end

function GearCompare.GetIncludeActiveBuffs()
    SlotKingDB = SlotKingDB or {}
    if SlotKingDB.includeActiveBuffs == nil then
        return true
    end
    return SlotKingDB.includeActiveBuffs == true
end

function GearCompare.SetIncludeActiveBuffs(enabled)
    SlotKingDB = SlotKingDB or {}
    SlotKingDB.includeActiveBuffs = enabled and true or false
    return SlotKingDB.includeActiveBuffs
end

function GearCompare.GetRecommendedEnchantStats(slotID)
    local slotKey = SLOT_ID_TO_KEY[slotID]
    if not slotKey or not ns.EnchantLogic then
        return {}, nil
    end
    local state = ns.MainFrame and ns.MainFrame.state or {}
    local classFile = state.selectedClass or GearCompare.GetActiveClassFile(state)
    local specKey = state.selectedSpec
    local sourceID = state.selectedSource or "wowtbc"
    local phaseID = state.selectedPhase or "phase1"
    local rec = ns.EnchantLogic.GetSlotRecommendation(classFile, specKey, sourceID, phaseID, slotKey)
    if not rec then
        return {}, nil
    end
    local entry = ns.EnchantLogic.GetCatalogEntry(rec.id)
    if not entry then
        return {}, rec
    end
    return GearCompare.ParseEnchantText(entry.text or ""), entry
end

function GearCompare.GetItemStatsTable(itemID, itemLink, opts)
    opts = opts or {}
    local item = itemLink or itemID
    if not item then
        return {}, false
    end
    local parts = GearCompare.ParseItemLinkParts(itemLink or (type(item) == "string" and item) or "")
    local apiStats = CollectGetItemStats(item)
    if (not next(apiStats)) and itemID and item ~= itemID then
        apiStats = CollectGetItemStats(itemID)
    end
    local tipStats = GearCompare.ScanTooltipStats(item)
    local stats = {}
    local tipHasStats = next(tipStats) ~= nil
        if tipHasStats then
        -- Full item-link tooltips include gems, enchants, and socket bonuses.
        -- Percent stats stay on the tooltip value: a larger API rating must not replace 1% with 10.
        MergePreferHigher(stats, tipStats)
        for key, value in pairs(apiStats) do
            if stats[key] == nil then
                stats[key] = value
            elseif not PERCENT_STATS[key] and type(value) == "number" and value > stats[key] then
                stats[key] = value
            end
        end
    else
        MergePreferHigher(stats, apiStats)
        -- Headless / uncached tooltip: add gem and enchant stats from the item link.
        for _, gemID in ipairs(parts.gems) do
            AddStats(stats, CollectGetItemStats(gemID))
            AddStats(stats, GearCompare.ScanTooltipStats(gemID))
        end
        if parts.enchantId then
            AddStats(stats, GearCompare.GetEnchantStats(parts.enchantId))
        end
    end

    if opts.applyBisEnchant and not parts.enchantId and opts.slotID then
        local recStats = GearCompare.GetRecommendedEnchantStats(opts.slotID)
        AddStats(stats, recStats)
    end

    local cached = GearCompare.GetItemInfo(item) ~= nil
    if not cached and itemID then
        cached = GearCompare.GetItemInfo(itemID) ~= nil
    end
    return stats, cached
end

local function SumLoadout(loadout, opts)
    opts = opts or {}
    local totals = {}
    local pending = false
    for _, slotID in ipairs(COMPARE_SLOT_IDS) do
        local entry = loadout and loadout[slotID]
        if entry and entry.itemID then
            local stats, cached = GearCompare.GetItemStatsTable(entry.itemID, entry.itemLink, {
                slotID = slotID,
                applyBisEnchant = opts.applyBisEnchant,
            })
            if not cached then
                pending = true
            end
            for key, value in pairs(stats) do
                AddStat(totals, key, value)
            end
        end
    end
    local setStats = GearCompare.SetBonusStatsForLoadout(loadout)
    for key, value in pairs(setStats) do
        AddStat(totals, key, value)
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

local function NearlyZero(v)
    return math.abs(v or 0) < 0.0001
end

function GearCompare:GetStatComparison()
    self:EnsureLoadout()
    local includeBuffs = self.GetIncludeActiveBuffs()
    if ns.StatEngine then
        ns.StatEngine.Refresh({ includeActiveBuffs = includeBuffs })
    end
    local applyBis = self.GetApplyBisEnchants()
    local compareGear, pendingA = SumLoadout(self.loadout, { applyBisEnchant = applyBis })
    local equippedGear, pendingB = SumLoadout(self:GetEquippedLoadout(), { applyBisEnchant = false })

    local live = ns.StatEngine and ns.StatEngine.liveAvailable and ns.StatEngine.liveBaseline or nil
    local talentState = ns.StatEngine and ns.StatEngine.GetTalentState and ns.StatEngine.GetTalentState() or nil
    local compareTotals, equippedTotals, mode

    if live and ns.StatEngine then
        mode = "live"
        equippedTotals = ns.StatEngine.CopyStats(live)
        -- Keep gear-only secondaries that have no live API on the sheet baseline.
        for key, value in pairs(equippedGear) do
            if equippedTotals[key] == nil then
                equippedTotals[key] = value
            end
        end
        local delta = ns.StatEngine.ComputeAdjustedDelta(compareGear, equippedGear, talentState, equippedTotals)
        compareTotals = ns.StatEngine.ApplyDelta(equippedTotals, delta)
        compareTotals._delta = delta
    else
        mode = "gear"
        compareTotals = compareGear
        equippedTotals = equippedGear
    end

    local lines = {}
    for _, def in ipairs(STAT_DEFS) do
        local value = compareTotals[def.key] or 0
        local equipped = equippedTotals[def.key] or 0
        local delta = value - equipped
        if def.key == "EXPERTISE" and live and live.EXPERTISE_SECRET then
            -- Secret expertise: skip delta math until live values are readable.
        elseif not NearlyZero(value) or not NearlyZero(equipped) or not NearlyZero(delta) then
            local line = {
                key = def.key,
                label = def.label,
                value = value,
                equipped = equipped,
                delta = delta,
                percent = def.percent,
                decimal = def.decimal,
            }
            if def.key == "EXPERTISE" then
                local dual = talentState and talentState.dualWield
                line.dualWield = dual and true or false
                line.equippedOH = equippedTotals.EXPERTISE_OH or equipped
                line.valueOH = compareTotals.EXPERTISE_OH or value
                line.deltaOH = (line.valueOH or 0) - (line.equippedOH or 0)
            end
            lines[#lines + 1] = line
        end
    end
    return {
        compare = compareTotals,
        equipped = equippedTotals,
        compareGear = compareGear,
        equippedGear = equippedGear,
        lines = lines,
        pending = pendingA or pendingB,
        mode = mode,
        applyBisEnchants = applyBis,
        includeActiveBuffs = includeBuffs,
        talentState = talentState,
    }
end

function GearCompare.FormatStatValue(line, field)
    field = field or "value"
    local value = line[field] or 0
    if line.key == "EXPERTISE" then
        local ohField = (field == "equipped") and "equippedOH" or "valueOH"
        local oh = line[ohField]
        if line.dualWield and oh and math.abs((oh or 0) - value) > 0.049 then
            return string.format("%.1f%% / %.1f%%", value, oh)
        end
        return string.format("%.1f%%", value)
    end
    if line.decimal and line.percent then
        return string.format("%.1f%%", value)
    end
    if line.decimal then
        return string.format("%.1f", value)
    end
    if line.percent then
        if math.abs(value - math.floor(value + 0.0001)) > 0.049 then
            return string.format("%.1f%%", value)
        end
        return string.format("%d%%", value)
    end
    if math.floor(value) == value then
        return tostring(value)
    end
    return string.format("%.1f", value)
end

function GearCompare.FormatStatDelta(line)
    local delta = line.delta or 0
    if line.key == "EXPERTISE" then
        if math.abs(delta) < 0.049 and (not line.dualWield or math.abs(line.deltaOH or 0) < 0.049) then
            return "0"
        end
        local sign = delta > 0 and "+" or ""
        if line.dualWield and line.deltaOH and math.abs((line.deltaOH or 0) - delta) > 0.049 then
            local ohSign = (line.deltaOH or 0) > 0 and "+" or ""
            return sign .. string.format("%.1f%%", delta) .. " / " .. ohSign .. string.format("%.1f%%", line.deltaOH or 0)
        end
        return sign .. string.format("%.1f%%", delta)
    end
    if math.abs(delta) < 0.0001 then
        return "0"
    end
    local sign = delta > 0 and "+" or ""
    if line.decimal and line.percent then
        return sign .. string.format("%.1f%%", delta)
    end
    if line.decimal then
        return sign .. string.format("%.1f", delta)
    end
    if line.percent then
        if math.abs(delta - math.floor(delta + (delta > 0 and 0.0001 or -0.0001))) > 0.049 then
            return sign .. string.format("%.1f%%", delta)
        end
        return sign .. string.format("%d%%", math.floor(delta + (delta > 0 and 0.5 or -0.5)))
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
