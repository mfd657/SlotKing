-- Talent-aware live baseline + adjusted-delta engine for Gear Compare.
local _, ns = ...

local StatEngine = {
    talentState = nil,
    liveBaseline = nil,
    liveAvailable = false,
    lastRefresh = 0,
}
ns.StatEngine = StatEngine

local FS = nil

local function Forever()
    FS = FS or ns.ForeverStats
    return FS
end

local function IsSecret(v)
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, v)
        return ok and secret == true
    end
    return false
end

local function SafeNumber(v)
    if v == nil or IsSecret(v) then
        return nil
    end
    local n = tonumber(v)
    if not n then
        return nil
    end
    return n
end

local unpack = unpack or table.unpack

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local packed = { pcall(fn, ...) }
    if not packed[1] then
        return nil
    end
    return unpack(packed, 2, packed.n or #packed)
end

local function PlayerClass()
    if ns.PlayerState and ns.PlayerState.GetPlayerClass then
        local _, classFile = ns.PlayerState:GetPlayerClass()
        if classFile then
            return classFile
        end
    end
    local _, classFile = SafeCall(UnitClass, "player")
    return classFile or "PALADIN"
end

local function PlayerRace()
    local raceName, raceFile = SafeCall(UnitRace, "player")
    return raceFile or raceName or ""
end

local function PlayerLevel()
    return SafeNumber(SafeCall(UnitLevel, "player")) or 60
end

function StatEngine.GetActiveConfigID()
    if C_ClassTalents and C_ClassTalents.GetActiveConfigID then
        local id = SafeCall(C_ClassTalents.GetActiveConfigID)
        if id then
            return id
        end
    end
    if C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup then
        local group = 1
        if GetActiveTalentGroup then
            group = SafeCall(GetActiveTalentGroup) or 1
        end
        return SafeCall(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, group)
    end
    return nil
end

function StatEngine.GetNodeRank(configID, nodeID)
    if not configID or not nodeID then
        return 0
    end
    if not (C_Traits and C_Traits.GetNodeInfo) then
        return 0
    end
    local info = SafeCall(C_Traits.GetNodeInfo, configID, nodeID)
    if type(info) ~= "table" then
        return 0
    end
    local rank = SafeNumber(info.activeRank) or SafeNumber(info.currentRank) or SafeNumber(info.rank) or 0
    if rank < 0 then
        return 0
    end
    return rank
end

local function AuraActive(spellID)
    if not spellID then
        return false
    end
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        local aura = SafeCall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
        if aura then
            return true
        end
    end
    if AuraUtil and AuraUtil.FindAuraBySpellID then
        local name = SafeCall(AuraUtil.FindAuraBySpellID, spellID, "player", "HELPFUL")
        if name then
            return true
        end
    end
    local i = 1
    while UnitBuff do
        local name, _, _, _, _, _, _, _, _, id = SafeCall(UnitBuff, "player", i)
        if not name then
            break
        end
        if id == spellID then
            return true
        end
        i = i + 1
        if i > 80 then
            break
        end
    end
    i = 1
    while UnitAura do
        local name, _, _, _, _, _, _, _, _, id = SafeCall(UnitAura, "player", i, "HELPFUL")
        if not name then
            break
        end
        if id == spellID then
            return true
        end
        i = i + 1
        if i > 80 then
            break
        end
    end
    return false
end
StatEngine.AuraActive = AuraActive

local function AddMod(mult, stat, amount)
    if not stat or not amount or amount == 0 then
        return
    end
    mult[stat] = (mult[stat] or 1) * (1 + amount)
end

function StatEngine.GetIncludeActiveBuffs()
    if ns.GearCompare and ns.GearCompare.GetIncludeActiveBuffs then
        return ns.GearCompare.GetIncludeActiveBuffs()
    end
    return true
end

function StatEngine.RefreshTalentState(opts)
    opts = opts or {}
    local includeBuffs = opts.includeActiveBuffs
    if includeBuffs == nil then
        includeBuffs = StatEngine.GetIncludeActiveBuffs()
    end
    local forever = Forever()
    local classFile = PlayerClass()
    local race = PlayerRace()
    local configID = StatEngine.GetActiveConfigID()
    local ranks = {}
    local talents = forever and forever.CLASS_TALENTS and forever.CLASS_TALENTS[classFile] or {}
    for _, entry in ipairs(talents) do
        if entry.node and ranks[entry.node] == nil then
            ranks[entry.node] = StatEngine.GetNodeRank(configID, entry.node)
        end
    end

    local mult = {
        STRENGTH = 1, AGILITY = 1, STAMINA = 1, INTELLECT = 1, SPIRIT = 1,
        ARMOR = 1, HEALTH = 1, MANA = 1, ATTACK_POWER = 1, RANGED_ATTACK_POWER = 1,
        SPELL_POWER = 1, BLOCK_VALUE = 1,
    }
    local convert = {
        INT_TO_SP = 0, INT_TO_HEAL = 0, INT_TO_AP = 0, INT_TO_RAP = 0, INT_TO_ARMOR = 0,
        SPI_TO_SP = 0, SPI_TO_HEAL = 0,
    }

    local usedGroup = {}
    if includeBuffs and forever and forever.BUFFS then
        for _, buff in ipairs(forever.BUFFS) do
            if AuraActive(buff.aura) then
                local blocked = buff.group and usedGroup[buff.group]
                if not blocked then
                    if buff.group then
                        usedGroup[buff.group] = true
                    end
                    if buff.allStats then
                        AddMod(mult, "STRENGTH", buff.allStats)
                        AddMod(mult, "AGILITY", buff.allStats)
                        AddMod(mult, "STAMINA", buff.allStats)
                        AddMod(mult, "INTELLECT", buff.allStats)
                        AddMod(mult, "SPIRIT", buff.allStats)
                    end
                    if buff.stamina then AddMod(mult, "STAMINA", buff.stamina) end
                    if buff.spirit then AddMod(mult, "SPIRIT", buff.spirit) end
                    if buff.armor then AddMod(mult, "ARMOR", buff.armor) end
                end
            end
        end
    end

    local racials = forever and forever.RACIALS and forever.RACIALS[race]
    if racials then
        for _, entry in ipairs(racials) do
            local auraOK = (not entry.aura) or (includeBuffs and AuraActive(entry.aura))
            if auraOK then
                AddMod(mult, entry.stat, entry.value)
            end
        end
    end

    for _, entry in ipairs(talents) do
        local rank = ranks[entry.node] or 0
        local active = rank > 0
        if entry.aura and ((not includeBuffs) or not AuraActive(entry.aura)) then
            active = false
        end
        if active then
            local value = forever.RankValue(entry, math.max(rank, 1))
            if entry.kind == "mod" then
                AddMod(mult, entry.stat, value)
            elseif entry.kind == "convert" then
                if entry.from == "INTELLECT" and entry.to == "SPELL_POWER" then
                    convert.INT_TO_SP = convert.INT_TO_SP + value
                elseif entry.from == "INTELLECT" and entry.to == "HEALING" then
                    convert.INT_TO_HEAL = convert.INT_TO_HEAL + value
                elseif entry.from == "INTELLECT" and entry.to == "ATTACK_POWER" then
                    convert.INT_TO_AP = convert.INT_TO_AP + value
                elseif entry.from == "INTELLECT" and entry.to == "RANGED_ATTACK_POWER" then
                    convert.INT_TO_RAP = convert.INT_TO_RAP + value
                elseif entry.from == "INTELLECT" and entry.to == "ARMOR" then
                    convert.INT_TO_ARMOR = convert.INT_TO_ARMOR + value
                elseif entry.from == "SPIRIT" and entry.to == "SPELL_POWER" then
                    convert.SPI_TO_SP = convert.SPI_TO_SP + value
                elseif entry.from == "SPIRIT" and entry.to == "HEALING" then
                    convert.SPI_TO_HEAL = convert.SPI_TO_HEAL + value
                end
            end
        end
    end

    local inCat = includeBuffs and AuraActive(768)
    local inBear = includeBuffs and (AuraActive(5487) or AuraActive(9634))
    local state = {
        classFile = classFile,
        race = race,
        level = PlayerLevel(),
        configID = configID,
        ranks = ranks,
        mult = mult,
        convert = convert,
        inCat = inCat,
        inBear = inBear,
        includeActiveBuffs = includeBuffs and true or false,
        dualWield = false,
    }
    if UnitAttackSpeed then
        local _, ohSpeed = SafeCall(UnitAttackSpeed, "player")
        state.dualWield = SafeNumber(ohSpeed) ~= nil and (SafeNumber(ohSpeed) or 0) > 0
    end
    StatEngine.talentState = state
    return state
end

function StatEngine.GetTalentState()
    return StatEngine.talentState or StatEngine.RefreshTalentState()
end

local function ReadUnitStat(index)
    if not UnitStat then
        return nil
    end
    local _, effective = SafeCall(UnitStat, "player", index)
    return SafeNumber(effective)
end

local function MaxSpellBonus(fn)
    if type(fn) ~= "function" then
        return nil
    end
    local best = nil
    for school = 2, 7 do
        local v = SafeNumber(SafeCall(fn, school))
        if v and (not best or v > best) then
            best = v
        end
    end
    return best
end

function StatEngine.ReadLiveBaseline()
    local stats = {}
    local str = ReadUnitStat(1)
    local agi = ReadUnitStat(2)
    local sta = ReadUnitStat(3)
    local int = ReadUnitStat(4)
    local spi = ReadUnitStat(5)
    if not (str and agi and sta and int and spi) then
        StatEngine.liveAvailable = false
        StatEngine.liveBaseline = nil
        return nil
    end
    stats.STRENGTH = str
    stats.AGILITY = agi
    stats.STAMINA = sta
    stats.INTELLECT = int
    stats.SPIRIT = spi

    local health = SafeNumber(SafeCall(UnitHealthMax, "player"))
    local mana = SafeNumber(SafeCall(UnitPowerMax, "player", 0))
    if health then stats.HEALTH = health end
    if mana then stats.MANA = mana end

    if UnitArmor then
        local _, effectiveArmor = SafeCall(UnitArmor, "player")
        local armor = SafeNumber(effectiveArmor)
        if armor then stats.ARMOR = armor end
    end
    if UnitAttackPower then
        local base, pos, neg = SafeCall(UnitAttackPower, "player")
        base, pos, neg = SafeNumber(base), SafeNumber(pos) or 0, SafeNumber(neg) or 0
        if base then
            stats.ATTACK_POWER = base + pos + neg
        end
    end
    if UnitRangedAttackPower then
        local base, pos, neg = SafeCall(UnitRangedAttackPower, "player")
        base, pos, neg = SafeNumber(base), SafeNumber(pos) or 0, SafeNumber(neg) or 0
        if base then
            stats.RANGED_ATTACK_POWER = base + pos + neg
        end
    end

    local sp = MaxSpellBonus(GetSpellBonusDamage)
    if sp then stats.SPELL_POWER = sp end
    local heal = SafeNumber(SafeCall(GetSpellBonusHealing))
    if heal then stats.HEALING = heal end

    local crit = SafeNumber(SafeCall(GetCritChance))
    if crit then stats.CRIT = crit end
    local spellCrit = MaxSpellBonus(GetSpellCritChance)
    if spellCrit then stats.SPELL_CRIT = spellCrit end
    local dodge = SafeNumber(SafeCall(GetDodgeChance))
    if dodge then stats.DODGE = dodge end
    local parry = SafeNumber(SafeCall(GetParryChance))
    if parry then stats.PARRY = parry end
    local block = SafeNumber(SafeCall(GetBlockChance))
    if block then stats.BLOCK = block end

    if GetManaRegen then
        -- Character sheet shows casting regen (second return) as the main MP5 value.
        local baseRegen, castingRegen = SafeCall(GetManaRegen)
        local rate = SafeNumber(castingRegen) or SafeNumber(baseRegen)
        if rate then
            stats.MP5 = math.floor(rate * 5 + 1e-6)
        end
    end
    if GetHitModifier then
        local hit = SafeNumber(SafeCall(GetHitModifier))
        if hit then stats.HIT = hit end
    end
    if GetSpellHitModifier then
        local spellHit = SafeNumber(SafeCall(GetSpellHitModifier))
        if spellHit then stats.SPELL_HIT = spellHit end
    end

    if GetExpertise then
        local mh, oh, ranged = SafeCall(GetExpertise)
        mh, oh, ranged = SafeNumber(mh), SafeNumber(oh), SafeNumber(ranged)
        if mh then
            stats.EXPERTISE = mh
            stats.EXPERTISE_OH = oh or mh
            stats.EXPERTISE_RANGED = ranged or mh
        elseif IsSecret(mh) or (mh == nil and GetExpertise) then
            -- Secret expertise: keep other live stats, mark expertise missing.
            stats.EXPERTISE_SECRET = true
        end
    end

    StatEngine.liveBaseline = stats
    StatEngine.liveAvailable = true
    return stats
end

local PRIMARY_STATS = { "STRENGTH", "AGILITY", "STAMINA", "INTELLECT", "SPIRIT" }

local function AddFlat(dest, src)
    if type(src) ~= "table" then
        return
    end
    for key, value in pairs(src) do
        if type(value) == "number" then
            dest[key] = (dest[key] or 0) + value
        end
    end
end

local function MulPct(dest, src)
    if type(src) ~= "table" then
        return
    end
    for key, value in pairs(src) do
        if type(value) == "number" and value ~= 0 then
            dest[key] = (dest[key] or 1) * (1 + value)
        end
    end
end

function StatEngine.ParseBuffTooltipLines(lines)
    local parsed = { flat = {}, pct = {}, armor = 0, mp5 = 0, crit = 0, spellCrit = 0 }
    if type(lines) ~= "table" then
        return parsed
    end
    for _, raw in ipairs(lines) do
        local text = tostring(raw or "")
        text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
        text = string.gsub(text, "|r", "")
        local n
        n = string.match(text, "[Ii]ncreases all stats by (%d+)%%")
            or string.match(text, "[Ii]ncreases all attributes by (%d+)%%")
        if n then
            n = tonumber(n) / 100
            parsed.pct.STRENGTH = (parsed.pct.STRENGTH or 0) + n
            parsed.pct.AGILITY = (parsed.pct.AGILITY or 0) + n
            parsed.pct.STAMINA = (parsed.pct.STAMINA or 0) + n
            parsed.pct.INTELLECT = (parsed.pct.INTELLECT or 0) + n
            parsed.pct.SPIRIT = (parsed.pct.SPIRIT or 0) + n
        end
        n = string.match(text, "[Ii]ncreases Strength by (%d+)") or string.match(text, "%+(%d+) Strength")
        if n then parsed.flat.STRENGTH = (parsed.flat.STRENGTH or 0) + tonumber(n) end
        n = string.match(text, "[Ii]ncreases Agility by (%d+)") or string.match(text, "%+(%d+) Agility")
        if n then parsed.flat.AGILITY = (parsed.flat.AGILITY or 0) + tonumber(n) end
        n = string.match(text, "[Ii]ncreases Stamina by (%d+)") or string.match(text, "%+(%d+) Stamina")
        if n then parsed.flat.STAMINA = (parsed.flat.STAMINA or 0) + tonumber(n) end
        n = string.match(text, "[Ii]ncreases Intellect by (%d+)") or string.match(text, "%+(%d+) Intellect")
        if n then parsed.flat.INTELLECT = (parsed.flat.INTELLECT or 0) + tonumber(n) end
        n = string.match(text, "[Ii]ncreases Spirit by (%d+)") or string.match(text, "%+(%d+) Spirit")
        if n then parsed.flat.SPIRIT = (parsed.flat.SPIRIT or 0) + tonumber(n) end
        n = string.match(text, "[Ii]ncreases attack power by (%d+)")
            or string.match(text, "[Ii]ncreases melee attack power by (%d+)")
            or string.match(text, "%+(%d+) Attack Power")
        if n then parsed.flat.ATTACK_POWER = (parsed.flat.ATTACK_POWER or 0) + tonumber(n) end
        n = string.match(text, "[Ii]ncreases ranged attack power by (%d+)")
        if n then parsed.flat.RANGED_ATTACK_POWER = (parsed.flat.RANGED_ATTACK_POWER or 0) + tonumber(n) end
        n = string.match(text, "[Ii]ncreases spell power by (%d+)")
            or string.match(text, "damage and healing done by magical spells and effects by up to (%d+)")
        if n then parsed.flat.SPELL_POWER = (parsed.flat.SPELL_POWER or 0) + tonumber(n) end
        n = string.match(text, "[Ii]ncreases armor by (%d+)") or string.match(text, "%+(%d+) Armor")
        if n then parsed.armor = parsed.armor + tonumber(n) end
        n = string.match(text, "[Ii]ncreases armor by (%d+)%%") or string.match(text, "[Aa]rmor increased by (%d+)%%")
        if n then parsed.pct.ARMOR = (parsed.pct.ARMOR or 0) + tonumber(n) / 100 end
        n = string.match(text, "(%d+) mana per 5")
        if n then parsed.mp5 = parsed.mp5 + tonumber(n) end
        n = string.match(text, "[Ii]ncreases health by (%d+)") or string.match(text, "%+(%d+) Health")
        if n then parsed.flat.HEALTH = (parsed.flat.HEALTH or 0) + tonumber(n) end
        n = string.match(text, "[Ii]ncreases mana by (%d+)")
        if n then parsed.flat.MANA = (parsed.flat.MANA or 0) + tonumber(n) end
        n = string.match(text, "critical strike by (%d+)%%")
        if n then parsed.crit = parsed.crit + tonumber(n) end
        n = string.match(text, "spell critical strike by (%d+)%%")
            or string.match(text, "critical strike with spells by (%d+)%%")
        if n then parsed.spellCrit = parsed.spellCrit + tonumber(n) end
        n = string.match(text, "%+(%d+) to all stats") or string.match(text, "all stats by (%d+)")
        if n and not string.find(text, "%%") then
            n = tonumber(n)
            parsed.flat.STRENGTH = (parsed.flat.STRENGTH or 0) + n
            parsed.flat.AGILITY = (parsed.flat.AGILITY or 0) + n
            parsed.flat.STAMINA = (parsed.flat.STAMINA or 0) + n
            parsed.flat.INTELLECT = (parsed.flat.INTELLECT or 0) + n
            parsed.flat.SPIRIT = (parsed.flat.SPIRIT or 0) + n
        end
    end
    return parsed
end

local buffScanTooltip = nil

local function ScanBuffTooltip(index)
    if MOCK_BUFF_TOOLTIPS and MOCK_BUFF_TOOLTIPS[index] then
        return MOCK_BUFF_TOOLTIPS[index]
    end
    if not CreateFrame then
        return nil
    end
    if not buffScanTooltip then
        local ok, tip = pcall(CreateFrame, "GameTooltip", "SlotKingBuffScanTooltip", UIParent, "GameTooltipTemplate")
        if ok then
            buffScanTooltip = tip
        end
    end
    local tip = buffScanTooltip
    if not tip then
        return nil
    end
    local lines = {}
    pcall(function()
        if tip.ClearLines then tip:ClearLines() end
        if tip.SetOwner and UIParent then tip:SetOwner(UIParent, "ANCHOR_NONE") end
        if tip.SetUnitBuff then
            tip:SetUnitBuff("player", index)
        end
    end)
    local count = tip.NumLines and tip:NumLines() or 0
    for i = 1, count do
        local fs = _G["SlotKingBuffScanTooltipTextLeft" .. i]
        local text = fs and fs.GetText and fs:GetText()
        if text then
            lines[#lines + 1] = text
        end
    end
    if tip.Hide then
        pcall(tip.Hide, tip)
    end
    return lines
end

function StatEngine.CollectActiveBuffEffects()
    local forever = Forever()
    local effects = {
        flat = {},
        pct = {
            STRENGTH = 1, AGILITY = 1, STAMINA = 1, INTELLECT = 1, SPIRIT = 1,
            ARMOR = 1, HEALTH = 1, MANA = 1, ATTACK_POWER = 1, RANGED_ATTACK_POWER = 1,
            SPELL_POWER = 1,
        },
        armor = 0,
        mp5 = 0,
        crit = 0,
        spellCrit = 0,
        catAP = false,
        names = {},
    }
    local usedGroup = {}
    local seen = {}

    local function consider(spellID, name, index)
        local key = tostring(spellID or "") .. ":" .. tostring(name or "")
        if seen[key] then
            return
        end
        seen[key] = true
        local entry = forever and forever.LookupBuff and forever.LookupBuff(spellID, name) or nil
        local tip = StatEngine.ParseBuffTooltipLines(ScanBuffTooltip(index) or (entry and entry.tooltip) or nil)
        if not entry and not next(tip.flat) and not next(tip.pct) and tip.armor == 0 and tip.mp5 == 0 then
            return
        end
        local group = entry and entry.group
        if group and usedGroup[group] then
            return
        end
        if group then
            usedGroup[group] = true
        end
        effects.names[#effects.names + 1] = name or (entry and entry.name) or tostring(spellID)
        if entry then
            AddFlat(effects.flat, entry.flat)
            MulPct(effects.pct, entry.pct)
            if entry.allStats then
                MulPct(effects.pct, {
                    STRENGTH = entry.allStats, AGILITY = entry.allStats, STAMINA = entry.allStats,
                    INTELLECT = entry.allStats, SPIRIT = entry.allStats,
                })
            end
            if entry.armor then effects.armor = effects.armor + entry.armor end
            if entry.mp5 then effects.mp5 = effects.mp5 + entry.mp5 end
            if entry.crit then effects.crit = effects.crit + entry.crit end
            if entry.spellCrit then effects.spellCrit = effects.spellCrit + entry.spellCrit end
            if entry.catAP then effects.catAP = true end
        end
        -- Tooltip values win for rank-accurate flats when present.
        if next(tip.flat) then
            for stat, value in pairs(tip.flat) do
                if entry and entry.flat and entry.flat[stat] then
                    effects.flat[stat] = (effects.flat[stat] or 0) - entry.flat[stat] + value
                else
                    effects.flat[stat] = (effects.flat[stat] or 0) + value
                end
            end
        end
        if next(tip.pct) and not (entry and entry.pct) then
            MulPct(effects.pct, tip.pct)
        end
        if tip.armor and tip.armor ~= 0 and not (entry and entry.armor) then
            effects.armor = effects.armor + tip.armor
        end
        if tip.mp5 and tip.mp5 ~= 0 and not (entry and entry.mp5) then
            effects.mp5 = effects.mp5 + tip.mp5
        end
        if tip.crit and tip.crit ~= 0 and not (entry and entry.crit) then
            effects.crit = effects.crit + tip.crit
        end
        if tip.spellCrit and tip.spellCrit ~= 0 and not (entry and entry.spellCrit) then
            effects.spellCrit = effects.spellCrit + tip.spellCrit
        end
    end

    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local i = 1
        while i <= 80 do
            local data = SafeCall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if type(data) ~= "table" then
                break
            end
            consider(SafeNumber(data.spellId) or data.spellId, data.name, i)
            i = i + 1
        end
    elseif C_UnitAuras and C_UnitAuras.GetBuffDataByIndex then
        local i = 1
        while i <= 80 do
            local data = SafeCall(C_UnitAuras.GetBuffDataByIndex, "player", i)
            if type(data) ~= "table" then
                break
            end
            consider(SafeNumber(data.spellId) or data.spellId, data.name, i)
            i = i + 1
        end
    end
    local i = 1
    while UnitBuff do
        local name, _, _, _, _, _, _, _, _, spellID = SafeCall(UnitBuff, "player", i)
        if not name then
            break
        end
        consider(SafeNumber(spellID) or spellID, name, i)
        i = i + 1
        if i > 80 then
            break
        end
    end
    return effects
end

function StatEngine.StripActiveBuffs(stats, talentState)
    if type(stats) ~= "table" then
        return stats
    end
    talentState = talentState or StatEngine.GetTalentState()
    local forever = Forever()
    local classFile = talentState.classFile or PlayerClass()
    local talentMult = talentState.mult or {}
    local convert = talentState.convert or {}
    local effects = StatEngine.CollectActiveBuffEffects()
    StatEngine.lastBuffEffects = effects

    local livePrimary = {}
    for _, key in ipairs(PRIMARY_STATS) do
        livePrimary[key] = stats[key] or 0
    end

    -- Classic/Forever order: flats (gear + buffs) first, then % multipliers.
    -- Reverse: divide out % buffs, then subtract flat buffs scaled by remaining talent/racial multipliers.
    for _, key in ipairs(PRIMARY_STATS) do
        local pct = effects.pct[key] or 1
        if pct == 0 then pct = 1 end
        local unbuffed = (stats[key] or 0) / pct
        local flat = effects.flat[key] or 0
        unbuffed = unbuffed - flat * (talentMult[key] or 1)
        if unbuffed < 0 then unbuffed = 0 end
        stats[key] = math.floor(unbuffed + 1e-6)
    end

    local dStr = (stats.STRENGTH or 0) - livePrimary.STRENGTH
    local dAgi = (stats.AGILITY or 0) - livePrimary.AGILITY
    local dSta = (stats.STAMINA or 0) - livePrimary.STAMINA
    local dInt = (stats.INTELLECT or 0) - livePrimary.INTELLECT
    local dSpi = (stats.SPIRIT or 0) - livePrimary.SPIRIT

    local healthMult = talentMult.HEALTH or 1
    local manaMult = talentMult.MANA or 1
    local armorMult = talentMult.ARMOR or 1

    if stats.HEALTH then
        local healthPct = effects.pct.HEALTH or 1
        if healthPct == 0 then healthPct = 1 end
        stats.HEALTH = stats.HEALTH / healthPct
        stats.HEALTH = stats.HEALTH + dSta * (forever.HEALTH_PER_STAMINA or 15) * healthMult
        stats.HEALTH = stats.HEALTH - (effects.flat.HEALTH or 0)
        if stats.HEALTH < 0 then stats.HEALTH = 0 end
    end
    if stats.MANA then
        stats.MANA = stats.MANA + dInt * (forever.MANA_PER_INTELLECT or 15) * manaMult
        stats.MANA = stats.MANA - (effects.flat.MANA or 0)
        if stats.MANA < 0 then stats.MANA = 0 end
    end

    if stats.ARMOR then
        local armorPct = effects.pct.ARMOR or 1
        if armorPct == 0 then armorPct = 1 end
        stats.ARMOR = stats.ARMOR / armorPct
        stats.ARMOR = stats.ARMOR + dAgi * (forever.ARMOR_PER_AGILITY or 2) * armorMult
        stats.ARMOR = stats.ARMOR + dInt * (convert.INT_TO_ARMOR or 0) * armorMult
        stats.ARMOR = stats.ARMOR - (effects.armor or 0)
        if stats.ARMOR < 0 then stats.ARMOR = 0 end
    end

    local apPerStr = (forever.AP_PER_STR and forever.AP_PER_STR[classFile]) or 1
    local apPerAgi = (forever.AP_PER_AGI and forever.AP_PER_AGI[classFile]) or 0
    if stats.ATTACK_POWER then
        local apPct = effects.pct.ATTACK_POWER or 1
        if apPct == 0 then apPct = 1 end
        stats.ATTACK_POWER = stats.ATTACK_POWER / apPct
        stats.ATTACK_POWER = stats.ATTACK_POWER + dStr * apPerStr + dAgi * apPerAgi + dInt * (convert.INT_TO_AP or 0)
        stats.ATTACK_POWER = stats.ATTACK_POWER - (effects.flat.ATTACK_POWER or 0)
        if effects.catAP then
            -- Cat Form adds 1 AP per Agility; strip that using the live (pre-strip) agility.
            stats.ATTACK_POWER = stats.ATTACK_POWER - (livePrimary.AGILITY or 0)
        end
        if stats.ATTACK_POWER < 0 then stats.ATTACK_POWER = 0 end
    end
    local rapPerAgi = (forever.RAP_PER_AGI and forever.RAP_PER_AGI[classFile]) or 0
    if stats.RANGED_ATTACK_POWER then
        local rapPct = effects.pct.RANGED_ATTACK_POWER or 1
        if rapPct == 0 then rapPct = 1 end
        stats.RANGED_ATTACK_POWER = stats.RANGED_ATTACK_POWER / rapPct
        stats.RANGED_ATTACK_POWER = stats.RANGED_ATTACK_POWER + dAgi * rapPerAgi + dInt * (convert.INT_TO_RAP or 0)
        stats.RANGED_ATTACK_POWER = stats.RANGED_ATTACK_POWER - (effects.flat.RANGED_ATTACK_POWER or effects.flat.ATTACK_POWER or 0)
        if stats.RANGED_ATTACK_POWER < 0 then stats.RANGED_ATTACK_POWER = 0 end
    end

    if stats.SPELL_POWER then
        local spPct = effects.pct.SPELL_POWER or 1
        if spPct == 0 then spPct = 1 end
        stats.SPELL_POWER = stats.SPELL_POWER / spPct
        stats.SPELL_POWER = stats.SPELL_POWER + dInt * (convert.INT_TO_SP or 0) + dSpi * (convert.SPI_TO_SP or 0)
        stats.SPELL_POWER = stats.SPELL_POWER - (effects.flat.SPELL_POWER or 0)
        if stats.SPELL_POWER < 0 then stats.SPELL_POWER = 0 end
    end
    if stats.HEALING then
        stats.HEALING = stats.HEALING + dInt * (convert.INT_TO_HEAL or 0) + dSpi * (convert.SPI_TO_HEAL or 0)
        stats.HEALING = stats.HEALING - (effects.flat.HEALING or effects.flat.SPELL_POWER or 0)
        if stats.HEALING < 0 then stats.HEALING = 0 end
    end

    local critPerAgi = (forever.CRIT_PER_AGI and forever.CRIT_PER_AGI[classFile]) or 0
    local dodgePerAgi = (forever.DODGE_PER_AGI and forever.DODGE_PER_AGI[classFile]) or 0
    local spellCritPerInt = (forever.SPELL_CRIT_PER_INT and forever.SPELL_CRIT_PER_INT[classFile]) or 0
    if stats.CRIT then
        stats.CRIT = stats.CRIT + dAgi * critPerAgi - (effects.crit or 0)
    end
    if stats.SPELL_CRIT then
        stats.SPELL_CRIT = stats.SPELL_CRIT + dInt * spellCritPerInt - (effects.spellCrit or 0)
    end
    if stats.DODGE then
        stats.DODGE = stats.DODGE + dAgi * dodgePerAgi
    end
    if stats.MP5 then
        local mp5PerSpi = (forever.MP5_PER_SPIRIT and forever.MP5_PER_SPIRIT[classFile]) or 0
        stats.MP5 = stats.MP5 + dSpi * mp5PerSpi - (effects.mp5 or 0)
        if stats.MP5 < 0 then stats.MP5 = 0 end
    end
    if stats.BLOCK_VALUE and forever.CAN_BLOCK and forever.CAN_BLOCK[classFile] then
        stats.BLOCK_VALUE = stats.BLOCK_VALUE + dStr * (forever.BLOCK_VALUE_PER_STRENGTH or 0.05) * (talentMult.BLOCK_VALUE or 1)
        if stats.BLOCK_VALUE < 0 then stats.BLOCK_VALUE = 0 end
    end

    return stats
end

function StatEngine.Refresh(opts)
    opts = opts or {}
    if opts.includeActiveBuffs == nil then
        opts.includeActiveBuffs = StatEngine.GetIncludeActiveBuffs()
    end
    StatEngine.RefreshTalentState(opts)
    local live = StatEngine.ReadLiveBaseline()
    if live and not opts.includeActiveBuffs then
        StatEngine.StripActiveBuffs(live, StatEngine.talentState)
        StatEngine.liveBaseline = live
    end
    StatEngine.lastRefresh = GetTime and GetTime() or 0
    return StatEngine.liveBaseline, StatEngine.talentState
end

local function StatDelta(newStats, oldStats, key)
    return ((newStats and newStats[key]) or 0) - ((oldStats and oldStats[key]) or 0)
end

function StatEngine.ComputeAdjustedDelta(newStats, oldStats, talentState, baseline)
    talentState = talentState or StatEngine.GetTalentState()
    local forever = Forever()
    local classFile = talentState.classFile or PlayerClass()
    local mult = talentState.mult or {}
    local convert = talentState.convert or {}
    newStats = newStats or {}
    oldStats = oldStats or {}

    local d = {}
    local function scaledPrimary(key)
        local raw = StatDelta(newStats, oldStats, key)
        return raw * (mult[key] or 1)
    end

    d.STRENGTH = scaledPrimary("STRENGTH")
    d.AGILITY = scaledPrimary("AGILITY")
    d.STAMINA = scaledPrimary("STAMINA")
    d.INTELLECT = scaledPrimary("INTELLECT")
    d.SPIRIT = scaledPrimary("SPIRIT")
    -- Attributes are floored on the sheet. Swap deltas use floor(after) - floor(before),
    -- and derived stats consume that floored attribute change.
    if baseline then
        for _, key in ipairs(PRIMARY_STATS) do
            local before = baseline[key] or 0
            local after = math.floor(before + (d[key] or 0) + 1e-6)
            d[key] = after - math.floor(before + 1e-6)
        end
    else
        for _, key in ipairs(PRIMARY_STATS) do
            d[key] = math.floor((d[key] or 0) + ((d[key] or 0) >= 0 and 1e-6 or -1e-6))
        end
    end

    local healthMult = mult.HEALTH or 1
    local manaMult = mult.MANA or 1
    local armorMult = mult.ARMOR or 1

    d.HEALTH = StatDelta(newStats, oldStats, "HEALTH") * healthMult
        + d.STAMINA * (forever.HEALTH_PER_STAMINA or 15) * healthMult
    d.MANA = StatDelta(newStats, oldStats, "MANA") * manaMult
        + d.INTELLECT * (forever.MANA_PER_INTELLECT or 15) * manaMult

    d.ARMOR = StatDelta(newStats, oldStats, "ARMOR") * armorMult
        + d.AGILITY * (forever.ARMOR_PER_AGILITY or 2) * armorMult
        + d.INTELLECT * (convert.INT_TO_ARMOR or 0) * armorMult

    local apPerStr = (forever.AP_PER_STR and forever.AP_PER_STR[classFile]) or 1
    local apPerAgi = (forever.AP_PER_AGI and forever.AP_PER_AGI[classFile]) or 0
    if classFile == "DRUID" and talentState.inCat then
        apPerAgi = apPerAgi + 1
    end
    local feralDelta = 0
    if talentState.inCat or talentState.inBear then
        feralDelta = StatDelta(newStats, oldStats, "FERAL_AP")
    end
    d.ATTACK_POWER = StatDelta(newStats, oldStats, "ATTACK_POWER")
        + feralDelta
        + d.STRENGTH * apPerStr
        + d.AGILITY * apPerAgi
        + d.INTELLECT * (convert.INT_TO_AP or 0)
    d.ATTACK_POWER = d.ATTACK_POWER * (mult.ATTACK_POWER or 1)

    local rapPerAgi = (forever.RAP_PER_AGI and forever.RAP_PER_AGI[classFile]) or 0
    d.RANGED_ATTACK_POWER = StatDelta(newStats, oldStats, "RANGED_ATTACK_POWER")
        + d.AGILITY * rapPerAgi
        + d.INTELLECT * (convert.INT_TO_RAP or 0)
    d.RANGED_ATTACK_POWER = d.RANGED_ATTACK_POWER * (mult.RANGED_ATTACK_POWER or 1)

    d.SPELL_POWER = StatDelta(newStats, oldStats, "SPELL_POWER")
        + d.INTELLECT * (convert.INT_TO_SP or 0)
        + d.SPIRIT * (convert.SPI_TO_SP or 0)
    d.SPELL_POWER = d.SPELL_POWER * (mult.SPELL_POWER or 1)

    d.HEALING = StatDelta(newStats, oldStats, "HEALING")
        + d.INTELLECT * (convert.INT_TO_HEAL or 0)
        + d.SPIRIT * (convert.SPI_TO_HEAL or 0)

    local critPerAgi = (forever.CRIT_PER_AGI and forever.CRIT_PER_AGI[classFile]) or 0
    local dodgePerAgi = (forever.DODGE_PER_AGI and forever.DODGE_PER_AGI[classFile]) or 0
    local spellCritPerInt = (forever.SPELL_CRIT_PER_INT and forever.SPELL_CRIT_PER_INT[classFile]) or 0
    d.CRIT = StatDelta(newStats, oldStats, "CRIT") + d.AGILITY * critPerAgi
    d.SPELL_CRIT = StatDelta(newStats, oldStats, "SPELL_CRIT") + d.INTELLECT * spellCritPerInt
    d.DODGE = StatDelta(newStats, oldStats, "DODGE") + d.AGILITY * dodgePerAgi

    d.HIT = StatDelta(newStats, oldStats, "HIT")
    d.SPELL_HIT = StatDelta(newStats, oldStats, "SPELL_HIT")
    d.HASTE = StatDelta(newStats, oldStats, "HASTE")
    d.DEFENSE = StatDelta(newStats, oldStats, "DEFENSE")
    d.PARRY = StatDelta(newStats, oldStats, "PARRY")
    d.BLOCK = StatDelta(newStats, oldStats, "BLOCK")
    d.HP5 = StatDelta(newStats, oldStats, "HP5")
    d.ARMOR_PEN = StatDelta(newStats, oldStats, "ARMOR_PEN")
    d.WEAPON_SKILL = StatDelta(newStats, oldStats, "WEAPON_SKILL")
    d.WEAPON_DPS = StatDelta(newStats, oldStats, "WEAPON_DPS")
    d.WEAPON_SPEED = StatDelta(newStats, oldStats, "WEAPON_SPEED")
    d.FIRE_RES = StatDelta(newStats, oldStats, "FIRE_RES")
    d.NATURE_RES = StatDelta(newStats, oldStats, "NATURE_RES")
    d.FROST_RES = StatDelta(newStats, oldStats, "FROST_RES")
    d.SHADOW_RES = StatDelta(newStats, oldStats, "SHADOW_RES")
    d.ARCANE_RES = StatDelta(newStats, oldStats, "ARCANE_RES")

    local mp5PerSpi = (forever.MP5_PER_SPIRIT and forever.MP5_PER_SPIRIT[classFile]) or 0
    d.MP5 = StatDelta(newStats, oldStats, "MP5") + d.SPIRIT * mp5PerSpi

    local bvMult = mult.BLOCK_VALUE or 1
    d.BLOCK_VALUE = StatDelta(newStats, oldStats, "BLOCK_VALUE") * bvMult
    if forever.CAN_BLOCK and forever.CAN_BLOCK[classFile] then
        -- Sheet block value from Strength is floor(Strength / 20).
        local beforeStr = baseline and baseline.STRENGTH or 0
        local afterStr = beforeStr + (d.STRENGTH or 0)
        local beforeBV = math.floor(beforeStr / 20)
        local afterBV = math.floor(afterStr / 20)
        d.BLOCK_VALUE = d.BLOCK_VALUE + (afterBV - beforeBV) * bvMult
    end

    -- Expertise is a flat percent. No talent or primary-stat multiplier.
    d.EXPERTISE = StatDelta(newStats, oldStats, "EXPERTISE")
    d.EXPERTISE_OH = StatDelta(newStats, oldStats, "EXPERTISE")
    if newStats.EXPERTISE_OH or oldStats.EXPERTISE_OH then
        d.EXPERTISE_OH = ((newStats.EXPERTISE_OH or newStats.EXPERTISE or 0) - (oldStats.EXPERTISE_OH or oldStats.EXPERTISE or 0))
    end

    return d
end

function StatEngine.ApplyDelta(baseline, delta)
    local out = {}
    baseline = baseline or {}
    delta = delta or {}
    local keys = {}
    for k in pairs(baseline) do keys[k] = true end
    for k in pairs(delta) do keys[k] = true end
    for k in pairs(keys) do
        if k ~= "EXPERTISE_SECRET" and k ~= "UNBUFFED" and type(baseline[k] or 0) == "number" and type(delta[k] or 0) == "number" then
            local value = (baseline[k] or 0) + (delta[k] or 0)
            if k == "EXPERTISE" or k == "EXPERTISE_OH" or k == "EXPERTISE_RANGED" then
                if value < 0 then value = 0 end
            end
            out[k] = value
        end
    end
    return out
end

function StatEngine.CopyStats(src)
    local out = {}
    if type(src) ~= "table" then
        return out
    end
    for k, v in pairs(src) do
        out[k] = v
    end
    return out
end
