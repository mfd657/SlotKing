local addonName, ns = ...

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cFFD4AF37[SlotKing]|r " .. tostring(msg))
end

local Debug = ns.Debug

local function Log(level, tag, fmt, ...)
    if Debug then
        Debug:Log(level, tag, fmt, ...)
    end
end

local function SafeCall(tag, fn, ...)
    if Debug then
        return Debug:SafeCall(tag, fn, ...)
    end
    return pcall(fn, ...)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
eventFrame:RegisterEvent("UNIT_INVENTORY_CHANGED")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("BANKFRAME_OPENED")
eventFrame:RegisterEvent("BANKFRAME_CLOSED")
eventFrame:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
eventFrame:RegisterEvent("PLAYER_TALENT_UPDATE")
eventFrame:RegisterEvent("TRAIT_CONFIG_UPDATED")
eventFrame:RegisterEvent("TRAIT_NODE_CHANGED")
eventFrame:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
eventFrame:RegisterEvent("UNIT_STATS")
eventFrame:RegisterEvent("UNIT_AURA")
eventFrame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
if ns.LootMonitor and ns.LootMonitor.RegisterEvents then
    ns.LootMonitor:RegisterEvents(eventFrame)
end

local function OnAddonLoaded()
    local existed = SlotKingDB ~= nil
    SlotKingDB = SlotKingDB or {}
    if Debug then
        Debug:AttachSavedVariables()
    end
    if not SlotKingDB.source then
        SlotKingDB.source = "wowtbc"
    end
    if not SlotKingDB.phase then
        SlotKingDB.phase = "phase1"
    end
    Log("INFO", "Core", "ADDON_LOADED %s v%s (SavedVariables %s, source=%s, phase=%s)",
        tostring(addonName), tostring(Debug and Debug.GetVersion() or ns.VERSION),
        existed and "restored" or "created", tostring(SlotKingDB.source), tostring(SlotKingDB.phase))
end

local function OnEvent(_, event, arg1, ...)
    if event == "ADDON_LOADED" and arg1 == addonName then
        OnAddonLoaded()
    elseif event == "PLAYER_LOGIN" then
        Log("INFO", "Core", "PLAYER_LOGIN")
    elseif event == "PLAYER_ENTERING_WORLD" then
        local isInitialLogin, isReloadingUi = arg1, ...
        Log("INFO", "Core", "PLAYER_ENTERING_WORLD (initialLogin=%s, reloadingUI=%s)", tostring(isInitialLogin), tostring(isReloadingUi))
        ns.PlayerState:ScanInventory()
        ns.MainFrame:Create()
        ns.MainFrame:InitStateFromPlayer()
        if ns.SavedLoadouts then
            ns.SavedLoadouts:EnsureEditor()
        end
        if ns.LootMonitor then
            ns.LootMonitor:OnEvent("PLAYER_ENTERING_WORLD", isInitialLogin, isReloadingUi)
        end
        local st = ns.MainFrame.state
        Log("INFO", "Core", "Initialized UI state: class=%s spec=%s source=%s phase=%s slot=%s",
            tostring(st.selectedClass), tostring(st.selectedSpec), tostring(st.selectedSource), tostring(st.selectedPhase), tostring(st.selectedSlot))
    elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "BAG_UPDATE_DELAYED"
        or (event == "UNIT_INVENTORY_CHANGED" and arg1 == "player") then
        ns.PlayerState:ScanInventory()
        if ns.GearCompare then
            ns.GearCompare:ScanBags()
        end
        if ns.StatEngine then
            ns.StatEngine.Refresh()
        end
        if ns.MainFrame.frame and ns.MainFrame.frame:IsShown() then
            ns.MainFrame:Refresh(false)
            if event == "PLAYER_EQUIPMENT_CHANGED" or event == "UNIT_INVENTORY_CHANGED" then
                ns.PaperDoll:RefreshModel()
                if ns.GearCompareUI then
                    ns.GearCompareUI:RefreshModel()
                end
            end
        end
    elseif event == "BANKFRAME_OPENED" then
        if ns.GearCompare then
            ns.GearCompare:OnBankOpened()
        end
        if ns.MainFrame.frame and ns.MainFrame.frame:IsShown() then
            ns.MainFrame:Refresh(false)
        end
    elseif event == "BANKFRAME_CLOSED" then
        if ns.GearCompare then
            ns.GearCompare:OnBankClosed()
        end
    elseif event == "PLAYERBANKSLOTS_CHANGED" then
        if ns.GearCompare then
            ns.GearCompare:OnBankSlotsChanged()
        end
        if ns.MainFrame.frame and ns.MainFrame.frame:IsShown() then
            ns.MainFrame:Refresh(false)
        end
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if ns.MainFrame.frame and ns.MainFrame.frame:IsShown()
            and (ns.MainFrame.state.selectedTab == "COMPARE" or ns.MainFrame.state.selectedTab == "LOADOUTS") then
            ns.MainFrame:Refresh(false)
        end
    elseif event == "PLAYER_TALENT_UPDATE" or event == "TRAIT_CONFIG_UPDATED"
        or event == "TRAIT_NODE_CHANGED" or event == "ACTIVE_TALENT_GROUP_CHANGED" then
        Log("INFO", "Core", "%s - re-detecting spec", event)
        ns.PlayerState:DetectPlayerSpec()
        if ns.StatEngine then
            ns.StatEngine.Refresh()
        end
        if ns.MainFrame.frame and ns.MainFrame.frame:IsShown() then
            ns.MainFrame:Refresh(false)
        end
    elseif event == "UNIT_STATS" or event == "UNIT_AURA" or event == "UPDATE_SHAPESHIFT_FORM" then
        if arg1 == "player" or arg1 == nil then
            if ns.StatEngine then
                ns.StatEngine.Refresh()
            end
            if ns.MainFrame.frame and ns.MainFrame.frame:IsShown() and ns.MainFrame.state.selectedTab == "COMPARE" then
                ns.MainFrame:Refresh(false)
            end
        end
    elseif ns.LootMonitor then
        ns.LootMonitor:OnEvent(event, arg1, ...)
    end
end

eventFrame:SetScript("OnEvent", function(self, event, ...)
    SafeCall("Event:" .. tostring(event), OnEvent, self, event, ...)
end)

local function PrintDebugInfo()
    local className, classFile, classID = ns.PlayerState:GetPlayerClass()
    local faction = ns.PlayerState:GetPlayerFaction()
    local specKey, dbg = ns.PlayerState:DetectPlayerSpec()
    ns.PlayerState:ScanInventory()

    Print(string.format("Class: %s (%s, id=%s) | Faction: %s", tostring(className), tostring(classFile), tostring(classID), tostring(faction)))
    Print(string.format("Detected Spec: %s (method=%s, configID=%s, treeID=%s)", tostring(specKey), tostring(dbg.method), tostring(dbg.configID), tostring(dbg.treeID)))
    if dbg.trees and #dbg.trees > 0 then
        for _, t in ipairs(dbg.trees) do
            Print(string.format("  Tree: %s (groupID=%s, order=%s) -> %d pts (matched=%s)", tostring(t.name), tostring(t.groupID), tostring(t.orderIndex), t.spent or 0, tostring(t.specKey)))
        end
    else
        Print("  Trees: (none returned by C_Traits)")
    end

    local rangedID = GetInventoryItemID("player", 18)
    local rangedTex = GetInventoryItemTexture("player", 18)
    local rangedLink = GetInventoryItemLink("player", 18)
    Print(string.format("Slot 18 (Libram/Ranged): itemID=%s, link=%s, tex=%s", tostring(rangedID), tostring(rangedLink), tostring(rangedTex)))

    local st = ns.MainFrame.state
    Print(string.format("UI State: class=%s, spec=%s, source=%s, phase=%s, slot=%s", tostring(st.selectedClass), tostring(st.selectedSpec), tostring(st.selectedSource), tostring(st.selectedPhase), tostring(st.selectedSlot)))
end

local function PrintHelp()
    Print("Commands:")
    Print("  |cFFD4AF37/slotking|r (or |cFFD4AF37/sking|r) - toggle the SlotKing window")
    Print("  |cFFD4AF37/slotking log|r - open the copyable diagnostic log window")
    Print("  |cFFD4AF37/slotking log clear|r - clear the saved diagnostic log")
    Print("  |cFFD4AF37/slotking test|r - run the self-test and open the log window")
    Print("  |cFFD4AF37/slotking debug|r - toggle live debug output in chat")
    Print("  |cFFD4AF37/slotking info|r - print class/spec/inventory detection info")
    Print("  |cFFD4AF37/slotking minimap|r - show or hide the minimap button")
    Print("  |cFFD4AF37/slotking reset|r - reset window position and slot filter")
    Print("  |cFFD4AF37/slotking loottest|r - show a sample saved-loadout loot alert")
    Print("  |cFFD4AF37/slotking help|r - show this list")
end

local function OpenLog()
    if ns.DebugFrame then
        ns.DebugFrame:Show()
    else
        Print("Log window unavailable.")
    end
end

local function HandleSlash(msg)
    msg = strtrim(msg or "")
    local cmd, rest = string.match(msg, "^(%S*)%s*(.-)$")
    cmd = string.lower(cmd or "")
    rest = string.lower(strtrim(rest or ""))
    Log("INFO", "Slash", "/%s %s", "slotking", msg)

    if cmd == "reset" then
        ns.MainFrame:ResetPosition()
        Print("Window position and slot filter reset.")
    elseif cmd == "log" then
        if rest == "clear" then
            if Debug then
                Debug:Clear()
                Debug:Log("INFO", "Debug", "Log cleared by user")
            end
            if ns.DebugFrame and ns.DebugFrame.frame and ns.DebugFrame.frame:IsShown() then
                ns.DebugFrame:Refresh()
            end
            Print("Diagnostic log cleared.")
        else
            OpenLog()
        end
    elseif cmd == "test" then
        if Debug then
            Debug:RunSelfTest()
        end
        OpenLog()
    elseif cmd == "debug" then
        if rest == "info" then
            PrintDebugInfo()
        elseif Debug then
            local on = Debug:SetChatEcho(not (SlotKingDB and SlotKingDB.debugChat))
            Debug:Log("INFO", "Debug", "Live chat debug output %s", on and "enabled" or "disabled")
            Print("Live debug output in chat " .. (on and "|cFF3CD070ON|r" or "|cFF98A2B7OFF|r") .. ".")
        end
    elseif cmd == "info" then
        PrintDebugInfo()
    elseif cmd == "minimap" then
        if ns.MinimapButton then
            local shown = ns.MinimapButton:Toggle()
            Print("Minimap button " .. (shown and "|cFF3CD070shown|r" or "|cFF98A2B7hidden|r") .. ".")
        else
            Print("Minimap button unavailable.")
        end
    elseif cmd == "loottest" then
        if ns.LootMonitor then
            ns.LootMonitor:ShowTestAlert()
            Print("Showing a sample loadout loot alert.")
        else
            Print("Loot alert unavailable.")
        end
    elseif cmd == "help" then
        PrintHelp()
    elseif cmd == "" then
        ns.MainFrame:Toggle()
    else
        Print("Unknown command '" .. cmd .. "'.")
        PrintHelp()
    end
end

SLASH_SLOTKING1 = "/slotking"
SLASH_SLOTKING2 = "/sking"
SlashCmdList["SLOTKING"] = function(msg)
    SafeCall("Slash", HandleSlash, msg)
end
