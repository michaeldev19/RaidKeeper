local AceAddon = LibStub("AceAddon-3.0")
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)

local RaidPrep = AceAddon:NewAddon("RaidPrep", "AceConsole-3.0", "AceEvent-3.0")
_G.RaidPrep = RaidPrep

local L = AceLocale:GetLocale("RaidPrep")

local PLAYER_BUFFS_MAP = {
    PALADIN = {
        "blessingSanctuary",
        "blessingKings",
        "blessingMight",
        "blessingWisdom",
        "specific",
    },
    WARRIOR = {
        "battleShout",
        "commandingShout",
    },
    MAGE = {
        "player1",
        "player2",
        "player3",
    },
}

local function printMessage(msg)
	if type(msg) ~= "string" then
		msg = tostring(msg)
	end
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage(msg)
	end
end

local function plainName(name)
    if not name then return "" end
    return tostring(name):match("^[^-]+") or tostring(name)
end

local function normalizeKey(s)
    if not s then return "" end
    s = tostring(s):lower()
    s = s:gsub("[^%w]", "")
    return s
end

local function findClassTable(dbBuffs, classToken)
    if not dbBuffs or not classToken then return nil, nil end
    local targetNorm = normalizeKey(classToken)
    local directKey = classToken:lower()
    
    if dbBuffs[directKey] and type(dbBuffs[directKey]) == "table" then
        return directKey, dbBuffs[directKey]
    end

    for k, tbl in pairs(dbBuffs) do
        if type(tbl) == "table" then
            local kn = normalizeKey(k)
            if kn == targetNorm or kn:find(targetNorm, 1, true) or targetNorm:find(kn, 1, true) then
                return k, tbl
            end
        end
    end
    return nil, nil
end

function RaidPrep:GetDefault()
    local defaults = {
        profile = {
            guildName = "",
            messages = {
                singleLine = {},
                multiline = ""
            },
            buffs = {
                paladin = {
                    blessingSanctuary = "",
                    blessingKings = "",
                    blessingMight = "",
                    blessingWisdom = "",
                    specific = "",
                },
                warrior = {
                    battleShout = "",
                    commandingShout = "",
                },
                mage = {
                    focusMagicGroup = true,
                    focusMagicStairs = false,
                    player1 = "",
                    player2 = "",
                    player3 = "",
                },
            },
            search = {
                instance = "",
                instanceLevel = "",
                text1 = "",
                tanks = {},
                dps = {},
                healer = {},
                text2 = ""
            },
            classAliases = {},
            rules = {
                trialCrusader = {
                    r10n = nil,
                    r25n = nil,
                    r10h = nil,
                    r25h = nil,
                },
                archavon = {
                    r10 = nil,
                    r25 = nil,
                },
                icecrown = {
                    r10n = nil,
                    r25n = nil,
                    r10h = nil,
                    r25h = nil,
                },
                rubySanctum = {
                    r10n = nil,
                    r25n = nil,
                    r10h = nil,
                    r25h = nil,
                },
            },
        },
    }
    return defaults
end

function RaidPrep:GetMenu()
    local args = {}

    args.general = {
        type = "group",
        name = L["General"],
        order = 10,
        childGroups = "tab",
        args = {
            tab_messages = {
                type = "group",
                name = L["TabMessages"],
                order = 10,
                args = {
                    guildName = {
                        type = "input",
                        name = L["OP_GuildName"],
                        desc = L["TT_GuildName"],
                        order = 1,
                        width = "double",
                        get = function() return self.db.profile.guildName end,
                        set = function(info, value) self.db.profile.guildName = value end,
                    },
                    separator1 = {
                        type = "description",
                        name = " ",
                        order = 2,
                        width = "full",
                    },
                    headerMsgMultiLine = {
                        type = "header",
                        name = L["MsgMultiLine"],
                        order = 3,
                    },
                    descMsgMultiLine = {
                        type = "description",
                        name = L["DescMsgMultiLine"],
                        order = 4,
                        width = "full",
                    },
                    msgMultiLine = {
                        type = "input",
                        name = "",
                        desc = L["TT_MsgMultiLine"],
                        order = 5,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.messages.multiline end,
                        set = function(info, value) self.db.profile.messages.multiline = value end,
                    },
                    msgMultiLine_space = {
                        type = "description",
                        name = " ",
                        order = 6,
                        width = "default",
                    },
                    launch_msgMultiLine = {
                        type = "execute",
                        name = L["Launch"],
                        order = 7,
                        width = "default",
                        func = function()
                            RaidPrep:SendMsgMultiLine(self.db.profile.messages.multiline)
                        end,
                    },
                    separator2 = {
                        type = "description",
                        name = " ",
                        order = 8,
                        width = "full",
                    },
                    headerMsgSingleLine = {
                        type = "header",
                        name = L["MsgSingleLine"],
                        order = 9,
                    },
                    descMsgSingleLine = {
                        type = "description",
                        name = L["DescMsgSingleiLine"],
                        order = 10,
                        width = "full",
                    },
                },
            },
            tab_buffs = {
                type = "group",
                name = L["TabBuffs"],
                order = 20,
                args = {
                    headerBuffPaladin = {
                        type = "header",
                        name = L["BuffPaladin"],
                        order = 1,
                    },
                    buffPaladinBlessingSanctuary = {
                        type = "select",
                        name = L["OP_BuffPaladinBlessingSanctuary"],
                        desc = L["TT_BuffPaladinBlessingSanctuary"],
                        order = 2,
                        values = function() return RaidPrep:GetRaidMemberValues("PALADIN") end,
                        get = function() return self.db.profile.buffs.paladin.blessingSanctuary end,
                        set = function(info, value) self.db.profile.buffs.paladin.blessingSanctuary = value end,
                    },
                    buffPaladinBlessingKings = {
                        type = "select",
                        name = L["OP_BuffPaladinBlessingKings"],
                        desc = L["TT_BuffPaladinBlessingKings"],
                        order = 3,
                        values = function() return RaidPrep:GetRaidMemberValues("PALADIN") end,
                        get = function() return self.db.profile.buffs.paladin.blessingKings end,
                        set = function(info, value) self.db.profile.buffs.paladin.blessingKings = value end,
                    },
                    buffPaladinBlessingMight = {
                        type = "select",
                        name = L["OP_BuffPaladinBlessingMight"],
                        desc = L["TT_BuffPaladinBlessingMight"],
                        order = 4,
                        values = function() return RaidPrep:GetRaidMemberValues("PALADIN") end,
                        get = function() return self.db.profile.buffs.paladin.blessingMight end,
                        set = function(info, value) self.db.profile.buffs.paladin.blessingMight = value end,
                    },
                    buffPaladinBlessingWisdom = {
                        type = "select",
                        name = L["OP_BuffPaladinBlessingWisdom"],
                        desc = L["TT_BuffPaladinBlessingWisdom"],
                        order = 5,
                        values = function() return RaidPrep:GetRaidMemberValues("PALADIN") end,
                        get = function() return self.db.profile.buffs.paladin.blessingWisdom end,
                        set = function(info, value) self.db.profile.buffs.paladin.blessingWisdom = value end,
                    },
                    buffPaladinSpecific = {
                        type = "select",
                        name = L["OP_BuffPaladinBlessingSpecific"],
                        desc = L["TT_BuffPaladinBlessingSpecific"],
                        order = 6,
                        values = function() return RaidPrep:GetRaidMemberValues("PALADIN") end,
                        get = function() return self.db.profile.buffs.paladin.specific end,
                        set = function(info, value) self.db.profile.buffs.paladin.specific = value end,
                    },
                    launch_buffPaladin = {
                        type = "execute",
                        name = L["Launch"],
                        order = 7,
                        width = "half",
                        func = function()
                            RaidPrep:AttemptSendBuffPaladin()
                        end,
                    },
                    headerBuffWar = {
                        type = "header",
                        name = L["BuffWar"],
                        order = 8,
                    },
                    buffWarBattleShout = {
                        type = "select",
                        name = L["OP_BuffWarBattleShout"],
                        desc = L["TT_BuffWarBattleShout"],
                        order = 9,
                        values = function() return RaidPrep:GetRaidMemberValues("WARRIOR") end,
                        get = function() return self.db.profile.buffs.warrior.battleShout end,
                        set = function(info, value) self.db.profile.buffs.warrior.battleShout = value end,
                    },
                    buffWarCommandingShout = {
                        type = "select",
                        name = L["OP_BuffWarCommandingShout"],
                        desc = L["TT_BuffWarCommandingShout"],
                        order = 10,
                        values = function() return RaidPrep:GetRaidMemberValues("WARRIOR") end,
                        get = function() return self.db.profile.buffs.warrior.commandingShout end,
                        set = function(info, value) self.db.profile.buffs.warrior.commandingShout = value end,
                    },
                    launch_buffWar = {
                        type = "execute",
                        name = L["Launch"],
                        order = 11,
                        width = "half",
                        func = function()
                            RaidPrep:AttemptSendBuffWar()
                        end,
                    },
                    headerBuffMage = {
                        type = "header",
                        name = L["BuffMage"],
                        order = 12,
                    },
                    buffMageFocusMagicGroup = {
                        type = "toggle",
                        name = L["OP_BuffMageFocusMagicGroup"],
                        desc = L["TT_BuffMageFocusMagicGroup"],
                        get = function() return self.db.profile.buffs.mage.focusMagicGroup end,
                        set = function(info, value)
                            self.db.profile.buffs.mage.focusMagicGroup = value
                            self.db.profile.buffs.mage.focusMagicStairs = not value
                        end,
                        order = 13,
                    },
                    buffMageFocusMagicStairs = {
                        type = "toggle",
                        name = L["OP_BuffMageFocusMagicStairs"],
                        desc = L["TT_BuffMageFocusMagicStairs"],
                        get = function() return self.db.profile.buffs.mage.focusMagicStairs end,
                        set = function(info, value)
                            self.db.profile.buffs.mage.focusMagicStairs = value
                            self.db.profile.buffs.mage.focusMagicGroup = not value
                        end,
                        order = 14,
                    },
                    launch_buffMage = {
                        type = "execute",
                        name = L["Launch"],
                        order = 15,
                        width = "half",
                        func = function()
                            RaidPrep:AttemptSendBuffMage()
                        end,
                    },
                    buffMage1FocusMagic = {
                        type = "select",
                        name = L["OP_Mage"] .. ' 1',
                        order = 16,
                        values = function() return RaidPrep:GetRaidMemberValues("MAGE") end,
                        disabled = function(info)
                            return not self.db.profile.buffs.mage.focusMagicStairs
                        end,
                        get = function() return self.db.profile.buffs.mage.player1 end,
                        set = function(info, value) self.db.profile.buffs.mage.player1 = value end,
                    },
                    buffMage2FocusMagic = {
                        type = "select",
                        name = L["OP_Mage"] .. ' 2',
                        order = 17,
                        values = function() return RaidPrep:GetRaidMemberValues("MAGE") end,
                        disabled = function(info)
                            return not self.db.profile.buffs.mage.focusMagicStairs
                        end,
                        get = function() return self.db.profile.buffs.mage.player2 end,
                        set = function(info, value) self.db.profile.buffs.mage.player2 = value end,
                    },
                    buffMage3FocusMagic = {
                        type = "select",
                        name = L["OP_Mage"] .. ' 3',
                        order = 18,
                        values = function() return RaidPrep:GetRaidMemberValues("MAGE") end,
                        disabled = function(info)
                            return not self.db.profile.buffs.mage.focusMagicStairs
                        end,
                        get = function() return self.db.profile.buffs.mage.player3 end,
                        set = function(info, value) self.db.profile.buffs.mage.player3 = value end,
                    },
                },
            },
            tab_search = {
                type = "group",
                name = L["TabSearch"],
                order = 30,
                args = {
                    descMsgSearch = {
                        type = "description",
                        name = L["DescMsgSearch"],
                        order = 1,
                        width = "full",
                    },
                    searchInstance = {
                        type = "select",
                        name = L["OP_SearchInstance"],
                        desc = L["TT_SearchInstance"],
                        order = 2,
                        values = RaidPrep:GetInstance(),
                        get = function() return self.db.profile.search.instance end,
                        set = function(info, value)
                            self.db.profile.search.instance = value
                            self.db.profile.search.instanceLevel = ""
                            RaidPrep:RefreshDialogWithDelay()
                        end,
                    },
                    searchInstanceLevel = {
                        type = "select",
                        name = L["OP_SearchInstanceLevel"],
                        desc = L["TT_SearchInstanceLevel"],
                        order = 3,
                        values = RaidPrep:GetInstanceLevel(),
                        get = function() return self.db.profile.search.instanceLevel end,
                        set = function(info, value) self.db.profile.search.instanceLevel = value end,
                    },
                    searchText1 = {
                        type = "input",
                        name = L["OP_SearchText"],
                        desc = L["TT_SearchText"],
                        order = 4,
                        width = "full",
                        get = function() return self.db.profile.search.text1 end,
                        set = function(info, value) self.db.profile.search.text1 = value end,
                    },
                    rowTanks = {
                        type = "group",
                        inline = true,
                        name = "Tanks",
                        order = 5,
                        args = RaidPrep:BuildClassesToSearch("tanks", 1),
                    },
                    rowDps = {
                        type = "group",
                        inline = true,
                        name = "DPS",
                        order = 6,
                        args = RaidPrep:BuildClassesToSearch("dps", 1),
                    },
                    rowHealers = {
                        type = "group",
                        inline = true,
                        name = "Healers",
                        order = 7,
                        args = RaidPrep:BuildClassesToSearch("healer", 1),
                    },
                },
            },
            tab_classes = {
                type = "group",
                name = L["TabClassAliases"],
                order = 40,
                args = RaidPrep:BuildClassAliases()
            }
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTrialOfTheCrusader10n, "10N")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTrialOfTheCrusader10h, "10H")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTrialOfTheCrusader25n, "25N")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTrialOfTheCrusader25h, "25H")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleArchavon10, "10")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleArchavon25, "25")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleIcecrown10n, "10N")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleIcecrown10h, "10H")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleIcecrown25n, "25N")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleIcecrown25h, "25H")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTheRubySanctum10n, "10N")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTheRubySanctum25n, "25N")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTheRubySanctum25n, "25N")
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTheRubySanctum25h, "25H")
                        end,
                    },
                },
            },
        },
    }

    -- Single-line messages are added
    local dynamic = self:BuildSingleLineMessagesArgs(11)
    for k, v in pairs(dynamic) do
        args.general.args.tab_messages.args[k] = v
    end

    return args
end

function RaidPrep:AddSingleMessage(text)
    if not self.db or not self.db.profile then return end
    self.db.profile.messages = self.db.profile.messages or {}
    self.db.profile.messages.singleLine = self.db.profile.messages.singleLine or {}

    table.insert(self.db.profile.messages.singleLine, text or "")
    
    self:RegisterOptions()
    RaidPrep:RefreshDialogWithDelay()
end

function RaidPrep:RemoveSingleMessage(index)
    if not self.db or not self.db.profile or not index then return end
    local t = self.db.profile.messages and self.db.profile.messages.singleLine
    if not t or not t[index] then return end

    table.remove(t, index)

    self:RegisterOptions()
    RaidPrep:RefreshDialogWithDelay()
end

function RaidPrep:BuildSingleLineMessagesArgs(baseOrder)
    baseOrder = baseOrder or 100

    local args = {}
    local messages = {}
    if self.db and self.db.profile and self.db.profile.messages and type(self.db.profile.messages.singleLine) == "table" then
        messages = self.db.profile.messages.singleLine
    end

    local order = baseOrder
    for i = 1, #messages do
        local idx = i
        args["msgSingleLine" .. idx] = {
            type = "input",
            name = L["OP_MsgSingleLine"] .. " " .. idx,
            desc = L["TT_MsgSingleLine"],
            order = order,
            width = "double",
            get = function()
                if not RaidPrep.db or not RaidPrep.db.profile or not RaidPrep.db.profile.messages then return "" end
                local tbl = RaidPrep.db.profile.messages.singleLine
                return (tbl and tbl[idx]) and tostring(tbl[idx]) or ""
            end,
            set = function(info, value)
                if not RaidPrep.db or not RaidPrep.db.profile then return end
                RaidPrep.db.profile.messages = RaidPrep.db.profile.messages or {}
                RaidPrep.db.profile.messages.singleLine = RaidPrep.db.profile.messages.singleLine or {}
                RaidPrep.db.profile.messages.singleLine[idx] = value
            end,
        }
        order = order + 1

        args["launch_msgSingleLine" .. idx] = {
            type = "execute",
            name = L["Launch"],
            order = order,
            width = "half",
            func = function()
                local text = ""
                if RaidPrep.db and RaidPrep.db.profile and RaidPrep.db.profile.messages and RaidPrep.db.profile.messages.singleLine then
                    text = RaidPrep.db.profile.messages.singleLine[idx] or ""
                end
                RaidPrep:SendMsgSingleLine(text)
            end,
        }
        order = order + 1

        args["remove_msgSingleLine" .. idx] = {
            type = "execute",
            name = L["Remove"],
            order = order,
            width = "half",
            func = function()
                RaidPrep:RemoveSingleMessage(idx)
            end,
        }
        order = order + 1
    end

    args["msgSingleLine_separator1"] = {
        type = "description",
        name = " ",
        order = order,
        width = "full",
    }
    order = order + 1

    args["msgSingleLine_space"] = {
        type = "description",
        name = " ",
        order = order,
        width = "default",
    }
    order = order + 1

    args["add_msgSingleLine"] = {
        type = "execute",
        name = L["AddMessage"],
        order = order,
        width = "default",
        func = function()
            RaidPrep:AddSingleMessage("")
        end,
    }
    order = order + 1

    args["msgSingleLine_separator2"] = {
        type = "description",
        name = " ",
        order = order,
        width = "full",
    }
    order = order + 1

    return args
end

function RaidPrep:HasRaidSendPermission()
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
end

function RaidPrep:SendMessageRaid(message, validateRaidWarning)
    local ok, typeMember = self:HasRaidSendPermission()
    if not ok then
        printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
    else
        if message and typeMember then
            if validateRaidWarning == false then
                SendChatMessage(message, typeMember)
            elseif typeMember == "RAID_WARNING" then
                SendChatMessage(message, typeMember)
            else
                printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaidLeaderOrOfficer"])
            end
        end
    end
end

function RaidPrep:SendMsgSingleLine(text)
    if not text or text == "" then
        printMessage("|cff00ff00[RaidPrep]|r " .. L["SingleMessageConfigured"])
        return
    end
    if #text > 255 then
        text = text:sub(1, 255)
    end
    self:SendMessageRaid(text, false)
end

function RaidPrep:SendMsgMultiLine(text)
    if not text or text == "" then
        printMessage("|cff00ff00[RaidPrep]|r " .. L["NoAnnouncementConfigured"])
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
            self:SendMessageRaid(m, true)
        end
    end
end

function RaidPrep:AttemptSendBuffPaladin()
    local buffPaladinBlessingKings = ""
    local buffPaladinBlessingMight = ""
    local buffPaladinBlessingSanctuary = ""
    local buffPaladinBlessingWisdom = ""
    local buffPaladinSpecific = ""
    if self.db and self.db.profile then
        buffPaladinBlessingKings = self.db.profile.buffs.paladin.blessingKings or ""
        buffPaladinBlessingMight = self.db.profile.buffs.paladin.blessingMight or ""
        buffPaladinBlessingSanctuary = self.db.profile.buffs.paladin.blessingSanctuary or ""
        buffPaladinBlessingWisdom = self.db.profile.buffs.paladin.blessingWisdom or ""
        buffPaladinSpecific = self.db.profile.buffs.paladin.specific or ""
    end
    if (not buffPaladinBlessingKings or buffPaladinBlessingKings == "")
        and (not buffPaladinBlessingMight or buffPaladinBlessingMight == "")
        and (not buffPaladinBlessingSanctuary or buffPaladinBlessingSanctuary == "")
        and (not buffPaladinBlessingWisdom or buffPaladinBlessingWisdom == "") 
        and (not buffPaladinSpecific or buffPaladinSpecific == "") then
        printMessage("|cff00ff00[RaidPrep]|r " .. L["NoBuffPaladinConfigured"])
        return
    end
    local text = ""
    if buffPaladinBlessingSanctuary and buffPaladinBlessingSanctuary ~= ""  then
        text = text .. buffPaladinBlessingSanctuary .. " -> " .. L["OP_BuffPaladinBlessingSanctuary"]
    end
    if buffPaladinBlessingKings and buffPaladinBlessingKings ~= ""  then
        if text ~= "" then
            text =  text .. " // "
        end
        text = text .. buffPaladinBlessingKings .. " -> " .. L["OP_BuffPaladinBlessingKings"]
    end
    if buffPaladinBlessingMight and buffPaladinBlessingMight ~= ""  then
        if text ~= "" then
            text =  text .. " // "
        end
        text = text .. buffPaladinBlessingMight .. " -> " .. L["OP_BuffPaladinBlessingMight"]
    end
    if buffPaladinBlessingWisdom and buffPaladinBlessingWisdom ~= "" then
        if text ~= "" then
            text =  text .. " // "
        end
        text = text .. buffPaladinBlessingWisdom .. " -> " .. L["OP_BuffPaladinBlessingWisdom"]
    end
    if buffPaladinSpecific and buffPaladinSpecific ~= "" then
        if text ~= "" then
            text =  text .. " // "
        end
        text = text .. buffPaladinSpecific .. " -> " .. L["OP_BuffPaladinBlessingSpecific"]
    end
    text = L["BuffPaladin"] .. ": " .. text
    self:SendMessageRaid(text, false)
end

function RaidPrep:AttemptSendBuffWar()
    local buffWarBattleShout
    local buffWarCommandingShout
    if self.db and self.db.profile then
        buffWarBattleShout = self.db.profile.buffs.warrior.battleShout or ""
        buffWarCommandingShout = self.db.profile.buffs.warrior.commandingShout or ""
    end
    if (not buffWarBattleShout or buffWarBattleShout == "")
        and (not buffWarCommandingShout or buffWarCommandingShout == "") then
        printMessage("|cff00ff00[RaidPrep]|r " .. L["NoBuffWarConfigured"])
        return
    end
    local text = ""
    if buffWarBattleShout and buffWarBattleShout ~= ""  then
        text = text .. buffWarBattleShout .. " -> " .. L["OP_BuffWarBattleShout"]
    end
    if buffWarCommandingShout and buffWarCommandingShout ~= ""  then
        if text ~= "" then
            text =  text .. " // "
        end
        text = text .. buffWarCommandingShout .. " -> " .. L["OP_BuffWarCommandingShout"]
    end
    text = L["BuffWar"] .. ": " .. text
    self:SendMessageRaid(text, false)
end

function RaidPrep:AttemptSendBuffMage()
    local focusMagicGroup
    local focusMagicStairs
    local player1
    local player2
    local player3
    if self.db and self.db.profile then
        focusMagicGroup = self.db.profile.buffs.mage.focusMagicGroup or false
        focusMagicStairs = self.db.profile.buffs.mage.focusMagicStairs or false
        player1 = self.db.profile.buffs.mage.player1 or ""
        player2 = self.db.profile.buffs.mage.player2 or ""
        player3 = self.db.profile.buffs.mage.player3 or ""
    end
    if focusMagicStairs == true
        and ((not player1 or player1 == "")
        or (not player2 or player2 == "")
        or (not player3 or player3 == "")) then
        printMessage("|cff00ff00[RaidPrep]|r " .. L["NoBuffMageConfigured"])
        return
    end
    local text = ""
    if focusMagicGroup == true then
        text = L["MsgBuffMageFocusMagicGroup"]
    end
    if focusMagicStairs == true then
        text = text .. player1 .. " -> "
        text = text .. player2 .. " -> "
        text = text .. player3 .. " -> "
        text = text .. player1
    end
    text = L["BuffMage"] .. ": " .. text
    self:SendMessageRaid(text, false)
end

function RaidPrep:GetRaidMemberValues(classFilter)
    local values = {}
    values[""] = L["NoneSelected"]
    
    local function addIfMatch(unitToken, name)
        if not name then return end
        local plain = plainName(name)

        if not classFilter or classFilter == "" then
            values[plain] = plain
            return
        end
        
        if type(UnitClass) == "function" then
            local localizedClass, classFile = UnitClass(unitToken)
            if classFile and tostring(classFile):upper() == tostring(classFilter):upper() then
                values[plain] = plain
                return
            end
            if localizedClass and tostring(localizedClass):upper() == tostring(classFilter):upper() then
                values[plain] = plain
                return
            end
        end

        if type(GetRaidRosterInfo) == "function" then
            local n = (type(GetNumRaidMembers) == "function") and GetNumRaidMembers() or 0
            for i = 1, n do
                local ok, rName, rank, subgroup, level, classLocalized, classFile = pcall(function() return GetRaidRosterInfo(i) end)
                if ok and rName and tostring(rName):match("^[^-]+") == plain then
                    if classFile and tostring(classFile):upper() == tostring(classFilter):upper() then
                        values[plain] = plain
                        return
                    end
                    if classLocalized and tostring(classLocalized):upper() == tostring(classFilter):upper() then
                        values[plain] = plain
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

function RaidPrep:SanitizeSavedRaidMembers()
    if not self.db or not self.db.profile then return end
    if not self.db.profile.buffs then return end

    local changed = false

    for classToken, fields in pairs(PLAYER_BUFFS_MAP) do
        local currentValues = {}
        local ok, vals = pcall(function() return self:GetRaidMemberValues(classToken) end)
        if ok and type(vals) == "table" then
            for k, _ in pairs(vals) do
                currentValues[tostring(k)] = true
            end
        end

        local dbKey, classTable = findClassTable(self.db.profile.buffs, classToken)
        if classTable and type(classTable) == "table" then
            for _, field in ipairs(fields) do
                local val = classTable[field]
                if val and val ~= "" then
                    local plain = plainName(val)
                    if not currentValues[plain] then
                        classTable[field] = ""
                        changed = true
                    end
                end
            end
        end
    end

    if changed then
        pcall(function() self:RefreshDialogIfOpen() end)
    end
end

function RaidPrep:SendMsgRules(text, mode)
    if not text or text == "" then
        printMessage("|cff00ff00[RaidPrep]|r " .. L["NoAnnouncementConfigured"])
        return
    end
    local guildName = self.db.profile.guildName;
    if guildName then
        self:SendMessageRaid(guildName, true)
    end
    self:SendMessageRaid(L["RulesFor"] .. L["IcecrownCitadel"] .. " " .. mode, true)
    RaidPrep:SendMsgMultiLine(text)
end

function RaidPrep:GetInstance()
    local values = {}
    values[""] = L["NoneSelected"]
    values["trialOfTheCrusader"] = L["TrialOfTheCrusader"]
    values["vaultOfArchavon"] = L["VaultOfArchavon"]
    values["icecrownCitadel"] = L["IcecrownCitadel"]
    values["theRubySanctum"] = L["TheRubySanctum"]
    return values
end

function RaidPrep:GetInstanceLevel()
    local values = {}
    values[""] = L["NoneSelected"]
    if self.db and self.db.profile and self.db.profile.search then
        if self.db.profile.search.instance == "vaultOfArchavon" then
            values["l10"] = "10"
            values["l25"] = "25"
        elseif self.db.profile.search.instance and self.db.profile.search.instance ~= "" then
            values["l10n"] = "10N"
            values["l25n"] = "25N"
            values["l10h"] = "10H"
            values["l25h"] = "25H"
        end
    end
    return values
end

function RaidPrep:GetRoleClassList(role)
    local MAP = {
        tanks = {
            { key = "paladin", label = "Paladín" },
            { key = "deathknight", label = "Caballero de la muerte" },
            { key = "warrior", label = "Guerrero" },
            { key = "druid_feral_tank", label = "Druida" },
        },
        dps = {
            { key = "paladin_retribution", label = "Paladín" },
            { key = "deathknight_frost", label = "Caballero de la muerte (Escarcha)" },
            { key = "deathknight_unholy", label = "Caballero de la muerte (Profano)" },
            { key = "warrior", label = "Guerrero" },
            { key = "rogue", label = "Pícaro" },
            { key = "druid_feral", label = "Druida Feral" },
            { key = "shaman_enhancement", label = "Chamán (Mejora)" },
            { key = "mage", label = "Mago" },
            { key = "warlock_affliction", label = "Brujo (Aflicción)" },
            { key = "warlock_demonology", label = "Brujo (Demonología)" },
            { key = "priest", label = "Sacerdote" },
            { key = "hunter", label = "Cazador" },
            { key = "druid_balance", label = "Druida (Equilibrio)" },
            { key = "shaman_elemental", label = "Chamán (Elemental)" },
        },
        healer = {
            { key = "shaman", label = "Chamán" },
            { key = "druid", label = "Druida" },
            { key = "priest_discipline", label = "Sacerdote (Disciplina)" },
            { key = "priest_holy", label = "Sacerdote (Sagrado)" },
            { key = "paladin", label = "Paladín" },
        },
    }

    return MAP[role] or {}
end

function RaidPrep:BuildClassesToSearch(role, baseOrder)
    baseOrder = baseOrder or 1
    local classes = self:GetRoleClassList(role)
    local args = {}
    local order = baseOrder

    for i, info in ipairs(classes) do
        local key = info.key
        local label = info.label or key

        args[key] = {
            type = "toggle",
            name = label,
            order = order,
            width = "default",
            get = function()
                if not RaidPrep.db or not RaidPrep.db.profile then return false end
                local s = RaidPrep.db.profile.search
                if not s or not s[role] then return false end
                local v = s[role][key]
                return (v == true)
            end,
            set = function(info, value)
                if not RaidPrep.db then return end
                RaidPrep.db.profile = RaidPrep.db.profile or {}
                RaidPrep.db.profile.search = RaidPrep.db.profile.search or {}
                RaidPrep.db.profile.search[role] = RaidPrep.db.profile.search[role] or {}
                RaidPrep.db.profile.search[role][key] = value and true or false
            end,
        }

        order = order + 1
    end

    return args
end

function RaidPrep:BuildClassAliases()
    local classes = {
        { key = "paladin",                  label = "Paladín" },
        { key = "paladin_retribution",      label = "Paladín Reprensión" },
        { key = "deathknight",              label = "Caballero de la muerte" },
        { key = "deathknight_frost",        label = "Caballero de la muerte Escarcha" },
        { key = "deathknight_unholy",       label = "Caballero de la muerte Profano" },
        { key = "warrior",                  label = "Guerrero" },
        { key = "rogue",                    label = "Pícaro" },
        { key = "druid",                    label = "Druida" },
        { key = "druid_feral_tank",         label = "Druida Feral tanque" },
        { key = "druid_feral",              label = "Druida Feral" },
        { key = "druid_balance",            label = "Druida Equilibrio" },
        { key = "shaman",                   label = "Chamán" },
        { key = "shaman_enhancement",       label = "Chamán Mejora" },
        { key = "shaman_elemental",         label = "Chamán Elemental" },
        { key = "mage",                     label = "Mago" },
        { key = "warlock_affliction",       label = "Brujo Aflicción" },
        { key = "warlock_demonology",       label = "Brujo Demonología" },
        { key = "priest",                   label = "Sacerdote" },
        { key = "priest_holy",              label = "Sacerdote Sagrado" },
        { key = "priest_discipline",        label = "Sacerdote Disciplina" },
        { key = "hunter",                   label = "Cazador" },
    }

    local args = {}
    local order = 1

    args["aliases_description"] = {
        type = "description",
        name = L["DescClassAlias"],
        order = order,
        width = "full",
    }
    order = order + 1

    for _, info in ipairs(classes) do
        local k = info.key
        local label = info.label or k

        args[k] = {
            type = "input",
            name = label,
            desc = L and L["TT_ClassAlias"],
            order = order,
            width = "default",
            get = function()
                if not RaidPrep.db or not RaidPrep.db.profile then return "" end
                local s = RaidPrep.db.profile
                if not s then return "" end
                s.classAliases = s.classAliases or {}
                return s.classAliases[k] or ""
            end,
            set = function(info, value)
                if not RaidPrep.db then return end
                RaidPrep.db.profile = RaidPrep.db.profile or {}
                RaidPrep.db.profile.classAliases = RaidPrep.db.profile.classAliases or {}
                RaidPrep.db.profile.classAliases[k] = tostring(value or "")
            end,
        }

        order = order + 1
    end

    args["aliases_separator1"] = {
        type = "description",
        name = " ",
        order = order,
        width = "full",
    }
    order = order + 1

    args["aliases_space"] = {
        type = "description",
        name = " ",
        order = order,
        width = "default",
    }
    order = order + 1

    -- Botón opcional para restaurar defaults (vaciar todos los aliases)
    args["reset_aliases"] = {
        type = "execute",
        name = L["OP_ResetAliases"],
        desc = L["TT_ResetAliases"],
        order = order,
        width = "default",
        func = function()
            if not RaidPrep.db or not RaidPrep.db.profile then return end
            RaidPrep.db.profile.classAliases = {}
            if type(RaidPrep.RefreshDialogIfOpen) == "function" then
                pcall(function() RaidPrep:RefreshDialogIfOpen() end)
            end
        end,
    }
    order = order + 1

    args["aliases_separator2"] = {
        type = "description",
        name = " ",
        order = order,
        width = "full",
    }
    order = order + 1

    return args
end
