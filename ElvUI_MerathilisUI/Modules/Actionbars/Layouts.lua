local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_ActionBarLayouts") ---@class ActionBarLayouts

-- Action Bar Layouts: snapshots of what sits on the action bar slots, stored account wide
-- (E.global), so a layout can be put back after a mess-up, moved to another spec or
-- character, or shared as a text code. Slot based, so it works the same with ElvUI's bars,
-- Blizzard's bars or any other bar addon.
--
-- A layout is { actions = { [slot] = action }, count, class, specID, source, client, saved }.
-- An action is { type, id } - for spells the base spell, so talent overrides come back as
-- whatever the spell turns into now - or { type = "macro", name, body } for macros, which
-- are found again by name, then by their text. Macros that don't exist are not created.
--
-- Applying only touches slots that differ, and by default empties the slots that are empty
-- in the layout. Anything that can't be picked up here (an unknown spell, a missing macro,
-- an uncollected mount) is left out and reported. The slots from before are kept for Undo.
--
-- Combat: picking up and placing actions is blocked in combat, a request waits for its end.
--
-- Talent loadouts: each character can link a layout to a talent loadout (on WoW Forever to a
-- dual spec group), the keys are the Loadout Manager's. When another loadout becomes active,
-- by the Loadout Manager or by hand, its layout is applied. The events are only registered
-- while the module is on and a link exists.

local _G = _G
local format, gsub, ipairs, next, pairs, select, sort, strsub, strtrim =
	format, gsub, ipairs, next, pairs, select, sort, strsub, strtrim
local math_floor, pcall, tconcat, tinsert, tostring, type, time =
	math.floor, pcall, table.concat, tinsert, tostring, type, time

local ClearCursor = ClearCursor
local GetActionInfo = GetActionInfo
local GetCursorInfo = GetCursorInfo
local GetMacroBody = GetMacroBody
local GetMacroIndexByName = GetMacroIndexByName
local GetMacroInfo = GetMacroInfo
local GetNumMacros = GetNumMacros
local InCombatLockdown = InCombatLockdown
local PickupAction = PickupAction
local PickupMacro = PickupMacro
local PlaceAction = PlaceAction

-- The plain globals are deprecation shims, not loaded without loadDeprecationFallbacks
local GetActionText = C_ActionBar.GetActionText or _G.GetActionText
local HasAction = C_ActionBar.HasAction or _G.HasAction

local LOADOUT_SETTLE_DELAY = 1 -- seconds after the last talent event before the active loadout is read

local PREFIX = "!MUIA1!"
local FORMAT_VERSION = 1
local NAME_MAX_LENGTH = 40
local MAX_REPORTED = 8 -- missing actions named in chat after an apply
local RANDOM_FAVORITE_MOUNT = 268435455 -- the "Summon Random Favorite Mount" action
local ASSISTED_COMBAT_SPELL = 1229376 -- Single-Button Assistant, its slot reports subType "assistedcombat"

-- 1-120: the main bar pages, the side and bottom bars and the stance/form pages.
-- 145-180: the extra bars. 121-144 hold skyriding, vehicle and override actions the game
-- fills on its own, those are left alone.
local SLOT_RANGES = {
	{ 1, 120 },
	{ 145, 180 },
}

local SUPPORTED_TYPES = {
	spell = true,
	macro = true,
	item = true,
	summonmount = true,
	summonpet = true,
	equipmentset = true,
	flyout = true,
	outfit = true,
}

local function ClientName()
	return E.Forever and "forever" or "retail"
end

local function RefreshOptions()
	E.Libs.AceConfigRegistry:NotifyChange("ElvUI")
end

local function IsValidSlot(slot)
	if type(slot) ~= "number" or slot ~= math_floor(slot) then
		return false
	end

	for _, range in ipairs(SLOT_RANGES) do
		if slot >= range[1] and slot <= range[2] then
			return true
		end
	end

	return false
end

---@param func fun(slot: number)
local function ForEachSlot(func)
	for _, range in ipairs(SLOT_RANGES) do
		for slot = range[1], range[2] do
			func(slot)
		end
	end
end

--[[----------------------------------
--	Reading slots
--]]
----------------------------------
---@param body string?
---@return number? index of the first macro with this text
local function FindMacroByBody(body)
	if not body or body == "" then
		return
	end

	local numGlobal, numCharacter = GetNumMacros()
	local maxGlobal = _G.MAX_ACCOUNT_MACROS or 120
	for index = 1, numGlobal do
		if GetMacroBody(index) == body then
			return index
		end
	end
	for index = maxGlobal + 1, maxGlobal + numCharacter do
		if GetMacroBody(index) == body then
			return index
		end
	end
end

---@param slot number
---@return table? action
local function ReadSlot(slot)
	local actionType, id, subType = GetActionInfo(slot)
	if not actionType or not SUPPORTED_TYPES[actionType] or id == nil then
		return
	end
	if E:IsSecretValue(actionType) or E:IsSecretValue(id) then
		return
	end

	if actionType == "spell" then
		if subType == "assistedcombat" then
			return { type = "spell", id = ASSISTED_COMBAT_SPELL }
		end

		local base = C_Spell.GetBaseSpell and C_Spell.GetBaseSpell(id)
		return { type = "spell", id = base or id }
	elseif actionType == "macro" then
		local name = GetActionText(slot)
		local index = name and GetMacroIndexByName(name)
		if (not index or index == 0) and type(id) == "number" then
			index = id
			name = GetMacroInfo(id)
		end
		if not name or not index or index == 0 then
			return
		end

		return { type = "macro", name = name, body = GetMacroBody(index) }
	end

	return { type = actionType, id = id }
end

-- What the slot holds, for "is it already there"
---@param action table?
---@return string
local function ActionKey(action)
	if not action then
		return ""
	elseif action.type == "macro" then
		return "macro:" .. (action.name or "")
	end

	return action.type .. ":" .. tostring(action.id)
end

---@return table actions [slot] = action
---@return number count
local function CollectLayout()
	local actions, count = {}, 0
	ForEachSlot(function(slot)
		local action = ReadSlot(slot)
		if action then
			actions[slot] = action
			count = count + 1
		end
	end)

	return actions, count
end

--[[----------------------------------
--	Writing slots
--]]
----------------------------------
---@param flyoutID number
---@return number? spell book index of the flyout
local function FindFlyout(flyoutID)
	local bank = Enum.SpellBookSpellBank.Player
	for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
		local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
		if info then
			for index = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
				local item = C_SpellBook.GetSpellBookItemInfo(index, bank)
				if item and item.itemType == Enum.SpellBookItemType.Flyout and item.actionID == flyoutID then
					return index
				end
			end
		end
	end
end

-- Each puts the action on the cursor, or leaves the cursor empty when it isn't available
local Pickers = {
	spell = function(action)
		if action.id == ASSISTED_COMBAT_SPELL or C_SpellBook.IsSpellKnownOrInSpellBook(action.id) then
			C_Spell.PickupSpell(action.id)
		end
	end,
	macro = function(action)
		local index = action.name and GetMacroIndexByName(action.name)
		if not index or index == 0 then
			index = FindMacroByBody(action.body)
		end
		if index and index > 0 then
			PickupMacro(index)
		end
	end,
	item = function(action)
		C_Item.PickupItem(action.id)
	end,
	summonmount = function(action)
		if action.id == RANDOM_FAVORITE_MOUNT then
			C_MountJournal.Pickup(0)
			return
		end

		local _, spellID, _, _, _, _, _, _, _, _, isCollected = C_MountJournal.GetMountInfoByID(action.id)
		if not isCollected then
			return
		end

		-- The journal pickup needs the index in the journal's current (filtered) list
		for index = 1, C_MountJournal.GetNumDisplayedMounts() do
			if select(12, C_MountJournal.GetDisplayedMountInfo(index)) == action.id then
				C_MountJournal.Pickup(index)
				return
			end
		end

		if spellID then
			C_Spell.PickupSpell(spellID)
		end
	end,
	summonpet = function(action)
		local PetJournal = _G.C_PetJournal
		if PetJournal and PetJournal.GetPetInfoByPetID(action.id) then
			PetJournal.PickupPet(action.id)
		end
	end,
	equipmentset = function(action)
		local setID = C_EquipmentSet.GetEquipmentSetID(action.id)
		if setID then
			C_EquipmentSet.PickupEquipmentSet(setID)
		end
	end,
	flyout = function(action)
		local index = FindFlyout(action.id)
		if index then
			C_SpellBook.PickupSpellBookItem(index, Enum.SpellBookSpellBank.Player)
		end
	end,
	outfit = function(action)
		local OutfitInfo = _G.C_TransmogOutfitInfo
		if OutfitInfo and OutfitInfo.PickupOutfit then
			OutfitInfo.PickupOutfit(action.id)
		end
	end,
}

---@param action table
---@return string
local function ActionLabel(action)
	local name
	if action.type == "spell" then
		name = C_Spell.GetSpellName(action.id)
	elseif action.type == "macro" or action.type == "equipmentset" then
		name = action.name or action.id
	elseif action.type == "item" then
		name = C_Item.GetItemNameByID(action.id)
	elseif action.type == "summonmount" then
		name = C_MountJournal.GetMountInfoByID(action.id)
	end

	return name and tostring(name) or (action.type .. " " .. tostring(action.id))
end

---@param actions table [slot] = action
---@param clearEmpty boolean empty the slots that are empty in the layout
---@return number placed
---@return number cleared
---@return string[] missing labels of the actions that are not available
local function WriteLayout(actions, clearEmpty)
	local placed, cleared, missing = 0, 0, {}
	ClearCursor()

	ForEachSlot(function(slot)
		local want = actions[slot]
		if want then
			if ActionKey(want) == ActionKey(ReadSlot(slot)) then
				return
			end

			local pick = Pickers[want.type]
			if pick then
				pcall(pick, want)
			end

			if GetCursorInfo() then
				PlaceAction(slot)
				-- Whatever the slot held before is on the cursor now
				ClearCursor()
				placed = placed + 1
			else
				tinsert(missing, ActionLabel(want))
			end
		elseif clearEmpty and HasAction(slot) then
			PickupAction(slot)
			ClearCursor()
			cleared = cleared + 1
		end
	end)

	ClearCursor()
	return placed, cleared, missing
end

--[[----------------------------------
--	Combat queue
--]]
----------------------------------
-- Actions can't be moved in combat, the last request waits for its end
function module:RunOutOfCombat(func)
	if not InCombatLockdown() then
		func()
		return
	end

	self.pending = func
	self:RegisterEvent("PLAYER_REGEN_ENABLED")
	F.Print(L["Action bars can't change in combat, the layout is applied when combat ends."])
end

function module:PLAYER_REGEN_ENABLED()
	self:UnregisterEvent("PLAYER_REGEN_ENABLED")

	local func = self.pending
	self.pending = nil
	if func then
		func()
	end
end

--[[----------------------------------
--	Layouts
--]]
----------------------------------
---@return string[] names sorted layout names
function module:GetLayoutNames()
	local names = {}
	for name in pairs(self.db.profiles) do
		tinsert(names, name)
	end
	sort(names)

	return names
end

---Stores the action bars of the current character
---@param name string
function module:SaveLayout(name)
	local actions, count = CollectLayout()
	local _, specID = F.GetPlayerSpec()

	self.db.profiles[name] = {
		actions = actions,
		count = count,
		class = E.myclass,
		specID = specID,
		source = E.myname .. " - " .. E.myrealm,
		client = ClientName(),
		saved = time(),
	}

	RefreshOptions()
	F.Print(format(L["Action bar layout %s saved with %d |4action:actions;."], F.String.MERATHILISUI(name), count))
end

---Puts a layout on the action bars. The slots from before are kept for Undo.
---@param name string
---@return boolean found
function module:ApplyLayout(name)
	local layout = self.db.profiles[name]
	if not layout then
		F.Print(format(L["There is no action bar layout called %s."], F.String.MERATHILISUI(name)))
		return false
	end

	self:RunOutOfCombat(function()
		E.private.mui.actionBarLayouts.backup = { actions = (CollectLayout()) }

		local placed, cleared, missing = WriteLayout(layout.actions, self.db.clearEmpty)

		RefreshOptions()
		F.Print(
			format(
				L["Action bar layout %s applied: %d |4action:actions; placed, %d |4slot:slots; emptied."],
				F.String.MERATHILISUI(name),
				placed,
				cleared
			)
		)

		if #missing > 0 then
			local shown = {}
			for i = 1, math.min(#missing, MAX_REPORTED) do
				shown[i] = missing[i]
			end
			local text = tconcat(shown, ", ")
			if #missing > MAX_REPORTED then
				text = text .. ", ..."
			end

			F.Print(format(L["%d |4action is:actions are; not available here and stayed off: %s"], #missing, text))
		end
	end)

	return true
end

---@return boolean
function module:HasBackup()
	return E.private.mui.actionBarLayouts.backup ~= nil
end

---Restores the action bars from before the last applied layout
function module:Undo()
	local backup = E.private.mui.actionBarLayouts.backup
	if not backup then
		return
	end

	self:RunOutOfCombat(function()
		WriteLayout(backup.actions, true)

		E.private.mui.actionBarLayouts.backup = nil
		RefreshOptions()
		F.Print(L["Your action bars from before the layout are back."])
	end)
end

---@param oldName string
---@param newName string
function module:RenameLayout(oldName, newName)
	local profiles = self.db.profiles
	if not profiles[oldName] or oldName == newName then
		return
	end

	profiles[newName] = profiles[oldName]
	profiles[oldName] = nil

	local links = self:GetLoadoutLinks()
	for key, linked in pairs(links) do
		if linked == oldName then
			links[key] = newName
		end
	end

	RefreshOptions()
end

---@param name string
function module:DeleteLayout(name)
	self.db.profiles[name] = nil

	local links = self:GetLoadoutLinks()
	for key, linked in pairs(links) do
		if linked == name then
			links[key] = nil
		end
	end

	self:UpdateLoadoutEvents()
	RefreshOptions()
end

--[[----------------------------------
--	Talent loadout links
--	E.private.mui.actionBarLayouts.loadoutLayouts = { [key] = layout name }, the key is the
--	Loadout Manager's: the saved talent config ID, on WoW Forever minus the spec group.
--]]
----------------------------------
local LOADOUT_EVENTS = {
	"PLAYER_ENTERING_WORLD",
	"TRAIT_CONFIG_UPDATED",
	"SELECTED_LOADOUT_CHANGED",
	"ACTIVE_COMBAT_CONFIG_CHANGED",
	"PLAYER_SPECIALIZATION_CHANGED",
}

---@return number? key of the active talent loadout
local function ActiveLoadoutKey()
	if E.Forever then
		local ok, group = pcall(C_SpecializationInfo.GetActiveSpecGroup)
		return ok and type(group) == "number" and -group or nil
	end

	local specID = MER:GetModule("MER_LoadoutManager"):GetCurrentSpecID()
	if not specID then
		return
	end

	local ok, configID = pcall(C_ClassTalents.GetLastSelectedSavedConfigID, specID)
	return ok and type(configID) == "number" and configID or nil
end

---@return table links [key] = layout name
function module:GetLoadoutLinks()
	local private = E.private.mui.actionBarLayouts
	private.loadoutLayouts = private.loadoutLayouts or {}
	return private.loadoutLayouts
end

---@param key number
---@return string? name
function module:GetLoadoutLayout(key)
	return self:GetLoadoutLinks()[key]
end

---@param key number
---@param name string? nil removes the link
function module:SetLoadoutLayout(key, name)
	self:GetLoadoutLinks()[key] = name
	self:UpdateLoadoutEvents()
end

---Watches talent loadout switches only while there is something to apply
function module:UpdateLoadoutEvents()
	local wanted = self.db and self.db.enable and next(self:GetLoadoutLinks()) ~= nil
	if wanted == self.watchingLoadouts then
		return
	end
	self.watchingLoadouts = wanted

	for _, event in ipairs(LOADOUT_EVENTS) do
		if wanted then
			self:RegisterEvent(event, "OnLoadoutEvent")
		else
			self:UnregisterEvent(event)
		end
	end
	if E.Forever then
		if wanted then
			self:RegisterEvent("PLAYER_TALENT_UPDATE", "OnLoadoutEvent")
		else
			self:UnregisterEvent("PLAYER_TALENT_UPDATE")
		end
	end

	-- The loadout active right now is where it starts, it is not applied
	self.lastLoadoutKey = wanted and ActiveLoadoutKey() or nil
end

-- A switch fires a burst of events, the active loadout is read once it settled
function module:OnLoadoutEvent()
	if self.loadoutTimer then
		self.loadoutTimer:Cancel()
	end
	self.loadoutTimer = C_Timer.NewTimer(LOADOUT_SETTLE_DELAY, function()
		self.loadoutTimer = nil
		self:CheckActiveLoadout()
	end)
end

function module:CheckActiveLoadout()
	if not self.watchingLoadouts then
		return
	end

	local key = ActiveLoadoutKey()
	if not key or key == self.lastLoadoutKey then
		return
	end

	-- Nothing noted yet (logging in): this loadout is where it starts
	local known = self.lastLoadoutKey ~= nil
	self.lastLoadoutKey = key
	if not known then
		return
	end

	local name = self:GetLoadoutLayout(key)
	if name and self.db.profiles[name] then
		self:ApplyLayout(name)
	end
end

--[[----------------------------------
--	Export / Import
--	"!MUIA1!" + the same Base64(Deflate(CBOR)) as the preset codes, the payload is
--	{ v = 1, kind = "actionbars", name, client, class, specID, actions = { [slot] = action } }
--]]
----------------------------------
---@param name string
---@return string? code
function module:ExportLayout(name)
	local layout = self.db.profiles[name]
	if not layout then
		return
	end

	return PREFIX
		.. F.Profiles.GenerateString({
			v = FORMAT_VERSION,
			kind = "actionbars",
			name = name,
			client = layout.client,
			class = layout.class,
			specID = layout.specID,
			actions = layout.actions,
		})
end

-- Only well formed actions of the known types make it in
---@param raw any
---@return table? action
local function CleanAction(raw)
	if type(raw) ~= "table" or not SUPPORTED_TYPES[raw.type] then
		return
	end

	if raw.type == "macro" then
		if type(raw.name) ~= "string" or raw.name == "" then
			return
		end
		return { type = "macro", name = raw.name, body = type(raw.body) == "string" and raw.body or nil }
	end

	local id = raw.id
	if type(id) ~= "number" and type(id) ~= "string" then
		return
	end

	return { type = raw.type, id = id }
end

---@param code string
---@return table? data
---@return string? err
local function Decode(code)
	if type(code) ~= "string" then
		return nil, L["This is not an action bar layout code."]
	end

	code = gsub(code, "%s", "")
	if strsub(code, 1, #PREFIX) ~= PREFIX then
		return nil, L["This is not an action bar layout code."]
	end

	local data = F.Profiles.ExtractString(strsub(code, #PREFIX + 1))
	if
		type(data) ~= "table"
		or data.kind ~= "actionbars"
		or type(data.v) ~= "number"
		or type(data.actions) ~= "table"
	then
		return nil, L["The action bar layout code is damaged. Copy it again, completely."]
	end

	if data.v > FORMAT_VERSION then
		return nil, L["This action bar layout code needs a newer version of MerathilisUI."]
	end

	local actions, count = {}, 0
	for slot, raw in pairs(data.actions) do
		local action = IsValidSlot(slot) and CleanAction(raw)
		if action then
			actions[slot] = action
			count = count + 1
		end
	end

	local name = type(data.name) == "string" and strsub(strtrim(data.name), 1, NAME_MAX_LENGTH) or ""
	return {
		name = name ~= "" and name or L["Imported"],
		actions = actions,
		count = count,
		class = type(data.class) == "string" and data.class or nil,
		specID = type(data.specID) == "number" and data.specID or nil,
		client = type(data.client) == "string" and data.client or nil,
	}
end

-- "Healer" -> "Healer (2)" when the name is taken
local function FreeName(profiles, name)
	if not profiles[name] then
		return name
	end

	local i = 2
	while profiles[format("%s (%d)", name, i)] do
		i = i + 1
	end

	return format("%s (%d)", name, i)
end

---@param code string
---@return boolean imported
function module:ImportLayout(code)
	local data, err = Decode(code)
	if not data then
		F.Print(err)
		return false
	end

	local name = FreeName(self.db.profiles, data.name)
	self.db.profiles[name] = {
		actions = data.actions,
		count = data.count,
		class = data.class,
		specID = data.specID,
		source = L["Imported"],
		client = data.client,
		saved = time(),
	}

	RefreshOptions()
	F.Print(
		format(L["Action bar layout %s imported with %d |4action:actions;."], F.String.MERATHILISUI(name), data.count)
	)

	return true
end

--[[----------------------------------
--	Popups
--]]
----------------------------------
-- Save As (no data.rename) or Rename (data.rename = old name)
local function AcceptLayoutName(popup)
	local data = popup.data or {}
	local name = strtrim(popup.editBox:GetText() or "")
	if name == "" then
		return
	end

	if module.db.profiles[name] and name ~= data.rename then
		F.Print(format(L["There already is an action bar layout called %s."], F.String.MERATHILISUI(name)))
		return
	end

	if data.rename then
		module:RenameLayout(data.rename, name)
	else
		module:SaveLayout(name)
	end
end

E.PopupDialogs.MER_ACTIONBAR_LAYOUT_NAME = {
	text = L["Name of the action bar layout:"],
	button1 = _G.ACCEPT,
	button2 = _G.CANCEL,
	hasEditBox = 1,
	maxLetters = NAME_MAX_LENGTH,
	OnShow = function(self, data)
		self.editBox:SetText(data and data.rename or "")
		self.editBox:HighlightText()
		self.editBox:SetFocus()
	end,
	OnAccept = AcceptLayoutName,
	EditBoxOnEnterPressed = function(self)
		local popup = self:GetParent()
		AcceptLayoutName(popup)
		popup:Hide()
	end,
	EditBoxOnEscapePressed = function(self)
		self:GetParent():Hide()
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
	preferredIndex = 3,
}

E.PopupDialogs.MER_ACTIONBAR_LAYOUT_DELETE = {
	text = L["Delete the action bar layout %s?"],
	button1 = _G.DELETE,
	button2 = _G.CANCEL,
	OnAccept = function(_, name)
		module:DeleteLayout(name)
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
	preferredIndex = 3,
}

E.PopupDialogs.MER_ACTIONBAR_LAYOUT_IMPORT = {
	text = L["Paste an action bar layout code:"],
	button1 = L["Import"],
	button2 = _G.CANCEL,
	hasEditBox = 1,
	maxLetters = 0,
	editBoxWidth = 280,
	OnShow = function(self)
		self.editBox:SetText("")
		self.editBox:SetFocus()
	end,
	OnAccept = function(self)
		module:ImportLayout(self.editBox:GetText())
	end,
	EditBoxOnEnterPressed = function(self)
		local popup = self:GetParent()
		module:ImportLayout(popup.editBox:GetText())
		popup:Hide()
	end,
	EditBoxOnEscapePressed = function(self)
		self:GetParent():Hide()
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
	preferredIndex = 3,
}

function module:ShowSaveLayoutPopup()
	E:StaticPopup_Show("MER_ACTIONBAR_LAYOUT_NAME", nil, nil, {})
end

---@param name string
function module:ShowRenameLayoutPopup(name)
	E:StaticPopup_Show("MER_ACTIONBAR_LAYOUT_NAME", nil, nil, { rename = name })
end

---@param name string
function module:ShowDeleteLayoutPopup(name)
	E:StaticPopup_Show("MER_ACTIONBAR_LAYOUT_DELETE", name, nil, name)
end

function module:ShowImportPopup()
	E:StaticPopup_Show("MER_ACTIONBAR_LAYOUT_IMPORT")
end

---@param name string
function module:ShowExportPopup(name)
	local code = self:ExportLayout(name)
	if code then
		-- MerathilisUI's read-only copy box (Core/Staticpopup.lua)
		E:StaticPopup_Show("MERATHILISUI_EditBox", nil, nil, code)
	end
end

function module:Initialize()
	self.db = E.global.mui.actionBarLayouts
	self:UpdateLoadoutEvents()
end

MER:AddCommand("ACTIONBARLAYOUTS", { "/muibars" }, function(msg)
	if not module.db.enable then
		F.Print(L["Action Bar Layouts are off, turn them on in the options under Modules - ActionBars."])
		return
	end

	local name = strtrim(msg or "")
	if name ~= "" then
		module:ApplyLayout(name)
		return
	end

	local names = module:GetLayoutNames()
	F.Print(L["Usage: /muibars <layout> puts an action bar layout on your bars."])
	F.Print(L["Action Bar Layouts"] .. ": " .. (next(names) and tconcat(names, ", ") or L["No layouts yet"]))
end)

MER:RegisterModule(module:GetName())
