-- Gear Compare tab: virtual PaperDoll, slot item picker, and live stat comparison.
local _, ns = ...

local GearCompareUI = {}
ns.GearCompareUI = GearCompareUI

local T = ns.THEME
local GC = nil

local function CreateCompareSlotButton(parent, slotDef, onSlotClick)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(38, 38)
    ns.Widgets.ApplyBackdrop(btn, T.bgDark, T.borderSubtle, 1)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    btn.icon = icon

    local selBorder = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    selBorder:SetPoint("TOPLEFT", -2, 2)
    selBorder:SetPoint("BOTTOMRIGHT", 2, -2)
    selBorder:SetFrameLevel((btn.GetFrameLevel and btn:GetFrameLevel() or 1) + 3)
    selBorder:SetBackdrop({
        edgeFile = T.whiteTex,
        edgeSize = 2,
    })
    selBorder:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
    selBorder:Hide()
    btn.selBorder = selBorder

    local changedMark = btn:CreateTexture(nil, "OVERLAY")
    changedMark:SetSize(8, 8)
    changedMark:SetPoint("TOPRIGHT", -2, -2)
    changedMark:SetColorTexture(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
    changedMark:Hide()
    btn.changedMark = changedMark

    btn.slotDef = slotDef

    if slotDef.dimmed then
        btn:SetAlpha(0.40)
    end

    btn:SetScript("OnEnter", function(self)
        if not slotDef.dimmed then
            self:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
        end
        local gc = ns.GearCompare
        local entry = gc and gc:GetSlotItem(slotDef.slotID)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if entry and entry.itemID then
            if entry.itemLink and GameTooltip.SetHyperlink then
                GameTooltip:SetHyperlink(entry.itemLink)
            elseif GameTooltip.SetItemByID then
                GameTooltip:SetItemByID(entry.itemID)
            else
                GameTooltip:AddLine(gc.GetItemName(entry.itemID), 1, 1, 1)
            end
            if gc:IsSlotChanged(slotDef.slotID) then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("|cFFD4AF37Comparison item (not equipped)|r")
            end
        else
            GameTooltip:AddLine(slotDef.label or "Slot", T.textGold[1], T.textGold[2], T.textGold[3])
            GameTooltip:AddLine("Empty Slot", T.textMuted[1], T.textMuted[2], T.textMuted[3])
        end
        if not slotDef.dimmed then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("|cFFD4AF37Click to choose a comparison item|r")
        end
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function(self)
        ns.Tooltips.Hide()
        if self.refreshBorder then
            self:refreshBorder()
        end
    end)

    btn:SetScript("OnClick", function()
        if slotDef.dimmed or not slotDef.key then
            return
        end
        if onSlotClick then
            onSlotClick(slotDef.slotID)
        end
    end)

    return btn
end

local function CreatePickerRow(parent)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetHeight(36)
    ns.Widgets.ApplyBackdrop(row, T.bgCard, T.borderSubtle, 1)

    local iconBox = CreateFrame("Frame", nil, row, "BackdropTemplate")
    iconBox:SetSize(28, 28)
    iconBox:SetPoint("LEFT", 4, 0)
    ns.Widgets.ApplyBackdrop(iconBox, T.bgDark, T.borderSubtle, 1)
    row.iconBox = iconBox

    local icon = iconBox:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.icon = icon

    local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameText:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 8, -2)
    nameText:SetPoint("RIGHT", row, "RIGHT", -70, 0)
    nameText:SetJustifyH("LEFT")
    nameText:SetWordWrap(false)
    row.nameText = nameText

    local subText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subText:SetPoint("BOTTOMLEFT", iconBox, "BOTTOMRIGHT", 8, 2)
    subText:SetPoint("RIGHT", row, "RIGHT", -70, 0)
    subText:SetJustifyH("LEFT")
    subText:SetWordWrap(false)
    row.subText = subText

    local badge = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badge:SetPoint("RIGHT", -8, 0)
    badge:SetJustifyH("RIGHT")
    row.badge = badge

    row:SetScript("OnEnter", function(self)
        self:SetBackdropColor(T.bgCardHover[1], T.bgCardHover[2], T.bgCardHover[3], 1)
        self:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 0.95)
        if self.itemID then
            ns.Tooltips.ShowItem(self, self.itemID, self.rankLabel, self.sourceText, self.ownership)
        end
    end)
    row:SetScript("OnLeave", function(self)
        self:SetBackdropColor(T.bgCard[1], T.bgCard[2], T.bgCard[3], 0.96)
        self:SetBackdropBorderColor(T.borderSubtle[1], T.borderSubtle[2], T.borderSubtle[3], 0.85)
        ns.Tooltips.Hide()
    end)
    row:SetScript("OnClick", function(self)
        if self.itemID and GearCompareUI.onPickItem then
            GearCompareUI.onPickItem(self.itemID, self.itemLink, self.sourceTag)
        end
    end)
    row:Hide()
    return row
end

function GearCompareUI:Create(parent)
    if self.panel then
        return self.panel
    end
    GC = ns.GearCompare

    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -34)
    panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -10, 10)
    panel:Hide()
    self.panel = panel

    -- Left PaperDoll panel (same 17-slot layout as BiS)
    local doll = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    doll:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    doll:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0)
    doll:SetWidth(332)
    ns.Widgets.ApplyBackdrop(doll, T.bgPanel, T.borderGold, 1)
    self.doll = doll

    local header = CreateFrame("Frame", nil, doll)
    header:SetPoint("TOPLEFT", 12, -10)
    header:SetPoint("TOPRIGHT", -12, -10)
    header:SetHeight(52)

    local portraitBg = CreateFrame("Frame", nil, header, "BackdropTemplate")
    portraitBg:SetSize(46, 46)
    portraitBg:SetPoint("LEFT", 2, 0)
    ns.Widgets.ApplyBackdrop(portraitBg, T.bgDark, T.borderGold, 1)

    local portrait = portraitBg:CreateTexture(nil, "ARTWORK")
    portrait:SetPoint("TOPLEFT", 2, -2)
    portrait:SetPoint("BOTTOMRIGHT", -2, 2)
    self.portrait = portrait

    local nameText = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    nameText:SetPoint("TOPLEFT", portraitBg, "TOPRIGHT", 10, -2)
    nameText:SetPoint("RIGHT", header, "RIGHT", -4, 0)
    nameText:SetJustifyH("LEFT")
    nameText:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
    self.nameText = nameText

    local levelText = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    levelText:SetPoint("TOPLEFT", nameText, "BOTTOMLEFT", 0, -2)
    levelText:SetJustifyH("LEFT")
    self.levelText = levelText

    local specText = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    specText:SetPoint("TOPLEFT", levelText, "BOTTOMLEFT", 0, -2)
    specText:SetJustifyH("LEFT")
    specText:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    self.specText = specText

    local divider = doll:CreateTexture(nil, "ARTWORK")
    divider:SetHeight(1)
    divider:SetPoint("TOPLEFT", 10, -68)
    divider:SetPoint("TOPRIGHT", -10, -68)
    divider:SetColorTexture(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.35)

    local model = CreateFrame("PlayerModel", nil, doll)
    model:SetPoint("TOPLEFT", doll, "TOPLEFT", 76, -76)
    model:SetPoint("BOTTOMRIGHT", doll, "BOTTOMRIGHT", -76, 86)
    model:EnableMouse(true)
    model.facing = 0
    model.isDragging = false
    model:SetScript("OnMouseDown", function(m, button)
        if button == "LeftButton" then
            m.isDragging = true
            m.dragStartX = GetCursorPosition()
        end
    end)
    model:SetScript("OnMouseUp", function(m, button)
        if button == "LeftButton" then
            m.isDragging = false
        end
    end)
    model:SetScript("OnUpdate", function(m)
        if m.isDragging then
            local x = GetCursorPosition()
            local delta = (x - (m.dragStartX or x)) * 0.015
            m.dragStartX = x
            m.facing = (m.facing or 0) + delta
            m:SetFacing(m.facing)
        end
    end)
    self.model = model

    self.slotButtons = {}
    local startY = -78
    local stepY = 44

    local function onSlotClick(slotID)
        GC:SelectSlot(slotID)
        if GearCompareUI.searchActive and (GC.submittedQuery or "") ~= "" then
            GearCompareUI:SubmitSearch()
            GearCompareUI:RefreshPaperDoll()
            GearCompareUI:RefreshStats()
        else
            self:Refresh()
        end
    end

    for i, slotDef in ipairs(ns.PAPERDOLL_LEFT) do
        local btn = CreateCompareSlotButton(doll, slotDef, onSlotClick)
        btn:SetPoint("TOPLEFT", doll, "TOPLEFT", 12, startY - (i - 1) * stepY)
        table.insert(self.slotButtons, btn)
    end
    for i, slotDef in ipairs(ns.PAPERDOLL_RIGHT) do
        local btn = CreateCompareSlotButton(doll, slotDef, onSlotClick)
        btn:SetPoint("TOPRIGHT", doll, "TOPRIGHT", -12, startY - (i - 1) * stepY)
        table.insert(self.slotButtons, btn)
    end
    local bottomTotalW = 3 * 38 + 2 * 10
    local bottomStartX = -bottomTotalW / 2 + 19
    for i, slotDef in ipairs(ns.PAPERDOLL_BOTTOM) do
        local btn = CreateCompareSlotButton(doll, slotDef, onSlotClick)
        btn:SetPoint("BOTTOM", doll, "BOTTOM", bottomStartX + (i - 1) * 48, 46)
        table.insert(self.slotButtons, btn)
    end

    local resetBtn = ns.Widgets.CreateButton(doll, 128, 22, "Reset to Equipped", function()
        GC:ResetToEquipped()
        self:Refresh()
    end)
    resetBtn:SetPoint("BOTTOMLEFT", doll, "BOTTOMLEFT", 12, 10)
    self.resetBtn = resetBtn

    local changedText = doll:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    changedText:SetPoint("BOTTOMRIGHT", doll, "BOTTOMRIGHT", -12, 15)
    changedText:SetJustifyH("RIGHT")
    changedText:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    self.changedText = changedText

    -- Right panel: search + picker + stats
    local right = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    right:SetPoint("TOPLEFT", doll, "TOPRIGHT", 8, 0)
    right:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
    ns.Widgets.ApplyBackdrop(right, T.bgPanel, T.borderGold, 1)
    self.right = right

    local slotTitle = right:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    slotTitle:SetPoint("TOPLEFT", 12, -10)
    slotTitle:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
    slotTitle:SetText("Select a slot")
    self.slotTitle = slotTitle

    local bisHint = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bisHint:SetPoint("TOPRIGHT", -12, -12)
    bisHint:SetJustifyH("RIGHT")
    bisHint:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    self.bisHint = bisHint

    local searchBtn = ns.Widgets.CreateButton(right, 72, 24, "Search", function()
        GearCompareUI:SubmitSearch()
    end)
    searchBtn:SetPoint("TOPRIGHT", -12, -32)
    self.searchBtn = searchBtn

    local searchBox = CreateFrame("EditBox", "SlotKingGearCompareSearch", right, "BackdropTemplate")
    searchBox:SetPoint("TOPLEFT", 12, -32)
    searchBox:SetPoint("RIGHT", searchBtn, "LEFT", -6, 0)
    searchBox:SetHeight(24)
    searchBox:SetAutoFocus(false)
    if searchBox.SetFontObject then
        searchBox:SetFontObject(GameFontHighlightSmall)
    end
    if searchBox.SetTextInsets then
        searchBox:SetTextInsets(8, 8, 0, 0)
    end
    if searchBox.SetMaxLetters then
        searchBox:SetMaxLetters(60)
    end
    ns.Widgets.ApplyBackdrop(searchBox, T.bgDark, T.borderGold, 1)
    searchBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    searchBox:SetScript("OnEnterPressed", function(self)
        GearCompareUI:SubmitSearch()
        self:ClearFocus()
    end)
    searchBox:SetScript("OnTextChanged", function(self)
        local text = (self.GetText and self:GetText()) or ""
        if GearCompareUI.searchHint then
            if text == "" then
                GearCompareUI.searchHint:Show()
            else
                GearCompareUI.searchHint:Hide()
            end
        end
        -- Typing never starts a search. Clearing the box restores the default list.
        if text == "" and (GC.submittedQuery or "") ~= "" then
            GearCompareUI:ClearSearch()
        end
    end)
    searchBox:SetScript("OnEditFocusGained", function(self)
        self:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
    end)
    searchBox:SetScript("OnEditFocusLost", function(self)
        self:SetBackdropBorderColor(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.9)
    end)
    self.searchBox = searchBox

    local searchHint = searchBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    searchHint:SetPoint("LEFT", 8, 0)
    searchHint:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 0.8)
    searchHint:SetText("Search AtlasLoot, BiS, bags, bank...")
    self.searchHint = searchHint
    self.visibleSearchCount = GC.SEARCH_PAGE_SIZE or 15

    local statusText = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("TOPLEFT", 12, -60)
    statusText:SetPoint("TOPRIGHT", -12, -60)
    statusText:SetJustifyH("LEFT")
    statusText:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    self.statusText = statusText

    local statsPanel = CreateFrame("Frame", nil, right, "BackdropTemplate")
    statsPanel:SetPoint("BOTTOMLEFT", 8, 8)
    statsPanel:SetPoint("BOTTOMRIGHT", -8, 8)
    statsPanel:SetHeight(196)
    ns.Widgets.ApplyBackdrop(statsPanel, T.bgCard, T.borderSubtle, 1)
    self.statsPanel = statsPanel

    local statsTitle = statsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    statsTitle:SetPoint("TOPLEFT", 10, -8)
    statsTitle:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
    statsTitle:SetText("Stats Comparison")
    self.statsTitle = statsTitle

    local statsHint = statsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statsHint:SetPoint("TOPRIGHT", -10, -8)
    statsHint:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    statsHint:SetText("vs equipped")
    self.statsHint = statsHint

    local bisToggle = CreateFrame("Button", nil, statsPanel)
    bisToggle:SetSize(132, 16)
    bisToggle:SetPoint("TOPLEFT", 10, -24)
    local bisCheck = bisToggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bisCheck:SetPoint("LEFT", 0, 0)
    bisCheck:SetJustifyH("LEFT")
    bisToggle.label = bisCheck
    bisToggle:SetScript("OnClick", function()
        local gc = ns.GearCompare
        gc.SetApplyBisEnchants(not gc.GetApplyBisEnchants())
        GearCompareUI:RefreshStats()
    end)
    bisToggle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Apply BiS Enchants", T.textGold[1], T.textGold[2], T.textGold[3])
        GameTooltip:AddLine("When enabled, candidate items with no enchant receive the slot's recommended BiS enchant stats during comparison. Items that already have an enchant are left unchanged.", 0.9, 0.92, 0.95, true)
        GameTooltip:Show()
    end)
    bisToggle:SetScript("OnLeave", function()
        ns.Tooltips.Hide()
    end)
    self.bisEnchantToggle = bisToggle

    local buffToggle = CreateFrame("Button", nil, statsPanel)
    buffToggle:SetSize(150, 16)
    buffToggle:SetPoint("LEFT", bisToggle, "RIGHT", 8, 0)
    local buffCheck = buffToggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    buffCheck:SetPoint("LEFT", 0, 0)
    buffCheck:SetJustifyH("LEFT")
    buffToggle.label = buffCheck
    buffToggle:SetScript("OnClick", function()
        local gc = ns.GearCompare
        gc.SetIncludeActiveBuffs(not gc.GetIncludeActiveBuffs())
        GearCompareUI:RefreshStats()
    end)
    buffToggle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Include Active Buffs", T.textGold[1], T.textGold[2], T.textGold[3])
        GameTooltip:AddLine("When enabled, Equipped stats match the live character sheet, including Kings, Zandalar, class buffs, flasks, and food. When disabled, those buff benefits are stripped and swap deltas use unbuffed talent/racial multipliers.", 0.9, 0.92, 0.95, true)
        GameTooltip:Show()
    end)
    buffToggle:SetScript("OnLeave", function()
        ns.Tooltips.Hide()
    end)
    self.activeBuffToggle = buffToggle

    local colEquipped = statsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    colEquipped:SetPoint("TOPRIGHT", statsPanel, "TOPRIGHT", -118, -26)
    colEquipped:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    colEquipped:SetText("Equipped")
    self.colEquipped = colEquipped

    local colCompare = statsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    colCompare:SetPoint("TOPRIGHT", statsPanel, "TOPRIGHT", -58, -26)
    colCompare:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    colCompare:SetText("Compare")
    self.colCompare = colCompare

    local statsScroll = CreateFrame("ScrollFrame", "SlotKingGearCompareStatsScroll", statsPanel, "UIPanelScrollFrameTemplate")
    statsScroll:SetPoint("TOPLEFT", 8, -42)
    statsScroll:SetPoint("BOTTOMRIGHT", -24, 8)
    self.statsScroll = statsScroll

    local statsChild = CreateFrame("Frame", nil, statsScroll)
    statsChild:SetSize(460, 140)
    statsScroll:SetScrollChild(statsChild)
    self.statsChild = statsChild
    self.statRows = {}

    local pickerScroll = CreateFrame("ScrollFrame", "SlotKingGearComparePickerScroll", right, "UIPanelScrollFrameTemplate")
    pickerScroll:SetPoint("TOPLEFT", 10, -78)
    pickerScroll:SetPoint("BOTTOMRIGHT", statsPanel, "TOPRIGHT", -22, 8)
    pickerScroll:SetScript("OnVerticalScroll", function()
        GearCompareUI:MaybePaginateSearch()
    end)
    pickerScroll:SetScript("OnMouseWheel", function()
        GearCompareUI:MaybePaginateSearch()
    end)
    pickerScroll:SetScript("OnUpdate", function()
        if GearCompareUI.searchActive then
            GearCompareUI:MaybePaginateSearch()
        end
    end)
    self.pickerScroll = pickerScroll

    local pickerChild = CreateFrame("Frame", nil, pickerScroll)
    pickerChild:SetSize(470, 100)
    pickerScroll:SetScrollChild(pickerChild)
    self.pickerChild = pickerChild
    self.pickerRows = {}
    self.pickerHeaders = {}

    self.onPickItem = function(itemID, itemLink, sourceTag)
        local slotID = GC.selectedSlotID
        GC:SetSlotItem(slotID, itemID, itemLink, sourceTag)
        GearCompareUI:Refresh()
    end

    GC.onItemLoaded = function()
        if GearCompareUI.panel and GearCompareUI.panel:IsShown() then
            GearCompareUI:Refresh()
        end
    end
    GC.onSearchUpdated = function()
        if GearCompareUI.panel and GearCompareUI.panel:IsShown() then
            GearCompareUI:RefreshPicker()
        end
    end

    return panel
end

function GearCompareUI:Show()
    if not self.panel then
        return
    end
    ns.GearCompare:EnsureLoadout()
    ns.GearCompare:ScanBags()
    if ns.GearCompare.atlasIndex == nil then
        ns.GearCompare:StartAtlasIndexBuild()
    end
    self.panel:Show()
    self:Refresh()
    self:RefreshModel()
end

function GearCompareUI:Hide()
    if self.panel then
        self.panel:Hide()
    end
end

function GearCompareUI:RefreshModel()
    if self.model and self.panel and self.panel:IsVisible() then
        self.model:SetUnit("player")
        self.model:SetFacing(self.model.facing or 0)
    end
end

local SOURCE_BADGE = {
    EQUIPPED = "|cFF3CD070Equipped|r",
    BIS = "|cFFFFD100BiS|r",
    BAGS = "|cFF5EC4FFBags|r",
    BANK = "|cFFC882FFBank|r",
    ATLASLOOT = "|cFF5BB4FFAtlasLoot|r",
}

function GearCompareUI:AcquireHeader(index)
    local hdr = self.pickerHeaders[index]
    if not hdr then
        hdr = self.pickerChild:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hdr:SetJustifyH("LEFT")
        hdr:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
        self.pickerHeaders[index] = hdr
    end
    hdr:Show()
    return hdr
end

function GearCompareUI:AcquireRow(index)
    local row = self.pickerRows[index]
    if not row then
        row = CreatePickerRow(self.pickerChild)
        self.pickerRows[index] = row
    end
    row:Show()
    return row
end

function GearCompareUI:GetSearchBoxText()
    if self.searchBox and self.searchBox.GetText then
        return self.searchBox:GetText() or ""
    end
    return ""
end

function GearCompareUI:SubmitSearch()
    local gc = ns.GearCompare
    local query = self:GetSearchBoxText()
    if strtrim then
        query = strtrim(query)
    else
        query = string.gsub(query, "^%s*(.-)%s*$", "%1")
    end
    if query == "" then
        self:ClearSearch()
        return
    end
    local state = ns.MainFrame and ns.MainFrame.state or {}
    local slotID = gc.selectedSlotID or 1
    local classFile = gc.GetActiveClassFile(state)
    self.visibleSearchCount = gc.SEARCH_PAGE_SIZE or 15
    self.searchActive = true
    gc:BeginGearSearch(query, slotID, classFile, state)
    self:RefreshPicker()
end

function GearCompareUI:ClearSearch()
    local gc = ns.GearCompare
    gc:ClearGearSearch()
    self.searchActive = false
    self.visibleSearchCount = gc.SEARCH_PAGE_SIZE or 15
    if self.searchBox and self.searchBox.GetText and (self.searchBox:GetText() or "") ~= "" then
        -- Keep the typed text only when the user is editing; empty box restores defaults.
    end
    self:RefreshPicker()
end

function GearCompareUI:MaybePaginateSearch()
    if not self.searchActive then
        return
    end
    local gc = ns.GearCompare
    local total = #(gc.searchResults or {})
    local page = gc.SEARCH_PAGE_SIZE or 15
    if (self.visibleSearchCount or page) >= total then
        return
    end
    local scroll = self.pickerScroll
    local cur = (scroll and scroll.GetVerticalScroll and scroll:GetVerticalScroll()) or 0
    local maxScroll = 0
    if scroll and scroll.GetVerticalScrollRange then
        maxScroll = scroll:GetVerticalScrollRange() or 0
    end
    local childH = (self.pickerChild and self.pickerChild.GetHeight and self.pickerChild:GetHeight()) or 0
    local viewH = (scroll and scroll.GetHeight and scroll:GetHeight()) or 0
    if maxScroll <= 0 and childH > viewH then
        maxScroll = childH - viewH
    end
    local nearBottom = maxScroll > 0 and cur >= (maxScroll - 48)
    local needsFill = maxScroll <= 0 and childH > 0 and viewH > 0 and childH <= viewH + 4
    if nearBottom or needsFill then
        self.visibleSearchCount = math.min(total, (self.visibleSearchCount or page) + page)
        self:RefreshPicker()
    end
end

function GearCompareUI:RefreshPicker()
    if not self.panel or not self.pickerChild then
        return
    end
    local gc = ns.GearCompare
    local typed = self:GetSearchBoxText()
    local query = gc.submittedQuery or ""
    if self.searchHint then
        if typed == "" then
            self.searchHint:Show()
        else
            self.searchHint:Hide()
        end
    end

    local state = ns.MainFrame and ns.MainFrame.state or {}
    local slotID = gc.selectedSlotID or 1
    local classFile = state.selectedClass
    self.slotTitle:SetText(gc.GetSlotLabel(slotID, classFile) .. "  ·  Choose an item")

    local srcObj = ns.Data and ns.Data.Sources and ns.Data.Sources[state.selectedSource]
    local specName = state.selectedSpec or ""
    local classInfo = classFile and ns.CLASSES[classFile]
    if classInfo then
        for _, sp in ipairs(classInfo.specs) do
            if sp.key == state.selectedSpec then
                specName = sp.name
                break
            end
        end
    end
    self.bisHint:SetText(string.format("%s %s · %s", specName, (classInfo and classInfo.name) or "", (srcObj and srcObj.name) or ""))

    local groups, meta = gc:GetPickerGroups(slotID, query, state)
    local statusParts = {}
    if meta.atlasStatus then
        statusParts[#statusParts + 1] = meta.atlasStatus
    end
    if meta.bankHint then
        statusParts[#statusParts + 1] = meta.bankHint
    end
    if self.searchActive then
        local total = meta.searchCount or #(gc.searchResults or {})
        local shown = math.min(self.visibleSearchCount or (gc.SEARCH_PAGE_SIZE or 15), total)
        if total > 0 then
            statusParts[#statusParts + 1] = string.format("Showing %d of %d", shown, total)
        end
        if query ~= "" and #query < (gc.SEARCH_MIN_CHARS or 2) then
            statusParts[#statusParts + 1] = "Type at least 2 characters to search AtlasLoot"
        end
    elseif typed ~= "" then
        statusParts[#statusParts + 1] = "Press Search or Enter"
    end
    self.statusText:SetText(table.concat(statusParts, "   ·   "))

    local y = -2
    local headerIndex = 0
    local rowIndex = 0
    local width = (self.pickerChild.GetWidth and self.pickerChild:GetWidth()) or 470

    for _, group in ipairs(groups) do
        headerIndex = headerIndex + 1
        local hdr = self:AcquireHeader(headerIndex)
        hdr:ClearAllPoints()
        hdr:SetPoint("TOPLEFT", self.pickerChild, "TOPLEFT", 4, y)
        hdr:SetPoint("RIGHT", self.pickerChild, "RIGHT", -4, 0)
        local label = group.label or group.key
        if group.hint and (not group.items or #group.items == 0) then
            hdr:SetText(label .. "  |cFF98A2B7" .. group.hint .. "|r")
        else
            hdr:SetText(label)
        end
        y = y - 18

        local items = group.items or {}
        local limit = #items
        if self.searchActive and group.key == "SEARCH" then
            limit = math.min(#items, self.visibleSearchCount or (gc.SEARCH_PAGE_SIZE or 15))
        end
        for i = 1, limit do
            local item = items[i]
            rowIndex = rowIndex + 1
            local row = self:AcquireRow(rowIndex)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", self.pickerChild, "TOPLEFT", 0, y)
            row:SetPoint("RIGHT", self.pickerChild, "RIGHT", 0, 0)
            row:SetHeight(36)
            row.itemID = item.id
            row.itemLink = item.link
            row.sourceTag = item.source
            row.rankLabel = item.rank
            row.sourceText = group.label
            row.ownership = (item.source == "EQUIPPED" and "EQUIPPED") or (item.source == "BAGS" and "BAGS") or nil

            local quality = gc.GetItemQuality(item.id)
            local qr, qg, qb = ns.GetQualityColorRGB(quality)
            row.icon:SetTexture(gc.GetItemIcon(item.id))
            row.iconBox:SetBackdropBorderColor(qr, qg, qb, 0.95)
            row.nameText:SetText(gc.GetItemName(item.id))
            row.nameText:SetTextColor(qr, qg, qb, 1)
            local sub = item.rank and ("|cFFFFD100" .. item.rank .. "|r") or (group.label or "")
            row.subText:SetText("|cFF98A2B7" .. sub .. "|r")
            row.badge:SetText(SOURCE_BADGE[item.source] or "")
            y = y - 40

            local cachedName = gc.GetItemInfo(item.id)
            if not cachedName then
                gc:RequestItemLoad(item.id)
            end
        end
    end

    for i = headerIndex + 1, #self.pickerHeaders do
        self.pickerHeaders[i]:Hide()
    end
    for i = rowIndex + 1, #self.pickerRows do
        self.pickerRows[i]:Hide()
    end

    self.pickerChild:SetHeight(math.max(40, math.abs(y) + 8))
    self.pickerChild:SetWidth(width)
end

function GearCompareUI:AcquireStatRow(index)
    local row = self.statRows[index]
    if not row then
        row = CreateFrame("Frame", nil, self.statsChild)
        row:SetHeight(16)
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", 4, 0)
        row.label:SetJustifyH("LEFT")
        row.equipped = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.equipped:SetPoint("RIGHT", row, "RIGHT", -118, 0)
        row.equipped:SetJustifyH("RIGHT")
        row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.value:SetPoint("RIGHT", row, "RIGHT", -58, 0)
        row.value:SetJustifyH("RIGHT")
        row.delta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.delta:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        row.delta:SetJustifyH("RIGHT")
        self.statRows[index] = row
    end
    row:Show()
    return row
end

function GearCompareUI:RefreshStats()
    if not self.statsChild then
        return
    end
    local gc = ns.GearCompare
    local comparison = gc:GetStatComparison()
    if self.bisEnchantToggle and self.bisEnchantToggle.label then
        local on = gc.GetApplyBisEnchants()
        self.bisEnchantToggle.label:SetText((on and "|cFFD4AF37[x]|r " or "|cFF98A2B7[ ]|r ") .. "Apply BiS Enchants")
        self.bisEnchantToggle.label:SetTextColor(T.textLight[1], T.textLight[2], T.textLight[3], 1)
    end
    if self.activeBuffToggle and self.activeBuffToggle.label then
        local on = gc.GetIncludeActiveBuffs()
        self.activeBuffToggle.label:SetText((on and "|cFFD4AF37[x]|r " or "|cFF98A2B7[ ]|r ") .. "Include Active Buffs")
        self.activeBuffToggle.label:SetTextColor(T.textLight[1], T.textLight[2], T.textLight[3], 1)
    end
    if comparison.pending then
        self.statsHint:SetText("Loading item data...")
    elseif comparison.mode == "live" and comparison.includeActiveBuffs == false then
        self.statsHint:SetText("unbuffed")
    elseif comparison.mode == "live" then
        self.statsHint:SetText("live baseline")
    else
        self.statsHint:SetText("vs equipped")
    end

    local y = 0
    for i, line in ipairs(comparison.lines) do
        local row = self:AcquireStatRow(i)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.statsChild, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", self.statsChild, "RIGHT", 0, 0)
        row.label:SetText(line.label)
        row.label:SetTextColor(T.textLight[1], T.textLight[2], T.textLight[3], 1)
        if row.equipped then
            row.equipped:SetText(gc.FormatStatValue(line, "equipped"))
            row.equipped:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
        end
        row.value:SetText(gc.FormatStatValue(line, "value"))
        row.value:SetTextColor(T.textLight[1], T.textLight[2], T.textLight[3], 1)
        local deltaText = gc.FormatStatDelta(line)
        row.delta:SetText(deltaText)
        if (line.delta or 0) > 0 then
            row.delta:SetTextColor(T.textGreen[1], T.textGreen[2], T.textGreen[3], 1)
        elseif (line.delta or 0) < 0 then
            row.delta:SetTextColor(1.0, 0.42, 0.42, 1)
        else
            row.delta:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
        end
        y = y + 16
    end
    if #comparison.lines == 0 then
        local row = self:AcquireStatRow(1)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.statsChild, "TOPLEFT", 0, 0)
        row:SetPoint("RIGHT", self.statsChild, "RIGHT", 0, 0)
        row.label:SetText("No gear stats to compare yet.")
        row.label:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
        if row.equipped then row.equipped:SetText("") end
        row.value:SetText("")
        row.delta:SetText("")
        y = 16
        for i = 2, #self.statRows do
            self.statRows[i]:Hide()
        end
    else
        for i = #comparison.lines + 1, #self.statRows do
            self.statRows[i]:Hide()
        end
    end
    self.statsChild:SetHeight(math.max(40, y + 4))
end

function GearCompareUI:RefreshPaperDoll()
    if not self.doll then
        return
    end
    local gc = ns.GearCompare
    gc:EnsureLoadout()

    if SetPortraitTexture and self.portrait then
        SetPortraitTexture(self.portrait, "player")
    end
    local playerName = UnitName("player") or "Character"
    local playerLevel = UnitLevel("player") or 60
    local className, classFile = ns.PlayerState:GetPlayerClass()
    local cr, cg, cb = ns.GetClassColorRGB(classFile)
    self.nameText:SetText(playerName)
    self.levelText:SetText(string.format("Level %d |cFF%02x%02x%02x%s|r", playerLevel, cr * 255, cg * 255, cb * 255, className))
    self.specText:SetText("Gear Compare")

    local changed = 0
    for _, btn in ipairs(self.slotButtons) do
        local def = btn.slotDef
        local entry = (not def.dimmed) and gc:GetSlotItem(def.slotID) or nil
        local tex, quality
        if def.dimmed then
            tex = GetInventoryItemTexture and GetInventoryItemTexture("player", def.slotID)
            quality = GetInventoryItemQuality and GetInventoryItemQuality("player", def.slotID)
        elseif entry and entry.itemID then
            tex = gc.GetItemIcon(entry.itemID)
            quality = gc.GetItemQuality(entry.itemID)
        end

        if tex then
            btn.icon:SetTexture(tex)
            btn.icon:SetDesaturated(def.dimmed and true or false)
            btn.icon:SetAlpha(def.dimmed and 0.65 or 1.0)
        else
            btn.icon:SetTexture(def.placeholder)
            btn.icon:SetDesaturated(true)
            btn.icon:SetAlpha(0.35)
        end

        local function applyBorder()
            if tex and quality and quality >= 2 and not def.dimmed then
                local r, g, b = ns.GetQualityColorRGB(quality)
                btn:SetBackdropBorderColor(r, g, b, 0.95)
            else
                btn:SetBackdropBorderColor(T.borderSubtle[1], T.borderSubtle[2], T.borderSubtle[3], 0.85)
            end
        end
        btn.refreshBorder = applyBorder
        applyBorder()

        local isSelected = (not def.dimmed) and def.slotID == gc.selectedSlotID
        btn.selBorder:SetShown(isSelected)

        local slotChanged = (not def.dimmed) and gc:IsSlotChanged(def.slotID)
        if slotChanged then
            changed = changed + 1
            btn.changedMark:Show()
        else
            btn.changedMark:Hide()
        end
    end

    if changed == 0 then
        self.changedText:SetText("|cFF98A2B7Matches equipped|r")
    else
        self.changedText:SetText(string.format("|cFFD4AF37%d slot%s changed|r", changed, changed == 1 and "" or "s"))
    end
end

function GearCompareUI:Refresh()
    if not self.panel then
        return
    end
    self:RefreshPaperDoll()
    self:RefreshPicker()
    self:RefreshStats()
end
