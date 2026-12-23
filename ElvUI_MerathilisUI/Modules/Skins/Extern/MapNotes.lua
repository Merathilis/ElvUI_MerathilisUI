local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local S = E:GetModule("Skins")
local WS = W:GetModule("Skins")

local _G = _G
local next = next
local unpack = unpack

local C_Timer_After = C_Timer.After
local CreateFrame = CreateFrame
local hooksecurefunc = hooksecurefunc

-- HandyNotes_MapNotes keeps almost everything local and builds several frames only when
-- they are needed (changelog, coordinate frames). The search bar, its option panel and the
-- result list exist as soon as MapNotes is loaded, the rest is picked up by name later.

-- Frame with only an ElvUI border, the background stays MapNotes' own so its alpha settings keep working
local function CreateBorderOnly(frame)
	frame.customBackdropAlpha = 0
	frame:SetTemplate()
end

-- The options panels under the search bar: a color background (MapNotes sets its alpha from
-- the Options Menu opacity) with a grey 1px line on top and bottom. The lines go, an ElvUI
-- border comes instead, the background keeps working with the opacity slider.
local function HandlePanel(frame)
	-- Frames with a backdrop are left out, ElvUI's own borders are such frames
	if frame.__MERPanel or frame.backdropInfo or (frame.DoesClipChildren and frame:DoesClipChildren()) then
		return
	end

	local hasBackground, lines = false, {}
	for _, region in next, { frame:GetRegions() } do
		if region:IsObjectType("Texture") then
			local layer = region:GetDrawLayer()
			if layer == "BACKGROUND" then
				hasBackground = true
			elseif layer == "BORDER" and region:GetHeight() <= 1.5 then
				lines[#lines + 1] = region
			end
		end
	end

	if not hasBackground or #lines == 0 then
		return
	end
	frame.__MERPanel = true

	for _, line in next, lines do
		line:SetAlpha(0)
	end

	local border = CreateFrame("Frame", nil, frame)
	border.__MERSkinned = true
	border.__MERPanel = true
	border:SetAllPoints()
	border:SetFrameLevel(frame:GetFrameLevel())
	CreateBorderOnly(border)
	WS:CreateShadow(border)
end

local STATE_TEXTURES = {
	"GetNormalTexture",
	"GetPushedTexture",
	"GetHighlightTexture",
	"GetCheckedTexture",
	"GetDisabledTexture",
	"GetDisabledCheckedTexture",
}

-- S:HandleCheckBox strips every texture of the button, but the search options of the MapNotes UI
-- (3.8+) hang the icon of the category on their check button. Those get their icon back.
local function HandleCheckBox(button)
	local own = {}
	for _, getter in next, STATE_TEXTURES do
		local texture = button[getter] and button[getter](button)
		if texture then
			own[texture] = true
		end
	end

	local icons = {}
	for _, region in next, { button:GetRegions() } do
		if region:IsObjectType("Texture") and not own[region] then
			icons[region] = { atlas = region:GetAtlas(), texture = region:GetTexture() }
		end
	end

	S:HandleCheckBox(button)

	for region, icon in next, icons do
		if icon.atlas then
			region:SetAtlas(icon.atlas)
		elseif icon.texture then
			region:SetTexture(icon.texture)
		end
	end
end

-- Template widgets of the search bar, its options panel and its result list
local function HandleWidgets(parent, depth)
	depth = depth or 1
	if depth > 4 then
		return
	end

	for _, child in next, { parent:GetChildren() } do
		if not child.__MERSkinned then
			local objectType = child:GetObjectType()

			if objectType == "CheckButton" then
				child.__MERSkinned = true
				HandleCheckBox(child)
			elseif objectType == "DropdownButton" or (child.SetupMenu and child.Arrow) then
				child.__MERSkinned = true
				S:HandleDropDownBox(child, child:GetWidth())
			elseif objectType == "Slider" then
				child.__MERSkinned = true
				S:HandleSliderFrame(child)
			elseif objectType == "Button" and child.Left and child.Middle and child.Right then
				-- UIPanelButtonTemplate, the plain result rows and grips have none of these
				child.__MERSkinned = true
				S:HandleButton(child)
			elseif objectType == "Frame" and not child.backdropInfo then
				HandlePanel(child)
				HandleWidgets(child, depth + 1)
			end
		end
	end
end

-- MapNotes 3.8+: the logo of the search bar is a template button. It only looks like a button
-- while the search bar sits in the toolbar of the MapNotes UI, else it is the bare logo.
local function HandleLogoButton(searchFrame)
	for _, child in next, { searchFrame:GetChildren() } do
		if child:IsObjectType("Button") and child.Left and child.Middle and child.Right then
			child.__MERSkinned = true
			S:HandleButton(child, nil, nil, nil, true)
			return child
		end
	end
end

-- MapNotes 3.8+: the bar has a new border in its own frame, which MapNotes builds with the first
-- style update and hides while the MapNotes UI is on (the bar is a part of its toolbar then)
local function UpdateSearchStyle(searchFrame, border, logoButton)
	local mapNotesBorder = searchFrame.legacySearchBorder
	if not mapNotesBorder then
		return
	end

	if not mapNotesBorder.__MERSkinned then
		mapNotesBorder.__MERSkinned = true

		-- MapNotes only sets the alpha of the frame, never of its pieces
		for _, region in next, { mapNotesBorder:GetRegions() } do
			region:SetAlpha(0)
		end

		-- The background is one pixel lower than the bar at top and bottom, the border closes that gap
		border:ClearAllPoints()
		border:SetPoint("TOPLEFT", searchFrame, "TOPLEFT", -1, 0)
		border:SetPoint("BOTTOMRIGHT", searchFrame, "BOTTOMRIGHT", 1, 0)
	end

	local standalone = mapNotesBorder:IsShown()
	border:SetShown(standalone)

	if logoButton and logoButton.backdrop then
		logoButton.backdrop:SetShown(not standalone)
	end
end

local function HandleSearch()
	local searchFrame = _G.MapNotesRetailSearchFrame
	if not searchFrame or searchFrame.__MERSkinned then
		return
	end
	searchFrame.__MERSkinned = true

	-- Replace the chat input border of the search bar, MapNotes sets the alpha of its border
	-- pieces from the Border Transparency option, the ElvUI border follows it
	local border = CreateFrame("Frame", nil, searchFrame)
	border.__MERSkinned = true
	border.__MERPanel = true
	border:SetOutside(searchFrame)
	border:SetFrameLevel(searchFrame:GetFrameLevel())
	CreateBorderOnly(border)

	local alphaSource
	for _, region in next, { searchFrame:GetRegions() } do
		if region:IsObjectType("Texture") and region:GetDrawLayer() == "BORDER" then
			region:SetTexture(E.ClearTexture)
			alphaSource = alphaSource or region
		end
	end

	-- The rounded ends of the border sit in two frames that clip them
	for _, child in next, { searchFrame:GetChildren() } do
		if child.DoesClipChildren and child:DoesClipChildren() then
			for _, region in next, { child:GetRegions() } do
				if region:IsObjectType("Texture") then
					region:SetTexture(E.ClearTexture)
				end
			end
		end
	end

	if alphaSource then
		border:SetAlpha(alphaSource:GetAlpha())
		hooksecurefunc(alphaSource, "SetAlpha", function(_, alpha)
			border:SetAlpha(alpha)
		end)
	end

	-- Every style update of MapNotes clears the backdrop of the bar right after it has switched the border
	local logoButton = HandleLogoButton(searchFrame)
	UpdateSearchStyle(searchFrame, border, logoButton)
	hooksecurefunc(searchFrame, "SetBackdrop", function(frame)
		UpdateSearchStyle(frame, border, logoButton)
	end)

	HandleWidgets(searchFrame)

	local results = _G.MapNotesRetailSearchResults
	if results then
		-- MapNotes sets the background alpha of the list itself, only the border color changes
		results:SetBackdropBorderColor(unpack(E.media.bordercolor))
		HandleWidgets(results)
	end
end

-- The search index (right click on the MapNotes logo of the search bar) has no name. It is
-- found once among the children of UIParent by what MapNotes builds it with.
local function FindInfoFrame()
	for _, child in next, { _G.UIParent:GetChildren() } do
		if
			child.GetBackdropColor
			and not child:IsForbidden()
			and child:GetFrameStrata() == "FULLSCREEN_DIALOG"
			and child:IsMovable()
			and child:IsClampedToScreen()
			and child.GetPropagateKeyboardInput
		then
			local width, height = child:GetSize()
			local r, g, b = child:GetBackdropColor()
			if width == 360 and height == 531 and r and r < 0.05 and g < 0.05 and b < 0.05 then
				return child
			end
		end
	end
end

local function HandleInfoFrame()
	local frame = FindInfoFrame()
	if not frame or frame.__MERSkinned then
		return
	end
	frame.__MERSkinned = true

	frame:SetTemplate("Transparent")
	WS:CreateShadow(frame)

	local r, g, b = unpack(E.media.bordercolor)
	for _, child in next, { frame:GetChildren() } do
		local objectType = child:GetObjectType()
		if objectType == "Button" then
			-- UIPanelCloseButton, the move and resize grips have no normal texture
			local point = child:GetPoint()
			if point == "TOPRIGHT" and child:GetNormalTexture() then
				S:HandleCloseButton(child)
			end
		elseif objectType == "Frame" then
			-- Cells of the index, framed by four grey lines
			for _, region in next, { child:GetRegions() } do
				if region:IsObjectType("Texture") and region:GetDrawLayer() == "BORDER" then
					region:SetColorTexture(r, g, b, 1)
				end
			end
		end
	end
end

local CHANGELOG_NAME = "HandyNotes_MapNotesChangelogWindow"

local function HandleChangelog()
	local frame = _G[CHANGELOG_NAME]
	if not frame or frame.__MERSkinned then
		return
	end
	frame.__MERSkinned = true

	frame:StripTextures()
	frame:SetTemplate("Transparent")
	WS:CreateShadow(frame)

	if frame.CloseButton then
		S:HandleCloseButton(frame.CloseButton)
	end

	if frame.checkbox then
		S:HandleCheckBox(frame.checkbox)
	end

	if frame.permanentCheckbox then
		S:HandleCheckBox(frame.permanentCheckbox)
	end

	if frame.closeButton then
		S:HandleButton(frame.closeButton)
	end

	local scrollBar = frame.scrollFrame and frame.scrollFrame.ScrollBar
	if scrollBar then
		if scrollBar.Back and scrollBar.Forward then
			S:HandleTrimScrollBar(scrollBar)
		else
			S:HandleScrollBar(scrollBar)
		end
	end
end

-- Player and mouse coordinates, MapNotes fades the border frame with its alpha options
local function HandleCoords(frame)
	if not frame or frame.__MERSkinned then
		return
	end
	frame.__MERSkinned = true

	if frame.border then
		CreateBorderOnly(frame.border)
	end
end

local function HandleLazyFrames()
	HandleChangelog()
	HandleCoords(_G.PlayerCoordsFrame)
	HandleCoords(_G.MouseCoordsFrame)
end

function module:HandyNotes_MapNotes()
	if not E.private.mui.skins.addonSkins.enable or not E.private.mui.skins.addonSkins.mapNotes then
		return
	end

	module:DisableAddOnSkins("HandyNotes_MapNotes", false)

	HandleSearch()
	HandleInfoFrame()

	-- The coordinate frames are built on login or when turned on in the options
	HandleLazyFrames()
	for _, delay in next, { 1, 3 } do
		C_Timer_After(delay, HandleLazyFrames)
	end

	if _G.WorldMapFrame then
		_G.WorldMapFrame:HookScript("OnShow", function()
			HandleSearch()
			HandleLazyFrames()
		end)
	end

	-- The changelog can also be opened from the MapNotes options at any time. Its builder is
	-- local, so the frame is caught by name when it is created, filled the frame after.
	if not _G.HandyNotes_MapNotesChangelogWindow then
		module:SecureHook("CreateFrame", function(_, name)
			if name == CHANGELOG_NAME then
				module:Unhook("CreateFrame")
				C_Timer_After(0, HandleChangelog)
			end
		end)
	end
end

module:AddCallbackForAddon("HandyNotes_MapNotes")
