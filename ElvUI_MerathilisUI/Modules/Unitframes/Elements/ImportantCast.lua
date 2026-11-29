local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_UnitFrames")
local UF = E:GetModule("UnitFrames")

local CreateFrame = CreateFrame
local hooksecurefunc = hooksecurefunc
local pairs = pairs
local pcall = pcall
local type = type

local C_Spell_IsSpellImportant = C_Spell and C_Spell.IsSpellImportant
local C_Texture_GetAtlasInfo = C_Texture and C_Texture.GetAtlasInfo

local MAX_ARENA_FRAMES = 5
local MAX_BOSS_FRAMES = 8

--[[
	Important Cast Glow

	Shared by the MerathilisUI unitframe and nameplate castbars. Blizzard's own
	"important cast" nameplate art around the castbar while the spell counts as
	important (C_Spell.IsSpellImportant, e.g. a cast that kills if it is not
	interrupted).

	The answer can be a secret value, so it never reaches Lua logic: it only
	drives the overlay's alpha through SetAlphaFromBoolean. The pulse runs on a
	child frame, so both alphas multiply.

	Blizzard draws the art at one bar size. Stretched whole onto an ElvUI
	castbar its end flares would grow with the bar, so it is cut into eight
	pieces: the corners keep their size, the lines stretch along the bar and the
	end pieces up it.
--]]

local IC = {
	ATLAS = "ui-hud-nameplates-importantcast",
	-- Retail art is 264x16 and its flares reach 26/25 past the bar (Blizzard's own
	-- offsets), the older art of WoW Forever is 248x16 with 18/17. The corners run
	-- 6/7 further into the bar, top and bottom reach 3.
	HEIGHT = 16,
	REACH_Y = 3,
}
MER.ImportantCast = IC

---Atlas file, coordinates and reach of the art, read once
---@return table? art nil when the client has no such art
function IC:GetArt()
	if self.art ~= nil then
		return self.art or nil
	end

	local info = C_Texture_GetAtlasInfo and C_Texture_GetAtlasInfo(self.ATLAS)
	local file = info and (info.file or info.filename)
	if not file then
		self.art = false
		return nil
	end

	local older = (info.width or 264) / (info.height or 16) < 16
	local art = {
		file = file,
		w = older and 248 or 264,
		h = self.HEIGHT,
		left = older and 18 or 26,
		right = older and 17 or 25,
		top = self.REACH_Y,
		bottom = self.REACH_Y,
		l = info.leftTexCoord,
		r = info.rightTexCoord,
		t = info.topTexCoord,
		b = info.bottomTexCoord,
	}
	art.capL, art.capR = art.left + 6, art.right + 7
	art.capT, art.capB = art.top, art.bottom

	self.art = art
	return art
end

function IC:IsAvailable()
	return C_Spell_IsSpellImportant ~= nil and self:GetArt() ~= nil
end

---Builds the eight art pieces on frame f: 1-3 the top line (corner, stretch,
---corner), 4/5 the end pieces, 6-8 the bottom line. No pixel snapping, the
---pieces have to meet at every scale. Also used by the options preview.
---@param f Frame
---@return Texture[] pieces
function IC:BuildArt(f)
	local art = self:GetArt()
	local du, dv = (art.r - art.l) / art.w, (art.b - art.t) / art.h
	local x1, x2 = art.l + art.capL * du, art.r - art.capR * du
	local y1, y2 = art.t + art.capT * dv, art.b - art.capB * dv

	local p = {}
	for i = 1, 8 do
		local tex = f:CreateTexture(nil, "OVERLAY")
		tex:SetTexture(art.file)
		tex:SetSnapToPixelGrid(false)
		tex:SetTexelSnappingBias(0)
		p[i] = tex
	end

	p[1]:SetTexCoord(art.l, x1, art.t, y1)
	p[1]:SetSize(art.capL, art.capT)
	p[1]:SetPoint("TOPLEFT", f, "TOPLEFT")
	p[3]:SetTexCoord(x2, art.r, art.t, y1)
	p[3]:SetSize(art.capR, art.capT)
	p[3]:SetPoint("TOPRIGHT", f, "TOPRIGHT")
	p[6]:SetTexCoord(art.l, x1, y2, art.b)
	p[6]:SetSize(art.capL, art.capB)
	p[6]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT")
	p[8]:SetTexCoord(x2, art.r, y2, art.b)
	p[8]:SetSize(art.capR, art.capB)
	p[8]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT")

	p[2]:SetTexCoord(x1, x2, art.t, y1)
	p[2]:SetPoint("TOPLEFT", p[1], "TOPRIGHT")
	p[2]:SetPoint("BOTTOMRIGHT", p[3], "BOTTOMLEFT")
	p[7]:SetTexCoord(x1, x2, y2, art.b)
	p[7]:SetPoint("TOPLEFT", p[6], "TOPRIGHT")
	p[7]:SetPoint("BOTTOMRIGHT", p[8], "BOTTOMLEFT")
	p[4]:SetTexCoord(art.l, x1, y1, y2)
	p[4]:SetPoint("TOPLEFT", p[1], "BOTTOMLEFT")
	p[4]:SetPoint("BOTTOMRIGHT", p[6], "TOPRIGHT")
	p[5]:SetTexCoord(x2, art.r, y1, y2)
	p[5]:SetPoint("TOPLEFT", p[3], "BOTTOMLEFT")
	p[5]:SetPoint("BOTTOMRIGHT", p[8], "TOPRIGHT")

	return p
end

---Seats the art frame around target, the flares stand past its ends
---@param f Frame
---@param target Region
function IC:PlaceArt(f, target)
	local art = self:GetArt()
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", target, "TOPLEFT", -art.left, art.top)
	f:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", art.right, -art.bottom)
end

---Blizzard's own colors, or the custom color on the desaturated art
---@param pieces Texture[]
---@param db table settings (customColor, color)
function IC:PaintArt(pieces, db)
	local custom = db.customColor
	local color = db.color
	for i = 1, #pieces do
		local tex = pieces[i]
		tex:SetDesaturated(custom)
		if custom then
			tex:SetVertexColor(color.r, color.g, color.b)
		else
			tex:SetVertexColor(1, 1, 1)
		end
	end
end

---Half to full alpha over two seconds; Blizzard's own goes down to none
---@param f Frame
---@return AnimationGroup
function IC:CreatePulse(f)
	local ag = f:CreateAnimationGroup()
	ag:SetLooping("REPEAT")

	local up = ag:CreateAnimation("Alpha")
	up:SetOrder(1)
	up:SetDuration(1)
	up:SetFromAlpha(0.5)
	up:SetToAlpha(1)

	local down = ag:CreateAnimation("Alpha")
	down:SetOrder(2)
	down:SetDuration(1)
	down:SetFromAlpha(1)
	down:SetToAlpha(0.5)

	return ag
end

local function Hide(ic)
	ic.pulse:Stop()
	ic.frame:Hide()
end

local function ApplyStyle(ic)
	local db = ic.getDB()
	IC:PlaceArt(ic.art, ic.getTarget())
	IC:PaintArt(ic.pieces, db)
	ic.usePulse = db.pulse
end

local function Start(ic)
	Hide(ic)

	if not ic.enabled then
		return
	end

	-- The id and the answer may be secret, type() is the only safe test
	local spellID = ic.castbar.spellID
	if type(spellID) == "nil" then
		return
	end

	-- pcall guards an id the API refuses
	local ok, important = pcall(C_Spell_IsSpellImportant, spellID)
	if not ok or type(important) ~= "boolean" then
		return
	end

	ic.frame:SetAlphaFromBoolean(important)
	ic.frame:Show()
	if ic.usePulse then
		ic.pulse:Play()
	end
end

local function Create(castbar)
	local ic = { castbar = castbar }

	-- Above the castbar text, below the Castbar Shield icon
	ic.frame = CreateFrame("Frame", nil, castbar)
	ic.frame:SetAllPoints(castbar)
	ic.frame:SetFrameLevel(castbar:GetFrameLevel() + 2)
	ic.frame:Hide()

	ic.art = CreateFrame("Frame", nil, ic.frame)
	ic.pieces = IC:BuildArt(ic.art)
	ic.pulse = IC:CreatePulse(ic.art)

	local function OnStart()
		Start(ic)
	end
	local function OnStop()
		Hide(ic)
	end

	-- ElvUI sets these callbacks once when it builds the castbar
	for key, func in pairs({
		PostCastStart = OnStart,
		PostCastStop = OnStop,
		PostCastFail = OnStop,
		PostCastInterrupted = OnStop,
	}) do
		if castbar[key] then
			hooksecurefunc(castbar, key, func)
		else
			castbar[key] = func
		end
	end

	castbar.MER_ImportantCast = ic
	return ic
end

---Turns the glow on a castbar on or off
---@param castbar table ElvUI castbar
---@param getDB function returns the settings table (pulse, customColor, color)
---@param getTarget function returns the region the art goes around
---@param enabled boolean
function IC:Configure(castbar, getDB, getTarget, enabled)
	if not castbar then
		return
	end

	enabled = enabled and self:IsAvailable()

	local ic = castbar.MER_ImportantCast
	if not ic then
		if not enabled then
			return
		end
		ic = Create(castbar)
	end

	ic.getDB = getDB
	ic.getTarget = getTarget
	ic.enabled = enabled

	if not enabled then
		Hide(ic)
	else
		ApplyStyle(ic)
	end
end

-- Unitframe integration
local UNITS = {
	target = true,
	focus = true,
	boss = true,
	arena = true,
}

local function GetUnitFrameDB()
	return E.db.mui.unitframes.importantCast
end

function module:Configure_ImportantCast(frame)
	if not frame or not frame.Castbar then
		return
	end

	local unitType = frame.unitframeType
	if not UNITS[unitType] then
		return
	end

	local castbar = frame.Castbar
	local db = GetUnitFrameDB()
	-- The holder takes in an attached icon
	IC:Configure(castbar, GetUnitFrameDB, function()
		return castbar.Holder or castbar
	end, db.enable and db.units[unitType])
end

function module:UpdateImportantCast()
	module:Configure_ImportantCast(UF.target)
	module:Configure_ImportantCast(UF.focus)

	for i = 1, MAX_BOSS_FRAMES do
		module:Configure_ImportantCast(UF["boss" .. i])
	end
	for i = 1, MAX_ARENA_FRAMES do
		module:Configure_ImportantCast(UF["arena" .. i])
	end
end

function module:ImportantCast()
	hooksecurefunc(UF, "Configure_Castbar", function(_, frame)
		module:Configure_ImportantCast(frame)
	end)

	-- ElvUI spawns its frames before our hooks exist
	module:UpdateImportantCast()
end
