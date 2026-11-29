local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

local AceGUI = E.Libs.AceGUI or LibStub("AceGUI-3.0")

local Type = "MERImportantCastPreview"
local Version = 1

local max, min = math.max, math.min
local unpack = unpack
local CreateFrame, UIParent = CreateFrame, UIParent
local C_Spell_GetSpellName = C_Spell and C_Spell.GetSpellName
local C_Spell_GetSpellTexture = C_Spell and C_Spell.GetSpellTexture

-- Sample castbar with the Important Cast Glow around it. Used as `dialogControl`
-- on a description whose name is the settings key ("unitframes" or "nameplates").
-- The bar has the height of the ElvUI castbar it stands for (target frame, enemy
-- nameplate), so the glow sits like in the game.

local BAR_MAX_WIDTH = 360
local MIN_HEIGHT, MAX_HEIGHT = 8, 40
local PADDING = 36
local CAST = 0.55
local SAMPLE_SPELL = 116 -- Frostbolt

local function GetDB(key)
	local db = E.db.mui and E.db.mui[key]
	return db and db.importantCast
end

-- Height and icon of the ElvUI castbar the preview stands for
local function GetCastbarInfo(key)
	if key == "unitframes" then
		local castbar = E.db.unitframe.units.target.castbar
		return castbar.height, castbar.icon and castbar.iconAttached
	end

	return E.db.nameplates.units.ENEMY_NPC.castbar.height, false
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

	local castX = width * CAST
	widget.fill:SetWidth(castX)
	local color = key == "unitframes" and E.db.unitframe.colors.castColor or E.db.nameplates.colors.castColor
	widget.fill:SetVertexColor(color.r, color.g, color.b, 1)

	widget.spark:SetSize(12, height * 2)
	widget.spark:ClearAllPoints()
	widget.spark:SetPoint("CENTER", bar, "LEFT", castX, 0)

	-- The unitframe glow goes around the castbar holder, an attached icon included
	if widget.art then
		widget.holder:ClearAllPoints()
		widget.holder:SetPoint("TOPLEFT", showIcon and widget.icon or bar, "TOPLEFT")
		widget.holder:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
		MER.ImportantCast:PlaceArt(widget.art, widget.holder)
		MER.ImportantCast:PaintArt(widget.pieces, db)

		if db.enable and db.pulse then
			widget.pulse:Play()
		else
			widget.pulse:Stop()
		end
		widget.art:SetShown(db.enable)
	end

	widget.stage:SetAlpha(db.enable and 1 or 0.4)
end

local function Constructor()
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetHeight(MAX_HEIGHT + 30)
	frame:Hide()

	local bar = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	bar:SetTemplate("Transparent")

	local fill = bar:CreateTexture(nil, "ARTWORK", nil, 1)
	fill:SetPoint("TOPLEFT")
	fill:SetPoint("BOTTOMLEFT")
	fill:SetTexture(E.media.normTex)

	local spark = bar:CreateTexture(nil, "OVERLAY", nil, 1)
	spark:SetTexture(E.Media.Textures.Spark)
	spark:SetBlendMode("ADD")

	local spellText = bar:CreateFontString(nil, "OVERLAY")
	spellText:SetFont(F.GetFontPath(), 11, "OUTLINE")
	spellText:SetPoint("LEFT", bar, "LEFT", 4, 0)
	spellText:SetText(C_Spell_GetSpellName and C_Spell_GetSpellName(SAMPLE_SPELL) or "")

	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("RIGHT", bar, "LEFT", -1, 0)
	icon:SetTexture(C_Spell_GetSpellTexture and C_Spell_GetSpellTexture(SAMPLE_SPELL) or 135846)
	icon:SetTexCoord(unpack(E.TexCoords))

	local holder = CreateFrame("Frame", nil, frame)

	local widget = {
		type = Type,
		frame = frame,
		bar = bar,
		fill = fill,
		spark = spark,
		icon = icon,
		holder = holder,
	}

	-- Above the spell text, like on the castbar
	if MER.ImportantCast:GetArt() then
		local art = CreateFrame("Frame", nil, frame)
		art:SetFrameLevel(bar:GetFrameLevel() + 2)
		widget.art = art
		widget.pieces = MER.ImportantCast:BuildArt(art)
		widget.pulse = MER.ImportantCast:CreatePulse(art)
	end

	widget.OnAcquire = function(self)
		self.frame:Show()
	end

	widget.OnRelease = function(self)
		self.frame:Hide()
		if self.pulse then
			self.pulse:Stop()
		end
		self._key = nil
	end

	widget.SetText = function(self, text)
		self._key = text ~= "" and text or nil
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
