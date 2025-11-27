if GetLocale() ~= "esES" and GetLocale() ~= "esMX" then return end

local L = LibStub("AceLocale-3.0"):NewLocale("RaidRules", "esES")
if not L then return end

L["RaidRules"] = "RaidRules"
L["OpenRaidRules"] = "Abrir RaidRules"
L["Description"] = "Pulsa el botón para abrir la ventana principal de RaidRules o usa /rules."
L["TrialOfTheCrusader"] = "Prueba del Cruzado"
L["VaultOfArchavon"] = "La Cámara de Archavon"
L["IcecrownCitadel"] = "Ciudadela de la Corona de Hielo"
L["TheRubySanctum"] = "El Sagrario Rubí"
L["General"] = "General"
-- TEST
L["DialogTestMessage"] = "This is a test message inside the Ace-created RaidRulesDialog."
L["DialogTestTitle"] = "RaidRules Dialog"
