local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

-- Built on the first open of the options, see module:AddOptions in Options/Core.lua
module:AddOptions(function()
	local TT = MER:GetModule("MER_Tooltip")

	local options = module.options.modules.args

	local function BuffsDB()
		return E.db.mui.tooltip.buffs
	end

	local function BuffsDisabled()
		return not BuffsDB().enable
	end

	options.tooltip = {
		type = "group",
		name = module:AddCategorieIcon(L["Tooltip"], "tooltip"),
		args = {
			header = {
				order = 0,
				type = "header",
				name = L["Tooltip"],
			},
			achievement = module.ToggleCard({
				order = 1,
				name = L["Achievement"],
				desc = L["Shows on achievement links who earned the achievement and whether you have completed it too."],
				get = function()
					return E.db.mui.tooltip.achievement
				end,
				set = function(_, value)
					E.db.mui.tooltip.achievement = value
					MER:GetModule("MER_Tooltip"):InitializeAchievement()
				end,
			}),
			upgradeTrack = module.ToggleCard({
				order = 1.5,
				name = L["Upgrade Track"],
				desc = L["Colors the upgrade level line of items by the upgrade track and shows the item level the item can still be upgraded to."],
				hidden = E.Forever,
				get = function()
					return E.db.mui.tooltip.upgradeTrack
				end,
				set = function(_, value)
					E.db.mui.tooltip.upgradeTrack = value
					MER:GetModule("MER_Tooltip"):InitializeUpgradeTrack()
				end,
			}),
			mountSource = module.ToggleCard({
				order = 1.6,
				name = L["Mount Source"],
				desc = L["Shows on the tooltip of a mounted player which mount it is and where it comes from. Blizzard hides this from addons in combat, during encounters, in Mythic+ and in PvP matches, so nothing shows there."],
				get = function()
					return E.db.mui.tooltip.mountSource
				end,
				set = function(_, value)
					E.db.mui.tooltip.mountSource = value
					MER:GetModule("MER_Tooltip"):InitializeMountSource()
				end,
			}),
			mountCollected = module.ToggleCard({
				order = 1.7,
				name = L["Mount Collected"],
				desc = L["Also shows whether you own that mount yourself."],
				disabled = function()
					return not E.db.mui.tooltip.mountSource
				end,
				get = function()
					return E.db.mui.tooltip.mountCollected
				end,
				set = function(_, value)
					E.db.mui.tooltip.mountCollected = value
				end,
			}),
			pinnedLinks = {
				order = 1.8,
				type = "group",
				inline = true,
				name = L["Pinned Link Tooltips"],
				get = function(info)
					return E.db.mui.tooltip.pinnedLinks[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.tooltip.pinnedLinks[info[#info]] = value
					TT:InitializePinnedLinks()
					TT:UpdatePinnedLinks()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = F.NewFeatureText(L["Enable"]),
						desc = L["Clicking a chat link while another one is open keeps the previous link in its own tooltip next to it, so you can compare several items, spells or achievements. Drag a pinned tooltip to move it, close it with its X or all of them with Escape."],
					}),
					maxPins = {
						order = 2,
						type = "range",
						name = L["Max Pinned Tooltips"],
						desc = L["The oldest pinned tooltip closes when a new one would go over this number."],
						disabled = function()
							return not E.db.mui.tooltip.pinnedLinks.enable
						end,
						min = 1,
						max = 10,
						step = 1,
					},
				},
			},
			buffs = {
				order = 2,
				type = "group",
				inline = true,
				name = L["Buffs"],
				get = function(info)
					return BuffsDB()[info[#info]]
				end,
				set = function(info, value)
					BuffsDB()[info[#info]] = value
					TT:UpdateBuffs()
				end,
				args = {
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Shows the buffs of the hovered unit as icons on the tooltip."],
					}),
					preview = module.PreviewOption(1.5, "MERTooltipBuffsPreview", "tooltip"),
					playersOnly = {
						order = 2,
						type = "toggle",
						name = L["Players Only"],
						desc = L["Only show buffs on the tooltip of players."],
						disabled = BuffsDisabled,
					},
					position = module.Segmented({
						order = 3,
						type = "select",
						name = L["Position"],
						disabled = BuffsDisabled,
						values = {
							BOTTOM = L["Bottom"],
							TOP = L["Top"],
							LEFT = L["Left"],
							RIGHT = L["Right"],
						},
					}, { "BOTTOM", "TOP", "LEFT", "RIGHT" }),
					spacer = {
						order = 4,
						type = "description",
						name = "",
						width = "full",
					},
					size = {
						order = 5,
						type = "range",
						name = L["Icon Size"],
						disabled = BuffsDisabled,
						min = 12,
						max = 40,
						step = 1,
					},
					spacing = {
						order = 6,
						type = "range",
						name = L["Spacing"],
						disabled = BuffsDisabled,
						min = 0,
						max = 10,
						step = 1,
					},
					perRow = {
						order = 7,
						type = "range",
						name = L["Icons Per Row"],
						disabled = BuffsDisabled,
						min = 1,
						max = 16,
						step = 1,
					},
					maxIcons = {
						order = 8,
						type = "range",
						name = L["Max Icons"],
						disabled = BuffsDisabled,
						min = 1,
						max = 40,
						step = 1,
					},
					countFontSize = {
						order = 9,
						type = "range",
						name = L["Stack Font Size"],
						disabled = BuffsDisabled,
						min = 6,
						max = 20,
						step = 1,
					},
					xOffset = {
						order = 10,
						type = "range",
						name = L["X-Offset"],
						disabled = BuffsDisabled,
						min = -100,
						max = 100,
						step = 1,
					},
					yOffset = {
						order = 11,
						type = "range",
						name = L["Y-Offset"],
						disabled = BuffsDisabled,
						min = -100,
						max = 100,
						step = 1,
					},
				},
			},
		},
	}

	module.ModuleCard("tooltipPinnedLinks", options.tooltip.args.pinnedLinks, "enable")

	local buffs = options.tooltip.args.buffs
	module.LessCommon(buffs.args, "tooltipBuffsMore", { "xOffset", "yOffset" })
	module.ModuleCard("tooltipBuffs", buffs, "enable")
end)
