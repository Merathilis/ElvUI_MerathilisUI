local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Armory") ---@class Armory

--------------------------------------------------------------------------------
-- Transmog indicator: a pink corner on the icon of each item that shows another
-- appearance than its own, like in Shadow & Light. Hovering the corner shows the
-- item of that appearance, a click links or previews it.
-- Retail only, WoW Forever has no transmog.
--------------------------------------------------------------------------------
local _G = _G
local GameTooltip = GameTooltip
local next = next

local CreateFrame = CreateFrame
local HandleModifiedItemClick = HandleModifiedItemClick
local IsModifiedClick = IsModifiedClick
local ItemLocation = ItemLocation
local SetItemRef = SetItemRef

local DoesItemExist = C_Item.DoesItemExist
local GetAppliedItemTransmogInfo = C_Item.GetAppliedItemTransmogInfo
local GetBaseItemTransmogInfo = C_Item.GetBaseItemTransmogInfo
local GetAppearanceSourceInfo = C_TransmogCollection and C_TransmogCollection.GetAppearanceSourceInfo
local GetSlotVisualInfo = C_Transmog and C_Transmog.GetSlotVisualInfo

local NO_TRANSMOG = Constants.Transmog and Constants.Transmog.NoTransmogID or 0

local INVSLOT_SHOULDER = 3
-- Neck, rings and trinkets have no look
local NO_APPEARANCE_SLOTS = { [2] = true, [11] = true, [12] = true, [13] = true, [14] = true }

-- Lifts the corner above the borders and texts of the slot
local CORNER_LEVEL = 3

-- Outfits belong to the slots since Midnight, the item itself may not know its transmog
local function GetSlotSource(slotId, isSecondary)
	local location = TransmogUtil.GetTransmogLocation(slotId, Enum.TransmogType.Appearance, isSecondary)
	local info = location and GetSlotVisualInfo(location:GetData())
	if not info then
		return
	end

	F.Developer.Debug("Armory", "Transmog slot", slotId, "base", info.baseVisualID, "applied", info.appliedVisualID)
	if info.appliedSourceID ~= NO_TRANSMOG and info.appliedVisualID ~= info.baseVisualID then
		return info.appliedSourceID
	end
end

-- An own appearance that was applied again is no transmog
local function GetOtherAppearance(info, base)
	if not (info and base) then
		return
	end

	local own = base.appearanceID
	local main, secondary = info.appearanceID or NO_TRANSMOG, info.secondaryAppearanceID or NO_TRANSMOG
	if main ~= NO_TRANSMOG and main ~= own then
		return main
	elseif secondary ~= NO_TRANSMOG and secondary ~= own then
		return secondary
	end
end

---Asks the slot first, then the item, then what the character model wears
---@param slotId number inventory slot
---@return number? sourceID appearance the slot shows instead of its item's own, nil without a transmog
function module:GetSlotTransmog(slotId)
	local location = ItemLocation:CreateFromEquipmentSlot(slotId)
	if NO_APPEARANCE_SLOTS[slotId] or not DoesItemExist(location) then
		return
	end

	-- Shoulders can have a second appearance for the other side
	local source = GetSlotSource(slotId, false) or (slotId == INVSLOT_SHOULDER and GetSlotSource(slotId, true))
	if source then
		return source
	end

	local base = GetBaseItemTransmogInfo(location)
	local applied = GetAppliedItemTransmogInfo(location)
	local scene = _G.CharacterModelScene
	local actor = scene and scene:GetPlayerActor()
	local worn = actor and actor:GetItemTransmogInfo(slotId)

	F.Developer.Debug(
		"Armory",
		"Transmog item",
		slotId,
		"base",
		base and base.appearanceID,
		"applied",
		applied and applied.appearanceID,
		"model",
		worn and worn.appearanceID
	)
	return GetOtherAppearance(applied, base) or GetOtherAppearance(worn, base)
end

local function GetSourceLink(sourceID)
	local info = GetAppearanceSourceInfo(sourceID)
	return info and info.itemLink
end

local function OnCornerEnter(corner)
	corner.texture:SetVertexColor(1, 0.8, 1)

	local link = GetSourceLink(corner.sourceID)
	if link then
		GameTooltip:SetOwner(corner, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink(link)
		GameTooltip:Show()
	end
end

local function OnCornerLeave(corner)
	corner.texture:SetVertexColor(1, 0.5, 1)
	GameTooltip:Hide()
end

-- Shift links the item in chat and Ctrl opens the dressing room, like on any item
local function OnCornerClick(corner)
	local link = GetSourceLink(corner.sourceID)
	if not link then
		return
	end

	if IsModifiedClick() then
		HandleModifiedItemClick(link)
	else
		SetItemRef(link, link, "LeftButton")
	end
end

---@param slot Frame item slot, the options preview passes its own
---@param sourceID number? appearance the corner stands for, nil hides it
---@param isRight boolean? slot of the right column, the corner sits on its outer side
function module:SetTransmogCorner(slot, sourceID, isRight)
	local corner = slot.MERTransmogCorner

	if sourceID and not corner then
		corner = CreateFrame("Button", nil, slot)
		corner:SetFrameLevel(slot:GetFrameLevel() + CORNER_LEVEL)
		corner:SetScript("OnEnter", OnCornerEnter)
		corner:SetScript("OnLeave", OnCornerLeave)
		corner:SetScript("OnClick", OnCornerClick)

		corner.texture = corner:CreateTexture(nil, "OVERLAY")
		corner.texture:SetAllPoints()
		corner.texture:SetTexture(I.Media.Textures.ArmoryTransmogCorner)
		corner.texture:SetVertexColor(1, 0.5, 1)

		if isRight then
			corner:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 2, -1)
			corner.texture:SetTexCoord(1, 0, 0, 1)
		else
			corner:SetPoint("BOTTOMLEFT", slot, "BOTTOMLEFT", -2, -1)
		end
		slot.MERTransmogCorner = corner
	end

	if corner then
		local size = self.db.pageInfo.transmogIndicatorSize
		corner:SetSize(size, size)
		corner.sourceID = sourceID
		corner:SetShown(sourceID ~= nil)
	end
end

function module:UpdateTransmogIndicators()
	if not E.Retail then
		return
	end

	local db = self.db
	local enabled = db and db.enable and db.pageInfo.transmogIndicator

	for slotName, options in next, self.characterSlots do
		local slot = _G["Character" .. slotName]
		local sourceID
		if enabled then
			sourceID = self:GetSlotTransmog(slot:GetID())
		end
		self:SetTransmogCorner(slot, sourceID, options.direction == self.enumDirection.RIGHT)
	end
end

function module:HideTransmogIndicators()
	for slotName in next, self.characterSlots do
		local slot = _G["Character" .. slotName]
		if slot then
			self:SetTransmogCorner(slot)
		end
	end
end
