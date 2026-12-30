local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Nameplates")
local NP = E:GetModule("NamePlates")

local hooksecurefunc = hooksecurefunc
local max = max
local pairs = pairs
local strfind = strfind
local strlower = strlower

local C_NamePlateManager_SetNamePlateHitTestInsets = C_NamePlateManager
	and C_NamePlateManager.SetNamePlateHitTestInsets
local C_Timer_After = C_Timer.After
local CreateFrame = CreateFrame

local NamePlateType = Enum.NamePlateType

--[[
	Click Area

	ElvUI anchors the clickable area of a nameplate to its own frame, which has the
	size set under Clickable Size. Its oUF driver also sets hit test insets of -10000
	though. Negative insets grow the area up to the bounds of the base nameplate, so
	the whole base plate (always 200x30) is clickable and the setting does nothing.

	Insets of 0 leave the area as it is anchored. Clicks end at the bounds of the base
	plate, so that one grows with the largest clickable size.

	Blizzard sets the plate size and the anchors of the area again when a nameplate
	CVar or the display size changes. Both can't be changed in combat.
--]]

local BASE_WIDTH, BASE_HEIGHT = 200, 30 -- what ElvUI's oUF uses without a size

local eventFrame
local hooked
local applied
local pending

local function IsEnabled()
	return E.db.mui.nameplates.clickArea.enable
end

local function Apply()
	local driver = NP.PlateDriver
	if not driver or not IsEnabled() then
		return
	end

	local size = NP.db.clickSize
	local width = max(BASE_WIDTH, size.personalWidth, size.friendlyWidth, size.enemyWidth)
	local height = max(BASE_HEIGHT, size.personalHeight, size.friendlyHeight, size.enemyHeight)

	-- Sets the insets of ElvUI again as well, ours have to come after it
	driver:SetSize(width, height)
	applied = true

	-- Click Through keeps the insets of ElvUI, they shrink the area to nothing
	local clickThrough = NP.db.clickThrough
	if not clickThrough.enemy then
		C_NamePlateManager_SetNamePlateHitTestInsets(NamePlateType.Enemy, 0, 0, 0, 0)
	end
	if not clickThrough.friendly then
		C_NamePlateManager_SetNamePlateHitTestInsets(NamePlateType.Friendly, 0, 0, 0, 0)
	end

	-- New plates get their anchors from ElvUI, the existing ones may have Blizzard's
	for nameplate in pairs(NP.Plates) do
		local plate = nameplate:GetParent()
		if plate and plate.SetAllHitTestPoints and plate:CanChangeHitTestPoints() then
			plate:ClearAllHitTestPoints()
			plate:SetAllHitTestPoints(nameplate)
		end
	end
end

local function Run()
	pending = nil
	Apply()
end

-- One update for a series of changes, on the next frame so Blizzard is done by then
local function QueueApply()
	if pending then
		return
	end

	pending = true
	C_Timer_After(0, function()
		F.Event.ContinueOutOfCombat(Run)
	end)
end

local function OnEvent(_, event, cvar)
	if event == "CVAR_UPDATE" and not (cvar and strfind(strlower(cvar), "^nameplate")) then
		return
	end

	QueueApply()
end

function module:UpdateClickArea()
	if not E.Modern or not C_NamePlateManager_SetNamePlateHitTestInsets then
		return
	end

	if IsEnabled() then
		if not hooked then
			hooked = true
			-- Runs on login, after a profile change and for every change of the size or Click Through
			hooksecurefunc(NP, "SetNamePlateClickThrough", function()
				if IsEnabled() then
					QueueApply()
				end
			end)
		end

		if not eventFrame then
			eventFrame = CreateFrame("Frame")
			eventFrame:SetScript("OnEvent", OnEvent)
		end
		eventFrame:RegisterEvent("CVAR_UPDATE")
		eventFrame:RegisterEvent("DISPLAY_SIZE_CHANGED")

		QueueApply()
	else
		if eventFrame then
			eventFrame:UnregisterAllEvents()
		end

		if applied then
			applied = nil
			F.Event.ContinueOutOfCombat(function()
				-- Also brings the insets of ElvUI back
				if not IsEnabled() and NP.PlateDriver then
					NP.PlateDriver:SetSize(BASE_WIDTH, BASE_HEIGHT)
				end
			end)
		end
	end
end

function module:ClickArea()
	module:UpdateClickArea()
end
