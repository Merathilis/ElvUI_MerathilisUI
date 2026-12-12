local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Misc") ---@class Misc

--[[
	Auto-Confirm Bind on Pickup Rolls: rolling Need, Greed or Transmog on a bind on pickup
	item skips Blizzard's "Looting this item will bind it to you" confirmation.

	Route: Blizzard shows that popup from GameEvent's internal event frame
	(Blizzard_Game/Shared/EventRouting.lua, CONFIRM_LOOT_ROLL -> GameEvent.HandleConfirmLootRoll
	-> ConfirmLootRollDialog_Show). GameEvent.UnregisterInternalEvent closes that route, so the
	popup is never built, and our own frame answers the event with ConfirmLootRoll. Roll kinds
	that are not picked in the options get our own ElvUI popup instead, so nothing is ever
	confirmed without the player seeing it.

	Off: putting Blizzard's handler back from addon code would run its popup code tainted,
	so turning the option off needs a reload. Until then every roll asks through our popup.

	Cost: nothing is registered until the option is on. ProjectAzilroka's Loot Confirm does
	the same job, so ours stays off while that one is enabled.
]]

local _G = _G
local type = type

local ConfirmLootRoll = ConfirmLootRoll
local CreateFrame = CreateFrame
local GetLootRollItemLink = GetLootRollItemLink

-- Enum.LootRollType: 1 Need, 2 Greed, 4 Transmog (Disenchant always asks)
local ROLL_KEYS = {
	[1] = "need",
	[2] = "greed",
	[4] = "transmog",
}

local frame
local active = false

local function DB()
	return E.db.mui.misc.lootConfirm
end

local function OtherConfirmEnabled()
	local pa = _G.LootConfirm
	return type(pa) == "table" and type(pa.db) == "table" and pa.db.Enable == true
end

E.PopupDialogs.MER_LOOT_CONFIRM = {
	text = "%s",
	button1 = _G.OKAY,
	button2 = _G.CANCEL,
	OnAccept = function(_, data)
		if data then
			ConfirmLootRoll(data.rollID, data.rollType)
		end
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
	showAlert = 1,
	preferredIndex = 3,
}

local function OnConfirmLootRoll(_, _, rollID, rollType)
	local db = DB()
	local key = ROLL_KEYS[rollType]
	if db.enable and key and db[key] then
		ConfirmLootRoll(rollID, rollType)
		return
	end

	local link = GetLootRollItemLink(rollID) or ""
	E:StaticPopup_Show("MER_LOOT_CONFIRM", _G.LOOT_NO_DROP:format(link), nil, {
		rollID = rollID,
		rollType = rollType,
	})
end

function module:LootConfirm()
	if active or not DB().enable or OtherConfirmEnabled() then
		return
	end

	local gameEvent = _G.GameEvent
	if not (gameEvent and gameEvent.UnregisterInternalEvent and type(ConfirmLootRoll) == "function") then
		return
	end

	if not frame then
		frame = CreateFrame("Frame")
		frame:SetScript("OnEvent", OnConfirmLootRoll)
	end

	frame:RegisterEvent("CONFIRM_LOOT_ROLL")
	gameEvent.UnregisterInternalEvent("CONFIRM_LOOT_ROLL")
	active = true
end

function module:IsLootConfirmActive()
	return active
end

module:AddCallback("LootConfirm")
