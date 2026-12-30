local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)

local C_PlayerInfo = C_PlayerInfo
local UnitClass = UnitClass
local UnitName = UnitName
local UnitNameUnmodified = UnitNameUnmodified
local UnitInPartyIsAI = UnitInPartyIsAI
local UnitIsPlayer = UnitIsPlayer
local UnitReaction = UnitReaction

-- UnitReaction -> gradient key of F.GradientName
local REACTION_GRADIENTS = {
	[1] = "NPCHOSTILE",
	[2] = "NPCHOSTILE",
	[3] = "NPCUNFRIENDLY",
	[4] = "NPCNEUTRAL",
	[5] = "NPCFRIENDLY",
	[6] = "NPCFRIENDLY",
	[7] = "NPCFRIENDLY",
	[8] = "NPCFRIENDLY",
}

local NAME_EVENTS = "UNIT_NAME_UPDATE UNIT_FACTION INSTANCE_ENCOUNTER_ENGAGE_UNIT"

-- UnitName and UnitClass can be secret (identity restricted units), F.GradientName handles both.
-- The other results are guarded anyway so a future API change can't break the tag.
local function GradientName(unit, name)
	local isPlayer = UnitIsPlayer(unit)
	local isAI = UnitInPartyIsAI and UnitInPartyIsAI(unit)
	if E:NotSecretValue(isPlayer) and isPlayer or E:NotSecretValue(isAI) and isAI then
		local _, unitClass = UnitClass(unit)
		if not E:IsSecretValue(unitClass) and not unitClass then
			return name
		end

		return F.GradientName(name, unitClass, false, true)
	end

	local reaction = UnitReaction(unit, "player")
	local gradient = E:NotSecretValue(reaction) and REACTION_GRADIENTS[reaction]
	if gradient then
		return F.GradientName(name, gradient, false, true)
	end

	-- Reaction unknown or secret: plain (possibly secret) name
	return name
end

E:AddTag("name:MER:gradient", NAME_EVENTS, function(unit)
	local name = UnitName(unit)
	if not name then
		return
	end

	return GradientName(unit, name)
end)
E:AddTagInfo("name:MER:gradient", MER.Title, "Displays the name in a class or reaction color gradient")

-- On WoW Forever the second UnitName return is the surname (Retail: the realm), joined the
-- way Blizzard's Camelot NameUtil.FormatUnitNameForDisplay does. Secret parts can't be
-- concatenated, so those units fall back to the first name only. Retail shows the first name.
-- Your own name follows Blizzard's "My Surname" option like Blizzard's unit frames do:
-- with it off, only the first name is shown.
local function OwnSurnameHidden(name, surname)
	local playerInfo = C_PlayerInfo
	if not (playerInfo and playerInfo.ShouldDisplaySurname) or playerInfo.ShouldDisplaySurname() then
		return false
	end

	local myName, mySurname = (UnitNameUnmodified or UnitName)("player")
	return name == myName and surname == mySurname
end

E:AddTag("name:MER:gradient:full", NAME_EVENTS, function(unit)
	local name, surname = UnitName(unit)
	if not name then
		return
	end

	if
		E.Forever
		and surname
		and E:NotSecretValue(name)
		and E:NotSecretValue(surname)
		and surname ~= ""
		and not OwnSurnameHidden(name, surname)
	then
		local consts = _G.Constants and _G.Constants.CharacterNameSeparatorConsts
		name = name .. (consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. surname
	end

	return GradientName(unit, name)
end)
E:AddTagInfo(
	"name:MER:gradient:full",
	MER.Title,
	"Displays the full name with surname (WoW Forever) in a class or reaction color gradient"
)

-- Player Aliases (Modules/Misc/PlayerAliases.lua): the alias set from the unit menu, else the name.
-- Changing an alias refreshes these tags, see MER_Misc:RefreshPlayerAliasTags.
local misc
local function UnitAlias(unit)
	misc = misc or MER:GetModule("MER_Misc", true)
	return misc and misc.GetUnitAlias and misc:GetUnitAlias(unit)
end

E:AddTag("name:MER:alias", NAME_EVENTS, function(unit)
	return UnitAlias(unit) or UnitName(unit)
end)
E:AddTagInfo("name:MER:alias", MER.Title, "Displays the player alias set from the unit menu, else the name")

E:AddTag("name:MER:alias:gradient", NAME_EVENTS, function(unit)
	local name = UnitAlias(unit) or UnitName(unit)
	if not name then
		return
	end

	return GradientName(unit, name)
end)
E:AddTagInfo(
	"name:MER:alias:gradient",
	MER.Title,
	"Displays the player alias set from the unit menu, else the name, in a class or reaction color gradient"
)
