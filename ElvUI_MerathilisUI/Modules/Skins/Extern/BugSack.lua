local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local S = E:GetModule("Skins")
local WS = W:GetModule("Skins")

local _G = _G
local format = format
local ipairs = ipairs
local max = max
local CreateFrame = CreateFrame
local GetBuildInfo = GetBuildInfo
local hooksecurefunc = hooksecurefunc

local INFO_BAR_HEIGHT = 22
local INFO_BAR_GAP = 5
local BOTTOM_BUTTON_HEIGHT = 26
local TAB_PADDING = 24
local TAB_MIN_WIDTH = 60
local TAB_GAP = 4

--[[----------------------------------
--	Helpers
--]]
----------------------------------
-- Goes through every child of a frame, also the nested ones (the options page keeps its
-- dropdowns inside unnamed rows), and skins the widgets BugSack builds from Blizzard templates
local function SkinWidgets(frame)
	for _, child in ipairs({ frame:GetChildren() }) do
		if not child.__MERSkinned then
			if child:IsObjectType("CheckButton") then
				S:HandleCheckBox(child)
				child.__MERSkinned = true
			elseif child.SetupMenu then
				S:HandleDropDownBox(child, child:GetWidth())
				child.__MERSkinned = true
			end
		end

		SkinWidgets(child)
	end
end

-- Blizzard sizes the panel tabs to its own side caps and cuts off longer translations,
-- so size every tab to its label and line them up under the window ElvUI style
local function LayoutTabs()
	local previous
	for _, name in ipairs({ "BugSackTabAll", "BugSackTabSession", "BugSackTabLast", "BugSackTabOptions" }) do
		local tab = _G[name]
		if tab and tab.Text then
			tab.Text:SetWidth(0)
			tab:SetWidth(max(tab.Text:GetStringWidth() + TAB_PADDING, TAB_MIN_WIDTH))
			tab.Text:ClearAllPoints()
			tab.Text:SetPoint("CENTER", tab, "CENTER", 0, 1)

			tab:ClearAllPoints()
			if previous then
				tab:SetPoint("TOPLEFT", previous, "TOPRIGHT", TAB_GAP, 0)
			else
				tab:SetPoint("TOPLEFT", _G.BugSackFrame, "BOTTOMLEFT", 0, -2)
			end
			previous = tab
		end
	end
end

--[[----------------------------------
--	Sack
--]]
----------------------------------
function module:BugSack_SkinFrame()
	local window = _G.BugSackFrame
	-- __windSkin: the WindTools skin is on as well and got there first, don't skin the sack twice
	if not window or window.__MERSkin or window.__windSkin then
		return
	end

	S:HandlePortraitFrame(window)
	WS:CreateShadow(window)

	-- Title bar in the WindTools look: session and counter in the addon font, a flat search box
	-- and ElvUI's letter as send button next to the close button
	local titleContainer = window.TitleContainer or window
	for _, region in ipairs({ titleContainer:GetRegions() }) do
		if region:IsObjectType("FontString") then
			WF.SetFont(region)
		end
	end

	for _, child in ipairs({ titleContainer:GetChildren() }) do
		if child:IsObjectType("EditBox") then
			S:HandleEditBox(child)
			-- The search box template shows its Blizzard caps again on focus changes
			for _, key in ipairs({ "Left", "Middle", "Right" }) do
				local texture = child[key]
				if texture and not texture.__MERHidden then
					texture.__MERHidden = true
					texture:SetAlpha(0)
					texture:Hide()
					hooksecurefunc(texture, "Show", texture.Hide)
				end
			end
		end
	end

	local sendButton = _G.BugSackSendButton
	if sendButton then
		sendButton:StripTextures()
		sendButton:SetNormalTexture(E.Media.MailIcons.Mail2)

		-- Grayed out while there is nothing to send
		local function UpdateSendIcon(button)
			local normal = button:GetNormalTexture()
			if normal then
				normal:SetDesaturated(not button:IsEnabled())
				normal:SetAlpha(button:IsEnabled() and 1 or 0.4)
			end
		end
		sendButton:HookScript("OnEnable", UpdateSendIcon)
		sendButton:HookScript("OnDisable", UpdateSendIcon)
		UpdateSendIcon(sendButton)
	end

	-- Error text: an inset of its own, like the other MerathilisUI text windows
	local textArea = _G.BugSackScrollText
	local scrollArea = textArea and textArea:GetParent()
	if scrollArea then
		scrollArea:CreateBackdrop("Transparent")
		scrollArea.backdrop:SetPoint("TOPLEFT", -4, 4)
		scrollArea.backdrop:SetPoint("BOTTOMRIGHT", 4, -4)
		if scrollArea.ScrollBar then
			S:HandleTrimScrollBar(scrollArea.ScrollBar)
		end
	end

	-- Bottom row: flatter buttons, the text area grows into the freed space as it is anchored to them
	for _, name in ipairs({ "BugSackPrevButton", "BugSackHighlightButton", "BugSackWipeButton", "BugSackNextButton" }) do
		local button = _G[name]
		if button then
			-- Own backdrop in the solid default template, the plain button template comes out see-through here
			S:HandleButton(button, nil, nil, nil, true, "Default")
			button:SetHeight(BOTTOM_BUTTON_HEIGHT)
		end
	end

	for _, name in ipairs({ "BugSackTabAll", "BugSackTabSession", "BugSackTabLast", "BugSackTabOptions" }) do
		local tab = _G[name]
		if tab then
			S:HandleTab(tab)
			WS:ReskinTab(tab)
			-- Selecting a tab resizes it again
			tab:HookScript("OnShow", LayoutTabs)
			tab:HookScript("OnClick", LayoutTabs)
		end
	end
	LayoutTabs()

	-- Options page: check boxes and dropdowns
	SkinWidgets(window)

	window.__MERSkin = true
	-- Tell the WindTools skin that the sack is done, in case it is on as well
	window.__windSkin = true
end

--[[----------------------------------
--	Version info bar
--]]
----------------------------------
-- Credits to Luckyone for the initial idea
local function GetVersionText()
	local _, elvVersion = E:ParseVersionString("ElvUI")
	local gameVersion, gameBuild = GetBuildInfo()
	local classColor = E:ClassColor(E.myclass)
	local hex = E:RGBToHex(classColor.r, classColor.g, classColor.b, "|cff")

	return format(
		"%sElvUI:|r %s    %sWindTools:|r %s    %sMerathilisUI:|r %s    %sWoW:|r %s (%s)",
		hex,
		elvVersion,
		hex,
		W.DisplayVersion,
		hex,
		MER.DisplayVersion,
		hex,
		gameVersion,
		gameBuild
	)
end

-- The title bar of the modern sack is full (session, count, search box, send and close button),
-- so the versions sit in their own bar on top of the window
function module:BugSack_CreateInfoBar()
	local window = _G.BugSackFrame
	if not window or window.__MERInfoBar then
		return
	end

	-- Newer WindTools versions bring a version bar of their own, reuse it instead of stacking a second one on it
	local windInfoBar = window.__windInfoBar
	if windInfoBar then
		if windInfoBar.Text then
			windInfoBar.Text:SetText(GetVersionText())
		end
		window.__MERInfoBar = windInfoBar
		return
	end

	local infoBar = CreateFrame("Frame", nil, window)
	infoBar:SetHeight(INFO_BAR_HEIGHT)
	infoBar:SetPoint("BOTTOMLEFT", window, "TOPLEFT", 0, INFO_BAR_GAP)
	infoBar:SetPoint("BOTTOMRIGHT", window, "TOPRIGHT", 0, INFO_BAR_GAP)
	infoBar:SetTemplate("Transparent")
	WS:CreateShadow(infoBar)

	local text = infoBar:CreateFontString(nil, "OVERLAY")
	text:FontTemplate(nil, 12)
	text:SetPoint("CENTER")
	text:SetText(GetVersionText())
	infoBar.Text = text

	-- Keep the bar on screen when the sack is dragged to the top edge
	window:SetClampRectInsets(0, 0, INFO_BAR_HEIGHT + INFO_BAR_GAP, 0)

	window.__MERInfoBar = infoBar
end

--[[----------------------------------
--	Send popup
--]]
----------------------------------
-- The "send bugs" popup is an unnamed child of UIParent, created on the first click of the send button,
-- so look it up afterwards, hide the BugSack portrait in its top left corner and skin it like the sack
function module:BugSack_SkinSendPopup()
	if self.bugSackSendPopup then
		return
	end

	for _, child in ipairs({ _G.UIParent:GetChildren() }) do
		-- Skip Blizzard's forbidden frames, touching them throws a taint error
		local title = not child:IsForbidden() and child.PortraitContainer and child.GetTitleText and child:GetTitleText()
		if title and not title:IsForbidden() and title:GetText() == "BugSack" then
			child.PortraitContainer:SetAlpha(0)

			-- WindTools does not skin the popup, so this is safe either way
			if child.NineSlice then
				child.NineSlice:SetAlpha(0)
			end
			if child.Bg then
				child.Bg:SetAlpha(0)
			end
			child:CreateBackdrop("Transparent")
			WS:CreateShadow(child.backdrop)

			for _, widget in ipairs({ child:GetChildren() }) do
				if widget:IsObjectType("EditBox") then
					S:HandleEditBox(widget)
				elseif widget:IsObjectType("Button") then
					S:HandleButton(widget, nil, nil, nil, true, "Default")
				end
			end

			self.bugSackSendPopup = child
			return
		end
	end
end

function module:BugSack_HookSendButton()
	local sendButton = _G.BugSackSendButton
	if not sendButton or sendButton.__MERHooked then
		return
	end

	sendButton:HookScript("OnClick", function()
		module:BugSack_SkinSendPopup()
	end)

	sendButton.__MERHooked = true
end

--[[----------------------------------
--	Setup
--]]
----------------------------------
function module:BugSack_Update()
	module:BugSack_SkinFrame()
	module:BugSack_CreateInfoBar()
	module:BugSack_HookSendButton()
end

function module:BugSack()
	if not E.private.mui.skins.addonSkins.enable or not E.private.mui.skins.addonSkins.bugSack then
		return
	end

	local bugSack = _G.BugSack
	if not bugSack then
		return
	end

	module:DisableAddOnSkins("BugSack", false)

	-- BugSack creates its frame lazily on the first open, the options tab opens it as well
	module:SecureHook(bugSack, "OpenSack", "BugSack_Update")
	if bugSack.OpenConfig then
		module:SecureHook(bugSack, "OpenConfig", "BugSack_Update")
	end

	module:BugSack_Update()
end

module:AddCallbackForAddon("BugSack")
