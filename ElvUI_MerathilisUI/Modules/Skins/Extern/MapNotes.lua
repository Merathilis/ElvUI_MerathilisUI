local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local S = E:GetModule("Skins")
local WS = W:GetModule("Skins")

local _G = _G
local next = next
local unpack = unpack

local C_Timer_After = C_Timer.After
local CreateFrame = CreateFrame
local InCombatLockdown = InCombatLockdown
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

-- MapNotes sizes its small close buttons below what S:HandleCloseButton expects, the hit
-- rect of the big template button would leave next to nothing to click on
local function HandleSmallCloseButton(button)
	S:HandleCloseButton(button)
	button:SetHitRectInsets(0, 0, 0, 0)
end

-- MapNotes UI: the panel with the search and display filters, opened by the search options button.
-- It is the only child of the search bar that can have a backdrop but never gets one.
local function HandleSearchCriteria(searchFrame)
	for _, panel in next, { searchFrame:GetChildren() } do
		if
			panel:GetObjectType() == "Frame"
			and panel.SetBackdrop
			and not panel.backdropInfo
			and not panel.__MERSkinned
		then
			panel.__MERSkinned = true

			-- The background is a center with one pixel lines above and below for the rounded corners.
			-- Its color keeps following the menu opacity of MapNotes, only the lower lines are in the way.
			for _, region in next, { panel:GetRegions() } do
				if region:IsObjectType("Texture") and region:GetPoint(1) == "BOTTOMLEFT" then
					region:SetAlpha(0)
				end
			end

			for _, child in next, { panel:GetChildren() } do
				local objectType = child:GetObjectType()
				if objectType == "CheckButton" then
					if not child.__MERSkinned then
						child.__MERSkinned = true
						HandleCheckBox(child)
					end

					-- 14 to 16 pixels small, the usual inset would leave a dot
					if child.backdrop then
						child.backdrop:SetInside(child, 1, 1)
					end
				elseif objectType == "Button" then
					HandleSmallCloseButton(child)
				elseif objectType == "Frame" and not child.__MERSkinned then
					child.__MERSkinned = true
					for _, region in next, { child:GetRegions() } do
						region:SetAlpha(0)
					end
				end
			end

			local border = CreateFrame("Frame", nil, panel)
			border.__MERSkinned = true
			border.__MERPanel = true
			border:SetPoint("TOPLEFT", 4, -1)
			border:SetPoint("BOTTOMRIGHT", -4, 4)
			border:SetFrameLevel(panel:GetFrameLevel())
			CreateBorderOnly(border)
			WS:CreateShadow(border)
		end
	end
end

-- MapNotes UI: the text field of the docked search bar. MapNotes creates its background right after
-- the style update that docks the bar for the first time and sets its alpha from the border option.
local function HandleSearchField(searchFrame, logoButton)
	local background = searchFrame.mapNotesSearchBackground
	if not background or background.__MERSkinned or not logoButton then
		return
	end
	background.__MERSkinned = true
	background:SetTexture(E.ClearTexture)

	local field = CreateFrame("Frame", nil, searchFrame)
	field.__MERSkinned = true
	field.__MERPanel = true
	-- The button is four pixels higher than the bar
	field:SetPoint("TOPLEFT", logoButton, "TOPRIGHT", 6, -2)
	field:SetPoint("BOTTOMRIGHT", searchFrame, "BOTTOMRIGHT", 0, 0)
	field:SetFrameLevel(searchFrame:GetFrameLevel())
	field:SetTemplate()
	field:SetAlpha(background:GetAlpha())
	field:SetShown(background:IsShown())

	hooksecurefunc(background, "SetAlpha", function(_, alpha)
		field:SetAlpha(alpha)
	end)
	hooksecurefunc(background, "Show", function()
		field:Show()
	end)
	hooksecurefunc(background, "Hide", function()
		field:Hide()
	end)

	-- Same height as the field and in line with the dropdowns above
	if logoButton.backdrop then
		logoButton.backdrop:ClearAllPoints()
		logoButton.backdrop:SetPoint("TOPLEFT", logoButton, "TOPLEFT", 3, -2)
		logoButton.backdrop:SetPoint("BOTTOMRIGHT", logoButton, "BOTTOMRIGHT", 0, 2)
	end
end

-- The result list has a plain border, in the MapNotes UI it is see-through and a rounded
-- border in its own frame takes its place
local function HandleResultsBorder(results)
	local border = CreateFrame("Frame", nil, results)
	border.__MERSkinned = true
	border.__MERPanel = true
	-- The background has an inset of two pixels then
	border:SetInside(results, 2, 2)
	border:SetFrameLevel(results:GetFrameLevel())
	CreateBorderOnly(border)

	local updating
	local function Update()
		if updating then
			return
		end

		local rounded = results.searchBorder
		if rounded and not rounded.__MERSkinned then
			rounded.__MERSkinned = true
			for _, region in next, { rounded:GetRegions() } do
				region:SetAlpha(0)
			end
		end

		local isRounded = results.rounded and true or false
		border:SetShown(isRounded)

		if not isRounded then
			updating = true
			results:SetBackdropBorderColor(unpack(E.media.bordercolor))
			updating = nil
		end
	end

	hooksecurefunc(results, "SetBackdropBorderColor", Update)
	Update()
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

	if not standalone then
		if searchFrame.mapNotesSearchBackground then
			HandleSearchField(searchFrame, logoButton)
		else
			C_Timer_After(0, function()
				HandleSearchField(searchFrame, logoButton)
			end)
		end
	end
end

local function HandleSearch()
	local searchFrame = _G.MapNotesRetailSearchFrame or _G.MapNotesForeverSearchFrame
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

	HandleSearchCriteria(searchFrame)
	HandleWidgets(searchFrame)

	local results = _G.MapNotesRetailSearchResults or _G.MapNotesForeverSearchResults
	if results then
		-- MapNotes sets the background alpha of the list itself, only the border changes
		HandleResultsBorder(results)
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

local function HandleScrollBar(scrollFrame)
	local scrollBar = scrollFrame and scrollFrame.ScrollBar
	if not scrollBar then
		return
	end

	if scrollBar.Back and scrollBar.Forward then
		S:HandleTrimScrollBar(scrollBar)
	else
		S:HandleScrollBar(scrollBar)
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

	HandleScrollBar(frame.scrollFrame)
end

local BACKDROP_PIECES = {
	"Center",
	"TopEdge",
	"BottomEdge",
	"LeftEdge",
	"RightEdge",
	"TopLeftCorner",
	"TopRightCorner",
	"BottomLeftCorner",
	"BottomRightCorner",
}

local function HandleNodeWindowChildren(parent)
	for _, child in next, { parent:GetChildren() } do
		if not child.__MERSkinned then
			child.__MERSkinned = true
			local objectType = child:GetObjectType()

			if objectType == "CheckButton" then
				S:HandleCheckBox(child)
			elseif objectType == "EditBox" then
				S:HandleEditBox(child)
			elseif objectType == "Button" then
				if child.SetBackdrop or (child.Left and child.Middle and child.Right) then
					S:HandleButton(child)
				else
					HandleSmallCloseButton(child)
				end
			elseif objectType == "ScrollFrame" then
				HandleScrollBar(child)
			elseif objectType == "Frame" and child.backdropInfo then
				-- The fields of the editor, the edit boxes inside have no art of their own
				child:SetTemplate()
				HandleNodeWindowChildren(child)
			end
		end
	end
end

-- The windows for own icons: editor, icon selection, menus, sharing and restoring. MapNotes
-- builds them all with the same function when they are opened for the first time.
local function HandleNodeWindow(frame)
	if frame.__MERSkinned then
		return
	end
	frame.__MERSkinned = true

	-- The editor has its own background and border textures instead of a backdrop. The pieces
	-- of the backdrop stay, the ElvUI template uses them again.
	local pieces = {}
	for _, key in next, BACKDROP_PIECES do
		if frame[key] then
			pieces[frame[key]] = true
		end
	end

	for _, region in next, { frame:GetRegions() } do
		if region:IsObjectType("Texture") and not pieces[region] then
			local layer = region:GetDrawLayer()
			if layer == "BACKGROUND" or layer == "BORDER" then
				region:SetAlpha(0)
			end
		end
	end

	frame:SetTemplate("Transparent")
	WS:CreateShadow(frame)
	HandleNodeWindowChildren(frame)

	-- Restore window: the rows are added while the list fills
	if frame.CreateRow and frame.rows then
		local function HandleRows()
			for _, row in next, frame.rows do
				if row.restore and not row.restore.__MERSkinned then
					row.restore.__MERSkinned = true
					S:HandleButton(row.restore)
				end
			end
		end

		hooksecurefunc(frame, "CreateRow", HandleRows)
		HandleRows()
	end
end

-- Everything that is built on demand by local functions, caught by name when it is created
local LAZY_WINDOWS = {
	[CHANGELOG_NAME] = function()
		C_Timer_After(0, HandleChangelog)
	end,
}

local NODE_WINDOWS = {
	"MapNotesUserNodeEditor",
	"MapNotesUserNodePicker",
	"MapNotesUserNodeMenu",
	"MapNotesBuiltInNodeMenu",
	"MapNotesUserNodeShare",
	"MapNotesUserNodeReceive",
	"MapNotesRestoreIcons",
}

for _, name in next, NODE_WINDOWS do
	LAZY_WINDOWS[name] = function(frame)
		-- MapNotes fills the window before it shows it
		frame:HookScript("OnShow", HandleNodeWindow)
	end
end

local function WatchLazyWindows()
	for name, handler in next, LAZY_WINDOWS do
		local frame = _G[name]
		if frame then
			LAZY_WINDOWS[name] = nil
			handler(frame)
		end
	end

	if not next(LAZY_WINDOWS) then
		return
	end

	module:SecureHook("CreateFrame", function(_, name)
		local handler = name and LAZY_WINDOWS[name]
		if not handler then
			return
		end

		LAZY_WINDOWS[name] = nil
		handler(_G[name])

		if not next(LAZY_WINDOWS) then
			module:Unhook("CreateFrame")
		end
	end)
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

-- MapNotes UI: the controls MapNotes puts into the rows of its options menu. The rows are pooled
-- and keep their controls, so this runs for every row that is shown but works only once on each.
local function HandleMenuRow(frame)
	for _, child in next, { frame:GetChildren() } do
		if not child.__MERSkinned then
			local objectType = child:GetObjectType()

			if objectType == "Slider" then
				child.__MERSkinned = true
				S:HandleSliderFrame(child)
			elseif objectType == "EditBox" then
				child.__MERSkinned = true
				child:SetTemplate()
			elseif objectType == "CheckButton" then
				child.__MERSkinned = true
				HandleCheckBox(child)
			elseif objectType == "Button" and child.Left and child.Middle and child.Right then
				child.__MERSkinned = true
				S:HandleButton(child)
			elseif (objectType == "Frame" or objectType == "Button") and not child.backdropInfo then
				-- Holders of two controls in one row
				HandleMenuRow(child)
			end
		end
	end
end

local function AddMenuRowInitializer(description)
	for _, entry in description:EnumerateElementDescriptions() do
		if entry:HasElements() then
			AddMenuRowInitializer(entry)
		else
			entry:AddInitializer(HandleMenuRow)
		end
	end
end

-- The menus themselves are Blizzard menus and get their look from ElvUI. The main menu has only
-- text entries, all controls are in the submenus, which are not built yet when this hook runs.
local function HookOptionsMenu(dropdown)
	local manager = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager()
	if not manager then
		return
	end

	local handled = setmetatable({}, { __mode = "k" })
	hooksecurefunc(manager, "OpenMenu", function(_, ownerRegion, description)
		if ownerRegion == dropdown and description and not handled[description] then
			handled[description] = true
			AddMenuRowInitializer(description)
		end
	end)
end

-- MapNotes switches the atlas of this button between both states. Its textures stay hidden,
-- an arrow shows the state instead.
local function HandleMaximizeButton(button)
	for _, getter in next, { "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" } do
		local texture = button[getter](button)
		if texture then
			texture:SetAlpha(0)
		end
	end

	local arrow = button:CreateTexture(nil, "OVERLAY")
	arrow:SetPoint("CENTER")
	arrow:SetSize(14, 14)
	arrow:SetTexture(E.Media.Textures.ArrowUp)

	local function Update(_, atlas)
		arrow:SetRotation(atlas and atlas:find("Condense") and S.ArrowRotation.down or S.ArrowRotation.up)
	end

	local normal = button:GetNormalTexture()
	Update(nil, normal and normal:GetAtlas())
	hooksecurefunc(button, "SetNormalAtlas", Update)

	button:HookScript("OnEnter", function()
		arrow:SetVertexColor(unpack(E.media.rgbvaluecolor))
	end)
	button:HookScript("OnLeave", function()
		arrow:SetVertexColor(1, 1, 1)
	end)
end

-- The round plus button for own icons
local function HandleAddIconButton(button)
	S:HandleButton(button, true)
	button:SetSize(22, 22)

	for _, size in next, { { 10, 2 }, { 2, 10 } } do
		local line = button:CreateTexture(nil, "OVERLAY")
		line:SetColorTexture(1, 1, 1)
		line:SetSize(size[1], size[2])
		line:SetPoint("CENTER")
	end
end

-- MapNotes UI: header of the world map with the dropdowns. MapNotes builds it right after login
-- even when its UI is off. It is a secure frame, so it is only touched out of combat.
local TOOLBAR_NAME = "HandyNotes_MapNotesWorldMapToolbar"

local function HandleToolbar()
	local toolbar = _G[TOOLBAR_NAME]
	if not toolbar or toolbar.__MERSkinned or InCombatLockdown() then
		return
	end
	toolbar.__MERSkinned = true

	-- MapNotes lays a black area behind the whole map and a dark one behind the header. One ElvUI
	-- backdrop takes their place. The backdrop ElvUI gives the map would shine through, so it
	-- makes room for as long as the MapNotes UI is shown.
	local background = toolbar.background
	if background then
		toolbar:SetBackdrop(nil)
		background:SetTemplate("Transparent")
		WS:CreateShadow(background)

		local mapBackdrop = _G.WorldMapFrame.backdrop
		if mapBackdrop then
			background:HookScript("OnShow", function()
				mapBackdrop:Hide()
			end)
			background:HookScript("OnHide", function()
				mapBackdrop:Show()
			end)
			if background:IsVisible() then
				mapBackdrop:Hide()
			end
		end
	end

	if toolbar.close then
		HandleSmallCloseButton(toolbar.close)
	end

	if toolbar.maximize then
		HandleMaximizeButton(toolbar.maximize)
	end

	for _, key in next, { "continent", "zone", "floor", "options" } do
		local dropdown = toolbar[key]
		if dropdown then
			S:HandleDropDownBox(dropdown, dropdown:GetWidth())

			-- As high as the buttons next to it
			if dropdown.backdrop then
				dropdown.backdrop:ClearAllPoints()
				dropdown.backdrop:SetAllPoints(dropdown)
			end
		end
	end

	if toolbar.current then
		S:HandleButton(toolbar.current)
	end

	if toolbar.userNodes then
		HandleAddIconButton(toolbar.userNodes)
	end

	if toolbar.options then
		HookOptionsMenu(toolbar.options)
	end
end

-- The question whether to use the MapNotes UI, shown once per account
local function HandleIntroduction()
	local frame = _G.HandyNotes_MapNotesWorldMapUIIntroduction
	if not frame or frame.__MERSkinned then
		return
	end
	frame.__MERSkinned = true

	S:HandleFrame(frame)
	WS:CreateShadow(frame)

	if frame.accept then
		S:HandleButton(frame.accept)
	end

	if frame.decline then
		S:HandleButton(frame.decline)
	end
end

local function HandleLazyFrames()
	HandleToolbar()
	HandleIntroduction()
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

	-- The MapNotes UI is built on login, the coordinate frames on login or when turned on in the options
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

	WatchLazyWindows()
end

module:AddCallbackForAddon("HandyNotes_MapNotes")
