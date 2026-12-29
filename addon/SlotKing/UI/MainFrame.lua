local _, ns = ...

local MainFrame = {
    state = {
        selectedClass = "PALADIN",
        selectedSpec = "Holy",
        selectedSource = "wowtbc",
        selectedPhase = "phase1",
        selectedSlot = "ALL",
        selectedTab = "BIS",
    },
}
ns.MainFrame = MainFrame

local T = ns.THEME

-- Picks preferredPhase if the current class/spec/source has data for it, otherwise the
-- closest sensible phase (Phase 1 if available, else the first available phase).
local function EnsureValidPhase(sourceID, preferredPhase, classFile, specKey)
    local phases = ns.GetAvailablePhases and ns.GetAvailablePhases(classFile, specKey, sourceID)
    if not phases then
        local srcObj = ns.Data and ns.Data.Sources and ns.Data.Sources[sourceID]
        phases = srcObj and srcObj.phases or {}
    end
    if #phases == 0 then
        return preferredPhase or "phase1"
    end
    for _, p in ipairs(phases) do
        if p.id == preferredPhase then
            return preferredPhase
        end
    end
    for _, p in ipairs(phases) do
        if p.id == "phase1" then
            return "phase1"
        end
    end
    return phases[1].id
end

-- Re-validates spec (for the selected class) and phase (for the selected spec/source).
function MainFrame:NormalizeState()
    local st = self.state
    if not ns.CLASSES[st.selectedClass] then
        st.selectedClass = "PALADIN"
    end
    if not ns.IsValidSpec(st.selectedClass, st.selectedSpec) then
        local cInfo = ns.CLASSES[st.selectedClass]
        st.selectedSpec = cInfo.specs[1].key
    end
    if not (ns.Data and ns.Data.Sources and ns.Data.Sources[st.selectedSource]) then
        st.selectedSource = (ns.Data and ns.Data.SourceOrder and ns.Data.SourceOrder[1]) or "wowtbc"
    end
    st.selectedPhase = EnsureValidPhase(st.selectedSource, st.selectedPhase, st.selectedClass, st.selectedSpec)
    if st.selectedSlot ~= "ALL" and not ns.SLOT_BY_KEY[st.selectedSlot] then
        st.selectedSlot = "ALL"
    end
end

function MainFrame:Create()
    if self.frame then
        return self.frame
    end

    local f = CreateFrame("Frame", "SlotKingMainFrame", UIParent, "BackdropTemplate")
    f:SetSize(876, 584)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    ns.Widgets.ApplyBackdrop(f, T.bgDark, T.borderGold, 1)

    f:SetScript("OnDragStart", function(self)
        ns.Widgets.HideDropdownMenu()
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if SlotKingDB then
            local point, _, relPoint, x, y = self:GetPoint()
            SlotKingDB.point = { point, relPoint, x, y }
        end
    end)

    f:SetScript("OnShow", function()
        if ns.Debug then ns.Debug:Log("INFO", "MainFrame", "Window shown") end
        local function onShow()
            ns.PlayerState:ScanInventory()
            if ns.GearCompare then
                ns.GearCompare:ScanBags()
            end
            MainFrame:Refresh(false)
            ns.PaperDoll:RefreshModel()
            if ns.GearCompareUI then
                ns.GearCompareUI:RefreshModel()
            end
            if ns.SavedLoadoutsUI then
                ns.SavedLoadoutsUI:RefreshModel()
            end
        end
        if ns.Debug then
            ns.Debug:SafeCall("MainFrame:OnShow", onShow)
        else
            onShow()
        end
    end)

    f:SetScript("OnHide", function()
        ns.Widgets.HideDropdownMenu()
        ns.Tooltips.Hide()
    end)

    -- Register for Escape-to-close
    if UISpecialFrames then
        tinsert(UISpecialFrames, "SlotKingMainFrame")
    end

    -- Top Title Bar
    local titleBar = CreateFrame("Frame", nil, f)
    titleBar:SetPoint("TOPLEFT", 12, -4)
    titleBar:SetPoint("TOPRIGHT", -12, -4)
    titleBar:SetHeight(26)

    local titleText = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleText:SetPoint("LEFT", 2, 0)
    titleText:SetText("|cFFD4AF37SlotKing|r  |cFF7A8499v" .. ns.VERSION .. "|r")

    local closeBtn = CreateFrame("Button", nil, titleBar, "BackdropTemplate")
    closeBtn:SetSize(22, 22)
    closeBtn:SetPoint("RIGHT", 0, 0)
    ns.Widgets.ApplyBackdrop(closeBtn, T.bgButton, T.borderSubtle, 1)
    local closeLabel = closeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    closeLabel:SetPoint("CENTER", 0, 1)
    closeLabel:SetText("x")
    closeLabel:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
    closeBtn:SetScript("OnEnter", function(b)
        b:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
    end)
    closeBtn:SetScript("OnLeave", function(b)
        b:SetBackdropBorderColor(T.borderSubtle[1], T.borderSubtle[2], T.borderSubtle[3], 0.85)
    end)
    closeBtn:SetScript("OnClick", function()
        f:Hide()
    end)

    -- Subtle "Log" button next to close: opens the diagnostic log window
    local logBtn = ns.Widgets.CreateButton(titleBar, 38, 20, "Log", function()
        if ns.DebugFrame then
            if ns.Debug then
                ns.Debug:SafeCall("DebugFrame:Show", ns.DebugFrame.Show, ns.DebugFrame)
            else
                ns.DebugFrame:Show()
            end
        end
    end)
    logBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
    logBtn:SetAlpha(0.75)
    logBtn:SetScript("OnEnter", function(b)
        b:SetAlpha(1)
        b:SetBackdropColor(T.bgButtonHov[1], T.bgButtonHov[2], T.bgButtonHov[3], 1)
        b:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
        GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Diagnostic Log", T.textGold[1], T.textGold[2], T.textGold[3])
        GameTooltip:AddLine("View, copy, or run the self-test. Also: /slotking log", T.textMuted[1], T.textMuted[2], T.textMuted[3], true)
        GameTooltip:Show()
    end)
    logBtn:SetScript("OnLeave", function(b)
        b:SetAlpha(0.75)
        b:SetBackdropColor(T.bgButton[1], T.bgButton[2], T.bgButton[3], 1)
        b:SetBackdropBorderColor(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.9)
        GameTooltip:Hide()
    end)
    self.logButton = logBtn

    -- Per-spec "BIS List Last Updated on: <Date>" (right side, clear of the tabs and Log / close)
    local lastUpdatedText = titleBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lastUpdatedText:SetPoint("RIGHT", logBtn, "LEFT", -10, 0)
    lastUpdatedText:SetJustifyH("RIGHT")
    lastUpdatedText:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    lastUpdatedText:SetText("BIS List Last Updated on: Unknown")
    self.lastUpdatedText = lastUpdatedText

    -- Top-level tabs: BiS List (existing view) and Gear Compare
    local function StyleTab(btn, active)
        if active then
            btn:SetBackdropColor(T.bgButtonHov[1], T.bgButtonHov[2], T.bgButtonHov[3], 1)
            btn:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
            btn.label:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
        else
            btn:SetBackdropColor(T.bgButton[1], T.bgButton[2], T.bgButton[3], 1)
            btn:SetBackdropBorderColor(T.borderSubtle[1], T.borderSubtle[2], T.borderSubtle[3], 0.85)
            btn.label:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
        end
    end

    local tabBis = ns.Widgets.CreateButton(titleBar, 78, 20, "BiS List", function()
        MainFrame:SetTab("BIS")
    end)
    tabBis:SetPoint("LEFT", titleText, "RIGHT", 14, 0)
    self.tabBis = tabBis

    local tabCompare = ns.Widgets.CreateButton(titleBar, 104, 20, "Gear Compare", function()
        MainFrame:SetTab("COMPARE")
    end)
    tabCompare:SetPoint("LEFT", tabBis, "RIGHT", 6, 0)
    self.tabCompare = tabCompare

    local tabLoadouts = ns.Widgets.CreateButton(titleBar, 84, 20, "Loadouts", function()
        MainFrame:SetTab("LOADOUTS")
    end)
    tabLoadouts:SetPoint("LEFT", tabCompare, "RIGHT", 6, 0)
    self.tabLoadouts = tabLoadouts
    self.StyleTab = StyleTab

    self.frame = f

    -- Left Panel: Character PaperDoll
    ns.PaperDoll:Create(f, function(slotKey)
        -- Clicking active slot again clears filter back to All Slots
        local prev = self.state.selectedSlot
        if self.state.selectedSlot == slotKey then
            self.state.selectedSlot = "ALL"
        else
            self.state.selectedSlot = slotKey
        end
        if ns.Debug then ns.Debug:Log("INFO", "MainFrame", "Slot filter (paperdoll): %s -> %s", tostring(prev), tostring(self.state.selectedSlot)) end
        self:Refresh(true)
    end, function()
        if ns.Debug then ns.Debug:Log("INFO", "MainFrame", "Slot filter reset via PaperDoll Reset (was %s)", tostring(self.state.selectedSlot)) end
        self.state.selectedSlot = "ALL"
        self:Refresh(true)
    end)

    -- Right Panel: BiS List Browser
    ns.Browser:Create(f, {
        onClassSelect = function(classFile)
            if ns.Debug then ns.Debug:Log("INFO", "MainFrame", "Class changed: %s -> %s", tostring(self.state.selectedClass), tostring(classFile)) end
            self.state.selectedClass = classFile
            local _, playerClass = ns.PlayerState:GetPlayerClass()
            if classFile == playerClass and ns.PlayerState.detectedSpec then
                self.state.selectedSpec = ns.PlayerState.detectedSpec
            else
                local cInfo = ns.CLASSES[classFile]
                self.state.selectedSpec = (cInfo and cInfo.specs[1] and cInfo.specs[1].key) or "Holy"
            end
            self:NormalizeState()
            self:Refresh(true)
        end,
        onSpecSelect = function(specKey)
            if ns.Debug then ns.Debug:Log("INFO", "MainFrame", "Spec changed: %s -> %s", tostring(self.state.selectedSpec), tostring(specKey)) end
            self.state.selectedSpec = specKey
            self:NormalizeState()
            self:Refresh(true)
        end,
        onSlotSelect = function(slotKey)
            if ns.Debug then ns.Debug:Log("INFO", "MainFrame", "Slot filter (dropdown): %s -> %s", tostring(self.state.selectedSlot), tostring(slotKey or "ALL")) end
            self.state.selectedSlot = slotKey or "ALL"
            self:Refresh(true)
        end,
        onSourceSelect = function(sourceID)
            if ns.Debug then ns.Debug:Log("INFO", "MainFrame", "Source changed: %s -> %s", tostring(self.state.selectedSource), tostring(sourceID)) end
            self.state.selectedSource = sourceID
            self.state.selectedPhase = EnsureValidPhase(sourceID, self.state.selectedPhase, self.state.selectedClass, self.state.selectedSpec)
            if SlotKingDB then
                SlotKingDB.source = self.state.selectedSource
                SlotKingDB.phase = self.state.selectedPhase
            end
            self:Refresh(true)
        end,
        onPhaseSelect = function(phaseID)
            if ns.Debug then ns.Debug:Log("INFO", "MainFrame", "Phase changed: %s -> %s", tostring(self.state.selectedPhase), tostring(phaseID)) end
            self.state.selectedPhase = phaseID
            if SlotKingDB then
                SlotKingDB.phase = phaseID
            end
            self:Refresh(true)
        end,
    })

    if ns.GearCompareUI then
        ns.GearCompareUI:Create(f)
    end
    if ns.SavedLoadoutsUI then
        ns.SavedLoadoutsUI:Create(f)
    end
    if ns.LootAlert then
        ns.LootAlert:Create()
    end

    self:ApplyTabVisibility()

    f:Hide()
    return f
end

function MainFrame:ApplyTabVisibility()
    local tab = self.state.selectedTab or "BIS"
    local isCompare = tab == "COMPARE"
    local isLoadouts = tab == "LOADOUTS"
    local isBis = not isCompare and not isLoadouts
    if ns.PaperDoll and ns.PaperDoll.panel then
        ns.PaperDoll.panel:SetShown(isBis)
    end
    if ns.Browser and ns.Browser.panel then
        ns.Browser.panel:SetShown(isBis)
    end
    if ns.GearCompareUI and ns.GearCompareUI.panel then
        if isCompare then
            if not ns.GearCompareUI.panel:IsShown() then
                ns.GearCompareUI:Show()
            end
        else
            ns.GearCompareUI:Hide()
        end
    end
    if ns.SavedLoadoutsUI and ns.SavedLoadoutsUI.panel then
        if isLoadouts then
            if not ns.SavedLoadoutsUI.panel:IsShown() then
                ns.SavedLoadoutsUI:Show()
            end
        else
            ns.SavedLoadoutsUI:Hide()
        end
    end
    if self.tabBis and self.StyleTab then
        self.StyleTab(self.tabBis, isBis)
        self.StyleTab(self.tabCompare, isCompare)
        if self.tabLoadouts then
            self.StyleTab(self.tabLoadouts, isLoadouts)
        end
    end
    if self.lastUpdatedText then
        self.lastUpdatedText:SetShown(isBis)
    end
end

function MainFrame:SetTab(tab)
    if tab ~= "COMPARE" and tab ~= "LOADOUTS" then
        tab = "BIS"
    end
    local prev = self.state.selectedTab
    self.state.selectedTab = tab
    if ns.Debug then
        ns.Debug:Log("INFO", "MainFrame", "Tab changed: %s -> %s", tostring(prev), tostring(tab))
    end
    if tab == "COMPARE" and ns.GearCompare then
        ns.GearCompare:EnsureLoadout()
        ns.GearCompare:ScanBags()
    end
    if tab == "LOADOUTS" then
        if ns.SavedLoadouts then
            ns.SavedLoadouts:EnsureEditor()
        end
        if ns.GearCompare then
            ns.GearCompare:ScanBags()
        end
    end
    self:ApplyTabVisibility()
    self:Refresh(false)
end

function MainFrame:InitStateFromPlayer()
    local _, playerClass = ns.PlayerState:GetPlayerClass()
    local detectedSpec = ns.PlayerState:DetectPlayerSpec()

    self.state.selectedClass = playerClass or "PALADIN"
    self.state.selectedSpec = detectedSpec or "Holy"
    self.state.selectedSlot = "ALL"

    local savedSource = (SlotKingDB and SlotKingDB.source) or "wowtbc"
    if not (ns.Data and ns.Data.Sources and ns.Data.Sources[savedSource]) then
        savedSource = "wowtbc"
    end
    self.state.selectedSource = savedSource
    self.state.selectedPhase = EnsureValidPhase(savedSource, SlotKingDB and SlotKingDB.phase, self.state.selectedClass, self.state.selectedSpec)
    self:NormalizeState()

    if ns.Debug then
        ns.Debug:Log("INFO", "MainFrame", "InitStateFromPlayer: playerClass=%s detectedSpec=%s savedSource=%s -> source=%s phase=%s",
            tostring(playerClass), tostring(self.state.selectedSpec), tostring(SlotKingDB and SlotKingDB.source), tostring(self.state.selectedSource), tostring(self.state.selectedPhase))
    end

    if self.frame and SlotKingDB and SlotKingDB.point then
        local p = SlotKingDB.point
        self.frame:ClearAllPoints()
        self.frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end
end

function MainFrame:UpdateLastUpdatedText()
    if not self.lastUpdatedText then
        return
    end
    local st = self.state
    local dateStr = "Unknown"
    if ns.GetSpecLastUpdated then
        dateStr = ns.GetSpecLastUpdated(st.selectedSource, st.selectedClass, st.selectedSpec) or "Unknown"
    end
    self.lastUpdatedText:SetText("BIS List Last Updated on: " .. tostring(dateStr))
end

function MainFrame:Refresh(resetScroll)
    if not self.frame then
        return
    end
    self:NormalizeState()
    self:UpdateLastUpdatedText()
    self:ApplyTabVisibility()
    if self.state.selectedTab == "COMPARE" then
        if ns.GearCompareUI then
            if ns.Debug then
                ns.Debug:SafeCall("GearCompareUI:Refresh", ns.GearCompareUI.Refresh, ns.GearCompareUI)
            else
                ns.GearCompareUI:Refresh()
            end
        end
        return
    end
    if self.state.selectedTab == "LOADOUTS" then
        if ns.SavedLoadoutsUI then
            if ns.Debug then
                ns.Debug:SafeCall("SavedLoadoutsUI:Refresh", ns.SavedLoadoutsUI.Refresh, ns.SavedLoadoutsUI)
            else
                ns.SavedLoadoutsUI:Refresh()
            end
        end
        return
    end
    if ns.Debug then
        ns.Debug:SafeCall("PaperDoll:Refresh", ns.PaperDoll.Refresh, ns.PaperDoll, self.state)
        ns.Debug:SafeCall("Browser:Refresh", ns.Browser.Refresh, ns.Browser, self.state, resetScroll)
    else
        ns.PaperDoll:Refresh(self.state)
        ns.Browser:Refresh(self.state, resetScroll)
    end
end

function MainFrame:Toggle()
    if ns.Debug then
        return ns.Debug:SafeCall("MainFrame:Toggle", MainFrame.DoToggle, self)
    end
    return self:DoToggle()
end

function MainFrame:DoToggle()
    local f = self:Create()
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
    end
end

function MainFrame:ResetPosition()
    local f = self:Create()
    f:ClearAllPoints()
    f:SetPoint("CENTER")
    if SlotKingDB then
        SlotKingDB.point = nil
    end
    self.state.selectedSlot = "ALL"
    self:Refresh(true)
end
