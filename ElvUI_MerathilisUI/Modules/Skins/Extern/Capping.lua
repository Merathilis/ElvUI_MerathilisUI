local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local WS = W:GetModule("Skins")

local _G = _G
local max = math.max
local next = next

local CreateFrame = CreateFrame
local hooksecurefunc = hooksecurefunc

-- Capping draws its timers with LibCandyBar. The bars come from a pool all addons with the
-- library share (BigWigs, RestedXP, ...), so the skin only touches bars while Capping owns them
-- and gives them back unskinned once they stop.
local callbacks = {}

local function IsCappingBar(bar)
	return bar:GetParent() == _G.CappingFrame
end

local function UpdateIconBackdrop(bar)
	bar.__MERIconBackdrop:SetShown(bar.candyBarIconFrame:IsShown())
end

local function StyleBar(bar)
	if not bar.__MERBarBackdrop then
		bar.__MERBarBackdrop = module:CreateBDFrame(bar.candyBarBar)
		WS:CreateShadow(bar.__MERBarBackdrop)

		-- The icon is a texture of the bar itself, so its backdrop goes below the bar
		bar.__MERIconBackdrop = module:CreateBDFrame(bar.candyBarIconFrame)
		WS:CreateShadow(bar.__MERIconBackdrop)
	end

	-- Capping sets the frame level of its bars after taking them from the pool
	bar.__MERIconBackdrop:SetFrameLevel(max(bar:GetFrameLevel() - 1, 0))
	bar.__MERBarBackdrop:Show()
	UpdateIconBackdrop(bar)

	-- Capping's own border and background (Solid by default) would draw behind ours
	bar.candyBarBackdrop:SetAlpha(0)
	bar.candyBarIconFrameBackdrop:SetAlpha(0)

	bar.__MERCappingSkin = true
end

-- Capping zooms and crops the icon itself (Icon Zoom, Keep Aspect Ratio), so the icon keeps
-- the coordinates Capping hands to SetIcon. It runs for every new bar once Capping laid it out.
local function Bar_SetIcon(bar)
	if IsCappingBar(bar) then
		StyleBar(bar)
	end
end

local function Bar_SetIconVisibility(bar)
	if bar.__MERCappingSkin then
		UpdateIconBackdrop(bar)
	end
end

local function Bar_Stop(_, bar)
	if not bar.__MERCappingSkin then
		return
	end

	bar.__MERBarBackdrop:Hide()
	bar.__MERIconBackdrop:Hide()
	bar.candyBarBackdrop:SetAlpha(1)
	bar.candyBarIconFrameBackdrop:SetAlpha(1)

	bar.__MERCappingSkin = nil
end

-- A newer copy of LibCandyBar that loads later (BigWigs ships one) defines the bar methods
-- again, which drops the hooks, so they get set once more whenever that happened.
local hookedSetIcon, hookedSetIconVisibility

local function HookBarPrototype(prototype)
	if prototype.SetIcon ~= hookedSetIcon then
		hooksecurefunc(prototype, "SetIcon", Bar_SetIcon)
		hookedSetIcon = prototype.SetIcon
	end

	if prototype.SetIconVisibility ~= hookedSetIconVisibility then
		hooksecurefunc(prototype, "SetIconVisibility", Bar_SetIconVisibility)
		hookedSetIconVisibility = prototype.SetIconVisibility
	end
end

function module:Capping()
	if not E.private.mui.skins.addonSkins.enable or not E.private.mui.skins.addonSkins.cap then
		return
	end

	local frame = _G.CappingFrame
	local candy = _G.LibStub and _G.LibStub("LibCandyBar-3.0", true)
	if not (frame and candy and candy.barPrototype) then
		return
	end

	-- Bar methods are looked up in the shared prototype on every call, so these reach all bars
	HookBarPrototype(candy.barPrototype)
	candy.RegisterCallback(callbacks, "LibCandyBar_Stop", Bar_Stop)

	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("ADDON_LOADED")
	watcher:SetScript("OnEvent", function()
		HookBarPrototype(candy.barPrototype)
	end)

	-- Bars Capping started before this skin loaded
	if frame.bars then
		for bar in next, frame.bars do
			StyleBar(bar)
		end
	end
end

module:AddCallbackForAddon("Capping")
