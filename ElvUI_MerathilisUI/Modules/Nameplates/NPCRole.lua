local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Nameplates")
local NP = E:GetModule("NamePlates")
local ElvUF = E.oUF

local hooksecurefunc = hooksecurefunc
local pairs = pairs

local SetUnitCursorTexture = SetUnitCursorTexture
local UnitCanAttack = UnitCanAttack
local UnitIsPlayer = UnitIsPlayer

--[[
	oUF element: MER_NPCRole

	Shows what an NPC offers next to its name: vendor, repair, trainer, flight master,
	innkeeper, banker, mailbox and so on. The icon is the interaction cursor the game
	itself would show over that NPC (SetUnitCursorTexture, the same call Blizzard's
	nameplates use for the soft target icon), so it comes from the server's NPC flags
	and needs no word lists per language.

	Only NPCs you can't attack get one. Plain "talk" cursors (gossip, quest givers without
	a service) are low priority cursors and stay off unless element.includeTalk is set.

	Widget: frame.MER_NPCRole - a Texture
	Options: element.includeTalk - also show the low priority talk cursors
--]]

local function Update(self, event, unit)
	if unit and unit ~= self.__unit then
		return
	end

	local element = self.MER_NPCRole
	unit = self.__unit

	local shown = false
	if unit and not UnitIsPlayer(unit) and not UnitCanAttack("player", unit) then
		shown = SetUnitCursorTexture(element, unit, nil, element.includeTalk) == true
	end

	element:SetShown(shown)
end

local function Path(self, ...)
	return (self.MER_NPCRole.Override or Update)(self, ...)
end

local function ForceUpdate(element)
	return Path(element.__owner, "ForceUpdate", element.__owner.__unit)
end

local function Enable(self)
	local element = self.MER_NPCRole
	if element then
		element.__owner = self
		element.ForceUpdate = ForceUpdate

		-- An NPC turning hostile (or back) changes whether it gets an icon
		self:RegisterEvent("UNIT_FACTION", Path)
		self:RegisterEvent("UNIT_FLAGS", Path)

		return true
	end
end

local function Disable(self)
	local element = self.MER_NPCRole
	if element then
		element:Hide()

		self:UnregisterEvent("UNIT_FACTION", Path)
		self:UnregisterEvent("UNIT_FLAGS", Path)
	end
end

ElvUF:AddElement("MER_NPCRole", Path, Enable, Disable)

-- isStyling: called from StylePlate, where oUF has not set up the plate's element
-- bookkeeping yet; oUF enables every element with an existing widget right afterwards
function module:Configure_NPCRole(nameplate, isStyling)
	if not nameplate or nameplate == NP.TestFrame then
		return
	end

	local db = E.db.mui.nameplates.npcRole
	if not (db and db.enable) then
		if nameplate.MER_NPCRole and nameplate:IsElementEnabled("MER_NPCRole") then
			nameplate:DisableElement("MER_NPCRole")
		end
		return
	end

	local element = nameplate.MER_NPCRole
	if not element then
		element = nameplate.RaisedElement:CreateTexture(nil, "OVERLAY", nil, 2)
		element:Hide()
		nameplate.MER_NPCRole = element
	end

	-- Friendly NPC plates usually show the name only, so the name is the anchor
	local anchor = nameplate.Name or nameplate
	element.includeTalk = db.includeTalk
	element:Size(db.size)
	element:ClearAllPoints()
	element:Point(E.InversePoints[db.position], anchor, db.position, db.xOffset, db.yOffset)

	if isStyling then
		return
	end

	if not nameplate:IsElementEnabled("MER_NPCRole") then
		nameplate:EnableElement("MER_NPCRole")
	end

	-- A plate without a unit gets its update through UpdateAllElements once it is shown
	if nameplate.__unit then
		element:ForceUpdate()
	end
end

function module:UpdateNPCRoles()
	if not NP.Plates then
		return
	end

	for nameplate in pairs(NP.Plates) do
		module:Configure_NPCRole(nameplate)
	end
end

function module:NPCRole()
	hooksecurefunc(NP, "StylePlate", function(_, nameplate)
		module:Configure_NPCRole(nameplate, true)
	end)

	-- Plates that already existed before the hook
	module:UpdateNPCRoles()
end
