local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_BuffReminder")

-------------------------------------------------------------------------------
--  My Reminders: icons for what the player picks, in the same row as the rest
--
--  E.private.mui.buffReminder.reminders (per character), in display order:
--    { type = "buff", id = spellID, item = itemID? }  missing or about to end
--    { type = "item", id = itemID, amount = number }  fewer than amount carried
--    { type = "ready", id = itemID }                  its cooldown is over
--
--  The idea comes from IdealReminderSystem by Thaxtin.
-------------------------------------------------------------------------------

local _G = _G
local format, ipairs, max, min, pcall, strmatch, strtrim, tonumber, type =
	format, ipairs, math.max, math.min, pcall, strmatch, strtrim, tonumber, type
local tinsert, tremove = tinsert, tremove

local GetInventoryItemCooldown = GetInventoryItemCooldown
local GetInventoryItemID = GetInventoryItemID
local GetTime = GetTime

local C_Container_GetContainerItemID = C_Container.GetContainerItemID
local C_Container_GetContainerNumSlots = C_Container.GetContainerNumSlots
local C_Container_GetItemCooldown = C_Container.GetItemCooldown
local C_Item_GetItemCount = C_Item.GetItemCount
local C_Item_GetItemIconByID = C_Item.GetItemIconByID
local C_Item_GetItemInfoInstant = C_Item.GetItemInfoInstant
local C_Item_GetItemNameByID = C_Item.GetItemNameByID
local C_Item_GetItemSpell = C_Item.GetItemSpell
local C_Spell_GetSpellInfo = C_Spell.GetSpellInfo
local C_UnitAuras_GetAuraDataByIndex = C_UnitAuras.GetAuraDataByIndex
local C_UnitAuras_GetPlayerAuraBySpellID = C_UnitAuras.GetPlayerAuraBySpellID

local QUESTION_MARK_ICON = 134400
local MAX_AURAS = 255
-- A shorter cooldown is the global one
local GCD = 1.5

local function Reminders()
	return E.private.mui.buffReminder.reminders
end

local function Readable(value)
	return value ~= nil and not E:IsSecretValue(value)
end

-------------------------------------------------------------------------------
--  State
-------------------------------------------------------------------------------
---Whether something that ends at a point in time needs a reminder by now. If not,
---asks for a refresh at the moment it does, no event tells that.
---@param duration number? full length in seconds, caps the warning for short buffs
---@param remaining number seconds
---@return boolean
function module:IsRunningOut(duration, remaining)
	local warn = (self.db.showUnder or 5) * 60
	if duration and duration > 0 then
		warn = min(warn, duration / 5)
	end
	if remaining <= warn then
		return true
	end
	self:RefreshIn(remaining - warn)
	return false
end

local singleID = {}

---The player's buff by spell ID, or by name for its other ranks and versions
---@param spellID number
---@return table? aura
---@return boolean unknown the game does not tell right now
function module:FindPlayerBuff(spellID)
	singleID[1] = spellID
	if self.AurasRestricted() or not self.AllAurasReadable(singleID) then
		return nil, true
	end

	local ok, aura = pcall(C_UnitAuras_GetPlayerAuraBySpellID, spellID)
	if not ok then
		return nil, true
	elseif aura then
		return aura, false
	end

	local name = self.SpellName(spellID)
	local unknown = name == nil
	for index = 1, MAX_AURAS do
		ok, aura = pcall(C_UnitAuras_GetAuraDataByIndex, "player", index, "HELPFUL")
		if not ok then
			return nil, true
		elseif not aura then
			break
		end
		if not Readable(aura.name) then
			unknown = true
		elseif aura.name == name then
			return aura, false
		end
	end
	return nil, unknown
end

---@param spellID number
---@return boolean missing also while the buff is about to end
function module:IsBuffMissing(spellID)
	local aura, unknown = self:FindPlayerBuff(spellID)
	if not aura then
		return not unknown
	end

	local duration, expiration = aura.duration, aura.expirationTime
	if Readable(duration) and Readable(expiration) and duration > 0 and expiration > 0 then
		return self:IsRunningOut(duration, expiration - GetTime())
	end
	return false
end

---@return number? count nil while the game does not tell it
function module:GetCarriedCount(itemID)
	local count = C_Item_GetItemCount(itemID)
	if Readable(count) then
		return count
	end
end

---@return number? remaining seconds, 0 when ready, nil while the game does not tell it
local function GetItemCooldown(itemID)
	local ok, start, duration
	for slot = 1, 19 do
		local equipped = GetInventoryItemID("player", slot)
		if Readable(equipped) and equipped == itemID then
			ok, start, duration = pcall(GetInventoryItemCooldown, "player", slot)
			break
		end
	end
	if ok == nil and C_Container_GetItemCooldown then
		ok, start, duration = pcall(C_Container_GetItemCooldown, itemID)
	end

	if not ok or not Readable(start) or not Readable(duration) then
		return
	end
	if start == 0 or duration <= GCD then
		return 0
	end
	return max(start + duration - GetTime(), 0)
end

-------------------------------------------------------------------------------
--  Collecting
-------------------------------------------------------------------------------
-- The rank a click casts: looked up by name the game returns the one in the spellbook
local function CastableSpell(spellID)
	if E.Forever then
		local name = module.SpellName(spellID)
		local info = name and C_Spell_GetSpellInfo(name)
		if info and module.Known(info.spellID) then
			return info.spellID
		end
	end
	return module.Known(spellID) and spellID or nil
end

local function CollectBuff(missing, reminder)
	if not module:IsBuffMissing(reminder.id) then
		return
	end

	local e = module.AcquireEntry()
	local count = reminder.item and module:GetCarriedCount(reminder.item) or 0
	local castSpell = CastableSpell(reminder.id)
	if count > 0 then
		e.mode = "item"
		e.itemID = reminder.item
		e.bagCount = count
	elseif castSpell then
		e.mode = "spell"
		e.spellID = castSpell
		e.unit = "player"
	else
		e.mode = "texture"
		e.texture = module.Tex(reminder.id)
		e.tooltipSpell = reminder.id
		e.clickThrough = true
	end
	e.label = module.ShortLabel(module.SpellName(reminder.id))
	e.dismissKey = "custom:buff" .. reminder.id
	missing[#missing + 1] = e
end

local function CollectItem(missing, reminder)
	local count = module:GetCarriedCount(reminder.id)
	if not count or count >= (reminder.amount or 1) then
		return
	end

	local e = module.AcquireEntry()
	e.mode = "texture"
	e.texture = C_Item_GetItemIconByID(reminder.id)
	e.tooltipItem = reminder.id
	e.clickThrough = true
	e.bagCount = count
	e.desaturated = count == 0
	e.label = module.ShortLabel(C_Item_GetItemNameByID(reminder.id))
	e.dismissKey = "custom:item" .. reminder.id
	missing[#missing + 1] = e
end

local function CollectReady(missing, reminder)
	local count = module:GetCarriedCount(reminder.id)
	if not count or count == 0 or not C_Item_GetItemSpell(reminder.id) then
		return
	end

	local remaining = GetItemCooldown(reminder.id)
	if not remaining then
		return
	elseif remaining > 0 then
		module:RefreshIn(remaining)
		return
	end

	local e = module.AcquireEntry()
	e.mode = "item"
	e.itemID = reminder.id
	e.label = module.ShortLabel(C_Item_GetItemNameByID(reminder.id))
	e.dismissKey = "custom:ready" .. reminder.id
	missing[#missing + 1] = e
end

local COLLECTORS = {
	buff = CollectBuff,
	item = CollectItem,
	ready = CollectReady,
}

---Whether the reminders count where the player is right now
function module:CustomActive(inInstance, resting)
	local db = self.db.custom
	if not db.enable or #Reminders() == 0 then
		return false
	end
	if resting then
		return db.resting
	end
	return inInstance or db.openWorld
end

function module:CollectCustom(missing)
	self.watchesCooldowns = false
	for _, reminder in ipairs(Reminders()) do
		if reminder.type == "ready" then
			self.watchesCooldowns = true
		end
		local collect = COLLECTORS[reminder.type]
		if collect then
			collect(missing, reminder)
		end
	end
end

-------------------------------------------------------------------------------
--  Managing the list (options)
-------------------------------------------------------------------------------
---@return string name, number|string icon
function module:GetReminderInfo(reminder)
	if reminder.type == "buff" then
		return self.SpellName(reminder.id) or format("%s %d", L["Spell"], reminder.id),
			self.Tex(reminder.id) or QUESTION_MARK_ICON
	end
	return C_Item_GetItemNameByID(reminder.id) or format("%s %d", L["Item"], reminder.id),
		C_Item_GetItemIconByID(reminder.id) or QUESTION_MARK_ICON
end

---@param text string spell link, spell ID or the name of a spell the player knows
---@return number? spellID
function module:ParseSpell(text)
	text = strtrim(text or "")
	if text == "" then
		return
	end
	local spell = tonumber(strmatch(text, "|Hspell:(%d+)")) or tonumber(text) or text
	local info = C_Spell_GetSpellInfo(spell)
	return info and info.spellID
end

---@param text string item link, item ID or the name of an item the player carries
---@return number? itemID
function module:ParseItem(text)
	text = strtrim(text or "")
	if text == "" then
		return
	end
	local item = tonumber(strmatch(text, "|Hitem:(%d+)")) or tonumber(text) or text
	return (C_Item_GetItemInfoInstant(item))
end

---@param kind string "buff", "item" or "ready"
---@param id number
function module:AddReminder(kind, id)
	for _, reminder in ipairs(Reminders()) do
		if reminder.type == kind and reminder.id == id then
			return
		end
	end
	tinsert(Reminders(), { type = kind, id = id, amount = kind == "item" and 5 or nil })
	self:RequestRefresh()
end

---@param index number
function module:RemoveReminder(index)
	tremove(Reminders(), index)
	self:RequestRefresh()
end

---The buffs on the player right now, for the options
---@return table values [spellID] = name with icon
function module:GetCurrentBuffChoices()
	local values = {}
	if self.AurasRestricted() then
		return values
	end
	for index = 1, MAX_AURAS do
		local ok, aura = pcall(C_UnitAuras_GetAuraDataByIndex, "player", index, "HELPFUL")
		if not ok or not aura then
			break
		end
		if Readable(aura.spellId) and Readable(aura.name) and Readable(aura.icon) then
			values[aura.spellId] = format("|T%s:16:16:0:0:64:64:5:59:5:59|t %s", aura.icon, aura.name)
		end
	end
	return values
end

---The items in the bags, for the options
---@param usable boolean? only items with a use effect
---@return table values [itemID] = name with icon
function module:GetBagItemChoices(usable)
	local values = {}
	for bag = 0, _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
		for slot = 1, C_Container_GetContainerNumSlots(bag) do
			local itemID = C_Container_GetContainerItemID(bag, slot)
			if Readable(itemID) and not values[itemID] and (not usable or C_Item_GetItemSpell(itemID)) then
				local name = C_Item_GetItemNameByID(itemID)
				if type(name) == "string" then
					values[itemID] = format(
						"|T%s:16:16:0:0:64:64:5:59:5:59|t %s",
						C_Item_GetItemIconByID(itemID) or QUESTION_MARK_ICON,
						name
					)
				end
			end
		end
	end
	return values
end
