local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Notification")

local _G = _G
local format = format
local ipairs = ipairs
local select = select
local tconcat = table.concat
local wipe = wipe

local GetInstanceInfo = GetInstanceInfo
local GetInventoryItemID = GetInventoryItemID
local GetInventoryItemLink = GetInventoryItemLink
local GetInventoryItemTexture = GetInventoryItemTexture
local GetItemInfoInstant = C_Item.GetItemInfoInstant
local IsInInstance = IsInInstance
local ToggleCharacter = ToggleCharacter

local WEAPON_CLASS = Enum.ItemClass and Enum.ItemClass.Weapon or 2
local FISHING_POLE = Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole or 20

-- Fun, fishing and teleport items that are easy to forget after a trip, by slot
local TELEPORT_RINGS = {
	[40585] = true, -- Signet of the Kirin Tor
	[40586] = true, -- Band of the Kirin Tor
	[44934] = true, -- Loop of the Kirin Tor
	[44935] = true, -- Ring of the Kirin Tor
	[45688] = true, -- Inscribed Band of the Kirin Tor
	[45689] = true, -- Inscribed Loop of the Kirin Tor
	[45690] = true, -- Inscribed Ring of the Kirin Tor
	[45691] = true, -- Inscribed Signet of the Kirin Tor
	[48954] = true, -- Etched Band of the Kirin Tor
	[48955] = true, -- Etched Loop of the Kirin Tor
	[48956] = true, -- Etched Ring of the Kirin Tor
	[48957] = true, -- Etched Signet of the Kirin Tor
	[51557] = true, -- Runed Signet of the Kirin Tor
	[51558] = true, -- Runed Loop of the Kirin Tor
	[51559] = true, -- Runed Ring of the Kirin Tor
	[51560] = true, -- Runed Band of the Kirin Tor
	[139599] = true, -- Empowered Ring of the Kirin Tor
	[95050] = true, -- The Brassiest Knuckle (Horde)
	[95051] = true, -- The Brassiest Knuckle (Alliance)
	[118907] = true, -- Pit Fighter's Punching Ring (Alliance)
	[118908] = true, -- Pit Fighter's Punching Ring (Horde)
	[144391] = true, -- Pugilist's Powerful Punching Ring (Alliance)
	[144392] = true, -- Pugilist's Powerful Punching Ring (Horde)
	[142469] = true, -- Violet Seal of the Grand Magus
	[166559] = true, -- Commander's Signet of Battle
	[166560] = true, -- Captain's Signet of Command
}

local BAD_ITEMS = {
	[1] = { -- Head
		[19972] = true, -- Lucky Fishing Hat
		[33820] = true, -- Weather-Beaten Fishing Hat
		[88710] = true, -- Nat's Hat
	},
	[2] = { -- Neck
		[32757] = true, -- Blessed Medallion of Karabor
	},
	[8] = { -- Feet
		[19969] = true, -- Nat Pagle's Extreme Anglin' Boots
		[50287] = true, -- Boots of the Bay
	},
	[11] = TELEPORT_RINGS,
	[12] = TELEPORT_RINGS,
	[15] = { -- Back
		[65274] = true, -- Cloak of Coordination (Horde)
		[65360] = true, -- Cloak of Coordination (Alliance)
	},
	[16] = { -- Main Hand, fishing poles are found by their item type
		[86559] = true, -- Frying Pan
	},
	[17] = { -- Off Hand
		[86558] = true, -- Rolling Pin
	},
}

local SLOTS = { 1, 2, 8, 11, 12, 15, 16, 17 }

local function IsBadItem(slot, itemID)
	if BAD_ITEMS[slot][itemID] then
		return true
	end

	if slot == 16 then
		local classID, subClassID = select(6, GetItemInfoInstant(itemID))
		return classID == WEAPON_CLASS and subClassID == FISHING_POLE
	end
end

local function OpenCharacterFrame()
	if not _G.CharacterFrame or not _G.CharacterFrame:IsShown() then
		ToggleCharacter("PaperDollFrame")
	end
end

local links = {}
local lastInstanceID

function module:CheckBadGear()
	local db = E.db.mui.notification
	if not db or not db.enable or not db.badGear then
		return
	end

	local inInstance, instanceType = IsInInstance()
	if not inInstance or instanceType == "none" then
		lastInstanceID = nil
		return
	end

	-- Once per instance, not on every zone change inside of it
	local instanceID = select(8, GetInstanceInfo())
	if instanceID == lastInstanceID then
		return
	end
	lastInstanceID = instanceID

	wipe(links)
	local icon
	for _, slot in ipairs(SLOTS) do
		local itemID = GetInventoryItemID("player", slot)
		if itemID and IsBadItem(slot, itemID) then
			links[#links + 1] = GetInventoryItemLink("player", slot) or itemID
			icon = icon or GetInventoryItemTexture("player", slot)
		end
	end

	if #links == 0 then
		return
	end

	self:DisplayToast(
		L["Check your gear"],
		format(L["You are still wearing %s."], tconcat(links, ", ")),
		OpenCharacterFrame,
		icon
	)
end

function module:ZONE_CHANGED_NEW_AREA()
	-- Item infos of the equipped gear are not always ready right after the loading screen
	E:Delay(2, self.CheckBadGear, self)
end
