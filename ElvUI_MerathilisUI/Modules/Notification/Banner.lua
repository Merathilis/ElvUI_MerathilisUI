local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Notification")
local S = MER:GetModule("MER_Skins")
local WS = W:GetModule("Skins")

local _G = _G
local format, tostring, type, ipairs, pcall, unpack = format, tostring, type, ipairs, pcall, unpack
local max, min, huge = math.max, math.min, math.huge
local tinsert, tremove, wipe = table.insert, table.remove, wipe

local CreateFrame = CreateFrame
local CreateAnimationGroup = CreateAnimationGroup
local GetTime = GetTime
local GetZoneText = GetZoneText
local GetSubZoneText = GetSubZoneText
local UnitLevel = UnitLevel
local BreakUpLargeNumbers = BreakUpLargeNumbers
local hooksecurefunc = hooksecurefunc
local After = C_Timer.After

local C_Reputation = C_Reputation
local C_GossipInfo = C_GossipInfo
local C_PvP = C_PvP
local C_EventToastManager = C_EventToastManager
local C_Map = C_Map
local CreateColor = CreateColor
local ceil, floor = math.ceil, math.floor

-- Big banners for level ups, zone changes and reputation ranks, top center.
-- Same parts as the toasts in Core.lua (backdrop, shadow, accent strip, timer
-- bar, gradient title), one banner at a time from a priority queue. The game's
-- own zone text and level-up toasts step aside while ours are on.
local DEBUG_CHANNEL = "Banner"

local WIDE_WIDTH = 420
local NARROW_WIDTH = 340
local PADDING = 16
local ACCENT_HEIGHT = 2
local TIMER_HEIGHT = 2
local REP_ICON_SIZE = 36
local REP_BAR_HEIGHT = 6
local ZONE_LINE_WIDTH = 120
local CHIP_HEIGHT = 22
local CHIP_ICON_SIZE = 16
local CHIP_GAP = 6
local MAX_CHIPS = 4
local SLIDE_OFFSET = 40
local ANIM_DURATION = 0.5
-- A subzone alone is a small note, it goes away sooner
local SUBZONE_DURATION_SCALE = 0.6

local COLOR_ACCENT = { I.Colors.Accent.r, I.Colors.Accent.g, I.Colors.Accent.b }
local COLOR_TEXT = { 0.8, 0.8, 0.8 }
local COLOR_MUTED = { 0.62, 0.62, 0.62 }

-- Lower number shows first
local PRIORITY = { levelUp = 1, reputation = 2, zone = 3 }

-- Same colors as the game's zone text (ZoneText.lua)
local PVP_INFO = {
	sanctuary = { text = "SANCTUARY_TERRITORY", color = { 0.41, 0.8, 0.94 } },
	arena = { text = "FREE_FOR_ALL_TERRITORY", color = { 1, 0.1, 0.1 } },
	friendly = { text = "FACTION_CONTROLLED_TERRITORY", color = { 0.1, 1, 0.1 }, faction = true },
	hostile = { text = "FACTION_CONTROLLED_TERRITORY", color = { 1, 0.1, 0.1 }, faction = true },
	contested = { text = "CONTESTED_TERRITORY", color = { 1, 0.7, 0 } },
	combat = { text = "COMBAT_ZONE", color = { 1, 0.1, 0.1 } },
}

local ZONE_EVENTS = { "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }

-- Capitals by uiMapID (UiMap DB2), their floors included. The game has no map
-- type for cities, so new ones go in here by hand.
local CAPITAL_MAPS = {
	[84] = true, -- Stormwind City
	[85] = true, -- Orgrimmar
	[87] = true, -- Ironforge
	[88] = true, -- Thunder Bluff
	[89] = true, -- Darnassus
	[90] = true, -- Undercity
	[998] = true, -- Undercity (Battle for Azeroth)
	[103] = true, -- The Exodar
	[110] = true, -- Silvermoon City
	[2393] = true, -- Silvermoon City (Midnight)
	[111] = true, -- Shattrath City
	[125] = true, -- Dalaran (Northrend)
	[126] = true,
	[391] = true, -- Shrine of Two Moons
	[392] = true,
	[393] = true, -- Shrine of Seven Stars
	[394] = true,
	[622] = true, -- Stormshield
	[624] = true, -- Warspear
	[627] = true, -- Dalaran (Broken Isles)
	[628] = true,
	[629] = true,
	[1161] = true, -- Boralus
	[1165] = true, -- Dazar'alor
	[1163] = true,
	[1164] = true,
	[1670] = true, -- Oribos
	[1671] = true,
	[1672] = true,
	[1673] = true,
	[2112] = true, -- Valdrakken
	[2339] = true, -- Dornogal
}

-- Frame level of the banner's backdrop, the art one above, the banner two above
local CITY_ART_LEVEL = 8
-- Below full so the art is see-through like the rest of the banner
local CITY_ART_ALPHA = 0.65
local CITY_ART_SHADE = 0.45
local CITY_ART_EDGE = 90

local banner, anchorFrame, eventFrame
local queue = {}
local current
local lastZone, lastSubZone
local factionRanks = {}

local function Debug(...)
	F.Developer.Debug(DEBUG_CHANNEL, ...)
end

local function GetDB()
	return E.db.mui.notification
end

function module:IsBannerEnabled(kind)
	local db = GetDB()
	return db.enable and db.banner and db.banner[kind] and true or false
end

-- The banners' share of ElvUI's backdrop alpha, the game stays visible behind them
local function GetBackdropAlphaScale()
	return GetDB().banner.backdropAlpha or 0.6
end

local function Gradient(text)
	return E:TextGradient(text, 1, 0.65, 0, 1, 0.65, 0, 1, 1, 1)
end

-- The notification fonts at a size of the banner's own
local fontDB = {}
local function SetFont(fs, base, size)
	fontDB.name, fontDB.style, fontDB.size = base.name, base.style, size
	F.SetFontFamilyWithDB(fs, fontDB)
end

local function NewText(parent, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetJustifyH(justify or "CENTER")
	fs:SetWordWrap(false)
	return fs
end

-- Reaction colors as ElvUI's reputation bar picks them
local function GetReactionColor(reaction)
	local colors = E.db.databars and E.db.databars.colors
	if colors and colors.useCustomFactionColors and colors.factionColors[reaction] then
		local c = colors.factionColors[reaction]
		return c.r, c.g, c.b
	end

	local c = E.oUF.colors.reaction[reaction]
	if c then
		return c.r, c.g, c.b
	end

	return 1, 1, 1
end

----------------------------------------------------------------------------
-- Frame
----------------------------------------------------------------------------

local function CreateChip(parent)
	local chip = CreateFrame("Frame", nil, parent)
	chip:SetHeight(CHIP_HEIGHT)
	chip:CreateBackdrop()
	chip.backdrop.ignoreUpdates = true
	chip.backdrop:SetBackdropColor(1, 1, 1, 0.05)

	local icon = chip:CreateTexture(nil, "OVERLAY")
	icon:SetSize(CHIP_ICON_SIZE, CHIP_ICON_SIZE)
	icon:SetPoint("LEFT", chip, "LEFT", 4, 0)
	icon:SetTexCoord(unpack(E.TexCoords))
	chip.iconBG = S:CreateBG(icon)
	chip.icon = icon

	local text = NewText(chip, "LEFT")
	text:SetPoint("LEFT", icon, "RIGHT", 6, 0)
	text:SetTextColor(0.87, 0.87, 0.87)
	chip.text = text

	return chip
end

local function BuildBanner()
	local frame = CreateFrame("Frame", nil, E.UIParent, "BackdropTemplate")
	frame:SetFrameStrata("HIGH")
	frame:SetSize(WIDE_WIDTH, 60)
	frame:EnableMouse(false)
	frame:CreateBackdrop("Transparent")
	-- Colors are set on every show, the ElvUI sweep must not undo the lighter zone background
	frame.backdrop.ignoreUpdates = true
	WS:CreateBackdropShadow(frame, true)
	frame:Hide()

	-- The city art sits between the backdrop and the banner's own texts:
	-- backdrop, then the art frame, then the banner itself
	frame:SetFrameLevel(CITY_ART_LEVEL + 2)
	frame.backdrop:SetFrameLevel(CITY_ART_LEVEL)

	local accent = frame:CreateTexture(nil, "ARTWORK")
	accent:SetPoint("TOPLEFT", frame.backdrop, "TOPLEFT", E.mult, -E.mult)
	accent:SetPoint("TOPRIGHT", frame.backdrop, "TOPRIGHT", -E.mult, -E.mult)
	accent:SetHeight(ACCENT_HEIGHT)
	frame.accent = accent

	local timer = frame:CreateTexture(nil, "ARTWORK")
	timer:SetPoint("BOTTOMLEFT", frame.backdrop, "BOTTOMLEFT", E.mult, E.mult)
	timer:SetHeight(TIMER_HEIGHT)
	frame.timer = timer

	frame.kicker = NewText(frame)
	frame.title = NewText(frame)
	frame.oldLevel = NewText(frame)
	frame.subtitle = NewText(frame)
	frame.pvp = NewText(frame)

	local arrow = frame:CreateTexture(nil, "OVERLAY")
	arrow:SetSize(10, 10)
	arrow:SetTexture(I.Media.Icons.Forward)
	arrow:SetVertexColor(COLOR_MUTED[1], COLOR_MUTED[2], COLOR_MUTED[3])
	frame.arrow = arrow

	local line = frame:CreateTexture(nil, "ARTWORK")
	line:SetSize(ZONE_LINE_WIDTH, 1)
	line:SetColorTexture(COLOR_ACCENT[1], COLOR_ACCENT[2], COLOR_ACCENT[3], 1)
	frame.line = line

	local icon = frame:CreateTexture(nil, "OVERLAY")
	icon:SetSize(REP_ICON_SIZE, REP_ICON_SIZE)
	icon:SetTexCoord(unpack(E.TexCoords))
	-- Its own texture, it has to be shown and hidden along with the icon
	frame.iconBG = S:CreateBG(icon)
	frame.icon = icon

	local bar = CreateFrame("StatusBar", nil, frame)
	bar:SetHeight(REP_BAR_HEIGHT)
	bar:SetStatusBarTexture(E.media.normTex)
	bar:CreateBackdrop()
	frame.bar = bar

	frame.barText = NewText(frame, "LEFT")
	frame.chips = {}

	-- Same animation pattern as the toasts: slide in, then wait and slide out
	local animIn = CreateAnimationGroup(frame)
	local inAlpha = animIn:CreateAnimation("Fade")
	inAlpha:SetOrder(1)
	inAlpha:SetChange(1)
	inAlpha:SetDuration(ANIM_DURATION)
	local inMove = animIn:CreateAnimation("Move")
	inMove:SetOrder(1)
	inMove:SetDuration(ANIM_DURATION)
	inMove:SetEasing("Out")
	animIn.AnimMove = inMove
	frame.AnimIn = animIn

	local animOut = CreateAnimationGroup(frame)
	local outSleep = animOut:CreateAnimation("Sleep")
	outSleep:SetOrder(1)
	animOut.AnimSleep = outSleep
	local outAlpha = animOut:CreateAnimation("Fade")
	outAlpha:SetOrder(2)
	outAlpha:SetChange(0)
	outAlpha:SetDuration(ANIM_DURATION)
	local outMove = animOut:CreateAnimation("Move")
	outMove:SetOrder(2)
	outMove:SetDuration(ANIM_DURATION)
	outMove:SetEasing("In")
	animOut.AnimMove = outMove
	frame.AnimOut = animOut

	outAlpha:SetScript("OnFinished", function()
		frame:Hide()
		current = nil
		After(0.2, function()
			module:ShowNextBanner()
		end)
	end)

	-- Only runs while shown
	frame:SetScript("OnUpdate", function(self)
		if not self.timerStart then
			return
		end

		local width = self.timerWidth * (1 - (GetTime() - self.timerStart) / self.timerDuration)
		if width > 0 then
			self.timer:SetWidth(width)
			self.timer:Show()
		else
			self.timer:Hide()
		end
	end)

	return frame
end

----------------------------------------------------------------------------
-- Layouts
----------------------------------------------------------------------------

-- Every region starts hidden, each layout shows what it uses
local function ResetRegions(frame)
	if frame.cityArt then
		frame.cityArt:Hide()
	end
	frame.accent:Hide()
	frame.kicker:Hide()
	frame.title:Hide()
	frame.oldLevel:Hide()
	frame.subtitle:Hide()
	frame.pvp:Hide()
	frame.arrow:Hide()
	frame.line:Hide()
	frame.icon:Hide()
	frame.iconBG:Hide()
	frame.bar:Hide()
	frame.barText:Hide()
	for _, chip in ipairs(frame.chips) do
		chip:Hide()
	end

	for _, fs in ipairs({ frame.kicker, frame.title, frame.oldLevel, frame.subtitle, frame.pvp, frame.barText }) do
		fs:ClearAllPoints()
		fs:SetWidth(0)
		fs:SetJustifyH("CENTER")
	end
end

local function ShowText(fs, text, base, size, r, g, b)
	SetFont(fs, base, size)
	fs:SetText(text)
	if r then
		fs:SetTextColor(r, g, b)
	end
	fs:Show()
	return fs:GetStringHeight() or size
end

-- Chips in centered rows that wrap inside the banner
local function LayoutChips(frame, unlocks, top, db)
	local innerWidth = WIDE_WIDTH - PADDING * 2
	local rows, row, rowWidth = {}, {}, 0

	local shown = min(#unlocks, MAX_CHIPS)
	local extra = #unlocks - shown
	for i = 1, shown + (extra > 0 and 1 or 0) do
		local chip = frame.chips[i] or CreateChip(frame)
		frame.chips[i] = chip

		local unlock = unlocks[i]
		SetFont(chip.text, db.textFont, 12)
		if unlock and i <= shown then
			chip.text:SetText(unlock.text)
			chip.icon:SetTexture(unlock.icon or 134400)
			chip.icon:Show()
			chip.iconBG:Show()
			chip.text:ClearAllPoints()
			chip.text:SetPoint("LEFT", chip.icon, "RIGHT", 6, 0)
		else
			chip.text:SetText(format(L["+%d more"], extra))
			chip.icon:Hide()
			chip.iconBG:Hide()
			chip.text:ClearAllPoints()
			chip.text:SetPoint("LEFT", chip, "LEFT", 8, 0)
		end

		local textWidth = min(chip.text:GetStringWidth() or 0, innerWidth - CHIP_ICON_SIZE - 20)
		chip.text:SetWidth(textWidth)
		local width = textWidth + (chip.icon:IsShown() and (CHIP_ICON_SIZE + 16) or 16)
		chip:SetWidth(width)
		chip:Show()

		if #row > 0 and rowWidth + CHIP_GAP + width > innerWidth then
			tinsert(rows, { chips = row, width = rowWidth })
			row, rowWidth = {}, 0
		end
		rowWidth = rowWidth + (#row > 0 and CHIP_GAP or 0) + width
		tinsert(row, chip)
	end
	if #row > 0 then
		tinsert(rows, { chips = row, width = rowWidth })
	end

	local y = top
	for _, info in ipairs(rows) do
		local x = -info.width / 2
		for _, chip in ipairs(info.chips) do
			chip:ClearAllPoints()
			chip:SetPoint("TOPLEFT", frame, "TOP", x, -y)
			x = x + chip:GetWidth() + CHIP_GAP
		end
		y = y + CHIP_HEIGHT + 4
	end

	return y - top - (#rows > 0 and 4 or 0)
end

local LAYOUTS = {}

function LAYOUTS.levelUp(frame, data, db)
	frame:SetWidth(WIDE_WIDTH)
	frame.accent:SetColorTexture(COLOR_ACCENT[1], COLOR_ACCENT[2], COLOR_ACCENT[3], 1)
	frame.accent:Show()
	frame.timerColor = COLOR_ACCENT

	local y = PADDING
	local h = ShowText(frame.kicker, L["Level Up"]:upper(), db.textFont, 11, 0.6, 0.64, 0.68)
	frame.kicker:SetPoint("TOP", frame, "TOP", 0, -y)
	y = y + h + 2

	-- New level big in the middle, the old one small with an arrow to its left
	local bigHeight = ShowText(frame.title, Gradient(tostring(data.level)), db.titleFont, 40, 1, 1, 1)
	ShowText(frame.oldLevel, tostring(data.level - 1), db.textFont, 13, 0.47, 0.47, 0.47)
	frame.arrow:Show()
	frame.title:SetPoint("TOP", frame, "TOP", 0, -y)
	frame.arrow:SetPoint("RIGHT", frame.title, "LEFT", -8, -bigHeight * 0.12)
	frame.oldLevel:SetPoint("RIGHT", frame.arrow, "LEFT", -6, 0)
	y = y + bigHeight + 2

	h = ShowText(frame.subtitle, format(L["You reached level %d"], data.level), db.textFont, 13, unpack(COLOR_TEXT))
	frame.subtitle:SetPoint("TOP", frame, "TOP", 0, -y)
	y = y + h

	if data.unlocks and #data.unlocks > 0 then
		y = y + 10
		y = y + LayoutChips(frame, data.unlocks, y, db)
	end

	return y + PADDING + 2
end

function LAYOUTS.zone(frame, data, db)
	frame:SetWidth(WIDE_WIDTH)
	frame.timerColor = COLOR_ACCENT

	local y = PADDING - 2
	local h
	if not data.subOnly then
		h = ShowText(frame.title, Gradient(data.zone), db.titleFont, 26, 1, 1, 1)
		frame.title:SetPoint("TOP", frame, "TOP", 0, -y)
		frame.title:SetWidth(WIDE_WIDTH - PADDING * 2)
		y = y + h + 6
	end

	frame.line:SetPoint("TOP", frame, "TOP", 0, -y)
	frame.line:Show()
	y = y + 7

	if data.subZone then
		h = ShowText(frame.subtitle, data.subZone, db.textFont, 13, unpack(COLOR_TEXT))
		frame.subtitle:SetPoint("TOP", frame, "TOP", 0, -y)
		frame.subtitle:SetWidth(WIDE_WIDTH - PADDING * 2)
		y = y + h
	end

	if data.pvpText then
		local c = data.pvpColor
		h = ShowText(frame.pvp, data.pvpText, db.textFont, 12, c[1], c[2], c[3])
		frame.pvp:SetPoint("TOP", frame, "TOP", 0, -(y + 2))
		frame.pvp:SetWidth(WIDE_WIDTH - PADDING * 2)
		y = y + h + 2
	end

	return y + PADDING
end

function LAYOUTS.reputation(frame, data, db)
	frame:SetWidth(NARROW_WIDTH)
	local r, g, b = GetReactionColor(data.reaction)
	frame.accent:SetColorTexture(r, g, b, 1)
	frame.accent:Show()
	frame.timerColor = { r, g, b }

	frame.icon:SetTexture(data.icon)
	frame.icon:ClearAllPoints()
	frame.icon:SetPoint("LEFT", frame, "LEFT", PADDING, 0)
	frame.icon:Show()
	frame.iconBG:Show()

	local left = PADDING + REP_ICON_SIZE + 12
	local textWidth = NARROW_WIDTH - left - PADDING

	local y = PADDING - 2
	local h = ShowText(frame.kicker, data.name, db.textFont, 12, 0.6, 0.64, 0.68)
	frame.kicker:SetJustifyH("LEFT")
	frame.kicker:SetWidth(textWidth)
	frame.kicker:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -y)
	y = y + h + 1

	h = ShowText(frame.title, data.standing, db.titleFont, 18, r, g, b)
	frame.title:SetJustifyH("LEFT")
	frame.title:SetWidth(textWidth)
	frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -y)
	y = y + h + 5

	local bar = frame.bar
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -y)
	bar:SetWidth(textWidth)
	bar:SetStatusBarColor(r, g, b)
	bar:SetMinMaxValues(0, max(data.maximum, 1))
	bar:SetValue(data.current)
	bar:Show()
	y = y + REP_BAR_HEIGHT + 3

	if data.progressText then
		h = ShowText(frame.barText, data.progressText, db.textFont, 11, 0.53, 0.53, 0.53)
		frame.barText:SetJustifyH("LEFT")
		frame.barText:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -y)
		y = y + h
	end

	return max(y + PADDING - 2, REP_ICON_SIZE + PADDING * 2)
end

----------------------------------------------------------------------------
-- Queue
----------------------------------------------------------------------------

-- The capital the player stands in, also from one of its floors or sub-maps
local function GetCapitalMapID()
	local mapID = C_Map.GetBestMapForUnit("player")
	if not mapID or E:IsSecretValue(mapID) then
		return
	end

	Debug("zone map", mapID)
	if CAPITAL_MAPS[mapID] then
		return mapID
	end

	local info = C_Map.GetMapInfo(mapID)
	if info and info.parentMapID and CAPITAL_MAPS[info.parentMapID] then
		return info.parentMapID
	end
end

local function CreateCityArt(frame)
	local art = CreateFrame("Frame", nil, frame)
	art:SetFrameLevel(CITY_ART_LEVEL + 1)
	art:SetPoint("TOPLEFT", frame.backdrop, "TOPLEFT", E.mult * 2, -E.mult * 2)
	art:SetPoint("BOTTOMRIGHT", frame.backdrop, "BOTTOMRIGHT", -E.mult * 2, E.mult * 2)
	art:SetClipsChildren(true)
	art.tiles = {}

	-- Darker in the middle for the text, the edges fade into the backdrop
	local shade = art:CreateTexture(nil, "ARTWORK")
	shade:SetAllPoints()
	shade:SetColorTexture(0, 0, 0, CITY_ART_SHADE)

	local left = art:CreateTexture(nil, "ARTWORK", nil, 1)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	left:SetWidth(CITY_ART_EDGE)
	left:SetColorTexture(1, 1, 1, 1)
	art.left = left

	local right = art:CreateTexture(nil, "ARTWORK", nil, 1)
	right:SetPoint("TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT")
	right:SetWidth(CITY_ART_EDGE)
	right:SetColorTexture(1, 1, 1, 1)
	art.right = right

	frame.cityArt = art
	return art
end

-- The city's own world map art behind the zone banner: the full width of the
-- map, cropped to the banner's height around the middle. False when the map
-- has no art.
local function ShowCityArt(frame, mapID)
	local okLayers, layers = pcall(C_Map.GetMapArtLayers, mapID)
	local layer = okLayers and layers and layers[1]
	if not layer or not layer.layerWidth or layer.layerWidth <= 0 then
		return false
	end

	local okTextures, textures = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
	if not okTextures or not textures or #textures == 0 then
		return false
	end

	local art = frame.cityArt or CreateCityArt(frame)
	local width = frame:GetWidth() - E.mult * 4
	local height = frame:GetHeight() - E.mult * 4
	local scale = width / layer.layerWidth
	local tileWidth, tileHeight = layer.tileWidth * scale, layer.tileHeight * scale
	local columns = ceil(layer.layerWidth / layer.tileWidth)
	local cropTop = (layer.layerHeight * scale - height) / 2

	for i, fileID in ipairs(textures) do
		local tile = art.tiles[i]
		if not tile then
			tile = art:CreateTexture(nil, "BACKGROUND")
			art.tiles[i] = tile
		end

		local column, row = (i - 1) % columns, floor((i - 1) / columns)
		tile:SetTexture(fileID)
		tile:SetSize(tileWidth, tileHeight)
		tile:ClearAllPoints()
		tile:SetPoint("TOPLEFT", art, "TOPLEFT", column * tileWidth, -row * tileHeight + cropTop)
		tile:SetAlpha(CITY_ART_ALPHA)
		tile:Show()
	end
	for i = #textures + 1, #art.tiles do
		art.tiles[i]:Hide()
	end

	-- The edges fade into the banner's own see-through background
	local bg = E.media.backdropfadecolor
	local edgeAlpha = bg[4] * GetBackdropAlphaScale()
	art.left:SetGradient("HORIZONTAL", CreateColor(bg[1], bg[2], bg[3], edgeAlpha), CreateColor(bg[1], bg[2], bg[3], 0))
	art.right:SetGradient(
		"HORIZONTAL",
		CreateColor(bg[1], bg[2], bg[3], 0),
		CreateColor(bg[1], bg[2], bg[3], edgeAlpha)
	)

	art:Show()
	return true
end

local function StopCurrent()
	if not banner then
		return
	end

	banner.AnimIn:Stop()
	banner.AnimOut:Stop()
	banner:Hide()
	current = nil
end

function module:ShowNextBanner()
	if current or not banner then
		return
	end

	local data = tremove(queue, 1)
	if not data then
		return
	end

	current = data
	local db = GetDB()

	ResetRegions(banner)
	local height = LAYOUTS[data.kind](banner, data, db)
	banner:SetHeight(height)

	-- A capital gets its map art behind the zone banner
	if data.mapID and db.banner.cityArt then
		ShowCityArt(banner, data.mapID)
	end

	local bg = E.media.backdropfadecolor
	banner.backdrop:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] * GetBackdropAlphaScale())
	banner.backdrop:SetBackdropBorderColor(unpack(E.media.bordercolor))

	local tc = banner.timerColor
	banner.timer:SetColorTexture(tc[1], tc[2], tc[3], 0.8)

	local duration = db.banner.duration or 4
	if data.subOnly then
		duration = duration * SUBZONE_DURATION_SCALE
	end

	-- Starts above its spot and slides down into it, like the toasts do
	banner:ClearAllPoints()
	banner:SetPoint("TOP", anchorFrame, "TOP", 0, SLIDE_OFFSET)
	banner:SetAlpha(0)
	banner:Show()
	banner.AnimIn.AnimMove:SetOffset(0, -SLIDE_OFFSET)
	banner.AnimOut.AnimMove:SetOffset(0, SLIDE_OFFSET)
	banner.AnimOut.AnimSleep:SetDuration(duration)
	banner.AnimIn:Play()
	banner.AnimOut:Play()

	banner.timerWidth = banner:GetWidth() - E.mult * 2
	banner.timerDuration = duration + ANIM_DURATION
	banner.timerStart = GetTime()
end

-- force: a test from the options, it replaces whatever shows right now
function module:QueueBanner(data, force)
	if not anchorFrame then
		return
	end

	banner = banner or BuildBanner()

	-- Only the latest zone matters
	if data.kind == "zone" then
		for i = #queue, 1, -1 do
			if queue[i].kind == "zone" then
				tremove(queue, i)
			end
		end
		if current and current.kind == "zone" then
			force = true
		end
	end

	local position = #queue + 1
	for i = 1, #queue do
		if PRIORITY[data.kind] < PRIORITY[queue[i].kind] then
			position = i
			break
		end
	end
	tinsert(queue, force and 1 or position, data)

	if force then
		StopCurrent()
	end

	self:ShowNextBanner()
end

----------------------------------------------------------------------------
-- Level up
----------------------------------------------------------------------------

-- What the game lists for a level (spells, dungeons, ...) without the level
-- toast itself
local function GetLevelUnlocks(level)
	local unlocks = {}
	local get = C_EventToastManager and C_EventToastManager.GetLevelUpDisplayToastsFromLevel
	if not get then
		return unlocks
	end

	local ok, toasts = pcall(get, level)
	if not ok or type(toasts) ~= "table" then
		return unlocks
	end

	local levelUpType = Enum.EventToastEventType and Enum.EventToastEventType.LevelUp
	for _, info in ipairs(toasts) do
		Debug("level", level, "toast", info.eventType, info.title, info.subtitle, info.iconFileID)
		if info.eventType ~= levelUpType then
			local text = info.subtitle ~= "" and info.subtitle or info.title
			if text and text ~= "" then
				tinsert(unlocks, { text = text, icon = info.iconFileID })
			end
		end
	end

	return unlocks
end

function module:ShowLevelUpBanner(level, force)
	self:QueueBanner({ kind = "levelUp", level = level, unlocks = GetLevelUnlocks(level) }, force)
end

local LEVEL_UP_TOAST_TYPES
local function IsLevelUpToast(eventType)
	if not LEVEL_UP_TOAST_TYPES then
		local types = Enum.EventToastEventType or {}
		LEVEL_UP_TOAST_TYPES = {}
		for _, key in ipairs({ "LevelUp", "LevelUpSpell", "LevelUpDungeon", "LevelUpRaid", "LevelUpPvP" }) do
			if types[key] then
				LEVEL_UP_TOAST_TYPES[types[key]] = true
			end
		end
	end

	return LEVEL_UP_TOAST_TYPES[eventType]
end

-- The toast manager also shows scenario, M+ and renown toasts, so it keeps
-- running: it only turns invisible while one of its level-up toasts is up.
-- Alpha only, no Blizzard code is called or replaced.
function module:HookLevelUpToasts()
	local manager = _G.EventToastManagerFrame
	if self.levelUpToastHooked or not manager or not manager.DisplayToast then
		return
	end
	self.levelUpToastHooked = true

	hooksecurefunc(manager, "DisplayToast", function(frame)
		local toast = frame.currentDisplayingToast
		local info = toast and toast.toastInfo
		if info and module:IsBannerEnabled("levelUp") and IsLevelUpToast(info.eventType) then
			frame:SetAlpha(0)
			module.levelUpToastHidden = true
		elseif module.levelUpToastHidden then
			frame:SetAlpha(1)
			module.levelUpToastHidden = nil
		end
	end)
end

----------------------------------------------------------------------------
-- Zone
----------------------------------------------------------------------------

local function GetPvPLine()
	local getInfo = C_PvP and C_PvP.GetZonePVPInfo or _G.GetZonePVPInfo
	if not getInfo then
		return
	end

	local pvpType, _, factionName = getInfo()
	local info = pvpType and PVP_INFO[pvpType]
	if not info then
		return
	end

	local text = _G[info.text]
	if info.faction then
		if not factionName or factionName == "" then
			return
		end
		text = format(text, factionName)
	end

	return text, info.color
end

-- subOnly: only the subzone changed, the banner shows just that line
function module:ShowZoneBanner(zone, subZone, subOnly, force)
	if not zone or zone == "" then
		return
	end

	local pvpText, pvpColor
	if not subOnly then
		pvpText, pvpColor = GetPvPLine()
	end

	self:QueueBanner({
		kind = "zone",
		zone = zone,
		subZone = subZone ~= "" and subZone ~= zone and subZone or nil,
		subOnly = subOnly,
		pvpText = pvpText,
		pvpColor = pvpColor,
		mapID = GetCapitalMapID(),
	}, force)
end

local function OnZoneChanged(event)
	local zone, subZone = GetZoneText(), GetSubZoneText()
	if zone ~= lastZone or event == "ZONE_CHANGED_NEW_AREA" then
		local changed = zone ~= lastZone or subZone ~= lastSubZone
		lastZone, lastSubZone = zone, subZone
		-- A loading screen back into the same spot is no news
		if changed then
			module:ShowZoneBanner(zone, subZone)
		end
	elseif subZone ~= lastSubZone then
		lastSubZone = subZone
		if subZone ~= "" and subZone ~= zone then
			module:ShowZoneBanner(zone, subZone, true)
		end
	end
end

-- ElvUI's "Hide Zone Text" works the same way, so both can be on
function module:UpdateBlizzardZoneText()
	local zoneTextFrame = _G.ZoneTextFrame
	if not zoneTextFrame then
		return
	end

	local take = self:IsBannerEnabled("zone")
	if take then
		for _, event in ipairs(ZONE_EVENTS) do
			zoneTextFrame:UnregisterEvent(event)
		end
		self.zoneTextTaken = true
	elseif self.zoneTextTaken then
		self.zoneTextTaken = nil
		if not E.db.general.hideZoneText then
			for _, event in ipairs(ZONE_EVENTS) do
				zoneTextFrame:RegisterEvent(event)
			end
		end
	end

	if not self.zoneTextToggleHooked then
		local misc = E:GetModule("Misc", true)
		if misc and misc.ZoneTextToggle then
			self.zoneTextToggleHooked = true
			hooksecurefunc(misc, "ZoneTextToggle", function()
				if module:IsBannerEnabled("zone") then
					for _, event in ipairs(ZONE_EVENTS) do
						zoneTextFrame:UnregisterEvent(event)
					end
				end
			end)
		end
	end
end

----------------------------------------------------------------------------
-- Reputation
----------------------------------------------------------------------------

-- A faction's rank as a number that grows with each step, plus what the
-- banner shows. Renown is left out, the game has its own toast for it.
local function GetFactionRank(factionID)
	if not factionID or E:IsSecretValue(factionID) then
		return
	end
	if C_Reputation.IsMajorFaction and C_Reputation.IsMajorFaction(factionID) then
		return
	end

	local data = C_Reputation.GetFactionDataByID(factionID)
	if not data or not data.name or (data.isHeader and not data.isHeaderWithRep) then
		return
	end
	if E:IsSecretValue(data.reaction) or E:IsSecretValue(data.currentStanding) then
		return
	end

	local reaction = data.reaction
	if reaction < 1 then
		reaction = 1
	end

	local getFriendship = C_GossipInfo and C_GossipInfo.GetFriendshipReputation
	local friendship = getFriendship and getFriendship(factionID)
	if friendship and friendship.friendshipFactionID and friendship.friendshipFactionID > 0 then
		local getRanks = C_GossipInfo.GetFriendshipReputationRanks
		local ranks = getRanks and getRanks(factionID)
		local threshold = friendship.reactionThreshold or 0
		local nextThreshold = friendship.nextThreshold
		return ranks and ranks.currentLevel or 0,
			{
				name = data.name,
				standing = friendship.reaction,
				reaction = reaction,
				threshold = threshold,
				nextThreshold = nextThreshold or huge,
				standingValue = friendship.standing or 0,
			}
	end

	return reaction,
		{
			name = data.name,
			standing = _G["FACTION_STANDING_LABEL" .. reaction] or _G.UNKNOWN,
			reaction = reaction,
			threshold = data.currentReactionThreshold,
			nextThreshold = data.nextReactionThreshold,
			standingValue = data.currentStanding,
		}
end

local REP_ICON = "Interface\\Icons\\Achievement_Reputation_01"

function module:ShowReputationBanner(factionID, force)
	local _, info = GetFactionRank(factionID)
	if not info then
		return
	end

	local progress, maximum, progressText
	if info.nextThreshold == huge or info.nextThreshold <= info.threshold then
		progress, maximum = 1, 1
	else
		progress = info.standingValue - info.threshold
		maximum = info.nextThreshold - info.threshold
		progressText = format("%s / %s", BreakUpLargeNumbers(progress), BreakUpLargeNumbers(maximum))
	end

	self:QueueBanner({
		kind = "reputation",
		name = info.name,
		standing = info.standing,
		reaction = info.reaction,
		current = progress,
		maximum = maximum,
		progressText = progressText,
		icon = REP_ICON,
	}, force)
end

-- Ranks seen so far, so a step up can be told. Factions under collapsed
-- headers are not listed and get their first rank on their first change.
local function PrimeFactionRanks()
	wipe(factionRanks)
	local num = C_Reputation.GetNumFactions and C_Reputation.GetNumFactions() or 0
	for i = 1, num do
		local data = C_Reputation.GetFactionDataByIndex(i)
		if data and data.factionID and data.factionID > 0 then
			factionRanks[data.factionID] = GetFactionRank(data.factionID)
		end
	end
end

local function OnFactionStandingChanged(factionID)
	local rank = GetFactionRank(factionID)
	if not rank then
		return
	end

	local old = factionRanks[factionID]
	factionRanks[factionID] = rank
	Debug("faction", factionID, "rank", old, "->", rank)
	if old and rank > old then
		module:ShowReputationBanner(factionID)
	end
end

-- For the test button: the watched faction, else the first one with a rank
function module:GetTestFactionID()
	local watched = C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData()
	if watched and watched.factionID and watched.factionID > 0 and GetFactionRank(watched.factionID) then
		return watched.factionID
	end

	local num = C_Reputation.GetNumFactions and C_Reputation.GetNumFactions() or 0
	for i = 1, num do
		local data = C_Reputation.GetFactionDataByIndex(i)
		if data and data.factionID and data.factionID > 0 and GetFactionRank(data.factionID) then
			return data.factionID
		end
	end
end

----------------------------------------------------------------------------
-- Tests and setup
----------------------------------------------------------------------------

function module:TestBanner(kind)
	if kind == "levelUp" then
		self:ShowLevelUpBanner(UnitLevel("player"), true)
	elseif kind == "zone" then
		self:ShowZoneBanner(GetZoneText(), GetSubZoneText(), false, true)
	elseif kind == "reputation" then
		local factionID = self:GetTestFactionID()
		if factionID then
			self:ShowReputationBanner(factionID, true)
		else
			F.Print(L["No reputation to show."])
		end
	end
end

local function OnEvent(_, event, ...)
	if event == "PLAYER_LEVEL_UP" then
		local level = ...
		if level and not E:IsSecretValue(level) then
			module:ShowLevelUpBanner(level)
		end
	elseif event == "FACTION_STANDING_CHANGED" then
		OnFactionStandingChanged(...)
	else
		OnZoneChanged(event)
	end
end

function module:InitializeBanners()
	anchorFrame = CreateFrame("Frame", nil, E.UIParent)
	anchorFrame:Size(WIDE_WIDTH, 60)
	anchorFrame:Point("TOP", E.UIParent, "TOP", 0, -220)
	E:CreateMover(
		anchorFrame,
		"MER_BannerMover",
		MER.Title .. L["Banner Mover"],
		nil,
		nil,
		nil,
		"ALL,SOLO,MERATHILISUI",
		nil,
		"mui,modules,Notification"
	)

	eventFrame = CreateFrame("Frame")
	eventFrame:SetScript("OnEvent", OnEvent)

	self:HookLevelUpToasts()
end

-- Called from UpdateEvents, every event only while its banner is on
function module:UpdateBanners()
	if not eventFrame then
		return
	end

	if self:IsBannerEnabled("levelUp") then
		eventFrame:RegisterEvent("PLAYER_LEVEL_UP")
	else
		eventFrame:UnregisterEvent("PLAYER_LEVEL_UP")
	end

	if self:IsBannerEnabled("reputation") then
		if not eventFrame:IsEventRegistered("FACTION_STANDING_CHANGED") then
			PrimeFactionRanks()
		end
		eventFrame:RegisterEvent("FACTION_STANDING_CHANGED")
	else
		eventFrame:UnregisterEvent("FACTION_STANDING_CHANGED")
	end

	local zone = self:IsBannerEnabled("zone")
	for _, event in ipairs(ZONE_EVENTS) do
		if zone then
			eventFrame:RegisterEvent(event)
		else
			eventFrame:UnregisterEvent(event)
		end
	end
	if zone and not lastZone then
		lastZone, lastSubZone = GetZoneText(), GetSubZoneText()
	end

	self:UpdateBlizzardZoneText()
end
