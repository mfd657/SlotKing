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

function Tooltips.Hide()
    currentOwner = nil
    currentItemID = nil
    GameTooltip:Hide()
    if GameTooltip_HideShoppingTooltips then
        pcall(GameTooltip_HideShoppingTooltips, GameTooltip)
    else
        if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
        if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
    end
end
