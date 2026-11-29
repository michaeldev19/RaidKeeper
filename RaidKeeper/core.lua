local AceAddon = LibStub("AceAddon-3.0")
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)

local RaidKeeper = AceAddon:NewAddon("RaidKeeper", "AceConsole-3.0", "AceEvent-3.0", "AceTimer-3.0")
_G.RaidKeeper = RaidKeeper

local L = AceLocale:GetLocale("RaidKeeper")

RaidKeeper.lastRaidDifficultyTime = 0
RaidKeeper.lastRaidDifficultyId = Utils.GetRaidDifficultyKeyById(nil, 1)

-- Function that initializes the database
function RaidKeeper:GetDefault()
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
                readyCheckWarning = true,
                bossLoot = "master",
                groupLootAfterBoss = false,
            },
            assistants = {
                autoPromote = true,
                names = {},
            },
            pullDetect = {
                enabled = true,
                announce = "self",
                saveHistory = true,
                earlyWarning = true,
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
            freeMessage = {
                message = "",
                channels = {},
                interval = 30,
                duration = 1,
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
            rules = {},
            resetDay = 3,
            resetHour = 9,
            historyLimit = 100,
            historyShowChat = true,
            historyReloadPrompt = "never",
            historyAutoSave = false,
            historyDiagnosticLog = false,
            history = {},
        },
    }
    return defaults
end

-- Rows of raid target icons of the options, with the text boxes where each one inserts the icons (see options.lua).
-- The options do not accept own keys, so the text boxes are kept here
RaidKeeper.raidIconRows = setmetatable({}, { __mode = "k" })

-- Function that builds an empty row where the buttons of the raid target icons ({rt1} ... {rt8}) are drawn. They insert
-- the icon where the cursor is, in the text box with the focus among the given ones (or the last one used, or the last one
-- of the list). offset moves the buttons to the right, in pixels
function RaidKeeper:BuildRaidIconsRow(targets, order, width, offset)
    local row = {
        type = "description",
        name = "\n",
        order = order,
        width = width or "full",
    }
    self.raidIconRows[row] = { targets = targets, offset = offset or 0 }
    return row
end

-- Function that builds the main menu
function RaidKeeper:GetMenu()

    RaidKeeper:UpdateRaidDifficultyFromGame()
    RaidKeeper:UpdateLootTypeFromGame()

    local args = {}

    args.raidControl = {
        type = "group",
        name = L["Option1"],
        order = 10,
        childGroups = "tree",
        args = {
            description = {
                type = "description",
                name = L["DescRaidControl"],
                order = 1,
                width = "full",
            },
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
                                values = Utils.GetInstancesForSelect(),
                                get = function() return self.db.profile.raid.instance end,
                                set = function(info, value)
                                    self.db.profile.raid.instance = value
                                    self.db.profile.raid.instanceLevel = nil
                                    RaidKeeper:UpdateMsgPlayersToSearch()
                                    RaidKeeper:UpdateRaidDifficultyFromGame()
                                    RaidKeeper:RefreshDialogWithDelay("raidControl", "tab_raid")
                                end,
                            },
                            instanceLevel = {
                                type = "select",
                                name = L["OP_RaidInstanceLevel"],
                                desc = L["TT_RaidInstanceLevel"],
                                order = 2,
                                values = RaidKeeper:GetInstanceLevel(),
                                disabled = function(info)
                                    return not self.db.profile.raid.instance or self.db.profile.raid.instance == ""
                                end,
                                get = function() return self.db.profile.raid.instanceLevel end,
                                set = function(info, value)
                                    self.db.profile.raid.instanceLevel = value
                                    RaidKeeper:UpdateMsgPlayersToSearch()
                                    RaidKeeper:SetRaidDifficulty()
                                    RaidKeeper:UpdateRaidDifficultyFromGame()
                                end,
                            },
                            launch_convertToRaid = {
                                type = "execute",
                                name = L["OP_ConvertToRaid"],
                                order = 3,
                                width = "default",
                                func = function()
                                    RaidKeeper:ConvertToRaid()
                                end,
                            },
                        },
                    },
                    rowLoot = {
                        type = "group",
                        inline = true,
                        name = L["Loot"],
                        order = 15,
                        args = {
                            loot = {
                                type = "select",
                                name = L["OP_LootType"],
                                desc = L["TT_LootType"],
                                order = 1,
                                values = function() return Utils.GetLootType() end,
                                get = function() return self.db.profile.raid.loot end,
                                set = function(info, value)
                                    self.db.profile.raid.loot = value
                                    RaidKeeper:ChangeLoot()
                                end,
                            },
                            bossLoot = {
                                type = "select",
                                name = L["OP_BossLoot"],
                                desc = L["TT_BossLoot"],
                                order = 2,
                                values = function()
                                    local values = Utils.GetLootType()
                                    values["none"] = L["DoNotChange"]
                                    return values
                                end,
                                get = function() return self.db.profile.raid.bossLoot or "none" end,
                                set = function(info, value)
                                    self.db.profile.raid.bossLoot = value
                                end,
                            },
                            groupLootAfterBoss = {
                                type = "toggle",
                                name = L["OP_GroupLootAfterBoss"],
                                desc = L["TT_GroupLootAfterBoss"],
                                order = 3,
                                width = "full",
                                get = function() return self.db.profile.raid.groupLootAfterBoss end,
                                set = function(info, value)
                                    self.db.profile.raid.groupLootAfterBoss = value
                                    if not value then
                                        RaidKeeper.pendingBossLoots = nil
                                    end
                                end,
                            },
                            groupLootAfterBossNote = {
                                type = "description",
                                name = "|cff808080" .. L["DescGroupLootAfterBoss"] .. "|r",
                                order = 4,
                                width = "full",
                            },
                        },
                    },
                    row2 = {
                        type = "group",
                        inline = true,
                        name = L["AutoAssistants"],
                        order = 20,
                        args = {
                            autoPromote = {
                                type = "toggle",
                                name = L["OP_AutoPromote"],
                                desc = L["TT_AutoPromote"],
                                order = 1,
                                width = "full",
                                get = function() return RaidKeeper:GetAssistantsSettings().autoPromote end,
                                set = function(info, value)
                                    RaidKeeper:GetAssistantsSettings().autoPromote = value
                                    RaidKeeper:PromoteAutoAssistants()
                                end,
                            },
                            description = {
                                type = "description",
                                name = L["DescAutoAssistants"],
                                order = 2,
                                width = "full",
                            },
                            summary = {
                                type = "description",
                                name = function() return RaidKeeper:GetAssistantsSummary() end,
                                order = 3,
                                width = "full",
                            },
                            space = {
                                type = "description",
                                name = " ",
                                order = 4,
                                width = "full",
                            },
                            manage = {
                                type = "execute",
                                name = L["ManageAssistants"],
                                order = 5,
                                func = function()
                                    RaidKeeper:ShowAssistantsWindow()
                                end,
                            },
                        },
                    },
                    rowPull = {
                        type = "group",
                        inline = true,
                        name = L["PullDetection"],
                        order = 30,
                        args = {
                            enabled = {
                                type = "toggle",
                                name = L["OP_PullDetect"],
                                desc = L["TT_PullDetect"],
                                order = 1,
                                width = "full",
                                get = function() return self.db.profile.pullDetect.enabled end,
                                set = function(info, value) self.db.profile.pullDetect.enabled = value end,
                            },
                            description = {
                                type = "description",
                                name = L["DescPullDetection"],
                                order = 2,
                                width = "full",
                            },
                            announce = {
                                type = "select",
                                name = L["OP_PullAnnounce"],
                                desc = L["TT_PullAnnounce"],
                                order = 3,
                                values = {
                                    self = L["PullAnnounceSelf"],
                                    raid = L["PullAnnounceRaid"],
                                },
                                disabled = function() return not self.db.profile.pullDetect.enabled end,
                                get = function() return self.db.profile.pullDetect.announce or "self" end,
                                set = function(info, value) self.db.profile.pullDetect.announce = value end,
                            },
                            saveHistory = {
                                type = "toggle",
                                name = L["OP_PullSaveHistory"],
                                desc = L["TT_PullSaveHistory"],
                                order = 4,
                                width = "full",
                                disabled = function() return not self.db.profile.pullDetect.enabled end,
                                get = function() return self.db.profile.pullDetect.saveHistory end,
                                set = function(info, value) self.db.profile.pullDetect.saveHistory = value end,
                            },
                            earlyWarning = {
                                type = "toggle",
                                name = L["OP_PullEarlyWarning"],
                                desc = L["TT_PullEarlyWarning"],
                                order = 5,
                                width = "full",
                                disabled = function() return not self.db.profile.pullDetect.enabled end,
                                get = function() return self.db.profile.pullDetect.earlyWarning end,
                                set = function(info, value) self.db.profile.pullDetect.earlyWarning = value end,
                            },
                            note = {
                                type = "description",
                                name = "|cff808080" .. L["NotePullDetection"] .. "|r",
                                order = 6,
                                width = "full",
                            },
                        },
                    },
                },
            },
            tab_raidHistory = {
                type = "group",
                name = L["RaidHistory"],
                order = 50,
                args = {
                    row1 = {
                        type = "group",
                        inline = true,
                        name = L["Configuration"],
                        order = 10,
                        args = {
                            historyAutoSave = {
                                type = "toggle",
                                name = L["OP_HistoryAutoSave"],
                                desc = L["TT_HistoryAutoSave"],
                                order = 1,
                                width = "full",
                                get = function() return RaidKeeper.db.profile.historyAutoSave end,
                                set = function(info, value) RaidKeeper.db.profile.historyAutoSave = value end,
                            },
                            historyShowChat = {
                                type = "toggle",
                                name = L["OP_HistoryShowChat"],
                                desc = L["TT_HistoryShowChat"],
                                order = 2,
                                width = "full",
                                get = function() return RaidKeeper.db.profile.historyShowChat end,
                                set = function(info, value) RaidKeeper.db.profile.historyShowChat = value end,
                            },
                            historyDiagnosticLog = {
                                type = "toggle",
                                name = L["OP_HistoryDiagnosticLog"],
                                desc = L["TT_HistoryDiagnosticLog"],
                                order = 3,
                                width = "full",
                                get = function() return RaidKeeper.db.profile.historyDiagnosticLog end,
                                set = function(info, value) RaidKeeper.db.profile.historyDiagnosticLog = value end,
                            },
                            historyDiagnosticLogNote = {
                                type = "description",
                                name = "|cff808080" .. L["DescHistoryDiagnosticLog"] .. "|r",
                                order = 4,
                                width = "full",
                            },
                            historyReloadPrompt = {
                                type = "select",
                                name = L["OP_HistoryReloadPrompt"],
                                desc = L["TT_HistoryReloadPrompt"],
                                order = 5,
                                values = {
                                    never = L["ReloadPromptNever"],
                                    important = L["ReloadPromptImportant"],
                                    all = L["ReloadPromptAll"],
                                },
                                get = function() return RaidKeeper.db.profile.historyReloadPrompt or "never" end,
                                set = function(info, value) RaidKeeper.db.profile.historyReloadPrompt = value end,
                            },
                            historyLimit = {
                                type = "range",
                                name = L["HistoryLimit"],
                                desc = L["TT_HistoryLimit"],
                                min = 10,
                                max = 200,
                                step = 10,
                                order = 6,
                                get = function()
                                    return RaidKeeper.db.profile.historyLimit or 100
                                end,
                                set = function(info, value)
                                    RaidKeeper.db.profile.historyLimit = value
                                end,
                            },
                            clearSpace = {
                                type = "description",
                                name = " ",
                                order = 7,
                                width = "full",
                            },
                            clearHistory = {
                                type = "execute",
                                name = "|cffFF4040" .. L["OP_ClearHistory"] .. "|r",
                                order = 8,
                                func = function()
                                    StaticPopup_Show("RAIDKEEPER_CLEAR_HISTORY")
                                end,
                            },
                        },
                    },
                    rowView = {
                        type = "group",
                        inline = true,
                        name = L["HistoryViewPanel"],
                        order = 20,
                        args = {
                            description = {
                                type = "description",
                                name = L["DescHistoryViewPanel"],
                                order = 1,
                                width = "full",
                            },
                            view_raid_history = {
                                type = "execute",
                                name = L["ViewRaidHistory"],
                                order = 2,
                                func = function()
                                    RaidKeeper:ShowRaidHistoryFrame()
                                end,
                            },
                            view_player_history = {
                                type = "execute",
                                name = L["ViewPlayerHistory"],
                                order = 3,
                                func = function()
                                    RaidKeeper:ShowPlayerHistoryFrame()
                                end,
                            },
                            view_history_log = {
                                type = "execute",
                                name = L["ViewHistoryLog"],
                                desc = L["TT_ViewHistoryLog"],
                                order = 4,
                                func = function()
                                    RaidKeeper:ShowHistoryLogFrame()
                                end,
                            },
                        },
                    },
                },
            },
        },
    }

    -- Tools of the leader before a fight: ready check, pull countdown and break
    local function pullButton(seconds, order)
        return {
            type = "execute",
            name = L["StartPull" .. seconds],
            order = order,
            width = "half",
            func = function()
                RaidKeeper:SendPullOrBreak("pull", seconds)
            end,
        }
    end

    args.raidStart = {
        type = "group",
        name = L["RaidStart"],
        order = 12,
        args = {
            description = {
                type = "description",
                name = L["DescRaidStart"],
                order = 1,
                width = "full",
            },
            readyCheck = {
                type = "group",
                inline = true,
                name = L["ReadyCheckPanel"],
                order = 10,
                args = {
                    description = {
                        type = "description",
                        name = L["DescReadyCheck"],
                        order = 1,
                        width = "full",
                    },
                    ready_check = {
                        type = "execute",
                        name = "|cff00FF00" .. L["Ready"] .. "|r",
                        order = 2,
                        func = function()
                            RaidKeeper:OpenRaidFrameAndReadyCheck()
                        end,
                    },
                    readyCheckWarning = {
                        type = "toggle",
                        name = L["OP_ReadyCheckWarning"],
                        desc = L["TT_ReadyCheckWarning"],
                        order = 3,
                        width = "double",
                        get = function() return self.db.profile.raid.readyCheckWarning end,
                        set = function(info, value)
                            self.db.profile.raid.readyCheckWarning = value
                        end,
                    },
                },
            },
            pull = {
                type = "group",
                inline = true,
                name = L["PullPanel"],
                order = 20,
                args = {
                    description = {
                        type = "description",
                        name = L["DescPull"],
                        order = 1,
                        width = "full",
                    },
                    pullTimer = {
                        type = "range",
                        name = L["OP_Pull"],
                        desc = L["TT_Pull"],
                        order = 2,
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
                        order = 3,
                        width = "default",
                        func = function()
                            RaidKeeper:SendPullOrBreak("pull", self.db.profile.raid.pullTimer)
                        end,
                    },
                    -- The quick buttons go in their own row
                    quickPullSpace = {
                        type = "description",
                        name = "",
                        order = 4,
                        width = "full",
                    },
                    launch_pull1 = pullButton(20, 5),
                    launch_pull2 = pullButton(30, 6),
                    launch_pull3 = pullButton(40, 7),
                    launch_pull4 = pullButton(50, 8),
                    launch_pull5 = pullButton(60, 9),
                    launch_pull6 = pullButton(70, 10),
                },
            },
            breakTime = {
                type = "group",
                inline = true,
                name = L["BreakPanel"],
                order = 30,
                args = {
                    description = {
                        type = "description",
                        name = L["DescBreak"],
                        order = 1,
                        width = "full",
                    },
                    breakTimer = {
                        type = "range",
                        name = L["OP_Break"],
                        desc = L["TT_Break"],
                        order = 2,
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
                        order = 3,
                        width = "default",
                        func = function()
                            RaidKeeper:SendPullOrBreak("break", self.db.profile.raid.breakTimer)
                        end,
                    },
                },
            },
        },
    }

    -- Messages to spam by channel (guild, trade, LFG...): free messages, player search by class, and the aliases of the classes
    args.channelMessages = {
        type = "group",
        name = L["ChannelMessages"],
        order = 15,
        childGroups = "tab",
        args = {
            tab_freeMessage = {
                type = "group",
                name = L["FreeMessage"],
                order = 10,
                args = {
                    description = {
                        type = "description",
                        name = L["DescFreeMessage"],
                        order = 1,
                        width = "full",
                    },
                    message = {
                        type = "input",
                        name = "",
                        desc = L["TT_FreeMessage"],
                        order = 2,
                        multiline = true,
                        width = "full",
                        get = function() return self.db.profile.freeMessage.message end,
                        set = function(info, value)
                            -- Big box to see all the text, but the message is only one line: the other lines are ignored
                            local firstLine = string.match(value or "", "^[^\r\n]*") or ""
                            self.db.profile.freeMessage.message = string.trim(firstLine)
                        end,
                    },
                    charCount = {
                        type = "description",
                        name = function()
                            local remainingCharacters = 255 - #(self.db.profile.freeMessage.message or "")
                            if remainingCharacters >= 0 then
                                return L["CharacteresRemaining"] .. remainingCharacters
                            else
                                return L["ExceededCharacterLimit"] .. math.abs(remainingCharacters) .. L["Characters"]
                            end
                        end,
                        fontSize = "small",
                        order = 3,
                        width = "normal",
                    },
                    -- order 4: raid target icons, between the counter and the copy button (added below)
                    copyMessage = {
                        type = "execute",
                        name = L["OP_CopyMessage"],
                        desc = L["TT_CopyMessage"],
                        order = 5,
                        width = "normal",
                        func = function()
                            Utils.CopyToClipboard(self.db.profile.freeMessage.message or "")
                        end,
                    },
                    space1 = {
                        type = "description",
                        name = " ",
                        order = 5.5,
                        width = "full",
                    },
                    row1 = {
                        type = "group",
                        inline = true,
                        name = L["AnnounceMessage"],
                        order = 6,
                        args = RaidKeeper:BuildAnnounceMessage("freeMessage"),
                    },
                },
            },
            tab_search = {
                type = "group",
                name = L["Tab3Option1"],
                order = 20,
                args = RaidKeeper:BuildTabPlayersToSearch()
            },
            tab_classAliases = {
                type = "group",
                name = L["Tab4Option1"],
                order = 30,
                args = RaidKeeper:BuildTabClassAliases()
            },
        },
    }
    local freeMessageArgs = args.channelMessages.args.tab_freeMessage.args
    freeMessageArgs.raidIcons = self:BuildRaidIconsRow({ freeMessageArgs.message }, 4, "normal")

    args.general = {
        type = "group",
        name = L["Option2"],
        order = 13,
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
                    expand_msgMultiLine = {
                        type = "execute",
                        name = L["Expand"],
                        -- Without tooltip: it would stay over the expanded editor
                        descStyle = "inline",
                        order = 4,
                        width = "default",
                        func = function()
                            RaidKeeper:ShowExpandedEditor(
                                L["Tab2Option2"],
                                self.db.profile.messages.multiline,
                                function(text)
                                    self.db.profile.messages.multiline = text
                                    RaidKeeper:RefreshDialogIfOpen()
                                end
                            )
                        end,
                    },
                    launch_msgMultiLine = {
                        type = "execute",
                        name = L["Launch"],
                        order = 5,
                        width = "default",
                        func = function()
                            RaidKeeper:SendMsgMultiLine(self.db.profile.messages.multiline)
                        end,
                    },
                    separator = {
                        type = "description",
                        name = " ",
                        order = 6,
                        width = "full",
                    },
                },
            },
            tab_announcements = {
                type = "group",
                name = L["Tab2Option1"],
                order = 30,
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
                                values = function() return RaidKeeper:GetTankClassesRaidMembers() end,
                                get = function() return self.db.profile.raid.mainTank end,
                                set = function(info, value) self.db.profile.raid.mainTank = value end,
                            },
                            offTank = {
                                type = "select",
                                name = L["OP_Off"],
                                desc = L["TT_Off"],
                                order = 2,
                                values = function() return RaidKeeper:GetTankClassesRaidMembers() end,
                                get = function() return self.db.profile.raid.offTank end,
                                set = function(info, value) self.db.profile.raid.offTank = value end,
                            },
                            launch_tanks = {
                                type = "execute",
                                name = L["Launch"],
                                order = 3,
                                width = "half",
                                func = function()
                                    RaidKeeper:SendTankAnnouncement()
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
                                values = function() return RaidKeeper:GetRaidMemberValues("PALADIN") end,
                                get = function() return self.db.profile.buffs.paladin.blessingSanctuary end,
                                set = function(info, value) self.db.profile.buffs.paladin.blessingSanctuary = value end,
                            },
                            buffPaladinBlessingKings = {
                                type = "select",
                                name = L["OP_BuffPaladinBlessingKings"],
                                desc = L["TT_BuffPaladinBlessingKings"],
                                order = 2,
                                values = function() return RaidKeeper:GetRaidMemberValues("PALADIN") end,
                                get = function() return self.db.profile.buffs.paladin.blessingKings end,
                                set = function(info, value) self.db.profile.buffs.paladin.blessingKings = value end,
                            },
                            buffPaladinBlessingMight = {
                                type = "select",
                                name = L["OP_BuffPaladinBlessingMight"],
                                desc = L["TT_BuffPaladinBlessingMight"],
                                order = 3,
                                values = function() return RaidKeeper:GetRaidMemberValues("PALADIN") end,
                                get = function() return self.db.profile.buffs.paladin.blessingMight end,
                                set = function(info, value) self.db.profile.buffs.paladin.blessingMight = value end,
                            },
                            buffPaladinBlessingWisdom = {
                                type = "select",
                                name = L["OP_BuffPaladinBlessingWisdom"],
                                desc = L["TT_BuffPaladinBlessingWisdom"],
                                order = 4,
                                values = function() return RaidKeeper:GetRaidMemberValues("PALADIN") end,
                                get = function() return self.db.profile.buffs.paladin.blessingWisdom end,
                                set = function(info, value) self.db.profile.buffs.paladin.blessingWisdom = value end,
                            },
                            buffPaladinSpecific = {
                                type = "select",
                                name = L["OP_BuffPaladinBlessingSpecific"],
                                desc = L["TT_BuffPaladinBlessingSpecific"],
                                order = 5,
                                values = function() return RaidKeeper:GetRaidMemberValues("PALADIN") end,
                                get = function() return self.db.profile.buffs.paladin.specific end,
                                set = function(info, value) self.db.profile.buffs.paladin.specific = value end,
                            },
                            launch_buffPaladin = {
                                type = "execute",
                                name = L["Launch"],
                                order = 6,
                                width = "half",
                                func = function()
                                    RaidKeeper:SendBuffPaladin()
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
                                values = function() return RaidKeeper:GetRaidMemberValues("WARRIOR") end,
                                get = function() return self.db.profile.buffs.warrior.battleShout end,
                                set = function(info, value) self.db.profile.buffs.warrior.battleShout = value end,
                            },
                            buffWarCommandingShout = {
                                type = "select",
                                name = L["OP_BuffWarCommandingShout"],
                                desc = L["TT_BuffWarCommandingShout"],
                                order = 2,
                                values = function() return RaidKeeper:GetRaidMemberValues("WARRIOR") end,
                                get = function() return self.db.profile.buffs.warrior.commandingShout end,
                                set = function(info, value) self.db.profile.buffs.warrior.commandingShout = value end,
                            },
                            launch_buffWar = {
                                type = "execute",
                                name = L["Launch"],
                                order = 3,
                                width = "half",
                                func = function()
                                    RaidKeeper:SendBuffWar()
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
                                    RaidKeeper:SendBuffMage()
                                end,
                            },
                            buffMage1FocusMagic = {
                                type = "select",
                                name = L["OP_Mage"] .. ' 1',
                                order = 4,
                                values = function() return RaidKeeper:GetRaidMemberValues("MAGE") end,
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
                                values = function() return RaidKeeper:GetRaidMemberValues("MAGE") end,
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
                                values = function() return RaidKeeper:GetRaidMemberValues("MAGE") end,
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
        },
    }

    -- Single line messages are added
    local dynamicMsg = self:BuildSingleLineMessagesArgs(5)
    for key, value in pairs(dynamicMsg) do
        args.general.args.tab_msgSingleline.args[key] = value
    end

    -- Raid rules are added in their own node of the tree
    args.raidRules = {
        type = "group",
        name = L["RaidRules"],
        order = 30,
        args = {
            description = {
                type = "description",
                name = L["DescRaidRules"],
                order = 1,
                width = "full",
            },
        },
    }
    local raidRulesArgs = self:BuildRaidRulesArgs(10)
    for key, value in pairs(raidRulesArgs) do
        args.raidRules.args[key] = value
    end

    -- The buttons have no tooltip (AceConfigDialog does not show it with descStyle "inline", and a button does not draw the description)
    local function removeButtonTooltips(options)
        for _, option in pairs(options) do
            if option.type == "execute" then
                option.desc = nil
                option.descStyle = "inline"
            elseif option.type == "group" and option.args then
                removeButtonTooltips(option.args)
            end
        end
    end
    removeButtonTooltips(args)

    return args
end

-- Function that validates whether the player is in an band, and whether they are the leader, officer, or member of that instance
function RaidKeeper:HasRaidSendPermission()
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
function RaidKeeper:GetInstanceLevel()
    local values, order = Utils.BuildInstanceLevel(self.db.profile.raid.instance)
    local instanceLevel = {}
    for _, item in ipairs(order) do
        instanceLevel[item.key] = item.value
    end
    return instanceLevel
end

-- Function that sets the difficulty of the raid
function RaidKeeper:SetRaidDifficulty()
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
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. string.format(L["InvalidChangeRaidDifficulty"], remainingTime))
        return
    end

    local isInRaid, memberType, _ = self:HasRaidSendPermission()

    if not isInRaid then
        SetRaidDifficulty(Utils.GetRaidDifficultyIdByKey(instance, instanceLevel))
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. string.format(L["RaidDifficultyChanged"]) .. Utils.GetRaidDifficultyLabelIdByKey(instance, instanceLevel) .. ".")
        return
    end
    
    if memberType == "LEADER" then
        SetRaidDifficulty(Utils.GetRaidDifficultyIdByKey(instance, instanceLevel))
        self.lastRaidDifficultyTime = currentTime
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. string.format(L["RaidDifficultyChanged"]) .. Utils.GetRaidDifficultyLabelIdByKey(instance, instanceLevel) .. ".")
    else
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaidLeader"])
    end
end

-- Function that updates the raid difficulty in the add-on based on the current raid difficulty in the game, validating that the player is in a raid,
-- and that the instance selected in the add-on corresponds to the instance of the raid they are in, and that the change was not made recently by the add-on itself to
-- avoid conflicts when changing the difficulty from the add-on. If there is a change, it updates the raid difficulty in the add-on accordingly.
function RaidKeeper:UpdateRaidDifficultyFromGame()
    local instance = self.db.profile.raid.instance or ""
    local instanceLevel = self.db.profile.raid.instanceLevel or ""
    local updateInstance = false
    if not instance or instance == "" then
        return
    end
    if instanceLevel and instanceLevel ~= "" then
        self.lastRaidDifficultyId = instanceLevel
    else
        self.lastRaidDifficultyId = Utils.GetRaidDifficultyKeyById(nil, 1)
        updateInstance = true
    end
    local difficulty = Utils.GetRaidDifficultyKeyById(nil, GetRaidDifficulty())
    if updateInstance or self.lastRaidDifficultyId ~= difficulty then
        self.db.profile.raid.instanceLevel = difficulty
    end

    local _, order = Utils.BuildInstanceLevel(instance)
    local numLevels = #order
    if numLevels == 2 then
        if difficulty == Utils.GetRaidDifficultyKeyById(nil, 3) then
            self.db.profile.raid.instanceLevel = Utils.GetRaidDifficultyKeyById(instance, 1)
            RaidKeeper:SetRaidDifficulty()
        elseif difficulty == Utils.GetRaidDifficultyKeyById(nil, 4) then
            self.db.profile.raid.instanceLevel = Utils.GetRaidDifficultyKeyById(instance, 2)
            RaidKeeper:SetRaidDifficulty()
        end
    end
end

-- Function that listens to the system message event to detect when the raid difficulty is changed in the game,
-- either by the add-on itself or by any other method, and updates the raid difficulty in the add-on accordingly, validating that the player is in a raid
-- and that the instance selected in the add-on corresponds to the instance of the raid they are in.
-- Function that runs with each system message of the chat: changes of the raid difficulty and messages of the ready check
function RaidKeeper:OnSystemMessage(event, message)
    if self:OnAssistantValidationMessage(message) then return end
    self:OnReadyCheckSystemMessage(message)
    self:UpdateRaidDifficulty(event, message)
end

function RaidKeeper:UpdateRaidDifficulty(event, ...)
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
            RaidKeeper:UpdateRaidDifficultyFromGame()
            RaidKeeper:UpdateMsgPlayersToSearch()
            RaidKeeper:RefreshDialogIfOpen()
        end
    end
end

-- Function that converts the current group to a raid, validating that the player is in a group, and that they are the leader of that group
function RaidKeeper:ConvertToRaid()
    if GetNumPartyMembers() == 0 then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r No estás en un grupo. No se puede convertir en banda.")
        return
    end
    if not IsPartyLeader() then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotGroupLeader"])
        return
    end

    local isInRaid, _, _ = self:HasRaidSendPermission()
    if isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["YouAreInRaid"])
        return
    end
    ConvertToRaid()
    Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["GroupConvertedToARaid"])
end

-- Function that changes the loot type.
function RaidKeeper:ChangeLoot()
    if not self.db or not self.db.profile or not self.db.profile.raid then return end

    local isInRaid, memberType, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaid"])
        return
    end

    local currentLoot = self.db.profile.raid.loot or "master"
    
    if memberType == "LEADER" then
        if currentLoot == "master" then
            SetLootMethod(currentLoot, UnitName("player"))
        else
            SetLootMethod(currentLoot)
        end 

        local lootypes = Utils.GetLootType()
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r ".. L["LootChangedTo"] .. lootypes[currentLoot])
    else
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaidLeader"])
    end
end

-- Seconds after a boss kill during which the change to group loot waits for the master looter to loot the boss
local LOOT_AFTER_KILL_TIMEOUT = 600

-- Function that changes the loot type of the raid automatically (boss fights). Only the raid leader can do it.
-- Returns true if the loot type was changed
function RaidKeeper:SetAutomaticLoot(lootType)
    local isInRaid, memberType = self:HasRaidSendPermission()
    if not isInRaid or memberType ~= "LEADER" then return false end
    if GetLootMethod() == lootType then return false end

    if lootType == "master" then
        SetLootMethod(lootType, UnitName("player"))
    else
        SetLootMethod(lootType)
    end
    Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["LootChangedTo"] .. Utils.GetLootType()[lootType])
    return true
end

-- Function that runs when a fight against a boss of the add-on starts: changes the loot type to the one configured
function RaidKeeper:OnBossEngagedLoot()
    local lootType = self.db.profile.raid.bossLoot
    if not lootType or lootType == "none" then return end
    self:SetAutomaticLoot(lootType)
end

-- Function that returns the number of boss loots not given yet, forgetting the expired ones. Each kill adds one, so two chests
-- left together (Gunship Battle and Deathbringer Saurfang) are both given before the change to group loot
function RaidKeeper:GetPendingBossLoots()
    local now = GetTime()
    local pending = self.pendingBossLoots or {}
    for i = #pending, 1, -1 do
        if now > pending[i] then
            tremove(pending, i)
        end
    end
    self.pendingBossLoots = pending
    return #pending
end

-- Function that runs when a boss is killed: if the change to group loot is enabled, it waits for the master looter to loot it
function RaidKeeper:OnBossKilledLoot()
    if not self.db.profile.raid.groupLootAfterBoss then return end
    self:GetPendingBossLoots()
    tinsert(self.pendingBossLoots, GetTime() + LOOT_AFTER_KILL_TIMEOUT)
end

-- Function that checks if the player is the master looter of the raid
local function isPlayerMasterLooter()
    local method, partyMaster, raidMaster = GetLootMethod()
    if method ~= "master" then return false end
    if partyMaster == 0 then return true end
    return raidMaster ~= nil and UnitIsUnit("raid" .. raidMaster, "player")
end

-- Function that runs when the player opens a loot window: it is the loot of the boss if it has items of the quality of the
-- loot threshold or better (the trash rarely drops them). It works with the corpse of the boss and with the chests
function RaidKeeper:LOOT_OPENED()
    self.bossLootSlots = nil
    if self:GetPendingBossLoots() == 0 then return end
    if not isPlayerMasterLooter() then return end

    local threshold = GetLootThreshold() or 2
    local slots = {}
    for slot = 1, GetNumLootItems() do
        local _, _, _, quality = GetLootSlotInfo(slot)
        if quality and quality >= threshold then
            slots[slot] = true
        end
    end
    if next(slots) then
        self.bossLootSlots = slots
    end
end

-- Function that runs when an item of the loot window is taken or given to a player
function RaidKeeper:LOOT_SLOT_CLEARED(_, slot)
    if self.bossLootSlots then
        self.bossLootSlots[slot] = nil
    end
end

-- Function that runs when the player closes a loot window: when every item of the boss has been given, that loot is finished,
-- and when no boss loot is left, the loot type is changed to group. If some item is left, it keeps waiting until the loot of
-- the boss is opened and finished again
function RaidKeeper:LOOT_CLOSED()
    local slots = self.bossLootSlots
    if not slots then return end
    self.bossLootSlots = nil
    if next(slots) then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["BossLootNotFinished"])
        return
    end

    if self.pendingBossLoots then
        tremove(self.pendingBossLoots, 1)
    end
    local pending = self:GetPendingBossLoots()
    if pending > 0 then
        local text = pending == 1 and L["BossLootPendingOne"] or string.format(L["BossLootPending"], pending)
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. text)
        return
    end
    self:SetAutomaticLoot("group")
end

-- Function that updates the loot type in the add-on if it is changed in the game
function RaidKeeper:UpdateLootTypeFromGame()
    if not self.db or not self.db.profile or not self.db.profile.raid then return end

    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then return end
    
    local lootMethod, masterLooterPlayer = GetLootMethod()
    local validLootTypes = Utils.GetLootType()

    if not validLootTypes[lootMethod] then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["LootNotSupported"] .. tostring(lootMethod))
        return
    end

    local currentGameLoot = lootMethod
    local currentDbLoot = self.db.profile.raid.loot or ""
    if currentDbLoot ~= currentGameLoot then
        self.db.profile.raid.loot = currentGameLoot
        RaidKeeper:RefreshDialogIfOpen()
    end
end

-- Function that sends a message to the group chat, validating the chat type
function RaidKeeper:SendMessageRaid(message)
    local _, _, chatType = self:HasRaidSendPermission()
    if message and chatType then
        SendChatMessage(message, chatType)
    end
end

-- Function that sends the pull or break timer message to the band chat, validates it in a raid, and if it has permissions
function RaidKeeper:SendPullOrBreak(type, time)
    if type == "pull" and not time then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["PullTimerNotSet"])
        return
    elseif type == "break" and not time then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["BreakTimerNotSet"])
        return
    end

    local isInRaid, memberType, _ = self:HasRaidSendPermission()
    if not isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaid"])
        return
    end
    if memberType == "LEADER" or memberType == "OFFICER" then
        local editBox = ChatFrameEditBox or ChatFrame1EditBox or DEFAULT_CHAT_FRAME.editBox
        if editBox then
            if type == "pull" then
                editBox:SetText("/pull " .. time)
                self:StartPullCountdown(time)
            elseif type == "break" then
                editBox:SetText("/break " .. time)
            end
            ChatEdit_SendText(editBox, 0)
        end
    else
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaidLeaderOrOfficer"])
    end
end

function  RaidKeeper:OpenRaidFrameAndReadyCheck()
    local isInRaid, memberType, _ = self:HasRaidSendPermission()
    if not isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaid"])
        return
    end
    if memberType == "LEADER" or memberType == "OFFICER" then
        
        if not FriendsFrame:IsShown() then
            ToggleFriendsFrame(5)
        else
            if FriendsFrame_ShowRaidFrame and type(FriendsFrame_ShowRaidFrame) == "function" then
                FriendsFrame_ShowRaidFrame()
            else
                PanelTemplates_SetTab(FriendsFrame, 5)
                FriendsFrame_Update()
            end
        end
        self:ScheduleTimer(function()
            -- Only the ready checks started with the button are announced
            self:StartReadyCheckTracking()
            DoReadyCheck()
        end, 0.3)
    else
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaidLeaderOrOfficer"])
    end
end

-- Seconds that the game gives to answer the ready check, and margin to wait for the end before announcing anyway
local READY_CHECK_DURATION = 30
local READY_CHECK_MARGIN = 3

-- Function that completes the answers with the state of the ready check that the game keeps for each member
local function updateAnswersFromGame(answers)
    if not GetReadyCheckStatus then return end
    for i = 1, GetNumRaidMembers() do
        local unit = "raid" .. i
        local name = UnitName(unit)
        local status = GetReadyCheckStatus(unit)
        if name and answers[name] == "waiting" and (status == "ready" or status == "notready") then
            answers[name] = status
        end
    end
end

-- Function that prepares the answers of a ready check started with the button: every online member of the raid is waiting
-- for an answer, except the player (who starts it and is ready). It is not done in READY_CHECK, because some servers do not
-- send that event to the one who starts the ready check. If the end of the ready check does not arrive, a timer announces it.
function RaidKeeper:StartReadyCheckTracking()
    self:CancelReadyCheckTracking()

    local playerName = UnitName("player")
    local answers = {}
    for i = 1, GetNumRaidMembers() do
        local name, _, _, _, _, _, _, online = GetRaidRosterInfo(i)
        if name and online and name ~= playerName then
            answers[name] = "waiting"
        end
    end

    local check = { answers = answers }
    self.readyCheck = check
    check.timer = self:ScheduleTimer(function()
        RaidKeeper:FinishReadyCheck()
    end, READY_CHECK_DURATION + READY_CHECK_MARGIN)
    -- The answers are also read from the game every second, in case the server does not send them as events.
    -- When nobody is waiting, the ready check has ended
    check.poll = self:ScheduleRepeatingTimer(function()
        updateAnswersFromGame(check.answers)
        for _, answer in pairs(check.answers) do
            if answer == "waiting" then return end
        end
        RaidKeeper:FinishReadyCheck()
    end, 1)
end

-- Function that reads the messages of the ready check that the game writes in the chat: who is not ready, who is away,
-- and the end of the ready check (it arrives as soon as everyone answers, without waiting for the time of the ready check)
function RaidKeeper:OnReadyCheckSystemMessage(message)
    local check = self.readyCheck
    if not check or type(message) ~= "string" then return end

    local name = Utils.MatchGlobalString(message, RAID_MEMBER_NOT_READY)
    if name and check.answers[name] then
        check.answers[name] = "notready"
        return
    end

    local names = Utils.MatchGlobalString(message, RAID_MEMBERS_AFK)
    if names then
        for awayName in names:gmatch("[^,%s]+") do
            if check.answers[awayName] then
                check.answers[awayName] = "waiting"
            end
        end
        return
    end

    if message == READY_CHECK_FINISHED or message == READY_CHECK_ALL_READY then
        self:FinishReadyCheck()
    end
end

-- Function that discards the ready check being tracked
function RaidKeeper:CancelReadyCheckTracking()
    local check = self.readyCheck
    if check then
        if check.timer then
            self:CancelTimer(check.timer, true)
        end
        if check.poll then
            self:CancelTimer(check.poll, true)
        end
    end
    self.readyCheck = nil
end

-- Function that runs when a ready check starts. The time of the ready check is taken to wait for its end; a ready check
-- started by someone else discards the one being tracked
function RaidKeeper:READY_CHECK(_, initiator, duration)
    local check = self.readyCheck
    if not check then return end

    if initiator and initiator ~= UnitName("player") then
        self:CancelReadyCheckTracking()
        return
    end

    duration = tonumber(duration)
    if duration and duration > 0 then
        if check.timer then
            self:CancelTimer(check.timer, true)
        end
        check.timer = self:ScheduleTimer(function()
            RaidKeeper:FinishReadyCheck()
        end, duration + READY_CHECK_MARGIN)
    end
end

-- Function that returns the name of the member that answers the ready check: it may come as a unit ID, as the raid index or as the name
local function getReadyCheckName(unit)
    if type(unit) == "number" then
        unit = "raid" .. unit
    end
    if type(unit) ~= "string" then return nil end
    return UnitName(unit) or unit
end

-- Function that runs when a member answers the ready check
function RaidKeeper:READY_CHECK_CONFIRM(_, unit, isReady)
    local check = self.readyCheck
    if not check then return end
    local name = getReadyCheckName(unit)
    if name and check.answers[name] then
        check.answers[name] = (isReady == 1 or isReady == true) and "ready" or "notready"
    end
end

-- Function that sends a list of names by raid warning, in several messages if it does not fit in one (255 characters).
-- The text is in singular when there is only one name
local function sendNamesWarning(names, singularFormat, pluralFormat)
    local format = #names == 1 and singularFormat or pluralFormat
    local suffixLength = string.len(string.gsub(format, "%%s", ""))
    local line = nil
    for _, name in ipairs(names) do
        local candidate = line and (line .. ", " .. name) or name
        if line and string.len(candidate) + suffixLength > 255 then
            SendChatMessage(string.format(format, line), "RAID_WARNING")
            candidate = name
        end
        line = candidate
    end
    if line then
        SendChatMessage(string.format(format, line), "RAID_WARNING")
    end
end

-- Function that runs when the ready check ends
function RaidKeeper:READY_CHECK_FINISHED()
    self:FinishReadyCheck()
end

-- Function that ends the ready check being tracked: announces by raid warning who did not answer and who answered not ready
function RaidKeeper:FinishReadyCheck()
    local check = self.readyCheck
    if not check then return end
    self:CancelReadyCheckTracking()
    if not self.db.profile.raid.readyCheckWarning then return end

    updateAnswersFromGame(check.answers)

    local waiting, notReady = {}, {}
    for name, answer in pairs(check.answers) do
        if answer == "waiting" then
            tinsert(waiting, name)
        elseif answer == "notready" then
            tinsert(notReady, name)
        end
    end
    table.sort(waiting)
    table.sort(notReady)

    if #waiting == 0 and #notReady == 0 then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["ReadyCheckAllReady"])
        return
    end

    sendNamesWarning(waiting, L["ReadyCheckWaitingOne"], L["ReadyCheckWaiting"])
    sendNamesWarning(notReady, L["ReadyCheckNotReadyOne"], L["ReadyCheckNotReady"])
end

-- Function that sends to band chat the buffs paladins should cast
function RaidKeeper:SendBuffPaladin()
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaid"])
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
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NoBuffPaladinConfigured"])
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

    self:SendMessageRaid(text)
end

-- Function that sends to band chat the buffs warriors should cast
function RaidKeeper:SendBuffWar()
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaid"])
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
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NoBuffWarConfigured"])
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

    self:SendMessageRaid(text)
end

-- Function that sends to the band chat how wizards should focus
function RaidKeeper:SendBuffMage()
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaid"])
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
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NoBuffMageConfigured"])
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

    self:SendMessageRaid(text)
end

-- Function that returns the players in the band who can be tanks
function RaidKeeper:GetTankClassesRaidMembers()
    local tankClasses = Utils.GetTankClasses()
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
function RaidKeeper:SendTankAnnouncement()
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaid"])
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
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NoTanksConfigured"])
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

    self:SendMessageRaid(text)
end

-- Function that marks with a band target icon, receives the player's name and the icon ID
function RaidKeeper:MarkRaidMember(playerName, iconId)
    local isInRaid, memberType, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaid"])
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
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaidLeaderOrOfficer"])
    end
end

-- Function that obtains raid members filtered by class
function RaidKeeper:GetRaidMemberValues(classFilter)
    local values = {}
    values[""] = L["NoneSelected"]
    
    local function addIfMatch(unitToken, name)
        if not name then return end
        local plain = Utils.PlainName(name)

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
function RaidKeeper:SanitizeSavedRaidMembers()
    if not self.db or not self.db.profile then return end
    if not self.db.profile.buffs then return end

    local changed = false

    -- Get the list of current players in the raid
    local currentValues = {}
    for classToken, _ in pairs(Utils.GetPlayerBuffs()) do
        local ok, vals = pcall(function() return self:GetRaidMemberValues(classToken) end)
        if ok and type(vals) == "table" then
            for k, _ in pairs(vals) do
                currentValues[tostring(k)] = true
            end
        end
    end

    -- Update the `buffs` table by removing players who are no longer in the raid
    for classToken, fields in pairs(Utils.GetPlayerBuffs()) do
        local dbKey, classTable = Utils.FindClassTable(self.db.profile.buffs, classToken)
        if classTable and type(classTable) == "table" then
            for _, field in ipairs(fields) do
                local val = classTable[field]
                if val and val ~= "" then
                    local playerName = Utils.PlainName(val)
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
            local playerName = Utils.PlainName(mainTank)
            if not tankMembers[playerName] then
                self.db.profile.raid.mainTank = ""
                changed = true
            end
        end

        local offTank = self.db.profile.raid.offTank
        if offTank and offTank ~= "" then
            local playerName = Utils.PlainName(offTank)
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
function RaidKeeper:BuildTabPlayersToSearch()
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
                    return RaidKeeper.db.profile.search.message or ""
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
                    local currentMessage = RaidKeeper.db.profile.search.message or ""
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
        get = function() return RaidKeeper.db.profile.search.uppercase end,
        set = function(info, value)
            RaidKeeper.db.profile.search.uppercase = value
            RaidKeeper:UpdateMsgPlayersToSearch()
        end,
    }
    order = order + 1

    args["countMembersMessage"] = {
        type = "toggle",
        name = L["OP_CountMembersMessage"],
        desc = L["TT_CountMembersMessage"],
        order = order,
        width = "default",
        get = function() return RaidKeeper.db.profile.search.countMembers end,
        set = function(info, value)
            RaidKeeper.db.profile.search.countMembers = value
            RaidKeeper:UpdateMsgPlayersToSearch()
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
            if not RaidKeeper.db or not RaidKeeper.db.profile or not RaidKeeper.db.profile.search then return end
            local message = RaidKeeper.db.profile.search.message or ""
            Utils.CopyToClipboard(message)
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
        name = L["AnnounceMessage"],
        order = order,
        args = RaidKeeper:BuildAnnounceMessage("search")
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
        args = RaidKeeper:BuildComposeMessage()
    }

    return args
end

-- Function that builds the compose message section
function RaidKeeper:BuildComposeMessage()
    local roles = { "tank", "dps", "healer" }
    local args = {}
    local order = 1
    for _, role in ipairs(roles) do
        local roleName = ''
        if role == "dps" then
            roleName = Utils.NormalizeText(role, "upper")
        else
            roleName = Utils.NormalizeText(role, "capitalize")
        end
        
        args["row" .. roleName] = {
            type = "group",
            inline = true,
            name = roleName,
            order = order,
            args = {},
        }

        local roleOrder = 1
        for _, info in ipairs(Utils.GetRoleClassList(role)) do
            local key = info.key
            local label = info.label or key
            if info.sublabel and info.sublabel ~= "" then
                label = label .. " (" .. info.sublabel .. ")"
            end

            args["row" .. roleName].args[key] = {
                type = "toggle",
                name = label,
                order = roleOrder,
                width = "default",
                get = function()
                    if not RaidKeeper.db or not RaidKeeper.db.profile then return false end
                    local s = RaidKeeper.db.profile.search
                    if not s or not s[role] then return false end
                    return s[role][key] == true
                end,
                set = function(info, value)
                    if not RaidKeeper.db then return end
                    RaidKeeper.db.profile = RaidKeeper.db.profile or {}
                    RaidKeeper.db.profile.search = RaidKeeper.db.profile.search or {}
                    RaidKeeper.db.profile.search[role] = RaidKeeper.db.profile.search[role] or {}
                    RaidKeeper.db.profile.search[role][key] = value and true or false
                    RaidKeeper:UpdateMsgPlayersToSearch()
                end,
            }
            roleOrder = roleOrder + 1
        end

        -- Special tanks (not classes), only shown for their instance (e.g. The Ruby Sanctum)
        if role == "tank" then
            for _, info in ipairs(Utils.GetSpecialTankList()) do
                local key = info.key
                local specialInfo = info
                args["row" .. roleName].args[key] = {
                    type = "toggle",
                    name = info.label or key,
                    order = roleOrder,
                    width = "default",
                    hidden = function()
                        local raid = RaidKeeper.db and RaidKeeper.db.profile and RaidKeeper.db.profile.raid
                        return not Utils.IsSpecialTankAvailable(specialInfo, raid and raid.instance)
                    end,
                    get = function()
                        if not RaidKeeper.db or not RaidKeeper.db.profile then return false end
                        local s = RaidKeeper.db.profile.search
                        if not s or not s[role] then return false end
                        return s[role][key] == true
                    end,
                    set = function(_, value)
                        if not RaidKeeper.db then return end
                        RaidKeeper.db.profile = RaidKeeper.db.profile or {}
                        RaidKeeper.db.profile.search = RaidKeeper.db.profile.search or {}
                        RaidKeeper.db.profile.search[role] = RaidKeeper.db.profile.search[role] or {}
                        RaidKeeper.db.profile.search[role][key] = value and true or false
                        RaidKeeper:UpdateMsgPlayersToSearch()
                    end,
                }
                roleOrder = roleOrder + 1
            end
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
            RaidKeeper:UpdateMsgPlayersToSearch()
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
            RaidKeeper:UpdateMsgPlayersToSearch()
        end,
    }
    order = order + 1

    -- Raid target icons for both texts, in the same row as the reset button: icons | empty | reset
    args["textIcons"] = self:BuildRaidIconsRow({ args["text1"], args["text2"] }, order, "default")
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
        name = "|cffFF4040" .. L["OP_ResetMessage"] .. "|r",
        desc = L["TT_ResetMessage"],
        order = order,
        width = "default",
        func = function()
            if not RaidKeeper.db or not RaidKeeper.db.profile or not RaidKeeper.db.profile.search then return end
            local roles = { "tank", "dps", "healer" }
            for _, role in ipairs(roles) do
                if RaidKeeper.db.profile.search[role] then
                    for key, value in pairs(RaidKeeper.db.profile.search[role]) do
                        RaidKeeper.db.profile.search[role][key] = false
                    end
                end
            end
            RaidKeeper.db.profile.search.text1 = ""
            RaidKeeper.db.profile.search.text2 = ""
            RaidKeeper:UpdateMsgPlayersToSearch()
        end,
    }
    order = order + 1

    return args
end

-- State of the automatic announcements, by kind: "search" (player search) or "freeMessage" (free message).
-- Each kind has its own settings in the profile (channels, interval, duration, message) and its own timer.
RaidKeeper.announcements = RaidKeeper.announcements or {}
RaidKeeper.startAnnouncementOptions = RaidKeeper.startAnnouncementOptions or {}

local function getAnnouncement(kind)
    RaidKeeper.announcements[kind] = RaidKeeper.announcements[kind] or {}
    return RaidKeeper.announcements[kind]
end

-- Function that checks if an automatic announcement is in progress
function RaidKeeper:IsAnnouncementRunning(kind)
    return getAnnouncement(kind).timer ~= nil
end

-- Function that returns the message to send of an announcement: only its first line, with a maximum of 255 characters
-- (the limit of the chat). Returns nil if the message is empty.
function RaidKeeper:GetAnnouncementMessage(kind)
    local settings = self.db.profile[kind] or {}
    local message = string.trim(string.match(settings.message or "", "^[^\r\n]*") or "")
    if message == "" then
        return nil
    end
    if #message > 255 then
        message = message:sub(1, 255)
    end
    return message
end

-- Function that builds the announce message section (channels, interval, duration and start button) of an announcement kind
function RaidKeeper:BuildAnnounceMessage(kind)
    local args = {}
    local order = 1

    local function settings()
        local s = self.db.profile[kind]
        s.channels = s.channels or {}
        return s
    end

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
                return settings().channels[tostring(channelID)]
            end,
            set = function(info, value)
                settings().channels[tostring(channelID)] = value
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
            return settings().channels["guild"]
        end,
        set = function(info, value)
            settings().channels["guild"] = value
        end,
    }
    order = order + 1

    args["row1"].args["yell_channel"] = {
        type = "toggle",
        name = L["OP_YellChannel"],
        desc = L["TT_YellChannel"],
        order = order,
        get = function(info)
            return settings().channels["yell"]
        end,
        set = function(info, value)
            settings().channels["yell"] = value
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
        get = function() return settings().interval or 30 end,
        set = function(info, value)
            settings().interval = value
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
        get = function() return settings().duration or 1 end,
        set = function(info, value)
            settings().duration = value
        end,
    }
    order = order + 1

    args["startAnnouncement"] = {
        type = "execute",
        name = function()
            local announcement = getAnnouncement(kind)
            if announcement.timer then
                local remaining = math.max(0, math.ceil((announcement.endTime or GetTime()) - GetTime()))
                return string.format("|cffFF4040%s (%d:%02d)|r", L["Stop"], math.floor(remaining / 60), remaining % 60)
            else
                return "|cff40FF40" .. L["Start"] .. "|r"
            end
        end,
        order = order,
        width = "default",
        func = function()
            if RaidKeeper:IsAnnouncementRunning(kind) then
                RaidKeeper:StopAutomaticAnnouncements(kind)
            else
                RaidKeeper:StartAutomaticAnnouncements(kind)
            end
        end,
    }
    -- Kept to update only the text of this button with the countdown
    RaidKeeper.startAnnouncementOptions[kind] = args["startAnnouncement"]
    order = order + 1

    return args
end

-- Function that starts the automatic announcements of a kind, sends the message to the selected channels every X seconds for Y minutes
function RaidKeeper:StartAutomaticAnnouncements(kind)
    kind = kind or "search"
    local settings = self.db and self.db.profile and self.db.profile[kind]
    if not settings then return end

    local announcement = getAnnouncement(kind)
    if announcement.timer then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["AnnouncementAlreadyInProgress"])
        return
    end

    if not self:GetAnnouncementMessage(kind) then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["AnnouncementEmpty"])
        return
    end

    local interval = settings.interval or 30
    local duration = settings.duration or 1

    local totalTime = duration * 60
    local elapsedTime = 0

    Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["AnnouncementStarted"])

    local function sendAnnouncement()
        local message = self:GetAnnouncementMessage(kind)
        if not message then return end
        for channel, enabled in pairs(settings.channels or {}) do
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

    announcement.timer = self:ScheduleRepeatingTimer(function()
        if elapsedTime >= totalTime then
            Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["AnnouncementFinished"])
            self:CancelTimer(announcement.timer)
            announcement.timer = nil
            self:StopAnnouncementCountdown(kind)
            RaidKeeper:RefreshDialogIfOpen()
            return
        end

        sendAnnouncement()
        elapsedTime = elapsedTime + interval
    end, interval)

    -- The announcements end on the first tick that reaches the total time
    announcement.endTime = GetTime() + math.ceil(totalTime / interval) * interval
    announcement.countdown = self:ScheduleRepeatingTimer(function()
        RaidKeeper:UpdateOptionWidgetText(RaidKeeper.startAnnouncementOptions[kind])
    end, 1)

    RaidKeeper:RefreshDialogIfOpen()
end

-- Function that stops the countdown shown in the button of the automatic announcements of a kind
function RaidKeeper:StopAnnouncementCountdown(kind)
    local announcement = getAnnouncement(kind or "search")
    if announcement.countdown then
        self:CancelTimer(announcement.countdown, true)
        announcement.countdown = nil
    end
    announcement.endTime = nil
end

-- Function that stops the automatic announcements of a kind
function RaidKeeper:StopAutomaticAnnouncements(kind)
    kind = kind or "search"
    local announcement = getAnnouncement(kind)
    if announcement.timer then
        self:CancelTimer(announcement.timer)
        announcement.timer = nil
        self:StopAnnouncementCountdown(kind)
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["AnnouncementStopped"])
        RaidKeeper:RefreshDialogIfOpen()
    end
end

-- Function that listens to channel notices to update the channels list in case of changes
function RaidKeeper:OnChannelNotice(event, msg, channelName)
    self:RegisterOptions()
    RaidKeeper:RefreshDialogIfOpen()
end

-- Function that updates the message to search for players
function RaidKeeper:UpdateMsgPlayersToSearch()
    if not self.db or not self.db.profile or not self.db.profile.search then return end

    local finalMessage = L["Assembly"]
    if self.db.profile.raid.instance and self.db.profile.raid.instance ~= "" then
        finalMessage = finalMessage .. " " .. Utils.GetInstanceValueByKey(self.db.profile.raid.instance)
    end
    if self.db.profile.raid.instance and self.db.profile.raid.instance ~= ""
        and self.db.profile.raid.instanceLevel and self.db.profile.raid.instanceLevel ~= "" then
        finalMessage = finalMessage .. " " .. Utils.GetRaidDifficultyValueIdByKey(self.db.profile.raid.instance, self.db.profile.raid.instanceLevel)
    end

    if self.db.profile.search.text1 and self.db.profile.search.text1 ~= "" then
        finalMessage = finalMessage .. " " .. self.db.profile.search.text1
    end

    local roles = { "tank", "dps", "healer" }
    local roleMessages = {}
    for _, role in ipairs(roles) do
        local roleClasses = Utils.GetRoleClassList(role)
        local classList = {}
        for _, classInfo in ipairs(roleClasses) do
            local key = classInfo.key
            local label = classInfo.label or key
            if classInfo.sublabel and classInfo.sublabel ~= "" then
                label = label .. " (" .. classInfo.sublabel .. ")"
            end
            if self.db.profile.search[role] and self.db.profile.search[role][key] then
                local alias = self.db.profile.classAliases and self.db.profile.classAliases[key] or nil
                table.insert(classList, alias or label)
            end
        end
        -- Special tanks: only included when their instance is selected
        if role == "tank" then
            for _, info in ipairs(Utils.GetSpecialTankList()) do
                local key = info.key
                if Utils.IsSpecialTankAvailable(info, self.db.profile.raid.instance)
                    and self.db.profile.search[role] and self.db.profile.search[role][key] then
                    local alias = self.db.profile.classAliases and self.db.profile.classAliases[key] or nil
                    if alias == "" then alias = nil end
                    table.insert(classList, alias or info.label or key)
                end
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
        finalMessage = Utils.NormalizeText(finalMessage, "upper")
    end

    if self.db.profile.search.countMembers == true then
        local numMembers, maxMembers = self:GetRaidMembersCount()
        finalMessage = finalMessage .. " (" .. numMembers .. "/" .. maxMembers .. ")"
    end

    self.db.profile.search.message = finalMessage
end

function RaidKeeper:GetRaidMembersCount()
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
function RaidKeeper:BuildTabClassAliases()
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
            roleName = Utils.NormalizeText(role, "upper")
        else
            roleName = Utils.NormalizeText(role, "capitalize")
        end

        args[role .. "_header"] = {
            type = "header",
            name = roleName,
            order = order,
        }
        order = order + 1

        local roleClasses = Utils.GetRoleClassList(role)
        for _, info in ipairs(roleClasses) do
            local key = info.key
            local label = info.label or key
            if info.sublabel and info.sublabel ~= "" then
                label = label .. " (" .. info.sublabel .. ")"
            end

            args[key] = {
                type = "input",
                name = label,
                desc = L and L["TT_ClassAlias"],
                order = order,
                width = "default",
                get = function()
                    if not RaidKeeper.db or not RaidKeeper.db.profile then return "" end
                    local s = RaidKeeper.db.profile
                    if not s then return "" end
                    s.classAliases = s.classAliases or {}
                    return s.classAliases[key] or ""
                end,
                set = function(info, value)
                    if not RaidKeeper.db then return end
                    RaidKeeper.db.profile = RaidKeeper.db.profile or {}
                    RaidKeeper.db.profile.classAliases = RaidKeeper.db.profile.classAliases or {}
                    RaidKeeper.db.profile.classAliases[key] = tostring(value or "")
                    RaidKeeper:UpdateMsgPlayersToSearch()
                end,
            }

            order = order + 1
        end

        -- Special tanks (not classes), at the end of the tank section
        if role == "tank" then
            for _, info in ipairs(Utils.GetSpecialTankList()) do
                local key = info.key
                args[key] = {
                    type = "input",
                    name = info.label or key,
                    desc = L and L["TT_ClassAlias"],
                    order = order,
                    width = "default",
                    get = function()
                        if not RaidKeeper.db or not RaidKeeper.db.profile then return "" end
                        local s = RaidKeeper.db.profile
                        s.classAliases = s.classAliases or {}
                        return s.classAliases[key] or ""
                    end,
                    set = function(_, value)
                        if not RaidKeeper.db then return end
                        RaidKeeper.db.profile = RaidKeeper.db.profile or {}
                        RaidKeeper.db.profile.classAliases = RaidKeeper.db.profile.classAliases or {}
                        RaidKeeper.db.profile.classAliases[key] = tostring(value or "")
                        RaidKeeper:UpdateMsgPlayersToSearch()
                    end,
                }
                order = order + 1
            end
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
        name = "|cffFF4040" .. L["OP_ResetAlias"] .. "|r",
        desc = L["TT_ResetAlias"],
        order = order,
        width = "default",
        func = function()
            if not RaidKeeper.db or not RaidKeeper.db.profile then return end
            RaidKeeper.db.profile.classAliases = {}
            if type(RaidKeeper.RefreshDialogIfOpen) == "function" then
                pcall(function() RaidKeeper:RefreshDialogIfOpen() end)
            end
        end,
    }
    order = order + 1

    return args
end

-- Function that adds a new simple message
function RaidKeeper:AddSingleMessage(text)
    if not self.db or not self.db.profile then return end
    self.db.profile.messages = self.db.profile.messages or {}
    self.db.profile.messages.singleLine = self.db.profile.messages.singleLine or {}

    table.insert(self.db.profile.messages.singleLine, text or "")

    self:RegisterOptions()
    RaidKeeper:RefreshDialogWithDelay("general", "tab_msgSingleline")
end

-- Function that deletes a single message
function RaidKeeper:RemoveSingleMessage(index)
    if not self.db or not self.db.profile or not index then return end
    local t = self.db.profile.messages and self.db.profile.messages.singleLine
    if not t or not t[index] then return end

    table.remove(t, index)

    self:RegisterOptions()
    RaidKeeper:RefreshDialogWithDelay("general", "tab_msgSingleline")
end

-- Function that builds options for adding multiple one-line messages
function RaidKeeper:BuildSingleLineMessagesArgs(baseOrder)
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
                if not RaidKeeper.db or not RaidKeeper.db.profile or not RaidKeeper.db.profile.messages then return "" end
                local tbl = RaidKeeper.db.profile.messages.singleLine
                return (tbl and tbl[idx]) and tostring(tbl[idx]) or ""
            end,
            set = function(info, value)
                if not RaidKeeper.db or not RaidKeeper.db.profile then return end
                RaidKeeper.db.profile.messages = RaidKeeper.db.profile.messages or {}
                RaidKeeper.db.profile.messages.singleLine = RaidKeeper.db.profile.messages.singleLine or {}
                RaidKeeper.db.profile.messages.singleLine[idx] = value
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
                if RaidKeeper.db and RaidKeeper.db.profile and RaidKeeper.db.profile.messages and RaidKeeper.db.profile.messages.singleLine then
                    text = RaidKeeper.db.profile.messages.singleLine[idx] or ""
                end
                RaidKeeper:SendMsgSingleLine(text)
            end,
        }
        order = order + 1

        args["remove_msgSingleLine" .. idx] = {
            type = "execute",
            name = L["Remove"],
            order = order,
            width = "half",
            func = function()
                RaidKeeper:RemoveSingleMessage(idx)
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
            RaidKeeper:AddSingleMessage("")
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
function RaidKeeper:SendMsgSingleLine(text)
    local isInRaid, _, _ = self:HasRaidSendPermission()

    if not isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaid"])
        return
    end

    if not text or text == "" then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NoMessageConfigured"])
        return
    end

    if #text > 255 then
        text = text:sub(1, 255)
    end
    self:SendMessageRaid(text)
end

-- Function that sends a multi-line message to the chat
function RaidKeeper:SendMsgMultiLine(text)
    local isInRaid, memberType, _ = self:HasRaidSendPermission()
    if not isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaid"])
        return
    end
    if memberType == "LEADER" or memberType == "OFFICER" then
        RaidKeeper:ProcessMultiLineMessageSending(text)
    else
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaidLeaderOrOfficer"])
    end
end

-- Function that processes the multi-line message, splits it into lines and sends them with a delay to avoid spamming issues
function RaidKeeper:ProcessMultiLineMessageSending(text)
    if not text or text == "" then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NoMessageConfigured"])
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
                self:SendMessageRaid(m)
            end)
        end
    else
        for _, m in ipairs(msgs) do
            local status = self:SendMessageRaid(m)
            if not status then
                return
            end
        end
    end
end

-- Function that initializes the rules database structure based on the available instances and difficulties
function RaidKeeper:InitializeRulesDB()
    if not self.db.profile.rules then
        self.db.profile.rules = {}
    end
    local instances = Utils.GetInfoInstances()
    for instanceKey, instanceData in pairs(instances) do
        if not self.db.profile.rules[instanceKey] then
            self.db.profile.rules[instanceKey] = {}
        end
        for levelKey, _ in pairs(instanceData.levels) do
            if not self.db.profile.rules[instanceKey][levelKey] then
                self.db.profile.rules[instanceKey][levelKey] = ""
            end
        end
    end
end

-- Function that builds the raid rules sections for each instance and difficulty available
function RaidKeeper:BuildRaidRulesArgs(baseOrder)
    local args = {}
    local instances = Utils.GetInfoInstances()
    baseOrder = baseOrder or 30

    local instanceOrder = {
        "theObsidianSanctum",
        "naxxramas",
        "ulduar",
        "trialOfTheCrusader",
        "vaultOfArchavon",
        "icecrownCitadel",
        "theRubySanctum",
    }

    for _, instanceKey in ipairs(instanceOrder) do
        local instanceData = instances[instanceKey]

        if instanceData then
            args[instanceKey] = {
                type = "group",
                name = instanceData.label,
                order = baseOrder,
                childGroups = "tab",
                args = {},
            }

            local levelOrder = { "l1", "l2", "l3", "l4" }
            local tabOrder = 1

            for _, levelKey in ipairs(levelOrder) do
                local levelData = instanceData.levels[levelKey]

                if levelData then
                    local tabValue = type(levelData.value) == "function" and levelData.value() or levelData.value
                    
                    args[instanceKey].args[tabValue] = {
                        type = "group",
                        name = tabValue,
                        order = tabOrder,
                        args = {
                            description = {
                                type = "description",
                                name = L["RulesFor"] .. instanceData.label .. " " .. tabValue,
                                order = 1,
                                width = "full",
                            },
                            rules = {
                                type = "input",
                                name = "",
                                desc = L["TT_Rules"],
                                order = 2,
                                multiline = true,
                                width = "full",
                                get = function()
                                    return self.db.profile.rules[instanceKey][levelKey]
                                end,
                                set = function(info, value)
                                    self.db.profile.rules[instanceKey][levelKey] = value
                                end,
                            },
                            expand_rules = {
                                type = "execute",
                                name = L["Expand"],
                                -- Without tooltip: it would stay over the expanded editor
                                descStyle = "inline",
                                order = 3,
                                width = "default",
                                func = function()
                                    RaidKeeper:ShowExpandedEditor(
                                        L["RulesFor"] .. instanceData.label .. " " .. tabValue,
                                        self.db.profile.rules[instanceKey][levelKey],
                                        function(text)
                                            self.db.profile.rules[instanceKey][levelKey] = text
                                            RaidKeeper:RefreshDialogIfOpen()
                                        end
                                    )
                                end,
                            },
                            launch_rules = {
                                type = "execute",
                                name = L["LaunchRules"],
                                order = 4,
                                width = "default",
                                func = function()
                                    RaidKeeper:SendMsgRules(self.db.profile.rules[instanceKey][levelKey])
                                end,
                            },
                        },
                    }

                    tabOrder = tabOrder + 1
                end
            end

            baseOrder = baseOrder + 10
        end
    end

    return args
end

-- Function that sends the instance rules to the band chat
function RaidKeeper:SendMsgRules(text)
    local isInRaid, memberType, _ = self:HasRaidSendPermission()
    if not isInRaid then
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaid"])
        return
    end
    if memberType == "LEADER" or memberType == "OFFICER" then
        local guildName = self.db.profile.guildName;
        local instance = self.db.profile.raid.instance
        local instanceLevel = self.db.profile.raid.instanceLevel

        if guildName then
            self:SendMessageRaid(guildName)
        end

        if instance and instanceLevel then
            local level = Utils.GetRaidDifficultyValueIdByKey(instance, instanceLevel)
            self:SendMessageRaid(L["RulesFor"] .. L[instance] .. " " .. level)
        end

        RaidKeeper:ProcessMultiLineMessageSending(text)
    else
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["NotRaidLeaderOrOfficer"])
    end
end
