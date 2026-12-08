local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options
local Preview = module.Preview

local min = math.min
local CreateFrame = CreateFrame
local GetMoneyString = GetMoneyString
local C_Item = C_Item
local C_TradeSkillUI = C_TradeSkillUI

-- A few rows of the Loot Feed, built and laid out by the module itself
-- (BuildRow, LayoutRow), so preview and feed share one look. Used as
-- `dialogControl` on a description named "lootFeed".

local PADDING = 8
-- Bismuth rank 3, shows the profession quality icon
local REAGENT_ID = 210932

local function GetQualityColor(quality)
	local color = _G.ITEM_QUALITY_COLORS[quality]
	return { color.r, color.g, color.b }
end

-- Names and icons from the item cache when there, else plain stand-ins
local function GetSamples()
	local reagentName = C_Item.GetItemNameByID(REAGENT_ID) or "Bismuth"
	local reagentQuality = C_TradeSkillUI
		and C_TradeSkillUI.GetItemReagentQualityInfo
		and C_TradeSkillUI.GetItemReagentQualityInfo(REAGENT_ID)
	local swordName = C_Item.GetItemNameByID(19019) or "Thunderfury"

	return {
		{
			icon = C_Item.GetItemIconByID(REAGENT_ID) or 132889,
			name = reagentName,
			quality = 1,
			color = GetQualityColor(1),
			-- A stand-in tier when the item is not cached yet
			qualityAtlas = reagentQuality and reagentQuality.iconChat or "Professions-ChatIcon-Quality-Tier3",
			countText = "x5",
			bumpText = "+2",
		},
		{
			icon = "Interface\\Icons\\INV_Misc_Coin_01",
			name = GetMoneyString(124805, true),
			color = { 1, 0.82, 0 },
			nameColor = { 0.87, 0.87, 0.87 },
		},
		{
			icon = C_Item.GetItemIconByID(19019) or 135349,
			name = swordName,
			quality = 5,
			color = GetQualityColor(5),
			countText = "80",
			countColor = { 0.6, 0.64, 0.68 },
		},
	}
end

local function GetLootFeed()
	return MER:GetModule("MER_LootFeed")
end

local function Build(widget)
	widget.holder = CreateFrame("Frame", nil, widget.frame)
	widget.rows = {}
	for i = 1, 3 do
		local row = GetLootFeed():BuildRow(widget.holder)
		row:EnableMouse(false)
		widget.rows[i] = row
	end
end

local function Update(widget)
	local db = E.db.mui.lootFeed
	local samples = GetSamples()
	local count = min(db.maxRows, #widget.rows)

	local height = count * db.rowHeight + (count - 1) * db.spacing
	widget.frame:SetHeight(height + PADDING * 2)

	local holder = widget.holder
	holder:SetSize(db.width, height)
	holder:ClearAllPoints()
	holder:SetPoint("CENTER", widget.frame, "CENTER")
	holder:SetFrameLevel(widget.frame:GetFrameLevel() + 1)

	-- Same rule as the feed: the automatic position always grows up
	local up = db.position == "AUTO" or db.growDirection ~= "DOWN"
	for i, row in ipairs(widget.rows) do
		if i <= count then
			-- The newest entry is the last sample, it sits next to the anchor
			local sample = samples[#samples - count + i]
			GetLootFeed():LayoutRow(row, sample)
			row.timer:SetWidth(row.timerWidth * (0.3 + 0.2 * i))

			local offset = (count - i) * (db.rowHeight + db.spacing)
			row:ClearAllPoints()
			if up then
				row:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, offset)
			else
				row:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, -offset)
			end
			row:Show()
		else
			row:Hide()
		end
	end

	Preview.SetEnabled(widget, db.enable)
end

Preview.Register("MERLootFeedPreview", 1, 120, Build, Update)
