local LibStub = LibStub
local AceConsole = LibStub and LibStub("AceConsole-3.0", true)
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local AceConfig = LibStub and LibStub("AceConfig-3.0", true)
local AceConfigDialog = LibStub and LibStub("AceConfigDialog-3.0", true)
local AceDB = LibStub and LibStub("AceDB-3.0", true)
local AceAddon = LibStub and LibStub("AceAddon-3.0", true)

local RaidRules = nil
if AceAddon then
    RaidRules = AceAddon:GetAddon("RaidRules", true)
end

if not RaidRules then
    RaidRules = _G["RaidRules"]
end

local L = AceLocale:GetLocale("RaidRules")

local PARENT_DISPLAY_NAME = "RaidRules"

function RaidRules:OnInitialize()
    self.db = AceDB:New("RaidRules_DB", defaults)

    self:RegisterEvent("GROUP_ROSTER_UPDATE", "OnRosterChanged")
    self:RegisterEvent("RAID_ROSTER_UPDATE", "OnRosterChanged")
    self:RegisterEvent("PARTY_MEMBERS_CHANGED", "OnRosterChanged")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnRosterChanged")

    self:RegisterOptions()

    if AceConsole then
        self:RegisterChatCommand("rules", "OpenConfig")
    else
        SLASH_RAIDRULES1 = "/rules"
        SlashCmdList["RAIDRULES"] = function()
            RaidRules:OpenConfig()
        end
    end
end

if not AceAddon then
    RaidRules:OnInitialize()
end

function RaidRules:RegisterOptions()
    if RaidRules.optionsRegistered then return end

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
                name = L["OpenRaidRules"],
                desc = "",
                order = 3,
                func = function() RaidRules:OpenConfig() end,
            },
        },
    }

    AceConfig:RegisterOptionsTable("RaidRules", options)
    AceConfigDialog:AddToBlizOptions("RaidRules", PARENT_DISPLAY_NAME)
    RaidRules.optionsRegistered = true
end

function RaidRules:OpenConfig()

    function RaidRules:OpenConfig()
        local open = false
        if AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames["RaidRulesDialog"] then
            open = true
        end
        if open then
            AceConfigDialog:Close("RaidRulesDialog")
        else
            AceConfigDialog:Open("RaidRulesDialog")
        end
    end
    
    local dialogOptions = {
        name = PARENT_DISPLAY_NAME,
        type = "group",
        childGroups = "tree",
        args = RaidRules:GetMenu(),
    }

    AceConfig:RegisterOptionsTable("RaidRulesDialog", dialogOptions)
    AceConfigDialog:SetDefaultSize("RaidRulesDialog", 835, 550)

    if InterfaceOptionsFrame then InterfaceOptionsFrame:Hide() end
    return RaidRules:OpenConfig()
end

function RaidRules:RefreshDialogIfOpen()
    if not AceConfigDialog then return end
    if AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames["RaidRulesDialog"] then
        pcall(function()
            AceConfigDialog:Close("RaidRulesDialog")
            AceConfigDialog:Open("RaidRulesDialog")
        end)
    end
end

function RaidRules:OnRosterChanged(...)
    RaidRules:SanitizeSavedRaidMembers()
    self:RefreshDialogIfOpen()
end
