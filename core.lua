local AceAddon = LibStub("AceAddon-3.0")
local AceEvent = LibStub("AceEvent-3.0")
local AceDB = LibStub("AceDB-3.0")
local AceLocale = LibStub and LibStub("AceLocale-3.0", true)

local RaidRules = AceAddon:NewAddon("RaidRules", "AceConsole-3.0")
_G.RaidRules = RaidRules

local L = AceLocale:GetLocale("RaidRules")

local function makeTab(label, order)
    return {
        type = "group",
        name = label,
        order = order,
        args = {
            info = {
                type = "description",
                name = L["DialogTestMessage"],
                order = 1,
            },
        },
    }
end

function RaidRules:GetDialogArgs()
    local args = {}

    args.general = {
        type = "group",
        name = L["General"],
        order = 10,
        args = {
            info = {
                type = "description",
                name = L["DialogTestMessage"],
                order = 1,
            },
        },
    }

    args.trial_crusader = {
        type = "group",
        name = L["TrialOfTheCrusader"],
        order = 20,
        childGroups = "tab",
        args = {
            tab_10n = makeTab("10N", 1),
            tab_10h = makeTab("10H", 2),
            tab_25n = makeTab("25N", 3),
            tab_25h = makeTab("25H", 4),
        },
    }
    args.archavon = {
        type = "group",
        name = L["VaultOfArchavon"],
        order = 30,
        childGroups = "tab",
        args = {
            tab_10 = makeTab("10", 1),
            tab_25 = makeTab("25", 2),
        },
    }

    args.icecrown = {
        type = "group",
        name = L["IcecrownCitadel"],
        order = 40,
        childGroups = "tab",
        args = {
            tab_10n = makeTab("10N", 1),
            tab_10h = makeTab("10H", 2),
            tab_25n = makeTab("25N", 3),
            tab_25h = makeTab("25H", 4),
        },
    }

    args.ruby_sanctum = {
        type = "group",
        name = L["TheRubySanctum"],
        order = 50,
        childGroups = "tab",
        args = {
            tab_10n = makeTab("10N", 1),
            tab_10h = makeTab("10H", 2),
            tab_25n = makeTab("25N", 3),
            tab_25h = makeTab("25H", 4),
        },
    }

    return args
end
