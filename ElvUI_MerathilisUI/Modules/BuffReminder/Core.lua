local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_BuffReminder")
local S = MER:GetModule("MER_Skins")

local pairs, ipairs, tonumber, tostring = pairs, ipairs, tonumber, tostring
local format, strfind, wipe, sort = format, strfind, wipe, sort
local floor, max = math.floor, math.max

local CreateFrame = CreateFrame
local GetTime = GetTime
local InCombatLockdown = InCombatLockdown
local UnitClass = UnitClass
local UnitExists = UnitExists
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local UnitIsPlayer = UnitIsPlayer
local UnitIsUnit = UnitIsUnit
local UnitInRange = UnitInRange
local IsInGroup = IsInGroup
local IsInRaid = IsInRaid
local GetNumGroupMembers = GetNumGroupMembers
local GetNumSubgroupMembers = GetNumSubgroupMembers
local IsMounted = IsMounted
local IsFlying = IsFlying
local IsResting = IsResting
local UnitInVehicle = UnitInVehicle
local UnitOnTaxi = UnitOnTaxi
local IsInInstance = IsInInstance
local GetInstanceInfo = GetInstanceInfo
local GetRealZoneText = GetRealZoneText
local PlaySound = PlaySound

local C_Spell_GetSpellTexture = C_Spell.GetSpellTexture
local C_Spell_GetSpellName = C_Spell.GetSpellName
local C_UnitAuras_GetPlayerAuraBySpellID = C_UnitAuras.GetPlayerAuraBySpellID
local C_UnitAuras_GetAuraDataByIndex = C_UnitAuras.GetAuraDataByIndex
local C_Container_GetContainerNumSlots = C_Container.GetContainerNumSlots
local C_Container_GetContainerItemInfo = C_Container.GetContainerItemInfo
local C_Item_GetItemIconByID = C_Item.GetItemIconByID
local C_Item_GetItemInfoInstant = C_Item.GetItemInfoInstant
local C_SpellBook_IsSpellInSpellBook = C_SpellBook.IsSpellInSpellBook
local C_SpellBook_IsSpellKnown = C_SpellBook.IsSpellKnown
local C_PaperDollInfo_GetTemporaryEnchantmentInfo = C_PaperDollInfo.GetTemporaryEnchantmentInfo
-- Talent reminders are Retail only, these namespaces may be missing on Forever
local C_ChallengeMode_IsChallengeModeActive = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive
local C_ClassTalents_GetActiveConfigID = C_ClassTalents and C_ClassTalents.GetActiveConfigID
local C_Traits = C_Traits

-------------------------------------------------------------------------------
--  Basic helpers
-------------------------------------------------------------------------------
local function Known(id)
	return id
		and (C_SpellBook_IsSpellKnown(id) or C_SpellBook_IsSpellInSpellBook(id, Enum.SpellBookSpellBank.Player, false))
end

local texCache = {}
local function Tex(id)
	local c = texCache[id]
	if c then
		return c
	end
	local t = C_Spell_GetSpellTexture(id)
	if t then
		texCache[id] = t
	end
	return t
end

local nameCache = {}
local function SpellName(id, fallback)
	local c = nameCache[id]
	if c then
		return c
	end
	local n = C_Spell_GetSpellName(id)
	if n then
		nameCache[id] = n
	end
	return n or fallback
end

local function ShortLabel(name)
	return name and (name:match("^(%S+)") or name)
end

local _cachedClass
local function GetPlayerClass()
	if not _cachedClass then
		local _, cls = UnitClass("player")
		_cachedClass = cls
	end
	return _cachedClass
end

local function GetSpecID()
	return select(2, F.GetPlayerSpec())
end

local function InRealInstancedContent()
	-- Garrisons and housing plots report as instances but belong to the open world
	if C_Garrison and C_Garrison.IsOnGarrisonMap and C_Garrison.IsOnGarrisonMap() then
		return false
	end
	if C_Housing and C_Housing.IsInsideHouseOrPlot and C_Housing.IsInsideHouseOrPlot() then
		return false
	end

	local _, iType = IsInInstance()
	return iType == "party" or iType == "raid" or iType == "scenario"
end

local function InPvPInstance()
	local _, iType = IsInInstance()
	return iType == "pvp" or iType == "arena"
end

local function IsUnderDuration(duration, expirationTime, showUnder)
	if not duration or duration == 0 or not expirationTime then
		return false
	end
	local remaining = expirationTime - GetTime()
	return remaining <= ((showUnder or 5) * 60)
end

-------------------------------------------------------------------------------
--  SPELL DATA -- Raid Buffs
-------------------------------------------------------------------------------
local BUFF_BENEFICIARIES = {
	intellect = {
		MAGE = true,
		WARLOCK = true,
		PRIEST = true,
		DRUID = true,
		SHAMAN = true,
		MONK = true,
		EVOKER = true,
		PALADIN = true,
		DEMONHUNTER = true,
	},
	attackPower = {
		WARRIOR = true,
		ROGUE = true,
		HUNTER = true,
		DEATHKNIGHT = true,
		PALADIN = true,
		MONK = true,
		DRUID = true,
		DEMONHUNTER = true,
		SHAMAN = true,
	},
}

local RAID_BUFFS = {
	{ key = "motw", class = "DRUID", name = "Mark of the Wild", castSpell = 1126, buffIDs = { 1126, 432661 } },
	{
		key = "bshout",
		class = "WARRIOR",
		name = "Battle Shout",
		castSpell = 6673,
		buffIDs = { 6673 },
		benefit = "attackPower",
	},
	{ key = "fort", class = "PRIEST", name = "Power Word: Fortitude", castSpell = 21562, buffIDs = { 21562 } },
	{
		key = "ai",
		class = "MAGE",
		name = "Arcane Intellect",
		castSpell = 1459,
		buffIDs = { 1459, 432778 },
		benefit = "intellect",
	},
	{
		key = "bronze",
		class = "EVOKER",
		name = "Blessing of the Bronze",
		castSpell = 364342,
		buffIDs = {
			381732,
			381741,
			381746,
			381748,
			381749,
			381750,
			381751,
			381752,
			381753,
			381754,
			381756,
			381757,
			381758,
		},
	},
	{ key = "sky", class = "SHAMAN", name = "Skyfury", castSpell = 462854, buffIDs = { 462854 } },
}

-- WoW Forever has ranked spells: each buff is a family of its trainable ranks
-- (single, lowest first), its group version and every other spell applying it
-- (buffIDs). castSpell is rank 1, used for the label only, the click casts the
-- highest known rank. The first four keep the Retail keys, so the profile
-- switches are shared. selfCast: no target; talent: a groupmate of the class
-- may not have it, so no "from group" hint. Intellect and Divine Spirit serve
-- every mana user (hunters included), Battle Shout raises melee attack power
-- only (a hunter shoots with ranged).
if E.Forever then
	BUFF_BENEFICIARIES.intellect = {
		DRUID = true,
		HUNTER = true,
		MAGE = true,
		PALADIN = true,
		PRIEST = true,
		SHAMAN = true,
		WARLOCK = true,
	}
	BUFF_BENEFICIARIES.attackPower = {
		DRUID = true,
		PALADIN = true,
		ROGUE = true,
		SHAMAN = true,
		WARRIOR = true,
	}

	RAID_BUFFS = {
		{
			key = "motw",
			class = "DRUID",
			name = "Mark of the Wild",
			castSpell = 1126,
			single = { 1126, 5232, 6756, 5234, 8907, 9884, 9885 },
			buffIDs = {
				1126,
				5232,
				5234,
				5286,
				5287,
				6756,
				8907,
				8908,
				9884,
				9885,
				16878,
				24752,
				364163,
				1291335,
				1310503,
				21849,
				21850,
			},
		},
		{
			key = "bshout",
			class = "WARRIOR",
			name = "Battle Shout",
			castSpell = 6673,
			single = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 },
			buffIDs = { 6673, 5242, 6192, 11549, 11550, 11551, 25289, 9128, 24438, 25101, 26043, 26099, 27578 },
			benefit = "attackPower",
			selfCast = true,
		},
		{
			key = "fort",
			class = "PRIEST",
			name = "Power Word: Fortitude",
			castSpell = 1243,
			single = { 1243, 1244, 1245, 2791, 10937, 10938 },
			buffIDs = { 1243, 1244, 1245, 2791, 10937, 10938, 10939, 10940, 13864, 23947, 23948, 21562, 21564, 450086 },
		},
		{
			key = "ai",
			class = "MAGE",
			name = "Arcane Intellect",
			castSpell = 1459,
			single = { 1459, 1460, 1461, 10156, 10157 },
			buffIDs = { 1459, 1460, 1461, 10156, 10157, 13326, 16876, 364161, 23028 },
			benefit = "intellect",
		},
		{
			key = "spirit",
			class = "PRIEST",
			name = "Divine Spirit",
			castSpell = 14752,
			single = { 14752, 14818, 14819, 27841 },
			buffIDs = { 14752, 14818, 14819, 16875, 27841, 27681 },
			benefit = "intellect",
			talent = true,
		},
		-- Opt-in (no profile default). Only these apply the resistance, the
		-- same-named potions are absorbs.
		{
			key = "shadowprot",
			class = "PRIEST",
			name = "Shadow Protection",
			castSpell = 976,
			single = { 976, 10957, 10958 },
			buffIDs = { 976, 10957, 10958, 27683 },
		},
	}
end

-------------------------------------------------------------------------------
--  SPELL DATA -- Self Auras (stances / forms / self-buffs)
-------------------------------------------------------------------------------
local AURAS = {
	{
		key = "symbiotic",
		class = "DRUID",
		name = "Symbiotic Relationship",
		castSpell = 474750,
		buffIDs = { 474754 },
		requireGroup = true,
	},
	{
		key = "battle_stance",
		class = "WARRIOR",
		name = "Battle Stance",
		castSpell = 386164,
		buffIDs = { 386164 },
		specs = { 71 },
	},
	{
		key = "berserk_stance",
		class = "WARRIOR",
		name = "Berserker Stance",
		castSpell = 386196,
		buffIDs = { 386196 },
		specs = { 72 },
	},
	{
		key = "def_stance",
		class = "WARRIOR",
		name = "Defensive Stance",
		castSpell = 386208,
		buffIDs = { 386208 },
		specs = { 73 },
	},
	{
		key = "shadowform",
		class = "PRIEST",
		name = "Shadowform",
		castSpell = 232698,
		buffIDs = { 232698, 194249 },
		specs = { 258 },
	},
	{
		key = "devo_aura",
		class = "PALADIN",
		name = "Devotion Aura",
		castSpell = 465,
		buffIDs = { 465, 32223, 317920 },
		noPvP = true,
	},
}

-- WoW Forever self buffs: each entry has lines of ranks (weakest first), and
-- any rank of any line satisfies it. The click casts the highest known rank of
-- the line last seen up, else of the last known line (lines are ordered so the
-- last is the usual pick). also: other spells that count as up for the line
-- of the same index (the Greater Blessings). own: only the player's own cast
-- counts (another paladin's aura or hunter's pack aspect is not yours).
-- label: a locale key for buffs whose lines have different names.
if E.Forever then
	AURAS = {
		{ key = "thorns", class = "DRUID", castSpell = 467, lines = { { 467, 782, 1075, 8914, 9756, 9910 } } },
		{
			key = "aspect",
			class = "HUNTER",
			castSpell = 13165,
			label = "Aspect",
			own = true,
			lines = {
				{ 34074, 415423 },
				{ 469145 },
				{ 13159 },
				{ 5118 },
				{ 13163 },
				{ 13161, 1299445, 1299446, 1299447 },
				{ 20043, 20190 },
				{ 13165, 14318, 14319, 14320, 14321, 14322, 25296 },
			},
		},
		{
			key = "trueshot",
			class = "HUNTER",
			castSpell = 19506,
			lines = { { 1299346, 1299348, 19506, 20905, 20906 } },
		},
		{
			key = "blessing",
			class = "PALADIN",
			castSpell = 19740,
			label = "Blessing",
			lines = {
				{ 19742, 19850, 19852, 19853, 19854, 25290 },
				{ 20217 },
				{ 19740, 19834, 19835, 19836, 19837, 19838, 25291 },
			},
			also = { { 25894, 25918 }, { 25898, 1213408 }, { 25782, 25916 } },
		},
		{
			key = "paladin_aura",
			class = "PALADIN",
			castSpell = 465,
			label = "Aura",
			own = true,
			lines = {
				{ 19891, 19899, 19900 },
				{ 19888, 19897, 19898 },
				{ 19876, 19895, 19896 },
				{ 19746 },
				{ 7294, 10298, 10299, 10300, 10301 },
				{ 465, 10290, 643, 10291, 1032, 10292, 10293 },
			},
		},
		{ key = "rfury", class = "PALADIN", castSpell = 25780, lines = { { 25780 } } },
		{
			key = "inner_fire",
			class = "PRIEST",
			castSpell = 588,
			lines = { { 588, 7128, 602, 1006, 10951, 10952 } },
		},
		{ key = "shadowform", class = "PRIEST", castSpell = 15473, lines = { { 15473 } } },
		{
			key = "shaman_shield",
			class = "SHAMAN",
			castSpell = 324,
			label = "Shield",
			lines = { { 324, 325, 905, 945, 8134, 10431, 10432 }, { 408510 } },
		},
		{
			key = "demon_armor",
			class = "WARLOCK",
			castSpell = 687,
			lines = { { 687, 696, 706, 1086, 11733, 11734, 11735 } },
		},
		{
			key = "mage_armor",
			class = "MAGE",
			castSpell = 6117,
			label = "Armor",
			lines = {
				{ 168, 7300, 7301 }, -- Frost Armor
				{ 7302, 7320, 10219, 10220 }, -- Ice Armor
				{ 6117, 22782, 22783 }, -- Mage Armor
			},
		},
	}
end

-- Shared with the options, which list the Forever buffs from here
module.AURAS = AURAS

-------------------------------------------------------------------------------
--  SPELL DATA -- Class Specials (poisons / rites / imbues / shields)
-------------------------------------------------------------------------------
local ROGUE_POISONS = {
	{ key = "deadly", name = "Deadly Poison", castSpell = 2823, cat = "lethal" },
	{ key = "amplifying", name = "Amplifying Poison", castSpell = 381664, cat = "lethal" },
	{ key = "instant", name = "Instant Poison", castSpell = 315584, cat = "lethal" },
	{ key = "wound", name = "Wound Poison", castSpell = 8679, cat = "lethal" },
	{ key = "numbing", name = "Numbing Poison", castSpell = 5761, cat = "nonlethal" },
	{ key = "atrophic", name = "Atrophic Poison", castSpell = 381637, cat = "nonlethal" },
	{ key = "crippling", name = "Crippling Poison", castSpell = 3408, cat = "nonlethal" },
}

local PALADIN_RITES = {
	{ key = "rite_adj", name = "Rite of Adjuration", castSpell = 433583, buffIDs = { 433583 } },
	{ key = "rite_sanc", name = "Rite of Sanctification", castSpell = 433568, buffIDs = { 433568 } },
}

local SHAMAN_IMBUES = {
	{ key = "flametongue", name = "Flametongue Weapon", castSpell = 318038, buffIDs = { 319778 } },
	{ key = "windfury", name = "Windfury Weapon", castSpell = 33757, buffIDs = { 319773 } },
	{ key = "earthliving", name = "Earthliving Weapon", castSpell = 382021, buffIDs = { 382021, 382022 } },
	{
		key = "tidecaller",
		name = "Tidecaller's Guard",
		castSpell = 457481,
		buffIDs = { 457496, 457481 },
		requireShield = true,
	},
	{
		key = "tstrike",
		name = "Thunderstrike Ward",
		castSpell = 462757,
		buffIDs = { 462757, 462742 },
		requireShield = true,
	},
}

local function ShamanShieldCastSpell()
	local specID = GetSpecID()
	return (specID == 264) and 52127 or 192106
end

local SHAMAN_SHIELDS = {
	{
		key = "shield_basic",
		name = "Shield",
		castSpellFn = ShamanShieldCastSpell,
		buffIDs = { 974, 192106, 52127, 383648 },
	},
}

-------------------------------------------------------------------------------
--  SPELL DATA -- Bag/Equip Consumables (Midnight)
-------------------------------------------------------------------------------
local WEAPON_ENCHANT_ITEMS = {
	{ itemID = 237367, key = "refulgent_weightstone", weaponType = "MELEE" },
	{ itemID = 237369, key = "refulgent_weightstone", weaponType = "MELEE" },
	{ itemID = 237370, key = "refulgent_whetstone", weaponType = "MELEE" },
	{ itemID = 237371, key = "refulgent_whetstone", weaponType = "MELEE" },
	{ itemID = 257749, key = "laced_zoomshots", weaponType = "RANGED" },
	{ itemID = 257750, key = "laced_zoomshots", weaponType = "RANGED" },
	{ itemID = 257751, key = "weighted_boomshots", weaponType = "RANGED" },
	{ itemID = 257752, key = "weighted_boomshots", weaponType = "RANGED" },
	{ itemID = 243733, key = "thalassian_phoenix_oil", weaponType = "NEUTRAL" },
	{ itemID = 243734, key = "thalassian_phoenix_oil", weaponType = "NEUTRAL" },
	{ itemID = 243735, key = "oil_of_dawn", weaponType = "NEUTRAL" },
	{ itemID = 243736, key = "oil_of_dawn", weaponType = "NEUTRAL" },
	{ itemID = 243737, key = "smugglers_enchanted_edge", weaponType = "NEUTRAL" },
	{ itemID = 243738, key = "smugglers_enchanted_edge", weaponType = "NEUTRAL" },
}

local FLASK_ITEMS = {
	{
		key = "blood_knights",
		buffID = 1235110,
		name = "Flask of the Blood Knights",
		items = { 241324, 241325, 245931, 245930 },
	},
	{
		key = "magisters",
		buffID = 1235108,
		name = "Flask of the Magisters",
		items = { 241322, 241323, 245933, 245932 },
	},
	{
		key = "shattered_sun",
		buffID = 1235111,
		name = "Flask of the Shattered Sun",
		items = { 241326, 241327, 245929, 245928 },
	},
	{
		key = "thalassian_resistance",
		buffID = 1235057,
		name = "Flask of Thalassian Resistance",
		items = { 241320, 241321, 245926, 245927 },
	},
	{ key = "thalassian_horror", buffID = 1239355, name = "Vicious Thalassian Flask of Honor", items = { 241334 } },
}
local FLASK_BUFF_ID_SET = {}
for _, f in ipairs(FLASK_ITEMS) do
	FLASK_BUFF_ID_SET[f.buffID] = true
end

local FOOD_ITEMS = {
	{ key = "royal_roast", itemID = 242275, name = "Royal Roast" },
	{ key = "impossibly_royal_roast", itemID = 255847, name = "Impossibly Royal Roast" },
	{ key = "flora_frenzy", itemID = 255848, name = "Flora Frenzy" },
	{ key = "champions_bento", itemID = 242274, name = "Champion's Bento" },
	{ key = "warped_wise_wings", itemID = 242285, name = "Warped Wise Wings" },
	{ key = "void_kissed_fish_rolls", itemID = 242284, name = "Void-Kissed Fish Rolls" },
	{ key = "sun_seared_lumifin", itemID = 242283, name = "Sun-Seared Lumifin" },
	{ key = "null_and_void_plate", itemID = 242282, name = "Null and Void Plate" },
	{ key = "glitter_skewers", itemID = 242281, name = "Glitter Skewers" },
	{ key = "fel_kissed_filet", itemID = 242286, name = "Fel-Kissed Filet" },
	{ key = "buttered_root_crab", itemID = 242280, name = "Buttered Root Crab" },
	{ key = "arcano_cutlets", itemID = 242287, name = "Arcano Cutlets" },
	{ key = "tasty_smoked_tetra", itemID = 242278, name = "Tasty Smoked Tetra" },
	{ key = "crimson_calamari", itemID = 242277, name = "Crimson Calamari" },
	{ key = "braised_blood_hunter", itemID = 242276, name = "Braised Blood Hunter" },
	{ key = "harandar_celebration", itemID = 255846, name = "Harandar Celebration" },
	{ key = "silvermoon_parade", itemID = 255845, name = "Silvermoon Parade" },
	{ key = "queldorei_medley", itemID = 242272, name = "Quel'dorei Medley" },
	{ key = "blooming_feast", itemID = 242273, name = "Blooming Feast" },
	{ key = "sunwell_delight", itemID = 242293, name = "Sunwell Delight" },
	{ key = "hearthflame_supper", itemID = 242295, name = "Hearthflame Supper" },
	{ key = "fried_bloomtail", itemID = 242291, name = "Fried Bloomtail" },
	{ key = "felberry_figs", itemID = 242294, name = "Felberry Figs" },
	{ key = "eversong_pudding", itemID = 242292, name = "Eversong Pudding" },
	{ key = "bloodthistle_wrapped_cutlets", itemID = 242296, name = "Bloodthistle-wrapped Cutlets" },
	{ key = "wise_tails", itemID = 242290, name = "Wise Tails" },
	{ key = "twilight_anglers_medley", itemID = 242288, name = "Twilight Angler's Medley" },
	{ key = "spellfire_filet", itemID = 242289, name = "Spellfire Filet" },
	{ key = "spiced_biscuits", itemID = 242304, name = "Spiced Biscuits" },
	{ key = "silvermoon_standard", itemID = 242305, name = "Silvermoon Standard" },
	{ key = "quick_sandwich", itemID = 242307, name = "Quick Sandwich" },
	{ key = "portable_snack", itemID = 242308, name = "Portable Snack" },
	{ key = "mana_infused_stew", itemID = 242303, name = "Mana-Infused Stew" },
	{ key = "foragers_medley", itemID = 242306, name = "Forager's Medley" },
	{ key = "farstrider_rations", itemID = 242309, name = "Farstrider Rations" },
	{ key = "bloom_skewers", itemID = 242302, name = "Bloom Skewers" },
	{ key = "feast_of_knowledge", itemID = 275266, name = "Feast of Knowledge" },
	-- Hearty Food Items
	{ key = "hearty_royal_roast", itemID = 242747, name = "Hearty Royal Roast" },
	{ key = "hearty_impossibly_royal_roast", itemID = 268679, name = "Hearty Impossibly Royal Roast" },
	{ key = "hearty_flora_frenzy", itemID = 268680, name = "Hearty Flora Frenzy" },
	{ key = "hearty_champions_bento", itemID = 242746, name = "Hearty Champion's Bento" },
	{ key = "hearty_warped_wise_wings", itemID = 242757, name = "Hearty Warped Wise Wings" },
	{ key = "hearty_void_kissed_fish_rolls", itemID = 242756, name = "Hearty Void-Kissed Fish Rolls" },
	{ key = "hearty_sun_seared_lumifin", itemID = 242755, name = "Hearty Sun-Seared Lumifin" },
	{ key = "hearty_null_and_void_plate", itemID = 242754, name = "Hearty Null and Void Plate" },
	{ key = "hearty_glitter_skewers", itemID = 242753, name = "Hearty Glitter Skewers" },
	{ key = "hearty_fel_kissed_filet", itemID = 242758, name = "Hearty Fel-Kissed Filet" },
	{ key = "hearty_buttered_root_crab", itemID = 242752, name = "Hearty Buttered Root Crab" },
	{ key = "hearty_arcano_cutlets", itemID = 242759, name = "Hearty Arcano Cutlets" },
	{ key = "hearty_tasty_smoked_tetra", itemID = 242750, name = "Hearty Tasty Smoked Tetra" },
	{ key = "hearty_crimson_calamari", itemID = 242749, name = "Hearty Crimson Calamari" },
	{ key = "hearty_braised_blood_hunter", itemID = 242748, name = "Hearty Braised Blood Hunter" },
	{ key = "hearty_harandar_celebration", itemID = 266996, name = "Hearty Harandar Celebration" },
	{ key = "hearty_silvermoon_parade", itemID = 266985, name = "Hearty Silvermoon Parade" },
	{ key = "hearty_queldorei_medley", itemID = 242744, name = "Hearty Quel'dorei Medley" },
	{ key = "hearty_blooming_feast", itemID = 242745, name = "Hearty Blooming Feast" },
	{ key = "hearty_sunwell_delight", itemID = 242765, name = "Hearty Sunwell Delight" },
	{ key = "hearty_hearthflame_supper", itemID = 242767, name = "Hearty Hearthflame Supper" },
	{ key = "hearty_fried_bloomtail", itemID = 242763, name = "Hearty Fried Bloomtail" },
	{ key = "hearty_felberry_figs", itemID = 242766, name = "Hearty Felberry Figs" },
	{ key = "hearty_eversong_pudding", itemID = 242764, name = "Hearty Eversong Pudding" },
	{ key = "hearty_bloodthistle_wrapped_cutlets", itemID = 242768, name = "Hearty Bloodthistle-Wrapped Cutlets" },
	{ key = "hearty_wise_tails", itemID = 242762, name = "Hearty Wise Tails" },
	{ key = "hearty_twilight_anglers_medley", itemID = 242760, name = "Hearty Twilight Angler's Medley" },
	{ key = "hearty_spellfire_filet", itemID = 242761, name = "Hearty Spellfire Filet" },
	{ key = "hearty_spiced_biscuits", itemID = 242771, name = "Hearty Spiced Biscuits" },
	{ key = "hearty_silvermoon_standard", itemID = 242772, name = "Hearty Silvermoon Standard" },
	{ key = "hearty_quick_sandwich", itemID = 242774, name = "Hearty Quick Sandwich" },
	{ key = "hearty_portable_snack", itemID = 242775, name = "Hearty Portable Snack" },
	{ key = "hearty_mana_infused_stew", itemID = 242770, name = "Hearty Mana-Infused Stew" },
	{ key = "hearty_foragers_medley", itemID = 242773, name = "Hearty Forager's Medley" },
	{ key = "hearty_farstrider_rations", itemID = 242776, name = "Hearty Farstrider Rations" },
	{ key = "hearty_bloom_skewers", itemID = 242769, name = "Hearty Bloom Skewers" },
	{ key = "hearty_feast_of_knowledge", itemID = 275269, name = "Hearty Feast of Knowledge" },
}

-- Augment runes of the current expansion: Tidesworn (12.1), Void-Touched (12.0).
-- Older runes (Ethereal, Soulgorged, Crystallization, Draconic, Veiled) count as missing.
local RUNE_BUFF_IDS = { 1295329, 1264426 }
local RUNE_ITEMS = { 259085, 243191 }

-- Shared with the Raid Buff Check (RaidCheck.lua)
module.RAID_BUFFS = RAID_BUFFS
module.FLASK_BUFF_ID_SET = FLASK_BUFF_ID_SET
module.RUNE_BUFF_IDS = RUNE_BUFF_IDS

local WEAPON_ENCHANT_SLOTS = {
	{ slot = 16, key = "mh", label = L["Main Hand"] },
	{ slot = 17, key = "oh", label = L["Off Hand"] },
}

-------------------------------------------------------------------------------
--  Aura reading helpers
-------------------------------------------------------------------------------
-- Single-id variants, so a check for one spell needs no wrapper table on every refresh
local function PlayerHasAura(id)
	local ok, result = pcall(C_UnitAuras_GetPlayerAuraBySpellID, id)
	return ok and result ~= nil
end

local function PlayerHasAuraByID(ids)
	for _, id in ipairs(ids) do
		if PlayerHasAura(id) then
			return true
		end
	end
	return false
end

-- Only an aura the player cast, a secret source counts as own
local function PlayerHasOwnAuraByID(ids)
	for _, id in ipairs(ids) do
		local ok, result = pcall(C_UnitAuras_GetPlayerAuraBySpellID, id)
		if ok and result then
			local own = result.isFromPlayerOrPlayerPet
			if own == nil or E:IsSecretValue(own) or own then
				return true
			end
		end
	end
	return false
end

-- The highest rank of a list the player knows (WoW Forever)
local function HighestKnown(list)
	if not list then
		return
	end
	for i = #list, 1, -1 do
		if C_SpellBook_IsSpellKnown(list[i]) then
			return list[i]
		end
	end
end

-- nil: aura not found, otherwise whether it counts (a buff about to run out does not)
local function PlayerAuraWithDuration(id, showUnder)
	local ok, result = pcall(C_UnitAuras_GetPlayerAuraBySpellID, id)
	if not ok or result == nil then
		return nil
	end

	local dur, exp = result.duration, result.expirationTime
	if
		dur
		and exp
		and not E:IsSecretValue(dur)
		and not E:IsSecretValue(exp)
		and IsUnderDuration(dur, exp, showUnder)
	then
		return false
	end
	return true
end

local function PlayerHasAuraByIDWithDuration(ids, showUnder)
	for _, id in ipairs(ids) do
		local counts = PlayerAuraWithDuration(id, showUnder)
		if counts ~= nil then
			return counts
		end
	end
	return false
end

local function UnitHasAuraByID(unit, ids)
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras_GetAuraDataByIndex, unit, i, "HELPFUL")
		if not ok or not aura then
			break
		end
		local spellId = aura.spellId
		if spellId ~= nil and not E:IsSecretValue(spellId) then
			for _, id in ipairs(ids) do
				if spellId == id then
					return true
				end
			end
		end
	end
	return false
end

local function PlayerHasBuffByIcon(iconID, showUnder)
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras_GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok then
			return true
		end
		if not aura then
			break
		end
		local ic = aura.icon
		if ic ~= nil and not E:IsSecretValue(ic) and ic == iconID then
			local dur, exp = aura.duration, aura.expirationTime
			if
				dur
				and exp
				and not E:IsSecretValue(dur)
				and not E:IsSecretValue(exp)
				and IsUnderDuration(dur, exp, showUnder)
			then
				return false
			end
			return true
		end
	end
	return false
end

local function UnitBenefits(unit, benefit)
	if not benefit then
		return true
	end
	local classSet = BUFF_BENEFICIARIES[benefit]
	if not classSet then
		return true
	end
	local _, class = UnitClass(unit)
	if class == nil or E:IsSecretValue(class) then
		return false
	end
	return classSet[class] == true
end

local function SafeUnitInRange(unit)
	local inRange = UnitInRange(unit)
	if E:IsSecretValue(inRange) then
		return true
	end
	return inRange == true
end

local function SafeUnitIsNotDead(unit)
	local dead = UnitIsDeadOrGhost(unit)
	if E:IsSecretValue(dead) then
		return true
	end
	return dead ~= true
end

-- Also returns the first unit without the buff (the click's target on WoW
-- Forever, where the buffs are single target)
-- Shared with the Raid Buff Overview (RaidOverview.lua)
module.Known = Known
module.Tex = Tex
module.SpellName = SpellName
module.UnitBenefits = UnitBenefits
module.SafeUnitInRange = SafeUnitInRange
-- Shared with Custom.lua and Forever.lua
module.ShortLabel = ShortLabel
module.HighestKnown = HighestKnown
module.PlayerHasAuraByID = PlayerHasAuraByID

local function CountGroupBuffCoverage(buffIDs, benefit)
	local have, total, first = 0, 0, nil
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			local unit = "raid" .. i
			if
				UnitExists(unit)
				and SafeUnitIsNotDead(unit)
				and SafeUnitInRange(unit)
				and UnitBenefits(unit, benefit)
			then
				total = total + 1
				if UnitHasAuraByID(unit, buffIDs) then
					have = have + 1
				elseif not first then
					first = unit
				end
			end
		end
	elseif IsInGroup() then
		if UnitBenefits("player", benefit) then
			total = total + 1
			if PlayerHasAuraByID(buffIDs) then
				have = have + 1
			else
				first = "player"
			end
		end
		for i = 1, GetNumSubgroupMembers() do
			local unit = "party" .. i
			if
				UnitExists(unit)
				and SafeUnitIsNotDead(unit)
				and SafeUnitInRange(unit)
				and UnitBenefits(unit, benefit)
			then
				total = total + 1
				if UnitHasAuraByID(unit, buffIDs) then
					have = have + 1
				elseif not first then
					first = unit
				end
			end
		end
	else
		total = 1
		if PlayerHasAuraByID(buffIDs) then
			have = 1
		else
			first = "player"
		end
	end
	return have, total, first
end

-- Classes of the other players in the group who are in range, so a buff they
-- provide only counts while one of them could actually cast it on the player
local groupClasses = {}
local function AddGroupClass(unit)
	if UnitExists(unit) and UnitIsPlayer(unit) and SafeUnitIsNotDead(unit) and SafeUnitInRange(unit) then
		local _, class = UnitClass(unit)
		if class ~= nil and not E:IsSecretValue(class) then
			groupClasses[class] = true
		end
	end
end

local function BuildGroupClasses()
	wipe(groupClasses)
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			local unit = "raid" .. i
			if not UnitIsUnit(unit, "player") then
				AddGroupClass(unit)
			end
		end
	elseif IsInGroup() then
		for i = 1, GetNumSubgroupMembers() do
			AddGroupClass("party" .. i)
		end
	end
	return groupClasses
end

-------------------------------------------------------------------------------
--  Weapon enchant / bag helpers
-------------------------------------------------------------------------------
-- Only RANGED vs MELEE is needed: Oils fit any weapon (NEUTRAL), Weightstones/
-- Whetstones are melee-only, Zoomshots/Boomshots are ranged-only. Shields,
-- held-in-off-hand items (tomes, relics) and empty slots return nil -- none
-- of those can take a temporary weapon enchant.
local ENCHANTABLE_EQUIP_LOCS = {
	INVTYPE_WEAPON = "MELEE",
	INVTYPE_2HWEAPON = "MELEE",
	INVTYPE_WEAPONMAINHAND = "MELEE",
	INVTYPE_WEAPONOFFHAND = "MELEE",
	INVTYPE_RANGED = "RANGED",
	INVTYPE_RANGEDRIGHT = "RANGED",
}

local function GetWeaponCategory(slotID)
	local link = GetInventoryItemLink("player", slotID)
	if not link then
		return nil
	end
	local equipLoc = select(4, C_Item_GetItemInfoInstant(link))
	return ENCHANTABLE_EQUIP_LOCS[equipLoc]
end

local function HasShieldEquipped()
	local link = GetInventoryItemLink("player", 17)
	if not link then
		return false
	end
	return select(4, C_Item_GetItemInfoInstant(link)) == "INVTYPE_SHIELD"
end

local _bagCounts = {}
local _bagCountsDirty = true
local function InvalidateBagCounts()
	_bagCountsDirty = true
end
local function RebuildBagCounts()
	wipe(_bagCounts)
	_bagCountsDirty = false
	for bag = 0, 4 do
		local numSlots = C_Container_GetContainerNumSlots(bag) or 0
		for slot = 1, numSlots do
			local info = C_Container_GetContainerItemInfo(bag, slot)
			if info and info.itemID then
				_bagCounts[info.itemID] = (_bagCounts[info.itemID] or 0) + (info.stackCount or 1)
			end
		end
	end
end
local function BagCount(itemID)
	if _bagCountsDirty then
		RebuildBagCounts()
	end
	return _bagCounts[itemID] or 0
end

local function FindFlaskItem(preferredKey, lastUsedItemID)
	if preferredKey == "last_used" then
		if lastUsedItemID and BagCount(lastUsedItemID) > 0 then
			return lastUsedItemID
		end
		for _, f in ipairs(FLASK_ITEMS) do
			for _, id in ipairs(f.items) do
				if BagCount(id) > 0 then
					return id
				end
			end
		end
		return nil
	end
	for _, f in ipairs(FLASK_ITEMS) do
		if f.key == preferredKey then
			for _, id in ipairs(f.items) do
				if BagCount(id) > 0 then
					return id
				end
			end
		end
	end
	return nil
end

local function FindFoodItem(preferredKey, lastUsedItemID)
	if preferredKey ~= "last_used" then
		for _, f in ipairs(FOOD_ITEMS) do
			if f.key == preferredKey and BagCount(f.itemID) > 0 then
				return f.itemID
			end
		end
	elseif lastUsedItemID and BagCount(lastUsedItemID) > 0 then
		return lastUsedItemID
	end
	for _, f in ipairs(FOOD_ITEMS) do
		if BagCount(f.itemID) > 0 then
			return f.itemID
		end
	end
	return nil
end

local function FindWeaponEnchantItem(preferredKey, lastUsedItemID, targetCat)
	if preferredKey == "last_used" then
		if lastUsedItemID and BagCount(lastUsedItemID) > 0 then
			return lastUsedItemID
		end
		for _, we in ipairs(WEAPON_ENCHANT_ITEMS) do
			if (we.weaponType == "NEUTRAL" or we.weaponType == targetCat) and BagCount(we.itemID) > 0 then
				return we.itemID
			end
		end
		return nil
	end
	for _, we in ipairs(WEAPON_ENCHANT_ITEMS) do
		if we.key == preferredKey and BagCount(we.itemID) > 0 then
			return we.itemID
		end
	end
	return nil
end

-------------------------------------------------------------------------------
--  Glow -- pulsing border, ported from Armory/SocketPanel.lua's slot glow
-------------------------------------------------------------------------------
local function CreateIconGlow(btn)
	local glow = CreateFrame("Frame", nil, btn)
	glow:SetAllPoints(btn)
	glow:SetFrameLevel(btn:GetFrameLevel() + 5)

	local top = glow:CreateTexture(nil, "OVERLAY")
	top:SetTexture(E.media.blankTex)
	top:SetHeight(2)
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")

	local bottom = glow:CreateTexture(nil, "OVERLAY")
	bottom:SetTexture(E.media.blankTex)
	bottom:SetHeight(2)
	bottom:SetPoint("BOTTOMLEFT")
	bottom:SetPoint("BOTTOMRIGHT")

	local left = glow:CreateTexture(nil, "OVERLAY")
	left:SetTexture(E.media.blankTex)
	left:SetWidth(2)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")

	local right = glow:CreateTexture(nil, "OVERLAY")
	right:SetTexture(E.media.blankTex)
	right:SetWidth(2)
	right:SetPoint("TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT")

	glow.textures = { top, bottom, left, right }

	local anim = glow:CreateAnimationGroup()
	anim:SetLooping("BOUNCE")
	local alpha = anim:CreateAnimation("Alpha")
	alpha:SetFromAlpha(0.2)
	alpha:SetToAlpha(1)
	alpha:SetDuration(0.6)
	alpha:SetSmoothing("IN_OUT")
	glow.anim = anim

	btn.glow = glow
	return glow
end

local function ApplyGlow(btn)
	local db = module.db
	if not db.glowEnable then
		if btn.glow then
			btn.glow:Hide()
		end
		return
	end

	local glow = btn.glow or CreateIconGlow(btn)
	local c = db.glowColor or { r = 1, g = 0.82, b = 0 }
	for _, tex in ipairs(glow.textures) do
		tex:SetVertexColor(c.r, c.g, c.b, 1)
	end
	glow:Show()
	if not glow.anim:IsPlaying() then
		glow.anim:Play()
	end
end

local function RemoveGlow(btn)
	if btn.glow then
		btn.glow.anim:Stop()
		btn.glow:Hide()
	end
end

-------------------------------------------------------------------------------
--  Icon pool -- SecureActionButton based, click-to-cast
-------------------------------------------------------------------------------
local ICON_SIZE = 36
local iconAnchor
local iconPool = {}
local activeIcons = {}

local function GetOrCreateIcon(index)
	if iconPool[index] then
		return iconPool[index]
	end

	local btn = CreateFrame("Button", "MER_BuffReminderIcon" .. index, iconAnchor, "SecureActionButtonTemplate")
	btn:SetSize(ICON_SIZE, ICON_SIZE)
	btn:RegisterForClicks("LeftButtonDown", "LeftButtonUp", "MiddleButtonUp")
	btn:SetFrameStrata(module.db.frameStrata or "MEDIUM")
	btn:Hide()

	local icon = btn:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	btn._icon = icon
	S:CreateBG(icon)

	local text = btn:CreateFontString(nil, "OVERLAY")
	text:SetPoint("TOP", btn, "BOTTOM", 0, -2)
	text:FontTemplate(nil, module.db.textSize or 11, module.db.textOutline)
	btn._text = text

	local count = btn:CreateFontString(nil, "OVERLAY")
	count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
	count:FontTemplate(nil, 10, "OUTLINE")
	btn._count = count

	btn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		if self._tooltipSpell then
			GameTooltip:SetSpellByID(self._tooltipSpell)
		elseif self._tooltipItem then
			GameTooltip:SetItemByID(self._tooltipItem)
		elseif self._tooltipText or self._label then
			GameTooltip:SetText(self._tooltipText or self._label)
		end
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	btn:HookScript("PostClick", function(self, button)
		if button == "MiddleButton" and self._dismissKey then
			module._dismissedUntilLoad[self._dismissKey] = true
			module:RequestRefresh()
		end
	end)

	iconPool[index] = btn
	return btn
end

-- unit: the cast's target, nil casts as a plain spell button does
local function SetIconSpell(btn, spellID, texture, unit)
	if not InCombatLockdown() then
		btn:SetAttribute("type", "spell")
		btn:SetAttribute("spell", spellID)
		btn:SetAttribute("item", nil)
		btn:SetAttribute("macrotext", nil)
		btn:SetAttribute("unit", unit)
	end
	btn._icon:SetTexture(texture or Tex(spellID) or 134400)
	btn._tooltipSpell = spellID
	btn._tooltipItem = nil
end

local function SetIconItem(btn, itemID, texture)
	if not InCombatLockdown() then
		btn:SetAttribute("type", "item")
		btn:SetAttribute("item", "item:" .. itemID)
		btn:SetAttribute("spell", nil)
		btn:SetAttribute("macrotext", nil)
		btn:SetAttribute("unit", nil)
	end
	btn._icon:SetTexture(texture or C_Item_GetItemIconByID(itemID) or 134400)
	btn._tooltipSpell = nil
	btn._tooltipItem = itemID
end

local function SetIconMacro(btn, macrotext, texture)
	if not InCombatLockdown() then
		btn:SetAttribute("type", "macro")
		btn:SetAttribute("macrotext", macrotext)
		btn:SetAttribute("spell", nil)
		btn:SetAttribute("item", nil)
		btn:SetAttribute("unit", nil)
	end
	btn._icon:SetTexture(texture or 134400)
	btn._tooltipSpell = nil
	btn._tooltipItem = nil
end

-- Display-only: no click action. Used for the test-preview row so it can
-- never accidentally cast a spell or consume a real item.
local function SetIconTexture(btn, texture)
	if not InCombatLockdown() then
		btn:SetAttribute("type", nil)
		btn:SetAttribute("spell", nil)
		btn:SetAttribute("item", nil)
		btn:SetAttribute("macrotext", nil)
		btn:SetAttribute("unit", nil)
	end
	btn._icon:SetTexture(texture or 134400)
	btn._tooltipSpell = nil
	btn._tooltipItem = nil
end

-- Info-only icons (a groupmate's buff, a talent) have nothing to click: left
-- and right clicks go through to the world, the middle-click dismiss stays.
-- Click routing is blocked in combat, Refresh never runs there.
local function SetClickThrough(btn, on)
	on = on or false
	if btn._clickThrough == on or InCombatLockdown() then
		return
	end
	btn._clickThrough = on
	if on then
		btn:SetPassThroughButtons("LeftButton", "RightButton")
	else
		btn:SetPassThroughButtons()
	end
end

-------------------------------------------------------------------------------
--  Missing-entry collection
-------------------------------------------------------------------------------
local entryPool = {}
local entriesInUse = 0
local function AcquireEntry()
	entriesInUse = entriesInUse + 1
	local e = entryPool[entriesInUse]
	if not e then
		e = {}
		entryPool[entriesInUse] = e
	end
	e.mode, e.spellID, e.itemID, e.macro, e.texture, e.label = nil, nil, nil, nil, nil, nil
	e.dismissKey, e.bagCount, e.desaturated = nil, nil, false
	e.tooltipSpell, e.clickThrough, e.unit = nil, nil, nil
	e.tooltipItem, e.tooltipText, e.silent = nil, nil, nil
	return e
end
module.AcquireEntry = AcquireEntry

local function CollectRaidBuffs(missing, playerClass, db)
	local rb = db.raidBuffs
	if not rb.enable then
		return
	end
	if InPvPInstance() then
		return
	end

	-- Only scanned when asked for and grouped, the default stays a plain loop
	local classes = rb.fromGroup and (IsInGroup() or IsInRaid()) and BuildGroupClasses()
	for _, buff in ipairs(RAID_BUFFS) do
		if rb.enabled[buff.key] then
			-- WoW Forever casts the highest known rank, Retail the one spell
			local castSpell = buff.single and HighestKnown(buff.single) or buff.castSpell
			if buff.class == playerClass and Known(castSpell) then
				local groupHave, groupTotal, firstMissing = CountGroupBuffCoverage(buff.buffIDs, buff.benefit)
				if groupTotal > 0 and groupHave < groupTotal then
					local e = AcquireEntry()
					e.mode = "spell"
					e.spellID = castSpell
					-- Single target on Forever: aimed at whoever lacks it
					if buff.single and not buff.selfCast then
						e.unit = firstMissing
					end
					e.label = ShortLabel(SpellName(buff.castSpell, buff.name))
					e.dismissKey = "raidbuff:" .. buff.key
					missing[#missing + 1] = e
				end
			elseif
				classes
				and not buff.talent
				and classes[buff.class]
				and UnitBenefits("player", buff.benefit)
				and not PlayerHasAuraByID(buff.buffIDs)
			then
				-- A groupmate's buff: shown to be read, only they can cast it
				local e = AcquireEntry()
				e.mode = "texture"
				e.texture = Tex(buff.castSpell)
				e.tooltipSpell = buff.castSpell
				e.clickThrough = true
				e.label = ShortLabel(SpellName(buff.castSpell, buff.name))
				e.dismissKey = "raidbuff:" .. buff.key
				missing[#missing + 1] = e
			end
		end
	end
end

-- WoW Forever self buffs (AURAS entries with lines): the index of the line
-- that is up, nil while none is
local function RankedAuraLineUp(aura)
	local has = aura.own and PlayerHasOwnAuraByID or PlayerHasAuraByID
	for i, line in ipairs(aura.lines) do
		if has(line) or (aura.also and aura.also[i] and PlayerHasAuraByID(aura.also[i])) then
			return i
		end
	end
end

-- The line last seen up per buff, for the session: the click recasts what the
-- player used last (Blessing of Wisdom for a healer, not Might)
local lastRankedLine = {}

local function CollectRankedAura(missing, aura)
	local up = RankedAuraLineUp(aura)
	if up then
		lastRankedLine[aura.key] = up
		return
	end

	local last = lastRankedLine[aura.key]
	local spellID = last and HighestKnown(aura.lines[last])
	if not spellID then
		for i = #aura.lines, 1, -1 do
			spellID = HighestKnown(aura.lines[i])
			if spellID then
				break
			end
		end
	end
	if not spellID then
		return
	end

	local e = AcquireEntry()
	e.mode = "spell"
	e.spellID = spellID
	e.label = aura.label and L[aura.label] or ShortLabel(SpellName(spellID))
	e.dismissKey = "aura:" .. aura.key
	missing[#missing + 1] = e
end

local function CollectAuras(missing, playerClass, specID, db)
	local au = db.auras
	if not au.enable then
		return
	end
	for _, aura in ipairs(AURAS) do
		if aura.lines then
			if au.enabled[aura.key] and aura.class == playerClass then
				CollectRankedAura(missing, aura)
			end
		elseif
			au.enabled[aura.key]
			and aura.class == playerClass
			and Known(aura.castSpell)
			and not (aura.noPvP and InPvPInstance())
		then
			local specOk = true
			if aura.specs then
				specOk = false
				for _, s in ipairs(aura.specs) do
					if s == specID then
						specOk = true
						break
					end
				end
			end
			if specOk and aura.requireGroup and not (IsInGroup() or IsInRaid()) then
				specOk = false
			end
			if specOk and not PlayerHasAuraByID(aura.buffIDs) then
				local e = AcquireEntry()
				e.mode = "spell"
				e.spellID = aura.castSpell
				e.label = ShortLabel(SpellName(aura.castSpell, aura.name))
				e.dismissKey = "aura:" .. aura.key
				missing[#missing + 1] = e
			end
		end
	end
end

local function CollectClassSpecials(missing, playerClass, co)
	if playerClass == "ROGUE" then
		local haveLethal, haveNonLethal = false, false
		for _, p in ipairs(ROGUE_POISONS) do
			if PlayerHasAura(p.castSpell) then
				if p.cat == "lethal" then
					haveLethal = true
				else
					haveNonLethal = true
				end
			end
		end
		for _, p in ipairs(ROGUE_POISONS) do
			local already = (p.cat == "lethal" and haveLethal) or (p.cat == "nonlethal" and haveNonLethal)
			if co.enabled[p.key] and Known(p.castSpell) and not already and not PlayerHasAura(p.castSpell) then
				local e = AcquireEntry()
				e.mode = "spell"
				e.spellID = p.castSpell
				e.label = ShortLabel(SpellName(p.castSpell, p.name))
				e.dismissKey = "consumable:" .. p.key
				missing[#missing + 1] = e
			end
		end
	elseif playerClass == "PALADIN" then
		for _, r in ipairs(PALADIN_RITES) do
			if co.enabled[r.key] and Known(r.castSpell) and not PlayerHasAuraByID(r.buffIDs) then
				local e = AcquireEntry()
				e.mode = "spell"
				e.spellID = r.castSpell
				e.label = ShortLabel(SpellName(r.castSpell, r.name))
				e.dismissKey = "consumable:" .. r.key
				missing[#missing + 1] = e
			end
		end
	elseif playerClass == "SHAMAN" then
		for _, im in ipairs(SHAMAN_IMBUES) do
			if
				co.enabled[im.key]
				and Known(im.castSpell)
				and (not im.requireShield or HasShieldEquipped())
				and not PlayerHasAuraByID(im.buffIDs)
			then
				local e = AcquireEntry()
				e.mode = "spell"
				e.spellID = im.castSpell
				e.label = ShortLabel(SpellName(im.castSpell, im.name))
				e.dismissKey = "consumable:" .. im.key
				missing[#missing + 1] = e
			end
		end
		for _, sh in ipairs(SHAMAN_SHIELDS) do
			if co.enabled[sh.key] and not PlayerHasAuraByID(sh.buffIDs) then
				local spellID = sh.castSpellFn and sh.castSpellFn() or sh.castSpell
				if spellID and Known(spellID) then
					local e = AcquireEntry()
					e.mode = "spell"
					e.spellID = spellID
					e.label = ShortLabel(SpellName(spellID, sh.name))
					e.dismissKey = "consumable:" .. sh.key
					missing[#missing + 1] = e
					break
				end
			end
		end
	end
end

local function CollectConsumables(missing, playerClass, co)
	if not co.enable then
		return
	end

	if co.enabled.flask then
		local missingFlask = true
		for id in pairs(FLASK_BUFF_ID_SET) do
			if PlayerAuraWithDuration(id, module.db.showUnder) then
				missingFlask = false
				break
			end
		end
		if missingFlask then
			local itemID = FindFlaskItem(co.preferredFlask, module.db.lastUsedFlask)
			if itemID and (co.showWithoutItem ~= false or BagCount(itemID) > 0) then
				local e = AcquireEntry()
				e.mode = "item"
				e.itemID = itemID
				e.label = L["Flask"]
				e.bagCount = BagCount(itemID)
				e.desaturated = BagCount(itemID) == 0
				e.dismissKey = "consumable:flask"
				missing[#missing + 1] = e
			end
		end
	end

	if co.enabled.food and not PlayerHasBuffByIcon(136000, module.db.showUnder) then
		local itemID = FindFoodItem(co.preferredFood, module.db.lastUsedFood)
		if itemID and (co.showWithoutItem ~= false or BagCount(itemID) > 0) then
			local e = AcquireEntry()
			e.mode = "item"
			e.itemID = itemID
			e.label = L["Food"]
			e.bagCount = BagCount(itemID)
			e.desaturated = BagCount(itemID) == 0
			e.dismissKey = "consumable:food"
			missing[#missing + 1] = e
		end
	end

	if co.enabled.augment_rune and not PlayerHasAuraByIDWithDuration(RUNE_BUFF_IDS, module.db.showUnder) then
		local itemID
		for _, id in ipairs(RUNE_ITEMS) do
			if BagCount(id) > 0 then
				itemID = id
				break
			end
		end
		itemID = itemID or RUNE_ITEMS[1]
		if co.showWithoutItem ~= false or BagCount(itemID) > 0 then
			local e = AcquireEntry()
			e.mode = "item"
			e.itemID = itemID
			e.label = L["Rune"]
			e.bagCount = BagCount(itemID)
			e.desaturated = BagCount(itemID) == 0
			e.dismissKey = "consumable:augment_rune"
			missing[#missing + 1] = e
		end
	end

	if co.enabled.weapon_enchant then
		local hasMH = C_PaperDollInfo_GetTemporaryEnchantmentInfo(INVSLOT_MAINHAND) ~= nil
		local hasOH = C_PaperDollInfo_GetTemporaryEnchantmentInfo(INVSLOT_OFFHAND) ~= nil
		for _, slotInfo in ipairs(WEAPON_ENCHANT_SLOTS) do
			local cat = GetWeaponCategory(slotInfo.slot)
			if cat then
				-- Plain if/else: "cond and a or b" falls through to b whenever a
				-- is false, so an enchanted off-hand hid the main-hand reminder
				local has
				if slotInfo.slot == 16 then
					has = hasMH
				else
					has = hasOH
				end
				if not has then
					local itemID =
						FindWeaponEnchantItem(co.preferredWeaponEnchant, module.db.lastUsedWeaponEnchant, cat)
					if itemID and (co.showWithoutItem ~= false or BagCount(itemID) > 0) then
						local e = AcquireEntry()
						e.mode = "macro"
						e.macro = "/use item:" .. itemID .. "\n/use " .. slotInfo.slot
						e.texture = C_Item_GetItemIconByID(itemID)
						e.label = slotInfo.label
						e.bagCount = BagCount(itemID)
						e.desaturated = BagCount(itemID) == 0
						e.dismissKey = "consumable:weapon_enchant_" .. slotInfo.key
						missing[#missing + 1] = e
					end
				end
			end
		end
	end
end

-------------------------------------------------------------------------------
--  Talent reminders (Retail): a talent wanted in some instances, and
--  optionally a hint to drop it again everywhere else
-------------------------------------------------------------------------------
-- The current season's instances by instance ID (8th return of
-- GetInstanceInfo, locale-proof), plus arenas and battlegrounds by instance
-- type. Rotated-out instances stay in saved reminders and still match. Keys
-- are strings throughout: AceConfig sorts a multiselect's keys with
-- table.sort, which fails on numbers mixed with "arena"/"pvp".
local TALENT_ZONES = {
	{ key = "3004", name = "The Venomous Abyss", raid = true },
	{ key = "2813", name = "Murder Row" },
	{ key = "2825", name = "Den of Nalorakk" },
	{ key = "2859", name = "The Blinding Vale" },
	{ key = "2923", name = "Voidscar Arena" },
	{ key = "2993", name = "Altar of Fangs" },
	{ key = "2521", name = "Ruby Life Pools" },
	{ key = "1877", name = "Temple of Sethraliss" },
	{ key = "1762", name = "Kings' Rest" },
	{ key = "arena" },
	{ key = "pvp" },
}

local SEASON_ZONE = {}
for _, zone in ipairs(TALENT_ZONES) do
	SEASON_ZONE[zone.key] = zone
end

local function CurrentTalentZone()
	local _, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
	if instanceType == "arena" or instanceType == "pvp" then
		return instanceType
	end
	return instanceID and tostring(instanceID)
end

-- Display name of a zone key, in the client's language
function module:GetTalentZoneName(key)
	if key == "arena" then
		return _G.ARENA
	elseif key == "pvp" then
		return _G.BATTLEGROUND
	end
	local zone = SEASON_ZONE[key]
	local name = GetRealZoneText(tonumber(key))
	if not name or name == "" then
		name = zone and zone.name or tostring(key)
	end
	if zone and zone.raid then
		name = format("%s (%s)", name, _G.RAID)
	end
	return name
end

-- Zone choices for the options: the season list, the instance the player is
-- in right now and every zone the given reminder already holds
function module:GetTalentZoneChoices(reminder)
	local values, order = {}, {}
	local function Add(key)
		if values[key] == nil then
			values[key] = self:GetTalentZoneName(key)
			order[#order + 1] = key
		end
	end

	for _, zone in ipairs(TALENT_ZONES) do
		Add(zone.key)
	end
	if InRealInstancedContent() then
		Add(CurrentTalentZone())
	end
	if reminder and reminder.zones then
		for key, on in pairs(reminder.zones) do
			if on then
				Add(key)
			end
		end
	end
	return values, order
end

-- Talents of the active loadout's class and spec tree (hero talents left out)
function module:GetTalentChoices()
	local values, order = {}, {}
	local configID = C_ClassTalents_GetActiveConfigID and C_ClassTalents_GetActiveConfigID()
	local configInfo = configID and C_Traits.GetConfigInfo(configID)
	local treeID = configInfo and configInfo.treeIDs and configInfo.treeIDs[1]
	local nodes = treeID and C_Traits.GetTreeNodes(treeID)
	if not nodes then
		return values, order
	end

	for _, nodeID in ipairs(nodes) do
		local node = C_Traits.GetNodeInfo(configID, nodeID)
		if node and node.ID ~= 0 and node.isVisible and not node.subTreeID then
			for _, entryID in ipairs(node.entryIDs) do
				local entry = C_Traits.GetEntryInfo(configID, entryID)
				local definition = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
				local spellID = definition and definition.spellID
				local name = spellID and SpellName(spellID)
				if name and values[spellID] == nil then
					values[spellID] = format("|T%s:14:14:0:0:64:64:5:59:5:59|t %s", Tex(spellID) or 134400, name)
					order[#order + 1] = spellID
				end
			end
		end
	end

	sort(order, function(a, b)
		return SpellName(a) < SpellName(b)
	end)
	return values, order
end

local function CollectTalents(missing, playerClass, specID, db)
	local tr = db.talents
	-- Talents can not be changed inside a running key
	if
		E.Forever
		or not tr.enable
		or not specID
		or (C_ChallengeMode_IsChallengeModeActive and C_ChallengeMode_IsChallengeModeActive())
	then
		return
	end

	local zoneKey = CurrentTalentZone()
	local inSeasonZone = SEASON_ZONE[zoneKey] ~= nil
	for _, reminder in ipairs(tr.reminders) do
		local spellID = reminder.spellID
		if spellID and reminder.class == playerClass and reminder.specID == specID then
			local wanted = (reminder.zones and reminder.zones[zoneKey]) == true
			local hasTalent = C_SpellBook_IsSpellKnown(spellID) == true
			local notNeeded = reminder.notNeeded
			local showNotNeeded = notNeeded == "all" or (notNeeded == "season" and inSeasonZone)

			if wanted ~= hasTalent and (wanted or showNotNeeded) then
				local e = AcquireEntry()
				e.mode = "texture"
				e.texture = Tex(spellID)
				e.tooltipSpell = spellID
				e.clickThrough = true
				if wanted then
					e.label = ShortLabel(SpellName(spellID))
					e.dismissKey = "talent:" .. spellID
				else
					e.label = L["Not Needed"]
					e.dismissKey = "talent:" .. spellID .. ":remove"
				end
				missing[#missing + 1] = e
			end
		end
	end
end

-------------------------------------------------------------------------------
--  Sounds
-------------------------------------------------------------------------------
-- Prefix of a dismiss key -> sound switch, every other prefix is a consumable
local SOUND_KEYS = {
	raidbuff = "raidBuffs",
	aura = "auras",
	talent = "talents",
	custom = "custom",
	forever = "forever",
}

local function SoundKey(dismissKey)
	return SOUND_KEYS[dismissKey:match("^(%a+):")] or "consumables"
end

-- My Reminders and the Forever section have their own places to show, the rest
-- shares the module's
local function SoundGroup(soundKey)
	return (soundKey == "custom" or soundKey == "forever") and soundKey or "standard"
end

local _soundPrev, _soundCur, _soundPrimed = {}, {}, {}

---@param collected table [group] = whether it was looked at in this refresh
local function HandleAppearSounds(missing, collected)
	local db = module.db
	wipe(_soundCur)
	-- What was not looked at keeps its state, else it sounds as new when it is back
	for dk in pairs(_soundPrev) do
		if not collected[SoundGroup(SoundKey(dk))] then
			_soundCur[dk] = true
		end
	end

	-- Every current key has to be recorded, a break here made the rest count as new again
	local played = false
	for i = 1, #missing do
		local dk = missing[i].dismissKey
		if dk then
			_soundCur[dk] = true
			local key = SoundKey(dk)
			-- One sound per refresh, a muted category must not swallow it
			local isNew = _soundPrimed[SoundGroup(key)] and not _soundPrev[dk] and not missing[i].silent
			if not played and isNew and db.sound.enable then
				if db.sound[key] then
					PlaySound(db.sound.soundKitID or 8960, "Master")
					played = true
				end
			end
		end
	end
	_soundPrev, _soundCur = _soundCur, _soundPrev
	for group, on in pairs(collected) do
		if on then
			_soundPrimed[group] = true
		end
	end
end

-------------------------------------------------------------------------------
--  Layout & Refresh
-------------------------------------------------------------------------------
local function HideAllIcons()
	for _, btn in pairs(iconPool) do
		RemoveGlow(btn)
		btn._count:SetText("")
		btn:Hide()
	end
	wipe(activeIcons)
end

-- A hidden label takes no room, nor does one whose width can't be read
local function LabelWidth(text)
	local width = text and text:IsShown() and text:GetUnboundedStringWidth() or 0
	return E:IsSecretValue(width) and 0 or width
end

-- A label that would touch its neighbour's is held to its own slot and wraps onto
-- a second line; one with free room beside it stays on one line. pitch is the
-- distance from icon to icon. Returns true when a label was wrapped. Shared with
-- the options preview.
function module.FitRowLabels(row, pitch)
	local wrapped = false
	for i, btn in ipairs(row) do
		local text = btn._text
		local width, fit = LabelWidth(text), false
		if width > pitch then
			local prev, nxt = row[i - 1], row[i + 1]
			fit = (prev and width + LabelWidth(prev._text) > 2 * pitch)
				or (nxt and width + LabelWidth(nxt._text) > 2 * pitch)
				or false
		end

		text:SetWidth(fit and pitch or 0)
		if fit then
			wrapped = true
			text:SetWordWrap(true)
			-- A single long word has no space to wrap at, it breaks inside
			text:SetNonSpaceWrap(not strfind(text:GetText() or "", " ", 1, true))
			text:SetMaxLines(2)
		end
	end
	return wrapped
end

local function LayoutIcons()
	local count = #activeIcons
	if count == 0 then
		return
	end
	local db = module.db
	local spacing = db.iconSpacing or 6
	local sz = floor(ICON_SIZE * (db.scale or 1) + 0.5)
	local totalW = (count * sz) + ((count - 1) * spacing)
	local textH = db.showText and ((db.textSize or 11) + 4) or 0
	local startX = -(totalW / 2) + (sz / 2)

	for i, btn in ipairs(activeIcons) do
		btn:SetSize(sz, sz)
		btn:ClearAllPoints()
		btn:SetPoint("CENTER", iconAnchor, "CENTER", startX + (i - 1) * (sz + spacing), textH / 2)
	end
	module.FitRowLabels(activeIcons, sz + spacing)
	iconAnchor:SetSize(max(totalW, sz), sz + textH)
end

local function ApplyEntry(btn, e)
	if e.mode == "spell" then
		SetIconSpell(btn, e.spellID, e.texture, e.unit)
	elseif e.mode == "item" then
		SetIconItem(btn, e.itemID, e.texture)
	elseif e.mode == "macro" then
		SetIconMacro(btn, e.macro, e.texture)
	else
		SetIconTexture(btn, e.texture)
		btn._tooltipSpell = e.tooltipSpell
		btn._tooltipItem = e.tooltipItem
	end
	btn._tooltipText = e.tooltipText
	SetClickThrough(btn, e.clickThrough)

	btn._label = e.label
	btn._dismissKey = e.dismissKey
	btn._icon:SetDesaturated(e.desaturated or false)

	local db = module.db
	if db.showText then
		btn._text:SetText(e.label or "")
		btn._text:Show()
	else
		btn._text:SetText("")
		btn._text:Hide()
	end

	if db.showBagCount and e.bagCount ~= nil then
		btn._count:SetText(e.bagCount > 0 and e.bagCount or "|cffff3333" .. e.bagCount .. "|r")
	else
		btn._count:SetText("")
	end

	ApplyGlow(btn)
	btn:Show()
end

-------------------------------------------------------------------------------
--  Test preview: a fixed, class-independent row of display-only icons (never
--  bound to a real spell/item, so clicking one can never cast or consume
--  anything) to let the user preview scale/glow/text/layout settings without
--  needing to actually be missing anything in a raid.
-------------------------------------------------------------------------------
local TEST_PREVIEW = {
	{ spellID = 1126, label = "Mark of the Wild" },
	{ spellID = 6673, label = "Battle Shout" },
	{ spellID = 21562, label = "Fortitude" },
	{ spellID = 1459, label = "Intellect" },
	{ spellID = 364342, label = "Bronze" },
	{ spellID = 462854, label = "Skyfury" },
	{ spellID = 2823, label = "Poison" },
	{ itemID = 241324, label = L["Flask"], bagCount = 3 },
	{ itemID = 242275, label = L["Food"], bagCount = 12 },
	{ itemID = 259085, label = L["Rune"], bagCount = 0, desaturated = true },
}

local function BuildTestMissing(missing)
	for _, t in ipairs(TEST_PREVIEW) do
		local e = AcquireEntry()
		e.mode = "texture"
		e.texture = t.spellID and Tex(t.spellID) or C_Item_GetItemIconByID(t.itemID)
		e.label = t.label
		e.bagCount = t.bagCount
		e.desaturated = t.desaturated or false
		missing[#missing + 1] = e
	end
end

-- Shared with the options preview (Options/Widgets/BuffReminderPreview.lua)
-- WoW Forever has none of the Retail-only spells and items above
if E.Forever then
	TEST_PREVIEW = {
		{ spellID = 1126, label = "Mark of the Wild" },
		{ spellID = 6673, label = "Battle Shout" },
		{ spellID = 1243, label = "Fortitude" },
		{ spellID = 1459, label = "Intellect" },
		{ spellID = 14752, label = "Spirit" },
		{ spellID = 6117, label = L["Armor"] },
		{ spellID = 19740, label = L["Blessing"] },
	}
end

module.TestPreview = TEST_PREVIEW
module.CreateIconGlow = CreateIconGlow

function module:ToggleTestMode()
	self.testMode = not self.testMode
	if self._testModeTimer then
		self._testModeTimer:Cancel()
		self._testModeTimer = nil
	end
	if self.testMode then
		self._testModeTimer = C_Timer.NewTimer(20, function()
			self.testMode = false
			self._testModeTimer = nil
			self:RequestRefresh()
		end)
	end
	self:RequestRefresh()
end

-- The next moment a reminder is due that no event tells (a buff about to end, a
-- cooldown that is over). In combat it does nothing, leaving combat refreshes.
local _nextIn, _nextTimer

---@param seconds number
function module:RefreshIn(seconds)
	if not _nextIn or seconds < _nextIn then
		_nextIn = seconds
	end
end

local function ClearNextRefresh()
	_nextIn = nil
	if _nextTimer then
		_nextTimer:Cancel()
		_nextTimer = nil
	end
end

local function ScheduleNextRefresh()
	if _nextIn then
		_nextTimer = C_Timer.NewTimer(_nextIn + 0.1, function()
			_nextTimer = nil
			module:RequestRefresh()
		end)
	end
end

local _refreshMissing = {}
local _collected = {}
function module:Refresh()
	local db = self.db
	if not db or InCombatLockdown() then
		return
	end
	ClearNextRefresh()

	-- Created the first time the module is on, also when it is turned on
	-- later in the options or by a profile switch
	if not iconAnchor then
		if not db.enable then
			return
		end
		self:SetupAnchor()
	end

	-- Turned off in the options or by a profile switch: clear what is shown
	if not db.enable then
		self:SetEventsRegistered(false)
		HideAllIcons()
		iconAnchor:Hide()
		return
	end
	self:SetEventsRegistered(true)

	if self.testMode then
		entriesInUse = 0
		local missing = _refreshMissing
		wipe(missing)
		BuildTestMissing(missing)
		HideAllIcons()
		for i, e in ipairs(missing) do
			local btn = GetOrCreateIcon(i)
			ApplyEntry(btn, e)
			activeIcons[#activeIcons + 1] = btn
		end
		if #activeIcons > 0 then
			LayoutIcons()
			iconAnchor:Show()
		end
		return
	end

	-- UnitOnTaxi also covers a login mid-flight, marking it lets the landing repaint
	local onTaxi = UnitOnTaxi("player")
	if onTaxi and self.onTaxi ~= "air" then
		self:MarkTaxi("air")
	end

	if
		UnitInVehicle("player")
		or onTaxi
		or self.onTaxi == "takeoff"
		or (IsMounted() and IsFlying() and db.hideWhileMounted)
		or UnitIsDeadOrGhost("player")
	then
		HideAllIcons()
		return
	end

	local playerClass = GetPlayerClass()
	local specID = GetSpecID()
	local inInstance = InRealInstancedContent()
	local inPvP = InPvPInstance()

	-- Talent reminders and class specials also cover arenas and battlegrounds,
	-- the rest follows Hide in Open World there. My Reminders and the Forever
	-- section have their own switches for the open world and rested areas.
	local resting = IsResting() and true or false
	local standard = not resting and (inInstance or inPvP or not db.hideInOpenWorld)
	local custom = self:CustomActive(inInstance or inPvP, resting)
	local forever = self:ForeverActive(inInstance or inPvP, resting)
	if not (standard or custom or forever) then
		HideAllIcons()
		return
	end

	entriesInUse = 0
	local missing = _refreshMissing
	wipe(missing)

	if standard and (inInstance or not db.hideInOpenWorld) then
		CollectRaidBuffs(missing, playerClass, db)
		CollectAuras(missing, playerClass, specID, db)
		-- The consumable and class special data is Retail's (Midnight items,
		-- unranked spells), WoW Forever covers its class buffs in AURAS
		if not inPvP and not E.Forever then
			CollectConsumables(missing, playerClass, db.consumables)
		end
	end
	-- Poisons, rites, imbues and shields are the player's own spells, unlike
	-- consumables they count in PvP too
	if standard and not E.Forever and db.consumables.enable then
		CollectClassSpecials(missing, playerClass, db.consumables)
	end
	if standard and (inInstance or inPvP) then
		CollectTalents(missing, playerClass, specID, db)
	end
	if forever then
		self:CollectForever(missing, playerClass, resting)
	end
	if custom then
		self:CollectCustom(missing)
	end
	ScheduleNextRefresh()

	_collected.standard, _collected.custom, _collected.forever = standard, custom, forever
	HandleAppearSounds(missing, _collected)

	HideAllIcons()
	for i, e in ipairs(missing) do
		if not (e.dismissKey and self._dismissedUntilLoad[e.dismissKey]) then
			local btn = GetOrCreateIcon(i)
			ApplyEntry(btn, e)
			activeIcons[#activeIcons + 1] = btn
		end
	end

	if #activeIcons > 0 then
		LayoutIcons()
		iconAnchor:Show()
	else
		iconAnchor:Hide()
	end
end

-- Text size/outline and frame strata are only applied when a pooled icon is
-- first created; re-apply them to the whole pool when those options change.
function module:RestyleIcons()
	for _, btn in pairs(iconPool) do
		btn:SetFrameStrata(module.db.frameStrata or "MEDIUM")
		btn._text:FontTemplate(nil, module.db.textSize or 11, module.db.textOutline)
	end
end

local _refreshQueued = false
function module:RequestRefresh()
	if _refreshQueued or InCombatLockdown() then
		return
	end
	_refreshQueued = true
	E:Delay(0.2, function()
		_refreshQueued = false
		module:Refresh()
	end)
end

-------------------------------------------------------------------------------
--  Lifecycle
-------------------------------------------------------------------------------
module._dismissedUntilLoad = {}

local EVENTS = {
	"UNIT_AURA",
	"PLAYER_EQUIPMENT_CHANGED",
	"BAG_UPDATE",
	"PLAYER_REGEN_ENABLED",
	"PLAYER_REGEN_DISABLED",
	"PLAYER_ENTERING_WORLD",
	"ZONE_CHANGED_NEW_AREA",
	"GROUP_ROSTER_UPDATE",
	"PLAYER_TALENT_UPDATE",
	"SPELLS_CHANGED",
	-- Refresh hides the icons while resting, so entering or leaving a rested area must repaint
	"PLAYER_UPDATE_RESTING",
	-- Taxi flights hide the icons, takeoff and landing
	"PLAYER_CONTROL_LOST",
	"PLAYER_CONTROL_GAINED",
	-- My Reminders: an item that is ready again
	"BAG_UPDATE_COOLDOWN",
}
-- A started key hides the talent reminders
if not E.Forever then
	EVENTS[#EVENTS + 1] = "CHALLENGE_MODE_START"
else
	-- Pet, its mood and weapon enchants, see Forever.lua
	EVENTS[#EVENTS + 1] = "UNIT_PET"
	EVENTS[#EVENTS + 1] = "UNIT_INVENTORY_CHANGED"
	if E.myclass == "HUNTER" and C_EventUtils.IsEventValid("UNIT_HAPPINESS") then
		EVENTS[#EVENTS + 1] = "UNIT_HAPPINESS"
	elseif E.myclass == "WARLOCK" then
		EVENTS[#EVENTS + 1] = "UNIT_SPELLCAST_SUCCEEDED"
	elseif E.myclass == "WARRIOR" then
		-- The stance, and what can move the leading talent tree
		EVENTS[#EVENTS + 1] = "UPDATE_SHAPESHIFT_FORM"
		EVENTS[#EVENTS + 1] = "UPDATE_SHAPESHIFT_FORMS"
		EVENTS[#EVENTS + 1] = "ACTIVE_COMBAT_CONFIG_CHANGED"
		EVENTS[#EVENTS + 1] = "TRAIT_CONFIG_UPDATED"
		EVENTS[#EVENTS + 1] = "CHARACTER_POINTS_CHANGED"
	end
end

-- Only the player and the group matter, nameplates, target and focus fire this constantly
function module:UNIT_AURA(_, unit)
	if unit == "player" then
		InvalidateBagCounts()
	elseif not (strfind(unit, "^party") or strfind(unit, "^raid")) then
		return
	end
	self:RequestRefresh()
end

function module:BAG_UPDATE()
	InvalidateBagCounts()
	self:RequestRefresh()
end

-- Fires with every cast, only worth a refresh while a cooldown is watched
function module:BAG_UPDATE_COOLDOWN()
	if self.watchesCooldowns then
		self:RequestRefresh()
	end
end

function module:UNIT_PET(_, unit)
	if unit == "player" then
		self:RequestRefresh()
	end
end
module.UNIT_INVENTORY_CHANGED = module.UNIT_PET

function module:UNIT_HAPPINESS()
	self:RequestRefresh()
end

function module:PLAYER_EQUIPMENT_CHANGED()
	InvalidateBagCounts()
	self:RequestRefresh()
end

function module:PLAYER_REGEN_ENABLED()
	self:RegisterEvent("UNIT_AURA")
	InvalidateBagCounts()
	self:RequestRefresh()
end

-- Show/Hide of our own frames is not combat-protected -- only SetAttribute/
-- SetPoint/SetSize on the SecureActionButtons are, and Refresh() already
-- skips those while InCombatLockdown() is true.
function module:PLAYER_REGEN_DISABLED()
	-- Nothing refreshes in combat, and that is when auras change all the time
	self:UnregisterEvent("UNIT_AURA")
	if self.db and self.db.hideInCombat then
		HideAllIcons()
	end
end

function module:GROUP_ROSTER_UPDATE()
	self:RequestRefresh()
end

-- onTaxi is "takeoff" until UnitOnTaxi reads true, then "air". The player's
-- UNIT_FLAGS, watched only while it is set, shows when the flight is over.
local taxiWatch

function module:ClearTaxi()
	self.onTaxi = nil
	if taxiWatch then
		taxiWatch:UnregisterEvent("UNIT_FLAGS")
	end
end

function module:MarkTaxi(state)
	self.onTaxi = state
	if not taxiWatch then
		taxiWatch = CreateFrame("Frame")
		taxiWatch:SetScript("OnEvent", function()
			if UnitOnTaxi("player") then
				module.onTaxi = "air"
			elseif module.onTaxi == "air" then
				module:ClearTaxi()
				module:RequestRefresh()
			end
		end)
	end
	taxiWatch:RegisterUnitEvent("UNIT_FLAGS", "player")
end

-- UnitOnTaxi is still false at takeoff's PLAYER_CONTROL_LOST, so a flight map
-- click less than 5 s old marks the flight
function module:PLAYER_CONTROL_LOST()
	local clicked = self.taxiClickedAt
	self.taxiClickedAt = nil
	if not clicked or GetTime() - clicked >= 5 then
		return
	end
	self:MarkTaxi("takeoff")
	self:RequestRefresh()
end

function module:PLAYER_CONTROL_GAINED()
	if not self.onTaxi then
		return
	end
	-- UnitOnTaxi can still be true at landing, the watch ends the flight then
	if UnitOnTaxi("player") then
		self.onTaxi = "air"
		return
	end
	self:ClearTaxi()
	self:RequestRefresh()
end

function module:PLAYER_ENTERING_WORLD()
	-- A flight ended by a loading screen may never send PLAYER_CONTROL_GAINED
	if self.onTaxi and not UnitOnTaxi("player") then
		self:ClearTaxi()
	end
	wipe(self._dismissedUntilLoad)
	InvalidateBagCounts()
	self:RequestRefresh()
end

module.ZONE_CHANGED_NEW_AREA = module.RequestRefresh
module.PLAYER_TALENT_UPDATE = module.RequestRefresh
module.SPELLS_CHANGED = module.RequestRefresh
module.CHALLENGE_MODE_START = module.RequestRefresh
module.PLAYER_UPDATE_RESTING = module.RequestRefresh

function module:SetupAnchor()
	iconAnchor = CreateFrame("Frame", "MER_BuffReminderAnchor", E.UIParent)
	iconAnchor:SetSize(ICON_SIZE, ICON_SIZE)
	iconAnchor:Point("CENTER", E.UIParent, "CENTER", 0, -135)
	iconAnchor:Hide()

	E:CreateMover(
		iconAnchor,
		"MER_BuffReminderMover",
		MER.Title .. L["Buff Reminder"],
		nil,
		nil,
		nil,
		"ALL,SOLO,MERATHILISUI",
		nil,
		"mui,modules,buffReminder"
	)
end

-- Registered only while the module is on
function module:SetEventsRegistered(registered)
	if (self.eventsRegistered or false) == registered then
		return
	end
	self.eventsRegistered = registered

	if registered and not self.taxiHooked then
		self.taxiHooked = true
		hooksecurefunc("TakeTaxiNode", function()
			if module.eventsRegistered then
				module.taxiClickedAt = GetTime()
			end
		end)
	end

	if not registered then
		self:ClearTaxi()
	end

	for _, event in ipairs(EVENTS) do
		if registered then
			self:RegisterEvent(event)
		else
			self:UnregisterEvent(event)
		end
	end
end

function module:Initialize()
	module.db = F.GetDBFromPath("mui.buffReminder") or E.db.mui.buffReminder

	-- Directly, so the events are registered even after a reload in combat
	-- (RequestRefresh does nothing in combat)
	if module.db.enable then
		self:SetupAnchor()
		self:SetEventsRegistered(true)
	end

	self:RequestRefresh()
	self:UpdateRaidCheck()
	self:UpdateRaidOverview()
end

function module:ProfileUpdate()
	module.db = F.GetDBFromPath("mui.buffReminder") or E.db.mui.buffReminder
	self:RequestRefresh()
	self:UpdateRaidCheck()
	self:UpdateRaidOverview()
end

MER:RegisterModule(module:GetName())
