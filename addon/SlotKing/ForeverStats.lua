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

-- Active player buffs that alter the live character sheet. Flat values are the
-- common max-rank Classic/Forever amounts; tooltip scanning overrides them when
-- the live aura text is available. pct values are multipliers (0.10 = +10%).
local function AllStats(n)
    return { STRENGTH = n, AGILITY = n, STAMINA = n, INTELLECT = n, SPIRIT = n }
end
local function AllStatsPct(n)
    return { STRENGTH = n, AGILITY = n, STAMINA = n, INTELLECT = n, SPIRIT = n }
end

ForeverStats.ACTIVE_BUFFS = {
    -- Percent stat buffs
    [20217] = { name = "Blessing of Kings", group = "AllStats", pct = AllStatsPct(0.10) },
    [25898] = { name = "Greater Blessing of Kings", group = "AllStats", pct = AllStatsPct(0.10) },
    [24425] = { name = "Spirit of Zandalar", group = "Zandalar", pct = AllStatsPct(0.15) },
    [22818] = { name = "Mol'dar's Moxie", group = "Moxie", pct = { STAMINA = 0.15 } },
    [1326168] = { name = "Dark Inspiration", pct = { SPIRIT = 0.15 } },
    [15366] = { name = "Songflower Serenade", group = "Songflower", flat = AllStats(15), crit = 5 },
    [22888] = { name = "Rallying Cry of the Dragonslayer", flat = { ATTACK_POWER = 140 }, spellCrit = 10 },
    [16609] = { name = "Warchief's Blessing", flat = { HEALTH = 300 } },

    -- Class / raid flats
    [1459] = { name = "Arcane Intellect", group = "Intellect", flat = { INTELLECT = 31 } },
    [1460] = { name = "Arcane Intellect", group = "Intellect", flat = { INTELLECT = 7 } },
    [1461] = { name = "Arcane Intellect", group = "Intellect", flat = { INTELLECT = 15 } },
    [10156] = { name = "Arcane Intellect", group = "Intellect", flat = { INTELLECT = 22 } },
    [10157] = { name = "Arcane Intellect", group = "Intellect", flat = { INTELLECT = 31 } },
    [23028] = { name = "Arcane Brilliance", group = "Intellect", flat = { INTELLECT = 31 } },
    [1126] = { name = "Mark of the Wild", group = "MotW", flat = AllStats(12), armor = 285 },
    [5232] = { name = "Mark of the Wild", group = "MotW", flat = AllStats(4) },
    [6756] = { name = "Mark of the Wild", group = "MotW", flat = AllStats(6) },
    [5234] = { name = "Mark of the Wild", group = "MotW", flat = AllStats(8) },
    [8907] = { name = "Mark of the Wild", group = "MotW", flat = AllStats(10) },
    [9884] = { name = "Mark of the Wild", group = "MotW", flat = AllStats(12) },
    [9885] = { name = "Mark of the Wild", group = "MotW", flat = AllStats(12), armor = 285 },
    [21849] = { name = "Gift of the Wild", group = "MotW", flat = AllStats(12), armor = 285 },
    [21850] = { name = "Gift of the Wild", group = "MotW", flat = AllStats(12), armor = 285 },
    [1243] = { name = "Power Word: Fortitude", group = "Fortitude", flat = { STAMINA = 3 } },
    [1244] = { name = "Power Word: Fortitude", group = "Fortitude", flat = { STAMINA = 8 } },
    [1245] = { name = "Power Word: Fortitude", group = "Fortitude", flat = { STAMINA = 20 } },
    [2791] = { name = "Power Word: Fortitude", group = "Fortitude", flat = { STAMINA = 32 } },
    [10937] = { name = "Power Word: Fortitude", group = "Fortitude", flat = { STAMINA = 43 } },
    [10938] = { name = "Power Word: Fortitude", group = "Fortitude", flat = { STAMINA = 54 } },
    [21562] = { name = "Prayer of Fortitude", group = "Fortitude", flat = { STAMINA = 54 } },
    [21564] = { name = "Prayer of Fortitude", group = "Fortitude", flat = { STAMINA = 54 } },
    [14752] = { name = "Divine Spirit", group = "Spirit", flat = { SPIRIT = 17 } },
    [14818] = { name = "Divine Spirit", group = "Spirit", flat = { SPIRIT = 23 } },
    [14819] = { name = "Divine Spirit", group = "Spirit", flat = { SPIRIT = 33 } },
    [27841] = { name = "Divine Spirit", group = "Spirit", flat = { SPIRIT = 40 } },
    [27681] = { name = "Prayer of Spirit", group = "Spirit", flat = { SPIRIT = 40 } },
    [19740] = { name = "Blessing of Might", group = "Might", flat = { ATTACK_POWER = 20 } },
    [19834] = { name = "Blessing of Might", group = "Might", flat = { ATTACK_POWER = 35 } },
    [19835] = { name = "Blessing of Might", group = "Might", flat = { ATTACK_POWER = 55 } },
    [19836] = { name = "Blessing of Might", group = "Might", flat = { ATTACK_POWER = 85 } },
    [19837] = { name = "Blessing of Might", group = "Might", flat = { ATTACK_POWER = 115 } },
    [19838] = { name = "Blessing of Might", group = "Might", flat = { ATTACK_POWER = 155 } },
    [25291] = { name = "Blessing of Might", group = "Might", flat = { ATTACK_POWER = 185 } },
    [25782] = { name = "Greater Blessing of Might", group = "Might", flat = { ATTACK_POWER = 185 } },
    [25916] = { name = "Greater Blessing of Might", group = "Might", flat = { ATTACK_POWER = 185 } },
    [19742] = { name = "Blessing of Wisdom", group = "Wisdom", mp5 = 10 },
    [19850] = { name = "Blessing of Wisdom", group = "Wisdom", mp5 = 15 },
    [19852] = { name = "Blessing of Wisdom", group = "Wisdom", mp5 = 20 },
    [19853] = { name = "Blessing of Wisdom", group = "Wisdom", mp5 = 25 },
    [19854] = { name = "Blessing of Wisdom", group = "Wisdom", mp5 = 30 },
    [25290] = { name = "Blessing of Wisdom", group = "Wisdom", mp5 = 33 },
    [25894] = { name = "Greater Blessing of Wisdom", group = "Wisdom", mp5 = 33 },
    [6673] = { name = "Battle Shout", group = "BattleShout", flat = { ATTACK_POWER = 232 } },
    [5242] = { name = "Battle Shout", group = "BattleShout", flat = { ATTACK_POWER = 35 } },
    [6192] = { name = "Battle Shout", group = "BattleShout", flat = { ATTACK_POWER = 55 } },
    [11549] = { name = "Battle Shout", group = "BattleShout", flat = { ATTACK_POWER = 85 } },
    [11550] = { name = "Battle Shout", group = "BattleShout", flat = { ATTACK_POWER = 130 } },
    [11551] = { name = "Battle Shout", group = "BattleShout", flat = { ATTACK_POWER = 185 } },
    [25289] = { name = "Battle Shout", group = "BattleShout", flat = { ATTACK_POWER = 232 } },
    [19506] = { name = "Trueshot Aura", group = "Trueshot", flat = { ATTACK_POWER = 100, RANGED_ATTACK_POWER = 100 } },
    [20905] = { name = "Trueshot Aura", group = "Trueshot", flat = { ATTACK_POWER = 100, RANGED_ATTACK_POWER = 100 } },
    [20906] = { name = "Trueshot Aura", group = "Trueshot", flat = { ATTACK_POWER = 100, RANGED_ATTACK_POWER = 100 } },

    -- Flasks / elixirs / food (tooltip scan fills unknown ranks)
    [17626] = { name = "Flask of the Titans", group = "Flask", flat = { HEALTH = 400 } },
    [17627] = { name = "Flask of Distilled Wisdom", group = "Flask", flat = { MANA = 2000 } },
    [17628] = { name = "Flask of Supreme Power", group = "Flask", flat = { SPELL_POWER = 150 } },
    [17629] = { name = "Flask of Chromatic Resistance", group = "Flask" },
    [24382] = { name = "Spirit of Zanza", group = "Zanza" },
    [24383] = { name = "Swiftness of Zanza", group = "Zanza" },
    [17538] = { name = "Elixir of the Mongoose", group = "BattleElixir", flat = { AGILITY = 25 }, crit = 2 },
    [11405] = { name = "Elixir of Giants", group = "BattleElixir", flat = { STRENGTH = 25 } },
    [11334] = { name = "Elixir of Greater Agility", group = "BattleElixir", flat = { AGILITY = 25 } },
    [11348] = { name = "Elixir of Greater Agility", group = "BattleElixir", flat = { AGILITY = 18 } },
    [11390] = { name = "Arcane Elixir", group = "SpellElixir", flat = { SPELL_POWER = 20 } },
    [17539] = { name = "Greater Arcane Elixir", group = "SpellElixir", flat = { SPELL_POWER = 35 } },
    [3593] = { name = "Elixir of Fortitude", group = "GuardianElixir", flat = { HEALTH = 120 } },
    [16323] = { name = "Juju Power", group = "Juju", flat = { STRENGTH = 30 } },
    [16329] = { name = "Juju Might", group = "Juju", flat = { ATTACK_POWER = 40 } },
    [18125] = { name = "Blessed Sunfruit", group = "Food", flat = { STRENGTH = 10 } },
    [18192] = { name = "Grilled Squid", group = "Food", flat = { AGILITY = 10 } },
    [18141] = { name = "Nightfin Soup", group = "Food", mp5 = 8 },
    [22730] = { name = "Runn Tum Tuber Surprise", group = "Food", flat = { INTELLECT = 10 } },
    [18222] = { name = "Health Food", group = "Food" },

    -- Temporary procs / racial combat buffs
    [20572] = { name = "Blood Fury", pct = { ATTACK_POWER = 0.10, SPELL_POWER = 0.10, RANGED_ATTACK_POWER = 0.10 } },
    [12976] = { name = "Last Stand", pct = { HEALTH = 0.30 } },
    [15271] = { name = "Spirit Tap", pct = { SPIRIT = 1.00 } },
    [12328] = { name = "Death Wish", pct = { ARMOR = -0.20 } },
    [14893] = { name = "Inspiration", group = "ArmorBuff", pct = { ARMOR = 0.25 } },
    [15363] = { name = "Inspiration", group = "ArmorBuff", pct = { ARMOR = 0.25 } },
    [16177] = { name = "Ancestral Fortitude", group = "ArmorBuff", pct = { ARMOR = 0.25 } },
    [16237] = { name = "Ancestral Fortitude", group = "ArmorBuff", pct = { ARMOR = 0.25 } },
    [5487] = { name = "Bear Form", group = "Form", pct = { ARMOR = 1.80 } },
    [9634] = { name = "Dire Bear Form", group = "Form", pct = { ARMOR = 3.60 } },
    [24858] = { name = "Moonkin Form", group = "Form", pct = { ARMOR = 3.60 } },
    [768] = { name = "Cat Form", group = "Form", catAP = true },
}

ForeverStats.BUFF_NAMES = {
    ["Blessing of Kings"] = ForeverStats.ACTIVE_BUFFS[20217],
    ["Greater Blessing of Kings"] = ForeverStats.ACTIVE_BUFFS[25898],
    ["Spirit of Zandalar"] = ForeverStats.ACTIVE_BUFFS[24425],
    ["Arcane Intellect"] = ForeverStats.ACTIVE_BUFFS[10157],
    ["Arcane Brilliance"] = ForeverStats.ACTIVE_BUFFS[23028],
    ["Mark of the Wild"] = ForeverStats.ACTIVE_BUFFS[9885],
    ["Gift of the Wild"] = ForeverStats.ACTIVE_BUFFS[21850],
    ["Power Word: Fortitude"] = ForeverStats.ACTIVE_BUFFS[10938],
    ["Prayer of Fortitude"] = ForeverStats.ACTIVE_BUFFS[21564],
    ["Divine Spirit"] = ForeverStats.ACTIVE_BUFFS[27841],
    ["Prayer of Spirit"] = ForeverStats.ACTIVE_BUFFS[27681],
    ["Blessing of Might"] = ForeverStats.ACTIVE_BUFFS[25291],
    ["Greater Blessing of Might"] = ForeverStats.ACTIVE_BUFFS[25916],
    ["Blessing of Wisdom"] = ForeverStats.ACTIVE_BUFFS[25290],
    ["Greater Blessing of Wisdom"] = ForeverStats.ACTIVE_BUFFS[25894],
    ["Battle Shout"] = ForeverStats.ACTIVE_BUFFS[25289],
    ["Trueshot Aura"] = ForeverStats.ACTIVE_BUFFS[20906],
    ["Rallying Cry of the Dragonslayer"] = ForeverStats.ACTIVE_BUFFS[22888],
    ["Songflower Serenade"] = ForeverStats.ACTIVE_BUFFS[15366],
    ["Flask of the Titans"] = ForeverStats.ACTIVE_BUFFS[17626],
    ["Flask of Distilled Wisdom"] = ForeverStats.ACTIVE_BUFFS[17627],
    ["Flask of Supreme Power"] = ForeverStats.ACTIVE_BUFFS[17628],
    ["Elixir of the Mongoose"] = ForeverStats.ACTIVE_BUFFS[17538],
    ["Elixir of Giants"] = ForeverStats.ACTIVE_BUFFS[11405],
    ["Blood Fury"] = ForeverStats.ACTIVE_BUFFS[20572],
    ["Last Stand"] = ForeverStats.ACTIVE_BUFFS[12976],
    ["Spirit Tap"] = ForeverStats.ACTIVE_BUFFS[15271],
    ["Bear Form"] = ForeverStats.ACTIVE_BUFFS[5487],
    ["Dire Bear Form"] = ForeverStats.ACTIVE_BUFFS[9634],
    ["Moonkin Form"] = ForeverStats.ACTIVE_BUFFS[24858],
    ["Cat Form"] = ForeverStats.ACTIVE_BUFFS[768],
    ["Inspiration"] = ForeverStats.ACTIVE_BUFFS[14893],
    ["Ancestral Fortitude"] = ForeverStats.ACTIVE_BUFFS[16177],
}

function ForeverStats.LookupBuff(spellID, name)
    if spellID and ForeverStats.ACTIVE_BUFFS[spellID] then
        return ForeverStats.ACTIVE_BUFFS[spellID]
    end
    if name and ForeverStats.BUFF_NAMES[name] then
        return ForeverStats.BUFF_NAMES[name]
    end
    return nil
end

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
