local _, ns = ...

local PaperDoll = {}
ns.PaperDoll = PaperDoll

local T = ns.THEME

local function CreateSlotButton(parent, slotDef, onSlotClick)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(38, 38)
    ns.Widgets.ApplyBackdrop(btn, T.bgDark, T.borderSubtle, 1)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    btn.icon = icon

    -- Bright gold highlight border when this slot is the active filter
    local selBorder = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    selBorder:SetPoint("TOPLEFT", -2, 2)
    selBorder:SetPoint("BOTTOMRIGHT", 2, -2)
    selBorder:SetFrameLevel(btn:GetFrameLevel() + 3)
    selBorder:SetBackdrop({
        edgeFile = T.whiteTex,
        edgeSize = 2,
    })
    selBorder:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
    selBorder:Hide()
    btn.selBorder = selBorder

    -- Subtle BiS / Next-BiS status pill in bottom-right corner
    local badge = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badge:SetPoint("BOTTOMRIGHT", -2, 2)
    badge:SetJustifyH("RIGHT")
    badge:SetText("")
    btn.badge = badge

    local badgeBg = btn:CreateTexture(nil, "ARTWORK", nil, 2)
    badgeBg:SetPoint("TOPLEFT", badge, "TOPLEFT", -2, 1)
    badgeBg:SetPoint("BOTTOMRIGHT", badge, "BOTTOMRIGHT", 2, -1)
    badgeBg:SetColorTexture(0.05, 0.06, 0.08, 0.85)
    badgeBg:Hide()
    btn.badgeBg = badgeBg

    btn.slotDef = slotDef

    local function slotLabel()
        if slotDef.key == "RANGED" and ns.GetSlotLabel then
            local st = ns.MainFrame and ns.MainFrame.state
            return ns.GetSlotLabel("RANGED", st and st.selectedClass)
        end
        return slotDef.label
    end
    btn.GetSlotLabel = slotLabel

    if slotDef.dimmed then
        btn:SetAlpha(0.40)
    end

    btn:SetScript("OnEnter", function(self)
        local isSelected = (not slotDef.dimmed) and slotDef.key and (ns.MainFrame.state.selectedSlot == slotDef.key)
        if ns.Debug then
            ns.Debug:SafeCall("Tooltips:ShowEquippedSlot", ns.Tooltips.ShowEquippedSlot, self, slotDef.slotID, slotLabel(), (not slotDef.dimmed and slotDef.key ~= nil), isSelected)
        else
            ns.Tooltips.ShowEquippedSlot(self, slotDef.slotID, slotLabel(), (not slotDef.dimmed and slotDef.key ~= nil), isSelected)
        end
        if not slotDef.dimmed then
            self:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
        end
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
            onSlotClick(slotDef.key)
        end
    end)

    return btn
end

function PaperDoll:Create(parent, onSlotClick, onResetClick)
    local panel = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -34)
    panel:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 10, 10)
    panel:SetWidth(332)
    ns.Widgets.ApplyBackdrop(panel, T.bgPanel, T.borderGold, 1)
    self.panel = panel

    -- Top character header (portrait + gold name + level/class + active spec)
    local header = CreateFrame("Frame", nil, panel)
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

    -- Subtle divider under header
    local divider = panel:CreateTexture(nil, "ARTWORK")
    divider:SetHeight(1)
    divider:SetPoint("TOPLEFT", 10, -68)
    divider:SetPoint("TOPRIGHT", -10, -68)
    divider:SetColorTexture(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.35)

    -- Live 3D PlayerModel in center
    local model = CreateFrame("PlayerModel", nil, panel)
    model:SetPoint("TOPLEFT", panel, "TOPLEFT", 76, -76)
    model:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -76, 86)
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

    -- Equipment slot buttons
    self.slotButtons = {}

    local startY = -78
    local stepY = 44

    for i, slotDef in ipairs(ns.PAPERDOLL_LEFT) do
        local btn = CreateSlotButton(panel, slotDef, onSlotClick)
        btn:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, startY - (i - 1) * stepY)
        table.insert(self.slotButtons, btn)
    end

    for i, slotDef in ipairs(ns.PAPERDOLL_RIGHT) do
        local btn = CreateSlotButton(panel, slotDef, onSlotClick)
        btn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -12, startY - (i - 1) * stepY)
        table.insert(self.slotButtons, btn)
    end

    -- Bottom row: Main Hand (16), Off Hand (17), Libram / Ranged (18)
    local bottomTotalW = 3 * 38 + 2 * 10
    local bottomStartX = -bottomTotalW / 2 + 19
    for i, slotDef in ipairs(ns.PAPERDOLL_BOTTOM) do
        local btn = CreateSlotButton(panel, slotDef, onSlotClick)
        btn:SetPoint("BOTTOM", panel, "BOTTOM", bottomStartX + (i - 1) * 48, 46)
        table.insert(self.slotButtons, btn)
    end

    -- Enchant boxes: inner side of left/right slots, left of Main Hand, under Off Hand.
    self.enchantBoxes = {}
    for _, btn in ipairs(self.slotButtons) do
        local def = btn.slotDef
        if def.key and not def.dimmed then
            local box = ns.Widgets.CreateEnchantBox(panel, 20)
            if def.slotID == 16 then
                box:SetPoint("RIGHT", btn, "LEFT", -3, 0)
            elseif def.slotID == 17 then
                box:SetPoint("TOP", btn, "BOTTOM", 0, -3)
            elseif def.slotID <= 9 or def.slotID == 15 then
                box:SetPoint("LEFT", btn, "RIGHT", 3, 0)
            else
                box:SetPoint("RIGHT", btn, "LEFT", -3, 0)
            end
            box.slotDef = def
            box.slotButton = btn
            box:SetScript("OnEnter", function(self)
                ns.Tooltips.Hide()
                local st = ns.MainFrame and ns.MainFrame.state
                if not st or not ns.EnchantLogic then
                    return
                end
                local state = ns.EnchantLogic.GetBoxState(
                    def.slotID, def.key, st.selectedClass, st.selectedSpec, st.selectedSource, st.selectedPhase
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
                    self, state, ns.GetSlotLabel(def.key, st.selectedClass),
                    srcObj and srcObj.name, specLabel, phaseName
                )
            end)
            box:SetScript("OnLeave", function()
                ns.Tooltips.HideEnchant()
            end)
            self.enchantBoxes[def.slotID] = box
        end
    end

    -- Bottom bar: Reset button (left) + BiS Progress summary (right)
    local resetBtn = ns.Widgets.CreateButton(panel, 64, 22, "Reset", function()
        model.facing = 0
        model:SetFacing(0)
        if onResetClick then
            onResetClick()
        end
    end)
    resetBtn:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 12, 10)
    self.resetBtn = resetBtn

    local progressText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    progressText:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -12, 15)
    progressText:SetJustifyH("RIGHT")
    progressText:SetTextColor(T.textMuted[1], T.textMuted[2], T.textMuted[3], 1)
    self.progressText = progressText

    return panel
end

function PaperDoll:RefreshModel()
    if ns.Debug then
        return ns.Debug:SafeCall("PaperDoll:RefreshModel", PaperDoll.DoRefreshModel, self)
    end
    return self:DoRefreshModel()
end

function PaperDoll:DoRefreshModel()
    if not self.model then
        if self.panel and ns.Debug and not self.warnedNoModel then
            self.warnedNoModel = true
            ns.Debug:Log("WARN", "PaperDoll", "RefreshModel: model frame is nil")
        end
        return
    end
    if self.panel:IsVisible() then
        self.model:SetUnit("player")
        self.model:SetFacing(self.model.facing or 0)
    end
end

function PaperDoll:Refresh(state)
    if not self.panel then
        if ns.Debug and ns.MainFrame.frame and not self.warnedNoPanel then
            self.warnedNoPanel = true
            ns.Debug:Log("WARN", "PaperDoll", "Refresh called but PaperDoll panel is nil")
        end
        return
    end
    if not state then
        if ns.Debug then ns.Debug:Log("WARN", "PaperDoll", "Refresh called with nil state") end
        return
    end

    SetPortraitTexture(self.portrait, "player")
    local playerName = UnitName("player") or "Character"
    local playerLevel = UnitLevel("player") or 60
    local className, classFile = ns.PlayerState:GetPlayerClass()
    local cr, cg, cb = ns.GetClassColorRGB(classFile)

    self.nameText:SetText(playerName)
    self.levelText:SetText(string.format("Level %d |cFF%02x%02x%02x%s|r", playerLevel, cr * 255, cg * 255, cb * 255, className))

    local detectedSpec = ns.PlayerState.detectedSpec or ""
    local classInfo = ns.CLASSES[classFile]
    local specDisplay = detectedSpec
    if classInfo and classInfo.specs then
        for _, sp in ipairs(classInfo.specs) do
            if sp.key == detectedSpec then
                specDisplay = sp.name
                break
            end
        end
    end
    self.specText:SetText(specDisplay ~= "" and (specDisplay .. " (Detected)") or "")

    -- Update each equipment slot
    for _, btn in ipairs(self.slotButtons) do
        local def = btn.slotDef
        local tex = GetInventoryItemTexture("player", def.slotID)
        local quality = GetInventoryItemQuality("player", def.slotID)
        local isSelected = (not def.dimmed) and def.key and (state.selectedSlot == def.key)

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

        btn.selBorder:SetShown(isSelected)

        -- Show BiS / Next-BiS corner badge when viewing player's own class
        local status = nil
        if not def.dimmed and def.key and state.selectedClass == classFile then
            status = ns.PlayerState:GetEquippedSlotStatus(
                def.slotID, def.key, state.selectedClass, state.selectedSpec, state.selectedSource, state.selectedPhase
            )
        end

        if status == "BiS" then
            btn.badge:SetText("|cFFFFD100BiS|r")
            btn.badgeBg:Show()
        elseif status == "NextBiS" then
            btn.badge:SetText("|cFF5BB4FFAlt|r")
            btn.badgeBg:Show()
        else
            btn.badge:SetText("")
            btn.badgeBg:Hide()
        end

        local ebox = self.enchantBoxes and self.enchantBoxes[def.slotID]
        if ebox then
            local boxState = nil
            if def.key and not def.dimmed and ns.EnchantLogic then
                boxState = ns.EnchantLogic.GetBoxState(
                    def.slotID, def.key, state.selectedClass, state.selectedSpec, state.selectedSource, state.selectedPhase
                )
            end
            ns.Widgets.ApplyEnchantBoxState(ebox, boxState)
        end
    end

    -- Progress footer
    if state.selectedClass == classFile then
        local bisCount, nextCount, total = ns.PlayerState:GetProgressSummary(
            state.selectedClass, state.selectedSpec, state.selectedSource, state.selectedPhase
        )
        self.progressText:SetText(string.format("|cFFFFD100BiS: %d/%d|r  |cFF98A2B7·  Next: %d|r", bisCount, total, nextCount))
    else
        self.progressText:SetText("|cFF98A2B7Viewing another class|r")
    end
end
