local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Theme") ---@class Theme

local select, wipe = select, wipe
local GetTime = GetTime
local UnitClass = UnitClass
local UnitGUID = UnitGUID
local UnitInPartyIsAI = UnitInPartyIsAI
local UnitIsCharmed = UnitIsCharmed
local UnitIsConnected = UnitIsConnected
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local UnitIsEnemy = UnitIsEnemy
local UnitIsPlayer = UnitIsPlayer
local UnitIsTapDenied = UnitIsTapDenied
local UnitPlayerControlled = UnitPlayerControlled
local UnitReaction = UnitReaction
local UnitTreatAsPlayerForDisplay = UnitTreatAsPlayerForDisplay

-- Players seen while their unit info was readable, for the moments it turns secret.
-- Capped, a long session in cities or battlegrounds would otherwise keep every GUID.
module.knownUnitClass = module.knownUnitClass or {}
module.knownIsPlayer = module.knownIsPlayer or {}

local CACHE_LIMIT = 500
local cacheSize = 0

local function RememberPlayer(guid, classToken)
	if not module.knownIsPlayer[guid] then
		if cacheSize >= CACHE_LIMIT then
			wipe(module.knownIsPlayer)
			wipe(module.knownUnitClass)
			cacheSize = 0
		end

		module.knownIsPlayer[guid] = true
		cacheSize = cacheSize + 1
	end

	if classToken then
		module.knownUnitClass[guid] = classToken
	end
end

-- Runs on every health tick, so each unit API call is only made when its branch needs it.
-- Returns the color map and its entry, or a secret class token as third value: that one can't
-- index the color maps and must not be compared, see SetSecretClassColor.
function module:GetHealthColor(frame, unit)
	local guid = UnitGUID(unit)
	local knownGUID = E:NotSecretValue(guid) and guid or nil

	local isPlayer = UnitIsPlayer(unit)
	isPlayer = E:NotSecretValue(isPlayer) and isPlayer

	if not isPlayer then
		local treatAsPlayer = UnitTreatAsPlayerForDisplay(unit)
		isPlayer = E:NotSecretValue(treatAsPlayer) and treatAsPlayer
	end

	-- Follower dungeon NPCs are neither players nor always treated as such for display
	if not isPlayer and UnitInPartyIsAI then
		local partyAI = UnitInPartyIsAI(unit)
		isPlayer = E:NotSecretValue(partyAI) and partyAI
	end

	if isPlayer then
		if knownGUID then
			RememberPlayer(knownGUID)
		end
	elseif knownGUID and self.knownIsPlayer[knownGUID] then
		isPlayer = true
	end

	if isPlayer then
		local isConnected = UnitIsConnected(unit)
		if E:NotSecretValue(isConnected) and not isConnected then
			return "specialColorMap", "DISCONNECTED"
		end
	end

	-- frame.unitDead is set from UnitIsDeadOrGhost right before this is called
	if frame.unitDead == true then
		return "specialColorMap", "DEAD"
	end

	if isPlayer then
		local isCharmed = UnitIsCharmed(unit)
		if E:NotSecretValue(isCharmed) and isCharmed then
			local isEnemy = UnitIsEnemy("player", unit)
			if E:NotSecretValue(isEnemy) and isEnemy then
				return "reactionColorMap", "BAD"
			end
		end
	else
		-- Players and follower NPCs are never tap denied
		local playerControlled = UnitPlayerControlled(unit)
		if E:NotSecretValue(playerControlled) and not playerControlled then
			local tapDenied = UnitIsTapDenied(unit)
			if E:NotSecretValue(tapDenied) and tapDenied then
				return "specialColorMap", "TAPPED"
			end
		end
	end

	if isPlayer then
		local classToken = select(2, UnitClass(unit))
		if E:NotSecretValue(classToken) and classToken then
			if knownGUID then
				RememberPlayer(knownGUID, classToken)
			end
			return "classColorMap", classToken
		elseif knownGUID and self.knownUnitClass[knownGUID] then
			return "classColorMap", self.knownUnitClass[knownGUID]
		elseif E:IsSecretValue(classToken) then
			return nil, nil, classToken
		end

		return "specialColorMap", "TAPPED"
	end

	local reaction = UnitReaction(unit, "player")
	if E:NotSecretValue(reaction) and reaction then
		if reaction > 4 then
			return "reactionColorMap", "GOOD"
		elseif reaction > 3 then
			return "reactionColorMap", "NEUTRAL"
		else
			return "reactionColorMap", "BAD"
		end
	end
end

function module:PostUpdateHealthColor(frame, unit, eR, eG, eB)
	if not self.isEnabled or not self.db or not self.db.enable then
		return
	end
	if not unit then
		return
	end

	local guid = UnitGUID(unit)
	local unitChanged = false
	if E:NotSecretValue(guid) and guid ~= frame.lastColorGUID then
		unitChanged = true
		frame.lastColorGUID = guid
		frame.colorMap = nil
		frame.colorEntry = nil
		-- Reset in place, the color object itself is kept for the next unit
		frame.resetCurrentColor = true
		frame.normalColor = nil
		frame.shiftColor = nil
		frame.normalColorBG = nil
		frame.shiftColorBG = nil
	end

	local valueChanged = frame.currentPercent == nil
	if valueChanged then
		frame.currentPercent = 1
	end

	local colorChanged = unitChanged
	local unitDead = unit and UnitIsDeadOrGhost(unit)
	unitDead = E:NotSecretValue(unitDead) and unitDead
	if unitDead ~= frame.unitDead then
		colorChanged = true
		frame.unitDead = unitDead
	end

	local colorMap, colorEntry, secretClass = self:GetHealthColor(frame, unit)
	if E:IsSecretValue(secretClass) then
		if self:SetSecretClassColor(frame, secretClass) then
			return
		end
		colorMap, colorEntry = "specialColorMap", "TAPPED"
	end
	self:HideSecretClassShade(frame)

	if colorMap ~= frame.colorMap or colorEntry ~= frame.colorEntry then
		colorChanged = true
	end
	self:SetGradientColors(frame, valueChanged, eR, eG, eB, colorChanged, colorMap, colorEntry)
	frame.lastColorTime = GetTime()
end

-- The color follows the class, the reaction and the state of the unit, not its health. Everything
-- that changes it has an event of its own, so the health ticks in between can skip the coloring.
local HEALTH_TICKS = {
	UNIT_HEALTH = true,
	UNIT_HEALTH_FREQUENT = true,
	UNIT_MAXHEALTH = true,
	UNIT_MAX_HEALTH_MODIFIERS_CHANGED = true,
}

-- A tick still recolors this often (seconds): unit info that was secret can be readable by now
local RECOLOR_INTERVAL = 1

local function IsColorCurrent(element, unit)
	-- Cleared by settings and texture changes; without a color map the color comes from oUF
	if not module.updateCache[element] or not element.colorMap then
		return false
	end

	if GetTime() - (element.lastColorTime or 0) >= RECOLOR_INTERVAL then
		return false
	end

	local unitDead = UnitIsDeadOrGhost(unit)
	unitDead = E:NotSecretValue(unitDead) and unitDead
	if unitDead ~= element.unitDead then
		return false
	end

	local guid = UnitGUID(unit)
	return E:IsSecretValue(guid) or guid == element.lastColorGUID
end

-- oUF's Health.UpdateColor override, it replaces oUF's own coloring while the theme is on.
-- The gradient paints over the plain bar color anyway, oUF's color is only needed as the
-- fallback for a unit without class and reaction.
function module.UpdateHealthColor(frame, event, unit)
	if not unit or frame.__unit ~= unit then
		return
	end

	local element = frame.Health
	if HEALTH_TICKS[event] and IsColorCurrent(element, unit) then
		return
	end

	local color
	if element.colorDisconnected and not UnitIsConnected(unit) then
		color = frame.colors.disconnected
	elseif element.colorHealth or element.colorSmooth then
		color = frame.colors.health
	end

	element:PostUpdateColor(unit, color)
end
