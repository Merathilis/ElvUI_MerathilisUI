local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_NameHover")

local pcall, rawget, type = pcall, rawget, type
local max = math.max

local CreateFrame = CreateFrame
local GetCursorPosition = GetCursorPosition
local hooksecurefunc = hooksecurefunc
local IsShiftKeyDown = IsShiftKeyDown
local IsControlKeyDown = IsControlKeyDown
local IsAltKeyDown = IsAltKeyDown
local IsInInstance = IsInInstance
local UnitName = UnitName
local UnitExists = UnitExists

local C_Timer_After = C_Timer.After
local GameTooltip = GameTooltip
local UIParent = UIParent

local LOP
if type(LibStub) == "table" and type(LibStub.GetLibrary) == "function" then
	LOP = LibStub:GetLibrary("LibObjectiveProgress-1.0", true)
end
module.LOP = LOP

module.COLOR_ALLIANCE = { r = 0 / 255, g = 112 / 255, b = 221 / 255 }
module.COLOR_COMPLETE = { r = 136 / 255, g = 136 / 255, b = 136 / 255 }
module.COLOR_DEFAULT = { r = 1, g = 1, b = 1 }
module.COLOR_DEAD = { r = 136 / 255, g = 136 / 255, b = 136 / 255 }
module.COLOR_HOSTILE = { r = 1, g = 68 / 255, b = 68 / 255 }
module.COLOR_NEUTRAL = { r = 1, g = 1, b = 68 / 255 }
module.COLOR_HOSTILE_UNATTACKABLE = { r = 210 / 255, g = 76 / 255, b = 56 / 255 }
module.COLOR_RARE = { r = 226 / 255, g = 228 / 255, b = 226 / 255 }
module.COLOR_GUILD = { r = 24 / 255, g = 222 / 255, b = 0 }
module.COLOR_HORDE = { r = 1, g = 0, b = 0 }
module.COLOR_ELITE = { r = 213 / 255, g = 154 / 255, b = 18 / 255 }
module.ICON_CHECKMARK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:11|t"
module.ICON_LIST = "- "
module.inspectBindingHeld = false
module.suppressTooltipFade = false
module.inspectMode = false

-- Cached instance state (refreshed on zone events)
module._disabledInInstance = false

local Layout = {
	LINE_STEP = 13, -- Vertical spacing between stacked top labels (guild/header/status).
	LINE_OFFSET = 2, -- Small extra offset added after each top label anchor step.
	MAIN_MIN_HEIGHT = 14, -- Fallback minimum height reserved for mainText line.
	SUB_BOTTOM_OFFSET = 1, -- Bottom offset used for subText anchoring and height math.
	SUB_LINE_STEP = 12, -- Per-line vertical step used by the subText block.
	SUB_LEFT_INSET = 12, -- Horizontal inset of subText relative to mainText.
	FRAME_MIN_WIDTH = 1, -- Keep >0 to avoid invalid size, but do not add visual padding.
	FRAME_MIN_HEIGHT = 1, -- Keep >0 to avoid invalid size, but do not add visual padding.
	FORCES_GAP_RIGHT = 6, -- Horizontal gap between the name and the Enemy Forces text (right mode).
	FORCES_GAP_UNDER = 2, -- Vertical gap below the subtext block before the Enemy Forces line (under mode).
	COMBAT_ICON_GAP = 1, -- Horizontal gap between the combat icon and the name line.
}

-- Cursor Anchor option = the frame point that sits at the cursor, the offsets are added on top
local ANCHOR_TO_POINT = {
	TOP = "BOTTOM",
	BOTTOM = "TOP",
	LEFT = "RIGHT",
	RIGHT = "LEFT",
	TOPLEFT = "BOTTOMRIGHT",
	TOPRIGHT = "BOTTOMLEFT",
	BOTTOMLEFT = "TOPRIGHT",
	BOTTOMRIGHT = "TOPLEFT",
}

-- Blizzard's crossed swords, the top right quarter of the state icon sheet
local COMBAT_ICON_TEXTURE = [[Interface\CharacterFrame\UI-StateIcon]]

_G.BINDING_NAME_MER_NAMEHOVER_INSPECT = _G.BINDING_NAME_MER_NAMEHOVER_INSPECT or "Name Hover: Hold to Show BlizzToolTip"

local INSTANCE_TYPES = {
	party = true,
	raid = true,
	scenario = true,
}

-- Refresh of the hovered unit (target, combat, AFK); a new unit comes with UPDATE_MOUSEOVER_UNIT
local CONTENT_INTERVAL = 0.2
local BLIZZ_ALPHA_INTERVAL = 0.1

local function GetDB()
	return module.db or E.db.mui.nameHover
end

local function GetBackgroundPadding()
	local value = tonumber(GetDB().display_BackgroundPadding)
	if value then
		return max(0, value)
	end
	return 0
end

local function Measure(fs)
	local w, h = 0, 0
	local okW, rw = pcall(fs.GetStringWidth, fs)
	local okH, rh = pcall(fs.GetStringHeight, fs)
	if okW and type(rw) == "number" and not E:IsSecretValue(rw) then
		w = rw
	end
	if okH and type(rh) == "number" and not E:IsSecretValue(rh) then
		h = rh
	end
	return w, h
end

-- =========================
-- INSPECT KEY SYSTEM
-- =========================
local function IsInspectKeyDown()
	local key = module.db and module.db.inspectKey or "NONE"
	if key == "SHIFT" then
		return IsShiftKeyDown()
	elseif key == "CTRL" then
		return IsControlKeyDown()
	elseif key == "ALT" then
		return IsAltKeyDown()
	end
	return false
end

local function IsInspectOverrideActive()
	return module.inspectBindingHeld or IsInspectKeyDown()
end

function module:RefreshInstanceState()
	local db = self.db

	-- Turned off (option or profile switch) works like a disabled instance:
	-- NameHover stays hidden and the Blizzard tooltip is shown normally
	if not db or not db.enable then
		self._disabledInInstance = true
		return
	end

	if not db.disableInDungeons then
		self._disabledInInstance = false
		return
	end

	local inInstance, instanceType = IsInInstance()
	self._disabledInInstance = inInstance and INSTANCE_TYPES[instanceType] or false
end

local function GetTooltipUnit(self)
	if not self or type(self.GetUnit) ~= "function" then
		return nil
	end

	local ok, _, unit = pcall(self.GetUnit, self)
	if not ok then
		return nil
	end

	if unit and UnitExists(unit) then
		return unit
	end

	if self == GameTooltip and UnitExists("mouseover") then
		return "mouseover"
	end

	return nil
end

local function HasVisibleMouseoverUnit()
	return UnitExists("mouseover")
end

local function ShouldForceHideBlizzTooltip()
	local db = module.db
	if not db then
		return false
	end

	if module._disabledInInstance or db.blizztooltip or IsInspectOverrideActive() then
		return false
	end

	return not UnitExists("mouseover")
end

local function ClearTooltipFadeSuppression()
	module.suppressTooltipFade = false
end

local function UpdateBlizzTooltipAlpha()
	local db = module.db
	if not GameTooltip or not GameTooltip.SetAlpha or not db then
		return
	end

	if module._disabledInInstance or IsInspectOverrideActive() or db.blizztooltip then
		ClearTooltipFadeSuppression()
		module.inspectMode = (not module._disabledInInstance) and IsInspectOverrideActive()
		GameTooltip:SetAlpha(1)
		return
	end

	module.inspectMode = false

	if HasVisibleMouseoverUnit() then
		module.suppressTooltipFade = true
		GameTooltip:SetAlpha(0)
		return
	end

	if module.suppressTooltipFade and GameTooltip:IsShown() then
		GameTooltip:SetAlpha(0)
		return
	end

	GameTooltip:SetAlpha(1)
end

local function HideBlizzTooltipIfStale()
	if not GameTooltip or not GameTooltip:IsShown() then
		return
	end

	if not ShouldForceHideBlizzTooltip() then
		return
	end

	local unit = GetTooltipUnit(GameTooltip)
	if unit or module.suppressTooltipFade then
		ClearTooltipFadeSuppression()
		GameTooltip:Hide()
	end
end

local function ApplyBlizzState()
	if not module.db then
		return
	end
	UpdateBlizzTooltipAlpha()
end

function module:SetInspectBindingState(isDown)
	self.inspectBindingHeld = isDown == true
	UpdateBlizzTooltipAlpha()
	self:UpdateInstanceState()
end

function MER_NameHover_SetInspectBindingState(isDown)
	module:SetInspectBindingState(isDown)
end

local function ApplyNameHoverAlpha(frame)
	if not frame then
		return
	end

	if module._disabledInInstance then
		frame:Hide()
		return
	end

	local desired = module.inspectMode and 0 or 1
	if frame:GetAlpha() ~= desired then
		frame:SetAlpha(desired)
	end
end

-- Hides the frame once the mouseover is gone; OnUpdate stops with it, so the
-- faded Blizzard tooltip is checked right here instead of on the next throttle tick
local function HideDisplay(f)
	f:Hide()
	UpdateBlizzTooltipAlpha()
	HideBlizzTooltipIfStale()
end

local function SetAnchor(element, anchor, position, top)
	local margin = Layout.LINE_STEP + (top or 0)
	element:ClearAllPoints()
	element:SetPoint(position, anchor, position, 0, margin)
	return margin + Layout.LINE_OFFSET
end

-- =========================
-- DISPLAY (shared with the options preview)
-- =========================

-- font string = { size key, outline key, fallback size }
local FONTS = {
	mainText = { "mainTextSize", "mainTextOutline", 14 },
	statusText = { "statusTextSize", "statusTextOutline", 11 },
	headerText = { "headerTextSize", "headerTextOutline", 11 },
	guildText = { "guildTextSize", "guildTextOutline", 11 },
	subText = { "subTextSize", "subTextOutline", 11 },
	forcesText = { "mythicPlus_FontSize", "mythicPlusFontOutline", 11 },
}

function module:CreateDisplay(parent, name)
	local f = CreateFrame("Frame", name, parent)

	f.background = f:CreateTexture(nil, "BACKGROUND")
	f.background:SetAllPoints()

	for key in pairs(FONTS) do
		f[key] = f:CreateFontString(nil, "OVERLAY")
	end

	f.combatIcon = f:CreateTexture(nil, "OVERLAY")
	f.combatIcon:SetTexture(COMBAT_ICON_TEXTURE)
	f.combatIcon:SetTexCoord(0.5, 1, 0, 0.484375)
	f.combatIcon:Hide()

	self:StyleDisplay(f)
	return f
end

-- Fonts, background and icon size from the profile
function module:StyleDisplay(f)
	local db = GetDB()

	for key, keys in pairs(FONTS) do
		f[key]:FontTemplate(nil, db[keys[1]] or keys[3], db[keys[2]] or "SHADOWOUTLINE")
	end

	local iconSize = tonumber(db.mainTextSize) or FONTS.mainText[3]
	f.combatIcon:SetSize(iconSize, iconSize)
	-- Kept for the layout: the icon takes a secret alpha (SetAlphaFromBoolean) and hangs on
	-- the name line, which can hold a secret name, so GetWidth() can return a secret in combat
	f.combatIconSize = iconSize

	local color = db.backgroundColor
	if db.background and color then
		f.background:SetColorTexture(color.r, color.g, color.b, color.a or 1)
		f.background:Show()
	else
		f.background:Hide()
	end

	-- The next position update anchors again
	f.lastX, f.lastY = nil, nil
end

-- Sizes the frame around its texts and anchors them. mainText must already hold the
-- name line; info carries the rest: status, header, guild, sub (joined quest lines),
-- subCount, forces (may be secret), inCombat (may be secret, nil hides the icon)
function module:LayoutDisplay(f, info)
	f.statusText:SetText(info.status)
	f.headerText:SetText(info.header)
	f.guildText:SetText(info.guild)
	f.subText:SetText(info.sub or "")

	local subCount = info.subCount or 0
	local hasForces = info.forces ~= nil
	local forcesRight = hasForces and GetDB().mythicPlus_DisplayRight and true or false

	local mainW, mainH = Measure(f.mainText)
	local guildW = Measure(f.guildText)
	local headerW = Measure(f.headerText)
	local statusW = Measure(f.statusText)
	local subW, subH = Measure(f.subText)
	local fontSize = tonumber(GetDB().mainTextSize) or Layout.MAIN_MIN_HEIGHT
	local mpFontSize = tonumber(GetDB().mythicPlus_FontSize) or fontSize

	-- A secret forces line measures 0, the widest text of the chosen formats reserves its room
	local forcesW, forcesH = 0, 0
	if hasForces then
		f.forcesText:SetText(self:GetReserveText())
		forcesW = Measure(f.forcesText)
		f.forcesText:SetText(info.forces)
		forcesH = mpFontSize
	else
		f.forcesText:SetText("")
	end

	mainW = max(mainW, 1)
	mainH = max(mainH, fontSize)

	local hasGuild = self:IsNotEmpty(info.guild)
	local hasHeader = self:IsNotEmpty(info.header)
	local hasStatus = self:IsNotEmpty(info.status)

	local topLines = (hasGuild and 1 or 0) + (hasHeader and 1 or 0) + (hasStatus and 1 or 0)
	local padding = GetBackgroundPadding()
	local topExtra = (topLines * Layout.LINE_STEP) + padding

	-- Under the name, top-down: Enemy Forces (when not on the right), then the quest lines
	local dropY = 0
	local forcesUnderY, questY
	local forcesUnder = hasForces and not forcesRight

	if forcesUnder then
		dropY = dropY + Layout.FORCES_GAP_UNDER
		forcesUnderY = -dropY
		dropY = dropY + forcesH
	end

	if subCount > 0 then
		dropY = dropY + Layout.SUB_BOTTOM_OFFSET
		questY = -dropY
		dropY = dropY + ((subH > 0) and subH or (Layout.SUB_LINE_STEP * subCount))
	end

	local belowMain = dropY
	if belowMain > 0 then
		belowMain = belowMain + Layout.SUB_BOTTOM_OFFSET
	end

	local rightExtra = 0
	if forcesRight then
		rightExtra = Layout.FORCES_GAP_RIGHT + forcesW
		mainH = max(mainH, forcesH)
	end

	-- The icon is only left out when the unit is known to be out of combat; a secret
	-- state keeps its room, SetAlphaFromBoolean decides whether it shows
	local inCombat = info.inCombat
	local showIcon = inCombat ~= nil and (E:IsSecretValue(inCombat) or inCombat == true)
	local leftExtra = 0
	if showIcon then
		leftExtra = (f.combatIconSize or FONTS.mainText[3]) + Layout.COMBAT_ICON_GAP
	end

	local forcesUnderWidth = forcesUnder and (forcesW + Layout.SUB_LEFT_INSET) or 0

	local width =
		max(leftExtra + mainW + rightExtra, guildW, headerW, statusW, subW + Layout.SUB_LEFT_INSET, forcesUnderWidth)
	width = max(Layout.FRAME_MIN_WIDTH, width + (padding * 2))

	local height = max(Layout.FRAME_MIN_HEIGHT, topExtra + mainH + belowMain + padding)

	f:SetSize(width, height)

	-- Icon and Enemy Forces widen the name row; shift the name so the whole row stays centered
	f.mainText:ClearAllPoints()
	f.mainText:SetPoint("TOP", f, "TOP", (leftExtra - rightExtra) / 2, -topExtra)

	f.combatIcon:ClearAllPoints()
	if showIcon then
		f.combatIcon:SetPoint("RIGHT", f.mainText, "LEFT", -Layout.COMBAT_ICON_GAP, 0)
		if f.combatIcon.SetAlphaFromBoolean then
			f.combatIcon:SetAlphaFromBoolean(inCombat, 1, 0)
		else
			f.combatIcon:SetAlpha(1)
		end
		f.combatIcon:Show()
	else
		f.combatIcon:Hide()
	end

	local top = 0
	f.guildText:SetShown(hasGuild)
	if hasGuild then
		top = SetAnchor(f.guildText, f.mainText, "TOPLEFT", top)
	end
	f.headerText:SetShown(hasHeader)
	if hasHeader then
		top = SetAnchor(f.headerText, f.mainText, "TOPLEFT", top)
	end
	f.statusText:SetShown(hasStatus)
	if hasStatus then
		SetAnchor(f.statusText, f.mainText, "TOPLEFT", top)
	end

	f.subText:ClearAllPoints()
	if subCount > 0 then
		f.subText:SetPoint("TOPLEFT", f.mainText, "BOTTOMLEFT", Layout.SUB_LEFT_INSET, questY)
	end

	f.forcesText:ClearAllPoints()
	if hasForces then
		if forcesRight then
			f.forcesText:SetPoint("LEFT", f.mainText, "RIGHT", Layout.FORCES_GAP_RIGHT, 0)
		else
			f.forcesText:SetPoint("TOPLEFT", f.mainText, "BOTTOMLEFT", Layout.SUB_LEFT_INSET, forcesUnderY)
		end
	end
end

-- Puts the frame's anchor point (Cursor Anchor option) at x, y of the parent plus the offsets
function module:PositionDisplay(f, parent, x, y)
	if f.lastX == x and f.lastY == y then
		return
	end
	f.lastX, f.lastY = x, y

	local db = GetDB()
	local point = ANCHOR_TO_POINT[db.cursorAnchor] or ANCHOR_TO_POINT.TOP

	f:ClearAllPoints()
	f:SetPoint(point, parent, "BOTTOMLEFT", x + (db.cursorOffsetX or 0), y + (db.cursorOffsetY or 0))
end

-- =========================
-- MOUSEOVER UPDATES
-- =========================

-- Reused for every update instead of a new table per refresh
local contentInfo = {}

local function UpdateFrameContents(f)
	if module._disabledInInstance then
		f:Hide()
		return
	end

	local frameName = module:GetTopMouseFocusName()
	if module:IsNotEmpty(frameName) and frameName ~= "WorldFrame" then
		f:Hide()
		return
	end

	local unitName = UnitName("mouseover")
	if not unitName then
		f:Hide()
		return
	end

	local nameIsSecret = E:IsSecretValue(unitName)
	local unitText = module:GetTextWithColor(unitName, module:GetUnitNameColor("mouseover"))
	local level = module:GetLevelText()
	local targetName = module:GetTargetText()
	local tooltips = module:GetTooltipData()

	if nameIsSecret then
		-- unitText carries a secret (anonymized) name and can't be joined via
		-- plain concatenation; hand the pieces to SetFormattedText instead
		local hasLevel, hasTarget = module:IsNotEmpty(level), module:IsNotEmpty(targetName)
		if hasLevel and hasTarget then
			f.mainText:SetFormattedText("%s %s %s", level, unitText, targetName)
		elseif hasLevel then
			f.mainText:SetFormattedText("%s %s", level, unitText)
		elseif hasTarget then
			f.mainText:SetFormattedText("%s %s", unitText, targetName)
		else
			f.mainText:SetText(unitText)
		end
	else
		f.mainText:SetText(module:CombineText(level, unitText, targetName))
	end

	local subTexts = module:GetQuestText("mouseover", tooltips)
	local subCount = (subTexts and #subTexts) or 0
	local sub
	if subCount > 0 then
		sub = subTexts[1]
		for i = 2, subCount do
			sub = sub .. "\n" .. subTexts[i]
		end
	end

	local forcesArr = module:GetForcesText("mouseover")

	local info = contentInfo
	info.status = module:GetStatusText()
	info.header = module:CombineText(
		module:GetFactionText(),
		module:GetClassificationText(),
		module:GetCreatureType(),
		module:GetRaceText()
	)
	info.guild = module:GetGuildText()
	info.sub = sub
	info.subCount = subCount
	info.forces = forcesArr and forcesArr[1]
	info.inCombat = module:GetCombatState()

	module:LayoutDisplay(f, info)

	f:Show()
	ApplyNameHoverAlpha(f)
end

local function UpdateFramePosition(f)
	if module._disabledInInstance or not UnitExists("mouseover") then
		f:Hide()
		return
	end

	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	module:PositionDisplay(f, UIParent, x / scale, y / scale)

	if GameTooltip and GameTooltip:IsShown() then
		local level = GameTooltip:GetFrameLevel() + 10
		if f:GetFrameLevel() ~= level then
			f:SetFrameLevel(level)
		end
	end

	ApplyNameHoverAlpha(f)
end

function module:UpdateInstanceState()
	self:RefreshInstanceState()

	if not self.frame then
		return
	end

	if self._disabledInInstance then
		self.inspectMode = false
		self.frame:Hide()
	elseif UnitExists("mouseover") then
		UpdateFrameContents(self.frame)
		UpdateFramePosition(self.frame)
	else
		self.frame:Hide()
	end

	if GameTooltip and GameTooltip:IsShown() then
		ApplyBlizzState()
	end
end

function module:UpdateFonts()
	if self.frame then
		self:StyleDisplay(self.frame)
	end
end

-- The old shared level / targettarget toggles were split into player and NPC toggles.
-- rawget only sees stored values, i.e. ones that differed from the old defaults
local function MigrateDB(db)
	local level = rawget(db, "level")
	if level ~= nil then
		if not level then
			db.playerLevel = false
			db.npcLevel = false
		end
		db.level = nil
	end

	local target = rawget(db, "targettarget")
	if target ~= nil then
		if target then
			db.playerTarget = true
			db.npcTarget = true
		end
		db.targettarget = nil
	end
end

-- Everything else is read on every update; a profile switch can also turn it on or off
function module:ProfileUpdate()
	self.db = E.db.mui.nameHover
	MigrateDB(self.db)
	self:UpdateFonts()
	self:UpdateInstanceState()
end

function module:Initialize()
	local db = E.db.mui.nameHover
	module.db = db
	MigrateDB(db)

	if not db.enable or module.Initialized then
		return
	end

	self:RefreshInstanceState()

	local frame = self:CreateDisplay(E.UIParent, "MER_NameHoverFrame")
	frame:SetFrameStrata("TOOLTIP")
	module.frame = frame

	frame.refreshElapsed = 0
	frame.blizzElapsed = 0

	-- One function for every queued mouseover update instead of a new closure per event
	local function RunQueuedUpdate()
		frame.updateQueued = false

		if module._disabledInInstance or not UnitExists("mouseover") then
			HideDisplay(frame)
			return
		end

		UpdateBlizzTooltipAlpha()
		frame.refreshElapsed = 0
		UpdateFrameContents(frame)
		if frame:IsShown() then
			UpdateFramePosition(frame)
		end
	end

	-- Runs only while the frame is shown, i.e. while a unit is hovered
	frame:SetScript("OnUpdate", function(self, elapsed)
		if module._disabledInInstance or not UnitExists("mouseover") then
			HideDisplay(self)
			return
		end

		UpdateFramePosition(self)

		self.blizzElapsed = self.blizzElapsed + elapsed
		if self.blizzElapsed >= BLIZZ_ALPHA_INTERVAL then
			self.blizzElapsed = 0
			UpdateBlizzTooltipAlpha()
			HideBlizzTooltipIfStale()
		end

		if self.updateQueued then
			return
		end

		self.refreshElapsed = self.refreshElapsed + elapsed
		if self.refreshElapsed >= CONTENT_INTERVAL then
			self.refreshElapsed = 0
			UpdateFrameContents(self)
		end
	end)

	frame:SetScript("OnEvent", function(self, event)
		if event == "MODIFIER_STATE_CHANGED" then
			UpdateBlizzTooltipAlpha()
			if module._disabledInInstance then
				self:Hide()
			elseif UnitExists("mouseover") then
				UpdateFrameContents(self)
				if self:IsShown() then
					UpdateFramePosition(self)
				end
			end
			return
		end

		if event == "QUEST_LOG_UPDATE" or event == "UNIT_QUEST_LOG_CHANGED" then
			if module.InvalidateQuestCache then
				module.InvalidateQuestCache()
			end
			return
		end

		if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
			module:UpdateInstanceState()
			if module.InvalidateQuestCache then
				module.InvalidateQuestCache()
			end
			return
		end

		if event ~= "UPDATE_MOUSEOVER_UNIT" then
			module:UpdateInstanceState()
			return
		end

		UpdateBlizzTooltipAlpha()

		if self.updateQueued then
			return
		end
		self.updateQueued = true

		C_Timer_After(0.01, RunQueuedUpdate)
	end)

	frame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
	frame:RegisterEvent("MODIFIER_STATE_CHANGED")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	frame:RegisterEvent("QUEST_LOG_UPDATE")
	frame:RegisterEvent("UNIT_QUEST_LOG_CHANGED")

	-- Blizz tooltip hooks (no OnUpdate — handled by frame throttle)
	if not module.TooltipHooked then
		local function Apply()
			ApplyBlizzState()
		end

		local function ApplyHyperlink()
			ClearTooltipFadeSuppression()
			ApplyBlizzState()
		end

		hooksecurefunc(GameTooltip, "SetUnit", Apply)
		hooksecurefunc(GameTooltip, "SetUnitAura", Apply)
		hooksecurefunc(GameTooltip, "SetHyperlink", ApplyHyperlink)
		GameTooltip:HookScript("OnShow", Apply)
		GameTooltip:HookScript("OnHide", ClearTooltipFadeSuppression)

		module.TooltipHooked = true
	end

	module.Initialized = true
	module:UpdateInstanceState()
end

MER:RegisterModule(module:GetName())
