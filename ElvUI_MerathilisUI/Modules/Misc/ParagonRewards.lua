local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Misc") ---@class Misc

-- Reward list based on NDui_Plus (https://github.com/Witnesscm/NDui_Plus), which credits ParagonReputation
-- NDui_Plus: MIT License, Copyright (c) 2021 Witnesscm

local _G = _G
local format = string.format
local ipairs = ipairs
local select = select

local C_Item_GetItemInfo = C_Item.GetItemInfo
local C_Item_RequestLoadItemDataByID = C_Item.RequestLoadItemDataByID
local C_Timer_After = C_Timer.After
local IsAddOnLoaded = C_AddOns.IsAddOnLoaded

local READY_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t"
local NOT_READY_ICON = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14|t"
local MAX_RETRIES = 3

-- Kinds of rewards, label is a Blizzard global so it is localized for free
local MOUNT, PET, TOY, COSMETIC, OTHER = 1, 2, 3, 4, 5
local KIND_LABEL = {
	[MOUNT] = "MOUNT",
	[PET] = "PET",
	[TOY] = "TOY",
	[COSMETIC] = "ITEM_COSMETIC",
	[OTHER] = "BINDING_HEADER_OTHER",
}

-- Keyed by the reward quest of C_Reputation.GetFactionParagonInfo, only factions whose cache can hold
-- collectables are listed. Entries: { kind, itemID, mountID or questID (OTHER: done when the quest is flagged) }
local REWARDS = {
	-- Legion
	[46777] = { { PET, 147841 } }, -- Armies of Legionfall: Orphaned Felbat
	[48977] = { -- Army of the Light
		{ MOUNT, 153044, 985 }, -- Avenging Felcrushed
		{ MOUNT, 153043, 984 }, -- Blessed Felcrushed
		{ MOUNT, 153042, 983 }, -- Glorious Felcrushed
		{ TOY, 153182 }, -- Holy Lightsphere
	},
	[46745] = { { MOUNT, 147806, 943 } }, -- Court of Farondis: Cloudwing Hippogryph
	[46747] = { { MOUNT, 147804, 942 } }, -- Dreamweavers: Wild Dreamrunner
	[46743] = { { MOUNT, 147807, 941 } }, -- Highmountain Tribes: Highmountain Elderhorn
	[46748] = { { MOUNT, 143764, 905 } }, -- The Nightfallen: Leywoven Flying Carpet
	[46749] = { { TOY, 147843 } }, -- The Wardens: Sira's Extra Cloak
	[46746] = { { MOUNT, 147805, 944 } }, -- Valarjar: Valarjar Stormwing

	-- Battle for Azeroth
	[54453] = { { TOY, 166877 } }, -- Champions of Azeroth: Azerite Firework Launcher
	[58096] = { { PET, 174479 } }, -- Rajani: Jade Defender
	[55348] = { -- Rustbolt Resistance
		{ OTHER, 169171, 55079 }, -- Blueprint: Microbot XD
		{ OTHER, 168906, 56086 }, -- Blueprint: Holographic Digitalization Relay
		{ OTHER, 168494, 55073 }, -- Blueprint: Rustbolt Resistance Insignia
	},
	[54451] = { { TOY, 166704 } }, -- Tortollan Seekers: Bowl of Glowing Pufferfish
	[58097] = { { PET, 174481 } }, -- Uldum Accord: Cursed Dune Watcher
	[54460] = { -- Talanji's Expedition
		{ TOY, 166308 }, -- For da Blood God!
		{ PET, 166716 }, -- Pair of Tiny Bat Wings
	},
	[54455] = { { TOY, 166879 } }, -- The Honorbound: Rallying War Banner
	[53982] = { -- The Unshackled
		{ MOUNT, 169198, 1237 }, -- Royal Snapdragon
		{ TOY, 170203 }, -- Flopping Fish
		{ TOY, 170469 }, -- Memento of the Deeps
	},
	[54461] = { -- Voldunai
		{ TOY, 166703 }, -- Goldtusk Inn Breakfast Buffet
		{ TOY, 166880 }, -- Meerah's Jukebox
	},
	[54462] = { { TOY, 166701 } }, -- Zandalari Empire: Warbeast Kraal Dinner Bell
	[54456] = { -- Order of Embers
		{ TOY, 166808 }, -- Bewitching Tea Set
		{ PET, 166718 }, -- Cobalt Raven Hatchling
	},
	[54458] = { -- Proudmoore Admiralty
		{ TOY, 166702 }, -- Proudmoore Music Box
		{ PET, 166714 }, -- Albatross Feather
	},
	[54457] = { { PET, 166719 } }, -- Storm's Wake: Violet Abyssal Eel
	[54454] = { { TOY, 166879 } }, -- The 7th Legion: Rallying War Banner
	[55976] = { -- Waveblade Ankoan
		{ MOUNT, 169198, 1237 }, -- Royal Snapdragon
		{ TOY, 170203 }, -- Flopping Fish
		{ TOY, 170469 }, -- Memento of the Deeps
	},

	-- Shadowlands
	[61100] = { { PET, 180601 } }, -- Court of Harvesters: Stonewing Dredwing Pup
	[64012] = { -- Death's Advance
		{ MOUNT, 186644, 1455 }, -- Beryl Shardhide
		{ MOUNT, 186649, 1508 }, -- Fierce Razorwing
		{ PET, 186541 }, -- Mosscoated Hopper
	},
	[64266] = { -- The Archivist's Codex
		{ MOUNT, 186641, 1454 }, -- Tamed Mauler
		{ PET, 186538 }, -- Gnashtooth
	},
	[61097] = { -- The Ascended
		{ TOY, 184396 }, -- Malfunctioning Goliath Gauntlet
		{ TOY, 184435 }, -- Mark of Purity
		{ PET, 184399 }, -- Larion Cub
	},
	[64867] = { -- The Enlightened
		{ TOY, 190177 }, -- Sphere of Enlightened Cogitation
		{ OTHER, 189471, 65394 }, -- Schematic: Russet Bufonoid
		{ OTHER, 190234, 65617 }, -- Enlightened Portal Research
		{ OTHER, 189973, 65506 }, -- Ray Soul (Night Fae)
		{ COSMETIC, 190935 }, -- Distinguished Blade of Cartel Al
		{ COSMETIC, 190937 }, -- Edge of the Enlightened
		{ COSMETIC, 190934 }, -- Standard of the Wandering Brokers
		{ COSMETIC, 190939 }, -- Walking Staff of the Enlightened Journey
		{ COSMETIC, 190931 }, -- Cape of the Regal Wanderer
		{ COSMETIC, 190930 }, -- Dark Shawl of the Enlightened
		{ COSMETIC, 190929 }, -- Ebony Protocloak
		{ COSMETIC, 190933 }, -- Majestic Oracle's Drape
		{ COSMETIC, 190932 }, -- Protohide Drape
		{ COSMETIC, 190928 }, -- Sandtails Drape
	},
	[61095] = { -- The Undying Army
		{ MOUNT, 182081, 1350 }, -- Reins of the Colossal Slaughterclaw
		{ TOY, 184495 }, -- Infested Arachnid Casing
		{ PET, 181269 }, -- Micromancer's Mystical Cowl
	},
	[61098] = { -- The Wild Hunt
		{ MOUNT, 183800, 1428 }, -- Amber Ardenmoth
		{ PET, 180635 }, -- Hungry Burrower
		{ OTHER, 185054, 63610 }, -- Mammoth Soul (Night Fae)
		{ OTHER, 187870, 64989 }, -- Porcupine Soul (Night Fae)
	},
	[64267] = { -- Ve'nari
		{ MOUNT, 186657, 1501 }, -- Soulbound Gloomcharger's Reins
		{ PET, 186552 }, -- Rook
	},

	-- The War Within: Cartels of Undermine
	[85806] = { { MOUNT, 229957, 2295 } }, -- Bilgewater Cartel: Bilgewater Bombardier
	[85807] = { { MOUNT, 229937, 2274 } }, -- Blackwater Cartel: Blackwater Bonecrusher
	[85808] = { { MOUNT, 233064, 2334 } }, -- Darkfuse Solutions: Bronze Goblin Waveshredder
	[85809] = { { MOUNT, 229943, 2281 } }, -- Steamwheedle Cartel: Steamwheedle Supplier
	[85810] = { { MOUNT, 229951, 2289 } }, -- Venture Company: Venture Co-ordinator

	-- Midnight: the Overflowing Troves (Silvermoon Court 93811, Amani Tribe 93566, Hara'ti 89035, The Singularity 89032,
	-- Zul'jarra's Forces 93798) hold no collectables, Wowhead saw only gold and potions
	-- in about 2600 opened troves (2026-12)
}

---@param itemID number
---@return boolean
local function IsPetCollected(itemID)
	local speciesID = select(13, _G.C_PetJournal.GetPetInfoByItemID(itemID))
	if not speciesID then
		return false
	end

	local numCollected = _G.C_PetJournal.GetNumCollectedInfo(speciesID)
	return numCollected and numCollected > 0 or false
end

---@param reward table { kind, itemID, mountID|questID }
---@return boolean
local function IsCollected(reward)
	local kind, itemID, extraID = reward[1], reward[2], reward[3]
	if kind == MOUNT then
		return select(11, _G.C_MountJournal.GetMountInfoByID(extraID)) and true or false
	elseif kind == PET then
		return IsPetCollected(itemID)
	elseif kind == TOY then
		return _G.PlayerHasToy(itemID) and true or false
	elseif kind == COSMETIC then
		return _G.C_TransmogCollection.PlayerHasTransmogByItemInfo(itemID) and true or false
	elseif kind == OTHER then
		return _G.C_QuestLog.IsQuestFlaggedCompleted(extraID) and true or false
	end

	return false
end

local retries = 0

---Hooked onto ReputationEntryMixin:ShowParagonRewardsTooltip, runs after Blizzard filled EmbeddedItemTooltip
---@param entry Frame reputation entry
local function AddParagonRewards(entry)
	local factionID = entry and entry.factionID
	if not factionID then
		return
	end

	local _, _, rewardQuestID = _G.C_Reputation.GetFactionParagonInfo(factionID)
	local rewards = rewardQuestID and REWARDS[rewardQuestID]
	if not rewards then
		return
	end

	local tooltip = _G.EmbeddedItemTooltip
	local missingInfo = false

	tooltip:AddLine(" ")
	for _, reward in ipairs(rewards) do
		local itemID = reward[2]
		local name, _, quality, _, _, _, _, _, _, icon = C_Item_GetItemInfo(itemID)
		if name then
			local r, g, b = E:GetItemQualityColor(quality)
			tooltip:AddLine(
				format(
					"%s |T%s:14:14:0:0:64:64:5:59:5:59|t %s |cffffffff(%s)|r",
					IsCollected(reward) and READY_ICON or NOT_READY_ICON,
					icon,
					name,
					_G[KIND_LABEL[reward[1]]] or ""
				),
				r,
				g,
				b
			)
		else
			C_Item_RequestLoadItemDataByID(itemID)
			tooltip:AddLine(_G.RETRIEVING_ITEM_INFO or "...", 0.6, 0.6, 0.6)
			missingInfo = true
		end
	end
	tooltip:Show()

	-- Item data comes in async, redraw a few times while the mouse is still on the same bar
	if missingInfo and retries < MAX_RETRIES then
		retries = retries + 1
		C_Timer_After(0.5, function()
			if entry:IsMouseOver() and tooltip:GetOwner() == entry then
				entry:ShowParagonRewardsTooltip()
			end
		end)
	elseif not missingInfo then
		retries = 0
	end
end

function module:ParagonRewards()
	if not E.db.mui.misc.paragonRewards or IsAddOnLoaded("ParagonReputation") then
		return
	end

	local mixin = _G.ReputationEntryMixin
	if not (mixin and mixin.ShowParagonRewardsTooltip and _G.C_Reputation.GetFactionParagonInfo) then
		return
	end

	hooksecurefunc(mixin, "ShowParagonRewardsTooltip", AddParagonRewards)
end

module:AddCallback("ParagonRewards")
