local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Misc") ---@class Misc

local _G = _G
local wipe = wipe
local tconcat = table.concat

local hooksecurefunc = hooksecurefunc
local C_Item_GetItemStats = C_Item.GetItemStats
local CreateFrame = CreateFrame
local C_AuctionHouse = C_AuctionHouse

local AUCTION_SOLD = Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1

local function CreateStatsText(self)
	local fs = F.CreateFS(self, 12)
	fs:SetTextColor(0.12, 1, 0)
	fs:ClearAllPoints()

	return fs
end

local statWatchList = {
	"ITEM_MOD_CR_AVOIDANCE_SHORT", -- Avoidance
	"ITEM_MOD_CR_LIFESTEAL_SHORT", -- Leech
	"ITEM_MOD_CR_SPEED_SHORT", -- Speed
}

local itemCache = {}
local parts = {}
local function GetStatsString(link)
	local cached = itemCache[link]
	if not cached then
		local stats = C_Item_GetItemStats(link)
		if stats then
			for i = 1, #statWatchList do
				local stat = statWatchList[i]
				if stats[stat] then
					parts[#parts + 1] = _G[stat]
				end
			end
		end

		cached = tconcat(parts, " ")
		wipe(parts)
		itemCache[link] = cached
	end

	return cached
end

function module:Auction_ItemStats()
	hooksecurefunc(_G.AuctionHouseTableExtraInfoMixin, "Populate", function(self, rowData)
		if not self.stats then
			self.stats = CreateStatsText(self)
			self.stats:SetPoint("RIGHT", self, "LEFT")
		end

		local itemLink = rowData and rowData.itemLink
		self.stats:SetText(itemLink and GetStatsString(itemLink) or "")
	end)
end

-- Value of all own auctions on the Auctions tab: still listed, and sold ones whose gold waits in the mailbox
local function UpdateAuctionTotal(text)
	local active, sold = 0, 0
	for i = 1, C_AuctionHouse.GetNumOwnedAuctions() do
		local info = C_AuctionHouse.GetOwnedAuctionInfo(i)
		if info then
			-- The buyout is per unit, auctions without one count with their current bid
			local value = info.buyoutAmount and info.buyoutAmount * (info.quantity or 1) or info.bidAmount or 0
			if info.status == AUCTION_SOLD then
				sold = sold + value
			else
				active = active + value
			end
		end
	end

	if active == 0 and sold == 0 then
		text:SetText("")
	elseif sold == 0 then
		text:SetFormattedText("%s: %s", L["Auctions Total"], E:FormatMoney(active, "SMART"))
	else
		text:SetFormattedText(
			"%s: %s   %s: %s",
			L["Auctions Total"],
			E:FormatMoney(active, "SMART"),
			L["Sold"],
			E:FormatMoney(sold, "SMART")
		)
	end
end

function module:Auction_Total()
	local auctionHouse = _G.AuctionHouseFrame
	local auctionsFrame = auctionHouse and auctionHouse.AuctionsFrame
	local anchor = auctionHouse and auctionHouse.MoneyFrameBorder
	if not (auctionsFrame and anchor and C_AuctionHouse and C_AuctionHouse.GetNumOwnedAuctions) then
		return
	end

	-- Parented to the Auctions tab, so it is only shown there
	local holder = CreateFrame("Frame", nil, auctionsFrame)
	holder:SetSize(1, 1)
	holder:SetPoint("LEFT", anchor, "RIGHT", 20, 0)

	local text = F.CreateFS(holder, 12)
	text:ClearAllPoints()
	text:SetPoint("LEFT", holder, "LEFT")

	holder:RegisterEvent("OWNED_AUCTIONS_UPDATED")
	holder:SetScript("OnEvent", function()
		UpdateAuctionTotal(text)
	end)
end

function module:AuctionEnhanced()
	if E.db.mui.misc.auctionTotal then
		module:Auction_Total()
	end

	if not E.db.mui.misc.auctionEnhanced then
		return
	end

	module:Auction_ItemStats()
	module:RegisterEvent("AUCTION_HOUSE_CLOSED", "ClearAuctionStatsCache")
end

function module:ClearAuctionStatsCache()
	wipe(itemCache)
end

module:AddCallbackForAddon("Blizzard_AuctionHouseUI", module.AuctionEnhanced)
