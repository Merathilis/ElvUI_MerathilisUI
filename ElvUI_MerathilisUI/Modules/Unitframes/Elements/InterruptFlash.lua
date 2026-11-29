local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_UnitFrames")
local UF = E:GetModule("UnitFrames")

local CreateFrame = CreateFrame
local hooksecurefunc = hooksecurefunc
local max = math.max
local pairs = pairs
local pcall = pcall
local type = type
local UnitClassFromGUID = UnitClassFromGUID
local UnitNameFromGUID = UnitNameFromGUID

local INTERRUPTED = INTERRUPTED

local MAX_ARENA_FRAMES = 5
local MAX_BOSS_FRAMES = 8

--[[
	Interrupt Flash

	Shared by the MerathilisUI unitframe and nameplate castbars. Blizzard's own
	interrupt effects on an interrupted cast: the red outer glow that flashes
	and fades over a second, and the short shake of the bar.

	oUF already fills the bar and holds it for ElvUI's "Time To Hold". With the
	default hold of 0 the bar hides at once, so the glow lives on the castbar's
	parent and plays on its own.

	The interrupter GUID can be a secret value: only type() tests it, and the
	name and class go straight into SetFormattedText / ElvUI's secret-safe
	GetCasterColor.
--]]

local IF = {
	-- 444x50, drawn at half size around Blizzard's 209x11 castbar
	ATLAS = "cast_interrupt_outerglow",
	OUTSET_X = 7,
	OUTSET_Y = 7,
	DURATION = 1,
}
MER.InterruptFlash = IF

---Fades the glow from full to none
---@param f Frame
---@return AnimationGroup
function IF:CreateGlowAnim(f)
	local ag = f:CreateAnimationGroup()
	ag:SetToFinalAlpha(true)

	local fade = ag:CreateAnimation("Alpha")
	fade:SetDuration(self.DURATION)
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0)

	ag:SetScript("OnFinished", function()
		f:Hide()
	end)

	return ag
end

---Blizzard's shake: four one pixel jumps 0.05s apart, back where it started
---@param f Region
---@return AnimationGroup
function IF:CreateShakeAnim(f)
	local ag = f:CreateAnimationGroup()

	local offsets = { { -1, 1 }, { 1, -2 }, { 1, 2 }, { -1, -1 } }
	for i, offset in pairs(offsets) do
		local move = ag:CreateAnimation("Translation")
		move:SetOrder(i)
		move:SetDuration(0)
		move:SetStartDelay(0.05)
		move:SetOffset(offset[1], offset[2])
	end

	return ag
end

---Seats the glow around target
---@param glow Frame
---@param target Region
function IF:PlaceGlow(glow, target)
	glow:ClearAllPoints()
	glow:SetPoint("TOPLEFT", target, "TOPLEFT", -self.OUTSET_X, self.OUTSET_Y)
	glow:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", self.OUTSET_X, -self.OUTSET_Y)
end

---"Interrupted [Name]" on the castbar text, the name class colored when wanted
---@param castbar table ElvUI castbar
---@param interruptedBy any GUID, may be secret
---@param classColor boolean
function IF:SetInterrupterText(castbar, interruptedBy, classColor)
	local text = castbar.Text
	if not text or type(interruptedBy) == "nil" then
		return
	end

	local ok, name = pcall(UnitNameFromGUID, interruptedBy)
	if not ok or type(name) == "nil" then
		return
	end

	local color = classColor and UF:GetCasterColor(UnitClassFromGUID(interruptedBy))
	if color then
		text:SetFormattedText("%s [|c%s%s|r]", INTERRUPTED, color, name)
	else
		text:SetFormattedText("%s [%s]", INTERRUPTED, name)
	end
end

local function Stop(fl)
	fl.glowAnim:Stop()
	fl.glow:Hide()
	if fl.shakeAnim then
		fl.shakeAnim:Stop()
	end
end

local function Play(fl, interruptedBy)
	if not fl.enabled then
		return
	end

	local db = fl.getDB()

	if db.glow then
		fl.glowAnim:Stop()
		fl.glow:Show()
		fl.glowAnim:Play()
	end

	if db.shake and fl.shakeAnim then
		fl.shakeAnim:Stop()
		fl.shakeAnim:Play()
	end

	-- ElvUI's nameplates have their own interrupter name option
	if fl.interrupter and db.interrupter and (fl.castbar.timeToHold or 0) > 0 then
		IF:SetInterrupterText(fl.castbar, interruptedBy, db.interrupterClassColor)
	end
end

local function Create(castbar, host, shakeTarget)
	local fl = { castbar = castbar }

	-- Behind the bar like Blizzard's, and outside of it, so it plays after the bar hid
	fl.glow = CreateFrame("Frame", nil, host)
	fl.glow:Hide()

	local tex = fl.glow:CreateTexture(nil, "BACKGROUND")
	tex:SetAtlas(IF.ATLAS)
	tex:SetBlendMode("ADD")
	tex:SetAllPoints()

	fl.glowAnim = IF:CreateGlowAnim(fl.glow)
	if shakeTarget then
		fl.shakeAnim = IF:CreateShakeAnim(shakeTarget)
	end

	local function OnInterrupted(_, _, _, interruptedBy)
		Play(fl, interruptedBy)
	end
	local function OnStart()
		Stop(fl)
	end

	-- ElvUI sets these callbacks once when it builds the castbar
	for key, func in pairs({
		PostCastInterrupted = OnInterrupted,
		PostCastStart = OnStart,
	}) do
		if castbar[key] then
			hooksecurefunc(castbar, key, func)
		else
			castbar[key] = func
		end
	end

	castbar.MER_InterruptFlash = fl
	return fl
end

---Turns the effects on a castbar on or off
---@param castbar table ElvUI castbar
---@param options table getDB (glow, shake, interrupter, interrupterClassColor), host
---	(parent of the glow), target (the glow goes around it), shakeTarget, interrupter
---	(whether the interrupter name is ours to write)
---@param enabled boolean
function IF:Configure(castbar, options, enabled)
	if not castbar then
		return
	end

	local fl = castbar.MER_InterruptFlash
	if not fl then
		if not enabled then
			return
		end
		fl = Create(castbar, options.host, options.shakeTarget)
	end

	fl.getDB = options.getDB
	fl.interrupter = options.interrupter
	fl.enabled = enabled

	if not enabled then
		Stop(fl)
	else
		-- The castbar can have its own strata (ElvUI's Frame Strata option)
		fl.glow:SetFrameStrata(castbar:GetFrameStrata())
		fl.glow:SetFrameLevel(max(castbar:GetFrameLevel() - 1, 0))
		IF:PlaceGlow(fl.glow, options.target)
	end
end

-- Unitframe integration
local UNITS = {
	player = true,
	target = true,
	focus = true,
	boss = true,
	arena = true,
}

local function GetUnitFrameDB()
	return E.db.mui.unitframes.interruptFlash
end

function module:Configure_InterruptFlash(frame)
	if not frame or not frame.Castbar then
		return
	end

	local unitType = frame.unitframeType
	if not UNITS[unitType] then
		return
	end

	local castbar = frame.Castbar
	local db = GetUnitFrameDB()
	-- The holder is a child of the castbar and hides with it, so the glow lives on
	-- the unitframe; the holder still takes in an attached icon
	IF:Configure(castbar, {
		getDB = GetUnitFrameDB,
		host = frame,
		target = castbar.Holder or castbar,
		shakeTarget = castbar,
		interrupter = true,
	}, db.enable and db.units[unitType])
end

function module:UpdateInterruptFlash()
	module:Configure_InterruptFlash(UF.player)
	module:Configure_InterruptFlash(UF.target)
	module:Configure_InterruptFlash(UF.focus)

	for i = 1, MAX_BOSS_FRAMES do
		module:Configure_InterruptFlash(UF["boss" .. i])
	end
	for i = 1, MAX_ARENA_FRAMES do
		module:Configure_InterruptFlash(UF["arena" .. i])
	end
end

function module:InterruptFlash()
	hooksecurefunc(UF, "Configure_Castbar", function(_, frame)
		module:Configure_InterruptFlash(frame)
	end)

	-- ElvUI spawns its frames before our hooks exist
	module:UpdateInterruptFlash()
end
