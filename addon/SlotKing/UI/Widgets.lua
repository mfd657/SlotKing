local _, ns = ...

local Widgets = {}
ns.Widgets = Widgets

local T = ns.THEME

function Widgets.ApplyBackdrop(frame, bgColor, borderColor, edgeSize)
    if not frame.SetBackdrop then
        return
    end
    frame:SetBackdrop({
        bgFile = T.whiteTex,
        edgeFile = T.whiteTex,
        edgeSize = edgeSize or 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    local bg = bgColor or T.bgPanel
    local bd = borderColor or T.borderSubtle
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 1)
end

-- Shared floating dropdown menu (avoids UIDropDownMenu taint across Classic/Forever builds)
local activeMenu = nil
local menuFrame = nil
local clickCatcher = nil

local function HideDropdownMenu()
    if menuFrame then
        menuFrame:Hide()
    end
    if clickCatcher then
        clickCatcher:Hide()
    end
    activeMenu = nil
end
Widgets.HideDropdownMenu = HideDropdownMenu

local function EnsureMenuFrame()
    if menuFrame then
        return menuFrame
    end

    clickCatcher = CreateFrame("Button", "SlotKingDropdownCatcher", UIParent)
    clickCatcher:SetAllPoints(UIParent)
    clickCatcher:SetFrameStrata("FULLSCREEN")
    clickCatcher:SetFrameLevel(90)
    clickCatcher:Hide()
    clickCatcher:SetScript("OnClick", HideDropdownMenu)

    menuFrame = CreateFrame("Frame", "SlotKingDropdownMenu", UIParent, "BackdropTemplate")
    menuFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    menuFrame:SetFrameLevel(100)
    menuFrame:SetClampedToScreen(true)
    Widgets.ApplyBackdrop(menuFrame, T.bgDark, T.borderGold, 1)
    menuFrame.buttons = {}
    menuFrame:Hide()
    return menuFrame
end

function Widgets.CreateDropdown(parent, width, height, onSelect)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 130, height or 24)
    Widgets.ApplyBackdrop(btn, T.bgButton, T.borderGold, 1)

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", 8, 0)
    label:SetPoint("RIGHT", -20, 0)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    label:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
    btn.label = label

    local arrow = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    arrow:SetPoint("RIGHT", -7, 0)
    arrow:SetText("v")
    arrow:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 0.9)
    btn.arrow = arrow

    btn.options = {}
    btn.selectedValue = nil
    btn.onSelect = onSelect

    function btn:SetOptions(options)
        self.options = options or {}
    end

    function btn:SetSelected(value, displayText)
        self.selectedValue = value
        if displayText then
            self.label:SetText(displayText)
            return
        end
        for _, opt in ipairs(self.options) do
            if opt.value == value then
                self.label:SetText(opt.text or tostring(value))
                return
            end
        end
        self.label:SetText(tostring(value or ""))
    end

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(T.bgButtonHov[1], T.bgButtonHov[2], T.bgButtonHov[3], 1)
        self:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(T.bgButton[1], T.bgButton[2], T.bgButton[3], 1)
        self:SetBackdropBorderColor(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.9)
    end)

    btn:SetScript("OnClick", function(self)
        if activeMenu == self and menuFrame and menuFrame:IsShown() then
            HideDropdownMenu()
            return
        end
        local menu = EnsureMenuFrame()
        activeMenu = self

        local rowHeight = 22
        local pad = 4
        local count = #self.options
        if count == 0 then
            HideDropdownMenu()
            return
        end

        local menuWidth = math.max(self:GetWidth(), 140)
        menu:SetSize(menuWidth, count * rowHeight + pad * 2)
        menu:ClearAllPoints()
        menu:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)

        for i, opt in ipairs(self.options) do
            local row = menu.buttons[i]
            if not row then
                row = CreateFrame("Button", nil, menu)
                row:SetHeight(rowHeight)
                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints()
                row.bg:SetColorTexture(0, 0, 0, 0)

                row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.text:SetPoint("LEFT", 8, 0)
                row.text:SetPoint("RIGHT", -8, 0)
                row.text:SetJustifyH("LEFT")
                row.text:SetWordWrap(false)

                row:SetScript("OnEnter", function(r)
                    r.bg:SetColorTexture(0.831, 0.686, 0.216, 0.16)
                end)
                row:SetScript("OnLeave", function(r)
                    if r.isSelected then
                        r.bg:SetColorTexture(0.831, 0.686, 0.216, 0.10)
                    else
                        r.bg:SetColorTexture(0, 0, 0, 0)
                    end
                end)
                menu.buttons[i] = row
            end

            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", menu, "TOPLEFT", pad, -pad - (i - 1) * rowHeight)
            row:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -pad, -pad - (i - 1) * rowHeight)
            row.isSelected = (opt.value == self.selectedValue)
            row.text:SetText(opt.text or tostring(opt.value))
            if row.isSelected then
                row.text:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
                row.bg:SetColorTexture(0.831, 0.686, 0.216, 0.10)
            else
                row.text:SetTextColor(T.textLight[1], T.textLight[2], T.textLight[3], 1)
                row.bg:SetColorTexture(0, 0, 0, 0)
            end

            row:SetScript("OnClick", function()
                self:SetSelected(opt.value, opt.text)
                HideDropdownMenu()
                if self.onSelect then
                    self.onSelect(opt.value, opt)
                end
            end)
            row:Show()
        end

        for i = count + 1, #menu.buttons do
            menu.buttons[i]:Hide()
        end

        clickCatcher:Show()
        menu:Show()
    end)

    return btn
end

-- Compact enchant status box used on PaperDoll slots and BiS list cards.
-- status "BIS" -> green border + check; otherwise gold border + sparkle.
function Widgets.CreateEnchantBox(parent, size)
    local box = CreateFrame("Button", nil, parent, "BackdropTemplate")
    box:SetSize(size or 20, size or 20)
    box:SetFrameLevel((parent.GetFrameLevel and parent:GetFrameLevel() or 1) + 6)
    Widgets.ApplyBackdrop(box, T.bgDark, T.borderGold, 1)
    box:EnableMouse(true)

    local check = box:CreateTexture(nil, "OVERLAY")
    check:SetPoint("CENTER", 0, 0)
    check:SetSize((size or 20) - 4, (size or 20) - 4)
    check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check:Hide()
    box.check = check

    local sparkle = box:CreateTexture(nil, "OVERLAY")
    sparkle:SetPoint("CENTER", 0, 0)
    sparkle:SetSize((size or 20) - 6, (size or 20) - 6)
    sparkle:SetTexture("Interface\\Cooldown\\star4")
    sparkle:Hide()
    box.sparkle = sparkle

    box:Hide()
    return box
end

function Widgets.ApplyEnchantBoxState(box, state)
    if not box then
        return
    end
    if not state then
        box.state = nil
        box:Hide()
        return
    end
    box.state = state
    box:Show()
    if state.status == "BIS" then
        box:SetBackdropBorderColor(T.textGreen[1], T.textGreen[2], T.textGreen[3], 1)
        box.check:Show()
        box.sparkle:Hide()
    else
        box:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
        box.check:Hide()
        box.sparkle:Show()
    end
end

function Widgets.CreateButton(parent, width, height, text, onClick)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 70, height or 22)
    Widgets.ApplyBackdrop(btn, T.bgButton, T.borderGold, 1)

    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER")
    fs:SetText(text or "")
    fs:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
    btn.label = fs

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(T.bgButtonHov[1], T.bgButtonHov[2], T.bgButtonHov[3], 1)
        self:SetBackdropBorderColor(T.borderBright[1], T.borderBright[2], T.borderBright[3], 1)
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(T.bgButton[1], T.bgButton[2], T.bgButton[3], 1)
        self:SetBackdropBorderColor(T.borderGold[1], T.borderGold[2], T.borderGold[3], 0.9)
    end)
    if onClick then
        btn:SetScript("OnClick", onClick)
    end
    return btn
end
