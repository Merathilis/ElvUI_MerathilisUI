local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local WS = W:GetModule("Skins")
local S = E:GetModule("Skins")

local _G = _G
local pairs = pairs
local unpack = unpack

local hooksecurefunc = hooksecurefunc

local PAWN_LOGO = "Interface\\AddOns\\Pawn\\Textures\\PawnLogo"

-- The Pawn buttons on the character, inspect and socketing windows share one template
local function SkinPawnButton(button)
	if not button or button.__MERSkinned then
		return
	end

	S:HandleButton(button)
	button:SetNormalTexture(PAWN_LOGO)
	button:SetSize(40, 20)
	button:GetNormalTexture():SetTexCoord(0, 1, 0, 1)

	button.__MERSkinned = true
end

-- Item shortcuts of the Compare tab, Pawn swaps the item icon in their normal texture
local function SkinCompareShortcut(button)
	if not button then
		return
	end

	button:CreateBackdrop()

	local icon = button:GetNormalTexture()
	if icon then
		icon:SetTexCoord(unpack(E.TexCoords))
		icon:SetInside(button.backdrop)
	end

	local highlight = button:GetHighlightTexture()
	if highlight then
		highlight:SetColorTexture(1, 1, 1, 0.25)
		highlight:SetInside(button.backdrop)
	end
end

function module:Pawn()
	if not E.private.mui.skins.addonSkins.enable or not E.private.mui.skins.addonSkins.pawn then
		return
	end

	module:DisableAddOnSkins("Pawn", false)

	S:HandleFrame(_G.PawnUIFrame, true)
	WS:CreateBackdropShadow(_G.PawnUIFrame)

	S:HandleCloseButton(_G.PawnUIFrame_TinyCloseButton)
	S:HandleScrollBar(_G.PawnUIScaleSelectorScrollFrameScrollBar)

	S:HandleFrame(_G.PawnUIStringDialogSingleLine)
	S:HandleEditBox(_G.PawnUIStringDialogSingleLine.TextBox)
	S:HandleFrame(_G.PawnUIStringDialogMultiLine)
	S:HandleEditBox(_G.PawnUIStringDialogMultiLine_TextBox)

	for i = 1, _G.PawnUIFrame.numTabs do
		S:HandleTab(_G["PawnUIFrameTab" .. i])
		WS:ReskinTab(_G["PawnUIFrameTab" .. i])
	end

	local buttons = {
		_G.PawnUIFrame_RenameScaleButton,
		_G.PawnUIFrame_DeleteScaleButton,
		_G.PawnUIFrame_ShowScaleCheck,
		_G.PawnUIFrame_ImportScaleButton,
		_G.PawnUIFrame_ExportScaleButton,
		_G.PawnUIFrame_CopyScaleButton,
		_G.PawnUIFrame_NewScaleFromDefaultsButton,
		_G.PawnUIFrame_NewScaleButton,
		_G.PawnUIFrame_AutoSelectScalesOnButton,
		_G.PawnUIFrame_AutoSelectScalesOffButton,
		_G.PawnUIFrame_ClearValueButton,
		_G.PawnUIFrame_CompareSwapButton,
		_G.PawnUIFrame_ResetUpgradesButton,
		_G.PawnUIStringDialogSingleLine.OKButton,
		_G.PawnUIStringDialogSingleLine.CancelButton,
		_G.PawnUIStringDialogMultiLine.OKButton,
		_G.PawnUIStringDialogMultiLine.CancelButton,
	}

	for _, button in pairs(buttons) do
		if button then
			S:HandleButton(button)
		end
	end

	-- The inspect and socketing buttons are created once Blizzard's windows load
	SkinPawnButton(_G.PawnUI_InventoryPawnButton)
	SkinPawnButton(_G.PawnInterfaceOptionsFrame_PawnButton)
	SkinPawnButton(_G.PawnUI_InspectPawnButton)
	SkinPawnButton(_G.PawnUI_SocketingPawnButton)
	if _G.PawnUI_InspectPawnButton_Attach then
		hooksecurefunc("PawnUI_InspectPawnButton_Attach", function()
			SkinPawnButton(_G.PawnUI_InspectPawnButton)
		end)
	end
	if _G.PawnUI_SocketingPawnButton_Attach then
		hooksecurefunc("PawnUI_SocketingPawnButton_Attach", function()
			SkinPawnButton(_G.PawnUI_SocketingPawnButton)
		end)
	end

	local checkBoxes = {
		_G.PawnUIFrame_EnchantedValuesCheck,
		_G.PawnUIFrame_ShowIconsCheck,
		_G.PawnUIFrame_ShowSpecIconsCheck,
		_G.PawnUIFrame_AlignRightCheck,
		_G.PawnUIFrame_ColorTooltipBorderCheck,
		_G.PawnUIFrame_ShowBagUpgradeAdvisorCheck,
		_G.PawnUIFrame_ShowLootUpgradeAdvisorCheck,
		_G.PawnUIFrame_ShowQuestUpgradeAdvisorCheck,
		_G.PawnUIFrame_ShowSocketingAdvisorCheck,
		_G.PawnUIFrame_ShowReforgingAdvisorCheck,
		_G.PawnUIFrame_IgnoreGemsWhileLevelingCheck,
		_G.PawnUIFrame_DebugCheck,
		_G.PawnUIFrame_ShowItemIDsCheck,
		_G.PawnUIFrame_ShowItemLevelUpgradesCheck,
		_G.PawnUIFrame_NormalizeValuesCheck,
		_G.PawnUIFrame_IgnoreStatCheck,
		_G.PawnUIFrame_NoUpgradesCheck,
	}

	for _, checkbox in pairs(checkBoxes) do
		if checkbox then
			S:HandleCheckBox(checkbox)
		end
	end

	local radioButtons = {
		_G.PawnUIFrame_BestGemsRadio,
		_G.PawnUIFrame_GemsForItemLevelRadio,
		_G.PawnUIFrame_TooltipUpgradeOnRadio,
		_G.PawnUIFrame_TooltipUpgradeOnUpgradesOnlyRadio,
		_G.PawnUIFrame_TooltipUpgradeOffRadio,
		_G.PawnUIFrame_UpgradeTrackingOffRadio,
		_G.PawnUIFrame_UpgradeTrackingOnRadio,
		_G.PawnUIFrame_ButtonRightRadio,
		_G.PawnUIFrame_ButtonLeftRadio,
		_G.PawnUIFrame_ButtonOffRadio,
	}

	for _, radio in pairs(radioButtons) do
		if radio then
			S:HandleRadioButton(radio)
		end
	end

	S:HandleScrollBar(_G.PawnUIFrame_StatsListScrollBar)
	S:HandleEditBox(_G.PawnUIFrame_StatValueBox)

	S:HandleFrame(_G.PawnUICompareItemIcon1, true)
	S:HandleFrame(_G.PawnUICompareItemIcon2, true)
	S:HandleFrame(_G.PawnUIFrame_ClearItemsButton, true)
	S:HandleScrollBar(_G.PawnUICompareScrollFrameScrollBar)

	for i = 1, 4 do
		SkinCompareShortcut(_G["PawnUICompareItemShortcut" .. i])
	end

	S:HandleEditBox(_G.PawnUIFrame_GemQualityLevelBox, 40, 20)
	S:HandleScrollBar(_G.PawnUIGemScrollFrameScrollBar)

	-- Tooltips
	hooksecurefunc("PawnUI_OnSocketUpdate", function()
		if _G.PawnSocketingTooltip then
			_G.PawnSocketingTooltip:StripTextures()
			_G.PawnSocketingTooltip:CreateBackdrop("Transparent")
			WS:CreateBackdropShadow(_G.PawnSocketingTooltip)
		end
	end)
end

module:AddCallbackForAddon("Pawn")
