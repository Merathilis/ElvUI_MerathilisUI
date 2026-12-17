local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local S = E:GetModule("Skins")
local WS = W:GetModule("Skins")

-- Photo Sharing does not exist on Forever
if E.Forever then
	return
end

local _G = _G
local CreateFrame = CreateFrame

-- ElvUI does not skin the Photo Sharing frames (12.x screenshot sharing)

-- The input boxes draw their border 20px below the frame itself, the label sits above it
local function HandleInputBox(frame)
	if not frame then
		return
	end

	frame:StripTextures()
	frame:CreateBackdrop()
	frame.backdrop:Point("TOPLEFT", -2, -20)
	frame.backdrop:Point("BOTTOMRIGHT", 2, -20)
end

local function HandleBrowserFrame(frame)
	if not frame or frame.__MERSkinned then
		return
	end
	frame.__MERSkinned = true

	S:HandlePortraitFrame(frame)
	WS:CreateShadow(frame)

	local browser = frame.Browser
	if browser and browser.BrowserInset then
		browser.BrowserInset:StripTextures()
	end

	local notice = frame.GoogleSSONotice
	if notice then
		notice:StripTextures()
		notice:SetTemplate("Transparent")
	end
end

function module:Blizzard_PhotoSharing()
	if not (E.private.skins.blizzard.enable and E.private.skins.blizzard.misc) then
		return
	end

	local frame = _G.PhotoSharingFrame
	if frame and not frame.__MERSkinned then
		frame.__MERSkinned = true

		frame:StripTextures()
		frame:SetTemplate("Transparent")
		WS:CreateShadow(frame)

		if frame.ClosePanelButton then
			S:HandleCloseButton(frame.ClosePanelButton)
		end

		HandleInputBox(frame.TitleFrame)
		HandleInputBox(frame.DescriptionFrame)

		local preview = frame.ScreenshotContainer and frame.ScreenshotContainer.ScreenshotPreview
		if preview then
			local holder = frame.ScreenshotContainer
			holder.MERPreviewBorder = holder.MERPreviewBorder or CreateFrame("Frame", nil, holder)
			holder.MERPreviewBorder:SetOutside(preview)
			holder.MERPreviewBorder:SetTemplate()
			holder.MERPreviewBorder:SetBackdropColor(0, 0, 0, 0)
		end

		if frame.PublishButton then
			S:HandleButton(frame.PublishButton)
		end

		if frame.CancelButton then
			S:HandleButton(frame.CancelButton)
		end
	end

	HandleBrowserFrame(_G.PhotoSharingBrowserFrame)
	HandleBrowserFrame(_G.PhotoSharingBrowserPopup)
end

module:AddCallbackForAddon("Blizzard_PhotoSharing")
