local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_BagCategories") ---@class BagCategories

local type = type

local C_Item_IsEquippableItem = C_Item.IsEquippableItem

-------------------------------------------------------------------------------
--  Equipment set name label
-------------------------------------------------------------------------------
-- Writes the name of the equipment set(s) a piece of gear belongs to on its
-- slot, for bag and bank slots alike. The names come from the item's
-- "Equipment Sets:" tooltip line, which CategoryFrame.lua already reads (and
-- caches per item GUID) for the set marker, so this costs no extra scan while
-- the marker is on. The label is created on the first name and cleared on
-- every paint, because slot buttons are pooled.

local function ClearLabel(btn)
	if btn.setNameLabel then
		btn.setNameLabel:SetText("")
	end
end

local function GetLabel(btn)
	local label = btn.setNameLabel
	if not label then
		label = btn:CreateFontString(nil, "OVERLAY")
		label:SetWordWrap(false)
		label:SetMaxLines(1)
		btn.setNameLabel = label
	end
	return label
end

-- Called from UpdateSlotVisual after the item level and bind type texts
function module.PaintSetNameLabel(btn, entry)
	local db = module.db and module.db.setName

	-- List rows show the item name next to a small icon, no room there
	if not (db and db.enable) or btn.iconFrame or not (entry and entry.itemLink and entry.bagID) then
		ClearLabel(btn)
		return
	end

	-- The bind type text wins a shared spot (an unbound piece in a set is rare)
	local infoDB = module.db.itemInfo
	if entry.bindText and infoDB and infoDB.font.position == db.font.position then
		ClearLabel(btn)
		return
	end

	if not C_Item_IsEquippableItem(entry.itemLink) then
		ClearLabel(btn)
		return
	end

	local names = module.GetItemEquipmentSets(entry.bagID, entry.slotID)
	if type(names) ~= "string" then
		ClearLabel(btn)
		return
	end

	local label = GetLabel(btn)
	local font = db.font
	label:FontTemplate(font.name, font.size, font.style)
	module.PositionSlotText(label, font.position)
	-- Kept inside the slot, a long name ends in "..."
	local width = btn:GetWidth()
	if width > 4 then
		label:SetWidth(width - 4)
	end
	label:SetJustifyH(
		(font.position == "TOPLEFT" or font.position == "LEFT" or font.position == "BOTTOMLEFT") and "LEFT"
			or (font.position == "TOPRIGHT" or font.position == "RIGHT" or font.position == "BOTTOMRIGHT") and "RIGHT"
			or "CENTER"
	)
	label:SetTextColor(1, 1, 1)
	label:SetText(names)
end
