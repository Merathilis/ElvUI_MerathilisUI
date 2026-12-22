local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

-- Built on the first open of the options, see module:AddOptions in Options/Core.lua
module:AddOptions(function()
	local FG = MER:GetModule("MER_FarmGoals")
	local BC = MER:GetModule("MER_BagCategories")
	local LSM = E.Libs.LSM

	local format, ipairs, setmetatable, tonumber = format, ipairs, setmetatable, tonumber

	local options = module.options.modules.args

	local function DB()
		return E.db.mui.farmGoals
	end

	local function Goals()
		return E.private.mui.farmGoals.goals
	end

	local function Update()
		FG:SettingsUpdate()
	end

	local function Disabled()
		return not DB().enable
	end

	-- The goal picked in the list: { type, id }
	local selected

	local function SelectedGoal()
		return selected and FG:FindGoal(selected.type, selected.id)
	end

	local function NothingSelected()
		return Disabled() or not SelectedGoal()
	end

	-- A new goal needs its amount first, the popup asks for it
	local function Add(kind, id)
		selected = { type = kind, id = id }
		FG:ShowGoalPopup(kind, id)
	end

	F.MarkTabAsNew("farmGoals")
	options.farmGoals = {
		type = "group",
		name = module:AddCategorieIcon(L["Farm Goals"], "bags"),
		get = function(info)
			return DB()[info[#info]]
		end,
		set = function(info, value)
			DB()[info[#info]] = value
			Update()
		end,
		args = {
			header = {
				order = 0,
				type = "header",
				name = L["Farm Goals"],
			},
			enable = module.ToggleCard({
				order = 1,
				name = F.NewFeatureText(L["Enable"]),
				desc = L["Shows the items and currencies you are farming as a small bar with your count, the goal and a progress bar. The tooltip adds what this session brought and about how many more pickups you need."],
				image = I.Media.Icons.Categories.bags,
			}),
			goals = {
				order = 10,
				type = "group",
				name = L["Goals of this Character"],
				guiInline = true,
				disabled = Disabled,
				args = {
					desc = {
						order = 0,
						type = "description",
						name = L["Drop an item from your bags on the slot that shows at the end of the bar, use '/muifarm [link] [amount]' or add it here. Left-click a tile to change its goal, Shift + right-click removes it."],
						width = "full",
					},
					addItem = {
						order = 1,
						type = "input",
						name = L["Add Item"],
						desc = L["Item link, item ID or the name of an item you carry. Each quality of a crafting reagent is an item of its own."],
						get = function()
							return ""
						end,
						set = function(_, value)
							local kind, id = FG:Parse(value)
							if kind then
								Add(kind, id)
							else
								F.Print(L["Item not found."])
							end
						end,
					},
					addCurrency = {
						order = 2,
						type = "select",
						name = L["Add Currency"],
						hidden = function()
							return E.Forever
						end,
						values = function()
							local values, order = BC:GetCurrencyOptionList()
							return setmetatable(values, { order = order, itemType = "MERDropdownItemIcon" })
						end,
						get = function() end,
						set = function(_, id)
							Add("currency", id)
						end,
					},
					spacer = {
						order = 3,
						type = "description",
						name = " ",
						width = "full",
					},
					goal = {
						order = 4,
						type = "select",
						name = L["Goal"],
						disabled = function()
							return Disabled() or #Goals() == 0
						end,
						values = function()
							local values = {}
							for index, entry in ipairs(Goals()) do
								values[index] = format("%s (%d)", (FG:GetInfo(entry.type, entry.id)), entry.goal)
							end
							return values
						end,
						get = function()
							if selected then
								local _, index = FG:FindGoal(selected.type, selected.id)
								return index
							end
						end,
						set = function(_, index)
							local entry = Goals()[index]
							selected = entry and { type = entry.type, id = entry.id }
						end,
					},
					amount = {
						order = 5,
						type = "input",
						name = L["Amount"],
						disabled = NothingSelected,
						get = function()
							local entry = SelectedGoal()
							return entry and format("%d", entry.goal) or ""
						end,
						set = function(_, value)
							local amount = tonumber(value)
							if amount and amount >= 1 then
								FG:SetGoal(selected.type, selected.id, amount)
							end
						end,
					},
					delete = {
						order = 6,
						type = "execute",
						name = L["Delete"],
						disabled = NothingSelected,
						func = function()
							FG:RemoveGoal(selected.type, selected.id)
							selected = nil
						end,
					},
				},
			},
			general = {
				order = 20,
				type = "group",
				name = L["General"],
				guiInline = true,
				disabled = Disabled,
				args = {
					includeBank = {
						order = 1,
						type = "toggle",
						name = L["Count Bank"],
						desc = L["Also counts what is in your bank and warband bank. Off counts only what you carry."],
					},
					notify = {
						order = 2,
						type = "toggle",
						name = L["Announce Reached Goals"],
						desc = L["Shows a toast of the Notification module when you reach a goal, or a chat message while that module is off."],
					},
					dropSlot = {
						order = 3,
						type = "toggle",
						name = L["Drop Slot"],
						desc = L["Shows a slot at the end of the bar while you carry an item on the cursor. Drop the item there to add a goal."],
					},
					hideInCombat = {
						order = 4,
						type = "toggle",
						name = L["Hide in Combat"],
					},
					hideInInstance = {
						order = 5,
						type = "toggle",
						name = L["Hide in Instances"],
					},
				},
			},
			layout = {
				order = 30,
				type = "group",
				name = L["Appearance"],
				guiInline = true,
				disabled = Disabled,
				args = {
					size = {
						order = 1,
						type = "range",
						name = L["Size"],
						min = 20,
						max = 80,
						step = 1,
					},
					spacing = {
						order = 2,
						type = "range",
						name = L["Spacing"],
						min = 0,
						max = 30,
						step = 1,
					},
					direction = module.Segmented({
						order = 3,
						type = "select",
						name = L["Grow Direction"],
						values = {
							RIGHT = L["Right"],
							LEFT = L["Left"],
							UP = L["Up"],
							DOWN = L["Down"],
						},
					}, { "LEFT", "RIGHT", "UP", "DOWN" }),
				},
			},
			font = {
				order = 40,
				type = "group",
				name = L["Font"],
				guiInline = true,
				disabled = Disabled,
				get = function(info)
					return DB().font[info[#info]]
				end,
				set = function(info, value)
					DB().font[info[#info]] = value
					Update()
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
					countSize = {
						order = 3,
						type = "range",
						name = L["Count Size"],
						min = 6,
						max = 40,
						step = 1,
					},
					goalSize = {
						order = 4,
						type = "range",
						name = L["Goal Size"],
						min = 6,
						max = 40,
						step = 1,
					},
				},
			},
		},
	}
end)
