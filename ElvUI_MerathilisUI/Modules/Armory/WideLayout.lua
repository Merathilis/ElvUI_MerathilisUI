local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Armory") ---@class Armory

--------------------------------------------------------------------------------
-- Wide layout of the character page
--
-- Widens the item page of the character frame and gives every slot two lines of text on
-- its inner side: the item name in quality color, below it the item level, the sockets and
-- the enchant, over a glow and a thin line in quality color that fade out towards the
-- model. The right column is mirrored, the weapons stand apart below the model with their
-- text on the outside. The stats keep their size.
--
-- Core.lua asks IsWideLayout and calls UpdateWideLayout (frame, slot and model positions)
-- and UpdateWideSlot (texts and glow of one slot). The options preview uses LayoutWideTexts
-- and SetWideGlow on its own slots. Retail only: Forever has another character frame.
--------------------------------------------------------------------------------
local M = E:GetModule("Misc")

local _G = _G
local floor, max = math.floor, math.max
local gsub, strmatch = string.gsub, string.match
local ipairs, next, pairs, unpack, wipe = ipairs, next, pairs, unpack, wipe

local CreateFrame = CreateFrame
local GetInventoryItemLink = GetInventoryItemLink
local GetInventoryItemQuality = GetInventoryItemQuality
local InCombatLockdown = InCombatLockdown
local UpdateUIPanelPositions = UpdateUIPanelPositions

local GetItemQualityColor = C_Item.GetItemQualityColor

-- Blizzard's sizes of the character frame and its model (CharacterFrame.xml, PaperDollFrame.xml)
local BASE_WIDTH = _G.PANEL_DEFAULT_WIDTH or 338
local BASE_HEIGHT = _G.PANEL_DEFAULT_HEIGHT or 424
local INSET_RIGHT, INSET_BOTTOM = _G.PANEL_INSET_RIGHT_OFFSET or -6, _G.PANEL_INSET_BOTTOM_OFFSET or 4
local MODEL_WIDTH, MODEL_HEIGHT = 231, 320
-- Center of the item page, the middle of Blizzard's inset
local PAGE_CENTER = 168

local SLOT_SPACING = 8
local WEAPON_GAP = 56
local WEAPON_BOTTOM = 10
-- Room for the wider slot spacing and for the weapons below the last slot row
local EXTRA_HEIGHT = 54

-- Share of the page width the line of a slot takes, the names may run a bit past it
local LINE_SHARE = 0.28
local NAME_OVERHANG = 24
local GLOW_HEIGHT = 16
-- Leaves room for the upgrade bar between the icon and the text
local TEXT_OFFSET = 10
local TEXT_GAP = 5
local SOCKET_SIZE = 12
local NUM_SOCKETS = 10

local HEADER_LINE_OFFSET = 57
local DIVIDER_ALPHA = 0.25

local EMPTY_COLOR = { 0.5, 0.5, 0.5 }

-- ElvUI gives shirt and tabard no strings, they only get their name and the glow
local PLAIN_SLOTS = { "ShirtSlot", "TabardSlot" }

-- Each slot of a column hangs on the one above it
local SLOT_COLUMNS = {
	{ "HeadSlot", "NeckSlot", "ShoulderSlot", "BackSlot", "ChestSlot", "ShirtSlot", "TabardSlot", "WristSlot" },
	{
		"HandsSlot",
		"WaistSlot",
		"LegsSlot",
		"FeetSlot",
		"Finger0Slot",
		"Finger1Slot",
		"Trinket0Slot",
		"Trinket1Slot",
	},
}

-- The anchors Blizzard and ElvUI gave the slots, for turning the layout off again
local savedPoints = {}

local function SavePoints(frame)
	if savedPoints[frame] then
		return
	end

	local points = {}
	for index = 1, frame:GetNumPoints() do
		points[index] = { frame:GetPoint(index) }
	end
	savedPoints[frame] = points
end

local function RestorePoints()
	for frame, points in pairs(savedPoints) do
		frame:ClearAllPoints()
		for _, point in ipairs(points) do
			frame:SetPoint(unpack(point))
		end
	end
	wipe(savedPoints)
end

---@return boolean
function module:IsWideLayout()
	local db = self.db
	return (E.Retail and db and db.enable and db.wideLayout.enable) or false
end

---Length of the line under a slot
---@return number
function module:GetWideLineWidth()
	return floor((BASE_WIDTH + self.db.wideLayout.extraWidth) * LINE_SHARE)
end

---Name of an equipped item from its link, without the quality icon of crafted items
---@param slotId number
---@return string
function module:GetSlotItemName(slotId)
	local link = GetInventoryItemLink("player", slotId)
	local name = link and strmatch(link, "|h%[(.-)%]|h")
	return name and strtrim((gsub(name, "|A.-|a", ""))) or ""
end

--------------------------------------------------------------------------------
-- Slots
--------------------------------------------------------------------------------

---Glow and line under a slot, growing out of its inner edge
---@param slot Frame item slot
---@param isLeft boolean the text side is right of the slot
---@param r number
---@param g number
---@param b number
---@param frameLevel number level below the model and the slot
function module:SetWideGlow(slot, isLeft, r, g, b, frameLevel)
	local glow = slot.MERWideGlow

	if not self.db.pageInfo.itemQualityGradientEnabled then
		if glow then
			glow:Hide()
		end
		return
	end

	if not glow then
		glow = CreateFrame("Frame", nil, slot)
		if isLeft then
			glow:SetPoint("BOTTOMLEFT", slot, "BOTTOMRIGHT", 0, 0)
		else
			glow:SetPoint("BOTTOMRIGHT", slot, "BOTTOMLEFT", 0, 0)
		end

		glow.Texture = glow:CreateTexture(nil, "OVERLAY")
		glow.Texture:SetAllPoints()
		glow.Texture:SetTexture(I.Media.Textures.ArmorySlotGlow)

		-- The opaque bottom rows of the same texture
		glow.Line = glow:CreateTexture(nil, "OVERLAY", nil, 1)
		glow.Line:SetTexture(I.Media.Textures.ArmorySlotGlow)
		glow.Line:SetPoint("BOTTOMLEFT")
		glow.Line:SetPoint("BOTTOMRIGHT")
		glow.Line:SetHeight(E.mult or 1)

		-- The texture fades out to the right, the right column is mirrored
		local left, right = isLeft and 0 or 1, isLeft and 1 or 0
		glow.Texture:SetTexCoord(left, right, 0, 1)
		glow.Line:SetTexCoord(left, right, 0.96, 0.99)

		glow:Hide()
		slot.MERWideGlow = glow
	end

	glow:SetFrameLevel(max(frameLevel, 0))
	glow.Texture:SetVertexColor(r, g, b, self.db.wideLayout.glowAlpha)
	glow.Line:SetVertexColor(r, g, b, 1)

	-- Only a new size or a bar that was hidden plays the animation, see UpdatePageStrings
	local width = self:GetWideLineWidth()
	if glow.lineWidth ~= width or not glow:IsShown() then
		glow.lineWidth = width
		glow:SetSize(width, GLOW_HEIGHT)
		self:SetupGrowAnimation(glow)
		glow.GrowIn.Grow:SetChange(width)
		glow:Show()
		self:PlayAnimation(glow.GrowIn)
	end
end

---Name on the first line; item level, sockets and enchant in a row on the second one.
---Sockets and texts are ElvUI's own regions, they only move
---@param slot Frame item slot with iLvlText and enchantText (shirt and tabard: without)
---@param isLeft boolean the text side is right of the slot
---@param name string
---@param r number
---@param g number
---@param b number
function module:LayoutWideTexts(slot, isLeft, name, r, g, b)
	local point, relativePoint = "LEFT", "RIGHT"
	local direction = 1
	if not isLeft then
		point, relativePoint, direction = "RIGHT", "LEFT", -1
	end

	local textWidth = self:GetWideLineWidth() + NAME_OVERHANG - TEXT_OFFSET

	local nameText = slot.MERWideName
	if not nameText then
		nameText = slot:CreateFontString(nil, "OVERLAY")
		nameText:SetPoint("TOP" .. point, slot, "TOP" .. relativePoint, direction * TEXT_OFFSET, -4)
		nameText:SetJustifyH(point)
		nameText:SetWordWrap(false)
		slot.MERWideName = nameText
	end
	WF.SetFontWithDB(nameText, self.db.wideLayout.nameFont)
	nameText:SetWidth(textWidth)
	nameText:SetText(name)
	nameText:SetTextColor(r, g, b)
	nameText:Show()

	local iLvlText, enchantText = slot.iLvlText, slot.enchantText
	if not (iLvlText and enchantText) then
		return
	end

	-- Start of the next region in the second line, seen from the slot's inner edge
	local offset = TEXT_OFFSET

	-- ElvUI can show the item level on the icon, it stays there then
	if not E.db.general.itemLevel.showOnItem then
		iLvlText:ClearAllPoints()
		iLvlText:SetPoint("BOTTOM" .. point, slot, "BOTTOM" .. relativePoint, direction * offset, 4)
		iLvlText:SetTextColor(1, 1, 1)

		local width = iLvlText:GetStringWidth()
		if width > 0 then
			offset = offset + width + TEXT_GAP
		end
	end

	for index = 1, NUM_SOCKETS do
		local socket = slot["textureSlot" .. index]
		local backdrop = slot["textureSlotBackdrop" .. index]
		if not (socket and backdrop and backdrop:IsShown()) then
			break
		end

		socket:SetSize(SOCKET_SIZE, SOCKET_SIZE)
		socket:SetTexCoords()
		socket:ClearAllPoints()
		socket:SetPoint("BOTTOM" .. point, slot, "BOTTOM" .. relativePoint, direction * offset, 4)
		offset = offset + SOCKET_SIZE + TEXT_GAP
	end

	enchantText:ClearAllPoints()
	enchantText:SetPoint("BOTTOM" .. point, slot, "BOTTOM" .. relativePoint, direction * offset, 4)
	enchantText:SetJustifyH(point)
	enchantText:SetWordWrap(false)
	enchantText:SetWidth(max(textWidth + TEXT_OFFSET - offset, 1))
end

local function HideWideSlot(slot)
	if slot.MERWideName then
		slot.MERWideName:Hide()
	end
	if slot.MERWideGlow then
		slot.MERWideGlow:Hide()
	end
end

---Takes the layout off a slot, ElvUI's text positions come back with M:UpdateSlotPoints
---@param slot Frame
function module:ResetWideSlot(slot)
	HideWideSlot(slot)

	if slot.enchantText then
		slot.enchantText:SetWidth(0)
		slot.enchantText:SetWordWrap(true)
	end
end

---@param slot Frame item slot of the character frame
---@param slotOptions table entry of module.characterSlots
---@param slotId number inventory slot
---@param color table? quality color of the item, nil for an empty slot
function module:UpdateWideSlot(slot, slotOptions, slotId, color)
	local r, g, b = unpack(color or EMPTY_COLOR)
	local isLeft = slotOptions.direction == self.enumDirection.LEFT

	self:LayoutWideTexts(slot, isLeft, color and self:GetSlotItemName(slotId) or "", r, g, b)
	self:SetWideGlow(slot, isLeft, r, g, b, self.frameModel:GetFrameLevel() - 1)
end

---Shirt and tabard, after ElvUI went through the other slots
function module:UpdateWidePlainSlots()
	if not self:IsWideLayout() then
		return
	end

	for _, slotName in ipairs(PLAIN_SLOTS) do
		local slot = _G["Character" .. slotName]
		local slotId = slot:GetID()
		local quality = GetInventoryItemQuality("player", slotId)

		local color
		if quality then
			local r, g, b = GetItemQualityColor(quality)
			color = { r, g, b }
		end
		self:UpdateWideSlot(slot, self.characterSlots[slotName], slotId, color)
	end
end

--------------------------------------------------------------------------------
-- Character frame
--------------------------------------------------------------------------------

---Square background images: full width, cut evenly from the top and the bottom
local function CropWideBackground(texture, width, height)
	local cut = max(1 - height / width, 0) / 2
	texture:SetTexCoord(0, 1, cut, 1 - cut)
end

---Thin lines that frame the item page: below the header and beside the stats
function module:UpdateWideDividers()
	local background = self.frame.MERBackground
	local headerLine, statsLine = background.MERHeaderLine, background.MERStatsLine

	if not (self:IsWideLayout() and self.db.wideLayout.dividers) then
		if headerLine then
			headerLine:Hide()
			statsLine:Hide()
		end
		return
	end

	if not headerLine then
		headerLine = background:CreateTexture(nil, "ARTWORK", nil, 3)
		headerLine:SetColorTexture(1, 1, 1, DIVIDER_ALPHA)
		headerLine:SetHeight(E.mult or 1)
		background.MERHeaderLine = headerLine

		statsLine = background:CreateTexture(nil, "ARTWORK", nil, 3)
		statsLine:SetColorTexture(1, 1, 1, DIVIDER_ALPHA)
		statsLine:SetWidth(E.mult or 1)
		background.MERStatsLine = statsLine
	end

	-- Right edge of the item page
	local right = BASE_WIDTH + INSET_RIGHT + self.db.wideLayout.extraWidth

	headerLine:ClearAllPoints()
	headerLine:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 1, -HEADER_LINE_OFFSET)
	headerLine:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", right, -HEADER_LINE_OFFSET)
	headerLine:Show()

	statsLine:ClearAllPoints()
	statsLine:SetPoint("TOPLEFT", self.frame, "TOPLEFT", right, -HEADER_LINE_OFFSET)
	statsLine:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", right, 1)
	statsLine:Show()
end

---Blizzard sets the width on every tab change and when the stats open or close, this runs
---after it. Its width table (characterFrameDisplayInfo) is only read: writing it would
---taint the character frame
function module:ApplyWideFrameSize()
	if not self:IsWideLayout() then
		return
	end

	local frame = self.frame
	if frame.activeSubframe ~= "PaperDollFrame" then
		-- Reputation and currencies keep Blizzard's size
		frame:SetHeight(BASE_HEIGHT)
		return
	end

	local extraWidth = self.db.wideLayout.extraWidth
	local width = _G.characterFrameDisplayInfo.Default.width + extraWidth
	local height = BASE_HEIGHT + EXTRA_HEIGHT

	frame:SetSize(width, height)
	frame.Inset:SetPoint(
		"BOTTOMRIGHT",
		frame,
		"BOTTOMLEFT",
		BASE_WIDTH + INSET_RIGHT + extraWidth,
		INSET_BOTTOM
	)
	CropWideBackground(frame.MERBackground.Texture, width, height)

	-- Windows beside the character frame move along
	if frame:IsShown() and not InCombatLockdown() then
		UpdateUIPanelPositions(frame)
	end
end

local function ApplySlotPositions(extraWidth)
	for _, column in ipairs(SLOT_COLUMNS) do
		for index = 2, #column do
			local slot = _G["Character" .. column[index]]
			SavePoints(slot)
			slot:ClearAllPoints()
			slot:SetPoint("TOPLEFT", _G["Character" .. column[index - 1]], "BOTTOMLEFT", 0, -SLOT_SPACING)
		end
	end

	local mainHand, offHand = _G.CharacterMainHandSlot, _G.CharacterSecondaryHandSlot
	local center = PAGE_CENTER + extraWidth / 2

	SavePoints(mainHand)
	mainHand:ClearAllPoints()
	mainHand:SetPoint("BOTTOMRIGHT", _G.PaperDollItemsFrame, "BOTTOMLEFT", center - WEAPON_GAP / 2, WEAPON_BOTTOM)

	SavePoints(offHand)
	offHand:ClearAllPoints()
	offHand:SetPoint("TOPLEFT", mainHand, "TOPRIGHT", WEAPON_GAP, 0)
end

---Applies the layout or takes it back, runs with every settings update
function module:UpdateWideLayout()
	if not E.Retail then
		return
	end

	if not self:IsWideLayout() then
		self:RestoreWideLayout()
		return
	end

	local extraWidth = self.db.wideLayout.extraWidth

	if not self.wideLayoutActive then
		self.wideLayoutActive = true
		self.wideTexCoord = { self.frame.MERBackground.Texture:GetTexCoord() }
	end

	ApplySlotPositions(extraWidth)
	self.frameModel:SetSize(MODEL_WIDTH + extraWidth, MODEL_HEIGHT + EXTRA_HEIGHT)
	self:ApplyWideFrameSize()
	self:UpdateWideDividers()
end

function module:RestoreWideLayout()
	if not self.wideLayoutActive then
		return
	end
	self.wideLayoutActive = nil

	RestorePoints()
	self.frameModel:SetSize(MODEL_WIDTH, MODEL_HEIGHT)
	self.frame.MERBackground.Texture:SetTexCoord(unpack(self.wideTexCoord))

	local frame = self.frame
	frame:SetHeight(BASE_HEIGHT)
	if frame.activeSubframe == "PaperDollFrame" then
		frame:SetWidth(_G.characterFrameDisplayInfo.Default.width)
		frame.Inset:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", BASE_WIDTH + INSET_RIGHT, INSET_BOTTOM)
		if frame:IsShown() and not InCombatLockdown() then
			UpdateUIPanelPositions(frame)
		end
	end

	local background = frame.MERBackground
	if background.MERHeaderLine then
		background.MERHeaderLine:Hide()
		background.MERStatsLine:Hide()
	end

	for slotName in next, self.characterSlots do
		self:ResetWideSlot(_G["Character" .. slotName])
	end

	-- ElvUI's text and socket positions, sizes and colors
	M:UpdateSlotPoints("Character")
	for slotName in next, self.characterSlots do
		local slot = _G["Character" .. slotName]
		for index = 1, NUM_SOCKETS do
			local socket = slot["textureSlot" .. index]
			if socket then
				socket:SetSize(14, 14)
			end
		end
	end
	if frame:IsShown() then
		M:UpdateCharacterInfo()
	end
end
