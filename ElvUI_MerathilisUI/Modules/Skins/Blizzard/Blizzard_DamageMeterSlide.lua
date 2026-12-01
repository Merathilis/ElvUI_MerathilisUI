local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_DamageMeter") ---@type DamageMeter
local S = MER:GetModule("MER_Skins") ---@type Skins

-- Slide animation for Blizzard's damage meter, the counterpart of the Details embed slide.
-- The meter is an Edit Mode system: nothing here moves, shows or hides its frames or writes
-- to their tables. The session windows only get native Translation animations, the two
-- toggle tabs are our own frames.

local _G = _G

local C_Timer_NewTimer = C_Timer.NewTimer
local CreateFrame = CreateFrame
local EventRegistry = EventRegistry
local InCombatLockdown = InCombatLockdown
local IsInInstance = IsInInstance

local SLIDE_MARGIN = 6
local MIN_DURATION = 0.01

local TAB_LAYOUT = {
	RIGHT = { close = ">", open = "<", width = 20, height = 80, accent = "LEFT" },
	LEFT = { close = "<", open = ">", width = 20, height = 80, accent = "RIGHT" },
	DOWN = { close = "∨", open = "∧", width = 80, height = 20, accent = "TOP" },
	UP = { close = "∧", open = "∨", width = 80, height = 20, accent = "BOTTOM" },
}

local anims = {}
local slidOut = false
local editing = false
local closeButton, openButton
local hideTimer

local function GetDB()
	return E.private.mui.skins.blizzard.damageMeter.slide
end

local function GetMeter()
	return _G.DamageMeter
end

local function GetPrimaryWindow()
	local meter = GetMeter()
	return meter and meter:GetPrimarySessionWindow()
end

local function GetDirection()
	local direction = GetDB().direction
	if direction ~= "AUTO" then
		return direction
	end

	-- Auto picks the nearer side edge of the screen
	local window = GetPrimaryWindow()
	local x = window and window:GetCenter()
	if x and x * window:GetEffectiveScale() < E.UIParent:GetCenter() * E.UIParent:GetEffectiveScale() then
		return "LEFT"
	end
	return "RIGHT"
end

local function GetSlideOffset(window, direction)
	local left, right, top, bottom = window:GetLeft(), window:GetRight(), window:GetTop(), window:GetBottom()
	if not (left and right and top and bottom) then
		return 0, 0
	end

	-- Translation offsets are in the window's own scale, the screen edges in E.UIParent's
	local ratio = E.UIParent:GetEffectiveScale() / window:GetEffectiveScale()
	if direction == "LEFT" then
		return -(right + SLIDE_MARGIN), 0
	elseif direction == "DOWN" then
		return 0, -(top + SLIDE_MARGIN)
	elseif direction == "UP" then
		return 0, E.UIParent:GetTop() * ratio - bottom + SLIDE_MARGIN
	end
	return E.UIParent:GetRight() * ratio - left + SLIDE_MARGIN, 0
end

local function GetDuration()
	return GetDB().duration or 0.35
end

-- Two groups per window. Out: the move, then a long idle step the group is paused in,
-- so the window stays off-screen until the next slide in. In: a jump to the off-screen
-- offset, then the move back, which ends at no offset at all.
local function GetAnim(window)
	local anim = anims[window]
	if anim then
		return anim
	end

	anim = {}

	anim.out = window:CreateAnimationGroup()
	anim.move = anim.out:CreateAnimation("Translation")
	anim.move:SetOrder(1)
	anim.move:SetSmoothing("IN_OUT")
	anim.move:SetScript("OnFinished", function()
		anim.out:Pause()
	end)
	local idle = anim.out:CreateAnimation("Translation")
	idle:SetOrder(2)
	idle:SetOffset(0, 0)
	idle:SetDuration(3600)

	anim.into = window:CreateAnimationGroup()
	anim.jump = anim.into:CreateAnimation("Translation")
	anim.jump:SetOrder(1)
	anim.jump:SetDuration(MIN_DURATION)
	anim.back = anim.into:CreateAnimation("Translation")
	anim.back:SetOrder(2)
	anim.back:SetSmoothing("IN_OUT")

	anims[window] = anim
	return anim
end

local function SlideWindowOut(window, instant)
	local anim = GetAnim(window)
	anim.into:Stop()
	anim.out:Stop()

	anim.move:SetOffset(GetSlideOffset(window, GetDirection()))
	anim.move:SetDuration(instant and MIN_DURATION or GetDuration())
	anim.out:Play()
end

local function SlideWindowIn(window, instant)
	local anim = GetAnim(window)
	anim.out:Stop()
	anim.into:Stop()

	if instant then
		return
	end

	local dx, dy = GetSlideOffset(window, GetDirection())
	anim.jump:SetOffset(dx, dy)
	anim.back:SetOffset(-dx, -dy)
	anim.back:SetDuration(GetDuration())
	anim.into:Play()
end

local function ForEachShownWindow(func, ...)
	local meter = GetMeter()
	if not meter then
		return
	end

	meter:ForEachSessionWindow(function(window, ...)
		if window:IsShown() then
			func(window, ...)
		end
	end, ...)
end

local function UpdateAccent(button, side)
	local accent = button.merAccent
	if not accent then
		accent = button:CreateTexture(nil, "OVERLAY")
		accent:SetTexture(E.media.blankTex)
		button.merAccent = accent
	end

	accent:SetVertexColor(F.r, F.g, F.b)
	accent:ClearAllPoints()
	if side == "LEFT" or side == "RIGHT" then
		local inset = side == "LEFT" and 1 or -1
		accent:SetPoint("TOP" .. side, button, "TOP" .. side, inset, -1)
		accent:SetPoint("BOTTOM" .. side, button, "BOTTOM" .. side, inset, 1)
		accent:SetWidth(2)
	else
		local inset = side == "BOTTOM" and 1 or -1
		accent:SetPoint(side .. "LEFT", button, side .. "LEFT", 1, inset)
		accent:SetPoint(side .. "RIGHT", button, side .. "RIGHT", -1, inset)
		accent:SetHeight(2)
	end
end

local function UpdateTabs()
	local meter = GetMeter()
	local window = GetPrimaryWindow()
	if not (closeButton and meter and window) then
		return
	end

	local direction = GetDirection()
	local layout = TAB_LAYOUT[direction]

	-- The close tab is a child of the primary window, so it slides along with it
	closeButton:SetParent(window)
	closeButton:SetFrameLevel(window:GetFrameLevel() + 10)
	closeButton:SetSize(layout.width, layout.height)
	closeButton.text:SetText(layout.close)
	closeButton:ClearAllPoints()
	if direction == "RIGHT" then
		closeButton:SetPoint("RIGHT", window, "LEFT", -2, 0)
	elseif direction == "LEFT" then
		closeButton:SetPoint("LEFT", window, "RIGHT", 2, 0)
	elseif direction == "DOWN" then
		closeButton:SetPoint("BOTTOM", window, "TOP", 0, 2)
	else
		closeButton:SetPoint("TOP", window, "BOTTOM", 0, -2)
	end

	-- The open tab waits at the screen edge, level with where the window left
	local cx, cy = window:GetCenter()
	local scale = window:GetEffectiveScale() / E.UIParent:GetEffectiveScale()
	local width, height = E.UIParent:GetSize()
	openButton:SetSize(layout.width, layout.height)
	openButton.text:SetText(layout.open)
	openButton:ClearAllPoints()
	if cx and (direction == "RIGHT" or direction == "LEFT") then
		openButton:SetPoint(direction, E.UIParent, direction, 0, cy * scale - height / 2)
	elseif cx then
		local edge = direction == "UP" and "TOP" or "BOTTOM"
		openButton:SetPoint(edge, E.UIParent, edge, cx * scale - width / 2, 0)
	end
	UpdateAccent(openButton, layout.accent)

	local shown = meter:IsShown() and not editing
	closeButton:SetShown(shown and not slidOut)
	openButton:SetShown(shown and slidOut)
end

local function SlideAllOut(instant)
	slidOut = true
	ForEachShownWindow(SlideWindowOut, instant)
	UpdateTabs()
end

local function SlideAllIn(instant)
	slidOut = false
	ForEachShownWindow(SlideWindowIn, instant)
	UpdateTabs()
end

local function CreateTab()
	local button = CreateFrame("Button", nil, E.UIParent)
	button:SetFrameStrata("MEDIUM")
	button.text = button:CreateFontString(nil, "OVERLAY")
	button.text:FontTemplate(nil, 18)
	button.text:SetAllPoints()
	S:ReskinMenuButton(button)
	button:Hide()
	return button
end

-- Automatic slide in/out
local function CancelHideTimer()
	if hideTimer then
		hideTimer:Cancel()
		hideTimer = nil
	end
end

local function IsInSlideInstance()
	local inInstance, instanceType = IsInInstance()
	return inInstance and instanceType ~= "none"
end

local function IsMouseOverMeter()
	local over = false
	ForEachShownWindow(function(window)
		if window:IsMouseOver() then
			over = true
		end
	end)
	return over
end

local function TryAutoHide()
	hideTimer = nil

	local db = GetDB()
	local meter = GetMeter()
	if not db.combatHide or InCombatLockdown() or editing or slidOut or not (meter and meter:IsShown()) then
		return
	end
	if db.keepInInstance and IsInSlideInstance() then
		return
	end
	if IsMouseOverMeter() then
		hideTimer = C_Timer_NewTimer(1, TryAutoHide)
		return
	end

	SlideAllOut()
end

local autoFrame = CreateFrame("Frame")
autoFrame:SetScript("OnEvent", function(_, event)
	local db = GetDB()
	if event == "PLAYER_REGEN_DISABLED" then
		CancelHideTimer()
		if db.combatShow and slidOut and not editing then
			SlideAllIn()
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		CancelHideTimer()
		hideTimer = C_Timer_NewTimer(db.hideDelay or 5, TryAutoHide)
	elseif db.keepInInstance and slidOut and not editing and IsInSlideInstance() then
		CancelHideTimer()
		SlideAllIn()
	end
end)

function module:UpdateSlide()
	local db = GetDB()
	local active = db.enable and closeButton

	autoFrame:UnregisterAllEvents()
	CancelHideTimer()

	if active and db.combatShow then
		autoFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
	end
	if active and db.combatHide then
		autoFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
		autoFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
	end
	if active and db.keepInInstance then
		autoFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
		autoFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	end

	-- A changed direction would leave the windows in the wrong place, so they come back first
	if active then
		SlideAllIn(true)
	end
end

local function SetupSlide()
	local meter = GetMeter()
	if not meter or closeButton then
		return
	end

	closeButton = CreateTab()
	closeButton:HookScript("OnClick", function()
		SlideAllOut()
	end)

	openButton = CreateTab()
	openButton:HookScript("OnClick", function()
		SlideAllIn()
	end)

	-- The game shows the meter on its own (combat, group, settings): it slides in from the
	-- edge then, or stays out if it was slid out before
	meter:HookScript("OnShow", function()
		if editing then
			return
		end
		if slidOut then
			ForEachShownWindow(SlideWindowOut, true)
		else
			ForEachShownWindow(SlideWindowIn)
		end
		UpdateTabs()
	end)
	meter:HookScript("OnHide", UpdateTabs)

	EventRegistry:RegisterCallback("EditMode.Enter", function()
		editing = true
		SlideAllIn(true)
	end, module)
	EventRegistry:RegisterCallback("EditMode.Exit", function()
		editing = false
		UpdateTabs()
	end, module)

	module:UpdateSlide()
end

function module:InitializeSlide()
	if not GetDB().enable then
		return
	end

	F.Event.ContinueOnAddOnLoaded("Blizzard_DamageMeter", SetupSlide)
end
