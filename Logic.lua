local addonName, addonTable = ...
local WarbankManager = WarbankManager

function WarbankManager:SetupHooks()
    self:RegisterEvent("BANKFRAME_OPENED")
end

function WarbankManager:BANKFRAME_OPENED()
    -- Create Sync Button if it doesn't exist
    if not self.syncButton then
        -- Attach to BankFrame
        self.syncButton = CreateFrame("Button", "WarbankManagerSyncButton", BankFrame, "UIPanelButtonTemplate")
        self.syncButton:SetSize(110, 22)
        -- Position it somewhere visible on the bank frame
        self.syncButton:SetPoint("TOPRIGHT", BankFrame, "TOPRIGHT", -40, -40)
        self.syncButton:SetText("Sync Warbank")
        self.syncButton:SetScript("OnClick", function()
            self:PerformSync()
        end)
    end
    
    if self.db.global.autoSync then
        self:PerformSync()
    end
end

local function GetTargetSettings()
    local db = WarbankManager.db
    if db.profile.useOverride then
        return db.profile.targetGold, db.profile.targetItems, db.global.blacklist
    else
        return db.global.targetGold, db.global.targetItems, db.global.blacklist
    end
end

local moveQueue = {}
local isMoving = false

local function ProcessQueue()
    if #moveQueue == 0 then
        isMoving = false
        WarbankManager:PrintMsg("Sync Complete.")
        return
    end
    
    isMoving = true
    local move = table.remove(moveQueue, 1)
    
    if move.action == "deposit_gold" then
        C_Bank.DepositMoney(Enum.BankType.Account, move.amount)
    elseif move.action == "withdraw_gold" then
        C_Bank.WithdrawMoney(Enum.BankType.Account, move.amount)
    elseif move.action == "deposit_item" then
        C_Container.PickupContainerItem(move.bag, move.slot)
        local deposited = false
        for tab = Enum.BagIndex.AccountBankTab_1, Enum.BagIndex.AccountBankTab_5 do
            for slot = 1, 98 do
                local info = C_Container.GetContainerItemInfo(tab, slot)
                if not info then
                    C_Container.PickupContainerItem(tab, slot)
                    deposited = true
                    break
                end
            end
            if deposited then break end
        end
        if not deposited then
            ClearCursor() -- Bank full
        end
    elseif move.action == "withdraw_item" then
        C_Container.PickupContainerItem(move.bag, move.slot)
        local withdrawn = false
        for bag = 0, 4 do
            for slot = 1, C_Container.GetContainerNumSlots(bag) do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if not info then
                    C_Container.PickupContainerItem(bag, slot)
                    withdrawn = true
                    break
                end
            end
            if withdrawn then break end
        end
        if not withdrawn then
            ClearCursor() -- Bags full
        end
    end
    
    -- 200ms delay between moves to prevent server throttling
    C_Timer.After(0.2, ProcessQueue)
end

function WarbankManager:PerformSync()
    if isMoving then return end
    
    local targetGold, targetItems, blacklist = GetTargetSettings()
    
    -- Sync Gold
    local currentGold = GetMoney()
    if currentGold > targetGold then
        table.insert(moveQueue, {action = "deposit_gold", amount = currentGold - targetGold})
    elseif currentGold < targetGold then
        table.insert(moveQueue, {action = "withdraw_gold", amount = targetGold - currentGold})
    end
    
    -- Tally current items in bags
    local bagItems = {}
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                if not bagItems[info.itemID] then bagItems[info.itemID] = 0 end
                bagItems[info.itemID] = bagItems[info.itemID] + info.stackCount
            end
        end
    end
    
    -- Sync Items (Bags -> Warbank)
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                if not blacklist[info.itemID] then
                    local itemName, itemLink, itemQuality, itemLevel, itemMinLevel, itemType, itemSubType, itemStackCount, itemEquipLoc, itemTexture, sellPrice, classID, subclassID, bindType, expacID, setID, isCraftingReagent = C_Item.GetItemInfo(info.itemID)
                    
                    -- BindType 4 is BNet Account Bound, 8 is Warbound
                    local isWarbound = (bindType == 4 or bindType == 8)
                    local targetQty = targetItems[info.itemID]
                    
                    if targetQty then
                        -- Target item: check if we have excess
                        if bagItems[info.itemID] > targetQty then
                            -- Simple whole-stack deposit for excess
                            if bagItems[info.itemID] - info.stackCount >= targetQty then
                                table.insert(moveQueue, {action = "deposit_item", bag = bag, slot = slot})
                                bagItems[info.itemID] = bagItems[info.itemID] - info.stackCount
                            end
                        end
                    elseif isWarbound then
                        -- Not a target item, but is warbound. Deposit it to keep bags clean.
                        table.insert(moveQueue, {action = "deposit_item", bag = bag, slot = slot})
                    end
                end
            end
        end
    end
    
    -- Sync Items (Warbank -> Bags)
    for tab = Enum.BagIndex.AccountBankTab_1, Enum.BagIndex.AccountBankTab_5 do
        for slot = 1, 98 do
            local info = C_Container.GetContainerItemInfo(tab, slot)
            if info and info.itemID then
                if not blacklist[info.itemID] then
                    local targetQty = targetItems[info.itemID]
                    if targetQty then
                        local currentQty = bagItems[info.itemID] or 0
                        if currentQty < targetQty then
                            table.insert(moveQueue, {action = "withdraw_item", bag = tab, slot = slot})
                            bagItems[info.itemID] = currentQty + info.stackCount
                        end
                    end
                end
            end
        end
    end
    
    if #moveQueue > 0 then
        self:PrintMsg("Starting Warbank Sync (" .. #moveQueue .. " actions)...")
        ProcessQueue()
    else
        self:PrintMsg("Warbank is already in sync.")
    end
end
