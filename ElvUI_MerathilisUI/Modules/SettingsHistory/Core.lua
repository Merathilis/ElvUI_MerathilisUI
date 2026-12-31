local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_SettingsHistory") ---@class SettingsHistory

-------------------------------------------------------------------------------
--  Settings History: a time machine for the settings of ElvUI and every plugin
--  that keeps its settings in ElvUI's databases (MerathilisUI, WindTools, ...).
--
--  A copy of the profile, private and global databases is kept as baseline.
--  At a checkpoint (options window closed, loading screen, profile switched,
--  copied or reset, or by hand) the live databases are compared with it: what
--  changed becomes one history entry, then the baseline moves on. An entry, or
--  a single change of it, can be undone, the undo itself becomes an entry again.
--
--  AceDB copies the defaults into the live tables and strips them again on a
--  profile switch or at logout, so a value that appears or vanishes is only a
--  change when it differs from its default.
--
--  Store: MER_SettingsHistoryDB, its own saved variable, so profile exports
--  never carry the history.
--    entries[i] = { id, time, label, char, profile, private, count, truncated,
--                   undone, changes = { { s = scope, p = { path keys }, o = old, n = new } } }
--  Newest entry last. Scopes: "profile" (E.db), "private" (E.private, per
--  character), "global" (E.global).
-------------------------------------------------------------------------------

local _G = _G
local format, ipairs, next, pairs, rawget, tconcat, time, tostring, tremove, type =
	format, ipairs, next, pairs, rawget, table.concat, time, tostring, tremove, type
local strsub, gsub, unpack = strsub, gsub, unpack

local C_Timer_After = C_Timer.After
local InCombatLockdown = InCombatLockdown
local hooksecurefunc = hooksecurefunc

local STORE_VERSION = 1
local MAX_CHANGES = 5000 -- per entry: a profile import fits, a runaway addon can't flood the saved variable

module.SCOPES = { "profile", "private", "global" }

-- Data that addons keep in the settings databases but nobody sets by hand
local BUILTIN_IGNORED = {
	profile = {},
	private = {
		{ "mui", "groupFinder" },
		{ "mui", "autoCombatLog" },
		{ "mui", "keybindProfiles", "handled" },
		{ "mui", "keybindProfiles", "backup" },
		{ "mui", "actionBarLayouts", "backup" },
	},
	global = {
		{ "general", "AceGUI" }, -- size of the options window
		{ "mui", "settingsHistory" },
		{ "mui", "hearthstones" },
		{ "mui", "groupFinder" },
		{ "mui", "colorPicker" },
		{ "mui", "developer" },
		{ "mui", "fishing" },
		{ "mui", "mediaPlayer" },
		{ "mui", "mail" },
		{ "mui", "core", "autoCopyPrivateProfile", "initializedCharacters" },
		{ "mui", "addonManager", "bisect" },
		{ "mui", "addonManager", "profilePanel" },
		{ "mui", "addonManager", "width" },
		{ "mui", "addonManager", "height" },
		{ "mui", "auctionFavorites", "list" },
		{ "mui", "auctionFavorites", "removed" },
		{ "mui", "auctionFavorites", "presets", "added" },
		{ "mui", "keybindProfiles", "profiles" },
		{ "mui", "actionBarLayouts", "profiles" },
	},
}

local STOP = {} -- marks the end of an ignored path in the ignore trie

local baseline = {} -- [scope] = copy of the live table
local baselineProfile, baselinePrivate
local ignoreTrie
local pendingLabel
local checkpointQueued = false

local function DB()
	return E.global.mui.settingsHistory
end

local function Store()
	local store = _G.MER_SettingsHistoryDB
	if type(store) ~= "table" or store.version ~= STORE_VERSION or type(store.entries) ~= "table" then
		store = { version = STORE_VERSION, nextId = 1, entries = {} }
		_G.MER_SettingsHistoryDB = store
	end
	return store
end

local function CharacterKey()
	return format("%s - %s", E.myname, E.myrealm)
end

local function IsValue(value)
	local valueType = type(value)
	return valueType == "string" or valueType == "number" or valueType == "boolean"
end

-------------------------------------------------------------------------------
--  Databases
-------------------------------------------------------------------------------
local function CurrentProfile()
	return E.data:GetCurrentProfile()
end

local function CurrentPrivate()
	return E.charSettings:GetCurrentProfile()
end

-- The live table a scope is compared with
local function LiveTable(scope)
	if scope == "profile" then
		if baselineProfile and baselineProfile ~= CurrentProfile() then
			-- Switched since the baseline: the changes were made in the old profile
			return E.data.profiles[baselineProfile] or {}
		end
		return E.db
	elseif scope == "private" then
		if baselinePrivate and baselinePrivate ~= CurrentPrivate() then
			return E.charSettings.profiles[baselinePrivate] or {}
		end
		return E.private
	end
	return E.global
end

local function Defaults(scope)
	if scope == "profile" then
		return E.data.defaults and E.data.defaults.profile
	elseif scope == "private" then
		return E.charSettings.defaults and E.charSettings.defaults.profile
	end
	return E.data.defaults and E.data.defaults.global
end

-- Candidates for the defaults one level deeper, AceDB's "*" and "**" included,
-- plus the default value itself when the key holds no table
local function DefaultsFor(candidates, key)
	if not candidates then
		return nil, nil
	end

	local nextCandidates, value
	for i = 1, #candidates do
		local candidate = candidates[i]
		local entry = rawget(candidate, key)
		if entry == nil then
			entry = rawget(candidate, "*")
		end
		if type(entry) == "table" then
			nextCandidates = nextCandidates or {}
			nextCandidates[#nextCandidates + 1] = entry
		elseif entry ~= nil and value == nil then
			value = entry
		end

		local any = rawget(candidate, "**")
		if type(any) == "table" then
			nextCandidates = nextCandidates or {}
			nextCandidates[#nextCandidates + 1] = any
		end
	end

	return nextCandidates, value
end

-- True when the defaults hold a table at the first `depth` keys of a path
local function HasDefaultTable(scope, path, depth)
	local defaults = Defaults(scope)
	local candidates = defaults and { defaults }
	for i = 1, depth do
		candidates = DefaultsFor(candidates, path[i])
		if not candidates then
			return false
		end
	end
	return true
end

---Default value of a setting, nil when it has none
---@param scope string
---@param path table
---@return any
function module:GetDefault(scope, path)
	local defaults = Defaults(scope)
	local candidates = defaults and { defaults }
	local value
	for i = 1, #path do
		candidates, value = DefaultsFor(candidates, path[i])
		if i < #path and not candidates then
			return nil
		end
	end
	return value
end

-------------------------------------------------------------------------------
--  Ignored paths
-------------------------------------------------------------------------------
local function AddToTrie(trie, path)
	local node = trie
	for _, key in ipairs(path) do
		key = tostring(key)
		node[key] = node[key] or {}
		node = node[key]
	end
	node[STOP] = true
end

function module:BuildIgnoreTrie()
	ignoreTrie = {}
	for _, scope in ipairs(self.SCOPES) do
		ignoreTrie[scope] = {}
		for _, path in ipairs(BUILTIN_IGNORED[scope]) do
			AddToTrie(ignoreTrie[scope], path)
		end
	end

	for _, item in ipairs(DB().ignored) do
		if ignoreTrie[item.scope] and type(item.path) == "table" then
			AddToTrie(ignoreTrie[item.scope], item.path)
		end
	end
end

---Leaves a setting (and everything below it) out of the history from now on
---@param scope string
---@param path table
function module:IgnorePath(scope, path)
	local copy = {}
	for i, key in ipairs(path) do
		copy[i] = key
	end
	local ignored = DB().ignored
	ignored[#ignored + 1] = { scope = scope, path = copy }
	self:BuildIgnoreTrie()
end

function module:UnignoreAll()
	DB().ignored = {}
	self:BuildIgnoreTrie()
	-- What was left out is missing in the baseline too
	self:TakeBaseline()
end

-------------------------------------------------------------------------------
--  Baseline and diff
-------------------------------------------------------------------------------
local function Copy(source, ignore)
	local copy = {}
	for key, value in next, source do
		local child = ignore and ignore[tostring(key)]
		if not (child and child[STOP]) then
			if type(value) == "table" then
				copy[key] = Copy(value, child)
			elseif IsValue(value) then
				copy[key] = value
			end
		end
	end
	return copy
end

function module:TakeBaseline()
	for _, scope in ipairs(self.SCOPES) do
		baseline[scope] = Copy(LiveTable(scope) or {}, ignoreTrie[scope])
	end
	baselineProfile, baselinePrivate = CurrentProfile(), CurrentPrivate()
end

local changes, truncated, currentScope
local path = {}

local function Emit(depth, key, old, new)
	if #changes >= MAX_CHANGES then
		truncated = true
		return
	end

	local changePath = {}
	for i = 1, depth do
		changePath[i] = path[i]
	end
	changePath[depth + 1] = key
	changes[#changes + 1] = { s = currentScope, p = changePath, o = old, n = new }
end

-- A table appeared (asOld false) or vanished (asOld true): every value in it
-- that is not its default
local function EmitLeaves(depth, key, tbl, asOld, candidates, ignore)
	path[depth + 1] = key
	for childKey, value in next, tbl do
		local child = ignore and ignore[tostring(childKey)]
		if not (child and child[STOP]) then
			local nextCandidates, default = DefaultsFor(candidates, childKey)
			if type(value) == "table" then
				EmitLeaves(depth + 1, childKey, value, asOld, nextCandidates, child)
			elseif IsValue(value) and value ~= default then
				if asOld then
					Emit(depth + 1, childKey, value, nil)
				else
					Emit(depth + 1, childKey, nil, value)
				end
			end
		end
	end
	path[depth + 1] = nil
end

local DiffTables

local function Compare(depth, key, old, new, candidates, ignore)
	if new ~= nil and not IsValue(new) and type(new) ~= "table" then
		new = nil
	end

	local oldTable, newTable = type(old) == "table", type(new) == "table"
	if oldTable and newTable then
		path[depth + 1] = key
		DiffTables(depth + 1, old, new, (DefaultsFor(candidates, key)), ignore)
		path[depth + 1] = nil
	elseif oldTable then
		-- Undo runs backwards: the value goes first, then the table comes back
		EmitLeaves(depth, key, old, true, (DefaultsFor(candidates, key)), ignore)
		if new ~= nil then
			Emit(depth, key, nil, new)
		end
	elseif newTable then
		if old ~= nil then
			Emit(depth, key, old, nil)
		end
		EmitLeaves(depth, key, new, false, (DefaultsFor(candidates, key)), ignore)
	elseif old ~= new then
		if old == nil or new == nil then
			local _, default = DefaultsFor(candidates, key)
			if (old == nil and new == default) or (new == nil and old == default) then
				return
			end
		end
		Emit(depth, key, old, new)
	end
end

DiffTables = function(depth, old, new, candidates, ignore)
	for key, oldValue in next, old do
		local child = ignore and ignore[tostring(key)]
		if not (child and child[STOP]) then
			Compare(depth, key, oldValue, rawget(new, key), candidates, child)
		end
	end

	for key, newValue in next, new do
		if rawget(old, key) == nil then
			local child = ignore and ignore[tostring(key)]
			if not (child and child[STOP]) then
				Compare(depth, key, nil, newValue, candidates, child)
			end
		end
	end
end

local function Diff()
	changes, truncated = {}, false
	for _, scope in ipairs(module.SCOPES) do
		if scope ~= "global" or DB().recordGlobal then
			currentScope = scope
			local defaults = Defaults(scope)
			DiffTables(0, baseline[scope] or {}, LiveTable(scope) or {}, defaults and { defaults }, ignoreTrie[scope])
		end
	end

	local result, wasTruncated = changes, truncated
	changes, currentScope = nil, nil
	return result, wasTruncated
end

-------------------------------------------------------------------------------
--  Checkpoints
-------------------------------------------------------------------------------
function module:TrimEntries()
	local entries = Store().entries
	local maxEntries = DB().maxEntries or 50
	while #entries > maxEntries do
		tremove(entries, 1)
	end
end

---Records what changed since the last checkpoint as one history entry
---@param label string? what led to the checkpoint
---@return table? entry the new entry, nil when nothing changed
function module:Checkpoint(label)
	if not self.ready then
		return
	end

	-- A big diff is a short freeze, keep it out of combat
	if InCombatLockdown() then
		pendingLabel = pendingLabel or label
		if not checkpointQueued then
			checkpointQueued = true
			F.Event.ContinueOutOfCombat(function()
				checkpointQueued = false
				local queuedLabel = pendingLabel
				pendingLabel = nil
				self:Checkpoint(queuedLabel)
			end)
		end
		return
	end

	local found, wasTruncated = Diff()
	local entry
	if #found > 0 then
		local store = Store()
		entry = {
			id = store.nextId,
			time = time(),
			label = label or L["Checkpoint"],
			char = CharacterKey(),
			profile = baselineProfile,
			private = baselinePrivate,
			count = #found,
			truncated = wasTruncated or nil,
			changes = found,
		}
		store.nextId = store.nextId + 1
		store.entries[#store.entries + 1] = entry
		self:TrimEntries()
		F.Event.TriggerEvent("MER.SettingsHistory.Updated")
	end

	self:TakeBaseline()
	return entry
end

function module:QueueCheckpoint(label, delay)
	C_Timer_After(delay or 0.1, function()
		self:Checkpoint(label)
	end)
end

-------------------------------------------------------------------------------
--  Entries
-------------------------------------------------------------------------------
function module:GetEntries()
	return Store().entries
end

function module:GetEntry(id)
	for _, entry in ipairs(Store().entries) do
		if entry.id == id then
			return entry
		end
	end
end

function module:ClearHistory()
	local store = Store()
	store.entries = {}
	F.Event.TriggerEvent("MER.SettingsHistory.Updated")
end

-- The table a change of an entry has to be written into, nil when it is out of reach
local function TargetRoot(entry, scope)
	if scope == "profile" then
		return entry.profile and E.data.profiles[entry.profile]
	elseif scope == "private" then
		-- Private settings of other characters are not loaded
		if entry.char ~= CharacterKey() then
			return nil
		end
		return entry.private and E.charSettings.profiles[entry.private]
	end
	return E.global
end

local function ReadPath(root, changePath)
	local node = root
	for i = 1, #changePath do
		if type(node) ~= "table" then
			return nil
		end
		node = rawget(node, changePath[i])
	end
	return node
end

local function WritePath(root, changePath, value)
	local node = root
	for i = 1, #changePath - 1 do
		local key = changePath[i]
		local nextNode = rawget(node, key)
		if type(nextNode) ~= "table" then
			if value == nil then
				return
			end
			nextNode = {}
			node[key] = nextNode
		end
		node = nextNode
	end
	node[changePath[#changePath]] = value
end

-- After a removal: tables the removal left empty go too, unless the defaults have them
local function PruneEmpty(root, scope, changePath)
	for depth = #changePath - 1, 1, -1 do
		local parent = ReadPath(root, { unpack(changePath, 1, depth - 1) })
		local key = changePath[depth]
		local node = type(parent) == "table" and rawget(parent, key)
		if type(node) ~= "table" or next(node) ~= nil or HasDefaultTable(scope, changePath, depth) then
			return
		end
		parent[key] = nil
	end
end

---True when the setting holds something else than the entry left it with
---@param entry table
---@param change table
---@return boolean
function module:ChangedSince(entry, change)
	local root = TargetRoot(entry, change.s)
	if not root then
		return false
	end
	local current = ReadPath(root, change.p)
	local expected = change.n
	if expected == nil then
		expected = self:GetDefault(change.s, change.p)
	end
	return current ~= expected and type(current) ~= "table"
end

---Puts the settings of an entry back to what they were before it
---@param entry table
---@param indexes table? { [change index] = true }, nil for all changes of the entry
---@return number restored, number skipped
function module:Undo(entry, indexes)
	if InCombatLockdown() then
		F.Print(L["Settings can't be restored in combat."])
		return 0, 0
	end

	-- Whatever is not recorded yet gets its own entry first
	self:Checkpoint()

	local restored, skipped = 0, 0
	for i = #entry.changes, 1, -1 do
		if not indexes or indexes[i] then
			local change = entry.changes[i]
			local root = TargetRoot(entry, change.s)
			if root then
				local value = change.o
				if value == nil then
					-- AceDB tables hold their defaults, a missing key would be a hole
					value = self:GetDefault(change.s, change.p)
				end
				WritePath(root, change.p, value)
				if value == nil then
					PruneEmpty(root, change.s, change.p)
				end
				restored = restored + 1
			else
				skipped = skipped + 1
			end
		end
	end

	if not indexes and skipped == 0 then
		entry.undone = true
	end

	local undoEntry = self:Checkpoint(format(L["Undo of #%d"], entry.id))
	if undoEntry then
		undoEntry.undoOf = entry.id
	end

	if restored > 0 then
		F.Print(format(L["%d |4setting:settings; restored. A reload applies them everywhere."], restored))
		E:StaticPopup_Show("CONFIG_RL")
	end
	if skipped > 0 then
		F.Print(
			format(
				L["%d |4setting was:settings were; skipped, they belong to another character or a profile that no longer exists."],
				skipped
			)
		)
	end

	F.Event.TriggerEvent("MER.SettingsHistory.Updated")
	return restored, skipped
end

---The newest entry of this character that has not been undone yet
---@return table?
function module:GetLastUndoable()
	local entries = Store().entries
	local char = CharacterKey()
	for i = #entries, 1, -1 do
		local entry = entries[i]
		if entry.char == char and not entry.undone and not entry.undoOf then
			return entry
		end
	end
end

-------------------------------------------------------------------------------
--  Display
-------------------------------------------------------------------------------
local OWNERS = {
	mui = "MerathilisUI",
	WT = "WindTools",
}

local SCOPE_NAMES = {
	profile = "Profile",
	private = "Character",
	global = "Account",
}

function module:GetScopeName(scope)
	return L[SCOPE_NAMES[scope] or scope]
end

function module:GetOwner(change)
	return OWNERS[change.p[1]] or "ElvUI"
end

function module:FormatValue(value)
	if value == nil then
		return F.String.Muted(L["none"])
	elseif type(value) == "boolean" then
		return value and F.String.Good(L["on"]) or F.String.Error(L["off"])
	elseif type(value) == "number" then
		local text = format("%.3f", value)
		text = gsub(text, "0+$", "")
		text = gsub(text, "%.$", "")
		return text
	end

	local text = gsub(tostring(value), "|", "||")
	if #text > 40 then
		text = strsub(text, 1, 37) .. "..."
	end
	return '"' .. text .. '"'
end

function module:FormatPath(change)
	local parts = {}
	for i, key in ipairs(change.p) do
		parts[i] = tostring(key)
	end
	return tconcat(parts, " > ")
end

function module:FormatChange(change)
	return format(
		"%s %s: %s -> %s",
		F.String.MERATHILISUI("[" .. self:GetOwner(change) .. "]"),
		self:FormatPath(change),
		self:FormatValue(change.o),
		self:FormatValue(change.n)
	)
end

-------------------------------------------------------------------------------
--  Triggers
-------------------------------------------------------------------------------
local optionsFrames = {}

local function HookOptionsWindow()
	local dialog = E.Libs.AceConfigDialog
	local open = dialog and dialog.OpenFrames and dialog.OpenFrames.ElvUI
	local frame = open and open.frame
	if not frame or optionsFrames[frame] then
		return
	end

	-- AceGUI recycles the window, other addons may get it too: a checkpoint without changes records nothing
	optionsFrames[frame] = true
	frame:HookScript("OnHide", function()
		if DB().enable and DB().onOptionsClose then
			module:QueueCheckpoint(L["Options closed"])
		end
	end)
end

function module:PLAYER_LEAVING_WORLD()
	if DB().onLoadingScreen then
		self:Checkpoint(L["Loading screen, reload or logout"])
	end
end

function module:OnProfileChanged(_, _, newProfile)
	self:Checkpoint(format(L["Profile switched: %s -> %s"], baselineProfile or "?", newProfile or "?"))
	-- ElvUI updates the new profile right after, that is no change of the user
	C_Timer_After(1, function()
		self:TakeBaseline()
	end)
end

function module:OnProfileCopied(_, _, source)
	self:Checkpoint(format(L["Profile copied from %s"], source or "?"))
end

function module:OnProfileReset()
	self:Checkpoint(L["Profile reset"])
end

function module:OnPrivateChanged(_, _, newProfile)
	self:Checkpoint(format(L["Private profile switched: %s -> %s"], baselinePrivate or "?", newProfile or "?"))
	C_Timer_After(1, function()
		self:TakeBaseline()
	end)
end

function module:OnPrivateCopied(_, _, source)
	self:Checkpoint(format(L["Private profile copied from %s"], source or "?"))
end

function module:OnPrivateReset()
	self:Checkpoint(L["Private profile reset"])
end

function module:Start()
	if self.ready then
		return
	end

	self:BuildIgnoreTrie()
	self:TakeBaseline()
	self.ready = true

	if not self.hooked then
		self.hooked = true
		hooksecurefunc(E, "ToggleOptions", function()
			C_Timer_After(0, HookOptionsWindow)
		end)
	end
	HookOptionsWindow()

	self:RegisterEvent("PLAYER_LEAVING_WORLD")
	E.data.RegisterCallback(self, "OnProfileChanged")
	E.data.RegisterCallback(self, "OnProfileCopied")
	E.data.RegisterCallback(self, "OnProfileReset")
	E.charSettings.RegisterCallback(self, "OnProfileChanged", "OnPrivateChanged")
	E.charSettings.RegisterCallback(self, "OnProfileCopied", "OnPrivateCopied")
	E.charSettings.RegisterCallback(self, "OnProfileReset", "OnPrivateReset")
end

function module:Stop()
	if not self.ready then
		return
	end

	self.ready = false
	for scope in pairs(baseline) do
		baseline[scope] = nil
	end

	self:UnregisterEvent("PLAYER_LEAVING_WORLD")
	E.data.UnregisterCallback(self, "OnProfileChanged")
	E.data.UnregisterCallback(self, "OnProfileCopied")
	E.data.UnregisterCallback(self, "OnProfileReset")
	E.charSettings.UnregisterCallback(self, "OnProfileChanged")
	E.charSettings.UnregisterCallback(self, "OnProfileCopied")
	E.charSettings.UnregisterCallback(self, "OnProfileReset")
end

function module:SetEnabled(enabled)
	DB().enable = enabled
	if enabled then
		self:Start()
	else
		self:Stop()
	end
end

function module:Initialize()
	if not DB().enable then
		return
	end

	-- The baseline waits for ElvUI's login updates, those are no change of the user
	F.Event.RegisterOnceCallback("MER.Initialized", function()
		if DB().enable then
			self:Start()
		end
	end)
end

-- Shared with Compare.lua
module.BUILTIN_IGNORED = BUILTIN_IGNORED
module.Defaults = Defaults
module.DefaultsFor = DefaultsFor
module.PruneEmpty = PruneEmpty

local function OpenPage()
	E:ToggleOptions("mui,modules,settingsTools,settingsHistory")
end

MER:AddCommand("SETTINGSHISTORY", { "/muihistory" }, OpenPage)

MER:AddCommand("SETTINGSUNDO", { "/muiundo" }, function()
	if not DB().enable then
		F.Print(L["Settings History is off, turn it on in the options under Modules."])
		return
	end

	module:Checkpoint()
	local entry = module:GetLastUndoable()
	if not entry then
		F.Print(L["There is nothing to undo."])
		return
	end

	E:StaticPopup_Show(
		"MER_SETTINGS_HISTORY_UNDO",
		format("#%d %s (%d)", entry.id, entry.label, entry.count),
		nil,
		entry.id
	)
end)

E.PopupDialogs.MER_SETTINGS_HISTORY_UNDO = {
	text = L["Undo the last settings change?\n%s"],
	button1 = _G.YES,
	button2 = _G.NO,
	OnAccept = function(_, id)
		local entry = id and module:GetEntry(id)
		if entry then
			module:Undo(entry)
		end
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
	preferredIndex = 3,
}

MER:RegisterModule(module:GetName())
