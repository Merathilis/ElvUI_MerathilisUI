local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Misc") ---@class Misc

--[[
	Fishing Helper: a fishing session starts with the first Fishing cast and ends after a
	stretch without one (db.timeout seconds after the last channel ended), on combat and on
	a loading screen. While it runs:

	- Easy Cast: a double right-click on the game world casts Fishing again. Not while the
	  mouse points at a unit or a world object (the bobber), the loot window is open, an item
	  is on the cursor or Fishing is still channeling.
	- Fishing Sounds: master and effects volume go to 100%, sound keeps playing in the
	  background, music and ambience are muted. The old values come back when the session
	  ends; they are kept in E.global until then, so a crash or /reload mid-session still
	  restores them at the next login.

	Easy Cast: GLOBAL_MOUSE_DOWN sees the second press, then a priority override binding
	points BUTTON2 at a SecureActionButtonTemplate button with the Fishing spell, so the
	release of that same press casts. The binding goes away right after the click, after one
	second at the latest, at combat start and when the session ends - a forgotten one would
	turn every right-click into a cast.

	Combat: binding writes and secure attributes are combat-restricted, Easy Cast only acts
	out of combat and the session ends at PLAYER_REGEN_DISABLED (protected writes are still
	legal until that handler returns).

	Cost: nothing is registered while off. While on only the player's channel events, combat
	start and loading screens are watched; GLOBAL_MOUSE_DOWN only during a session.
]]

local _G = _G
local pairs = pairs

local ClearOverrideBindings = ClearOverrideBindings
local CreateFrame = CreateFrame
local CursorHasItem = CursorHasItem
local GetMouseFoci = GetMouseFoci
local GetNumLootItems = GetNumLootItems
local GetProfessionInfo = GetProfessionInfo
local GetProfessions = GetProfessions
local GetTime = GetTime
local InCombatLockdown = InCombatLockdown
local IsMouselooking = IsMouselooking
local MouselookStop = MouselookStop
local SetOverrideBindingClick = SetOverrideBindingClick
local UnitExists = UnitExists

local C_CVar_GetCVar = C_CVar.GetCVar
local C_CVar_SetCVar = C_CVar.SetCVar
local C_Spell_GetSpellName = C_Spell.GetSpellName
local C_SpellBook_GetSpellBookItemInfo = C_SpellBook.GetSpellBookItemInfo
local C_Timer_After = C_Timer.After
local C_Timer_NewTimer = C_Timer.NewTimer

local BUTTON_NAME = "MER_FishingCastButton"
local DOUBLE_CLICK_MAX = 0.4 -- seconds between the two presses
local DOUBLE_CLICK_MIN = 0.05 -- shorter is a bouncing mouse button, not a double-click
local BINDING_LIFETIME = 1 -- seconds the cast binding may wait for the release

-- Fishing Sounds: CVar = value while fishing
local SOUND_CVARS = {
	Sound_EnableAllSound = "1",
	Sound_EnableSFX = "1",
	Sound_MasterVolume = "1",
	Sound_SFXVolume = "1",
	Sound_EnableSoundWhenGameIsInBG = "1",
	Sound_EnableMusic = "0",
	Sound_EnableAmbience = "0",
}

local DEBUG_CHANNEL = "Fishing"
local function Debug(...)
	F.Developer.Debug(DEBUG_CHANNEL, ...)
end

local function DB()
	return E.db.mui.misc.fishing
end

local owner -- event frame, created on first enable
local castButton
local enabled = false
local sessionActive = false
local channeling = false
local soundBoosted = false
local idleTimer
local lastRightClick
local bindingSet = false

-------------------------------------------------------------------------------
--  Fishing spell
-------------------------------------------------------------------------------
-- The Fishing ability of the fishing profession: the spell book entry named like the
-- profession itself (the other entries are journals and the like). Read fresh each time,
-- it is only needed at a channel start and a double-click.
local function GetFishingSpell()
	local _, _, _, fishing = GetProfessions()
	if not fishing then
		return
	end

	local professionName, _, _, _, numAbilities, offset = GetProfessionInfo(fishing)
	if not numAbilities or numAbilities < 1 then
		return
	end

	local bank = Enum.SpellBookSpellBank.Player
	local first
	for index = 1, numAbilities do
		local info = C_SpellBook_GetSpellBookItemInfo(offset + index, bank)
		if info and info.spellID then
			first = first or info
			if info.name == professionName then
				return info.spellID, info.name
			end
		end
	end

	if first then
		return first.spellID, first.name
	end
end

-- The channel's spell can be a different ID than the spell book entry, so the name decides
local function IsFishingSpell(spellID)
	if not spellID or E:IsSecretValue(spellID) then
		return false
	end

	local fishingID, fishingName = GetFishingSpell()
	if not fishingID then
		return false
	end
	if spellID == fishingID then
		return true
	end

	local name = C_Spell_GetSpellName(spellID)
	return name ~= nil and not E:IsSecretValue(name) and name == fishingName
end

-------------------------------------------------------------------------------
--  Fishing Sounds
-------------------------------------------------------------------------------
local function RestoreSound()
	local store = E.global.mui.fishing
	local saved = store.savedSound
	if saved then
		for cvar, value in pairs(saved) do
			C_CVar_SetCVar(cvar, value)
		end
		Debug("Sound restored")
	end

	store.savedSound = nil
	soundBoosted = false
end

local function BoostSound()
	if soundBoosted or not DB().sound then
		return
	end

	local saved = {}
	for cvar, value in pairs(SOUND_CVARS) do
		local current = C_CVar_GetCVar(cvar)
		if current then
			saved[cvar] = current
			C_CVar_SetCVar(cvar, value)
		end
	end

	E.global.mui.fishing.savedSound = saved
	soundBoosted = true
	Debug("Sound boosted")
end

-------------------------------------------------------------------------------
--  Easy Cast
-------------------------------------------------------------------------------
-- force: at PLAYER_REGEN_DISABLED, where InCombatLockdown() already reports true but
-- protected writes are still legal until the handler returns
local function ClearCastBinding(force)
	if bindingSet and (force == true or not InCombatLockdown()) then
		ClearOverrideBindings(castButton)
		bindingSet = false
	end
end

local function OnCastButtonPostClick()
	ClearCastBinding()
end

local function BuildCastButton()
	castButton = CreateFrame("Button", BUTTON_NAME, E.UIParent, "SecureActionButtonTemplate")
	castButton:SetSize(1, 1)
	castButton:SetPoint("TOPRIGHT", E.UIParent, "TOPRIGHT")
	castButton:SetAttribute("type", "spell")
	-- The press went down before the binding existed, its release does the click
	castButton:RegisterForClicks("AnyUp", "AnyDown")
	castButton:SetScript("PostClick", OnCastButtonPostClick)
end

-- The mouse points at the game world itself: no frame of the UI, no unit, no world object
-- with a tooltip (the bobber, a herb, a chest)
local function IsOverOpenWorld()
	local focus = GetMouseFoci and GetMouseFoci()[1]
	if focus ~= _G.WorldFrame then
		return false
	end
	if UnitExists("mouseover") then
		return false
	end

	local tooltip = _G.GameTooltip
	if tooltip:IsShown() and tooltip:GetOwner() == _G.UIParent then
		return false
	end

	return true
end

local function TryEasyCast()
	if InCombatLockdown() or channeling or GetNumLootItems() > 0 or CursorHasItem() then
		return
	end
	if not IsOverOpenWorld() then
		return
	end

	local _, spellName = GetFishingSpell()
	if not spellName then
		return
	end

	-- The second press would otherwise turn the camera until its release
	if IsMouselooking() then
		MouselookStop()
	end

	castButton:SetAttribute("spell", spellName)
	SetOverrideBindingClick(castButton, true, "BUTTON2", BUTTON_NAME)
	bindingSet = true
	C_Timer_After(BINDING_LIFETIME, OnCastButtonPostClick)
	Debug("Easy Cast armed", spellName)
end

local function OnGlobalMouseDown(button)
	if button ~= "RightButton" then
		lastRightClick = nil
		return
	end

	local now = GetTime()
	local previous = lastRightClick
	lastRightClick = now

	if previous then
		local gap = now - previous
		if gap >= DOUBLE_CLICK_MIN and gap <= DOUBLE_CLICK_MAX then
			lastRightClick = nil
			TryEasyCast()
		end
	end
end

-------------------------------------------------------------------------------
--  Session
-------------------------------------------------------------------------------
local function CancelIdleTimer()
	if idleTimer then
		idleTimer:Cancel()
		idleTimer = nil
	end
end

local function StopSession(reason, inCombatStart)
	CancelIdleTimer()
	channeling = false
	lastRightClick = nil

	if not sessionActive then
		return
	end
	sessionActive = false

	owner:UnregisterEvent("GLOBAL_MOUSE_DOWN")
	ClearCastBinding(inCombatStart)
	if soundBoosted then
		RestoreSound()
	end

	Debug("Session stopped", reason)
end

local function StartSession()
	CancelIdleTimer()

	if not sessionActive then
		sessionActive = true
		if DB().easyCast then
			owner:RegisterEvent("GLOBAL_MOUSE_DOWN")
		end
		Debug("Session started")
	end

	BoostSound()
end

local function StartIdleTimer()
	CancelIdleTimer()
	idleTimer = C_Timer_NewTimer(DB().timeout, function()
		idleTimer = nil
		StopSession("idle")
	end)
end

local function OnEvent(_, event, ...)
	if event == "GLOBAL_MOUSE_DOWN" then
		OnGlobalMouseDown(...)
	elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
		local _, _, spellID = ...
		if IsFishingSpell(spellID) then
			channeling = true
			StartSession()
		end
	elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		if channeling then
			channeling = false
			StartIdleTimer()
		end
	elseif event == "PLAYER_REGEN_DISABLED" then
		StopSession("combat", true)
	elseif event == "PLAYER_ENTERING_WORLD" then
		StopSession("loading screen")
	elseif event == "PLAYER_LOGOUT" then
		-- CVars written here are still saved with the logout
		StopSession("logout")
	end
end

local function SetEvents(on)
	if on then
		owner:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
		owner:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
		owner:RegisterEvent("PLAYER_REGEN_DISABLED")
		owner:RegisterEvent("PLAYER_ENTERING_WORLD")
		owner:RegisterEvent("PLAYER_LOGOUT")
	else
		owner:UnregisterAllEvents()
	end
end

-- Login and the options share this path
function module:Fishing()
	local db = DB()
	local on = db.enable == true

	-- The last session ended without restoring the sound (crash, /reload mid-session)
	if not soundBoosted and E.global.mui.fishing.savedSound then
		RestoreSound()
	end

	if on and not owner then
		owner = CreateFrame("Frame")
		owner:SetScript("OnEvent", OnEvent)
		BuildCastButton()
	end

	if not owner then
		return
	end

	if on ~= enabled then
		enabled = on
		if not on then
			StopSession("disabled")
		end
		SetEvents(on)
	elseif sessionActive then
		-- Options changed mid-session
		if db.easyCast then
			owner:RegisterEvent("GLOBAL_MOUSE_DOWN")
		else
			owner:UnregisterEvent("GLOBAL_MOUSE_DOWN")
			ClearCastBinding()
		end
		if db.sound then
			BoostSound()
		elseif soundBoosted then
			RestoreSound()
		end
	end
end

module:AddCallback("Fishing")
