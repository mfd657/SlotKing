local _, ns = ...

local Browser = {}
ns.Browser = Browser

local T = ns.THEME

local function CreateIconToggleButton(parent, size, onClick)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(size, size)
    ns.Widgets.ApplyBackdrop(btn, T.bgDark, T.borderSubtle, 1)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    btn.icon = icon

    btn.isActive = false
    btn.tooltipText = nil

    btn:SetScript("OnEnter", function(self)
        if not self.isActive then
            self:SetAlpha(0.88)
            self:SetBackdropBorderColor(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.9)
        end
        if self.tooltipText then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.tooltipText, T.textGold[1], T.textGold[2], T.textGold[3])
            GameTooltip:Show()
        end
    end)

    btn:SetScript("OnLeave", function(self)
        if not self.isActive then
            self:SetAlpha(0.50)
            self:SetBackdropBorderColor(T.borderSubtle[1], T.borderSubtle[2], T.borderSubtle[3], 0.85)
        end
        GameTooltip:Hide()
    end)

    btn:SetScript("OnClick", function(self)
        if onClick then
            onClick(self)
        end
    end)

    function btn:SetActive(active)
        self.isActive = active and true or false
        if self.isActive then
            self:SetAlpha(1.0)
            self:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1.0)
        else
            self:SetAlpha(0.50)
            self:SetBackdropBorderColor(T.borderSubtle[1], T.borderSubtle[2], T.borderSubtle[3], 0.85)
        end
    end

    return btn
end

function Browser:Create(parent, callbacks)
    self.callbacks = callbacks or {}

    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 350, -34)
    panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -10, 10)
    ns.Widgets.ApplyBackdrop(panel, T.bgPanel, T.borderGold, 1)
    self.panel = panel

    -- ROW 1: Dynamic Class icon strip (left) + Slot dropdown (right)
    self.classButtons = {}
    local classStartX = 12
    local classY = -10
    for i, classFile in ipairs(ns.CLASS_ORDER) do
        local cInfo = ns.CLASSES[classFile]
        local btn = CreateIconToggleButton(panel, 28, function()
            if self.callbacks.onClassSelect then
                self.callbacks.onClassSelect(classFile)
            end
        end)
        btn:SetPoint("TOPLEFT", panel, "TOPLEFT", classStartX + (i - 1) * 32, classY)
        btn.classFile = classFile
        btn.tooltipText = cInfo and cInfo.name or classFile

        btn.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile]
        if coords then
            local inset = 0.02
            btn.icon:SetTexCoord(coords[1] + inset, coords[2] - inset, coords[3] + inset, coords[4] - inset)
        end
        self.classButtons[classFile] = btn
    end

    local slotDropdown = ns.Widgets.CreateDropdown(panel, 152, 26, function(value)
        if self.callbacks.onSlotSelect then
            self.callbacks.onSlotSelect(value)
        end
    end)
    slotDropdown:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -12, -11)
    local slotOpts = { { value = "ALL", text = "All Slots" } }
    for _, sInfo in ipairs(ns.SLOT_LIST) do
        table.insert(slotOpts, { value = sInfo.key, text = sInfo.label })
    end
    slotDropdown:SetOptions(slotOpts)
    self.slotDropdown = slotDropdown

    -- Subtle divider between Row 1 and Row 2
    local row1Div = panel:CreateTexture(nil, "ARTWORK")
    row1Div:SetHeight(1)
    row1Div:SetPoint("TOPLEFT", 10, -44)
    row1Div:SetPoint("TOPRIGHT", -10, -44)
    row1Div:SetColorTexture(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.28)

    -- ROW 2: Dynamic Spec icon strip (left) + Spec title + Source dropdown + Phase dropdown (right)
    self.specButtons = {}
    self.maxSpecButtons = 5
    for i = 1, self.maxSpecButtons do
        local btn = CreateIconToggleButton(panel, 26, function(b)
            if b.specKey and self.callbacks.onSpecSelect then
                self.callbacks.onSpecSelect(b.specKey)
            end
        end)
        btn:SetPoint("TOPLEFT", panel, "TOPLEFT", 12 + (i - 1) * 30, -52)
        btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        self.specButtons[i] = btn
    end

    local specTitle = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    specTitle:SetPoint("LEFT", self.specButtons[3], "RIGHT", 10, 0)
    specTitle:SetJustifyH("LEFT")
    specTitle:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
    self.specTitle = specTitle

    local phaseDropdown = ns.Widgets.CreateDropdown(panel, 134, 24, function(value)
        if self.callbacks.onPhaseSelect then
            self.callbacks.onPhaseSelect(value)
        end
    end)
    phaseDropdown:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -12, -53)
    self.phaseDropdown = phaseDropdown

    local sourceDropdown = ns.Widgets.CreateDropdown(panel, 102, 24, function(value)
        if self.callbacks.onSourceSelect then
            self.callbacks.onSourceSelect(value)
        end
    end)
    sourceDropdown:SetPoint("RIGHT", phaseDropdown, "LEFT", -6, 0)
    specTitle:SetPoint("RIGHT", sourceDropdown, "LEFT", -6, 0)
    local srcOpts = {}
    if ns.Data and ns.Data.SourceOrder then
        for _, sid in ipairs(ns.Data.SourceOrder) do
            local sObj = ns.Data.Sources[sid]
            if sObj then
                table.insert(srcOpts, { value = sid, text = sObj.name })
            end
        end
    end
    sourceDropdown:SetOptions(srcOpts)
    self.sourceDropdown = sourceDropdown

    -- Subtle divider above scroll list
    local row2Div = panel:CreateTexture(nil, "ARTWORK")
    row2Div:SetHeight(1)
    row2Div:SetPoint("TOPLEFT", 10, -84)
    row2Div:SetPoint("TOPRIGHT", -10, -84)
    row2Div:SetColorTexture(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.35)

    -- Scrollable Item List
    local scrollFrame = CreateFrame("ScrollFrame", "SlotKingListScrollFrame", panel, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -90)
    scrollFrame:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -28, 10)
    self.scrollFrame = scrollFrame

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(450, 100)
    scrollFrame:SetScrollChild(scrollChild)
    self.scrollChild = scrollChild

    -- Empty state frame (shown when class/spec has no BiS data yet)
    local emptyBox = CreateFrame("Frame", nil, scrollChild, "BackdropTemplate")
    emptyBox:SetPoint("TOPLEFT", 12, -30)
    emptyBox:SetPoint("TOPRIGHT", -12, -30)
    emptyBox:SetHeight(90)
    ns.Widgets.ApplyBackdrop(emptyBox, T.bgCard, T.borderSubtle, 1)
    emptyBox:Hide()

    local emptyText = emptyBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyText:SetPoint("CENTER", 0, 0)
    emptyText:SetWidth(380)
    emptyText:SetJustifyH("CENTER")
    emptyText:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    emptyBox.text = emptyText
    self.emptyBox = emptyBox

    -- Pools for section headers & item cards
    self.headerPool = {}
    self.cardPool = {}

    return panel
end

function Browser:AcquireHeader(index)
    local hdr = self.headerPool[index]
    if not hdr then
        hdr = CreateFrame("Frame", nil, self.scrollChild)
        hdr:SetHeight(24)

        local title = hdr:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        title:SetPoint("LEFT", 4, -2)
        title:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
        hdr.title = title

        local line = hdr:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        line:SetPoint("LEFT", title, "RIGHT", 8, 0)
        line:SetPoint("RIGHT", hdr, "RIGHT", -4, 0)
        line:SetColorTexture(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.25)
        hdr.line = line

        self.headerPool[index] = hdr
    end
    hdr:Show()
    return hdr
end

function Browser:AcquireCard(index)
    local card = self.cardPool[index]
    if not card then
        card = CreateFrame("Button", nil, self.scrollChild, "BackdropTemplate")
        card:SetHeight(48)
        ns.Widgets.ApplyBackdrop(card, T.bgCard, T.borderSubtle, 1)

        -- Left 36x36 item icon box with rarity border
        local iconBox = CreateFrame("Frame", nil, card, "BackdropTemplate")
        iconBox:SetSize(36, 36)
        iconBox:SetPoint("LEFT", 6, 0)
        ns.Widgets.ApplyBackdrop(iconBox, T.bgDark, T.borderSubtle, 1)
        card.iconBox = iconBox

        local icon = iconBox:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 2, -2)
        icon:SetPoint("BOTTOMRIGHT", -2, 2)
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        card.icon = icon

        local enchantBox = ns.Widgets.CreateEnchantBox(card, 24)
        enchantBox:SetPoint("LEFT", iconBox, "RIGHT", 6, 0)
        card.enchantBox = enchantBox
        enchantBox:SetScript("OnEnter", function(self)
            ns.Tooltips.Hide()
            local st = ns.MainFrame and ns.MainFrame.state
            if not st or not ns.EnchantLogic or not card.slotKey then
                return
            end
            local slotInfo = ns.SLOT_BY_KEY[card.slotKey]
            local slotID = slotInfo and slotInfo.invSlots and slotInfo.invSlots[1]
            -- Rings/trinkets share a slot key; pick the matching equipped inventory slot when possible.
            if slotInfo and slotInfo.invSlots and #slotInfo.invSlots > 1 then
                for _, inv in ipairs(slotInfo.invSlots) do
                    if ns.PlayerState:GetEquippedItemID(inv) then
                        slotID = inv
                        break
                    end
                end
            end
            local state = ns.EnchantLogic.GetBoxState(
                slotID, card.slotKey, st.selectedClass, st.selectedSpec, st.selectedSource, st.selectedPhase
            )
            if not state then
                return
            end
            local srcObj = ns.Data and ns.Data.Sources and ns.Data.Sources[st.selectedSource]
            local classInfo = ns.CLASSES[st.selectedClass]
            local specName = st.selectedSpec
            if classInfo then
                for _, sp in ipairs(classInfo.specs) do
                    if sp.key == st.selectedSpec then
                        specName = sp.name
                        break
                    end
                end
            end
            local phaseName = st.selectedPhase
            local phases = ns.GetAvailablePhases and ns.GetAvailablePhases(st.selectedClass, st.selectedSpec, st.selectedSource)
            if phases then
                for _, p in ipairs(phases) do
                    if p.id == st.selectedPhase then
                        phaseName = p.name
                        break
                    end
                end
            end
            local specLabel = (specName or "") .. " " .. ((classInfo and classInfo.name) or st.selectedClass)
            ns.Tooltips.ShowEnchant(
                self, state, ns.GetSlotLabel(card.slotKey, st.selectedClass),
                srcObj and srcObj.name, specLabel, phaseName
            )
        end)
        enchantBox:SetScript("OnLeave", function()
            ns.Tooltips.HideEnchant()
        end)

        -- Right status badge ("Equipped" / "In Bags")
        local statusText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        statusText:SetPoint("RIGHT", -10, 0)
        statusText:SetJustifyH("RIGHT")
        card.statusText = statusText

        -- Middle line 1: Item name
        local nameText = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        nameText:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 10, -2)
        nameText:SetPoint("RIGHT", statusText, "LEFT", -8, 0)
        nameText:SetJustifyH("LEFT")
        nameText:SetWordWrap(false)
        card.nameText = nameText

        -- Middle line 2: Rank badge + source/location
        local subText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        subText:SetPoint("BOTTOMLEFT", iconBox, "BOTTOMRIGHT", 10, 2)
        subText:SetPoint("RIGHT", statusText, "LEFT", -8, 0)
        subText:SetJustifyH("LEFT")
        subText:SetWordWrap(false)
        card.subText = subText

        card:SetScript("OnEnter", function(self)
            self:SetBackdropColor(T.bgCardHover[1], T.bgCardHover[2], T.bgCardHover[3], 1)
            self:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 0.95)
            if ns.Debug then
                ns.Debug:SafeCall("Tooltips:ShowItem", ns.Tooltips.ShowItem, self, self.itemID, self.rankLabel, self.sourceText, self.ownership)
            else
                ns.Tooltips.ShowItem(self, self.itemID, self.rankLabel, self.sourceText, self.ownership)
            end
        end)

        card:SetScript("OnLeave", function(self)
            self:SetBackdropColor(T.bgCard[1], T.bgCard[2], T.bgCard[3], 0.96)
            self:SetBackdropBorderColor(T.borderSubtle[1], T.borderSubtle[2], T.borderSubtle[3], 0.85)
            ns.Tooltips.Hide()
        end)

        card:SetScript("OnClick", function(self)
            if IsShiftKeyDown() and self.itemID and C_Item and C_Item.GetItemInfo then
                local _, itemLink = C_Item.GetItemInfo(self.itemID)
                if itemLink and ChatEdit_InsertLink then
                    ChatEdit_InsertLink(itemLink)
                end
            end
        end)

        self.cardPool[index] = card
    end
    card:Show()
    return card
end

local function LayoutCardText(card, showEnchant)
    local anchor = showEnchant and card.enchantBox or card.iconBox
    local gap = showEnchant and 8 or 10
    card.nameText:ClearAllPoints()
    card.nameText:SetPoint("TOPLEFT", anchor, "TOPRIGHT", gap, -2)
    card.nameText:SetPoint("RIGHT", card.statusText, "LEFT", -8, 0)
    card.subText:ClearAllPoints()
    card.subText:SetPoint("BOTTOMLEFT", anchor, "BOTTOMRIGHT", gap, 2)
    card.subText:SetPoint("RIGHT", card.statusText, "LEFT", -8, 0)
end

function Browser:PopulateCard(card, entry, slotKey, state)
    local itemID = entry.id
    local loc = ns.Data and ns.Data.ItemLocations and ns.Data.ItemLocations[itemID]
    local fallbackName = (loc and loc.name) or ("Item #" .. tostring(itemID))
    local fallbackQuality = (loc and loc.quality) or 4
    local sourceText = (loc and loc.source) or "Unknown Source"
    local ownership = ns.PlayerState:GetOwnership(itemID)

    card.itemID = itemID
    card.rankLabel = entry.rank
    card.sourceText = sourceText
    card.ownership = ownership
    card.slotKey = slotKey

    local boxState = nil
    if slotKey and state and ns.EnchantLogic then
        local slotInfo = ns.SLOT_BY_KEY[slotKey]
        local slotID = slotInfo and slotInfo.invSlots and slotInfo.invSlots[1]
        boxState = ns.EnchantLogic.GetBoxState(
            slotID, slotKey, state.selectedClass, state.selectedSpec, state.selectedSource, state.selectedPhase
        )
    end
    if card.enchantBox then
        ns.Widgets.ApplyEnchantBoxState(card.enchantBox, boxState)
        LayoutCardText(card, boxState ~= nil)
    end

    -- Apply immediate info (cached or fallback)
    local cachedName, _, cachedQuality, _, _, _, _, _, _, cachedTex
    if C_Item and C_Item.GetItemInfo then
        cachedName, _, cachedQuality, _, _, _, _, _, _, cachedTex = C_Item.GetItemInfo(itemID)
    end
    local iconTex = cachedTex or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)) or "Interface\\Icons\\INV_Misc_QuestionMark"
    local displayName = cachedName or fallbackName
    local quality = cachedQuality or fallbackQuality

    local qr, qg, qb = ns.GetQualityColorRGB(quality)
    card.icon:SetTexture(iconTex)
    card.iconBox:SetBackdropBorderColor(qr, qg, qb, 0.95)
    card.nameText:SetText(displayName)
    card.nameText:SetTextColor(qr, qg, qb, 1)

    local rankColor = ns.RANK_COLORS[entry.rank] or "FFFFD100"
    local ilvlPart = (loc and loc.ilvl) and ("|cFF7A8499ilvl " .. loc.ilvl .. " · |r") or ""
    card.subText:SetText("|c" .. rankColor .. entry.rank .. "|r  |cFF5E677A·|r  " .. ilvlPart .. "|cFFA8B0C0" .. sourceText .. "|r")

    if ownership == "EQUIPPED" then
        card.statusText:SetText("|cFF3CD070Equipped|r")
    elseif ownership == "BAGS" then
        card.statusText:SetText("|cFF5EC4FFIn Bags|r")
    else
        card.statusText:SetText("")
    end

    -- Async resolve uncached item icon/name/quality smoothly
    if not cachedName and Item and Item.CreateFromItemID then
        local itemObj = Item:CreateFromItemID(itemID)
        itemObj:ContinueOnItemLoad(function()
            if card:IsShown() and card.itemID == itemID then
                local n = itemObj:GetItemName()
                local q = itemObj:GetItemQuality()
                local t = itemObj:GetItemIcon()
                if t then
                    card.icon:SetTexture(t)
                end
                if q then
                    local r, g, b = ns.GetQualityColorRGB(q)
                    card.iconBox:SetBackdropBorderColor(r, g, b, 0.95)
                    card.nameText:SetTextColor(r, g, b, 1)
                end
                if n then
                    card.nameText:SetText(n)
                end
            end
        end)
    end
end

function Browser:Refresh(state, resetScroll)
    if not self.panel then
        if ns.Debug and ns.MainFrame.frame and not self.warnedNoPanel then
            self.warnedNoPanel = true
            ns.Debug:Log("WARN", "Browser", "Refresh called but Browser panel is nil")
        end
        return
    end
    if not state then
        if ns.Debug then ns.Debug:Log("WARN", "Browser", "Refresh called with nil state") end
        return
    end

    -- 1. Update Class icon strip
    for classFile, btn in pairs(self.classButtons) do
        btn:SetActive(classFile == state.selectedClass)
    end

    -- 2. Update Slot dropdown (slot 18 label depends on the selected class)
    local slotOpts = { { value = "ALL", text = "All Slots" } }
    for _, sInfo in ipairs(ns.SLOT_LIST) do
        table.insert(slotOpts, { value = sInfo.key, text = ns.GetSlotLabel(sInfo.key, state.selectedClass) })
    end
    self.slotDropdown:SetOptions(slotOpts)
    self.slotDropdown:SetSelected(state.selectedSlot)

    -- 3. Update Spec icon strip & Spec title (supports 3, 4 or 5 spec/build entries)
    local classInfo = ns.CLASSES[state.selectedClass]
    local specDisplayName = state.selectedSpec
    local lastVisible = nil
    if classInfo and classInfo.specs then
        for i = 1, (self.maxSpecButtons or 5) do
            local btn = self.specButtons[i]
            local sp = classInfo.specs[i]
            if btn and sp then
                btn.specKey = sp.key
                btn.tooltipText = sp.name .. " " .. classInfo.name
                btn.icon:SetTexture(sp.icon)
                btn:SetActive(sp.key == state.selectedSpec)
                btn:Show()
                lastVisible = btn
                if sp.key == state.selectedSpec then
                    specDisplayName = sp.name
                end
            elseif btn then
                btn.specKey = nil
                btn:Hide()
            end
        end
    end
    self.specTitle:ClearAllPoints()
    if lastVisible then
        self.specTitle:SetPoint("LEFT", lastVisible, "RIGHT", 10, 0)
    else
        self.specTitle:SetPoint("TOPLEFT", self.panel, "TOPLEFT", 12, -56)
    end
    if self.sourceDropdown then
        self.specTitle:SetPoint("RIGHT", self.sourceDropdown, "LEFT", -6, 0)
    end
    self.specTitle:SetText((specDisplayName or "") .. " " .. (classInfo and classInfo.name or state.selectedClass))

    -- 4. Update Source & Phase dropdowns
    self.sourceDropdown:SetSelected(state.selectedSource)
    local srcObj = ns.Data and ns.Data.Sources and ns.Data.Sources[state.selectedSource]
    local phaseOpts = {}
    local phases = ns.GetAvailablePhases and ns.GetAvailablePhases(state.selectedClass, state.selectedSpec, state.selectedSource)
        or (srcObj and srcObj.phases) or {}
    for _, p in ipairs(phases) do
        table.insert(phaseOpts, { value = p.id, text = p.name })
    end
    self.phaseDropdown:SetOptions(phaseOpts)
    self.phaseDropdown:SetSelected(state.selectedPhase)

    -- 5. Populate scrollable BiS list
    local contentWidth = math.max(self.scrollFrame:GetWidth() - 4, 420)
    self.scrollChild:SetWidth(contentWidth)

    local headerIdx = 0
    local cardIdx = 0
    local yOffset = -4

    local specData = ns.Data
        and ns.Data.Rankings
        and ns.Data.Rankings[state.selectedClass]
        and ns.Data.Rankings[state.selectedClass][state.selectedSpec]
    local sourceData = specData and specData[state.selectedSource]
    local hasClassSpecData = sourceData ~= nil
    local sourceName = (srcObj and srcObj.name) or state.selectedSource

    if ns.Debug then
        local key = table.concat({ tostring(state.selectedClass), tostring(state.selectedSpec), tostring(state.selectedSource), tostring(state.selectedPhase), tostring(state.selectedSlot) }, "/")
        if key ~= self.lastLoggedView then
            self.lastLoggedView = key
            if not specData then
                ns.Debug:Log("INFO", "Browser", "No BiS data for %s/%s (showing empty state)", tostring(state.selectedClass), tostring(state.selectedSpec))
            elseif not hasClassSpecData then
                ns.Debug:Log("INFO", "Browser", "No BiS data for %s/%s from %s (showing empty state)", tostring(state.selectedClass), tostring(state.selectedSpec), tostring(state.selectedSource))
            else
                local srcData = ns.Data.Rankings[state.selectedClass][state.selectedSpec][state.selectedSource]
                if not srcData then
                    ns.Debug:Log("WARN", "Browser", "No ranking data for %s/%s from source %s", tostring(state.selectedClass), tostring(state.selectedSpec), tostring(state.selectedSource))
                elseif not srcData[state.selectedPhase] then
                    ns.Debug:Log("WARN", "Browser", "No ranking data for %s/%s/%s phase %s", tostring(state.selectedClass), tostring(state.selectedSpec), tostring(state.selectedSource), tostring(state.selectedPhase))
                else
                    local slots, items = 0, 0
                    for _, entries in pairs(srcData[state.selectedPhase]) do
                        slots = slots + 1
                        items = items + #entries
                    end
                    ns.Debug:Log("INFO", "Browser", "View %s: %d slot lists, %d entries", key, slots, items)
                end
            end
        end
    end

    if not hasClassSpecData then
        self.emptyBox:Show()
        if specData and not sourceData then
            self.emptyBox.text:SetText(string.format(
                "|cFFD4AF37%s|r has no BiS list for |cFFD4AF37%s %s|r.\nTry the other source in the dropdown above.",
                sourceName, specDisplayName or state.selectedSpec,
                classInfo and classInfo.name or state.selectedClass
            ))
        else
            self.emptyBox.text:SetText(string.format(
                "No BiS data for |cFFD4AF37%s %s|r yet.",
                specDisplayName or state.selectedSpec,
                classInfo and classInfo.name or state.selectedClass
            ))
        end
        yOffset = -140
    else
        self.emptyBox:Hide()
        local slotsToRender = {}
        if state.selectedSlot == "ALL" then
            for _, sInfo in ipairs(ns.SLOT_LIST) do
                table.insert(slotsToRender, sInfo)
            end
        else
            local single = ns.SLOT_BY_KEY[state.selectedSlot]
            if single then
                table.insert(slotsToRender, single)
            end
        end

        for _, sInfo in ipairs(slotsToRender) do
            local entries = ns.PlayerState:GetFilteredSlotEntries(
                state.selectedClass, state.selectedSpec, state.selectedSource, state.selectedPhase, sInfo.key
            )
            if entries and #entries > 0 then
                headerIdx = headerIdx + 1
                local hdr = self:AcquireHeader(headerIdx)
                hdr:ClearAllPoints()
                hdr:SetPoint("TOPLEFT", self.scrollChild, "TOPLEFT", 2, yOffset)
                hdr:SetPoint("TOPRIGHT", self.scrollChild, "TOPRIGHT", -2, yOffset)
                hdr.title:SetText(ns.GetSlotLabel(sInfo.key, state.selectedClass))
                yOffset = yOffset - 26

                for _, entry in ipairs(entries) do
                    cardIdx = cardIdx + 1
                    local card = self:AcquireCard(cardIdx)
                    card:ClearAllPoints()
                    card:SetPoint("TOPLEFT", self.scrollChild, "TOPLEFT", 2, yOffset)
                    card:SetPoint("TOPRIGHT", self.scrollChild, "TOPRIGHT", -2, yOffset)
                    self:PopulateCard(card, entry, sInfo.key, state)
                    yOffset = yOffset - 53
                end

                yOffset = yOffset - 6
            end
        end
    end

    for i = headerIdx + 1, #self.headerPool do
        self.headerPool[i]:Hide()
    end
    for i = cardIdx + 1, #self.cardPool do
        self.cardPool[i]:Hide()
    end

    self.scrollChild:SetHeight(math.max(math.abs(yOffset) + 12, self.scrollFrame:GetHeight()))
    if resetScroll then
        self.scrollFrame:SetVerticalScroll(0)
    end
end
