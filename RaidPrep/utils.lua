local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local L = AceLocale:GetLocale("RaidPrep")

Utils = {}

-- Function that obtains the list of raid difficulties for level 1
local function getArgsLevel1(hasHeroic)
    return {
        difficulty = 1,
        value = function ()
            return hasHeroic and hasHeroic == "N" and "10" or "10N"
        end,
        label = "10 " .. L["Players"],
    }
end

-- Function that obtains the list of raid difficulties for level 2
local function getArgsLevel2(hasHeroic)
    return {
        difficulty = 2,
        value = function ()
            return hasHeroic and hasHeroic == "N" and "25" or "25N"
        end,
        label = "25 " .. L["Players"],
    }
end

-- Function that obtains the list of raid difficulties for level 3
local function getArgsLevel3()
    return {
        difficulty = 3,
        value = "10H",
        label = "10 " .. L["Players"] .. L["Heroic"],
    }
end

-- Function that obtains the list of raid difficulties for level 4
local function getArgsLevel4()
    return {
        difficulty = 4,
        value = "25H",
        label = "25 " .. L["Players"] .. L["Heroic"],
    }
end

local instances = {
    theObsidianSanctum = {
        value = L["initialsTheObsidianSanctum"],
        label = L["theObsidianSanctum"],
        icon = "Interface\\Icons\\achievement_dungeon_coablackdragonflight",
        levels = {
            l1 = getArgsLevel1("N"),
            l2 = getArgsLevel2("N"),
        },
    },
    naxxramas = {
        value = L["initialsNaxxramas"],
        label = L["naxxramas"],
        icon = "Interface\\Icons\\achievement_dungeon_naxxramas_10man",
        levels = {
            l1 = getArgsLevel1("N"),
            l2 = getArgsLevel2("N"),
        },
    },
    ulduar = {
        value = L["initialsUlduar"],
        label = L["ulduar"],
        icon = "Interface\\Icons\\spell_holy_weaponmastery",
        levels = {
            l1 = getArgsLevel1("N"),
            l2 = getArgsLevel2("N"),
        },
    },
    trialOfTheCrusader = {
        value = L["initialsTrialOfTheCrusader"],
        label = L["trialOfTheCrusader"],
        icon = "Interface\\Icons\\achievement_reputation_argentchampion",
        levels = {
            l1 = getArgsLevel1(),
            l2 = getArgsLevel2(),
            l3 = getArgsLevel3(),
            l4 = getArgsLevel4(),
        },
    },
    vaultOfArchavon = {
        value = L["initialsVaultOfArchavon"],
        label = L["vaultOfArchavon"],
        icon = "Interface\\Icons\\spell_frost_frostshock",
        levels = {
            l1 = getArgsLevel1("N"),
            l2 = getArgsLevel2("N"),
        },
    },
    icecrownCitadel = {
        value = L["initialsIcecrownCitadel"],
        label = L["icecrownCitadel"],
        icon = "Interface\\Icons\\achievement_boss_lichking",
        levels = {
            l1 = getArgsLevel1(),
            l2 = getArgsLevel2(),
            l3 = getArgsLevel3(),
            l4 = getArgsLevel4(),
        },
    },
    theRubySanctum = {
        value = L["initialsTheRubySanctum"],
        label = L["theRubySanctum"],
        icon = "Interface\\Icons\\spell_shadow_twilight",
        levels = {
            l1 = getArgsLevel1(),
            l2 = getArgsLevel2(),
            l3 = getArgsLevel3(),
            l4 = getArgsLevel4(),
        },
    },
}

-- Function that returns the list of instances with their values and labels
function Utils.getInfoInstances()
    return instances
end

-- Function that returns the list of instances for the select in the options
function Utils.getInstancesForSelect()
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
        return ""
    end
end

-- Function that returns the icon of the instance by key
function Utils.getInstanceIconByKey(key)
    if instances[key] and instances[key].icon then
        return instances[key].icon
    else
        return ""
    end
end

-- Function that build the levels of the raid 
function Utils.buildInstanceLevel(instance)
    local values = {}
    local order = {}

    if instance and instance ~= "" then
        local config = instances[instance].levels
        for key, data in pairs(config) do
            local value = data.value
            if type(value) == "function" then
                value = value()
            end
            values[key] = value
            table.insert(order, { key = key, value = value, label = data.label })
        end
    end

    return values, order
end

-- Function that returns the difficulty of the raid by key
function Utils.getRaidDifficultyIdByKey(instance, key)
    local config = instances[instance].levels
    if config and config[key] then
        return config[key].difficulty
    else
        return nil
    end
end

-- Function that returns the label of the raid by key
function Utils.getRaidDifficultyValueIdByKey(instance, key)
    if instance and instance ~= "" and key and key ~= "" then
        local config = instances[instance].levels
        if config and config[key] then
            local value = config[key].value
            if type(value) == "function" then
                return value()
            else
                return value
            end
        else
            return ""
        end
    else
        return ""
    end
end

-- Function that returns the label of the raid by key
function Utils.getRaidDifficultyLabelIdByKey(instance, key)
    local config = instances[instance].levels
    if config and config[key] then
        return config[key].label
    else
        return nil
    end
end

-- Function that returns the key according to the difficulty of the raid
function Utils.getRaidDifficultyKeyById(instance, difficulty)
    if instance then
        local config = instances[instance].levels
        for key, data in pairs(config) do
            if data.difficulty == difficulty then
                return key
            end
        end
    else
        return "l" .. difficulty
    end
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
            { key = "paladin_tank", name="PALADIN", label = L["ClassPaladin"], sublabel = "" },
            { key = "deathknight_tank", name="DEATHKNIGHT", label = L["ClassDeathknight"], sublabel = "" },
            { key = "warrior_tank", name="WARRIOR", label = L["ClassWarrior"], sublabel = "" },
            { key = "druid_feral_tank", name="DRUID", label = L["ClassDruid"], sublabel = "" },
        },
        dps = {
            { key = "paladin_retribution", name="PALADIN", label = L["ClassPaladin"], sublabel = "" },
            { key = "deathknight_frost", name="DEATHKNIGHT", label = L["ClassDeathknight"], sublabel = L["SubClassDeathknightFrost"] },
            { key = "deathknight_unholy", name="DEATHKNIGHT", label = L["ClassDeathknight"], sublabel = L["SubClassDeathknightUnholy"] },
            { key = "warrior", name="WARRIOR", label = L["ClassWarrior"], sublabel = "" },
            { key = "rogue", name="ROGUE", label = L["ClassRogue"], sublabel = "" },
            { key = "druid_feral", name="DRUID", label = L["ClassDruid"], sublabel = L["SubClassDruidFeral"] },
            { key = "shaman_enhancement", name="SHAMAN", label = L["ClassShaman"], sublabel = L["SubClassShamanEnhancement"] },
            { key = "mage", name="MAGE", label = L["ClassMage"], sublabel = "" },
            { key = "warlock_affliction", name="WARLOCK", label = L["ClassWarlock"], sublabel = L["SubClassWarlockAffliction"] },
            { key = "warlock_demonology", name="WARLOCK", label = L["ClassWarlock"], sublabel = L["SubClassWarlockDemonology"] },
            { key = "priest", name="PRIEST", label = L["ClassPriest"], sublabel = "" },
            { key = "hunter", name="HUNTER", label = L["ClassHunter"], sublabel = "" },
            { key = "druid_balance", name="DRUID", label = L["ClassDruid"], sublabel = L["SubClassDruidBalance"] },
            { key = "shaman_elemental", name="SHAMAN", label = L["ClassShaman"], sublabel = L["SubClassShamanElemental"] },
        },
        healer = {
            { key = "shaman", name="SHAMAN", label = L["ClassShaman"], sublabel = "" },
            { key = "druid", name="DRUID", label = L["ClassDruid"], sublabel = "" },
            { key = "priest_discipline", name="PRIEST", label = L["ClassPriest"], sublabel = L["SubClassPriestDiscipline"] },
            { key = "priest_holy", name="PRIEST", label = L["ClassPriest"], sublabel = L["SubClassPriestHoly"] },
            { key = "paladin", name="PALADIN", label = L["ClassPaladin"], sublabel = "" },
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

-- Function that obtains the current timestamp
function Utils.GetCurrentTimestamp()
    return time()
end

-- Function that formats a date according to the current locale
function Utils.FormatDate(timestamp)
    return date("%d-%m-%Y", timestamp)
end

-- Function that formats a date and time according to the current locale
function Utils.FormatDateTime(timestamp)
    return date("%d-%m-%Y %H:%M", timestamp)
end

-- Function that checks if a player is in the guild
function Utils.IsPlayerInGuild(playerName)
    if not IsInGuild() then return false end
    
    local numGuildMembers = GetNumGuildMembers()
    for i = 1, numGuildMembers do
        local name, rank, rankIndex, level, class, zone, note, officernote, online, status = GetGuildRosterInfo(i)
        if name and name == playerName then
            return true
        end
    end
    return false
end

-- Function that detects the role of a player based on their assigned role or specialization. Returns "TANK", "HEALER", or "DAMAGER".
function Utils.DetectPlayerRole(unit)
    local role = UnitGroupRolesAssigned(unit)
    if role and role ~= "NONE" then
        return role 
    end
    return "DAMAGER"
end

-- Funtion that returns the color code for a class, if the class is not found it returns white color
function Utils.GetClassColor(class)
    local classColor = RAID_CLASS_COLORS[class]
    if classColor then
        return string.format("|cff%02x%02x%02x", classColor.r * 255, classColor.g * 255, classColor.b * 255)
    end
    return "|cffFFFFFF"
end

-- Function that returns the display name of an instance based on its key and level, if the instance is not found it returns "Unknown"
function Utils.GetInstanceDisplayName(instance, instanceLevel)
    local instances = Utils.getInfoInstances()
    if instances[instance] then
        local difficultyValue = Utils.getRaidDifficultyValueIdByKey(instance, instanceLevel)
        return instances[instance].label .. " " .. (difficultyValue or "")
    end
    return L["Unknown"]
end

-- Function that returns the class name of a player based on their role and class name
function Utils.GetClassNameLocale(role, className)
    local classList = Utils.getRoleClassList(role)
    if classList then
        for _, classInfo in ipairs(classList) do
            if classInfo.name == className then
                return classInfo.label
            end
        end
    end
    return L["Unknown"]
end
