local AceLocale = LibStub and LibStub("AceLocale-3.0", true)
local L = AceLocale:GetLocale("RaidKeeper")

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

local bossess = {
	theObsidianSanctum = {
		[30451] = L["Shadron"],
		[30452] = L["Tenebron"],
		[30449] = L["Vesperon"],
		[28860] = L["Sartharion"],
	},
	naxxramas = {
		--[[ Naxxramas: Spider Wing ]]
		[15956] = L["Anub'Rekhan"],
		[15953] = L["Grand Widow Faerlina"],
		[15952] = L["Maexxna"],
		--[[ Naxxramas: Abomination Wing ]]
		[16028] = L["Patchwerk"],
		[15931] = L["Grobbulus"],
		[15932] = L["Gluth"],
		[15928] = L["Thaddius"], -- Thaddius
		[15929] = L["Thaddius"], -- Stalagg
		[15930] = L["Thaddius"], -- Feugen
		--[[ Naxxramas: Plague Wing ]]
		[15954] = L["Noth the Plaguebringer"],
		[15936] = L["Heigan the Unclean"],
		[16011] = L["Loatheb"],
		--[[ Naxxramas: Deathknight Wing ]]
		[16061] = L["Instructor Razuvious"],
		[16060] = L["Gothik the Harvester"],
		--[[ Naxxramas: The Four Horsemen ]]
		[16062] = L["The Four Horsemen"], -- Highlord Mograine
		[16063] = L["The Four Horsemen"], -- Sir Zeliek
		[16064] = L["The Four Horsemen"], -- Thane Korth'azz
		[16065] = L["The Four Horsemen"], -- Lady Blaumeux
		--[[ Naxxramas: Frostwyrm Lair ]]
		[15989] = L["Sapphiron"],
		[15990] = L["Kel'Thuzad"],
		[25465] = L["Kel'Thuzad"],
	},
	ulduar = {
		--[[ Ulduar: The Siege of Ulduar ]]
		[33113] = L["Flame Leviathan"],
		[33118] = L["Ignis the Furnace Master"],
		[33186] = L["Razorscale"],
		[33293] = L["XT-002 Deconstructor"],
		--[[ Ulduar: The Antechamber of Ulduar ]]
		[32857] = L["The Iron Council"], -- Stormcaller Brundir
		[32867] = L["The Iron Council"], -- Steelbreaker
		[32927] = L["The Iron Council"], -- Runemaster Molgeim
		[32930] = L["Kologarn"], -- Kologarn
		[32933] = L["Kologarn"], -- Left Arm
		[32934] = L["Kologarn"], -- Right Arm
		[33515] = L["Auriaya"], -- Auriaya
		[34014] = L["Auriaya"], -- Sanctum Sentry
		[34035] = L["Auriaya"], -- Feral Defender
		--[[ Ulduar: The Keepers of Ulduar ]]
		[33350] = L["Mimiron"], -- Mimiron
		[33432] = L["Mimiron"], -- Leviathan Mk II
		[33651] = L["Mimiron"], -- VX-001
		[33670] = L["Mimiron"], -- Aerial Command Unit
		[32906] = L["Freya"],
		--[32915] = L["Elder Brightleaf"],
		--[32913] = L["Elder Ironbranch"],
		--[32914] = L["Elder Stonebark"],
		[32865] = L["Thorim"], -- Thorim
		[32882] = L["Thorim"], -- Jormungar Behemoth
		[32845] = L["Hodir"],
		--[[ Ulduar: The Descent into Madness ]]
		[33271] = L["General Vezax"],
		[33288] = L["Yogg-Saron"], -- Yogg-Saron
		[33890] = L["Yogg-Saron"], -- Brain of Yogg-Saron
		[33136] = L["Yogg-Saron"], -- Guardian of Yogg-Saron
		--[[ Ulduar: The Celestial Planetarium ]]
		[32871] = L["Algalon the Observer"],
	},
	trialOfTheCrusader = {
		--[[ The Northrend Beasts ]]
		[34796] = L["The Northrend Beasts"], -- Gormok
		[35144] = L["The Northrend Beasts"], -- Acidmaw
		[34799] = L["The Northrend Beasts"], -- Dreadscale
		[34797] = L["The Northrend Beasts"], -- Icehowl
		--[[ Lord Jaraxxus ]]
		[34780] = L["Lord Jaraxxus"],
		--[[ Champions of the Alliance ]]
		[34461] = L["Faction Champions Alliance"], -- Tyrius Duskblade <Death Knight>
		[34460] = L["Faction Champions Alliance"], -- Kavina Grovesong <Druid>
		[34469] = L["Faction Champions Alliance"], -- Melador Valestrider <Druid>
		[34467] = L["Faction Champions Alliance"], -- Alyssia Moonstalker <Hunter>
		[34468] = L["Faction Champions Alliance"], -- Noozle Whizzlestick <Mage>
		[34465] = L["Faction Champions Alliance"], -- Velanaa <Paladin>
		[34471] = L["Faction Champions Alliance"], -- Baelnor Lightbearer <Paladin>
		[34466] = L["Faction Champions Alliance"], -- Anthar Forgemender <Priest>
		[34473] = L["Faction Champions Alliance"], -- Brienna Nightfell <Priest>
		[34472] = L["Faction Champions Alliance"], -- Irieth Shadowstep <Rogue>
		[34463] = L["Faction Champions Alliance"], -- Shaabad <Shaman>
		[34470] = L["Faction Champions Alliance"], -- Saamul <Shaman>
		[34474] = L["Faction Champions Alliance"], -- Serissa Grimdabbler <Warlock>
		[34475] = L["Faction Champions Alliance"], -- Shocuul <Warrior>
		[35465] = L["Faction Champions Alliance"], -- Zhaagrym <Harkzog's Minion / Serissa Grimdabbler's Minion>
		--[[ Champions of the Horde ]]
		[34441] = L["Faction Champions Horde"], -- Vivienne Blackwhisper <Priest>
		[34444] = L["Faction Champions Horde"], -- Thrakgar <Shaman>
		[34445] = L["Faction Champions Horde"], -- Liandra Suncaller <Paladin>
		[34447] = L["Faction Champions Horde"], -- Caiphus the Stern <Priest>
		[34448] = L["Faction Champions Horde"], -- Ruj'kah <Hunter>
		[34449] = L["Faction Champions Horde"], -- Ginselle Blightslinger <Mage>
		[34450] = L["Faction Champions Horde"], -- Harkzog <Warlock>
		[34451] = L["Faction Champions Horde"], -- Birana Stormhoof <Druid>
		[34453] = L["Faction Champions Horde"], -- Narrhok Steelbreaker <Warrior>
		[34454] = L["Faction Champions Horde"], -- Maz'dinah <Rogue>
		[34455] = L["Faction Champions Horde"], -- Broln Stouthorn <Shaman>
		[34456] = L["Faction Champions Horde"], -- Malithas Brightblade <Paladin>
		[34458] = L["Faction Champions Horde"], -- Gorgrim Shadowcleave <Death Knight>
		[34459] = L["Faction Champions Horde"], -- Erin Misthoof <Druid>
		[35610] = L["Faction Champions Horde"], -- Cat <Ruj'kah's Pet / Alyssia Moonstalker's Pet>
		--[[ The Twin Val'kyr ]]
		[34496] = L["Twin Val'kyr"], -- Eydis Darkbane
		[34497] = L["Twin Val'kyr"], -- Fjola Lightbane
		--[[ Anub'arak ]]
		[34564] = L["Anub'arak"],
	},
	vaultOfArchavon = {
		[31125] = L["Archavon the Stone Watcher"],
		[33993] = L["Emalon the Storm Watcher"],
		[35013] = L["Koralon the Flamewatcher"],
		[38433] = L["Toravon the Ice Watcher"],
	},
	icecrownCitadel = {
		[36612] = L["Lord Marrowgar"],
		[36855] = L["Lady Deathwhisper"],
		[36960] = L["Icecrown Gunship Battle"], -- Kor'kron Sergeant
		[36968] = L["Icecrown Gunship Battle"], -- Kor'kron Axethrower
		[36982] = L["Icecrown Gunship Battle"], -- Kor'kron Rocketeer
		[37117] = L["Icecrown Gunship Battle"], -- Kor'kron Battle-Mage
		[37215] = L["Icecrown Gunship Battle"], -- Orgrim's Hammer
		[36961] = L["Icecrown Gunship Battle"], -- Skybreaker Sergeant
		[36969] = L["Icecrown Gunship Battle"], -- Skybreaker Rifleman
		[36978] = L["Icecrown Gunship Battle"], -- Skybreaker Mortar Soldier
		[37116] = L["Icecrown Gunship Battle"], -- Skybreaker Sorcerer
		[37540] = L["Icecrown Gunship Battle"], -- Skybreaker Commander
		[37813] = L["Deathbringer Saurfang"],
		[36626] = L["Festergut"],
		[36627] = L["Rotface"],
		[36678] = L["Professor Putricide"],
		[37972] = L["Blood Prince Council"], -- Prince Keleseth
		[37970] = L["Blood Prince Council"], -- Prince Valanar
		[37973] = L["Blood Prince Council"], -- Prince Taldaram
		[37955] = L["Blood-Queen Lana'thel"],
		[36789] = L["Valithria Dreamwalker"], -- Valithria Dreamwalker
		[36791] = L["Valithria Dreamwalker"], -- Blazing Skeleton, Valitrhia Add
		[37868] = L["Valithria Dreamwalker"], -- Risen Archmage, Valitrhia Add
		[37886] = L["Valithria Dreamwalker"], -- Gluttonous Abomination, Valitrhia Add
		[37934] = L["Valithria Dreamwalker"], -- Blistering Zombie, Valitrhia Add
		[37985] = L["Valithria Dreamwalker"], -- Dream Cloud, Valitrhia Add
		[36853] = L["Sindragosa"],
		[36597] = L["The Lich King"],
	},
	theRubySanctum = {
		[39746] = L["Zarithrian"],
		[39747] = L["Saviana"],
		[39751] = L["Baltharus"],
		[39863] = L["Halion"],
	}
}

local creature_to_boss = {
	-- [[ Icecrown Citadel ]]
	[36960] = 37215, -- Kor'kron Sergeant > Orgrim's Hammer
	[36968] = 37215, -- Kor'kron Axethrower > Orgrim's Hammer
	[36982] = 37215, -- Kor'kron Rocketeer > Orgrim's Hammer
	[37117] = 37215, -- Kor'kron Battle-Mage > Orgrim's Hammer
	[36961] = 37540, -- Skybreaker Sergeant > The Skybreaker
	[36969] = 37540, -- Skybreaker Rifleman > The Skybreaker
	[36978] = 37540, -- Skybreaker Mortar Soldier > The Skybreaker
	[37116] = 37540, -- Skybreaker Sorcerer > The Skybreaker
	[36957] = 37215, -- Kor'kron Reaver > Orgrim's Hammer
	[36939] = 37215, -- High Overlord Saurfang (Gunship) > Orgrim's Hammer
	[36950] = 37540, -- Skybreaker Marine > The Skybreaker
	[36948] = 37540, -- Muradin Bronzebeard (Gunship) > The Skybreaker
	[36791] = 36789, -- Blazing Skeleton > Valithria Dreamwalker
	[37868] = 36789, -- Risen Archmage > Valithria Dreamwalker
	[37886] = 36789, -- Gluttonous Abomination > Valithria Dreamwalker
	[37934] = 36789, -- Blistering Zombie > Valithria Dreamwalker
	[37985] = 36789, -- Dream Cloud > Valithria Dreamwalker
	[37863] = 36789, -- Suppresser > Valithria Dreamwalker
	-- [[ Naxxramas ]]
	[15930] = 15928, -- Feugen > Thaddius
	[15929] = 15928, -- Stalagg > Thaddius
	-- [[ Trial of the Crusader ]] --
	[34796] = 34797, -- Gormok > Icehowl
	[35144] = 34797, -- Acidmaw > Icehowl
	[34799] = 34797, -- Dreadscale > Icehowl
	-- [[ Ulduar ]]
	[32933] = 32930, -- Left Arm > Kologarn
	[32934] = 32930, -- Right Arm > Kologarn
	[34014] = 33515, -- Sanctum Sentry > Auriaya
	[34035] = 33515, -- Feral Defender > Auriaya
	[32882] = 32865, -- Jormungar Behemoth > Thorim
	[33890] = 33288, -- Brain of Yogg-Saron > Yogg-Saron
	[33136] = 33288, -- Guardian of Yogg-Saron > Yogg-Saron
	[33432] = 33350, -- Leviathan Mk II > Mimiron
	[33651] = 33350, -- VX-001 > Mimiron
	[33670] = 33350, -- Aerial Command Unit > Mimiron
}

-- Other forms of the same boss (not adds: their death is the death of the boss). Each realm only sees its own form in the combat log
local boss_forms = {
	[40142] = 39863, -- Halion (Twilight Realm) > Halion
}

-- Function that returns the list of instances with their values and labels
function Utils.GetInfoInstances()
    return instances
end

-- Function that returns the list of instances for the select in the options
function Utils.GetInstancesForSelect()
    local values = {}
    values[""] = L["NoneSelected"]
    for key, instance in pairs(instances) do
        if instance.label and instance.value then
            values[key] = instance.label
        end
    end
    return values
end

-- Function that returns the key of the instance by label
function Utils.GetInstanceKeyByLabel(label)
    for key, instance in pairs(instances) do
        if instance.label == label then
            return key
        end
    end
    return nil
end

-- Function that returns the value of the instance by key
function Utils.GetInstanceValueByKey(key)
    if instances[key] and instances[key].value then
        return instances[key].value
    else
        return ""
    end
end

-- Function that returns the icon of the instance by key
function Utils.GetInstanceIconByKey(key)
    if instances[key] and instances[key].icon then
        return instances[key].icon
    else
        return ""
    end
end

-- Function that build the levels of the raid 
function Utils.BuildInstanceLevel(instance)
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
function Utils.GetRaidDifficultyIdByKey(instance, key)
    local config = instances[instance].levels
    if config and config[key] then
        return config[key].difficulty
    else
        return nil
    end
end

-- Function that returns the label of the raid by key
function Utils.GetRaidDifficultyValueIdByKey(instance, key)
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
function Utils.GetRaidDifficultyLabelIdByKey(instance, key)
    local config = instances[instance].levels
    if config and config[key] then
        return config[key].label
    else
        return nil
    end
end

-- Function that returns the key according to the difficulty of the raid
function Utils.GetRaidDifficultyKeyById(instance, difficulty)
    if instance and instances[instance] then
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
function Utils.GetPlayerBuffs()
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

-- Special tank options for the player search (they are NOT classes).
-- Kept apart from GetRoleClassList so the class list used elsewhere is not affected.
-- 'instance' is the instance key where the option is available.
function Utils.GetSpecialTankList()
    return {
        { key = "twilight_tank", label = L["TankTwilight"], sublabel = "", instance = "theRubySanctum" },
        { key = "physical_tank", label = L["TankPhysical"], sublabel = "", instance = "theRubySanctum" },
    }
end

-- Returns true if the special tank option applies to the given instance key
function Utils.IsSpecialTankAvailable(info, instance)
    return info ~= nil and instance ~= nil and info.instance == instance
end

-- Function that obtains loot types
function Utils.GetLootType()
    local values = {}
    values["freeforall"] = L["OP_LootFree"]
    values["group"] = L["OP_LootGroup"]
    values["master"] = L["OP_LootMaster"]
    return values
end

-- Print a message in the default chat frame
function Utils.PrintMessage(msg)
    if type(msg) ~= "string" then
        msg = tostring(msg)
    end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(msg)
    end
end

-- Normalize a name by removing any suffixes or additional information.
function Utils.PlainName(name)
    if not name then return "" end
    return tostring(name):match("^[^-]+") or tostring(name)
end

-- Normalize a key by converting it to lowercase and removing non-alphanumeric characters.
function Utils.NormalizeKey(s)
    if not s then return "" end
    s = tostring(s):lower()
    s = s:gsub("[^%w]", "")
    return s
end

-- Function that normalizes a text, receives the text and the type to be changed as parameters
function Utils.NormalizeText(text, type)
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
function Utils.FindClassTable(dbBuffs, classToken)
    if not dbBuffs or not classToken then return nil, nil end
    local targetNorm = Utils.NormalizeKey(classToken)
    local directKey = classToken:lower()
    
    if dbBuffs[directKey] and type(dbBuffs[directKey]) == "table" then
        return directKey, dbBuffs[directKey]
    end

    for k, tbl in pairs(dbBuffs) do
        if type(tbl) == "table" then
            local kn = Utils.NormalizeKey(k)
            if kn == targetNorm or kn:find(targetNorm, 1, true) or targetNorm:find(kn, 1, true) then
                return k, tbl
            end
        end
    end
    return nil, nil
end

-- Function that obtains tank classes
function Utils.GetTankClasses()
    local tankClasses = {}
    local tankRole = Utils.GetRoleClassList("tank")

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

-- Function that copies a text to the clipboard using a popup dialog
function Utils.CopyToClipboard(text)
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

-- Function that calculates the difference in seconds between server time and local client time
local function GetServerTimeDiffSeconds()
    local srvHours, srvMinutes = GetGameTime()

    local timeUTC   = date("!*t")
    local timeLocal = date("*t")    -- Local time from client

    -- Timezone offset: local vs UTC (in seconds)
    local tzDiffSeconds = ((timeLocal.hour - timeUTC.hour) * 3600)
                        + ((timeLocal.min  - timeUTC.min)  * 60)

    -- Server offset vs UTC (in seconds)
    local srvOffsetSeconds = ((srvHours   - timeUTC.hour) * 3600)
                           + ((srvMinutes - timeUTC.min)  * 60)

    return srvOffsetSeconds - tzDiffSeconds
end

-- Cached at load time: server/client offset won't change during a session
local _serverTimeDiff = GetServerTimeDiffSeconds()

-- Function that returns the current server time as a Unix timestamp (seconds).
-- If useServerTime is true (or not provided), returns server time. If useServerTime is false, returns local client time.
function Utils.GetCurrentTimestamp(useServerTime)
    if useServerTime == nil then
        useServerTime = true
    end

    if not useServerTime then
        return time()
    end

    if GetServerTime then
        return GetServerTime()
    end

    return time() + _serverTimeDiff
end

-- Convenience: returns only server time (Unix timestamp)
function Utils.GetServerTime()
    return Utils.GetCurrentTimestamp(true)
end

-- Convenience: returns only local client time (Unix timestamp)
function Utils.GetLocalTime()
    return Utils.GetCurrentTimestamp(false)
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
    local instances = Utils.GetInfoInstances()
    if instances[instance] then
        local difficultyValue = Utils.GetRaidDifficultyValueIdByKey(instance, instanceLevel)
        return instances[instance].label .. " " .. (difficultyValue or "")
    end
    return L["Unknown"]
end

-- Function that returns the class name of a player based on their role and class name
function Utils.GetClassNameLocale(role, className)
    local classList = Utils.GetRoleClassList(role)
    if classList then
        for _, classInfo in ipairs(classList) do
            if classInfo.name == className then
                return classInfo.label
            end
        end
    end
    return L["Unknown"]
end

-- Function that checks if the player is currently in a raid instance by using the IsInInstance API and checking if the instance type is "raid"
function Utils.IsRaidInstance()
    local inInstance, instanceType = IsInInstance()
    return inInstance and instanceType == "raid"
end

-- Function that extracts the mob ID from a GUID string. The mob ID is located in characters 9 to 12 of the GUID and is represented in hexadecimal format
function Utils.GetIdFromGUID(guid)
    if not guid then return nil end
    local id = tonumber(guid:sub(9, 12), 16)
    return id
end

-- Function that returns the boss name and main mob ID based on a given mob ID. It checks if the mob ID corresponds to a boss or if it is an add-on of a boss, and returns the appropriate information
function Utils.GetBossByID(id)
    if not id then
        return false, nil, nil
    end

    local mobID = creature_to_boss[id] or boss_forms[id] or id

    for _, instanceBosses in pairs(bossess) do
        local bossName = instanceBosses[mobID]
        if bossName then
            return true, mobID, bossName
        end
    end

    return false, nil, nil
end

-- Function that returns the key of the instance where a boss (or one of its adds) is
function Utils.GetBossInstanceKey(id)
    if not id then return nil end
    local mobID = creature_to_boss[id] or boss_forms[id] or id
    for instanceKey, instanceBosses in pairs(bossess) do
        if instanceBosses[mobID] then
            return instanceKey
        end
    end
    return nil
end

-- Function that checks if a mob ID is an add of a boss (its death does not mean the boss is dead)
function Utils.IsBossAdd(id)
    return id ~= nil and creature_to_boss[id] ~= nil
end

-- Function that checks if a message of the game matches one of its texts with %s (like "%s is not ready"),
-- and returns the value of the first %s, or nil if it does not match
local globalStringPatterns = {}
function Utils.MatchGlobalString(message, globalString)
    if type(message) ~= "string" or type(globalString) ~= "string" then return nil end
    local pattern = globalStringPatterns[globalString]
    if not pattern then
        pattern = globalString:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
        pattern = "^" .. pattern:gsub("%%%%s", "(.+)") .. "$"
        globalStringPatterns[globalString] = pattern
    end
    return message:match(pattern)
end

-- Function that returns the key that identifies the current character (Name-Realm)
function Utils.GetCharacterKey()
    return (UnitName("player") or "") .. "-" .. (GetRealmName() or "")
end
