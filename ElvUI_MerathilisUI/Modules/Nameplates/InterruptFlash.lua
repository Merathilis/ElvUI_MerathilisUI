local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Nameplates")
local NP = E:GetModule("NamePlates")

local hooksecurefunc = hooksecurefunc
local pairs = pairs

-- The effects themselves live in Modules/UnitFrames/Elements/InterruptFlash.lua

local ENEMY_TYPES = {
	ENEMY_NPC = true,
	ENEMY_PLAYER = true,
}

local function GetDB()
	return E.db.mui.nameplates.interruptFlash
end

-- Plates get reused for friendly and hostile units, so this runs per unit
function module:Configure_InterruptFlash(nameplate)
	if not nameplate or nameplate == NP.TestFrame or not nameplate.Castbar then
		return
	end

	local castbar = nameplate.Castbar
	-- ElvUI's nameplates write the interrupter name themselves (Interrupt Source)
	MER.InterruptFlash:Configure(castbar, {
		getDB = GetDB,
		host = nameplate,
		target = castbar,
		shakeTarget = castbar,
		interrupter = false,
	}, GetDB().enable and ENEMY_TYPES[nameplate.frameType])
end

function module:UpdateInterruptFlash()
	if not NP.Plates then
		return
	end

	for nameplate in pairs(NP.Plates) do
		module:Configure_InterruptFlash(nameplate)
	end
end

function module:InterruptFlash()
	hooksecurefunc(NP, "Update_Castbar", function(_, nameplate)
		module:Configure_InterruptFlash(nameplate)
	end)

	-- Plates that already existed before the hook
	module:UpdateInterruptFlash()
end
