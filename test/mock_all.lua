-- Minimal WoW API mock for loading SlotKing under Lua 5.1
local frames = {}; MOCK_FRAMES = frames
_G = _G or getfenv(0)

local Frame = {}
Frame.__index = function(t, k)
    local v = rawget(Frame, k)
    if v ~= nil then return v end
    return function() end
end

function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:GetScript(name) return self.scripts[name] end
function Frame:RegisterEvent(e) self.events[e] = true end
function Frame:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function Frame:Hide() local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:SetWidth(w) self.w = w end
function Frame:SetHeight(h) self.h = h end
function Frame:GetWidth() return self.w or 100 end
function Frame:GetHeight() return self.h or 100 end
function Frame:GetFrameLevel() return 1 end
function Frame:SetPoint(...) self.points = {...} end
function Frame:GetPoint() return "CENTER", UIParent, "CENTER", 0, 0 end
function Frame:CreateFontString() return setmetatable({ shown = true, scripts = {}, events = {} }, Frame) end
function Frame:CreateTexture() return setmetatable({ shown = true, scripts = {}, events = {} }, Frame) end
function Frame:SetBackdrop() end
function Frame:SetText(t) self.text = t end
function Frame:GetText() return self.text or "" end
function Frame:IsOwned() return true end
function Frame:SetFocus() self.focused = true end
function Frame:HighlightText() self.highlighted = true end
function Frame:GetVerticalScroll() return 0 end
function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
function Frame:GetCenter() return rawget(self, "cx") or 500, rawget(self, "cy") or 500 end
function Frame:GetEffectiveScale() return 1 end
function Frame:ClearAllPoints() self.points = nil end
function Frame:SetTexture(t) self.texture = t end
function Frame:NumLines() return self._lineCount or 0 end
function Frame:ClearLines()
    self._lineCount = 0
    self._lines = {}
end
local function FillTooltipLines(tip, key)
    tip._lines = {}
    local itemID = tonumber(key) or (type(key) == "string" and tonumber(string.match(key, "item:(%-?%d+)")))
    local src = MOCK_TOOLTIPS and (MOCK_TOOLTIPS[key] or MOCK_TOOLTIPS[itemID] or (itemID and MOCK_TOOLTIPS[tostring(itemID)]))
    if type(src) == "table" then
        for i, text in ipairs(src) do
            tip._lines[i] = text
            local leftName = (tip.name or "GameTooltip") .. "TextLeft" .. i
            local fs = _G[leftName] or setmetatable({ shown = true, scripts = {}, events = {} }, Frame)
            fs.text = text
            _G[leftName] = fs
        end
        tip._lineCount = #src
    else
        tip._lineCount = 0
    end
end
function Frame:SetHyperlink(link)
    FillTooltipLines(self, link)
end
function Frame:SetItemByID(id)
    FillTooltipLines(self, id)
end

MOCK_FAIL_CREATE = false

function CreateFrame(kind, name, parent, template)
    if MOCK_FAIL_CREATE and name == "SlotKingMainFrame" then error("mock create failure") end
    local f = setmetatable({ kind = kind, name = name, parent = parent, template = template, shown = true, scripts = {}, events = {}, w = 100, h = 100 }, Frame)
    if template == "BackdropTemplate" then f.SetBackdrop = Frame.SetBackdrop end
    if name then _G[name] = f end; frames[#frames + 1] = f
    return f
end

UIParent = CreateFrame("Frame", "UIParent")
DEFAULT_CHAT_FRAME = { AddMessage = function(self, m) print("CHAT: " .. m) end }
UISpecialFrames = {}
NUM_BAG_SLOTS = 4
NUM_BANKBAGSLOTS = 6
BANK_CONTAINER = -1
WOW_PROJECT_ID = 18
WOW_PROJECT_CAMELOT = 18
GameFontNormal = {}; GameFontHighlightSmall = {}; ChatFontNormal = {}

function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
function strtrim(s) return (string.gsub(s, "^%s*(.-)%s*$", "%1")) end

function GetBuildInfo() return "1.60.1", "71427", "Dec 10 2026", 16001 end
C_AddOns = { GetAddOnMetadata = function(n, k) return "0.1.0" end }
function UnitClass() return "Paladin", "PALADIN", 2 end
function UnitLevel() return 60 end
function UnitName() return "Joe" end
function GetRealmName() return "Forever" end
function UnitFactionGroup() return "Alliance" end
function UnitRace() return "Human", "Human" end
MOCK_TOOLTIPS = {}
MOCK_TALENT_RANKS = {}
MOCK_AURAS = {}
MOCK_SECRET = {}
C_ClassTalents = { GetActiveConfigID = function() return 7 end }
C_Traits = {
    GetConfigInfo = function(id) return { treeIDs = { 790 } } end,
    GetGroupDisplayInfoByTreeID = function(t) return { { groupID = 1, displayName = "Holy", orderIndex = 1 }, { groupID = 2, displayName = "Protection", orderIndex = 2 }, { groupID = 3, displayName = "Retribution", orderIndex = 3 } } end,
    GetGroupCurrencyInfo = function(c, g) return { { groupID = 1, currencyInfos = { { spent = 31 } } }, { groupID = 2, currencyInfos = { { spent = 5 } } } } end,
    GetNodeInfo = function(_, nodeID)
        return { activeRank = MOCK_TALENT_RANKS[nodeID] or 0 }
    end,
}
function issecretvalue(v)
    return MOCK_SECRET[v] == true
end
function UnitBuff(_, i)
    local aura = MOCK_AURA_LIST and MOCK_AURA_LIST[i]
    if not aura then return nil end
    return aura.name or "Buff", nil, nil, nil, nil, nil, nil, nil, nil, aura.id
end
local equipped = { [1] = 226981, [5] = 12960, [16] = 2243 }
function GetInventoryItemID(u, s) return equipped[s] end
function GetInventoryItemTexture(u, s) return equipped[s] and 12345 or nil end
function GetInventoryItemQuality(u, s) return equipped[s] and 4 or nil end
function GetInventoryItemLink(u, s)
    local id = equipped[s]
    if not id then return nil end
    local ench = MOCK_ENCHANTS and MOCK_ENCHANTS[s] or 0
    return "|cffa335ee|Hitem:" .. id .. ":" .. ench .. ":0:0:0:0:0:0|h[Mock]|h|r"
end
MOCK_ENCHANTS = {}
MOCK_CONTAINERS = nil
local function mockContainer(bag)
    if MOCK_CONTAINERS and MOCK_CONTAINERS[bag] then
        return MOCK_CONTAINERS[bag]
    end
    return nil
end
C_Container = {
    GetContainerNumSlots = function(b)
        local c = mockContainer(b)
        if c then return c.num or 0 end
        return 16
    end,
    GetContainerItemID = function(b, s)
        local c = mockContainer(b)
        if c then
            local it = c.items and c.items[s]
            return it and it.id or nil
        end
        return (b == 0 and s == 1) and 278453 or nil
    end,
    GetContainerItemLink = function(b, s)
        local c = mockContainer(b)
        if c then
            local it = c.items and c.items[s]
            if not it then return nil end
            return it.link or ("|cffa335ee|Hitem:" .. it.id .. ":0:0:0:0:0:0:0|h[Mock]|h|r")
        end
        if b == 0 and s == 1 then
            return "|cffa335ee|Hitem:278453:0:0:0:0:0:0:0|h[MockBag]|h|r"
        end
        return nil
    end,
}
function GetContainerNumSlots(b) return C_Container.GetContainerNumSlots(b) end
function GetContainerItemID(b, s) return C_Container.GetContainerItemID(b, s) end
function GetContainerItemLink(b, s) return C_Container.GetContainerItemLink(b, s) end

MOCK_ITEM_DB = {}
local function mockItemField(id, field, fallback)
    id = tonumber(id) or (type(id) == "string" and tonumber(string.match(id, "item:(%-?%d+)")))
    local info = id and MOCK_ITEM_DB[id]
    if info and info[field] ~= nil then
        return info[field]
    end
    return fallback
end
C_Item = {
    GetItemInfo = function(id)
        local nid = tonumber(id) or (type(id) == "string" and tonumber(string.match(id, "item:(%-?%d+)"))) or id
        local name = mockItemField(id, "name", "Item " .. tostring(nid))
        local quality = mockItemField(id, "quality", 4)
        local ilvl = mockItemField(id, "ilvl", 60)
        local itemType = mockItemField(id, "itemType", "Armor")
        local subType = mockItemField(id, "subType", "Cloth")
        local equipLoc = mockItemField(id, "equipLoc", "INVTYPE_HEAD")
        local texture = mockItemField(id, "texture", 999)
        return name, "link", quality, ilvl, 60, itemType, subType, 1, equipLoc, texture, 0
    end,
    GetItemInfoInstant = function(id)
        local nid = tonumber(id) or (type(id) == "string" and tonumber(string.match(id, "item:(%-?%d+)"))) or id
        local itemType = mockItemField(id, "itemType", "Armor")
        local subType = mockItemField(id, "subType", "Cloth")
        local equipLoc = mockItemField(id, "equipLoc", "INVTYPE_HEAD")
        local texture = mockItemField(id, "texture", 555)
        local classID = mockItemField(id, "classID", itemType == "Weapon" and 2 or 4)
        local subclassID = mockItemField(id, "subclassID", subType == "Cloth" and 1 or 0)
        return nid, itemType, subType, equipLoc, texture, classID, subclassID
    end,
    GetItemIconByID = function(id) return mockItemField(id, "texture", 555) end,
    IsItemDataCachedByID = function() return true end,
}
MOCK_ITEM_STATS = {}
function GetItemStats(item, dest)
    local id = tonumber(item) or (type(item) == "string" and tonumber(string.match(item, "item:(%-?%d+)")))
    local src = id and MOCK_ITEM_STATS[id] or nil
    dest = dest or {}
    if src then
        for k, v in pairs(src) do dest[k] = v end
    end
    return dest
end
Item = { CreateFromItemID = function(self, id) return { ContinueOnItemLoad = function() end, GetItemName = function() return "Item " .. id end, GetItemQuality = function() return 4 end, GetItemIcon = function() return 555 end } end }
GameTooltip = CreateFrame("GameTooltip", "GameTooltip")
GameTooltip_ShowCompareItem = function() end
function SetPortraitTexture() end
MOCK_CURSOR = { 500, 500 }
function GetCursorPosition() return MOCK_CURSOR[1], MOCK_CURSOR[2] end
MOCK_TIME = 123.45
function GetTime() return MOCK_TIME end
MOCK_IN_INSTANCE = false
MOCK_INSTANCE_TYPE = "none"
function IsInInstance()
    return MOCK_IN_INSTANCE, MOCK_INSTANCE_TYPE
end
MOCK_LOOT_ROLLS = {}
function GetLootRollItemLink(rollID)
    return MOCK_LOOT_ROLLS[rollID]
end
function GetLootRollItemInfo(rollID)
    local link = MOCK_LOOT_ROLLS[rollID]
    return nil, link, 1, 4
end
MOCK_LOOT_SLOTS = {}
function GetNumLootItems()
    return MOCK_LOOT_SLOTS.n or 0
end
function GetLootSlotLink(slot)
    return MOCK_LOOT_SLOTS[slot]
end
MOCK_SOUNDS = {}
function PlaySound(id)
    MOCK_SOUNDS[#MOCK_SOUNDS + 1] = id
    return true
end
SOUNDKIT = { RAID_WARNING = 8959 }
CLASS_ICON_TCOORDS = {}
Minimap = CreateFrame("Minimap", "Minimap")
Minimap:SetSize(140, 140)
SlashCmdList = {}

local ns = {}
local function firstExisting(paths)
    for _, p in ipairs(paths) do
        local f = io.open(p .. "SlotKing.toc", "r")
        if f then f:close(); return p end
    end
    return paths[1]
end
local dir = firstExisting({
    "addon/SlotKing/",
    "/agent/repos/SlotKing/addon/SlotKing/",
    "/workspace/SlotKing/addon/SlotKing/",
})
-- Load in TOC order
local files = {}
for line in io.lines(dir .. "SlotKing.toc") do
    local f = line:match("^%s*([^#%s].-) [%s]*$") or line:match("^%s*([^#%s].-)%s*$")
    if f and f:match("%.lua$") then files[#files+1] = (f:gsub("\\", "/")) end
end
print("TOC files:", #files, table.concat(files, ", "))
for _, f in ipairs(files) do
    local chunk = assert(loadfile(dir .. f))
    chunk("SlotKing", ns)
end

local errors = 0
local function fire(event, ...)
    for _, f in ipairs(MOCK_FRAMES) do
        if f.events[event] and f.scripts.OnEvent then
            local ok, err = pcall(f.scripts.OnEvent, f, event, ...)
            if not ok then errors = errors + 1; print("EVENT ERROR", event, err) end
        end
    end
end

fire("ADDON_LOADED", "SlotKing")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD", true, false)

local slash = SlashCmdList["SLOTKING"]
local checks, fails = 0, 0
local function expect(cond, msg)
    checks = checks + 1
    if not cond then fails = fails + 1; print("FAIL:", msg) end
end

-- Minimap button
local mm = SlotKingMinimapButton
expect(mm ~= nil, "minimap button created")
expect(mm and mm.icon and mm.icon.texture == "Interface\\AddOns\\SlotKing\\Media\\MinimapIcon", "crown icon")
expect(mm and mm.border and mm.border.texture == "Interface\\Minimap\\MiniMap-TrackingBorder", "border texture")
local p = mm.points
print(string.format("minimap default point: %s %s %.1f %.1f (expect bottom-left, angle 220)", tostring(p[1]), tostring(p[3]), p[4], p[5]))
expect(p[4] < 0 and p[5] < 0, "default position bottom-left")

-- left click toggles main frame
expect(not SlotKingMainFrame:IsShown(), "main hidden initially")
mm.scripts.OnClick(mm, "LeftButton")
expect(SlotKingMainFrame:IsShown(), "left-click opens main")
mm.scripts.OnClick(mm, "LeftButton")
expect(not SlotKingMainFrame:IsShown(), "left-click closes main")
-- right click opens log
mm.scripts.OnClick(mm, "RightButton")
expect(SlotKingLogFrame and SlotKingLogFrame:IsShown(), "right-click opens log")
SlotKingLogFrame:Hide()
-- tooltip
mm.scripts.OnEnter(mm)
-- drag to angle 45 (cursor up-right of minimap center)
MOCK_CURSOR = { 560, 560 }
mm.scripts.OnDragStart(mm)
mm.scripts.OnUpdate(mm)
mm.scripts.OnDragStop(mm)
print("drag saved angle:", SlotKingDB.minimap.angle)
expect(math.abs(SlotKingDB.minimap.angle - 45) < 0.01, "drag saves angle 45")
mm.scripts.OnClick(mm, "LeftButton")
expect(not SlotKingMainFrame:IsShown(), "click after drag does not toggle")
p = mm.points
expect(p[4] > 0 and p[5] > 0, "drag moved to top-right")
-- slash toggle
slash("minimap")
expect(SlotKingDB.minimap.hide == true and not mm:IsShown(), "/slotking minimap hides")
slash("minimap")
expect(not SlotKingDB.minimap.hide and mm:IsShown(), "/slotking minimap shows")
slash("help")

-- Iterate every class / spec / source / phase
local B = ns.Browser
local views, emptyViews = 0, 0
local rangedLabels = {}
for _, classFile in ipairs(ns.CLASS_ORDER) do
    local cInfo = ns.CLASSES[classFile]
    B.callbacks.onClassSelect(classFile)
    expect(ns.MainFrame.state.selectedClass == classFile, "class select " .. classFile)
    local visible = 0
    for i, btn in ipairs(B.specButtons) do if btn:IsShown() and btn.specKey then visible = visible + 1 end end
    expect(visible == #cInfo.specs, string.format("spec buttons visible for %s: %d/%d", classFile, visible, #cInfo.specs))
    for _, sp in ipairs(cInfo.specs) do
        B.callbacks.onSpecSelect(sp.key)
        expect(ns.MainFrame.state.selectedSpec == sp.key, "spec select " .. classFile .. "/" .. sp.key)
        for _, src in ipairs(ns.Data.SourceOrder) do
            B.callbacks.onSourceSelect(src)
            local phases = ns.GetAvailablePhases(classFile, sp.key, src)
            for _, ph in ipairs(phases) do
                B.callbacks.onPhaseSelect(ph.id)
                local st = ns.MainFrame.state
                expect(st.selectedSource == src and st.selectedPhase == ph.id, "source/phase " .. src .. "/" .. ph.id)
                ns.MainFrame:Refresh(true)
                ns.PaperDoll:RefreshModel()
                views = views + 1
                local data = ns.Data.Rankings[classFile][sp.key][src][ph.id]
                expect(data ~= nil, "data exists " .. classFile .. sp.key .. src .. ph.id)
                -- slot filter each slot
                for _, s in ipairs(ns.SLOT_LIST) do
                    st.selectedSlot = s.key
                    ns.MainFrame:Refresh(false)
                end
                st.selectedSlot = "ALL"
                ns.MainFrame:Refresh(false)
                local n = 0
                for _, entries in pairs(data or {}) do n = n + #entries end
                if n == 0 then emptyViews = emptyViews + 1 end
            end
        end
    end
    rangedLabels[#rangedLabels+1] = classFile .. "=" .. ns.GetSlotLabel("RANGED", classFile)
end
print("views rendered:", views, "empty:", emptyViews)
print("slot18 labels:", table.concat(rangedLabels, ", "))

-- Phase switch check: wowtbc pre_raid -> wowhead should fall back to phase1
B.callbacks.onClassSelect("MAGE"); B.callbacks.onSpecSelect("Frost")
B.callbacks.onSourceSelect("wowtbc"); B.callbacks.onPhaseSelect("pre_raid")
expect(ns.MainFrame.state.selectedPhase == "pre_raid", "pre_raid selectable on wowtbc")
B.callbacks.onSourceSelect("wowhead")
expect(ns.MainFrame.state.selectedPhase == "phase1", "wowhead falls back to phase1")
B.callbacks.onSourceSelect("wowtbc")

-- Invalid spec from another class gets normalized
ns.MainFrame.state.selectedClass = "DRUID"; ns.MainFrame.state.selectedSpec = "Holy"
ns.MainFrame:Refresh(true)
expect(ns.MainFrame.state.selectedSpec == "Balance", "invalid spec normalized")

-- Spec detection across classes
local trees = {
    WARRIOR = {"Arms", "Fury", "Protection"}, PALADIN = {"Holy", "Protection", "Retribution"},
    HUNTER = {"Beast Mastery", "Marksmanship", "Survival"}, ROGUE = {"Assassination", "Combat", "Subtlety"},
    PRIEST = {"Discipline", "Holy", "Shadow"}, SHAMAN = {"Elemental", "Enhancement", "Restoration"},
    MAGE = {"Arcane", "Fire", "Frost"}, WARLOCK = {"Affliction", "Demonology", "Destruction"},
    DRUID = {"Balance", "Feral Combat", "Restoration"},
}
local savedUC = UnitClass
for classFile, names in pairs(trees) do
    for idx = 1, 3 do
        UnitClass = function() return classFile, classFile, 1 end
        C_Traits.GetGroupDisplayInfoByTreeID = function() return { { groupID = 1, displayName = names[1], orderIndex = 1 }, { groupID = 2, displayName = names[2], orderIndex = 2 }, { groupID = 3, displayName = names[3], orderIndex = 3 } } end
        C_Traits.GetGroupCurrencyInfo = function() local t = {}; for g = 1, 3 do t[g] = { groupID = g, currencyInfos = { { spent = (g == idx) and 31 or 0 } } } end return t end
        local spec = ns.PlayerState:DetectPlayerSpec()
        local expected
        for _, sp in ipairs(ns.CLASSES[classFile].specs) do if sp.treeIndex == idx and sp.autoDetect ~= false then expected = sp.key end end
        expect(spec == expected, string.format("detect %s tree %d -> %s (expected %s)", classFile, idx, tostring(spec), tostring(expected)))
        -- login as that class and init UI
        fire("PLAYER_TALENT_UPDATE")
        ns.MainFrame:InitStateFromPlayer()
        expect(ns.MainFrame.state.selectedClass == classFile and ns.MainFrame.state.selectedSpec == expected, "init state " .. classFile)
        SlotKingMainFrame:Show()
        ns.MainFrame:Refresh(true)
        SlotKingMainFrame:Hide()
    end
end
UnitClass = savedUC

-- Self test
local passed, failed = ns.Debug:RunSelfTest()
print("self-test:", passed, "passed,", failed, "failed")
expect(failed == 0, "self test 0 failures")
for _, line in ipairs(ns.Debug.buffer) do
    if line:find("SelfTest") and line:find("Data tables") then print(line) end
    if line:find("ERROR") then errors = errors + 1; print("LOG ERROR:", line) end
end

print(string.format("RESULT checks=%d fails=%d errors=%d", checks, fails, errors))

-- Enchant data lookup, item-link parsing, and box state
expect(ns.EnchantLogic ~= nil, "EnchantLogic loaded")
expect(ns.Data.Enchants ~= nil and ns.Data.EnchantRecs ~= nil, "enchant data tables loaded")
expect(ns.EnchantLogic.ParseEnchantIdFromLink("|cffa335ee|Hitem:19019:1900:0:0:0:0:0:0|h[x]|h|r") == 1900, "parse crusader enchant id")
expect(ns.EnchantLogic.ParseEnchantIdFromLink("item:12640:2543:0:0:0:0:0:0") == 2543, "parse arcanum enchant id")
expect(ns.EnchantLogic.ParseEnchantIdFromLink("item:12640:0:0:0:0:0:0:0") == nil, "zero enchant id is missing")
expect(ns.EnchantLogic.ParseEnchantIdFromLink(nil) == nil, "nil link -> nil enchant")
expect(ns.EnchantLogic.ParseEnchantIdFromLink("") == nil, "empty link -> nil enchant")

local furyMH = ns.EnchantLogic.GetSlotRecommendation("WARRIOR", "Fury", "wowtbc", "phase1", "MAINHAND")
expect(furyMH and furyMH.id == 20034, "fury wowtbc mainhand recommends Crusader formula 20034")
local crusader = ns.EnchantLogic.GetCatalogEntry(20034)
expect(crusader and crusader.enchantId == 1900, "Crusader catalog maps to enchant id 1900")
expect(crusader and crusader.name:find("Crusader"), "Crusader catalog name")
expect(ns.EnchantLogic.GetSlotRecommendation("WARRIOR", "Fury", "wowtbc", "phase1", "WAIST") == nil, "waist has no fury enchant rec")
expect(ns.EnchantLogic.GetSlotRecommendation("WARRIOR", "Fury", "wowtbc", "phase1", "FINGER") == nil, "rings have no fury enchant rec")
expect(ns.EnchantLogic.GetSlotRecommendation("WARRIOR", "Fury", "wowhead", "phase1", "NECK") ~= nil, "wowhead fury neck enchant exists")

-- Box state: missing / bis / different / no rec
ns.MainFrame.state.selectedClass = "WARRIOR"
ns.MainFrame.state.selectedSpec = "Fury"
ns.MainFrame.state.selectedSource = "wowtbc"
ns.MainFrame.state.selectedPhase = "phase1"
equipped[16] = 2243
MOCK_ENCHANTS[16] = 0
ns.PlayerState:ScanInventory()
local missing = ns.EnchantLogic.GetBoxState(16, "MAINHAND", "WARRIOR", "Fury", "wowtbc", "phase1")
expect(missing and missing.status == "MISSING", "unechanted mainhand is MISSING")
MOCK_ENCHANTS[16] = 1900
ns.PlayerState:ScanInventory()
local bis = ns.EnchantLogic.GetBoxState(16, "MAINHAND", "WARRIOR", "Fury", "wowtbc", "phase1")
expect(bis and bis.status == "BIS", "crusader mainhand is BIS")
MOCK_ENCHANTS[16] = 2564
ns.PlayerState:ScanInventory()
local diff = ns.EnchantLogic.GetBoxState(16, "MAINHAND", "WARRIOR", "Fury", "wowtbc", "phase1")
expect(diff and diff.status == "DIFFERENT", "agility enchant on crusader slot is DIFFERENT")
local noWaist = ns.EnchantLogic.GetBoxState(6, "WAIST", "WARRIOR", "Fury", "wowtbc", "phase1")
expect(noWaist == nil, "waist box state is nil")
equipped[16] = nil
MOCK_ENCHANTS[16] = nil
ns.PlayerState:ScanInventory()
local empty = ns.EnchantLogic.GetBoxState(16, "MAINHAND", "WARRIOR", "Fury", "wowtbc", "phase1")
expect(empty and empty.status == "MISSING" and empty.equippedItemID == nil, "empty mainhand with a rec is MISSING")

-- UI boxes refresh with class/spec/source and equipment
equipped[16] = 2243
MOCK_ENCHANTS[16] = 1900
ns.PlayerState:ScanInventory()
ns.Browser.callbacks.onClassSelect("WARRIOR")
ns.Browser.callbacks.onSpecSelect("Fury")
ns.Browser.callbacks.onSourceSelect("wowtbc")
ns.Browser.callbacks.onPhaseSelect("phase1")
SlotKingMainFrame:Show()
ns.MainFrame:Refresh(true)
local mhBox = ns.PaperDoll.enchantBoxes and ns.PaperDoll.enchantBoxes[16]
expect(mhBox ~= nil, "paperdoll mainhand enchant box created")
expect(mhBox and mhBox:IsShown(), "paperdoll mainhand enchant box shown for fury")
expect(mhBox and mhBox.state and mhBox.state.status == "BIS", "paperdoll mainhand box is BIS when crusader is equipped")
local waistBox = ns.PaperDoll.enchantBoxes and ns.PaperDoll.enchantBoxes[6]
expect(waistBox and not waistBox:IsShown(), "paperdoll waist has no enchant box")
local card = ns.Browser.cardPool[1]
expect(card and card.enchantBox ~= nil, "browser card has enchant box")
-- Find a shown head/mainhand card with a visible box
local shownCardBox = false
for i = 1, #ns.Browser.cardPool do
    local c = ns.Browser.cardPool[i]
    if c:IsShown() and c.enchantBox and c.enchantBox:IsShown() then
        shownCardBox = true
        break
    end
end
expect(shownCardBox, "at least one BiS card shows an enchant box")
ns.Browser.callbacks.onSpecSelect("Arms")
ns.MainFrame:Refresh(true)
expect(ns.PaperDoll.enchantBoxes[16]:IsShown(), "enchant boxes refresh after spec change")
SlotKingMainFrame:Hide()

print(string.format("RESULT checks=%d fails=%d errors=%d", checks, fails, errors))

-- Per-spec "BIS List Last Updated on: <Date>"
local luChecks0 = fails
local datePat = "^%a%a%a %d?%d, %d%d%d%d$"
for _, src in ipairs({ "wowtbc", "wowhead" }) do
    local n = 0
    for _, classFile in ipairs(ns.CLASS_ORDER) do
        for _, sp in ipairs(ns.CLASSES[classFile].specs) do
            n = n + 1
            local d = ns.GetSpecLastUpdated(src, classFile, sp.key)
            expect(type(d) == "string" and d ~= "" and d ~= "Unknown" and d:match(datePat) ~= nil,
                "lastUpdated valid " .. src .. " " .. classFile .. ":" .. sp.key .. " -> " .. tostring(d))
            -- data exists for the spec on this source
            local r = ns.Data.Rankings[classFile] and ns.Data.Rankings[classFile][sp.key]
            expect(r and r[src] ~= nil, "rankings exist " .. src .. " " .. classFile .. ":" .. sp.key)
        end
    end
    expect(n == 30, "30 specs checked for " .. src .. " (got " .. n .. ")")
end
expect(ns.GetSpecLastUpdated("wowtbc", "DRUID", "NoSuchSpec") == "Unknown", "missing spec -> Unknown")
expect(ns.GetSpecLastUpdated("nosuch", "DRUID", "Balance") == "Unknown", "missing source -> Unknown")
expect(ns.GetSpecLastUpdated(nil, nil, nil) == "Unknown", "nil args -> Unknown")

local MF = ns.MainFrame
SlotKingMainFrame:Show()
expect(MF.lastUpdatedText ~= nil, "last-updated label created")
local labelChecks = 0
for _, classFile in ipairs(ns.CLASS_ORDER) do
    ns.Browser.callbacks.onClassSelect(classFile)
    for _, sp in ipairs(ns.CLASSES[classFile].specs) do
        ns.Browser.callbacks.onSpecSelect(sp.key)
        for _, src in ipairs(ns.Data.SourceOrder) do
            ns.Browser.callbacks.onSourceSelect(src)
            local got = MF.lastUpdatedText and MF.lastUpdatedText:GetText() or ""
            local want = "BIS List Last Updated on: " .. ns.GetSpecLastUpdated(src, classFile, sp.key)
            expect(got == want, "label " .. classFile .. "/" .. sp.key .. "/" .. src .. ": '" .. got .. "' expected '" .. want .. "'")
            labelChecks = labelChecks + 1
        end
    end
end
ns.Browser.callbacks.onClassSelect("DRUID"); ns.Browser.callbacks.onSpecSelect("Balance"); ns.Browser.callbacks.onSourceSelect("wowhead")
print("sample label (DRUID Balance, wowhead):", MF.lastUpdatedText:GetText())
ns.Browser.callbacks.onSourceSelect("wowtbc")
print("sample label (DRUID Balance, wowtbc):", MF.lastUpdatedText:GetText())
print("last-updated label checks:", labelChecks)
SlotKingMainFrame:Hide()

print(string.format("RESULT checks=%d fails=%d errors=%d", checks, fails, errors))

-- Gear Compare: scanning, slot matching, AtlasLoot, virtual swaps, stats
local GC = ns.GearCompare
expect(GC ~= nil, "GearCompare loaded")
expect(ns.GearCompareUI ~= nil, "GearCompareUI loaded")
expect(ns.MainFrame.tabBis ~= nil and ns.MainFrame.tabCompare ~= nil, "tab buttons created")
expect(ns.MainFrame.state.selectedTab == "BIS", "default tab is BiS List")

-- Slot equipLoc matching
expect(GC.ItemFitsSlot("INVTYPE_HEAD", 1), "head fits head slot")
expect(not GC.ItemFitsSlot("INVTYPE_HEAD", 5), "head does not fit chest")
expect(GC.ItemFitsSlot("INVTYPE_FINGER", 11) and GC.ItemFitsSlot("INVTYPE_FINGER", 12), "rings fit both finger slots")
expect(not GC.ItemFitsSlot("INVTYPE_TRINKET", 11), "trinket does not fit finger")
expect(GC.ItemFitsSlot("INVTYPE_TRINKET", 13) and GC.ItemFitsSlot("INVTYPE_TRINKET", 14), "trinkets fit both trinket slots")
expect(GC.ItemFitsSlot("INVTYPE_WEAPON", 16) and GC.ItemFitsSlot("INVTYPE_WEAPON", 17), "1H weapon fits MH and OH")
expect(GC.ItemFitsSlot("INVTYPE_2HWEAPON", 16) and not GC.ItemFitsSlot("INVTYPE_2HWEAPON", 17), "2H fits main hand only")
expect(GC.ItemFitsSlot("INVTYPE_WEAPONMAINHAND", 16) and not GC.ItemFitsSlot("INVTYPE_WEAPONMAINHAND", 17), "mainhand-only weapon")
expect(GC.ItemFitsSlot("INVTYPE_WEAPONOFFHAND", 17) and not GC.ItemFitsSlot("INVTYPE_WEAPONOFFHAND", 16), "offhand weapon")
expect(GC.ItemFitsSlot("INVTYPE_SHIELD", 17) and GC.ItemFitsSlot("INVTYPE_HOLDABLE", 17), "shield and holdable fit off hand")
expect(not GC.ItemFitsSlot("INVTYPE_SHIELD", 16), "shield does not fit main hand")
expect(GC.ItemFitsSlot("INVTYPE_RANGED", 18) and GC.ItemFitsSlot("INVTYPE_RANGEDRIGHT", 18), "bows/guns fit ranged")
expect(GC.ItemFitsSlot("INVTYPE_THROWN", 18) and GC.ItemFitsSlot("INVTYPE_RELIC", 18), "thrown and relic fit ranged")
expect(not GC.ItemFitsSlot("INVTYPE_RELIC", 16), "relic does not fit main hand")
expect(GC.ItemFitsSlot("INVTYPE_CLOAK", 15) and GC.ItemFitsSlot("INVTYPE_ROBE", 5), "cloak and robe slots")

-- Tooltip stat parsing (Classic Equip lines)
local k, v = GC.ParseTooltipLine("+14 Strength")
expect(k == "STRENGTH" and v == 14, "parse +14 Strength")
k, v = GC.ParseTooltipLine("Equip: Improves your chance to get a critical strike by 1%.")
expect(k == "CRIT" and v == 1, "parse crit %")
k, v = GC.ParseTooltipLine("Equip: Improves your chance to hit by 2%.")
expect(k == "HIT" and v == 2, "parse hit %")
k, v = GC.ParseTooltipLine("+28 Attack Power")
expect(k == "ATTACK_POWER" and v == 28, "parse attack power")
k, v = GC.ParseTooltipLine("Equip: Increases damage and healing done by magical spells and effects by up to 23.")
expect(k == "SPELL_POWER" and v == 23, "parse spell power")
k, v = GC.ParseTooltipLine("Equip: Restores 5 mana per 5 sec.")
expect(k == "MP5" and v == 5, "parse mp5")
k, v = GC.ParseTooltipLine("Increased Defense +7")
expect(k == "DEFENSE" and v == 7, "parse defense")
k, v = GC.ParseTooltipLine("+4 Sword Skill")
expect(k == "WEAPON_SKILL" and v == 4, "parse weapon skill")
k, v = GC.ParseTooltipLine("120 Armor")
expect(k == "ARMOR" and v == 120, "parse armor")
local parsed = GC.ParseTooltipLines({
    "+10 Strength",
    "Equip: Improves your chance to hit by 1%.",
    "(45.2 damage per second)",
    "Speed 2.60",
})
expect(parsed.STRENGTH == 10 and parsed.HIT == 1, "parse mixed tooltip lines")
expect(parsed.WEAPON_DPS == 45.2 and parsed.WEAPON_SPEED == 2.6, "parse weapon dps/speed")

-- Bag scan + slot filter
MOCK_ITEM_DB[50001] = { name = "Mock Band of Might", quality = 3, ilvl = 60, equipLoc = "INVTYPE_FINGER", itemType = "Armor", subType = "Miscellaneous", classID = 4, subclassID = 0 }
MOCK_ITEM_DB[50002] = { name = "Mock Skull Shield", quality = 3, ilvl = 58, equipLoc = "INVTYPE_SHIELD", itemType = "Armor", subType = "Shields", classID = 4, subclassID = 6 }
MOCK_ITEM_DB[50003] = { name = "Mock Bank Helm", quality = 4, ilvl = 66, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_ITEM_DB[50004] = { name = "Mock Bank Ring", quality = 2, ilvl = 50, equipLoc = "INVTYPE_FINGER", itemType = "Armor", subType = "Miscellaneous", classID = 4, subclassID = 0 }
MOCK_ITEM_DB[50005] = { name = "Mock Lionheart Helm", quality = 4, ilvl = 70, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_ITEM_DB[19019] = { name = "Thunderfury", quality = 5, ilvl = 80, equipLoc = "INVTYPE_WEAPON", itemType = "Weapon", subType = "One-Handed Swords", classID = 2, subclassID = 7 }
MOCK_ITEM_DB[12640] = { name = "Lionheart Helm", quality = 4, ilvl = 61, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_CONTAINERS = {
    [0] = { num = 4, items = { [1] = { id = 50001 }, [2] = { id = 50002 } } },
    [-1] = { num = 8, items = { [1] = { id = 50003 } } },
    [5] = { num = 6, items = { [2] = { id = 50004 } } },
}
local bags = GC:ScanBags()
expect(#bags == 2, "bag scan finds 2 items (got " .. tostring(#bags) .. ")")
local fingerBags = GC:FilterOwnedItems(bags, 11, "BAGS")
expect(#fingerBags == 1 and fingerBags[1].id == 50001, "bag ring matches finger slot")
local ohBags = GC:FilterOwnedItems(bags, 17, "BAGS")
expect(#ohBags == 1 and ohBags[1].id == 50002, "bag shield matches off hand")
local headBags = GC:FilterOwnedItems(bags, 1, "BAGS")
expect(#headBags == 0, "bag ring/shield do not match head")

-- Bank never scanned hint, then BANKFRAME_OPENED persistence and re-scan
if SlotKingDB then SlotKingDB.bankByChar = {} end
expect(not GC:HasBankScan(), "bank not scanned yet")
local groups, meta = GC:GetPickerGroups(1, "", ns.MainFrame.state)
expect(meta.bankHint == "Open your bank once to scan bank items", "bank hint before first scan")
fire("BANKFRAME_OPENED")
expect(GC:HasBankScan(), "BANKFRAME_OPENED marks bank scanned")
local bankItems = GC:GetBankItems()
expect(#bankItems == 2, "bank scan includes main bank + bank bag (got " .. tostring(#bankItems) .. ")")
local cache = SlotKingDB.bankByChar[GC.GetCharacterKey()]
expect(cache and cache.scanned == true and #cache.items == 2, "bank cache persisted per character")
local headBank = GC:FilterOwnedItems(bankItems, 1, "BANK")
expect(#headBank == 1 and headBank[1].id == 50003, "bank helm matches head")
local fingerBank = GC:FilterOwnedItems(bankItems, 12, "BANK")
expect(#fingerBank == 1 and fingerBank[1].id == 50004, "bank ring matches finger 2")

-- Re-scan on next bank open picks up new items
MOCK_CONTAINERS[-1].items[3] = { id = 50005 }
MOCK_CONTAINERS[-1].num = 8
fire("BANKFRAME_OPENED")
bankItems = GC:GetBankItems()
expect(#bankItems == 3, "second bank open rescans (got " .. tostring(#bankItems) .. ")")
fire("BANKFRAME_CLOSED")
MOCK_CONTAINERS[-1].items[4] = { id = 50001 }
fire("PLAYERBANKSLOTS_CHANGED")
expect(#GC:GetBankItems() == 3, "bank slot change ignored while bank closed")
GC.bankOpen = true
fire("PLAYERBANKSLOTS_CHANGED")
expect(#GC:GetBankItems() == 4, "bank slot change rescans while bank open")
groups, meta = GC:GetPickerGroups(1, "", ns.MainFrame.state)
expect(meta.bankScanned == true and meta.bankHint == nil, "bank hint cleared after scan")

-- AtlasLoot adapter: missing fallback + mock databases
_G.AtlasLoot = nil
_G.AtlasLootClassic = nil
_G.AtlasLoot_Data = nil
_G.AtlasLootItems = nil
GC.atlasIndex = nil
GC.atlasIndexBuilding = false
GC.atlasDetected = false
GC.itemMetaCache = {}
expect(not GC:IsAtlasLootDetected(), "AtlasLoot missing is not detected")
expect(#GC:SearchAtlasLoot("helm", 1) == 0, "AtlasLoot search empty when missing")
GC:BeginGearSearch("helm", 1, "PALADIN", ns.MainFrame.state)
GC:FlushAtlasWork()
groups, meta = GC:GetPickerGroups(1, "helm", ns.MainFrame.state)
expect(meta.atlasStatus == "AtlasLoot not detected" or meta.atlasDetected == false, "AtlasLoot not detected status")
-- search still filters local sources
local foundLocal = false
for _, g in ipairs(groups) do
    for _, it in ipairs(g.items or {}) do
        if it.id == 50003 or it.id == 50005 then foundLocal = true end
    end
end
expect(foundLocal, "search filters bank items when AtlasLoot is missing")
GC:ClearGearSearch()

_G.AtlasLoot = {
    ItemDB = {
        Storage = {
            AtlasLootClassic_DungeonsAndRaids = {
                MockMC = {
                    items = {
                        { name = "Ragnaros", [1] = { { 1, 19019 }, { 2, 17182 }, { 3, 19364 } } },
                    },
                },
            },
        },
    },
}
MOCK_ITEM_DB[17182] = { name = "Sulfuras, Hand of Ragnaros", quality = 5, ilvl = 80, equipLoc = "INVTYPE_2HWEAPON", itemType = "Weapon", subType = "Two-Handed Maces", classID = 2, subclassID = 5 }
MOCK_ITEM_DB[19364] = { name = "Ashkandi, Greatsword of the Brotherhood", quality = 4, ilvl = 75, equipLoc = "INVTYPE_2HWEAPON", itemType = "Weapon", subType = "Two-Handed Swords", classID = 2, subclassID = 8 }
GC.atlasIndex = nil
GC.atlasIndexBuilding = false
GC.itemMetaCache = {}
expect(GC:IsAtlasLootDetected(), "AtlasLoot ItemDB detected")
GC:FlushAtlasWork()
local atlasHits = GC:SearchAtlasLoot("19364", 16, nil, "PALADIN")
expect(#atlasHits >= 1 and atlasHits[1].id == 19364, "AtlasLoot search finds item id 19364")
atlasHits = GC:SearchAtlasLoot("Ashkandi", 16, nil, "PALADIN")
expect(#atlasHits >= 1 and atlasHits[1].id == 19364, "AtlasLoot search finds Ashkandi for main hand")
atlasHits = GC:SearchAtlasLoot("Ashkandi", 1, nil, "PALADIN")
expect(#atlasHits == 0, "AtlasLoot search excludes slot-mismatched items")
atlasHits = GC:SearchAtlasLoot("Sulfuras", 16, nil, "PALADIN")
expect(#atlasHits == 0, "AtlasLoot search excludes legendary Sulfuras")
atlasHits = GC:SearchAtlasLoot("Thunderfury", 16, nil, "PALADIN")
expect(#atlasHits == 0, "AtlasLoot search excludes legendary Thunderfury")

_G.AtlasLoot = nil
_G.AtlasLoot_Data = {
    AtlasLootItems = {
        LegacyBoss = {
            { 12640, "INV_Helmet_02", "=q4=Lionheart Helm", "=ds=#s1#" },
        },
    },
}
GC.atlasIndex = nil
GC.atlasIndexBuilding = false
GC.itemMetaCache = {}
expect(GC:IsAtlasLootDetected(), "legacy AtlasLoot_Data detected")
GC:FlushAtlasWork()
atlasHits = GC:SearchAtlasLoot("Lionheart", 1, nil, "PALADIN")
expect(#atlasHits >= 1 and atlasHits[1].id == 12640, "legacy AtlasLoot search finds Lionheart Helm")
_G.AtlasLoot_Data = nil
GC.atlasIndex = nil
GC.atlasIndexBuilding = false
GC.atlasDetected = false
GC:ClearGearSearch()

-- Virtual slot swapping and Reset to Equipped
equipped[1] = 226981
equipped[16] = 2243
ns.PlayerState:ScanInventory()
GC.initialized = false
GC:ResetToEquipped()
expect(GC:GetSlotItem(1) and GC:GetSlotItem(1).itemID == 226981, "compare head defaults to equipped")
expect(GC:GetSlotItem(16) and GC:GetSlotItem(16).itemID == 2243, "compare mainhand defaults to equipped")
expect(not GC:IsSlotChanged(1), "head unchanged after reset")
GC:SetSlotItem(1, 252605, nil, "BIS")
expect(GC:GetSlotItem(1).itemID == 252605, "virtual swap places BiS helm")
expect(GC:IsSlotChanged(1), "head marked changed after virtual swap")
expect(GetInventoryItemID("player", 1) == 226981, "virtual swap does not change real equipment")
MOCK_ITEM_DB[2243] = { name = "Mock 2H", quality = 2, ilvl = 50, equipLoc = "INVTYPE_2HWEAPON", itemType = "Weapon", subType = "Two-Handed Maces", classID = 2, subclassID = 5 }
MOCK_ITEM_DB[50002] = { name = "Mock Skull Shield", quality = 3, ilvl = 58, equipLoc = "INVTYPE_SHIELD", itemType = "Armor", subType = "Shields", classID = 4, subclassID = 6 }
GC:SetSlotItem(16, 2243, nil, "BAGS")
expect(GC:GetSlotItem(17) == nil, "placing a 2H clears compare off hand")
GC:SetSlotItem(17, 50002, nil, "BAGS")
expect(GC:GetSlotItem(17).itemID == 50002, "off hand accepts shield")
expect(GC:GetSlotItem(16) == nil, "placing off hand clears 2H main hand")
GC:ResetToEquipped()
expect(GC:GetSlotItem(1).itemID == 226981 and GC:GetSlotItem(16).itemID == 2243, "Reset to Equipped restores loadout")
expect(not GC:IsSlotChanged(1) and not GC:IsSlotChanged(16), "reset clears changed flags")

-- Stat totals and deltas
MOCK_ITEM_STATS[226981] = { ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 8, RESISTANCE0_NAME = 100 }
MOCK_ITEM_STATS[252605] = { ITEM_MOD_INTELLECT_SHORT = 24, ITEM_MOD_STAMINA_SHORT = 8, RESISTANCE0_NAME = 120 }
MOCK_ITEM_STATS[2243] = { ITEM_MOD_STRENGTH_SHORT = 5 }
GC:ResetToEquipped()
local cmp = GC:GetStatComparison()
expect((cmp.compare.INTELLECT or 0) == (cmp.equipped.INTELLECT or 0), "reset loadout intellect matches equipped")
GC:SetSlotItem(1, 252605, nil, "BIS")
cmp = GC:GetStatComparison()
expect(cmp.compare.INTELLECT == 24, "compare intellect total is 24 (got " .. tostring(cmp.compare.INTELLECT) .. ")")
expect(cmp.equipped.INTELLECT == 10, "equipped intellect total is 10")
local intelLine
for _, line in ipairs(cmp.lines) do
    if line.key == "INTELLECT" then intelLine = line end
end
expect(intelLine and intelLine.delta == 14, "intellect delta +14")
expect(GC.FormatStatDelta(intelLine) == "+14", "format +14 intellect delta")
local armorLine
for _, line in ipairs(cmp.lines) do
    if line.key == "ARMOR" then armorLine = line end
end
expect(armorLine and armorLine.delta == 20, "armor delta +20")

-- UI tab switch keeps BiS paperdoll intact and opens compare
SlotKingMainFrame:Show()
ns.MainFrame:SetTab("COMPARE")
expect(ns.MainFrame.state.selectedTab == "COMPARE", "SetTab COMPARE")
expect(ns.GearCompareUI.panel and ns.GearCompareUI.panel:IsShown(), "compare panel shown")
expect(ns.PaperDoll.panel and not ns.PaperDoll.panel:IsShown(), "BiS paperdoll hidden on compare tab")
expect(ns.Browser.panel and not ns.Browser.panel:IsShown(), "BiS browser hidden on compare tab")
ns.GearCompareUI:Refresh()
expect(ns.GearCompareUI.slotButtons and #ns.GearCompareUI.slotButtons == 19, "compare paperdoll has 19 slot buttons")
ns.MainFrame:SetTab("BIS")
expect(ns.PaperDoll.panel:IsShown() and ns.Browser.panel:IsShown(), "BiS view restored")
expect(not ns.GearCompareUI.panel:IsShown(), "compare panel hidden on BiS tab")
expect(ns.PaperDoll.enchantBoxes and ns.PaperDoll.enchantBoxes[16] ~= nil, "BiS enchant boxes still present")
SlotKingMainFrame:Hide()

-- Quality / slot / class usability filters
expect(GC.IsSearchQuality(3) and GC.IsSearchQuality(4), "rare and epic are searchable qualities")
expect(not GC.IsSearchQuality(0) and not GC.IsSearchQuality(1) and not GC.IsSearchQuality(2) and not GC.IsSearchQuality(5), "poor/common/uncommon/legendary excluded")

MOCK_ITEM_DB[61001] = { name = "Mock Cloth Helm", quality = 3, ilvl = 55, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Cloth", classID = 4, subclassID = 1 }
MOCK_ITEM_DB[61002] = { name = "Mock Leather Helm", quality = 3, ilvl = 56, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Leather", classID = 4, subclassID = 2 }
MOCK_ITEM_DB[61003] = { name = "Mock Mail Helm", quality = 4, ilvl = 62, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Mail", classID = 4, subclassID = 3 }
MOCK_ITEM_DB[61004] = { name = "Mock Plate Helm", quality = 4, ilvl = 63, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_ITEM_DB[61005] = { name = "Mock Green Helm", quality = 2, ilvl = 40, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Cloth", classID = 4, subclassID = 1 }
MOCK_ITEM_DB[61006] = { name = "Mock Mage Wand", quality = 3, ilvl = 50, equipLoc = "INVTYPE_RANGEDRIGHT", itemType = "Weapon", subType = "Wands", classID = 2, subclassID = 19 }
MOCK_ITEM_DB[61007] = { name = "Mock Hunter Bow", quality = 3, ilvl = 51, equipLoc = "INVTYPE_RANGED", itemType = "Weapon", subType = "Bows", classID = 2, subclassID = 2 }
MOCK_ITEM_DB[61008] = { name = "Mock Paladin Libram", quality = 3, ilvl = 52, equipLoc = "INVTYPE_RELIC", itemType = "Armor", subType = "Librams", classID = 4, subclassID = 7 }
MOCK_ITEM_DB[61009] = { name = "Mock Warrior Axe", quality = 4, ilvl = 64, equipLoc = "INVTYPE_WEAPON", itemType = "Weapon", subType = "One-Handed Axes", classID = 2, subclassID = 0 }
MOCK_ITEM_DB[61010] = { name = "Mock Rogue Dagger", quality = 3, ilvl = 53, equipLoc = "INVTYPE_WEAPON", itemType = "Weapon", subType = "Daggers", classID = 2, subclassID = 15 }
MOCK_ITEM_DB[61011] = { name = "Mock Class Trinket", quality = 4, ilvl = 70, equipLoc = "INVTYPE_TRINKET", itemType = "Armor", subType = "Miscellaneous", classID = 4, subclassID = 0 }
MOCK_ITEM_DB[61012] = { name = "Mock Holy Shield", quality = 3, ilvl = 54, equipLoc = "INVTYPE_SHIELD", itemType = "Armor", subType = "Shields", classID = 4, subclassID = 6 }
GC.itemMetaCache = {}
GC.itemClassRestrictions = { [61011] = { WARRIOR = true } }

expect(GC.ItemPassesSearchFilters(61001, 1, "MAGE"), "mage can search cloth helm")
expect(not GC.ItemPassesSearchFilters(61004, 1, "MAGE"), "mage cannot search plate helm")
expect(not GC.ItemPassesSearchFilters(61002, 1, "MAGE"), "mage cannot search leather helm")
expect(GC.ItemPassesSearchFilters(61004, 1, "WARRIOR"), "warrior can search plate helm")
expect(GC.ItemPassesSearchFilters(61003, 1, "HUNTER"), "hunter can search mail helm")
expect(not GC.ItemPassesSearchFilters(61004, 1, "HUNTER"), "hunter cannot search plate helm")
expect(GC.ItemPassesSearchFilters(61004, 1, "PALADIN"), "paladin can search plate helm")
expect(GC.ItemPassesSearchFilters(61002, 1, "ROGUE"), "rogue can search leather helm")
expect(not GC.ItemPassesSearchFilters(61003, 1, "ROGUE"), "rogue cannot search mail helm")
expect(not GC.ItemPassesSearchFilters(61005, 1, "MAGE"), "uncommon helm excluded from search")
expect(GC.ItemPassesSearchFilters(61001, 1, "MAGE") and not GC.ItemFitsSlot("INVTYPE_HEAD", 5), "head item does not pass chest slot")
expect(not GC.ItemPassesSearchFilters(61001, 5, "MAGE"), "cloth helm excluded from chest search")
expect(GC.ItemPassesSearchFilters(61006, 18, "MAGE"), "mage can search wand")
expect(not GC.ItemPassesSearchFilters(61006, 18, "WARRIOR"), "warrior cannot search wand")
expect(GC.ItemPassesSearchFilters(61007, 18, "HUNTER"), "hunter can search bow")
expect(not GC.ItemPassesSearchFilters(61007, 18, "MAGE"), "mage cannot search bow")
expect(GC.ItemPassesSearchFilters(61008, 18, "PALADIN"), "paladin can search libram")
expect(not GC.ItemPassesSearchFilters(61008, 18, "WARRIOR"), "warrior cannot search libram")
expect(GC.ItemPassesSearchFilters(61009, 16, "WARRIOR"), "warrior can search 1H axe")
expect(not GC.ItemPassesSearchFilters(61009, 16, "MAGE"), "mage cannot search axe")
expect(not GC.ItemPassesSearchFilters(61010, 16, "PALADIN"), "paladin cannot search dagger")
expect(GC.ItemPassesSearchFilters(61010, 16, "ROGUE"), "rogue can search dagger")
expect(GC.ItemPassesSearchFilters(61010, 17, "ROGUE"), "rogue can dual-wield dagger in off hand")
expect(not GC.ItemPassesSearchFilters(61010, 17, "PALADIN"), "paladin cannot dual-wield dagger")
expect(GC.ItemPassesSearchFilters(61012, 17, "PALADIN"), "paladin can search shield")
expect(not GC.ItemPassesSearchFilters(61012, 17, "MAGE"), "mage cannot search shield")
expect(not GC.ItemPassesSearchFilters(61012, 17, "ROGUE"), "rogue cannot search shield")
expect(GC.ItemPassesSearchFilters(61011, 13, "WARRIOR"), "warrior class trinket allowed for warrior")
expect(not GC.ItemPassesSearchFilters(61011, 13, "MAGE"), "warrior class trinket excluded for mage")

-- Explicit Search button: typing does not search; Search / Enter does; clearing resets
SlotKingMainFrame:Show()
ns.MainFrame:SetTab("COMPARE")
local UI = ns.GearCompareUI
expect(UI.searchBtn ~= nil, "Search button created")
expect(UI.searchBox ~= nil, "search box created")
GC:ClearGearSearch()
UI.searchActive = false
UI.searchBox:SetText("helm")
if UI.searchBox.scripts.OnTextChanged then
    UI.searchBox.scripts.OnTextChanged(UI.searchBox)
end
expect((GC.submittedQuery or "") == "", "typing does not submit a search")
expect(not GC.searchPending, "typing does not start AtlasLoot scan")
UI:RefreshPicker()
expect(not UI.searchActive, "picker stays on default list while typing")

-- Chunked AtlasLoot index/search: large mock DB must not finish in a single small step
local bulkItems = {}
for i = 1, 240 do
    local id = 62000 + i
    bulkItems[i] = { ((i - 1) % 40) + 1, id }
    MOCK_ITEM_DB[id] = {
        name = "Bulk Helm " .. i,
        quality = (i % 2 == 0) and 4 or 3,
        ilvl = 40 + (i % 30),
        equipLoc = "INVTYPE_HEAD",
        itemType = "Armor",
        subType = "Plate",
        classID = 4,
        subclassID = 4,
    }
end
_G.AtlasLoot = {
    ItemDB = {
        Storage = {
            Bulk = { items = bulkItems },
        },
    },
}
GC.atlasIndex = nil
GC.atlasIndexBuilding = false
GC.itemMetaCache = {}
GC:StartAtlasIndexBuild()
expect(GC.atlasIndexBuilding == true, "AtlasLoot index build starts asynchronously")
local finishedEarly = GC:StepAtlasIndex(8)
expect(not finishedEarly and GC.atlasIndexBuilding, "chunked index step does not finish a large AtlasLoot tree")
GC:FlushAtlasWork()
expect(GC.atlasIndex ~= nil and #GC.atlasIndex >= 240, "flushed AtlasLoot index contains bulk helms")

GC:StartAtlasSearch("Bulk", 1, "PALADIN")
local searchDone = GC:StepAtlasSearch(10)
expect(not searchDone and GC.atlasSearch ~= nil, "chunked AtlasLoot search does not finish in one small step")
GC:FlushAtlasWork()

-- Search button submits and sorts by iLvl desc
UI.searchBox:SetText("Bulk Helm")
UI.searchBtn.scripts.OnClick(UI.searchBtn)
expect(GC.submittedQuery == "Bulk Helm", "Search button submits query")
expect(GC.searchPending == true or GC.atlasSearch ~= nil or #(GC.searchResults or {}) > 0, "Search button starts gear search")
GC:FlushAtlasWork()
UI:RefreshPicker()
expect(not GC.searchPending, "chunked search completes after flush")
expect(#GC.searchResults >= 240, "search finds bulk helms (got " .. tostring(#GC.searchResults) .. ")")
local sorted = true
for i = 2, #GC.searchResults do
    local prev, cur = GC.searchResults[i - 1], GC.searchResults[i]
    if (prev.ilvl or 0) < (cur.ilvl or 0) then
        sorted = false
        break
    end
    if (prev.ilvl or 0) == (cur.ilvl or 0) and string.lower(prev.name or "") > string.lower(cur.name or "") then
        sorted = false
        break
    end
end
expect(sorted, "search results sorted by iLvl descending then name")
expect(UI.visibleSearchCount == 15, "initial search page shows 15 items")
local shownRows = 0
for i = 1, #UI.pickerRows do
    if UI.pickerRows[i]:IsShown() then shownRows = shownRows + 1 end
end
expect(shownRows == 15, "picker renders 15 search rows initially (got " .. tostring(shownRows) .. ")")
expect(UI.statusText and UI.statusText:GetText() and UI.statusText:GetText():find("Showing 15 of", 1, true), "status shows first page count")

UI.visibleSearchCount = 15
UI.searchActive = true
UI.visibleSearchCount = math.min(#GC.searchResults, UI.visibleSearchCount + 15)
UI:RefreshPicker()
shownRows = 0
for i = 1, #UI.pickerRows do
    if UI.pickerRows[i]:IsShown() then shownRows = shownRows + 1 end
end
expect(shownRows == 30, "second page shows 30 search rows (got " .. tostring(shownRows) .. ")")
expect(UI.statusText:GetText():find("Showing 30 of", 1, true), "status shows second page count")

-- Enter also submits search
UI.searchBox:SetText("Lionheart")
UI.searchBox.scripts.OnEnterPressed(UI.searchBox)
expect(GC.submittedQuery == "Lionheart", "Enter submits search")
GC:FlushAtlasWork()

-- Clearing the query restores the default list
UI.searchBox:SetText("")
UI.searchBox.scripts.OnTextChanged(UI.searchBox)
expect((GC.submittedQuery or "") == "", "clearing query resets submitted search")
expect(not UI.searchActive, "clearing query leaves search mode")

_G.AtlasLoot = nil
GC.atlasIndex = nil
GC.atlasIndexBuilding = false
GC.atlasDetected = false
GC:ClearGearSearch()
ns.MainFrame:SetTab("BIS")
SlotKingMainFrame:Hide()

MOCK_CONTAINERS = nil
print(string.format("RESULT checks=%d fails=%d errors=%d", checks, fails, errors))

-- Talent-aware live baseline, Expertise, gems/enchants, secret fallback, BiS toggle
expect(ns.ForeverStats ~= nil, "ForeverStats loaded")
expect(ns.StatEngine ~= nil, "StatEngine loaded")
expect(ns.ForeverStats.HEALTH_PER_STAMINA == 15, "Forever health per stamina is 15")
expect(ns.ForeverStats.EXPERTISE_RATING_PER_PERCENT == 10, "Forever expertise rating conversion is 10")

k, v = GC.ParseTooltipLine("Equip: Reduces chance to be Dodged or Parried by 1.2%.")
expect(k == "EXPERTISE" and v == 1.2, "parse expertise percent tooltip")
k, v = GC.ParseTooltipLine("Reduces chance to be dodged or parried by 0.5%")
expect(k == "EXPERTISE" and v == 0.5, "parse lowercase expertise tooltip")
local socketParsed = GC.ParseTooltipLines({ "Socket Bonus: +4 Strength", "+8 Stamina", "+6 Intellect" })
expect(socketParsed.STRENGTH == 4 and socketParsed.STAMINA == 8 and socketParsed.INTELLECT == 6, "parse socket bonus and gem lines")
local kit = GC.ParseTooltipLines({ "+4 Strength and +6 Stamina" })
expect((kit.STRENGTH or 0) == 4 and (kit.STAMINA or 0) == 6, "parse combined armor kit line")
local enchStats = GC.ParseEnchantText("Strength +8")
expect(enchStats.STRENGTH == 8, "parse arcanum Strength +8")
enchStats = GC.ParseEnchantText("Stamina +1 and Armor +8")
expect(enchStats.STAMINA == 1 and enchStats.ARMOR == 8, "parse armor kit enchant text")
enchStats = GC.ParseEnchantText("Crusader. Heal self for 100 and Increases Strength by 100 for 15 sec.")
expect(enchStats.STRENGTH == nil, "crusader proc is not a static strength bonus")

-- Expertise GetItemStats rating fallback: 12 rating -> 1.2%
MOCK_ITEM_STATS[278921] = { ITEM_MOD_EXPERTISE_RATING = 10 }
local expStats = GC.GetItemStatsTable(278921, "item:278921:0:0:0:0:0:0:0")
expect(math.abs((expStats.EXPERTISE or 0) - 1.0) < 0.001, "expertise rating 10 converts to 1.0% (got " .. tostring(expStats.EXPERTISE) .. ")")
MOCK_TOOLTIPS["|cffa335ee|Hitem:280899:0:0:0:0:0:0:0|h[Gauntlets]|h|r"] = {
    "Gauntlets of Glory",
    "+12 Strength",
    "Equip: Reduces chance to be Dodged or Parried by 1.2%.",
}
MOCK_ITEM_STATS[280899] = { ITEM_MOD_STRENGTH_SHORT = 12, ITEM_MOD_EXPERTISE_RATING = 12 }
expStats = GC.GetItemStatsTable(280899, "|cffa335ee|Hitem:280899:0:0:0:0:0:0:0|h[Gauntlets]|h|r")
expect(math.abs((expStats.EXPERTISE or 0) - 1.2) < 0.001, "tooltip expertise percent wins over rating")
expect(expStats.STRENGTH == 12, "tooltip/base strength kept with expertise")

-- Gems / enchants: GetItemStats returns base Int 10, tooltip of the full link includes gem + enchant
MOCK_ITEM_DB[70001] = { name = "Gemmed Helm", quality = 4, ilvl = 66, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_ITEM_STATS[70001] = { ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 8 }
MOCK_ITEM_STATS[70002] = { ITEM_MOD_INTELLECT_SHORT = 4 }
local gemLink = "|cffa335ee|Hitem:70001:1509:70002:0:0:0:0:0|h[Gemmed Helm]|h|r"
MOCK_TOOLTIPS[gemLink] = {
    "Gemmed Helm",
    "+20 Intellect",
    "+8 Stamina",
    "Socket Bonus: +2 Intellect",
}
local gemmed = GC.GetItemStatsTable(70001, gemLink)
expect(gemmed.INTELLECT == 22, "full link tooltip keeps gemmed/enchanted intellect (got " .. tostring(gemmed.INTELLECT) .. ")")
-- No tooltip: add gem + enchant from the item link (Arcanum of Voracity intellect = 1509)
MOCK_TOOLTIPS[gemLink] = nil
MOCK_ITEM_DB[70002] = { name = "Mock Int Gem", quality = 3, ilvl = 60, equipLoc = "", itemType = "Gem", subType = "Intellect", classID = 3, subclassID = 0 }
gemmed = GC.GetItemStatsTable(70001, gemLink)
expect((gemmed.INTELLECT or 0) >= 22, "link gem + intellect arcanum raise intellect without tooltip (got " .. tostring(gemmed.INTELLECT) .. ")")

-- Apply BiS Enchants toggle: unenchanted candidate helm gets Voracity +8 Str for Arms warrior
ns.MainFrame.state.selectedClass = "WARRIOR"
ns.MainFrame.state.selectedSpec = "Arms"
ns.MainFrame.state.selectedSource = "wowtbc"
ns.MainFrame.state.selectedPhase = "phase1"
MOCK_ITEM_DB[252605] = { name = "BiS Helm", quality = 4, ilvl = 70, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_ITEM_STATS[252605] = { ITEM_MOD_INTELLECT_SHORT = 24, ITEM_MOD_STAMINA_SHORT = 8, RESISTANCE0_NAME = 120, ITEM_MOD_STRENGTH_SHORT = 10 }
GC.SetApplyBisEnchants(false)
expect(GC.GetApplyBisEnchants() == false, "BiS enchant toggle defaults off")
local plain = GC.GetItemStatsTable(252605, "item:252605:0:0:0:0:0:0:0", { slotID = 1, applyBisEnchant = false })
expect((plain.STRENGTH or 0) == 10, "plain candidate has no auto enchant when toggle off")
GC.SetApplyBisEnchants(true)
local enchanted = GC.GetItemStatsTable(252605, "item:252605:0:0:0:0:0:0:0", { slotID = 1, applyBisEnchant = true })
expect((enchanted.STRENGTH or 0) == 18, "toggle applies Voracity +8 Strength (got " .. tostring(enchanted.STRENGTH) .. ")")
local already = GC.GetItemStatsTable(252605, "item:252605:1506:0:0:0:0:0:0", { slotID = 1, applyBisEnchant = true })
expect((already.STRENGTH or 0) == 18, "already enchanted item is not double-enchanted (got " .. tostring(already.STRENGTH) .. ")")

-- Live baseline + Paladin Divine Intellect 5/5 (+10%) and Champion of the Light 5/5 (60% Int->SP)
UnitClass = function() return "Paladin", "PALADIN", 2 end
MOCK_TALENT_RANKS[105332] = 5
MOCK_TALENT_RANKS[110882] = 5
MOCK_TALENT_RANKS[113630] = 0
function UnitStat(_, idx)
    local vals = { [1] = 80, [2] = 50, [3] = 200, [4] = 150, [5] = 90 }
    return vals[idx], vals[idx]
end
function UnitHealthMax() return 3500 end
function UnitPowerMax() return 4000 end
function UnitArmor() return 2000, 2500 end
function UnitAttackPower() return 160, 0, 0 end
function UnitRangedAttackPower() return 50, 0, 0 end
function GetSpellBonusDamage() return 120 end
function GetSpellBonusHealing() return 80 end
function GetCritChance() return 5.5 end
function GetSpellCritChance() return 4.2 end
function GetDodgeChance() return 6.1 end
function GetParryChance() return 5.0 end
function GetBlockChance() return 7.0 end
function GetManaRegen() return 12, 4 end
function GetExpertise() return 1.2, 1.0, 0.8 end
function UnitAttackSpeed() return 2.6, 1.8 end

equipped[1] = 226981
equipped[5] = 12960
equipped[16] = 2243
MOCK_ITEM_STATS[226981] = { ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 8, RESISTANCE0_NAME = 100 }
MOCK_ITEM_STATS[252605] = { ITEM_MOD_INTELLECT_SHORT = 24, ITEM_MOD_STAMINA_SHORT = 8, RESISTANCE0_NAME = 120 }
MOCK_ITEM_STATS[2243] = { ITEM_MOD_STRENGTH_SHORT = 5 }
GC.SetApplyBisEnchants(false)
GC.initialized = false
GC:ResetToEquipped()
ns.StatEngine.Refresh()
expect(ns.StatEngine.liveAvailable == true, "live baseline available from character sheet APIs")
expect(ns.StatEngine.liveBaseline.INTELLECT == 150, "live intellect baseline is 150")
expect(math.abs((ns.StatEngine.talentState.mult.INTELLECT or 1) - 1.10) < 0.001, "Divine Intellect 5/5 is +10% intellect")
expect(math.abs((ns.StatEngine.talentState.convert.INT_TO_SP or 0) - 0.60) < 0.001, "Champion of the Light 5/5 converts 60% Int to SP")

GC:SetSlotItem(1, 252605, "item:252605:0:0:0:0:0:0:0", "BIS")
cmp = GC:GetStatComparison()
expect(cmp.mode == "live", "comparison uses live baseline mode")
expect(cmp.equipped.INTELLECT == 150, "equipped column shows live intellect 150")
-- raw item delta +14 Int * 1.10 talent = +15.4, then floor(150+15.4)-150 = +15
expect(cmp.compare.INTELLECT == 165, "compare intellect is floored live + scaled delta (got " .. tostring(cmp.compare.INTELLECT) .. ")")
local intelLive
for _, line in ipairs(cmp.lines) do
    if line.key == "INTELLECT" then intelLive = line end
end
expect(intelLive and intelLive.delta == 15, "intellect delta is floored talent-scaled +15")
-- Champion of the Light uses the floored Int delta: +15 * 0.60 = +9
expect(math.abs((cmp.compare.SPELL_POWER or 0) - 129) < 0.1, "Champion of the Light adds floored Int delta to spell power")
-- Stamina unchanged, health unchanged from sta; helm sta is 8 vs 8
expect(cmp.equipped.HEALTH == 3500, "equipped health is live UnitHealthMax")
-- Armor item delta +20, plus any agi; live armor 2500
expect(cmp.compare.ARMOR == 2520, "armor compare is live + item armor delta (got " .. tostring(cmp.compare.ARMOR) .. ")")
expect(math.abs((cmp.equipped.EXPERTISE or 0) - 1.2) < 0.001, "live expertise baseline is 1.2%")
local expLine
for _, line in ipairs(cmp.lines) do
    if line.key == "EXPERTISE" then expLine = line end
end
expect(expLine ~= nil, "expertise row is present")
expect(expLine and expLine.dualWield == true, "expertise row knows dual wield")
expect(GC.FormatStatValue(expLine, "equipped") == "1.2% / 1.0%", "expertise formats like the Forever sheet")

-- Expertise swap: +1.2% gloves vs no expertise
MOCK_ITEM_DB[280899] = { name = "Gauntlets of Glory", quality = 4, ilvl = 66, equipLoc = "INVTYPE_HAND", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_ITEM_STATS[280899] = { ITEM_MOD_EXPERTISE_RATING = 12 }
MOCK_TOOLTIPS["item:280899:0:0:0:0:0:0:0"] = {
    "Equip: Reduces chance to be Dodged or Parried by 1.2%.",
}
GC:SetSlotItem(10, 280899, "item:280899:0:0:0:0:0:0:0", "BIS")
cmp = GC:GetStatComparison()
expect(math.abs((cmp.compare.EXPERTISE or 0) - 2.4) < 0.05, "expertise compare is baseline + 1.2% (got " .. tostring(cmp.compare.EXPERTISE) .. ")")

-- Blessing of Kings stacks multiplicatively with Divine Intellect
MOCK_AURA_LIST = { { id = 20217, name = "Blessing of Kings" } }
MOCK_AURAS[20217] = true
GC.SetIncludeActiveBuffs(true)
ns.StatEngine.Refresh()
expect(math.abs((ns.StatEngine.talentState.mult.INTELLECT or 1) - 1.21) < 0.001, "Kings + Divine Intellect multiply to 1.21")
expect(ns.StatEngine.liveBaseline.INTELLECT == 150, "buffed mode keeps live intellect 150 with Kings")

-- Unbuffed mode strips Kings % and disables Kings on swap deltas
GC.SetIncludeActiveBuffs(false)
ns.StatEngine.Refresh()
expect(math.abs((ns.StatEngine.talentState.mult.INTELLECT or 1) - 1.10) < 0.001, "unbuffed mode keeps Divine Intellect and drops Kings")
expect(ns.StatEngine.liveBaseline.INTELLECT == 136, "unbuffed intellect divides out Kings +10% and floors (got " .. tostring(ns.StatEngine.liveBaseline.INTELLECT) .. ")")
GC:ResetToEquipped()
GC:SetSlotItem(1, 252605, "item:252605:0:0:0:0:0:0:0", "BIS")
cmp = GC:GetStatComparison()
expect(cmp.includeActiveBuffs == false, "comparison records unbuffed mode")
local intelUnbuff
for _, line in ipairs(cmp.lines) do
    if line.key == "INTELLECT" then intelUnbuff = line end
end
expect(intelUnbuff and intelUnbuff.delta == 15, "unbuffed swap delta excludes Kings and floors (got " .. tostring(intelUnbuff and intelUnbuff.delta) .. ")")

-- Flat buffs: Arcane Intellect, Fortitude, Blessing of Might
-- Live sheet includes AI +31 * 1.10 talent, Fort +54 sta, Might +185 AP
function UnitStat(_, idx)
    local vals = { [1] = 80, [2] = 50, [3] = 200, [4] = 144.1, [5] = 90 }
    return vals[idx], vals[idx]
end
function UnitHealthMax() return 3500 end
function UnitPowerMax() return 4000 end
function UnitAttackPower() return 345, 0, 0 end
MOCK_AURA_LIST = {
    { id = 10157, name = "Arcane Intellect" },
    { id = 10938, name = "Power Word: Fortitude" },
    { id = 25291, name = "Blessing of Might" },
}
GC.SetIncludeActiveBuffs(true)
ns.StatEngine.Refresh()
expect(math.abs((ns.StatEngine.liveBaseline.INTELLECT or 0) - 144.1) < 0.05, "buffed mode keeps Arcane Intellect in the live baseline")
expect(ns.StatEngine.liveBaseline.STAMINA == 200, "buffed mode keeps Fortitude stamina")
expect(ns.StatEngine.liveBaseline.ATTACK_POWER == 345, "buffed mode keeps Blessing of Might AP")

GC.SetIncludeActiveBuffs(false)
ns.StatEngine.Refresh()
expect(math.abs((ns.StatEngine.liveBaseline.INTELLECT or 0) - 110) < 0.05, "unbuffed strips Arcane Intellect after talent scale (got " .. tostring(ns.StatEngine.liveBaseline.INTELLECT) .. ")")
expect(math.abs((ns.StatEngine.liveBaseline.STAMINA or 0) - 146) < 0.05, "unbuffed strips Fortitude stamina (got " .. tostring(ns.StatEngine.liveBaseline.STAMINA) .. ")")
expect(math.abs((ns.StatEngine.liveBaseline.HEALTH or 0) - 2690) < 0.5, "unbuffed health unwinds Fortitude stamina (got " .. tostring(ns.StatEngine.liveBaseline.HEALTH) .. ")")
expect(math.abs((ns.StatEngine.liveBaseline.MANA or 0) - (4000 - 34.1 * 15)) < 1, "unbuffed mana unwinds Arcane Intellect (got " .. tostring(ns.StatEngine.liveBaseline.MANA) .. ")")
expect(math.abs((ns.StatEngine.liveBaseline.ATTACK_POWER or 0) - 160) < 0.5, "unbuffed strips Blessing of Might AP (got " .. tostring(ns.StatEngine.liveBaseline.ATTACK_POWER) .. ")")
expect(math.abs((ns.StatEngine.liveBaseline.SPELL_POWER or 0) - (120 - 34.1 * 0.60)) < 0.2, "unbuffed spell power unwinds Champion of the Light from AI intellect")
expect(math.abs((ns.StatEngine.liveBaseline.SPELL_CRIT or 0) - (4.2 - 34.1 * 0.0167)) < 0.05, "unbuffed spell crit unwinds Arcane Intellect")

-- Tooltip parser covers unknown food/elixir ranks
local parsedBuff = ns.StatEngine.ParseBuffTooltipLines({
    "Grilled Squid",
    "Increases Agility by 10.",
    "Increases all stats by 10%.",
})
expect(parsedBuff.flat.AGILITY == 10, "parse flat agility buff tooltip")
expect(math.abs((parsedBuff.pct.INTELLECT or 0) - 0.10) < 0.001, "parse Kings-style percent buff tooltip")

MOCK_AURA_LIST = nil
GC.SetIncludeActiveBuffs(true)
function UnitStat(_, idx)
    local vals = { [1] = 80, [2] = 50, [3] = 200, [4] = 150, [5] = 90 }
    return vals[idx], vals[idx]
end
function UnitHealthMax() return 3500 end
function UnitAttackPower() return 160, 0, 0 end

-- issecretvalue fallback: secret UnitStat forces gear-only totals
local secretInt = 150
MOCK_SECRET[secretInt] = true
function UnitStat(_, idx)
    local vals = { [1] = 80, [2] = 50, [3] = 200, [4] = secretInt, [5] = 90 }
    return vals[idx], vals[idx]
end
ns.StatEngine.Refresh()
expect(ns.StatEngine.liveAvailable == false, "secret live intellect falls back from live baseline")
GC:ResetToEquipped()
GC:SetSlotItem(1, 252605, nil, "BIS")
cmp = GC:GetStatComparison()
expect(cmp.mode == "gear", "secret combat values use gear-only comparison")
expect(cmp.equipped.INTELLECT == 10, "gear fallback equipped intellect is 10")
expect(cmp.compare.INTELLECT == 24, "gear fallback compare intellect is 24")

-- UI toggle refreshes the stats panel immediately
SlotKingMainFrame:Show()
ns.MainFrame:SetTab("COMPARE")
expect(ns.GearCompareUI.bisEnchantToggle ~= nil, "Apply BiS Enchants toggle created")
expect(ns.GearCompareUI.activeBuffToggle ~= nil, "Include Active Buffs toggle created")
GC.SetApplyBisEnchants(false)
ns.GearCompareUI.bisEnchantToggle.scripts.OnClick()
expect(GC.GetApplyBisEnchants() == true, "toggle click enables Apply BiS Enchants")
expect(GC.GetIncludeActiveBuffs() == true, "Include Active Buffs defaults on")
ns.GearCompareUI.activeBuffToggle.scripts.OnClick()
expect(GC.GetIncludeActiveBuffs() == false, "toggle click disables Include Active Buffs")
ns.GearCompareUI:RefreshStats()
ns.GearCompareUI.activeBuffToggle.scripts.OnClick()
expect(GC.GetIncludeActiveBuffs() == true, "toggle click re-enables Include Active Buffs")
ns.GearCompareUI:RefreshStats()
ns.MainFrame:SetTab("BIS")
SlotKingMainFrame:Hide()

MOCK_SECRET = {}
GC.SetApplyBisEnchants(false)
GC.SetIncludeActiveBuffs(true)
ns.MainFrame.state.selectedClass = "PALADIN"
ns.MainFrame.state.selectedSpec = "Holy"

-- Regression: Holy Paladin Int swap with Divine Intellect + Champion of the Light, Kings on/off
-- Hand math:
--   raw helm delta = 24 - 10 = +14 Int
--   Divine Intellect 5/5 = 1.10, Kings = 1.10, combined = 1.21
--   Kings ON:  Int delta = 14 * 1.21 = 16.94; SP delta = 16.94 * 0.60 = 10.164
--   Kings OFF: live Int 150/1.10 = 136.3636; Int delta = 14 * 1.10 = 15.4
UnitClass = function() return "Paladin", "PALADIN", 2 end
MOCK_TALENT_RANKS[105332] = 5
MOCK_TALENT_RANKS[110882] = 5
function UnitStat(_, idx)
    local vals = { [1] = 80, [2] = 50, [3] = 200, [4] = 150, [5] = 90 }
    return vals[idx], vals[idx]
end
function UnitHealthMax() return 3500 end
function UnitPowerMax() return 4000 end
function UnitArmor() return 2000, 2500 end
function UnitAttackPower() return 160, 0, 0 end
function GetSpellBonusDamage() return 120 end
function GetSpellBonusHealing() return 80 end
function GetSpellCritChance() return 4.2 end
function GetExpertise() return 1.2, 1.0, 0.8 end
function UnitAttackSpeed() return 2.6, nil end
MOCK_AURA_LIST = { { id = 20217, name = "Blessing of Kings" } }
GC.SetIncludeActiveBuffs(true)
equipped[1] = 226981
MOCK_ITEM_STATS[226981] = { ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 8, RESISTANCE0_NAME = 100 }
MOCK_ITEM_STATS[252605] = { ITEM_MOD_INTELLECT_SHORT = 24, ITEM_MOD_STAMINA_SHORT = 8, RESISTANCE0_NAME = 120 }
GC.initialized = false
GC:ResetToEquipped()
GC:SetSlotItem(1, 252605, "item:252605:0:0:0:0:0:0:0", "BIS")
cmp = GC:GetStatComparison()
expect(cmp.mode == "live", "Holy Paladin comparison uses live baseline")
local holyInt
for _, line in ipairs(cmp.lines) do if line.key == "INTELLECT" then holyInt = line end end
expect(holyInt and holyInt.delta == 16, "Holy Paladin Kings-on Int delta is floor(150+14*1.21)-150 = 16 (got " .. tostring(holyInt and holyInt.delta) .. ")")
expect(cmp.compare.INTELLECT == 166, "Holy Paladin Kings-on compare Int is 166")
expect(math.abs((cmp.compare.SPELL_POWER or 0) - (120 + 16 * 0.60)) < 0.05, "Holy Paladin Kings-on SP includes Champion 60% of floored Int")
expect(cmp.compare.MANA == 4000 + 16 * 15, "Holy Paladin Kings-on Mana uses floored Int * 15")
expect(math.abs((cmp.compare.SPELL_CRIT or 0) - (4.2 + 16 * 0.0167)) < 0.02, "Holy Paladin Kings-on Spell Crit uses floored Int")

GC.SetIncludeActiveBuffs(false)
cmp = GC:GetStatComparison()
holyInt = nil
for _, line in ipairs(cmp.lines) do if line.key == "INTELLECT" then holyInt = line end end
expect(cmp.equipped.INTELLECT == 136, "Holy Paladin Kings-off equipped Int is floor(150/1.10)=136")
expect(holyInt and holyInt.delta == 15, "Holy Paladin Kings-off Int delta is floor(136+14*1.10)-136 = 15 (got " .. tostring(holyInt and holyInt.delta) .. ")")
expect(math.abs((ns.StatEngine.talentState.mult.INTELLECT or 1) - 1.10) < 0.001, "Kings-off multiplier keeps Divine Intellect only")

-- Kings + Arcane Intellect strip order: live = (raw+AI)*talent*Kings
-- raw 100, AI 31, talent 1.10, Kings 1.10 => live 158.51; unbuffed = 110
function UnitStat(_, idx)
    local vals = { [1] = 80, [2] = 50, [3] = 200, [4] = 158.51, [5] = 90 }
    return vals[idx], vals[idx]
end
MOCK_AURA_LIST = {
    { id = 20217, name = "Blessing of Kings" },
    { id = 10157, name = "Arcane Intellect" },
}
GC.SetIncludeActiveBuffs(false)
ns.StatEngine.Refresh({ includeActiveBuffs = false })
expect(math.abs((ns.StatEngine.liveBaseline.INTELLECT or 0) - 110) < 0.05, "strip divides Kings before removing talent-scaled AI (got " .. tostring(ns.StatEngine.liveBaseline.INTELLECT) .. ")")

-- Rogue weapon swap: Expertise + Weapon Expertise stay separate from Weapon Skill
UnitClass = function() return "Rogue", "ROGUE", 4 end
MOCK_TALENT_RANKS = {}
MOCK_AURA_LIST = nil
GC.SetIncludeActiveBuffs(true)
function UnitStat(_, idx)
    local vals = { [1] = 70, [2] = 180, [3] = 140, [4] = 40, [5] = 50 }
    return vals[idx], vals[idx]
end
function GetExpertise() return 3.2, 3.2, 0 end -- includes Weapon Expertise 2%
function UnitAttackSpeed() return 1.8, 1.5 end
MOCK_ITEM_DB[80001] = { name = "Rogue MH A", quality = 4, ilvl = 65, equipLoc = "INVTYPE_WEAPON", itemType = "Weapon", subType = "Daggers", classID = 2, subclassID = 15 }
MOCK_ITEM_DB[80002] = { name = "Rogue MH B", quality = 4, ilvl = 70, equipLoc = "INVTYPE_WEAPON", itemType = "Weapon", subType = "Daggers", classID = 2, subclassID = 15 }
MOCK_ITEM_STATS[80001] = { ITEM_MOD_EXPERTISE_RATING = 5 }
MOCK_ITEM_STATS[80002] = { ITEM_MOD_EXPERTISE_RATING = 12 }
MOCK_TOOLTIPS[80001] = {
    "Rogue MH A",
    "Equip: Reduces chance to be Dodged or Parried by 0.5%.",
    "+5 Dagger Skill",
}
MOCK_TOOLTIPS[80002] = {
    "Rogue MH B",
    "Equip: Reduces chance to be Dodged or Parried by 1.2%.",
    "+3 Dagger Skill",
}
equipped[16] = 80001
equipped[17] = nil
GC.initialized = false
GC:ResetToEquipped()
GC:SetSlotItem(16, 80002, "item:80002:0:0:0:0:0:0:0", "BIS")
cmp = GC:GetStatComparison()
expect(math.abs((cmp.equipped.EXPERTISE or 0) - 3.2) < 0.01, "Rogue equipped Expertise keeps Weapon Expertise in the live 3.2%")
expect(math.abs((cmp.compare.EXPERTISE or 0) - 3.9) < 0.05, "Rogue MH Expertise swap 0.5->1.2 raises sheet Expertise by 0.7 to 3.9 (got " .. tostring(cmp.compare.EXPERTISE) .. ")")
local skillLine, expLine2
for _, line in ipairs(cmp.lines) do
    if line.key == "WEAPON_SKILL" then skillLine = line end
    if line.key == "EXPERTISE" then expLine2 = line end
end
expect(skillLine and skillLine.delta == -2, "weapon swap changes Weapon Skill separately (-2)")
expect(expLine2 and math.abs(expLine2.delta - 0.7) < 0.02, "Expertise delta is item percent only, talent stays in baseline")

-- Warrior 2H -> 1H + shield
UnitClass = function() return "Warrior", "WARRIOR", 1 end
function UnitStat(_, idx)
    local vals = { [1] = 200, [2] = 80, [3] = 220, [4] = 30, [5] = 40 }
    return vals[idx], vals[idx]
end
function UnitHealthMax() return 3500 end
function UnitAttackPower() return 400, 0, 0 end
function UnitArmor() return 4000, 4500 end
function GetExpertise() return 0, 0, 0 end
MOCK_ITEM_DB[81001] = { name = "Warrior 2H", quality = 4, ilvl = 70, equipLoc = "INVTYPE_2HWEAPON", itemType = "Weapon", subType = "Two-Handed Swords", classID = 2, subclassID = 8 }
MOCK_ITEM_DB[81002] = { name = "Warrior 1H", quality = 4, ilvl = 68, equipLoc = "INVTYPE_WEAPON", itemType = "Weapon", subType = "One-Handed Swords", classID = 2, subclassID = 7 }
MOCK_ITEM_DB[81003] = { name = "Warrior Shield", quality = 4, ilvl = 68, equipLoc = "INVTYPE_SHIELD", itemType = "Armor", subType = "Shields", classID = 4, subclassID = 6 }
MOCK_ITEM_STATS[81001] = { ITEM_MOD_STRENGTH_SHORT = 40, ITEM_MOD_STAMINA_SHORT = 30 }
MOCK_ITEM_STATS[81002] = { ITEM_MOD_STRENGTH_SHORT = 20, ITEM_MOD_STAMINA_SHORT = 15 }
MOCK_ITEM_STATS[81003] = { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 12, RESISTANCE0_NAME = 1800, ITEM_MOD_BLOCK_VALUE_SHORT = 42 }
equipped[16] = 81001
equipped[17] = nil
GC.initialized = false
GC:ResetToEquipped()
expect(GC:GetSlotItem(17) == nil, "equipped 2H leaves off hand empty")
GC:SetSlotItem(16, 81002, "item:81002:0:0:0:0:0:0:0", "BIS")
GC:SetSlotItem(17, 81003, "item:81003:0:0:0:0:0:0:0", "BIS")
expect(GC:GetSlotItem(16).itemID == 81002 and GC:GetSlotItem(17).itemID == 81003, "1H + shield occupy both weapon slots")
cmp = GC:GetStatComparison()
expect(math.abs((cmp.compare.STRENGTH or 0) - 190) < 0.05, "2H to 1H+shield Str is live 200-10=190 (got " .. tostring(cmp.compare.STRENGTH) .. ")")
expect(math.abs((cmp.compare.HEALTH or 0) - (3500 - 45)) < 0.2, "2H to 1H+shield Health unwinds Stamina * 15")
expect(math.abs((cmp.compare.ARMOR or 0) - (4500 + 1800)) < 0.2, "shield armor is added on 1H+shield swap")
expect(math.abs((cmp.compare.ATTACK_POWER or 0) - 380) < 0.2, "Warrior AP follows Str delta * 2")

-- Ring pairing: swapping ring 1 must not change ring 2 stats
MOCK_ITEM_DB[82001] = { name = "Ring A", quality = 4, ilvl = 60, equipLoc = "INVTYPE_FINGER", itemType = "Armor", subType = "Miscellaneous", classID = 4, subclassID = 0 }
MOCK_ITEM_DB[82002] = { name = "Ring B", quality = 4, ilvl = 60, equipLoc = "INVTYPE_FINGER", itemType = "Armor", subType = "Miscellaneous", classID = 4, subclassID = 0 }
MOCK_ITEM_DB[82003] = { name = "Ring C", quality = 4, ilvl = 66, equipLoc = "INVTYPE_FINGER", itemType = "Armor", subType = "Miscellaneous", classID = 4, subclassID = 0 }
MOCK_ITEM_STATS[82001] = { ITEM_MOD_STRENGTH_SHORT = 10 }
MOCK_ITEM_STATS[82002] = { ITEM_MOD_STRENGTH_SHORT = 7 }
MOCK_ITEM_STATS[82003] = { ITEM_MOD_STRENGTH_SHORT = 16 }
equipped[11] = 82001
equipped[12] = 82002
GC.initialized = false
GC:ResetToEquipped()
GC:SetSlotItem(11, 82003, "item:82003:0:0:0:0:0:0:0", "BIS")
expect(GC:GetSlotItem(12) and GC:GetSlotItem(12).itemID == 82002, "ring 2 stays equipped when ring 1 is swapped")
cmp = GC:GetStatComparison()
expect(math.abs((cmp.compare.STRENGTH or 0) - (200 + 6)) < 0.05, "ring 1 swap +6 Str leaves ring 2's +7 in the total")

-- Set bonus lost on swap: 2pc +20 Spell Power
UnitClass = function() return "Paladin", "PALADIN", 2 end
MOCK_TALENT_RANKS[105332] = 5
MOCK_TALENT_RANKS[110882] = 5
function UnitStat(_, idx)
    local vals = { [1] = 80, [2] = 50, [3] = 200, [4] = 150, [5] = 90 }
    return vals[idx], vals[idx]
end
function GetSpellBonusDamage() return 100 end
MOCK_ITEM_DB[83001] = { name = "Lawbringer Helm", quality = 4, ilvl = 66, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_ITEM_DB[83002] = { name = "Lawbringer Spaulders", quality = 4, ilvl = 66, equipLoc = "INVTYPE_SHOULDER", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_ITEM_DB[83003] = { name = "Plain Helm", quality = 4, ilvl = 70, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_ITEM_STATS[83001] = { ITEM_MOD_INTELLECT_SHORT = 12 }
MOCK_ITEM_STATS[83002] = { ITEM_MOD_INTELLECT_SHORT = 10 }
MOCK_ITEM_STATS[83003] = { ITEM_MOD_INTELLECT_SHORT = 18 }
MOCK_TOOLTIPS[83001] = {
    "Lawbringer Armor (2/8)",
    "+12 Intellect",
    "(2) Set: +20 Spell Power.",
}
MOCK_TOOLTIPS[83002] = {
    "Lawbringer Armor (2/8)",
    "+10 Intellect",
    "(2) Set: +20 Spell Power.",
}
MOCK_TOOLTIPS[83003] = { "Plain Helm", "+18 Intellect" }
equipped[1] = 83001
equipped[3] = 83002
equipped[11] = nil
equipped[12] = nil
equipped[16] = nil
equipped[17] = nil
GC.initialized = false
GC:ResetToEquipped()
local setKeep = GC.SetBonusStatsForLoadout(GC.loadout)
expect((setKeep.SPELL_POWER or 0) == 20, "2pc set bonus counted once, not per item (got " .. tostring(setKeep.SPELL_POWER) .. ")")
GC:SetSlotItem(1, 83003, "item:83003:0:0:0:0:0:0:0", "BIS")
local setLost = GC.SetBonusStatsForLoadout(GC.loadout)
expect((setLost.SPELL_POWER or 0) == 0, "breaking 2pc removes the set spell power")
cmp = GC:GetStatComparison()
-- Int delta floor(150+6*1.10)-150 = 6; Champion SP = 6*0.60 = 3.6; set loss = -20
expect(math.abs((cmp.compare.SPELL_POWER or 0) - (100 - 20 + 3.6)) < 0.05, "losing 2pc set bonus subtracts 20 SP and keeps Champion conversion (got " .. tostring(cmp.compare.SPELL_POWER) .. ")")

-- Stale cache: buff change is picked up on the next comparison without a manual Refresh
MOCK_AURA_LIST = nil
GC.SetIncludeActiveBuffs(true)
cmp = GC:GetStatComparison()
expect(math.abs((ns.StatEngine.talentState.mult.INTELLECT or 1) - 1.10) < 0.001, "no Kings: Int multiplier is talent only")
MOCK_AURA_LIST = { { id = 20217, name = "Blessing of Kings" } }
cmp = GC:GetStatComparison()
expect(math.abs((ns.StatEngine.talentState.mult.INTELLECT or 1) - 1.21) < 0.001, "Kings applied on next comparison after buff gain")

expect(GC.IsSearchQuality(3) and GC.IsSearchQuality(4), "search still limited to blue/purple")
expect(not GC.IsSearchQuality(2) and not GC.IsSearchQuality(5), "green and legendary stay excluded")
expect(GC.SEARCH_PAGE_SIZE == 15, "search page size remains 15")

-- Rating vs percent: tooltip 1% hit must win over API rating 10
MOCK_ITEM_DB[84001] = { name = "Hit Ring", quality = 4, ilvl = 60, equipLoc = "INVTYPE_FINGER", itemType = "Armor", subType = "Miscellaneous", classID = 4, subclassID = 0 }
MOCK_ITEM_STATS[84001] = { ITEM_MOD_HIT_RATING_SHORT = 10, ITEM_MOD_HIT_MELEE_RATING_SHORT = 10 }
MOCK_TOOLTIPS[84001] = { "Hit Ring", "Equip: Improves your chance to hit by 1%." }
local hitStats = GC.GetItemStatsTable(84001, "item:84001:0:0:0:0:0:0:0")
expect(hitStats.HIT == 1, "tooltip 1% hit is not replaced by API rating 10 (got " .. tostring(hitStats.HIT) .. ")")
MOCK_TOOLTIPS[84001] = nil
hitStats = GC.GetItemStatsTable(84001, "item:84001:0:0:0:0:0:0:0")
expect(math.abs((hitStats.HIT or 0) - 1) < 0.001, "API hit rating 10 converts to 1% when tooltip is missing (got " .. tostring(hitStats.HIT) .. ")")

-- Active set bonus shown as "Set:" without "(N)"
MOCK_TOOLTIPS[83001] = {
    "Lawbringer Armor (2/8)",
    "+12 Intellect",
    "Set: +20 Spell Power.",
}
MOCK_TOOLTIPS[83002] = {
    "Lawbringer Armor (2/8)",
    "+10 Intellect",
    "Set: +20 Spell Power.",
}
equipped[1] = 83001
equipped[3] = 83002
GC.initialized = false
GC:ResetToEquipped()
local activeSet = GC.SetBonusStatsForLoadout(GC.loadout)
expect((activeSet.SPELL_POWER or 0) == 20, "active Set: line without (N) still counts the worn bonus (got " .. tostring(activeSet.SPELL_POWER) .. ")")

-- Gray socket bonus is ignored
local graySocket = GC.ParseTooltipLines({ "|cff808080Socket Bonus: +4 Strength|r", "+8 Stamina" })
expect(graySocket.STRENGTH == nil and graySocket.STAMINA == 8, "inactive gray socket bonus is not counted")
local liveSocket = GC.ParseTooltipLines({ "Socket Bonus: +4 Strength" })
expect(liveSocket.STRENGTH == 4, "active socket bonus is counted")

-- MP5 baseline uses casting regen, the sheet's main value
function GetManaRegen() return 12, 4 end
function UnitStat(_, idx)
    local vals = { [1] = 80, [2] = 50, [3] = 200, [4] = 150, [5] = 90 }
    return vals[idx], vals[idx]
end
ns.StatEngine.Refresh({ includeActiveBuffs = true })
expect(ns.StatEngine.liveBaseline.MP5 == 20, "MP5 baseline is casting regen 4 * 5 = 20 (got " .. tostring(ns.StatEngine.liveBaseline.MP5) .. ")")

-- Inspiration armor percent is stripped when buffs are off
MOCK_AURA_LIST = { { id = 14893, name = "Inspiration" } }
function UnitArmor() return 2000, 2500 end
GC.SetIncludeActiveBuffs(false)
ns.StatEngine.Refresh({ includeActiveBuffs = false })
expect(math.abs((ns.StatEngine.liveBaseline.ARMOR or 0) - 2000) < 0.2, "unbuffed armor divides out Inspiration +25% (got " .. tostring(ns.StatEngine.liveBaseline.ARMOR) .. ")")
MOCK_AURA_LIST = nil
GC.SetIncludeActiveBuffs(true)

-- Saved Loadouts + loot-drop alerts
local SL = ns.SavedLoadouts
local LM = ns.LootMonitor
expect(SL ~= nil, "SavedLoadouts loaded")
expect(LM ~= nil, "LootMonitor loaded")
expect(ns.SavedLoadoutsUI ~= nil, "SavedLoadoutsUI loaded")
expect(ns.LootAlert ~= nil, "LootAlert loaded")
expect(ns.MainFrame.tabLoadouts ~= nil, "Loadouts tab button created")

ns.MainFrame.state.selectedClass = "PALADIN"
ns.MainFrame.state.selectedSpec = "Holy"
ns.MainFrame.state.selectedSource = "wowtbc"
ns.MainFrame.state.selectedPhase = "phase1"

MOCK_ITEM_DB[91001] = { name = "Wish Helm", quality = 4, ilvl = 66, equipLoc = "INVTYPE_HEAD", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_ITEM_DB[91002] = { name = "Wish Chest", quality = 4, ilvl = 66, equipLoc = "INVTYPE_CHEST", itemType = "Armor", subType = "Plate", classID = 4, subclassID = 4 }
MOCK_ITEM_DB[91003] = { name = "Wish Ring", quality = 3, ilvl = 63, equipLoc = "INVTYPE_FINGER", itemType = "Armor", subType = "Miscellaneous", classID = 4, subclassID = 0 }
MOCK_ITEM_DB[91004] = { name = "Shared Trinket", quality = 4, ilvl = 70, equipLoc = "INVTYPE_TRINKET", itemType = "Armor", subType = "Miscellaneous", classID = 4, subclassID = 0 }

local holyHeadEnchant = SL.GetDefaultEnchantID(1, ns.MainFrame.state)
expect(holyHeadEnchant == 1509, "Holy Paladin head defaults to Lesser Arcanum of Voracity 1509 (got " .. tostring(holyHeadEnchant) .. ")")

SL:LoadEditor(1)
SL:SetEditorSlot(1, 91001, "item:91001:0:0:0:0:0:0:0", nil, ns.MainFrame.state)
expect(SL:GetEditorSlot(1) and SL:GetEditorSlot(1).itemID == 91001, "loadout 1 editor stores helm")
expect(SL:GetEditorSlot(1).enchantID == 1509, "picking a helm defaults to the BiS head enchant")
SL:SetEditorEnchant(1, 1509)
expect(SL:Save(1), "save loadout 1")

SL:LoadEditor(2)
SL:SetEditorSlot(5, 91002, "item:91002:0:0:0:0:0:0:0", nil, ns.MainFrame.state)
SL:SetEditorSlot(13, 91004, "item:91004:0:0:0:0:0:0:0", nil, ns.MainFrame.state)
expect(SL:Save(2), "save loadout 2")

SL:LoadEditor(3)
SL:SetEditorSlot(11, 91003, "item:91003:0:0:0:0:0:0:0", nil, ns.MainFrame.state)
SL:SetEditorSlot(13, 91004, "item:91004:0:0:0:0:0:0:0", nil, ns.MainFrame.state)
expect(SL:Save(3), "save loadout 3")
expect(SL:Save(4) == false, "saving a 4th loadout is rejected")
expect(SL.GetSaved(4) == nil, "loadout index 4 is invalid")

local saved1 = SL.GetSaved(1)
expect(saved1 and saved1.slots[1] and saved1.slots[1].itemID == 91001, "saved loadout 1 keeps helm item ID")
expect(saved1.slots[1].enchantID == 1509, "saved loadout 1 keeps helm enchant ID")
local saved2 = SL.GetSaved(2)
expect(saved2 and saved2.slots[5] and saved2.slots[5].itemID == 91002, "saved loadout 2 keeps chest item ID")
local saved3 = SL.GetSaved(3)
expect(saved3 and saved3.slots[11] and saved3.slots[11].itemID == 91003, "saved loadout 3 keeps ring item ID")

-- Persistence: editor reload from SavedVariables
SL.editor = {}
SL._editorReady = false
SL:EnsureEditor()
SL:LoadEditor(1)
expect(SL:GetEditorSlot(1) and SL:GetEditorSlot(1).itemID == 91001, "reloading editor restores loadout 1 helm")
expect(SL:GetEditorSlot(1).enchantID == 1509, "reloading editor restores loadout 1 enchant")
local persisted = SlotKingDB.savedLoadouts and SlotKingDB.savedLoadouts["Joe-Forever"]
expect(persisted and persisted[1] and persisted[2] and persisted[3], "saved loadouts persist per character in SlotKingDB")

SL:Rename(2, "Raid Night")
expect(SL.GetSaved(2).name == "Raid Night", "rename updates saved loadout name")
SL:Clear(3)
expect(SL.GetSaved(3).slots[11] == nil and SL.GetSaved(3).slots[13] == nil, "clear empties loadout 3")
-- Restore loadout 3 for multi-loadout alert tests
SL:LoadEditor(3)
SL:SetEditorSlot(11, 91003, "item:91003:0:0:0:0:0:0:0", nil, ns.MainFrame.state)
SL:SetEditorSlot(13, 91004, "item:91004:0:0:0:0:0:0:0", nil, ns.MainFrame.state)
SL:Save(3)

expect(SL.FormatLoadoutList({ 1 }) == "Loadout 1", "single loadout label")
expect(SL.FormatLoadoutList({ 1, 3 }) == "Loadout 1 & 3", "two-loadout label uses Loadout 1 & 3")
expect(SL.AlertMessage({ 1 }) == "This item is on Loadout 1, roll need for it!", "alert text matches the requested wording")
expect(SL.AlertMessage({ 1, 3 }) == "This item is on Loadout 1 & 3, roll need for it!", "multi-loadout alert lists both loadouts")

SL:LoadIntoGearCompare(1)
expect(GC:GetSlotItem(1) and GC:GetSlotItem(1).itemID == 91001, "Load into Gear Compare applies saved helm")
expect(ns.EnchantLogic.ParseEnchantIdFromLink(GC:GetSlotItem(1).itemLink) == 1509, "Load into Gear Compare uses the saved BiS enchant, not a stale source link")

-- Enchant mismatch: owned item link must follow the saved/displayed enchantID
SL:LoadEditor(1)
SL:SetEditorSlot(1, 91001, "|cffa335ee|Hitem:91001:999:0:0:0:0:0:0|h[Wish Helm]|h|r", nil, ns.MainFrame.state)
expect(SL:GetEditorSlot(1).enchantID == 999, "picking an already-enchanted item keeps its current enchant")
expect(ns.EnchantLogic.ParseEnchantIdFromLink(SL:GetEditorSlot(1).itemLink) == 999, "stored link enchant matches the kept item enchant")
SL:SetEditorEnchant(1, 1509)
expect(SL:GetEditorSlot(1).enchantID == 1509, "changing enchant updates enchantID")
expect(ns.EnchantLogic.ParseEnchantIdFromLink(SL:GetEditorSlot(1).itemLink) == 1509, "changing enchant rewrites the item link")
expect(string.find(SL:GetEditorSlot(1).itemLink, "|Hitem:91001:1509:", 1, true) ~= nil, "rewritten link preserves the wrapped item string")
SL:Save(1)

-- Unenchanted pick still defaults to BiS and writes that enchant into the link
SL:SetEditorSlot(1, 91001, "item:91001:0:0:0:0:0:0:0", nil, ns.MainFrame.state)
expect(SL:GetEditorSlot(1).enchantID == 1509, "unenchanted pick still defaults to the BiS head enchant")
expect(ns.EnchantLogic.ParseEnchantIdFromLink(SL:GetEditorSlot(1).itemLink) == 1509, "unenchanted pick stores a link with the BiS enchant")
SL:Save(1)

-- Normalize a stale saved entry whose link enchant disagrees with enchantID
local stale = SlotKingDB.savedLoadouts["Joe-Forever"][1]
stale.slots[1] = { itemID = 91001, enchantID = 1509, itemLink = "item:91001:42:7:0:0:0:0:0" }
SL:LoadEditor(1)
expect(SL:GetEditorSlot(1).enchantID == 1509, "load keeps the saved enchantID")
expect(ns.EnchantLogic.ParseEnchantIdFromLink(SL:GetEditorSlot(1).itemLink) == 1509, "load rewrites a stale link to the saved enchantID")
expect(string.find(SL:GetEditorSlot(1).itemLink, "item:91001:1509:7:", 1, true) ~= nil, "normalize preserves suffix/random fields on the item string")
SL:LoadIntoGearCompare(1)
expect(ns.EnchantLogic.ParseEnchantIdFromLink(GC:GetSlotItem(1).itemLink) == 1509, "Gear Compare receives the normalized saved enchant")
SL:SetEditorSlot(1, 91001, "item:91001:0:0:0:0:0:0:0", 1509, ns.MainFrame.state)
SL:Save(1)

SlotKingMainFrame:Show()
ns.MainFrame:SetTab("LOADOUTS")
expect(ns.MainFrame.state.selectedTab == "LOADOUTS", "SetTab LOADOUTS")
expect(ns.SavedLoadoutsUI.panel and ns.SavedLoadoutsUI.panel:IsShown(), "loadouts panel shown")
expect(ns.PaperDoll.panel and not ns.PaperDoll.panel:IsShown(), "BiS paperdoll hidden on loadouts tab")
expect(ns.GearCompareUI.panel and not ns.GearCompareUI.panel:IsShown(), "compare panel hidden on loadouts tab")

-- Layout: toolbar buttons must not overlap on the default 876-wide frame
local UI = ns.SavedLoadoutsUI
local rightW = 516
local function buttonSpan(btn)
    local p = btn and btn.points
    local w = (btn and btn.GetWidth and btn:GetWidth()) or 0
    if not p then return nil end
    if p[1] == "TOPLEFT" then
        local x
        if p[2] == UI.right then
            x = p[4] or 0
        elseif type(p[2]) == "number" then
            x = p[2]
        else
            x = p[3] or 0
        end
        return x, x + w
    end
    if p[1] == "LEFT" and p[2] and p[2].GetWidth then
        local _, prevRight = buttonSpan(p[2])
        if not prevRight then return nil end
        local gap = p[4] or 0
        return prevRight + gap, prevRight + gap + w
    end
    return nil
end
local toolbar = {
    UI.loadoutButtons[1], UI.loadoutButtons[2], UI.loadoutButtons[3],
    UI.renameBtn, UI.nameBox, UI.saveBtn, UI.loadBtn, UI.clearBtn,
}
local spans = {}
for i, btn in ipairs(toolbar) do
    expect(btn ~= nil, "loadouts toolbar control " .. i .. " exists")
    local left, rightEdge = buttonSpan(btn)
    expect(left ~= nil and rightEdge ~= nil, "loadouts toolbar control " .. i .. " has a resolvable span")
    expect(left >= 0 and rightEdge <= rightW, "loadouts toolbar control " .. i .. " stays inside the right panel")
    spans[i] = { left = left, right = rightEdge, name = i }
end
for i = 1, #spans do
    for j = i + 1, #spans do
        local a, b = spans[i], spans[j]
        local sameRow = true
        -- Loadout selectors sit on row 1; rename/save/load/clear sit on row 2.
        local row1 = i <= 3
        local row1b = j <= 3
        if row1 ~= row1b then
            sameRow = false
        end
        if sameRow then
            local overlap = a.left < b.right and b.left < a.right
            expect(not overlap, string.format("loadouts toolbar controls %d and %d do not overlap", i, j))
        end
    end
end
expect(UI.clearBtn and UI.loadoutButtons[3] and UI.clearBtn.points[1] == "LEFT", "Clear is anchored on the action row, not under the loadout selectors")
ns.MainFrame:SetTab("BIS")
SlotKingMainFrame:Hide()

-- Loot monitoring
LM:ResetDedupe()
if ns.LootAlert then ns.LootAlert:Hide() end
MOCK_IN_INSTANCE = false
MOCK_INSTANCE_TYPE = "none"
MOCK_LOOT_ROLLS[7] = "|cffa335ee|Hitem:91001:0:0:0:0:0:0:0|h[Wish Helm]|h|r"
local outside = LM:OnLootRoll(7)
expect(not outside, "no loot-roll alert outside an instance")
expect(not ns.LootAlert:IsShown(), "alert frame stays hidden outside instances")

MOCK_IN_INSTANCE = true
MOCK_INSTANCE_TYPE = "pvp"
expect(not LM:OnLootRoll(7), "battleground is not treated as a dungeon or raid")

MOCK_INSTANCE_TYPE = "party"
LM:ResetDedupe()
ns.LootAlert:Hide()
local rolled = LM:OnLootRoll(7)
expect(rolled, "START_LOOT_ROLL alerts for a saved loadout item in a dungeon")
expect(ns.LootAlert:IsShown(), "loot alert popup is shown")
expect(ns.LootAlert.lastMessage == "This item is on Loadout 1, roll need for it!", "roll alert uses the exact Loadout 1 wording")
local rolledAgain = LM:OnLootRoll(7)
expect(not rolledAgain, "the same loot roll does not alert twice")

MOCK_INSTANCE_TYPE = "raid"
LM:ResetDedupe()
ns.LootAlert:Hide()
MOCK_LOOT_SLOTS = { n = 1, [1] = "|cffa335ee|Hitem:91002:0:0:0:0:0:0:0|h[Wish Chest]|h|r" }
fire("LOOT_OPENED", false, false)
expect(ns.LootAlert:IsShown(), "LOOT_OPENED scans the loot window")
expect(ns.LootAlert.lastMessage == "This item is on Loadout 2, roll need for it!", "loot window alert names Loadout 2")
fire("LOOT_READY", false)
expect(LM:WasRecentlyAlerted(91002, nil), "LOOT_READY does not re-alert the same drop")

LM:ResetDedupe()
ns.LootAlert:Hide()
fire("CHAT_MSG_LOOT", "Bob receives loot: |cffa335ee|Hitem:91004:0:0:0:0:0:0:0|h[Shared Trinket]|h|r.")
expect(ns.LootAlert:IsShown(), "CHAT_MSG_LOOT alerts when another player receives a saved item")
expect(ns.LootAlert.lastMessage == "This item is on Loadout 2 & 3, roll need for it!", "shared item lists Loadout 2 & 3")

LM:ResetDedupe()
ns.LootAlert:Hide()
MOCK_TIME = MOCK_TIME + 1
fire("START_LOOT_ROLL", 7, 60000)
fire("CHAT_MSG_LOOT", "You receive loot: |cffa335ee|Hitem:91001:0:0:0:0:0:0:0|h[Wish Helm]|h|r.")
expect(ns.LootAlert.lastItemID == 91001, "roll then chat for the same drop keeps a single alert item")

SL.SetAlertEnabled(false)
LM:ResetDedupe()
ns.LootAlert:Hide()
expect(not LM:OnLootRoll(7), "disabled loot alert suppresses drops")
SL.SetAlertEnabled(true)

LM:ResetDedupe()
ns.LootAlert:Hide()
slash("loottest")
expect(ns.LootAlert:IsShown(), "/slotking loottest shows a sample popup")

-- Repeat drop of the same item later in the same instance must alert again
MOCK_IN_INSTANCE = true
MOCK_INSTANCE_TYPE = "party"
LM:ResetDedupe()
ns.LootAlert:Hide()
MOCK_LOOT_SLOTS = { n = 1, [1] = "|cffa335ee|Hitem:91002:0:0:0:0:0:0:0|h[Wish Chest]|h|r" }
fire("LOOT_OPENED", false, false)
expect(ns.LootAlert:IsShown(), "first loot-window drop alerts")
fire("LOOT_CLOSED")
expect(LM.seenKeys["LOOT_OPENED:1:91002"] == nil, "LOOT_CLOSED clears the loot-window key")
ns.LootAlert:Hide()
MOCK_TIME = MOCK_TIME + (LM.DEDUPE_SECONDS or 12) + 1
fire("LOOT_OPENED", false, false)
expect(ns.LootAlert:IsShown(), "the same loot-window slot alerts again after the dedupe window")
expect(ns.LootAlert.lastItemID == 91002, "repeat loot-window drop still matches the saved chest")

LM:ResetDedupe()
ns.LootAlert:Hide()
fire("CHAT_MSG_LOOT", "Bob receives loot: |cffa335ee|Hitem:91004:0:0:0:0:0:0:0|h[Shared Trinket]|h|r.")
expect(ns.LootAlert:IsShown(), "first identical chat loot message alerts")
ns.LootAlert:Hide()
fire("CHAT_MSG_LOOT", "Bob receives loot: |cffa335ee|Hitem:91004:0:0:0:0:0:0:0|h[Shared Trinket]|h|r.")
expect(not ns.LootAlert:IsShown(), "identical chat loot inside the dedupe window does not re-alert")
MOCK_TIME = MOCK_TIME + (LM.DEDUPE_SECONDS or 12) + 1
fire("CHAT_MSG_LOOT", "Bob receives loot: |cffa335ee|Hitem:91004:0:0:0:0:0:0:0|h[Shared Trinket]|h|r.")
expect(ns.LootAlert:IsShown(), "identical chat loot alerts again after the dedupe window")

LM:ResetDedupe()
ns.LootAlert:Hide()
fire("ENCOUNTER_LOOT_RECEIVED", 1, 91001, "|cffa335ee|Hitem:91001:0:0:0:0:0:0:0|h[Wish Helm]|h|r")
expect(ns.LootAlert:IsShown(), "encounter loot alerts for a saved item")
ns.LootAlert:Hide()
MOCK_TIME = MOCK_TIME + (LM.DEDUPE_SECONDS or 12) + 1
fire("ENCOUNTER_LOOT_RECEIVED", 2, 91001, "|cffa335ee|Hitem:91001:0:0:0:0:0:0:0|h[Wish Helm]|h|r")
expect(ns.LootAlert:IsShown(), "a later encounter drop of the same item alerts again")

MOCK_IN_INSTANCE = false
MOCK_INSTANCE_TYPE = "none"
MOCK_LOOT_ROLLS = {}
MOCK_LOOT_SLOTS = {}
LM:ResetDedupe()
ns.LootAlert:Hide()

-- Restore mocks so later runs stay isolated
MOCK_SECRET = {}
MOCK_TALENT_RANKS = {}
MOCK_AURA_LIST = nil
MOCK_TOOLTIPS = {}
UnitStat = nil
UnitHealthMax = nil
GetExpertise = nil
UnitClass = function() return "Paladin", "PALADIN", 2 end
GC.SetApplyBisEnchants(false)
GC.SetIncludeActiveBuffs(true)

print(string.format("RESULT checks=%d fails=%d errors=%d", checks, fails, errors))
if fails > 0 or errors > 0 then os.exit(1) end
