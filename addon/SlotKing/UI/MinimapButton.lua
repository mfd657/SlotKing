local _, ns = ...

-- Self-contained minimap button (no LibDBIcon dependency).
-- Left-click: toggle BiS browser | Right-click: diagnostic log | Drag: orbit the minimap.

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local DEFAULT_ANGLE = 220
local BUTTON_SIZE = 32

local function DB()
    SlotKingDB = SlotKingDB or {}
    if type(SlotKingDB.minimap) ~= "table" then
        SlotKingDB.minimap = {}
    end
    if type(SlotKingDB.minimap.angle) ~= "number" then
        SlotKingDB.minimap.angle = DEFAULT_ANGLE
    end
    return SlotKingDB.minimap
end

local function Log(level, fmt, ...)
    if ns.Debug then
        ns.Debug:Log(level, "Minimap", fmt, ...)
    end
end

function MinimapButton:UpdatePosition(angle)
    local btn = self.button
    if not btn or not Minimap then
        return
    end
    angle = angle or DB().angle or DEFAULT_ANGLE
    local rad = math.rad(angle)
    local w = Minimap.GetWidth and Minimap:GetWidth() or 0
    if not w or w <= 0 then
        w = 140
    end
    local radius = (w / 2) + 5
    if radius < 55 then
        radius = 55
    elseif radius > 160 then
        radius = 160
    end
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(rad) * radius, math.sin(rad) * radius)
end

function MinimapButton:UpdateVisibility()
    local btn = self.button
    if not btn then
        return
    end
    if DB().hide then
        btn:Hide()
    else
        btn:Show()
    end
end

local function OnDragUpdate(btn)
    if not Minimap or not Minimap.GetCenter then
        return
    end
    local mx, my = Minimap:GetCenter()
    if not mx or not my then
        return
    end
    local cx, cy = GetCursorPosition()
    local scale = (Minimap.GetEffectiveScale and Minimap:GetEffectiveScale()) or 1
    if not scale or scale == 0 then
        scale = 1
    end
    cx, cy = cx / scale, cy / scale
    local angle = math.deg(math.atan2(cy - my, cx - mx))
    if angle < 0 then
        angle = angle + 360
    end
    btn.dragAngle = angle
    MinimapButton:UpdatePosition(angle)
end

function MinimapButton:Create()
    if self.button then
        return self.button
    end
    if not Minimap then
        Log("WARN", "Minimap frame not found; minimap button not created")
        return nil
    end

    local btn = CreateFrame("Button", "SlotKingMinimapButton", Minimap)
    btn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetMovable(true)
    btn.dragged = false
    btn.dragging = false

    -- Dark circular background (classic minimap tracking button style)
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(24, 24)
    bg:SetPoint("CENTER", btn, "CENTER", 0, 0)
    btn.background = bg

    -- Custom SlotKing icon (slot machine with crown on top)
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\SlotKing\\Media\\MinimapIcon")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    icon:SetTexCoord(0, 1, 0, 1)
    btn.icon = icon

    -- Round border ring
    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    btn.border = border

    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    btn:SetScript("OnClick", function(self, button)
        if self.dragged then
            self.dragged = false
            return
        end
        if button == "RightButton" then
            Log("INFO", "Minimap button right-click: opening diagnostic log")
            if ns.DebugFrame then
                if ns.Debug then
                    ns.Debug:SafeCall("DebugFrame:Show", ns.DebugFrame.Show, ns.DebugFrame)
                else
                    ns.DebugFrame:Show()
                end
            end
        else
            Log("INFO", "Minimap button left-click: toggling main window")
            if ns.MainFrame then
                ns.MainFrame:Toggle()
            end
        end
    end)

    btn:SetScript("OnDragStart", function(self)
        self.dragging = true
        self.dragged = true
        GameTooltip:Hide()
        self:LockHighlight()
        self:SetScript("OnUpdate", OnDragUpdate)
    end)

    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        self:UnlockHighlight()
        self.dragging = false
        if self.dragAngle then
            DB().angle = self.dragAngle
            Log("INFO", "Minimap button moved to angle %.1f", self.dragAngle)
        end
        MinimapButton:UpdatePosition()
    end)

    btn:SetScript("OnEnter", function(self)
        if self.dragging then
            return
        end
        local T = ns.THEME
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("SlotKing", T.textGold[1], T.textGold[2], T.textGold[3])
        GameTooltip:AddLine("Left-click: Toggle BiS browser", 1, 1, 1)
        GameTooltip:AddLine("Right-click: Open diagnostic log", 1, 1, 1)
        GameTooltip:AddLine("Drag: Move icon around minimap", 1, 1, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self.button = btn
    self:UpdatePosition()
    self:UpdateVisibility()
    Log("INFO", "Minimap button created (angle=%.1f, hidden=%s)", DB().angle, tostring(DB().hide and true or false))
    return btn
end

function MinimapButton:Init()
    DB()
    self:Create()
end

-- /slotking minimap : toggle visibility
function MinimapButton:Toggle()
    local db = DB()
    db.hide = not db.hide
    if not self.button then
        self:Create()
    end
    self:UpdateVisibility()
    Log("INFO", "Minimap button %s via slash command", db.hide and "hidden" or "shown")
    return not db.hide
end

-- Create on PLAYER_LOGIN (SlotKingDB is ready after ADDON_LOADED)
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    local function init()
        MinimapButton:Init()
    end
    if ns.Debug then
        ns.Debug:SafeCall("MinimapButton:Init", init)
    else
        pcall(init)
    end
end)
