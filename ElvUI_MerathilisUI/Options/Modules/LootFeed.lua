local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

-- Built on the first open of the options, see module:AddOptions in Options/Core.lua
module:AddOptions(function()
	local LF = MER:GetModule("MER_LootFeed")
	local LSM = E.Libs.LSM

	local options = module.options.modules.args

	local function ModuleDisabled()
		return not E.db.mui.lootFeed.enable
	end

	---Inline group whose options read and write E.db.mui.lootFeed directly
	local function SettingsGroup(order, name, args)
		return {
			order = order,
			type = "group",
			guiInline = true,
			name = name,
			disabled = ModuleDisabled,
			get = function(info)
				return E.db.mui.lootFeed[info[#info]]
			end,
			set = function(info, value)
				E.db.mui.lootFeed[info[#info]] = value
				LF:SettingsUpdate()
			end,
			args = args,
		}
	end

	local function Range(order, name, min, max, step)
		return {
			order = order,
			type = "range",
			name = name,
			min = min,
			max = max,
			step = step or 1,
		}
	end

	local function Toggle(order, name, desc)
		return {
			order = order,
			type = "toggle",
			name = name,
			desc = desc,
		}
	end

	-- Quality names in their own colors, Poor to Epic
	local qualities = {}
	for quality = 0, 4 do
		local color = _G.ITEM_QUALITY_COLORS[quality]
		local name = _G["ITEM_QUALITY" .. quality .. "_DESC"] or tostring(quality)
		qualities[quality] = color and color.hex and (color.hex .. name .. "|r") or name
	end

	options.lootFeed = {
		type = "group",
		name = module:AddCategorieIcon(L["Loot Feed"], "loot_roll"),
		args = {
			header = {
				order = 0,
				type = "header",
				name = L["Loot Feed"],
			},
			enable = module.ToggleCard({
				order = 2,
				name = L["Enable"],
				desc = L["Shows what you just got as small cards: items, money, currencies and skill-ups. The same item again counts up on its card."],
				image = I.Media.Icons.Categories.loot_roll,
				get = function()
					return E.db.mui.lootFeed.enable
				end,
				-- Creates its frame and mover on load
				set = function(_, value)
					E.db.mui.lootFeed.enable = value
					E:StaticPopup_Show("CONFIG_RL")
				end,
			}),
			test = module.ActionCard({
				order = 3,
				name = L["Test"],
				desc = L["Shows a few example entries with your current settings."],
				func = function()
					LF:Test()
				end,
				disabled = ModuleDisabled,
			}, { icon = I.Media.Icons.Categories.loot_roll, compact = true }),
			preview = module.PreviewOption(3.5, "MERLootFeedPreview", "lootFeed"),
			spacer = {
				order = 4,
				type = "description",
				name = "",
			},
			sources = SettingsGroup(5, L["Show"], {
				items = Toggle(1, L["Items"]),
				money = Toggle(
					2,
					L["Money"],
					L["Money from vendors, the mailbox, trades, banks and the auction house is left out."]
				),
				currency = Toggle(3, L["Currencies"]),
				skills = Toggle(4, L["Skill-ups"]),
				minQuality = {
					order = 5,
					type = "select",
					name = L["Minimum Quality"],
					desc = L["Items below this quality are not shown."],
					values = qualities,
					sorting = { 0, 1, 2, 3, 4 },
					disabled = function()
						return ModuleDisabled() or not E.db.mui.lootFeed.items
					end,
				},
				qualityIcon = module.Segmented({
					order = 6,
					type = "select",
					name = L["Profession Quality"],
					desc = L["Shows the profession quality icon of reagents and crafted items next to their name, so different ranks of the same item can be told apart."],
					values = {
						NONE = L["None"],
						BEFORE = L["Before Name"],
						AFTER = L["After Name"],
					},
					disabled = function()
						return ModuleDisabled() or not E.db.mui.lootFeed.items
					end,
				}, { "NONE", "BEFORE", "AFTER" }),
			}),
			layout = SettingsGroup(6, L["Layout"], {
				position = module.Segmented({
					order = 0,
					type = "select",
					name = L["Position"],
					desc = L["Automatic sits above the left chat and moves up over party and raid frames shown there. Mover uses its own ElvUI mover."],
					values = {
						AUTO = L["Automatic"],
						MOVER = L["Mover"],
					},
				}, { "AUTO", "MOVER" }),
				growDirection = module.Segmented({
					order = 1,
					type = "select",
					name = L["Grow Direction"],
					values = {
						DOWN = L["Down"],
						UP = L["Up"],
					},
					disabled = function()
						return ModuleDisabled() or E.db.mui.lootFeed.position == "AUTO"
					end,
				}, { "UP", "DOWN" }),
				maxRows = Range(2, L["Max Rows"], 1, 12),
				duration = Range(3, L["Duration"], 2, 20, 0.5),
				width = Range(4, L["Width"], 160, 450),
				rowHeight = Range(5, L["Height"], 20, 44),
				spacing = Range(6, L["Spacing"], 0, 20),
				timerHeight = {
					order = 7,
					type = "range",
					name = L["Timer Bar Height"],
					desc = L["0 hides the timer bar."],
					min = 0,
					max = 6,
					step = 1,
				},
			}),
			font = {
				order = 7,
				type = "group",
				guiInline = true,
				name = L["Font"],
				disabled = ModuleDisabled,
				get = function(info)
					return E.db.mui.lootFeed.font[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.lootFeed.font[info[#info]] = value
					LF:SettingsUpdate()
				end,
				args = {
					name = {
						order = 1,
						type = "select",
						dialogControl = "LSM30_Font",
						name = L["Font"],
						values = LSM:HashTable("font"),
					},
					style = {
						order = 2,
						type = "select",
						name = L["Outline"],
						values = MER.Values.FontFlags,
						sortByValue = true,
					},
					size = Range(3, L["Size"], 8, 24),
				},
			},
		},
	}
end)
