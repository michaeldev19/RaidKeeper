local LibStub = LibStub
local AceConsole = LibStub and LibStub("AceConsole-3.0", true)
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local AceConfig = LibStub and LibStub("AceConfig-3.0", true)
local AceConfigDialog = LibStub and LibStub("AceConfigDialog-3.0", true)
local AceDB = LibStub and LibStub("AceDB-3.0", true)
local AceAddon = LibStub and LibStub("AceAddon-3.0", true)

local RaidPrep = nil
if AceAddon then
    RaidPrep = AceAddon:GetAddon("RaidPrep", true)
end

if not RaidPrep then
    RaidPrep = _G["RaidPrep"]
end

local L = AceLocale:GetLocale("RaidPrep")

local C_Timer = C_Timer

local PARENT_DISPLAY_NAME = "RaidPrep"
local DIALOG_NAME = "RaidPrepDialog"

-- Function that initializes the add-on, registers the events and the options panel
function RaidPrep:OnInitialize()
    self.db = AceDB:New("RaidPrep_DB", RaidPrep:GetDefault(), "Default")

    self:RegisterEvent("GROUP_ROSTER_UPDATE", "OnRosterChanged")
    self:RegisterEvent("RAID_ROSTER_UPDATE", "OnRosterChanged")
    self:RegisterEvent("PARTY_MEMBERS_CHANGED", "OnRosterChanged")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnRosterChanged")
    self:RegisterEvent("PARTY_LOOT_METHOD_CHANGED", "UpdateLootTypeFromGame")
    self:RegisterEvent("CHAT_MSG_SYSTEM", "UpdateRaidDifficulty")
    self:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE", "OnChannelNotice")

    RaidPrep:InitializeRulesDB()
    self:RegisterOptions()

    if AceConsole then
        self:RegisterChatCommand("raidprep", "HandleChatCommand")
        self:RegisterChatCommand("raidp", "HandleChatCommand")
        self:RegisterChatCommand("rp", "HandleChatCommand")
    else
        SLASH_RaidPrep1 = "/raidprep"
        SLASH_RaidPrep2 = "/raidp"
        SLASH_RaidPrep3 = "/rp"

        SlashCmdList["RaidPrep"] = function(msg)
            RaidPrep:HandleChatCommand(msg)
        end
    end
end

if not AceAddon then
    RaidPrep:OnInitialize()
end

function RaidPrep:HandleChatCommand(input)
    -- Convertir a minúsculas y quitar espacios extra
    input = string.trim(input or "")
    input = string.lower(input)
    if input == "config" then
        -- Abrir configuración principal
        self:OpenConfig()
    elseif input == "history" then
        -- Abrir ventana de historial
        self:ShowRaidHistoryFrame()
    elseif input == "stats" then
        self:ShowHistoryStats()
    else
        -- Mostrar ayuda
        self:ShowCommandHelp()
    end
end

function RaidPrep:ShowCommandHelp()
    print("|cff00ff00[RaidPrep]|r " .. (L["AvailableCommands"]))
    print("  |cffFFD700/raidprep config|r - " .. (L["OpenConfig"]))
    print("  |cffFFD700/raidprep history|r - " .. (L["OpenHistory"]))
    print("  |cffFFD700/raidprep stats|r - " .. (L["ShowStats"]))
    print(" ")
    print((L["ShortCommands"]) .. " |cffFFD700/raidp|r " .. (L["or"]) .. " |cffFFD700/rp|r")
end

-- Function that registers the options panel
function RaidPrep:RegisterOptions()
    if RaidPrep.optionsRegistered then return end

    local options = {
        name = PARENT_DISPLAY_NAME,
        type = "group",
        args = {
            desc = {
                type = "description",
                name = L["Description"],
                order = 1,
            },
			separator = {
                type = "description",
                name = " ",
                order = 2,
                width = "full",
            },
            open = {
                type = "execute",
                name = L["OpenRaidPrep"],
                desc = "",
                order = 3,
                func = function() RaidPrep:OpenConfig() end,
            },
        },
    }

    AceConfig:RegisterOptionsTable("RaidPrep", options)
    AceConfigDialog:AddToBlizOptions("RaidPrep", PARENT_DISPLAY_NAME)
    RaidPrep.optionsRegistered = true
end

-- Function that opens the options panel, if it's already open it will close it
function RaidPrep:OpenConfig()
    function RaidPrep:OpenConfig()
        local open = false
        if AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames[DIALOG_NAME] then
            open = true
        end
        if open then
            AceConfigDialog:Close(DIALOG_NAME)
        else
            AceConfigDialog:Open(DIALOG_NAME)
        end
    end

    local dialogOptions = {
        name = PARENT_DISPLAY_NAME,
        type = "group",
        childGroups = "tree",
        args = RaidPrep:GetMenu(),
    }

    AceConfig:RegisterOptionsTable(DIALOG_NAME, dialogOptions)
    AceConfigDialog:SetDefaultSize(DIALOG_NAME, 835, 550)

    if InterfaceOptionsFrame then InterfaceOptionsFrame:Hide() end
    return RaidPrep:OpenConfig()
end

-- Close and reopen the options panel
function RaidPrep:RefreshDialogIfOpen()
    if not AceConfigDialog then return end
    if AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames[DIALOG_NAME] then
        local reopen = function()
            pcall(function() AceConfigDialog:Open(DIALOG_NAME) end)
        end
        AceConfigDialog:Close(DIALOG_NAME)
        if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
            C_Timer.After(0.01, reopen)
        end
    end
end

-- Function that listens to roster changes to sanitize the saved raid members and refresh the options panel if it's open
function RaidPrep:OnRosterChanged(...)
    RaidPrep:UpdateMsgPlayersToSearch()
    RaidPrep:SanitizeSavedRaidMembers()
    self:RefreshDialogIfOpen()
end

-- Function to obtain OpenFrames keys that may correspond to add-on
local function getOpenFramesKeys()
    local keys = {}
    if not AceConfigDialog or not AceConfigDialog.OpenFrames then return keys end
    for key, frame in pairs(AceConfigDialog.OpenFrames) do
        if tostring(key):find(DIALOG_NAME) or (type(frame) == "table" and frame.name == "RaidPrep") then
            tinsert(keys, key)
        end
    end
    return keys
end

-- Function that closes and reopens the options panel with a delay to ensure it works correctly
function RaidPrep:RefreshDialogWithDelay(option, tab)
    if not AceConfigDialog then return end

    local openKeys = getOpenFramesKeys()
    if #openKeys == 0 then
        return
    end

    for _, key in ipairs(openKeys) do
        pcall(function() AceConfigDialog:Close(key) end)
    end

    local dialogOptions = {
        name = PARENT_DISPLAY_NAME,
        type = "group",
        childGroups = "tree",
        args = RaidPrep:GetMenu(),
    }

    pcall(function() AceConfig:RegisterOptionsTable(DIALOG_NAME, dialogOptions) end)
    pcall(function() AceConfigDialog:AddToBlizOptions(DIALOG_NAME, PARENT_DISPLAY_NAME) end)

    local reopen = function()
        pcall(function() AceConfigDialog:Open(DIALOG_NAME) end)
        pcall(function() AceConfigDialog:SelectGroup(DIALOG_NAME, option, tab) end)
    end

    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        C_Timer.After(0.05, reopen)
    else
        local okSched, AceTimer = pcall(function() return LibStub("AceTimer-3.0") end)
        if okSched and AceTimer and type(AceTimer.ScheduleTimer) == "function" then
            AceTimer.ScheduleTimer(self, reopen, 0.05)
        else
            pcall(reopen)
        end
    end
end
