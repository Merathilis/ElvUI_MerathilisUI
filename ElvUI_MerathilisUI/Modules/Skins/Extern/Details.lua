local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local WS = W:GetModule("Skins")

local _G = _G
local next, wipe = next, wipe
local floor, min, max = floor, min, max
local tinsert = tinsert

local C_Timer_NewTimer = C_Timer.NewTimer
local CreateColor = CreateColor
local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
local IsInInstance = IsInInstance

local Details = _G.Details

local classes = {
	["WARRIOR"] = true,
	["PALADIN"] = true,
	["HUNTER"] = true,
	["MONK"] = true,
	["ROGUE"] = true,
	["PRIEST"] = true,
	["DEATHKNIGHT"] = true,
	["SHAMAN"] = true,
	["MAGE"] = true,
	["WARLOCK"] = true,
	["DRUID"] = true,
	["DEMONHUNTER"] = true,
	["EVOKER"] = true,
}

local function GetActorClass(actor)
	local class = actor and actor.class and actor:class()
	if class and E:NotSecretValue(class) then
		return class
	end
end

-- Details refreshes its rows several times a second in combat. The class colors are built
-- once per class, other bars share two colors (SetGradient copies the values right away).
local classGradients = {}
local otherMin, otherMax = CreateColor(0, 0, 0, 0.9), CreateColor(0, 0, 0, 0.9)

local function GetClassGradient(class)
	local gradient = classGradients[class]
	if not gradient then
		local left, right = F.GradientColorsDetails(class)
		gradient = {
			CreateColor(left.r, left.g, left.b, left.a),
			CreateColor(right.r, right.g, right.b, right.a),
		}
		classGradients[class] = gradient
	end
	return gradient[1], gradient[2]
end

local function SetBarGradient(row, r, g, b)
	if E:IsSecretValue(r) then
		return
	end

	local class = GetActorClass(row.minha_tabela)
	if class and classes[class] then
		row.textura:SetGradient("Horizontal", GetClassGradient(class))
	else
		otherMin:SetRGBA(r - 0.5, g - 0.5, b - 0.5, 0.9)
		otherMax:SetRGBA(r + 0.2, g + 0.2, b + 0.2, 0.9)
		row.textura:SetGradient("Horizontal", otherMin, otherMax)
	end
end

local function GradientBars()
	hooksecurefunc(Details, "InstanceRefreshRows", function(instancia)
		if instancia.barras and instancia.barras[1] then
			for _, row in next, instancia.barras do
				if row and row.textura and not row.textura.__MERSkin then
					hooksecurefunc(row.textura, "SetVertexColor", function(_, r, g, b)
						SetBarGradient(row, r, g, b)
					end)
					row.textura.__MERSkin = true
				end
			end
		end
	end)
end

-- The finished gradient text per class and raw Details text, so a row refresh with the same
-- name does no string work at all. Two caches for the shortened and the full name, capped.
local NAME_CACHE_LIMIT = 300
local nameCaches = { full = {}, short = {} }
local nameCacheSize = 0

local function GetCachedGradientName(rawText, class, shorten)
	local cache = nameCaches[shorten and "short" or "full"]
	local byClass = cache[class]
	local result = byClass and byClass[rawText]
	if result then
		return result
	end

	local name = E:StripString(rawText)
	if shorten then
		name = F:ShortenString(name, 10, true)
	end
	result = F.GradientName(name, class)

	if nameCacheSize >= NAME_CACHE_LIMIT then
		wipe(nameCaches.full)
		wipe(nameCaches.short)
		nameCacheSize = 0
	end
	if not byClass then
		byClass = {}
		cache[class] = byClass
	end
	byClass[rawText] = result
	nameCacheSize = nameCacheSize + 1

	return result
end

-- In combat Details shows secret names, those can't be stripped, shortened or cached
local function SetGradientName(line, db)
	local fontString = line and line.lineText1
	local class = line and GetActorClass(line.minha_tabela)
	if not fontString or not class then
		return
	end

	local name = fontString:GetText()
	if E:NotSecretValue(name) then
		if not name then
			return
		end

		local shorten = db.use_multi_fontstrings and db.use_auto_align_multi_fontstrings
		fontString:SetText(GetCachedGradientName(name, class, shorten))
	else
		fontString:SetText(F.GradientName(name, class))
	end
	fontString:SetShadowOffset(2, -2)
end

local function GradientNames()
	hooksecurefunc(Details.atributo_damage, "RefreshLine", function(_, instance, lineContainer, whichRowLine)
		SetGradientName(lineContainer[whichRowLine], instance)
	end)

	hooksecurefunc(Details.atributo_heal, "RefreshLine", function(_, instance, _, whichRowLine)
		SetGradientName(instance.barras[whichRowLine], instance)
	end)
end

local WINDOW_BASE_Y = 49
local WINDOW_GAP = 20
local MAX_WINDOWS = 5
local DEFAULT_WIDTH = 340
local DEFAULT_HEIGHT = 144

local function MigrateEmbedSizes()
	local db = E.private.mui.skins.embed
	if not (db.width or db.height) then
		return
	end

	local width, height = db.width or DEFAULT_WIDTH, db.height or DEFAULT_HEIGHT
	db.sizes = db.sizes or {}
	for index = 1, MAX_WINDOWS do
		db.sizes[index] = db.sizes[index] or {}
		db.sizes[index].width = db.sizes[index].width or width
		db.sizes[index].height = db.sizes[index].height or height
	end

	db.width = nil
	db.height = nil
end

local function GetEmbedWindowCount()
	return E.private.mui.skins.embed.windows or 1
end

local function GetEmbedWindowSize(index)
	local size = E.private.mui.skins.embed.sizes and E.private.mui.skins.embed.sizes[index]
	return (size and size.width) or DEFAULT_WIDTH, (size and size.height) or DEFAULT_HEIGHT
end

local function GetWindowOffset(index)
	local offset = WINDOW_BASE_Y
	for i = 1, index - 1 do
		local _, height = GetEmbedWindowSize(i)
		offset = offset + height + WINDOW_GAP
	end
	return offset
end

-- Slide animation: the embedded windows leave over the screen edge in the toggle direction
-- instead of vanishing. Only baseframe is moved, rowframe and the click overlay are its
-- siblings with SetAllPoints on it, so they follow. Details doesn't save the position on
-- its own while the windows are locked, and the original anchor is put back at the end.
local SLIDE_MARGIN = 6
local TITLE_SPACE = 20

local slideInstances = {}
local sliding = {}
local skipAnimation = false

local function GetSlideDB()
	return E.private.mui.skins.embed.slide
end

local function IsSlideEnabled()
	local db = GetSlideDB()
	return db and db.enable and not skipAnimation
end

local function GetSlideOffset(frame)
	local left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
	if not (left and right and top and bottom) then
		return
	end

	-- SetPoint offsets are in the frame's own scale, the screen edges in E.UIParent's
	local ratio = E.UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
	local direction = E.private.mui.skins.embed.toggleDirection
	if direction == 2 then
		return -(right + SLIDE_MARGIN), 0
	elseif direction == 3 then
		return 0, -(top + TITLE_SPACE + SLIDE_MARGIN)
	elseif direction == 4 then
		return 0, E.UIParent:GetTop() * ratio - bottom + SLIDE_MARGIN
	end
	return E.UIParent:GetRight() * ratio - left + SLIDE_MARGIN, 0
end

local function CreateSlideState(instance)
	local frame = instance.baseframe
	if frame:GetNumPoints() ~= 1 then
		return
	end

	local dx, dy = GetSlideOffset(frame)
	if not dx then
		return
	end

	-- Details clamps its windows to the screen, that would stop them at the edge
	local clamped = frame:IsClampedToScreen()
	frame:SetClampedToScreen(false)

	local point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
	return {
		point = point,
		relativeTo = relativeTo,
		relativePoint = relativePoint,
		x = x,
		y = y,
		dx = dx,
		dy = dy,
		clamped = clamped,
		-- one screen pixel in the frame's units, the steps snap to it so the edges don't shimmer
		pixel = PixelUtil.GetPixelToUIUnitFactor() / frame:GetEffectiveScale(),
		progress = 0,
		target = 0,
	}
end

local function ApplySlideOffset(instance, state)
	local progress = state.progress
	local eased = progress * progress * (3 - 2 * progress)
	local pixel = state.pixel
	instance.baseframe:SetPoint(
		state.point,
		state.relativeTo,
		state.relativePoint,
		state.x + floor(state.dx * eased / pixel + 0.5) * pixel,
		state.y + floor(state.dy * eased / pixel + 0.5) * pixel
	)
end

local function FinishSlide(instance, state)
	instance.__merSlide = nil
	if state.target == 1 then
		instance:HideWindow()
	end

	instance.baseframe:SetPoint(state.point, state.relativeTo, state.relativePoint, state.x, state.y)
	instance.baseframe:SetClampedToScreen(state.clamped)

	if state.target == 1 then
		instance.baseframe.openButton:Show()
	end
end

local slideDriver = CreateFrame("Frame")
slideDriver:Hide()
slideDriver:SetScript("OnUpdate", function(self, elapsed)
	local db = GetSlideDB()
	local step = elapsed / max(db and db.duration or 0.35, 0.05)

	for instance, state in next, sliding do
		if state.target > state.progress then
			state.progress = min(state.progress + step, 1)
		else
			state.progress = max(state.progress - step, 0)
		end
		ApplySlideOffset(instance, state)

		if state.progress == state.target then
			sliding[instance] = nil
			FinishSlide(instance, state)
		end
	end

	if not next(sliding) then
		self:Hide()
	end
end)

local function StartSlide(instance, state, from, to)
	state.progress = from
	state.target = to
	instance.__merSlide = state
	sliding[instance] = state
	ApplySlideOffset(instance, state)
	slideDriver:Show()
end

local function IsSlidingOut(instance)
	local state = instance.__merSlide
	return state and state.target == 1
end

local function ShowMeter(instance)
	local open = instance.baseframe.openButton
	open:Hide()

	local state = instance.__merSlide
	if state then
		state.target = 0
		slideDriver:Show()
		return
	end

	if not instance.ativa then
		instance:ShowWindow()
	end

	if IsSlideEnabled() then
		state = CreateSlideState(instance)
		if state then
			StartSlide(instance, state, 1, 0)
		end
	end
end

local function HideMeter(instance)
	local open = instance.baseframe.openButton

	local state = instance.__merSlide
	if state then
		open:Hide()
		state.target = 1
		slideDriver:Show()
		return
	end

	if instance.ativa and IsSlideEnabled() then
		state = CreateSlideState(instance)
		if state then
			open:Hide()
			StartSlide(instance, state, 0, 1)
			return
		end
	end

	instance:HideWindow()
	open:Show()
end

-- Automatic slide in/out for every embedded window
local hideTimer

local function IsEmbeddedWindow(instance)
	return instance:GetId() <= GetEmbedWindowCount()
end

local function IsInSlideInstance()
	local inInstance, instanceType = IsInInstance()
	return inInstance and instanceType ~= "none"
end

local function IsMouseOverMeter()
	for _, instance in next, slideInstances do
		local frame = instance.baseframe
		if instance.ativa and frame:IsVisible() and frame:IsMouseOver(TITLE_SPACE, 0, 0, 0) then
			return true
		end
	end
end

local function ShowAllMeters()
	for _, instance in next, slideInstances do
		if IsEmbeddedWindow(instance) and (not instance.ativa or IsSlidingOut(instance)) then
			ShowMeter(instance)
		end
	end
end

local function HideAllMeters()
	for _, instance in next, slideInstances do
		if IsEmbeddedWindow(instance) and instance.ativa and not IsSlidingOut(instance) then
			HideMeter(instance)
		end
	end
end

local function CancelHideTimer()
	if hideTimer then
		hideTimer:Cancel()
		hideTimer = nil
	end
end

local function TryAutoHide()
	hideTimer = nil

	local db = GetSlideDB()
	if not db.combatHide or InCombatLockdown() then
		return
	end
	if db.keepInInstance and IsInSlideInstance() then
		return
	end
	if IsMouseOverMeter() then
		hideTimer = C_Timer_NewTimer(1, TryAutoHide)
		return
	end

	HideAllMeters()
end

local autoFrame = CreateFrame("Frame")
autoFrame:SetScript("OnEvent", function(_, event)
	local db = GetSlideDB()
	if event == "PLAYER_REGEN_DISABLED" then
		CancelHideTimer()
		if db.combatShow then
			ShowAllMeters()
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		CancelHideTimer()
		hideTimer = C_Timer_NewTimer(db.hideDelay or 5, TryAutoHide)
	elseif db.keepInInstance and IsInSlideInstance() then
		CancelHideTimer()
		ShowAllMeters()
	end
end)

function module:UpdateDetailsSlide()
	local db = GetSlideDB()
	local embedded = E.private.mui.skins.embed.enable and db

	autoFrame:UnregisterAllEvents()
	CancelHideTimer()

	if embedded and db.combatShow then
		autoFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
	end
	if embedded and db.combatHide then
		autoFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
		autoFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
	end
	if embedded and db.keepInInstance then
		autoFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
		autoFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	end

	self:RefreshToggleDirection()
end

local function SetupInstance(instance)
	if instance.skinned then
		return
	end

	if not instance.baseframe then
		instance:ShowWindow()
		instance.wasHidden = true
	end

	instance.baseframe:CreateBackdrop("Transparent")
	instance.baseframe.backdrop:SetPoint("TOPLEFT", -1, 18)
	WS:CreateBackdropShadow(instance.baseframe)

	if IsEmbeddedWindow(instance) then
		local open, close = module:CreateToggle(instance.baseframe)
		open:HookScript("OnClick", function()
			ShowMeter(instance)
		end)
		close:HookScript("OnClick", function()
			HideMeter(instance)
		end)
		tinsert(slideInstances, instance)

		if instance.wasHidden then
			skipAnimation = true
			close:Click()
			skipAnimation = false
		end
	end

	instance.skinned = true
end

local function EmbedWindow(instance, x, y, width, height)
	if not instance.baseframe then
		return
	end

	instance.baseframe:ClearAllPoints()
	instance.baseframe:SetPoint("BOTTOMRIGHT", E.UIParent, "BOTTOMRIGHT", x, y)
	instance:SetSize(width, height)
	instance:SaveMainWindowPosition()
	instance:RestoreMainWindowPosition()
	instance:LockInstance(true)
end

local function isDefaultOffset(offset)
	return offset and abs(offset) < 10
end

local function IsDefaultAnchor(instance)
	local frame = instance and instance.baseframe
	if not frame then
		return
	end
	local relF, _, relT, x, y = frame:GetPoint()

	return (relF == "CENTER" and relT == "CENTER" and isDefaultOffset(x) and isDefaultOffset(y))
end

function module:ResetDetailsAnchor(force)
	if not Details then
		return
	end

	local instance1 = Details:GetInstance(1)
	if not instance1 or not (force or IsDefaultAnchor(instance1)) then
		return instance1
	end

	local windows = GetEmbedWindowCount()

	for index = 1, windows do
		local instance = Details:GetInstance(index)
		if instance then
			local width, height = GetEmbedWindowSize(index)
			EmbedWindow(instance, -3, GetWindowOffset(index), width, height)
		end
	end

	return instance1
end

function module:ResetEmbedDefaults()
	local db = E.private.mui.skins.embed
	db.windows = 1
	db.sizes = {}
	for index = 1, MAX_WINDOWS do
		db.sizes[index] = { width = DEFAULT_WIDTH, height = DEFAULT_HEIGHT }
	end

	self:ResetDetailsAnchor(true)
end

local function ReskinDetails()
	MigrateEmbedSizes()

	local windows = GetEmbedWindowCount()

	Details.tabela_instancias = Details.tabela_instancias or {}
	Details.instances_amount = max(Details.instances_amount or 5, windows)

	local index = 1
	local instance = Details:GetInstance(index)
	while instance do
		SetupInstance(instance)
		index = index + 1
		instance = Details:GetInstance(index)
	end

	-- Reanchor
	local instance1 = module:ResetDetailsAnchor()

	local listener = Details:CreateEventListener()
	listener:RegisterEvent("DETAILS_INSTANCE_OPEN")
	function listener:OnDetailsEvent(event, openedInstance)
		if event == "DETAILS_INSTANCE_OPEN" then
			if not openedInstance.skinned then
				local id = openedInstance:GetId()
				if id > 1 and id <= GetEmbedWindowCount() then
					local width, height = GetEmbedWindowSize(id)
					EmbedWindow(openedInstance, -3, GetWindowOffset(id), width, height)
				end
			end
			SetupInstance(openedInstance)
		end
	end

	-- Reset to one window
	Details.OpenWelcomeWindow = function()
		if instance1 then
			local width, height = GetEmbedWindowSize(1)
			EmbedWindow(instance1, -3, 24, width, height)
		end
	end

	module:UpdateDetailsSlide()
end

function module:Details()
	if not E.private.mui.skins.addonSkins.enable then
		return
	end

	local db = E.private.mui.skins.addonSkins.dt
	if db and db.enable then
		if db.gradientBars then
			GradientBars()
		end
		if db.gradientName then
			GradientNames()
		end
	end

	if E.private.mui.skins.embed and E.private.mui.skins.embed.enable then
		ReskinDetails()
	end
end

module:AddCallbackForAddon("Details")
