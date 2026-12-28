local _, ns = ...

ns.ADDON_NAME = "SlotKing"
ns.VERSION = "0.2.11"

ns.THEME = {
    bgDark       = { 0.051, 0.059, 0.078, 0.97 }, -- #0d0f14
    bgPanel      = { 0.078, 0.094, 0.129, 0.95 }, -- #141821
    bgCard       = { 0.094, 0.110, 0.149, 0.96 }, -- #181c26
    bgCardHover  = { 0.125, 0.145, 0.196, 0.98 }, -- #202532
    bgHeader     = { 0.063, 0.075, 0.102, 0.98 }, -- #10131a
    bgButton     = { 0.102, 0.118, 0.161, 1.00 }, -- #1a1e29
    bgButtonHov  = { 0.149, 0.173, 0.231, 1.00 }, -- #262c3b
    borderGold   = { 0.604, 0.482, 0.243, 0.90 }, -- #9a7b3e
    borderBright = { 0.831, 0.686, 0.216, 1.00 }, -- #d4af37
    borderSubtle = { 0.196, 0.224, 0.290, 0.85 }, -- #32394a
    textGold     = { 0.918, 0.776, 0.353, 1.00 }, -- #eac65a
    textLight    = { 0.910, 0.922, 0.949, 1.00 }, -- #e8ebf2
    textMuted    = { 0.596, 0.635, 0.718, 1.00 }, -- #98a2b7
    textGreen    = { 0.235, 0.816, 0.439, 1.00 }, -- #3cd070
    textBlue     = { 0.369, 0.769, 1.000, 1.00 }, -- #5ec4ff
    whiteTex     = "Interface\\Buttons\\WHITE8x8",
}

ns.RANK_COLORS = {
    ["BiS"]         = "FFFFD100",
    ["Great"]       = "FFC882FF",
    ["Good"]        = "FF5BB4FF",
    ["Situational"] = "FF4DD0C4",
    ["Alt"]         = "FFA8B0C0",
    ["Option"]      = "FFA8B0C0",
    ["PvP"]         = "FFFF6B6B",
}

ns.QUALITY_COLORS = {
    [0] = { 0.62, 0.62, 0.62 },
    [1] = { 1.00, 1.00, 1.00 },
    [2] = { 0.12, 1.00, 0.00 },
    [3] = { 0.00, 0.44, 0.87 },
    [4] = { 0.64, 0.21, 0.93 },
    [5] = { 1.00, 0.50, 0.00 },
    [6] = { 0.90, 0.80, 0.50 },
}

-- Canonical BiS slot order (used in dropdown and All Slots scroll view)
ns.SLOT_LIST = {
    { key = "HEAD",     label = "Head",            invSlots = { 1 } },
    { key = "NECK",     label = "Neck",            invSlots = { 2 } },
    { key = "SHOULDER", label = "Shoulder",        invSlots = { 3 } },
    { key = "BACK",     label = "Back",            invSlots = { 15 } },
    { key = "CHEST",    label = "Chest",           invSlots = { 5 } },
    { key = "WRIST",    label = "Wrist",           invSlots = { 9 } },
    { key = "HANDS",    label = "Hands",           invSlots = { 10 } },
    { key = "WAIST",    label = "Waist",           invSlots = { 6 } },
    { key = "LEGS",     label = "Legs",            invSlots = { 7 } },
    { key = "FEET",     label = "Feet",            invSlots = { 8 } },
    { key = "FINGER",   label = "Ring",            invSlots = { 11, 12 } },
    { key = "TRINKET",  label = "Trinket",         invSlots = { 13, 14 } },
    { key = "MAINHAND", label = "Main Hand",       invSlots = { 16 } },
    { key = "OFFHAND",  label = "Off Hand",        invSlots = { 17 } },
    { key = "RANGED",   label = "Ranged / Relic",  invSlots = { 18 } },
}

ns.SLOT_BY_KEY = {}
for _, info in ipairs(ns.SLOT_LIST) do
    ns.SLOT_BY_KEY[info.key] = info
end

-- Slot 18 label per class (Libram / Totem / Idol / Wand / Ranged)
ns.RANGED_SLOT_LABELS = {
    PALADIN = "Libram",
    SHAMAN  = "Totem",
    DRUID   = "Idol",
    MAGE    = "Wand",
    PRIEST  = "Wand",
    WARLOCK = "Wand",
    HUNTER  = "Ranged",
    WARRIOR = "Ranged",
    ROGUE   = "Ranged",
}

function ns.GetSlotLabel(slotKey, classFile)
    if slotKey == "RANGED" then
        return (classFile and ns.RANGED_SLOT_LABELS[classFile]) or "Ranged / Relic"
    end
    local info = ns.SLOT_BY_KEY[slotKey]
    return info and info.label or tostring(slotKey or "")
end

-- PaperDoll layout (mimics Blizzard Camelot PaperDollFrame)
ns.PAPERDOLL_LEFT = {
    { slotID = 1,  key = "HEAD",     label = "Head",     placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Head" },
    { slotID = 2,  key = "NECK",     label = "Neck",     placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Neck" },
    { slotID = 3,  key = "SHOULDER", label = "Shoulder", placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Shoulder" },
    { slotID = 15, key = "BACK",     label = "Back",     placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Chest" },
    { slotID = 5,  key = "CHEST",    label = "Chest",    placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Chest" },
    { slotID = 4,  key = nil,        label = "Shirt",    placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Shirt",  dimmed = true },
    { slotID = 19, key = nil,        label = "Tabard",   placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Tabard", dimmed = true },
    { slotID = 9,  key = "WRIST",    label = "Wrist",    placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Wrists" },
}

ns.PAPERDOLL_RIGHT = {
    { slotID = 10, key = "HANDS",   label = "Hands",     placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Hands" },
    { slotID = 6,  key = "WAIST",   label = "Waist",     placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Waist" },
    { slotID = 7,  key = "LEGS",    label = "Legs",      placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Legs" },
    { slotID = 8,  key = "FEET",    label = "Feet",      placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Feet" },
    { slotID = 11, key = "FINGER",  label = "Ring 1",    placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Finger" },
    { slotID = 12, key = "FINGER",  label = "Ring 2",    placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Finger" },
    { slotID = 13, key = "TRINKET", label = "Trinket 1", placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket" },
    { slotID = 14, key = "TRINKET", label = "Trinket 2", placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket" },
}

ns.PAPERDOLL_BOTTOM = {
    { slotID = 16, key = "MAINHAND", label = "Main Hand",       placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-MainHand" },
    { slotID = 17, key = "OFFHAND",  label = "Off Hand",        placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-SecondaryHand" },
    { slotID = 18, key = "RANGED",   label = "Ranged / Relic",  placeholder = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Ranged" },
}

-- All 9 Classic / WoW: Forever classes and every spec/build that has BiS data
-- treeIndex = Classic talent tree (1-3) used for auto-detection; autoDetect = false
-- marks build variants (Shockadin, Survival Melee) that share a tree with another spec.
ns.CLASS_ORDER = {
    "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST",
    "SHAMAN", "MAGE", "WARLOCK", "DRUID",
}

ns.CLASSES = {
    WARRIOR = {
        name = "Warrior",
        specs = {
            { key = "Arms",       name = "Arms",       icon = "Interface\\Icons\\Ability_Warrior_SavageBlow", treeIndex = 1 },
            { key = "Fury",       name = "Fury",       icon = "Interface\\Icons\\Ability_Warrior_InnerRage", treeIndex = 2 },
            { key = "Protection", name = "Protection", icon = "Interface\\Icons\\Ability_Warrior_DefensiveStance", treeIndex = 3 },
        },
    },
    PALADIN = {
        name = "Paladin",
        specs = {
            { key = "Holy",        name = "Holy",        icon = "Interface\\Icons\\Spell_Holy_HolyBolt",        treeIndex = 1 },
            { key = "Protection",  name = "Protection",  icon = "Interface\\Icons\\Spell_Holy_DevotionAura",    treeIndex = 2 },
            { key = "Retribution", name = "Retribution", icon = "Interface\\Icons\\Spell_Holy_AuraOfLight",     treeIndex = 3 },
            { key = "Shockadin",   name = "Shockadin",   icon = "Interface\\Icons\\Spell_Holy_HolySmite",        treeIndex = 1, autoDetect = false },
        },
    },
    HUNTER = {
        name = "Hunter",
        specs = {
            { key = "BeastMastery", name = "Beast Mastery", icon = "Interface\\Icons\\Ability_Hunter_BeastTaming", treeIndex = 1 },
            { key = "Marksmanship", name = "Marksmanship",  icon = "Interface\\Icons\\Ability_Marksmanship", treeIndex = 2 },
            { key = "Survival",     name = "Survival",      icon = "Interface\\Icons\\Ability_Hunter_SwiftStrike", treeIndex = 3 },
            { key = "SurvivalMelee", name = "Survival (Melee)", icon = "Interface\\Icons\\Ability_Hunter_Harpoon", treeIndex = 3, autoDetect = false },
        },
    },
    ROGUE = {
        name = "Rogue",
        specs = {
            { key = "Assassination", name = "Assassination", icon = "Interface\\Icons\\Ability_Rogue_Eviscerate", treeIndex = 1 },
            { key = "Combat",        name = "Combat",        icon = "Interface\\Icons\\Ability_BackStab", treeIndex = 2 },
            { key = "Subtlety",      name = "Subtlety",      icon = "Interface\\Icons\\Ability_Stealth", treeIndex = 3 },
        },
    },
    PRIEST = {
        name = "Priest",
        specs = {
            { key = "Discipline", name = "Discipline", icon = "Interface\\Icons\\Spell_Holy_WordFortitude", treeIndex = 1 },
            { key = "Holy",       name = "Holy",       icon = "Interface\\Icons\\Spell_Holy_Renew", treeIndex = 2 },
            { key = "Shadow",     name = "Shadow",     icon = "Interface\\Icons\\Spell_Shadow_ShadowWordPain", treeIndex = 3 },
        },
    },
    SHAMAN = {
        name = "Shaman",
        specs = {
            { key = "Elemental",   name = "Elemental",   icon = "Interface\\Icons\\Spell_Nature_Lightning", treeIndex = 1 },
            { key = "Enhancement", name = "Enhancement", icon = "Interface\\Icons\\Spell_Nature_LightningShield", treeIndex = 2 },
            { key = "Restoration", name = "Restoration", icon = "Interface\\Icons\\Spell_Nature_MagicImmunity", treeIndex = 3 },
        },
    },
    MAGE = {
        name = "Mage",
        specs = {
            { key = "Arcane", name = "Arcane", icon = "Interface\\Icons\\Spell_Holy_MagicalSentry", treeIndex = 1 },
            { key = "Fire",   name = "Fire",   icon = "Interface\\Icons\\Spell_Fire_FireBolt02", treeIndex = 2 },
            { key = "Frost",  name = "Frost",  icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", treeIndex = 3 },
        },
    },
    WARLOCK = {
        name = "Warlock",
        specs = {
            { key = "Affliction",  name = "Affliction",  icon = "Interface\\Icons\\Spell_Shadow_DeathCoil", treeIndex = 1 },
            { key = "Demonology",  name = "Demonology",  icon = "Interface\\Icons\\Spell_Shadow_SummonFelHunter", treeIndex = 2 },
            { key = "Destruction", name = "Destruction", icon = "Interface\\Icons\\Spell_Shadow_RainOfFire", treeIndex = 3 },
        },
    },
    DRUID = {
        name = "Druid",
        specs = {
            { key = "Balance",     name = "Balance",     icon = "Interface\\Icons\\Spell_Nature_StarFall",     treeIndex = 1 },
            { key = "FeralDPS",    name = "Feral DPS",   icon = "Interface\\Icons\\Ability_Druid_CatForm",      treeIndex = 2, treeNames = { "Feral", "Feral Combat" } },
            { key = "FeralTank",   name = "Feral Tank",  icon = "Interface\\Icons\\Ability_Racial_BearForm",    treeIndex = 2, autoDetect = false },
            { key = "Restoration", name = "Restoration", icon = "Interface\\Icons\\Spell_Nature_HealingTouch", treeIndex = 3 },
        },
    },
}

function ns.GetQualityColorRGB(quality)
    if C_Item and C_Item.GetItemQualityColor and quality then
        local r, g, b = C_Item.GetItemQualityColor(quality)
        if r and g and b then
            return r, g, b
        end
    end
    local c = ns.QUALITY_COLORS[quality or 1] or ns.QUALITY_COLORS[1]
    return c[1], c[2], c[3]
end

function ns.GetClassColorRGB(classFile)
    if RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile] then
        local c = RAID_CLASS_COLORS[classFile]
        return c.r, c.g, c.b
    end
    return 0.92, 0.78, 0.35
end

-- Phases that actually have data for a class/spec/source (falls back to the source's phase list).
function ns.GetAvailablePhases(classFile, specKey, sourceID)
    local srcObj = ns.Data and ns.Data.Sources and ns.Data.Sources[sourceID]
    local srcPhases = srcObj and srcObj.phases or {}
    local R = ns.Data and ns.Data.Rankings
    local specData = R and classFile and specKey and R[classFile] and R[classFile][specKey]
    local srcData = specData and specData[sourceID]
    if not srcData then
        return srcPhases
    end
    local out = {}
    local seen = {}
    for _, p in ipairs(srcPhases) do
        if srcData[p.id] then
            out[#out + 1] = p
            seen[p.id] = true
        end
    end
    for pid in pairs(srcData) do
        if not seen[pid] then
            out[#out + 1] = { id = pid, name = pid }
        end
    end
    if #out == 0 then
        return srcPhases
    end
    return out
end

-- Returns true if the spec key exists for the class.
function ns.IsValidSpec(classFile, specKey)
    local cInfo = classFile and ns.CLASSES[classFile]
    if not cInfo or not specKey then
        return false
    end
    for _, sp in ipairs(cInfo.specs) do
        if sp.key == specKey then
            return true
        end
    end
    return false
end
