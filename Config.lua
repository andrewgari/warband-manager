local addonName, addonTable = ...
local WarbankManager = WarbankManager
local AceGUI = LibStub("AceGUI-3.0")

--------------------------------------------------------------------------------
-- Custom AceGUI Widget for Drag & Drop Items
--------------------------------------------------------------------------------
local Type = "WBM_ItemDrop"
local Version = 1

local function OnAcquire(self)
    self:SetHeight(40)
    self:SetWidth(200)
    self.icon:SetTexture("Interface\\Buttons\\UI-EmptySlot")
    self.text:SetText("Drag & Drop Item Here")
end

local function OnRelease(self)
    self.frame:ClearAllPoints()
    self.frame:Hide()
end

local function Control_OnEnter(frame)
    frame.obj:Fire("OnEnter")
end

local function Control_OnLeave(frame)
    frame.obj:Fire("OnLeave")
end

local function Control_OnDrop(frame)
    local infoType, itemID, itemLink = GetCursorInfo()
    if infoType == "item" then
        frame.obj:Fire("OnEnterPressed", itemID)
        ClearCursor()
    end
end

local methods = {
    ["OnAcquire"] = OnAcquire,
    ["OnRelease"] = OnRelease,
    ["SetLabel"] = function(self, text) end,
    ["SetDisabled"] = function(self, disabled) end,
    ["SetText"] = function(self, text) end,
}

local function Constructor()
    local frame = CreateFrame("Button", nil, UIParent)
    frame:SetHeight(40)
    frame:SetWidth(200)
    
    local icon = frame:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(32, 32)
    icon:SetPoint("LEFT", frame, "LEFT", 4, 0)
    
    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    text:SetPoint("RIGHT", frame, "RIGHT", -4, 0)
    text:SetJustifyH("LEFT")
    
    local widget = {
        frame = frame,
        icon  = icon,
        text  = text,
        type  = Type
    }
    
    widget.frame.obj = widget
    
    frame:SetScript("OnReceiveDrag", Control_OnDrop)
    frame:SetScript("OnClick", Control_OnDrop)
    frame:SetScript("OnEnter", Control_OnEnter)
    frame:SetScript("OnLeave", Control_OnLeave)
    
    for method, func in pairs(methods) do
        widget[method] = func
    end
    
    return AceGUI:RegisterAsWidget(widget)
end
AceGUI:RegisterWidgetType(Type, Constructor, Version)

--------------------------------------------------------------------------------
-- AceConfig Options Setup
--------------------------------------------------------------------------------

function WarbankManager:SetupConfig()
    self.options = {
        type = "group",
        name = "WarbankManager",
        handler = WarbankManager,
        args = {
            general = {
                type = "group",
                name = "General",
                order = 1,
                args = {
                    autoSync = {
                        type = "toggle",
                        name = "Auto-Sync on Warbank Open",
                        desc = "Automatically synchronize items and gold when opening the Warbank.",
                        order = 1,
                        get = function() return self.db.global.autoSync end,
                        set = function(_, value) self.db.global.autoSync = value end,
                    },
                    syncNow = {
                        type = "execute",
                        name = "Force Sync Warbank Now",
                        desc = "Runs the synchronization process immediately (requires Warbank to be open).",
                        order = 2,
                        func = function() WarbankManager:PerformSync() end,
                    },
                },
            },
            globalGold = {
                type = "group",
                name = "Global Gold Settings",
                order = 2,
                args = {
                    targetGold = {
                        type = "input",
                        name = "Target Gold Amount",
                        desc = "Amount of gold to keep on characters (e.g. 10000).",
                        order = 1,
                        get = function() return tostring(math.floor(self.db.global.targetGold / 10000)) end,
                        set = function(_, value)
                            local val = tonumber(value)
                            if val then self.db.global.targetGold = val * 10000 end
                        end,
                    },
                },
            },
            globalItems = {
                type = "group",
                name = "Global Target Items",
                order = 3,
                args = {
                    description = {
                        type = "description",
                        name = "Items all characters should maintain in their bags. Excess will be deposited.",
                        order = 1,
                    },
                    dropBox = {
                        type = "input",
                        name = "Add Item",
                        desc = "Drag an item here to add it to the list.",
                        dialogControl = "WBM_ItemDrop",
                        order = 2,
                        get = function() return "" end,
                        set = function(_, itemID)
                            local id = tonumber(itemID)
                            if id then
                                self.db.global.targetItems[id] = 1
                                LibStub("AceConfigRegistry-3.0"):NotifyChange("WarbankManager")
                            end
                        end,
                    },
                    itemsList = {
                        type = "group",
                        name = "Current Items",
                        inline = true,
                        order = 3,
                        args = {}, -- Populated dynamically
                    }
                },
            },
            blacklist = {
                type = "group",
                name = "Blacklisted Items",
                order = 4,
                args = {
                    description = {
                        type = "description",
                        name = "Items that should NEVER be moved by WarbankManager.",
                        order = 1,
                    },
                    dropBox = {
                        type = "input",
                        name = "Add Item",
                        desc = "Drag an item here to blacklist it.",
                        dialogControl = "WBM_ItemDrop",
                        order = 2,
                        get = function() return "" end,
                        set = function(_, itemID)
                            local id = tonumber(itemID)
                            if id then
                                self.db.global.blacklist[id] = true
                                LibStub("AceConfigRegistry-3.0"):NotifyChange("WarbankManager")
                            end
                        end,
                    },
                    itemsList = {
                        type = "group",
                        name = "Blacklisted Items",
                        inline = true,
                        order = 3,
                        args = {}, -- Populated dynamically
                    }
                },
            },
            profileOverrides = {
                type = "group",
                name = "Character Overrides",
                order = 5,
                args = {
                    useOverride = {
                        type = "toggle",
                        name = "Enable Overrides for " .. UnitName("player"),
                        order = 1,
                        get = function() return self.db.profile.useOverride end,
                        set = function(_, value)
                            self.db.profile.useOverride = value
                            LibStub("AceConfigRegistry-3.0"):NotifyChange("WarbankManager")
                        end,
                    },
                    overrideGold = {
                        type = "input",
                        name = "Target Gold Amount",
                        order = 2,
                        disabled = function() return not self.db.profile.useOverride end,
                        get = function() return tostring(math.floor(self.db.profile.targetGold / 10000)) end,
                        set = function(_, value)
                            local val = tonumber(value)
                            if val then self.db.profile.targetGold = val * 10000 end
                        end,
                    },
                    dropBox = {
                        type = "input",
                        name = "Add Override Item",
                        dialogControl = "WBM_ItemDrop",
                        order = 3,
                        disabled = function() return not self.db.profile.useOverride end,
                        get = function() return "" end,
                        set = function(_, itemID)
                            local id = tonumber(itemID)
                            if id and self.db.profile.useOverride then
                                self.db.profile.targetItems[id] = 1
                                LibStub("AceConfigRegistry-3.0"):NotifyChange("WarbankManager")
                            end
                        end,
                    },
                    itemsList = {
                        type = "group",
                        name = "Override Items",
                        inline = true,
                        order = 4,
                        disabled = function() return not self.db.profile.useOverride end,
                        args = {}, -- Populated dynamically
                    }
                }
            }
        }
    }

    -- Function to dynamically build the items list in options
    local function RebuildOptions()
        -- Global Items
        wipe(self.options.args.globalItems.args.itemsList.args)
        for itemID, qty in pairs(self.db.global.targetItems) do
            local itemName, itemLink, _, _, _, _, _, _, _, itemIcon = C_Item.GetItemInfo(itemID)
            if not itemName then
                local item = Item:CreateFromItemID(itemID)
                item:ContinueOnItemLoad(function()
                    LibStub("AceConfigRegistry-3.0"):NotifyChange("WarbankManager")
                end)
                itemName = "Loading Item: " .. itemID
            end
            
            self.options.args.globalItems.args.itemsList.args["item_"..itemID] = {
                type = "range",
                name = (itemLink or itemName),
                desc = "Quantity to maintain in bags",
                min = 1, max = 1000, step = 1,
                get = function() return self.db.global.targetItems[itemID] end,
                set = function(_, value) self.db.global.targetItems[itemID] = value end,
                order = 10,
            }
            self.options.args.globalItems.args.itemsList.args["remove_"..itemID] = {
                type = "execute",
                name = "X",
                desc = "Remove item",
                func = function()
                    self.db.global.targetItems[itemID] = nil
                    LibStub("AceConfigRegistry-3.0"):NotifyChange("WarbankManager")
                end,
                order = 11,
                width = "half",
            }
        end

        -- Blacklist
        wipe(self.options.args.blacklist.args.itemsList.args)
        for itemID, _ in pairs(self.db.global.blacklist) do
            local itemName, itemLink = C_Item.GetItemInfo(itemID)
            if not itemName then
                local item = Item:CreateFromItemID(itemID)
                item:ContinueOnItemLoad(function()
                    LibStub("AceConfigRegistry-3.0"):NotifyChange("WarbankManager")
                end)
                itemName = "Loading Item: " .. itemID
            end
            
            self.options.args.blacklist.args.itemsList.args["item_"..itemID] = {
                type = "execute",
                name = "Remove " .. (itemLink or itemName),
                func = function()
                    self.db.global.blacklist[itemID] = nil
                    LibStub("AceConfigRegistry-3.0"):NotifyChange("WarbankManager")
                end,
                order = 10,
            }
        end

        -- Profile Overrides
        wipe(self.options.args.profileOverrides.args.itemsList.args)
        for itemID, qty in pairs(self.db.profile.targetItems) do
            local itemName, itemLink = C_Item.GetItemInfo(itemID)
            if not itemName then
                local item = Item:CreateFromItemID(itemID)
                item:ContinueOnItemLoad(function()
                    LibStub("AceConfigRegistry-3.0"):NotifyChange("WarbankManager")
                end)
                itemName = "Loading Item: " .. itemID
            end
            
            self.options.args.profileOverrides.args.itemsList.args["item_"..itemID] = {
                type = "range",
                name = (itemLink or itemName),
                desc = "Quantity to maintain in bags",
                min = 1, max = 1000, step = 1,
                get = function() return self.db.profile.targetItems[itemID] end,
                set = function(_, value) self.db.profile.targetItems[itemID] = value end,
                order = 10,
            }
            self.options.args.profileOverrides.args.itemsList.args["remove_"..itemID] = {
                type = "execute",
                name = "X",
                desc = "Remove item",
                func = function()
                    self.db.profile.targetItems[itemID] = nil
                    LibStub("AceConfigRegistry-3.0"):NotifyChange("WarbankManager")
                end,
                order = 11,
                width = "half",
            }
        end
    end

    LibStub("AceConfig-3.0"):RegisterOptionsTable("WarbankManager", function()
        RebuildOptions()
        return self.options
    end)
    self.optionsFrame = LibStub("AceConfigDialog-3.0"):AddToBlizOptions("WarbankManager", "WarbankManager")
end
