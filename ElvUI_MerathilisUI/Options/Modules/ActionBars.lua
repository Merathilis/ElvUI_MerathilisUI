local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

-- Built on the first open of the options, see module:AddOptions in Options/Core.lua
module:AddOptions(function()
	local AB = MER:GetModule("MER_Actionbars")
	local CM = MER:GetModule("MER_ColorModifiers") ---@type ColorModifiers
	local options = module.options.modules.args

	local UIFrameFadeIn, UIFrameFadeOut = UIFrameFadeIn, UIFrameFadeOut
	local _G, date, format, ipairs, select = _G, date, format, ipairs, select

	local function AssistedRotationDisabled()
		return not MER:HasRequirements(I.Requirements.ActionBars)
			or not C_ActionBar.IsAssistedCombatAction
			or not E.db.mui.actionbars.assistedRotation.enable
	end

	F.MarkTabAsNew("actionbars")
	options.actionbars = {
		type = "group",
		name = module:AddCategorieIcon(L["ActionBars"], "actionbars"),
		args = {
			header = {
				order = 1,
				type = "header",
				name = L["ActionBars"],
			},
			specBar = {
				order = 3,
				type = "group",
				name = L["Specialization Bar"],
				hidden = E.Forever,
				guiInline = true,
				disabled = module.RequirementsDisabled(I.Requirements.ActionBars),
				get = function(info)
					return E.db.mui.actionbars.specBar[info[#info]]
				end,
				set = function(info, value)
					local key = info[#info]
					E.db.mui.actionbars.specBar[key] = value

					-- Mouseover is read live, the rest builds the bar
					local bar = AB.specBar
					if key == "mouseover" and bar then
						if value then
							UIFrameFadeOut(bar, 0.2, bar:GetAlpha(), 0)
						else
							UIFrameFadeIn(bar, 0.2, bar:GetAlpha(), 1)
						end
					else
						E:StaticPopup_Show("CONFIG_RL")
					end
				end,
				args = {
					requirements = module.RequirementsNotice(I.Requirements.ActionBars),
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["The Specialization Bar switches your spec with a left click and your loot spec with a right click."],
						image = I.Media.Icons.Categories.actionbars,
					}),
					preview = module.PreviewOption(1.5, "MERSpecBarPreview", "specBar"),
					mouseover = {
						order = 2,
						type = "toggle",
						name = L["Mouseover"],
						disabled = function()
							return not MER:HasRequirements(I.Requirements.ActionBars)
								or not E.db.mui.actionbars.specBar.enable
						end,
					},
					size = {
						order = 3,
						type = "range",
						name = L["Button Size"],
						min = 20,
						max = 60,
						step = 1,
						disabled = function()
							return not MER:HasRequirements(I.Requirements.ActionBars)
								or not E.db.mui.actionbars.specBar.enable
						end,
					},
					frameStrata = {
						order = 4,
						type = "select",
						name = L["Frame Strata"],
						disabled = function()
							return not MER:HasRequirements(I.Requirements.ActionBars)
								or not E.db.mui.actionbars.specBar.enable
						end,
						values = {
							BACKGROUND = L["BACKGROUND"],
							LOW = L["LOW"],
							MEDIUM = L["MEDIUM"],
							HIGH = L["HIGH"],
						},
					},
					frameLevel = {
						order = 5,
						type = "range",
						name = L["Frame Level"],
						min = 1,
						max = 256,
						step = 1,
						disabled = function()
							return not MER:HasRequirements(I.Requirements.ActionBars)
								or not E.db.mui.actionbars.specBar.enable
						end,
					},
				},
			},
			assistedRotation = {
				order = 4,
				type = "group",
				-- Blizzard's localized name, the spell only exists for specs that have it
				name = function()
					local spellID = C_AssistedCombat and C_AssistedCombat.GetActionSpell()
					return spellID and C_Spell.GetSpellName(spellID) or L["Single-Button Assistant"]
				end,
				guiInline = true,
				disabled = function()
					return not MER:HasRequirements(I.Requirements.ActionBars) or not C_ActionBar.IsAssistedCombatAction
				end,
				get = function(info)
					return E.db.mui.actionbars.assistedRotation[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.actionbars.assistedRotation[info[#info]] = value
					AB:AssistedRotation_Refresh()
				end,
				args = {
					requirements = module.RequirementsNotice(I.Requirements.ActionBars),
					enable = module.ToggleCard({
						order = 1,
						name = L["Enable"],
						desc = L["Brings back Blizzard's rotation frame around its action button, which ElvUI's action bars leave out."],
						image = I.Media.Icons.Categories.actionbars,
					}),
					preview = {
						order = 1.5,
						type = "description",
						dialogControl = "MERAssistedRotationPreview",
						name = " ",
						width = "full",
					},
					animation = {
						order = 2,
						type = "toggle",
						name = L["Combat Animation"],
						desc = L["Spins a glow around the frame while you are in combat."],
						disabled = AssistedRotationDisabled,
					},
					colorMode = {
						order = 3,
						type = "select",
						name = L["Color"],
						disabled = AssistedRotationDisabled,
						values = {
							DEFAULT = L["Default"],
							CLASS = L["Class Color"],
							CUSTOM = L["Custom Color"],
						},
					},
					customColor = {
						order = 4,
						type = "color",
						name = L["Custom Color"],
						hasAlpha = false,
						disabled = AssistedRotationDisabled,
						hidden = function()
							return E.db.mui.actionbars.assistedRotation.colorMode ~= "CUSTOM"
						end,
						get = function(info)
							local db = E.db.mui.actionbars.assistedRotation[info[#info]]
							local default = P.actionbars.assistedRotation[info[#info]]
							return db.r, db.g, db.b, nil, default.r, default.g, default.b, nil
						end,
						set = function(info, r, g, b)
							local db = E.db.mui.actionbars.assistedRotation[info[#info]]
							db.r, db.g, db.b = r, g, b
							AB:AssistedRotation_Refresh()
						end,
					},
				},
			},
			colorModifiers = {
				order = 5,
				type = "group",
				name = L["Color Modifier Keys"],
				desc = L["Enabling this colors your modifier keys."],
				guiInline = true,
				get = function(info)
					return E.db.mui.colorModifiers[info[#info]]
				end,
				set = function(info, value)
					E.db.mui.colorModifiers[info[#info]] = value
					CM:DatabaseUpdate()
				end,
				disabled = module.RequirementsDisabled(I.Requirements.ActionBars),
				args = {
					requirements = module.RequirementsNotice(I.Requirements.ActionBars),
					enable = {
						order = 1,
						type = "toggle",
						name = L["Enable"],
						desc = L["Credits: ElvUI_ToxiUI"],
						width = "full",
					},
				},
			},
		},
	}

	module.ColorModeSelect(
		options.actionbars.args.assistedRotation.args,
		"colorMode",
		"customColor",
		{ "DEFAULT", "CLASS", "CUSTOM" }
	)

	-- Action Bar Layouts: slot based, so no requirement on ElvUI's action bars
	local ABL = MER:GetModule("MER_ActionBarLayouts")
	local layoutDB = E.global.mui.actionBarLayouts
	local selectedLayout

	local function LayoutsDisabled()
		return not layoutDB.enable
	end

	local function NoLayout()
		return not layoutDB.enable or not selectedLayout or not layoutDB.profiles[selectedLayout]
	end

	local function LayoutInfo()
		local layout = selectedLayout and layoutDB.profiles[selectedLayout]
		if not layout then
			return L["Save what is on your action bars as a layout, then put it back or on another character with Apply."]
		end

		local lines = {
			format(L["%d |4action:actions;"], layout.count or 0),
		}
		if layout.source then
			local className = layout.class and _G.LOCALIZED_CLASS_NAMES_MALE[layout.class]
			local class = className and F.String.Class(className, layout.class)
			local spec = layout.specID
				and GetSpecializationInfoByID
				and select(2, GetSpecializationInfoByID(layout.specID))
			local extra = class and (spec and spec .. " " .. class or class)
			lines[#lines + 1] = format(L["From: %s"], layout.source .. (extra and " (" .. extra .. ")" or ""))
		end
		if layout.client then
			lines[#lines + 1] = format(L["Game: %s"], layout.client == "forever" and "WoW Forever" or "Retail")
		end
		if layout.saved then
			lines[#lines + 1] = format(L["Saved: %s"], date("%Y-%m-%d %H:%M", layout.saved))
		end

		return table.concat(lines, "\n")
	end

	options.actionbars.args.layouts = {
		order = 6,
		type = "group",
		name = L["Action Bar Layouts"],
		guiInline = true,
		args = {
			enable = module.ToggleCard({
				order = 1,
				name = F.NewFeatureText(L["Enable"]),
				desc = L["Saves what is on your action bars as a layout for all characters of this account. Apply puts it back, on any spec or character, and a code shares it."]
					.. "\n\n"
					.. format(L["Layouts also apply with %s."], F.String.MERATHILISUI("/muibars <layout>")),
				get = function()
					return layoutDB.enable
				end,
				set = function(_, value)
					layoutDB.enable = value
					ABL:UpdateLoadoutEvents()
				end,
			}),
			layout = {
				order = 2,
				type = "select",
				name = L["Layout"],
				disabled = LayoutsDisabled,
				values = function()
					local values = {}
					for _, name in ipairs(ABL:GetLayoutNames()) do
						values[name] = name
					end
					return values
				end,
				get = function()
					return selectedLayout
				end,
				set = function(_, value)
					selectedLayout = value
				end,
			},
			clearEmpty = {
				order = 3,
				type = "toggle",
				name = L["Empty Unused Slots"],
				desc = L["Applying a layout also empties the slots that are empty in it. Off: those slots keep what they have."],
				disabled = LayoutsDisabled,
				get = function()
					return layoutDB.clearEmpty
				end,
				set = function(_, value)
					layoutDB.clearEmpty = value
				end,
			},
			info = {
				order = 4,
				type = "description",
				name = LayoutInfo,
				width = "full",
			},
			apply = {
				order = 5,
				type = "execute",
				name = L["Apply"],
				disabled = NoLayout,
				confirm = true,
				confirmText = L["Put this layout on your action bars? Undo brings the old ones back."],
				func = function()
					ABL:ApplyLayout(selectedLayout)
				end,
			},
			overwrite = {
				order = 6,
				type = "execute",
				name = L["Overwrite With Current"],
				disabled = NoLayout,
				confirm = true,
				confirmText = L["Overwrite this layout with what is on your action bars now?"],
				func = function()
					ABL:SaveLayout(selectedLayout)
				end,
			},
			save = {
				order = 7,
				type = "execute",
				name = L["Save Current As..."],
				disabled = LayoutsDisabled,
				func = function()
					ABL:ShowSaveLayoutPopup()
				end,
			},
			rename = {
				order = 8,
				type = "execute",
				name = L["Rename"],
				disabled = NoLayout,
				func = function()
					ABL:ShowRenameLayoutPopup(selectedLayout)
				end,
			},
			delete = {
				order = 9,
				type = "execute",
				name = _G.DELETE,
				disabled = NoLayout,
				func = function()
					ABL:ShowDeleteLayoutPopup(selectedLayout)
				end,
			},
			export = {
				order = 10,
				type = "execute",
				name = L["Export"],
				disabled = NoLayout,
				func = function()
					ABL:ShowExportPopup(selectedLayout)
				end,
			},
			import = {
				order = 11,
				type = "execute",
				name = L["Import"],
				disabled = LayoutsDisabled,
				func = function()
					ABL:ShowImportPopup()
				end,
			},
			undo = {
				order = 12,
				type = "execute",
				name = L["Undo Last Apply"],
				desc = L["Brings back what was on your action bars before the last layout was applied."],
				disabled = function()
					return not layoutDB.enable or not ABL:HasBackup()
				end,
				func = function()
					ABL:Undo()
				end,
			},
		},
	}

	local actionbarArgs = options.actionbars.args
	module.ModuleCard("abSpecBar", actionbarArgs.specBar, "enable")
	module.ModuleCard("abAssistedRotation", actionbarArgs.assistedRotation, "enable")
	module.ModuleCard("abColorModifiers", actionbarArgs.colorModifiers, "enable")
	module.ModuleCard("abLayouts", actionbarArgs.layouts, "enable")
end)
