local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)

G.core = {
	changlogPopup = true,
	loginMsg = true,
	compatibilityCheck = true,
	compatibilityKept = {}, -- [check key] = true, shared features the user keeps on for both
	autoCopyPrivateProfile = {
		enable = false,
		copyFrom = nil,
		initializedCharacters = {},
	},
}

G.addonManager = {
	enable = false,
	extendedSearch = true,
	extendedTooltip = true, -- colored dependencies, optional ones, required by, author
	enableDependencies = true, -- turning an addon on also turns on what it needs
	warnDependents = true, -- turning off an addon others need asks about those
	showVersion = true, -- version behind the title in the list
	lockWarning = true, -- locked addons found off at login are turned on again, with a reload popup
	-- bisect: state of a running search for a faulty addon, kept between its reloads
	profilePanel = true, -- profile panel next to the addon list is open
	-- width, height: size of the addon list after a resize, unset is Blizzard's size
	-- [addon] = true, false keeps a default lock off
	locked = {
		ElvUI = true,
		ElvUI_Libraries = true,
		ElvUI_Options = true,
		ElvUI_MerathilisUI = true,
		ElvUI_MerathilisUI_Options = true,
	},
	profiles = {}, -- [name] = { [addon] = true }
	instanceProfiles = {}, -- [IsInInstance type] = profile name
}

G.bags = {
	offline = {
		enable = false,
		tooltip = false,
		tooltipScope = "ALL", -- ALL, CONNECTED
		tooltipOwnFaction = false,
		currencies = false, -- Retail: currency tooltips list every character's amount
	},
	autoGold = {
		enable = false,
		amount = nil, -- gold to keep on hand, unset moves nothing
		chat = true,
	},
}

G.skins = {
	bigWigsLFGTimer = {}, -- [BigWigs profile] = true, got our look for the BigWigs LFG timer once
}

G.keybindProfiles = {
	enable = false,
	applyAs = "CHARACTER", -- CHARACTER: character specific bindings, CURRENT: the set the character uses now
	autoApply = true, -- a character that never got a profile gets the one of its class at login
	askBeforeApply = true,
	skipCharacterSpecific = true, -- characters that already have character specific bindings are left alone
	profiles = {}, -- [name] = { bindings = { [command] = { keys } }, count, class, source, client, saved }
	classProfiles = {}, -- [class file or "ALL"] = profile name
}

-- Settings History: the history itself is in its own saved variable, MER_SettingsHistoryDB
G.settingsHistory = {
	enable = false,
	maxEntries = 50,
	recordGlobal = true, -- account wide settings (E.global) too
	onOptionsClose = true, -- checkpoint when ElvUI's options window closes
	onLoadingScreen = true, -- checkpoint at loading screens, reloads and logouts
	ignored = {}, -- { scope, path = { keys } } left out of the history
}

G.actionBarLayouts = {
	enable = false,
	clearEmpty = true, -- applying a layout empties the slots that are empty in it
	profiles = {}, -- [name] = { actions = { [slot] = action }, count, class, specID, source, client, saved }
}

G.mail = {
	templates = {},
	quickAttachRecipients = {},
}

G.mediaPlayer = {
	restoreMusic = false, -- game music was switched off for a track, switch it back on at the next login
}

G.auctionFavorites = {
	enable = true,
	list = {}, -- ["itemID:itemLevel:itemSuffix:speciesID"] = true, favorites of the whole account
	removed = {}, -- [key] = time of the removal, taken off the other characters as well
	presets = {
		enable = false, -- current season's consumables as favorites
		categories = {
			flasks = true,
			potions = true,
			gems = true,
			weaponOils = true,
		},
		added = {}, -- [key] = true, favorites the presets added
	},
}

G.groupFinder = {
	applications = {}, -- Mythic+ application counts of the whole account
}

G.hearthstones = {
	enable = false, -- other characters' hearthstones in the M+ Portals flyout
	favorites = false, -- random hearthstone toy only among the Toy Box favorites
	chars = {}, -- [GUID] = { name, realm, class, bind, readyAt }
}

G.playerAliases = {
	enable = false,
	list = {}, -- ["Name-Realm"] = alias, realm without spaces and dashes
}

G.chat = {
	communityHidden = {}, -- [clubId] = true: left out of the chat sidebar's Communities count
}

G.fishing = {
	savedSound = nil, -- [CVar] = value from before a Fishing Helper session, restored at its end
}

G.colorPicker = {
	recent = {}, -- last confirmed colors of the options color picker
	favorites = {},
}

G.developer = {
	logLevel = 2,
	channels = {},
}
