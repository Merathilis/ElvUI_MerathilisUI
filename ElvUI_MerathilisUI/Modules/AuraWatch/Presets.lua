local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_AuraWatch")

-- Default spells of the preset groups, by specialization ID. Shown in this
-- order. "buffs" are watched on the player, "debuffs" are your own debuffs on
-- the target. Everyone can add or hide spells per preset in the options, so
-- this only has to be a sensible start.
module.SpecPresets = {
	-- Death Knight
	[250] = { buffs = { 195181, 55233, 81256, 48707 }, debuffs = { 55078 } }, -- Blood
	[251] = { buffs = { 51271, 51124, 59052, 48707 }, debuffs = { 55095 } }, -- Frost
	[252] = { buffs = { 81340, 48707 }, debuffs = { 191587, 194310 } }, -- Unholy
	-- Demon Hunter
	[577] = { buffs = { 162264, 212800 }, debuffs = { 1490 } }, -- Havoc
	[581] = { buffs = { 203819, 187827 }, debuffs = { 207771, 247456, 204598 } }, -- Vengeance
	[1480] = { buffs = { 212800 }, debuffs = { 1490 } }, -- Devourer
	-- Druid
	[102] = { buffs = { 48517, 48518, 194223 }, debuffs = { 164812, 164815, 202347 } }, -- Balance
	[103] = { buffs = { 5217, 106951, 69369 }, debuffs = { 1079, 155722, 106830 } }, -- Feral
	[104] = { buffs = { 192081, 22812, 61336 }, debuffs = { 192090, 164812 } }, -- Guardian
	[105] = { buffs = { 16870, 22812 }, debuffs = { 164812, 164815 } }, -- Restoration
	-- Evoker
	[1467] = { buffs = { 375087, 359618 }, debuffs = { 357209 } }, -- Devastation
	[1468] = { buffs = { 369299, 363916 }, debuffs = { 357209 } }, -- Preservation
	[1473] = { buffs = { 395296, 392268 }, debuffs = { 357209 } }, -- Augmentation
	-- Hunter
	[253] = { buffs = { 19574, 268877 }, debuffs = { 217200 } }, -- Beast Mastery
	[254] = { buffs = { 288613, 257622 }, debuffs = { 257284 } }, -- Marksmanship
	[255] = { buffs = { 360952 }, debuffs = { 259491, 257284 } }, -- Survival
	-- Mage
	[62] = { buffs = { 365362, 263725 }, debuffs = { 210824 } }, -- Arcane
	[63] = { buffs = { 190319, 48108, 48107 }, debuffs = { 12654 } }, -- Fire
	[64] = { buffs = { 12472, 44544, 190446 }, debuffs = { 228358 } }, -- Frost
	-- Monk
	[268] = { buffs = { 215479, 322507, 120954 }, debuffs = { 123725 } }, -- Brewmaster
	[270] = { buffs = { 116680, 116849 }, debuffs = {} }, -- Mistweaver
	[269] = { buffs = { 137639 }, debuffs = { 228287 } }, -- Windwalker
	-- Paladin
	[65] = { buffs = { 31884, 54149, 31821 }, debuffs = { 197277 } }, -- Holy
	[66] = { buffs = { 132403, 31850, 86659 }, debuffs = { 197277 } }, -- Protection
	[70] = { buffs = { 31884, 231895 }, debuffs = { 197277, 343527 } }, -- Retribution
	-- Priest
	[256] = { buffs = { 198069, 194384, 10060 }, debuffs = { 589, 204213 } }, -- Discipline
	[257] = { buffs = { 114255, 200183, 10060 }, debuffs = { 589, 14914 } }, -- Holy
	[258] = { buffs = { 194249, 10060 }, debuffs = { 34914, 589, 335467 } }, -- Shadow
	-- Rogue
	[259] = { buffs = { 32645, 31224 }, debuffs = { 703, 1943, 2818, 360194 } }, -- Assassination
	[260] = { buffs = { 13750, 193356, 193357, 193358, 193359, 199600, 199603 }, debuffs = {} }, -- Outlaw
	[261] = { buffs = { 185422, 121471, 212283 }, debuffs = { 1943 } }, -- Subtlety
	-- Shaman
	[262] = { buffs = { 77762 }, debuffs = { 188389 } }, -- Elemental
	[263] = { buffs = { 344179, 201846 }, debuffs = { 188389 } }, -- Enhancement
	[264] = { buffs = { 53390, 79206 }, debuffs = { 188389 } }, -- Restoration
	-- Warlock
	[265] = { buffs = { 108416, 104773 }, debuffs = { 980, 146739, 316099, 48181 } }, -- Affliction
	[266] = { buffs = { 264173, 108416 }, debuffs = {} }, -- Demonology
	[267] = { buffs = { 117828, 108416 }, debuffs = { 157736, 80240 } }, -- Destruction
	-- Warrior
	[71] = { buffs = { 107574, 52437 }, debuffs = { 208086, 262115, 388539 } }, -- Arms
	[72] = { buffs = { 184362, 1719 }, debuffs = {} }, -- Fury
	[73] = { buffs = { 132404, 871, 12975 }, debuffs = { 388539 } }, -- Protection
}

-- Trinkets whose buff is not the spell of their on use effect, mostly procs:
-- [itemID] = { auraSpellID, ... }. On use trinkets are found on their own.
module.TrinketAuras = {}
