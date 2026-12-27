local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options
local Preview = module.Preview

local ipairs, max, min, unpack = ipairs, math.max, math.min, unpack
local CreateFrame = CreateFrame
local C_Spell_GetSpellTexture = C_Spell and C_Spell.GetSpellTexture

-- Three debuffs in the size of ElvUI's enemy nameplate debuffs, the last one can
-- be refreshed and shows the Pandemic Highlight. Used as `dialogControl` on a
-- description named "nameplates".

local HEIGHT = 60
local MIN_SIZE, MAX_SIZE = 14, 44

local SAMPLES = {
	{ spellID = 589, time = "14" }, -- Shadow Word: Pain
	{ spellID = 34914, time = "11" }, -- Vampiric Touch
	{ spellID = 980, time = "4", pandemic = true }, -- Agony
}

local function Clamp(value)
	return min(max(value, MIN_SIZE), MAX_SIZE)
end

local function Update(widget)
	local db = E.db.mui.nameplates.pandemic
	local debuffs = E.db.nameplates.units.ENEMY_NPC.debuffs
	local width = Clamp(debuffs.size or 27)
	local height = debuffs.keepSizeRatio and width or Clamp(debuffs.height or width)
	local spacing = debuffs.spacing or 1

	local count = #widget.icons
	local rowWidth = count * width + (count - 1) * spacing
	for index, button in ipairs(widget.icons) do
		button:SetSize(width, height)
		button:ClearAllPoints()
		button:SetPoint("LEFT", widget.frame, "CENTER", (index - 1) * (width + spacing) - rowWidth / 2, 0)

		if width == height then
			button.icon:SetTexCoord(unpack(E.TexCoords))
		else
			button.icon:SetTexCoord(E:CropRatio(width, height))
		end
	end

	local border = widget.border
	MER:GetModule("MER_Nameplates"):StylePandemicBorder(border, db)
	border:SetShown(db.enable)
	if db.enable and db.pulse then
		border.pulse:Play()
	else
		border.pulse:Stop()
	end

	Preview.SetEnabled(widget, db.enable)
end

local function Build(widget)
	widget.icons = {}
	for index, sample in ipairs(SAMPLES) do
		local button = CreateFrame("Frame", nil, widget.frame, "BackdropTemplate")
		button:SetTemplate()

		button.icon = button:CreateTexture(nil, "ARTWORK")
		button.icon:SetInside()
		button.icon:SetTexture(C_Spell_GetSpellTexture and C_Spell_GetSpellTexture(sample.spellID) or 134400)

		button.time = button:CreateFontString(nil, "OVERLAY")
		button.time:FontTemplate(nil, 11, "OUTLINE")
		button.time:SetPoint("CENTER")
		button.time:SetText(sample.time)

		if sample.pandemic then
			widget.border = MER:GetModule("MER_Nameplates"):CreatePandemicBorder(button)
		end

		widget.icons[index] = button
	end
end

local function Release(widget)
	widget.border.pulse:Stop()
end

Preview.Register("MERPandemicPreview", 1, HEIGHT, Build, Update, Release)
