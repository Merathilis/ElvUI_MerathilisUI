local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

local AceGUI = E.Libs.AceGUI or LibStub("AceGUI-3.0")

local Type = "MERInterruptFlashPreview"
local Version = 1

local format = format
local max, min = math.max, math.min
local unpack = unpack
local CreateFrame, UIParent = CreateFrame, UIParent
local C_Spell_GetSpellTexture = C_Spell and C_Spell.GetSpellTexture

local INTERRUPTED = INTERRUPTED

-- Sample castbar that gets interrupted every two seconds. Used as `dialogControl`
-- on a description whose name is the settings key ("unitframes" or "nameplates").
-- The bar has the height of the ElvUI castbar it stands for (target frame, enemy
-- nameplate), so the glow sits like in the game.

local BAR_MAX_WIDTH = 360
local MIN_HEIGHT, MAX_HEIGHT = 8, 40
local PADDING = 24
local SAMPLE_SPELL = 116 -- Frostbolt
local LOOP = 2

local function GetDB(key)
	local db = E.db.mui and E.db.mui[key]
	return db and db.interruptFlash
end

-- Height and icon of the ElvUI castbar the preview stands for
local function GetCastbarInfo(key)
	if key == "unitframes" then
		local castbar = E.db.unitframe.units.target.castbar
		return castbar.height, castbar.icon and castbar.iconAttached
	end

	return E.db.nameplates.units.ENEMY_NPC.castbar.height, false
end

local function Play(widget)
	local db = widget._key and GetDB(widget._key)
	if not (db and db.enable) then
		return
	end

	if db.glow then
		widget.glowAnim:Stop()
		widget.glow:Show()
		widget.glowAnim:Play()
	end
	if db.shake then
		widget.shakeAnim:Stop()
		widget.shakeAnim:Play()
	end
end

local function Update(widget)
	local key = widget._key
	local db = key and GetDB(key)
	if not db then
		return
	end

	local height, showIcon = GetCastbarInfo(key)
	height = min(max(height or MIN_HEIGHT, MIN_HEIGHT), MAX_HEIGHT)

	-- An attached icon is a square of the bar's height in front of it
	widget.icon:SetSize(height, height)
	widget.icon:SetShown(showIcon)
	local left = PADDING + (showIcon and height + 1 or 0)

	local bar = widget.bar
	local width = min(widget.stage:GetWidth() - left - PADDING, BAR_MAX_WIDTH)
	bar:ClearAllPoints()
	bar:SetPoint("LEFT", widget.stage, "LEFT", left, 0)
	bar:SetSize(width, height)

	-- oUF fills an interrupted bar
	local color = key == "unitframes" and E.db.unitframe.colors.castInterruptedColor
		or E.db.nameplates.colors.castInterruptedColor
	widget.fill:SetVertexColor(color.r, color.g, color.b, 1)

	local name = E.myname
	if db.interrupter ~= false then
		local classColor = E:ClassColor(E.myclass)
		if db.interrupterClassColor ~= false and classColor then
			name = format("|c%s%s|r", classColor.colorStr, name)
		end
		widget.text:SetFormattedText("%s [%s]", INTERRUPTED, name)
	else
		widget.text:SetText(INTERRUPTED)
	end

	widget.holder:ClearAllPoints()
	widget.holder:SetPoint("TOPLEFT", showIcon and widget.icon or bar, "TOPLEFT")
	widget.holder:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
	MER.InterruptFlash:PlaceGlow(widget.glow, widget.holder)

	if not (db.enable and db.glow) then
		widget.glowAnim:Stop()
		widget.glow:Hide()
	end

	widget.stage:SetAlpha(db.enable and 1 or 0.4)
end

local function Constructor()
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetHeight(MAX_HEIGHT + 30)
	frame:Hide()

	-- Shakes as one, like the castbar with its icon in the game
	local mover = CreateFrame("Frame", nil, frame)
	mover:SetAllPoints(frame)

	local bar = CreateFrame("Frame", nil, mover, "BackdropTemplate")
	bar:SetTemplate("Transparent")
	bar:SetFrameLevel(mover:GetFrameLevel() + 2)

	local fill = bar:CreateTexture(nil, "ARTWORK", nil, 1)
	fill:SetAllPoints()
	fill:SetTexture(E.media.normTex)

	local text = bar:CreateFontString(nil, "OVERLAY")
	text:SetFont(F.GetFontPath(), 11, "OUTLINE")
	text:SetPoint("LEFT", bar, "LEFT", 4, 0)

	local icon = mover:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("RIGHT", bar, "LEFT", -1, 0)
	icon:SetTexture(C_Spell_GetSpellTexture and C_Spell_GetSpellTexture(SAMPLE_SPELL) or 135846)
	icon:SetTexCoord(unpack(E.TexCoords))

	local holder = CreateFrame("Frame", nil, mover)

	-- Behind the bar, like on the castbar
	local glow = CreateFrame("Frame", nil, frame)
	glow:SetFrameLevel(mover:GetFrameLevel() + 1)
	glow:Hide()
	local glowTex = glow:CreateTexture(nil, "BACKGROUND")
	glowTex:SetAtlas(MER.InterruptFlash.ATLAS)
	glowTex:SetBlendMode("ADD")
	glowTex:SetAllPoints()

	local widget = {
		type = Type,
		frame = frame,
		bar = bar,
		fill = fill,
		text = text,
		icon = icon,
		holder = holder,
		glow = glow,
		glowAnim = MER.InterruptFlash:CreateGlowAnim(glow),
		shakeAnim = MER.InterruptFlash:CreateShakeAnim(mover),
	}

	-- Interrupts the sample cast again and again while the page is open
	local elapsed = LOOP
	frame:SetScript("OnUpdate", function(_, delta)
		elapsed = elapsed + delta
		if elapsed >= LOOP then
			elapsed = 0
			Play(widget)
		end
	end)

	widget.OnAcquire = function(self)
		elapsed = LOOP
		self.frame:Show()
	end

	widget.OnRelease = function(self)
		self.frame:Hide()
		self.glowAnim:Stop()
		self.shakeAnim:Stop()
		self.glow:Hide()
		self._key = nil
	end

	widget.SetText = function(self, value)
		self._key = value ~= "" and value or nil
		Update(self)
	end

	widget.SetWidth = function(self, width)
		module.Preview.SetStageWidth(self, width)
		Update(self)
	end

	-- Full width rows get their width from the layout after SetText
	widget.OnWidthSet = function(self)
		Update(self)
	end

	widget.SetLabel = function() end
	widget.SetDisabled = function() end
	widget.SetImage = function() end
	widget.SetImageSize = function() end
	widget.SetFontObject = function() end
	widget.SetJustifyH = function() end
	widget.SetJustifyV = function() end
	widget.SetColor = function() end

	-- Scaled down and centered like the other previews (Preview.lua)
	module.Preview.Contain(widget)
	return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
