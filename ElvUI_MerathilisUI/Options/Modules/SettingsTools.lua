local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

local date, format, min, select = date, format, min, select
local tconcat = table.concat

local MAX_LINES = 60 -- changes listed on the page
local MAX_CHOICES = 300 -- changes in the dropdown for a single undo

-- Settings Finder and Settings History share one tab
-- Built on the first open of the options, see module:AddOptions in Options/Core.lua
module:AddOptions(function()
	local SF = MER:GetModule("MER_SettingsFinder")
	local SH = MER:GetModule("MER_SettingsHistory")
	local db = E.global.mui.settingsHistory

	local options = module.options.modules.args
	local selectedId, selectedChange

	local function Refresh()
		E.Libs.AceConfigRegistry:NotifyChange("ElvUI")
	end

	local function Disabled()
		return not db.enable
	end

	local function SelectedEntry()
		return selectedId and SH:GetEntry(selectedId)
	end

	local function NoEntry()
		return not db.enable or not SelectedEntry()
	end

	local function EntryValues()
		local values, sorting = {}, {}
		local entries = SH:GetEntries()
		for i = #entries, 1, -1 do
			local entry = entries[i]
			local text = format(
				"#%d  %s  %s (%d)",
				entry.id,
				date("%Y-%m-%d %H:%M", entry.time),
				entry.label or "",
				entry.count or 0
			)
			if entry.undone then
				text = F.String.Muted(text)
			end
			values[entry.id] = text
			sorting[#sorting + 1] = entry.id
		end
		return values, sorting
	end

	local function EntryInfo()
		local entry = SelectedEntry()
		if not entry then
			return L["Pick an entry to see what changed. Each entry is one batch of changes: what you changed between opening and closing the options, a profile switch, an import..."]
		end

		local lines = {
			format(L["Character: %s"], entry.char or "?"),
			format(L["Profile: %s"], entry.profile or "?"),
			format(L["Changes: %d"], entry.count or 0),
		}
		if entry.undone then
			lines[#lines + 1] = F.String.Muted(L["This entry was undone."])
		end
		if entry.truncated then
			lines[#lines + 1] = F.String.Warning(L["Too many changes, only the first ones were recorded."])
		end
		lines[#lines + 1] = " "

		local changes = entry.changes
		for i = 1, min(#changes, MAX_LINES) do
			local text = SH:FormatChange(changes[i])
			if changes[i].s ~= "profile" then
				text = text .. " " .. F.String.Muted("(" .. SH:GetScopeName(changes[i].s) .. ")")
			end
			if SH:ChangedSince(entry, changes[i]) then
				text = text .. " " .. F.String.Warning(L["(changed again later)"])
			end
			lines[#lines + 1] = text
		end
		if #changes > MAX_LINES then
			lines[#lines + 1] = F.String.Muted(format(L["... and %d more"], #changes - MAX_LINES))
		end

		return tconcat(lines, "\n")
	end

	local function ChangeValues()
		local values, sorting = {}, {}
		local entry = SelectedEntry()
		if entry then
			for i = 1, min(#entry.changes, MAX_CHOICES) do
				local change = entry.changes[i]
				values[i] = format(
					"%s: %s -> %s",
					SH:FormatPath(change),
					SH:FormatValue(change.o),
					SH:FormatValue(change.n)
				)
				sorting[i] = i
			end
		end
		return values, sorting
	end

	local function NoChange()
		local entry = SelectedEntry()
		return not db.enable or not entry or not selectedChange or not entry.changes[selectedChange]
	end

	F.MarkTabAsNew("settingsTools")
	F.MarkTabAsNew("settingsFinder")
	F.MarkTabAsNew("settingsHistory")
	options.settingsTools = {
		type = "group",
		name = module:AddCategorieIcon(L["Settings Tools"], "Config"),
		childGroups = "tab",
		args = {
			header = {
				order = 0,
				type = "header",
				name = F.NewFeatureText(L["Settings Tools"]),
			},
			description = {
				order = 1,
				type = "description",
				name = L["Two helpers for your settings: the Settings Finder shows which options page belongs to a part of your interface, the Settings History records your changes and can undo them."],
				fontSize = "medium",
				width = "full",
			},
			settingsFinder = {
				order = 10,
				type = "group",
				name = L["Settings Finder"],
				args = {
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
			},
			settingsHistory = {
				order = 20,
				type = "group",
				name = L["Settings History"],
				args = {
					description = {
						order = 1,
						type = "description",
						name = L["A time machine for your settings: every change to ElvUI, WindTools, MerathilisUI and other ElvUI plugins is recorded, with the old and the new value. Undo a whole batch, like a profile reset or an import, or a single setting."]
							.. "\n\n"
							.. format(
								L["%s opens this page, %s undoes your last change."],
								F.String.MERATHILISUI("/muihistory"),
								F.String.MERATHILISUI("/muiundo")
							),
						fontSize = "medium",
						width = "full",
					},
					enable = module.ToggleCard({
						order = 2,
						name = F.NewFeatureText(L["Enable"]),
						desc = L["Records what changes in your settings. Keeps a copy of your settings in memory to compare with."],
						image = I.Media.Icons.Categories.Save,
						get = function()
							return db.enable
						end,
						set = function(_, value)
							SH:SetEnabled(value)
						end,
					}),
					settings = {
						order = 3,
						type = "group",
						inline = true,
						name = L["Recording"],
						disabled = Disabled,
						args = {
							maxEntries = {
								order = 1,
								type = "range",
								name = L["Entries to keep"],
								desc = L["Older entries are removed when there are more."],
								min = 10,
								max = 200,
								step = 5,
								get = function()
									return db.maxEntries
								end,
								set = function(_, value)
									db.maxEntries = value
									SH:TrimEntries()
								end,
							},
							recordGlobal = {
								order = 2,
								type = "toggle",
								name = L["Account Settings"],
								desc = L["Also records the settings ElvUI and its plugins keep for the whole account, like filters."],
								get = function()
									return db.recordGlobal
								end,
								set = function(_, value)
									db.recordGlobal = value
									SH:TakeBaseline()
								end,
							},
							onOptionsClose = {
								order = 3,
								type = "toggle",
								name = L["When the options close"],
								desc = L["Records an entry when you close the options window."],
								get = function()
									return db.onOptionsClose
								end,
								set = function(_, value)
									db.onOptionsClose = value
								end,
							},
							onLoadingScreen = {
								order = 4,
								type = "toggle",
								name = L["At loading screens"],
								desc = L["Records an entry at loading screens, reloads and logouts, so changes made outside of the options are caught too."],
								get = function()
									return db.onLoadingScreen
								end,
								set = function(_, value)
									db.onLoadingScreen = value
								end,
							},
						},
					},
					history = {
						order = 4,
						type = "group",
						inline = true,
						name = L["History"],
						disabled = Disabled,
						args = {
							checkpoint = {
								order = 1,
								type = "execute",
								name = L["Record Now"],
								desc = L["Records what changed since the last entry right away, without closing the options."],
								func = function()
									local entry = SH:Checkpoint(L["Recorded by hand"])
									if entry then
										selectedId, selectedChange = entry.id, nil
									else
										F.Print(L["Nothing changed since the last entry."])
									end
									Refresh()
								end,
							},
							entry = {
								order = 2,
								type = "select",
								name = L["Entry"],
								width = "double",
								values = function()
									return (EntryValues())
								end,
								sorting = function()
									return select(2, EntryValues())
								end,
								get = function()
									return selectedId
								end,
								set = function(_, value)
									selectedId, selectedChange = value, nil
								end,
							},
							info = {
								order = 3,
								type = "description",
								name = EntryInfo,
								fontSize = "medium",
								width = "full",
							},
							undo = {
								order = 4,
								type = "execute",
								name = L["Undo Entry"],
								desc = L["Puts every setting of this entry back to what it was before. The undo becomes an entry of its own, so it can be undone as well."],
								disabled = NoEntry,
								confirm = true,
								confirmText = L["Put all settings of this entry back to their old values?"],
								func = function()
									local entry = SelectedEntry()
									if entry then
										SH:Undo(entry)
										Refresh()
									end
								end,
							},
							spacer = {
								order = 5,
								type = "description",
								name = " ",
								width = "full",
							},
							change = {
								order = 6,
								type = "select",
								name = L["Single Setting"],
								width = "double",
								disabled = NoEntry,
								values = function()
									return (ChangeValues())
								end,
								sorting = function()
									return select(2, ChangeValues())
								end,
								get = function()
									return selectedChange
								end,
								set = function(_, value)
									selectedChange = value
								end,
							},
							undoChange = {
								order = 7,
								type = "execute",
								name = L["Undo Setting"],
								desc = L["Puts only this setting back to its old value."],
								disabled = NoChange,
								func = function()
									local entry = SelectedEntry()
									if entry and selectedChange then
										SH:Undo(entry, { [selectedChange] = true })
										Refresh()
									end
								end,
							},
							ignoreChange = {
								order = 8,
								type = "execute",
								name = L["Ignore Setting"],
								desc = L["Leaves this setting out of the history from now on. Useful for values an addon changes on its own."],
								disabled = NoChange,
								func = function()
									local entry = SelectedEntry()
									local change = entry and selectedChange and entry.changes[selectedChange]
									if change then
										SH:IgnorePath(change.s, change.p)
										F.Print(format(L["%s is no longer recorded."], SH:FormatPath(change)))
									end
								end,
							},
							spacer2 = {
								order = 9,
								type = "description",
								name = " ",
								width = "full",
							},
							unignore = {
								order = 10,
								type = "execute",
								name = L["Record Ignored Again"],
								desc = function()
									return format(L["Settings you ignored: %d"], #db.ignored)
								end,
								disabled = function()
									return not db.enable or #db.ignored == 0
								end,
								func = function()
									SH:UnignoreAll()
									Refresh()
								end,
							},
							clear = {
								order = 11,
								type = "execute",
								name = L["Clear History"],
								confirm = true,
								confirmText = L["Delete all entries of the settings history?"],
								func = function()
									SH:ClearHistory()
									selectedId, selectedChange = nil, nil
									Refresh()
								end,
							},
						},
					},
				},
			},
		},
	}

	-- New entries while the page is open
	F.Event.RegisterCallback("MER.SettingsHistory.Updated", function()
		if E.Libs.AceConfigDialog.OpenFrames.ElvUI then
			Refresh()
		end
	end, "MER_Options_SettingsHistory")
end)
