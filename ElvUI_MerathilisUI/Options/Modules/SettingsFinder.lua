local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

local format = format

-- Built on the first open of the options, see module:AddOptions in Options/Core.lua
module:AddOptions(function()
	local SF = MER:GetModule("MER_SettingsFinder")

	local options = module.options.modules.args

	F.MarkTabAsNew("settingsFinder")
	options.settingsFinder = {
		type = "group",
		name = module:AddCategorieIcon(L["Settings Finder"], "Tips"),
		args = {
			header = {
				order = 0,
				type = "header",
				name = F.NewFeatureText(L["Settings Finder"]),
			},
			description = {
				order = 1,
				type = "description",
				name = L["Where do I set this up? Start the Settings Finder, point at any part of your interface and it shows which options page belongs to it: unit frames, action bars, nameplates, chat, bags, MerathilisUI and WindTools modules and more. Enter opens that page, Up and Down step through the frames around it, Escape stops."]
					.. "\n\n"
					.. format(
						L["Start it with %s or a key binding (Key Bindings - AddOns - MerathilisUI)."],
						F.String.MERATHILISUI("/muifind")
					),
				fontSize = "medium",
				width = "full",
			},
			start = module.ActionCard({
				order = 2,
				name = L["Start Settings Finder"],
				desc = L["Closes the options and starts the Settings Finder."],
				func = function()
					E:ToggleOptions()
					SF:Start()
				end,
			}, { icon = I.Media.Icons.Categories.Tips, relWidth = 0.5 }),
		},
	}
end)
