-- Center-screen loot alert for saved-loadout drops.
local _, ns = ...

local LootAlert = {
    AUTO_HIDE = 10,
    FADE_SECONDS = 1.4,
}
ns.LootAlert = LootAlert

local T = ns.THEME

local function PlayAlertSound()
    if ns.SavedLoadouts and not ns.SavedLoadouts.GetAlertSoundEnabled() then
        return
    end
    local played = false
    if SOUNDKIT and SOUNDKIT.RAID_WARNING and PlaySound then
        played = pcall(PlaySound, SOUNDKIT.RAID_WARNING)
    end
    if not played and PlaySound then
        played = pcall(PlaySound, 8959) -- RAID_WARNING
    end
    if not played and C_Sound and C_Sound.PlaySound then
        pcall(C_Sound.PlaySound, 8959)
    end
end

function LootAlert:Create()
    if self.frame then
        return self.frame
    end

    local f = CreateFrame("Frame", "SlotKingLootAlertFrame", UIParent, "BackdropTemplate")
    f:SetSize(460, 168)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(200)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    ns.Widgets.ApplyBackdrop(f, T.bgDark, T.borderBright, 2)
    f:Hide()

    local flash = f:CreateTexture(nil, "BACKGROUND")
    flash:SetAllPoints()
    flash:SetColorTexture(T.borderBright[1], T.borderBright[2], T.borderBright[3], 0.18)
    f.flash = flash

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -14)
    title:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)
    title:SetText("SlotKing Loadout Drop")
    f.title = title

    local iconBox = CreateFrame("Frame", nil, f, "BackdropTemplate")
    iconBox:SetSize(48, 48)
    iconBox:SetPoint("TOPLEFT", 18, -48)
    ns.Widgets.ApplyBackdrop(iconBox, T.bgPanel, T.borderGold, 1)
    f.iconBox = iconBox

    local icon = iconBox:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 3, -3)
    icon:SetPoint("BOTTOMRIGHT", -3, 3)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.icon = icon

    local itemBtn = CreateFrame("Button", nil, f)
    itemBtn:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 12, -2)
    itemBtn:SetPoint("RIGHT", f, "RIGHT", -18, 0)
    itemBtn:SetHeight(22)
    local itemText = itemBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    itemText:SetPoint("LEFT", 0, 0)
    itemText:SetPoint("RIGHT", 0, 0)
    itemText:SetJustifyH("LEFT")
    itemBtn.text = itemText
    itemBtn:SetScript("OnEnter", function(self)
        if not self.itemLink and not self.itemID then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.itemLink and GameTooltip.SetHyperlink then
            GameTooltip:SetHyperlink(self.itemLink)
        elseif self.itemID and GameTooltip.SetItemByID then
            GameTooltip:SetItemByID(self.itemID)
        end
        GameTooltip:Show()
    end)
    itemBtn:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)
    f.itemBtn = itemBtn

    local message = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    message:SetPoint("TOPLEFT", iconBox, "BOTTOMLEFT", 0, -12)
    message:SetPoint("RIGHT", f, "RIGHT", -18, 0)
    message:SetJustifyH("LEFT")
    message:SetTextColor(T.textLight[1], T.textLight[2], T.textLight[3], 1)
    f.message = message

    local dismiss = ns.Widgets.CreateButton(f, 96, 24, "Dismiss", function()
        LootAlert:Hide()
    end)
    dismiss:SetPoint("BOTTOMRIGHT", -16, 14)
    f.dismiss = dismiss

    f.elapsed = 0
    f.life = 0
    f:SetScript("OnUpdate", function(self, elapsed)
        elapsed = elapsed or 0
        self.life = (self.life or 0) + elapsed
        self.elapsed = (self.elapsed or 0) + elapsed
        local pulse = 0.10 + 0.16 * math.abs(math.sin((self.life or 0) * 6))
        if self.flash and self.flash.SetColorTexture then
            self.flash:SetColorTexture(T.borderBright[1], T.borderBright[2], T.borderBright[3], pulse)
        end
        if self.life >= LootAlert.AUTO_HIDE then
            local fade = (self.life - LootAlert.AUTO_HIDE) / LootAlert.FADE_SECONDS
            if fade >= 1 then
                LootAlert:Hide()
            elseif self.SetAlpha then
                self:SetAlpha(1 - fade)
            end
        end
    end)

    self.frame = f
    return f
end

function LootAlert:Show(info)
    info = info or {}
    local f = self:Create()
    local itemID = info.itemID
    local itemLink = info.itemLink
    local gc = ns.GearCompare
    local icon = 134400
    if gc and gc.GetItemIcon and itemID then
        icon = gc.GetItemIcon(itemID) or icon
    elseif C_Item and C_Item.GetItemIconByID and itemID then
        icon = C_Item.GetItemIconByID(itemID) or icon
    end
    f.icon:SetTexture(icon)

    local name = (gc and gc.GetItemName and itemID and gc.GetItemName(itemID)) or ("Item " .. tostring(itemID or "?"))
    local quality = gc and gc.GetItemQuality and itemID and gc.GetItemQuality(itemID)
    local r, g, b = 0.64, 0.21, 0.93
    if quality and ns.GetQualityColorRGB then
        r, g, b = ns.GetQualityColorRGB(quality)
    end
    if itemLink then
        f.itemBtn.text:SetText(itemLink)
    else
        f.itemBtn.text:SetText(name)
        f.itemBtn.text:SetTextColor(r, g, b, 1)
    end
    f.itemBtn.itemID = itemID
    f.itemBtn.itemLink = itemLink

    local message = info.message
    if not message and info.loadouts and ns.SavedLoadouts then
        message = ns.SavedLoadouts.AlertMessage(info.loadouts)
    end
    f.message:SetText(message or "This item is on Loadout 1, roll need for it!")
    f.life = 0
    f.elapsed = 0
    if f.SetAlpha then
        f:SetAlpha(1)
    end
    f:Show()
    self.lastMessage = f.message.GetText and f.message:GetText() or message
    self.lastItemID = itemID
    self.lastLoadouts = info.loadouts

    local wantSound = info.playSound
    if wantSound == nil then
        wantSound = true
    end
    if wantSound then
        PlayAlertSound()
    end
    if ns.Debug then
        ns.Debug:Log("INFO", "LootAlert", "Shown item=%s msg=%s", tostring(itemID), tostring(message))
    end
    return f
end

function LootAlert:Hide()
    if self.frame then
        self.frame:Hide()
        if self.frame.SetAlpha then
            self.frame:SetAlpha(1)
        end
    end
end

function LootAlert:IsShown()
    return self.frame and self.frame:IsShown()
end
