local _, ns = ...

local Tooltips = {}
ns.Tooltips = Tooltips

local currentOwner = nil
local currentItemID = nil

local function AppendSourceLines(rankLabel, sourceText, ownership)
    GameTooltip:AddLine(" ")
    local rankColor = ns.RANK_COLORS[rankLabel] or "FFFFD100"
    local header = "|cFFD4AF37SlotKing|r"
    if rankLabel and rankLabel ~= "" then
        header = header .. "  |c" .. rankColor .. "[" .. rankLabel .. "]|r"
    end
    if ownership == "EQUIPPED" then
        header = header .. "  |cFF3CD070(Equipped)|r"
    elseif ownership == "BAGS" then
        header = header .. "  |cFF5EC4FF(In Bags)|r"
    end
    GameTooltip:AddLine(header)

    if sourceText and sourceText ~= "" then
        GameTooltip:AddLine("|cFF98A2B7Source:|r |cFFE8EBF2" .. sourceText .. "|r", 1, 1, 1, true)
    end
end

function Tooltips.ShowItem(owner, itemID, rankLabel, sourceText, ownership)
    if not owner or not itemID then
        if ns.Debug then
            ns.Debug:Log("WARN", "Tooltips", "ShowItem skipped: owner=%s itemID=%s", tostring(owner ~= nil), tostring(itemID))
        end
        return
    end
    if not (GameTooltip and GameTooltip.SetItemByID) then
        if ns.Debug and not Tooltips.warnedNoSetItemByID then
            Tooltips.warnedNoSetItemByID = true
            ns.Debug:Log("ERR", "Tooltips", "GameTooltip.SetItemByID is unavailable")
        end
        return
    end
    currentOwner = owner
    currentItemID = itemID

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(itemID)
    AppendSourceLines(rankLabel, sourceText, ownership)
    GameTooltip:Show()

    -- Tooltip callbacks run outside our protected calls, so guard the async refresh too.
    local function RefreshWhenLoaded(callback)
        return function(...)
            if ns.Debug then
                ns.Debug:SafeCall("Tooltips:ContinueOnItemLoad", callback, ...)
            else
                callback(...)
            end
        end
    end

    -- Native equipped-item comparison tooltip (verified in Blizzard_GameTooltip/Mainline/GameTooltip.lua)
    if GameTooltip_ShowCompareItem then
        local ok, err = pcall(GameTooltip_ShowCompareItem, GameTooltip)
        if not ok and ns.Debug and not Tooltips.warnedCompare then
            Tooltips.warnedCompare = true
            ns.Debug:Log("WARN", "Tooltips", "GameTooltip_ShowCompareItem failed: %s", tostring(err))
        end
    end

    -- If item was not yet cached on the client, refresh tooltip once item data arrives
    if Item and Item.CreateFromItemID and C_Item and C_Item.GetItemInfo then
        if not C_Item.GetItemInfo(itemID) then
            local item = Item:CreateFromItemID(itemID)
            item:ContinueOnItemLoad(RefreshWhenLoaded(function()
                if currentOwner == owner and currentItemID == itemID and GameTooltip:IsOwned(owner) then
                    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
                    GameTooltip:SetItemByID(itemID)
                    AppendSourceLines(rankLabel, sourceText, ownership)
                    GameTooltip:Show()
                    if GameTooltip_ShowCompareItem then
                        pcall(GameTooltip_ShowCompareItem, GameTooltip)
                    end
                end
            end))
            if ns.Debug and SlotKingDB and SlotKingDB.debugChat then
                ns.Debug:Log("INFO", "Tooltips", "Item %s not cached; waiting for item load", tostring(itemID))
            end
        end
    end
end

function Tooltips.ShowEquippedSlot(owner, slotID, slotLabel, canFilter, isActiveFilter)
    if not owner or not slotID then
        return
    end
    currentOwner = owner
    currentItemID = nil

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local hasItem = GetInventoryItemID("player", slotID)
    if hasItem then
        GameTooltip:SetInventoryItem("player", slotID)
    else
        GameTooltip:AddLine(slotLabel or "Equipment Slot", 0.92, 0.78, 0.35)
        GameTooltip:AddLine("Empty Slot", 0.60, 0.64, 0.72)
    end

    if canFilter then
        GameTooltip:AddLine(" ")
        if isActiveFilter then
            GameTooltip:AddLine("|cFFD4AF37Click to clear slot filter (show All Slots)|r")
        else
            GameTooltip:AddLine("|cFFD4AF37Click to filter BiS list to " .. (slotLabel or "this slot") .. "|r")
        end
    end
    GameTooltip:Show()
end

local enchantTip = nil

local function EnsureEnchantTooltip()
    if enchantTip then
        return enchantTip
    end
    local T = ns.THEME
    local tip = CreateFrame("Frame", "SlotKingEnchantTooltip", UIParent, "BackdropTemplate")
    tip:SetFrameStrata("TOOLTIP")
    tip:SetFrameLevel(200)
    tip:SetClampedToScreen(true)
    tip:SetWidth(280)
    ns.Widgets.ApplyBackdrop(tip, T.bgDark, T.borderGold, 1)
    tip:EnableMouse(false)

    local function addLine()
        local fs = tip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        fs:SetWidth(256)
        return fs
    end

    tip.header = tip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tip.header:SetPoint("TOPLEFT", 12, -10)
    tip.header:SetPoint("RIGHT", tip, "RIGHT", -12, 0)
    tip.header:SetJustifyH("LEFT")
    tip.header:SetTextColor(T.textGold[1], T.textGold[2], T.textGold[3], 1)

    tip.bisLabel = addLine()
    tip.bisName = addLine()
    tip.bisText = addLine()
    tip.altLabel = addLine()
    tip.altLines = { addLine(), addLine(), addLine() }
    tip.equipped = addLine()
    tip.materials = addLine()
    tip.footer = addLine()
    tip:Hide()
    enchantTip = tip
    return tip
end

local function PlaceEnchantTooltip(tip, owner)
    tip:ClearAllPoints()
    local ownerRight = owner and owner.GetRight and owner:GetRight()
    local screenWidth = UIParent and UIParent.GetWidth and UIParent:GetWidth() or 0
    if ownerRight and screenWidth > 0 and (ownerRight + 290) > screenWidth then
        tip:SetPoint("TOPRIGHT", owner, "TOPLEFT", -6, 0)
    else
        tip:SetPoint("TOPLEFT", owner, "TOPRIGHT", 6, 0)
    end
end

function Tooltips.ShowEnchant(owner, boxState, slotLabel, sourceName, specLabel, phaseLabel)
    if not owner or not boxState or not boxState.bis then
        return
    end
    currentOwner = owner
    currentItemID = nil
    if GameTooltip then
        GameTooltip:Hide()
    end
    if GameTooltip_HideShoppingTooltips then
        pcall(GameTooltip_HideShoppingTooltips, GameTooltip)
    end

    local T = ns.THEME
    local tip = EnsureEnchantTooltip()
    local bis = boxState.bis
    tip.header:SetText("BiS Enchant — " .. (slotLabel or "Slot"))

    local y = -28
    local function place(fs, text, r, g, b, wrap)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", tip, "TOPLEFT", 12, y)
        fs:SetPoint("RIGHT", tip, "RIGHT", -12, 0)
        fs:SetText(text or "")
        if r then
            fs:SetTextColor(r, g, b, 1)
        end
        fs:Show()
        local h = 14
        if wrap and fs.GetStringHeight then
            h = math.max(14, fs:GetStringHeight() or 14)
        end
        y = y - h - 2
    end

    place(tip.bisLabel, "BIS ENCHANT", T.textMuted[1], T.textMuted[2], T.textMuted[3])
    place(tip.bisName, bis.name or "Unknown Enchant", T.textGreen[1], T.textGreen[2], T.textGreen[3])
    if bis.text and bis.text ~= "" then
        place(tip.bisText, bis.text, T.textLight[1], T.textLight[2], T.textLight[3], true)
    else
        tip.bisText:Hide()
    end

    local alts = boxState.alts or {}
    if #alts > 0 then
        y = y - 4
        place(tip.altLabel, "BUDGET / ALT", T.textMuted[1], T.textMuted[2], T.textMuted[3])
        for i = 1, #tip.altLines do
            local alt = alts[i]
            if alt then
                local line = alt.name or "Alt"
                if alt.text and alt.text ~= "" then
                    line = line .. " · " .. alt.text
                end
                place(tip.altLines[i], line, T.textLight[1], T.textLight[2], T.textLight[3], true)
            else
                tip.altLines[i]:Hide()
            end
        end
    else
        tip.altLabel:Hide()
        for i = 1, #tip.altLines do
            tip.altLines[i]:Hide()
        end
    end

    y = y - 4
    local status = ns.EnchantLogic and ns.EnchantLogic.StatusLabel(boxState.status) or "Missing Enchant"
    local equippedLine = "Equipped: " .. status
    if boxState.status == "DIFFERENT" then
        local currentName = boxState.equippedEntry and boxState.equippedEntry.name
        if currentName then
            equippedLine = equippedLine .. " (" .. currentName .. ")"
        elseif boxState.equippedEnchantId then
            equippedLine = equippedLine .. " (Enchant #" .. tostring(boxState.equippedEnchantId) .. ")"
        end
    elseif boxState.status == "MISSING" and not boxState.equippedItemID then
        equippedLine = "Equipped: Missing Enchant (empty slot)"
    end
    local sr, sg, sb = T.textGold[1], T.textGold[2], T.textGold[3]
    if boxState.status == "BIS" then
        sr, sg, sb = T.textGreen[1], T.textGreen[2], T.textGreen[3]
    end
    place(tip.equipped, equippedLine, sr, sg, sb, true)

    local mats = bis.materials
    if mats and mats ~= "" then
        place(tip.materials, "Materials: " .. mats, T.textMuted[1], T.textMuted[2], T.textMuted[3], true)
    else
        tip.materials:Hide()
    end

    local footer = "Recommended"
    if sourceName and sourceName ~= "" then
        footer = footer .. " by " .. sourceName
    end
    if specLabel and specLabel ~= "" then
        footer = footer .. " for " .. specLabel
    end
    if phaseLabel and phaseLabel ~= "" then
        footer = footer .. " · " .. phaseLabel
    end
    place(tip.footer, footer, T.textMuted[1], T.textMuted[2], T.textMuted[3], true)

    tip:SetHeight(math.abs(y) + 12)
    PlaceEnchantTooltip(tip, owner)
    tip:Show()
end

function Tooltips.HideEnchant()
    if enchantTip then
        enchantTip:Hide()
    end
end

function Tooltips.Hide()
    currentOwner = nil
    currentItemID = nil
    Tooltips.HideEnchant()
    GameTooltip:Hide()
    if GameTooltip_HideShoppingTooltips then
        pcall(GameTooltip_HideShoppingTooltips, GameTooltip)
    else
        if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
        if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
    end
end
