local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Nameplates")
local NP = E:GetModule("NamePlates")

local hooksecurefunc = hooksecurefunc
local pairs = pairs

-- The glow itself lives in Modules/UnitFrames/Elements/ImportantCast.lua

local ENEMY_TYPES = {
	ENEMY_NPC = true,
	ENEMY_PLAYER = true,
}

local function GetDB()
	return E.db.mui.nameplates.importantCast
end

-- Plates get reused for friendly and hostile units, so this runs per unit
function module:Configure_ImportantCast(nameplate)
	if not nameplate or nameplate == NP.TestFrame or not nameplate.Castbar then
		return
	end

	local castbar = nameplate.Castbar
	MER.ImportantCast:Configure(castbar, GetDB, function()
		return castbar
	end, GetDB().enable and ENEMY_TYPES[nameplate.frameType])
end

function module:UpdateImportantCast()
	if not NP.Plates then
		return
	end

	for nameplate in pairs(NP.Plates) do
		module:Configure_ImportantCast(nameplate)
	end
end

function module:ImportantCast()
	hooksecurefunc(NP, "Update_Castbar", function(_, nameplate)
		module:Configure_ImportantCast(nameplate)
	end)

	-- Plates that already existed before the hook
	module:UpdateImportantCast()
end
