local AceAddon = LibStub("AceAddon-3.0")
local AceEvent = LibStub("AceEvent-3.0")
local AceDB = LibStub("AceDB-3.0")
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)

local RaidRules = AceAddon:NewAddon("RaidRules", "AceConsole-3.0", "AceEvent-3.0")
_G.RaidRules = RaidRules

local L = AceLocale:GetLocale("RaidRules")

local PALADIN_BUFF_FIELDS = {
    "buffPaladinBlessingSanctuary",
    "buffPaladinBlessingKings",
    "buffPaladinBlessingMight",
    "buffPaladinBlessingWisdom",
    "buffPaladinSpecific",
}

function RaidRules:GetMenu()
    local args = {}

    args.general = {
        type = "group",
        name = L["General"],
        order = 10,
        args = {
            guildName = {
                type = "input",
                name = L["OP_GuildName"],
                desc = L["TT_GuildName"],
                order = 1,
                width = "full",
                get = function() return self.db.profile.guildName end,
                set = function(info, value) self.db.profile.guildName = value end,
            },
            discord = {
                type = "input",
                name = L["OP_Discord"],
                desc = L["TT_Discord"],
                order = 2,
                width = "default",
                get = function() return self.db.profile.discord end,
                set = function(info, value) self.db.profile.discord = value end,
            },
            launch_discord = {
                type = "execute",
                name = L["Launch"],
                order = 3,
                width = "half",
                func = function()
                    RaidRules:AttemptSendDiscord()
                end,
            },
			separator1 = {
                type = "description",
                name = " ",
                order = 4,
                width = "full",
            },
            headerBuffPaladin = {
                type = "header",
                name = L["BuffPaladin"],
                order = 5,
            },
            buffPaladinBlessingSanctuary = {
                type = "select",
                name = L["OP_BuffPaladinBlessingSanctuary"],
                desc = L["TT_BuffPaladinBlessingSanctuary"],
                order = 6,
                values = function() return RaidRules:GetRaidMemberValues("PALADIN") end,
                get = function() return self.db.profile.buffPaladinBlessingSanctuary end,
                set = function(info, value) self.db.profile.buffPaladinBlessingSanctuary = value end,
            },
            buffPaladinBlessingKings = {
                type = "select",
                name = L["OP_BuffPaladinBlessingKings"],
                desc = L["TT_BuffPaladinBlessingKings"],
                order = 7,
                values = function() return RaidRules:GetRaidMemberValues("PALADIN") end,
                get = function() return self.db.profile.buffPaladinBlessingKings end,
                set = function(info, value) self.db.profile.buffPaladinBlessingKings = value end,
            },
            buffPaladinBlessingMight = {
                type = "select",
                name = L["OP_BuffPaladinBlessingMight"],
                desc = L["TT_BuffPaladinBlessingMight"],
                order = 8,
                values = function() return RaidRules:GetRaidMemberValues("PALADIN") end,
                get = function() return self.db.profile.buffPaladinBlessingMight end,
                set = function(info, value) self.db.profile.buffPaladinBlessingMight = value end,
            },
            buffPaladinBlessingWisdom = {
                type = "select",
                name = L["OP_BuffPaladinBlessingWisdom"],
                desc = L["TT_BuffPaladinBlessingWisdom"],
                order = 9,
                values = function() return RaidRules:GetRaidMemberValues("PALADIN") end,
                get = function() return self.db.profile.buffPaladinBlessingWisdom end,
                set = function(info, value) self.db.profile.buffPaladinBlessingWisdom = value end,
            },
            buffPaladinSpecific = {
                type = "select",
                name = L["OP_BuffPaladinBlessingSpecific"],
                desc = L["TT_BuffPaladinBlessingSpecific"],
                order = 10,
                values = function() return RaidRules:GetRaidMemberValues("PALADIN") end,
                get = function() return self.db.profile.buffPaladinSpecific end,
                set = function(info, value) self.db.profile.buffPaladinSpecific = value end,
            },
            launch_buffPaladin = {
                type = "execute",
                name = L["Launch"],
                order = 11,
                width = "half",
                func = function()
                    RaidRules:AttemptSendBuffPaladin()
                end,
            },
            separator2 = {
                type = "description",
                name = " ",
                order = 12,
                width = "full",
            },
            headerGeneralAnnouncement = {
                type = "header",
                name = L["GeneralAnnouncement"],
                order = 13,
            },
            descGeneralAnnouncement = {
                type = "description",
                name = L["DescGeneralAnnouncement"],
                order = 14,
                width = "full",
            },
            generalAnnouncement = {
                type = "input",
                name = "",
                desc = L["TT_GeneralAnnouncement"],
                order = 15,
                multiline = true,
                width = "full",
                get = function() return self.db.profile.generalAnnouncement end,
                set = function(info, value) self.db.profile.generalAnnouncement = value end,
            },
            launch_announcement = {
                type = "execute",
                name = L["LaunchAnnouncement"],
                order = 16,
                width = "default",
                func = function()
                    RaidRules:AttemptSendAnnouncement(self.db.profile.generalAnnouncement)
                end,
            },
            launch_timeToClean = {
                type = "execute",
                name = L["SendMessageToClear"],
                order = 17,
                width = "default",
                func = function()
                    RaidRules:AttemptSendTimeToClean()
                end,
            },
            launch_connectDiscord = {
                type = "execute",
                name = L["SendMessageConnectDiscord"],
                order = 18,
                width = "default",
                func = function()
                    RaidRules:AttemptSendConnectDiscord()
                end,
            },
        },
    }

    args.trial_crusader = {
        type = "group",
        name = L["TrialOfTheCrusader"],
        order = 20,
        childGroups = "tab",
        args = {
            tab_10n = {
                type = "group",
                name = "10N",
                order = 1,
                args = {
                    descTrialOfTheCrusader10n = {
                        type = "description",
                        name = L["RulesFor"] .. L["TrialOfTheCrusader"] .. " 10N",
                        order = 1,
                        width = "full",
                    },
                    ruleTrialOfTheCrusader10n = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleTrialOfTheCrusader10n end,
                        set = function(info, value) self.db.profile.ruleTrialOfTheCrusader10n = value end,
                    },
                    launch_ruleTrialOfTheCrusader10n = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleTrialOfTheCrusader10n, "10N")
                        end,
                    },
                },
            },
            tab_10h = {
                type = "group",
                name = "10H",
                order = 2,
                args = {
                    descTrialOfTheCrusader10h = {
                        type = "description",
                        name = L["RulesFor"] .. L["TrialOfTheCrusader"] .. " 10H",
                        order = 1,
                        width = "full",
                    },
                    ruleTrialOfTheCrusader10h = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleTrialOfTheCrusader10h end,
                        set = function(info, value) self.db.profile.ruleTrialOfTheCrusader10h = value end,
                    },
                    launch_ruleTrialOfTheCrusader10h = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleTrialOfTheCrusader10h, "10H")
                        end,
                    },
                },
            },
            tab_25n = {
                type = "group",
                name = "25N",
                order = 3,
                args = {
                    descTrialOfTheCrusader25n = {
                        type = "description",
                        name = L["RulesFor"] .. L["TrialOfTheCrusader"] .. " 25N",
                        order = 1,
                        width = "full",
                    },
                    ruleTrialOfTheCrusader25n = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleTrialOfTheCrusader25n end,
                        set = function(info, value) self.db.profile.ruleTrialOfTheCrusader25n = value end,
                    },
                    launch_ruleTrialOfTheCrusader25n = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleTrialOfTheCrusader25n, "25N")
                        end,
                    },
                },
            },
            tab_25h = {
                type = "group",
                name = "25H",
                order = 4,
                args = {
                    descTrialOfTheCrusader25h = {
                        type = "description",
                        name = L["RulesFor"] .. L["TrialOfTheCrusader"] .. " 25H",
                        order = 1,
                        width = "full",
                    },
                    ruleTrialOfTheCrusader25h = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleTrialOfTheCrusader25h end,
                        set = function(info, value) self.db.profile.ruleTrialOfTheCrusader25h = value end,
                    },
                    launch_ruleTrialOfTheCrusader25h = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleTrialOfTheCrusader25h, "25H")
                        end,
                    },
                },
            },
        },
    }

    args.archavon = {
        type = "group",
        name = L["VaultOfArchavon"],
        order = 30,
        childGroups = "tab",
        args = {
            tab_10 = {
                type = "group",
                name = "10",
                order = 1,
                args = {
                    descArchavon10 = {
                        type = "description",
                        name = L["RulesFor"] .. L["VaultOfArchavon"] .. " 10",
                        order = 1,
                        width = "full",
                    },
                    ruleArchavon10 = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleArchavon10 end,
                        set = function(info, value) self.db.profile.ruleArchavon10 = value end,
                    },
                    launch_ruleArchavon10 = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleArchavon10, "10")
                        end,
                    },
                },
            },
            tab_25 = {
                type = "group",
                name = "25",
                order = 2,
                args = {
                    descArchavon25 = {
                        type = "description",
                        name = L["RulesFor"] .. L["VaultOfArchavon"] .. " 25",
                        order = 1,
                        width = "full",
                    },
                    ruleArchavon25 = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleArchavon25 end,
                        set = function(info, value) self.db.profile.ruleArchavon25 = value end,
                    },
                    launch_ruleArchavon25 = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleArchavon25, "25")
                        end,
                    },
                },
            },
        },
    }

    args.icecrown = {
        type = "group",
        name = L["IcecrownCitadel"],
        order = 40,
        childGroups = "tab",
        args = {
            tab_10n = {
                type = "group",
                name = "10N",
                order = 1,
                args = {
                    descIcecrown10n = {
                        type = "description",
                        name = L["RulesFor"] .. L["IcecrownCitadel"] .. " 10N",
                        order = 1,
                        width = "full",
                    },
                    ruleIcecrown10n = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleIcecrown10n end,
                        set = function(info, value) self.db.profile.ruleIcecrown10n = value end,
                    },
                    launch_ruleIcecrown10n = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleIcecrown10n, "10N")
                        end,
                    },
                },
            },
            tab_10h = {
                type = "group",
                name = "10H",
                order = 2,
                args = {
                    descIcecrown10h = {
                        type = "description",
                        name = L["RulesFor"] .. L["IcecrownCitadel"] .. " 10H",
                        order = 1,
                        width = "full",
                    },
                    ruleIcecrown10h = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleIcecrown10h end,
                        set = function(info, value) self.db.profile.ruleIcecrown10h = value end,
                    },
                    launch_ruleIcecrown10h = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleIcecrown10h, "10H")
                        end,
                    },
                },
            },
            tab_25n = {
                type = "group",
                name = "25N",
                order = 3,
                args = {
                    descIcecrown25n = {
                        type = "description",
                        name = L["RulesFor"] .. L["IcecrownCitadel"] .. " 25N",
                        order = 1,
                        width = "full",
                    },
                    ruleIcecrown25n = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleIcecrown25n end,
                        set = function(info, value) self.db.profile.ruleIcecrown25n = value end,
                    },
                    launch_ruleIcecrown25n = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleIcecrown25n, "25N")
                        end,
                    },
                },
            },
            tab_25h = {
                type = "group",
                name = "25H",
                order = 4,
                args = {
                    descIcecrown25h = {
                        type = "description",
                        name = L["RulesFor"] .. L["IcecrownCitadel"] .. " 25H",
                        order = 1,
                        width = "full",
                    },
                    ruleIcecrown25h = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleIcecrown25h end,
                        set = function(info, value) self.db.profile.ruleIcecrown25h = value end,
                    },
                    launch_ruleIcecrown25h = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleIcecrown25h, "25H")
                        end,
                    },
                },
            },
        },
    }

    args.ruby_sanctum = {
        type = "group",
        name = L["TheRubySanctum"],
        order = 50,
        childGroups = "tab",
        args = {
            tab_10n = {
                type = "group",
                name = "10N",
                order = 1,
                args = {
                    descTheRubySanctum10n = {
                        type = "description",
                        name = L["RulesFor"] .. L["TheRubySanctum"] .. " 10N",
                        order = 1,
                        width = "full",
                    },
                    ruleTheRubySanctum10n = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleTheRubySanctum10n end,
                        set = function(info, value) self.db.profile.ruleTheRubySanctum10n = value end,
                    },
                    launch_ruleTheRubySanctum10n = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleTheRubySanctum10n, "10N")
                        end,
                    },
                },
            },
            tab_10h = {
                type = "group",
                name = "25N",
                order = 2,
                args = {
                    descTheRubySanctum25n = {
                        type = "description",
                        name = L["RulesFor"] .. L["TheRubySanctum"] .. " 25N",
                        order = 1,
                        width = "full",
                    },
                    ruleTheRubySanctum25n = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleTheRubySanctum25n end,
                        set = function(info, value) self.db.profile.ruleTheRubySanctum25n = value end,
                    },
                    launch_ruleTheRubySanctum25n = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleTheRubySanctum25n, "25N")
                        end,
                    },
                },
            },
            tab_25n = {
                type = "group",
                name = "25N",
                order = 3,
                args = {
                    descTheRubySanctum25n = {
                        type = "description",
                        name = L["RulesFor"] .. L["TheRubySanctum"] .. " 25N",
                        order = 1,
                        width = "full",
                    },
                    ruleTheRubySanctum25n = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleTheRubySanctum25n end,
                        set = function(info, value) self.db.profile.ruleTheRubySanctum25n = value end,
                    },
                    launch_ruleTheRubySanctum25n = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleTheRubySanctum25n, "25N")
                        end,
                    },
                },
            },
            tab_25h =  {
                type = "group",
                name = "25H",
                order = 4,
                args = {
                    descTheRubySanctum25h = {
                        type = "description",
                        name = L["RulesFor"] .. L["TheRubySanctum"] .. " 25H",
                        order = 1,
                        width = "full",
                    },
                    ruleTheRubySanctum25h = {
                        type = "input",
                        name = "",
                        desc = L["TT_Rules"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.ruleTheRubySanctum25h end,
                        set = function(info, value) self.db.profile.ruleTheRubySanctum25h = value end,
                    },
                    launch_ruleTheRubySanctum25h = {
                        type = "execute",
                        name = L["LaunchRules"],
                        order = 3,
                        width = "default",
                        func = function()
                            RaidRules:AttemptSendRules(self.db.profile.ruleTheRubySanctum25h, "25H")
                        end,
                    },
                },
            },
        },
    }

    return args
end

function RaidRules:HasRaidSendPermission()
    local inRaid = false
    if type(IsInRaid) == "function" then
        inRaid = IsInRaid()
    elseif type(UnitInRaid) == "function" then
        inRaid = UnitInRaid("player") or false
    elseif type(GetNumRaidMembers) == "function" then
        local n = GetNumRaidMembers()
        inRaid = (type(n) == "number" and n > 0) or false
    else
        inRaid = false
    end
    if not inRaid then
        return false
    end
    if IsRaidLeader() or IsRaidOfficer() then
        return true, "RAID_WARNING"
    else
        return true, "RAID"
    end
    return false
end

function RaidRules:SendMessageRaid(message, validateRaidWarning)
    local ok, typeMember = self:HasRaidSendPermission(validateRaidWarning)
    if not ok then
        printMessage("|cff00ff00[RaidRules]|r " .. L["NotRaid"])
    else
        if message and typeMember then
            if validateRaidWarning == false then
                SendChatMessage(message, typeMember)
            elseif typeMember == "RAID_WARNING" then
                SendChatMessage(message, typeMember)
            else
                printMessage("|cff00ff00[RaidRules]|r " .. L["NotRaidLeaderOrOfficer"])
            end
        end
    end
end

function RaidRules:AttemptSendDiscord()
    local link = ""
    if self.db and self.db.profile then
        link = self.db.profile.discord or ""
    end
    if not link or link == "" then
        printMessage("|cff00ff00[RaidRules]|r " .. L["NoDiscordConfigured"])
        return
    end
    self:SendMessageRaid(link, false)
end

function RaidRules:AttemptSendBuffPaladin()
    local buffPaladinBlessingKings = ""
    local buffPaladinBlessingMight = ""
    local buffPaladinBlessingSanctuary = ""
    local buffPaladinBlessingWisdom = ""
    local buffPaladinSpecific = ""
    if self.db and self.db.profile then
        buffPaladinBlessingKings = self.db.profile.buffPaladinBlessingKings or ""
        buffPaladinBlessingMight = self.db.profile.buffPaladinBlessingMight or ""
        buffPaladinBlessingSanctuary = self.db.profile.buffPaladinBlessingSanctuary or ""
        buffPaladinBlessingWisdom = self.db.profile.buffPaladinBlessingWisdom or ""
        buffPaladinSpecific = self.db.profile.buffPaladinSpecific or ""
    end
    if (not buffPaladinBlessingKings or buffPaladinBlessingKings == "")
        and (not buffPaladinBlessingMight or buffPaladinBlessingMight == "")
        and (not buffPaladinBlessingSanctuary or buffPaladinBlessingSanctuary == "")
        and (not buffPaladinBlessingWisdom or buffPaladinBlessingWisdom == "") 
        and (not buffPaladinSpecific or buffPaladinSpecific == "") then
        printMessage("|cff00ff00[RaidRules]|r " .. L["NoBuffPaladingured"])
        return
    end
    local buffPaladin = ""
    if buffPaladinBlessingSanctuary and buffPaladinBlessingSanctuary ~= ""  then
        buffPaladin = buffPaladin .. buffPaladinBlessingSanctuary .. " -> " .. L["OP_BuffPaladinBlessingSanctuary"]
    end
    if buffPaladinBlessingKings and buffPaladinBlessingKings ~= ""  then
        if buffPaladin ~= "" then
            buffPaladin =  buffPaladin .. " // "
        end
        buffPaladin = buffPaladin .. buffPaladinBlessingKings .. " -> " .. L["OP_BuffPaladinBlessingKings"]
    end
    if buffPaladinBlessingMight and buffPaladinBlessingMight ~= ""  then
        if buffPaladin ~= "" then
            buffPaladin =  buffPaladin .. " // "
        end
        buffPaladin = buffPaladin .. buffPaladinBlessingMight .. " -> " .. L["OP_BuffPaladinBlessingMight"]
    end
    if buffPaladinBlessingWisdom and buffPaladinBlessingWisdom ~= "" then
        if buffPaladin ~= "" then
            buffPaladin =  buffPaladin .. " // "
        end
        buffPaladin = buffPaladin .. buffPaladinBlessingWisdom .. " -> " .. L["OP_BuffPaladinBlessingWisdom"]
    end
    if buffPaladinSpecific and buffPaladinSpecific ~= "" then
        if buffPaladin ~= "" then
            buffPaladin =  buffPaladin .. " // "
        end
        buffPaladin = buffPaladin .. buffPaladinSpecific .. " -> " .. L["OP_BuffPaladinBlessingSpecific"]
    end
    self:SendMessageRaid(buffPaladin, false)
end

function RaidRules:GetRaidMemberValues(classFilter)
    local values = {}
    values[""] = L["NoneSelected"]
    
    local function addIfMatch(unitToken, name)
        if not name then return end
        local plainName = tostring(name):match("^[^-]+") or tostring(name)

        if not classFilter or classFilter == "" then
            values[plainName] = plainName
            return
        end
        
        if type(UnitClass) == "function" then
            local localizedClass, classFile = UnitClass(unitToken)
            if classFile and tostring(classFile):upper() == tostring(classFilter):upper() then
                values[plainName] = plainName
                return
            end
            if localizedClass and tostring(localizedClass):upper() == tostring(classFilter):upper() then
                values[plainName] = plainName
                return
            end
        end

        if type(GetRaidRosterInfo) == "function" then
            local n = (type(GetNumRaidMembers) == "function") and GetNumRaidMembers() or 0
            for i = 1, n do
                local ok, rName, rank, subgroup, level, classLocalized, classFile = pcall(function() return GetRaidRosterInfo(i) end)
                if ok and rName and tostring(rName):match("^[^-]+") == plainName then
                    if classFile and tostring(classFile):upper() == tostring(classFilter):upper() then
                        values[plainName] = plainName
                        return
                    end
                    if classLocalized and tostring(classLocalized):upper() == tostring(classFilter):upper() then
                        values[plainName] = plainName
                        return
                    end
                end
            end
        end
    end

    if type(GetNumRaidMembers) == "function" and GetNumRaidMembers() > 0 then
        local n = GetNumRaidMembers()
        for i = 1, n do
            local unitToken = "raid" .. i
            local name = nil
            if type(UnitName) == "function" then
                name = UnitName(unitToken)
            end
            if not name and type(GetRaidRosterInfo) == "function" then
                local ok, rName = pcall(function() return select(1, GetRaidRosterInfo(i)) end)
                if ok then name = rName end
            end
            addIfMatch(unitToken, name)
        end
        return values
    end

    return values
end

function RaidRules:SanitizeSavedRaidMembers()
    if not self.db or not self.db.profile then return end
    local currentValues = self:GetRaidMemberValues("PALADIN")
    if not currentValues then return end

    local changed = false
    for _, field in ipairs(PALADIN_BUFF_FIELDS) do
        local val = self.db.profile[field]
        if val and val ~= "" then
            if not currentValues[val] and self.db.profile[field] == val then
                self.db.profile[field] = ""
                changed = true
            end
        end
    end
    if changed then
        RaidRules:RefreshDialogIfOpen()
    end
end

function RaidRules:AttemptSendRules(text, mode)
    if not text or text == "" then
        printMessage("|cff00ff00[RaidRules]|r " .. L["NoAnnouncementConfigured"])
        return
    end
    local guildName = self.db.profile.guildName;
    if guildName then
        self:SendMessageRaid(guildName, true)
    end
    self:SendMessageRaid(L["RulesFor"] .. L["IcecrownCitadel"] .. " " .. mode, true)
    RaidRules:AttemptSendAnnouncement(text)
end

function RaidRules:AttemptSendAnnouncement(text)
    if not text or text == "" then
        printMessage("|cff00ff00[RaidRules]|r " .. L["NoAnnouncementConfigured"])
        return
    end

    text = text:gsub("\r\n", "\n"):gsub("\r", "\n")

    local lines = {}
    local pos = 1
    while true do
        local s, e = text:find("\n", pos, true)
        if not s then
            table.insert(lines, text:sub(pos))
            break
        end
        table.insert(lines, text:sub(pos, s - 1))
        pos = e + 1
    end
    
    local msgs = {}
    for _, line in ipairs(lines) do
        if not line:match("^%s*$") then
            if #line > 255 then
                line = line:sub(1, 255)
            end
            table.insert(msgs, line)
        end
    end

    local delayStep = 0.25
    if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
        for i, m in ipairs(msgs) do
            local d = delayStep * (i - 1)
            C_Timer.After(d, function()
                self:SendMessageRaid(m, true)
            end)
        end
    else
        for _, m in ipairs(msgs) do
            pcall(sendFunc, m)
        end
    end
end

function RaidRules:AttemptSendTimeToClean()
    self:SendMessageRaid(L["TimeToClean"], true)
end

function RaidRules:AttemptSendConnectDiscord()
    self:SendMessageRaid(L["ConnectDiscord"], true)
end

function printMessage(msg)
	if type(msg) ~= "string" then
		msg = tostring(msg)
	end
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage(msg)
	end
end
