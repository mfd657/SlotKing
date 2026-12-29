-- Saved Loadouts tab: PaperDoll picker, per-slot enchants, and save/load controls.
local _, ns = ...

local SavedLoadoutsUI = {}
ns.SavedLoadoutsUI = SavedLoadoutsUI

local T = ns.THEME
local SL = nil
local GC = nil

local function CreateLoadoutSlotButton(parent, slotDef, onSlotClick)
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

    btn.slotDef = slotDef
    if slotDef.dimmed then
        btn:SetAlpha(0.40)
    end

    btn:SetScript("OnEnter", function(self)
        if not slotDef.dimmed then
            self:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
        end
        local entry = SL and SL:GetEditorSlot(slotDef.slotID)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if entry and entry.itemID then
            local link = entry.itemLink
            if link and GameTooltip.SetHyperlink then
                GameTooltip:SetHyperlink(link)
            elseif GameTooltip.SetItemByID then
                GameTooltip:SetItemByID(entry.itemID)
            else
                GameTooltip:AddLine(GC.GetItemName(entry.itemID), 1, 1, 1)
            end
            if entry.enchantID then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("|cFFD4AF37Enchant:|r " .. tostring(SL.GetEnchantName(entry.enchantID) or entry.enchantID), 1, 1, 1, true)
            end
        else
            GameTooltip:AddLine(slotDef.label or "Slot", T.textGold[1], T.textGold[2], T.textGold[3])
            GameTooltip:AddLine("Empty Slot", T.textMuted[1], T.textMuted[2], T.textMuted[3])
        end
        if not slotDef.dimmed then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("|cFFD4AF37Click to choose a loadout item|r")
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
        if self.itemID and SavedLoadoutsUI.onPickItem then
            SavedLoadoutsUI.onPickItem(self.itemID, self.itemLink, self.sourceTag)
        end
    end)
    row:Hide()
    return row
end

local SOURCE_BADGE = {
    EQUIPPED = "|cFF3CD070Equipped|r",
    BIS = "|cFFFFD100BiS|r",
    BAGS = "|cFF5EC4FFBags|r",
    BANK = "|cFFC882FFBank|r",
    ATLASLOOT = "|cFF5BB4FFAtlasLoot|r",
}

function SavedLoadoutsUI:Create(parent)
    if self.panel then
        return self.panel
    end
    SL = ns.SavedLoadouts
    GC = ns.GearCompare

    local panel = CreateFrame("Frame", nil, parent)
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -34)
    panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -10, 10)
    panel:Hide()
    self.panel = panel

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
        SL:SelectSlot(slotID)
        if SavedLoadoutsUI.searchActive and (GC.submittedQuery or "") ~= "" then
            SavedLoadoutsUI:SubmitSearch()
            SavedLoadoutsUI:RefreshPaperDoll()
            SavedLoadoutsUI:RefreshEnchants()
        else
            SavedLoadoutsUI:Refresh()
        end
    end

    for i, slotDef in ipairs(ns.PAPERDOLL_LEFT) do
        local btn = CreateLoadoutSlotButton(doll, slotDef, onSlotClick)
        btn:SetPoint("TOPLEFT", doll, "TOPLEFT", 12, startY - (i - 1) * stepY)
        table.insert(self.slotButtons, btn)
    end
    for i, slotDef in ipairs(ns.PAPERDOLL_RIGHT) do
        local btn = CreateLoadoutSlotButton(doll, slotDef, onSlotClick)
        btn:SetPoint("TOPRIGHT", doll, "TOPRIGHT", -12, startY - (i - 1) * stepY)
        table.insert(self.slotButtons, btn)
    end
    local bottomTotalW = 3 * 38 + 2 * 10
    local bottomStartX = -bottomTotalW / 2 + 19
    for i, slotDef in ipairs(ns.PAPERDOLL_BOTTOM) do
        local btn = CreateLoadoutSlotButton(doll, slotDef, onSlotClick)
        btn:SetPoint("BOTTOM", doll, "BOTTOM", bottomStartX + (i - 1) * 48, 46)
        table.insert(self.slotButtons, btn)
    end

    local filledText = doll:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    filledText:SetPoint("BOTTOM", doll, "BOTTOM", 0, 15)
    filledText:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    self.filledText = filledText

    local right = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    right:SetPoint("TOPLEFT", doll, "TOPRIGHT", 8, 0)
    right:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
    ns.Widgets.ApplyBackdrop(right, T.bgPanel, T.borderGold, 1)
    self.right = right

    local function FitButton(btn, minWidth)
        local width = minWidth or 54
        if btn.label and btn.label.GetStringWidth then
            local textW = btn.label:GetStringWidth() or 0
            if textW > 0 then
                width = math.max(width, math.ceil(textW) + 16)
            end
        end
        btn:SetWidth(width)
        return width
    end

    self.loadoutButtons = {}
    for i = 1, 3 do
        local idx = i
        local btn = ns.Widgets.CreateButton(right, 84, 22, "Loadout " .. i, function()
            SavedLoadoutsUI:SelectLoadout(idx)
        end)
        FitButton(btn, 78)
        if i == 1 then
            btn:SetPoint("TOPLEFT", 12, -10)
        else
            btn:SetPoint("LEFT", self.loadoutButtons[i - 1], "RIGHT", 6, 0)
        end
        self.loadoutButtons[i] = btn
    end

    local renameBtn = ns.Widgets.CreateButton(right, 64, 22, "Rename", function()
        SavedLoadoutsUI:ToggleRename()
    end)
    FitButton(renameBtn, 62)
    renameBtn:SetPoint("TOPLEFT", 12, -38)
    self.renameBtn = renameBtn

    local nameBox = CreateFrame("EditBox", "SlotKingSavedLoadoutsRename", right, "BackdropTemplate")
    nameBox:SetPoint("LEFT", renameBtn, "RIGHT", 6, 0)
    nameBox:SetSize(132, 22)
    nameBox:SetAutoFocus(false)
    if nameBox.SetFontObject then
        nameBox:SetFontObject(GameFontHighlightSmall)
    end
    if nameBox.SetTextInsets then
        nameBox:SetTextInsets(6, 6, 0, 0)
    end
    if nameBox.SetMaxLetters then
        nameBox:SetMaxLetters(32)
    end
    ns.Widgets.ApplyBackdrop(nameBox, T.bgDark, T.borderGold, 1)
    nameBox:SetScript("OnEnterPressed", function(self)
        SL:Rename(SL.activeIndex, self:GetText())
        self:ClearFocus()
        SavedLoadoutsUI:Refresh()
    end)
    nameBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        SavedLoadoutsUI:Refresh()
    end)
    self.nameBox = nameBox

    local saveBtn = ns.Widgets.CreateButton(right, 58, 22, "Save", function()
        SL:Save(SL.activeIndex)
        SavedLoadoutsUI:Refresh()
    end)
    FitButton(saveBtn, 52)
    saveBtn:SetPoint("LEFT", nameBox, "RIGHT", 6, 0)
    self.saveBtn = saveBtn

    local loadBtn = ns.Widgets.CreateButton(right, 118, 22, "Load into Compare", function()
        SL:LoadIntoGearCompare(SL.activeIndex)
        if ns.MainFrame then
            ns.MainFrame:SetTab("COMPARE")
        end
    end)
    FitButton(loadBtn, 118)
    loadBtn:SetPoint("LEFT", saveBtn, "RIGHT", 6, 0)
    self.loadBtn = loadBtn

    local clearBtn = ns.Widgets.CreateButton(right, 54, 22, "Clear", function()
        SL:Clear(SL.activeIndex)
        SavedLoadoutsUI:Refresh()
    end)
    FitButton(clearBtn, 52)
    clearBtn:SetPoint("LEFT", loadBtn, "RIGHT", 6, 0)
    self.clearBtn = clearBtn

    local alertToggle = CreateFrame("Button", nil, right)
    alertToggle:SetSize(118, 18)
    alertToggle:SetPoint("TOPLEFT", 12, -64)
    local alertLabel = alertToggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    alertLabel:SetPoint("LEFT", 0, 0)
    alertToggle.label = alertLabel
    alertToggle:SetScript("OnClick", function()
        SL.SetAlertEnabled(not SL.GetAlertEnabled())
        SavedLoadoutsUI:RefreshToggles()
    end)
    self.alertToggle = alertToggle

    local soundToggle = CreateFrame("Button", nil, right)
    soundToggle:SetSize(90, 18)
    soundToggle:SetPoint("LEFT", alertToggle, "RIGHT", 8, 0)
    local soundLabel = soundToggle:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    soundLabel:SetPoint("LEFT", 0, 0)
    soundToggle.label = soundLabel
    soundToggle:SetScript("OnClick", function()
        SL.SetAlertSoundEnabled(not SL.GetAlertSoundEnabled())
        SavedLoadoutsUI:RefreshToggles()
    end)
    self.soundToggle = soundToggle

    local slotTitle = right:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    slotTitle:SetPoint("TOPLEFT", 12, -86)
    slotTitle:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
    slotTitle:SetText("Select a slot")
    self.slotTitle = slotTitle

    local searchBtn = ns.Widgets.CreateButton(right, 72, 24, "Search", function()
        SavedLoadoutsUI:SubmitSearch()
    end)
    searchBtn:SetPoint("TOPRIGHT", -12, -106)
    self.searchBtn = searchBtn

    local searchBox = CreateFrame("EditBox", "SlotKingSavedLoadoutsSearch", right, "BackdropTemplate")
    searchBox:SetPoint("TOPLEFT", 12, -106)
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
        SavedLoadoutsUI:SubmitSearch()
        self:ClearFocus()
    end)
    searchBox:SetScript("OnTextChanged", function(self)
        local text = (self.GetText and self:GetText()) or ""
        if SavedLoadoutsUI.searchHint then
            if text == "" then
                SavedLoadoutsUI.searchHint:Show()
            else
                SavedLoadoutsUI.searchHint:Hide()
            end
        end
        if text == "" and (GC.submittedQuery or "") ~= "" then
            SavedLoadoutsUI:ClearSearch()
        end
    end)
    self.searchBox = searchBox

    local searchHint = searchBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    searchHint:SetPoint("LEFT", 8, 0)
    searchHint:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 0.8)
    searchHint:SetText("Search AtlasLoot, BiS, bags, bank...")
    self.searchHint = searchHint
    self.visibleSearchCount = GC.SEARCH_PAGE_SIZE or 15

    local statusText = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("TOPLEFT", 12, -134)
    statusText:SetPoint("TOPRIGHT", -12, -134)
    statusText:SetJustifyH("LEFT")
    statusText:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    self.statusText = statusText

    local enchantPanel = CreateFrame("Frame", nil, right, "BackdropTemplate")
    enchantPanel:SetPoint("BOTTOMLEFT", 8, 8)
    enchantPanel:SetPoint("BOTTOMRIGHT", -8, 8)
    enchantPanel:SetHeight(118)
    ns.Widgets.ApplyBackdrop(enchantPanel, T.bgCard, T.borderSubtle, 1)
    self.enchantPanel = enchantPanel

    local enchantTitle = enchantPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    enchantTitle:SetPoint("TOPLEFT", 10, -8)
    enchantTitle:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
    enchantTitle:SetText("Slot Enchant")
    self.enchantTitle = enchantTitle

    local enchantHint = enchantPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    enchantHint:SetPoint("TOPRIGHT", -10, -8)
    enchantHint:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    self.enchantHint = enchantHint

    local noneBtn = ns.Widgets.CreateButton(enchantPanel, 70, 18, "No Enchant", function()
        local slotID = SL.selectedSlotID
        if SL:GetEditorSlot(slotID) then
            SL:SetEditorEnchant(slotID, nil)
            SavedLoadoutsUI:Refresh()
        end
    end)
    noneBtn:SetPoint("TOPLEFT", 10, -26)
    self.noneEnchantBtn = noneBtn

    local enchantScroll = CreateFrame("ScrollFrame", "SlotKingSavedLoadoutsEnchantScroll", enchantPanel, "UIPanelScrollFrameTemplate")
    enchantScroll:SetPoint("TOPLEFT", 8, -48)
    enchantScroll:SetPoint("BOTTOMRIGHT", -24, 6)
    self.enchantScroll = enchantScroll

    local enchantChild = CreateFrame("Frame", nil, enchantScroll)
    enchantChild:SetSize(460, 60)
    enchantScroll:SetScrollChild(enchantChild)
    self.enchantChild = enchantChild
    self.enchantRows = {}

    local pickerScroll = CreateFrame("ScrollFrame", "SlotKingSavedLoadoutsPickerScroll", right, "UIPanelScrollFrameTemplate")
    pickerScroll:SetPoint("TOPLEFT", 10, -152)
    pickerScroll:SetPoint("BOTTOMRIGHT", enchantPanel, "TOPRIGHT", -22, 8)
    pickerScroll:SetScript("OnVerticalScroll", function()
        SavedLoadoutsUI:MaybePaginateSearch()
    end)
    pickerScroll:SetScript("OnMouseWheel", function()
        SavedLoadoutsUI:MaybePaginateSearch()
    end)
    pickerScroll:SetScript("OnUpdate", function()
        if SavedLoadoutsUI.searchActive then
            SavedLoadoutsUI:MaybePaginateSearch()
        end
    end)
    self.pickerScroll = pickerScroll

    local pickerChild = CreateFrame("Frame", nil, pickerScroll)
    pickerChild:SetSize(470, 100)
    pickerScroll:SetScrollChild(pickerChild)
    self.pickerChild = pickerChild
    self.pickerRows = {}
    self.pickerHeaders = {}

    self.onPickItem = function(itemID, itemLink)
        local slotID = SL.selectedSlotID
        local state = ns.MainFrame and ns.MainFrame.state or {}
        SL:SetEditorSlot(slotID, itemID, itemLink, nil, state)
        SavedLoadoutsUI:Refresh()
    end

    local prevLoaded = GC.onItemLoaded
    GC.onItemLoaded = function(itemID)
        if prevLoaded then
            prevLoaded(itemID)
        end
        if SavedLoadoutsUI.panel and SavedLoadoutsUI.panel:IsShown() then
            SavedLoadoutsUI:Refresh()
        end
    end
    local prevSearch = GC.onSearchUpdated
    GC.onSearchUpdated = function()
        if prevSearch then
            prevSearch()
        end
        if SavedLoadoutsUI.panel and SavedLoadoutsUI.panel:IsShown() then
            SavedLoadoutsUI:RefreshPicker()
        end
    end

    return panel
end

function SavedLoadoutsUI:Show()
    if not self.panel then
        return
    end
    SL:EnsureEditor()
    GC:ScanBags()
    if GC.atlasIndex == nil then
        GC:StartAtlasIndexBuild()
    end
    self.panel:Show()
    self:Refresh()
    self:RefreshModel()
end

function SavedLoadoutsUI:Hide()
    if self.panel then
        self.panel:Hide()
    end
end

function SavedLoadoutsUI:RefreshModel()
    if self.model and self.panel and self.panel:IsVisible() then
        self.model:SetUnit("player")
        self.model:SetFacing(self.model.facing or 0)
    end
end

function SavedLoadoutsUI:SelectLoadout(index)
    SL:LoadEditor(index)
    if GC.ClearGearSearch then
        GC:ClearGearSearch()
    end
    self.searchActive = false
    self:Refresh()
end

function SavedLoadoutsUI:ToggleRename()
    if not self.nameBox then
        return
    end
    self.nameBox:SetText(SL.editorName or "")
    if self.nameBox.SetFocus then
        self.nameBox:SetFocus()
    end
    if self.nameBox.HighlightText then
        self.nameBox:HighlightText()
    end
end

function SavedLoadoutsUI:RefreshToggles()
    if self.alertToggle and self.alertToggle.label then
        local on = SL.GetAlertEnabled()
        self.alertToggle.label:SetText((on and "|cFFD4AF37[x]|r " or "|cFF98A2B7[ ]|r ") .. "Loot Alert")
        self.alertToggle.label:SetTextColor(T.textLight[1], T.textLight[2], T.textLight[3], 1)
    end
    if self.soundToggle and self.soundToggle.label then
        local on = SL.GetAlertSoundEnabled()
        self.soundToggle.label:SetText((on and "|cFFD4AF37[x]|r " or "|cFF98A2B7[ ]|r ") .. "Sound")
        self.soundToggle.label:SetTextColor(T.textLight[1], T.textLight[2], T.textLight[3], 1)
    end
end

function SavedLoadoutsUI:GetSearchBoxText()
    if self.searchBox and self.searchBox.GetText then
        return self.searchBox:GetText() or ""
    end
    return ""
end

function SavedLoadoutsUI:SubmitSearch()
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
    local slotID = SL.selectedSlotID or 1
    local classFile = GC.GetActiveClassFile(state)
    self.visibleSearchCount = GC.SEARCH_PAGE_SIZE or 15
    self.searchActive = true
    GC:BeginGearSearch(query, slotID, classFile, state)
    self:RefreshPicker()
end

function SavedLoadoutsUI:ClearSearch()
    GC:ClearGearSearch()
    self.searchActive = false
    self.visibleSearchCount = GC.SEARCH_PAGE_SIZE or 15
    self:RefreshPicker()
end

function SavedLoadoutsUI:MaybePaginateSearch()
    if not self.searchActive then
        return
    end
    local total = #(GC.searchResults or {})
    local page = GC.SEARCH_PAGE_SIZE or 15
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

function SavedLoadoutsUI:AcquireHeader(index)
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

function SavedLoadoutsUI:AcquireRow(index)
    local row = self.pickerRows[index]
    if not row then
        row = CreatePickerRow(self.pickerChild)
        self.pickerRows[index] = row
    end
    row:Show()
    return row
end

function SavedLoadoutsUI:RefreshPicker()
    if not self.panel or not self.pickerChild then
        return
    end
    local typed = self:GetSearchBoxText()
    local query = GC.submittedQuery or ""
    if self.searchHint then
        if typed == "" then
            self.searchHint:Show()
        else
            self.searchHint:Hide()
        end
    end

    local state = ns.MainFrame and ns.MainFrame.state or {}
    local slotID = SL.selectedSlotID or 1
    local classFile = state.selectedClass
    self.slotTitle:SetText(GC.GetSlotLabel(slotID, classFile) .. "  ·  Choose an item")

    local groups, meta = GC:GetPickerGroups(slotID, query, state)
    local statusParts = {}
    if meta.atlasStatus then
        statusParts[#statusParts + 1] = meta.atlasStatus
    end
    if meta.bankHint then
        statusParts[#statusParts + 1] = meta.bankHint
    end
    if self.searchActive then
        local total = meta.searchCount or #(GC.searchResults or {})
        local shown = math.min(self.visibleSearchCount or (GC.SEARCH_PAGE_SIZE or 15), total)
        if total > 0 then
            statusParts[#statusParts + 1] = string.format("Showing %d of %d", shown, total)
        end
        if query ~= "" and #query < (GC.SEARCH_MIN_CHARS or 2) then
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
            limit = math.min(#items, self.visibleSearchCount or (GC.SEARCH_PAGE_SIZE or 15))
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

            local quality = GC.GetItemQuality(item.id)
            local qr, qg, qb = ns.GetQualityColorRGB(quality)
            row.icon:SetTexture(GC.GetItemIcon(item.id))
            row.iconBox:SetBackdropBorderColor(qr, qg, qb, 0.95)
            row.nameText:SetText(GC.GetItemName(item.id))
            row.nameText:SetTextColor(qr, qg, qb, 1)
            local sub = item.rank and ("|cFFFFD100" .. item.rank .. "|r") or (group.label or "")
            row.subText:SetText("|cFF98A2B7" .. sub .. "|r")
            row.badge:SetText(SOURCE_BADGE[item.source] or "")
            y = y - 40

            local cachedName = GC.GetItemInfo(item.id)
            if not cachedName then
                GC:RequestItemLoad(item.id)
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

function SavedLoadoutsUI:AcquireEnchantRow(index)
    local row = self.enchantRows[index]
    if not row then
        row = CreateFrame("Button", nil, self.enchantChild, "BackdropTemplate")
        row:SetHeight(18)
        ns.Widgets.ApplyBackdrop(row, T.bgButton, T.borderSubtle, 1)
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", 6, 0)
        row.label:SetPoint("RIGHT", -6, 0)
        row.label:SetJustifyH("LEFT")
        row:SetScript("OnClick", function(self)
            if self.enchantId then
                SL:SetEditorEnchant(SL.selectedSlotID, self.enchantId)
                SavedLoadoutsUI:Refresh()
            end
        end)
        self.enchantRows[index] = row
    end
    row:Show()
    return row
end

function SavedLoadoutsUI:RefreshEnchants()
    if not self.enchantChild then
        return
    end
    local slotID = SL.selectedSlotID or 1
    local entry = SL:GetEditorSlot(slotID)
    local state = ns.MainFrame and ns.MainFrame.state or {}
    local options = SL.GetEnchantsForSlot(slotID, state)
    if not entry then
        self.enchantHint:SetText("Pick an item first")
    elseif #options == 0 then
        self.enchantHint:SetText("No enchants for this slot")
    else
        local current = entry.enchantID and SL.GetEnchantName(entry.enchantID) or "None"
        self.enchantHint:SetText(current)
    end

    local y = 0
    for i, opt in ipairs(options) do
        local row = self:AcquireEnchantRow(i)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.enchantChild, "TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", self.enchantChild, "RIGHT", 0, 0)
        row.enchantId = opt.enchantId
        local label = opt.name or ("Enchant " .. tostring(opt.enchantId))
        if opt.isBis then
            label = "|cFFFFD100BiS|r  " .. label
        end
        if entry and entry.enchantID and ns.EnchantLogic and ns.EnchantLogic.GetCatalogEntryByEnchantId then
            local current = ns.EnchantLogic.GetCatalogEntryByEnchantId(entry.enchantID)
            if current and ns.EnchantLogic.EnchantIdMatches(current, opt.enchantId) then
                label = "|cFF3CD070> |r" .. label
            elseif entry.enchantID == opt.enchantId then
                label = "|cFF3CD070> |r" .. label
            end
        elseif entry and entry.enchantID == opt.enchantId then
            label = "|cFF3CD070> |r" .. label
        end
        row.label:SetText(label)
        row.label:SetTextColor(T.textLight[1], T.textLight[2], T.textLight[3], 1)
        y = y + 20
    end
    for i = #options + 1, #self.enchantRows do
        self.enchantRows[i]:Hide()
    end
    self.enchantChild:SetHeight(math.max(40, y + 4))
end

function SavedLoadoutsUI:RefreshPaperDoll()
    if not self.doll then
        return
    end
    SL:EnsureEditor()

    if SetPortraitTexture and self.portrait then
        SetPortraitTexture(self.portrait, "player")
    end
    local playerName = UnitName("player") or "Character"
    local playerLevel = UnitLevel("player") or 60
    local className, classFile = ns.PlayerState:GetPlayerClass()
    local cr, cg, cb = ns.GetClassColorRGB(classFile)
    self.nameText:SetText(playerName)
    self.levelText:SetText(string.format("Level %d |cFF%02x%02x%02x%s|r", playerLevel, cr * 255, cg * 255, cb * 255, className))
    self.specText:SetText(SL.editorName or ("Loadout " .. tostring(SL.activeIndex or 1)))

    local filled = 0
    for _, btn in ipairs(self.slotButtons) do
        local def = btn.slotDef
        local entry = (not def.dimmed) and SL:GetEditorSlot(def.slotID) or nil
        local tex, quality
        if def.dimmed then
            tex = GetInventoryItemTexture and GetInventoryItemTexture("player", def.slotID)
            quality = GetInventoryItemQuality and GetInventoryItemQuality("player", def.slotID)
        elseif entry and entry.itemID then
            tex = GC.GetItemIcon(entry.itemID)
            quality = GC.GetItemQuality(entry.itemID)
            filled = filled + 1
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

        local isSelected = (not def.dimmed) and def.slotID == SL.selectedSlotID
        btn.selBorder:SetShown(isSelected)
    end

    self.filledText:SetText(string.format("|cFFD4AF37%d slot%s filled|r", filled, filled == 1 and "" or "s"))
end

function SavedLoadoutsUI:RefreshLoadoutButtons()
    for i, btn in ipairs(self.loadoutButtons or {}) do
        local saved = SL.GetSaved(i)
        local label = (saved and saved.name) or ("Loadout " .. i)
        if btn.label then
            btn.label:SetText(label)
        end
        if i == SL.activeIndex then
            btn:SetBackdropColor(T.bgButtonHov[1], T.bgButtonHov[2], T.bgButtonHov[3], 1)
            btn:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
        else
            btn:SetBackdropColor(T.bgButton[1], T.bgButton[2], T.bgButton[3], 1)
            btn:SetBackdropBorderColor(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.9)
        end
    end
    if self.nameBox and (not self.nameBox.HasFocus or not self.nameBox:HasFocus()) then
        self.nameBox:SetText(SL.editorName or "")
    end
end

function SavedLoadoutsUI:Refresh()
    if not self.panel then
        return
    end
    SL:EnsureEditor()
    self:RefreshLoadoutButtons()
    self:RefreshToggles()
    self:RefreshPaperDoll()
    self:RefreshPicker()
    self:RefreshEnchants()
end
