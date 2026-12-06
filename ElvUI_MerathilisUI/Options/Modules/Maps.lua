local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

-- Built on the first open of the options, see module:AddOptions in Options/Core.lua
module:AddOptions(function()
	local options = module.options.modules.args

	-- The Minimap button bars share one anchor/size/spacing block. getBar() returns
	-- the settings table of the bar the block belongs to; the toggles above it keep
	-- the group's own get/set, so the block brings its own.
	local barCount = 0
	local function AddMinimapBarLayout(args, getBar)
		local function get(info)
			return getBar()[info[#info]]
		end

		local function set(info, value)
			getBar()[info[#info]] = value
			F.Event.TriggerEvent("MinimapButtons.SettingsUpdate")
		end

		local layout = {
			layoutSpacer = {
				order = 20,
				type = "description",
				name = "",
			},
			point = {
				order = 21,
				type = "select",
				name = L["Anchor Point"],
				get = get,
				set = set,
				values = {
					TOPLEFT = L["Top Left"],
					TOP = L["Top"],
					TOPRIGHT = L["Top Right"],
					LEFT = L["Left"],
					RIGHT = L["Right"],
					BOTTOMLEFT = L["Bottom Left"],
					BOTTOM = L["Bottom"],
					BOTTOMRIGHT = L["Bottom Right"],
				},
			},
			growth = module.Segmented({
				order = 22,
				type = "select",
				name = L["Growth Direction"],
				desc = L["Which way the bar extends as buttons are added."],
				get = get,
				set = set,
				values = {
					DOWN = L["Down"],
					UP = L["Up"],
					LEFT = L["Left"],
					RIGHT = L["Right"],
				},
			}, { "DOWN", "UP", "LEFT", "RIGHT" }),
			size = {
				order = 23,
				type = "range",
				name = L["Size"],
				get = get,
				set = set,
				min = 14,
				max = 40,
				step = 1,
			},
			spacing = {
				order = 24,
				type = "range",
				name = L["Spacing"],
				get = get,
				set = set,
				min = 0,
				max = 20,
				step = 1,
			},
			xOffset = {
				order = 25,
				type = "range",
				name = L["X-Offset"],
				get = get,
				set = set,
				min = -100,
				max = 100,
				step = 1,
			},
			yOffset = {
				order = 26,
				type = "range",
				name = L["Y-Offset"],
				get = get,
				set = set,
				min = -100,
				max = 100,
				step = 1,
			},
		}

		for key, option in pairs(layout) do
			args[key] = option
		end

		barCount = barCount + 1
		module.LessCommon(args, "minimapBar" .. barCount .. "More", { "point", "xOffset", "yOffset" })

		return args
	end

	-- Own disabled replaces the group's, so every child repeats the full condition
	local function LocationPanelDisabled()
		return not MER:HasRequirements(I.Requirements.Minimap) or not E.db.mui.locationPanel.enable
	end

	local function MinimapButtonsDisabled()
		return not E.db.mui.minimapButtons.enable
	end

	local function MainBarDB()
		return E.db.mui.minimapButtons
	end

	local function ElementBarDB()
		return E.db.mui.minimapButtons.elements
	end

	options.maps = {
		type = "group",
		name = module:AddCategorieIcon(L["Maps"], "maps"),
		args = {
			header = {
				order = 0,
				type = "header",
				name = L["Maps"],
			},
			locationPanel = {
				order = 1,
				type = "group",
				guiInline = true,
				name = L["Location Panel"],
				get = function(info)
					return E.db.mui.locationPanel[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.locationPanel[info[#info]] = value
					F.Event.TriggerEvent("LocationPanel.SettingsUpdate")
				end,
				disabled = module.RequirementsDisabled(I.Requirements.Minimap),
				args = {
					requirements = module.RequirementsNotice(I.Requirements.Minimap),
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Shows the current zone in a panel above your Minimap. Left-click it to open the World Map, right-click to link your location in chat."],
						image = I.Media.Icons.Categories.maps,
						set = function(info, value)
							E.db.mui.locationPanel[info[#info]] = value
							F.Event.TriggerEvent("LocationPanel.DatabaseUpdate")
						end,
					}),
					clusterDisable = module.ToggleCard({
						order = 2,
						name = L["Disable ElvUI Cluster"],
						desc = L["ElvUI's Minimap Cluster shows the zone text and the clock above the Minimap. Disable it so it does not overlap the panel."],
						get = function()
							return E.db.general.minimap.clusterDisable
						end,
						set = function(_, value)
							E.db.general.minimap.clusterDisable = value
							E:GetModule("Minimap"):UpdateSettings()
							E:StaticPopup_Show("CONFIG_RL")
						end,
					}, 0.5),
					hideLocationText = module.ToggleCard({
						order = 3,
						name = L["Hide ElvUI Location Text"],
						desc = L["Hides the zone text ElvUI shows on the Minimap, the panel shows it already."],
						disabled = function()
							return not MER:HasRequirements(I.Requirements.Minimap)
								or not E.db.general.minimap.clusterDisable
						end,
						get = function()
							return E.db.general.minimap.locationText == "HIDE"
						end,
						set = function(_, value)
							E.db.general.minimap.locationText = value and "HIDE" or "MOUSEOVER"
							E:GetModule("Minimap"):UpdateSettings()
						end,
					}, 0.5),
					preview = module.PreviewOption(3.5, "MERLocationPanelPreview", "locationPanel"),
					spacer = {
						order = 4,
						type = "description",
						name = "",
					},
					height = {
						order = 5,
						type = "range",
						name = L["Height"],
						disabled = LocationPanelDisabled,
						min = 14,
						max = 40,
						step = 1,
					},
					spacing = {
						order = 6,
						type = "range",
						name = L["Spacing"],
						desc = L["Gap between the panel and the Minimap."],
						disabled = LocationPanelDisabled,
						min = 0,
						max = 20,
						step = 1,
					},
					textMode = {
						order = 7,
						type = "select",
						name = L["Text"],
						disabled = LocationPanelDisabled,
						values = {
							MINIMAP = L["Minimap Zone Text"],
							ZONE = L["Zone"],
							ZONE_SUBZONE = L["Zone and Subzone"],
						},
					},
					colorMode = {
						order = 8,
						type = "select",
						name = L["Text Color"],
						disabled = LocationPanelDisabled,
						values = {
							PVP = L["Zone PvP Status"],
							CLASS = L["Class Color"],
							CUSTOM = L["Custom Color"],
						},
					},
					customColor = {
						order = 9,
						type = "color",
						name = L["Custom Color"],
						hasAlpha = false,
						disabled = LocationPanelDisabled,
						hidden = function()
							return E.db.mui.locationPanel.colorMode ~= "CUSTOM"
						end,
						get = function(info)
							local db = E.db.mui.locationPanel[info[#info]]
							local default = P.locationPanel[info[#info]]
							return db.r, db.g, db.b, nil, default.r, default.g, default.b, nil
						end,
						set = function(info, r, g, b)
							local db = E.db.mui.locationPanel[info[#info]]
							db.r, db.g, db.b = r, g, b
							F.Event.TriggerEvent("LocationPanel.SettingsUpdate")
						end,
					},
					coordsGroup = {
						order = 10,
						type = "group",
						inline = true,
						name = L["Coordinates"],
						disabled = LocationPanelDisabled,
						args = {
							coords = {
								order = 1,
								type = "toggle",
								name = L["Enable"],
								desc = L["Shows your X coordinate left and your Y coordinate right of the zone text."],
							},
							coordsFormat = module.Segmented({
								order = 2,
								type = "select",
								name = L["Format"],
								values = {
									["%.0f"] = "45",
									["%.1f"] = "45.3",
									["%.2f"] = "45.27",
								},
								disabled = function()
									return LocationPanelDisabled() or not E.db.mui.locationPanel.coords
								end,
							}, { "%.0f", "%.1f", "%.2f" }),
							coordsColor = {
								order = 3,
								type = "color",
								name = L["Color"],
								hasAlpha = false,
								disabled = function()
									return LocationPanelDisabled() or not E.db.mui.locationPanel.coords
								end,
								get = function(info)
									local db = E.db.mui.locationPanel[info[#info]]
									local default = P.locationPanel[info[#info]]
									return db.r, db.g, db.b, nil, default.r, default.g, default.b, nil
								end,
								set = function(info, r, g, b)
									local db = E.db.mui.locationPanel[info[#info]]
									db.r, db.g, db.b = r, g, b
									F.Event.TriggerEvent("LocationPanel.SettingsUpdate")
								end,
							},
						},
					},
					font = {
						order = 11,
						type = "group",
						inline = true,
						name = L["Font"],
						disabled = LocationPanelDisabled,
						get = function(info)
							return E.db.mui.locationPanel.font[info[#info]]
						end,
						set = function(info, value)
							E.db.mui.locationPanel.font[info[#info]] = value
							F.Event.TriggerEvent("LocationPanel.SettingsUpdate")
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
								order = 2,
								name = L["Size"],
								type = "range",
								min = 5,
								max = 40,
								step = 1,
							},
							style = {
								order = 3,
								type = "select",
								name = L["Outline"],
								values = MER.Values.FontFlags,
								sortByValue = true,
							},
						},
					},
				},
			},
			minimapButtons = {
				order = 2,
				type = "group",
				guiInline = true,
				name = L["Minimap Buttons"],
				get = function(info)
					return E.db.mui.minimapButtons[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.minimapButtons[info[#info]] = value
					F.Event.TriggerEvent("MinimapButtons.SettingsUpdate")
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Add a bar of extra buttons next to your Minimap."],
						image = I.Media.Icons.Categories.maps,
						set = function(info, value)
							E.db.mui.minimapButtons[info[#info]] = value
							MER:GetModule("MER_MinimapButtons"):DatabaseUpdate()
						end,
					}),
					spacer = {
						order = 2,
						type = "description",
						name = "",
					},
					buttons = {
						order = 3,
						type = "group",
						inline = true,
						name = L["Buttons"],
						disabled = MinimapButtonsDisabled,
						get = function(info)
							return E.db.mui.minimapButtons[info[#info]].enable
						end,
						set = function(info, value)
							E.db.mui.minimapButtons[info[#info]].enable = value
							F.Event.TriggerEvent("MinimapButtons.SettingsUpdate")
						end,
						args = AddMinimapBarLayout({
							greatVault = {
								-- Great Vault, M+ portals and their flyout are Retail-only
								hidden = E.Forever,
								order = 1,
								type = "toggle",
								name = L["Great Vault"],
							},
							mplusPortals = {
								hidden = E.Forever,
								order = 2,
								type = "toggle",
								name = L["M+ Portals"],
							},
							otherHearthstones = {
								hidden = E.Forever,
								order = 2.5,
								type = "toggle",
								name = L["Other Characters' Hearthstones"],
								desc = L["Lists your other characters in the tooltip of the hearthstone button in the M+ Portals flyout: where each one is bound and when its hearthstone is ready again. A character shows up once it was logged in with this option on. Applies to your whole account."],
								get = function()
									return E.global.mui.hearthstones.enable
								end,
								set = function(_, value)
									E.global.mui.hearthstones.enable = value
									F.PortalFlyout.UpdateHearthstoneTracking()
									F.PortalFlyout.SaveHearthstone()
								end,
							},
							favoriteHearthstones = {
								hidden = E.Forever,
								order = 2.55,
								type = "toggle",
								name = F.NewFeatureText(L["Favorite Hearthstones"]),
								desc = L["The hearthstone button in the M+ Portals flyout only picks among the hearthstone toys marked as favorite in your Toy Box. Without any favorite it picks among all of them. Applies to your whole account."],
								get = function()
									return E.global.mui.hearthstones.favorites
								end,
								set = function(_, value)
									E.global.mui.hearthstones.favorites = value
								end,
							},
							forgetHearthstones = {
								hidden = E.Forever,
								order = 2.6,
								type = "execute",
								name = L["Forget Characters"],
								desc = L["Clears the saved hearthstones of all characters, for example after deleting one. Each character is saved again the next time it logs in."],
								confirm = true,
								disabled = function()
									return MinimapButtonsDisabled() or not E.global.mui.hearthstones.enable
								end,
								func = function()
									wipe(E.global.mui.hearthstones.chars)
									F.PortalFlyout.SaveHearthstone()
								end,
							},
							addonButtons = {
								order = 4,
								type = "toggle",
								name = L["Addon Buttons"],
								desc = L["Collects the minimap buttons of your addons into a grid that opens from this bar."]
									.. "\n"
									.. L["Switching it off requires a reload."],
								set = function(info, value)
									E.db.mui.minimapButtons[info[#info]].enable = value
									F.Event.TriggerEvent("MinimapButtons.SettingsUpdate")
									if not value and MER:GetModule("MER_MinimapButtons").addonCollectorActive then
										E:StaticPopup_Show("CONFIG_RL")
									end
								end,
							},
							testGreatVaultPulse = {
								hidden = E.Forever,
								order = 3,
								type = "execute",
								name = L["Test Pulse"],
								desc = L["Briefly plays the Great Vault button's pulse animation, even without any unclaimed rewards."],
								func = function()
									MER:GetModule("MER_MinimapButtons"):TestGreatVaultPulse()
								end,
								disabled = function()
									return MinimapButtonsDisabled() or not E.db.mui.minimapButtons.greatVault.enable
								end,
							},
						}, MainBarDB),
					},
					elements = {
						order = 4,
						type = "group",
						inline = true,
						name = L["Elements"],
						disabled = MinimapButtonsDisabled,
						get = function(info)
							return E.db.mui.minimapButtons[info[#info]].enable
						end,
						set = function(info, value)
							E.db.mui.minimapButtons[info[#info]].enable = value
							F.Event.TriggerEvent("MinimapButtons.SettingsUpdate")
						end,
						args = AddMinimapBarLayout({
							elementsDesc = {
								order = 0,
								type = "description",
								name = L["A second bar for the Blizzard indicators, anchored on its own."],
							},
							tracking = {
								order = 1,
								type = "toggle",
								name = L["Tracking"],
								desc = L["Replaces the Blizzard icon on your Minimap with one in this bar."],
							},
							calendar = {
								order = 2,
								type = "toggle",
								name = L["Calendar"],
								desc = L["Replaces the Blizzard icon on your Minimap with one in this bar."]
									.. "\n"
									.. L["The tooltip lists your raid lockouts, the realm time and the weekly reset."],
							},
							addonCompartment = {
								order = 3,
								type = "toggle",
								name = L["Addon Compartment"],
								desc = L["Replaces the Blizzard icon on your Minimap with one in this bar."]
									.. "\n"
									.. L["Opens Blizzard's addon list. Hidden while ElvUI's own option hides the addon compartment."],
							},
							mail = {
								order = 4,
								type = "toggle",
								name = L["Mail"],
								desc = L["Replaces the Blizzard icon on your Minimap with one in this bar."]
									.. "\n"
									.. L["Only shown while there is something to report."],
							},
							craftingOrders = {
								order = 5,
								type = "toggle",
								name = L["Crafting Orders"],
								hidden = E.Forever,
								desc = L["Replaces the Blizzard icon on your Minimap with one in this bar."]
									.. "\n"
									.. L["Only shown while there is something to report."],
							},
						}, ElementBarDB),
					},
					addonButtonsGrid = {
						order = 5,
						type = "group",
						inline = true,
						name = L["Addon Buttons"],
						disabled = function()
							return MinimapButtonsDisabled() or not E.db.mui.minimapButtons.addonButtons.enable
						end,
						get = function(info)
							return E.db.mui.minimapButtons.addonButtons[info[#info]]
						end,
						set = function(info, value)
							E.db.mui.minimapButtons.addonButtons[info[#info]] = value
							F.Event.TriggerEvent("MinimapButtons.SettingsUpdate")
						end,
						args = {
							foreignCollector = {
								order = 0,
								type = "description",
								name = function()
									local addon = MER:GetModule("MER_MinimapButtons"):GetForeignCollector()
									return addon
											and F.String.Error(
												format(
													L["%s already collects your minimap buttons, so this collector stays off."],
													addon
												)
											)
										or ""
								end,
								hidden = function()
									return not MER:GetModule("MER_MinimapButtons"):GetForeignCollector()
								end,
							},
							disableWindTools = {
								order = 1,
								type = "execute",
								name = L["Disable WindTools Minimap Buttons"],
								func = function()
									E.private.WT.maps.minimapButtons.enable = false
									E:StaticPopup_Show("PRIVATE_RL")
								end,
								hidden = function()
									return MER:GetModule("MER_MinimapButtons"):GetForeignCollector() ~= "WindTools"
								end,
							},
							showAsList = {
								order = 1.5,
								type = "toggle",
								name = L["Show as List"],
								desc = L["Shows the buttons in one column with each addon's name next to its icon."],
							},
							perRow = {
								order = 2,
								type = "range",
								name = L["Buttons Per Row"],
								min = 1,
								max = 12,
								step = 1,
								disabled = function()
									return MinimapButtonsDisabled()
										or not E.db.mui.minimapButtons.addonButtons.enable
										or E.db.mui.minimapButtons.addonButtons.showAsList
								end,
							},
							size = {
								order = 3,
								type = "range",
								name = L["Size"],
								min = 16,
								max = 40,
								step = 1,
							},
							spacing = {
								order = 4,
								type = "range",
								name = L["Spacing"],
								min = 0,
								max = 10,
								step = 1,
							},
							ignore = {
								order = 5,
								type = "input",
								width = "full",
								name = L["Ignored Buttons"],
								desc = L["Names or parts of names of buttons that stay on the Minimap, separated by commas."]
									.. "\n"
									.. L["Requires a reload."],
								set = function(info, value)
									E.db.mui.minimapButtons.addonButtons[info[#info]] = value
									E:StaticPopup_Show("CONFIG_RL")
								end,
							},
						},
					},
				},
			},
		},
	}

	module.ColorModeSelect(
		options.maps.args.locationPanel.args,
		"colorMode",
		"customColor",
		{ "PVP", "CLASS", "CUSTOM" }
	)

	module.CogGroup(
		options.maps.args.locationPanel.args,
		"font",
		module.FontSummary(function()
			return E.db.mui.locationPanel.font
		end)
	)

	module.ModuleCard("mapsLocationPanel", options.maps.args.locationPanel, "enable")
	module.ModuleCard("mapsMinimapButtons", options.maps.args.minimapButtons, "enable")
end)
