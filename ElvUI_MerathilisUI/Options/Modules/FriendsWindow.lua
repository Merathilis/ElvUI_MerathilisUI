local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

-- Built on the first open of the options, see module:AddOptions in Options/Core.lua
module:AddOptions(function()
	local FW = MER:GetModule("MER_FriendsWindow")
	local LSM = E.Libs.LSM

	local options = module.options.modules.args

	local function DB()
		return E.db.mui.friendsWindow
	end

	local function Update()
		FW:SettingsUpdate()
	end

	local function Disabled()
		return not DB().enable
	end

	F.MarkTabAsNew("friendsWindow")
	options.friendsWindow = {
		type = "group",
		name = module:AddCategorieIcon(L["Friends Window"], "chat"),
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
				name = L["Friends Window"],
			},
			enable = module.ToggleCard({
				order = 1,
				name = F.NewFeatureText(L["Enable"]),
				desc = L["An own window for your Battle.net and character friends with custom groups, nicknames, a search and sorting. Blizzard's friends window stays as it is."],
				image = I.Media.Icons.Categories.chat,
			}),
			open = {
				order = 2,
				type = "execute",
				name = L["Open Friends Window"],
				disabled = Disabled,
				func = function()
					FW:Toggle()
				end,
			},
			resetPosition = {
				order = 3,
				type = "execute",
				name = L["Reset Position"],
				disabled = Disabled,
				func = function()
					FW:ResetPosition()
				end,
			},
			general = {
				order = 10,
				type = "group",
				name = L["General"],
				guiInline = true,
				disabled = Disabled,
				args = {
					desc = {
						order = 0,
						type = "description",
						name = L["Open it with '/muifriends', a key binding or the friends button of the Chat Sidebar. Right-click a friend for the nickname and groups, right-click a group to rename, color, move or delete it. Groups and nicknames are shared by all your characters."],
						width = "full",
					},
					sidebar = {
						order = 1,
						type = "toggle",
						name = L["Open from Chat Sidebar"],
						desc = L["The friends button of the Chat Sidebar opens this window, a right-click on it opens Blizzard's."],
					},
					blizzardButton = {
						order = 1.5,
						type = "toggle",
						name = L["Button in Blizzard's Window"],
						desc = L["Adds a small button beside the close button of Blizzard's friends window that switches to this window."],
					},
					classColor = {
						order = 2,
						type = "toggle",
						name = L["Class Color"],
					},
					hideEmptyGroups = {
						order = 3,
						type = "toggle",
						name = L["Hide Empty Groups"],
						desc = L["Hides your groups while nobody in them matches the chosen tab."],
					},
					sort = {
						order = 4,
						type = "select",
						name = L["Sort by"],
						values = FW.SORT_LABELS,
						sorting = FW.SORT_ORDER,
					},
				},
			},
			layout = {
				order = 20,
				type = "group",
				name = L["Appearance"],
				guiInline = true,
				disabled = Disabled,
				args = {
					desc = {
						order = 0,
						type = "description",
						name = L["The status and game icons and the name colors follow the Friend List settings of WindTools."],
						width = "full",
					},
					width = {
						order = 1,
						type = "range",
						name = L["Width"],
						min = 340,
						max = 800,
						step = 1,
					},
					height = {
						order = 2,
						type = "range",
						name = L["Height"],
						min = 300,
						max = 1000,
						step = 1,
					},
					rowHeight = {
						order = 3,
						type = "range",
						name = L["Row Height"],
						min = 30,
						max = 50,
						step = 1,
					},
				},
			},
			font = {
				order = 30,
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
					size = {
						order = 3,
						type = "range",
						name = L["Size"],
						min = 8,
						max = 24,
						step = 1,
					},
				},
			},
		},
	}
end)
