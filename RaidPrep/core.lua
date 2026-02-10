local AceAddon = LibStub("AceAddon-3.0")
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)

local RaidPrep = AceAddon:NewAddon("RaidPrep", "AceConsole-3.0", "AceEvent-3.0", "AceTimer-3.0")
_G.RaidPrep = RaidPrep

local L = AceLocale:GetLocale("RaidPrep")

RaidPrep.lastRaidDifficultyTime = 0
RaidPrep.lastRaidDifficultyId = Utils.getRaidDifficultyKeyById(nil, 1)
RaidPrep.automaticAnnouncementTimer = nil

-- Function that initializes the database
function RaidPrep:GetDefault()
    local defaults = {
        profile = {
            guildName = "",
            raid = {
                instance = "",
                instanceLevel = "",
                loot = "",
                mainTank = "",
                offTank = "",
                pullTimer = 10,
                breakTimer = 1,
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
                message = "",
                text1 = "",
                text2 = "",
                uppercase = false,
                countMembers = false,
                channels = {},
                interval = 30,
                duration = 1,
                tank = {},
                dps = {},
                healer = {},
            },
            classAliases = {
                tank = {},
                dps = {},
                healer = {},
            },
            messages = {
                singleLine = {},
                multiline = ""
            },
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

-- Function that builds the main menu
function RaidPrep:GetMenu()

    RaidPrep:UpdateRaidDifficultyFromGame(nil)
    RaidPrep:UpdateLootTypeFromGame()

    local args = {}

    args.raidControl = {
        type = "group",
        name = L["Option1"],
        order = 10,
        childGroups = "tab",
        args = {
            tab_raid = {
                type = "group",
                name = L["Tab1Option1"],
                order = 10,
                args = {
                    row1 = {
                        type = "group",
                        inline = true,
                        name = L["Raid"],
                        order = 10,
                        args = {
                            instance = {
                                type = "select",
                                name = L["OP_RaidInstance"],
                                desc = L["TT_RaidInstance"],
                                order = 1,
                                values = Utils.getInstances(),
                                get = function() return self.db.profile.raid.instance end,
                                set = function(info, value)
                                    self.db.profile.raid.instance = value
                                    self.db.profile.raid.instanceLevel = nil
                                    RaidPrep:UpdateMsgPlayersToSearch()
                                    RaidPrep:UpdateRaidDifficultyFromGame(value)
                                    RaidPrep:RefreshDialogWithDelay("raidControl", "tab_raid")
                                end,
                            },
                            instanceLevel = {
                                type = "select",
                                name = L["OP_RaidInstanceLevel"],
                                desc = L["TT_RaidInstanceLevel"],
                                order = 2,
                                values = RaidPrep:GetInstanceLevel(),
                                disabled = function(info)
                                    return not self.db.profile.raid.instance or self.db.profile.raid.instance == ""
                                end,
                                get = function() return self.db.profile.raid.instanceLevel end,
                                set = function(info, value)
                                    self.db.profile.raid.instanceLevel = value
                                    RaidPrep:UpdateMsgPlayersToSearch()
                                    RaidPrep:SetRaidDifficulty()
                                    RaidPrep:UpdateRaidDifficultyFromGame(nil)
                                end,
                            },
                            launch_convertToRaid = {
                                type = "execute",
                                name = L["OP_ConvertToRaid"],
                                order = 3,
                                width = "default",
                                func = function()
                                    RaidPrep:ConvertToRaid()
                                end,
                            },
                            loot = {
                                type = "select",
                                name = L["OP_LootType"],
                                desc = L["TT_LootType"],
                                order = 4,
                                values = function() return Utils.getLootType() end,
                                get = function() return self.db.profile.raid.loot end,
                                set = function(info, value)
                                    self.db.profile.raid.loot = value
                                    RaidPrep:ChangeLoot()
                                end,
                            },
                        },
                    },
                    row2 = {
                        type = "group",
                        inline = true,
                        name = L["Pull"],
                        order = 20,
                        args = {
                            pullTimer = {
                                type = "range",
                                name = L["OP_Pull"],
                                desc = L["TT_Pull"],
                                order = 1,
                                width = "default",
                                min = 5,
                                max = 120,
                                step = 5,
                                get = function() return self.db.profile.raid.pullTimer or 10 end,
                                set = function(info, value)
                                    self.db.profile.raid.pullTimer = value
                                end,
                            },
                            launch_pull = {
                                type = "execute",
                                name = L["Start"],
                                order = 2,
                                width = "default",
                                func = function()
                                    RaidPrep:SendPullOrBreak("pull", self.db.profile.raid.pullTimer)
                                end,
                            },
                            space1 = {
                                type = "description",
                                name = " ",
                                order = 3,
                                width = "default",
                            },
                            breakTimer = {
                                type = "range",
                                name = L["OP_Break"],
                                desc = L["TT_Break"],
                                order = 4,
                                width = "default",
                                min = 1,
                                max = 30,
                                step = 1,
                                get = function() return self.db.profile.raid.breakTimer or 1 end,
                                set = function(info, value)
                                    self.db.profile.raid.breakTimer = value
                                end,
                            },
                            launch_break = {
                                type = "execute",
                                name = L["Start"],
                                order = 5,
                                width = "default",
                                func = function()
                                    RaidPrep:SendPullOrBreak("break", self.db.profile.raid.breakTimer)
                                end,
                            },
                            space2 = {
                                type = "description",
                                name = " ",
                                order = 6,
                                width = "default",
                            },
                            launch_pull1 = {
                                type = "execute",
                                name = L["StartPull20"],
                                order = 7,
                                width = "half",
                                func = function()
                                    RaidPrep:SendPullOrBreak("pull", 20)
                                end,
                            },
                            launch_pull2 = {
                                type = "execute",
                                name = L["StartPull30"],
                                order = 8,
                                width = "half",
                                func = function()
                                    RaidPrep:SendPullOrBreak("pull", 30)
                                end,
                            },
                            launch_pull3 = {
                                type = "execute",
                                name = L["StartPull40"],
                                order = 9,
                                width = "half",
                                func = function()
                                    RaidPrep:SendPullOrBreak("pull", 40)
                                end,
                            },
                            launch_pull4 = {
                                type = "execute",
                                name = L["StartPull50"],
                                order = 10,
                                width = "half",
                                func = function()
                                    RaidPrep:SendPullOrBreak("pull", 50)
                                end,
                            },
                            launch_pull5 = {
                                type = "execute",
                                name = L["StartPull60"],
                                order = 11,
                                width = "half",
                                func = function()
                                    RaidPrep:SendPullOrBreak("pull", 60)
                                end,
                            },
                            launch_pull6 = {
                                type = "execute",
                                name = L["StartPull70"],
                                order = 12,
                                width = "half",
                                func = function()
                                    RaidPrep:SendPullOrBreak("pull", 70)
                                end,
                            },
                        },
                    },
                },
            },
            tab_announcements = {
                type = "group",
                name = L["Tab2Option1"],
                order = 20,
                args = {
                    row1 = {
                        type = "group",
                        inline = true,
                        name = "Tanks",
                        order = 10,
                        args = {
                            mainTank = {
                                type = "select",
                                name = L["OP_Main"],
                                desc = L["TT_Main"],
                                order = 1,
                                values = function() return RaidPrep:GetTankClassesRaidMembers() end,
                                get = function() return self.db.profile.raid.mainTank end,
                                set = function(info, value) self.db.profile.raid.mainTank = value end,
                            },
                            offTank = {
                                type = "select",
                                name = L["OP_Off"],
                                desc = L["TT_Off"],
                                order = 2,
                                values = function() return RaidPrep:GetTankClassesRaidMembers() end,
                                get = function() return self.db.profile.raid.offTank end,
                                set = function(info, value) self.db.profile.raid.offTank = value end,
                            },
                            launch_tanks = {
                                type = "execute",
                                name = L["Launch"],
                                order = 3,
                                width = "half",
                                func = function()
                                    RaidPrep:SendTankAnnouncement()
                                end,
                            },
                        },
                    },
                    row2 = {
                        type = "group",
                        inline = true,
                        name = L["BuffPaladin"],
                        order = 20,
                        args = {
                            buffPaladinBlessingSanctuary = {
                                type = "select",
                                name = L["OP_BuffPaladinBlessingSanctuary"],
                                desc = L["TT_BuffPaladinBlessingSanctuary"],
                                order = 1,
                                values = function() return RaidPrep:GetRaidMemberValues("PALADIN") end,
                                get = function() return self.db.profile.buffs.paladin.blessingSanctuary end,
                                set = function(info, value) self.db.profile.buffs.paladin.blessingSanctuary = value end,
                            },
                            buffPaladinBlessingKings = {
                                type = "select",
                                name = L["OP_BuffPaladinBlessingKings"],
                                desc = L["TT_BuffPaladinBlessingKings"],
                                order = 2,
                                values = function() return RaidPrep:GetRaidMemberValues("PALADIN") end,
                                get = function() return self.db.profile.buffs.paladin.blessingKings end,
                                set = function(info, value) self.db.profile.buffs.paladin.blessingKings = value end,
                            },
                            buffPaladinBlessingMight = {
                                type = "select",
                                name = L["OP_BuffPaladinBlessingMight"],
                                desc = L["TT_BuffPaladinBlessingMight"],
                                order = 3,
                                values = function() return RaidPrep:GetRaidMemberValues("PALADIN") end,
                                get = function() return self.db.profile.buffs.paladin.blessingMight end,
                                set = function(info, value) self.db.profile.buffs.paladin.blessingMight = value end,
                            },
                            buffPaladinBlessingWisdom = {
                                type = "select",
                                name = L["OP_BuffPaladinBlessingWisdom"],
                                desc = L["TT_BuffPaladinBlessingWisdom"],
                                order = 4,
                                values = function() return RaidPrep:GetRaidMemberValues("PALADIN") end,
                                get = function() return self.db.profile.buffs.paladin.blessingWisdom end,
                                set = function(info, value) self.db.profile.buffs.paladin.blessingWisdom = value end,
                            },
                            buffPaladinSpecific = {
                                type = "select",
                                name = L["OP_BuffPaladinBlessingSpecific"],
                                desc = L["TT_BuffPaladinBlessingSpecific"],
                                order = 5,
                                values = function() return RaidPrep:GetRaidMemberValues("PALADIN") end,
                                get = function() return self.db.profile.buffs.paladin.specific end,
                                set = function(info, value) self.db.profile.buffs.paladin.specific = value end,
                            },
                            launch_buffPaladin = {
                                type = "execute",
                                name = L["Launch"],
                                order = 6,
                                width = "half",
                                func = function()
                                    RaidPrep:SendBuffPaladin()
                                end,
                            },
                        },
                    },
                    row3 = {
                        type = "group",
                        inline = true,
                        name = L["BuffWar"],
                        order = 30,
                        args = {
                            buffWarBattleShout = {
                                type = "select",
                                name = L["OP_BuffWarBattleShout"],
                                desc = L["TT_BuffWarBattleShout"],
                                order = 1,
                                values = function() return RaidPrep:GetRaidMemberValues("WARRIOR") end,
                                get = function() return self.db.profile.buffs.warrior.battleShout end,
                                set = function(info, value) self.db.profile.buffs.warrior.battleShout = value end,
                            },
                            buffWarCommandingShout = {
                                type = "select",
                                name = L["OP_BuffWarCommandingShout"],
                                desc = L["TT_BuffWarCommandingShout"],
                                order = 2,
                                values = function() return RaidPrep:GetRaidMemberValues("WARRIOR") end,
                                get = function() return self.db.profile.buffs.warrior.commandingShout end,
                                set = function(info, value) self.db.profile.buffs.warrior.commandingShout = value end,
                            },
                            launch_buffWar = {
                                type = "execute",
                                name = L["Launch"],
                                order = 3,
                                width = "half",
                                func = function()
                                    RaidPrep:SendBuffWar()
                                end,
                            },
                        },
                    },
                    row4 = {
                        type = "group",
                        inline = true,
                        name = L["BuffMage"],
                        order = 40,
                        args = {
                            buffMageFocusMagicGroup = {
                                type = "toggle",
                                name = L["OP_BuffMageFocusMagicGroup"],
                                desc = L["TT_BuffMageFocusMagicGroup"],
                                get = function() return self.db.profile.buffs.mage.focusMagicGroup end,
                                set = function(info, value)
                                    self.db.profile.buffs.mage.focusMagicGroup = value
                                    self.db.profile.buffs.mage.focusMagicStairs = not value
                                end,
                                order = 1,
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
                                order = 2,
                            },
                            launch_buffMage = {
                                type = "execute",
                                name = L["Launch"],
                                order = 3,
                                width = "half",
                                func = function()
                                    RaidPrep:SendBuffMage()
                                end,
                            },
                            buffMage1FocusMagic = {
                                type = "select",
                                name = L["OP_Mage"] .. ' 1',
                                order = 4,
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
                                order = 5,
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
                                order = 6,
                                values = function() return RaidPrep:GetRaidMemberValues("MAGE") end,
                                disabled = function(info)
                                    return not self.db.profile.buffs.mage.focusMagicStairs
                                end,
                                get = function() return self.db.profile.buffs.mage.player3 end,
                                set = function(info, value) self.db.profile.buffs.mage.player3 = value end,
                            },
                        },
                    },
                },
            },
            tab_search = {
                type = "group",
                name = L["Tab3Option1"],
                order = 30,
                args = RaidPrep:BuildTabPlayersToSearch()
            },
            tab_classAliases = {
                type = "group",
                name = L["Tab4Option1"],
                order = 40,
                args = RaidPrep:BuildTabClassAliases()
            },
        },
    }

    args.general = {
        type = "group",
        name = L["Option2"],
        order = 20,
        childGroups = "tab",
        args = {
            tab_msgSingleline = {
                type = "group",
                name = L["Tab1Option2"],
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
                    separator = {
                        type = "description",
                        name = " ",
                        order = 2,
                        width = "full",
                    },
                    headerMsgSingleLine = {
                        type = "header",
                        name = L["Tab1Option2"],
                        order = 3,
                    },
                    descMsgSingleLine = {
                        type = "description",
                        name = L["DescMsgSingleLine"],
                        order = 4,
                        width = "full",
                    },
                },
            },
            tab_msgMultiline = {
                type = "group",
                name = L["Tab2Option2"],
                order = 20,
                args = {
                    descMsgMultiLine = {
                        type = "description",
                        name = L["DescMsgMultiLine"],
                        order = 1,
                        width = "full",
                    },
                    msgMultiLine = {
                        type = "input",
                        name = "",
                        desc = L["TT_AddMessage"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.messages.multiline end,
                        set = function(info, value) self.db.profile.messages.multiline = value end,
                    },
                    bottonSpace = {
                        type = "description",
                        name = " ",
                        order = 3,
                        width = "default",
                    },
                    launch_msgMultiLine = {
                        type = "execute",
                        name = L["Launch"],
                        order = 4,
                        width = "default",
                        func = function()
                            RaidPrep:SendMsgMultiLine(self.db.profile.messages.multiline)
                        end,
                    },
                    separator = {
                        type = "description",
                        name = " ",
                        order = 5,
                        width = "full",
                    },
                },
            },
        },
    }

    args.trial_crusader = {
        type = "group",
        name = L["trialOfTheCrusader"],
        order = 30,
        childGroups = "tab",
        args = {
            tab_10n = {
                type = "group",
                name = "10N",
                order = 1,
                args = {
                    descTrialOfTheCrusader10n = {
                        type = "description",
                        name = L["RulesFor"] .. L["trialOfTheCrusader"] .. " 10N",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTrialOfTheCrusader10n)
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
                        name = L["RulesFor"] .. L["trialOfTheCrusader"] .. " 10H",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTrialOfTheCrusader10h)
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
                        name = L["RulesFor"] .. L["trialOfTheCrusader"] .. " 25N",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTrialOfTheCrusader25n)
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
                        name = L["RulesFor"] .. L["trialOfTheCrusader"] .. " 25H",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTrialOfTheCrusader25h)
                        end,
                    },
                },
            },
        },
    }

    args.archavon = {
        type = "group",
        name = L["vaultOfArchavon"],
        order = 40,
        childGroups = "tab",
        args = {
            tab_10 = {
                type = "group",
                name = "10",
                order = 1,
                args = {
                    descArchavon10 = {
                        type = "description",
                        name = L["RulesFor"] .. L["vaultOfArchavon"] .. " 10",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleArchavon10)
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
                        name = L["RulesFor"] .. L["vaultOfArchavon"] .. " 25",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleArchavon25)
                        end,
                    },
                },
            },
        },
    }

    args.icecrown = {
        type = "group",
        name = L["icecrownCitadel"],
        order = 50,
        childGroups = "tab",
        args = {
            tab_10n = {
                type = "group",
                name = "10N",
                order = 1,
                args = {
                    descIcecrown10n = {
                        type = "description",
                        name = L["RulesFor"] .. L["icecrownCitadel"] .. " 10N",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleIcecrown10n)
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
                        name = L["RulesFor"] .. L["icecrownCitadel"] .. " 10H",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleIcecrown10h)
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
                        name = L["RulesFor"] .. L["icecrownCitadel"] .. " 25N",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleIcecrown25n)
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
                        name = L["RulesFor"] .. L["icecrownCitadel"] .. " 25H",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleIcecrown25h)
                        end,
                    },
                },
            },
        },
    }

    args.ruby_sanctum = {
        type = "group",
        name = L["theRubySanctum"],
        order = 60,
        childGroups = "tab",
        args = {
            tab_10n = {
                type = "group",
                name = "10N",
                order = 1,
                args = {
                    descTheRubySanctum10n = {
                        type = "description",
                        name = L["RulesFor"] .. L["theRubySanctum"] .. " 10N",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTheRubySanctum10n)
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
                        name = L["RulesFor"] .. L["theRubySanctum"] .. " 25N",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTheRubySanctum25n)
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
                        name = L["RulesFor"] .. L["theRubySanctum"] .. " 25N",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTheRubySanctum25n)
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
                        name = L["RulesFor"] .. L["theRubySanctum"] .. " 25H",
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
                            RaidPrep:SendMsgRules(self.db.profile.ruleTheRubySanctum25h)
                        end,
                    },
                },
            },
        },
    }

    -- Single-line messages are added
    local dynamicMsg = self:BuildSingleLineMessagesArgs(5)
    for key, value in pairs(dynamicMsg) do
        args.general.args.tab_msgSingleline.args[key] = value
    end

    return args
end

-- Function that validates whether the player is in an band, and whether they are the leader, officer, or member of that instance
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
        return false, nil, nil
    end
    if IsRaidLeader() then
        return true, "LEADER", "RAID_WARNING"
    elseif IsRaidOfficer() then
        return true, "OFFICER", "RAID_WARNING"
    else
        return true, "MEMBER", "RAID"
    end
end

-- Function that get the levels of the instances 
function RaidPrep:GetInstanceLevel()
    local values, order = Utils.buildInstanceLevel(self.db.profile.raid.instance)
    local instanceLevel = {}
    for _, item in ipairs(order) do
        instanceLevel[item.key] = item.value
    end
    return instanceLevel
end

-- Function that sets the difficulty of the raid
function RaidPrep:SetRaidDifficulty()
    if not self.db.profile.raid.instance or self.db.profile.raid.instance == "" then
        return
    end
    if not self.db.profile.raid.instanceLevel or self.db.profile.raid.instanceLevel == "" then
        return
    end
    
    local instance = self.db.profile.raid.instance
    local instanceLevel = self.db.profile.raid.instanceLevel

    local currentTime = GetTime()
    if currentTime - self.lastRaidDifficultyTime < 60 then
        local remainingTime = 60 - (currentTime - self.lastRaidDifficultyTime)
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. string.format(L["InvalidChangeRaidDifficulty"], remainingTime))
        return
    end

    local isInRaid, memberType, _ = self:HasRaidSendPermission()

    if not isInRaid then
        SetRaidDifficulty(Utils.getRaidDifficultyIdByKey(instance, instanceLevel))
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. string.format(L["RaidDifficultyChanged"]) .. Utils.getRaidDifficultyLabelIdByKey(instance, instanceLevel) .. ".")
        return
    end
    
    if memberType == "LEADER" then
        SetRaidDifficulty(Utils.getRaidDifficultyIdByKey(instance, instanceLevel))
        self.lastRaidDifficultyTime = currentTime
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. string.format(L["RaidDifficultyChanged"]) .. Utils.getRaidDifficultyLabelIdByKey(instance, instanceLevel) .. ".")
    else
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaidLeader"])
    end
end

-- Function that updates the difficulty of the raid in the add-on if it is changed in the game
function RaidPrep:UpdateRaidDifficultyFromGame(instance)
    if self.db.profile.raid.instanceLevel and self.db.profile.raid.instanceLevel ~= "" then
        self.lastRaidDifficultyId = self.db.profile.raid.instanceLevel
    else
        self.lastRaidDifficultyId = Utils.getRaidDifficultyKeyById(nil, 1)
    end

    local difficulty = Utils.getRaidDifficultyKeyById(nil, GetRaidDifficulty())
    if self.lastRaidDifficultyId ~= difficulty then
        self.db.profile.raid.instanceLevel = difficulty
    end

    if instance and instance == "vaultOfArchavon" then
        if difficulty == Utils.getRaidDifficultyKeyById(nil, 3) then
            self.db.profile.raid.instanceLevel = Utils.getRaidDifficultyKeyById("vaultOfArchavon", 1)
        elseif difficulty == Utils.getRaidDifficultyKeyById(nil, 4) then
            self.db.profile.raid.instanceLevel = Utils.getRaidDifficultyKeyById("vaultOfArchavon", 2)
        end
    end
end

-- Function that updates the raid difficulty when the message corresponding to the raid difficulty change that has been made in the game is detected in the chat
function RaidPrep:UpdateRaidDifficulty(event, ...)
    if event == "CHAT_MSG_SYSTEM" then
        local systemMessage = ...
        
        local raid10Normal = format(ERR_RAID_DIFFICULTY_CHANGED_S, RAID_DIFFICULTY1)
        local raid25Normal = format(ERR_RAID_DIFFICULTY_CHANGED_S, RAID_DIFFICULTY2)
        local raid10Heroic = format(ERR_RAID_DIFFICULTY_CHANGED_S, RAID_DIFFICULTY3)
        local raid25Heroic = format(ERR_RAID_DIFFICULTY_CHANGED_S, RAID_DIFFICULTY4)

        if systemMessage == raid10Normal or
            systemMessage == raid25Normal or
            systemMessage == raid10Heroic or
            systemMessage == raid25Heroic then
            RaidPrep:UpdateRaidDifficultyFromGame()
            RaidPrep:UpdateMsgPlayersToSearch()
            RaidPrep:RefreshDialogIfOpen()
        end
    end
end

-- Function that converts a group into a band
function RaidPrep:ConvertToRaid()
    if GetNumPartyMembers() == 0 then
        Utils.printMessage("|cff00ff00[RaidPrep]|r No estás en un grupo. No se puede convertir en banda.")
        return
    end
    
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if isInRaid then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["YouAreInRaid"])
        return
    end

    if IsPartyLeader() then
        ConvertToRaid()
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["GroupConvertedToARaid"])
    else
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaidLeader"])
    end
end

-- Function that changes the loot type.
function RaidPrep:ChangeLoot()
    if not self.db or not self.db.profile or not self.db.profile.raid then return end

    local isInRaid, memberType, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
        return
    end

    local currentLoot = self.db.profile.raid.loot or "master"
    
    if memberType == "LEADER" then
        if currentLoot == "master" then
            SetLootMethod(currentLoot, UnitName("player"))
        else
            SetLootMethod(currentLoot)
        end 

        local lootypes = Utils.getLootType()
        Utils.printMessage("|cff00ff00[RaidPrep]|r ".. L["LootChangedTo"] .. lootypes[currentLoot])
    else
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaidLeader"])
    end
end

-- Function that updates the loot type in the add-on if it is changed in the game
function RaidPrep:UpdateLootTypeFromGame()
    if not self.db or not self.db.profile or not self.db.profile.raid then return end

    local isInRaid, memberType, _ = self:HasRaidSendPermission()

    if not isInRaid then return end
    
    local lootMethod, masterLooterPlayer = GetLootMethod()
    local validLootTypes = Utils.getLootType()

    if not validLootTypes[lootMethod] then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["LootNotSupported"] .. tostring(lootMethod))
        return
    end

    local currentGameLoot = lootMethod
    local currentDbLoot = self.db.profile.raid.loot or ""
    if currentDbLoot ~= currentGameLoot then
        self.db.profile.raid.loot = currentGameLoot
        RaidPrep:RefreshDialogIfOpen()
    end
end

-- Function that sends a message to the band chat, validates it in a raid, and if it has permissions
function RaidPrep:SendMessageRaid(message, validateIsRaidLeaderOrOfficer)
    local _, memberType, chatType = self:HasRaidSendPermission()

    if message and memberType and chatType then
        if validateIsRaidLeaderOrOfficer == false then
            SendChatMessage(message, chatType)
        else
            if memberType == "LEADER" or memberType == "OFFICER" then
                SendChatMessage(message, chatType)
            else
                Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaidLeaderOrOfficer"])
            end
        end
    end
end

-- Function that sends the pull or break timer message to the band chat, validates it in a raid, and if it has permissions
function RaidPrep:SendPullOrBreak(type, time)
    if type == "pull" and not time then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["PullTimerNotSet"])
        return
    elseif type == "break" and not time then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["BreakTimerNotSet"])
        return
    end

    local isInRaid, memberType, _ = self:HasRaidSendPermission()
    if not isInRaid then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
        return
    end
    if memberType == "LEADER" or memberType == "OFFICER" then
        local editBox = ChatFrameEditBox or ChatFrame1EditBox or DEFAULT_CHAT_FRAME.editBox
        if editBox then
            if type == "pull" then
                editBox:SetText("/pull " .. time)
            elseif type == "break" then
                editBox:SetText("/break " .. time)
            end
            ChatEdit_SendText(editBox, 0)
        end
    else
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaidLeaderOrOfficer"])
    end
end

-- Function that sends to band chat the buffs paladins should cast
function RaidPrep:SendBuffPaladin()
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
        return
    end

    local buffPaladinBlessingKings = ""
    local buffPaladinBlessingMight = ""
    local buffPaladinBlessingSanctuary = ""
    local buffPaladinBlessingWisdom = ""
    local buffPaladinSpecific = ""
    if self.db and self.db.profile and self.db.profile.buffs and self.db.profile.buffs.paladin then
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
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NoBuffPaladinConfigured"])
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

-- Function that sends to band chat the buffs warriors should cast
function RaidPrep:SendBuffWar()
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
        return
    end

    local buffWarBattleShout
    local buffWarCommandingShout
    if self.db and self.db.profile and self.db.profile.buffs and self.db.profile.buffs.warrior then
        buffWarBattleShout = self.db.profile.buffs.warrior.battleShout or ""
        buffWarCommandingShout = self.db.profile.buffs.warrior.commandingShout or ""
    end

    if (not buffWarBattleShout or buffWarBattleShout == "")
        and (not buffWarCommandingShout or buffWarCommandingShout == "") then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NoBuffWarConfigured"])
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

-- Function that sends to the band chat how wizards should focus
function RaidPrep:SendBuffMage()
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
        return
    end

    local focusMagicGroup
    local focusMagicStairs
    local player1
    local player2
    local player3
    if self.db and self.db.profile and self.db.profile.buffs and self.db.profile.buffs.mage then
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
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NoBuffMageConfigured"])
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

-- Function that returns the players in the band who can be tanks
function RaidPrep:GetTankClassesRaidMembers()
    local tankClasses = Utils.getTankClasses()
    local values = {}
    values[""] = L["NoneSelected"]

    for _, class in ipairs(tankClasses) do
        local classMembers = self:GetRaidMemberValues(class)
        for name, value in pairs(classMembers) do
            values[name] = value
        end
    end

    return values
end

-- Function that sends a message to the band chat announcing the tanks
function RaidPrep:SendTankAnnouncement()
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
        return
    end

    local mainTank
    local offTank
    if self.db and self.db.profile and self.db.profile.raid then
        mainTank = self.db.profile.raid.mainTank or ""
        offTank = self.db.profile.raid.offTank or ""
    end
    
    if (not mainTank or mainTank == "")
        and (not offTank or offTank == "") then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NoTanksConfigured"])
        return
    end
    
    local ICONS = {
        ["square"] = "{rt6}",
        ["circle"] = "{rt2}",
    }

    local text = ""
    if mainTank and mainTank ~= ""  then
        text = text .. "MT -> " .. ICONS.square .. " " .. mainTank
        self:MarkRaidMember(mainTank, 6)
    end
    if offTank and offTank ~= ""  then
        if text ~= "" then
            text =  text .. " // "
        end
        text = text .. "OT -> " .. ICONS.circle .. " " .. offTank
        self:MarkRaidMember(offTank, 2)
    end
    text = "Tanks: " .. text

    self:SendMessageRaid(text, false)
end

-- Function that marks with a band target icon, receives the player's name and the icon ID
function RaidPrep:MarkRaidMember(playerName, iconId)
    local isInRaid, memberType, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
        return
    end

    if memberType == "LEADER" or memberType == "OFFICER" then
        local numGroupMembers = GetNumRaidMembers()
        for i = 1, (numGroupMembers or 0) do
            local unit = "raid" .. i
            local name = UnitName(unit)
            if name and name == playerName then
                SetRaidTarget(unit, iconId) -- Aplica el ícono al jugador
                return
            end
        end
    else
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaidLeaderOrOfficer"])
    end
end

-- Function that obtains raid members filtered by class
function RaidPrep:GetRaidMemberValues(classFilter)
    local values = {}
    values[""] = L["NoneSelected"]
    
    local function addIfMatch(unitToken, name)
        if not name then return end
        local plain = Utils.plainName(name)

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

-- Function that removes selected players from the database when they leave the raid
function RaidPrep:SanitizeSavedRaidMembers()
    if not self.db or not self.db.profile then return end
    if not self.db.profile.buffs then return end

    local changed = false

    -- Get the list of current players in the raid
    local currentValues = {}
    for classToken, _ in pairs(Utils.getPlayerBuffs()) do
        local ok, vals = pcall(function() return self:GetRaidMemberValues(classToken) end)
        if ok and type(vals) == "table" then
            for k, _ in pairs(vals) do
                currentValues[tostring(k)] = true
            end
        end
    end

    -- Update the `buffs` table by removing players who are no longer in the raid
    for classToken, fields in pairs(Utils.getPlayerBuffs()) do
        local dbKey, classTable = Utils.findClassTable(self.db.profile.buffs, classToken)
        if classTable and type(classTable) == "table" then
            for _, field in ipairs(fields) do
                local val = classTable[field]
                if val and val ~= "" then
                    local playerName = Utils.plainName(val)
                    if not currentValues[playerName] then
                        classTable[field] = ""
                        changed = true
                    end
                end
            end
        end
    end

    -- Get the tank class players
    local tankMembers = self:GetTankClassesRaidMembers()

    -- Check and clean ‘mainTank’ and ‘offTank’
    if self.db.profile.raid then
        local mainTank = self.db.profile.raid.mainTank
        if mainTank and mainTank ~= "" then
            local playerName = Utils.plainName(mainTank)
            if not tankMembers[playerName] then
                self.db.profile.raid.mainTank = ""
                changed = true
            end
        end

        local offTank = self.db.profile.raid.offTank
        if offTank and offTank ~= "" then
            local playerName = Utils.plainName(offTank)
            if not tankMembers[playerName] then
                self.db.profile.raid.offTank = ""
                changed = true
            end
        end
    end

    if changed then
        pcall(function() self:RefreshDialogIfOpen() end)
    end
end

-- Function that build the search players tab
function RaidPrep:BuildTabPlayersToSearch()
    local args = {}
    local order = 1

    args["descMsg"] = {
        type = "description",
        name = L["DescMsgSearch"],
        order = order,
        width = "full",
    }
    order = order + 1

    args["space1"] = {
        type = "description",
        name = " ",
        order = order,
        width = "full",
    }
    order = order + 1

    args["row1"] = {
        type = "group",
        inline = true,
        name = L["PreviewMessage"],
        order = order,
        args = {
            message = {
                type = "description",
                name = function ()
                    return RaidPrep.db.profile.search.message or ""
                end,
                order = 1,
                width = "full",
            },
            space2 = {
                type = "description",
                name = " ",
                order = order,
                width = "full",
            },
            charCount = {
                type = "description",
                name = function()
                    local maxCharacters = 255
                    local currentMessage = RaidPrep.db.profile.search.message or ""
                    local remainingCharacters = maxCharacters - #currentMessage -- Calcula los caracteres restantes
                    if remainingCharacters >= 0 then
                        return L["CharacteresRemaining"] .. remainingCharacters
                    else
                        return L["ExceededCharacterLimit"] .. math.abs(remainingCharacters) .. L["Characters"]
                    end
                end,
                fontSize = "small",
                order = 3,
                width = "full",
            }
        },
    }
    order = order + 1

    args["uppercaseMessage"] = {
        type = "toggle",
        name = L["OP_UppercaseMessage"],
        desc = L["TT_UppercaseMessage"],
        order = order,
        width = "default",
        get = function() return RaidPrep.db.profile.search.uppercase end,
        set = function(info, value)
            RaidPrep.db.profile.search.uppercase = value
            RaidPrep:UpdateMsgPlayersToSearch()
        end,
    }
    order = order + 1

    args["countMembersMessage"] = {
        type = "toggle",
        name = L["OP_CountMembersMessage"],
        desc = L["TT_CountMembersMessage"],
        order = order,
        width = "default",
        get = function() return RaidPrep.db.profile.search.countMembers end,
        set = function(info, value)
            RaidPrep.db.profile.search.countMembers = value
            RaidPrep:UpdateMsgPlayersToSearch()
        end,
    }
    order = order + 1

    args["copyMessage"] = {
        type = "execute",
        name = L["OP_CopyMessage"],
        desc = L["TT_CopyMessage"],
        order = order,
        width = "default",
        func = function()
            if not RaidPrep.db or not RaidPrep.db.profile or not RaidPrep.db.profile.search then return end
            local message = RaidPrep.db.profile.search.message or ""
            Utils.copyToClipboard(message)
        end,
    }
    order = order + 1

    args["space3"] = {
        type = "description",
        name = " ",
        order = order,
        width = "full",
    }
    order = order + 1

    args["row2"] = {
        type = "group",
        inline = true,
        name = "Anunciar Mensaje",
        order = order,
        args = RaidPrep:BuildAnnounceMessage()
    }
    order = order + 1

    args["space4"] = {
        type = "description",
        name = " ",
        order = order,
        width = "full",
    }
    order = order + 1

    args["row3"] = {
        type = "group",
        inline = true,
        name = L["ComposeMessage"],
        order = order,
        args = RaidPrep:BuildComposeMessage()
    }

    return args
end

-- Function that builds the compose message section
function RaidPrep:BuildComposeMessage()
    local roles = { "tank", "dps", "healer" }
    local args = {}
    local order = 1
    for _, role in ipairs(roles) do
        local roleName = ''
        if role == "dps" then
            roleName = Utils.normalizeText(role, "upper")
        else
            roleName = Utils.normalizeText(role, "capitalize")
        end
        
        args["row" .. roleName] = {
            type = "group",
            inline = true,
            name = roleName,
            order = order,
            args = {},
        }

        local roleOrder = 1
        for _, info in ipairs(Utils.getRoleClassList(role)) do
            local key = info.key
            local label = info.label or key

            args["row" .. roleName].args[key] = {
                type = "toggle",
                name = label,
                order = roleOrder,
                width = "default",
                get = function()
                    if not RaidPrep.db or not RaidPrep.db.profile then return false end
                    local s = RaidPrep.db.profile.search
                    if not s or not s[role] then return false end
                    return s[role][key] == true
                end,
                set = function(info, value)
                    if not RaidPrep.db then return end
                    RaidPrep.db.profile = RaidPrep.db.profile or {}
                    RaidPrep.db.profile.search = RaidPrep.db.profile.search or {}
                    RaidPrep.db.profile.search[role] = RaidPrep.db.profile.search[role] or {}
                    RaidPrep.db.profile.search[role][key] = value and true or false
                    RaidPrep:UpdateMsgPlayersToSearch()
                end,
            }
            roleOrder = roleOrder + 1
        end

        order = order + 1
    end

    args["text1"] = {
        type = "input",
        name = L["OP_SearchText1"],
        desc = L["TT_SearchText1"],
        order = order,
        width = "default",
        get = function() return self.db.profile.search.text1 end,
        set = function(info, value)
            self.db.profile.search.text1 = value
            RaidPrep:UpdateMsgPlayersToSearch()
        end,
    }
    order = order + 1

    args["text2"] = {
        type = "input",
        name = L["OP_SearchText2"],
        desc = L["TT_SearchText2"],
        order = order,
        width = "double",
        get = function() return self.db.profile.search.text2 end,
        set = function(info, value)
            self.db.profile.search.text2 = value
            RaidPrep:UpdateMsgPlayersToSearch()
        end,
    }
    order = order + 1

    args["space"] = {
        type = "description",
        name = " ",
        order = order,
        width = "default",
    }
    order = order + 1

    args["cleanMessage"] = {
        type = "execute",
        name = L["OP_ResetMessage"],
        desc = L["TT_ResetMessage"],
        order = order,
        width = "default",
        func = function()
            if not RaidPrep.db or not RaidPrep.db.profile or not RaidPrep.db.profile.search then return end
            local roles = { "tank", "dps", "healer" }
            for _, role in ipairs(roles) do
                if RaidPrep.db.profile.search[role] then
                    for key, value in pairs(RaidPrep.db.profile.search[role]) do
                        RaidPrep.db.profile.search[role][key] = false
                    end
                end
            end
            RaidPrep.db.profile.search.text1 = ""
            RaidPrep.db.profile.search.text2 = ""
            RaidPrep:UpdateMsgPlayersToSearch()
        end,
    }
    order = order + 1

    return args
end

-- Function that builds the announce message section
function RaidPrep:BuildAnnounceMessage()
    local args = {}
    local order = 1

    args["row1"] = {
        type = "group",
        inline = true,
        name = L["Channels"],
        order = order,
        args = {},
    }
    order = order + 1

    local channels = { GetChannelList() }
    for i = 1, #channels, 2 do
        local channelID = channels[i]
        local channelName = channels[i+1]

        args["row1"].args["channel_"..channelID] = {
            type = "toggle",
            name = channelName,
            desc = L["TT_Channels"] .. channelName,
            order = order,
            get = function(info)
                return self.db.profile.search.channels[tostring(channelID)] 
            end,
            set = function(info, value)
                self.db.profile.search.channels[tostring(channelID)] = value 
            end,
        }

        order = order + 1
    end

    args["row1"].args["guild_channel"] = {
        type = "toggle",
        name = L["OP_GuildChannel"],
        desc = L["TT_GuildChannel"],
        order = order,
        get = function(info) 
            return self.db.profile.search.channels["guild"] 
        end,
        set = function(info, value) 
            self.db.profile.search.channels["guild"] = value 
        end,
    }
    order = order + 1

    args["row1"].args["yell_channel"] = {
        type = "toggle",
        name = L["OP_YellChannel"],
        desc = L["TT_YellChannel"],
        order = order,
        get = function(info) 
            return self.db.profile.search.channels["yell"] 
        end,
        set = function(info, value) 
            self.db.profile.search.channels["yell"] = value 
        end,
    }
    order = order + 1

    args["interval"] = {
        type = "range",
        name = L["OP_Interval"],
        desc = L["TT_Interval"],
        order = order,
        width = "default",
        min = 10,
        max = 120,
        step = 10,
        get = function() return self.db.profile.search.interval or 30 end,
        set = function(info, value)
            self.db.profile.search.interval = value
        end,
    }
    order = order + 1

    args["duration"] = {
        type = "range",
        name = L["OP_Duration"],
        desc = L["TT_Duration"],
        order = order,
        width = "default",
        min = 1,
        max = 10,
        step = 1,
        get = function() return self.db.profile.search.duration or 1 end,
        set = function(info, value)
            self.db.profile.search.duration = value
        end,
    }
    order = order + 1

    args["startAnnouncement"] = {
        type = "execute",
        name = function()
            if self.automaticAnnouncementTimer then
                return L["Stop"]
            else
                return L["Start"]
            end
        end,
        desc = function()
            if self.automaticAnnouncementTimer then
                return L["TT_Stop"]
            else
                return L["TT_Start"]
            end
        end,
        order = order,
        width = "default",
        func = function()
            if self.automaticAnnouncementTimer then
                RaidPrep:StopAutomaticAnnouncements()
            else
                RaidPrep:StartAutomaticAnnouncements()
            end
        end,
    }
    order = order + 1

    return args
end

-- Function that starts the automatic announcements, sends the message to the selected channels every X seconds for Y minutes
function RaidPrep:StartAutomaticAnnouncements()
    if not self.db or not self.db.profile or not self.db.profile.search then return end

    if self.automaticAnnouncementTimer then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["AnnouncementAlreadyInProgress"])
        return
    end

    local interval = self.db.profile.search.interval or 30
    local duration = self.db.profile.search.duration or 1

    local totalTime = duration * 60
    local elapsedTime = 0

    Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["AnnouncementStarted"])

    local function sendAnnouncement()
        local message = self.db.profile.search.message or ""
        for channel, enabled in pairs(self.db.profile.search.channels) do
            if enabled then
                if channel == "guild" then
                    SendChatMessage(message, "GUILD")
                elseif channel == "yell" then
                    SendChatMessage(message, "YELL")
                else
                    local channelID = tonumber(channel)
                    if channelID then
                        SendChatMessage(message, "CHANNEL", nil, channelID)
                    end
                end
            end
        end
    end

    sendAnnouncement()
    elapsedTime = elapsedTime + interval

    self.automaticAnnouncementTimer = self:ScheduleRepeatingTimer(function()
        if elapsedTime >= totalTime then
            Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["AnnouncementFinished"])
            self:CancelTimer(self.automaticAnnouncementTimer)
            self.automaticAnnouncementTimer = nil
            LibStub("AceConfigRegistry-3.0"):NotifyChange("RaidPrep")
            return
        end

        sendAnnouncement()
        elapsedTime = elapsedTime + interval
    end, interval)

    LibStub("AceConfigRegistry-3.0"):NotifyChange("RaidPrep")
end

-- Function that stops the automatic announcements
function RaidPrep:StopAutomaticAnnouncements()
    if self.automaticAnnouncementTimer then
        self:CancelTimer(self.automaticAnnouncementTimer)
        self.automaticAnnouncementTimer = nil
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["AnnouncementStopped"])
        LibStub("AceConfigRegistry-3.0"):NotifyChange("RaidPrep")
    end
end

-- Function that listens to channel notices to update the channels list in case of changes
function RaidPrep:OnChannelNotice(event, msg, channelName)
    self:RegisterOptions()
    RaidPrep:RefreshDialogWithDelay("raidControl", "tab_search")
end

-- Function that updates the message to search for players
function RaidPrep:UpdateMsgPlayersToSearch()
    if not self.db or not self.db.profile or not self.db.profile.search then return end

    local finalMessage = L["Assembly"]
    if self.db.profile.raid.instance then
        finalMessage = finalMessage .. " " .. Utils.getInstanceValueByKey(self.db.profile.raid.instance)
    end
    if self.db.profile.raid.instance and self.db.profile.raid.instanceLevel then
        finalMessage = finalMessage .. " " .. Utils.getRaidDifficultyValueIdByKey(self.db.profile.raid.instance, self.db.profile.raid.instanceLevel)
    end

    if self.db.profile.search.text1 and self.db.profile.search.text1 ~= "" then
        finalMessage = finalMessage .. " " .. self.db.profile.search.text1
    end

    local roles = { "tank", "dps", "healer" }
    local roleMessages = {}
    for _, role in ipairs(roles) do
        local roleClasses = Utils.getRoleClassList(role)
        local classList = {}
        for _, classInfo in ipairs(roleClasses) do
            local key = classInfo.key
            if self.db.profile.search[role] and self.db.profile.search[role][key] then
                local alias = self.db.profile.classAliases and self.db.profile.classAliases[key] or nil
                table.insert(classList, alias or classInfo.label)
            end
        end
        if #classList > 0 then
            table.insert(roleMessages, ", " .. role .. " ( " .. table.concat(classList, " - ") .. " )")
        end
    end

    if #roleMessages > 0 then
        finalMessage = finalMessage .. L["Need"]
        finalMessage = finalMessage .. table.concat(roleMessages, "")
    end

    if self.db.profile.search.text2 and self.db.profile.search.text2 ~= "" then
        finalMessage = finalMessage .. " - " .. self.db.profile.search.text2
    end

    if self.db.profile.search.uppercase == true then
        finalMessage = Utils.normalizeText(finalMessage, "upper")
    end

    if self.db.profile.search.countMembers == true then
        local numMembers, maxMembers = self:GetRaidMembersCount()
        finalMessage = finalMessage .. " (" .. numMembers .. "/" .. maxMembers .. ")"
    end

    self.db.profile.search.message = finalMessage
end

function RaidPrep:GetRaidMembersCount()
    local count = 0
    local maxSize = 0
    if type(GetNumRaidMembers) == "function" and GetNumRaidMembers() > 0
        and type(GetRaidRosterInfo) == "function"
        and type(GetRaidDifficulty) == "function" then

        local numRaidMembers = GetNumRaidMembers()
        local difficulty = GetRaidDifficulty()
        if difficulty == 1 or difficulty == 3 then
            maxSize = 10
        elseif difficulty == 2 or difficulty == 4 then
            maxSize = 25
        else
            if numRaidMembers <= 10 then
                maxSize = 10
            else
                maxSize = 25
            end
        end

        for i = 1, numRaidMembers do
            local name, rank, subgroup = GetRaidRosterInfo(i)
            if maxSize == 10 then
                if subgroup and subgroup >= 1 and subgroup <= 2 then
                    count = count + 1
                end
            else
                if subgroup and subgroup >= 1 and subgroup <= 5 then
                    count = count + 1
                end
            end
        end

    end

    return count, maxSize
end

-- Function that build the class alias tab
function RaidPrep:BuildTabClassAliases()
    local roles = { "tank", "dps", "healer" }

    local args = {}
    local order = 1

    args["aliases_description"] = {
        type = "description",
        name = L["DescClassAlias"],
        order = order,
        width = "full",
    }
    order = order + 1

    for _, role in ipairs(roles) do

        local roleName = ''
        if role == "dps" then
            roleName = Utils.normalizeText(role, "upper")
        else
            roleName = Utils.normalizeText(role, "capitalize")
        end

        args[role .. "_header"] = {
            type = "header",
            name = roleName,
            order = order,
        }
        order = order + 1

        local roleClasses = Utils.getRoleClassList(role)
        for _, info in ipairs(roleClasses) do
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
                    RaidPrep:UpdateMsgPlayersToSearch()
                end,
            }

            order = order + 1
        end

        args[role .. "_separator"] = {
            type = "description",
            name = " ",
            order = order,
            width = "full",
        }
        order = order + 1
    end

    args["aliases_space"] = {
        type = "description",
        name = " ",
        order = order,
        width = "default",
    }
    order = order + 1

    args["reset_aliases"] = {
        type = "execute",
        name = L["OP_ResetAlias"],
        desc = L["TT_ResetAlias"],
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

    return args
end

-- Function that adds a new simple message
function RaidPrep:AddSingleMessage(text)
    if not self.db or not self.db.profile then return end
    self.db.profile.messages = self.db.profile.messages or {}
    self.db.profile.messages.singleLine = self.db.profile.messages.singleLine or {}

    table.insert(self.db.profile.messages.singleLine, text or "")

    self:RegisterOptions()
    RaidPrep:RefreshDialogWithDelay("general", "tab_msgSingleline")
end

-- Function that deletes a single message
function RaidPrep:RemoveSingleMessage(index)
    if not self.db or not self.db.profile or not index then return end
    local t = self.db.profile.messages and self.db.profile.messages.singleLine
    if not t or not t[index] then return end

    table.remove(t, index)

    self:RegisterOptions()
    RaidPrep:RefreshDialogWithDelay("general", "tab_msgSingleline")
end

-- Function that builds options for adding multiple one-line messages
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
            desc = L["TT_AddMessage"],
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

-- Function that sends a single-line message to the chat
function RaidPrep:SendMsgSingleLine(text)
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
        return
    end

    if not text or text == "" then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NoMessageConfigured"])
        return
    end

    if #text > 255 then
        text = text:sub(1, 255)
    end
    self:SendMessageRaid(text, false)
end

-- Function that sends a multi-line message to the chat
function RaidPrep:SendMsgMultiLine(text)
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
        return
    end

    if not text or text == "" then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NoMessageConfigured"])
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
            local status = self:SendMessageRaid(m, true)
            if not status then
                return
            end
        end
    end
end

-- Function that sends the instance rules to the band chat
function RaidPrep:SendMsgRules(text)
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
        return
    end

    if not text or text == "" then
        Utils.printMessage("|cff00ff00[RaidPrep]|r " .. L["NoMessageConfigured"])
        return
    end

    local guildName = self.db.profile.guildName;
    local instance = self.db.profile.raid.instance
    local instanceLevel = self.db.profile.raid.instanceLevel
    if guildName then
        self:SendMessageRaid(guildName, true)
    end
    if instance and instanceLevel then
        local level = Utils.getRaidDifficultyValueIdByKey(instance, instanceLevel)
        self:SendMessageRaid(L["RulesFor"] .. L[instance] .. " " .. level, true)
    end

    RaidPrep:SendMsgMultiLine(text)
end
