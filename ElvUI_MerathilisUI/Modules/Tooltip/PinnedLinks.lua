local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Tooltip")
local S = E:GetModule("Skins")
local TT = E:GetModule("Tooltip")

-------------------------------------------------------------------------------
--  Pinned Link Tooltips
--  Clicking a chat link while another one is open keeps the old one in its own
--  tooltip next to Blizzard's ItemRefTooltip, so several links can be compared.
--
--  Nothing of Blizzard's link handling is replaced: SetItemRef and the
--  ItemRefTooltip stay untouched, a post hook on ItemRefTooltip:SetHyperlink
--  only watches which link it shows. When it switches to another link, the
--  previous one moves into a pinned copy (a plain GameTooltip of our own, so
--  no protected frames are involved and it works in combat).
--  Pseudo links (ElvUI url/elvtime, WindTools wtlink, addon links) are not in
--  the list of link types and never pinned, secret links are skipped.
-------------------------------------------------------------------------------

local _G = _G
local ipairs = ipairs
local pcall = pcall
local strmatch = strmatch
local tinsert = tinsert
local tremove = tremove
local type = type

local CreateFrame = CreateFrame
local GetTime = GetTime
local hooksecurefunc = hooksecurefunc

local ItemRefTooltip = _G.ItemRefTooltip

local SPACING = 4

-- Link types ItemRefTooltip shows itself and a GameTooltip can show again
local pinnableTypes = {
	achievement = true,
	currency = true,
	enchant = true,
	instancelock = true,
	item = true,
	keystone = true,
	quest = true,
	spell = true,
	talent = true,
}

local pins = {} -- shown pins, newest first
local pool = {} -- hidden pins for reuse
local numCreated = 0

local currentLink -- link ItemRefTooltip shows right now
local hiddenAt -- GetTime() of ItemRefTooltip's last hide

local function DB()
	return E.db.mui.tooltip.pinnedLinks
end

local function GetLinkType(link)
	if E:IsSecretValue(link) or type(link) ~= "string" then
		return
	end

	return strmatch(link, "^(%a+):")
end

-- Pins that were not dragged away line up next to ItemRefTooltip, newest
-- closest to it, towards the side of the screen with more room; clamping
-- keeps them on screen
local function Layout()
	local left, width = ItemRefTooltip:GetLeft(), ItemRefTooltip:GetWidth()
	local growRight = false
	if left and width and E:NotSecretValue(left) and E:NotSecretValue(width) then
		growRight = left + width / 2 < E.UIParent:GetWidth() / 2
	end

	local anchor = ItemRefTooltip
	for _, pin in ipairs(pins) do
		if not pin.detached then
			pin:ClearAllPoints()
			if growRight then
				pin:SetPoint("TOPLEFT", anchor, "TOPRIGHT", SPACING, 0)
			else
				pin:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -SPACING, 0)
			end
			anchor = pin
		end
	end
end

local function Release(pin)
	for index, shown in ipairs(pins) do
		if shown == pin then
			tremove(pins, index)
			break
		end
	end

	pin.link = nil
	pin.detached = nil
	pin:Hide()
	pin:ClearLines()
	tinsert(pool, pin)

	Layout()
end

local function ReleaseAll()
	for index = #pins, 1, -1 do
		Release(pins[index])
	end
end

local function Pin_OnDragStart(pin)
	pin:StartMoving()
end

local function Pin_OnDragStop(pin)
	pin:StopMovingOrSizing()
	pin.detached = true
	Layout()
end

local function Pin_OnHide(pin)
	-- Escape (UISpecialFrames) or a hidden UIParent hide it without our Release
	if pin.link then
		Release(pin)
	end
end

local function CreatePin()
	numCreated = numCreated + 1
	local name = "MER_PinnedLinkTooltip" .. numCreated
	local pin = CreateFrame("GameTooltip", name, E.UIParent, "GameTooltipTemplate")
	pin:SetFrameStrata(ItemRefTooltip:GetFrameStrata())
	pin:SetClampedToScreen(true)
	pin:SetMovable(true)
	pin:EnableMouse(true)
	pin:RegisterForDrag("LeftButton")
	pin:HookScript("OnDragStart", Pin_OnDragStart)
	pin:HookScript("OnDragStop", Pin_OnDragStop)
	pin:HookScript("OnHide", Pin_OnHide)

	local close = CreateFrame("Button", nil, pin, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 1, 0)
	close:SetScript("OnClick", function()
		Release(pin)
	end)
	S:HandleCloseButton(close)
	pin.CloseButton = close

	tinsert(_G.UISpecialFrames, name)

	return pin
end

local function ShowPin(link)
	local pin = tremove(pool) or CreatePin()
	pin.link = link
	pin.detached = nil

	pin:SetOwner(E.UIParent, "ANCHOR_NONE")
	tinsert(pins, 1, pin)
	Layout()

	local ok = pcall(pin.SetHyperlink, pin, link)
	if not ok or pin:NumLines() == 0 then
		Release(pin)
		return
	end

	if pin.SetPadding then
		pin:SetPadding(16, 0) -- room for the close button
	end

	if E.private.skins.blizzard.enable and E.private.skins.blizzard.tooltip then
		pcall(TT.SetStyle, TT, pin)
	end

	pin:Show()

	-- Oldest pins go first once there are too many
	while #pins > DB().maxPins do
		Release(pins[#pins])
	end
end

local function ReleaseLink(link)
	for index = #pins, 1, -1 do
		if pins[index].link == link then
			Release(pins[index])
		end
	end
end

local function ItemRefTooltip_OnHide()
	hiddenAt = GetTime()
end

local function ItemRefTooltip_OnShow()
	hiddenAt = nil
end

local function ItemRefTooltip_SetHyperlink(_, link)
	local linkType = GetLinkType(link)
	if not linkType or not pinnableTypes[linkType] then
		return
	end

	local previous = currentLink
	-- Still open, or hidden in this same frame only to show the new link.
	-- Clicking the open link again closes it, hiddenAt then stays at this
	-- frame and the next click (a later frame) knows nothing is open.
	local wasOpen = previous and (not hiddenAt or hiddenAt == GetTime())

	currentLink = link

	if not DB().enable then
		return
	end

	-- The new link now lives in ItemRefTooltip, no second copy of it
	ReleaseLink(link)

	if wasOpen and previous ~= link then
		ShowPin(previous)
	end
end

function module:InitializePinnedLinks()
	if not DB().enable then
		ReleaseAll()
		return
	end

	if self.pinnedLinksHooked or not ItemRefTooltip then
		return
	end
	self.pinnedLinksHooked = true

	-- Hooked on first enable only, the hook checks the setting from then on
	hooksecurefunc(ItemRefTooltip, "SetHyperlink", ItemRefTooltip_SetHyperlink)
	ItemRefTooltip:HookScript("OnHide", ItemRefTooltip_OnHide)
	ItemRefTooltip:HookScript("OnShow", ItemRefTooltip_OnShow)

	-- Until now nothing was watched, so the open link is unknown
	currentLink = nil
	hiddenAt = nil
end

function module:UpdatePinnedLinks()
	while #pins > DB().maxPins do
		Release(pins[#pins])
	end
end
