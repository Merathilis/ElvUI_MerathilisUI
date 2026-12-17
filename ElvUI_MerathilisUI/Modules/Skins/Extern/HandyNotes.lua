local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local S = E:GetModule("Skins")
local WS = W:GetModule("Skins")

local _G = _G
local ipairs = ipairs

-- HandyNotes builds its edit frame with the old UIDropDownMenuTemplate and adds its own
-- icon texture to it. S:HandleDropDownBox strips every texture of the dropdown, that
-- icon included, so only the template's art is hidden here.
local function HandleIconDropDown(dropdown)
	local name = dropdown:GetName()
	for _, key in ipairs({ "Left", "Middle", "Right" }) do
		local texture = dropdown[key] or (name and _G[name .. key])
		if texture then
			texture:SetAlpha(0)
		end
	end

	local button = dropdown.Button or (name and _G[name .. "Button"])
	if button then
		S:HandleNextPrevButton(button, "down")
	end

	dropdown:CreateBackdrop()
	dropdown.backdrop:Point("TOPLEFT", 20, -2)
	dropdown.backdrop:Point("BOTTOMRIGHT", button or dropdown, "BOTTOMRIGHT", 2, -2)
	dropdown.backdrop:SetFrameLevel(dropdown:GetFrameLevel())
end

local function HandleScrollFrame(scrollFrame)
	local bar = scrollFrame and (scrollFrame.ScrollBar or _G[scrollFrame:GetName() .. "ScrollBar"])
	if not bar then
		return
	end

	-- modern clients use the trim style scroll bar for the scroll frame templates
	if bar.Back and bar.Forward then
		S:HandleTrimScrollBar(bar)
	else
		S:HandleScrollBar(bar)
	end
end

function module:HandyNotes()
	if not E.private.mui.skins.addonSkins.enable or not E.private.mui.skins.addonSkins.handyNotes then
		return
	end

	module:DisableAddOnSkins("HandyNotes", false)

	local frame = _G.HNEditFrame
	if not frame or frame.__MERSkinned then
		return
	end
	frame.__MERSkinned = true

	frame:SetTemplate("Transparent")
	WS:CreateShadow(frame)

	if frame.titleTexture then
		frame.titleTexture:SetAlpha(0)
	end

	if frame.title then
		frame.title:ClearAllPoints()
		frame.title:Point("TOP", 0, -6)
	end

	if frame.CloseButton then
		S:HandleCloseButton(frame.CloseButton)
	end

	if frame.titleinputframe then
		frame.titleinputframe:SetBackdrop(nil)
		frame.titleinputframe:SetTemplate()
	end

	if frame.descframe then
		frame.descframe:SetBackdrop(nil)
		frame.descframe:SetTemplate()
	end

	HandleScrollFrame(frame.descscrollframe)

	if frame.icondropdown then
		HandleIconDropDown(frame.icondropdown)
	end

	if frame.continentcheckbox then
		S:HandleCheckBox(frame.continentcheckbox)
	end

	if frame.okbutton then
		S:HandleButton(frame.okbutton)
	end

	if frame.cancelbutton then
		S:HandleButton(frame.cancelbutton)
	end
end

module:AddCallbackForAddon("HandyNotes")
