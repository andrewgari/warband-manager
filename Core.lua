local addonName, addonTable = ...
WarbankManager = LibStub("AceAddon-3.0"):NewAddon("WarbankManager", "AceConsole-3.0", "AceEvent-3.0")
local WarbankManager = WarbankManager

function WarbankManager:OnInitialize()
    -- Initialize the DB
    local defaults = {
        global = {
            targetGold = 10000 * 10000, -- 10k gold in copper
            targetItems = {}, -- [itemID] = quantity
            blacklist = {}, -- [itemID] = true
            autoSync = false,
        },
        profile = {
            useOverride = false,
            targetGold = 10000 * 10000,
            targetItems = {},
        }
    }
    -- Create DB with 'true' to use profiles
    self.db = LibStub("AceDB-3.0"):New("WarbankManagerDB", defaults, true)
    
    -- Call config setup
    if self.SetupConfig then
        self:SetupConfig()
    end

    -- Register slash command
    self:RegisterChatCommand("warbankmanager", "OpenConfig")
    self:RegisterChatCommand("wbm", "OpenConfig")
end

function WarbankManager:OnEnable()
    if self.SetupHooks then
        self:SetupHooks()
    end
end

function WarbankManager:OpenConfig()
    Settings.OpenToCategory("WarbankManager")
end

function WarbankManager:PrintMsg(msg)
    self:Print("|cFF00FF00" .. msg .. "|r")
end
