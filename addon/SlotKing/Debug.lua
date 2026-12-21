local addonName, ns = ...

-- SlotKing debug & diagnostic logging.
-- Lightweight ring-buffered log (max 250 lines) kept in memory and mirrored into
-- SlotKingDB.debugLog once SavedVariables are available, so it survives /reload
-- and logout (WTF\Account\<ACCOUNT>\SavedVariables\SlotKing.lua).

local Debug = {
    buffer = {},
    maxEntries = 250,
    attached = false,
    warnedThisSession = false,
    errorCount = 0,
    session = 0,
}
ns.Debug = Debug

local PREFIX = "|cFFD4AF37[SlotKing]|r "
local LEVEL_COLORS = {
    INFO = "FFE8EBF2",
    WARN = "FFFFB347",
    ERR  = "FFFF6B6B",
    TEST = "FF5EC4FF",
}
local unpack = unpack or table.unpack

local function Print(msg)
    local frame = DEFAULT_CHAT_FRAME or ChatFrame1
    if frame and frame.AddMessage then
        frame:AddMessage(PREFIX .. tostring(msg))
    end
end
Debug.Print = Print

local function SafeToString(v)
    local ok, s = pcall(tostring, v)
    if ok and type(s) == "string" then
        return s
    end
    return "<" .. type(v) .. ">"
end

-- Avoid secret-value surprises: never compare/operate on possibly secret values.
local function IsSecret(v)
    if issecretvalue then
        local ok, secret = pcall(issecretvalue, v)
        return ok and secret == true
    end
    return false
end

local function Timestamp()
    if date then
        local ok, s = pcall(date, "%H:%M:%S")
        if ok and type(s) == "string" and not IsSecret(s) then
            return s
        end
    end
    if GetTime then
        local ok, t = pcall(GetTime)
        if ok and type(t) == "number" and not IsSecret(t) then
            local ok2, s = pcall(string.format, "%.1f", t)
            if ok2 then
                return s .. "s"
            end
        end
    end
    return "--:--:--"
end

local function SafeFormat(fmt, ...)
    local n = select("#", ...)
    if n == 0 then
        return SafeToString(fmt)
    end
    local ok, s = pcall(string.format, fmt, ...)
    if ok then
        return s
    end
    -- Bad format string or argument: fall back to a space-joined dump.
    local parts = { SafeToString(fmt) }
    for i = 1, n do
        parts[#parts + 1] = SafeToString(select(i, ...))
    end
    return table.concat(parts, " ") .. "  <format error>"
end

local function Trim(buf, max)
    while #buf > max do
        table.remove(buf, 1)
    end
end

function Debug:Log(level, tag, fmt, ...)
    level = tostring(level or "INFO")
    local msg = SafeFormat(fmt, ...)
    local line = string.format("%s [%-4s] [%s] %s", Timestamp(), level, tostring(tag or "-"), msg)

    local buf = self.buffer
    buf[#buf + 1] = line
    Trim(buf, self.maxEntries)

    if self.attached and SlotKingDB and type(SlotKingDB.debugLog) == "table" and SlotKingDB.debugLog ~= buf then
        local saved = SlotKingDB.debugLog
        saved[#saved + 1] = line
        Trim(saved, self.maxEntries)
    end

    if SlotKingDB and SlotKingDB.debugChat then
        Print("|c" .. (LEVEL_COLORS[level] or "FFE8EBF2") .. line .. "|r")
    end
    return line
end

-- Called from Core.lua on ADDON_LOADED for SlotKing, after SlotKingDB exists.
function Debug:AttachSavedVariables()
    if self.attached then
        return
    end
    SlotKingDB = SlotKingDB or {}
    if type(SlotKingDB.debugLog) ~= "table" then
        SlotKingDB.debugLog = {}
    end
    if SlotKingDB.debugChat == nil then
        SlotKingDB.debugChat = false
    end
    SlotKingDB.debugSessions = (tonumber(SlotKingDB.debugSessions) or 0) + 1
    self.session = SlotKingDB.debugSessions

    -- Merge: previous sessions' saved lines first, then anything logged before attach.
    local merged = {}
    for _, line in ipairs(SlotKingDB.debugLog) do
        if type(line) == "string" then
            merged[#merged + 1] = line
        end
    end
    if #merged > 0 then
        merged[#merged + 1] = string.format("%s [----] [Session] ---------- session #%d ----------", Timestamp(), self.session)
    end
    for _, line in ipairs(self.buffer) do
        merged[#merged + 1] = line
    end
    Trim(merged, self.maxEntries)

    self.buffer = merged
    SlotKingDB.debugLog = merged -- share the same table so future lines persist automatically
    self.attached = true
end

function Debug:Clear()
    wipe(self.buffer)
    if SlotKingDB then
        if type(SlotKingDB.debugLog) == "table" and SlotKingDB.debugLog ~= self.buffer then
            wipe(SlotKingDB.debugLog)
        end
        SlotKingDB.debugLog = self.buffer
    end
    self.errorCount = 0
end

function Debug:SetChatEcho(enabled)
    SlotKingDB = SlotKingDB or {}
    SlotKingDB.debugChat = enabled and true or false
    return SlotKingDB.debugChat
end

local function CaptureStack()
    if debugstack then
        local ok, s = pcall(debugstack, 2, 12, 6)
        if ok and type(s) == "string" then
            return s
        end
    end
    if debug and debug.traceback then
        local ok, s = pcall(debug.traceback, "", 3)
        if ok then
            return s
        end
    end
    return nil
end

local currentTag = nil
local function ErrorHandler(err)
    local stack = CaptureStack()
    local msg = SafeToString(err)
    if stack and stack ~= "" then
        return msg .. "\n" .. stack
    end
    return msg
end

-- Lua 5.1-safe protected call: xpcall(f, handler) takes no extra args, so wrap them.
function Debug:SafeCall(tag, fn, ...)
    if type(fn) ~= "function" then
        self:Log("ERR", tag, "SafeCall: target is not a function (%s)", type(fn))
        return false
    end
    local n = select("#", ...)
    local args = { ... }
    local prevTag = currentTag
    currentTag = tag
    local results = { xpcall(function()
        return fn(unpack(args, 1, n))
    end, ErrorHandler) }
    currentTag = prevTag

    if not results[1] then
        self.errorCount = self.errorCount + 1
        local detail = SafeToString(results[2])
        for line in string.gmatch(detail, "[^\r\n]+") do
            self:Log("ERR", tag, "%s", line)
        end
        if not self.warnedThisSession then
            self.warnedThisSession = true
            Print("|cFFFF6B6BAn error occurred (" .. tostring(tag) .. ").|r Type |cFFD4AF37/slotking log|r to view and copy the diagnostic log. (Further errors are logged silently.)")
        end
        return false
    end
    return true, unpack(results, 2)
end

--------------------------------------------------------------------------------
-- Environment snapshot
--------------------------------------------------------------------------------

local function YesNo(v)
    return v and "yes" or "no"
end

local function GetVersion()
    local v
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        local ok, r = pcall(C_AddOns.GetAddOnMetadata, addonName or "SlotKing", "Version")
        if ok then v = r end
    end
    if not v and GetAddOnMetadata then
        local ok, r = pcall(GetAddOnMetadata, addonName or "SlotKing", "Version")
        if ok then v = r end
    end
    return v or ns.VERSION or "?"
end
Debug.GetVersion = GetVersion

local function CountKeys(t)
    local c = 0
    if type(t) == "table" then
        for _ in pairs(t) do
            c = c + 1
        end
    end
    return c
end
Debug.CountKeys = CountKeys

function Debug:GetAPIProbe()
    local probe = {}
    local function add(name, present)
        probe[#probe + 1] = { name = name, present = present and true or false }
    end
    add("C_ClassTalents.GetActiveConfigID", C_ClassTalents and C_ClassTalents.GetActiveConfigID)
    add("C_Traits.GetConfigInfo", C_Traits and C_Traits.GetConfigInfo)
    add("C_Traits.GetGroupDisplayInfoByTreeID", C_Traits and C_Traits.GetGroupDisplayInfoByTreeID)
    add("Item.CreateFromItemID", Item and Item.CreateFromItemID)
    add("C_Item.GetItemInfo", C_Item and C_Item.GetItemInfo)
    add("C_Item.GetItemInfoInstant", C_Item and C_Item.GetItemInfoInstant)
    add("GameTooltip.SetItemByID", GameTooltip and GameTooltip.SetItemByID)
    add("GameTooltip_ShowCompareItem", GameTooltip_ShowCompareItem)
    add("GetInventoryItemID", GetInventoryItemID)
    add("C_Container.GetContainerNumSlots", C_Container and C_Container.GetContainerNumSlots)
    add("BackdropTemplateMixin", BackdropTemplateMixin)
    local modelOK = false
    if self.probeModel == nil and CreateFrame then
        local ok, m = pcall(CreateFrame, "PlayerModel")
        self.probeModel = (ok and m) or false
        if self.probeModel and self.probeModel.Hide then pcall(self.probeModel.Hide, self.probeModel) end
    end
    local m = self.probeModel
    modelOK = m and type(m.SetUnit) == "function" or false
    add("PlayerModel + SetUnit", modelOK)
    return probe
end

function Debug:GetEnvironmentSnapshot()
    local lines = {}
    local function L(fmt, ...)
        lines[#lines + 1] = SafeFormat(fmt, ...)
    end

    L("SlotKing version: %s", tostring(GetVersion()))
    if GetBuildInfo then
        local ok, version, build, bdate, toc = pcall(GetBuildInfo)
        if ok then
            L("GetBuildInfo: version=%s build=%s date=%s tocVersion=%s", tostring(version), tostring(build), tostring(bdate), tostring(toc))
        else
            L("GetBuildInfo: error %s", tostring(version))
        end
    else
        L("GetBuildInfo: unavailable")
    end
    L("WOW_PROJECT_ID: %s (WOW_PROJECT_CAMELOT=%s)", tostring(WOW_PROJECT_ID), tostring(WOW_PROJECT_CAMELOT))
    if date then
        local ok, d = pcall(date, "%Y-%m-%d %H:%M:%S")
        if ok then L("Report generated: %s (local)", tostring(d)) end
    end
    L("Log sessions recorded: %s", tostring(SlotKingDB and SlotKingDB.debugSessions or self.session))

    local PS = ns.PlayerState
    if PS then
        local ok, className, classFile, classID = pcall(PS.GetPlayerClass, PS)
        if ok then
            L("Player: class=%s (%s, id=%s) level=%s faction=%s", tostring(className), tostring(classFile), tostring(classID), tostring(UnitLevel and UnitLevel("player")), tostring(PS.detectedFaction or (UnitFactionGroup and UnitFactionGroup("player"))))
        end
        local ok2, specKey, dbg = pcall(PS.DetectPlayerSpec, PS)
        if ok2 and dbg then
            L("Detected spec: %s (method=%s, configID=%s, treeID=%s)", tostring(specKey), tostring(dbg.method), tostring(dbg.configID), tostring(dbg.treeID))
            if dbg.trees and #dbg.trees > 0 then
                for _, t in ipairs(dbg.trees) do
                    L("  Tree: %s (groupID=%s, order=%s) -> %s pts (matched=%s)", tostring(t.name), tostring(t.groupID), tostring(t.orderIndex), tostring(t.spent or 0), tostring(t.specKey))
                end
            else
                L("  Trees: (none returned)")
            end
        else
            L("Detected spec: unavailable (%s)", tostring(specKey))
        end
    end

    local st = ns.MainFrame and ns.MainFrame.state
    if st then
        L("UI state: class=%s spec=%s source=%s phase=%s slot=%s frameCreated=%s frameShown=%s",
            tostring(st.selectedClass), tostring(st.selectedSpec), tostring(st.selectedSource),
            tostring(st.selectedPhase), tostring(st.selectedSlot),
            YesNo(ns.MainFrame.frame), YesNo(ns.MainFrame.frame and ns.MainFrame.frame:IsShown()))
    end
    if SlotKingDB then
        L("SavedVariables: source=%s phase=%s debugChat=%s", tostring(SlotKingDB.source), tostring(SlotKingDB.phase), tostring(SlotKingDB.debugChat))
    else
        L("SavedVariables: SlotKingDB not initialized")
    end
    L("Errors caught this session: %d", self.errorCount)

    L("API probe:")
    for _, p in ipairs(self:GetAPIProbe()) do
        L("  %-38s %s", p.name, p.present and "OK" or "MISSING")
    end
    return table.concat(lines, "\n")
end

--------------------------------------------------------------------------------
-- Self-test
--------------------------------------------------------------------------------

function Debug:RunSelfTest()
    local passed, failed = 0, 0
    local function check(name, ok, detail)
        if ok then
            passed = passed + 1
        else
            failed = failed + 1
        end
        self:Log("TEST", "SelfTest", "%s %s%s", ok and "PASS" or "FAIL", name, detail and (" - " .. tostring(detail)) or "")
    end
    local function run(name, fn)
        local ok, res, detail = pcall(fn)
        if not ok then
            check(name, false, "error: " .. tostring(res))
        else
            check(name, res, detail)
        end
    end

    self:Log("TEST", "SelfTest", "===== self-test start =====")

    -- 1. Data tables
    run("1. Data tables loaded", function()
        local D = ns.Data
        if not D then return false, "ns.Data is nil" end
        local parts = {}
        parts[#parts + 1] = "Sources=" .. CountKeys(D.Sources)
        parts[#parts + 1] = "SourceOrder=" .. tostring(D.SourceOrder and #D.SourceOrder or 0)
        parts[#parts + 1] = "ItemLocations=" .. CountKeys(D.ItemLocations)
        local okAll = D.Sources ~= nil and D.SourceOrder ~= nil and #D.SourceOrder > 0 and CountKeys(D.ItemLocations) > 0
        -- Coverage across every class/spec/source
        local classesLoaded, specsLoaded, totalEntries = 0, 0, 0
        local uniqueItems = {}
        local perSource = {}
        local missing = {}
        for _, sid in ipairs(D.SourceOrder or { "wowtbc", "wowhead" }) do
            perSource[sid] = { specs = 0, entries = 0 }
        end
        for _, classFile in ipairs(ns.CLASS_ORDER or {}) do
            local classData = D.Rankings and D.Rankings[classFile]
            local classSpecs = 0
            local cInfo = ns.CLASSES and ns.CLASSES[classFile]
            for _, sp in ipairs((cInfo and cInfo.specs) or {}) do
                local specData = classData and classData[sp.key]
                if specData then
                    specsLoaded = specsLoaded + 1
                    classSpecs = classSpecs + 1
                end
                for _, sid in ipairs(D.SourceOrder or { "wowtbc", "wowhead" }) do
                    local src = specData and specData[sid]
                    if not src then
                        missing[#missing + 1] = classFile .. "/" .. sp.key .. "/" .. sid
                    else
                        perSource[sid].specs = perSource[sid].specs + 1
                        for _, phaseData in pairs(src) do
                            for _, entries in pairs(phaseData) do
                                perSource[sid].entries = perSource[sid].entries + #entries
                                totalEntries = totalEntries + #entries
                                for _, e in ipairs(entries) do
                                    uniqueItems[e.id] = true
                                end
                            end
                        end
                    end
                end
            end
            if classSpecs > 0 then
                classesLoaded = classesLoaded + 1
            end
            parts[#parts + 1] = string.format("%s=%d/%d specs", classFile, classSpecs, cInfo and #cInfo.specs or 0)
        end
        local uniq = 0
        for id in pairs(uniqueItems) do
            uniq = uniq + 1
            if D.ItemLocations and not D.ItemLocations[id] then
                missing[#missing + 1] = "ItemLocations missing " .. tostring(id)
            end
        end
        parts[#parts + 1] = string.format("TOTAL classes=%d specs=%d entries=%d uniqueItems=%d", classesLoaded, specsLoaded, totalEntries, uniq)
        for _, sid in ipairs(D.SourceOrder or { "wowtbc", "wowhead" }) do
            parts[#parts + 1] = string.format("%s: specs=%d entries=%d", sid, perSource[sid].specs, perSource[sid].entries)
        end
        if #missing > 0 then
            parts[#parts + 1] = "missing: " .. table.concat(missing, ", ")
        end
        if classesLoaded < 9 or specsLoaded == 0 or totalEntries == 0 then okAll = false end
        return okAll, table.concat(parts, "; ")
    end)

    -- 2. Player class & spec detection
    run("2. Player class & spec detection", function()
        local PS = ns.PlayerState
        if not PS then return false, "ns.PlayerState is nil" end
        local className, classFile = PS:GetPlayerClass()
        local specKey, dbg = PS:DetectPlayerSpec()
        local readable = dbg and dbg.configID ~= nil and dbg.treeID ~= nil
        local detail = string.format("class=%s (%s) spec=%s method=%s talentConfigReadable=%s configID=%s trees=%d",
            tostring(className), tostring(classFile), tostring(specKey), tostring(dbg and dbg.method),
            YesNo(readable), tostring(dbg and dbg.configID), dbg and dbg.trees and #dbg.trees or 0)
        return classFile ~= nil and specKey ~= nil, detail
    end)

    -- 3. Inventory & bag scan
    run("3. Inventory & bag scan", function()
        if not GetInventoryItemID then return false, "GetInventoryItemID missing" end
        local equipped = 0
        for slotID = 1, 19 do
            local id = GetInventoryItemID("player", slotID)
            if id and not IsSecret(id) then equipped = equipped + 1 end
        end
        local bagInfo = {}
        local bagItems = 0
        if C_Container and C_Container.GetContainerNumSlots then
            for bag = 0, (NUM_BAG_SLOTS or 4) do
                local n = C_Container.GetContainerNumSlots(bag) or 0
                bagInfo[#bagInfo + 1] = tostring(n)
                if C_Container.GetContainerItemID and not IsSecret(n) then
                    for slot = 1, n do
                        if C_Container.GetContainerItemID(bag, slot) then bagItems = bagItems + 1 end
                    end
                end
            end
        else
            return false, string.format("equipped slots filled=%d; C_Container.GetContainerNumSlots missing", equipped)
        end
        ns.PlayerState:ScanInventory()
        return true, string.format("equipped slots filled=%d/19; bag slots=[%s]; bag items=%d", equipped, table.concat(bagInfo, ","), bagItems)
    end)

    -- 4. Sample BiS item resolution
    run("4. Sample BiS item resolution", function()
        local st = ns.MainFrame and ns.MainFrame.state or {}
        local classFile = st.selectedClass or "PALADIN"
        local specKey = st.selectedSpec or "Holy"
        local sourceID = st.selectedSource or "wowtbc"
        local phaseID = st.selectedPhase or "phase1"
        local R = ns.Data and ns.Data.Rankings
        local specData = R and R[classFile] and R[classFile][specKey]
        if not specData then
            classFile, specKey = "PALADIN", "Holy"
            specData = R and R[classFile] and R[classFile][specKey]
        end
        local phaseData = specData and specData[sourceID] and specData[sourceID][phaseID]
        if not phaseData and specData then
            for sid, phases in pairs(specData) do
                for pid, pd in pairs(phases) do
                    sourceID, phaseID, phaseData = sid, pid, pd
                    break
                end
                if phaseData then break end
            end
        end
        if not phaseData then return false, "no ranking data found" end

        local ids = {}
        for _, sInfo in ipairs(ns.SLOT_LIST or {}) do
            local entries = phaseData[sInfo.key]
            if entries then
                for _, e in ipairs(entries) do
                    if #ids < 5 then ids[#ids + 1] = e.id end
                end
            end
            if #ids >= 5 then break end
        end
        if #ids == 0 then return false, "ranking has no item IDs" end

        local resolved = 0
        local parts = {}
        for _, id in ipairs(ids) do
            local icon, name
            if C_Item and C_Item.GetItemInfoInstant then
                local ok, _, _, _, _, ic = pcall(C_Item.GetItemInfoInstant, id)
                if ok then icon = ic end
            end
            if C_Item and C_Item.GetItemInfo then
                local ok, n = pcall(C_Item.GetItemInfo, id)
                if ok then name = n end
            end
            local itemObjOK = false
            if Item and Item.CreateFromItemID then
                local ok, obj = pcall(Item.CreateFromItemID, Item, id)
                itemObjOK = ok and obj ~= nil
                if itemObjOK and not name and obj.GetItemName then
                    local ok2, n = pcall(obj.GetItemName, obj)
                    if ok2 then name = n end
                end
            end
            if icon or name then resolved = resolved + 1 end
            parts[#parts + 1] = string.format("%s{icon=%s,name=%s,itemObj=%s}", tostring(id), tostring(icon), tostring(name), YesNo(itemObjOK))
        end
        return resolved > 0, string.format("%s/%s/%s/%s resolved %d/%d: %s", classFile, specKey, sourceID, phaseID, resolved, #ids, table.concat(parts, " "))
    end)

    -- 5. UI frame health
    run("5. UI frame health", function()
        local MF = ns.MainFrame
        if not MF then return false, "ns.MainFrame is nil" end
        if not MF.frame then
            MF:Create()
        end
        local f = MF.frame or _G["SlotKingMainFrame"]
        if not f then return false, "SlotKingMainFrame not created" end
        local w, h = f:GetWidth(), f:GetHeight()
        local slots = ns.PaperDoll and ns.PaperDoll.slotButtons and #ns.PaperDoll.slotButtons or 0
        local expectedSlots = #(ns.PAPERDOLL_LEFT or {}) + #(ns.PAPERDOLL_RIGHT or {}) + #(ns.PAPERDOLL_BOTTOM or {})
        local B = ns.Browser or {}
        local cards = B.cardPool and #B.cardPool or 0
        local headers = B.headerPool and #B.headerPool or 0
        local model = ns.PaperDoll and ns.PaperDoll.model
        local detail = string.format("size=%.0fx%.0f paperdollSlots=%d/%d browserCards=%d headers=%d model=%s logButton=%s",
            w or 0, h or 0, slots, expectedSlots, cards, headers, YesNo(model), YesNo(MF.logButton))
        local ok = (w or 0) > 0 and (h or 0) > 0 and slots > 0 and slots == expectedSlots and model ~= nil and B.cardPool ~= nil
        return ok, detail
    end)

    self:Log("TEST", "SelfTest", "===== self-test end: %d passed, %d failed =====", passed, failed)
    Print(string.format("Self-test: |cFF3CD070%d passed|r, %s%d failed|r - run |cFFD4AF37/slotking log|r to view/copy",
        passed, failed > 0 and "|cFFFF6B6B" or "|cFF98A2B7", failed))
    if ns.DebugFrame and ns.DebugFrame.frame and ns.DebugFrame.frame:IsShown() then
        ns.DebugFrame:Refresh()
    end
    return passed, failed
end

--------------------------------------------------------------------------------
-- Export
--------------------------------------------------------------------------------

function Debug:FormatExport()
    local out = {}
    out[#out + 1] = "=== SlotKing Diagnostic Log ==="
    local ok, snap = pcall(self.GetEnvironmentSnapshot, self)
    out[#out + 1] = ok and snap or ("(environment snapshot failed: " .. tostring(snap) .. ")")
    out[#out + 1] = ""
    out[#out + 1] = string.format("--- Log (%d entries, newest last) ---", #self.buffer)
    for _, line in ipairs(self.buffer) do
        out[#out + 1] = line
    end
    out[#out + 1] = "=== End SlotKing Diagnostic Log ==="
    return table.concat(out, "\n")
end
