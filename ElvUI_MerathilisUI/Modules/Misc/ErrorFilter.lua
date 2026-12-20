local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Misc") ---@class Misc

--[[
	Error Filter: hides chosen red error messages ("Not enough rage", "Spell is not ready yet",
	"Out of range" ...) of the UIErrorsFrame, together with their voice line. All other errors
	still show. ElvUI's own "Hide Error Frame" only hides every error, and only in combat.

	Route: the OnEvent script of UIErrorsFrame is wrapped once, a filtered UI_ERROR_MESSAGE
	never reaches Blizzard's handler. Turning the filter off puts the original script back.
	Messages are compared with Blizzard's global strings, so every client language works.
	A secret message (never seen so far) is passed on untouched.
]]

local _G = _G
local next = next
local type = type
local wipe = wipe

local InCombatLockdown = InCombatLockdown

-- Categories of the options, each a list of global string names (missing ones are skipped)
module.ErrorFilterCategories = {
	resources = {
		"ERR_OUT_OF_RAGE",
		"ERR_OUT_OF_ENERGY",
		"ERR_OUT_OF_FOCUS",
		"ERR_OUT_OF_MANA",
		"ERR_OUT_OF_RUNIC_POWER",
		"ERR_OUT_OF_RUNES",
		"ERR_OUT_OF_CHI",
		"ERR_OUT_OF_HOLY_POWER",
		"ERR_OUT_OF_SOUL_SHARDS",
		"ERR_OUT_OF_COMBO_POINTS",
		"ERR_OUT_OF_ARCANE_CHARGES",
		"ERR_OUT_OF_MAELSTROM",
		"ERR_OUT_OF_INSANITY",
		"ERR_OUT_OF_LUNAR_POWER",
		"ERR_OUT_OF_FURY",
		"ERR_OUT_OF_PAIN",
		"ERR_OUT_OF_ESSENCE",
		"ERR_OUT_OF_POWER_DISPLAY",
		"SPELL_FAILED_NO_COMBO_POINTS",
	},
	cooldown = {
		"ERR_ABILITY_COOLDOWN",
		"ERR_SPELL_COOLDOWN",
		"ERR_ITEM_COOLDOWN",
		"SPELL_FAILED_NOT_READY",
		"SPELL_FAILED_SPELL_IN_PROGRESS",
	},
	target = {
		"ERR_GENERIC_NO_TARGET",
		"ERR_NO_ATTACK_TARGET",
		"ERR_INVALID_ATTACK_TARGET",
		"SPELL_FAILED_BAD_TARGETS",
		"SPELL_FAILED_BAD_IMPLICIT_TARGETS",
		"SPELL_FAILED_TARGETS_DEAD",
		"SPELL_FAILED_TARGET_FRIENDLY",
		"SPELL_FAILED_TARGET_ENEMY",
	},
	range = {
		"ERR_OUT_OF_RANGE",
		"SPELL_FAILED_OUT_OF_RANGE",
		"SPELL_FAILED_TOO_CLOSE",
		"SPELL_FAILED_LINE_OF_SIGHT",
		"SPELL_FAILED_UNIT_NOT_INFRONT",
		"ERR_BADATTACKPOS",
		"ERR_BADATTACKFACING",
	},
	state = {
		"SPELL_FAILED_MOVING",
		"SPELL_FAILED_STUNNED",
		"SPELL_FAILED_SILENCED",
		"SPELL_FAILED_PACIFIED",
		"SPELL_FAILED_CONFUSED",
		"SPELL_FAILED_FLEEING",
		"SPELL_FAILED_NOT_MOUNTED",
		"ERR_ATTACK_MOUNTED",
		"ERR_ATTACK_STUNNED",
		"ERR_ATTACK_PACIFIED",
		"ERR_CLIENT_LOCKED_OUT",
	},
}

local filtered = {} -- [message] = true, rebuilt from the picked categories
local originalOnEvent
local active = false

local function DB()
	return E.db.mui.misc.errorFilter
end

local function BuildFilter()
	local db = DB()
	wipe(filtered)

	for category, names in next, module.ErrorFilterCategories do
		if db[category] then
			for _, name in next, names do
				local text = _G[name]
				if type(text) == "string" and text ~= "" then
					filtered[text] = true
				end
			end
		end
	end
end

local function OnEvent(frame, event, messageType, message, ...)
	if
		event == "UI_ERROR_MESSAGE"
		and active
		and E:NotSecretValue(message)
		and message
		and filtered[message]
		and (not DB().combatOnly or InCombatLockdown())
	then
		return
	end

	return originalOnEvent(frame, event, messageType, message, ...)
end

function module:ErrorFilter()
	local errors = _G.UIErrorsFrame
	if not errors then
		return
	end

	local enable = DB().enable
	if enable then
		BuildFilter()
	end

	if enable and not active then
		local current = errors:GetScript("OnEvent")
		if not current then
			return
		end

		if current ~= OnEvent then
			originalOnEvent = current
			errors:SetScript("OnEvent", OnEvent)
		end
		active = true
	elseif not enable and active then
		-- Only put Blizzard's script back if nobody wrapped ours in the meantime
		if errors:GetScript("OnEvent") == OnEvent then
			errors:SetScript("OnEvent", originalOnEvent)
		end
		active = false
	end
end

module:AddCallback("ErrorFilter")
