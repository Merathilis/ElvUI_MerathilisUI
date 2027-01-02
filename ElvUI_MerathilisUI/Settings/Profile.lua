local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)

local _G = _G

P.core = {
	installed = nil,
	lastLayoutVersion = nil,
}

P.installer = {
	layout = I.Enum.Layouts.VERTICAL,
}

P.general = {
	splashScreen = true,
	AFK = true,
	fontScale = 0,

	fontOverride = {
		[I.Fonts.Primary] = "DEFAULT",
		[I.Fonts.Number] = "DEFAULT",
	},

	fontStyleOverride = {
		[I.Fonts.Primary] = "DEFAULT",
		[I.Fonts.Number] = "DEFAULT",
	},
}

P.gameMenu = {
	enable = true,
	bgColor = F.Table.HexToRGB("#00000080"),
	showCollections = true,
	showWeeklyDevles = true,
	showMythicKey = true,
	showMythicScore = true,
	mythicHistoryLimit = 4,
	showRandomPets = true,
	showGreatVault = true,
	showClock = true,
	animations = true,
}

P.datatexts = {
	durabilityIlevel = {
		mount = 460,
		combatTimer = true,
		icon = true,
		whiteText = true,
		whiteIcon = true,
		colored = {
			enable = false,
			a = { value = 50, color = { r = 0.93, g = 0.61, b = 0.02, hex = "|cffed9c07" } },
			b = { value = 20, color = { r = 1, g = 0.011, b = 0.24, hex = "|cffff033e" } },
		},
	},
	datatextcolors = {
		colorhc = {
			b = 0.86,
			g = 0.43,
			hex = "|cff0070dd",
			r = 0,
		},
		colormyth = {
			b = 0.93,
			g = 0.20,
			hex = "|cffa334ee",
			r = 0.63,
		},
		colormythplus = {
			b = 0.24,
			hex = "|cffff033e",
			g = 0.011,
			r = 1,
		},
		colornhc = {
			b = 0,
			g = 1,
			hex = "|cff1eff00",
			r = 0.11,
		},
		colorother = {
			b = 1,
			g = 1,
			hex = "|cffffffff",
			r = 1,
		},
		colortitle = {
			b = 0,
			g = 0.78,
			hex = "|cffffc800",
			r = 1,
		},
		colortip = {
			b = 0.58,
			g = 0.58,
			hex = "|cff969696",
			r = 0.58,
		},
	},
}

P.themes = {
	gradientMode = {
		enable = true, -- Enabled by default

		textures = {
			health = I.Textures.Primary,
			power = I.Textures.Primary,
			cast = I.Textures.Primary,
		},

		backgroundMultiplier = 0.35,

		fadeDirection = {
			player = I.Enum.GradientMode.Direction.LEFT,
			pet = I.Enum.GradientMode.Direction.LEFT,
			party = I.Enum.GradientMode.Direction.LEFT,
			raid1 = I.Enum.GradientMode.Direction.LEFT,
			raid2 = I.Enum.GradientMode.Direction.LEFT,
			raid3 = I.Enum.GradientMode.Direction.LEFT,
			tank = I.Enum.GradientMode.Direction.LEFT,
			assist = I.Enum.GradientMode.Direction.LEFT,

			assisttarget = I.Enum.GradientMode.Direction.RIGHT,
			tanktarget = I.Enum.GradientMode.Direction.RIGHT,
			target = I.Enum.GradientMode.Direction.LEFT,
			targettarget = I.Enum.GradientMode.Direction.LEFT,
			arena = I.Enum.GradientMode.Direction.RIGHT,
			boss = I.Enum.GradientMode.Direction.LEFT,
			focus = I.Enum.GradientMode.Direction.LEFT,
		},

		saturationBoost = {
			enable = false,
			shiftLight = 0.7,
			shiftSat = 1,
			normalLight = 1.3,
			normalSat = 0.9,
		},

		reactionColorMap = {
			[I.Enum.GradientMode.Color.NORMAL] = { -- RIGHT
				BAD = F.Table.HexToRGB("#d94040"), -- enemy
				NEUTRAL = F.Table.HexToRGB("#dec24a"), -- neutral
				GOOD = F.Table.HexToRGB("#85d92b"), -- friendly
			},
			[I.Enum.GradientMode.Color.SHIFT] = { -- LEFT
				BAD = F.Table.HexToRGB("#c72121"), -- enemy
				NEUTRAL = F.Table.HexToRGB("#cf9145"), -- neutral
				GOOD = F.Table.HexToRGB("#2f9706"), -- friendly
			},
		},

		castColorMap = {
			[I.Enum.GradientMode.Color.NORMAL] = { -- RIGHT
				DEFAULT = F.Table.HexToRGB("#ffbf00"), -- cast def.
				NOINTERRUPT = F.Table.HexToRGB("#8f8c8c"), -- cast non.
				INTERRUPTED = F.Table.HexToRGB("#d94040"), -- cast was stopped
			},
			[I.Enum.GradientMode.Color.SHIFT] = { -- LEFT
				DEFAULT = F.Table.HexToRGB("#ffad00"), -- cast def.
				NOINTERRUPT = F.Table.HexToRGB("#737070"), -- cast non.
				INTERRUPTED = F.Table.HexToRGB("#991f1f"), -- cast was stopped
			},
		},

		powerColorMap = {
			[I.Enum.GradientMode.Color.SHIFT] = { -- LEFT
				ALT_POWER = F.Table.HexToRGB("#264ad1"), -- swap alt
				MANA = F.Table.HexToRGB("#0040b3"), -- mana
				RAGE = F.Table.HexToRGB("#cf1717"), -- rage
				FOCUS = F.Table.HexToRGB("#cf591f"), -- focus
				ENERGY = F.Table.HexToRGB("#d9721a"), -- energy
				RUNIC_POWER = F.Table.HexToRGB("#009cff"), -- runic
				PAIN = F.Table.HexToRGB("#cccccc"), -- pain
				FURY = F.Table.HexToRGB("#c414b5"), -- fury
				LUNAR_POWER = F.Table.HexToRGB("#9e4fe8"), -- astral
				INSANITY = F.Table.HexToRGB("#850ab0"), -- insanity
				MAELSTROM = F.Table.HexToRGB("#0073ff"), -- maelstrom
			},

			[I.Enum.GradientMode.Color.NORMAL] = { -- RIGHT
				ALT_POWER = F.Table.HexToRGB("#2175d4"), -- swap alt
				MANA = F.Table.HexToRGB("#35a4ff"), -- mana
				RAGE = F.Table.HexToRGB("#ed3333"), -- rage
				FOCUS = F.Table.HexToRGB("#db753b"), -- focus
				ENERGY = F.Table.HexToRGB("#ffe169"), -- energy
				RUNIC_POWER = F.Table.HexToRGB("#1cd6ff"), -- runic
				PAIN = F.Table.HexToRGB("#f5f5f5"), -- pain
				FURY = F.Table.HexToRGB("#e81ff5"), -- fury
				LUNAR_POWER = F.Table.HexToRGB("#9c54ff"), -- astral
				INSANITY = F.Table.HexToRGB("#9629bd"), -- insanity
				MAELSTROM = F.Table.HexToRGB("#0096ff"), -- maelstrom
			},
		},

		specialColorMap = {
			[I.Enum.GradientMode.Color.NORMAL] = { -- RIGHT
				DISCONNECTED = F.Table.HexToRGB("#ff6b59"), -- disconnect
				TAPPED = F.Table.HexToRGB("#a3a6b0"), -- tapped
				DEAD = F.Table.HexToRGB("#cd001c"), -- dead
			},
			[I.Enum.GradientMode.Color.SHIFT] = { -- LEFT
				DISCONNECTED = F.Table.HexToRGB("#e85747"), -- disconnect
				TAPPED = F.Table.HexToRGB("#7d828f"), -- tapped
				DEAD = F.Table.HexToRGB("#61000e"), -- dead
			},
		},

		classColorMap = {
			[I.Enum.GradientMode.Color.SHIFT] = { -- LEFT
				DEATHKNIGHT = F.Table.HexToRGB("#ba1c2b"),
				DEMONHUNTER = F.Table.HexToRGB("#b3008a"),
				DRUID = F.Table.HexToRGB("#ff5e0a"),
				EVOKER = F.Table.HexToRGB("#2c7e6c"),
				HUNTER = F.Table.HexToRGB("#99cc54"),
				MAGE = F.Table.HexToRGB("#0599cf"),
				MONK = F.Table.HexToRGB("#05bf73"),
				PALADIN = F.Table.HexToRGB("#d9548f"),
				PRIEST = F.Table.HexToRGB("#d1d1d1"),
				ROGUE = F.Table.HexToRGB("#ffb759"),
				SHAMAN = F.Table.HexToRGB("#0061bf"),
				WARLOCK = F.Table.HexToRGB("#634aad"),
				WARRIOR = F.Table.HexToRGB("#c78c4a"),
			},
			[I.Enum.GradientMode.Color.NORMAL] = { -- RIGHT
				DEATHKNIGHT = F.Table.HexToRGB("#f52652"),
				DEMONHUNTER = F.Table.HexToRGB("#ba00f5"),
				DRUID = F.Table.HexToRGB("#ff7d0a"),
				EVOKER = F.Table.HexToRGB("#44c5aa"),
				HUNTER = F.Table.HexToRGB("#abed4f"),
				MAGE = F.Table.HexToRGB("#33c7fc"),
				MONK = F.Table.HexToRGB("#00ff96"),
				PALADIN = F.Table.HexToRGB("#f58cba"),
				PRIEST = F.Table.HexToRGB("#ffffff"),
				ROGUE = F.Table.HexToRGB("#fff368"),
				SHAMAN = F.Table.HexToRGB("#0a7ded"),
				WARLOCK = F.Table.HexToRGB("#8561ed"),
				WARRIOR = F.Table.HexToRGB("#e0a361"),
			},
		},
	},
}

P.style = {
	enable = true,
}

P.bags = {
	equipmentManager = {
		enable = true,
		size = 14,
		point = "TOPRIGHT",
		xOffset = -1,
		yOffset = -1,
		icon = "EQUIPLOCK",
		customTexture = "",
		color = {
			r = 1,
			g = 0.82,
			b = 0,
			a = 1,
		},
	},
	categorizedBags = {
		enable = true,
		itemSize = 36,
		itemSpacingH = 4,
		itemSpacingV = 4,
		headerHeight = 22,
		sidebarRowHeight = 24,
		sectionSpacing = 14,
		sidebarWidth = 170,
		width = 600,
		height = 600,
		showPinned = true,
		showRecent = true,
		clearRecentOnClose = false,
		recentLimit = 20,
		recentNewOnly = false,
		openWithCharacter = false,
		quickActions = false,
		hideEmptyCategories = true,
		showKeyring = true,
		mergeDuplicates = true,
		keepLayout = false,
		autoSize = false,
		autoSizeItemsOnly = false,
		anchorToCorner = true,
		bagsCorner = "NEAREST",
		bankCorner = "NEAREST",
		nestByExpansion = true,
		nestByEquipmentSet = true,
		equipmentSetSections = false,
		alternatingRowBackground = true,
		viewMode = "CATEGORY",
		sidebarCollapsed = false,
		bankViewMode = "BANK_ALL",
		bankSidebarWidth = 170,
		bankSidebarCollapsed = false,
		bankWidth = 600,
		bankHeight = 600,
		categoryOrder = {},
		currencyOrder = {},
		currenciesByChar = {},
		itemOrder = {},
		userCategories = {},
		itemAssignments = {},
		pinnedItemsByChar = {},
		itemCountFont = {
			name = I.Fonts.Primary,
			size = 12,
			style = "OUTLINE",
			position = "BOTTOMRIGHT",
		},
		headerFont = {
			name = I.Fonts.Primary,
			size = 12,
			style = "OUTLINE",
		},
		subHeaderFont = {
			name = I.Fonts.Primary,
			size = 10,
			style = "OUTLINE",
		},
		itemLevel = {
			enable = true,
			font = {
				name = I.Fonts.Primary,
				size = 10,
				style = "SHADOWOUTLINE",
				position = "TOPLEFT",
			},
		},
		itemInfo = {
			enable = true,
			font = {
				name = I.Fonts.Primary,
				size = 10,
				style = "OUTLINE",
				position = "BOTTOM",
			},
		},
		setName = {
			enable = false,
			font = {
				name = I.Fonts.Primary,
				size = 9,
				style = "OUTLINE",
				position = "BOTTOM",
			},
		},
		spinner = {
			enable = true,
			size = 48,
			color = { r = 1, g = 0.82, b = 0, a = 1 },
		},
		effects = {
			fade = true,
			fadeDuration = 0.15,
			newItemGlow = true,
			hoverClassColor = true,
			hoverColor = { r = 1, g = 1, b = 1 },
			placeholderAlpha = 0.4,
			warboundMarker = true,
			desaturateJunk = false,
			unusableTint = true,
			itemContextDim = true,
			panelContextDim = true,
			pinMarker = true,
			-- Reagent Bag Icon style (module.REAGENT_BADGE_STYLES), "NONE" = off
			reagentBadge = "NONE",
			subHeaderIcons = true,
			newItemBadge = true,
			dropTargetHighlight = true,
			customBackground = false,
			backgroundAlpha = 0.8,
		},
		collapsedSections = {},
		-- "GRID" | "LIST" | "COMPACT", per window
		displayMode = "GRID",
		bankDisplayMode = "GRID",
		-- Column list, widths and sort live in here too once changed; they
		-- have no defaults on purpose (AceDB would fill removed array entries
		-- back in from a default list).
		list = {
			rowHeight = 22,
			fontSize = 11,
			stripes = true,
			sectionValue = false,
		},
		junkMarker = {
			enable = false,
			autoSell = false,
			sellSummary = true,
			sortByValue = false,
			showInRecent = true,
			separateSection = false,
			atTop = false,
			coinCorner = "TOPRIGHT",
		},
		junkExcluded = {},
	},
}

P.misc = {
	gmotd = true,
	wowheadlinks = true,
	tradeTabs = true,
	trainAll = true,
	queueTimer = true,
	paragonBar = true,
	paragonRewards = true,
	guildBest = true,
	autoCombatLog = {
		enable = false,
		raidFinder = false,
		raidNormal = true,
		raidHeroic = true,
		raidMythic = true,
		mythicDungeon = false,
		mythicPlus = true,
		advanced = true,
	},
	blockRequest = false,
	dialogKeys = {
		enable = false,
		key = "SPACE",
		numbers = true,
		popups = false,
		deathPopups = false,
		groupPopups = false,
		craft = false,
	},
	teleportPrompt = {
		enable = true,
	},
	groupJoinInfo = {
		enable = false,
		window = true,
		message = true,
		keystones = true, -- members whose keystone fits the dungeon of a Mythic+ group
		queues = true, -- dungeon finder, raid finder and PvP queues
		duration = 10, -- seconds the window stays, 0 = until clicked
	},
	queueStatus = {
		enable = false,
		animation = true, -- slide in and out when joining and leaving
	},
	fishing = {
		enable = false,
		easyCast = true,
		sound = true,
		timeout = 30,
	},
	bulkBuy = {
		enable = true,
	},
	lootConfirm = {
		enable = false,
		need = true,
		greed = true,
		transmog = true,
	},
	blockInvites = {
		enable = false,
		message = true, -- chat message with the name of the inviter
	},
	errorFilter = {
		enable = false,
		combatOnly = false, -- filter only in combat, out of combat every error shows
		resources = true,
		cooldown = true,
		target = false,
		range = false,
		state = false,
	},
	singingSockets = {
		enable = true,
	},
	raidInfo = {
		enable = true,
		position = "TOP,ElvUIParent,TOP,0,-70",
		size = 16,
		spacing = 4,
		padding = 6,
		backdropColor = { r = 0, g = 0, b = 0, a = 0.5 },
		hideInCombat = true,
	},
	groupFinder = {
		enable = true,
		leaver = true,
		missingRoles = true,
		nameColors = true,
		memberTooltip = true,
		memberIcons = true, -- spec / class icon before the names in the tooltip
		regionTags = true,
		regionFlags = false, -- the country flag instead of the region text
		groupNotes = true, -- the group's note in the row, after the play style
		filterExpression = "",
		applications = {
			enable = true,
			scope = "character",
		},
	},
	petFilterTab = true,
	copyMog = {
		enable = true,
		ShowHideVisual = true,
		ShowIllusion = true,
	},
	auctionEnhanced = true,
	auctionTotal = true,
}

P.armory = {
	enable = true,
	animations = true,
	animationsMult = 3.3333,

	background = {
		enable = false,
		alpha = 0.5,
		style = 2,
		class = true,
		hideControls = true,
	},
	-- Wide item page with the item names beside the slots (WideLayout.lua), Retail only
	wideLayout = {
		enable = false,
		extraWidth = 240,
		glowAlpha = 0.55,
		dividers = true,
		nameFont = {
			name = I.Fonts.Primary,
			size = 11,
			style = "SHADOWOUTLINE",
		},
	},
	model = {
		spotlight = true,
		spotlightAlpha = 0.3,
		shadow = true,
		shadowAlpha = 0.8,
		doubleClickReset = true,
	},
	lines = {
		enable = true,
		alpha = 0.85,
		height = 1,
	},
	stats = {
		showAvgItemLevel = false,
		itemLevelFormat = "%.2f",
		itemLevelFont = {
			name = I.Fonts.Primary,
			size = 20,
			style = "SHADOWOUTLINE",
			itemLevelFontColor = "DEFAULT", -- GRADIENT, VALUE, CUSTOM, DEFAULT
			color = {
				r = 1,
				g = 1,
				b = 1,
			},
		},
		headerFont = {
			name = I.Fonts.Primary,
			size = 14,
			style = "SHADOWOUTLINE",
			headerFontColor = "CLASS", -- GRADIENT, CLASS, CUSTOM
			color = {
				r = 1,
				g = 1,
				b = 1,
			},
		},
		labelFont = {
			name = I.Fonts.Primary,
			size = 11,
			style = "SHADOWOUTLINE",
			labelFontColor = "GRADIENT",
			color = {
				r = 1,
				g = 1,
				b = 1,
			},
			abbreviateLabels = true,
		},
		valueFont = {
			name = I.Fonts.Primary,
			size = 11,
			style = "SHADOWOUTLINE",
		},

		alternatingBackgroundEnabled = true, -- Enabled by default
		alternatingBackgroundAlpha = 0.75,
		highlightSlots = true,
		pickerButton = true,

		-- Stat order per category frame, saved by the stat picker
		order = {},

		-- Sets the mode for stats
		-- 0 (Hide), 1 (Smart/Blizzard), 2 (Always Show if not 0), 3 (Always Show)
		mode = {
			-- Attributes Category
			STRENGTH = {
				mode = 1,
			},
			AGILITY = {
				mode = 1,
			},
			INTELLECT = {
				mode = 1,
			},
			STAMINA = {
				mode = 1,
			},
			HEALTH = {
				mode = 0,
			},
			POWER = {
				mode = 0,
			},
			ARMOR = {
				mode = 0,
			},
			STAGGER = {
				mode = 0,
			},
			MANAREGEN = {
				mode = 0,
			},
			ENERGY_REGEN = {
				mode = 0,
			},
			RUNE_REGEN = {
				mode = 0,
			},
			FOCUS_REGEN = {
				mode = 0,
			},
			MOVESPEED = {
				mode = 1,
			},

			-- Enhancements Category
			ATTACK_DAMAGE = {
				mode = 0,
			},
			ATTACK_AP = {
				mode = 0,
			},
			ATTACK_ATTACKSPEED = {
				mode = 0,
			},
			SPELLPOWER = {
				mode = 0,
			},
			CRITCHANCE = {
				mode = 1,
			},
			HASTE = {
				mode = 1,
			},
			MASTERY = {
				mode = 1,
			},
			VERSATILITY = {
				mode = 1,
			},
			LIFESTEAL = {
				mode = 0,
			},
			AVOIDANCE = {
				mode = 0,
			},
			SPEED = {
				mode = 0,
			},
			DODGE = {
				mode = 0,
			},
			PARRY = {
				mode = 0,
			},
			BLOCK = {
				mode = 0,
			},
		},

		-- WoW Forever has its own stats (Classic categories), so the stat picker keeps
		-- their order and modes apart from Retail's: same stat ids, other defaults
		foreverOrder = {},
		foreverMode = {
			-- Attributes
			HEALTH = { mode = 0 },
			POWER = { mode = 0 },
			STRENGTH = { mode = 1 },
			AGILITY = { mode = 1 },
			STAMINA = { mode = 1 },
			INTELLECT = { mode = 1 },
			SPIRIT = { mode = 1 },
			MOVESPEED = { mode = 0 },

			-- Weapons
			MAINHAND_DAMAGE = { mode = 1 },
			OFFHAND_DAMAGE = { mode = 1 },
			RANGED_DAMAGE = { mode = 1 },
			ATTACK_AP = { mode = 1 },
			RANGED_ATTACK_AP = { mode = 1 },

			-- Modifiers
			HITCHANCE = { mode = 1 },
			CRITCHANCE = { mode = 1 },
			HASTE = { mode = 1 },
			EXPERTISE = { mode = 1 },
			ARMORPEN = { mode = 1 },
			SPELLPOWER = { mode = 1 },
			SPELLHEALING = { mode = 1 },
			SPELLPENETRATION = { mode = 1 },

			-- Defense
			DEFENSE = { mode = 1 },
			DODGE = { mode = 1 },
			PARRY = { mode = 1 },
			BLOCK = { mode = 1 },
			ARMOR = { mode = 1 },

			-- Resistances
			ARCANE_RESISTANCE = { mode = 2 },
			FIRE_RESISTANCE = { mode = 2 },
			FROST_RESISTANCE = { mode = 2 },
			NATURE_RESISTANCE = { mode = 2 },
			SHADOW_RESISTANCE = { mode = 2 },
		},
	},
	pageInfo = {
		itemLevelTextEnabled = true,
		iconsEnabled = true,
		itemStatsText = true, -- Forever only

		moveSockets = false,
		upgradeBarEnabled = true,
		upgradeTrackColor = true,
		upgradeTrackText = true,
		transmogIndicator = true, -- Retail only
		transmogIndicatorSize = 12,

		enchantTextEnabled = true,
		abbreviateEnchantText = true,
		useEnchantClassColor = false,
		missingEnchantText = true,
		missingSocketText = true,

		itemQualityGradientEnabled = true,
		itemQualityGradientWidth = 65,
		itemQualityGradientHeight = 3,
		itemQualityGradientStartAlpha = 1,
		itemQualityGradientEndAlpha = 0,

		iLvLFont = {
			name = I.Fonts.Primary,
			size = 12,
			style = "SHADOWOUTLINE",
		},

		enchantFont = {
			name = I.Fonts.Primary,
			size = 11,
			style = "SHADOWOUTLINE",
		},
	},

	nameText = {
		name = I.Fonts.Primary,
		size = 16,
		style = "SHADOWOUTLINE",
		fontColor = "CLASS", -- CLASS, CUSTOM, GRADIENT
		color = {
			r = 1,
			g = 1,
			b = 1,
		},
		offsetX = 0,
		offsetY = 0,
	},

	titleText = {
		name = I.Fonts.Primary,
		size = 10,
		style = "SHADOWOUTLINE",
		fontColor = "CUSTOM", -- CUSTOM, GRADIENT
		color = {
			r = 1,
			g = 1,
			b = 1,
		},
		offsetX = 5,
		offsetY = -2,
	},

	levelTitleText = {
		name = I.Fonts.Primary,
		size = 14,
		style = "SHADOWOUTLINE",
		offsetX = 0,
		offsetY = -1,
		short = true,
	},

	levelText = {
		name = I.Fonts.Primary,
		size = 16,
		style = "SHADOWOUTLINE",
		offsetX = 0,
		offsetY = -1,
	},

	specIcon = {
		name = I.Fonts.Icons,
		size = 18,
		style = "SHADOWOUTLINE",
		fontColor = "CLASS", -- CLASS, CUSTOM
		color = {
			r = 1,
			g = 1,
			b = 1,
		},
	},

	classText = {
		name = I.Fonts.Primary,
		size = 14,
		style = "SHADOWOUTLINE",
		fontColor = "CLASS", -- CLASS, CUSTOM
		color = {
			r = 1,
			g = 1,
			b = 1,
		},
		offsetX = 0,
		offsetY = -2,
	},

	icons = {
		[0] = F.String.ConvertGlyph(59712), -- Unknown

		[I.Specs.DeathKnight.Blood] = F.String.ConvertGlyph(59648),
		[I.Specs.DeathKnight.Frost] = F.String.ConvertGlyph(59649),
		[I.Specs.DeathKnight.Unholy] = F.String.ConvertGlyph(59650),

		[I.Specs.DemonHunter.Havoc] = F.String.ConvertGlyph(59651),
		[I.Specs.DemonHunter.Vengeance] = F.String.ConvertGlyph(59652),
		[I.Specs.DemonHunter.Devourer] = F.String.ConvertGlyph(59651),

		[I.Specs.Druid.Balance] = F.String.ConvertGlyph(59653),
		[I.Specs.Druid.Feral] = F.String.ConvertGlyph(59654),
		[I.Specs.Druid.Guardian] = F.String.ConvertGlyph(59655),
		[I.Specs.Druid.Restoration] = F.String.ConvertGlyph(59656),

		[I.Specs.Evoker.Devastation] = F.String.ConvertGlyph(59725),
		[I.Specs.Evoker.Preservation] = F.String.ConvertGlyph(59726),
		[I.Specs.Evoker.Augmentation] = F.String.ConvertGlyph(59727),

		[I.Specs.Hunter.BeastMastery] = F.String.ConvertGlyph(59657),
		[I.Specs.Hunter.Marksmanship] = F.String.ConvertGlyph(59658),
		[I.Specs.Hunter.Survival] = F.String.ConvertGlyph(59659),

		[I.Specs.Mage.Arcane] = F.String.ConvertGlyph(59660),
		[I.Specs.Mage.Fire] = F.String.ConvertGlyph(59661),
		[I.Specs.Mage.Frost] = F.String.ConvertGlyph(59662),

		[I.Specs.Monk.Brewmaster] = F.String.ConvertGlyph(59663),
		[I.Specs.Monk.Mistweaver] = F.String.ConvertGlyph(59664),
		[I.Specs.Monk.Windwalker] = F.String.ConvertGlyph(59665),

		[I.Specs.Paladin.Holy] = F.String.ConvertGlyph(59666),
		[I.Specs.Paladin.Protection] = F.String.ConvertGlyph(59667),
		[I.Specs.Paladin.Retribution] = F.String.ConvertGlyph(59668),

		[I.Specs.Priest.Discipline] = F.String.ConvertGlyph(59669),
		[I.Specs.Priest.Holy] = F.String.ConvertGlyph(59670),
		[I.Specs.Priest.Shadow] = F.String.ConvertGlyph(59671),

		[I.Specs.Rogue.Assassination] = F.String.ConvertGlyph(59672),
		[I.Specs.Rogue.Outlaw] = F.String.ConvertGlyph(59673),
		[I.Specs.Rogue.Subtlety] = F.String.ConvertGlyph(59674),

		[I.Specs.Shaman.Elemental] = F.String.ConvertGlyph(59675),
		[I.Specs.Shaman.Enhancement] = F.String.ConvertGlyph(59676),
		[I.Specs.Shaman.Restoration] = F.String.ConvertGlyph(59677),

		[I.Specs.Warlock.Affliction] = F.String.ConvertGlyph(59678),
		[I.Specs.Warlock.Demonology] = F.String.ConvertGlyph(59679),
		[I.Specs.Warlock.Destruction] = F.String.ConvertGlyph(59680),

		[I.Specs.Warrior.Arms] = F.String.ConvertGlyph(59681),
		[I.Specs.Warrior.Fury] = F.String.ConvertGlyph(59682),
		[I.Specs.Warrior.Protection] = F.String.ConvertGlyph(59683),
	},

	socketPanel = {
		enable = true,
		iconSize = 28,
		spacing = 4,
		anchorX = 3,
		anchorY = 0,
		flyoutWidth = 240,
		rowHeight = 20,
		maxRows = 12,
		openOnHover = true,
		showSlotGlow = true,
		font = {
			name = I.Fonts.Primary,
			size = 11,
			style = "SHADOWOUTLINE",
		},
	},
	equipmentManager = {
		enable = true,
		useClassColor = true,
		showBackdrop = false,
		-- Fallback accent when useClassColor is off
		accentColor = {
			r = 0.047,
			g = 0.824,
			b = 0.616,
		},
		font = {
			name = I.Fonts.Primary,
			size = 11,
			style = "SHADOWOUTLINE",
		},
	},
}

P.tooltip = {
	achievement = true,
	upgradeTrack = true,
	mountSource = false,
	mountCollected = true,
	pinnedLinks = {
		enable = false,
		maxPins = 5,
	},
	buffs = {
		enable = false,
		playersOnly = true,
		position = "TOP",
		size = 20,
		spacing = 2,
		perRow = 10,
		maxIcons = 16,
		countFontSize = 10,
		xOffset = 0,
		yOffset = 0,
	},
}

P.mail = {
	enable = true,
	selection = {
		enable = true,
	},
}

P.notification = {
	enable = true,
	noSound = false,
	mail = true,
	invites = true,
	guildEvents = true,
	paragon = true,
	quickJoin = true,
	callToArms = false,
	bags = true,
	greatVault = true,
	badGear = true,
	banner = {
		levelUp = true,
		zone = true,
		cityArt = true,
		reputation = true,
		duration = 4,
		backdropAlpha = 0.6, -- share of ElvUI's backdrop alpha
	},
	mentions = {
		enable = true,
		keywords = "%MYNAME%",
		hideInCombat = true,
		guild = true,
		officer = true,
		party = true,
		raid = true,
		instance = true,
		say = false,
		channel = false,
		whisper = false,
	},
	currencyWarning = {
		enable = true,
		threshold = 90,
		list = {},
	},
	vignette = {
		enable = true,
		print = true,
		timeOut = 20,
		inGroup = false,
		flash = true,
		model = true,
		types = {
			rare = true,
			treasure = true,
			event = true,
		},
		sounds = {
			rare = "game:12197",
			treasure = "game:38326",
			event = "game:278769",
		},
		blacklist = {
			[5485] = true,
			[6149] = true,
		},
	},
	titleFont = {
		name = I.Fonts.Primary,
		size = 12,
		style = "SHADOWOUTLINE",
	},
	textFont = {
		name = I.Fonts.Primary,
		size = 11,
		style = "SHADOWOUTLINE",
	},
}

P.actionbars = {
	specBar = {
		enable = true,
		mouseover = false,
		frameStrata = "BACKGROUND",
		frameLevel = 1,
		size = 20,
	},
	assistedRotation = {
		enable = true,
		animation = true,
		colorMode = "DEFAULT",
		customColor = { r = 1, g = 0.82, b = 0 },
	},
}

P.vehicleBar = {
	enable = false,
	hideElvUIBars = true,
	hideWhileSkyriding = false,
	buttonWidth = 34,
	animations = true,
	animationsMult = 1,

	showKeybinds = true,
	showMacro = true,

	position = "BOTTOM,ElvUIParent,BOTTOM,0,90",

	vigorBar = {
		enable = true,
		height = 10,
		normalTexture = E.db.unitframe.statusbar,
		darkTexture = E.db.unitframe.statusbar,
		useCustomColor = false,
		customColorLeft = { r = 0.208, g = 0.424, b = 1 },
		customColorRight = { r = 0, g = 0.835, b = 1 },
		thrillColor = F.Table.HexToRGB("#00caff"),
		showSpeedText = true,
		speedTextFont = I.Fonts.Primary,
		speedTextFontSize = 20,
		speedTextOffsetY = -5,
		speedTextUpdateRate = 0.1,
	},
}

P.locationPanel = {
	enable = true,
	height = 20,
	spacing = 3,
	textMode = "MINIMAP",
	colorMode = "PVP",
	customColor = { r = 1, g = 1, b = 1 },
	coords = true,
	coordsFormat = "%.1f",
	coordsColor = { r = 1, g = 1, b = 1 },

	font = {
		name = E.db.general.font,
		size = 12,
		style = "SHADOWOUTLINE",
	},
}

P.chat = {
	lockSize = false,
	combatLog = {
		enable = true,
	},
	tabs = {
		underline = true,
	},
	editBox = {
		enable = true,
		style = true,
		backdropAlpha = 0.8,
		accent = true,
		badge = true,
		animation = true,
		glow = true,
	},
	bubbles = {
		enable = true,
		style = true,
		shadow = true,
		groupNames = true,
		nameGradient = true,
		nameJustify = "LEFT",
		nameFontSize = 10,
		nameXOffset = 0,
		nameYOffset = 2,
		hideInInstances = false,
	},
	copyChat = {
		enable = true,
		colors = true,
		fontSize = 12,
		width = 700,
		height = 400,
	},
	search = {
		enable = true,
		fontSize = 12,
		width = 560,
		height = 360,
	},
	invite = {
		enable = true,
		keywords = "inv, invite",
		altClick = true,
	},
	sidebar = {
		enable = true,
		panel = "LEFT",
		side = "LEFT",
		attach = "INSIDE",
		attachSpacing = 3,
		order = "friends,guild,communities,durability,copy,search,voice,settings",
		width = 28,
		iconSize = 14,
		spacing = 6,
		counterFontSize = 10,
		visibility = "ALWAYS",
		divider = true,
		iconAlpha = 0.6,
		iconColor = { r = 1, g = 1, b = 1 },
		hoverClassColor = true,
		hoverColor = { r = 0, g = 0.75, b = 0.98 },
		durabilityWarning = 30,
		hideVoiceButtons = true,
		buttons = {
			friends = true,
			guild = false,
			durability = false,
			copy = true,
			search = true,
			communities = false,
			voice = true,
			settings = true,
			scroll = true,
		},
	},
}

P.minimapButtons = {
	enable = true,
	point = "BOTTOMLEFT",
	growth = "DOWN",
	xOffset = -14,
	yOffset = 80,
	size = 20,
	spacing = 2,

	greatVault = {
		enable = true,
	},
	mplusPortals = {
		enable = true,
	},
	-- Collects the minimap buttons of other addons into a grid behind one bar button.
	addonButtons = {
		enable = true,
		perRow = 6,
		showAsList = false,
		size = 26,
		spacing = 3,
		ignore = "",
	},

	-- Second bar for the Blizzard indicators, anchored and sized on its own.
	elements = {
		point = "TOPLEFT",
		growth = "DOWN",
		xOffset = -15,
		yOffset = -10,
		size = 20,
		spacing = 2,
	},
	tracking = {
		enable = true,
	},
	calendar = {
		enable = true,
	},
	addonCompartment = {
		enable = true,
	},
	mail = {
		enable = true,
	},
	craftingOrders = {
		enable = true,
	},
}

P.nameplates = {
	factionIndicator = {
		enable = true,
		style = "crest",
		size = 20,
		position = "LEFT",
		xOffset = -2,
		yOffset = 0,
	},
	npcRole = {
		enable = true,
		includeTalk = false,
		size = 16,
		position = "LEFT", -- side of the name
		xOffset = -2,
		yOffset = 0,
	},
	targetArrows = {
		enable = true,
		layout = "sides",
		animation = "slide",
		arrow = "Arrow9",
		size = 22,
		spacing = 2,
		colorMode = "CLASS",
		customColor = { r = 1, g = 1, b = 1 },
	},
	targetEmphasis = {
		enable = false,
		shade = true,
		shadeAlpha = 0.35,
		fade = true,
		alpha = 0.6,
		keepCasting = true,
		pop = true,
		popScale = 1.08,
		glow = true,
		glowSize = 8,
		glowPulse = false,
		raise = true,
		combatOnly = false,
		friendly = false,
	},
	highlight = {
		enable = true,
		texture = "MER_Stripes",
		colorMode = "CLASS",
		customColor = { r = 1, g = 1, b = 1 },
		alpha = 0.45,
		additive = true,
		fade = true,
	},
	focusHighlight = {
		enable = true,
		texture = "MER_Stripes",
		colorMode = "CUSTOM",
		customColor = { r = 1, g = 1, b = 1 },
		alpha = 0.35,
	},
	markerColor = {
		enable = false,
		alpha = 0.75,
	},
	castingColor = {
		enable = false,
		alpha = 0.75,
		interruptible = { r = 0.31, g = 0.7, b = 1 },
		uninterruptible = { r = 0.95, g = 0.57, b = 0 },
	},
	enemyForces = {
		enable = true,
		format = "PERCENT",
		fontSize = 10,
		position = "TOPRIGHT",
		xOffset = 2,
		yOffset = 7,
		color = { r = 1, g = 1, b = 1 },
	},
	interruptReady = {
		enable = true,
		tint = true,
		window = true,
		tick = true,
		tickColor = { r = 1, g = 1, b = 1 },
	},
	interruptFlash = {
		enable = true,
		glow = true,
		shake = true,
	},
	importantCast = {
		enable = true,
		pulse = true,
		customColor = false,
		color = F.Table.HexToRGB("#ff3b30"),
	},
	castbarShield = {
		enable = true,
		size = 16,
		anchorPoint = "LEFT",
		xOffset = 8,
		yOffset = 0,
	},
	castTarget = {
		enable = true,
		border = true,
		borderSize = 2,
		tint = false,
		color = F.Table.HexToRGB("#ff3b30"),
	},
	executeLine = {
		enable = false,
		percent = 20,
		width = 2,
		glow = true,
		notches = true,
		zone = true,
		zoneAlpha = 0.25,
		pulse = false,
		hostileOnly = true,
		colorMode = "CUSTOM",
		customColor = F.Table.HexToRGB("#00c0fa"),
	},
	neutralNameOnly = {
		enable = true,
		target = true,
		combat = true,
		gradientName = true,
	},
	clickArea = {
		enable = true,
	},
	pandemic = {
		enable = true,
		pulse = true,
		borderSize = 2,
		color = F.Table.HexToRGB("#ff3b30"),
	},
}

P.unitframes = {
	raidIcons = true,
	highlight = true,
	roundedCorners = {
		enable = false,
		radius = 0,
		units = {
			player = true,
			target = true,
			focus = true,
			targettarget = true,
			pet = true,
			pettarget = true,
			party = true,
			raid = true,
			boss = true,
			arena = true,
			classbar = true,
			castbar = true,
		},
	},
	restingIndicator = {
		enable = true,
		colorMode = "CLASS_GRADIENT",
		customColor = { r = 1, g = 1, b = 1 },
		speed = 1,
	},
	factionIndicator = {
		enable = true,
		style = "crest",
		units = {
			target = { enable = true, size = 22, position = "TOPRIGHT", xOffset = 8, yOffset = 8 },
			targettarget = { enable = false, size = 16, position = "TOPRIGHT", xOffset = 6, yOffset = 6 },
			focus = { enable = true, size = 18, position = "TOPRIGHT", xOffset = 6, yOffset = 6 },
			focustarget = { enable = false, size = 16, position = "TOPRIGHT", xOffset = 6, yOffset = 6 },
			arena = { enable = true, size = 18, position = "TOPRIGHT", xOffset = 6, yOffset = 6 },
		},
	},
	interruptReady = {
		enable = true,
		tint = true,
		window = true,
		tick = true,
		tickColor = { r = 1, g = 1, b = 1 },
		units = {
			target = true,
			focus = true,
			boss = true,
			arena = true,
		},
	},
	pingIndicator = {
		enable = true,
		size = 30,
		position = "CENTER",
		xOffset = 0,
		yOffset = 0,
		units = {
			player = true,
			target = true,
			targettarget = true,
			focus = true,
			focustarget = true,
			pet = true,
			pettarget = true,
			party = true,
			raid = true,
			tank = true,
			assist = true,
			arena = true,
		},
	},
	interruptFlash = {
		enable = true,
		glow = true,
		shake = true,
		interrupter = true,
		interrupterClassColor = true,
		units = {
			player = true,
			target = true,
			focus = true,
			boss = true,
			arena = true,
		},
	},
	importantCast = {
		enable = true,
		pulse = true,
		customColor = false,
		color = F.Table.HexToRGB("#ff3b30"),
		units = {
			target = true,
			focus = true,
			boss = true,
			arena = true,
		},
	},
	castbarShield = {
		enable = true,
		size = 24,
		anchorPoint = "LEFT",
		xOffset = 0,
		yOffset = 0,
		units = {
			target = true,
			focus = true,
			boss = true,
			arena = true,
		},
	},
	executeLine = {
		enable = false,
		percent = 20,
		width = 2,
		glow = true,
		notches = true,
		zone = true,
		zoneAlpha = 0.25,
		pulse = false,
		hostileOnly = true,
		colorMode = "CUSTOM",
		customColor = F.Table.HexToRGB("#00c0fa"),
		units = {
			target = true,
			focus = true,
			boss = true,
			arena = false,
		},
	},
	portraits = {
		enable = true,
		style = "Drop",
		colorMode = "CLASS",
		customColor = F.Table.HexToRGB("#00c0fa"),
		backgroundColor = { r = 0.1, g = 0.1, b = 0.1 },
		shadow = true,
		shadowAlpha = 0.6,
		innerShadow = true,
		healthRing = false,
		classification = {
			enable = true,
			style = "DRAGON",
			types = {
				boss = true,
				elite = true,
				rareelite = true,
				rare = true,
			},
			dragonColor = "BLIZZARD",
			dragonScale = 1,
			dragonOnTop = false,
			badgeSize = 22,
			badgeXOffset = 5,
			badgeYOffset = -5,
			colors = {
				boss = F.Table.HexToRGB("#ff3333"),
				elite = F.Table.HexToRGB("#ffc829"),
				rareelite = F.Table.HexToRGB("#b45cff"),
				rare = F.Table.HexToRGB("#c8d0d8"),
			},
		},
		units = {
			player = {
				enable = true,
				size = 52,
				mirror = false,
				cast = true,
				point = "RIGHT",
				relativePoint = "LEFT",
				xOffset = -2,
				yOffset = 15,
			},
			target = {
				enable = true,
				size = 52,
				mirror = true,
				cast = true,
				point = "LEFT",
				relativePoint = "RIGHT",
				xOffset = 2,
				yOffset = 15,
			},
			focus = {
				enable = false,
				size = 40,
				mirror = true,
				cast = true,
				point = "LEFT",
				relativePoint = "RIGHT",
				xOffset = 2,
				yOffset = 0,
			},
			targettarget = {
				enable = false,
				size = 36,
				mirror = true,
				cast = false,
				point = "LEFT",
				relativePoint = "RIGHT",
				xOffset = 2,
				yOffset = 0,
			},
			pet = {
				enable = false,
				size = 36,
				mirror = false,
				cast = false,
				point = "RIGHT",
				relativePoint = "LEFT",
				xOffset = -2,
				yOffset = 0,
			},
			party = {
				enable = false,
				size = 40,
				mirror = false,
				cast = true,
				point = "RIGHT",
				relativePoint = "LEFT",
				xOffset = -2,
				yOffset = 0,
			},
			boss = {
				enable = false,
				size = 40,
				mirror = true,
				cast = true,
				point = "LEFT",
				relativePoint = "RIGHT",
				xOffset = 2,
				yOffset = 0,
			},
			arena = {
				enable = false,
				size = 40,
				mirror = true,
				cast = true,
				point = "LEFT",
				relativePoint = "RIGHT",
				xOffset = 2,
				yOffset = 0,
			},
		},
	},
}

P.colorModifiers = {
	enable = true,
}

P.nameHover = {
	enable = true,

	guildName = false,
	guildRank = false,
	race = false,
	status = true,
	faction = false,
	levelColor = true,
	playerLevel = true,
	playerTarget = false,
	classColor = true,
	npcLevel = true,
	npcTarget = false,
	reactionColor = true,
	classification = true,
	questShow = true,
	questShowCompleted = true,
	combatIcon = true,

	cursorAnchor = "TOP",
	cursorOffsetX = 0,
	cursorOffsetY = 12,
	background = false,
	backgroundColor = { r = 0.06, g = 0.06, b = 0.06, a = 0.7 },
	display_BackgroundPadding = 2,

	mainTextSize = 14,
	mainTextOutline = "SHADOWOUTLINE",
	statusTextSize = 11,
	statusTextOutline = "SHADOWOUTLINE",
	headerTextSize = 11,
	headerTextOutline = "SHADOWOUTLINE",
	guildTextSize = 11,
	guildTextOutline = "SHADOWOUTLINE",
	subTextSize = 11,
	subTextOutline = "SHADOWOUTLINE",

	blizztooltip = true,
	disableInDungeons = false,
	inspectKey = "SHIFT", -- SHIFT, CTRL, ALT, NONE
	mythicPlus_ShowForces = true,
	mythicPlus_ContributionFormat = "PERCENT",
	mythicPlus_ShowProgress = true,
	mythicPlus_ProgressFormat = "PERCENT",
	mythicPlus_FontSize = 12,
	mythicPlusFontOutline = "SHADOWOUTLINE",
	mythicPlus_DisplayRight = false,
}

P.buffReminder = {
	enable = true,
	scale = 1,
	iconSpacing = 6,
	frameStrata = "MEDIUM",
	showText = true,
	textSize = 11,
	textOutline = "SHADOWOUTLINE",
	showBagCount = true,
	glowEnable = true,
	glowColor = { r = 1, g = 0.82, b = 0 },
	showUnder = 5, -- minutes before expiration to start reminding
	hideInOpenWorld = true,
	hideWhileMounted = true,
	hideInCombat = true,
	sound = {
		enable = false,
		raidBuffs = true,
		auras = true,
		consumables = true,
		talents = true,
		custom = true,
		forever = true,
		soundKitID = _G.SOUNDKIT and _G.SOUNDKIT.READY_CHECK or 8960,
	},
	raidBuffs = {
		enable = true,
		-- spirit: Divine Spirit, WoW Forever only
		-- shadowprot: Shadow Protection, WoW Forever only, opt-in (absent = off)
		enabled = { motw = true, bshout = true, fort = true, ai = true, bronze = true, sky = true, spirit = true },
		fromGroup = false, -- also remind of buffs a groupmate provides and you lack
	},
	talents = {
		enable = true,
		-- { spellID, class, specID, zones = { ["<instanceID>"|"arena"|"pvp"] = true }, notNeeded = "never"|"season"|"all" }
		reminders = {},
	},
	-- My Reminders, the list itself is per character: V.buffReminder
	custom = {
		enable = true,
		openWorld = true,
		resting = true,
	},
	-- WoW Forever: weapon enchants, pet, food and reagents
	forever = {
		enable = false,
		openWorld = true,
		resting = true, -- reagents only, the shops are there
		weapon = true, -- classes with poisons, imbues or stones
		weaponAll = false,
		pet = true,
		feedPet = true,
		stance = false, -- warriors, the stance of the leading talent tree
		wellFed = true,
		-- remind below this many, 0 = off
		reagents = {
			divinity = 1,
			kings = 5,
			flashPowder = 5,
			blindingPowder = 3,
			candle = 5,
			ankh = 2,
			teleport = 5,
			portal = 5,
			arcanePowder = 5,
			soulShard = 3,
			healthstone = 1,
			seed = 1,
			wild = 5,
		},
	},
	auras = {
		enable = true,
		enabled = {
			symbiotic = true,
			battle_stance = true,
			berserk_stance = true,
			def_stance = true,
			shadowform = true,
			devo_aura = true,
			-- WoW Forever class buffs
			thorns = false,
			aspect = true,
			trueshot = true,
			blessing = true,
			paladin_aura = true,
			rfury = false,
			inner_fire = true,
			shaman_shield = true,
			demon_armor = true,
			mage_armor = true,
		},
	},
	consumables = {
		enable = true,
		enabled = {
			flask = true,
			food = true,
			weapon_enchant = true,
			augment_rune = true,
			deadly = true,
			instant = true,
			wound = true,
			amplifying = true,
			crippling = true,
			numbing = true,
			atrophic = true,
			rite_adj = true,
			rite_sanc = true,
			flametongue = true,
			windfury = true,
			earthliving = true,
			tidecaller = true,
			tstrike = true,
			shield_basic = true,
		},
		showWithoutItem = true,
		preferredFlask = "last_used",
		preferredFood = "last_used",
		preferredWeaponEnchant = "last_used",
	},
	raidCheck = {
		enable = false,
		onReadyCheck = true, -- opens on a ready check while you lead or assist
		onlyMissing = true,
		runeRequired = true,
		vantusRequired = false, -- a missing vantus rune makes a player not fully buffed
	},
	raidOverview = {
		enable = false,
		showIn = "GROUP", -- RAID, GROUP, ALWAYS
		iconSize = 32,
		hideInCombat = false,
		hideComplete = false,
		showUnavailable = false,
		countPosition = "BELOW", -- BELOW, CENTER
		countFont = {
			name = I.Fonts.Primary,
			size = 12,
			style = "SHADOWOUTLINE",
		},
		countXOffset = 0,
		countYOffset = 0,
		colorFull = { r = 0.3, g = 1, b = 0.4 },
		colorPart = { r = 1, g = 0.82, b = 0.2 },
		colorNone = { r = 1, g = 0.3, b = 0.3 },
	},
}

P.tracker = {
	battleRes = {
		enable = false,
		visibility = "MPLUS_AND_RAID", -- MPLUS_AND_RAID, MPLUS, RAID
		displayMode = "ICON", -- ICON, TEXT
		iconSize = 40,
		desaturate = true,
		countFont = {
			name = I.Fonts.Primary,
			size = 14,
			style = "SHADOWOUTLINE",
		},
		countColor = { r = 1, g = 1, b = 1 },
		timeFont = {
			name = I.Fonts.Primary,
			size = 14,
			style = "SHADOWOUTLINE",
		},
		timeColor = { r = 1, g = 1, b = 1 },
	},
	bloodlust = {
		enable = false,
		visibility = "MPLUS_AND_RAID", -- MPLUS_AND_RAID, MPLUS, RAID
		iconSize = 40,
		showSated = true,
		showReady = false,
		desaturate = true,
		font = {
			name = I.Fonts.Primary,
			size = 14,
			style = "SHADOWOUTLINE",
		},
		color = { r = 1, g = 1, b = 1 },
	},
}

P.quickGrid = {
	enable = false,
	anchor = "CURSOR", -- CURSOR, CENTER
	tileSize = 44,
	spacing = 6,
	showLabel = true,
	labelSize = 14,
	showCooldowns = true,
	decks = {
		teleports = true,
		travel = true,
		markers = true,
		professions = true,
		equipment = true,
		pets = true,
		custom = true,
	},
	-- Cell (1-8, see Decks.lua) a release without moving the mouse uses, 0 = cancel
	defaultCell = {
		teleports = 0,
		travel = 0,
		markers = 0,
		professions = 0,
		equipment = 0,
		pets = 0,
		custom = 0,
	},
}

P.movementAlert = {
	enable = false,
	combatOnly = false,
	displayMode = "TEXT", -- TEXT, ICON, BAR
	textFormat = "NAME_TIME", -- NAME_TIME, TIME_NAME, TIME
	textWidth = 250,
	decimals = true,
	iconSize = 40,
	spacing = 4,
	growDirection = "UP",
	font = {
		name = I.Fonts.Primary,
		size = 20,
		style = "SHADOWOUTLINE",
	},
	useClassColor = false,
	color = { r = 1, g = 1, b = 1 },
	bar = {
		width = 200,
		height = 20,
		texture = "ElvUI Norm",
		showIcon = true,
		showTime = true,
		attachTo = "NONE", -- NONE, player, target, focus
		attachPoint = "TOP", -- TOP, BOTTOM
		matchWidth = true,
		xOffset = 0,
		yOffset = 0,
	},
	spells = {}, -- [spellID] = true/false, overrides the default state of a preset spell
	customSpells = {}, -- [class] = { [spellID] = true }
	alert = {
		enable = false,
		sound = "None",
		tts = false,
	},
	timeSpiral = {
		enable = false,
		text = "FREE MOVEMENT",
		showTimer = true,
		font = {
			name = I.Fonts.Primary,
			size = 24,
			style = "SHADOWOUTLINE",
		},
		useClassColor = false,
		color = { r = 0.53, g = 1, b = 0 },
		sound = "None",
		tts = false,
		ttsText = "Free movement",
	},
	gateway = {
		enable = false,
		combatOnly = false,
		text = "GATEWAY READY",
		font = {
			name = I.Fonts.Primary,
			size = 24,
			style = "SHADOWOUTLINE",
		},
		useClassColor = false,
		color = { r = 0.7, g = 0, b = 1 },
		sound = "None",
		tts = false,
	},
}

P.panels = {
	colorType = "CLASS",
	customColor = { r = 1, g = 1, b = 1 },
	topPanel = true,
	bottomPanel = true,
	stylePanels = {
		topLeftPanel = true,
		topLeftExtraPanel = true,
		topRightPanel = true,
		topRightExtraPanel = true,
		bottomLeftPanel = true,
		bottomLeftExtraPanel = true,
		bottomRightPanel = true,
		bottomRightExtraPanel = true,
	},
	topPanelHeight = 15,
	bottomPanelHeight = 15,
	panelSize = 427,
}

P.itemLevel = {
	enable = true,
	appearance = true,
}

P.elvUIIcons = {
	roleIcons = {
		enable = true,
		theme = "MERATHILISUI", -- MERATHILISUI, MATERIAL, SUNUI, SVUI, GLOW, CUSTOM, GRAVED, ElvUI
	},
}

P.scale = {
	enable = false,

	characterFrame = {
		scale = 1,
	},

	dressingRoom = {
		scale = 1,
	},

	syncInspect = {
		enable = false,
	},

	inspectFrame = {
		scale = 1,
	},

	groupFinder = {
		scale = 1,
	},

	wardrobe = {
		scale = 1,
	},

	collections = {
		scale = 1,
	},

	talents = {
		scale = 1,
	},

	profession = {
		scale = 1,
	},

	auctionHouse = {
		scale = 1,
	},

	itemUpgrade = {
		scale = 1,
	},

	equipmentFlyout = {
		scale = 1,
	},

	vendor = {
		scale = 1,
	},

	gossip = {
		scale = 1,
	},

	quest = {
		scale = 1,
	},

	mailbox = {
		scale = 1,
	},

	classTrainer = {
		scale = 1,
	},

	friends = {
		scale = 1,
	},

	encounterjournal = {
		scale = 1,
	},
}

P.lootSpecManager = {
	enable = true,
	Current = "Mythic",
	MythicPlus = {},
	Encounters = {
		Mythic = {},
		LFR = {},
		Heroic = {},
		Normal = {},
	},
}

P.lootRoll = {
	enable = true,
	growDirection = "DOWN", -- DOWN or UP
	width = 270,
	height = 50,
	spacing = 8,
	maxBars = 5,
	buttonSize = 22,

	qualityBorder = true,
	qualityStatusBar = true,
	qualityName = true,
	qualityItemLevel = true,
	statusBarTexture = "ElvUI Norm",
	statusBarColor = { r = 1, g = 1, b = 1 },

	showRollers = true,

	font = I.Fonts.Primary,
	fontSize = 13,
	fontOutline = "THICKOUTLINE",
}

P.lootFeed = {
	enable = true,
	items = true,
	money = true,
	currency = true,
	skills = true,
	minQuality = 1, -- Enum.ItemQuality: 0 Poor, 1 Common, 2 Uncommon, 3 Rare, 4 Epic
	qualityIcon = "AFTER", -- profession quality icon: NONE, BEFORE or AFTER the name
	maxRows = 6,
	spacing = 4, -- gap between the cards
	timerHeight = 1, -- 0 hides the timer bar
	duration = 6,
	position = "AUTO", -- AUTO: above the left chat and its group frames, MOVER: own mover
	growDirection = "UP", -- UP or DOWN, AUTO always grows up
	width = 250,
	rowHeight = 30,
	font = {
		name = I.Fonts.Primary,
		size = 12,
		style = "SHADOWOUTLINE",
	},
}

P.cursor = {
	enable = false, -- master switch for the whole module

	ring = {
		enable = true,
		useClassColor = true,
		color = { r = 0.047, g = 0.824, b = 0.616 },
		radius = 14,
		alpha = 1,
		reticle = false,
		instanceOnly = false,
		combatOnly = false,
		onlyWhenHidden = false,
	},

	trail = {
		enable = false,
	},

	gcd = {
		enable = false,
		attached = true,
		radius = 21,
		alpha = 0.8,
		useClassColor = false,
		color = { r = 1, g = 1, b = 1 },
		instanceOnly = false,
		combatOnly = false,
	},

	castCircle = {
		enable = false,
		attached = true,
		radius = 30,
		alpha = 0.8,
		useClassColor = true,
		color = { r = 0.247, g = 0.655, b = 1 },
		sparkEnable = true,
		instanceOnly = false,
		combatOnly = false,
	},
}

P.auras = {
	buffsCollapse = {
		enable = true,
		expanded = true,
	},
}

P.farmGoals = {
	enable = false,
	includeBank = true, -- count the bank, reagent bank and warband bank as well
	notify = true,
	dropSlot = true,
	hideInCombat = true,
	hideInInstance = false,
	size = 36,
	spacing = 4,
	direction = "RIGHT",
	font = {
		name = I.Fonts.Primary,
		style = "OUTLINE",
		countSize = 12,
		goalSize = 9,
	},
}

-- Groups and nicknames are in their own saved variable, MER_FriendsDB
P.friendsWindow = {
	enable = false,
	sidebar = true, -- the chat sidebar's friends button opens it
	blizzardButton = true, -- button in the title bar of Blizzard's friends window
	classColor = true,
	hideEmptyGroups = false,
	filter = "ONLINE", -- ONLINE, WOW, ALL
	sort = "STATUS", -- STATUS, NAME, LEVEL, ZONE, CLASS
	width = 385,
	height = 520,
	rowHeight = 34,
	font = {
		name = I.Fonts.Primary,
		style = "SHADOW",
		size = 12,
	},
}

P.auraWatch = {
	enable = false,
	combatOnly = false,
	tooltip = true,
	avoidBigWigs = true, -- BigWigs bars start behind a group they would cover
	font = {
		name = I.Fonts.Primary,
		style = "OUTLINE",
		durationSize = 14,
		countSize = 12,
	},
	-- Presets: extra = spell IDs added, exclude = spell IDs of the preset that are hidden
	playerBuffs = {
		enable = true,
		size = 36,
		spacing = 4,
		direction = "LEFT",
		glow = false,
		extra = "",
		exclude = "",
	},
	targetDebuffs = {
		enable = true,
		size = 36,
		spacing = 4,
		direction = "RIGHT",
		glow = false,
		pandemic = true,
		extra = "",
		exclude = "",
	},
	trinkets = {
		enable = true,
		size = 36,
		spacing = 4,
		direction = "LEFT",
		glow = true,
		extra = "",
		exclude = "",
	},
	custom = {},
}

for index = 1, 8 do
	P.auraWatch.custom[index] = {
		enable = false,
		name = "",
		type = "BUFF", -- BUFF, DEBUFF, COOLDOWN
		unit = "player", -- player, target, focus, pet
		onlyMine = true,
		spells = "",
		size = 32,
		spacing = 4,
		direction = "RIGHT",
		glow = false,
		pandemic = false,
	}
end

P.unlockMode = {
	enable = true,
	toolbar = true, -- replaces ElvUI's mover popup
	toolbarAutoHide = false, -- the toolbar fades out until the cursor reaches its place
	showGrid = true,
	gridAccent = true, -- center lines of the grid in the class color
	sortBySize = true, -- small movers above big ones
	editModeHints = true, -- marks what Blizzard's Edit Mode still places
	animation = true, -- unlock / lock animation when the mover mode opens and closes
	keyboardNudge = true,
	bigStep = 10, -- arrow keys with a modifier
	overlapCycle = true, -- Ctrl+mouse wheel brings the next of the overlapping movers to the top
	anchorLines = true,
	anchors = {}, -- [child mover] = { target, point, relativePoint }
	snap = {
		enable = true,
		guides = true,
		screen = true, -- also snap to the screen center and edges
		distance = 8,
	},
}
