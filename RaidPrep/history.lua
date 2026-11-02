local LibStub = LibStub
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local AceConfigDialog = LibStub and LibStub("AceConfigDialog-3.0", true)
local AceAddon = LibStub and LibStub("AceAddon-3.0", true)
local AceGUI = LibStub and LibStub("AceGUI-3.0")

local RaidPrep = nil
if AceAddon then
    RaidPrep = AceAddon:GetAddon("RaidPrep", true)
end

if not RaidPrep then
    RaidPrep = _G["RaidPrep"]
end

local L = AceLocale:GetLocale("RaidPrep")

local DIALOG_NAME = "RaidPrepDialog"

RaidPrep.raidHistoryFrame = nil
RaidPrep.raidHistoryLeftPanel = nil
RaidPrep.raidHistoryRightPanel = nil
RaidPrep.selectedHistoryTimestamp = nil
RaidPrep.editNoteDialog = nil
RaidPrep.roleSelectorDialog = nil
RaidPrep.inCombat = RaidPrep.inCombat or false
RaidPrep.combatStartTime = RaidPrep.combatStartTime or nil
RaidPrep.currentInstanceNameGame = nil
RaidPrep.currentInstanceKey = nil
RaidPrep.currentDifficultyID = nil
RaidPrep.currentMaxPlayers = nil
RaidPrep.pendingInstanceID = nil
-- Boss fights in progress, by main mob ID: { name, guid, mobID, startTime, lastSeen }
RaidPrep.engagedBosses = {}
-- Last kill time by boss name, to save only once the encounters with several bosses
RaidPrep.recentKills = {}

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

-- Max lines of the automatic history log saved in RaidPrep_DB.global.historyLog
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

-- WoW only writes the SavedVariables on logout or reload, so a crash loses the history of the session
StaticPopupDialogs["RAIDPREP_RELOAD_AFTER_BOSS"] = {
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

StaticPopupDialogs["RAIDPREP_CLEAR_HISTORY"] = {
    text = L["ConfirmClearHistory"],
    button1 = L["Yes"],
    button2 = L["No"],
    OnAccept = function()
        RaidPrep:ClearAllHistory()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
    preferredIndex = 3,
}

-- Function that deletes all the raid history (all the characters of the account) and the data waiting to be added to it
function RaidPrep:ClearAllHistory()
    wipe(self.db.profile.history)
    self.db.profile.pendingWipes = nil
    self.pendingInstanceID = nil
    self.selectedHistoryTimestamp = nil

    self:RefreshHistoryList()
    self:ShowEmptyPlayerList()
    Utils.PrintMessage("|cff00ff00[RaidPrep]|r " .. L["HistoryCleared"])
end

-- Function to show the raid history frame
function RaidPrep:ShowRaidHistoryFrame()
    local open = false
    if AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames[DIALOG_NAME] then
        open = true
    end
    if open then
        AceConfigDialog:Close(DIALOG_NAME)
    end

    self:InitializeHistory()

    if self.raidHistoryFrame then
        self.raidHistoryFrame:Release()
        self.raidHistoryFrame = nil
    end

    -- Main frame
    local frame = AceGUI:Create("Frame")
    frame:SetTitle(L["RaidHistory"])
    frame:SetStatusText(L["RaidHistoryStatus"])
    frame:SetLayout("Fill")
    frame:SetWidth(900)
    frame:SetHeight(600)

    local frameWidget = frame.frame
    if frameWidget then
        _G["RaidPrepHistoryFrame"] = frameWidget
        -- The frame is recorded in the global table of special frames so that it can be closed by pressing the ESC key
        local found = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "RaidPrepHistoryFrame" then
                found = true
                break
            end
        end
        if not found then
            tinsert(UISpecialFrames, "RaidPrepHistoryFrame")
        end
        -- Hide the resize button
        frameWidget:SetResizable(false)
        if frameWidget.sizer_se then frameWidget.sizer_se:Hide() end
        if frameWidget.sizer_s then frameWidget.sizer_s:Hide() end
        if frameWidget.sizer_e then frameWidget.sizer_e:Hide() end
    end

    frame:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
        self.raidHistoryFrame = nil
        self.selectedHistoryTimestamp = nil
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
function RaidPrep:RefreshHistoryList()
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
function RaidPrep:RefreshPlayerList()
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
function RaidPrep:ShowEmptyPlayerList()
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

-- Function to show role selector dialog
function RaidPrep:ShowRoleSelector(player)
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
        _G["RaidPrepRoleSelectorDialog"] = frameWidget
        local found = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "RaidPrepRoleSelectorDialog" then
                found = true
                break
            end
        end
        if not found then
            tinsert(UISpecialFrames, "RaidPrepRoleSelectorDialog")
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
function RaidPrep:ShowEditNoteDialog(raid, player)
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
        _G["RaidPrepAddNoteDialog"] = frameWidget
        local found = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "RaidPrepAddNoteDialog" then
                found = true
                break
            end
        end
        if not found then
            tinsert(UISpecialFrames, "RaidPrepAddNoteDialog")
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
function RaidPrep:InitializeHistory()
    if not self.db.profile.history then
        self.db.profile.history = {}
    end
end

-- Function that obtains current raid data
function RaidPrep:GetCurrentRaidData()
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
function RaidPrep:CleanOldHistory(maxEntries)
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
            Utils.PrintMessage("|cffFF8000[RaidPrep]|r " .. string.format(L["OldRaidsDeleted"], toDelete, maxEntries))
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

function RaidPrep:CreateRaidHistory(instanceID, instanceKey, difficulty, players, bossID, bossName, startTime, endTime, combatDuration)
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
function RaidPrep:UpdateRaidHistory(instanceID, timestamp, players, bossID, bossName, startTime, endTime, combatDuration)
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
function RaidPrep:GetHistoryList()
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
        row:AddChild(cell)
    end
    parent:AddChild(row)
end

-- Function that shows a window with the bosses killed in a raid history, sorted by kill order
function RaidPrep:ShowBossKillsWindow(history)
    if not history then return end

    if self.bossKillsFrame then
        AceGUI:Release(self.bossKillsFrame)
        self.bossKillsFrame = nil
    end

    local frame = AceGUI:Create("Frame")
    frame:SetTitle(L["BossKillsTitle"])
    frame:SetLayout("Fill")
    frame:SetWidth(700)
    frame:SetHeight(420)
    frame:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
        RaidPrep.bossKillsFrame = nil
    end)
    self.bossKillsFrame = frame

    -- Configure to close with ESC
    _G["RaidPrepBossKillsFrame"] = frame.frame
    local found = false
    for _, name in ipairs(UISpecialFrames) do
        if name == "RaidPrepBossKillsFrame" then
            found = true
            break
        end
    end
    if not found then
        tinsert(UISpecialFrames, "RaidPrepBossKillsFrame")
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

    local widths = { 30, 200, 115, 115, 60, 60, 60 }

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
        }, widths)
    end

    frame:SetStatusText(string.format(L["BossKillsSummary"], #kills, totalWipes, formatDuration(totalDuration)))
end

-- Funtion that shows the export window with the given text
function RaidPrep:ShowExportWindow(title, data)
    local frame = AceGUI:Create("Frame")
    frame:SetTitle(L["Export"])
    frame:SetLayout("Fill")
    frame:SetWidth(600)
    frame:SetHeight(400)

    frame:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
    end)

    -- Configure to close with ESC
    _G["RaidPrepExportFrame"] = frame.frame
    local found = false
    for _, name in ipairs(UISpecialFrames) do
        if name == "RaidPrepExportFrame" then
            found = true
            break
        end
    end
    if not found then
        tinsert(UISpecialFrames, "RaidPrepExportFrame")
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
function RaidPrep:GenerateExportText(history)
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
    table.insert(lines, string.format("%s: %s", L["GeneratedBy"], "RaidPrep"))
    table.insert(lines, "")

    return table.concat(lines, "\n")
end

-- Function that shows statistics about the raid history
function RaidPrep:ShowHistoryStats()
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

    local memUsage = GetAddOnMemoryUsage("RaidPrep")

    print("|cff00ff00[RaidPrep]|r " .. (L["HistoryStats"]))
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
function RaidPrep:UpdateRaidContextFromGame(bossID)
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
function RaidPrep:HistoryPrint(message)
    if self.db and self.db.profile and self.db.profile.historyShowChat == false then return end
    Utils.PrintMessage("|cff00ff00[RaidPrep]|r " .. message)
end

-- Function that prints a message of the automatic history and keeps it in a small log in the SavedVariables
-- (RaidPrep_DB.global.historyLog), to be able to review later what happened during a raid
function RaidPrep:HistoryLog(message)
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

-- Function that registers activity of a boss (or one of its adds) in combat. Several bosses can be engaged at the same time,
-- and a fight without activity for ENGAGE_TIMEOUT seconds is considered abandoned, so a missed kill or wipe can never block
-- the detection of the next bosses.
function RaidPrep:TouchBoss(guid, id)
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
        fight = {
            name = boss.name,
            guid = guid,
            mobID = boss.mobID,
            startTime = now,
            lastSeen = now,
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
function RaidPrep:GetCurrentRaidKey()
    return tostring(self.currentInstanceKey) .. ":" .. tostring(self.currentDifficultyID)
end

-- The raid key is given when the player may be outside the instance (the wipe of a fight that started inside)
function RaidPrep:GetPendingWipes(raidKey)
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
function RaidPrep:RegisterWipe(fight)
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
    bosses[fight.mobID] = data

    self:HistoryLog(string.format("Wipe en %s (n.º %d, duración %d:%02d)", fight.name, data.count, math.floor(duration / 60), duration % 60))
end

-- Function that returns the wipes of a boss before its kill, and forgets them
function RaidPrep:TakePendingWipes(mobID)
    local bosses = self:GetPendingWipes()
    local data = bosses[mobID]
    bosses[mobID] = nil
    if not data or Utils.GetLocalTime() - (data.lastTime or 0) > PENDING_WIPES_EXPIRATION then
        return 0
    end
    return data.count or 0
end

-- Function that checks if the unit is an engaged boss whose health means the raid has won
function RaidPrep:CheckHealthVictory(unit)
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
function RaidPrep:HasHealthVictoryFight()
    for mobID in pairs(self.engagedBosses) do
        if VICTORY_BY_HEALTH[mobID] then
            return true
        end
    end
    return false
end

-- Function that checks periodically the health of the boss, looking for it in the boss frames and the targets of the raid
-- (UNIT_HEALTH does not fire for the raid targets, and the boss may not be targeted by the player)
function RaidPrep:StartHealthCheck()
    if self.healthCheckTimer then return end
    self.healthCheckTimer = self:ScheduleRepeatingTimer(function()
        if not RaidPrep:HasHealthVictoryFight() then
            RaidPrep:CancelHealthCheck()
            return
        end
        for _, unit in ipairs(BOSS_UNITS) do
            if RaidPrep:CheckHealthVictory(unit) then return end
        end
        if RaidPrep:CheckHealthVictory("target") or RaidPrep:CheckHealthVictory("focus") then return end
        for i = 1, GetNumRaidMembers() do
            if RaidPrep:CheckHealthVictory("raid" .. i .. "target") then return end
        end
    end, HEALTH_CHECK_INTERVAL)
end

function RaidPrep:CancelHealthCheck()
    if self.healthCheckTimer then
        self:CancelTimer(self.healthCheckTimer, true)
        self.healthCheckTimer = nil
    end
end

-- Function that registers the hostile bosses found in the boss frames, the raid member targets and the current target
function RaidPrep:StartBossTimerIfNeeded()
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
            self:TouchBoss(guid, Utils.GetIdFromGUID(guid))
        end
    end
end

-- Function that runs when a player enters combat, caching the data of the instance and the boss they are fighting
function RaidPrep:PLAYER_REGEN_DISABLED()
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
function RaidPrep:PLAYER_REGEN_ENABLED()
    self.inCombat = false
    self.combatStartTime = nil

    if next(self.engagedBosses) then
        self:ScheduleWipeCheck()
    end

    self:ShowReloadPromptIfPending()
end

-- Function that offers to reload the interface after an important boss, once the player is out of combat
function RaidPrep:ShowReloadPromptIfPending()
    if not self.pendingReloadPrompt then return end
    if UnitAffectingCombat("player") then return end

    self.pendingReloadPrompt = nil
    StaticPopup_Show("RAIDPREP_RELOAD_AFTER_BOSS")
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
function RaidPrep:ScheduleWipeCheck()
    self:CancelWipeCheck()
    self.wipeCheckTimer = self:ScheduleRepeatingTimer(function()
        if not next(RaidPrep.engagedBosses) then
            RaidPrep:CancelWipeCheck()
            return
        end
        if not isRaidInCombat() then
            for mobID, fight in pairs(RaidPrep.engagedBosses) do
                -- These fights end with the kill, or by inactivity timeout
                if not KEEP_FIGHT_OUT_OF_COMBAT[mobID] then
                    local healthText = fight.lastHealth and string.format(" (última vida vista: %d de %d)", fight.lastHealth, fight.lastMaxHealth) or ""
                    RaidPrep:HistoryLog(string.format("Combate contra %s terminado sin muerte del jefe.%s", fight.name, healthText))
                    RaidPrep:RegisterWipe(fight)
                    RaidPrep.engagedBosses[mobID] = nil
                end
            end
            RaidPrep:CancelWipeCheck()
            if not RaidPrep:HasHealthVictoryFight() then
                RaidPrep:CancelHealthCheck()
            end
        end
    end, WIPE_CHECK_INTERVAL)
end

function RaidPrep:CancelWipeCheck()
    if self.wipeCheckTimer then
        self:CancelTimer(self.wipeCheckTimer, true)
        self.wipeCheckTimer = nil
    end
end

-- Function that runs during combat, detects whether a boss (or one of its adds) has been involved in combat and whether the boss has died.
-- If it is an instance boss, the respective history will be saved
function RaidPrep:COMBAT_LOG_EVENT_UNFILTERED(_, timestamp, event, sourceGUID, sourceName, sourceFlags, destGUID, destName, destFlags, spellId)
    if not event then return end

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
function RaidPrep:INSTANCE_ENCOUNTER_ENGAGE_UNIT()
    if not Utils.IsRaidInstance() then return end
    self:StartBossTimerIfNeeded()
end

-- Encounters that end without the boss dying (Gunship Battle, Valithria): the health of the boss is checked
function RaidPrep:UNIT_HEALTH(_, unit)
    if not next(self.engagedBosses) then return end
    self:CheckHealthVictory(unit)
end

-- Encounters that end without the boss dying: last resort, the victory yell
function RaidPrep:CHAT_MSG_MONSTER_YELL(_, message, sender)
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
function RaidPrep:HandleBossKill(bossName, bossGUID, bossID)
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

    -- Discard the fights of this encounter (all the bosses with the same name)
    for mobID, engaged in pairs(self.engagedBosses) do
        if mobID == bossID or engaged.name == bossName then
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

    self:ScheduleGetOrCreate(bossID, bossName, startTime, endTime, duration)

    -- Reload offered to write the history to disk: "important" (RELOAD_PROMPT_BOSSES), "all" or "never"
    local reloadPrompt = self.db.profile.historyReloadPrompt or "never"
    if reloadPrompt == "all" or (reloadPrompt == "important" and RELOAD_PROMPT_BOSSES[bossID]) then
        self.pendingReloadPrompt = true
        self:ShowReloadPromptIfPending()
    end
end

-- Function that saves the boss kill right away with the instance ID known at this moment. The kill creates or updates the lockout
-- on the server, but the client only receives it after RequestRaidInfo(), so the ID is completed later in OnInstanceInfoUpdated.
function RaidPrep:ScheduleGetOrCreate(bossID, bossName, bossStartTime, bossEndTime, bossDuration)
    if not self:UpdateRaidContextFromGame(bossID) then return end

    -- An approximate ID is not used to search or update the records: it may be the lockout of the other difficulty
    local instanceID, isExact = self:GetInstanceID()
    if not isExact then
        instanceID = 0
    end
    local timestamp = self:ExecuteGetOrCreate(instanceID, bossID, bossName, bossStartTime, bossEndTime, bossDuration)

    -- Wipes before the kill (attempts = wipes + 1)
    if timestamp then
        local wipes = self:TakePendingWipes(bossID)
        local history = self.db.profile.history[timestamp]
        for _, kill in ipairs(history and history.bossKills or {}) do
            if kill.id == bossID then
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
function RaidPrep:OnZoneChanged()
    -- Leaving the instance does not discard the boss fights: after dying, the spirit appears in the graveyard outside the instance.
    -- They end as a wipe when the whole raid is out of combat, or by inactivity.
    if not Utils.IsRaidInstance() then
        return
    end
    self:UpdateRaidContextFromGame()
    RequestRaidInfo()
end

-- Function that runs when the game updates the lockout list. If a record is waiting for its instance ID, it is updated
function RaidPrep:OnInstanceInfoUpdated()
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
function RaidPrep:GetInstanceID(instanceName, difficultyID, rawDifficultyID, maxPlayers)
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
function RaidPrep:ExecuteGetOrCreate(instanceID, bossID, bossName, bossStartTime, bossEndTime, bossDuration)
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
function RaidPrep:GetNextRaidReset()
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
function RaidPrep:CalculateNextRaidReset()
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
function RaidPrep:GetCurrentResetPeriod()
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
function RaidPrep:FindHistoryByInstanceID(instanceID, instanceKey, instanceLevel)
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
function RaidPrep:FindHistoryByInstanceKey(instanceKey, instanceLevel)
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
