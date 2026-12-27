local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_QuickGrid")

local _G = _G
local format, ipairs, tonumber, type = format, ipairs, tonumber, type
local tremove = table.remove
local strmatch, strlower, strupper, strtrim, strsub = strmatch, strlower, strupper, strtrim, strsub

local C_EquipmentSet = C_EquipmentSet
local C_Item = C_Item
local C_MountJournal = C_MountJournal
local C_Spell = C_Spell
local C_SpellBook = C_SpellBook
local C_ToyBox = C_ToyBox
local GetCursorInfo = GetCursorInfo
local GetMacroIndexByName = GetMacroIndexByName
local GetMacroInfo = GetMacroInfo
local GetNumMacros = GetNumMacros
local GetProfessionInfo = GetProfessionInfo
local GetProfessions = GetProfessions
local PlayerHasToy = PlayerHasToy

-------------------------------------------------------------------------------
--  Cells
--
--  Every deck fills the eight cells around the empty center, clockwise from
--  the top: 1 = N, 2 = NE, 3 = E, 4 = SE, 5 = S, 6 = SW, 7 = W, 8 = NW.
--
--  A cell entry is { kind, id, icon, name, label, inactive }:
--    kind      spell, item, toy, macro, mount, equipmentset, emote, marker or panel
--    inactive  shown greyed out and does nothing (unknown spell, missing item)
--  A nil entry leaves the cell empty.
-------------------------------------------------------------------------------
module.NUM_CELLS = 8

local QUESTION_MARK = 134400
local RANDOM_MOUNT_ICON = "Interface\\Icons\\ACHIEVEMENT_GUILDPERK_MOUNTUP"
local PROFESSIONS_BOOK_ICON = "Interface\\Icons\\INV_Misc_Book_11"
local RAID_TARGET_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_%d"
-- Tile label of the equipment set you wear
local EQUIPPED_MARK = "|TInterface\\Buttons\\UI-CheckBox-Check:16:16|t"

-- World marker that matches raid target icon i (same order ElvUI's raid utility uses)
local WORLD_MARKER_FOR_ICON = { 5, 6, 3, 2, 7, 1, 4, 8 }

-- Mounts with a vendor and repair NPC, and the ones with an auction house, in order of preference
local VENDOR_MOUNTS = { 460, 280, 284, 2237, 1039, 2265 }
local AUCTION_MOUNTS = { 2265, 1039 }

-------------------------------------------------------------------------------
--  Entry builders
-------------------------------------------------------------------------------
-- WoW Forever gives every spell rank its own id, so a stored id would keep
-- casting the rank it was added with. Looking the spell up by name answers the
-- highest rank, like /cast does; that one is used once it is known.
local function TopRank(spellID, info)
	if not E.Forever then
		return spellID, info
	end

	local top = info.name and C_Spell.GetSpellInfo(info.name)
	if top and top.spellID and top.spellID ~= spellID and C_SpellBook.IsSpellKnown(top.spellID) then
		return top.spellID, top
	end
	return spellID, info
end

-- pinned: a custom slot that keeps a lower rank (WoW Forever only), named with
-- it since nothing else tells it from a slot that follows the highest rank
local function SpellEntry(spellID, requireKnown, pinned)
	local info = C_Spell.GetSpellInfo(spellID)
	if not info then
		return
	end

	local name
	if pinned and E.Forever then
		local rank = C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(spellID)
		name = (rank and rank ~= "") and format("%s (%s)", info.name, rank) or info.name
	else
		spellID, info = TopRank(spellID, info)
		name = info.name
	end

	local known = not requireKnown or C_SpellBook.IsSpellKnown(spellID)
	return {
		kind = "spell",
		id = spellID,
		icon = info.iconID,
		name = name,
		inactive = not known,
	}
end

-- A spell slot to save; on WoW Forever a lower rank than the highest known one
-- stays that rank
local function SpellSlot(spellID)
	if E.Forever then
		local info = C_Spell.GetSpellInfo(spellID)
		if info and TopRank(spellID, info) ~= spellID then
			return { kind = "spell", id = spellID, rankPinned = true }
		end
	end
	return { kind = "spell", id = spellID }
end

local function IsToy(itemID)
	return C_ToyBox and C_ToyBox.GetToyInfo(itemID) ~= nil
end

local function ToyEntry(itemID)
	local _, name, icon = C_ToyBox.GetToyInfo(itemID)
	return {
		kind = "toy",
		id = itemID,
		icon = icon or C_Item.GetItemIconByID(itemID) or QUESTION_MARK,
		name = name or C_Item.GetItemNameByID(itemID),
		inactive = not (PlayerHasToy and PlayerHasToy(itemID)),
	}
end

local function ItemEntry(itemID)
	return {
		kind = "item",
		id = itemID,
		icon = C_Item.GetItemIconByID(itemID) or QUESTION_MARK,
		name = C_Item.GetItemNameByID(itemID),
		inactive = C_Item.GetItemCount(itemID) == 0,
	}
end

local function MountEntry(mountID)
	local name, _, icon, _, _, _, _, _, _, shouldHide, isCollected = C_MountJournal.GetMountInfoByID(mountID)
	if not name or shouldHide or not isCollected then
		return
	end

	return { kind = "mount", id = mountID, icon = icon, name = name }
end

local function FirstCollectedMount(list, skip)
	for _, mountID in ipairs(list) do
		if not (skip and skip[mountID]) then
			local entry = MountEntry(mountID)
			if entry then
				return entry
			end
		end
	end
end

local MAX_ACCOUNT_MACROS = _G.MAX_ACCOUNT_MACROS or 120

-- First and last macro index of the character or the account tab
local function MacroTab(isChar)
	local numAccount, numChar = GetNumMacros()
	if isChar then
		return MAX_ACCOUNT_MACROS + 1, MAX_ACCOUNT_MACROS + (numChar or 0)
	end
	return 1, numAccount or 0
end

-- Several macros may share a name, a lookup by name only finds one of them. A
-- dropped macro therefore also saves its tab and its place among the tab's
-- macros of that name, neither moves when other macros come and go.
local function MacroSlot(index)
	local name = GetMacroInfo(index)
	if not name then
		return
	end

	local isChar, nth = index > MAX_ACCOUNT_MACROS, 0
	for i = MacroTab(isChar), index do
		if GetMacroInfo(i) == name then
			nth = nth + 1
		end
	end
	return { kind = "macro", id = name, macroChar = isChar, macroNth = nth }
end

local function FindMacro(slot)
	if slot.macroChar ~= nil then
		local first, last = MacroTab(slot.macroChar)
		local nth, found = 0, nil
		for i = first, last do
			if GetMacroInfo(i) == slot.id then
				nth, found = nth + 1, i
				if nth == slot.macroNth then
					break
				end
			end
		end
		if found then
			return found
		end
	end
	return GetMacroIndexByName(slot.id)
end

local function IsMacroNameShared(name)
	local count = 0
	for tab = 1, 2 do
		local first, last = MacroTab(tab == 2)
		for i = first, last do
			if GetMacroInfo(i) == name then
				count = count + 1
			end
		end
	end
	return count > 1
end

local function MacroEntry(slot)
	local name = slot.id
	local index = FindMacro(slot)
	if not index or index == 0 then
		return { kind = "macro", id = name, icon = QUESTION_MARK, name = name, inactive = true }
	end

	local macroName, icon = GetMacroInfo(index)
	-- Fired by index only where the name is not enough. UPDATE_MACROS writes the
	-- cells again, and macros can't change in combat.
	return { kind = "macro", id = IsMacroNameShared(macroName) and index or macroName, icon = icon, name = macroName }
end

-- Saved by set id: the custom slots are per character, like the sets themselves
local function EquipmentSetEntry(setID)
	local name, icon, _, isEquipped = C_EquipmentSet.GetEquipmentSetInfo(setID)
	if not name then
		return
	end

	return {
		kind = "equipmentset",
		id = setID,
		icon = icon or QUESTION_MARK,
		name = name,
		label = isEquipped and EQUIPPED_MARK or nil,
	}
end

-------------------------------------------------------------------------------
--  Emotes
--  Saved by token ("DANCE"), which is the same in every language, while the
--  command is not ("/dance", "/danse" on a French client). The command is
--  looked up again when the cell is written and fired as macro text, aimed at
--  the target like the typed command. Every emote shares one icon, the tile
--  label shows its command.
-------------------------------------------------------------------------------
local EMOTE_ICON = "Interface\\Icons\\Spell_Shadow_SoothingKiss"

-- token -> first command, and command (upper case, any alias) -> token,
-- built on first use from the client's own emote strings
local emoteCommands, emoteTokens

local function BuildEmotes()
	emoteCommands, emoteTokens = {}, {}
	-- Indexes have gaps, so the walk runs to the client's own ceiling
	for i = 1, (_G.MAXEMOTEINDEX or 1000) do
		local token = _G["EMOTE" .. i .. "_TOKEN"]
		if type(token) == "string" then
			local j = 1
			local cmd = _G["EMOTE" .. i .. "_CMD" .. j]
			while type(cmd) == "string" do
				if strsub(cmd, 1, 1) == "/" then
					-- Several indexes alias one token; the first command is the emote's own
					emoteCommands[token] = emoteCommands[token] or cmd
					emoteTokens[strupper(cmd)] = emoteTokens[strupper(cmd)] or token
				end
				j = j + 1
				cmd = _G["EMOTE" .. i .. "_CMD" .. j]
			end
		end
	end
end

local function EmoteEntry(token)
	if not emoteCommands then
		BuildEmotes()
	end

	local command = emoteCommands[token]
	-- A token this client has no command for (saved on another build) does nothing
	local name = command or ("/" .. strlower(token))
	return {
		kind = "emote",
		id = token,
		command = command,
		icon = EMOTE_ICON,
		name = name,
		label = name,
		inactive = command == nil,
	}
end

local function FindEmoteToken(text)
	if strsub(text, 1, 1) ~= "/" then
		return
	end
	if not emoteTokens then
		BuildEmotes()
	end
	return emoteTokens[strupper(text)]
end

-- type and id from the portal flyout's resolvers (hearthstone, Dalaran)
local function TravelItemEntry(kind, id, icon)
	if kind == "spell" then
		return SpellEntry(id)
	end

	local entry = IsToy(id) and ToyEntry(id) or ItemEntry(id)
	entry.icon = icon or entry.icon
	return entry
end

-------------------------------------------------------------------------------
--  Decks
-------------------------------------------------------------------------------
local function ResolveTeleports(cells)
	for i, portal in ipairs(F.PortalFlyout.GetSeasonPortals()) do
		if i > module.NUM_CELLS then
			break
		end

		local entry = SpellEntry(portal.spellID, true)
		if entry then
			entry.label = portal.short
			cells[i] = entry
		end
	end
end

local function ResolveTravel(cells)
	local used = {}
	local function Track(entry)
		if entry and entry.kind == "mount" then
			used[entry.id] = true
		end
		return entry
	end

	cells[1] = { kind = "mount", id = 0, icon = RANDOM_MOUNT_ICON, name = L["Random Favorite Mount"] }
	cells[3] = TravelItemEntry(F.PortalFlyout.ResolveHearthstone())
	cells[7] = TravelItemEntry(F.PortalFlyout.ResolveDalaranHearthstone())
	cells[2] = Track(FirstCollectedMount(AUCTION_MOUNTS))
	cells[5] = Track(FirstCollectedMount(VENDOR_MOUNTS, used))

	-- The remaining cells take the first favorite mounts
	local free = { 8, 4, 6 }
	local mountIDs = C_MountJournal.GetMountIDs()
	for _, mountID in ipairs(mountIDs) do
		if #free == 0 then
			break
		end

		local _, _, _, _, _, _, isFavorite = C_MountJournal.GetMountInfoByID(mountID)
		if isFavorite and not used[mountID] then
			local entry = MountEntry(mountID)
			if entry then
				used[mountID] = true
				cells[free[1]] = entry
				tremove(free, 1)
			end
		end
	end
end

local function ResolveMarkers(cells)
	for i = 1, module.NUM_CELLS do
		cells[i] = {
			kind = "marker",
			id = i,
			world = WORLD_MARKER_FOR_ICON[i],
			icon = RAID_TARGET_ICON:format(i),
			name = _G["RAID_TARGET_" .. i],
		}
	end
end

-- n-th ability of a profession, nil when it has none or only a passive one
local function ProfessionEntry(index, n)
	if not index then
		return
	end

	local _, _, _, _, numSpells, spellOffset = GetProfessionInfo(index)
	if not numSpells or numSpells < n then
		return
	end

	local info = C_SpellBook.GetSpellBookItemInfo(spellOffset + n, Enum.SpellBookSpellBank.Player)
	if not info or info.isPassive or not info.spellID then
		return
	end

	return { kind = "spell", id = info.spellID, icon = info.iconID, name = info.name }
end

local function ResolveProfessions(cells)
	-- Fixed places, so every profession keeps its direction
	local prof1, prof2, archaeology, fishing, cooking = GetProfessions()
	cells[1] = ProfessionEntry(prof1, 1)
	cells[2] = ProfessionEntry(prof1, 2)
	cells[3] = ProfessionEntry(prof2, 1)
	cells[4] = ProfessionEntry(prof2, 2)
	cells[5] = ProfessionEntry(cooking, 1)
	cells[6] = ProfessionEntry(fishing, 1)
	cells[7] = ProfessionEntry(archaeology, 1)
	cells[8] = {
		kind = "panel",
		id = "professionsBook",
		icon = PROFESSIONS_BOOK_ICON,
		name = _G.PROFESSIONS_BUTTON,
	}
end

-- The first eight sets in the Equipment Manager's own order
local function ResolveEquipmentSets(cells)
	local count = 0
	for _, setID in ipairs(C_EquipmentSet.GetEquipmentSetIDs()) do
		local entry = EquipmentSetEntry(setID)
		if entry then
			count = count + 1
			cells[count] = entry
			if count == module.NUM_CELLS then
				break
			end
		end
	end
end

-- Warlock demons and hunter pet slots; Infernal and Doomguard are cooldowns, not pets
local PET_SPELLS = {
	688, -- Summon Imp
	697, -- Summon Voidwalker
	712, -- Summon Succubus
	713, -- Summon Incubus
	366222, -- Summon Sayaad
	691, -- Summon Felhunter
	30146, -- Summon Felguard
	883, -- Call Pet 1
	83242, -- Call Pet 2
	83243, -- Call Pet 3
	83244, -- Call Pet 4
	83245, -- Call Pet 5
}

local function IsPetSpellKnown(spellID)
	return C_SpellBook.IsSpellKnown(spellID)
		or (C_SpellBook.IsSpellKnownOrInSpellBook and C_SpellBook.IsSpellKnownOrInSpellBook(spellID))
		or false
end

-- Known summons in list order; a name seen once (Sayaad and its Succubus or
-- Incubus form) takes only one cell
local function ResolvePets(cells)
	local count, seen = 0, {}
	for _, spellID in ipairs(PET_SPELLS) do
		if IsPetSpellKnown(spellID) then
			local entry = SpellEntry(spellID)
			if entry and not seen[entry.name] then
				seen[entry.name] = true
				count = count + 1
				cells[count] = entry
				if count == module.NUM_CELLS then
					break
				end
			end
		end
	end
end

function module:CustomSlotEntry(slot)
	if type(slot) ~= "table" or not slot.kind then
		return
	end

	if slot.kind == "spell" then
		return SpellEntry(slot.id, nil, slot.rankPinned)
	elseif slot.kind == "item" then
		return ItemEntry(slot.id)
	elseif slot.kind == "toy" then
		return ToyEntry(slot.id)
	elseif slot.kind == "macro" then
		return MacroEntry(slot)
	elseif slot.kind == "mount" then
		return MountEntry(slot.id)
	elseif slot.kind == "equipmentset" then
		return EquipmentSetEntry(slot.id)
	elseif slot.kind == "emote" and type(slot.id) == "string" then
		return EmoteEntry(slot.id)
	end
end

local function ResolveCustom(cells)
	local slots = E.private.mui.quickGrid.custom
	for i = 1, module.NUM_CELLS do
		cells[i] = module:CustomSlotEntry(slots[i])
	end
end

module.DeckOrder = { "teleports", "travel", "markers", "professions", "equipment", "pets", "custom" }

module.Decks = {
	teleports = {
		name = L["Teleports"],
		desc = L["The Mythic+ dungeon teleports of the current season. Teleports you don't know yet are greyed out."],
		icon = "Interface\\Icons\\Spell_Arcane_TeleportDalaran",
		binding = "MER_QUICKGRID_TELEPORTS",
		available = function()
			return not E.Forever
		end,
		resolve = ResolveTeleports,
	},
	travel = {
		name = L["Travel"],
		desc = L["Random favorite mount (top), hearthstone (right), Dalaran Hearthstone (left), a vendor mount (bottom), an auction house mount (top right) and your first favorite mounts in the free corners."],
		icon = RANDOM_MOUNT_ICON,
		binding = "MER_QUICKGRID_TRAVEL",
		resolve = ResolveTravel,
	},
	markers = {
		name = L["Markers"],
		desc = L["Raid target icons on your target. Hold Shift while you release the key to place the matching world marker instead."],
		icon = RAID_TARGET_ICON:format(1),
		binding = "MER_QUICKGRID_MARKERS",
		resolve = ResolveMarkers,
	},
	professions = {
		name = L["Professions"],
		desc = L["Both professions with their second ability, cooking, fishing and archaeology, always in the same place. The top left opens the professions book."],
		icon = "Interface\\Icons\\INV_Misc_Note_01",
		binding = "MER_QUICKGRID_PROFESSIONS",
		available = function()
			return GetProfessions ~= nil
		end,
		resolve = ResolveProfessions,
	},
	equipment = {
		name = L["Equipment Sets"],
		desc = L["The first eight sets of your Equipment Manager, clockwise from the top in the manager's order. The set you wear is marked. Changing gear does not work in combat."],
		icon = "Interface\\Icons\\INV_Chest_Chain_04",
		binding = "MER_QUICKGRID_EQUIPMENT",
		available = function()
			return C_EquipmentSet ~= nil
		end,
		resolve = ResolveEquipmentSets,
	},
	pets = {
		name = L["Pets"],
		desc = L["Your warlock demons or your hunter pets (Call Pet 1-5), clockwise from the top. Only summons you know are shown."],
		icon = E.myclass == "HUNTER" and "Interface\\Icons\\Ability_Hunter_BeastCall"
			or "Interface\\Icons\\Spell_Shadow_SummonImp",
		binding = "MER_QUICKGRID_PETS",
		available = function()
			return E.myclass == "WARLOCK" or E.myclass == "HUNTER"
		end,
		resolve = ResolvePets,
	},
	custom = {
		name = L["Custom"],
		desc = L["Eight places of your own for spells, items, toys, macros, mounts and equipment sets. Saved per character."],
		icon = "Interface\\Icons\\INV_Misc_Gear_01",
		binding = "MER_QUICKGRID_CUSTOM",
		resolve = ResolveCustom,
	},
}

function module:IsDeckAvailable(key)
	local deck = self.Decks[key]
	return deck and (not deck.available or deck.available())
end

-- Fresh cells of a deck; nil entries are empty cells
function module:ResolveDeck(key)
	local cells = {}
	self.Decks[key].resolve(cells)
	return cells
end

-------------------------------------------------------------------------------
--  Custom slot input
--  Accepts what the options edit box receives by drag and drop (item link,
--  spell name, macro name) as well as typed names of spells, macros, mounts,
--  toys and items. Returns the slot table to save, or nil.
-------------------------------------------------------------------------------
local function ItemSlot(itemID)
	if IsToy(itemID) then
		return { kind = "toy", id = itemID }
	end
	return { kind = "item", id = itemID }
end

local function FindMountByName(text)
	text = strlower(text)
	for _, mountID in ipairs(C_MountJournal.GetMountIDs()) do
		local name = C_MountJournal.GetMountInfoByID(mountID)
		if name and strlower(name) == text then
			return mountID
		end
	end
end

-- current: the slot the text replaces, a confirmed but unchanged macro name keeps it
function module:ParseSlotText(text, current)
	text = strtrim(text or "")
	if text == "" then
		return
	end

	-- The edit box passes a dropped macro on by name, the cursor still knows which one it is
	local cursorType, cursorID = GetCursorInfo()
	if cursorType == "macro" and GetMacroInfo(cursorID) == text then
		return MacroSlot(cursorID)
	end
	if type(current) == "table" and current.kind == "macro" and current.id == text then
		return current
	end

	local itemID = tonumber(strmatch(text, "item:(%d+)"))
	if itemID then
		return ItemSlot(itemID)
	end

	local spellID = tonumber(strmatch(text, "spell:(%d+)"))
	if spellID then
		return SpellSlot(spellID)
	end

	-- "/dance": an emote command in any of its aliases
	local emoteToken = FindEmoteToken(text)
	if emoteToken then
		return { kind = "emote", id = emoteToken }
	end

	local macroIndex = GetMacroIndexByName(text)
	if macroIndex and macroIndex > 0 then
		return { kind = "macro", id = GetMacroInfo(macroIndex) }
	end

	local setID = C_EquipmentSet and C_EquipmentSet.GetEquipmentSetID(text)
	if setID then
		return { kind = "equipmentset", id = setID }
	end

	local spellInfo = C_Spell.GetSpellInfo(text)
	if not spellInfo and E.Forever then
		-- The options show a pinned rank as "Name (Rank 4)", the client looks it up as "Name(Rank 4)"
		local spellName, rank = strmatch(text, "^(.-)%s*%((.+)%)$")
		spellInfo = spellName and C_Spell.GetSpellInfo(format("%s(%s)", spellName, rank))
	end
	if spellInfo and spellInfo.spellID then
		-- Mount spells are found by name too, but only summon through the journal
		local mountID = C_MountJournal.GetMountFromSpell(spellInfo.spellID)
		if mountID then
			return { kind = "mount", id = mountID }
		end
		return SpellSlot(spellInfo.spellID)
	end

	local mountID = FindMountByName(text)
	if mountID then
		return { kind = "mount", id = mountID }
	end

	itemID = C_Item.GetItemInfoInstant(text)
	if itemID then
		return ItemSlot(itemID)
	end
end

-- Text shown in the options for a saved slot
function module:SlotText(slot)
	local entry = self:CustomSlotEntry(slot)
	return entry and entry.name or ""
end
