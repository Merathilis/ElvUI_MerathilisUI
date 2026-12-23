local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)

local pairs = pairs

I.General = {
	MediaPath = "Interface\\AddOns\\ElvUI_MerathilisUI\\Media\\",
	DefaultFont = "Expressway",
}

I.Fonts = {
	Primary = "Expressway",
	Number = "MER Narrow Heavy",
	-- Name of the number font before it was replaced, still registered for old profiles
	LegacyNumber = "GothamNarrow-Black",
	Runescape = "Runescape",
	Icons = "Icons",
}

I.Textures = {
	Primary = "ElvUI Norm1",
}

I.Colors = {
	-- Shared accent color for MerathilisUI-only option widgets (keep in sync with F.cOption's "teal" hex: #00c0fa)
	Accent = { r = 0x00 / 255, g = 0xc0 / 255, b = 0xfa / 255 },
}

I.MaxLevelTable = {
	["Mainline"] = 90,
	["Forever"] = 60,
}

I.MediaKeys = {
	font = "Fonts",
	texture = "Textures",
	icon = "Icons",
	role = "RoleIcons",
	logo = "Logos",
	armory = "Armory",
}

I.MediaPaths = {
	font = [[Interface\AddOns\ElvUI_MerathilisUI\Media\Fonts\]],
	texture = [[Interface\AddOns\ElvUI_MerathilisUI\Media\Textures\]],
	icon = [[Interface\AddOns\ElvUI_MerathilisUI\Media\Icons\]],
	role = [[Interface\AddOns\ElvUI_MerathilisUI\Media\Textures\RoleIcons\]],
	logo = [[Interface\AddOns\ElvUI_MerathilisUI\Media\Logos\]],
	armory = [[Interface\AddOns\ElvUI_MerathilisUI\Media\Backgrounds\Armory\]],
}

-- Inside Media/Core.lua
I.Media = {
	Fonts = {},
	Textures = {},
	Icons = {},
	RoleIcons = {},
	Logos = {},
	Armory = {},
}

-- Role icon theme -> media name prefix (<prefix>Tank, <prefix>Healer, <prefix>DPS)
I.Icons = {
	Role = {},
}

for theme, prefix in pairs({
	MERATHILISUI = "White",
	MATERIAL = "Material",
	SUNUI = "SunUI",
	SVUI = "SVUI",
	GLOW = "Glow",
	CUSTOM = "Custom",
	GRAVED = "Graved",
	ElvUI = "ElvUI",
	VECTOR = "Vector",
}) do
	I.Icons.Role[theme] = {
		TANK = prefix .. "Tank",
		HEALER = prefix .. "Healer",
		DAMAGER = prefix .. "DPS",
	}
end

I.ProfileNames = {
	["Default"] = MER.Title,
	["Development"] = MER.Title .. "Dev",
}

-- AddOns with a MerathilisUI profile: addon, label, MER_Profiles method that applies it
-- Optional: desc replaces the default tooltip in the options, isNew adds the NEW sign there
-- Shared by the installer's AddOn page and Profiles > AddOns in the options
I.AddOnProfiles = {
	{ "BigWigs", "BigWigs", "ApplyBigWigsProfile" },
	{ "Capping", "Capping", "ApplyCappingProfile" },
	{ "Details", "Details", "ApplyDetailsProfile" },
	{ "ls_Toasts", "ls_Toasts", "ApplyLSProfile" },
	{
		"HandyNotes_MapNotes",
		"MapNotes",
		"ApplyMapNotesProfile",
		desc = L["Turns off MapNotes' own world map interface, so the normal world map stays. All other settings of your current MapNotes profile are kept."],
		isNew = true,
	},
	{ "PermoksAccountManager", "PermoksAccountManager", "ApplyPermoksAccountManagerProfile" },
	{ "SkironCooldownManager", "SkironCooldownManager", "ApplySkironCooldownManagerProfile" },
	{ "TomTom", "TomTom", "ApplyTomTomProfile" },
	{
		"ElvUI_mMediaTag",
		"|CFF0294FFm|r|CFFBD26E5Media|r|CFFFF005DTag|r |CFF404040&|r  |CFFFF9D00Tools|r",
		"ApplymMediaTagProfile",
	},
	{
		"ElvUI_WindTools",
		"|cff1784d1ElvUI|r |cff5385edW|r|cff5094eai|r|cff4da4e7n|r|cff4ab4e4d|r|cff47c0e1T|r|cff44cbdfo|r|cff41d7ddo|r|cff41d7ddl|r|cff41d7dds|r",
		"ApplyWindToolsProfile",
	},
}

-- Requirements per feature, checked by MER:HasRequirements (Core/Requirements.lua)
I.Requirements = {
	["GradientMode"] = {},
	["ActionBars"] = {
		I.Enum.Requirements.ELVUI_ACTIONBARS_ENABLED,
	},
	["VehicleBar"] = {
		I.Enum.Requirements.ELVUI_ACTIONBARS_ENABLED,
	},
	["UnitFrames"] = {
		I.Enum.Requirements.ELVUI_UNITFRAMES_ENABLED,
	},
	["NamePlates"] = {
		I.Enum.Requirements.ELVUI_NAMEPLATES_ENABLED,
	},
	["Chat"] = {
		I.Enum.Requirements.ELVUI_CHAT_ENABLED,
	},
	["Minimap"] = {
		I.Enum.Requirements.ELVUI_MINIMAP_ENABLED,
	},
	-- Both bag features hook into ElvUI's bag frames
	["Bags"] = {
		I.Enum.Requirements.ELVUI_BAGS_ENABLED,
	},
	["Auras"] = {
		I.Enum.Requirements.ELVUI_BUFFS_ENABLED,
	},
	["AdditionalScaling"] = {
		I.Enum.Requirements.ELTRUISM_DISABLED,
	},
	-- BenikUI replaces ElvUI's AFK screen as well
	["AFK"] = {
		I.Enum.Requirements.BENIKUI_DISABLED,
	},
	["GameMenu"] = {},
	["RaidInfoFrame"] = {},
}

I.GradientMode = {
	["BackupMultiplier"] = 0.65,

	["Textures"] = {
		["Left"] = "- MER Mid",
		["Right"] = "- MER Right",
		["Mid"] = "- MER Mid",
	},

	["Layouts"] = {
		[I.Enum.Layouts.HORIZONTAL] = {
			["Left"] = {
				["player"] = true,
				["pet"] = true,
				["tank"] = true,
				["tanktarget"] = true,
				["assist"] = true,
				["assisttarget"] = true,
			},

			["Right"] = {
				["target"] = true,
				["targettarget"] = true,
				["arena"] = true,
				["boss"] = true,
				["focus"] = true,
			},
		},

		[I.Enum.Layouts.VERTICAL] = {
			["Left"] = {
				["player"] = true,
				["pet"] = true,
				["party"] = true,
				["raid1"] = true,
				["raid2"] = true,
				["raid3"] = true,
				["tank"] = true,
				["tanktarget"] = true,
				["assist"] = true,
				["assisttarget"] = true,
			},

			["Right"] = {
				["target"] = true,
				["targettarget"] = true,
				["arena"] = true,
				["boss"] = true,
				["focus"] = true,
			},
		},
	},
}

I.Values = {
	positionValues = {
		TOPLEFT = "TOPLEFT",
		LEFT = "LEFT",
		BOTTOMLEFT = "BOTTOMLEFT",
		RIGHT = "RIGHT",
		TOPRIGHT = "TOPRIGHT",
		BOTTOMRIGHT = "BOTTOMRIGHT",
		CENTER = "CENTER",
		TOP = "TOP",
		BOTTOM = "BOTTOM",
	},
}
