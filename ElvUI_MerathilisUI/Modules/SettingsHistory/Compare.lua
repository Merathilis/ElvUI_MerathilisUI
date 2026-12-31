local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_SettingsHistory") ---@class SettingsHistory
local D = E:GetModule("Distributor")

-------------------------------------------------------------------------------
--  Profile Compare: shows where the active profile differs from another ElvUI
--  profile, another private profile or a preset code, and takes over single
--  settings from there.
--
--  Profiles that are not in use and preset codes only hold what differs from
--  the defaults, so a value that is missing on one side counts as its default.
--
--  A difference: { s = scope, p = { path keys }, a = ours, b = theirs }, a and b
--  are values or whole tables. Colors, lists and entries the defaults don't know
--  (custom texts, custom panels, ...) are one difference each: half of a custom
--  text would be broken.
-------------------------------------------------------------------------------

local abs, format, ipairs, max, next, pairs, rawget, sort, tostring, type =
	math.abs, format, ipairs, math.max, next, pairs, rawget, sort, tostring, type
local gsub, strlower, tconcat = gsub, strlower, table.concat

local InCombatLockdown = InCombatLockdown

local COLOR_KEYS = { r = true, g = true, b = true, a = true }

-- Bookkeeping of the addons, not settings. The paths the history leaves out come on top
local IGNORED = {
	profile = {
		{ "dbConverted" },
		{ "convertPages" },
		{ "mui", "core", "installed" },
		{ "mui", "core", "lastLayoutVersion" },
		{ "WT", "version" },
	},
	private = {
		{ "install_complete" },
		{ "theme" },
		{ "mui", "general", "install_complete" },
		{ "WT", "version" },
	},
}

local ignoreTrie

local function GetIgnoreTrie(scope)
	if not ignoreTrie then
		ignoreTrie = {}
		for trieScope, own in pairs(IGNORED) do
			local trie = {}
			for _, list in ipairs({ own, module.BUILTIN_IGNORED[trieScope] }) do
				for _, path in ipairs(list) do
					local node = trie
					for i = 1, #path - 1 do
						if type(node[path[i]]) ~= "table" then
							node[path[i]] = {}
						end
						node = node[path[i]]
					end
					node[path[#path]] = true
				end
			end
			ignoreTrie[trieScope] = trie
		end
	end
	return ignoreTrie[scope]
end

-------------------------------------------------------------------------------
--  Values
-------------------------------------------------------------------------------
-- Preset codes store fractions with less precision, 0.8 comes back as 0.80000001
local function SameNumber(a, b)
	return a == b or abs(a - b) <= 1e-6 * max(1, abs(a), abs(b))
end

local function SameValue(a, b)
	if type(a) == "number" and type(b) == "number" then
		return SameNumber(a, b)
	elseif type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end

	for key, value in next, a do
		if not SameValue(value, rawget(b, key)) then
			return false
		end
	end
	for key in next, b do
		if rawget(a, key) == nil then
			return false
		end
	end
	return true
end

-- A copy of a table with its defaults filled in
local function Resolve(tbl, candidates)
	local copy = {}
	for key, value in next, tbl do
		if type(value) == "table" then
			copy[key] = Resolve(value, (module.DefaultsFor(candidates, key)))
		else
			copy[key] = value
		end
	end

	if candidates then
		for _, candidate in ipairs(candidates) do
			for key, value in next, candidate do
				if key ~= "*" and key ~= "**" and copy[key] == nil then
					if type(value) == "table" then
						copy[key] = Resolve({}, (module.DefaultsFor(candidates, key)))
					else
						copy[key] = value
					end
				end
			end
		end
	end
	return copy
end

---A table that holds nothing but a color
---@param value any
---@return boolean
function module:IsColor(value)
	if type(value) ~= "table" then
		return false
	end
	for key, component in next, value do
		if not COLOR_KEYS[key] or type(component) ~= "number" then
			return false
		end
	end
	return value.r ~= nil and value.g ~= nil and value.b ~= nil
end

local function IsEmpty(tbl)
	for _, value in next, tbl do
		if type(value) ~= "table" or not IsEmpty(value) then
			return false
		end
	end
	return true
end

-------------------------------------------------------------------------------
--  Compare
-------------------------------------------------------------------------------
local found, currentScope
local path = {}

local function Emit(depth, key, a, b)
	local copy = {}
	for i = 1, depth do
		copy[i] = path[i]
	end
	copy[depth + 1] = key
	found[#found + 1] = { s = currentScope, p = copy, a = a, b = b }
end

local CompareTables

local function CompareKey(depth, key, a, b, candidates, ignore)
	local nextCandidates, default = module.DefaultsFor(candidates, key)

	-- Missing means default
	if nextCandidates then
		a = a == nil and {} or a
		b = b == nil and {} or b
	else
		if a == nil then
			a = default
		end
		if b == nil then
			b = default
		end
	end

	local aTable, bTable = type(a) == "table", type(b) == "table"
	if not aTable and not bTable then
		if not SameValue(a, b) then
			Emit(depth, key, a, b)
		end
		return
	end

	if aTable and bTable then
		local fullA, fullB = Resolve(a, nextCandidates), Resolve(b, nextCandidates)
		if SameValue(fullA, fullB) then
			return
		end

		local isList = fullA[1] ~= nil or fullB[1] ~= nil
		if not isList and not (module:IsColor(fullA) and module:IsColor(fullB)) then
			path[depth + 1] = key
			CompareTables(depth + 1, a, b, nextCandidates, ignore)
			path[depth + 1] = nil
			return
		end
		Emit(depth, key, fullA, fullB)
	else
		-- An entry only one side has, or a table on one side and a value on the other
		if (aTable and b == nil and IsEmpty(a)) or (bTable and a == nil and IsEmpty(b)) then
			return
		end
		Emit(depth, key, aTable and Resolve(a, nextCandidates) or a, bTable and Resolve(b, nextCandidates) or b)
	end
end

CompareTables = function(depth, a, b, candidates, ignore)
	for key, value in next, a do
		local child = ignore and ignore[key]
		if child ~= true then
			CompareKey(depth, key, value, rawget(b, key), candidates, child)
		end
	end
	for key, value in next, b do
		if rawget(a, key) == nil then
			local child = ignore and ignore[key]
			if child ~= true then
				CompareKey(depth, key, nil, value, candidates, child)
			end
		end
	end
end

local function CompareScope(scope, ours, theirs)
	local defaults = module.Defaults(scope)
	currentScope = scope
	CompareTables(0, ours, theirs, defaults and { defaults }, GetIgnoreTrie(scope))
	currentScope = nil
end

local function SortDifferences(a, b)
	if a.s ~= b.s then
		return a.s > b.s -- "profile" before "private"
	end
	return a.sortKey < b.sortKey
end

---Names of the profiles that can be compared with the active one
---@param kind string "profile" or "private"
---@return table names
function module:GetComparableProfiles(kind)
	local db = kind == "private" and E.charSettings or E.data
	local current = db:GetCurrentProfile()
	local names = {}
	for name, data in pairs(db.profiles) do
		if name ~= current and type(data) == "table" then
			names[#names + 1] = name
		end
	end
	sort(names)
	return names
end

---Compares the active settings with another profile or a preset code
---@param kind string "profile", "private" or "code"
---@param source string|table profile name, or a preset from F.Presets.Decode
---@return table? result { kind, name, profile, private, list, outdated }
---@return string? err
function module:CompareWith(kind, source)
	local result = {
		kind = kind,
		profile = E.data:GetCurrentProfile(),
		private = E.charSettings:GetCurrentProfile(),
	}

	found = {}
	if kind == "code" then
		if source.kind ~= "preset" then
			found = nil
			return nil,
				L["Official presets are built when they are applied. Apply the preset first, then compare the two profiles."]
		end

		-- The export leaves out some keys, the same export of our side leaves out the same ones
		local _, profile = D:GetProfileData("profile", result.profile)
		local _, private = D:GetProfileData("private")
		CompareScope("profile", profile or {}, source.profile)
		CompareScope("private", private or {}, source.private)
		result.name = source.meta.name ~= "" and source.meta.name or L["Preset"]
	elseif kind == "private" then
		local other = E.charSettings.profiles[source]
		if other then
			CompareScope("private", E.private, other)
			result.name = source
		end
	else
		local other = E.data.profiles[source]
		if other then
			CompareScope("profile", E.db, other)
			result.name = source
			-- ElvUI converts old settings only when a profile is loaded
			result.outdated = other.dbConverted ~= E.version
		end
	end

	local list = found
	found = nil
	if not result.name then
		return nil, L["This profile no longer exists."]
	end

	for _, difference in ipairs(list) do
		difference.sortKey = strlower(self:FormatPath(difference))
	end
	sort(list, SortDifferences)
	result.list = list
	return result
end

-------------------------------------------------------------------------------
--  Import
-------------------------------------------------------------------------------
-- Reads through AceDB's metatables, so an entry that comes from "*" gets its defaults
local function Write(root, difference)
	local changePath = difference.p
	local node = root
	for i = 1, #changePath - 1 do
		local key = changePath[i]
		if type(node[key]) ~= "table" then
			if difference.b == nil then
				return
			end
			node[key] = {}
		end
		node = node[key]
	end

	local value = difference.b
	if type(value) == "table" then
		value = E:CopyTable({}, value)
	end
	node[changePath[#changePath]] = value

	if value == nil then
		module.PruneEmpty(root, difference.s, changePath)
	end
end

---Takes over settings of a comparison into the active profile
---@param result table from module:CompareWith
---@param selected table { [index in result.list] = true }
---@return number count imported settings
function module:ImportDifferences(result, selected)
	if InCombatLockdown() then
		F.Print(L["Settings can't be changed in combat."])
		return 0
	end

	if result.profile ~= E.data:GetCurrentProfile() or result.private ~= E.charSettings:GetCurrentProfile() then
		F.Print(L["The active profile has changed. Compare again."])
		return 0
	end

	-- Whatever is not recorded yet gets its own entry first
	self:Checkpoint()

	local count = 0
	for index, difference in ipairs(result.list) do
		if selected[index] then
			Write(difference.s == "private" and E.private or E.db, difference)
			count = count + 1
		end
	end

	if count > 0 then
		self:Checkpoint(format(L["Taken over from %s"], result.name))
		F.Print(
			format(
				L["%d |4setting:settings; taken over from %s. A reload applies them everywhere."],
				count,
				result.name
			)
		)
		E:StaticPopup_Show("CONFIG_RL")
	end
	return count
end

-------------------------------------------------------------------------------
--  Display
-------------------------------------------------------------------------------
local function CountEntries(tbl)
	local count = 0
	for _ in next, tbl do
		count = count + 1
	end
	return count
end

---Like FormatValue, but also shows colors and whole entries
---@param value any
---@return string
function module:FormatCompared(value)
	if self:IsColor(value) then
		return format(
			"|TInterface\\Buttons\\WHITE8X8:12:12:0:0:8:8:0:8:0:8:%d:%d:%d|t",
			value.r * 255 + 0.5,
			value.g * 255 + 0.5,
			value.b * 255 + 0.5
		) .. (value.a and value.a < 1 and format(" %d%%", value.a * 100 + 0.5) or "")
	elseif type(value) == "table" then
		return format(L["%d |4entry:entries;"], CountEntries(value))
	end
	return (gsub(self:FormatValue(value), "[\r\n]+", " "))
end

---Key of the area a difference belongs to: the module for plugins, else the ElvUI section
---@param difference table
---@return string key
---@return string owner
---@return string section
function module:GetArea(difference)
	local first, second = tostring(difference.p[1]), difference.p[2]
	local owner = self:GetOwner(difference)
	local section = owner ~= "ElvUI" and second ~= nil and tostring(second) or first
	return tconcat({ difference.s, owner, section }, "\001"), owner, section
end

MER:AddCommand("SETTINGSCOMPARE", { "/muicompare" }, function()
	E:ToggleOptions("mui,modules,settingsTools,profileCompare")
end)
