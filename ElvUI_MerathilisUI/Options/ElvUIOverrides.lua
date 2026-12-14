local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

--[[
	ElvUI options a MerathilisUI feature takes over.

	A feature registers what it overrides once, from its options builder:

	module:RegisterElvUIOverride({
		id = "gradientMode",              -- unique, names the injected banner keys
		name = L["Gradient Mode"],        -- feature name in the overview
		icon = I.Media.Icons.Categories.theme, -- card icon in the overview (optional)
		isActive = function() end,        -- true while the ElvUI options below do nothing
		reason = L["..."],                -- banner text and tooltip line (string or function)
		summary = L["..."],               -- what it overrides, for the overview page
		page = { "modules", "theme" },    -- our options page below "mui" (optional)
		turnOff = function() end,         -- banner button that turns the feature off (optional)
		options = { { "unitframe", ... } }, -- ElvUI options, path below E.Options.args
		allIn = { { "unitframe", ... } }, -- ElvUI groups whose every option is taken over
		groups = { { "unitframe", ... } }, -- ElvUI groups that get the banner on top
	})

	While a feature is active its ElvUI options are grayed out, carry our logo in front of
	their name and the reason in their tooltip, and every listed group shows a banner with
	buttons to our page (and to turn the feature off). Information > ElvUI Overrides lists
	every entry. Nothing changes in ElvUI's options while the feature is off.
]]

local format = format
local ipairs = ipairs
local pairs = pairs
local pcall = pcall
local setmetatable = setmetatable
local tconcat = table.concat
local tinsert = tinsert
local type = type
local unpack = unpack

local CreateTextureMarkup = CreateTextureMarkup

local LOGO =
	CreateTextureMarkup("Interface/AddOns/ElvUI_MerathilisUI/Media/textures/m2", 64, 64, 14, 14, 0, 1, 0, 1, 0, 0)

module.elvuiOverrides = module.elvuiOverrides or {}

function module:RegisterElvUIOverride(entry)
	tinsert(self.elvuiOverrides, entry)
end

local function Resolve(value, info)
	if type(value) == "function" then
		return value(info)
	end

	return value
end

local function OverrideReason(entry)
	return Resolve(entry.reason) or ""
end

local function OpenOurPage(entry)
	if entry.page then
		E.Libs.AceConfigDialog:SelectGroup("ElvUI", "mui", unpack(entry.page))
	end
end

local function OpenElvUIGroup(path)
	E.Libs.AceConfigDialog:SelectGroup("ElvUI", unpack(path))
end

-------------------------------------------------------------------------------
--  Patching ElvUI's option tables
-------------------------------------------------------------------------------
-- AceConfigRegistry validates option tables against a fixed key list, so the
-- bookkeeping lives here instead of on ElvUI's options.
local entriesByOption = setmetatable({}, { __mode = "k" })
local bannered = setmetatable({}, { __mode = "k" })

-- The node at path plus every table on the way to it, root first
local function FindNode(path)
	local chain = {}
	local node = E.Options.args[path[1]]
	chain[1] = node
	for i = 2, #path do
		node = node and node.args and node.args[path[i]]
		chain[i] = node
	end

	return node, chain
end

local function ActiveEntry(option)
	local entries = entriesByOption[option]
	if entries then
		for _, entry in ipairs(entries) do
			if entry.isActive() then
				return entry
			end
		end
	end
end

-- An option with a disabled member of its own no longer inherits its parents' one, so
-- the nearest parent's is kept as the fallback
local function InheritedDisabled(chain, depth)
	for i = depth - 1, 1, -1 do
		local parent = chain[i]
		if parent and parent.disabled ~= nil then
			return parent.disabled
		end
	end
end

local function PatchOption(option, chain, depth, entry)
	local entries = entriesByOption[option]
	if entries then
		for _, known in ipairs(entries) do
			if known == entry then
				return
			end
		end
		tinsert(entries, entry)
		return
	end

	entriesByOption[option] = { entry }

	local name, desc = option.name, option.desc
	local disabled = option.disabled
	if disabled == nil then
		disabled = InheritedDisabled(chain, depth)
	end

	option.disabled = function(info)
		if ActiveEntry(option) then
			return true
		end

		return Resolve(disabled, info) or false
	end

	option.name = function(info)
		local text = Resolve(name, info) or ""
		if ActiveEntry(option) then
			return LOGO .. " " .. text
		end

		return text
	end

	option.desc = function(info)
		local text = Resolve(desc, info)
		local active = ActiveEntry(option)
		if not active then
			return text
		end

		local hint = F.cOption(OverrideReason(active), "orange")
		return text and text ~= "" and (text .. "\n\n" .. hint) or hint
	end
end

local function PatchPath(path, entry)
	local option, chain = FindNode(path)
	if option and option.type ~= "group" then
		PatchOption(option, chain, #path, entry)
	end
end

-- Every option directly in the group (and in its inline subgroups)
local function PatchAllIn(path, entry)
	local group = FindNode(path)
	if not (group and group.args) then
		return
	end

	for key, child in pairs(group.args) do
		local childPath = { unpack(path) }
		childPath[#childPath + 1] = key
		if child.type == "group" then
			if child.inline or child.guiInline then
				PatchAllIn(childPath, entry)
			end
		elseif child.type ~= "description" and child.type ~= "header" and child.type ~= "execute" then
			PatchPath(childPath, entry)
		end
	end
end

local function AddBanner(path, entry)
	local group = FindNode(path)
	if not (group and group.type == "group" and group.args) then
		return
	end

	bannered[group] = bannered[group] or {}
	if bannered[group][entry] then
		return
	end
	bannered[group][entry] = true

	local function Hidden()
		return not entry.isActive()
	end

	local key = "merOverride_" .. entry.id
	group.args[key] = {
		order = -100,
		type = "description",
		fontSize = "medium",
		width = "full",
		name = function()
			return LOGO .. " " .. F.cOption(OverrideReason(entry), "orange")
		end,
		hidden = Hidden,
	}

	if entry.page then
		group.args[key .. "Open"] = {
			order = -99,
			type = "execute",
			name = format(L["Open %s Settings"], MER.Title),
			func = function()
				OpenOurPage(entry)
			end,
			disabled = false,
			hidden = Hidden,
		}
	end

	if entry.turnOff then
		group.args[key .. "TurnOff"] = {
			order = -98,
			type = "execute",
			name = format(L["Turn Off %s"], entry.name),
			confirm = true,
			confirmText = format(L["Turn off %s? The ElvUI settings it takes over take effect again."], entry.name),
			func = function()
				entry.turnOff()
				E.Libs.AceConfigRegistry:NotifyChange("ElvUI")
			end,
			disabled = false,
			hidden = Hidden,
		}
	end

	group.args[key .. "Spacer"] = {
		order = -97,
		type = "description",
		name = " ",
		width = "full",
		hidden = Hidden,
	}
end

local function ApplyOverrides()
	for _, entry in ipairs(module.elvuiOverrides) do
		for _, path in ipairs(entry.options or {}) do
			PatchPath(path, entry)
		end
		for _, path in ipairs(entry.allIn or {}) do
			PatchAllIn(path, entry)
		end
		for _, path in ipairs(entry.groups or {}) do
			AddBanner(path, entry)
		end
	end
end

-------------------------------------------------------------------------------
--  Overview page
-------------------------------------------------------------------------------
local COLOR_ACTIVE = I.Strings.Colors[I.Enum.Colors.GOOD]
local COLOR_INACTIVE = I.Strings.Colors[I.Enum.Colors.MUTED]
local COLOR_ELVUI = I.Strings.Colors[I.Enum.Colors.ELVUI]
local READY_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14:0:0|t"

local function Muted(text)
	return F.String.Color(text, I.Enum.Colors.MUTED)
end

local function NodeName(node, key)
	local name = node and node.name
	if type(name) == "function" then
		local ok, value = pcall(name, { key })
		name = ok and value or nil
	end

	return type(name) == "string" and name or key
end

-- "UnitFrames > Colors > Health", the way there muted and the target itself bright
local function Breadcrumb(path)
	local _, chain = FindNode(path)
	local names = {}
	for i = 1, #path do
		names[i] = NodeName(chain[i], path[i])
	end

	local last = names[#names]
	names[#names] = nil
	if #names == 0 then
		return last
	end

	return Muted(tconcat(names, " > ") .. " > ") .. last
end

-- Options a group-wide entry covers, counted the way PatchAllIn walks them
local function CountAllIn(path)
	local group = FindNode(path)
	local count = 0
	if group and group.args then
		for key, child in pairs(group.args) do
			if child.type == "group" then
				if child.inline or child.guiInline then
					local childPath = { unpack(path) }
					childPath[#childPath + 1] = key
					count = count + CountAllIn(childPath)
				end
			elseif child.type ~= "description" and child.type ~= "header" and child.type ~= "execute" then
				count = count + 1
			end
		end
	end

	return count
end

local function CountSettings(entry)
	local count = #(entry.options or {})
	for _, path in ipairs(entry.allIn or {}) do
		count = count + CountAllIn(path)
	end

	return count
end

local function CardTitle(entry)
	local status
	if entry.isActive() then
		status = READY_ICON .. " " .. F.String.Good(L["Active"])
	else
		status = Muted(L["Inactive"])
	end

	return entry.name .. "   " .. status
end

local function CardBody(entry)
	local lines = { entry.summary or OverrideReason(entry), "" }

	lines[#lines + 1] =
		F.String.Color(format(L["%d ElvUI settings taken over:"], CountSettings(entry)), I.Enum.Colors.ELVUI)

	-- Whole groups first; a single option only when its group is not listed already
	local seen = {}
	local function AddPlace(path)
		local key = tconcat(path, "\001")
		if not seen[key] then
			seen[key] = true
			lines[#lines + 1] = "   " .. Breadcrumb(path)
		end
	end

	for _, path in ipairs(entry.groups or {}) do
		AddPlace(path)
	end
	for _, path in ipairs(entry.allIn or {}) do
		AddPlace(path)
	end
	for _, path in ipairs(entry.options or {}) do
		if not seen[tconcat(path, "\001", 1, #path - 1)] then
			AddPlace(path)
		end
	end

	return tconcat(lines, "\n")
end

local function ActiveCount()
	local count = 0
	for _, entry in ipairs(module.elvuiOverrides) do
		if entry.isActive() then
			count = count + 1
		end
	end

	return count
end

-- The ElvUI page an entry's "Open ElvUI Settings" goes to
local function ElvUIGroupOf(entry)
	local path = entry.groups and entry.groups[1] or entry.allIn and entry.allIn[1]
	if path then
		return path
	end

	path = entry.options and entry.options[1]
	return path and { unpack(path, 1, #path - 1) }
end

module:AddOptions(function()
	local args = {}

	F.MarkTabAsNew("elvuiOverrides")
	module.options.information.args.elvuiOverrides = {
		order = 1.5,
		type = "group",
		name = module:AddCategorieIcon(L["ElvUI Overrides"], "Config"),
		args = args,
	}

	args.header = {
		order = 1,
		type = "header",
		name = L["ElvUI Overrides"],
	}

	local intro = module.TextCard(2, function()
		return format(
			L["Some %s features replace ElvUI settings. While such a feature is on, the ElvUI settings it takes over do nothing: in ElvUI's options they are grayed out and marked with the %s logo, and their page tells you where to change them instead."],
			MER.Title,
			MER.Title
		) .. "\n\n" .. format(
			L["%s of %s features take over ElvUI settings right now."],
			F.String.Good(ActiveCount()),
			#module.elvuiOverrides
		)
	end, L["Why can't I change this ElvUI setting?"], I.Media.Icons.Brands.MerathilisUI)
	args.intro = intro

	args.featuresHeader = {
		order = 3,
		type = "header",
		name = L["Features"],
	}

	for index, entry in ipairs(module.elvuiOverrides) do
		local order = 10 + index * 10

		-- The card's title and accent follow the state: AceConfigDialog reads the name
		-- first and hands `arg` over afterwards, so the name call refreshes it
		local card = module.TextCard(order, nil, entry.name, entry.icon)
		card.arg.color = COLOR_ACTIVE
		card.name = function()
			card.arg.title = CardTitle(entry)
			card.arg.color = entry.isActive() and COLOR_ACTIVE or COLOR_INACTIVE
			return CardBody(entry)
		end
		args[entry.id] = card

		if entry.page then
			args[entry.id .. "Open"] = module.ActionCard({
				order = order + 1,
				name = format(L["Open %s Settings"], MER.Title),
				width = 1.4,
				func = function()
					OpenOurPage(entry)
				end,
			}, { compact = true, icon = I.Media.Icons.Brands.MerathilisUI })
		end

		local elvGroup = ElvUIGroupOf(entry)
		if elvGroup then
			args[entry.id .. "Elv"] = module.ActionCard({
				order = order + 2,
				name = L["Open ElvUI Settings"],
				width = 1.2,
				func = function()
					OpenElvUIGroup(elvGroup)
				end,
			}, { compact = true, icon = I.Media.Icons.Brands.Tukui, color = COLOR_ELVUI })
		end

		if entry.turnOff then
			args[entry.id .. "TurnOff"] = module.ActionCard({
				order = order + 3,
				name = format(L["Turn Off %s"], entry.name),
				width = 1.4,
				confirm = true,
				confirmText = format(L["Turn off %s? The ElvUI settings it takes over take effect again."], entry.name),
				func = function()
					entry.turnOff()
					E.Libs.AceConfigRegistry:NotifyChange("ElvUI")
				end,
				hidden = function()
					return not entry.isActive()
				end,
			}, { compact = true, icon = I.Media.Icons.Warning, color = module.RESET_COLOR })
		end

		args[entry.id .. "Spacer"] = {
			order = order + 4,
			type = "description",
			name = " ",
			width = "full",
		}
	end
end)

-- ElvUI's option tables exist once the tree is assembled
module:AddOptionsPostBuild(function()
	if E.Options and E.Options.args then
		ApplyOverrides()
	end
end)
