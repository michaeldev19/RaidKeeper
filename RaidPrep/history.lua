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
--
RaidPrep.currentEncounter = nil
--RaidPrep.inCombat = false
--RaidPrep.combatStartTime = nil
RaidPrep.currentBossTarget = nil
--
RaidPrep.inCombat = RaidPrep.inCombat or false
RaidPrep.combatStartTime = RaidPrep.combatStartTime or nil
RaidPrep.currentInstanceID = nil
RaidPrep.currentInstanceNameGame = nil
RaidPrep.currentInstanceKey = nil
RaidPrep.currentDifficultyID = nil
RaidPrep.currentBossFight = nil
RaidPrep.lastBossGUIDSeen = nil

local INSTANCE_ID_RETRY_DELAY = 2.0
local INSTANCE_ID_RETRY_MAX = 6

StaticPopupDialogs["RAIDPREP_DELETE_RAID"] = {
    text = L["ConfirmDeleteRaid"],
    button1 = L["Yes"],
    button2 = L["No"],
    OnAccept = function(self, data)
        if RaidPrep:DeleteRaidHistory(data.timestamp) then
            RaidPrep.selectedHistoryTimestamp = nil
            RaidPrep:RefreshHistoryList()
            RaidPrep:ShowEmptyPlayerList()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["RAIDPREP_UPDATE_RAID"] = {
    text = L["ConfirmUpdateRaid"],
    button1 = L["Yes"],
    button2 = L["No"],
    OnAccept = function(self, data)
        if RaidPrep:UpdateRaidHistory(data.timestamp) then
            RaidPrep:RefreshPlayerList()
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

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

    -- Action button
    --[[ local buttonGroup = AceGUI:Create("SimpleGroup")
    buttonGroup:SetLayout("Flow")
    buttonGroup:SetFullWidth(true)
    self.raidHistoryLeftPanel:AddChild(buttonGroup)

    -- Separator
    local spacer1 = AceGUI:Create("Label")
    spacer1:SetText(" ")
    spacer1:SetWidth(5)
    buttonGroup:AddChild(spacer1)

    local saveButton = AceGUI:Create("Button")
    saveButton:SetText(L["SaveRaid"])
    saveButton:SetWidth(150)
    saveButton:SetCallback("OnClick", function()
        if self:SaveRaidHistory() then
            self:RefreshHistoryList()
        end
    end)
    buttonGroup:AddChild(saveButton) ]]

    -- Separator
    --[[ local spacer2 = AceGUI:Create("Label")
    spacer2:SetText(" ")
    spacer2:SetFullWidth(true)
    self.raidHistoryLeftPanel:AddChild(spacer2) ]]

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
        local displayText = string.format("%s%s %s|r\n|cff888888%s|r",
            textColor,
            instanceName or L["Unknown"],
            data.difficulty or "",
            data.dateTime or data.date
        )

        raidLabel:SetText(displayText)
        raidLabel:SetWidth(255)
        raidLabel:SetCallback("OnClick", function()
            self.selectedHistoryTimestamp = timestamp
            self:RefreshPlayerList()
            self:RefreshHistoryList()
        end)

        if isSelected then
            raidLabel:SetHighlight(0.0, 0.5, 0.0, 0.5)
        else
            raidLabel:SetHighlight(0.2, 0.3, 0.4, 0.5)
        end

        itemGroup:AddChild(raidLabel)
    end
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
    local titleLabel = AceGUI:Create("Label")
    titleLabel:SetText("  " .. "|cffFFD700" .. history.instanceName .. "|r")
    titleLabel:SetFullWidth(true)
    titleLabel:SetFontObject(GameFontNormalLarge)
    scroll:AddChild(titleLabel)

    -- Count players
    local count = 0
    for _ in pairs(history.players) do count = count + 1 end

    local dateEventLabel = AceGUI:Create("Label")
    dateEventLabel:SetText("   " .. L["EventDate"] .. history.dateTime)
    dateEventLabel:SetFullWidth(true)
    scroll:AddChild(dateEventLabel)

    local numPlayersLabel = AceGUI:Create("Label")
    numPlayersLabel:SetText("   " .. L["PlayersRegistered"] .. count)
    numPlayersLabel:SetFullWidth(true)
    scroll:AddChild(numPlayersLabel)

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

    local updateButton = AceGUI:Create("Button")
    updateButton:SetText(L["UpdateRaid"])
    updateButton:SetWidth(100)
    updateButton:SetCallback("OnClick", function()
        local dialog = StaticPopup_Show("RAIDPREP_UPDATE_RAID")
        if dialog then
            dialog.data = { timestamp = self.selectedHistoryTimestamp }
        end
    end)
    buttonGroup:AddChild(updateButton)

    local spacer2 = AceGUI:Create("Label")
    spacer2:SetText(" ")
    spacer2:SetWidth(5)
    buttonGroup:AddChild(spacer2)

    local editNoteEventButton = AceGUI:Create("Button")
    editNoteEventButton:SetText(L["EditNote"])
    editNoteEventButton:SetWidth(100)
    editNoteEventButton:SetCallback("OnClick", function()
        self:ShowEditNoteDialog(history, nil)
    end)
    buttonGroup:AddChild(editNoteEventButton)

    local spacer3 = AceGUI:Create("Label")
    spacer3:SetText(" ")
    spacer3:SetWidth(5)
    buttonGroup:AddChild(spacer3)

    local deleteButton = AceGUI:Create("Button")
    deleteButton:SetText(L["DeleteRaid"])
    deleteButton:SetWidth(100)
    deleteButton:SetCallback("OnClick", function()
        local dialog = StaticPopup_Show("RAIDPREP_DELETE_RAID")
        if dialog then
            dialog.data = { timestamp = self.selectedHistoryTimestamp }
        end
    end)
    buttonGroup:AddChild(deleteButton)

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

--[[ function RaidPrep:PLAYER_REGEN_DISABLED()
    Utils.PrintMessage("|cff00ff00[RaidPrep]|r Entrando en combate")
    local inInstance, instanceType = IsInInstance()

    if inInstance and instanceType == "raid" then
        self.inCombat = true
        self.combatStartTime = Utils.GetLocalTime()
        self:CheckIfBossFight()
    end
end ]]

--[[ function RaidPrep:PLAYER_REGEN_ENABLED()
    Utils.PrintMessage("|cff00ff00[RaidPrep]|r Saliendo de combate")
    self.inCombat = false
    self.combatStartTime = nil
    self.currentBossTarget = nil
end ]]

function RaidPrep:CheckIfBossFight()
    for i = 1, GetNumRaidMembers() do
        local unit = "raid" .. i .. "target"
        if UnitExists(unit) and UnitClassification(unit) == "worldboss" then
            self.currentBossTarget = {
                name = UnitName(unit),
                guid = UnitGUID(unit),
            }
            return true
        end
    end

    if UnitExists("target") and UnitClassification("target") == "worldboss" then
        self.currentBossTarget = {
            name = UnitName("target"),
            guid = UnitGUID("target"),
        }
        return true
    end

    return false
end

--[[ function RaidPrep:COMBAT_LOG_EVENT_UNFILTERED(timestamp, event, hideCaster, sourceGUID, sourceName, sourceFlags, sourceRaidFlags, destGUID, destName, destFlags, destRaidFlags, ...)
    local inInstance, instanceType = IsInInstance()
    if not inInstance or instanceType ~= "raid" then
        return
    end

    if event == "UNIT_DIED" then
        local isBoss = bit.band(destFlags, COMBATLOG_OBJECT_TYPE_NPC) > 0 and bit.band(destFlags, COMBATLOG_OBJECT_CONTROL_NPC) > 0
        if isBoss and destName then
            Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r Muerte detectada: %s", destName))
        end
    end

    if event == "SWING_DAMAGE" or event == "SPELL_DAMAGE" or event == "RANGE_DAMAGE" then
        if not self.currentBossTarget then
            local isBoss = bit.band(destFlags, COMBATLOG_OBJECT_TYPE_NPC) > 0
            if isBoss and destName then
                Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r Daño detectado a posible jefe: %s", destName))
            end
        end
    end

end ]]

--[[ function RaidPrep:ENCOUNTER_START(event, encounterID, encounterName, difficultyID, raidSize)
    Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r %s: %s (ID: %d)", "Encuentro iniciado", encounterName, encounterID))
    local inInstance, instanceType = IsInInstance()
    if inInstance and instanceType == "raid" then
        local name, instanceType, difficultyIndex, difficultyName, maxPlayers, dynamicDifficulty, isDynamic, instanceID = GetInstanceInfo()
        Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r %s: %s (ID: %d) en %s (ID: %d)", "Encuentro iniciado", encounterName, encounterID, name, instanceID))
        self.currentEncounter = {
            encounterID = encounterID,
            encounterName = encounterName,
            instanceID = instanceID,
            startTime = Utils.GetLocalTime(),
        }
    end
end ]]

--[[ function RaidPrep:ENCOUNTER_END(event, encounterID, encounterName, difficultyID, raidSize, endStatus)
    Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r %s: %s (ID: %d)", "Encuentro finalizado", encounterName, encounterID))
    if endStatus == 1 then
        local inInstance, instanceType = IsInInstance()
        if inInstance and instanceType == "raid" then
            local name, _instanceType, difficultyIndex, difficultyName, maxPlayers, dynamicDifficulty, isDynamic, instanceID = GetInstanceInfo()
            Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r %s: %s (ID: %d) en %s (ID: %d)", "Encuentro finalizado", encounterName, encounterID, name, instanceID))
            if instanceID and instanceID > 0 then
                local endTime = Utils.GetLocalTime()
                local combatDuration = nil
                if self.currentEncounter and self.currentEncounter.encounterID == encounterID then
                    combatDuration = endTime - self.currentEncounter.startTime
                end
                self:SaveRaidHistory(instanceID, name, difficultyIndex, encounterName, self.currentEncounter.startTime, endTime, combatDuration)
            end
        end
    end
    self.currentEncounter = nil
end ]]

-- Function that saves the raid history for the given instance data, either by creating a new entry or updating an existing
-- one if the instance ID is already recorded within the current reset period.
function RaidPrep:SaveRaidHistory(instanceID, instanceName, difficulty, bossName, startTime, endTime, combatDuration)
    if instanceID and instanceID > 0 then
        local players = self:GetCurrentRaidData()
        if not players then
            Utils.PrintMessage("|cff00ff00[RaidPrep]|r " .. L["NotRaid"])
            return false
        end
        local existingTimestamp = self:FindHistoryByInstanceID(instanceID)
        if existingTimestamp then
            return RaidPrep:UpdateRaidHistory(existingTimestamp)
        else
            return RaidPrep:CreateRaidHistory(instanceID, instanceName, difficulty, players, bossName, startTime, endTime, combatDuration)
        end
    else
        return false
    end
end

-- Function that creates a new raid history entry with the given data, after cleaning old entries if the limit is exceeded
function RaidPrep:CreateRaidHistory(instanceID, instanceKey, difficulty, players, bossID, bossName, startTime, endTime, combatDuration)
    -- Clean old history entries before saving the new one
    local maxHistory = self.db.profile.historyLimit or 100
    self:CleanOldHistory(maxHistory)

    local timestamp = startTime or Utils.GetLocalTime()
    local instance = instanceKey or self.db.profile.raid.instance
    local instanceLevel = Utils.GetRaidDifficultyKeyById(instance, difficulty) or self.db.profile.raid.instanceLevel
    local instanceNameFull = Utils.GetInstanceDisplayName(instance, instanceLevel) or ""
    local difficultyText = Utils.GetRaidDifficultyValueIdByKey(instance, instanceLevel) or ""
    local endTimeInstance = endTime or Utils.GetLocalTime()
    local duration = combatDuration or 0

    self.db.profile.history[tostring(timestamp)] = {
        timestamp = timestamp,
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
            }
        },
    }

    Utils.PrintMessage("|cff00ff00[RaidPrep]|r " .. L["RaidHistorySaved"])

    return true
end

-- Function that updates raid history
function RaidPrep:UpdateRaidHistory(instanceID, timestamp, players, bossID, bossName, startTime, endTime, combatDuration)
    local history = self.db.profile.history[timestamp]

    if not history then
        return false
    end

    local endTimeInstance = endTime or Utils.GetLocalTime()

    history.instanceID = instanceID or 0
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
        else
            table.insert(history.bossKills, {
                order = #history.bossKills + 1,
                id = bossID or 0,
                name = bossName,
                startTime = Utils.FormatDateTime(startTime),
                endTime = Utils.FormatDateTime(endTimeInstance),
                duration = combatDuration or 0,
            })

            table.sort(history.bossKills, function(a, b)
                return a.id < b.id
            end)
        end
    end

    Utils.PrintMessage("|cff00ff00[RaidPrep]|r " .. (L["RaidHistoryUpdated"] or "Historial actualizado."))

    return true
end

-- Function that deletes raid history
function RaidPrep:DeleteRaidHistory(timestamp)
    if self.db.profile.history[timestamp] then
        self.db.profile.history[timestamp] = nil
        Utils.PrintMessage("|cff00ff00[RaidPrep]|r " .. (L["RaidHistoryDeleted"] or "Historial eliminado."))
        return true
    end
    return false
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

-- Function that updates the current raid context by checking the game's instance information, and returns true if we are in a raid instance with valid data, or false otherwise.
function RaidPrep:UpdateRaidContextFromGame()
    if not Utils.IsRaidInstance() then
        self.currentInstanceNameGame = nil
        self.currentDifficultyID = nil
        self.currentInstanceID = nil
        self.currentInstanceKey = nil
        return false
    end

    -- name, instanceType, difficultyID, difficultyName, maxPlayers, dynamicDifficulty, isDynamic, instanceID
    local name, _, difficultyID, _, _, _, _, instanceID = GetInstanceInfo()

    self.currentInstanceNameGame = name
    self.currentDifficultyID = difficultyID
    self.currentInstanceID = instanceID
    self.currentInstanceKey = Utils.GetInstanceKeyByLabel(name)

    return true
end

-- Function that tries to find a boss unit from the raid member targets and the current target, returning its GUID and mob ID if found, or nil otherwise
function RaidPrep:FindBossUnitFromTargets()
    local numMembers = GetNumRaidMembers()

    for i = 1, numMembers do
        local unit = "raid" .. i .. "target"
        if UnitExists(unit) then
            local guid = UnitGUID(unit)
            local id = Utils.GetIdFromGUID(guid)
            local found, mobID, bossName = Utils.GetBossByID(id)

            if found then
                return guid, mobID, bossName
            end

            if UnitClassification(unit) == "worldboss" then
                return guid, id, nil
            end
        end
    end

    if UnitExists("target") then
        local guid = UnitGUID("target")
        local id = Utils.GetIdFromGUID(guid)
        local found, mobID, bossName = Utils.GetBossByID(id)

        if found then
            return guid, mobID, bossName
        end

        if UnitClassification("target") == "worldboss" then
            return guid, id, nil
        end
    end

    return nil, nil, nil
end

-- Function that starts the boss timer if we are in combat and we have detected a boss unit
function RaidPrep:StartBossTimerIfNeeded()
    if self.currentBossFight then return end

    local bossGUID, mobID, bossName = self:FindBossUnitFromTargets()

    if not bossName then return end

    self.currentBossFight = {
        name = bossName,
        guid = bossGUID,
        mobID = mobID,
        startTime = Utils.GetLocalTime(),
    }
    Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r Combate contra jefe detectado: %s (GUID: %s, MobId: %s, Inicio: %s)",  self.currentBossFight.name, self.currentBossFight.guid, self.currentBossFight.mobID, self.currentBossFight.startTime))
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

-- Function that runs when a player leaves combat, initializing the encounter data in the cache
function RaidPrep:PLAYER_REGEN_ENABLED()
    self.inCombat = false
    self.combatStartTime = nil
    Utils.PrintMessage("|cff00ff00[RaidPrep]|r Saliendo de combate")
    --self.currentBossFight = nil
    --self.lastBossGUIDSeen = nil
end

-- Function that runs during combat, detects whether an NPC has been damaged and whether it has died. If it is an instance boss, the respective history will be saved
function RaidPrep:COMBAT_LOG_EVENT_UNFILTERED(_, timestamp, event, sourceGUID, sourceName, sourceFlags, destGUID, destName, destFlags)
    if not Utils.IsRaidInstance() then return end
    if not event then return end

    if self.inCombat and (event == "SWING_DAMAGE" or event == "SPELL_DAMAGE" or event == "RANGE_DAMAGE") then
        if not self.currentBossFight and destFlags and bit.band(destFlags, COMBATLOG_OBJECT_TYPE_NPC) > 0 then
            local id =  Utils.GetIdFromGUID(destGUID)
            local found, _, _ = Utils.GetBossByID(id)
            if found then
                self.lastBossGUIDSeen = destGUID
                self:StartBossTimerIfNeeded()
            end
        end
    end

    if event == "UNIT_DIED" then
        if destGUID and destName and destFlags and bit.band(destFlags, COMBATLOG_OBJECT_TYPE_NPC) > 0 then
            local id =  Utils.GetIdFromGUID(destGUID)
            local found, mobID, _ = Utils.GetBossByID(id)

            if found and self.currentBossFight then
                Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r Inicio validación: (ID1: %s, ID2: %s)", self.currentBossFight.mobID, mobID))
            end
            if found and self.currentBossFight and self.currentBossFight.mobID == mobID then
                Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r Jefe guardado: %s (MobId: %s)", self.currentBossFight.name, self.currentBossFight.mobID))
                Utils.PrintMessage("|cff00ff00[RaidPrep]|r Inicio de guardado de jefe muerto: " .. destName .. " (MobID: " .. mobID .. ")")
                self:HandleBossKill(self.currentBossFight.name, destGUID, mobID)
            end
        end
    end
end

-- Function that handles the boss kill event, calculating the fight duration and saving the history with the boss name and timestamps
function RaidPrep:HandleBossKill(bossName, bossGUID, bossID)
    if not bossName or not bossGUID or not bossID then return end
    if not Utils.IsRaidInstance() then return end

    local endTime = Utils.GetLocalTime()
    local startTime = nil
    if self.currentBossFight and self.currentBossFight.mobID == bossID then
        startTime = self.currentBossFight.startTime
        Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r Fecha de inicio del combate 1: %s", Utils.FormatDateTime(startTime)))
    else
        startTime = self.combatStartTime or (endTime - 1)
        Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r Fecha de inicio del combate 2: %s", Utils.FormatDateTime(startTime)))
    end

    local duration = math.max(0, endTime - startTime)

    Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r Iniciando: Jefe Eliminado de la caché: %s (MobID: %s)", bossName, bossID))
    self.currentBossFight = nil
    self.lastBossGUIDSeen = nil
    if not self.currentBossFight then
        Utils.PrintMessage("|cff00ff00[RaidPrep]|r Fin: Jefe Eliminado de la caché.")
    end

    self:ScheduleGetOrCreate(bossID, bossName, startTime, endTime, duration)
end

-- Function that tries to get or create a raid history entry for the current instance and boss
function RaidPrep:ScheduleGetOrCreate(bossID, bossName, bossStartTime, bossEndTime, bossDuration)
    self._retryGeneration = (self._retryGeneration or 0) + 1
    local myGeneration = self._retryGeneration

    local function attempt(attemptsLeft)
        if myGeneration ~= RaidPrep._retryGeneration then return end

        if not Utils.IsRaidInstance() then return end

        local instanceID, numSavedInstances = RaidPrep:GetInstanceID()
        local firstInstanceWeek = false
        if numSavedInstances == 0 then
            firstInstanceWeek = true
        end

        if instanceID and instanceID > 0 then
            RaidPrep:ExecuteGetOrCreate(instanceID, firstInstanceWeek, bossID, bossName, bossStartTime, bossEndTime, bossDuration)
            return
        end

        if attemptsLeft <= 0 then
            RaidPrep:ExecuteGetOrCreate(0, firstInstanceWeek, bossID, bossName, bossStartTime, bossEndTime, bossDuration)
            return
        end

        if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
            C_Timer.After(INSTANCE_ID_RETRY_DELAY, function()
                attempt(attemptsLeft - 1)
            end)
        else
            RaidPrep:ExecuteGetOrCreate(0, firstInstanceWeek, bossID, bossName, bossStartTime, bossEndTime, bossDuration)
            return
        end
    end

    attempt(INSTANCE_ID_RETRY_MAX)
end

-- Function that checks the game's saved instance data to find the lockout ID of the current raid instance
function RaidPrep:GetInstanceID()
    local numSaved = GetNumSavedInstances()
    local countSavedInstances = 0
    Utils.PrintMessage("|cff00ff00[RaidPrep]|r Número de instancias guardadas: " .. numSaved)
    for i = 1, numSaved do
        local name, id, _, difficulty, locked, extended, _, isRaid, _, _, _, _ = GetSavedInstanceInfo(i)
        Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r Instancia guardada encontrada: %s (ID: %d, Dificultad: %d, Bloqueada: %s, Extendida: %s, EsRaid: %s)", name, id, difficulty, tostring(locked), tostring(extended), tostring(isRaid)))
        if isRaid and locked and not extended then
            countSavedInstances = countSavedInstances + 1
            if name == self.currentInstanceNameGame and difficulty == self.currentDifficultyID then
                Utils.PrintMessage(string.format("|cff00ff00[RaidPrep]|r Instancia guardada encontrada: %s (ID: %d, Dificultad: %d)", name, id, difficulty))
                return id, countSavedInstances
            end
        end
    end
    return 0, countSavedInstances
end

function RaidPrep:ExecuteGetOrCreate(instanceID, firstInstanceWeek, bossID, bossName, bossStartTime, bossEndTime, bossDuration)
    self:InitializeHistory()

    if not self:UpdateRaidContextFromGame() then
        return nil
    end

    local players = self:GetCurrentRaidData()
    if not players then
        return nil
    end

    local instanceKey = self.currentInstanceKey or self.db.profile.raid.instance
    if not instanceKey or instanceKey == "" then return nil end

    local difficultyID = self.currentDifficultyID or 1
    local instanceLevel = Utils.GetRaidDifficultyKeyById(instanceKey, difficultyID) or self.db.profile.raid.instanceLevel
    local existingTimestamp = nil

    Utils.PrintMessage("|cff00ff00[RaidPrep]|r Primera instancia de la semana: " .. tostring(firstInstanceWeek) .. ", ID de instancia: " .. tostring(instanceID) .. ", Clave de instancia: " .. tostring(instanceKey) .. ", Nivel de instancia: " .. tostring(instanceLevel))

    if not firstInstanceWeek then
        if instanceID and instanceID > 0 then
            Utils.PrintMessage("|cff00ff00[RaidPrep]|r Buscando historial por ID de instancia: " .. instanceID)
            existingTimestamp = self:FindHistoryByInstanceID(instanceID)
        end

        if not existingTimestamp then
            Utils.PrintMessage("|cff00ff00[RaidPrep]|r Buscando historial por clave de instancia: " .. instanceKey .. " (Nivel: " .. instanceLevel .. ")")
            existingTimestamp = self:FindHistoryByInstanceKey(instanceKey, instanceLevel)
        end
    end

    if existingTimestamp then
        -- Update existing entry: new boss kill + refresh roster
        self:UpdateRaidHistory(
            instanceID, existingTimestamp, players,
            bossID, bossName, bossStartTime, bossEndTime, bossDuration
        )
        self.selectedHistoryTimestamp = existingTimestamp
        Utils.PrintMessage("|cff00ff00[RaidPrep]|r Historial actualizado: " .. bossName)
    else
        -- Create new entry: first boss kill of this raid in current reset
        self:CreateRaidHistory(
            instanceID, instanceKey, difficultyID, players,
            bossID, bossName, bossStartTime, bossEndTime, bossDuration
        )
        self.selectedHistoryTimestamp = tostring(bossStartTime)
        Utils.PrintMessage("|cff00ff00[RaidPrep]|r Historial creado: " .. bossName)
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

-- Function that searches the raid history for an entry matching the given instance ID within the current reset period, returning its timestamp if found or nil otherwise
function RaidPrep:FindHistoryByInstanceID(instanceID)
    if not instanceID or instanceID == 0 then return nil end

    local lastReset, nextReset = self:GetCurrentResetPeriod()
    for ts, history in pairs(self.db.profile.history) do
        local t = tonumber(ts)
        if t and t >= lastReset and t < nextReset then
            if history.instanceID == instanceID then
                return ts
            end
        end
    end

    return nil
end

-- Function that searches the raid history for an entry matching the given instance key within the current reset period, returning its timestamp if found or nil otherwise
function RaidPrep:FindHistoryByInstanceKey(instanceKey, instanceLevel)
    if not instanceKey or instanceKey == "" then return nil end

    local lastReset, nextReset = self:GetCurrentResetPeriod()
    for ts, history in pairs(self.db.profile.history) do
        local t = tonumber(ts)
        if t and t >= lastReset and t < nextReset then
            if history.instance == instanceKey and history.instanceLevel == instanceLevel then
                return ts
            end
        end
    end

    return nil
end