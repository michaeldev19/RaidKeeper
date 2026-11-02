local LibStub = LibStub
local AceConsole = LibStub and LibStub("AceConsole-3.0", true)
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local AceConfig = LibStub and LibStub("AceConfig-3.0", true)
local AceConfigDialog = LibStub and LibStub("AceConfigDialog-3.0", true)
local AceDB = LibStub and LibStub("AceDB-3.0", true)
local AceAddon = LibStub and LibStub("AceAddon-3.0", true)
local AceGUI = LibStub and LibStub("AceGUI-3.0", true)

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
    -- Boss frames (boss1..boss4), not every private server core sends them
    pcall(function() self:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT") end)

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

-- Every time AceConfigDialog draws a group of the add-on window, its tree and tabs are left without tooltips
if AceConfigDialog and hooksecurefunc then
    hooksecurefunc(AceConfigDialog, "FeedGroup", function(_, appName, _, _, rootframe)
        if appName == DIALOG_NAME and rootframe then
            removeGroupTooltips(rootframe)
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
function RaidPrep:UpdateOptionWidgetText(option)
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
function RaidPrep:ShowExpandedEditor(title, text, onDone)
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
        RaidPrep.expandedEditorFrame = nil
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
function RaidPrep:RefreshDialogIfOpen()
    scheduleRefresh()
end

-- Function that listens to roster changes to sanitize the saved raid members and refresh the options panel if it's open
function RaidPrep:OnRosterChanged(...)
    RaidPrep:PromoteAutoAssistants()
    RaidPrep:UpdateMsgPlayersToSearch()
    RaidPrep:SanitizeSavedRaidMembers()
    self:RefreshDialogIfOpen()
end

-- Function that refreshes the options panel if it's open and selects the given menu/tab
function RaidPrep:RefreshDialogWithDelay(option, tab)
    scheduleRefresh(option, tab)
end
