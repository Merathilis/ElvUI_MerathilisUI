local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local LSM = E.LSM or E.Libs.LSM

local ipairs = ipairs

local westAndRUBits = LSM.LOCALE_BIT_ruRU + LSM.LOCALE_BIT_western
local allLocaleBits = LSM.LOCALE_BIT_koKR + LSM.LOCALE_BIT_zhCN + LSM.LOCALE_BIT_zhTW + westAndRUBits

MER.Media = {}
MER.Media.Mouse = {
	LEFT = "Interface\\AddOns\\ElvUI_MerathilisUI\\Media\\System\\mleft.tga",
	MIDDLE = "Interface\\AddOns\\ElvUI_MerathilisUI\\Media\\System\\mmiddle.tga",
	RIGHT = "Interface\\AddOns\\ElvUI_MerathilisUI\\Media\\System\\mright.tga",
}

MER.ClassIcons = {
	["WARRIOR"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/Warrior",
	["PALADIN"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/Paladin",
	["HUNTER"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/Hunter",
	["ROGUE"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/Rogue",
	["PRIEST"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/Priest",
	["DEATHKNIGHT"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/DeathKnight",
	["SHAMAN"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/Shaman",
	["MAGE"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/Mage",
	["WARLOCK"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/Warlock",
	["MONK"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/Monk",
	["DRUID"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/Druid",
	["DEMONHUNTER"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/DemonHunter",
	["EVOKER"] = "Interface/AddOns/ElvUI_MerathilisUI/Media/Icons/ClassIcon/Evoker",
}

F.AddMedia("logo", "Logo")

F.AddMedia("icon", "Home")

F.AddMedia("icon", "Favorite")
F.AddMedia("icon", "List")
F.AddMedia("icon", "Lock")
F.AddMedia("icon", "Filter")
F.AddMedia("icon", "Discord")

-- Brand logos (rounded tiles) for the Information page
F.AddMedia("icon", "Brands/CurseForge")
F.AddMedia("icon", "Brands/Discord")
F.AddMedia("icon", "Brands/GitHub")
F.AddMedia("icon", "Brands/GitHubSponsors")
F.AddMedia("icon", "Brands/KoFi")
F.AddMedia("icon", "Brands/MerathilisUI")
F.AddMedia("icon", "Brands/Patreon")
F.AddMedia("icon", "Brands/PayPal")
F.AddMedia("icon", "Brands/Tukui")
F.AddMedia("icon", "Brands/Wago")

F.AddMedia("icon", "Ok")
F.AddMedia("icon", "No")

--Option Icons
F.AddMedia("icon", "Categories/OptionsHome")
F.AddMedia("icon", "Categories/Config")
F.AddMedia("icon", "Categories/System")
F.AddMedia("icon", "Categories/Tips")
F.AddMedia("icon", "Categories/Bill")
F.AddMedia("icon", "Categories/Save")
F.AddMedia("icon", "Categories/More")
F.AddMedia("icon", "Categories/Gradient")
F.AddMedia("icon", "Categories/Changelog")
F.AddMedia("icon", "Categories/actionbars")
F.AddMedia("icon", "Categories/addon_manager")
F.AddMedia("icon", "Categories/armory")
F.AddMedia("icon", "Categories/auras")
F.AddMedia("icon", "Categories/bags")
F.AddMedia("icon", "Categories/buff_reminder")
F.AddMedia("icon", "Categories/chat")
F.AddMedia("icon", "Categories/cursor")
F.AddMedia("icon", "Categories/datatexts")
F.AddMedia("icon", "Categories/hover_cast")
F.AddMedia("icon", "Categories/item_level")
F.AddMedia("icon", "Categories/keybind_profiles")
F.AddMedia("icon", "Categories/loadout_manager")
F.AddMedia("icon", "Categories/loot_roll")
F.AddMedia("icon", "Categories/mail")
F.AddMedia("icon", "Categories/maps")
F.AddMedia("icon", "Categories/media_player")
F.AddMedia("icon", "Categories/movement_alert")
F.AddMedia("icon", "Categories/name_hover")
F.AddMedia("icon", "Categories/nameplates")
F.AddMedia("icon", "Categories/notifications")
F.AddMedia("icon", "Categories/panels")
F.AddMedia("icon", "Categories/presets")
F.AddMedia("icon", "Categories/quick_grid")
F.AddMedia("icon", "Categories/theme")
F.AddMedia("icon", "Categories/tooltip")
F.AddMedia("icon", "Categories/tracker")
F.AddMedia("icon", "Categories/unitframes")
F.AddMedia("icon", "Categories/unlock_mode")
F.AddMedia("icon", "Categories/vehicle")
F.AddMedia("icon", "Categories/info")

F.AddMedia("icon", "Chat/friends")
F.AddMedia("icon", "Chat/guild")
F.AddMedia("icon", "Chat/durability")
F.AddMedia("icon", "Chat/copy")
F.AddMedia("icon", "Chat/search")
F.AddMedia("icon", "Chat/communities")
F.AddMedia("icon", "Chat/voice")
F.AddMedia("icon", "Chat/voiceoff")
F.AddMedia("icon", "Chat/settings")
F.AddMedia("icon", "Chat/scroll")
F.AddMedia("icon", "Chat/resize")

F.AddMedia("icon", "Forward")
F.AddMedia("icon", "Install")
F.AddMedia("icon", "Delete")

F.AddMedia("icon", "Warning")
F.AddMedia("icon", "Flash")
F.AddMedia("icon", "New")

-- Flags
F.AddMedia("icon", "German")
F.AddMedia("icon", "Russian")
F.AddMedia("icon", "Korean")
for _, flag in ipairs({ "AU", "BR", "DE", "ES", "FR", "GB", "IT", "MX", "PT", "RU", "US" }) do
	F.AddMedia("icon", "Flags/" .. flag)
end

F.AddMedia("texture", "arrow")
F.AddMedia("texture", "pepeSmall")

F.AddMedia("texture", "PepoBedge")
F.AddMedia("texture", "AFKVignette")
F.AddMedia("texture", "ArmorySpotlight")
F.AddMedia("texture", "ArmorySlotGlow")
F.AddMedia("texture", "ArmoryTransmogCorner")

-- Role Icons
F.AddMedia("role", "SunUITank")
F.AddMedia("role", "SunUIHealer")
F.AddMedia("role", "SunUIDPS")

F.AddMedia("role", "SVUITank")
F.AddMedia("role", "SVUIHealer")
F.AddMedia("role", "SVUIDPS")

F.AddMedia("role", "CustomTank")
F.AddMedia("role", "CustomHealer")
F.AddMedia("role", "CustomDPS")

F.AddMedia("role", "GlowTank")
F.AddMedia("role", "GlowHealer")
F.AddMedia("role", "GlowDPS")

F.AddMedia("role", "GravedTank")
F.AddMedia("role", "GravedHealer")
F.AddMedia("role", "GravedDPS")

F.AddMedia("role", "WhiteTank")
F.AddMedia("role", "WhiteHealer")
F.AddMedia("role", "WhiteDPS")

F.AddMedia("role", "MaterialTank")
F.AddMedia("role", "MaterialHealer")
F.AddMedia("role", "MaterialDPS")

F.AddMedia("role", "ElvUITank")
F.AddMedia("role", "ElvUIHealer")
F.AddMedia("role", "ElvUIDPS")

-- SVG, sharp at any size (Retail 12.1+), see F.SetRoleIcon
F.AddMedia("role", "VectorTank.svg")
F.AddMedia("role", "VectorHealer.svg")
F.AddMedia("role", "VectorDPS.svg")

F.AddMedia("texture", "EmptyTex")
F.AddMedia("texture", "GlowTex")
F.AddMedia("texture", "UnlockMode/LockBody")
F.AddMedia("texture", "UnlockMode/LockShackle")
F.AddMedia("texture", "UnlockMode/Ring")
F.AddMedia("texture", "UnlockMode/Glow")

-- UnitFrame Portraits: shape, ring, shadow and inner shade per style
for _, style in ipairs({ "Drop", "DropMirror", "Circle", "Square" }) do
	for _, part in ipairs({ "Mask", "Ring", "Shadow", "Inner" }) do
		F.AddMedia("texture", "Portraits/" .. style .. part)
	end
end

-- Fonts
F.AddMedia("font", "Expressway.ttf", I.Fonts.Primary, nil, westAndRUBits)
F.AddMedia("font", "NarrowHeavy.ttf", I.Fonts.Number, nil, westAndRUBits)
-- Profiles and preset codes saved with the old number font name keep working
F.AddMedia("font", "NarrowHeavy.ttf", I.Fonts.LegacyNumber, nil, westAndRUBits)
F.AddMedia("font", "Runescape.ttf", I.Fonts.Runescape, nil, westAndRUBits)
F.AddMedia("font", "Armory_Icons.ttf", I.Fonts.Icons, nil, allLocaleBits)

-- Backgrounds
F.AddMedia("armory", "BG1")
F.AddMedia("armory", "BG2")
F.AddMedia("armory", "BG3")

-- Class Armory Backgrounds
F.AddMedia("armory", "MERATHILISUI-DEATHKNIGHT")
F.AddMedia("armory", "MERATHILISUI-DEMONHUNTER")
F.AddMedia("armory", "MERATHILISUI-DRUID")
F.AddMedia("armory", "MERATHILISUI-EVOKER")
F.AddMedia("armory", "MERATHILISUI-HUNTER")
F.AddMedia("armory", "MERATHILISUI-MAGE")
F.AddMedia("armory", "MERATHILISUI-MONK")
F.AddMedia("armory", "MERATHILISUI-PALADIN")
F.AddMedia("armory", "MERATHILISUI-PRIEST")
F.AddMedia("armory", "MERATHILISUI-ROGUE")
F.AddMedia("armory", "MERATHILISUI-SHAMAN")
F.AddMedia("armory", "MERATHILISUI-WARLOCK")
F.AddMedia("armory", "MERATHILISUI-WARRIOR")
-- Border

-- Statusbars
F.AddMedia("texture", "Empty", "- Empty", "statusbar")
F.AddMedia("texture", "Clean", "- Clean", "statusbar")
F.AddMedia("texture", "Lyn", "Lyn", "statusbar")
F.AddMedia("texture", "SkullflowerLight", "SkullflowerLight", "statusbar")
F.AddMedia("texture", "Duffed", "Duffed", "statusbar")
F.AddMedia("texture", "RenAscension", "RenAscension", "statusbar")
F.AddMedia("texture", "RenAscensionL", "RenAscensionL", "statusbar")
F.AddMedia("texture", "Line4pixel", "4Pixel", "statusbar")
F.AddMedia("texture", "Asphyxia", "Asphyxia", "statusbar")
F.AddMedia("texture", "MER_Stripes", "MER_Stripes", "statusbar")
F.AddMedia("texture", "WorldState-Score", "WorldStateScore", "statusbar")
F.AddMedia("texture", "MER_Middle", "- MER Mid", "statusbar")
F.AddMedia("texture", "MER_Left", "- MER Left", "statusbar")
F.AddMedia("texture", "MER_Right", "- MER Right", "statusbar")

-- Sounds
LSM:Register("sound", "OnePlus Light", [[Interface\AddOns\ElvUI_MerathilisUI\Media\Sounds\OnePlusLight.ogg]])
LSM:Register("sound", "OnePlus Surprise", [[Interface\AddOns\ElvUI_MerathilisUI\Media\Sounds\OnePlusSurprise.ogg]])

-- Custom Textures
E.media.roleIcons = [[Interface\AddOns\ElvUI_MerathilisUI\Media\Textures\UI-LFG-ICON-ROLES]]
E.media.checked = [[Interface\AddOns\ElvUI_MerathilisUI\Media\Textures\checked]]

---Role icon texture coordinates system
---Provides texture coordinates for LFG role icons
do
	---Get texture coordinates for role icons
	---@param role "TANK"|"HEALER"|"DPS"|"DAMAGER"|"LEADER"|"READY"|"PENDING"|"REFUSE" The role identifier
	---@return number left Left texture coordinate
	---@return number right Right texture coordinate
	---@return number top Top texture coordinate
	---@return number bottom Bottom texture coordinate
	function F.GetRoleTexCoord(role)
		if role == "TANK" then
			return 0.32 / 9.03, 2.04 / 9.03, 2.65 / 9.03, 4.3 / 9.03
		elseif role == "DPS" or role == "DAMAGER" then
			return 2.68 / 9.03, 4.4 / 9.03, 2.65 / 9.03, 4.34 / 9.03
		elseif role == "HEALER" then
			return 2.68 / 9.03, 4.4 / 9.03, 0.28 / 9.03, 1.98 / 9.03
		elseif role == "LEADER" then
			return 0.32 / 9.03, 2.04 / 9.03, 0.28 / 9.03, 1.98 / 9.03
		elseif role == "READY" then
			return 5.1 / 9.03, 6.76 / 9.03, 0.28 / 9.03, 1.98 / 9.03
		elseif role == "PENDING" then
			return 5.1 / 9.03, 6.76 / 9.03, 2.65 / 9.03, 4.34 / 9.03
		elseif role == "REFUSE" then
			return 2.68 / 9.03, 4.4 / 9.03, 5.02 / 9.03, 6.7 / 9.03
		end
		return 0, 1, 0, 1
	end

	F.AddMedia("texture", "UI-LFG-ICON-ROLES", "ROLES")
end

do
	local raceAtlasMap = {
		["Human"] = {
			["Male"] = "raceicon128-human-male",
			["Female"] = "raceicon128-human-female",
		},
		["Orc"] = {
			["Male"] = "raceicon128-orc-male",
			["Female"] = "raceicon128-orc-female",
		},
		["Dwarf"] = {
			["Male"] = "raceicon128-dwarf-male",
			["Female"] = "raceicon128-dwarf-female",
		},
		["NightElf"] = {
			["Male"] = "raceicon128-nightelf-male",
			["Female"] = "raceicon128-nightelf-female",
		},
		["Scourge"] = {
			["Male"] = "raceicon128-undead-male",
			["Female"] = "raceicon128-undead-female",
		},
		["Tauren"] = {
			["Male"] = "raceicon128-tauren-male",
			["Female"] = "raceicon128-tauren-female",
		},
		["Gnome"] = {
			["Male"] = "raceicon128-gnome-male",
			["Female"] = "raceicon128-gnome-female",
		},
		["Troll"] = {
			["Male"] = "raceicon128-troll-male",
			["Female"] = "raceicon128-troll-female",
		},
		["Goblin"] = {
			["Male"] = "raceicon128-goblin-male",
			["Female"] = "raceicon128-goblin-female",
		},
		["BloodElf"] = {
			["Male"] = "raceicon128-bloodelf-male",
			["Female"] = "raceicon128-bloodelf-female",
		},
		["Draenei"] = {
			["Male"] = "raceicon128-draenei-male",
			["Female"] = "raceicon128-draenei-female",
		},
		["Worgen"] = {
			["Male"] = "raceicon128-worgen-male",
			["Female"] = "raceicon128-worgen-female",
		},
		["Pandaren"] = {
			["Male"] = "raceicon128-pandaren-male",
			["Female"] = "raceicon128-pandaren-female",
		},
		["Nightborne"] = {
			["Male"] = "raceicon128-nightborne-male",
			["Female"] = "raceicon128-nightborne-female",
		},
		["HighmountainTauren"] = {
			["Male"] = "raceicon128-highmountain-male",
			["Female"] = "raceicon128-highmountain-female",
		},
		["VoidElf"] = {
			["Male"] = "raceicon128-voidelf-male",
			["Female"] = "raceicon128-voidelf-female",
		},
		["LightforgedDraenei"] = {
			["Male"] = "raceicon128-lightforged-male",
			["Female"] = "raceicon128-lightforged-female",
		},
		["ZandalariTroll"] = {
			["Male"] = "raceicon128-zandalari-male",
			["Female"] = "raceicon128-zandalari-female",
		},
		["KulTiran"] = {
			["Male"] = "raceicon128-kultiran-male",
			["Female"] = "raceicon128-kultiran-female",
		},
		["DarkIronDwarf"] = {
			["Male"] = "raceicon128-darkirondwarf-male",
			["Female"] = "raceicon128-darkirondwarf-female",
		},
		["Vulpera"] = {
			["Male"] = "raceicon128-vulpera-male",
			["Female"] = "raceicon128-vulpera-female",
		},
		["MagharOrc"] = {
			["Male"] = "raceicon128-magharorc-male",
			["Female"] = "raceicon128-magharorc-female",
		},
		["Mechagnome"] = {
			["Male"] = "raceicon128-mechagnome-male",
			["Female"] = "raceicon128-mechagnome-female",
		},
		["Dracthyr"] = {
			["Male"] = "raceicon128-dracthyr-male",
			["Female"] = "raceicon128-dracthyr-female",
		},
		["EarthenDwarf"] = {
			["Male"] = "raceicon128-earthen-male",
			["Female"] = "raceicon128-earthen-female",
		},
	}

	function F.GetRaceAtlasString(englishRace, gender, height, width)
		local englishGender = gender == 2 and "Male" or gender == 3 and "Female"
		if not englishGender or not englishRace or not raceAtlasMap[englishRace] then
			return
		end
		return format("|A:%s:%d:%d|a", raceAtlasMap[englishRace][englishGender], height or 16, width or 16)
	end
end
