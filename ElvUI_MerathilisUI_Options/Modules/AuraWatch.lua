local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

-- Built on the first open of the options, see module:AddOptions in Core.lua
module:AddOptions(function()
	local AW = MER:GetModule("MER_AuraWatch")
	local LSM = E.Libs.LSM

	local pairs, ipairs, format, tconcat, tinsert = pairs, ipairs, format, table.concat, tinsert

	local C_Spell_GetSpellName = C_Spell.GetSpellName

	local options = module.options.modules.args

	local function DB()
		return E.db.mui.auraWatch
	end

	local function Update()
		AW:SettingsUpdate()
	end

	local function Disabled()
		return not DB().enable or not AW:IsSupported()
	end

	local selectedCustom = 1

	local function CustomDB()
		return DB().custom[selectedCustom]
	end

	local function SpellListText(spells)
		if #spells == 0 then
			return L["No spells for your current specialization and gear."]
		end

		local names = {}
		for _, spellID in ipairs(spells) do
			local name = C_Spell_GetSpellName(spellID)
			tinsert(names, format("%s |cff999999(%d)|r", name or L["Unknown"], spellID))
		end
		return tconcat(names, ", ")
	end

	local directionValues = {
		RIGHT = L["Right"],
		LEFT = L["Left"],
		UP = L["Up"],
		DOWN = L["Down"],
	}

	-- Size, spacing, direction and glow of one group
	local function LayoutArgs(order, Tbl)
		return {
			size = {
				order = order,
				type = "range",
				name = L["Size"],
				min = 16,
				max = 80,
				step = 1,
			},
			spacing = {
				order = order + 1,
				type = "range",
				name = L["Spacing"],
				min = 0,
				max = 30,
				step = 1,
			},
			direction = module.Segmented({
				order = order + 2,
				type = "select",
				name = L["Grow Direction"],
				values = directionValues,
			}, { "LEFT", "RIGHT", "UP", "DOWN" }),
			glow = {
				order = order + 3,
				type = "toggle",
				name = L["Glow"],
				desc = L["Pulses a glow in your class color around an icon while it is shown."],
				disabled = function()
					return Disabled() or Tbl().type == "COOLDOWN"
				end,
			},
		}
	end

	local function PresetGroup(order, key, title, desc, hasPandemic)
		local function Tbl()
			return DB()[key]
		end

		local args = LayoutArgs(10, Tbl)
		args.enable = {
			order = 1,
			type = "toggle",
			name = L["Enable"],
		}
		args.desc = {
			order = 2,
			type = "description",
			name = desc,
			width = "full",
		}
		if hasPandemic then
			args.pandemic = {
				order = 14,
				type = "toggle",
				name = L["Pandemic Highlight"],
				desc = L["Tints the icon red while the debuff can be refreshed without losing duration (the last 30%)."],
			}
		end
		args.spellsHeader = {
			order = 20,
			type = "description",
			name = " ",
			width = "full",
		}
		args.current = {
			order = 21,
			type = "description",
			fontSize = "medium",
			width = "full",
			name = function()
				local spells, dropped = {}, {}
				if AW.db then
					spells, dropped = AW:GetGroupSpells({ key = key, preset = true, db = Tbl() })
				end

				local text = format("%s: %s", F.String.MERATHILISUI(L["Watched"]), SpellListText(spells))
				if #dropped > 0 then
					text = format(
						"%s\n\n%s: %s",
						text,
						F.String.Error(format(L["Left out, more than %d spells"], AW.MAX_SPELLS)),
						SpellListText(dropped)
					)
				end
				return text
			end,
		}
		args.extra = {
			order = 22,
			type = "input",
			name = L["Additional Spells"],
			desc = format(
				L["Spell IDs to watch on top of the preset, separated by commas. They always get a spot: with more than %d spells in total the last preset spells are left out."],
				AW.MAX_SPELLS
			),
			width = "full",
		}
		args.exclude = {
			order = 23,
			type = "input",
			name = L["Hidden Spells"],
			desc = L["Spell IDs of the preset you don't want to see, separated by commas."],
			width = "full",
		}

		args.glow.disabled = nil
		for optionKey, option in pairs(args) do
			if optionKey ~= "enable" and optionKey ~= "desc" then
				option.disabled = function()
					return Disabled() or not Tbl().enable
				end
			end
		end

		return {
			order = order,
			type = "group",
			name = title,
			guiInline = true,
			disabled = Disabled,
			get = function(info)
				return Tbl()[info[#info]]
			end,
			set = function(info, value)
				Tbl()[info[#info]] = value
				Update()
			end,
			args = args,
		}
	end

	local function CustomDisabled()
		return Disabled() or not CustomDB().enable
	end

	local customArgs = LayoutArgs(20, CustomDB)
	customArgs.glow.disabled = function()
		return CustomDisabled() or CustomDB().type == "COOLDOWN"
	end
	customArgs.select = {
		order = 1,
		type = "select",
		name = L["Group"],
		get = function()
			return selectedCustom
		end,
		set = function(_, value)
			selectedCustom = value
		end,
		values = function()
			local values = {}
			for index = 1, AW.MAX_CUSTOM do
				local db = DB().custom[index]
				local name = AW.db and AW:GetCustomGroupName(index) or format(L["Custom Group %d"], index)
				values[index] = db and db.enable and ("|cff00ff00" .. name .. "|r") or name
			end
			return values
		end,
	}
	customArgs.enable = {
		order = 2,
		type = "toggle",
		name = L["Enable"],
	}
	customArgs.name = {
		order = 3,
		type = "input",
		name = L["Name"],
		desc = L["Shown on the mover."],
		disabled = CustomDisabled,
	}
	customArgs.type = module.Segmented({
		order = 10,
		type = "select",
		name = L["Type"],
		disabled = CustomDisabled,
		values = {
			BUFF = L["Buffs"],
			DEBUFF = L["Debuffs"],
			COOLDOWN = L["Cooldowns"],
		},
	}, { "BUFF", "DEBUFF", "COOLDOWN" })
	customArgs.unit = module.Segmented({
		order = 11,
		type = "select",
		name = L["Unit"],
		disabled = function()
			return CustomDisabled() or CustomDB().type == "COOLDOWN"
		end,
		values = {
			player = L["Player"],
			target = L["Target"],
			focus = L["Focus"],
			pet = L["Pet"],
		},
	}, { "player", "target", "focus", "pet" })
	customArgs.onlyMine = {
		order = 12,
		type = "toggle",
		name = L["Only Your Own"],
		desc = L["Only auras you or your pet applied."],
		disabled = function()
			return CustomDisabled() or CustomDB().type == "COOLDOWN"
		end,
	}
	customArgs.pandemic = {
		order = 13,
		type = "toggle",
		name = L["Pandemic Highlight"],
		desc = L["Tints the icon red while the debuff can be refreshed without losing duration (the last 30%)."],
		disabled = function()
			return CustomDisabled() or CustomDB().type ~= "DEBUFF"
		end,
	}
	customArgs.restriction = {
		order = 14,
		type = "description",
		width = "full",
		name = function()
			if CustomDB().type == "COOLDOWN" then
				return L["Shows your spells all the time with their cooldown on them."]
			end
			return L["Since Midnight spell IDs can only be matched for buffs on friendly units and debuffs on enemies. A buff on an enemy or a debuff on yourself is not shown."]
		end,
	}
	customArgs.spells = {
		order = 30,
		type = "input",
		name = L["Spell IDs"],
		desc = format(L["Spell IDs separated by commas, shown in this order. Up to %d."], AW.MAX_SPELLS),
		width = "full",
		multiline = 3,
		disabled = CustomDisabled,
	}
	customArgs.current = {
		order = 31,
		type = "description",
		fontSize = "medium",
		width = "full",
		name = function()
			return format(
				"%s: %s",
				F.String.MERATHILISUI(L["Watched"]),
				SpellListText(AW:ParseSpellIDs(CustomDB().spells))
			)
		end,
	}
	for _, key in ipairs({ "size", "spacing", "direction" }) do
		customArgs[key].disabled = CustomDisabled
	end

	options.auraWatch = {
		type = "group",
		name = module:AddCategorieIcon(L["Aura Watch"], "auras"),
		childGroups = "tab",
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
				name = L["Aura Watch"],
			},
			unsupported = {
				order = 1,
				type = "description",
				name = F.String.Error(L["Aura Watch needs the aura containers of Retail (Midnight) and is not available here."]),
				width = "full",
				hidden = function()
					return AW:IsSupported()
				end,
			},
			enable = module.ToggleCard({
				order = 2,
				name = L["Enable"],
				desc = L["Watches important buffs, debuffs and cooldowns as icons where you want them: your spec's buffs, your debuffs on the target, trinket procs and your own groups of spell IDs. Works in combat with Midnight's hidden aura data."],
				image = I.Media.Icons.Categories.auras,
				disabled = function()
					return not AW:IsSupported()
				end,
			}),
			test = module.ActionCard({
				order = 3,
				type = "execute",
				name = function()
					return AW.testMode and L["Stop Test"] or L["Test"]
				end,
				desc = L["Shows all icons of the enabled groups for 30 seconds so you can check the look and position."],
				disabled = Disabled,
				func = function()
					AW:ToggleTestMode()
				end,
			}, { icon = I.Media.Icons.Categories.auras, compact = true }),
			general = {
				order = 10,
				type = "group",
				name = L["General"],
				disabled = Disabled,
				args = {
					combatOnly = {
						order = 1,
						type = "toggle",
						name = L["Combat Only"],
						desc = L["Only show the icons while you are in combat."],
					},
					tooltip = {
						order = 2,
						type = "toggle",
						name = L["Tooltip"],
						desc = L["Shows the tooltip of an icon on mouseover. Off makes the icons click through."],
					},
					avoidBigWigs = {
						order = 3,
						type = "toggle",
						name = F.NewFeatureText(L["Keep BigWigs Bars Clear"]),
						desc = L["Moves the BigWigs bars out of the way when they would cover an Aura Watch group. They then start right behind it, otherwise they stay where you put them. While the BigWigs anchors are unlocked they show your saved position."],
						hidden = function()
							return not E:IsAddOnEnabled("BigWigs")
						end,
					},
					font = {
						order = 10,
						type = "group",
						name = L["Font"],
						guiInline = true,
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
							durationSize = {
								order = 3,
								type = "range",
								name = L["Duration Size"],
								min = 6,
								max = 40,
								step = 1,
							},
							countSize = {
								order = 4,
								type = "range",
								name = L["Stack Size"],
								min = 6,
								max = 40,
								step = 1,
							},
						},
					},
				},
			},
			presets = {
				order = 20,
				type = "group",
				name = L["Presets"],
				disabled = Disabled,
				args = {
					playerBuffs = PresetGroup(
						1,
						"playerBuffs",
						L["Player Buffs"],
						L["Important buffs of your specialization on you, like cooldowns, procs and defensives."]
					),
					targetDebuffs = PresetGroup(
						2,
						"targetDebuffs",
						L["Target Debuffs"],
						L["Your own damage over time effects and debuffs on your target."],
						true
					),
					trinkets = PresetGroup(
						3,
						"trinkets",
						L["Trinkets"],
						L["The buffs of the on use trinkets you wear. Procs that have their own buff can be added below."]
					),
				},
			},
			custom = {
				order = 30,
				type = "group",
				name = L["Custom Groups"],
				disabled = Disabled,
				get = function(info)
					return CustomDB()[info[#info]]
				end,
				set = function(info, value)
					CustomDB()[info[#info]] = value
					Update()
				end,
				args = customArgs,
			},
		},
	}
end)
