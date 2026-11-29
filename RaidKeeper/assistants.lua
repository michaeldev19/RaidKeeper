local LibStub = LibStub
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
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

-- Seconds before promoting again a player that was already promoted (the roster update of the promotion may arrive later)
local PROMOTE_RETRY = 5
-- Seconds to wait for the answer of the server when validating a name with the friend list
local VALIDATION_TIMEOUT = 5

RaidKeeper.assistantsFrame = nil
RaidKeeper.pendingPromotions = {}

-------------------------------------------------
-- List of automatic assistants
-------------------------------------------------

-- Function that returns the settings of the automatic assistants
function RaidKeeper:GetAssistantsSettings()
    local settings = self.db.profile.assistants
    if not settings then
        settings = { autoPromote = true, names = {} }
        self.db.profile.assistants = settings
    end
    settings.names = settings.names or {}
    return settings
end

-- Function that returns the names of the list, in alphabetical order
function RaidKeeper:GetAssistantNames()
    local names = {}
    for name in pairs(self:GetAssistantsSettings().names) do
        tinsert(names, name)
    end
    table.sort(names)
    return names
end

-- Function that returns the name of the list that matches the given one, without taking into account the case
function RaidKeeper:FindAssistant(name)
    if not name then return nil end
    local lowerName = string.lower(name)
    for listName in pairs(self:GetAssistantsSettings().names) do
        if string.lower(listName) == lowerName then
            return listName
        end
    end
    return nil
end

-- Function that returns the summary of the list shown in the options panel
function RaidKeeper:GetAssistantsSummary()
    local names = self:GetAssistantNames()
    if #names == 0 then
        return "|cff808080" .. L["AssistantsEmpty"] .. "|r"
    end
    return string.format(L["AssistantsSummary"], #names, table.concat(names, ", "))
end

-- Function that adds a name already validated to the list
function RaidKeeper:AddAssistant(name)
    if self:FindAssistant(name) then
        self:SetAssistantsStatus(string.format(L["AssistantAlreadyInList"], name))
        return
    end
    self:GetAssistantsSettings().names[name] = true
    self:SetAssistantsStatus("|cff00FF00" .. string.format(L["AssistantAdded"], name) .. "|r")
    self:RefreshAssistantsWindow()
    self:RefreshDialogIfOpen()
    self:PromoteAutoAssistants()
end

-- Function that removes a name from the list
function RaidKeeper:RemoveAssistant(name)
    local listName = self:FindAssistant(name)
    if not listName then return end
    self:GetAssistantsSettings().names[listName] = nil
    self:SetAssistantsStatus(string.format(L["AssistantRemoved"], listName))
    self:RefreshAssistantsWindow()
    self:RefreshDialogIfOpen()
end

-------------------------------------------------
-- Automatic promotion
-------------------------------------------------

-- Function that promotes to assistant the members of the raid that are in the list. Only the raid leader can do it.
-- It runs with every change of the roster: a player joins the raid, the group is converted to a raid or the player becomes the leader.
function RaidKeeper:PromoteAutoAssistants()
    if not self.db then return end
    local settings = self:GetAssistantsSettings()
    if not settings.autoPromote or not next(settings.names) then return end
    if GetNumRaidMembers() == 0 or not IsRaidLeader() then return end

    local now = GetTime()
    for i = 1, GetNumRaidMembers() do
        local name, rank = GetRaidRosterInfo(i)
        -- rank: 0 = member, 1 = assistant, 2 = leader
        if name and rank == 0 and self:FindAssistant(name) then
            local lastTry = self.pendingPromotions[name]
            if not lastTry or now - lastTry > PROMOTE_RETRY then
                self.pendingPromotions[name] = now
                PromoteToAssistant(name)
            end
        end
    end
end

-------------------------------------------------
-- Validation of the names
-------------------------------------------------

-- Function that gives the format of a character name: first letter in upper case and the rest in lower case
local function formatName(name)
    name = string.trim(name or "")
    if name == "" then return "" end
    return string.upper(string.sub(name, 1, 1)) .. string.lower(string.sub(name, 2))
end

-- Function that returns the name of a known character (guild, friends or group) that matches the given one, with its real case
local function findKnownCharacter(name)
    local lowerName = string.lower(name)

    for i = 1, GetNumGuildMembers(true) do
        local memberName = GetGuildRosterInfo(i)
        if memberName and string.lower(memberName) == lowerName then
            return memberName
        end
    end

    for i = 1, GetNumFriends() do
        local friendName = GetFriendInfo(i)
        if friendName and string.lower(friendName) == lowerName then
            return friendName
        end
    end

    for i = 1, GetNumRaidMembers() do
        local memberName = GetRaidRosterInfo(i)
        if memberName and string.lower(memberName) == lowerName then
            return memberName
        end
    end
    for i = 1, GetNumPartyMembers() do
        local memberName = UnitName("party" .. i)
        if memberName and string.lower(memberName) == lowerName then
            return memberName
        end
    end

    local playerName = UnitName("player")
    if playerName and string.lower(playerName) == lowerName then
        return playerName
    end

    return nil
end

-- Function that validates a name and adds it to the list. The characters of the guild, the friends and the group are known.
-- Any other name is validated like the friend list does: it is added as a friend, and the answer of the server says if it exists.
-- Then it is removed from the friends again.
function RaidKeeper:ValidateAndAddAssistant(text)
    local name = formatName(text)
    if name == "" then return end

    if self.assistantValidation then
        self:SetAssistantsStatus(L["AssistantValidating"])
        return
    end

    if self:FindAssistant(name) then
        self:SetAssistantsStatus(string.format(L["AssistantAlreadyInList"], self:FindAssistant(name)))
        return
    end

    local known = findKnownCharacter(name)
    if known then
        self:AddAssistant(known)
        return
    end

    self.assistantValidation = { name = name }
    self.assistantValidation.timer = self:ScheduleTimer(function()
        RaidKeeper:FinishAssistantValidation()
        RaidKeeper:SetAssistantsStatus("|cffFF4040" .. string.format(L["AssistantValidationTimeout"], name) .. "|r")
    end, VALIDATION_TIMEOUT)
    self:SetAssistantsStatus(string.format(L["AssistantValidatingName"], name))
    self.hideFriendMessagesUntil = GetTime() + VALIDATION_TIMEOUT + 3
    AddFriend(name)
end

-- Function that ends the validation of a name
function RaidKeeper:FinishAssistantValidation()
    local validation = self.assistantValidation
    if validation and validation.timer then
        self:CancelTimer(validation.timer, true)
    end
    self.assistantValidation = nil
end

-- Function that reads the answer of the server to the friend added to validate a name. Returns true if the message belongs to the validation
function RaidKeeper:OnAssistantValidationMessage(message)
    local validation = self.assistantValidation
    if not validation or type(message) ~= "string" then return false end

    local addedName = Utils.MatchGlobalString(message, ERR_FRIEND_ADDED_S)
    if addedName then
        -- It exists: it is removed from the friends again
        self:FinishAssistantValidation()
        RemoveFriend(addedName)
        self:AddAssistant(addedName)
        return true
    end

    local alreadyFriend = Utils.MatchGlobalString(message, ERR_FRIEND_ALREADY_S)
    if alreadyFriend then
        self:FinishAssistantValidation()
        self:AddAssistant(alreadyFriend)
        return true
    end

    if message == ERR_FRIEND_NOT_FOUND then
        self:FinishAssistantValidation()
        self:SetAssistantsStatus("|cffFF4040" .. string.format(L["AssistantNotFound"], validation.name) .. "|r")
        return true
    end

    if message == ERR_FRIEND_WRONG_FACTION then
        self:FinishAssistantValidation()
        self:SetAssistantsStatus("|cffFF4040" .. string.format(L["AssistantWrongFaction"], validation.name) .. "|r")
        return true
    end

    if message == ERR_FRIEND_LIST_FULL then
        self:FinishAssistantValidation()
        self:SetAssistantsStatus("|cffFF4040" .. L["AssistantFriendListFull"] .. "|r")
        return true
    end

    if message == ERR_FRIEND_SELF then
        self:FinishAssistantValidation()
        self:AddAssistant(UnitName("player"))
        return true
    end

    return false
end

-- The messages of the friend list caused by the validation are not shown in the chat. The filter runs once per chat window,
-- and maybe after the add-on has read the message, so it only checks the time of the validation.
local function isValidationMessage(message)
    if type(message) ~= "string" or GetTime() > (RaidKeeper.hideFriendMessagesUntil or 0) then
        return false
    end
    return message == ERR_FRIEND_NOT_FOUND
        or message == ERR_FRIEND_WRONG_FACTION
        or message == ERR_FRIEND_LIST_FULL
        or message == ERR_FRIEND_SELF
        or Utils.MatchGlobalString(message, ERR_FRIEND_ADDED_S) ~= nil
        or Utils.MatchGlobalString(message, ERR_FRIEND_REMOVED_S) ~= nil
        or Utils.MatchGlobalString(message, ERR_FRIEND_ONLINE_SS) ~= nil
        or Utils.MatchGlobalString(message, ERR_FRIEND_OFFLINE_S) ~= nil
end

if ChatFrame_AddMessageEventFilter then
    ChatFrame_AddMessageEventFilter("CHAT_MSG_SYSTEM", function(_, _, message)
        return isValidationMessage(message)
    end)
end

-------------------------------------------------
-- Window of the list
-------------------------------------------------

-- Function that returns the names that can be suggested when writing: guild, friends and group
local function getSuggestionNames()
    local names = {}
    for i = 1, GetNumGuildMembers(true) do
        local name = GetGuildRosterInfo(i)
        if name then tinsert(names, name) end
    end
    for i = 1, GetNumFriends() do
        local name = GetFriendInfo(i)
        if name then tinsert(names, name) end
    end
    for i = 1, GetNumRaidMembers() do
        local name = GetRaidRosterInfo(i)
        if name then tinsert(names, name) end
    end
    table.sort(names)
    return names
end

-- Function that completes the name being written with the first known character that starts with it. The completed part
-- stays selected, so writing another letter replaces it (like the whisper box of the chat)
local function autocompleteName(editBox)
    local text = editBox:GetText()
    if text == "" or editBox:GetCursorPosition() ~= string.len(text) then return end

    local lowerText = string.lower(text)
    for _, name in ipairs(getSuggestionNames()) do
        if string.len(name) > string.len(text) and string.lower(string.sub(name, 1, string.len(text))) == lowerText
            and not RaidKeeper:FindAssistant(name) then
            editBox:SetText(text .. string.sub(name, string.len(text) + 1))
            editBox:HighlightText(string.len(text), string.len(name))
            editBox:SetCursorPosition(string.len(text))
            return
        end
    end
end

-- Function that adds a row of the list with the name and the button to remove it
local function addAssistantRow(container, name)
    local row = AceGUI:Create("SimpleGroup")
    row:SetLayout("Flow")
    row:SetFullWidth(true)

    local label = AceGUI:Create("Label")
    label:SetText(name)
    label:SetFontObject(GameFontHighlight)
    label:SetRelativeWidth(0.7)
    row:AddChild(label)

    local remove = AceGUI:Create("Button")
    remove:SetText(L["Remove"])
    remove:SetRelativeWidth(0.28)
    remove:SetCallback("OnClick", function()
        RaidKeeper:RemoveAssistant(name)
    end)
    row:AddChild(remove)

    container:AddChild(row)
end

-- Function that writes a message in the status bar of the window
function RaidKeeper:SetAssistantsStatus(text)
    if self.assistantsFrame then
        self.assistantsFrame:SetStatusText(text or "")
    else
        Utils.PrintMessage("|cff00ff00[RaidKeeper]|r " .. (text or ""))
    end
end

-- Function that redraws the list of the window, if it is open
function RaidKeeper:RefreshAssistantsWindow()
    local frame = self.assistantsFrame
    if not frame or not frame.listContainer then return end

    local list = frame.listContainer
    list:ReleaseChildren()

    local names = self:GetAssistantNames()
    frame.listHeading:SetText(string.format(L["AssistantsListTitle"], #names))

    if #names == 0 then
        local empty = AceGUI:Create("Label")
        empty:SetText("|cff808080" .. L["AssistantsEmpty"] .. "|r")
        empty:SetFullWidth(true)
        list:AddChild(empty)
    end
    for _, name in ipairs(names) do
        addAssistantRow(list, name)
    end
    list:DoLayout()
end

-- Function that shows the window to manage the list of automatic assistants
function RaidKeeper:ShowAssistantsWindow()
    if self.assistantsFrame then
        AceGUI:Release(self.assistantsFrame)
        self.assistantsFrame = nil
    end

    -- The guild list is requested to the server to suggest its members
    if IsInGuild() then
        GuildRoster()
    end

    local frame = AceGUI:Create("Frame")
    frame:SetTitle(L["AutoAssistants"])
    frame:SetLayout("Flow")
    frame:SetWidth(420)
    frame:SetHeight(480)
    frame:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
        RaidKeeper.assistantsFrame = nil
    end)
    self.assistantsFrame = frame

    -- Configure to close with ESC
    _G["RaidKeeperAssistantsFrame"] = frame.frame
    local found = false
    for _, name in ipairs(UISpecialFrames) do
        if name == "RaidKeeperAssistantsFrame" then
            found = true
            break
        end
    end
    if not found then
        tinsert(UISpecialFrames, "RaidKeeperAssistantsFrame")
    end

    local description = AceGUI:Create("Label")
    description:SetText(L["DescAssistantsWindow"])
    description:SetFullWidth(true)
    frame:AddChild(description)

    local input = AceGUI:Create("EditBox")
    input:SetLabel(L["CharacterName"])
    input:SetRelativeWidth(0.7)
    input:DisableButton(true)
    input:SetUserData("raidPrepAutocomplete", true)
    frame:AddChild(input)

    local add = AceGUI:Create("Button")
    add:SetText(L["Add"])
    add:SetRelativeWidth(0.28)
    frame:AddChild(add)

    local function addFromInput()
        local text = input:GetText()
        input:SetText("")
        RaidKeeper:ValidateAndAddAssistant(text)
    end
    input:SetCallback("OnEnterPressed", addFromInput)
    add:SetCallback("OnClick", addFromInput)

    -- The edit box of AceGUI is shared by all the add-ons, the autocomplete only works while it belongs to this window
    local editBox = input.editbox
    if not editBox.raidPrepAutocomplete then
        editBox.raidPrepAutocomplete = true
        editBox:HookScript("OnChar", function(box)
            if box.obj and box.obj:GetUserData("raidPrepAutocomplete") then
                autocompleteName(box)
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

    frame:SetStatusText("")
    self:RefreshAssistantsWindow()
    -- The version of AceGUI of the add-on has no SetFocus in the edit box widget
    input.editbox:SetFocus()
end
