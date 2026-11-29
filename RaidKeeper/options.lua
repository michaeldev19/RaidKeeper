local LibStub = LibStub
local AceConsole = LibStub and LibStub("AceConsole-3.0", true)
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local AceConfig = LibStub and LibStub("AceConfig-3.0", true)
local AceConfigDialog = LibStub and LibStub("AceConfigDialog-3.0", true)
local AceDB = LibStub and LibStub("AceDB-3.0", true)
local AceAddon = LibStub and LibStub("AceAddon-3.0", true)
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)

local RaidKeeper = nil
if AceAddon then
    RaidKeeper = AceAddon:GetAddon("RaidKeeper", true)
end

if not RaidKeeper then
    RaidKeeper = _G["RaidKeeper"]
end

local L = AceLocale:GetLocale("RaidKeeper")

local PARENT_DISPLAY_NAME = "RaidKeeper"
local DIALOG_NAME = "RaidKeeperDialog"

-- Function that initializes the add-on, registers the events and the options panel
function RaidKeeper:OnInitialize()
    -- The add-on was called RaidPrep: its saved data (renaming RaidPrep.lua to RaidKeeper.lua in SavedVariables) is kept
    if not RaidKeeper_DB and RaidPrep_DB then
        RaidKeeper_DB = RaidPrep_DB
    end
    RaidPrep_DB = nil
    self.db = AceDB:New("RaidKeeper_DB", RaidKeeper:GetDefault(), "Default")

    self:RegisterEvent("GROUP_ROSTER_UPDATE", "OnRosterChanged")
    self:RegisterEvent("RAID_ROSTER_UPDATE", "OnRosterChanged")
    self:RegisterEvent("PARTY_MEMBERS_CHANGED", "OnRosterChanged")
    self:RegisterEvent("PARTY_LEADER_CHANGED", "OnRosterChanged")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnRosterChanged")
    self:RegisterEvent("PARTY_LOOT_METHOD_CHANGED", "UpdateLootTypeFromGame")
    self:RegisterEvent("CHAT_MSG_SYSTEM", "OnSystemMessage")
    self:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE", "OnChannelNotice")
    self:RegisterEvent("PLAYER_REGEN_DISABLED")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    self:RegisterEvent("UNIT_HEALTH")
    self:RegisterEvent("CHAT_MSG_MONSTER_YELL")
    self:RegisterEvent("UPDATE_INSTANCE_INFO", "OnInstanceInfoUpdated")
    self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "OnZoneChanged")
    self:RegisterEvent("LOOT_OPENED")
    self:RegisterEvent("LOOT_CLOSED")
    self:RegisterEvent("LOOT_SLOT_CLEARED")
    self:RegisterEvent("READY_CHECK")
    self:RegisterEvent("READY_CHECK_CONFIRM")
    self:RegisterEvent("READY_CHECK_FINISHED")
    self:RegisterEvent("CHAT_MSG_ADDON")
    self:RegisterEvent("UNIT_FLAGS")
    -- Boss frames (boss1..boss4), not every private server core sends them
    pcall(function() self:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT") end)

    RaidKeeper:InitializeRulesDB()
    self:RegisterOptions()

    if AceConsole then
        self:RegisterChatCommand("raidkeeper", "HandleChatCommand")
        self:RegisterChatCommand("rk", "HandleChatCommand")
    else
        SLASH_RaidKeeper1 = "/raidkeeper"
        SLASH_RaidKeeper2 = "/rk"

        SlashCmdList["RaidKeeper"] = function(msg)
            RaidKeeper:HandleChatCommand(msg)
        end
    end
end

if not AceAddon then
    RaidKeeper:OnInitialize()
end

function RaidKeeper:HandleChatCommand(input)
    -- Convertir a minúsculas y quitar espacios extra
    input = string.trim(input or "")
    -- The command and its argument (the name of a player keeps its upper case)
    local command, argument = input:match("^(%S+)%s*(.-)$")
    input = string.lower(command or "")
    if input == "config" then
        -- Abrir configuración principal
        self:OpenConfig()
    elseif input == "historyband" or input == "hb" then
        -- Abrir ventana de historial
        self:ShowRaidHistoryFrame()
    elseif input == "historyplayer" or input == "hp" then
        self:OpenPlayerHistoryCommand(argument)
    elseif input == "historydiagnostic" or input == "hd" then
        self:ShowHistoryLogFrame()
    elseif input == "stats" then
        self:ShowHistoryStats()
    else
        -- Mostrar ayuda
        self:ShowCommandHelp()
    end
end

-- Function of the command of the history by player: it searches the name written after the command, or else the name of the
-- player in target, or else it only opens the window
function RaidKeeper:OpenPlayerHistoryCommand(name)
    if not name or name == "" then
        name = UnitIsPlayer("target") and UnitName("target") or nil
    end
    self:ShowPlayerHistoryFrame(name)
end

function RaidKeeper:ShowCommandHelp()
    print("|cff00ff00[RaidKeeper]|r " .. (L["AvailableCommands"]))
    print("  |cffFFD700/raidkeeper config|r - " .. (L["OpenConfig"]))
    print("  |cffFFD700/raidkeeper historyband|r (hb) - " .. (L["OpenHistory"]))
    print("  |cffFFD700/raidkeeper historyplayer|r (hp) - " .. (L["OpenPlayerHistory"]))
    print("  |cffFFD700/raidkeeper historydiagnostic|r (hd) - " .. (L["OpenHistoryLog"]))
    print("  |cffFFD700/raidkeeper stats|r - " .. (L["ShowStats"]))
    print(" ")
    print((L["ShortCommands"]) .. " |cffFFD700/rk|r")
end

-- Function that removes the tooltips of the menu (tree) and of the tabs of a container and its children.
-- AceConfigDialog shows the name of the group when the mouse is over a node or a tab.
local function noTooltip() end
local function removeGroupTooltips(widget)
    if widget.type == "TreeGroup" then
        widget:SetCallback("OnButtonEnter", noTooltip)
        widget:SetCallback("OnButtonLeave", noTooltip)
    elseif widget.type == "TabGroup" then
        widget:SetCallback("OnTabEnter", noTooltip)
        widget:SetCallback("OnTabLeave", noTooltip)
    end
    for _, child in ipairs(widget.children or {}) do
        removeGroupTooltips(child)
    end
end

-- Buttons of the raid target icons ({rt1} = star ... {rt8} = skull). They are drawn over the empty rows built with
-- RaidKeeper:BuildRaidIconsRow, because a button of AceConfigDialog redraws the whole window and the text box loses its cursor.
local RAID_ICON_SIZE = 18
local RAID_ICON_SPACING = 2

-- Function that inserts a raid target icon in a text box of AceGUI (single or multi-line), where its cursor is.
-- If the box does not have the focus, the icon goes at the end of the text
local function insertRaidIcon(widget, index)
    -- MultiLineEditBox calls its box editBox, and EditBox calls it editbox
    local editBox = widget and (widget.editBox or widget.editbox)
    if not editBox then return end

    local position = string.len(editBox:GetText() or "")
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() == editBox then
        position = editBox:GetCursorPosition()
    end
    editBox:SetFocus()
    editBox:SetCursorPosition(position)
    editBox:Insert("{rt" .. index .. "}")
    -- The multi-line box only saves with its accept button
    if widget.type == "MultiLineEditBox" and widget.button then
        widget.button:Enable()
    end
end

-- Function that returns the bar of icon buttons of a label, created the first time. The labels of AceGUI are shared by all
-- the add-ons: the bar hides when the label is released
local function getRaidIconBar(label)
    local frame = label.frame
    local bar = frame.raidPrepIconBar
    if bar then return bar end

    bar = CreateFrame("Frame", nil, frame)
    bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -2)
    bar:SetWidth(8 * RAID_ICON_SIZE + 7 * RAID_ICON_SPACING)
    bar:SetHeight(RAID_ICON_SIZE)
    for i = 1, 8 do
        local button = CreateFrame("Button", nil, bar)
        button:SetWidth(RAID_ICON_SIZE)
        button:SetHeight(RAID_ICON_SIZE)
        button:SetPoint("LEFT", bar, "LEFT", (i - 1) * (RAID_ICON_SIZE + RAID_ICON_SPACING), 0)
        button:SetNormalTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i)
        button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        button:SetScript("OnClick", function()
            insertRaidIcon(bar.getTarget and bar.getTarget(), i)
        end)
    end
    frame:HookScript("OnHide", function()
        bar:Hide()
        bar.getTarget = nil
    end)
    frame.raidPrepIconBar = bar
    return bar
end

local function getEditBox(widget)
    return widget and (widget.editBox or widget.editbox)
end

-- Function that remembers the last text box used of a row, when it gets the focus. The edit boxes of AceGUI are shared by
-- all the add-ons, so the hook is added once and only acts while the box belongs to a row of icons
local function trackFocus(widget, row)
    local editBox = getEditBox(widget)
    if not editBox then return end
    editBox.raidPrepIconRow = row
    if editBox.raidPrepFocusHooked then return end
    editBox.raidPrepFocusHooked = true
    editBox:HookScript("OnEditFocusGained", function(box)
        local focusRow = box.raidPrepIconRow
        local option = box.obj and box.obj.GetUserData and box.obj:GetUserData("option")
        if not focusRow or not option then return end
        for _, target in ipairs(focusRow.targets) do
            if target == option then
                focusRow.lastTarget = option
                return
            end
        end
    end)
end

-- Function that draws the icon buttons over the rows of a container and its children, linked to their text boxes.
-- The icon goes to the box with the focus, or to the last one used, or to the last one of the row
local function attachRaidIconBars(widget)
    for _, child in ipairs(widget.children or {}) do
        local option = child.GetUserData and child:GetUserData("option")
        local row = option and RaidKeeper.raidIconRows[option]
        if row and child.type == "Label" then
            local widgets = {}
            for _, sibling in ipairs(widget.children) do
                local siblingOption = sibling.GetUserData and sibling:GetUserData("option")
                for _, target in ipairs(row.targets) do
                    if siblingOption == target then
                        widgets[target] = sibling
                        trackFocus(sibling, row)
                    end
                end
            end

            local bar = getRaidIconBar(child)
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", child.frame, "TOPLEFT", row.offset, -2)
            bar.getTarget = function()
                local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
                for _, target in ipairs(row.targets) do
                    local targetWidget = widgets[target]
                    if targetWidget and getEditBox(targetWidget) == focus then
                        return targetWidget
                    end
                end
                return widgets[row.lastTarget] or widgets[row.targets[#row.targets]]
            end
            bar:Show()
        end
        attachRaidIconBars(child)
    end
end

-- Every time AceConfigDialog draws a group of the add-on window, its tree and tabs are left without tooltips,
-- and the buttons of the raid target icons are drawn
if AceConfigDialog and hooksecurefunc then
    hooksecurefunc(AceConfigDialog, "FeedGroup", function(_, appName, _, _, rootframe)
        if appName == DIALOG_NAME and rootframe then
            removeGroupTooltips(rootframe)
            attachRaidIconBars(rootframe)
        end
    end)
end

-- Shift + click on items, achievements, spells, professions... inserts their link in the multi-line text boxes of the add-on
-- (the single-line boxes of AceGUI already do it, the multi-line ones do not)
-- Function that returns the multi-line text box of the add-on that has the keyboard focus, if any
local function getLinkTarget()
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    local widget = focus and focus.obj
    if not widget or widget.type ~= "MultiLineEditBox" or widget.editBox ~= focus then return end
    if widget:GetUserData("appName") ~= DIALOG_NAME and not widget:GetUserData("raidPrepLinks") then return end
    return widget
end

if hooksecurefunc then
    local lastLink, lastTime
    hooksecurefunc("ChatEdit_InsertLink", function(link)
        if not link then return end
        local widget = getLinkTarget()
        if not widget then return end
        -- Some Blizzard buttons call ChatEdit_InsertLink twice in the same click, the link is inserted only once
        if link == lastLink and GetTime() == lastTime then return end
        lastLink, lastTime = link, GetTime()

        widget.editBox:Insert(link)
        if widget.button then
            widget.button:Enable()
        end
    end)
end

-- The achievements window only links when the chat box is open: without it, Shift + click tries to track the achievement
-- ("You have already completed this achievement"). Its buttons are wrapped so that they link when a box of the add-on has the focus.
local function patchAchievementButton(button)
    if not button or button.raidPrepLinks then return end
    local original = button:GetScript("OnClick")
    if not original then return end
    button.raidPrepLinks = true
    button:SetScript("OnClick", function(self, ...)
        if self.id and IsModifiedClick("CHATLINK") and getLinkTarget() then
            local link = GetAchievementLink(self.id)
            if link then
                ChatEdit_InsertLink(link)
                return
            end
        end
        return original(self, ...)
    end)
end

local function patchAchievementButtons()
    local container = AchievementFrameAchievementsContainer
    for _, button in ipairs(container and container.buttons or {}) do
        patchAchievementButton(button)
    end
    -- Last achievements of the summary, they are created on demand
    local i = 1
    while _G["AchievementFrameSummaryAchievement" .. i] do
        patchAchievementButton(_G["AchievementFrameSummaryAchievement" .. i])
        i = i + 1
    end
end

local function setupAchievementLinks()
    patchAchievementButtons()
    if AchievementFrameSummary_UpdateAchievements then
        hooksecurefunc("AchievementFrameSummary_UpdateAchievements", patchAchievementButtons)
    end
end

if hooksecurefunc then
    if IsAddOnLoaded("Blizzard_AchievementUI") then
        setupAchievementLinks()
    else
        local loader = CreateFrame("Frame")
        loader:RegisterEvent("ADDON_LOADED")
        loader:SetScript("OnEvent", function(self, _, name)
            if name == "Blizzard_AchievementUI" then
                self:UnregisterEvent("ADDON_LOADED")
                setupAchievementLinks()
            end
        end)
    end
end

-- Function that registers the options panel
function RaidKeeper:RegisterOptions()
    if RaidKeeper.optionsRegistered then return end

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
                name = L["OpenRaidKeeper"],
                desc = "",
                order = 3,
                func = function() RaidKeeper:OpenConfig() end,
            },
        },
    }

    AceConfig:RegisterOptionsTable("RaidKeeper", options)
    AceConfigDialog:AddToBlizOptions("RaidKeeper", PARENT_DISPLAY_NAME)
    RaidKeeper.optionsRegistered = true
end

-- Delay used to group bursts of events (RAID_ROSTER_UPDATE fires several times per change)
local REFRESH_DELAY = 0.3

local function isDialogOpen()
    return AceConfigDialog and AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames[DIALOG_NAME] ~= nil
end

-- Function that rebuilds the dialog options table with fresh data (roster, difficulty, loot...)
function RaidKeeper:RebuildDialogOptions()
    local dialogOptions = {
        name = PARENT_DISPLAY_NAME,
        type = "group",
        childGroups = "tree",
        args = RaidKeeper:GetMenu(),
    }
    AceConfig:RegisterOptionsTable(DIALOG_NAME, dialogOptions)
end

-- Function that opens the options panel, if it's already open it will close it
function RaidKeeper:OpenConfig()
    if isDialogOpen() then
        AceConfigDialog:Close(DIALOG_NAME)
        return
    end

    RaidKeeper:RebuildDialogOptions()
    AceConfigDialog:SetDefaultSize(DIALOG_NAME, 835, 550)

    -- The main nodes of the tree start expanded (afterwards the tree remembers what the user opens or closes)
    -- (AceConfigDialog gives status.groups to the TreeGroup, which saves the expanded nodes in its own "groups")
    local status = AceConfigDialog:GetStatusTable(DIALOG_NAME)
    status.groups = status.groups or {}
    status.groups.groups = status.groups.groups or {}
    for _, node in ipairs({ "raidControl", "raidRules" }) do
        if status.groups.groups[node] == nil then
            status.groups.groups[node] = true
        end
    end

    if InterfaceOptionsFrame then InterfaceOptionsFrame:Hide() end
    AceConfigDialog:Open(DIALOG_NAME)
end

-- Function that redraws the open panel in place, without closing it. The selected menu/tab, the size and the
-- position of the window are kept because AceConfigDialog reuses the same frame and status table.
-- If the user is typing in an edit box the refresh is postponed, so the unsaved text is not lost.
local function doRefresh(option, tab)
    RaidKeeper.refreshTimer = nil
    if not isDialogOpen() then
        RaidKeeper.pendingRefreshOption, RaidKeeper.pendingRefreshTab = nil, nil
        return
    end

    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then
        RaidKeeper.refreshTimer = RaidKeeper:ScheduleTimer(function() doRefresh(option, tab) end, REFRESH_DELAY)
        return
    end

    RaidKeeper.pendingRefreshOption, RaidKeeper.pendingRefreshTab = nil, nil
    RaidKeeper:RebuildDialogOptions()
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
        RaidKeeper.pendingRefreshOption, RaidKeeper.pendingRefreshTab = option, tab
    end

    if RaidKeeper.refreshTimer then
        RaidKeeper:CancelTimer(RaidKeeper.refreshTimer, true)
    end
    RaidKeeper.refreshTimer = RaidKeeper:ScheduleTimer(function()
        doRefresh(RaidKeeper.pendingRefreshOption, RaidKeeper.pendingRefreshTab)
    end, REFRESH_DELAY)
end

-- Function that searches, in the widgets of the open panel, the one created for the given option
-- (AceConfigDialog saves the option of each control in its user data)
local function findOptionWidget(widget, option)
    if widget.GetUserData and widget:GetUserData("option") == option then
        return widget
    end
    for _, child in ipairs(widget.children or {}) do
        local found = findOptionWidget(child, option)
        if found then
            return found
        end
    end
    return nil
end

-- Function that updates only the text of the control of an option in the open panel, without redrawing the panel
-- (for frequent updates like a countdown: redrawing everything blinks and moves the scroll to the top)
function RaidKeeper:UpdateOptionWidgetText(option)
    if not option or not isDialogOpen() then return end

    local widget = findOptionWidget(AceConfigDialog.OpenFrames[DIALOG_NAME], option)
    if widget and widget.SetText then
        local name = option.name
        if type(name) == "function" then
            name = name()
        end
        widget:SetText(name)
    end
end

-- Function that shows a big window over the options panel to read and edit a long text (rules, messages...).
-- "Done" calls onDone with the new text; "Cancel" or the close button discard the changes.
-- It is not closed with Escape: AceConfigDialog would also close the options panel.
function RaidKeeper:ShowExpandedEditor(title, text, onDone)
    if self.expandedEditorFrame then
        AceGUI:Release(self.expandedEditorFrame)
        self.expandedEditorFrame = nil
    end

    -- The tooltip of the clicked button would stay over the editor
    GameTooltip:Hide()

    local frame = AceGUI:Create("Frame")
    frame:SetTitle(title or L["Expand"])
    frame:SetLayout("Flow")
    frame:SetWidth(820)
    frame:SetHeight(600)
    frame:SetStatusText("")
    frame:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
        RaidKeeper.expandedEditorFrame = nil
    end)
    -- Over the options panel
    frame.frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame.frame:Raise()
    self.expandedEditorFrame = frame

    local editbox = AceGUI:Create("MultiLineEditBox")
    editbox:SetLabel("")
    editbox:SetFullWidth(true)
    editbox:SetNumLines(30)
    editbox:DisableButton(true)
    editbox:SetText(text or "")
    -- Accepts links with Shift + click (see the hook of ChatEdit_InsertLink)
    editbox:SetUserData("raidPrepLinks", true)
    frame:AddChild(editbox)

    local doneButton = AceGUI:Create("Button")
    doneButton:SetText(L["Done"])
    doneButton:SetWidth(150)
    doneButton:SetCallback("OnClick", function()
        local newText = editbox:GetText()
        frame:Hide()
        if onDone then
            onDone(newText)
        end
    end)
    frame:AddChild(doneButton)

    local cancelButton = AceGUI:Create("Button")
    cancelButton:SetText(L["Cancel"])
    cancelButton:SetWidth(150)
    cancelButton:SetCallback("OnClick", function()
        frame:Hide()
    end)
    frame:AddChild(cancelButton)

    if editbox.editBox then
        editbox.editBox:SetFocus()
    end
end

-- Function that refreshes the options panel if it's open, keeping the current menu/tab
function RaidKeeper:RefreshDialogIfOpen()
    scheduleRefresh()
end

-- Function that listens to roster changes to sanitize the saved raid members and refresh the options panel if it's open
function RaidKeeper:OnRosterChanged(...)
    RaidKeeper:PromoteAutoAssistants()
    RaidKeeper:UpdateMsgPlayersToSearch()
    RaidKeeper:SanitizeSavedRaidMembers()
    self:RefreshDialogIfOpen()
end

-- Function that refreshes the options panel if it's open and selects the given menu/tab
function RaidKeeper:RefreshDialogWithDelay(option, tab)
    scheduleRefresh(option, tab)
end
