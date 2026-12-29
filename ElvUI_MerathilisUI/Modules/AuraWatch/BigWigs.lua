local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_AuraWatch")

--[[
	Keeps the BigWigs bars off the Aura Watch icons.

	The bars stay where BigWigs has them until their stack would run into a
	group. Then the stack starts right behind that group, in the direction it
	grows. In combat nobody may know which auras are shown, so the whole spot of
	a group counts and nothing jumps around during a fight.

	The BigWigs settings are never changed. While its anchors are unlocked they
	are where they were saved, so they can be moved as usual.
]]

local _G = _G
local abs, max = math.abs, math.max
local hooksecurefunc = hooksecurefunc
local next, pairs, tinsert = next, pairs, tinsert

local GAP = 8
local RESERVED_BARS = 5 -- room that is kept free for a stack
local EXPIRING_LEVEL = 15 -- fixed frame level of the anchor for the expiring bars

local anchors = {}
local listener = {}

local function GetBarSettings()
	local db = _G.BigWigsLoader and _G.BigWigsLoader.db
	local namespace = db and db:GetNamespace("BigWigs_Plugins_Bars", true)
	return namespace and namespace.profile
end

local lastEdges = {}

---Edges of a frame in the units of UIParent, nil when they are not known
local function GetEdges(frame)
	local left, bottom, width, height = frame:GetRect()
	if E:NotSecretValue(left) and left then
		local scale = frame:GetEffectiveScale() / _G.UIParent:GetEffectiveScale()
		lastEdges[frame] = { left * scale, (left + width) * scale, bottom * scale, (bottom + height) * scale }
	end

	-- A position the game hides in combat is still the last one we saw
	local edges = lastEdges[frame]
	if edges then
		return edges[1], edges[2], edges[3], edges[4]
	end
end

---Finds the start of a stack that is clear of every group
---@param start number bottom of the first bar when growing up, its top when growing down
---@param length number
---@param up boolean?
---@param spots table[]
---@return number
local function FindFreeStart(start, length, up, spots)
	-- Every step moves the stack past a group for good
	for _ = 1, #spots do
		local moved = false
		for _, spot in next, spots do
			if up and spot.top + GAP > start and spot.bottom - GAP < start + length then
				start, moved = spot.top + GAP, true
			elseif not up and spot.bottom - GAP < start and spot.top + GAP > start - length then
				start, moved = spot.bottom - GAP, true
			end
		end
		if not moved then
			break
		end
	end

	return start
end

-- Runs after BigWigs has put the anchor at its saved position
local function PlaceAnchor(anchor)
	-- Unlocked: show the saved position, BigWigs saves the one it has on screen
	if anchor:IsShown() or not (module.db.enable and module.db.avoidBigWigs) then
		return
	end

	local db = GetBarSettings()
	local expiring = anchor:GetFrameLevel() == EXPIRING_LEVEL
	local position = db and db[expiring and "expPosition" or "normalPosition"]
	-- Bars that were attached to another frame on purpose stay there
	if not position or (position[5] or "UIParent") ~= "UIParent" then
		return
	end

	local left, right, bottom, top = GetEdges(anchor)
	if not left then
		return
	end

	-- Bar styles can hang the icon outside of the bar
	local height = top - bottom
	local columnLeft, columnRight = left, right
	if db.icon then
		if db.iconPosition == "RIGHT" then
			columnRight = right + height + GAP
		else
			columnLeft = left - height - GAP
		end
	end

	local spots = {}
	for _, holder in pairs(module.holders) do
		if holder.occupied then
			local spotLeft, spotRight, spotBottom, spotTop = GetEdges(holder)
			if spotLeft and spotLeft < columnRight and spotRight > columnLeft then
				tinsert(spots, { bottom = spotBottom, top = spotTop })
			end
		end
	end

	local up
	if expiring then
		up = db.emphasizeGrowup
	else
		up = db.growup
	end

	local length = RESERVED_BARS * (height + max(db.spacing or 0, 0))
	local start = up and bottom or top
	local free = FindFreeStart(start, length, up, spots)
	if abs(free - start) < 0.5 then
		return
	end

	anchor:ClearAllPoints()
	anchor:SetPoint("BOTTOMLEFT", _G.UIParent, "BOTTOMLEFT", left, up and free or free - height)
end

local function RefixPosition(anchor)
	anchor:RefixPosition()
end

-- The anchors have no names, but nothing else has their fields
local function FindAnchors()
	if next(anchors) then
		return true
	end

	for _, frame in next, { _G.UIParent:GetChildren() } do
		if not frame:IsForbidden() and not frame:GetName() and frame.RefixPosition and frame.bars and frame.background then
			tinsert(anchors, frame)
			hooksecurefunc(frame, "RefixPosition", PlaceAnchor)
			frame:HookScript("OnShow", RefixPosition)
			frame:HookScript("OnHide", RefixPosition)
		end
	end

	return next(anchors) ~= nil
end

function module:UpdateBigWigsBars()
	if not _G.BigWigsLoader then
		return
	end

	local active = self.db.enable and self.db.avoidBigWigs
	if active then
		-- Every new bar checks the position, that also notices moved groups
		if not self.bigWigsListening then
			self.bigWigsListening = true
			_G.BigWigsLoader.RegisterMessage(listener, "BigWigs_StartBar", function()
				module:UpdateBigWigsBars()
			end)
		end
	elseif self.bigWigsListening then
		self.bigWigsListening = false
		_G.BigWigsLoader.UnregisterMessage(listener, "BigWigs_StartBar")
	end

	if not next(anchors) and not (active and FindAnchors()) then
		return
	end

	for _, anchor in next, anchors do
		-- Goes back to the saved position when this is turned off
		anchor:RefixPosition()
	end
end
