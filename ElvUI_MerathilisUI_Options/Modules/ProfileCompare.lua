local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

local format, ipairs, min, next, pairs, select = format, ipairs, min, next, pairs, select
local gsub, strfind, strlower, strtrim, type = gsub, strfind, strlower, strtrim, type
local sort, tconcat, wipe = sort, table.concat, wipe

local MAX_ROWS = 100 -- checkboxes on the page, the rest is reached with the area and the search

F.MarkTabAsNew("settingsTools")
F.MarkTabAsNew("profileCompare")

-- Third tab of the Settings Tools, see SettingsTools.lua
module:AddOptions(function()
	local SH = MER:GetModule("MER_SettingsHistory")

	local kind, source, code = "profile", nil, ""
	local result, err
	local area, search = "ALL", ""
	local selected = {} -- [index in result.list] = true

	local function Compare()
		result, err = nil, nil
		wipe(selected)
		area, search = "ALL", ""

		if kind ~= "code" then
			if source then
				result, err = SH:CompareWith(kind, source)
			end
		elseif code ~= "" then
			local preset
			preset, err = F.Presets.Decode(code)
			if preset then
				result, err = SH:CompareWith(kind, preset)
				if result then
					result.warnings = F.Presets.GetWarnings(preset)
				end
			end
		end
	end

	local function NoResult()
		return not result or #result.list == 0
	end

	-- ElvUI's own name of a section, colors and icons removed
	local function SectionName(owner, section)
		local option = owner == "ElvUI" and E.Options.args[section]
		local name = type(option) == "table" and option.name
		if type(name) == "string" and name ~= "" then
			return strtrim(F.String.Strip(name))
		end
		return section
	end

	local function AreaValues()
		local values, sorting, counts = {}, {}, {}
		if not result then
			return values, sorting
		end

		for _, difference in ipairs(result.list) do
			local key, owner, section = SH:GetArea(difference)
			if not counts[key] then
				counts[key] = 0
				local text = format("%s: %s", owner, SectionName(owner, section))
				if difference.s == "private" then
					text = format("%s (%s)", text, SH:GetScopeName("private"))
				end
				values[key] = text
				sorting[#sorting + 1] = key
			end
			counts[key] = counts[key] + 1
		end

		sort(sorting, function(a, b)
			return values[a] < values[b]
		end)
		for key, count in pairs(counts) do
			values[key] = format("%s (%d)", values[key], count)
		end

		values.ALL = format("%s (%d)", L["All Areas"], #result.list)
		tinsert(sorting, 1, "ALL")
		return values, sorting
	end

	-- Indexes of the differences that match the area and the search
	local function Matching()
		local indexes = {}
		if result then
			local needle = strlower(search)
			for index, difference in ipairs(result.list) do
				if
					(area == "ALL" or SH:GetArea(difference) == area)
					and (needle == "" or strfind(difference.sortKey, needle, 1, true))
				then
					indexes[#indexes + 1] = index
				end
			end
		end
		return indexes
	end

	local function CountSelected()
		local count = 0
		for _ in next, selected do
			count = count + 1
		end
		return count
	end

	local function Summary()
		if err then
			return F.String.Error(err)
		elseif not result then
			return L["Pick what to compare your active profile with. Nothing is changed until you take something over."]
		elseif #result.list == 0 then
			return F.String.Good(L["No differences, both sides have the same settings."])
		end

		local lines = {
			format(
				L["%d |4difference:differences; to %s. Each line shows your value first, then the other one."],
				#result.list,
				F.String.MERATHILISUI(gsub(result.name, "|", "||"))
			),
		}
		if result.outdated then
			lines[#lines + 1] = F.String.Warning(
				L["This profile was last used with another version of ElvUI, some of its settings may be out of date. Switch to it once to bring it up to date."]
			)
		end
		for _, warning in ipairs(result.warnings or {}) do
			lines[#lines + 1] = F.String.Warning(warning)
		end
		return tconcat(lines, "\n")
	end

	local function ConfirmText()
		local text = format(
			L["Take over %d |4setting:settings; from %s into your active profile?"],
			CountSelected(),
			result and gsub(result.name, "|", "||") or ""
		)
		if not SH.ready then
			text = text .. "\n\n" .. F.String.Warning(L["The Settings History is off, so this can't be undone."])
		end
		return text
	end

	module.options.modules.args.settingsTools.args.profileCompare = {
		order = 30,
		type = "group",
		name = L["Compare Profiles"],
		args = {
			description = {
				order = 1,
				type = "description",
				name = L["Compares your active profile with another profile or a preset code and lists every setting that differs. Tick the ones you like and take them over, everything else stays as it is."]
					.. "\n\n"
					.. format(L["%s opens this page."], F.String.MERATHILISUI("/muicompare"))
					.. "\n ",
				fontSize = "medium",
				width = "full",
			},
			source = {
				order = 2,
				type = "group",
				inline = true,
				name = L["Compare with"],
				args = {
					kind = {
						order = 1,
						type = "select",
						name = L["Type"],
						values = {
							profile = L["ElvUI Profile"],
							private = L["Private Profile"],
							code = L["Preset Code"],
						},
						sorting = { "profile", "private", "code" },
						get = function()
							return kind
						end,
						set = function(_, value)
							kind, source = value, nil
							Compare()
						end,
					},
					profile = {
						order = 2,
						type = "select",
						name = L["Profile"],
						width = "double",
						hidden = function()
							return kind == "code"
						end,
						values = function()
							local values = {}
							for _, name in ipairs(SH:GetComparableProfiles(kind)) do
								values[name] = gsub(name, "|", "||")
							end
							return values
						end,
						sorting = function()
							return SH:GetComparableProfiles(kind)
						end,
						get = function()
							return source
						end,
						set = function(_, value)
							source = value
							Compare()
						end,
					},
					refresh = {
						order = 3,
						type = "execute",
						name = L["Compare Again"],
						desc = L["Reads both sides again, for example after you changed settings."],
						hidden = function()
							return not result
						end,
						func = Compare,
					},
					code = {
						order = 4,
						type = "input",
						name = L["Preset Code"],
						multiline = 6,
						width = "full",
						hidden = function()
							return kind ~= "code"
						end,
						get = function()
							return code
						end,
						set = function(_, value)
							code = strtrim(value or "")
							Compare()
						end,
					},
					summary = {
						order = 5,
						type = "description",
						name = Summary,
						fontSize = "medium",
						width = "full",
					},
				},
			},
			differences = {
				order = 3,
				type = "group",
				inline = true,
				name = L["Differences"],
				hidden = NoResult,
				args = {
					area = {
						order = 1,
						type = "select",
						name = L["Area"],
						width = "double",
						values = function()
							return (AreaValues())
						end,
						sorting = function()
							return select(2, AreaValues())
						end,
						get = function()
							return area
						end,
						set = function(_, value)
							area = value
						end,
					},
					search = {
						order = 2,
						type = "input",
						name = L["Search"],
						desc = L["Only lists settings with this text in their path."],
						get = function()
							return search
						end,
						set = function(_, value)
							search = strtrim(value or "")
						end,
					},
					selectAll = {
						order = 3,
						type = "execute",
						name = function()
							return format(L["Select Listed (%d)"], #Matching())
						end,
						desc = L["Ticks every setting that matches the area and the search, also the ones that don't fit on the page."],
						func = function()
							for _, index in ipairs(Matching()) do
								selected[index] = true
							end
						end,
					},
					selectNone = {
						order = 4,
						type = "execute",
						name = L["Clear Selection"],
						disabled = function()
							return next(selected) == nil
						end,
						func = function()
							wipe(selected)
						end,
					},
					import = {
						order = 5,
						type = "execute",
						name = function()
							return format(L["Take Over Selected (%d)"], CountSelected())
						end,
						desc = L["Writes the ticked settings into your active profile. With the Settings History on, this becomes one entry you can undo."],
						disabled = function()
							return next(selected) == nil
						end,
						confirm = ConfirmText,
						func = function()
							if result and SH:ImportDifferences(result, selected) > 0 then
								local keepArea, keepSearch = area, search
								Compare()
								search = keepSearch
								if AreaValues()[keepArea] then
									area = keepArea
								end
							end
						end,
					},
					list = {
						order = 6,
						type = "multiselect",
						name = L["Setting: yours -> other"],
						width = "full",
						values = function()
							local values = {}
							local indexes = Matching()
							for i = 1, min(#indexes, MAX_ROWS) do
								local difference = result.list[indexes[i]]
								values[indexes[i]] = format(
									"%s: %s -> %s",
									gsub(SH:FormatPath(difference), "|", "||"),
									SH:FormatCompared(difference.a),
									SH:FormatCompared(difference.b)
								)
							end
							return values
						end,
						get = function(_, index)
							return selected[index] or false
						end,
						set = function(_, index, value)
							selected[index] = value or nil
						end,
					},
					more = {
						order = 7,
						type = "description",
						name = function()
							local count = #Matching()
							if count == 0 then
								return F.String.Muted(L["Nothing matches the search."])
							elseif count > MAX_ROWS then
								return F.String.Muted(
									format(L["... and %d more. Pick an area or search to see them."], count - MAX_ROWS)
								)
							end
							return ""
						end,
						width = "full",
					},
				},
			},
		},
	}
end)
