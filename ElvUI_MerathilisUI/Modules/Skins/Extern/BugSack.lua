local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local WS = W:GetModule("Skins")

local _G = _G
local format = format
local CreateFrame = CreateFrame
local ipairs = ipairs
local GetBuildInfo = GetBuildInfo

local INFO_BAR_HEIGHT = 22
local INFO_BAR_GAP = 5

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
	local bugSackFrame = _G.BugSackFrame
	if not bugSackFrame or bugSackFrame.__MERInfoBar then
		return
	end

	local infoBar = CreateFrame("Frame", nil, bugSackFrame)
	infoBar:SetHeight(INFO_BAR_HEIGHT)
	infoBar:SetPoint("BOTTOMLEFT", bugSackFrame, "TOPLEFT", 0, INFO_BAR_GAP)
	infoBar:SetPoint("BOTTOMRIGHT", bugSackFrame, "TOPRIGHT", 0, INFO_BAR_GAP)
	infoBar:SetTemplate("Transparent")
	WS:CreateShadow(infoBar)

	local text = infoBar:CreateFontString(nil, "OVERLAY")
	text:FontTemplate(nil, 12)
	text:SetPoint("CENTER")
	text:SetText(GetVersionText())
	infoBar.Text = text

	-- Keep the bar on screen when the sack is dragged to the top edge
	bugSackFrame:SetClampRectInsets(0, 0, INFO_BAR_HEIGHT + INFO_BAR_GAP, 0)

	bugSackFrame.__MERInfoBar = infoBar
end

-- The "send bugs" popup is an unnamed child of UIParent, created on the first click of the send button,
-- so look it up afterwards and hide the BugSack portrait in its top left corner
function module:BugSack_HideSendPopupPortrait()
	if self.bugSackSendPopup then
		return
	end

	for _, child in ipairs({ _G.UIParent:GetChildren() }) do
		-- Skip Blizzard's forbidden frames, touching them throws a taint error
		local title = not child:IsForbidden() and child.PortraitContainer and child.GetTitleText and child:GetTitleText()
		if title and not title:IsForbidden() and title:GetText() == "BugSack" then
			child.PortraitContainer:SetAlpha(0)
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
		module:BugSack_HideSendPopupPortrait()
	end)

	sendButton.__MERHooked = true
end

function module:BugSack()
	if not E.private.mui.skins.addonSkins.enable or not E.private.mui.skins.addonSkins.bugSack then
		return
	end

	local bugSack = _G.BugSack
	if not bugSack then
		return
	end

	-- BugSack creates its frame lazily on the first open, the options tab opens it as well
	module:SecureHook(bugSack, "OpenSack", function()
		module:BugSack_CreateInfoBar()
		module:BugSack_HookSendButton()
	end)
	if bugSack.OpenConfig then
		module:SecureHook(bugSack, "OpenConfig", function()
			module:BugSack_CreateInfoBar()
			module:BugSack_HookSendButton()
		end)
	end

	module:BugSack_CreateInfoBar()
	module:BugSack_HookSendButton()
end

module:AddCallbackForAddon("BugSack")
