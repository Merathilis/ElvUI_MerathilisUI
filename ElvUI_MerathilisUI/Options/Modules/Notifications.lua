local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

-- Built on the first open of the options, see module:AddOptions in Options/Core.lua
module:AddOptions(function()
	local options = module.options.modules.args

	local function Disabled()
		return not E.db.mui.notification.enable
	end

	-- Own disabled replaces the group's, so the children repeat the module state
	local function SectionDisabled(section)
		return function()
			return Disabled() or not E.db.mui.notification[section].enable
		end
	end

	options.Notification = {
		type = "group",
		name = module:AddCategorieIcon(L["Notification"], "notifications"),
		get = function(info)
			return E.db.mui.notification[info[#info]]
		end,
		set = function(info, value)
			E.db.mui.notification[info[#info]] = value
			if info[#info] == "enable" and value then
				E:StaticPopup_Show("CONFIG_RL")
			end
			MER:GetModule("MER_Notification"):UpdateEvents()
		end,
		args = {
			header = {
				order = 0,
				type = "header",
				name = L["Notification"],
			},
			enable = module.ToggleCard({
				order = 1,
				name = L["Enable"],
				desc = L["Shows small toast notifications for new mail, invites, guild events, paragon rewards and more."],
				image = I.Media.Icons.Categories.notifications,
			}),
			credits = module.CreditsCard(2, "RealUI - Nibelheim, Gethe"),
			desc = {
				order = 3,
				type = "description",
				fontSize = "small",
				name = L["Here you can enable/disable the different notification types."],
				disabled = Disabled,
			},
			preview = module.PreviewOption(3.5, "MERNotificationPreview", "notification"),
			testNotification = module.ActionCard({
				order = 4,
				type = "execute",
				name = L["Test Notification"],
				desc = L["Sends an example toast notification."],
				func = function()
					MER:GetModule("MER_Notification"):DisplayToast(
						F.cOption("MerathilisUI:", "gradient"),
						L["This is an example of a notification."],
						function()
							F.Print("Banner clicked!")
						end,
						"INTERFACE\\ICONS\\SPELL_FROST_ARCTICWINDS",
						0.08,
						0.92,
						0.08,
						0.92
					)
				end,
				disabled = Disabled,
			}, { icon = I.Media.Icons.Categories.notifications, compact = true }),
			noSound = {
				order = 5,
				type = "toggle",
				name = L["No Sounds"],
				disabled = Disabled,
			},
			mail = {
				order = 6,
				type = "toggle",
				name = L["Enable Mail"],
				disabled = Disabled,
			},
			invites = {
				order = 7,
				type = "toggle",
				name = L["Enable Invites"],
				disabled = Disabled,
			},
			guildEvents = {
				order = 8,
				type = "toggle",
				name = L["Enable Guild Events"],
				disabled = Disabled,
			},
			paragon = {
				order = 9,
				type = "toggle",
				name = L["MISC_PARAGON"],
				disabled = Disabled,
			},
			quickJoin = {
				order = 10,
				type = "toggle",
				name = L["Quick Join"],
				hidden = E.Forever,
				disabled = Disabled,
			},
			callToArms = {
				order = 11,
				type = "toggle",
				name = _G.BATTLEGROUND_HOLIDAY,
				hidden = E.Forever,
				disabled = Disabled,
			},
			bags = {
				order = 12,
				type = "toggle",
				name = L["Bags Full"],
				disabled = Disabled,
			},
			greatVault = {
				order = 13,
				type = "toggle",
				name = L["Great Vault"],
				hidden = E.Forever,
				disabled = Disabled,
			},
			badGear = {
				order = 14,
				type = "toggle",
				name = F.NewFeatureText(L["Check your gear"]),
				desc = L["Warns when you enter a dungeon, raid or other instance while still wearing fishing, fun or teleport gear."],
				disabled = Disabled,
			},
			currencyWarning = {
				order = 15,
				type = "group",
				name = L["Currency Cap Warning"],
				guiInline = true,
				get = function(info)
					return E.db.mui.notification.currencyWarning[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.notification.currencyWarning[info[#info]] = value
					MER:GetModule("MER_Notification"):UpdateEvents()
				end,
				disabled = Disabled,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Track any currency by ID and get a toast once it nears its weekly or total cap."],
					}),
					threshold = {
						order = 2,
						type = "range",
						name = L["Warn at (%)"],
						disabled = SectionDisabled("currencyWarning"),
						min = 50,
						max = 99,
						step = 1,
					},
				},
			},
			banner = {
				order = 16,
				type = "group",
				name = L["Banner"],
				guiInline = true,
				get = function(info)
					return E.db.mui.notification.banner[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.notification.banner[info[#info]] = value
					MER:GetModule("MER_Notification"):UpdateEvents()
				end,
				disabled = Disabled,
				args = {
					desc = {
						order = 0,
						type = "description",
						fontSize = "small",
						name = L["Big banners at the top of the screen for level ups, new zones and reputation ranks. They replace the game's own zone text and level-up toasts."],
					},
					levelUp = {
						order = 1,
						type = "toggle",
						name = L["Level Up"],
					},
					zone = {
						order = 2,
						type = "toggle",
						name = L["Zone"],
					},
					reputation = {
						order = 3,
						type = "toggle",
						name = _G.REPUTATION,
					},
					cityArt = {
						order = 3.5,
						type = "toggle",
						name = L["City Background"],
						desc = L["In a capital the zone banner shows the city's map art in the background."],
						disabled = function()
							return Disabled() or not E.db.mui.notification.banner.zone
						end,
					},
					duration = {
						order = 4,
						type = "range",
						name = L["Duration"],
						desc = L["How long a banner stays on screen, in seconds."],
						min = 2,
						max = 10,
						step = 0.5,
					},
					backdropAlpha = {
						order = 4.5,
						type = "range",
						name = L["Backdrop Alpha"],
						min = 0,
						max = 1,
						step = 0.05,
						isPercent = true,
					},
					tests = {
						order = 5,
						type = "group",
						name = "",
						inline = true,
						args = {
							testLevelUp = module.ActionCard({
								order = 1,
								name = L["Test Level Up"],
								desc = L["Shows the level-up banner for your current level."],
								func = function()
									MER:GetModule("MER_Notification"):TestBanner("levelUp")
								end,
							}, { icon = I.Media.Icons.Categories.notifications, compact = true }),
							testZone = module.ActionCard({
								order = 2,
								name = L["Test Zone"],
								desc = L["Shows the zone banner for where you are."],
								func = function()
									MER:GetModule("MER_Notification"):TestBanner("zone")
								end,
							}, { icon = I.Media.Icons.Categories.notifications, compact = true }),
							testReputation = module.ActionCard({
								order = 3,
								name = L["Test Reputation"],
								desc = L["Shows the reputation banner for your watched faction."],
								func = function()
									MER:GetModule("MER_Notification"):TestBanner("reputation")
								end,
							}, { icon = I.Media.Icons.Categories.notifications, compact = true }),
						},
					},
				},
			},
			mentions = {
				order = 18,
				type = "group",
				name = L["Chat Mentions"],
				guiInline = true,
				get = function(info)
					return E.db.mui.notification.mentions[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.notification.mentions[info[#info]] = value
					MER:GetModule("MER_Notification"):UpdateEvents()
				end,
				disabled = Disabled,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Shows a toast when your name or one of your keywords comes up in chat. Click the toast to answer in the same channel."],
					}),
					keywords = {
						order = 2,
						type = "input",
						name = L["Keywords"],
						desc = L["Comma separated list of words that trigger a toast. %MYNAME% stands for your character name."],
						width = "full",
						disabled = SectionDisabled("mentions"),
					},
					hideInCombat = {
						order = 3,
						type = "toggle",
						name = L["Hide in Combat"],
						disabled = SectionDisabled("mentions"),
					},
					channels = {
						order = 4,
						type = "group",
						name = L["Channels"],
						inline = true,
						disabled = SectionDisabled("mentions"),
						args = {
							guild = {
								order = 1,
								type = "toggle",
								name = _G.CHAT_MSG_GUILD,
							},
							officer = {
								order = 2,
								type = "toggle",
								name = _G.CHAT_MSG_OFFICER,
							},
							party = {
								order = 3,
								type = "toggle",
								name = _G.CHAT_MSG_PARTY,
							},
							raid = {
								order = 4,
								type = "toggle",
								name = _G.CHAT_MSG_RAID,
							},
							instance = {
								order = 5,
								type = "toggle",
								name = _G.INSTANCE_CHAT,
							},
							say = {
								order = 6,
								type = "toggle",
								name = L["Say / Yell"],
							},
							channel = {
								order = 7,
								type = "toggle",
								name = L["Chat Channels"],
								desc = L["General, Trade and custom channels."],
							},
							whisper = {
								order = 8,
								type = "toggle",
								name = _G.WHISPER,
								desc = L["Every whisper shows a toast, no keyword needed."],
							},
						},
					},
				},
			},
			vignette = {
				order = 20,
				type = "group",
				name = L["Vignette"],
				guiInline = true,
				get = function(info)
					return E.db.mui.notification.vignette[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.notification.vignette[info[#info]] = value
					MER:GetModule("MER_Notification"):UpdateEvents()
				end,
				disabled = Disabled,
				args = {
					enable = {
						order = 1,
						type = "toggle",
						name = L["Enable"],
					},
					print = {
						order = 2,
						type = "toggle",
						name = L["Vignette Print"],
						disabled = SectionDisabled("vignette"),
					},
					timeOut = {
						order = 3,
						type = "range",
						name = L["Time Out"],
						disabled = SectionDisabled("vignette"),
						desc = L["How long a vignette of the same time should not be notified. In seconds"],
						min = 5,
						max = 120,
						step = 1,
					},
					inGroup = {
						order = 4,
						type = "toggle",
						name = F.NewFeatureText(L["Also in Groups"]),
						desc = L["Announce vignettes in a party or raid as well. Otherwise they are only announced while you play alone."],
						disabled = SectionDisabled("vignette"),
					},
					flash = {
						order = 5,
						type = "toggle",
						name = F.NewFeatureText(L["Flash Taskbar"]),
						desc = L["Flash the game's taskbar icon when a vignette is announced while the game is in the background."],
						disabled = SectionDisabled("vignette"),
					},
					model = {
						order = 5.5,
						type = "toggle",
						name = F.NewFeatureText(L["Rare Portrait"]),
						desc = L["Show a 3D portrait of the rare in its toast, with the vignette icon in the corner. The icon stays when the game has not loaded the rare yet."],
						disabled = SectionDisabled("vignette"),
					},
					hint = {
						order = 6,
						type = "description",
						name = F.NewFeatureTrailingText(
							L["Click a vignette toast to set a waypoint to it, right click it to never announce that vignette again."]
						),
						dialogControl = "MERNewFeatureLabel",
						width = "full",
					},
					types = {
						order = 7,
						type = "group",
						inline = true,
						name = L["Vignette Types"],
						disabled = SectionDisabled("vignette"),
						args = {},
					},
				},
			},
			fontSettings = {
				order = 40,
				type = "group",
				name = L["Font"],
				guiInline = true,
				args = {
					titleFont = {
						order = 1,
						type = "group",
						name = L["Title Font"],
						get = function(info)
							return E.db.mui.notification.titleFont[info[#info]]
						end,
						set = function(info, value)
							E.db.mui.notification.titleFont[info[#info]] = value
						end,
						args = {
							name = {
								order = 1,
								type = "select",
								dialogControl = "LSM30_Font",
								name = L["Font"],
								values = E.LSM:HashTable("font"),
							},
							size = {
								order = 3,
								name = L["Size"],
								type = "range",
								min = 5,
								max = 60,
								step = 1,
							},
							style = {
								order = 2,
								type = "select",
								name = L["Outline"],
								values = MER.Values.FontFlags,
								sortByValue = true,
							},
						},
					},
					textFont = {
						order = 2,
						type = "group",
						name = L["Text Font"],
						get = function(info)
							return E.db.mui.notification.textFont[info[#info]]
						end,
						set = function(info, value)
							E.db.mui.notification.textFont[info[#info]] = value
						end,
						args = {
							name = {
								order = 1,
								type = "select",
								dialogControl = "LSM30_Font",
								name = L["Font"],
								values = E.LSM:HashTable("font"),
							},
							size = {
								order = 3,
								name = L["Size"],
								type = "range",
								min = 5,
								max = 60,
								step = 1,
							},
							style = {
								order = 2,
								type = "select",
								name = L["Outline"],
								values = MER.Values.FontFlags,
								sortByValue = true,
							},
						},
					},
				},
			},
		},
	}

	do
		local LSM = E.Libs.LSM

		local notification = MER:GetModule("MER_Notification")

		-- Game sounds first, then the LibSharedMedia sounds by name
		local function SoundValues()
			local values = {}
			for _, sound in ipairs(notification.VignetteGameSounds) do
				values["game:" .. sound.id] = format("|cff00c0fa%s|r", sound.name)
			end
			for name in pairs(LSM:HashTable("sound")) do
				values[name] = name
			end
			return values
		end

		local function SoundSorting()
			local sorting = {}
			for _, sound in ipairs(notification.VignetteGameSounds) do
				tinsert(sorting, "game:" .. sound.id)
			end
			local names = {}
			for name in pairs(LSM:HashTable("sound")) do
				tinsert(names, name)
			end
			sort(names)
			for _, name in ipairs(names) do
				tinsert(sorting, name)
			end
			return sorting
		end

		local typeNames = {
			{ key = "rare", name = L["Rares"] },
			{ key = "treasure", name = L["Treasures"] },
			{ key = "event", name = L["Events"] },
		}

		local typeArgs = options.Notification.args.vignette.args.types.args
		for index, entry in ipairs(typeNames) do
			local key = entry.key

			typeArgs[key] = {
				order = index * 2 - 1,
				type = "toggle",
				name = F.NewFeatureText(entry.name),
				get = function()
					return E.db.mui.notification.vignette.types[key]
				end,
				set = function(_, value)
					E.db.mui.notification.vignette.types[key] = value
				end,
			}

			typeArgs[key .. "Sound"] = {
				order = index * 2,
				type = "select",
				name = L["Sound"],
				values = SoundValues,
				sorting = SoundSorting,
				disabled = function()
					return SectionDisabled("vignette")() or not E.db.mui.notification.vignette.types[key]
				end,
				get = function()
					return E.db.mui.notification.vignette.sounds[key]
				end,
				set = function(_, value)
					E.db.mui.notification.vignette.sounds[key] = value
					notification:PlayVignetteSound(value)
				end,
			}
		end
	end

	do
		local selectedKey
		local tempID

		options.Notification.args.vignette.args.blacklist = {
			order = 10,
			type = "group",
			inline = true,
			name = L["Blacklist"],
			disabled = SectionDisabled("vignette"),
			args = {
				name = {
					order = 1,
					type = "input",
					name = L["Vignette ID"],
					get = function()
						return tempID and tostring(tempID) or ""
					end,
					set = function(_, value)
						tempID = tonumber(value)
					end,
				},
				addButton = {
					order = 3,
					type = "execute",
					name = L["Add"],
					func = function()
						if tempID then
							E.db.mui.notification.vignette.blacklist[tempID] = true
							tempID = nil
						else
							F.Print(L["Please set the ID first."])
						end
					end,
				},
				spacer = {
					order = 4,
					type = "description",
					name = " ",
					width = "full",
				},
				listTable = {
					order = 5,
					type = "select",
					name = L["Ignored Vignettes"],
					get = function()
						return selectedKey
					end,
					set = function(_, value)
						selectedKey = value
					end,
					values = function()
						local result = {}
						for id, blocked in pairs(E.db.mui.notification.vignette.blacklist) do
							if blocked then
								-- Vignettes ignored from a toast keep their name
								result[id] = type(blocked) == "string" and format("%s (%d)", blocked, id) or tostring(id)
							end
						end
						return result
					end,
				},
				deleteButton = {
					order = 6,
					type = "execute",
					name = L["Delete"],
					func = function()
						if selectedKey then
							E.db.mui.notification.vignette.blacklist[selectedKey] = false
							selectedKey = nil
						end
					end,
				},
			},
		}
	end

	do
		local selectedKey

		options.Notification.args.currencyWarning.args.list = {
			order = 3,
			type = "group",
			inline = true,
			name = L["Tracked Currencies"],
			disabled = SectionDisabled("currencyWarning"),
			args = {
				name = {
					order = 1,
					type = "input",
					name = L["Currency ID"],
					desc = L["Enter a currency ID and press Enter to add it."],
					get = function()
						return ""
					end,
					set = function(_, value)
						local id = tonumber(value)
						local currencyInfo = id and C_CurrencyInfo.GetCurrencyInfo(id)
						if currencyInfo and currencyInfo.name and currencyInfo.name ~= "" then
							E.db.mui.notification.currencyWarning.list[id] = true
							MER:GetModule("MER_Notification"):UpdateEvents()
						else
							F.Print(L["Unknown or undiscovered currency ID."])
						end
					end,
				},
				spacer = {
					order = 4,
					type = "description",
					name = " ",
					width = "full",
				},
				listTable = {
					order = 5,
					type = "select",
					name = L["Currency List"],
					width = 1.3,
					itemControl = "MERDropdownItemIcon",
					get = function()
						return selectedKey
					end,
					set = function(_, value)
						selectedKey = value
					end,
					values = function()
						local result = {}
						for currencyID in pairs(E.db.mui.notification.currencyWarning.list) do
							local currencyInfo = C_CurrencyInfo.GetCurrencyInfo(currencyID)
							result[currencyID] = currencyInfo
									and currencyInfo.name
									and format("%s (%d)", currencyInfo.name, currencyID)
								or currencyID
						end
						return result
					end,
				},
				deleteButton = {
					order = 6,
					type = "execute",
					name = L["Delete"],
					func = function()
						if selectedKey then
							E.db.mui.notification.currencyWarning.list[selectedKey] = nil
							selectedKey = nil
							MER:GetModule("MER_Notification"):UpdateEvents()
						end
					end,
				},
			},
		}
	end

	local fontArgs = options.Notification.args.fontSettings.args
	module.CogGroup(
		fontArgs,
		"titleFont",
		module.FontSummary(function()
			return E.db.mui.notification.titleFont
		end)
	)
	module.CogGroup(
		fontArgs,
		"textFont",
		module.FontSummary(function()
			return E.db.mui.notification.textFont
		end)
	)

	module.ModuleCard("notificationCurrencyWarning", options.Notification.args.currencyWarning, "enable")
	module.ModuleCard("notificationMentions", options.Notification.args.mentions, "enable")
	module.ModuleCard("notificationVignette", options.Notification.args.vignette, "enable")
end)
