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
    self:RegisterEvent("PLAYER_REGEN_DISABLED")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")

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

-- Delay used to group bursts of events (RAID_ROSTER_UPDATE fires several times per change)
local REFRESH_DELAY = 0.3

local function isDialogOpen()
    return AceConfigDialog and AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames[DIALOG_NAME] ~= nil
end

-- Function that rebuilds the dialog options table with fresh data (roster, difficulty, loot...)
function RaidPrep:RebuildDialogOptions()
    local dialogOptions = {
        name = PARENT_DISPLAY_NAME,
        type = "group",
        childGroups = "tree",
        args = RaidPrep:GetMenu(),
    }
    AceConfig:RegisterOptionsTable(DIALOG_NAME, dialogOptions)
end

-- Function that opens the options panel, if it's already open it will close it
function RaidPrep:OpenConfig()
    if isDialogOpen() then
        AceConfigDialog:Close(DIALOG_NAME)
        return
    end

    RaidPrep:RebuildDialogOptions()
    AceConfigDialog:SetDefaultSize(DIALOG_NAME, 835, 550)

    if InterfaceOptionsFrame then InterfaceOptionsFrame:Hide() end
    AceConfigDialog:Open(DIALOG_NAME)
end

-- Function that redraws the open panel in place, without closing it. The selected menu/tab, the size and the
-- position of the window are kept because AceConfigDialog reuses the same frame and status table.
-- If the user is typing in an edit box the refresh is postponed, so the unsaved text is not lost.
local function doRefresh(option, tab)
    RaidPrep.refreshTimer = nil
    if not isDialogOpen() then
        RaidPrep.pendingRefreshOption, RaidPrep.pendingRefreshTab = nil, nil
        return
    end

    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then
        RaidPrep.refreshTimer = RaidPrep:ScheduleTimer(function() doRefresh(option, tab) end, REFRESH_DELAY)
        return
    end

    RaidPrep.pendingRefreshOption, RaidPrep.pendingRefreshTab = nil, nil
    RaidPrep:RebuildDialogOptions()
    if option and tab then
        AceConfigDialog:SelectGroup(DIALOG_NAME, option, tab)
    elseif option then
        AceConfigDialog:SelectGroup(DIALOG_NAME, option)
    else
        LibStub("AceConfigRegistry-3.0"):NotifyChange(DIALOG_NAME)
    end
end

local function scheduleRefresh(option, tab)
    if not isDialogOpen() then return end

    -- Keep the most specific destination requested while waiting
    if option then
        RaidPrep.pendingRefreshOption, RaidPrep.pendingRefreshTab = option, tab
    end

    if RaidPrep.refreshTimer then
        RaidPrep:CancelTimer(RaidPrep.refreshTimer, true)
    end
    RaidPrep.refreshTimer = RaidPrep:ScheduleTimer(function()
        doRefresh(RaidPrep.pendingRefreshOption, RaidPrep.pendingRefreshTab)
    end, REFRESH_DELAY)
end

-- Function that refreshes the options panel if it's open, keeping the current menu/tab
function RaidPrep:RefreshDialogIfOpen()
    scheduleRefresh()
end

-- Function that listens to roster changes to sanitize the saved raid members and refresh the options panel if it's open
function RaidPrep:OnRosterChanged(...)
    RaidPrep:UpdateMsgPlayersToSearch()
    RaidPrep:SanitizeSavedRaidMembers()
    self:RefreshDialogIfOpen()
end

-- Function that refreshes the options panel if it's open and selects the given menu/tab
function RaidPrep:RefreshDialogWithDelay(option, tab)
    scheduleRefresh(option, tab)
end
