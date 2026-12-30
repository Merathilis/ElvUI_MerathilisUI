local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Theme") ---@class Theme

local CreateColor = CreateColor
local type = type
local C_ClassColor_GetClassColor = C_ClassColor.GetClassColor

local HORIZONTAL = I.Enum.GradientMode.Mode[I.Enum.GradientMode.Mode.HORIZONTAL]

-- Black at the shifted end of the bar, about as dark as the shifted default class colors are
local SECRET_SHADE_ALPHA = 0.2

-- A texture right above another texture of the health bar, with the same rounded corners
local function GetShade(frame, key, target)
	local shade = frame[key]
	if not shade then
		local layer, subLevel = target:GetDrawLayer()
		shade = frame:CreateTexture(nil, layer, nil, (subLevel or 0) + 1)
		shade:SetTexture(E.media.blankTex)
		frame[key] = shade
	end

	shade:SetAllPoints(target)
	MER:GetModule("MER_UnitFrames"):CopyRoundedMask(shade, target)
	return shade
end

-- The class of a unit outside of the group or behind a compound token (the target's target) is
-- secret in instances. Only the game itself can turn it into a color, and that color can neither
-- be calculated with nor passed to SetGradient. So the bar gets it flat, and black shades on top
-- darken it: over the bar as the gradient, over the background as its multiplier.
---@param frame table health bar
---@param classToken string secret class token
---@return boolean painted
function module:SetSecretClassColor(frame, classToken)
	local color = C_ClassColor_GetClassColor(classToken)
	if not color then
		return false
	end

	local statusBar = frame:GetStatusBarTexture()
	if not statusBar then
		return false
	end

	local r, g, b = color:GetRGB()
	statusBar:SetVertexColor(r, g, b, 1)

	local shade = GetShade(frame, "MERSecretShade", statusBar)
	if frame.fadeDirection == I.Enum.GradientMode.Direction.LEFT then
		F.Color.SetGradientRGB(shade, HORIZONTAL, 0, 0, 0, SECRET_SHADE_ALPHA, 0, 0, 0, 0)
	else
		F.Color.SetGradientRGB(shade, HORIZONTAL, 0, 0, 0, 0, 0, 0, 0, SECRET_SHADE_ALPHA)
	end
	shade:Show()

	local bg = frame.bg
	if bg then
		bg:SetVertexColor(r, g, b, 1)

		local bgShade = GetShade(frame, "MERSecretShadeBG", bg)
		bgShade:SetVertexColor(0, 0, 0, 1 - self.db.backgroundMultiplier)
		bgShade:Show()
	end

	-- The next readable unit starts over, and every update until then paints again:
	-- whether a secret class changed can't be checked
	frame.colorMap = nil
	frame.colorEntry = nil
	frame.normalColor = nil
	frame.resetCurrentColor = true
	self.updateCache[frame] = nil

	return true
end

function module:HideSecretClassShade(frame)
	if frame.MERSecretShade then
		frame.MERSecretShade:Hide()
	end
	if frame.MERSecretShadeBG then
		frame.MERSecretShadeBG:Hide()
	end
end

function module:SetGradientColors(frame, valueChanged, eR, eG, eB, colorChanged, colorMap, colorEntry)
	if type(eR) == "table" then
		eR, eG, eB = eR.r, eR.g, eR.b
	end

	if E:IsSecretValue(eR) or E:IsSecretValue(eG) or E:IsSecretValue(eB) then
		eR, eG, eB = nil, nil, nil
	end

	if frame.currentColor == nil or frame.resetCurrentColor then
		if frame.currentColor == nil then
			frame.currentColor = CreateColor(0, 0, 0, 1)
		end
		if eB ~= nil then
			frame.currentColor:SetRGBA(eR, eG, eB, 1)
		else
			frame.currentColor:SetRGBA(0, 0, 0, 1)
		end
		frame.resetCurrentColor = nil
		colorChanged = true
	end

	if not colorChanged then
		colorChanged = eB ~= nil and not F.Color.EqualToRGB(frame.currentColor, eR, eG, eB)
		if colorChanged then
			frame.currentColor:SetRGBA(eR, eG, eB, 1)
		end
	end

	if colorChanged then
		colorChanged = frame.colorEntry ~= colorEntry or frame.colorMap ~= colorMap

		if colorChanged then
			frame.colorMap = colorMap
			frame.colorEntry = colorEntry
			if eB ~= nil then
				frame.currentColor:SetRGBA(eR, eG, eB, 1)
			end
		end
	end

	if colorChanged or frame.normalColor == nil then
		colorChanged = true

		if frame.colorMap ~= nil then
			local fgMap = F.Color.GetMap(frame.colorMap)
			local bgMap = F.Color.GetBackgroundMap(frame.colorMap)

			if fgMap ~= nil and bgMap ~= nil then
				frame.normalColor = fgMap[I.Enum.GradientMode.Color.NORMAL][frame.colorEntry]
				frame.shiftColor = fgMap[I.Enum.GradientMode.Color.SHIFT][frame.colorEntry]
				frame.normalColorBG = bgMap[I.Enum.GradientMode.Color.NORMAL][frame.colorEntry]
				frame.shiftColorBG = bgMap[I.Enum.GradientMode.Color.SHIFT][frame.colorEntry]
			end

			if frame.normalColor == nil then
				frame.colorMap = nil
				frame.colorEntry = nil
			end
		end

		-- Calculated into the frame's own colors, never into the shared color map entries above
		if frame.colorMap == nil then
			local multiplier = self.db.backgroundMultiplier
			frame.normalColor = frame.currentColor
			frame.calcShiftColor =
				F.Color.CalculateShift(self.db.saturationBoost, frame.normalColor, frame.calcShiftColor)
			frame.calcNormalColorBG =
				F.Color.CalculateMultiplier(multiplier, frame.normalColor, frame.calcNormalColorBG)
			frame.calcShiftColorBG =
				F.Color.CalculateMultiplier(multiplier, frame.calcShiftColor, frame.calcShiftColorBG)
			frame.shiftColor = frame.calcShiftColor
			frame.normalColorBG = frame.calcNormalColorBG
			frame.shiftColorBG = frame.calcShiftColorBG
		end
	end

	if not colorChanged and not self.updateCache[frame] then
		colorChanged = true
	end

	if colorChanged or valueChanged or frame.normalColorFade == nil then
		if frame.normalColorFade == nil then
			frame.normalColorFade = CreateColor(0, 0, 0, 1)
		end
		if frame.normalColorFadeBG == nil then
			frame.normalColorFadeBG = CreateColor(0, 0, 0, 1)
		end

		if frame.fadeDirection == I.Enum.GradientMode.Direction.LEFT then
			F.Color.UpdateGradient(frame.normalColorFade, frame.currentPercent, frame.shiftColor, frame.normalColor)
			F.Color.UpdateGradient(
				frame.normalColorFadeBG,
				1 - frame.currentPercent,
				frame.normalColorBG,
				frame.shiftColorBG
			)
		else
			F.Color.UpdateGradient(frame.normalColorFade, frame.currentPercent, frame.normalColor, frame.shiftColor)
			F.Color.UpdateGradient(
				frame.normalColorFadeBG,
				1 - frame.currentPercent,
				frame.shiftColorBG,
				frame.normalColorBG
			)
		end
	end

	local statusBar = frame.textura or frame:GetStatusBarTexture()
	local statusBarBG = frame.background or frame.bg

	if frame.fadeDirection == I.Enum.GradientMode.Direction.LEFT then
		F.Color.SetGradient(statusBar, frame.fadeMode, frame.shiftColor, frame.normalColorFade)
		F.Color.SetGradient(statusBarBG, frame.fadeMode, frame.normalColorFadeBG, frame.normalColorBG)
	else
		F.Color.SetGradient(statusBar, frame.fadeMode, frame.normalColor, frame.normalColorFade)
		F.Color.SetGradient(statusBarBG, frame.fadeMode, frame.normalColorFadeBG, frame.shiftColorBG)
	end

	self.updateCache[frame] = true
end
