local LibStub = LibStub
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local AceConfigDialog = LibStub and LibStub("AceConfigDialog-3.0", true)
local AceAddon = LibStub and LibStub("AceAddon-3.0", true)
local AceGUI = LibStub and LibStub("AceGUI-3.0")

local RaidKeeper = nil
if AceAddon then
    RaidKeeper = AceAddon:GetAddon("RaidKeeper", true)
end

if not RaidKeeper then
    RaidKeeper = _G["RaidKeeper"]
end

local L = AceLocale:GetLocale("RaidKeeper")

local DIALOG_NAME = "RaidKeeperDialog"

RaidKeeper.raidHistoryFrame = nil
RaidKeeper.raidHistoryLeftPanel = nil
RaidKeeper.raidHistoryRightPanel = nil
RaidKeeper.selectedHistoryTimestamp = nil
RaidKeeper.editNoteDialog = nil
RaidKeeper.roleSelectorDialog = nil
RaidKeeper.inCombat = RaidKeeper.inCombat or false
RaidKeeper.combatStartTime = RaidKeeper.combatStartTime or nil
RaidKeeper.currentInstanceNameGame = nil
RaidKeeper.currentInstanceKey = nil
RaidKeeper.currentDifficultyID = nil
RaidKeeper.currentMaxPlayers = nil
RaidKeeper.pendingInstanceID = nil
-- Boss fights in progress, by main mob ID: { name, guid, mobID, startTime, lastSeen }
RaidKeeper.engagedBosses = {}
-- Last kill time by boss name, to save only once the encounters with several bosses
RaidKeeper.recentKills = {}

-- Seconds between checks to know if the whole raid has left combat (wipe)
local WIPE_CHECK_INTERVAL = 2

-- Seconds without combat log activity of a boss to consider its fight abandoned
local ENGAGE_TIMEOUT = 120

-- Bosses with their own inactivity timeout (The Lich King: the final cinematic has no combat activity)
local BOSS_ENGAGE_TIMEOUT = {
    [36597] = 240, -- The Lich King
}

-- Bosses whose fight is not discarded when the whole raid is out of combat
-- (The Lich King: at the end Fury of Frostmourne kills the raid before the kill)
local KEEP_FIGHT_OUT_OF_COMBAT = {
    [36597] = true, -- The Lich King
}

-- Minimum seconds of a fight to count it as a wipe (pulls of a few seconds, events of the bosses...)
local MIN_WIPE_DURATION = 20

-- Seconds after which the wipes of a boss that was not killed are forgotten
local PENDING_WIPES_EXPIRATION = 12 * 3600

-- Seconds in which a second kill with the same boss name is ignored (Blood Prince Council, Twin Val'kyr...)
local RECENT_KILL_WINDOW = 300

-- Max lines of the automatic history log saved in RaidKeeper_DB.global.historyLog
local HISTORY_LOG_MAX = 300

-- Bosses after which a reload is offered, to write the history to disk (protection against crashes)
local RELOAD_PROMPT_BOSSES = {
    [36612] = true, -- Lord Marrowgar
    [37813] = true, -- Deathbringer Saurfang
    [36626] = true, -- Festergut
    [36678] = true, -- Professor Putricide
    [37955] = true, -- Blood-Queen Lana'thel
    [36597] = true, -- The Lich King
}

-- Seconds between health checks of the encounters that end without the boss dying
local HEALTH_CHECK_INTERVAL = 1

local SHIP_ORGRIMS_HAMMER = 37215
local SHIP_SKYBREAKER = 37540
local VALITHRIA = 36789

-- Encounters that end without the boss dying, detected by the health of the boss:
-- "depleted": Gunship Battle, the enemy ship stays at 1 HP instead of dying on most cores.
-- "full": Valithria Dreamwalker, the raid wins when she is healed to 100% (if she dies, it is a wipe).
local VICTORY_BY_HEALTH = {
    [SHIP_ORGRIMS_HAMMER] = "depleted",
    [SHIP_SKYBREAKER] = "depleted",
    [VALITHRIA] = "full",
}

-- Other units that show the health of the boss (Valithria seen from inside the Dream)
local HEALTH_UNIT_ALIASES = {
    [37950] = VALITHRIA, -- Valithria Dreamwalker (Phased)
}

-- Victory yells, by boss (english client texts)
local VICTORY_YELLS = {
    [SHIP_ORGRIMS_HAMMER] = {
        ["Don't say I didn't warn ya, scoundrels! Onward, brothers and sisters!"] = true, -- Muradin, Alliance victory
        ["¡No digáis que no lo avisé, sinvergüenzas! Adelante, hermanos."] = true, -- Muradin, Alliance victory (esES)
    },
    [SHIP_SKYBREAKER] = {
        ["The Alliance falter. Onward to the Lich King!"] = true, -- Saurfang, Horde victory
        ["La Alianza retrocede. ¡Hacia el Rey Exánime!"] = true, -- Saurfang, Horde victory (esES)
    },
    [VALITHRIA] = {
        ["I AM RENEWED! Ysera grant me the favor to lay these foul creatures to rest!"] = true,
        ["¡ESTOY RENOVADA! Ysera, haz que estas asquerosas criaturas descansen."] = true, -- esES
    },
}

-- Spells that the boss casts when the raid wins, by boss
local VICTORY_SPELLS = {
    [VALITHRIA] = { [71189] = true }, -- Dreamwalker's Rage
}

local BOSS_UNITS = { "boss1", "boss2", "boss3", "boss4" }

-- Encounters that start by an event (talking to an NPC, a script...) and not by a pull: who touches the boss first means nothing
local PULL_BY_EVENT = {
    [SHIP_ORGRIMS_HAMMER] = true,
    [SHIP_SKYBREAKER] = true,
    [VALITHRIA] = true,
    [37813] = true, -- Deathbringer Saurfang
    [36853] = true, -- Sindragosa (lands after her guards die)
    [36597] = true, -- The Lich King
    [39863] = true, -- Halion (starts by himself 30 seconds after the raid gets close)
    [33113] = true, -- Flame Leviathan
    [33186] = true, -- Razorscale
    [33350] = true, -- Mimiron
    [33288] = true, -- Yogg-Saron
}
-- Instances whose encounters all start by an event (Trial of the Crusader: talking to Barrett)
local PULL_BY_EVENT_INSTANCES = {
    trialOfTheCrusader = true,
}
-- Seconds during which a pull waits for the fight it starts, and during which another pull of the same encounter is ignored
local PULL_WINDOW = 10
-- Seconds after the end of the pull countdown during which it is still compared with the pull
local PULL_COUNTDOWN_EXPIRATION = 30
-- Seconds that the first contact with a boss waits for the boss to enter combat; without combat it is discarded (Hunter's Mark
-- and other spells that do not start the fight)
local PULL_CONFIRM_WINDOW = 3
local PULL_CONFIRM_INTERVAL = 0.5
-- Seconds that a spell can take to reach the boss after its cast (Starfire, Frostbolt...)
local PULL_PROJECTILE_TIME = 1.5
-- Seconds before a pull by proximity during which the members that enter combat are shown in the diagnostic log
local PULL_COMBAT_ENTRY_WINDOW = 5
-- Seconds after a pull by proximity of the second check of the target and the threat of the boss
local PULL_DIAGNOSTIC_DELAY = 1
-- Seconds after a pull by proximity during which the first hit of the group is shown in the diagnostic log
local PULL_FIRST_HIT_WINDOW = 3

-- WoW only writes the SavedVariables on logout or reload, so a crash loses the history of the session
StaticPopupDialogs["RAIDKEEPER_RELOAD_AFTER_BOSS"] = {
    text = L["ConfirmReloadAfterBoss"],
    button1 = L["Yes"],
    button2 = L["No"],
    OnAccept = function()
        ReloadUI()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["RAIDKEEPER_CLEAR_HISTORY"] = {
    text = L["ConfirmClearHistory"],
    button1 = L["Yes"],
    button2 = L["No"],
    OnAccept = function()
        RaidKeeper:ClearAllHistory()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
    preferredIndex = 3,
}

-- Function that deletes all the raid history (all the characters of the account) and the data waiting to be added to it
function RaidKeeper:ClearAllHistory()
    wipe(self.db.profile.history)
    self.db.profile.pendingWipes = nil
    self.pendingInstanceID = nil
    self.selectedHistoryTimestamp = nil

    self:RefreshHistoryList()
    self:ShowEmptyPlayerList()
    Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. L["HistoryCleared"])
end

-- Function to show the raid history frame
function RaidKeeper:ShowRaidHistoryFrame()
    local open = false
    if AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames[DIALOG_NAME] then
        open = true
    end
    if open then
        AceConfigDialog:Close(DIALOG_NAME)
    end

    self:InitializeHistory()

    if self.raidHistoryFrame then
        -- Replaced by the new one: closing it must not show the window of the player again
        self.reopeningRaidHistory = true
        self.raidHistoryFrame:Release()
        self.reopeningRaidHistory = nil
        self.raidHistoryFrame = nil
    end
    self.historyFrameMinimized = nil

    -- Main frame
    local frame = AceGUI:Create("Frame")
    frame:SetTitle(L["RaidHistory"])
    frame:SetStatusText(L["RaidHistoryStatus"])
    frame:SetLayout("Fill")
    frame:SetWidth(900)
    frame:SetHeight(600)

    local frameWidget = frame.frame
    if frameWidget then
        _G["RaidKeeperHistoryFrame"] = frameWidget
        -- The frame is recorded in the global table of special frames so that it can be closed by pressing the ESC key
        local found = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "RaidKeeperHistoryFrame" then
                found = true
                break
            end
        end
        if not found then
            tinsert(UISpecialFrames, "RaidKeeperHistoryFrame")
        end
        -- Hide the resize button
        frameWidget:SetResizable(false)
        if frameWidget.sizer_se then frameWidget.sizer_se:Hide() end
        if frameWidget.sizer_s then frameWidget.sizer_s:Hide() end
        if frameWidget.sizer_e then frameWidget.sizer_e:Hide() end
    end

    frame:SetCallback("OnClose", function(widget)
        -- Hidden while the bosses window is open: it is kept to show it again when that window is closed
        if self.historyFrameMinimized then return end
        AceGUI:Release(widget)
        self.raidHistoryFrame = nil
        self.selectedHistoryTimestamp = nil
        if not self.reopeningRaidHistory then
            self:RestorePlayerHistoryFrame()
        end
    end)

    -- Main container
    local mainContainer = AceGUI:Create("SimpleGroup")
    mainContainer:SetLayout("Flow")
    mainContainer:SetFullWidth(true)
    mainContainer:SetFullHeight(true)
    frame:AddChild(mainContainer)

    -- Left panel
    local leftPanel = AceGUI:Create("SimpleGroup")
    leftPanel:SetLayout("Fill")
    leftPanel:SetWidth(320)
    leftPanel:SetFullHeight(true)
    mainContainer:AddChild(leftPanel)

    local leftContainer = AceGUI:Create("SimpleGroup")
    leftContainer:SetLayout("List")
    leftContainer:SetFullWidth(true)
    leftContainer:SetFullHeight(true)
    leftPanel:AddChild(leftContainer)

    local leftTitle = AceGUI:Create("Heading")
    leftTitle:SetFullWidth(true)
    leftContainer:AddChild(leftTitle)

    -- Right panel
    local rightPanel = AceGUI:Create("SimpleGroup")
    rightPanel:SetLayout("Fill")
    rightPanel:SetWidth(540)
    rightPanel:SetFullHeight(true)
    mainContainer:AddChild(rightPanel)

    local rightContainer = AceGUI:Create("SimpleGroup")
    rightContainer:SetLayout("List")
    rightContainer:SetFullWidth(true)
    rightContainer:SetFullHeight(true)
    rightPanel:AddChild(rightContainer)

    local rightTitle = AceGUI:Create("Heading")
    rightTitle:SetFullWidth(true)
    rightContainer:AddChild(rightTitle)

    self.raidHistoryFrame = frame
    self.raidHistoryLeftPanel = leftContainer
    self.raidHistoryRightPanel = rightContainer

    self:RefreshHistoryList()
    self:ShowEmptyPlayerList()
end

-- Function to refresh the raid history list in the left panel
function RaidKeeper:RefreshHistoryList()
    if not self.raidHistoryLeftPanel then return end

    self.raidHistoryLeftPanel:ReleaseChildren()

    local leftTitle = AceGUI:Create("Heading")
    leftTitle:SetText(L["SavedRaids"])
    leftTitle:SetFullWidth(true)
    self.raidHistoryLeftPanel:AddChild(leftTitle)

    local container = AceGUI:Create("SimpleGroup")
    container:SetLayout("Fill")
    container:SetFullWidth(true)
    container:SetHeight(515)
    self.raidHistoryLeftPanel:AddChild(container)

    local scroll = AceGUI:Create("ScrollFrame")
    scroll:SetLayout("List")
    scroll:SetFullWidth(true)
    scroll:SetFullHeight(true)
    container:AddChild(scroll)
    self.raidHistoryListScroll = scroll

    -- Raid history is obtained from the database and sorted by date (newest first)
    local historyList = self:GetHistoryList()

    if #historyList == 0 then
        local noDataLabel = AceGUI:Create("Label")
        noDataLabel:SetText("     " .. L["NoRaidHistory"])
        noDataLabel:SetFullWidth(true)
        scroll:AddChild(noDataLabel)
        return
    end

    for _, entry in ipairs(historyList) do
        local timestamp = entry.timestamp
        local data = entry.data

        local instanceName = Utils.GetInstanceValueByKey(data.instance)
        local instanceIcon = Utils.GetInstanceIconByKey(data.instance)
        local isSelected = (self.selectedHistoryTimestamp == timestamp)

        local itemGroup = AceGUI:Create("SimpleGroup")
        itemGroup:SetLayout("Flow")
        itemGroup:SetFullWidth(true)
        scroll:AddChild(itemGroup)

        local icon = AceGUI:Create("Icon")
        icon:SetImage(instanceIcon or "Interface\\Icons\\INV_Misc_QuestionMark")
        icon:SetImageSize(24, 24)
        icon:SetWidth(32)
        icon:SetCallback("OnClick", function()
            self.selectedHistoryTimestamp = timestamp
            self:RefreshPlayerList()
            self:RefreshHistoryList()
        end)
        itemGroup:AddChild(icon)

        local raidLabel = AceGUI:Create("InteractiveLabel")
        local textColor = isSelected and "|cff00FF00" or "|cffFFD700"
        local subTextColor = isSelected and "|cff80FF80" or "|cff888888"
        local characterName = data.character and data.character:match("^([^-]+)")
        local displayText = string.format("%s%s %s|r\n%s%s%s|r",
            textColor,
            instanceName or L["Unknown"],
            data.difficulty or "",
            subTextColor,
            data.dateTime or data.date,
            characterName and (" - " .. characterName) or ""
        )

        raidLabel:SetText(displayText)
        raidLabel:SetWidth(255)
        raidLabel:SetCallback("OnClick", function()
            self.selectedHistoryTimestamp = timestamp
            self:RefreshPlayerList()
            self:RefreshHistoryList()
        end)

        -- Mouseover highlight: yellow gradient that fades from left to right (light yellow on the selected raid)
        raidLabel:SetHighlight("Interface\\Buttons\\WHITE8X8")
        if isSelected then
            raidLabel.highlight:SetGradientAlpha("HORIZONTAL", 1.0, 1.0, 0.6, 0.45, 1.0, 1.0, 0.6, 0.0)
        else
            raidLabel.highlight:SetGradientAlpha("HORIZONTAL", 0.6, 0.5, 0.0, 0.45, 0.6, 0.5, 0.0, 0.0)
        end
        -- AceGUI reuses the widgets (also for other add-ons), so the gradient is removed when it is released
        raidLabel:SetCallback("OnRelease", function(widget)
            widget.highlight:SetGradientAlpha("HORIZONTAL", 1, 1, 1, 1, 1, 1, 1, 1)
        end)

        itemGroup:AddChild(raidLabel)
    end
end

-- Function that returns the boss kills of a raid history that have the list of players present, sorted by kill order
-- (the kills saved before this feature do not have it)
local function getKillsWithAttendance(history)
    local kills = {}
    for _, kill in ipairs(history.bossKills or {}) do
        if kill.players then
            tinsert(kills, kill)
        end
    end
    table.sort(kills, function(a, b)
        return (tonumber(a.order) or 0) < (tonumber(b.order) or 0)
    end)
    return kills
end

-- Function that returns the attendance text of a player: at how many bosses was present, and the first and last of them
local function getAttendanceText(kills, playerName)
    local attended, first, last = 0, nil, nil
    for _, kill in ipairs(kills) do
        for _, name in ipairs(kill.players) do
            if name == playerName then
                attended = attended + 1
                first = first or kill.name
                last = kill.name
                break
            end
        end
    end

    local total = #kills
    if attended == 0 then
        return string.format("|cff808080%d/%d %s (%s)|r", attended, total, L["Bosses"], L["AttendanceNone"])
    elseif attended == total then
        return string.format("|cff00FF00%d/%d %s (%s)|r", attended, total, L["Bosses"], L["AttendanceAll"])
    elseif first == last then
        return string.format("|cffFFD700%d/%d %s (%s)|r", attended, total, L["Bosses"], first)
    end
    return string.format("|cffFFD700%d/%d %s (%s - %s)|r", attended, total, L["Bosses"], first, last)
end

-- Function to refresh the player list in the right panel
function RaidKeeper:RefreshPlayerList()
    if not self.raidHistoryRightPanel or not self.selectedHistoryTimestamp then
        self:ShowEmptyPlayerList()
        return
    end

    self.raidHistoryRightPanel:ReleaseChildren()

    local history = self.db.profile.history[self.selectedHistoryTimestamp]

    if not history then
        self:ShowEmptyPlayerList()
        return
    end

    local rightTitle = AceGUI:Create("Heading")
    rightTitle:SetText(L["RaidDetails"])
    rightTitle:SetFullWidth(true)
    self.raidHistoryRightPanel:AddChild(rightTitle)

    local container = AceGUI:Create("SimpleGroup")
    container:SetLayout("Fill")
    container:SetFullWidth(true)
    container:SetHeight(512)
    self.raidHistoryRightPanel:AddChild(container)

    local scroll = AceGUI:Create("ScrollFrame")
    scroll:SetLayout("List")
    scroll:SetFullWidth(true)
    scroll:SetFullHeight(true)
    container:AddChild(scroll)

    -- Raid information
    local characterName = history.character and history.character:match("^([^-]+)")
    local titleText = "  |cffFFD700" .. history.instanceName .. "|r"
    if characterName then
        titleText = titleText .. " |cffFFFFFF- " .. characterName .. "|r"
    end

    local titleLabel = AceGUI:Create("Label")
    titleLabel:SetText(titleText)
    titleLabel:SetFullWidth(true)
    titleLabel:SetFontObject(GameFontNormalLarge)
    scroll:AddChild(titleLabel)

    -- Count players, and how many are from the guild
    local count, guildCount = 0, 0
    for _, player in pairs(history.players) do
        count = count + 1
        if player.guild then
            guildCount = guildCount + 1
        end
    end

    local startText = history.timestamp and Utils.FormatDateTime(history.timestamp) or history.dateTime or "-"
    local endText = history.endTime and Utils.FormatDateTime(history.endTime) or "-"

    local dateEventLabel = AceGUI:Create("Label")
    dateEventLabel:SetText("   " .. L["StartDate"] .. startText .. " - " .. L["EndDate"] .. endText)
    dateEventLabel:SetFullWidth(true)
    scroll:AddChild(dateEventLabel)

    local numPlayersLabel = AceGUI:Create("Label")
    numPlayersLabel:SetText("   " .. L["PlayersRegistered"] .. count .. " (" .. L["FromGuild"] .. guildCount .. ")")
    numPlayersLabel:SetFullWidth(true)
    scroll:AddChild(numPlayersLabel)

    local instanceIDText = (history.instanceID and history.instanceID > 0) and tostring(history.instanceID) or "|cff808080(" .. L["Unknown"] .. ")|r"

    local instanceIDLabel = AceGUI:Create("Label")
    instanceIDLabel:SetText("   " .. L["InstanceID"] .. instanceIDText)
    instanceIDLabel:SetFullWidth(true)
    scroll:AddChild(instanceIDLabel)

    local noteEventText = history.note or ""
    if noteEventText == "" then 
        noteEventText = "|cff808080(" .. (L["NoNote"]) .. ")|r" 
    end

    local notaEventLabel = AceGUI:Create("Label")
    notaEventLabel:SetText("   " .. L["Note"] .. ": " .. noteEventText)
    notaEventLabel:SetFullWidth(true)
    scroll:AddChild(notaEventLabel)

    -- Action buttons
    local buttonGroup = AceGUI:Create("SimpleGroup")
    buttonGroup:SetLayout("Flow")
    buttonGroup:SetFullWidth(true)
    scroll:AddChild(buttonGroup)

    -- Separator
    local spacer1 = AceGUI:Create("Label")
    spacer1:SetText(" ")
    spacer1:SetWidth(10)
    buttonGroup:AddChild(spacer1)

    local editNoteEventButton = AceGUI:Create("Button")
    editNoteEventButton:SetText(L["EditNote"])
    editNoteEventButton:SetWidth(100)
    editNoteEventButton:SetCallback("OnClick", function()
        self:ShowEditNoteDialog(history, nil)
    end)
    buttonGroup:AddChild(editNoteEventButton)

    local spacer2 = AceGUI:Create("Label")
    spacer2:SetText(" ")
    spacer2:SetWidth(5)
    buttonGroup:AddChild(spacer2)

    local bossKillsButton = AceGUI:Create("Button")
    bossKillsButton:SetText(L["BossKills"])
    bossKillsButton:SetWidth(100)
    bossKillsButton:SetCallback("OnClick", function()
        self:ShowBossKillsWindow(history)
    end)
    buttonGroup:AddChild(bossKillsButton)

    local spacer4 = AceGUI:Create("Label")
    spacer4:SetText(" ")
    spacer4:SetWidth(5)
    buttonGroup:AddChild(spacer4)

    local exportButton = AceGUI:Create("Button")
    exportButton:SetText(L["Export"])
    exportButton:SetWidth(100)
    exportButton:SetCallback("OnClick", function()
        local exportText = self:GenerateExportText(history)
        self:ShowExportWindow(
            string.format("%s - %s", history.instanceName or "Raid", history.dateTime or ""),
            exportText
        )
    end)
    buttonGroup:AddChild(exportButton)

    -- Separator
    local separator = AceGUI:Create("Heading")
    separator:SetText(L["PlayerList"])
    separator:SetFullWidth(true)
    scroll:AddChild(separator)

    if count == 0 then
        local noPlayers = AceGUI:Create("Label")
        noPlayers:SetText("\n" .. (L["NoPlayers"]))
        noPlayers:SetFullWidth(true)
        scroll:AddChild(noPlayers)
        return
    end

    -- Sort players by name
    local playerList = {}
    for name, data in pairs(history.players) do
        table.insert(playerList, data)
    end

    -- Sort players by role (Tank > Healer > Damager) and then by name alphabetically
    table.sort(playerList, function(a, b)
        local rolePriority = {
            TANK = 1,
            HEALER = 2,
            DAMAGER = 3
        }  
        local roleA = a.role or "DAMAGER"
        local roleB = b.role or "DAMAGER"
        local priorityA = rolePriority[roleA] or 3
        local priorityB = rolePriority[roleB] or 3
        if priorityA == priorityB then
            return a.name < b.name
        end
        return priorityA < priorityB
    end)

    local attendanceKills = getKillsWithAttendance(history)

    -- Show each player
    for _, player in ipairs(playerList) do
        local classColor = Utils.GetClassColor(player.class)

        local playerGroup = AceGUI:Create("InlineGroup")
        playerGroup:SetTitle(classColor .. player.name .. "|r")
        playerGroup:SetLayout("List")
        playerGroup:SetFullWidth(true)
        scroll:AddChild(playerGroup)

        local roleText = player.role or "DAMAGER"
        if roleText == "TANK" then 
            roleText = L["Tank"]
        elseif roleText == "HEALER" then 
            roleText = L["Healer"]
        elseif roleText == "DAMAGER" then 
            roleText = L["DPS"]
        end

        local playerRole = Utils.NormalizeText(player.role, "lower")
        if playerRole == "damager" then playerRole = "dps" end

        local guildText = player.guild and "|cff00FF00Sí|r" or "|cff808080No|r"

        local infoText = string.format("%s: %s | %s: %s | %s: %s",
            L["Class"], Utils.GetClassNameLocale(playerRole, player.class) or "?",
            L["Role"], roleText,
            L["Guild"], guildText)

        local noteText = player.note or ""
        if noteText == "" then 
            noteText = "|cff808080(" .. (L["NoNote"]) .. ")|r" 
        end

        local playerButtonGroup = AceGUI:Create("SimpleGroup")
        playerButtonGroup:SetLayout("Flow")
        playerButtonGroup:SetFullWidth(true)
        playerGroup:AddChild(playerButtonGroup)

        local playerGroupLeft = AceGUI:Create("SimpleGroup")
        playerGroupLeft:SetLayout("List")
        playerGroupLeft:SetWidth(308)
        playerButtonGroup:AddChild(playerGroupLeft)

        local infoLabel = AceGUI:Create("Label")
        infoLabel:SetText(infoText)
        infoLabel:SetFullWidth(true)
        playerGroupLeft:AddChild(infoLabel)

        if #attendanceKills > 0 then
            local attendanceLabel = AceGUI:Create("Label")
            attendanceLabel:SetText(L["Attendance"] .. ": " .. getAttendanceText(attendanceKills, player.name))
            attendanceLabel:SetFullWidth(true)
            playerGroupLeft:AddChild(attendanceLabel)
        end

        local noteLabel = AceGUI:Create("Label")
        noteLabel:SetText((L["Note"]) .. ": " .. noteText)
        noteLabel:SetFullWidth(true)
        playerGroupLeft:AddChild(noteLabel)

        local playerGroupRight = AceGUI:Create("SimpleGroup")
        playerGroupRight:SetLayout("Flow")
        playerGroupRight:SetWidth(190)
        playerButtonGroup:AddChild(playerGroupRight)

        local changeRoleButton = AceGUI:Create("Button")
        changeRoleButton:SetText(L["ChangeRole"])
        changeRoleButton:SetWidth(95)
        changeRoleButton:SetCallback("OnClick", function()
            self:ShowRoleSelector(player)
        end)
        playerGroupRight:AddChild(changeRoleButton)

        local editNoteButton = AceGUI:Create("Button")
        editNoteButton:SetText(L["EditNote"])
        editNoteButton:SetWidth(95)
        editNoteButton:SetCallback("OnClick", function()
            self:ShowEditNoteDialog(nil, player)
        end)
        playerGroupRight:AddChild(editNoteButton)
    end
end

-- Function to show empty player list message
function RaidKeeper:ShowEmptyPlayerList()
    if not self.raidHistoryRightPanel then return end

    self.raidHistoryRightPanel:ReleaseChildren()

    local rightTitle = AceGUI:Create("Heading")
    rightTitle:SetText(L["RaidDetails"])
    rightTitle:SetFullWidth(true)
    self.raidHistoryRightPanel:AddChild(rightTitle)

    local label = AceGUI:Create("Label")
    label:SetText("\n\n\n     " .. (L["SelectRaid"]))
    label:SetFullWidth(true)
    label:SetFontObject(GameFontNormal)
    self.raidHistoryRightPanel:AddChild(label)
end

-------------------------------------------------
-- History by player
-------------------------------------------------

-- Function that returns the text of a role
local function getRoleText(role)
    if role == "TANK" then
        return L["Tank"]
    elseif role == "HEALER" then
        return L["Healer"]
    end
    return L["DPS"]
end

-- Function that returns the names of every player of the saved raids, sorted, to suggest them when writing
local function getHistoryPlayerNames()
    local seen, names = {}, {}
    for _, history in pairs(RaidKeeper.db.profile.history or {}) do
        for _, player in pairs(history.players or {}) do
            if player.name and not seen[player.name] then
                seen[player.name] = true
                tinsert(names, player.name)
            end
        end
    end
    table.sort(names)
    return names
end

-- Function that completes the name being written with the first player of the history that starts with it. The completed
-- part stays selected, so writing another letter replaces it
local function autocompleteHistoryPlayer(editBox)
    local text = editBox:GetText()
    if text == "" or editBox:GetCursorPosition() ~= string.len(text) then return end

    local lowerText = string.lower(text)
    for _, name in ipairs(getHistoryPlayerNames()) do
        if string.len(name) > string.len(text) and string.lower(string.sub(name, 1, string.len(text))) == lowerText then
            editBox:SetText(text .. string.sub(name, string.len(text) + 1))
            editBox:HighlightText(string.len(text), string.len(name))
            editBox:SetCursorPosition(string.len(text))
            return
        end
    end
end

-- Function that returns the raids of the history in which a player took part (newest first), with the data of the player
-- in each one. The name is compared without upper or lower case
function RaidKeeper:GetPlayerHistory(playerName)
    local lowerName = string.lower(playerName or "")
    local raids = {}
    for _, entry in ipairs(self:GetHistoryList()) do
        for _, player in pairs(entry.data.players or {}) do
            if player.name and string.lower(player.name) == lowerName then
                tinsert(raids, { timestamp = entry.timestamp, history = entry.data, player = player })
                break
            end
        end
    end
    return raids
end

-- Function that shows in the window the raids of the player written in the search box
function RaidKeeper:RefreshPlayerHistory(playerName)
    local frame = self.playerHistoryFrame
    if not frame then return end

    local list = frame.listContainer
    list:ReleaseChildren()

    playerName = string.trim(playerName or "")
    frame.searchName = playerName
    if playerName == "" then
        frame.listHeading:SetText("")
        list:DoLayout()
        return
    end

    local raids = self:GetPlayerHistory(playerName)
    if #raids == 0 then
        frame.listHeading:SetText("")
        local empty = AceGUI:Create("Label")
        empty:SetText("\n|cff808080" .. string.format(L["PlayerHistoryNotFound"], playerName) .. "|r")
        empty:SetFullWidth(true)
        list:AddChild(empty)
        list:DoLayout()
        return
    end

    -- The name as it is saved (with its upper case), colored by its class
    local lastPlayer = raids[1].player
    local coloredName = Utils.GetClassColor(lastPlayer.class) .. lastPlayer.name .. "|r"
    if #raids == 1 then
        frame.listHeading:SetText(string.format(L["PlayerHistoryTitleOne"], coloredName))
    else
        frame.listHeading:SetText(string.format(L["PlayerHistoryTitle"], coloredName, #raids))
    end

    -- Summary of the roles played
    local roleCounts = { TANK = 0, HEALER = 0, DAMAGER = 0 }
    for _, raid in ipairs(raids) do
        local role = raid.player.role
        if role ~= "TANK" and role ~= "HEALER" then role = "DAMAGER" end
        roleCounts[role] = roleCounts[role] + 1
    end
    local roleTexts = {}
    for _, role in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
        if roleCounts[role] > 0 then
            tinsert(roleTexts, getRoleText(role) .. " " .. roleCounts[role])
        end
    end
    local summary = AceGUI:Create("Label")
    summary:SetText("  " .. L["PlayerHistoryRoles"] .. ": " .. table.concat(roleTexts, ", "))
    summary:SetFullWidth(true)
    list:AddChild(summary)

    for _, raid in ipairs(raids) do
        local history, player = raid.history, raid.player

        local characterName = history.character and history.character:match("^([^-]+)")
        local raidGroup = AceGUI:Create("InlineGroup")
        raidGroup:SetTitle(string.format("|cffFFD700%s %s|r |cff888888- %s%s|r",
            Utils.GetInstanceValueByKey(history.instance) or history.instanceName or L["Unknown"],
            history.difficulty or "",
            history.dateTime or history.date or "-",
            characterName and (" - " .. characterName) or ""))
        raidGroup:SetLayout("Flow")
        raidGroup:SetFullWidth(true)
        list:AddChild(raidGroup)

        -- Data of the player on the left, button to open the raid on the right
        local raidGroupLeft = AceGUI:Create("SimpleGroup")
        raidGroupLeft:SetLayout("List")
        -- Relative widths: the space inside the box depends on the scroll bar, with fixed widths the button goes below
        raidGroupLeft:SetRelativeWidth(0.78)
        raidGroup:AddChild(raidGroupLeft)

        local playerRole = Utils.NormalizeText(player.role, "lower")
        if playerRole == "damager" then playerRole = "dps" end
        local guildText = player.guild and ("|cff00FF00" .. L["Yes"] .. "|r") or ("|cff808080" .. L["No"] .. "|r")

        local infoLabel = AceGUI:Create("Label")
        infoLabel:SetText(string.format("%s: %s | %s: %s | %s: %s",
            L["Class"], Utils.GetClassNameLocale(playerRole, player.class) or "?",
            L["Role"], getRoleText(player.role),
            L["Guild"], guildText))
        infoLabel:SetFullWidth(true)
        raidGroupLeft:AddChild(infoLabel)

        local attendanceKills = getKillsWithAttendance(history)
        if #attendanceKills > 0 then
            local attendanceLabel = AceGUI:Create("Label")
            attendanceLabel:SetText(L["Attendance"] .. ": " .. getAttendanceText(attendanceKills, player.name))
            attendanceLabel:SetFullWidth(true)
            raidGroupLeft:AddChild(attendanceLabel)
        end

        local noteText = player.note or ""
        if noteText == "" then
            noteText = "|cff808080(" .. L["NoNote"] .. ")|r"
        end
        local noteLabel = AceGUI:Create("Label")
        noteLabel:SetText(L["Note"] .. ": " .. noteText)
        noteLabel:SetFullWidth(true)
        raidGroupLeft:AddChild(noteLabel)

        -- The button goes inside a group, like the buttons of the raid history (the skins of ElvUI draw it right)
        local raidGroupRight = AceGUI:Create("SimpleGroup")
        raidGroupRight:SetLayout("Flow")
        raidGroupRight:SetRelativeWidth(0.2)
        raidGroup:AddChild(raidGroupRight)

        local timestamp = raid.timestamp
        local viewRaidButton = AceGUI:Create("Button")
        viewRaidButton:SetText(L["ViewRaid"])
        viewRaidButton:SetFullWidth(true)
        viewRaidButton:SetCallback("OnClick", function()
            RaidKeeper:OpenRaidFromPlayerHistory(timestamp)
        end)
        raidGroupRight:AddChild(viewRaidButton)
    end
    list:DoLayout()
end

-- Function that opens a raid in the raid history window to edit it. The window of the player is hidden meanwhile, and shown
-- again (with the changes) when the raid history is closed
function RaidKeeper:OpenRaidFromPlayerHistory(timestamp)
    if self.playerHistoryFrame then
        self.playerHistoryMinimized = true
        self.playerHistoryFrame.frame:Hide()
    end

    self:ShowRaidHistoryFrame()
    self.selectedHistoryTimestamp = timestamp
    self:RefreshPlayerList()
    self:RefreshHistoryList()

    -- The list of raids is scrolled to the opened raid (the scroll goes from 0 to 1000). It waits for the list to be drawn,
    -- before it has no height and the scroll does nothing
    local historyList = self:GetHistoryList()
    local scroll = self.raidHistoryListScroll
    if not scroll or #historyList < 2 then return end
    for index, entry in ipairs(historyList) do
        if entry.timestamp == timestamp then
            local value = math.floor((index - 1) / (#historyList - 1) * 1000)
            self:ScheduleTimer(function()
                if RaidKeeper.raidHistoryListScroll == scroll and scroll.scrollBarShown then
                    scroll.scrollbar:SetValue(value)
                end
            end, 0.1)
            break
        end
    end
end

-- Function that shows again the window of the player hidden to edit a raid, with its search updated
function RaidKeeper:RestorePlayerHistoryFrame()
    if not self.playerHistoryMinimized then return end
    self.playerHistoryMinimized = nil
    local frame = self.playerHistoryFrame
    if frame then
        frame.frame:Show()
        self:RefreshPlayerHistory(frame.searchName)
    end
end

-- Function that shows the window to search the raids of a player. If a name is given, it is searched at once
function RaidKeeper:ShowPlayerHistoryFrame(playerName)
    if AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames[DIALOG_NAME] then
        AceConfigDialog:Close(DIALOG_NAME)
    end

    self:InitializeHistory()

    self.playerHistoryMinimized = nil
    if self.playerHistoryFrame then
        AceGUI:Release(self.playerHistoryFrame)
        self.playerHistoryFrame = nil
    end

    local frame = AceGUI:Create("Frame")
    frame:SetTitle(L["PlayerHistory"])
    frame:SetLayout("Flow")
    frame:SetWidth(620)
    frame:SetHeight(560)
    frame:SetStatusText("")
    frame:SetCallback("OnClose", function(widget)
        -- Hidden while a raid is edited in the raid history: it is kept to show it again
        if RaidKeeper.playerHistoryMinimized then return end
        AceGUI:Release(widget)
        RaidKeeper.playerHistoryFrame = nil
    end)
    self.playerHistoryFrame = frame

    -- Configure to close with ESC
    _G["RaidKeeperPlayerHistoryFrame"] = frame.frame
    local found = false
    for _, name in ipairs(UISpecialFrames) do
        if name == "RaidKeeperPlayerHistoryFrame" then
            found = true
            break
        end
    end
    if not found then
        tinsert(UISpecialFrames, "RaidKeeperPlayerHistoryFrame")
    end

    local description = AceGUI:Create("Label")
    description:SetText(L["DescPlayerHistory"])
    description:SetFullWidth(true)
    frame:AddChild(description)

    local input = AceGUI:Create("EditBox")
    input:SetLabel(L["CharacterName"])
    input:SetRelativeWidth(0.7)
    input:DisableButton(true)
    input:SetUserData("raidKeeperPlayerAutocomplete", true)
    frame:AddChild(input)

    local search = AceGUI:Create("Button")
    search:SetText(L["Search"])
    search:SetRelativeWidth(0.28)
    frame:AddChild(search)

    input:SetCallback("OnEnterPressed", function(_, _, text)
        RaidKeeper:RefreshPlayerHistory(text)
    end)
    search:SetCallback("OnClick", function()
        RaidKeeper:RefreshPlayerHistory(input:GetText())
    end)

    -- The edit box of AceGUI is shared by all the add-ons, the autocomplete only works while it belongs to this window
    local editBox = input.editbox
    if not editBox.raidKeeperPlayerAutocomplete then
        editBox.raidKeeperPlayerAutocomplete = true
        editBox:HookScript("OnChar", function(box)
            if box.obj and box.obj:GetUserData("raidKeeperPlayerAutocomplete") then
                autocompleteHistoryPlayer(box)
            end
        end)
    end

    local heading = AceGUI:Create("Heading")
    heading:SetFullWidth(true)
    frame:AddChild(heading)
    frame.listHeading = heading

    local list = AceGUI:Create("ScrollFrame")
    list:SetLayout("List")
    list:SetFullWidth(true)
    list:SetFullHeight(true)
    frame:AddChild(list)
    frame.listContainer = list

    if playerName and playerName ~= "" then
        input:SetText(playerName)
        self:RefreshPlayerHistory(playerName)
    else
        -- The version of AceGUI of the add-on has no SetFocus in the edit box widget
        input.editbox:SetFocus()
    end
end

-- Helper frame used to run something one frame later in the window of the diagnostic log
local historyLogDeferFrame

-- Function that returns the diagnostic log as plain text (without color codes or links, so it can be copied clean)
function RaidKeeper:GetHistoryLogText()
    local log = self.db and self.db.global and self.db.global.historyLog
    if not log or #log == 0 then return "", 0 end

    local lines = {}
    for i, line in ipairs(log) do
        local text = tostring(line)
        text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
        text = text:gsub("|r", "")
        text = text:gsub("|H.-|h(.-)|h", "%1")
        lines[i] = text
    end
    return table.concat(lines, "\n"), #log
end

-- Function that shows a window with the diagnostic log. The text can be selected and copied, but not changed:
-- any change written by the user is undone at once
function RaidKeeper:ShowHistoryLogFrame()
    if AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames[DIALOG_NAME] then
        AceConfigDialog:Close(DIALOG_NAME)
    end

    if self.historyLogFrame then
        AceGUI:Release(self.historyLogFrame)
        self.historyLogFrame = nil
    end

    local frame = AceGUI:Create("Frame")
    frame:SetTitle(L["HistoryLogTitle"])
    frame:SetLayout("Flow")
    frame:SetWidth(760)
    frame:SetHeight(560)
    frame:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
        RaidKeeper.historyLogFrame = nil
    end)
    self.historyLogFrame = frame

    -- Configure to close with ESC
    _G["RaidKeeperHistoryLogFrame"] = frame.frame
    local found = false
    for _, name in ipairs(UISpecialFrames) do
        if name == "RaidKeeperHistoryLogFrame" then
            found = true
            break
        end
    end
    if not found then
        tinsert(UISpecialFrames, "RaidKeeperHistoryLogFrame")
    end

    local description = AceGUI:Create("Label")
    description:SetText(L["DescHistoryLogWindow"])
    description:SetFullWidth(true)
    frame:AddChild(description)

    local refreshButton = AceGUI:Create("Button")
    refreshButton:SetText(L["HistoryLogRefresh"])
    refreshButton:SetWidth(160)
    frame:AddChild(refreshButton)

    local box = AceGUI:Create("MultiLineEditBox")
    box:SetLabel("")
    box:DisableButton(true)
    box:SetFullWidth(true)
    box:SetFullHeight(true)
    frame:AddChild(box)

    local currentText = ""

    -- The widget moves the cursor to the start when the text is set, so the cursor is placed one frame later
    local function setCursorLater(position)
        historyLogDeferFrame = historyLogDeferFrame or CreateFrame("Frame")
        historyLogDeferFrame:SetScript("OnUpdate", function(deferFrame)
            deferFrame:SetScript("OnUpdate", nil)
            if RaidKeeper.historyLogFrame == frame and box.editBox then
                local maxPosition = box.editBox:GetNumLetters()
                box.editBox:SetCursorPosition(math.min(position or maxPosition, maxPosition))
            end
        end)
    end

    local function refresh()
        local text, count = RaidKeeper:GetHistoryLogText()
        if count == 0 then
            text = L["HistoryLogEmpty"]
        end
        currentText = text
        box:SetText(text)
        frame:SetStatusText(string.format(L["HistoryLogLines"], count))
        -- Move to the end, where the newest lines are
        setCursorLater(nil)
    end

    -- Read only: the callback only fires for changes made by the user, the original text is restored
    box:SetCallback("OnTextChanged", function(widget)
        local position = widget.editBox:GetCursorPosition()
        widget:SetText(currentText)
        setCursorLater(position)
    end)

    refreshButton:SetCallback("OnClick", refresh)

    refresh()
end

-- Function to show role selector dialog
function RaidKeeper:ShowRoleSelector(player)
    if self.roleSelectorDialog then
        self.roleSelectorDialog:Release()
    end

    local dialog = AceGUI:Create("Frame")
    dialog:SetTitle((L["SelectRole"]) .. ": " .. player.name)
    dialog:SetLayout("List")
    dialog:SetWidth(300)
    dialog:SetHeight(150)

    -- Configure to close with ESC (inline)
    local frameWidget = dialog.frame
    if frameWidget then
        _G["RaidKeeperRoleSelectorDialog"] = frameWidget
        local found = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "RaidKeeperRoleSelectorDialog" then
                found = true
                break
            end
        end
        if not found then
            tinsert(UISpecialFrames, "RaidKeeperRoleSelectorDialog")
        end
        frameWidget:SetResizable(false)
        if frameWidget.sizer_se then frameWidget.sizer_se:Hide() end
        if frameWidget.sizer_s then frameWidget.sizer_s:Hide() end
        if frameWidget.sizer_e then frameWidget.sizer_e:Hide() end
    end

    dialog:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
        self.roleSelectorDialog = nil
    end)

    local allRoles  = {
        {key = "TANK", keyAlt="tank", label = L["Tank"]},
        {key = "HEALER", keyAlt="healer", label = L["Healer"]},
        {key = "DAMAGER", keyAlt="dps", label = L["DPS"]},
    }

    -- Determine which roles are available for this class
    local availableRoles = {}

    for _, role in ipairs(allRoles) do
        local roleClasses = Utils.GetRoleClassList(role.keyAlt)
        local isAvailable = false
        for _, info in ipairs(roleClasses) do
            if info.name == player.class then
                isAvailable = true
                break
            end
        end
        if isAvailable then
            table.insert(availableRoles, role)
        end
    end

    if #availableRoles == 0 then
        availableRoles = allRoles
    end

    -- Create buttons only for available roles
    for _, role in ipairs(availableRoles) do
        local button = AceGUI:Create("Button")
        button:SetText(role.label)
        button:SetFullWidth(true)
        button:SetCallback("OnClick", function()
            player.role = role.key
            dialog:Release()
            self.roleSelectorDialog = nil
            self:RefreshPlayerList()
        end)
        dialog:AddChild(button)
    end

    -- Adjust dialogue height according to number of roles
    local dialogHeight = 50 + (#availableRoles * 40)
    dialog:SetHeight(dialogHeight)

    self.roleSelectorDialog = dialog
end

-- Function that shows the dialog to edit notes
function RaidKeeper:ShowEditNoteDialog(raid, player)
    if self.editNoteDialog then
        self.editNoteDialog:Release()
    end

    local titleNote = L["EditNote"]
    if player then
        titleNote = titleNote .. ": " .. player.name
    end

    local dialog = AceGUI:Create("Frame")
    dialog:SetTitle(titleNote)
    dialog:SetLayout("Flow")
    dialog:SetWidth(400)
    dialog:SetHeight(200)

    local frameWidget = dialog.frame
    if frameWidget then
        _G["RaidKeeperAddNoteDialog"] = frameWidget
        local found = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "RaidKeeperAddNoteDialog" then
                found = true
                break
            end
        end
        if not found then
            tinsert(UISpecialFrames, "RaidKeeperAddNoteDialog")
        end
        frameWidget:SetResizable(false)
        if frameWidget.sizer_se then frameWidget.sizer_se:Hide() end
        if frameWidget.sizer_s then frameWidget.sizer_s:Hide() end
        if frameWidget.sizer_e then frameWidget.sizer_e:Hide() end
    end

    dialog:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
        self.editNoteDialog = nil
    end)

    local noteInput = AceGUI:Create("MultiLineEditBox")
    noteInput:SetLabel(L["Note"] or "Nota")
    noteInput:SetFullWidth(true)
    noteInput:SetNumLines(5)
    if raid then
        noteInput:SetText(raid.note or "")
    elseif player then
        noteInput:SetText(player.note or "")
    end
    dialog:AddChild(noteInput)

    -- Action buttons
    local buttonGroup = AceGUI:Create("SimpleGroup")
    buttonGroup:SetLayout("Flow")
    buttonGroup:SetFullWidth(true)
    dialog:AddChild(buttonGroup)

    local cancelButton = AceGUI:Create("Button")
    cancelButton:SetText(L["Cancel"])
    cancelButton:SetWidth(180)
    cancelButton:SetCallback("OnClick", function()
        dialog:Release()
        self.editNoteDialog = nil
    end)
    buttonGroup:AddChild(cancelButton)

    local saveButton = AceGUI:Create("Button")
    saveButton:SetText(L["Save"])
    saveButton:SetWidth(180)
    saveButton:SetCallback("OnClick", function()
        if raid then
            raid.note = noteInput:GetText()
        elseif player then
            player.note = noteInput:GetText()
        end
        dialog:Release()
        self.editNoteDialog = nil
        self:RefreshPlayerList()
    end)
    buttonGroup:AddChild(saveButton)

    self.editNoteDialog = dialog
end

-- Function that initializes the raid history database
function RaidKeeper:InitializeHistory()
    if not self.db.profile.history then
        self.db.profile.history = {}
    end
end

-- Function that obtains current raid data
function RaidKeeper:GetCurrentRaidData()
    local numRaidMembers = GetNumRaidMembers()

    if numRaidMembers == 0 then
        return nil
    end

    local players = {}

    for i = 1, numRaidMembers do
        local name, rank, subgroup, level, class, fileName, zone, online, isDead, role, isML = GetRaidRosterInfo(i)

        if name and subgroup >= 1 and subgroup <= 5 then
            local unit = "raid" .. i
            local detectedRole = Utils.DetectPlayerRole(unit)
            local isGuild = Utils.IsPlayerInGuild(name)

            players[name] = {
                name = name,
                class = fileName,
                role = detectedRole,
                guild = isGuild,
                note = "",
            }
        end
    end

    return players
end

-- Function that cleans old raid history entries, keeping only the most recent ones up to the specified limit
function RaidKeeper:CleanOldHistory(maxEntries)
    local historyList = {}

    for timestamp, data in pairs(self.db.profile.history) do
        table.insert(historyList, {
            timestamp = timestamp,
            time = tonumber(timestamp) or 0
        })
    end

    table.sort(historyList, function(a, b)
        return a.time > b.time
    end)

    local count = #historyList
    if count >= maxEntries then
        local toDelete = count - maxEntries + 1
        for i = count, count - toDelete + 1, -1 do
            local timestamp = historyList[i].timestamp
            self.db.profile.history[timestamp] = nil
        end
        if toDelete > 0 then
            Utils.PrintMessage("|cffFF8000[RaidKeeper]|r " .. string.format(L["OldRaidsDeleted"], toDelete, maxEntries))
        end
    end
end

-- Function that creates a new raid history entry with the given data, after cleaning old entries if the limit is exceeded
-- Function that returns the names of the players of the raid, sorted, to save who was present at a boss kill
local function getPlayerNames(players)
    local names = {}
    for name in pairs(players or {}) do
        tinsert(names, name)
    end
    table.sort(names)
    return names
end

function RaidKeeper:CreateRaidHistory(instanceID, instanceKey, difficulty, players, bossID, bossName, startTime, endTime, combatDuration)
    -- Clean old history entries before saving the new one
    local maxHistory = self.db.profile.historyLimit or 100
    self:CleanOldHistory(maxHistory)

    local timestamp = startTime or Utils.GetLocalTime()
    local instance = instanceKey or self.db.profile.raid.instance
    local instanceLevel = Utils.GetRaidDifficultyKeyById(instance, difficulty) or ("l" .. tostring(difficulty))
    local instanceNameFull = Utils.GetInstanceDisplayName(instance, instanceLevel) or ""
    local difficultyText = Utils.GetRaidDifficultyValueIdByKey(instance, instanceLevel) or ""
    local endTimeInstance = endTime or Utils.GetLocalTime()
    local duration = combatDuration or 0

    self.db.profile.history[tostring(timestamp)] = {
        timestamp = timestamp,
        character = Utils.GetCharacterKey(),
        date = Utils.FormatDate(timestamp),
        dateTime = Utils.FormatDateTime(timestamp),
        instance = instance,
        instanceLevel = instanceLevel,
        instanceName = instanceNameFull,
        difficulty = difficultyText,
        note = "",
        players = players,
        instanceID = instanceID,
        endTime = endTimeInstance,
        totalDuration = duration,
        bossKills = {
            {
                order = 1,
                id = bossID or 0,
                name = bossName,
                startTime = Utils.FormatDateTime(startTime),
                endTime = Utils.FormatDateTime(endTime),
                duration = duration,
                players = getPlayerNames(players),
            }
        },
    }

    self:HistoryPrint(L["RaidHistorySaved"])

    return true
end

-- Function that updates raid history
function RaidKeeper:UpdateRaidHistory(instanceID, timestamp, players, bossID, bossName, startTime, endTime, combatDuration)
    local history = self.db.profile.history[timestamp]

    if not history then
        return false
    end

    local endTimeInstance = endTime or Utils.GetLocalTime()

    -- Never overwrite a known instance ID with 0 (the lockout list may not be updated yet)
    if instanceID and instanceID > 0 then
        history.instanceID = instanceID
    end
    history.character = history.character or Utils.GetCharacterKey()
    history.endTime = endTimeInstance
    history.totalDuration = history.endTime - history.timestamp

    -- Update players information
    for name, data in pairs(players) do
        if not history.players[name] then
            history.players[name] = data
        else
            history.players[name].class = data.class
            history.players[name].guild = data.guild
        end
    end

    -- Update boss kill information
    if bossName then
        if not history.bossKills then
            history.bossKills = {}
        end

        local existingKill = nil
        if bossID and bossID > 0 then
            for _, kill in ipairs(history.bossKills) do
                if kill.id == bossID then
                    existingKill = kill
                    break
                end
            end
        else
            for _, kill in ipairs(history.bossKills) do
                if kill.name == bossName then
                    existingKill = kill
                    break
                end
            end
        end

        if existingKill then
            existingKill.endTime = Utils.FormatDateTime(endTimeInstance)
            existingKill.duration = (tonumber(existingKill.duration) or 0) + (combatDuration or 0)
            existingKill.players = getPlayerNames(players)
        else
            table.insert(history.bossKills, {
                order = #history.bossKills + 1,
                id = bossID or 0,
                name = bossName,
                startTime = Utils.FormatDateTime(startTime),
                endTime = Utils.FormatDateTime(endTimeInstance),
                duration = combatDuration or 0,
                players = getPlayerNames(players),
            })

            table.sort(history.bossKills, function(a, b)
                return a.id < b.id
            end)
        end
    end

    self:HistoryPrint(L["RaidHistoryUpdated"])

    return true
end

-- Function that returns the history list
function RaidKeeper:GetHistoryList()
    local list = {}

    for timestamp, data in pairs(self.db.profile.history) do
        table.insert(list, {
            timestamp = timestamp,
            data = data,
        })
    end

    table.sort(list, function(a, b)
        return tonumber(a.timestamp) > tonumber(b.timestamp)
    end)

    return list
end

-- Function that formats a duration in seconds as m:ss
local function formatDuration(seconds)
    seconds = math.floor(tonumber(seconds) or 0)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

-- Function that adds a row of the boss kills table, with the columns of the given widths
local function addBossKillsRow(parent, values, widths)
    local row = AceGUI:Create("SimpleGroup")
    row:SetLayout("Flow")
    row:SetFullWidth(true)
    for i, value in ipairs(values) do
        local cell = AceGUI:Create("Label")
        cell:SetText(value)
        cell:SetWidth(widths[i])
        -- A text longer than its column is cut with "..." at the end, instead of wrapping to the next line (only the
        -- visible text: the saved data is not changed). The texts with color codes are short and are not cut
        local fontString = cell.label
        if fontString and not value:find("|c") and fontString:GetStringWidth() > widths[i] then
            local text = value
            repeat
                -- Removes the last character, keeping the accented letters (UTF-8) whole
                text = text:gsub("[%z\1-\127\194-\244][\128-\191]*$", ""):gsub("%s+$", "")
                fontString:SetText(text .. "...")
            until text == "" or fontString:GetStringWidth() <= widths[i]
            cell:SetText(text .. "...")
        end
        row:AddChild(cell)
    end
    parent:AddChild(row)
end

-- Function that shows again the raid history window hidden by the bosses window
function RaidKeeper:RestoreHistoryFrame()
    if not self.historyFrameMinimized then return end
    self.historyFrameMinimized = nil
    if self.raidHistoryFrame then
        self.raidHistoryFrame.frame:Show()
    end
end

-- Function that shows a window with the bosses killed in a raid history, sorted by kill order
function RaidKeeper:ShowBossKillsWindow(history)
    if not history then return end

    if self.bossKillsFrame then
        AceGUI:Release(self.bossKillsFrame)
        self.bossKillsFrame = nil
    end

    local frame = AceGUI:Create("Frame")
    frame:SetTitle(L["BossKillsTitle"])
    frame:SetLayout("Fill")
    frame:SetWidth(870)
    frame:SetHeight(420)
    frame:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
        RaidKeeper.bossKillsFrame = nil
        RaidKeeper:RestoreHistoryFrame()
    end)
    self.bossKillsFrame = frame

    -- The raid history window is hidden while this window is open, so it does not show through its background
    if self.raidHistoryFrame and self.raidHistoryFrame.frame:IsShown() then
        self.historyFrameMinimized = true
        self.raidHistoryFrame.frame:Hide()
    end

    -- Configure to close with ESC
    _G["RaidKeeperBossKillsFrame"] = frame.frame
    local found = false
    for _, name in ipairs(UISpecialFrames) do
        if name == "RaidKeeperBossKillsFrame" then
            found = true
            break
        end
    end
    if not found then
        tinsert(UISpecialFrames, "RaidKeeperBossKillsFrame")
    end

    local scroll = AceGUI:Create("ScrollFrame")
    scroll:SetLayout("List")
    frame:AddChild(scroll)

    local characterName = history.character and history.character:match("^([^-]+)")
    local title = AceGUI:Create("Label")
    title:SetText("|cffFFD700" .. (history.instanceName or "") .. "|r" .. (characterName and (" - " .. characterName) or ""))
    title:SetFontObject(GameFontNormalLarge)
    title:SetFullWidth(true)
    scroll:AddChild(title)

    local kills = {}
    for _, kill in ipairs(history.bossKills or {}) do
        tinsert(kills, kill)
    end
    table.sort(kills, function(a, b)
        return (tonumber(a.order) or 0) < (tonumber(b.order) or 0)
    end)

    if #kills == 0 then
        local noKills = AceGUI:Create("Label")
        noKills:SetText("\n|cff808080" .. L["NoBossKills"] .. "|r")
        noKills:SetFullWidth(true)
        scroll:AddChild(noKills)
        frame:SetStatusText("")
        return
    end

    local widths = { 30, 200, 115, 115, 60, 60, 60, 170 }

    local header = AceGUI:Create("Heading")
    header:SetFullWidth(true)
    scroll:AddChild(header)
    addBossKillsRow(scroll, {
        "|cffFFD700#|r",
        "|cffFFD700" .. L["Boss"] .. "|r",
        "|cffFFD700" .. L["StartTime"] .. "|r",
        "|cffFFD700" .. L["EndTime"] .. "|r",
        "|cffFFD700" .. L["Duration"] .. "|r",
        "|cffFFD700" .. L["Attempts"] .. "|r",
        "|cffFFD700" .. L["PlayersColumn"] .. "|r",
        "|cffFFD700" .. L["PullColumn"] .. "|r",
    }, widths)

    local totalDuration, totalWipes = 0, 0
    for i, kill in ipairs(kills) do
        totalDuration = totalDuration + (tonumber(kill.duration) or 0)

        -- Attempts = wipes + 1 (the kills saved before this feature do not have the wipes)
        local attemptsText = "|cff808080-|r"
        if kill.wipes then
            totalWipes = totalWipes + kill.wipes
            local color = kill.wipes == 0 and "|cff00FF00" or "|cffFF8040"
            attemptsText = color .. (kill.wipes + 1) .. "|r"
        end

        addBossKillsRow(scroll, {
            tostring(i),
            kill.name or L["Unknown"],
            kill.startTime or "-",
            kill.endTime or "-",
            formatDuration(kill.duration),
            attemptsText,
            kill.players and tostring(#kill.players) or "|cff808080-|r",
            self:GetPullText(kill.pull) or "|cff808080-|r",
        }, widths)

        -- Who pulled the attempts that ended in a wipe, below the kill
        if kill.wipePulls then
            local wipeTexts = {}
            for attempt = 1, kill.wipes or 0 do
                local pull = kill.wipePulls[attempt]
                tinsert(wipeTexts, attempt .. ". " .. (pull and self:GetPullText(pull) or "-"))
            end
            if #wipeTexts > 0 then
                local wipesLine = AceGUI:Create("Label")
                wipesLine:SetText("|cff808080" .. L["WipePulls"] .. " " .. table.concat(wipeTexts, "   ") .. "|r")
                wipesLine:SetFullWidth(true)
                scroll:AddChild(wipesLine)
            end
        end
    end

    frame:SetStatusText(string.format(L["BossKillsSummary"], #kills, totalWipes, formatDuration(totalDuration)))
end

-- Funtion that shows the export window with the given text
function RaidKeeper:ShowExportWindow(title, data)
    local frame = AceGUI:Create("Frame")
    frame:SetTitle(L["Export"])
    frame:SetLayout("Fill")
    frame:SetWidth(600)
    frame:SetHeight(400)

    frame:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
    end)

    -- Configure to close with ESC
    _G["RaidKeeperExportFrame"] = frame.frame
    local found = false
    for _, name in ipairs(UISpecialFrames) do
        if name == "RaidKeeperExportFrame" then
            found = true
            break
        end
    end
    if not found then
        tinsert(UISpecialFrames, "RaidKeeperExportFrame")
    end

    -- Container
    local container = AceGUI:Create("SimpleGroup")
    container:SetLayout("Fill")
    container:SetFullWidth(true)
    container:SetFullHeight(true)
    frame:AddChild(container)

    local editbox = AceGUI:Create("MultiLineEditBox")
    editbox:SetLabel(title or (L["PlayerList"]))
    editbox:SetFullWidth(true)
    editbox:SetFullHeight(true)
    editbox:DisableButton(true)
    editbox:SetText(data)
    container:AddChild(editbox)

    if editbox.editBox then
        editbox.editBox:SetFontObject(GameFontHighlightSmall)
    end

    frame:SetStatusText(L["PressCtrlCToCopy"])

    if editbox.editBox then
        editbox.editBox:SetFocus()
        editbox.editBox:HighlightText()

        editbox:SetCallback("OnEnter", function(widget)
            widget.editBox:HighlightText()
            widget.editBox:SetFocus()
        end)

        editbox:SetCallback("OnLeave", function(widget)
            widget.editBox:HighlightText()
            widget.editBox:SetFocus()
        end)
    end
end

-- Function that generates the export text for a given raid history
function RaidKeeper:GenerateExportText(history)
    if not history then return "" end

    local lines = {}

    -- Header
    table.insert(lines, "=" .. string.rep("=", 60))
    table.insert(lines, string.format("  %s", history.instanceName or "Raid"))
    table.insert(lines, "=" .. string.rep("=", 60))
    table.insert(lines, "")

    -- General information
    table.insert(lines, string.format("%s%s", L["EventDate"], history.dateTime or ""))

    -- Count players
    local count = 0
    for _ in pairs(history.players) do count = count + 1 end
    table.insert(lines, string.format("%s%d", L["PlayersRegistered"], count))

    -- Event note
    if history.note and history.note ~= "" then
        table.insert(lines, string.format("%s%s", L["Note"] .. ": ", history.note))
    end

    table.insert(lines, "")
    table.insert(lines, string.rep("-", 61))

    -- Sort players
    local playerList = {}
    for name, data in pairs(history.players) do
        table.insert(playerList, data)
    end
    table.sort(playerList, function(a, b) return a.name < b.name end)

    -- Count by roles
    local tanks = 0
    local healers = 0
    local dps = 0
    for _, player in ipairs(playerList) do
        local role = player.role or "DAMAGER"
        if role == "TANK" then
            tanks = tanks + 1
        elseif role == "HEALER" then
            healers = healers + 1
        else
            dps = dps + 1
        end
    end

    table.insert(lines, string.format("%s: %d | %s: %d | %s: %d", 
        L["Tank"], tanks,
        L["Healer"], healers,
        L["DPS"], dps))
    table.insert(lines, string.rep("-", 61))
    table.insert(lines, "")

    -- List of players by role
    local roleOrder = {
        {key = "TANK", label = L["Tank"]},
        {key = "HEALER", label = L["Healer"]},
        {key = "DAMAGER", label = L["DPS"]}
    }

    for _, roleInfo in ipairs(roleOrder) do
        local rolePlayers = {}
        for _, player in ipairs(playerList) do
            if (player.role or "DAMAGER") == roleInfo.key then
                table.insert(rolePlayers, player)
            end
        end

        if #rolePlayers > 0 then
            table.insert(lines, string.format("* %s (%d):", roleInfo.label, #rolePlayers))
            table.insert(lines, "")

            for _, player in ipairs(rolePlayers) do

                local playerRole = Utils.NormalizeText(player.role, "lower")
                if playerRole == "damager" then playerRole = "dps" end

                local guildIcon = player.guild and "[H]" or "   "
                local className = Utils.GetClassNameLocale(playerRole, player.class) or "?"
                local noteLine = ""

                if player.note and player.note ~= "" then
                    noteLine = string.format(" - %s", player.note)
                end

                table.insert(lines, string.format("  %s %-15s %-23s%s",
                    guildIcon,
                    player.name,
                    className,
                    noteLine))
            end

            table.insert(lines, "")
        end
    end

    table.insert(lines, string.rep("=", 61))
    table.insert(lines, string.format("%s: %s", L["GeneratedBy"], "RaidKeeper"))
    table.insert(lines, "")

    return table.concat(lines, "\n")
end

-- Function that shows statistics about the raid history
function RaidKeeper:ShowHistoryStats()
    local count = 0
    local totalPlayers = 0

    for timestamp, data in pairs(self.db.profile.history) do
        count = count + 1
        if data.players then
            for _ in pairs(data.players) do
                totalPlayers = totalPlayers + 1
            end
        end
    end

    local memUsage = GetAddOnMemoryUsage("RaidKeeper")

    print("|cff00ff00[RaidKeeper]|r " .. (L["HistoryStats"]))
    print("  " .. (L["SavedRaids"]) .. ": " .. count)
    print("  " .. (L["TotalPlayers"]) .. ": " .. totalPlayers)
    print("  " .. (L["MemoryUsage"]) .. ": " .. string.format("%.2f KB", memUsage))
    print("  " .. (L["HistoryLimit"]) .. ": " .. (self.db.profile.historyLimit or 100))
end

-------------------------------------------------
-- Automatic saving of raids
-------------------------------------------------

-- Function that returns the current instance name, its difficulty and its size. In 3.3.5 ICC and RS are "dynamic" raids:
-- GetInstanceInfo returns the size (1 = 10, 2 = 25) as difficulty and the heroic mode comes in dynamicDifficulty.
local function getCurrentInstanceInfo()
    local name, _, difficultyID, _, maxPlayers, dynamicDifficulty, isDynamic = GetInstanceInfo()
    local rawDifficultyID = difficultyID
    if isDynamic and dynamicDifficulty == 1 and (difficultyID == 1 or difficultyID == 2) then
        difficultyID = difficultyID + 2
    end
    return name, difficultyID, rawDifficultyID, maxPlayers
end

-- Function that updates the current raid context by checking the game's instance information, and returns true if we are in a raid instance with valid data, or false otherwise.
-- If a boss is given, the instance is the one of the boss: the name returned by the game may not match the name of the add-on.
function RaidKeeper:UpdateRaidContextFromGame(bossID)
    if not Utils.IsRaidInstance() then
        self.currentInstanceNameGame = nil
        self.currentDifficultyID = nil
        self.currentRawDifficultyID = nil
        self.currentMaxPlayers = nil
        self.currentInstanceKey = nil
        return false
    end

    local name, difficultyID, rawDifficultyID, maxPlayers = getCurrentInstanceInfo()

    self.currentInstanceNameGame = name
    self.currentDifficultyID = difficultyID
    self.currentRawDifficultyID = rawDifficultyID
    self.currentMaxPlayers = maxPlayers
    self.currentInstanceKey = Utils.GetInstanceKeyByLabel(name)

    local bossInstanceKey = Utils.GetBossInstanceKey(bossID)
    if bossInstanceKey and bossInstanceKey ~= self.currentInstanceKey then
        self:HistoryLog(string.format("Instancia tomada del jefe: %s (el juego devuelve \"%s\")", bossInstanceKey, tostring(name)))
        self.currentInstanceKey = bossInstanceKey
    end

    return true
end

-- Function that checks if a unit/combat log flag belongs to a hostile NPC (to ignore the friendly NPCs, like our own ship's crew on the gunship)
local function isHostileNPC(flags)
    return flags
        and bit.band(flags, COMBATLOG_OBJECT_TYPE_NPC) > 0
        and bit.band(flags, COMBATLOG_OBJECT_REACTION_HOSTILE) > 0
end

-- Function that prints a message of the history in the chat, if the option is enabled
function RaidKeeper:HistoryPrint(message)
    if self.db and self.db.profile and self.db.profile.historyShowChat == false then return end
    Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. message)
end

-- Function that prints a message of the automatic history and keeps it in a small log in the SavedVariables
-- (RaidKeeper_DB.global.historyLog), to be able to review later what happened during a raid
function RaidKeeper:HistoryLog(message)
    self:HistoryPrint(message)

    if not self.db or not self.db.global then return end
    if not self.db.profile.historyDiagnosticLog then return end
    local log = self.db.global.historyLog
    if not log then
        log = {}
        self.db.global.historyLog = log
    end
    tinsert(log, date("%d-%m-%Y %H:%M:%S") .. " " .. message)
    while #log > HISTORY_LOG_MAX do
        table.remove(log, 1)
    end
end

-- Function that returns the boss data of a mob ID, with a cache because it is called for many combat log events
local bossLookupCache = {}
local function getBoss(id)
    if not id then return nil end
    local cached = bossLookupCache[id]
    if cached == nil then
        local found, mobID, bossName = Utils.GetBossByID(id)
        cached = found and { mobID = mobID, name = bossName } or false
        bossLookupCache[id] = cached
    end
    return cached or nil
end

-------------------------------------------------
-- Pull detection: who starts the fight against a boss
-------------------------------------------------

-- Pulls by encounter (boss name): { player, kind ("hit", "aggro" or "pet"), time, early }
RaidKeeper.pulls = RaidKeeper.pulls or {}
RaidKeeper.pullCandidates = RaidKeeper.pullCandidates or {}

local GROUP_AFFILIATION = bit.bor(COMBATLOG_OBJECT_AFFILIATION_MINE, COMBATLOG_OBJECT_AFFILIATION_PARTY, COMBATLOG_OBJECT_AFFILIATION_RAID)
local PET_TYPES = bit.bor(COMBATLOG_OBJECT_TYPE_PET, COMBATLOG_OBJECT_TYPE_GUARDIAN)

-- Function that checks if a combat log flag belongs to the player, a member of the group or one of their pets
local function isGroupUnit(flags)
    return flags and bit.band(flags, GROUP_AFFILIATION) > 0
end

-- Function that returns the name of the owner of a pet of the group, or nil if it is not found (guardians, totems...)
local function getPetOwner(guid)
    if UnitGUID("pet") == guid then
        return UnitName("player")
    end
    for i = 1, GetNumRaidMembers() do
        if UnitGUID("raid" .. i .. "pet") == guid then
            return UnitName("raid" .. i)
        end
    end
    for i = 1, GetNumPartyMembers() do
        if UnitGUID("party" .. i .. "pet") == guid then
            return UnitName("party" .. i)
        end
    end
    return nil
end

-- Function that checks if a boss starts by an event and not by a pull
local function isPullByEvent(mobID)
    return PULL_BY_EVENT[mobID] or PULL_BY_EVENT_INSTANCES[Utils.GetBossInstanceKey(mobID) or ""] or false
end

-- Function that checks if a fight of the encounter (bosses with the same name) is already engaged
function RaidKeeper:IsEncounterEngaged(bossName)
    for _, fight in pairs(self.engagedBosses) do
        if fight.name == bossName then
            return true
        end
    end
    return false
end

-- Function that returns the text of a pull: "Name (spell)", "Name (proximity)" or "Name (pet Pet: spell)", and the early time.
-- The pulls saved before the spell was recorded show "hit"
function RaidKeeper:GetPullText(pull)
    if not pull then return nil end
    local kindText
    if pull.kind == "pet" then
        kindText = string.format(L["PullKindPet"], pull.pet or "?")
        if pull.spell then
            kindText = kindText .. ": " .. pull.spell
        end
    elseif pull.kind == "aggro" then
        kindText = L["PullKindAggro"]
    else
        kindText = pull.spell or L["PullKindHit"]
    end
    local text = string.format("%s (%s)", pull.player or "?", kindText)
    if pull.early then
        text = text .. string.format(L["PullEarly"], pull.early)
    end
    return text
end

-- Function that returns the units of the members of the group
local function getGroupUnits()
    local units = {}
    if GetNumRaidMembers() > 0 then
        for i = 1, GetNumRaidMembers() do
            tinsert(units, "raid" .. i)
        end
    else
        tinsert(units, "player")
        for i = 1, GetNumPartyMembers() do
            tinsert(units, "party" .. i)
        end
    end
    return units
end

-- Function that returns a unit of a mob by its GUID (boss frames, targets of the group and own target and focus), or nil
local function findUnitByGUID(guid)
    if not guid then return nil end
    local units = { "target", "focus" }
    for _, unit in ipairs(BOSS_UNITS) do
        tinsert(units, unit)
    end
    for _, unit in ipairs(getGroupUnits()) do
        tinsert(units, unit .. "target")
    end
    for _, unit in ipairs(units) do
        if UnitGUID(unit) == guid then
            return unit
        end
    end
    return nil
end

-- Function that returns the threat table of a mob as text: the members with more threat first, and who is tanking it
local function getThreatText(mobUnit)
    local entries = {}
    for _, unit in ipairs(getGroupUnits()) do
        local isTanking, status, _, _, threatValue = UnitDetailedThreatSituation(unit, mobUnit)
        if status then
            tinsert(entries, { name = UnitName(unit), value = threatValue or 0, tanking = isTanking })
        end
    end
    if #entries == 0 then return "nadie en la tabla" end

    table.sort(entries, function(a, b) return a.value > b.value end)
    local texts = {}
    for i = 1, math.min(5, #entries) do
        local entry = entries[i]
        tinsert(texts, string.format("%s %d%s", tostring(entry.name), math.floor(entry.value / 100),
            entry.tanking and " (con el aggro)" or ""))
    end
    return string.format("%s (%d en la tabla)", table.concat(texts, ", "), #entries)
end

-- Function that remembers when each member of the group enters combat, to know who was first in a pull by proximity
function RaidKeeper:UNIT_FLAGS(_, unit)
    if not unit or not (unit:find("^raid%d+$") or unit:find("^party%d+$") or unit == "player") then return end
    -- The player is saved with PLAYER_REGEN_DISABLED and PLAYER_REGEN_ENABLED (the game does not always send it in UNIT_FLAGS)
    if UnitIsUnit(unit, "player") then return end
    self:SetCombatEntry(UnitName(unit), UnitAffectingCombat(unit))
end

-- Function that saves when a member of the group enters combat, and forgets it when they leave it
function RaidKeeper:SetCombatEntry(name, inCombat)
    if not name then return end
    self.combatEntries = self.combatEntries or {}
    if inCombat then
        self.combatEntries[name] = self.combatEntries[name] or GetTime()
    else
        self.combatEntries[name] = nil
    end
end

-- Function that returns the members that entered combat just before a pull, in order, as text
function RaidKeeper:GetCombatEntriesText(pullTime)
    local entries = {}
    for name, time in pairs(self.combatEntries or {}) do
        if time >= pullTime - PULL_COMBAT_ENTRY_WINDOW then
            tinsert(entries, { name = name, time = time })
        end
    end
    if #entries == 0 then
        -- To know if the game did not send the change of combat or nobody was in combat
        local inCombat = 0
        for _, unit in ipairs(getGroupUnits()) do
            if UnitAffectingCombat(unit) then
                inCombat = inCombat + 1
            end
        end
        return string.format("sin registros (%d miembros en combate ahora)", inCombat)
    end

    -- The time of each member is relative to the pull: negative if they entered combat before it
    table.sort(entries, function(a, b) return a.time < b.time end)
    local texts = {}
    for i = 1, math.min(5, #entries) do
        tinsert(texts, string.format("%s %+.2f s", entries[i].name, entries[i].time - pullTime))
    end
    return string.format("%s (%d en total)", table.concat(texts, ", "), #entries)
end

-- Function that saves in the diagnostic log the target and the threat table of a boss
-- (at the pull the game has not filled the threat table yet, so withThreat is only given a moment later)
function RaidKeeper:LogPullSnapshot(bossName, mobGUID, label, withThreat)
    local unit = findUnitByGUID(mobGUID)
    if not unit then
        self:HistoryLog(string.format("Diagnóstico de %s (%s): el jefe no es visible (nadie lo tiene en objetivo).",
            bossName, label))
        return
    end
    local text = string.format("Diagnóstico de %s (%s): objetivo del jefe %s", bossName, label,
        UnitName(unit .. "target") or "ninguno")
    if withThreat then
        text = text .. "; amenaza: " .. getThreatText(unit)
    end
    self:HistoryLog(text)
end

-- Function that saves in the diagnostic log the data of a pull by proximity, which the combat log does not show: how it was
-- decided, who entered combat first, and the target and threat of the boss at the pull and a moment later
function RaidKeeper:LogPullDiagnostics(boss, mobGUID, how, pullTime)
    self:HistoryLog(string.format("Diagnóstico de %s: proximidad decidida por %s.", boss.name, how or "?"))
    self:LogPullSnapshot(boss.name, mobGUID, "al pull")
    self.pullFirstHitWatch = self.pullFirstHitWatch or {}
    self.pullFirstHitWatch[boss.name] = pullTime
    -- The members enter combat a moment after the boss, so the order is saved with the second check
    self:ScheduleTimer(function()
        RaidKeeper:HistoryLog(string.format("Diagnóstico de %s: entrada en combate: %s", boss.name,
            RaidKeeper:GetCombatEntriesText(pullTime)))
        RaidKeeper:LogPullSnapshot(boss.name, mobGUID, string.format("%d s después", PULL_DIAGNOSTIC_DELAY), true)
    end, PULL_DIAGNOSTIC_DELAY)
end

-- Function that registers who has pulled a boss, and announces it. The pulls by proximity save diagnostics (mobGUID is the
-- boss and how is the way the pull was decided)
function RaidKeeper:RegisterPull(boss, unitGUID, unitName, unitFlags, kind, spell, time, mobGUID, how)
    local settings = self.db.profile.pullDetect
    local now = time or GetTime()

    local pull = { player = unitName, kind = kind, spell = spell, time = now }
    -- The pet is credited to its owner (the owner of totems and guardians is not known: their name is shown)
    local owner = unitFlags and bit.band(unitFlags, PET_TYPES) > 0 and getPetOwner(unitGUID)
    if owner then
        pull.kind = "pet"
        pull.pet = unitName
        pull.player = owner
    end

    -- Pull before the end of the countdown launched with RaidKeeper
    local countdownEnd = self.pullCountdownEnd
    if countdownEnd then
        self.pullCountdownEnd = nil
        local early = math.floor(countdownEnd - now + 0.5)
        if settings.earlyWarning and early >= 1 then
            pull.early = early
        end
    end

    self.pulls[boss.name] = pull

    local text = string.format(L["PullBy"], boss.name, self:GetPullText(pull))
    self:HistoryLog(text)
    local isInRaid, memberType = self:HasRaidSendPermission()
    -- Only the leader and the assistants announce it in the raid chat, so several players with the add-on do not repeat it
    if settings.announce == "raid" and isInRaid and memberType ~= "MEMBER" then
        SendChatMessage(text, "RAID")
    else
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. text)
    end

    if kind == "aggro" then
        self:LogPullDiagnostics(boss, mobGUID, how, now)
    end
end

-- Function that returns the boss of a mob if its encounter can still be pulled (not engaged, not killed, not started by an event)
function RaidKeeper:GetPullableBoss(mobGUID)
    local boss = getBoss(Utils.GetIdFromGUID(mobGUID))
    if not boss or isPullByEvent(boss.mobID) then return nil end
    if self:IsEncounterEngaged(boss.name) then return nil end

    local lastKill = self.recentKills[boss.name]
    if lastKill and Utils.GetLocalTime() - lastKill < RECENT_KILL_WINDOW then return nil end

    local lastPull = self.pulls[boss.name]
    if lastPull and GetTime() - lastPull.time < PULL_WINDOW then return nil end
    return boss
end

-- Function that checks if an event of the combat log is the first contact between the group and a boss (or one of its adds):
-- a member or a pet hits the boss or puts a debuff on it (pull by hit), or the boss attacks a member (pull by proximity)
function RaidKeeper:CheckPullEvent(event, sourceGUID, sourceName, sourceFlags, destGUID, destName, destFlags, spellName, auraType)
    local settings = self.db.profile.pullDetect
    if not settings or not settings.enabled then return end

    local isAttack = event:find("_DAMAGE$") or event:find("_MISSED$")
    local mobGUID, unitGUID, unitName, unitFlags, kind, spell, bossAttack
    if isHostileNPC(destFlags) and isGroupUnit(sourceFlags)
        and (isAttack or event == "SPELL_CAST_SUCCESS" or (event == "SPELL_AURA_APPLIED" and auraType == "DEBUFF")) then
        mobGUID, unitGUID, unitName, unitFlags, kind = destGUID, sourceGUID, sourceName, sourceFlags, "hit"
        -- The swing events have no spell (their parameters are the damage), they are melee attacks
        if event:find("^SWING_") then
            spell = MELEE_ATTACK or MELEE or L["PullKindHit"]
        else
            spell = spellName
        end
    elseif isAttack and isHostileNPC(sourceFlags) and isGroupUnit(destFlags) then
        mobGUID, unitGUID, unitName, unitFlags, kind = sourceGUID, destGUID, destName, destFlags, "aggro"
        -- The attack of the boss is only saved in the diagnostic log
        if event:find("^SWING_") then
            bossAttack = MELEE_ATTACK or MELEE or L["PullKindHit"]
        else
            bossAttack = spellName
        end
    else
        return
    end
    if not Utils.IsRaidInstance() then return end

    if kind == "hit" then
        self:CheckPullFirstHit(mobGUID, unitName, spell)
    end
    local boss = self:GetPullableBoss(mobGUID)
    if boss then
        self:AddPullCandidate(boss, unitGUID, unitName, unitFlags, kind, spell, isAttack, mobGUID, bossAttack)
    end
end

-- Function that saves in the diagnostic log the first hit of the group after a pull by proximity: if it comes a moment
-- later, that player may have pulled it with an attack that the game showed after the start of the fight
function RaidKeeper:CheckPullFirstHit(mobGUID, unitName, spell)
    if not self.pullFirstHitWatch then return end
    local boss = getBoss(Utils.GetIdFromGUID(mobGUID))
    local watch = boss and self.pullFirstHitWatch[boss.name]
    if not watch then return end
    self.pullFirstHitWatch[boss.name] = nil

    local elapsed = GetTime() - watch
    if elapsed > PULL_FIRST_HIT_WINDOW then return end
    self:HistoryLog(string.format("Diagnóstico de %s: primer golpe de la banda: %s (%s), %.2f s después del pull.", boss.name,
        tostring(unitName), tostring(spell), elapsed))
end

-- Function that keeps the first contact with a boss until the boss enters combat. The damage confirms it at once (the boss
-- detection runs after this check); for the rest (spells, debuffs) the boss is checked a few times while waiting
function RaidKeeper:AddPullCandidate(boss, unitGUID, unitName, unitFlags, kind, spell, isAttack, mobGUID, bossAttack)
    local now = GetTime()
    local candidate = self.pullCandidates[boss.name]
    if candidate and now - candidate.time <= PULL_CONFIRM_WINDOW then
        -- An attack replaces a previous spell or debuff that has not started the fight in the time a projectile takes to
        -- arrive (Hunter's Mark just before the pull); otherwise the first contact is kept
        if not isAttack or candidate.isAttack or now - candidate.time < PULL_PROJECTILE_TIME then return end
    end

    candidate = {
        boss = boss, unitGUID = unitGUID, unitName = unitName, unitFlags = unitFlags, kind = kind, spell = spell, time = now,
        isAttack = isAttack, mobGUID = mobGUID, bossAttack = bossAttack,
    }
    self.pullCandidates[boss.name] = candidate

    local checks = math.floor(PULL_CONFIRM_WINDOW / PULL_CONFIRM_INTERVAL)
    for i = 1, checks do
        self:ScheduleTimer(function()
            if RaidKeeper.pullCandidates[boss.name] ~= candidate then return end
            RaidKeeper:StartBossTimerIfNeeded()
            if i == checks and RaidKeeper.pullCandidates[boss.name] == candidate then
                RaidKeeper.pullCandidates[boss.name] = nil
                RaidKeeper:HistoryLog(string.format("Contacto con %s descartado, el jefe no entró en combate: %s (%s)",
                    boss.name, tostring(unitName), tostring(spell or kind)))
            end
        end, i * PULL_CONFIRM_INTERVAL)
    end
end

-- Function that confirms the first contact with a boss when it enters combat, and announces it. Returns if there was one
function RaidKeeper:ConfirmPull(bossName)
    local candidate = self.pullCandidates[bossName]
    if not candidate then return false end
    self.pullCandidates[bossName] = nil
    if GetTime() - candidate.time > PULL_CONFIRM_WINDOW then return false end

    self:RegisterPull(candidate.boss, candidate.unitGUID, candidate.unitName, candidate.unitFlags, candidate.kind,
        candidate.spell, candidate.time, candidate.mobGUID,
        string.format("el primer ataque del jefe (%s)", tostring(candidate.bossAttack)))
    return true
end

-- Function that checks the target of a boss that has just entered combat: if nobody has touched it yet, the target is the one
-- that pulled it by proximity
function RaidKeeper:CheckPullByTarget(unit)
    local settings = self.db.profile.pullDetect
    if not settings or not settings.enabled then return end

    local boss = self:GetPullableBoss(UnitGUID(unit))
    if not boss then return end
    -- The boss is in combat: the first contact, if there was one, is the pull
    if self:ConfirmPull(boss.name) then return end
    local target = unit .. "target"
    if UnitExists(target) and (UnitInRaid(target) or UnitInParty(target) or UnitIsUnit(target, "player")) then
        self:RegisterPull(boss, UnitGUID(target), UnitName(target), nil, "aggro", nil, nil, UnitGUID(unit),
            "el objetivo del jefe al entrar en combate")
    end
end

-- Function that returns the pull of an encounter if it has just happened, to link it to its fight
function RaidKeeper:GetRecentPull(bossName)
    local pull = self.pulls[bossName]
    if pull and GetTime() - pull.time < PULL_WINDOW then
        return pull
    end
    return nil
end

-- Function that remembers the end of a pull countdown (launched with RaidKeeper or with DBM by any leader or assistant), to warn
-- about the pulls before it ends
function RaidKeeper:StartPullCountdown(seconds)
    self.pullCountdownEnd = GetTime() + seconds
    local countdownEnd = self.pullCountdownEnd
    self:ScheduleTimer(function()
        if RaidKeeper.pullCountdownEnd == countdownEnd then
            RaidKeeper.pullCountdownEnd = nil
        end
    end, seconds + PULL_COUNTDOWN_EXPIRATION)
end

-- Function that returns if a player can launch pull countdowns: the leader or an assistant (like DBM, which ignores the rest)
local function canLaunchCountdown(name)
    if GetNumRaidMembers() > 0 then
        for i = 1, GetNumRaidMembers() do
            local memberName, rank = GetRaidRosterInfo(i)
            if memberName == name then
                return rank and rank > 0
            end
        end
        return false
    end
    return true
end

-- Texts of the pull bar of DBM in each language, the same list that DBM uses
local DBM_PULL_TEXTS = {
    ["开怪倒计时"] = true, -- CN
    ["Pull in"] = true, -- DE, EN
    ["Iniciando en"] = true, -- ES
    ["Pull en"] = true, -- ES (old DBM)
    ["Pull dans"] = true, -- FR
    ["풀링"] = true, -- KR
    ["풀링 중 입니다"] = true, -- KR (old DBM)
    ["Атака"] = true, -- RU
    ["戰鬥準備"] = true, -- TW
}

-- Function that receives the pull countdowns of DBM ("/pull 10" sends "DBMv4-PT" with "10\tmapID", and "/pull 0" cancels it).
-- The old versions of DBM send "DBMv4-Pizza" with "10\tPull in"; the copies resent by the new versions add a third field
function RaidKeeper:CHAT_MSG_ADDON(_, prefix, message, channel, sender)
    local seconds
    if prefix == "DBMv4-PT" then
        seconds = tonumber((strsplit("\t", message or "")))
    elseif prefix == "DBMv4-Pizza" then
        local time, text, new = strsplit("\t", message or "")
        -- Only the pull bars (the break bars and the custom timers are ignored)
        if new or not DBM_PULL_TEXTS[text] then return end
        seconds = tonumber(time)
    else
        return
    end
    if not seconds or channel == "WHISPER" or not canLaunchCountdown(sender) then return end

    if seconds == 0 then
        self.pullCountdownEnd = nil
    elseif seconds >= 3 then
        self:StartPullCountdown(seconds)
    end
end

-- Function that returns the data of a pull that is saved in the history
local function getPullForHistory(pull)
    if not pull or not RaidKeeper.db.profile.pullDetect.saveHistory then return nil end
    return { player = pull.player, kind = pull.kind, pet = pull.pet, spell = pull.spell, early = pull.early }
end

-- Function that registers activity of a boss (or one of its adds) in combat. Several bosses can be engaged at the same time,
-- and a fight without activity for ENGAGE_TIMEOUT seconds is considered abandoned, so a missed kill or wipe can never block
-- the detection of the next bosses.
function RaidKeeper:TouchBoss(guid, id)
    local boss = getBoss(id)
    if not boss then return end

    local now = Utils.GetLocalTime()

    -- The combat log keeps showing the boss and its adds for a few seconds after the kill
    local lastKill = self.recentKills[boss.name]
    if lastKill and now - lastKill < RECENT_KILL_WINDOW then return end

    local fight = self.engagedBosses[boss.mobID]

    if fight and now - fight.lastSeen > (BOSS_ENGAGE_TIMEOUT[boss.mobID] or ENGAGE_TIMEOUT) then
        self:HistoryLog(string.format("Combate contra %s abandonado (sin actividad).", fight.name))
        self:RegisterWipe(fight)
        fight = nil
    end

    if not fight then
        -- The boss enters combat: the first contact with it is confirmed as the pull
        self:ConfirmPull(boss.name)
        fight = {
            name = boss.name,
            guid = guid,
            mobID = boss.mobID,
            startTime = now,
            lastSeen = now,
            pull = self:GetRecentPull(boss.name),
        }
        self.engagedBosses[boss.mobID] = fight
        self:CancelWipeCheck()
        self:UpdateRaidContextFromGame(boss.mobID)
        fight.raidKey = self:GetCurrentRaidKey()
        self:HistoryLog(string.format("Combate contra jefe detectado: %s (MobId: %s)", boss.name, tostring(boss.mobID)))
        self:OnBossEngagedLoot()

        if VICTORY_BY_HEALTH[boss.mobID] then
            self:StartHealthCheck()
        end
    end

    fight.lastSeen = now
    if id == boss.mobID then
        fight.guid = guid
    end
end

-- Function that returns the wipes not yet assigned to a kill, by boss, of the current character in the current raid.
-- They are saved in the profile so a reload does not lose them.
-- Function that returns the key of the current raid (instance and difficulty), to know which raid the wipes belong to
function RaidKeeper:GetCurrentRaidKey()
    return tostring(self.currentInstanceKey) .. ":" .. tostring(self.currentDifficultyID)
end

-- The raid key is given when the player may be outside the instance (the wipe of a fight that started inside)
function RaidKeeper:GetPendingWipes(raidKey)
    local profile = self.db.profile
    profile.pendingWipes = profile.pendingWipes or {}

    local character = Utils.GetCharacterKey()
    raidKey = raidKey or self:GetCurrentRaidKey()
    local entry = profile.pendingWipes[character]
    if not entry or entry.raidKey ~= raidKey then
        entry = { raidKey = raidKey, bosses = {} }
        profile.pendingWipes[character] = entry
    end
    return entry.bosses
end

-- Function that counts a wipe of a boss fight, if it lasted enough to be a real attempt
function RaidKeeper:RegisterWipe(fight)
    local duration = (fight.lastSeen or fight.startTime) - fight.startTime
    if duration < MIN_WIPE_DURATION then return end

    local bosses = self:GetPendingWipes(fight.raidKey)
    local now = Utils.GetLocalTime()

    local data = bosses[fight.mobID]
    if not data or now - (data.lastTime or 0) > PENDING_WIPES_EXPIRATION then
        data = { count = 0 }
    end
    data.count = data.count + 1
    data.lastTime = now
    -- Who pulled each attempt (nil if it was not seen)
    data.pulls = data.pulls or {}
    data.pulls[data.count] = getPullForHistory(fight.pull) or false
    bosses[fight.mobID] = data

    self:HistoryLog(string.format("Wipe en %s (n.º %d, duración %d:%02d)", fight.name, data.count, math.floor(duration / 60), duration % 60))
end

-- Function that returns the wipes of a boss before its kill and who pulled each one, and forgets them
function RaidKeeper:TakePendingWipes(mobID)
    local bosses = self:GetPendingWipes()
    local data = bosses[mobID]
    bosses[mobID] = nil
    if not data or Utils.GetLocalTime() - (data.lastTime or 0) > PENDING_WIPES_EXPIRATION then
        return 0, nil
    end
    return data.count or 0, data.pulls
end

-- Function that checks if the unit is an engaged boss whose health means the raid has won
function RaidKeeper:CheckHealthVictory(unit)
    if not unit or not UnitExists(unit) then return end

    local guid = UnitGUID(unit)
    local id = Utils.GetIdFromGUID(guid)
    local mobID = HEALTH_UNIT_ALIASES[id] or id
    local mode = VICTORY_BY_HEALTH[mobID]
    local fight = mobID and self.engagedBosses[mobID]
    if not mode or not fight then return end

    local health, maxHealth = UnitHealth(unit), UnitHealthMax(unit)
    if not maxHealth or maxHealth <= 0 then return end
    fight.lastHealth, fight.lastMaxHealth = health, maxHealth

    local won = false
    if mode == "depleted" then
        won = UnitIsDead(unit) or health <= 1
    elseif mode == "full" then
        won = not UnitIsDead(unit) and health >= maxHealth
    end

    if won then
        self:HistoryLog(string.format("Victoria detectada por vida del jefe: %s", fight.name))
        self:HandleBossKill(fight.name, guid, mobID)
        return true
    end
end

-- Function that returns true if any engaged boss ends by health (Gunship Battle, Valithria)
function RaidKeeper:HasHealthVictoryFight()
    for mobID in pairs(self.engagedBosses) do
        if VICTORY_BY_HEALTH[mobID] then
            return true
        end
    end
    return false
end

-- Function that checks periodically the health of the boss, looking for it in the boss frames and the targets of the raid
-- (UNIT_HEALTH does not fire for the raid targets, and the boss may not be targeted by the player)
function RaidKeeper:StartHealthCheck()
    if self.healthCheckTimer then return end
    self.healthCheckTimer = self:ScheduleRepeatingTimer(function()
        if not RaidKeeper:HasHealthVictoryFight() then
            RaidKeeper:CancelHealthCheck()
            return
        end
        for _, unit in ipairs(BOSS_UNITS) do
            if RaidKeeper:CheckHealthVictory(unit) then return end
        end
        if RaidKeeper:CheckHealthVictory("target") or RaidKeeper:CheckHealthVictory("focus") then return end
        for i = 1, GetNumRaidMembers() do
            if RaidKeeper:CheckHealthVictory("raid" .. i .. "target") then return end
        end
    end, HEALTH_CHECK_INTERVAL)
end

function RaidKeeper:CancelHealthCheck()
    if self.healthCheckTimer then
        self:CancelTimer(self.healthCheckTimer, true)
        self.healthCheckTimer = nil
    end
end

-- Function that registers the hostile bosses found in the boss frames, the raid member targets and the current target
function RaidKeeper:StartBossTimerIfNeeded()
    local units = {}
    for _, unit in ipairs(BOSS_UNITS) do
        tinsert(units, unit)
    end
    for i = 1, GetNumRaidMembers() do
        tinsert(units, "raid" .. i .. "target")
    end
    tinsert(units, "target")

    for _, unit in ipairs(units) do
        if UnitExists(unit) and UnitCanAttack("player", unit) and UnitAffectingCombat(unit) then
            local guid = UnitGUID(unit)
            self:CheckPullByTarget(unit)
            self:TouchBoss(guid, Utils.GetIdFromGUID(guid))
        end
    end
end

-- Function that runs when a player enters combat, caching the data of the instance and the boss they are fighting
function RaidKeeper:PLAYER_REGEN_DISABLED()
    -- Before the boss detection, so the diagnostics of the pull see that the player is in combat
    self:SetCombatEntry(UnitName("player"), true)
    if not Utils.IsRaidInstance() then return end

    self.inCombat = true
    self.combatStartTime = Utils.GetLocalTime()

    -- Cache instance context
    self:UpdateRaidContextFromGame()

    -- Try immediate boss detection
    self:StartBossTimerIfNeeded()
end

-- Function that runs when a player leaves combat. The boss fights are not discarded here, because the player may have died
-- while the raid continues fighting. They are discarded when the whole raid is out of combat (wipe).
function RaidKeeper:PLAYER_REGEN_ENABLED()
    self:SetCombatEntry(UnitName("player"), false)
    self.inCombat = false
    self.combatStartTime = nil

    if next(self.engagedBosses) then
        self:ScheduleWipeCheck()
    end

    self:ShowReloadPromptIfPending()
end

-- Function that offers to reload the interface after an important boss, once the player is out of combat
function RaidKeeper:ShowReloadPromptIfPending()
    if not self.pendingReloadPrompt then return end
    if UnitAffectingCombat("player") then return end

    self.pendingReloadPrompt = nil
    StaticPopup_Show("RAIDKEEPER_RELOAD_AFTER_BOSS")
end

-- Function that checks if any raid member is still in combat
local function isRaidInCombat()
    if UnitAffectingCombat("player") then return true end
    for i = 1, GetNumRaidMembers() do
        local unit = "raid" .. i
        if UnitAffectingCombat(unit) then
            return true
        end
    end
    return false
end

-- Function that checks periodically if the raid has wiped, to discard the engaged boss fights
function RaidKeeper:ScheduleWipeCheck()
    self:CancelWipeCheck()
    self.wipeCheckTimer = self:ScheduleRepeatingTimer(function()
        if not next(RaidKeeper.engagedBosses) then
            RaidKeeper:CancelWipeCheck()
            return
        end
        if not isRaidInCombat() then
            for mobID, fight in pairs(RaidKeeper.engagedBosses) do
                -- These fights end with the kill, or by inactivity timeout
                if not KEEP_FIGHT_OUT_OF_COMBAT[mobID] then
                    local healthText = fight.lastHealth and string.format(" (última vida vista: %d de %d)", fight.lastHealth, fight.lastMaxHealth) or ""
                    RaidKeeper:HistoryLog(string.format("Combate contra %s terminado sin muerte del jefe.%s", fight.name, healthText))
                    RaidKeeper:RegisterWipe(fight)
                    RaidKeeper.engagedBosses[mobID] = nil
                end
            end
            RaidKeeper:CancelWipeCheck()
            if not RaidKeeper:HasHealthVictoryFight() then
                RaidKeeper:CancelHealthCheck()
            end
        end
    end, WIPE_CHECK_INTERVAL)
end

function RaidKeeper:CancelWipeCheck()
    if self.wipeCheckTimer then
        self:CancelTimer(self.wipeCheckTimer, true)
        self.wipeCheckTimer = nil
    end
end

-- Function that runs during combat, detects whether a boss (or one of its adds) has been involved in combat and whether the boss has died.
-- If it is an instance boss, the respective history will be saved
function RaidKeeper:COMBAT_LOG_EVENT_UNFILTERED(_, timestamp, event, sourceGUID, sourceName, sourceFlags, destGUID, destName, destFlags, spellId, spellName, spellSchool, auraType)
    if not event then return end

    -- Before the boss detection: the pull is the first contact, when the fight is not engaged yet
    self:CheckPullEvent(event, sourceGUID, sourceName, sourceFlags, destGUID, destName, destFlags, spellName, auraType)

    if event == "UNIT_DIED" then
        if not destGUID or not destFlags or bit.band(destFlags, COMBATLOG_OBJECT_TYPE_NPC) == 0 then return end

        local id = Utils.GetIdFromGUID(destGUID)
        -- The death of an add (gunship crew, Valithria adds...) does not finish the encounter
        if Utils.IsBossAdd(id) then return end

        local boss = getBoss(id)
        if not boss or not Utils.IsRaidInstance() then return end

        -- Other bosses of an encounter already saved (Blood Prince Council...)
        local lastKill = self.recentKills[boss.name]
        if lastKill and Utils.GetLocalTime() - lastKill < RECENT_KILL_WINDOW then return end

        local mode = VICTORY_BY_HEALTH[boss.mobID]
        if mode == "full" then
            -- Valithria must be healed: if she dies, the raid has lost
            self:HistoryLog(string.format("%s ha muerto, combate perdido.", boss.name))
            self.engagedBosses[boss.mobID] = nil
            return
        elseif mode == "depleted" and not self.engagedBosses[boss.mobID] then
            -- Gunship Battle: only the enemy ship is engaged, the death of our own ship is a wipe
            return
        end

        self:HistoryLog(string.format("Jefe muerto: %s (MobId: %s)", boss.name, tostring(boss.mobID)))
        self:HandleBossKill(boss.name, destGUID, boss.mobID)
        return
    end

    -- Victory spell cast by an engaged boss (Valithria: Dreamwalker's Rage)
    if spellId and (event == "SPELL_CAST_START" or event == "SPELL_CAST_SUCCESS" or event == "SPELL_AURA_APPLIED") then
        for mobID, fight in pairs(self.engagedBosses) do
            local spells = VICTORY_SPELLS[mobID]
            if spells and spells[spellId] then
                self:HistoryLog(string.format("Victoria detectada por hechizo: %s", fight.name))
                self:HandleBossKill(fight.name, sourceGUID or fight.guid, mobID)
                return
            end
        end
    end

    -- Boss detection: any damage done or received by a hostile boss NPC (or one of its adds) registers the fight
    if not (event:find("_DAMAGE$") or event:find("_MISSED$")) then return end

    local destHostile = isHostileNPC(destFlags)
    local sourceHostile = isHostileNPC(sourceFlags)
    if not destHostile and not sourceHostile then return end
    if not Utils.IsRaidInstance() then return end

    if destHostile then
        self:TouchBoss(destGUID, Utils.GetIdFromGUID(destGUID))
    end
    if sourceHostile then
        self:TouchBoss(sourceGUID, Utils.GetIdFromGUID(sourceGUID))
    end
end

-- Function that runs when the boss frames change (boss1..boss4), to detect the start of the encounter
function RaidKeeper:INSTANCE_ENCOUNTER_ENGAGE_UNIT()
    if not Utils.IsRaidInstance() then return end
    self:StartBossTimerIfNeeded()
end

-- Encounters that end without the boss dying (Gunship Battle, Valithria): the health of the boss is checked
function RaidKeeper:UNIT_HEALTH(_, unit)
    if not next(self.engagedBosses) then return end
    self:CheckHealthVictory(unit)
end

-- Encounters that end without the boss dying: last resort, the victory yell
function RaidKeeper:CHAT_MSG_MONSTER_YELL(_, message, sender)
    if not message then return end

    for mobID, fight in pairs(self.engagedBosses) do
        local yells = VICTORY_YELLS[mobID]
        if yells and yells[message] then
            self:HistoryLog(string.format("Victoria detectada por grito: %s", fight.name))
            self:HandleBossKill(fight.name, fight.guid, mobID)
            return
        end
    end

    -- Gunship Battle: the yells are saved in the log to know the victory yell of the server (the client may not be in english)
    for mobID in pairs(self.engagedBosses) do
        if VICTORY_BY_HEALTH[mobID] == "depleted" then
            self:HistoryLog(string.format("Grito de %s: %s", tostring(sender), message))
            return
        end
    end
end

-- Function that handles the boss kill event, calculating the fight duration and saving the history with the boss name and timestamps
function RaidKeeper:HandleBossKill(bossName, bossGUID, bossID)
    if not bossName or not bossGUID or not bossID then return end
    if not Utils.IsRaidInstance() then return end

    local endTime = Utils.GetLocalTime()

    -- Encounters with several bosses with the same name (Blood Prince Council, Twin Val'kyr, Faction Champions) are saved only once
    local lastKill = self.recentKills[bossName]
    if lastKill and endTime - lastKill < RECENT_KILL_WINDOW then
        self.engagedBosses[bossID] = nil
        return
    end
    self.recentKills[bossName] = endTime

    local fight = self.engagedBosses[bossID]
    local startTime = (fight and fight.startTime) or self.combatStartTime or endTime
    local duration = math.max(0, endTime - startTime)

    -- Discard the fights of this encounter (all the bosses with the same name), keeping who pulled it
    local pull = fight and fight.pull
    for mobID, engaged in pairs(self.engagedBosses) do
        if mobID == bossID or engaged.name == bossName then
            pull = pull or engaged.pull
            self.engagedBosses[mobID] = nil
        end
    end
    if not next(self.engagedBosses) then
        self:CancelWipeCheck()
        self:CancelHealthCheck()
    end

    self:OnBossKilledLoot()

    -- Automatic saving disabled: the kill is only logged, and the wipes of this boss are forgotten
    if not self.db.profile.historyAutoSave then
        self:UpdateRaidContextFromGame(bossID)
        self:TakePendingWipes(bossID)
        self:HistoryLog(string.format("%s no guardado: el guardado automático del historial está desactivado.", bossName))
        return
    end

    self:ScheduleGetOrCreate(bossID, bossName, startTime, endTime, duration, pull)

    -- Reload offered to write the history to disk: "important" (RELOAD_PROMPT_BOSSES), "all" or "never"
    local reloadPrompt = self.db.profile.historyReloadPrompt or "never"
    if reloadPrompt == "all" or (reloadPrompt == "important" and RELOAD_PROMPT_BOSSES[bossID]) then
        self.pendingReloadPrompt = true
        self:ShowReloadPromptIfPending()
    end
end

-- Function that saves the boss kill right away with the instance ID known at this moment. The kill creates or updates the lockout
-- on the server, but the client only receives it after RequestRaidInfo(), so the ID is completed later in OnInstanceInfoUpdated.
function RaidKeeper:ScheduleGetOrCreate(bossID, bossName, bossStartTime, bossEndTime, bossDuration, pull)
    if not self:UpdateRaidContextFromGame(bossID) then return end

    -- An approximate ID is not used to search or update the records: it may be the lockout of the other difficulty
    local instanceID, isExact = self:GetInstanceID()
    if not isExact then
        instanceID = 0
    end
    local timestamp = self:ExecuteGetOrCreate(instanceID, bossID, bossName, bossStartTime, bossEndTime, bossDuration)

    -- Wipes before the kill (attempts = wipes + 1), and who pulled each attempt
    if timestamp then
        local wipes, wipePulls = self:TakePendingWipes(bossID)
        local history = self.db.profile.history[timestamp]
        for _, kill in ipairs(history and history.bossKills or {}) do
            if kill.id == bossID then
                kill.pull = getPullForHistory(pull)
                if wipePulls and next(wipePulls) and self.db.profile.pullDetect.saveHistory then
                    kill.wipePulls = wipePulls
                end
                kill.wipes = (kill.wipes or 0) + wipes
                self:HistoryLog(string.format("Intentos en %s: %d (%d wipes)", bossName, kill.wipes + 1, kill.wipes))
                break
            end
        end
    end

    -- If the ID is not exact, it is confirmed when the game sends the updated lockouts
    if timestamp and not isExact then
        local history = self.db.profile.history[timestamp]
        if history then
            self.pendingInstanceID = {
                timestamp = timestamp,
                name = self.currentInstanceNameGame,
                difficultyID = self.currentDifficultyID,
                rawDifficultyID = self.currentRawDifficultyID,
                maxPlayers = self.currentMaxPlayers,
            }
        end
    end

    RequestRaidInfo()
end

-- Function that runs when entering a new zone. If it is a raid, the lockouts are requested to know the instance ID beforehand
function RaidKeeper:OnZoneChanged()
    -- Leaving the instance does not discard the boss fights: after dying, the spirit appears in the graveyard outside the instance.
    -- They end as a wipe when the whole raid is out of combat, or by inactivity.
    if not Utils.IsRaidInstance() then
        return
    end
    self:UpdateRaidContextFromGame()
    RequestRaidInfo()
end

-- Function that runs when the game updates the lockout list. If a record is waiting for its instance ID, it is updated
function RaidKeeper:OnInstanceInfoUpdated()
    local pending = self.pendingInstanceID
    if not pending then return end

    local history = self.db.profile.history[pending.timestamp]
    if not history then
        self.pendingInstanceID = nil
        return
    end

    local instanceID, isExact = self:GetInstanceID(pending.name, pending.difficultyID, pending.rawDifficultyID, pending.maxPlayers)
    if not instanceID or instanceID == 0 then return end

    -- An approximate ID is used only if the record has none; it keeps waiting for the exact one
    if isExact or not history.instanceID or history.instanceID == 0 then
        if history.instanceID ~= instanceID then
            history.instanceID = instanceID
            self:HistoryLog(string.format("ID de instancia obtenido: %d (%s)%s", instanceID, tostring(history.instanceName), isExact and "" or " (aproximado)"))
        end
    end
    if isExact then
        self.pendingInstanceID = nil
    end
end

-- Function that compares two instance names, by text or by the key of the add-on
local function isSameInstance(name1, name2)
    if not name1 or not name2 then return false end
    if string.lower(name1) == string.lower(name2) then return true end
    local key1 = Utils.GetInstanceKeyByLabel(name1)
    return key1 ~= nil and key1 == Utils.GetInstanceKeyByLabel(name2)
end

-- Function that checks the game's saved instance data to find the lockout ID of the given raid (by default the current one).
-- Returns the ID and true if the lockout has exactly the same difficulty. If there is no exact lockout, the one with the same size
-- is returned as a fallback (servers that share the lockout between normal and heroic), with false: it may be the lockout of the
-- other difficulty (for example the 25N lockout, while the new 25H lockout has not been received yet).
function RaidKeeper:GetInstanceID(instanceName, difficultyID, rawDifficultyID, maxPlayers)
    instanceName = instanceName or self.currentInstanceNameGame
    difficultyID = difficultyID or self.currentDifficultyID
    rawDifficultyID = rawDifficultyID or self.currentRawDifficultyID
    maxPlayers = maxPlayers or self.currentMaxPlayers

    local fallbackID = nil
    for i = 1, GetNumSavedInstances() do
        local name, id, _, difficulty, locked, _, _, isRaid, savedMaxPlayers = GetSavedInstanceInfo(i)
        if isRaid and locked and id and id > 0 and isSameInstance(name, instanceName) then
            if difficulty == difficultyID then
                return id, true
            end
            if not fallbackID and (difficulty == rawDifficultyID or (maxPlayers and savedMaxPlayers == maxPlayers)) then
                fallbackID = id
            end
        end
    end
    return fallbackID or 0, false
end

-- Function that gets the record of the current character for this raid in the current reset (by instance ID, or by instance and difficulty)
-- and updates it with the boss kill, or creates a new one
function RaidKeeper:ExecuteGetOrCreate(instanceID, bossID, bossName, bossStartTime, bossEndTime, bossDuration)
    self:InitializeHistory()

    local players = self:GetCurrentRaidData()
    if not players then
        return nil
    end

    -- The instance configured in the options is not used: it may be another raid (for example a raid of someone else)
    local instanceKey = self.currentInstanceKey or Utils.GetBossInstanceKey(bossID)
    if not instanceKey or instanceKey == "" then
        self:HistoryLog(string.format("%s no guardado: no se pudo identificar la instancia.", tostring(bossName)))
        return nil
    end

    local difficultyID = self.currentDifficultyID or 1
    local instanceLevel = Utils.GetRaidDifficultyKeyById(instanceKey, difficultyID) or ("l" .. difficultyID)

    local existingTimestamp = nil
    if instanceID and instanceID > 0 then
        existingTimestamp = self:FindHistoryByInstanceID(instanceID, instanceKey, instanceLevel)
    end
    if not existingTimestamp then
        existingTimestamp = self:FindHistoryByInstanceKey(instanceKey, instanceLevel)
    end

    if existingTimestamp then
        -- Update existing entry: new boss kill + refresh roster
        self:UpdateRaidHistory(
            instanceID, existingTimestamp, players,
            bossID, bossName, bossStartTime, bossEndTime, bossDuration
        )
        self.selectedHistoryTimestamp = existingTimestamp
        self:HistoryLog(string.format("Registro actualizado (%s): %s, ID %s", existingTimestamp, bossName, tostring(instanceID)))
    else
        -- Create new entry: first boss kill of this raid in current reset
        self:CreateRaidHistory(
            instanceID, instanceKey, difficultyID, players,
            bossID, bossName, bossStartTime, bossEndTime, bossDuration
        )
        self.selectedHistoryTimestamp = tostring(bossStartTime)
        self:HistoryLog(string.format("Registro creado (%s): %s, ID %s", self.selectedHistoryTimestamp, bossName, tostring(instanceID)))
    end

    return self.selectedHistoryTimestamp
end

-- Function that checks the game's saved instance data to find the timestamp of the next raid reset, if available, by looking for locked raid instances and their reset times
function RaidKeeper:GetNextRaidReset()
    local numSaved = GetNumSavedInstances()
    for i = 1, numSaved do
        local _, _, reset, _, locked, extended, _, isRaid, _ = GetSavedInstanceInfo(i)
        if isRaid and locked and not extended and reset and reset > 0 then
            return Utils.GetLocalTime() + reset
        end
    end
    return nil
end

-- Function that calculates the timestamp of the next raid reset based on the configured reset day and hour, taking into account the current server time and date
function RaidKeeper:CalculateNextRaidReset()
    local now = Utils.GetLocalTime()
    local currentDate = date("*t", now)

    local resetDay  = self.db.profile.resetDay  or 3   -- 0=Sunday .. 6=Saturday, 3=Wednesday
    local resetHour = self.db.profile.resetHour or 9

    local currentWeekday = tonumber(date("%w", now))
    local daysUntilReset = (resetDay - currentWeekday) % 7

    -- If today IS the reset day but reset hour already passed, push to next week
    if daysUntilReset == 0 and currentDate.hour >= resetHour then
        daysUntilReset = 7
    end

    local nextResetDate = date("*t", now + (daysUntilReset * 86400))
    nextResetDate.hour = resetHour
    nextResetDate.min = 0
    nextResetDate.sec = 0

    return time(nextResetDate)
end

-- Function that returns the timestamps of the last and next raid reset, using the game's data if available or calculating it if not
function RaidKeeper:GetCurrentResetPeriod()
    local nextReset = self:GetNextRaidReset()

    if not nextReset then
        nextReset = self:CalculateNextRaidReset()
    end

    local lastReset = nextReset - 604800  -- 7 days in secondsAceGui
    return lastReset, nextReset
end

-- Function that checks if a history entry belongs to the current character. The history is shared by all the characters
-- of the account, but each character has its own lockouts. Old entries without character are recognized by the roster.
local function isFromCurrentCharacter(history)
    if history.character then
        return history.character == Utils.GetCharacterKey()
    end
    local playerName = UnitName("player")
    return history.players ~= nil and playerName ~= nil and history.players[playerName] ~= nil
end

-- Function that searches the raid history for an entry of the current character matching the given instance ID within the current reset period, returning its timestamp if found or nil otherwise.
-- If the instance and difficulty are given, the entry must also match them (an approximate ID can belong to the other difficulty).
function RaidKeeper:FindHistoryByInstanceID(instanceID, instanceKey, instanceLevel)
    if not instanceID or instanceID == 0 then return nil end

    local lastReset, nextReset = self:GetCurrentResetPeriod()
    for ts, history in pairs(self.db.profile.history) do
        local t = tonumber(ts)
        if t and t >= lastReset and t < nextReset and isFromCurrentCharacter(history)
            and (not instanceKey or history.instance == instanceKey)
            and (not instanceLevel or history.instanceLevel == instanceLevel) then
            if history.instanceID == instanceID then
                return ts
            end
        end
    end

    return nil
end

-- Function that searches the raid history for an entry of the current character matching the given instance key within the current reset period, returning its timestamp if found or nil otherwise
function RaidKeeper:FindHistoryByInstanceKey(instanceKey, instanceLevel)
    if not instanceKey or instanceKey == "" then return nil end

    local lastReset, nextReset = self:GetCurrentResetPeriod()
    for ts, history in pairs(self.db.profile.history) do
        local t = tonumber(ts)
        if t and t >= lastReset and t < nextReset and isFromCurrentCharacter(history) then
            if history.instance == instanceKey and history.instanceLevel == instanceLevel then
                return ts
            end
        end
    end

    return nil
end
