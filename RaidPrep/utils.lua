local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local L = AceLocale:GetLocale("RaidPrep")

Utils = {}

local instances = {
    trialOfTheCrusader = {
        value = L["initialsTrialOfTheCrusader"],
        label = L["trialOfTheCrusader"],
    },
    vaultOfArchavon = {
        value = L["initialsVaultOfArchavon"],
        label = L["vaultOfArchavon"],
    },
    icecrownCitadel = {
        value = L["initialsIcecrownCitadel"],
        label = L["icecrownCitadel"],
    },
    theRubySanctum = {
        value = L["initialsTheRubySanctum"],
        label = L["theRubySanctum"],
    },
}

-- Function that obtains the list of instances
function Utils.getInstances()
    local values = {}
    values[""] = L["NoneSelected"]
    for key, instance in pairs(instances) do
        if instance.label and instance.value then
            values[key] = instance.label
        end
    end
    return values
end

-- Function that returns the value of the instance by key
function Utils.getInstanceValueByKey(key)
    if instances[key] and instances[key].value then
        return instances[key].value
    else
        return nil
    end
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
function Utils.buildInstanceLevel(instance)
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
function Utils.getRaidDifficultyIdByKey(instance, key)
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
function Utils.getRaidDifficultyValueIdByKey(instance, key)
    local config
    if instance and instance == "vaultOfArchavon" then
        config = instanceLevel.vaultOfArchavon
    else
        config = instanceLevel.others
    end

    if config and config[key] then
        return config[key].value
    else
        return nil
    end
end

-- Function that returns the label of the raid by key
function Utils.getRaidDifficultyLabelIdByKey(instance, key)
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
function Utils.getRaidDifficultyKeyById(instance, difficulty)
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
function Utils.getRoleClassList(role)
    local MAP = {
        tank = {
            { key = "paladin_tank", name="PALADIN", label = L["ClassPaladinTank"] },
            { key = "deathknight_tank", name="DEATHKNIGHT", label = L["ClassDeathknightTank"] },
            { key = "warrior_tank", name="WARRIOR", label = L["ClassWarriorTank"] },
            { key = "druid_feral_tank", name="DRUID", label = L["ClassDruidFeralTank"] },
        },
        dps = {
            { key = "paladin_retribution", name="PALADIN", label = L["ClassPaladinRetribution"] },
            { key = "deathknight_frost", name="DEATHKNIGHT", label = L["ClassDeathknightFrost"] },
            { key = "deathknight_unholy", name="DEATHKNIGHT", label = L["ClassDeathknightUnholy"] },
            { key = "warrior", name="WARRIOR", label = L["ClassWarrior"] },
            { key = "rogue", name="ROGUE", label = L["ClassRogue"] },
            { key = "druid_feral", name="DRUID", label = L["ClassDruidFeral"] },
            { key = "shaman_enhancement", name="SHAMAN", label = L["ClassShamanEnhancement"] },
            { key = "mage", name="MAGE", label = L["ClassMage"] },
            { key = "warlock_affliction", name="WARLOCK", label = L["ClassWarlockAffliction"] },
            { key = "warlock_demonology", name="WARLOCK", label = L["ClassWarlockDemonology"] },
            { key = "priest", name="PRIEST", label = L["ClassPriest"] },
            { key = "hunter", name="HUNTER", label = L["ClassHunter"] },
            { key = "druid_balance", name="DRUID", label = L["ClassDruidBalance"] },
            { key = "shaman_elemental", name="SHAMAN", label = L["ClassShamanElemental"] },
        },
        healer = {
            { key = "shaman", name="SHAMAN", label = L["ClassShaman"] },
            { key = "druid", name="DRUID", label = L["ClassDruid"] },
            { key = "priest_discipline", name="PRIEST", label = L["ClassPriestDiscipline"] },
            { key = "priest_holy", name="PRIEST", label = L["ClassPriestHoly"] },
            { key = "paladin", name="PALADIN", label = L["ClassPaladin"] },
        },
    }

    return MAP[role] or {}
end

-- Function that obtains loot types
function Utils.getLootType()
    local values = {}
    values["freeforall"] = L["OP_LootFree"]
    values["group"] = L["OP_LootGroup"]
    values["master"] = L["OP_LootMaster"]
    return values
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

-- Function that normalizes a text, receives the text and the type to be changed as parameters
function Utils.normalizeText(text, type)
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

-- Function that obtains tank classes
function Utils.getTankClasses()
    local tankClasses = {}
    local tankRole = Utils.getRoleClassList("tank")

    for _, classInfo in ipairs(tankRole) do
        if classInfo.name and not tankClasses[classInfo.name] then
            tankClasses[classInfo.name] = true
        end
    end

    local result = {}
    for className, _ in pairs(tankClasses) do
        table.insert(result, className)
    end

    return result
end

-- FUnction that copies a text to the clipboard using a popup dialog
function Utils.copyToClipboard(text)
    if not text then return end

    if type(text) ~= "string" then
        text = tostring(text)
    end

    StaticPopupDialogs["COPY_TO_CLIPBOARD"] = {
        text = L["DescCopyMessage"],
        button1 = L["Close"],
        hasEditBox = 1,
        editBoxWidth = 350,
        OnShow = function(self)
            self.editBox:SetText(text)
            self.editBox:HighlightText()
            self.editBox:SetFocus()
        end,
        EditBoxOnEscapePressed = function(self)
            self:GetParent():Hide()
        end,
        timeout = 30,
        whileDead = 1,
        hideOnEscape = 1,
        preferredIndex = 3,
    }
    StaticPopup_Show("COPY_TO_CLIPBOARD")
end
