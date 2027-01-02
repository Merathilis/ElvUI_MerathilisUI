local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_BuffReminder")

-------------------------------------------------------------------------------
--  Weapon, pet, stance and reagents (WoW Forever): what a class needs besides
--  its buffs. Reagents and levels after the presets of IdealReminderSystem by
--  Thaxtin (MIT License), see CREDITS.md.
-------------------------------------------------------------------------------

local _G = _G
local ipairs, max, pairs, pcall, type = ipairs, math.max, pairs, pcall, type

local Enum = Enum
local GetInventoryItemID = GetInventoryItemID
local GetInventoryItemTexture = GetInventoryItemTexture
local GetNumShapeshiftForms = GetNumShapeshiftForms
local GetShapeshiftFormInfo = GetShapeshiftFormInfo
local IsMounted = IsMounted
local UnitExists = UnitExists
local UnitIsDead = UnitIsDead
local UnitLevel = UnitLevel

local C_Item_GetItemIconByID = C_Item.GetItemIconByID
local C_Item_GetItemInfoInstant = C_Item.GetItemInfoInstant
local C_Item_GetItemNameByID = C_Item.GetItemNameByID

local MAINHAND, OFFHAND = 16, 17

-- levels: { level, itemID }, the last one reached is the reagent in use.
-- any: every rank counts. cast: spell that makes it, lowest rank first.
-- The amounts to keep are profile settings (forever.reagents), 0 turns one off.
local REAGENTS = {
	{ key = "divinity", class = "PALADIN", levels = { { 30, 17033 } } },
	{ key = "kings", class = "PALADIN", levels = { { 52, 21177 } } },
	{ key = "flashPowder", class = "ROGUE", levels = { { 22, 5140 } } },
	{ key = "blindingPowder", class = "ROGUE", levels = { { 34, 5530 } } },
	{ key = "candle", class = "PRIEST", levels = { { 48, 17028 }, { 56, 17029 } } },
	{ key = "ankh", class = "SHAMAN", levels = { { 30, 17030 } } },
	{ key = "teleport", class = "MAGE", levels = { { 20, 17031 } } },
	{ key = "portal", class = "MAGE", levels = { { 40, 17032 } } },
	{ key = "arcanePowder", class = "MAGE", levels = { { 56, 17020 } } },
	{ key = "soulShard", class = "WARLOCK", levels = { { 10, 6265 } } },
	{
		key = "healthstone",
		class = "WARLOCK",
		levels = { { 10, 5512 } },
		label = L["Healthstone"],
		any = { 5512, 5511, 5510, 5509, 9421 },
		cast = { 6201, 6202, 5699, 11729, 11730 },
	},
	{
		key = "seed",
		class = "DRUID",
		levels = { { 20, 17034 }, { 30, 17035 }, { 40, 17036 }, { 50, 17037 }, { 60, 17038 } },
	},
	{ key = "wild", class = "DRUID", levels = { { 50, 17021 }, { 60, 17026 } } },
}
module.REAGENTS = REAGENTS

-- Hands a class enchants on its own, from the level it can
local WEAPON_CLASSES = {
	ROGUE = { level = 20, [MAINHAND] = true, [OFFHAND] = true },
	SHAMAN = { level = 1, [MAINHAND] = true, [OFFHAND] = true },
	WARLOCK = { level = 28, [MAINHAND] = true },
}
local WEAPON_LOCS = {
	INVTYPE_WEAPON = true,
	INVTYPE_2HWEAPON = true,
	INVTYPE_WEAPONMAINHAND = true,
	INVTYPE_WEAPONOFFHAND = true,
}
local FISHING_POLE = Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole or 20
local PERMANENT_ENCHANT = _G.Enum.ItemEnchantType and _G.Enum.ItemEnchantType.Permanent or 1

local WELL_FED = 19708
local CALL_PET, REVIVE_PET = 883, 982
local FEED_PET = { 1539, 6991 }
local PET_HAPPY = 3
-- Imp, Voidwalker, Succubus, Felhunter
local DEMONS = { [688] = true, [697] = true, [712] = true, [691] = true }
-- Demonic Sacrifice: the demon is gone on purpose
local SACRIFICE_BUFFS = { 18789, 18790, 18791, 18792 }

-- Battle, Berserker and Defensive Stance for Arms, Fury and Protection
local TREE_STANCES = { 2457, 2458, 71 }

local function Readable(value)
	return value ~= nil and not E:IsSecretValue(value)
end

local function Add(missing, key)
	local e = module.AcquireEntry()
	e.dismissKey = "forever:" .. key
	missing[#missing + 1] = e
	return e
end

-- Nothing to click, clicks go through to the world
local function SetInfo(e, texture)
	e.mode = "texture"
	e.texture = texture
	e.clickThrough = true
end

-------------------------------------------------------------------------------
--  Weapon enchants
-------------------------------------------------------------------------------
---@param slotID number
---@return boolean? has nil while the game does not tell it
---@return number? remaining seconds
local function GetWeaponEnchant(slotID)
	local C_Item_GetWeaponEnchantInfo = _G.C_Item.GetWeaponEnchantInfo
	if C_Item_GetWeaponEnchantInfo and Enum.WeaponSlot then
		local weaponSlot = slotID == OFFHAND and Enum.WeaponSlot.OffHand or Enum.WeaponSlot.MainHand
		local ok, list = pcall(C_Item_GetWeaponEnchantInfo, weaponSlot)
		if not ok or type(list) ~= "table" then
			return
		end
		local has, remaining = false, nil
		for _, enchant in pairs(list) do
			if E:IsSecretValue(enchant.hasEnchant) or E:IsSecretValue(enchant.enchantType) then
				return
			end
			if enchant.hasEnchant and enchant.enchantType ~= PERMANENT_ENCHANT then
				has = true
				if Readable(enchant.timeLeft) and enchant.timeLeft > 0 then
					remaining = max(remaining or 0, enchant.timeLeft / 1000)
				end
			end
		end
		return has, remaining
	end

	if not _G.GetWeaponEnchantInfo then
		return
	end
	local hasMain, mainTime, _, _, hasOff, offTime = _G.GetWeaponEnchantInfo()
	local has, timeLeft = hasMain, mainTime
	if slotID == OFFHAND then
		has, timeLeft = hasOff, offTime
	end
	if E:IsSecretValue(has) then
		return
	end
	return has and true or false, Readable(timeLeft) and timeLeft > 0 and timeLeft / 1000 or nil
end

local function IsEnchantableWeapon(slotID)
	local itemID = GetInventoryItemID("player", slotID)
	if not Readable(itemID) then
		return false
	end
	local _, _, _, equipLoc, _, _, subClassID = C_Item_GetItemInfoInstant(itemID)
	return WEAPON_LOCS[equipLoc] and subClassID ~= FISHING_POLE
end

local function CollectWeapon(missing, class, level, db)
	local own = db.weapon and WEAPON_CLASSES[class]
	if own and level < own.level then
		own = nil
	end

	for slotID = MAINHAND, OFFHAND do
		if (db.weaponAll or (own and own[slotID])) and IsEnchantableWeapon(slotID) then
			local has, remaining = GetWeaponEnchant(slotID)
			if has == false or (has and remaining and module:IsRunningOut(nil, remaining)) then
				local e = Add(missing, "weapon" .. slotID)
				SetInfo(e, GetInventoryItemTexture("player", slotID))
				e.label = slotID == MAINHAND and L["Main Hand"] or L["Off Hand"]
				-- Shown instead of the short label on hover
				e.tooltipText = L["Weapon Enchant"]
			end
		end
	end
end

-------------------------------------------------------------------------------
--  Pet
-------------------------------------------------------------------------------
local function KnowsDemon()
	for spellID in pairs(DEMONS) do
		if module.Known(spellID) then
			return true
		end
	end
	return false
end

local function CollectPet(missing, class, db)
	local exists, dead = UnitExists("pet"), UnitIsDead("pet")
	if E:IsSecretValue(exists) or E:IsSecretValue(dead) then
		return
	end

	if db.pet and (not exists or dead) and not IsMounted() then
		local spellID
		if class == "HUNTER" and module.Known(CALL_PET) then
			spellID = dead and module.Known(REVIVE_PET) and REVIVE_PET or CALL_PET
		elseif class == "WARLOCK" and KnowsDemon() and not module.PlayerHasAuraByID(SACRIFICE_BUFFS) then
			-- The demon summoned last, before the first one there is nothing to click
			local last = E.private.mui.buffReminder.lastDemon
			if last and module.Known(last) then
				spellID = last
			else
				local e = Add(missing, "pet")
				SetInfo(e, module.Tex(688))
				e.label = L["Pet"]
			end
		end
		if spellID then
			local e = Add(missing, "pet")
			e.mode = "spell"
			e.spellID = spellID
			e.label = L["Pet"]
		end
	elseif db.feedPet and class == "HUNTER" and exists and not dead and _G.GetPetHappiness then
		local happiness = _G.GetPetHappiness()
		local feedPet = module.HighestKnown(FEED_PET)
		if feedPet and Readable(happiness) and happiness < PET_HAPPY then
			local e = Add(missing, "feedPet")
			e.mode = "spell"
			e.spellID = feedPet
			e.label = L["Feed Pet"]
		end
	end
end

function module:UNIT_SPELLCAST_SUCCEEDED(_, unit, _, spellID)
	if unit == "player" and Readable(spellID) and DEMONS[spellID] then
		E.private.mui.buffReminder.lastDemon = spellID
	end
end

-------------------------------------------------------------------------------
--  Stance
-------------------------------------------------------------------------------
local leadTree -- index of the leading tree, false without one, nil = read again

local function GetLeadTree()
	if leadTree == nil then
		local index, _, tied = F.GetForeverTopTree()
		-- Without an index it may just not be readable yet, so nothing is kept
		if not index then
			return
		end
		leadTree = not tied and index or false
	end
	return leadTree
end

-- Nothing shows without a leading tree, before its stance is learned, or while
-- the stance bar can't be read
local function CollectStance(missing)
	local stanceID = TREE_STANCES[GetLeadTree() or 0]
	local numForms = stanceID and GetNumShapeshiftForms()
	if not Readable(numForms) then
		return
	end

	for i = 1, numForms do
		-- Stances are forms, not auras
		local _, isActive, _, spellID = GetShapeshiftFormInfo(i)
		if E:IsSecretValue(isActive) or E:IsSecretValue(spellID) then
			return
		end
		if spellID == stanceID then
			if not isActive then
				local e = Add(missing, "stance")
				e.mode = "spell"
				e.spellID = stanceID
				e.label = module.ShortLabel(module.SpellName(stanceID))
				-- It comes back with every stance switch
				e.silent = true
			end
			return
		end
	end
end

if E.Forever and E.myclass == "WARRIOR" then
	function module:PLAYER_TALENT_UPDATE()
		leadTree = nil
		self:RequestRefresh()
	end
	module.ACTIVE_COMBAT_CONFIG_CHANGED = module.PLAYER_TALENT_UPDATE
	module.TRAIT_CONFIG_UPDATED = module.PLAYER_TALENT_UPDATE
	module.CHARACTER_POINTS_CHANGED = module.PLAYER_TALENT_UPDATE
	module.UPDATE_SHAPESHIFT_FORM = module.RequestRefresh
	module.UPDATE_SHAPESHIFT_FORMS = module.RequestRefresh
end

-------------------------------------------------------------------------------
--  Reagents
-------------------------------------------------------------------------------
---@return number? itemID the reagent for the level, nil below the first one
function module:GetReagentItem(reagent, level)
	local itemID
	for _, step in ipairs(reagent.levels) do
		if level >= step[1] then
			itemID = step[2]
		end
	end
	return itemID
end

local function CollectReagents(missing, class, level, db)
	for _, reagent in ipairs(REAGENTS) do
		local amount = db.reagents[reagent.key] or 0
		local itemID = reagent.class == class and amount > 0 and module:GetReagentItem(reagent, level)
		local castSpell = itemID and module.HighestKnown(reagent.cast)
		-- A conjured one only counts once the player can make it
		if itemID and (castSpell or not reagent.cast) then
			local count = 0
			if reagent.any then
				for _, id in ipairs(reagent.any) do
					count = count + (module:GetCarriedCount(id) or 0)
				end
			else
				count = module:GetCarriedCount(itemID)
			end

			if count and count < amount then
				local e = Add(missing, reagent.key)
				if castSpell then
					e.mode = "spell"
					e.spellID = castSpell
				else
					SetInfo(e, C_Item_GetItemIconByID(itemID))
					e.tooltipItem = itemID
				end
				e.bagCount = count
				e.desaturated = count == 0
				e.label = reagent.label or module.ShortLabel(C_Item_GetItemNameByID(itemID))
			end
		end
	end
end

-------------------------------------------------------------------------------
--  Entry points
-------------------------------------------------------------------------------
---Whether the section counts where the player is right now
function module:ForeverActive(inInstance, resting)
	local db = self.db.forever
	if not E.Forever or not db.enable then
		return false
	end
	if resting then
		return db.resting
	end
	return inInstance or db.openWorld
end

---@param resting boolean in rested areas only the reagents count, the shops are there
function module:CollectForever(missing, class, resting)
	local db = self.db.forever
	local level = UnitLevel("player")

	if not resting then
		CollectWeapon(missing, class, level, db)
		CollectPet(missing, class, db)
		if db.stance and class == "WARRIOR" then
			CollectStance(missing)
		end
		if db.wellFed and self:IsBuffMissing(WELL_FED) then
			local e = Add(missing, "wellFed")
			SetInfo(e, self.Tex(WELL_FED))
			e.tooltipSpell = WELL_FED
			e.label = L["Food"]
		end
	end
	CollectReagents(missing, class, level, db)
end
