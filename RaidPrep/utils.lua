local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local L = AceLocale:GetLocale("RaidPrep")

Utils = {}

-- Function that obtains instances
function Utils.GetInstances()
    local values = {}
    values[""] = L["NoneSelected"]
    values["trialOfTheCrusader"] = L["trialOfTheCrusader"]
    values["vaultOfArchavon"] = L["vaultOfArchavon"]
    values["icecrownCitadel"] = L["icecrownCitadel"]
    values["theRubySanctum"] = L["theRubySanctum"]
    return values
end

local instanceLevel = {
    vaultOfArchavon = {
        l1 = {
            difficulty = 1,
            value = "10",
            label = "10 " .. L["Players"],
        },
        l2 = {
            difficulty = 2,
            value = "25",
            label = "25 " .. L["Players"],
        }
    },
    others = {
        l1 = {
            difficulty = 1,
            value = "10N",
            label = "10 " .. L["Players"],
        },
        l2 = {
            difficulty = 2,
            value = "25N",
            label = "25 " .. L["Players"],
        },
        l3 = {
            difficulty = 3,
            value = "10H",
            label = "10 " .. L["Players"] .. L["Heroic"],
        },
        l4 = {
            difficulty = 4,
            value = "25H",
            label = "25 " .. L["Players"] .. L["Heroic"],
        }
    }
}

-- Function that build the levels of the raid 
function Utils.BuildInstanceLevel(instance)
    local values = {}
    local order = {}

    local config
    if instance and instance == "vaultOfArchavon" then
        config = instanceLevel.vaultOfArchavon
    else
        config = instanceLevel.others
    end

    for key, data in pairs(config) do
        values[key] = data.value
        table.insert(order, { key = key, value = data.value, label = data.label })
    end

    return values, order
end

-- Function that returns the difficulty of the raid by key
function Utils.GetRaidDifficultyIdByKey(instance, key)
    local config
    if instance and instance == "vaultOfArchavon" then
        config = instanceLevel.vaultOfArchavon
    else
        config = instanceLevel.others
    end

    if config and config[key] then
        return config[key].difficulty
    else
        return nil
    end
end

-- Function that returns the label of the raid by key
function Utils.GetRaidDifficultyLabelIdByKey(instance, key)
    local config
    if instance and instance == "vaultOfArchavon" then
        config = instanceLevel.vaultOfArchavon
    else
        config = instanceLevel.others
    end

    if config and config[key] then
        return config[key].label
    else
        return nil
    end
end

-- Function that returns the key according to the difficulty of the raid
function Utils.GetRaidDifficultyKeyById(instance, difficulty)
    local config
    if instance and instance == "vaultOfArchavon" then
        config = instanceLevel.vaultOfArchavon
    else
        config = instanceLevel.others
    end

    for key, data in pairs(config) do
        if data.difficulty == difficulty then
            return key
        end
    end

    return nil
end

-- Function that obtains player buffs
function Utils.getPlayerBuffs()
    return {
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
end

-- Function that obtains the list of class roles
function Utils.GetRoleClassList(role)
    local MAP = {
        tanks = {
            { key = "paladin_tank", label = L["ClassPaladinTank"] },
            { key = "deathknight_tank", label = L["ClassDeathknightTank"] },
            { key = "warrior_tank", label = L["ClassWarriorTank"] },
            { key = "druid_feral_tank", label = L["ClassDruidFeralTank"] },
        },
        dps = {
            { key = "paladin_retribution", label = L["ClassPaladinRetribution"] },
            { key = "deathknight_frost", label = L["ClassDeathknightFrost"] },
            { key = "deathknight_unholy", label = L["ClassDeathknightUnholy"] },
            { key = "warrior", label = L["ClassWarrior"] },
            { key = "rogue", label = L["ClassRogue"] },
            { key = "druid_feral", label = L["ClassDruidFeral"] },
            { key = "shaman_enhancement", label = L["ClassShamanEnhancement"] },
            { key = "mage", label = L["ClassMage"] },
            { key = "warlock_affliction", label = L["ClassWarlockAffliction"] },
            { key = "warlock_demonology", label = L["ClassWarlockDemonology"] },
            { key = "priest", label = L["ClassPriest"] },
            { key = "hunter", label = L["ClassHunter"] },
            { key = "druid_balance", label = L["ClassDruidBalance"] },
            { key = "shaman_elemental", label = L["ClassShamanElemental"] },
        },
        healer = {
            { key = "shaman", label = L["ClassShaman"] },
            { key = "druid", label = L["ClassDruid"] },
            { key = "priest_discipline", label = L["ClassPriestDiscipline"] },
            { key = "priest_holy", label = L["ClassPriestHoly"] },
            { key = "paladin", label = L["ClassPaladin"] },
        },
    }

    return MAP[role] or {}
end

-- Print a message in the default chat frame
function Utils.printMessage(msg)
    if type(msg) ~= "string" then
        msg = tostring(msg)
    end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(msg)
    end
end

-- Normalize a name by removing any suffixes or additional information.
function Utils.plainName(name)
    if not name then return "" end
    return tostring(name):match("^[^-]+") or tostring(name)
end

-- Normalize a key by converting it to lowercase and removing non-alphanumeric characters.
function Utils.normalizeKey(s)
    if not s then return "" end
    s = tostring(s):lower()
    s = s:gsub("[^%w]", "")
    return s
end

function Utils.normalizeTextByType(text, type)
    if not text then return "" end
    if not type then return text end
    if type == "lower" then
        return text:lower()
    elseif type == "upper" then
        return text:upper()
    elseif type == "capitalize" then
        return text:sub(1, 1):upper() .. text:sub(2)
    else
        return text
    end
end

-- Searches for a token/class in a table and returns a match if found.
function Utils.findClassTable(dbBuffs, classToken)
    if not dbBuffs or not classToken then return nil, nil end
    local targetNorm = Utils.normalizeKey(classToken)
    local directKey = classToken:lower()
    
    if dbBuffs[directKey] and type(dbBuffs[directKey]) == "table" then
        return directKey, dbBuffs[directKey]
    end

    for k, tbl in pairs(dbBuffs) do
        if type(tbl) == "table" then
            local kn = Utils.normalizeKey(k)
            if kn == targetNorm or kn:find(targetNorm, 1, true) or targetNorm:find(kn, 1, true) then
                return k, tbl
            end
        end
    end
    return nil, nil
end

-- Function that extracts the level of an instance of a key stored in the database
function Utils.extractLevelFromKey(key)
    if type(key) ~= "string" then return nil end
    local match = key:match("_.+")
    if not match then return nil end
    return string.upper(string.sub(match, 2))
end

return Utils