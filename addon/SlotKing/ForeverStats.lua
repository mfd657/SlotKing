-- WoW: Forever (level 60) stat conversions, talent node IDs, racials, and buffs.
-- Clean SlotKing table: node IDs and rates were verified against Forever talent /
-- character-sheet behavior. This file is original SlotKing code, not a StatLogic port.
local _, ns = ...

local ForeverStats = {}
ns.ForeverStats = ForeverStats

ForeverStats.HEALTH_PER_STAMINA = 15
ForeverStats.MANA_PER_INTELLECT = 15
ForeverStats.ARMOR_PER_AGILITY = 2
ForeverStats.BLOCK_VALUE_PER_STRENGTH = 0.05
ForeverStats.EXPERTISE_RATING_PER_PERCENT = 10

-- Level-60 melee crit % per point of Agility.
ForeverStats.CRIT_PER_AGI = {
    WARRIOR = 0.0500, PALADIN = 0.0506, HUNTER = 0.0189, ROGUE = 0.0345,
    PRIEST = 0.0500, SHAMAN = 0.0508, MAGE = 0.0514, WARLOCK = 0.0500, DRUID = 0.0500,
}

-- Level-60 spell crit % per point of Intellect.
ForeverStats.SPELL_CRIT_PER_INT = {
    WARRIOR = 0, PALADIN = 0.0167, HUNTER = 0.0165, ROGUE = 0,
    PRIEST = 0.0168, SHAMAN = 0.0169, MAGE = 0.0168, WARLOCK = 0.0165, DRUID = 0.0167,
}

-- Level-60 dodge % per point of Agility. Hunter/Rogue are double melee crit.
ForeverStats.DODGE_PER_AGI = {
    WARRIOR = 0.0500, PALADIN = 0.0506, HUNTER = 0.0378, ROGUE = 0.0690,
    PRIEST = 0.0500, SHAMAN = 0.0508, MAGE = 0.0514, WARLOCK = 0.0500, DRUID = 0.0500,
}

-- Spirit -> mana per 5 seconds after the spirit-50 breakpoint (5 * regen-per-spirit).
ForeverStats.MP5_PER_SPIRIT = {
    PALADIN = 0.625, HUNTER = 0.625, PRIEST = 0.625, SHAMAN = 0.625,
    MAGE = 0.625, WARLOCK = 0.625, DRUID = 0.625,
    WARRIOR = 0, ROGUE = 0,
}

ForeverStats.AP_PER_STR = {
    WARRIOR = 2, PALADIN = 2, SHAMAN = 2, DRUID = 2,
    HUNTER = 1, ROGUE = 1, PRIEST = 1, MAGE = 1, WARLOCK = 1,
}

ForeverStats.AP_PER_AGI = {
    HUNTER = 1, ROGUE = 1,
}

ForeverStats.RAP_PER_AGI = {
    HUNTER = 2, ROGUE = 1, WARRIOR = 1,
}

ForeverStats.CAN_BLOCK = { WARRIOR = true, PALADIN = true, SHAMAN = true }

-- Primary-stat multipliers and conversions keyed by Forever trait node ID.
-- ranks[n] is the bonus at activeRank n (0.10 = +10%).
ForeverStats.CLASS_TALENTS = {
    DRUID = {
        { node = 104911, name = "Living Spirit", kind = "mod", stat = "SPIRIT", ranks = { 0.05, 0.10, 0.15 } },
        { node = 104958, name = "Heart of the Wild", kind = "mod", stat = "INTELLECT", ranks = { 0.02, 0.04, 0.06, 0.08, 0.10 } },
        { node = 104958, name = "Heart of the Wild", kind = "mod", stat = "STRENGTH", ranks = { 0.02, 0.04, 0.06, 0.08, 0.10 }, aura = 768 },
        { node = 104958, name = "Heart of the Wild", kind = "mod", stat = "STAMINA", ranks = { 0.04, 0.08, 0.12, 0.16, 0.20 }, aura = 5487 },
        { node = 104958, name = "Heart of the Wild", kind = "mod", stat = "STAMINA", ranks = { 0.04, 0.08, 0.12, 0.16, 0.20 }, aura = 9634 },
        { node = 104950, name = "Natural Instinct", kind = "convert", from = "INTELLECT", to = "HEALING", ranks = { 0.12, 0.25 } },
        { node = 104942, name = "Thick Hide", kind = "armorFromDefense", ranks = { 0.67, 1.33, 2.00 }, aura = 5487 },
        { node = 104942, name = "Thick Hide", kind = "armorFromDefense", ranks = { 0.67, 1.33, 2.00 }, aura = 9634 },
        { node = 104942, name = "Thick Hide", kind = "armorFromDefense", ranks = { 0.67, 1.33, 2.00 }, aura = 24858 },
    },
    HUNTER = {
        { node = 110859, name = "Lightning Reflexes", kind = "mod", stat = "AGILITY", ranks = { 0.03, 0.06, 0.09, 0.12, 0.15 } },
        { node = 104992, name = "Survivalist", kind = "mod", stat = "HEALTH", ranks = { 0.02, 0.04, 0.06, 0.08, 0.10 } },
        { node = 105008, name = "Careful Aim", kind = "convert", from = "INTELLECT", to = "ATTACK_POWER", ranks = { 0.20, 0.40, 0.60, 0.80, 1.00 } },
        { node = 105008, name = "Careful Aim", kind = "convert", from = "INTELLECT", to = "RANGED_ATTACK_POWER", ranks = { 0.20, 0.40, 0.60, 0.80, 1.00 } },
    },
    MAGE = {
        { node = 105800, name = "Arcane Mind", kind = "mod", stat = "INTELLECT", ranks = { 0.02, 0.04, 0.06, 0.08, 0.10 } },
        { node = 105802, name = "Arcane Resilience", kind = "convert", from = "INTELLECT", to = "ARMOR", ranks = { 0.25, 0.50, 0.75 } },
    },
    PALADIN = {
        { node = 113630, name = "Divine Strength", kind = "mod", stat = "STRENGTH", ranks = { 0.02, 0.04, 0.06, 0.08, 0.10 } },
        { node = 105332, name = "Divine Intellect", kind = "mod", stat = "INTELLECT", ranks = { 0.02, 0.04, 0.06, 0.08, 0.10 } },
        { node = 105630, name = "Toughness", kind = "mod", stat = "ARMOR", ranks = { 0.02, 0.04, 0.06, 0.08, 0.10 } },
        { node = 110882, name = "Champion of the Light", kind = "convert", from = "INTELLECT", to = "SPELL_POWER", ranks = { 0.12, 0.24, 0.36, 0.48, 0.60 } },
        { node = 110874, name = "Shield Specialization", kind = "mod", stat = "BLOCK_VALUE", ranks = { 0.15, 0.30 } },
    },
    PRIEST = {
        { node = 105837, name = "Mental Strength", kind = "mod", stat = "INTELLECT", ranks = { 0.02, 0.04, 0.06, 0.08, 0.10 } },
        { node = 105853, name = "Spiritual Guidance", kind = "convert", from = "SPIRIT", to = "SPELL_POWER", ranks = { 0.05, 0.10, 0.15, 0.20, 0.25 } },
        { node = 105853, name = "Spiritual Guidance", kind = "convert", from = "SPIRIT", to = "HEALING", ranks = { 0.05, 0.10, 0.15, 0.20, 0.25 } },
        { node = 105833, name = "Spirit Tap", kind = "mod", stat = "SPIRIT", value = 1.00, aura = 15271 },
    },
    SHAMAN = {
        { node = 104746, name = "Toughness", kind = "mod", stat = "STAMINA", ranks = { 0.02, 0.04, 0.06, 0.08, 0.10 } },
        { node = 104756, name = "Ancestral Knowledge", kind = "mod", stat = "INTELLECT", ranks = { 0.02, 0.04, 0.06, 0.08, 0.10 } },
        { node = 104737, name = "Improved Reincarnation", kind = "mod", stat = "HEALTH", ranks = { 0.02, 0.04 } },
        { node = 104755, name = "Mental Dexterity", kind = "convert", from = "INTELLECT", to = "ATTACK_POWER", ranks = { 0.33, 0.66, 1.00 } },
        { node = 104744, name = "Mental Quickness", kind = "convert", from = "INTELLECT", to = "SPELL_POWER", ranks = { 0.15, 0.30 } },
        { node = 104744, name = "Mental Quickness", kind = "convert", from = "INTELLECT", to = "HEALING", ranks = { 0.15, 0.30 } },
    },
    WARLOCK = {
        { node = 105907, name = "Demonic Embrace", kind = "mod", stat = "STAMINA", ranks = { 0.03, 0.06, 0.09, 0.12, 0.15 } },
    },
    WARRIOR = {
        { node = 105970, name = "Last Stand", kind = "mod", stat = "HEALTH", value = 0.30, aura = 12976 },
    },
    ROGUE = {},
}

ForeverStats.RACIALS = {
    Human = {
        { kind = "mod", stat = "SPIRIT", value = 0.10 },
    },
    Gnome = {
        { kind = "mod", stat = "MANA", value = 0.05 },
    },
    Tauren = {
        { kind = "mod", stat = "HEALTH", value = 0.05 },
    },
    Orc = {
        { kind = "mod", stat = "ATTACK_POWER", value = 0.10, aura = 20572 },
        { kind = "mod", stat = "SPELL_POWER", value = 0.10, aura = 20572 },
        { kind = "mod", stat = "RANGED_ATTACK_POWER", value = 0.10, aura = 20572 },
    },
}

-- Exclusive groups keep Blessing of Kings from stacking with Greater Blessing of Kings.
ForeverStats.BUFFS = {
    { aura = 20217, group = "AllStats", allStats = 0.10 },
    { aura = 25898, group = "AllStats", allStats = 0.10 },
    { aura = 24425, group = "Zandalar", allStats = 0.15 },
    { aura = 22818, group = "Moxie", stamina = 0.15 },
    { aura = 1326168, spirit = 0.15 },
    { aura = 5487, armor = 1.80, feralAP = true },
    { aura = 9634, armor = 3.60, feralAP = true },
    { aura = 24858, armor = 3.60 },
    { aura = 768, catAP = true },
    { aura = 14893, group = "ArmorBuff", armor = 0.25 },
    { aura = 16177, group = "ArmorBuff", armor = 0.25 },
    { aura = 12328, armor = -0.20 },
}

function ForeverStats.RankValue(entry, rank)
    if not entry then
        return 0
    end
    if entry.ranks then
        if not rank or rank < 1 then
            return 0
        end
        return entry.ranks[rank] or entry.ranks[#entry.ranks] or 0
    end
    if entry.value and rank and rank > 0 then
        return entry.value
    end
    return 0
end
