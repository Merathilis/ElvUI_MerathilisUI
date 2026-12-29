local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

-- Built on the first open of the options, see module:AddOptions in Core.lua
module:AddOptions(function()
	local MI = MER:GetModule("MER_Misc")
	local RIF = MER:GetModule("MER_RaidInfoFrame")
	local GF = MER:GetModule("MER_GroupFinder")
	local LSM = MER:GetModule("MER_Loot")

	local options = module.options.misc.args

	local format, gsub, pairs, sort, strtrim, tconcat, tinsert =
		format, gsub, pairs, sort, strtrim, table.concat, tinsert

	local function AutoCombatLogDisabled()
		return not E.db.mui.misc.autoCombatLog.enable
	end

	local function DialogKeysDisabled()
		return not E.db.mui.misc.dialogKeys.enable
	end

	local function ErrorFilterDisabled()
		return not E.db.mui.misc.errorFilter.enable
	end

	options.general = {
		order = 1,
		type = "group",
		name = module:AddCategorieIcon(L["General"], "OptionsHome"),
		get = function(info)
			return E.db.mui.misc[info[#info]]
		end,
		set = function(info, value)
			E.db.mui.misc[info[#info]] = value
			E:StaticPopup_Show("PRIVATE_RL")
		end,
		args = {
			header = {
				order = 1,
				type = "header",
				name = L["General"],
			},
			gmotd = module.ToggleCard({
				order = 2,
				name = GUILD_MOTD_LABEL2,
				desc = L["Display the Guild Message of the Day in an extra window, if updated."],
			}, 0.5),
			wowheadlinks = module.ToggleCard({
				order = 5,
				name = L["Wowhead Links"],
				desc = L["Adds Wowhead links to the Achievement- and WorldMap Frame"],
			}, 0.5),
			tradeTabs = module.ToggleCard({
				order = 6,
				name = L["Trade Tabs"],
				desc = L["Enable Tabs on the Profession Frames"],
			}, 0.5),
			trainAll = module.ToggleCard({
				order = 7,
				name = L["Train All"],
				desc = L["Adds a button to the trainer that learns everything available you can afford."],
			}, 0.5),
			blockRequest = module.ToggleCard({
				order = 8,
				name = L["Block Join Requests"],
				-- The tooltip text starts with a line break, the card body doesn't need it
				desc = (L["|nIf checked, only popout join requests from friends and guild members."]:gsub("^|n", "")),
			}, 0.5),
			petFilterTab = module.ToggleCard({
				order = 9,
				name = L["Pet Filter Tab"],
				desc = L["Adds a filter tab to the Pet Journal, which allows you to filter pets by their type."],
				get = function()
					return E.db.mui.misc.petFilterTab
				end,
				set = function(_, value)
					E.db.mui.misc.petFilterTab = value
					E:StaticPopup_Show("PRIVATE_RL")
				end,
			}, 0.5),
			auctionEnhanced = module.ToggleCard({
				order = 10,
				name = L["Auction Enhanced"],
				desc = L["Show the tertiary stats of equipments in auction house."],
			}, 0.5),
			auctionTotal = module.ToggleCard({
				order = 10.5,
				name = L["Auctions Total"],
				desc = L["Shows the total value of your auctions on the Auctions tab of the auction house, sold auctions whose gold is still in the mail separately."],
				set = function(_, value)
					E.db.mui.misc.auctionTotal = value
					E:StaticPopup_Show("CONFIG_RL")
				end,
			}, 0.5),
			queueTimer = module.ToggleCard({
				order = 11,
				name = L["Queue Timer"],
				desc = L["Shows the time left to accept a dungeon or battleground invite in a bar below the invite. With BigWigs installed, its own LFG timer takes over dungeon invites, you find its options under BigWigs > Tools > LFG Timer."],
			}, 0.5),
			paragonBar = module.ToggleCard({
				order = 12,
				name = L["Paragon Progress"],
				desc = L["Reputation panel bars of paragon factions show the progress towards the next reward instead of a full bar."],
			}, 0.5),
			paragonRewards = module.ToggleCard({
				order = 12.5,
				name = L["Paragon Rewards"],
				desc = L["The tooltip of a paragon faction in the reputation panel lists the mounts, pets, toys and other collectables of its reward cache and whether you already have them."],
				hidden = function()
					return not (_G.ReputationEntryMixin and _G.ReputationEntryMixin.ShowParagonRewardsTooltip)
				end,
			}, 0.5),
			guildBest = module.ToggleCard({
				order = 13,
				name = L["Guild Best"],
				desc = L["Lists your guild's best keystone runs of the week in the Mythic+ window. Stays away while RaiderIO shows its own list there."],
				hidden = E.Forever,
			}, 0.5),
			lootSpecManager = module.ModuleCard("miscLootSpecManager", {
				order = 40,
				name = L["LootSpecManager"],
				hidden = E.Forever,
				desc = (
					L["|nBase on LootSpecManager, auto change your loot spec between bosses, support Raid and M+."]:gsub(
						"^|n",
						""
					)
				),
				get = function(info)
					return E.db.mui.lootSpecManager[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.lootSpecManager[info[#info]] = value
					LSM:ProfileUpdate()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = (
							L["|nBase on LootSpecManager, auto change your loot spec between bosses, support Raid and M+."]:gsub(
								"^|n",
								""
							)
						),
					}),
					togglePanel = {
						order = 2,
						type = "execute",
						name = L["Toggle Panel"],
						func = function()
							LSM:TogglePanel()
						end,
						disabled = function()
							return not E.db.mui.lootSpecManager.enable
						end,
					},
				},
			}, "enable"),
			autoCombatLog = module.ModuleCard("miscAutoCombatLog", {
				order = 45,
				name = L["Auto Combat Log"],
				desc = L["Turns combat logging on inside the chosen raids and dungeons and off again after you leave. A log you started yourself keeps running."],
				get = function(info)
					return E.db.mui.misc.autoCombatLog[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.autoCombatLog[info[#info]] = value
					MI:AutoCombatLog()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Turns combat logging on inside the chosen raids and dungeons and off again after you leave. A log you started yourself keeps running."],
					}),
					advanced = {
						order = 2,
						type = "toggle",
						name = _G.ADVANCED_COMBAT_LOGGING,
						desc = L["Turns this game setting on before logging starts, log sites need it."],
						disabled = AutoCombatLogDisabled,
					},
					raids = {
						order = 3,
						type = "group",
						name = _G.RAIDS,
						guiInline = true,
						disabled = AutoCombatLogDisabled,
						args = {
							raidFinder = {
								order = 1,
								type = "toggle",
								name = _G.PLAYER_DIFFICULTY3,
							},
							raidNormal = {
								order = 2,
								type = "toggle",
								name = _G.PLAYER_DIFFICULTY1,
							},
							raidHeroic = {
								order = 3,
								type = "toggle",
								name = _G.PLAYER_DIFFICULTY2,
							},
							raidMythic = {
								order = 4,
								type = "toggle",
								name = _G.PLAYER_DIFFICULTY6,
							},
						},
					},
					dungeons = {
						order = 4,
						type = "group",
						name = _G.DUNGEONS,
						guiInline = true,
						disabled = AutoCombatLogDisabled,
						args = {
							mythicDungeon = {
								order = 1,
								type = "toggle",
								name = _G.PLAYER_DIFFICULTY6,
							},
							mythicPlus = {
								order = 2,
								type = "toggle",
								name = L["Mythic+"],
								hidden = E.Forever,
							},
						},
					},
				},
			}, "enable"),
			dialogKeys = module.ModuleCard("miscDialogKeys", {
				order = 47,
				name = L["Dialog Keys"],
				get = function(info)
					return E.db.mui.misc.dialogKeys[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.dialogKeys[info[#info]] = value
					MI:DialogKeys()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Answer NPC windows from the keyboard: the dialog key accepts, continues and completes quests or picks the top choice of a gossip window, the number keys pick a numbered choice or reward."],
					}),
					-- Immersion hides Blizzard's gossip and quest windows and draws its own,
					-- where only the number keys are ours (see ImmersionTargets in DialogKeys.lua)
					immersionNote = {
						order = 1.5,
						type = "description",
						fontSize = "medium",
						name = F.String.Color(
							L["Immersion is loaded: in its window the number keys pick Immersion's choices and quest rewards, while Immersion's own accept key answers the window instead of the Dialog Key."],
							I.Enum.Colors.WARNING
						),
						hidden = function()
							return not C_AddOns.IsAddOnLoaded("Immersion")
						end,
					},
					key = {
						order = 2,
						type = "keybinding",
						name = L["Dialog Key"],
						desc = L["Presses the main button of the open NPC window. Only taken over while such a window is open and you are out of combat."],
						disabled = DialogKeysDisabled,
					},
					numbers = {
						order = 3,
						type = "toggle",
						name = L["Number Keys"],
						desc = L["The number keys 1-0, on the top row or the numpad, pick the numbered choices. The numbers show on the choices."],
						disabled = DialogKeysDisabled,
					},
					popups = {
						order = 4,
						type = "toggle",
						name = L["Confirm Popups"],
						desc = L["The dialog key also presses Yes on popups that confirm something you just did: abandoning a quest, binding an item on loot, equip or use, and replacing an enchant."],
						disabled = DialogKeysDisabled,
					},
					deathPopups = {
						order = 5,
						type = "toggle",
						name = L["Death Popups"],
						desc = L["The dialog key also answers the death popups: it releases your spirit (or uses a soulstone or Reincarnation when one is ready), accepts a resurrection and recovers your corpse."],
						disabled = DialogKeysDisabled,
					},
					groupPopups = {
						order = 6,
						type = "toggle",
						name = L["Group Popups"],
						desc = L["The dialog key also accepts group invites, summons and the instance lock popup."]
							.. "\n\n"
							.. F.String.Color(
								L["The dialog key is usually your jump key: a jump while such a popup is open accepts it."],
								I.Enum.Colors.WARNING
							),
						disabled = DialogKeysDisabled,
					},
					craft = {
						order = 7,
						type = "toggle",
						name = L["Craft Key"],
						desc = L["The dialog key presses Create while a profession window shows a recipe."],
						disabled = DialogKeysDisabled,
					},
				},
			}, "enable"),
			fishing = module.ModuleCard("miscFishing", {
				order = 47.5,
				name = L["Fishing Helper"],
				get = function(info)
					return E.db.mui.misc.fishing[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.fishing[info[#info]] = value
					MI:Fishing()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Your first Fishing cast starts a fishing session, which ends when you stop fishing for a while, enter combat or see a loading screen. During the session a double right-click recasts Fishing and the fishing sounds are louder."],
					}),
					easyCast = {
						order = 2,
						type = "toggle",
						name = L["Easy Cast"],
						desc = L["A double right-click on the game world casts Fishing again. Not while the mouse points at a unit or the bobber, the loot window is open or you are in combat."],
						disabled = function()
							return not E.db.mui.misc.fishing.enable
						end,
					},
					sound = {
						order = 3,
						type = "toggle",
						name = L["Fishing Sounds"],
						desc = L["Sets master and effects volume to 100%, keeps sound on in the background and mutes music and ambience, so you hear the bobber splash. Your own settings come back when the session ends."],
						disabled = function()
							return not E.db.mui.misc.fishing.enable
						end,
					},
					timeout = {
						order = 4,
						type = "range",
						name = L["Session Timeout"],
						desc = L["Seconds without a Fishing cast after which the session ends."],
						min = 10,
						max = 300,
						step = 5,
						disabled = function()
							return not E.db.mui.misc.fishing.enable
						end,
					},
				},
			}, "enable"),
			teleportPrompt = module.ModuleCard("miscTeleportPrompt", {
				order = 48,
				name = L["Teleport Prompt"],
				hidden = E.Forever,
				get = function(info)
					return E.db.mui.misc.teleportPrompt[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.teleportPrompt[info[#info]] = value
					MI:TeleportPrompt()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["After joining a Group Finder group for a current season dungeon, a small window offers the dungeon's teleport with one click. It hides when you enter the dungeon, leave the group or enter combat."],
					}),
				},
			}, "enable"),
			groupJoinInfo = module.ModuleCard("miscGroupJoinInfo", {
				order = 48.5,
				name = L["Group Join Info"],
				hidden = E.Forever,
				get = function(info)
					return E.db.mui.misc.groupJoinInfo[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.groupJoinInfo[info[#info]] = value
					MI:GroupJoinInfo()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = F.NewFeatureText(L["Enable"]),
						desc = L["After joining a group through the Group Finder, shows its location, difficulty and title."],
					}),
					window = {
						order = 2,
						type = "toggle",
						name = L["Window"],
						desc = L["Shows a small window. It hides on a click, when you leave the group or when you enter an instance."],
						disabled = function()
							return not E.db.mui.misc.groupJoinInfo.enable
						end,
					},
					message = {
						order = 3,
						type = "toggle",
						name = L["Chat Message"],
						disabled = function()
							return not E.db.mui.misc.groupJoinInfo.enable
						end,
					},
					keystones = {
						order = 4,
						type = "toggle",
						name = L["Matching Keystones"],
						desc = L["For a Mythic+ group, also shows which members have a keystone for its dungeon. This needs an addon on their side that shares the keystone, e.g. WindTools, Details! or BigWigs."],
						disabled = function()
							return not E.db.mui.misc.groupJoinInfo.enable
						end,
					},
					queues = {
						order = 5,
						type = "toggle",
						name = F.NewFeatureText(L["Queues"]),
						desc = L["Also covers the dungeon finder, the raid finder and PvP queues. The chat message comes when the queue pops, with your role and the bosses already defeated. The window shows once you are inside and also names the dungeon or battleground a random queue picked."],
						disabled = function()
							return not E.db.mui.misc.groupJoinInfo.enable
						end,
					},
					duration = {
						order = 6,
						type = "range",
						name = L["Duration"],
						desc = L["How long the window stays on screen, in seconds. At 0 it stays until you click it."],
						min = 0,
						max = 120,
						step = 5,
						disabled = function()
							local db = E.db.mui.misc.groupJoinInfo
							return not (db.enable and db.window)
						end,
					},
					test = {
						order = 7,
						type = "execute",
						name = L["Test"],
						func = function()
							MI:TestGroupJoinInfo()
						end,
						disabled = function()
							local db = E.db.mui.misc.groupJoinInfo
							return not (db.enable and db.window)
						end,
					},
				},
			}, "enable"),
			queueStatus = module.ModuleCard("miscQueueStatus", {
				order = 48.7,
				name = L["Queue Status"],
				hidden = E.Forever,
				get = function(info)
					return E.db.mui.misc.queueStatus[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.queueStatus[info[#info]] = value
					MI:QueueStatus()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = F.NewFeatureText(L["Enable"]),
						desc = L["Shows a small window while you are in a queue, so you no longer have to hover over the queue eye. It lists every queue with its time, the roles found so far and the average wait, for the raid finder each wing on its own. Covers the dungeon and raid finder, PvP and pet battles."],
					}),
					animation = {
						order = 2,
						type = "toggle",
						name = F.NewFeatureText(L["Animation"]),
						desc = L["The window slides in when you join a queue and slides out when you leave the last one."],
						disabled = function()
							return not E.db.mui.misc.queueStatus.enable
						end,
					},
				},
			}, "enable"),
			bulkBuy = module.ModuleCard("miscBulkBuy", {
				order = 49,
				name = L["Bulk Buy"],
				get = function(info)
					return E.db.mui.misc.bulkBuy[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.bulkBuy[info[#info]] = value
					MI:BulkBuy()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Shift-click on a vendor item opens a window to buy any amount, also more than one stack. It shows the total cost and how much fits in your bags, and asks before expensive purchases or ones paid with items or currencies."],
					}),
				},
			}, "enable"),
			lootConfirm = module.ModuleCard("miscLootConfirm", {
				order = 49.5,
				name = L["Auto-Confirm Bind on Pickup Rolls"],
				get = function(info)
					return E.db.mui.misc.lootConfirm[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.lootConfirm[info[#info]] = value
					if info[#info] ~= "enable" then
						return
					end
					if value then
						MI:LootConfirm()
					elseif MI:IsLootConfirmActive() then
						-- Blizzard's popup route only comes back with a reload
						E:StaticPopup_Show("CONFIG_RL")
					end
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Skips the bind on pickup confirmation after you roll on an item. Pick below which rolls skip it, all others still ask. Turning it off needs a reload, until then every roll asks."],
					}),
					need = {
						order = 2,
						type = "toggle",
						name = _G.NEED,
						disabled = function()
							return not E.db.mui.misc.lootConfirm.enable
						end,
					},
					greed = {
						order = 3,
						type = "toggle",
						name = _G.GREED,
						disabled = function()
							return not E.db.mui.misc.lootConfirm.enable
						end,
					},
					transmog = {
						order = 4,
						type = "toggle",
						name = _G.TRANSMOGRIFY,
						hidden = E.Forever,
						disabled = function()
							return not E.db.mui.misc.lootConfirm.enable
						end,
					},
				},
			}, "enable"),
			errorFilter = module.ModuleCard("miscErrorFilter", {
				order = 49.6,
				name = L["Error Filter"],
				get = function(info)
					return E.db.mui.misc.errorFilter[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.errorFilter[info[#info]] = value
					MI:ErrorFilter()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = F.NewFeatureText(L["Enable"]),
						desc = L["Hides the red error messages you pick below, together with their voice line, e.g. 'Not enough rage' or 'Spell is not ready yet'. All other errors still show."],
					}),
					combatOnly = {
						order = 2,
						type = "toggle",
						name = L["Only in Combat"],
						desc = L["Out of combat every error shows."],
						disabled = ErrorFilterDisabled,
					},
					resources = {
						order = 3,
						type = "toggle",
						name = L["Not Enough Resources"],
						desc = L["Not enough rage, energy, mana, runes, combo points and so on."],
						disabled = ErrorFilterDisabled,
					},
					cooldown = {
						order = 4,
						type = "toggle",
						name = L["Not Ready Yet"],
						desc = L["Spell, ability or item is not ready yet, another action is in progress."],
						disabled = ErrorFilterDisabled,
					},
					target = {
						order = 5,
						type = "toggle",
						name = L["No or Invalid Target"],
						desc = L["You have no target, invalid target, target is dead."],
						disabled = ErrorFilterDisabled,
					},
					range = {
						order = 6,
						type = "toggle",
						name = L["Range and Facing"],
						desc = L["Out of range, too close, not in line of sight, target needs to be in front of you."],
						disabled = ErrorFilterDisabled,
					},
					state = {
						order = 7,
						type = "toggle",
						name = L["Your State"],
						desc = L["Can't do that while moving, stunned, silenced, mounted and so on."],
						disabled = ErrorFilterDisabled,
					},
				},
			}, "enable"),
			blockInvites = module.ModuleCard("miscBlockInvites", {
				order = 49.7,
				name = L["Block Group Invites"],
				get = function(info)
					return E.db.mui.misc.blockInvites[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.blockInvites[info[#info]] = value
					MI:BlockInvites()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = F.NewFeatureText(L["Enable"]),
						desc = L["Declines group invites from strangers. Friends, Battle.net friends and guild members always get through. After you asked to join a group yourself, every invite gets through for two minutes."],
					}),
					message = {
						order = 2,
						type = "toggle",
						name = L["Chat Message"],
						desc = L["Shows in the chat who invited you."],
						disabled = function()
							return not E.db.mui.misc.blockInvites.enable
						end,
					},
				},
			}, "enable"),
			copyMog = module.ModuleCard("miscCopyMog", {
				order = 50,
				name = L["Copy Transmog"],
				desc = L["Adds a button to the character and inspect frame that allows you to copy a list of the currently transmogrified items."],
				get = function(info)
					return E.db.mui.misc.copyMog[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.copyMog[info[#info]] = value
					E:StaticPopup_Show("PRIVATE_RL")
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Adds a button to the character and inspect frame that allows you to copy a list of the currently transmogrified items."],
					}),
					ShowHideVisual = {
						order = 2,
						type = "toggle",
						name = L["Show/Hide Visual"],
						disabled = function()
							return not E.db.mui.misc.copyMog.enable
						end,
					},
					ShowIllusion = {
						order = 3,
						type = "toggle",
						name = L["Show Illusion"],
						desc = L["Show the illusion of the item in the list."],
						disabled = function()
							return not E.db.mui.misc.copyMog.enable
						end,
					},
				},
			}, "enable"),
		},
	}

	options.gameMenu = {
		order = 2,
		type = "group",
		name = L["Game Menu"],
		get = function(info)
			return E.db.mui.gameMenu[info[#info]]
		end,
		set = function(info, value)
			E.db.mui.gameMenu[info[#info]] = value
			E:StaticPopup_Show("CONFIG_RL")
		end,
		args = {
			header = {
				order = 0,
				type = "header",
				name = L["Game Menu"],
			},
			enable = module.ToggleCard({
				order = 1,
				name = L["Enable"],
				desc = L["Enable/Disable the MerathilisUI Style from the Blizzard Game Menu. (e.g. Pepe, Logo, Bars)"],
			}),
			showRandomPets = {
				order = 2,
				type = "toggle",
				name = L["Show Random Pets"],
				desc = L["Shows random battle pets"],
			},
			animations = {
				order = 2.5,
				type = "toggle",
				name = L["Fade In Content"],
				desc = L["Fades the info blocks in one after the other when the game menu opens."],
				-- Read every time the menu opens, no reload needed
				set = function(info, value)
					E.db.mui.gameMenu[info[#info]] = value
				end,
				hidden = function()
					return not E.db.mui.gameMenu.enable
				end,
			},
			bgColor = {
				order = 3,
				type = "color",
				name = L["Background Color"],
				hasAlpha = true,
				get = function(info)
					local t = E.db.mui.gameMenu[info[#info]]
					local d = P.gameMenu[info[#info]]
					return t.r, t.g, t.b, t.a, d.r, d.g, d.b, d.a
				end,
				set = function(info, r, g, b, a)
					local t = E.db.mui.gameMenu[info[#info]]
					t.r, t.g, t.b, t.a = r, g, b, a
				end,
				hidden = function()
					return not E.db.mui.gameMenu.enable
				end,
			},
			info = {
				order = 4,
				type = "group",
				name = L["Info"],
				guiInline = true,
				hidden = function()
					return not E.db.mui.gameMenu.enable
				end,
				args = {
					showCollections = {
						order = 1,
						type = "toggle",
						name = L["Show Collections"],
					},
					showWeeklyDevles = {
						order = 2,
						type = "toggle",
						name = L["Show Weekly Delves Keys"],
						hidden = E.Forever,
					},
					showGreatVault = {
						order = 2.1,
						type = "toggle",
						name = L["Show Great Vault"],
						desc = L["Shows your Great Vault progress for raids, dungeons and the world."],
					},
					showClock = {
						order = 2.2,
						type = "toggle",
						name = L["Show Clock"],
						desc = L["Shows the time, the date and the time until the weekly reset."],
						-- The clock is always built, it is only shown or hidden when the menu opens
						set = function(info, value)
							E.db.mui.gameMenu[info[#info]] = value
						end,
					},
					mythic = {
						order = 3,
						type = "group",
						name = L["Mythic+"],
						hidden = E.Forever,
						args = {
							showMythicKey = {
								order = 1,
								type = "toggle",
								name = L["Show Mythic+ Infos"],
							},
							showMythicScore = {
								order = 2,
								type = "toggle",
								name = L["Show Mythic+ Score"],
								disabled = function()
									return not E.db.mui.gameMenu.enable or not E.db.mui.gameMenu.showMythicKey
								end,
							},
							mythicHistoryLimit = {
								order = 3,
								type = "range",
								name = L["History Limit"],
								desc = L["Number of Mythic+ dungeons shown in the latest runs."],
								min = 1,
								max = 10,
								step = 1,
								get = function()
									return E.db.mui.gameMenu.mythicHistoryLimit
								end,
								set = function(_, value)
									E.db.mui.gameMenu.mythicHistoryLimit = value
								end,
								disabled = function()
									return not E.db.mui.gameMenu.enable or not E.db.mui.gameMenu.showMythicKey
								end,
							},
						},
					},
				},
			},
		},
	}

	options.scale = {
		order = 4,
		type = "group",
		name = L["Scale"],
		-- Shown but locked with the reason, instead of silently hiding the tab
		disabled = module.RequirementsDisabled(I.Requirements.AdditionalScaling),
		args = {
			header = {
				order = 0,
				type = "header",
				name = L["Scale"],
			},
			requirements = module.RequirementsNotice(I.Requirements.AdditionalScaling, 0.5),
			enable = module.ToggleCard({
				order = 1,
				name = L["Enable"],
				desc = L["Scales the character, dressing room, inspect, talent and collection frames on their own, independent of the UI scale."],
				get = function(_)
					return E.db.mui.scale.enable
				end,
				set = function(_, value)
					E.db.mui.scale.enable = value
					if value then
						MI:Scale()
					else
						E:StaticPopup_Show("CONFIG_RL")
					end
				end,
			}),
			characterGroup = {
				order = 3,
				type = "group",
				name = L["Character"],
				guiInline = true,
				hidden = function()
					return not E.db.mui.scale.enable
				end,
				args = {
					character = {
						order = 1,
						type = "range",
						name = L["Character Frame"],
						get = function(_)
							return E.db.mui.scale.characterFrame.scale
						end,
						set = function(_, value)
							E.db.mui.scale.characterFrame.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 2,
						step = 0.05,
					},
					dressingRoom = {
						order = 2,
						type = "range",
						name = L["Dressing Room"],
						get = function(_)
							return E.db.mui.scale.dressingRoom.scale
						end,
						set = function(_, value)
							E.db.mui.scale.dressingRoom.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 2,
						step = 0.05,
					},
					inspectFrame = {
						order = 3,
						type = "range",
						name = L["Inspect Frame"],
						disabled = function()
							return E.db.mui.scale.syncInspect.enable
						end,
						get = function(_)
							return E.db.mui.scale.inspectFrame.scale
						end,
						set = function(_, value)
							E.db.mui.scale.inspectFrame.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 2,
						step = 0.05,
					},
					syncInspect = {
						order = 4,
						type = "toggle",
						name = L["Sync Inspect"],
						desc = L["Toggling this on makes your inspect frame scale have the same value as the character frame scale."],
						get = function(_)
							return E.db.mui.scale.syncInspect.enable
						end,
						set = function(_, value)
							E.db.mui.scale.syncInspect.enable = value
							MI:Scale()
						end,
					},
				},
			},
			spacer1 = {
				order = 4,
				type = "description",
				name = " ",
			},
			otherGroup = {
				order = 5,
				type = "group",
				name = L["Other"],
				desc = L["Scale other frames.\n\n"],
				guiInline = true,
				hidden = function()
					return not E.db.mui.scale.enable
				end,
				args = {
					talents = {
						order = 1,
						type = "range",
						name = L["Talents"],
						get = function(_)
							return E.db.mui.scale.talents.scale
						end,
						set = function(_, value)
							E.db.mui.scale.talents.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 2,
						step = 0.05,
					},
					collections = {
						order = 2,
						type = "range",
						name = L["Collections"],
						get = function(_)
							return E.db.mui.scale.collections.scale
						end,
						set = function(_, value)
							E.db.mui.scale.collections.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 2,
						step = 0.05,
					},
					wardrobe = {
						order = 3,
						type = "range",
						name = L["Transmog Frame"],
						get = function(_)
							return E.db.mui.scale.wardrobe.scale
						end,
						set = function(_, value)
							E.db.mui.scale.wardrobe.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 2,
						step = 0.05,
					},
					auctionHouse = {
						order = 4,
						type = "range",
						name = L["Auction House"],
						get = function(_)
							return E.db.mui.scale.auctionHouse.scale
						end,
						set = function(_, value)
							E.db.mui.scale.auctionHouse.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 2,
						step = 0.05,
					},
					profession = {
						order = 5,
						type = "range",
						name = L["Profession"],
						get = function(_)
							return E.db.mui.scale.profession.scale
						end,
						set = function(_, value)
							E.db.mui.scale.profession.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 2,
						step = 0.05,
					},
					groupFinder = {
						order = 7,
						type = "range",
						name = L["Group Finder"],
						get = function(_)
							return E.db.mui.scale.groupFinder.scale
						end,
						set = function(_, value)
							E.db.mui.scale.groupFinder.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 3,
						step = 0.05,
					},
					itemUpgrade = {
						order = 8,
						type = "range",
						name = L["Item Upgrade"],
						get = function(_)
							return E.db.mui.scale.itemUpgrade.scale
						end,
						set = function(_, value)
							E.db.mui.scale.itemUpgrade.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 3,
						step = 0.05,
					},
					equipmentFlyout = {
						order = 9,
						type = "range",
						name = L["Equipment Flyout"],
						get = function(_)
							return E.db.mui.scale.equipmentFlyout.scale
						end,
						set = function(_, value)
							E.db.mui.scale.equipmentFlyout.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 3,
						step = 0.05,
					},
					vendor = {
						order = 10,
						type = "range",
						name = L["Vendor"],
						get = function(_)
							return E.db.mui.scale.vendor.scale
						end,
						set = function(_, value)
							E.db.mui.scale.vendor.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 3,
						step = 0.05,
					},
					classTrainer = {
						order = 11,
						type = "range",
						name = L["Class Trainer"],
						get = function(_)
							return E.db.mui.scale.classTrainer.scale
						end,
						set = function(_, value)
							E.db.mui.scale.classTrainer.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 3,
						step = 0.05,
					},
					gossip = {
						order = 12,
						type = "range",
						name = L["Gossip"],
						get = function(_)
							return E.db.mui.scale.gossip.scale
						end,
						set = function(_, value)
							E.db.mui.scale.gossip.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 3,
						step = 0.05,
					},
					quest = {
						order = 13,
						type = "range",
						name = L["Quest"],
						get = function(_)
							return E.db.mui.scale.quest.scale
						end,
						set = function(_, value)
							E.db.mui.scale.quest.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 3,
						step = 0.05,
					},
					mailbox = {
						order = 14,
						type = "range",
						name = L["Mailbox"],
						get = function(_)
							return E.db.mui.scale.mailbox.scale
						end,
						set = function(_, value)
							E.db.mui.scale.mailbox.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 3,
						step = 0.05,
					},
					friends = {
						order = 15,
						type = "range",
						name = L["Friends"],
						get = function(_)
							return E.db.mui.scale.friends.scale
						end,
						set = function(_, value)
							E.db.mui.scale.friends.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 3,
						step = 0.05,
					},
					encounterjournal = {
						order = 16,
						type = "range",
						name = L["Encounter Journal"],
						get = function(_)
							return E.db.mui.scale.encounterjournal.scale
						end,
						set = function(_, value)
							E.db.mui.scale.encounterjournal.scale = value
							MI:Scale()
						end,
						min = 0.5,
						max = 3,
						step = 0.05,
					},
				},
			},
		},
	}

	options.tags = {
		order = 5,
		type = "group",
		name = L["Tags"],
		args = {
			desc = {
				order = 1,
				type = "description",
				dialogControl = "MERTextCard",
				fontSize = "medium",
				name = function()
					-- Every tag Core/Tags.lua registers under our category, with its description
					local tags = {}
					for tagName, info in pairs(E.TagInfo) do
						if info.category == MER.Title then
							tinsert(
								tags,
								format("%s  %s", F.String.RGB("[" .. tagName .. "]", I.Colors.Accent), info.description)
							)
						end
					end
					sort(tags)

					return L["Add more oUF tags. You can use them on UnitFrames configuration."]
						.. "\n\n"
						.. tconcat(tags, "\n")
				end,
				arg = { title = L["Tags"] },
			},
			previewHeader = {
				order = 2,
				type = "header",
				name = _G.PREVIEW,
			},
			preview = {
				order = 3,
				type = "description",
				dialogControl = "MERTagPreview",
				name = "",
			},
		},
	}

	options.singingSockets = {
		order = 10,
		type = "group",
		name = L["Singing Sockets"],
		hidden = E.Forever,
		get = function(info)
			return E.db.mui.misc.singingSockets[info[#info]]
		end,
		set = function(info, value)
			E.db.mui.misc.singingSockets[info[#info]] = value
			E:StaticPopup_Show("CONFIG_RL")
		end,
		args = {
			enable = module.ToggleCard({
				order = 1,
				name = L["Singing Sockets"],
				desc = L["Adds a Singing sockets selection tool on the Socketing Frame."],
			}),
		},
	}

	options.groupFinder = {
		order = 6,
		type = "group",
		name = L["Group Finder"],
		hidden = E.Forever,
		get = function(info)
			return E.db.mui.misc.groupFinder[info[#info]]
		end,
		set = function(info, value)
			E.db.mui.misc.groupFinder[info[#info]] = value
			GF:DatabaseUpdate()
		end,
		args = {
			enable = module.ToggleCard({
				order = 1,
				name = L["Enable"],
				desc = L["Adds a few things to the Premade Groups list. Works together with the LFG List and Group Info features of WindTools."],
			}),
			credits = module.CreditsCard(2, "EllesmereUI"),
			list = {
				order = 3,
				type = "group",
				name = L["Group List"],
				guiInline = true,
				disabled = function()
					return not E.db.mui.misc.groupFinder.enable
				end,
				args = {
					leaver = {
						order = 1,
						type = "toggle",
						name = L["Leaver Mark"],
						desc = L["Keeps Blizzard's mark for players who left Mythic+ runs early visible above the role icons, also with the role icons of WindTools."],
					},
					missingRoles = {
						order = 2,
						type = "toggle",
						name = L["Missing Roles"],
						desc = L["Shows the roles a 5 player group still needs in its empty slots."],
					},
					nameColors = {
						order = 3,
						type = "toggle",
						name = L["Group Name Colors"],
						desc = L["Colors the names of groups that are new since your last search green, and those that declined you or that you are saved to red."],
					},
					memberTooltip = {
						order = 4,
						type = "toggle",
						name = L["Members In Tooltip"],
						desc = L["Lists the group members by role in the tooltip. With the Group Info tooltip of WindTools, only the names are added."],
					},
					memberIcons = {
						order = 5,
						type = "toggle",
						name = F.NewFeatureText(L["Member Icons"]),
						desc = L["Shows the specialization icon in front of each name in the tooltip instead of the class and specialization as text, or the class icon if the specialization is unknown."],
						disabled = function()
							return not E.db.mui.misc.groupFinder.enable or not E.db.mui.misc.groupFinder.memberTooltip
						end,
					},
					regionTags = {
						order = 6,
						type = "toggle",
						name = L["Region Tags"],
						desc = L["Shows where the group leader plays from after the activity: the region on US realms (NA, OCE, MEX, BRA), the realm language on EU realms (EN, DE, FR, ES, IT, PT, RU)."],
					},
					regionFlags = {
						order = 7,
						type = "toggle",
						name = L["Region Flags"],
						desc = L["Shows a flag instead of the region text."],
						disabled = function()
							return not E.db.mui.misc.groupFinder.enable or not E.db.mui.misc.groupFinder.regionTags
						end,
					},
					groupNotes = {
						order = 8,
						type = "toggle",
						name = L["Group Notes"],
						desc = L["Shows the note of a group in its row, after the play style. Blizzard only shows it in the tooltip."],
					},
				},
			},
			filter = {
				order = 5,
				type = "group",
				name = L["Filter Expression"],
				guiInline = true,
				disabled = function()
					return not E.db.mui.misc.groupFinder.enable
				end,
				args = {
					desc = {
						order = 1,
						type = "description",
						fontSize = "medium",
						name = L["Groups that don't match the expression are dimmed. Words: tanks, healers, dps, members, tankopen, healeropen, dpsopen, score (leader rating), ilvl (required item level), age (minutes), friends, voice, hasbl, hasbr, myclass and class names such as mage or dk. Combine them with and, or, not, comparisons (= != < <= > >=), + - * / and brackets."]
							.. "\n"
							.. format(
								L["Example: %s"],
								"|cffffd100healer = 0 and score >= 2500 and (hasbl or myclass = 0)|r"
							),
					},
					filterExpression = {
						order = 2,
						type = "input",
						name = L["Expression"],
						width = "full",
						set = function(_, value)
							local text = strtrim(value or "")
							local test, bad = GF:CompileFilter(text)
							if text ~= "" and not test then
								-- A typed "|" doubled, so it shows as typed instead of starting an escape
								local shown = gsub(tostring(bad), "|", "||")
								F.Print(format(L["Could not read the filter expression at: %s"], shown))
							end
							E.db.mui.misc.groupFinder.filterExpression = text
							GF:DatabaseUpdate()
						end,
					},
					status = {
						order = 3,
						type = "description",
						fontSize = "medium",
						name = function()
							local text = E.db.mui.misc.groupFinder.filterExpression
							if not text or text == "" then
								return L["No filter set."]
							end
							local test, bad = GF:CompileFilter(text)
							if test then
								return "|cff40ff40" .. L["The expression is valid."] .. "|r"
							end
							return "|cffff4040"
								.. format(
									L["Could not read the filter expression at: %s"],
									(gsub(tostring(bad), "|", "||"))
								)
								.. "|r"
						end,
					},
				},
			},
			applications = module.ModuleCard("groupFinderApplications", {
				order = 4,
				name = L["Mythic+ Applications"],
				desc = L["Counts your Mythic+ applications and shows how they ended in a bar on the Premade Groups page."],
				disabled = function()
					return not E.db.mui.misc.groupFinder.enable
				end,
				get = function(info)
					return E.db.mui.misc.groupFinder.applications[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.misc.groupFinder.applications[info[#info]] = value
					GF:DatabaseUpdate()
				end,
				args = {
					enable = {
						order = 1,
						type = "toggle",
						name = L["Enable"],
						desc = L["Counts your Mythic+ applications and shows how they ended in a bar on the Premade Groups page."],
					},
					scope = module.Segmented({
						order = 2,
						type = "select",
						name = L["Show"],
						values = {
							session = L["Session"],
							character = L["Character"],
							account = L["Account"],
						},
						disabled = function()
							return not E.db.mui.misc.groupFinder.enable
								or not E.db.mui.misc.groupFinder.applications.enable
						end,
					}, { "session", "character", "account" }),
					resetSession = module.ResetButton({
						order = 3,
						type = "execute",
						name = L["Reset Session"],
						func = function()
							GF:ResetApplications("session")
						end,
					}),
					resetCharacter = module.ResetButton({
						order = 4,
						type = "execute",
						name = L["Reset Character"],
						func = function()
							GF:ResetApplications("character")
						end,
					}),
					resetAccount = module.ResetButton({
						order = 5,
						type = "execute",
						name = L["Reset Account"],
						confirm = true,
						func = function()
							GF:ResetApplications("account")
						end,
					}),
				},
			}, "enable"),
		},
	}

	options.auctionFavorites = {
		order = 7,
		type = "group",
		name = L["Auction Favorites"],
		get = function(info)
			return E.global.mui.auctionFavorites[info[#info]]
		end,
		set = function(info, value)
			E.global.mui.auctionFavorites[info[#info]] = value
			E:StaticPopup_Show("PRIVATE_RL")
		end,
		args = {
			enable = module.ToggleCard({
				order = 1,
				name = L["Enable"],
				desc = L["Shares your auction house favorites between all characters of the account. Changes are applied when you open the auction house."],
			}),
			count = module.TextCard(2, function()
				return format(L["Favorites in the account list: %d"], MI:AuctionFavorites_Count())
			end),
			presets = {
				order = 3,
				type = "group",
				name = L["Season Consumables"],
				guiInline = true,
				get = function(info)
					return E.global.mui.auctionFavorites.presets[info[#info]]
				end,
				set = function(info, value)
					E.global.mui.auctionFavorites.presets[info[#info]] = value
				end,
				disabled = function()
					return not E.global.mui.auctionFavorites.enable
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Season Consumables"],
						desc = L["Keeps the flasks, potions, gems and weapon oils of the current raid and Mythic+ season as favorites. Items of past seasons are taken off again after an update. Unfavorite an item to keep it off."],
					}),
					categories = {
						order = 2,
						type = "multiselect",
						name = L["Categories"],
						get = function(_, key)
							return E.global.mui.auctionFavorites.presets.categories[key]
						end,
						set = function(_, key, value)
							E.global.mui.auctionFavorites.presets.categories[key] = value
						end,
						disabled = function()
							return not E.global.mui.auctionFavorites.enable
								or not E.global.mui.auctionFavorites.presets.enable
						end,
						values = {
							flasks = L["Flasks"],
							potions = L["Potions"],
							gems = L["Gems"],
							weaponOils = L["Weapon Oils"],
						},
					},
				},
			},
			removeOldExpansions = module.ResetButton({
				order = 4,
				type = "execute",
				name = L["Remove Older Expansions"],
				desc = L["Unfavorites consumables, gems, trade goods and item enhancements of older expansions on all characters. Equipment, recipes, pets, mounts and decor are kept."],
				confirm = true,
				disabled = function()
					return not E.global.mui.auctionFavorites.enable
				end,
				func = function()
					local removedCount, unresolvedCount = MI:AuctionFavorites_RemoveOldExpansions()
					F.Print(format(L["Removed %d favorites of older expansions."], removedCount))
					if unresolvedCount > 0 then
						F.Print(format(L["%d items are still loading, click again in a moment."], unresolvedCount))
					end
				end,
			}),
			reset = module.ResetButton({
				order = 5,
				type = "execute",
				name = L["Reset Account List"],
				desc = L["Forgets the shared favorites. The favorites of your characters stay as they are."],
				confirm = true,
				func = function()
					MI:AuctionFavorites_Reset()
				end,
			}),
		},
	}

	-- Player Aliases: Modules/Misc/PlayerAliases.lua, shown by the [name:MER:alias] tags
	local selectedAlias

	local function PlayerAliasesDisabled()
		return not E.global.mui.playerAliases.enable
	end

	F.MarkTabAsNew("playerAliases")
	options.playerAliases = {
		order = 12,
		type = "group",
		name = L["Player Aliases"],
		args = {
			enable = module.ToggleCard({
				order = 1,
				name = F.NewFeatureText(L["Enable"]),
				desc = L["Adds 'Set Alias' to the right-click menu of players. The alias shows on your unit frames with the tags [name:MER:alias] or [name:MER:alias:gradient], put one of them into a name text of the frames. Aliases are shared by all your characters."],
				get = function()
					return E.global.mui.playerAliases.enable
				end,
				set = function(_, value)
					E.global.mui.playerAliases.enable = value
					MI:PlayerAliases()
					MI:RefreshPlayerAliasTags()
				end,
			}),
			list = {
				order = 2,
				type = "group",
				name = L["Aliases"],
				guiInline = true,
				disabled = PlayerAliasesDisabled,
				args = {
					add = {
						order = 1,
						type = "input",
						name = L["Add Player"],
						desc = L["Name of the player, with '-Realm' for another realm."],
						get = function()
							return ""
						end,
						set = function(_, value)
							local key = MI:GetPlayerAliasKey(strtrim(value or ""))
							if key then
								selectedAlias = key
							end
						end,
					},
					player = {
						order = 2,
						type = "select",
						name = L["Player"],
						values = function()
							local values = {}
							for key, alias in pairs(E.global.mui.playerAliases.list) do
								values[key] = format("%s (%s)", key, alias)
							end
							if selectedAlias and not values[selectedAlias] then
								values[selectedAlias] = selectedAlias
							end
							return values
						end,
						get = function()
							return selectedAlias
						end,
						set = function(_, value)
							selectedAlias = value
						end,
					},
					alias = {
						order = 3,
						type = "input",
						name = L["Alias"],
						desc = L["Leave it empty to remove the alias."],
						disabled = function()
							return PlayerAliasesDisabled() or not selectedAlias
						end,
						get = function()
							return selectedAlias and E.global.mui.playerAliases.list[selectedAlias] or ""
						end,
						set = function(_, value)
							MI:SetPlayerAlias(selectedAlias, value)
						end,
					},
					delete = {
						order = 4,
						type = "execute",
						name = L["Delete"],
						disabled = function()
							return PlayerAliasesDisabled()
								or not (selectedAlias and E.global.mui.playerAliases.list[selectedAlias])
						end,
						func = function()
							MI:SetPlayerAlias(selectedAlias, nil)
							selectedAlias = nil
						end,
					},
				},
			},
		},
	}

	options.raidInfo = {
		order = 11,
		type = "group",
		name = L["Raid Info Frame"],
		get = function(info)
			return E.db.mui.misc.raidInfo[info[#info]]
		end,
		set = function(info, value)
			E.db.mui.misc.raidInfo[info[#info]] = value
			RIF:DatabaseUpdate()
		end,
		args = {
			enable = module.ToggleCard({
				order = 1,
				name = L["Enable"],
				desc = MER.Title
					.. L[" provides a Raid Info Frame that shows a list of players per role in your raid."],
			}),
			credits = module.CreditsCard(2, "|cff1784d1ElvUI|r |cffffffffToxi|r|cff18a8ffUI|r"),
			toggle = {
				order = 3,
				type = "execute",
				name = L["Toggle"],
				desc = L["Temporarily shows the frame even outside of a raid for easier customization."],
				func = function()
					RIF:ToggleFrame()
				end,
				disabled = function()
					return not E.db.mui.misc.raidInfo.enable
				end,
			},
			customization = {
				order = 4,
				type = "group",
				name = L["Customization"],
				guiInline = true,
				disabled = function()
					return not E.db.mui.misc.raidInfo.enable
				end,
				args = {
					header = {
						order = 0,
						type = "header",
						name = L["Customization"],
					},
					size = {
						order = 1,
						type = "range",
						name = L["Size"],
						desc = L["Set the size of the text and icons."],
						min = 8,
						max = 64,
						step = 1,
						get = function()
							return E.db.mui.misc.raidInfo.size
						end,
						set = function(_, value)
							E.db.mui.misc.raidInfo.size = value
							RIF:UpdateSize()
						end,
					},
					padding = {
						order = 2,
						type = "range",
						name = L["Padding"],
						desc = L["Set the outside padding of the frame."],
						min = 0,
						max = 32,
						step = 1,
						get = function()
							return E.db.mui.misc.raidInfo.padding
						end,
						set = function(_, value)
							E.db.mui.misc.raidInfo.padding = value
							RIF:UpdateSpacing()
						end,
					},
					spacing = {
						order = 3,
						type = "range",
						name = L["Spacing"],
						desc = L["Set the spacing between the icons."],
						min = 0,
						max = 32,
						step = 1,
						get = function()
							return E.db.mui.misc.raidInfo.spacing
						end,
						set = function(_, value)
							E.db.mui.misc.raidInfo.spacing = value
							RIF:UpdateSpacing()
						end,
					},
					backdropColor = {
						order = 4,
						type = "color",
						name = L["Backdrop Color"],
						desc = L["Set the backdrop color of the frame."],
						get = function()
							local db = E.db.mui.misc.raidInfo.backdropColor
							local default = P.misc.raidInfo.backdropColor
							return db.r, db.g, db.b, db.a, default.r, default.g, default.b, default.a
						end,
						set = function(_, r, g, b, a)
							local db = E.db.mui.misc.raidInfo.backdropColor
							db.r, db.g, db.b, db.a = r, g, b, a
							RIF:UpdateBackdrop()
						end,
					},
					hideInCombat = {
						order = 5,
						type = "toggle",
						name = L["Hide In Combat"],
						desc = L["Hides the frame while in combat."],
						get = function()
							return E.db.mui.misc.raidInfo.hideInCombat
						end,
						set = function(_, value)
							E.db.mui.misc.raidInfo.hideInCombat = value
							RIF:UpdateVisibility()
						end,
					},
					roleIcons = {
						order = 6,
						type = "select",
						name = L["Style"],
						desc = L["Change the look of the icons"],
						get = function()
							return E.db.mui.elvUIIcons.roleIcons.theme
						end,
						set = function(_, value)
							E.db.mui.elvUIIcons.roleIcons.theme = value
							RIF:UpdateIcons()
						end,
						values = {
							["MERATHILISUI"] = MER.Title .. " Style",
							["MATERIAL"] = "Material",
							["SUNUI"] = "SUNUI",
							["SVUI"] = "SVUI",
							["GLOW"] = "GLOW",
							["CUSTOM"] = "CUSTOM",
							["GRAVED"] = "GRAVED",
							["ElvUI"] = "ElvUI",
							-- SVG icons need 12.1+
							["VECTOR"] = F.SupportsSVG() and "Vector" or nil,
						},
					},
				},
			},
		},
	}

	module.ModuleCard("miscGameMenuMythic", options.gameMenu.args.info.args.mythic, "showMythicKey")
	module.ActionCard(options.raidInfo.args.toggle, { icon = I.Media.Icons.Categories.info, relWidth = 0.5 })
end)
