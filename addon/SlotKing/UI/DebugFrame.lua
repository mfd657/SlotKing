local _, ns = ...

local DebugFrame = {}
ns.DebugFrame = DebugFrame

local T = ns.THEME

local FRAME_W, FRAME_H = 720, 500

local function MakeButton(parent, width, text, onClick)
    local btn = ns.Widgets.CreateButton(parent, width, 24, text, function(...)
        if ns.Debug then
            ns.Debug:SafeCall("DebugFrame:" .. text, onClick, ...)
        else
            onClick(...)
        end
    end)
    return btn
end

function DebugFrame:Create()
    if self.frame then
        return self.frame
    end

    local f = CreateFrame("Frame", "SlotKingLogFrame", UIParent, "BackdropTemplate")
    f:SetSize(FRAME_W, FRAME_H)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetToplevel(true)
    ns.Widgets.ApplyBackdrop(f, T.bgDark, T.borderGold, 1)

    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    f:SetScript("OnShow", function()
        DebugFrame:Refresh()
        DebugFrame:SelectAll()
    end)

    if UISpecialFrames then
        tinsert(UISpecialFrames, "SlotKingLogFrame")
    end

    -- Header
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 14, -10)
    title:SetText("|cFFD4AF37SlotKing|r  |cFFE8EBF2Diagnostic Log|r")

    local closeX = CreateFrame("Button", nil, f, "BackdropTemplate")
    closeX:SetSize(22, 22)
    closeX:SetPoint("TOPRIGHT", -10, -8)
    ns.Widgets.ApplyBackdrop(closeX, T.bgButton, T.borderSubtle, 1)
    local closeXLabel = closeX:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    closeXLabel:SetPoint("CENTER", 0, 1)
    closeXLabel:SetText("x")
    closeXLabel:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
    closeX:SetScript("OnClick", function() f:Hide() end)

    local divider = f:CreateTexture(nil, "ARTWORK")
    divider:SetHeight(1)
    divider:SetPoint("TOPLEFT", 10, -36)
    divider:SetPoint("TOPRIGHT", -10, -36)
    divider:SetColorTexture(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.35)

    -- Text area
    local box = CreateFrame("Frame", nil, f, "BackdropTemplate")
    box:SetPoint("TOPLEFT", 12, -44)
    box:SetPoint("BOTTOMRIGHT", -12, 66)
    ns.Widgets.ApplyBackdrop(box, T.bgPanel, T.borderSubtle, 1)

    local scroll = CreateFrame("ScrollFrame", "SlotKingLogScrollFrame", box, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    self.scroll = scroll

    local edit = CreateFrame("EditBox", "SlotKingLogEditBox", scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:EnableMouse(true)
    edit:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
    edit:SetTextColor(T.textLight[1], T.textLight[2], T.textLight[3], 1)
    edit:SetWidth(FRAME_W - 12 - 12 - 8 - 28 - 4)
    edit:SetMaxLetters(0)
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        f:Hide()
    end)
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            -- Keep the report intact: undo accidental typing by restoring the export.
            local expected = DebugFrame.exportText or ""
            if self:GetText() ~= expected then
                self:SetText(expected)
            end
        end
        if ScrollFrame_OnScrollRangeChanged then
            -- let the template update its scrollbar
        end
        scroll:UpdateScrollChildRect()
    end)
    edit:SetScript("OnCursorChanged", function(self, x, y, w, h)
        if ScrollingEdit_OnCursorChanged then
            ScrollingEdit_OnCursorChanged(self, x, y, w, h)
        end
    end)
    scroll:SetScrollChild(edit)
    self.editBox = edit

    -- Hint line
    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOMLEFT", 16, 46)
    hint:SetText("|cFF98A2B7Press Ctrl+C to copy, then paste to Alfred.|r")
    self.hint = hint

    -- Footer buttons
    local y = 14
    local testBtn = MakeButton(f, 110, "Run Self-Test", function()
        ns.Debug:RunSelfTest()
    end)
    testBtn:SetPoint("BOTTOMLEFT", 12, y)

    local selectBtn = MakeButton(f, 90, "Select All", function()
        DebugFrame:SelectAll()
    end)
    selectBtn:SetPoint("LEFT", testBtn, "RIGHT", 6, 0)

    local refreshBtn = MakeButton(f, 80, "Refresh", function()
        DebugFrame:Refresh()
    end)
    refreshBtn:SetPoint("LEFT", selectBtn, "RIGHT", 6, 0)

    local clearBtn = MakeButton(f, 70, "Clear", function()
        ns.Debug:Clear()
        ns.Debug:Log("INFO", "Debug", "Log cleared by user")
        DebugFrame:Refresh()
    end)
    clearBtn:SetPoint("LEFT", refreshBtn, "RIGHT", 6, 0)

    local closeBtn = MakeButton(f, 70, "Close", function()
        f:Hide()
    end)
    closeBtn:SetPoint("BOTTOMRIGHT", -12, y)

    self.frame = f
    f:Hide()
    return f
end

function DebugFrame:Refresh()
    if not self.frame then
        return
    end
    local text = ns.Debug:FormatExport()
    self.exportText = text
    self.editBox:SetText(text)
    self.editBox:SetCursorPosition(0)
    self.scroll:SetVerticalScroll(0)
end

function DebugFrame:SelectAll()
    if not self.editBox then
        return
    end
    self.editBox:SetFocus()
    self.editBox:HighlightText()
end

function DebugFrame:Show()
    local f = self:Create()
    f:Show()
    f:Raise()
    self:Refresh()
    self:SelectAll()
end

function DebugFrame:Toggle()
    local f = self:Create()
    if f:IsShown() then
        f:Hide()
    else
        self:Show()
    end
end
