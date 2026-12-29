local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local WS = W:GetModule("Skins")
local S = E:GetModule("Skins")
local TT = E:GetModule("Tooltip")
local C = W.Utilities.Color

local _G = _G
local floor = floor
local ipairs = ipairs
local next = next
local unpack = unpack

local Clamp = Clamp
local CreateFrame = CreateFrame
local hooksecurefunc = hooksecurefunc

local function isEnabled()
	return E.private.mui.skins.addonSkins.enable and E.private.mui.skins.addonSkins.bw.enable
end

local pool = {
	spark = {},
	backdrops = {},
}

function pool:Get(type)
	if type == "backdrop" then
		if #pool.backdrops > 0 then
			return tremove(pool.backdrops)
		end

		local backdrop = CreateFrame("Frame", nil, E.UIParent)
		backdrop:SetTemplate("Transparent")
		WS:CreateShadow(backdrop)
		backdrop.MERPoolType = "backdrop"

		return backdrop
	elseif type == "spark" then
		if #pool.spark > 0 then
			return tremove(pool.spark)
		end

		local spark = E.UIParent:CreateTexture(nil, "ARTWORK", nil, 1)
		spark:SetTexture([[Interface\CastingBar\UI-CastingBar-Spark]])
		spark:SetBlendMode("ADD")
		spark:SetSize(4, 26)

		spark.MERPoolType = "spark"

		return spark
	end
end

function pool:Release(target)
	if target.MERPoolType == "backdrop" then
		target:Hide()
		target:SetParent(E.UIParent)
		target:ClearAllPoints()
		tinsert(pool.backdrops, target)
	elseif target.MERPoolType == "spark" then
		target:Hide()
		target:SetParent(E.UIParent)
		target:ClearAllPoints()
		tinsert(pool.spark, target)
	end
end

local function getPoints(object)
	local points = {}
	local point, relativeTo, relativePoint, xOfs, yOfs = object:GetPoint()
	while point do
		points[#points + 1] = { point, relativeTo, relativePoint, xOfs, yOfs }
		point, relativeTo, relativePoint, xOfs, yOfs = object:GetPoint(#points + 1)
	end
	return points
end

local function applyPoints(object, points)
	if not points or #points == 0 then
		return
	end

	object:ClearAllPoints()
	for i = 1, #points do
		local point, relativeTo, relativePoint, xOfs, yOfs = unpack(points[i])
		if E:NotSecretValue(point) and type(point) == "string" then
			if relativePoint and (E:IsSecretValue(relativePoint) or type(relativePoint) ~= "string") then
				relativePoint = nil
			end

			if relativeTo and type(relativeTo) ~= "table" then
				relativeTo = nil
			end

			object:Point(point, relativeTo, relativePoint, xOfs, yOfs)
		end
	end
end

local function getExistingSpark(frame)
	return frame:Get("bigwigs:windtools:spark") or frame.windSpark
end

local function createSpark(frame)
	local spark = pool:Get("spark")
	frame:Set("bigwigs:windtools:spark", spark)
	frame.windSpark = spark
	return spark
end

local function getSpark(frame)
	local spark = getExistingSpark(frame)
	if not spark then
		spark = createSpark(frame)
	else
		frame:Set("bigwigs:windtools:spark", spark)
		frame.windSpark = spark
	end

	spark:SetParent(frame.candyBarBar)
	spark:ClearAllPoints()
	spark:Point("CENTER", frame.candyBarBar:GetStatusBarTexture(), "RIGHT", 0, 0)
	spark:SetBlendMode("ADD")

	return spark
end

local function releaseSpark(frame)
	local spark = getExistingSpark(frame)
	if not spark then
		return
	end

	spark:Hide()
	pool:Release(spark)
	frame:Set("bigwigs:windtools:spark", nil)
	frame.windSpark = nil
end

local function modifyStyle(frame)
	local emphasized = frame:Get("bigwigs:emphasized")

	local db = emphasized and E.private.mui.skins.addonSkins.bw.emphasizedBar
		or E.private.mui.skins.addonSkins.bw.normalBar

	E:SetSmoothing(frame.candyBarBar, db.smooth)

	local barColor = frame:Get("bigwigs:merathilisui:barcolor")

	if db.colorOverride then
		local statusBarTexture = frame.candyBarBar:GetStatusBarTexture()

		if not barColor then
			frame:Set("bigwigs:merathilisui:barcolor", { statusBarTexture:GetVertexColor() })
		end

		statusBarTexture:SetGradient(
			"HORIZONTAL",
			C.CreateColorFromTable(db.colorLeft),
			C.CreateColorFromTable(db.colorRight)
		)
	else
		if barColor then
			frame.candyBarBar:GetStatusBarTexture():SetVertexColor(unpack(barColor))
		end
	end

	if db.spark then
		local spark = getSpark(frame)
		spark:Show()

		local barHeight = frame.candyBarBar:GetHeight()
		if E:NotSecretValue(barHeight) then
			spark:Size(4, barHeight * 2)
		end
	else
		local spark = getExistingSpark(frame)
		if spark then
			spark:Hide()
		end
	end
end

local function applyStyle(frame)
	-- BigWigs update the bar type after styling, need hook Set method to update the style
	if not module:IsHooked(frame, "Set") then
		module:SecureHook(frame, "Set", function(self, key, value)
			if key == "bigwigs:emphasized" then
				modifyStyle(self)
			end
		end)
	end

	local height = frame:GetHeight()
	frame:SetHeight(height / 2)
	frame:Set("bigwigs:merathilisui:originalheight", height)

	modifyStyle(frame)

	local barBackdrop = pool:Get("backdrop")
	barBackdrop:SetParent(frame.candyBarBar)
	barBackdrop:ClearAllPoints()
	barBackdrop:SetOutside(frame.candyBarBar, E.twoPixelsPlease and 2 or 1, E.twoPixelsPlease and 2 or 1)
	barBackdrop:SetFrameStrata(frame.candyBarBackdrop:GetFrameStrata())
	barBackdrop:OffsetFrameLevel(nil, frame.candyBarBackdrop)
	barBackdrop:Show()
	frame:Set("bigwigs:merathilisui:barbackdrop", barBackdrop)

	frame:Set("bigwigs:merathilisui:barbackgroundisshown", frame.candyBarBackground:IsShown())
	frame.candyBarBackground:Hide()

	local tex = frame:GetIcon()
	if tex then
		frame:SetIcon(nil)
		frame.candyBarIconFrame:SetTexture(tex)
		frame.candyBarIconFrame:Show()

		frame:Set("bigwigs:merathilisui:iconpoints", getPoints(frame.candyBarIconFrame))

		if frame.iconPosition == "RIGHT" then
			frame.candyBarIconFrame:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 5, 0)
		else
			frame.candyBarIconFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", -5, 0)
		end

		frame.candyBarIconFrame:SetSize(height + 2, height + 2)
		frame:Set("bigwigs:merathilisui:tex", tex)

		local iconBackdrop = pool:Get("backdrop")
		iconBackdrop:SetParent(frame)
		iconBackdrop:ClearAllPoints()
		iconBackdrop:SetOutside(frame.candyBarIconFrame, E.twoPixelsPlease and 2 or 1, E.twoPixelsPlease and 2 or 1)
		iconBackdrop:SetFrameStrata(frame.candyBarIconFrameBackdrop:GetFrameStrata())
		iconBackdrop:OffsetFrameLevel(nil, frame.candyBarIconFrameBackdrop)
		iconBackdrop:Show()
		frame:Set("bigwigs:merathilisui:iconbackdrop", iconBackdrop)
	end

	frame:Set("bigwigs:merathilisui:durationpoints", getPoints(frame.candyBarDuration))
	frame.candyBarLabel:SetShadowOffset(0, 0)
	frame.candyBarLabel:ClearAllPoints()
	frame.candyBarLabel:SetPoint("BOTTOMLEFT", frame.candyBarBar, "TOPLEFT", 3, -height * 0.22)

	frame:Set("bigwigs:merathilisui:labelpoints", getPoints(frame.candyBarLabel))
	frame.candyBarDuration:SetShadowOffset(0, 0)
	frame.candyBarDuration:ClearAllPoints()
	frame.candyBarDuration:SetPoint("BOTTOMRIGHT", frame.candyBarBar, "TOPRIGHT", -3, -height * 0.22)
end

local function barStopped(frame)
	local durationPoints = frame:Get("bigwigs:merathilisui:durationpoints")
	if durationPoints then
		applyPoints(frame.candyBarDuration, durationPoints)
		frame:Set("bigwigs:merathilisui:durationpoints", nil)
	end

	local labelPoints = frame:Get("bigwigs:merathilisui:labelpoints")
	if labelPoints then
		applyPoints(frame.candyBarLabel, labelPoints)
		frame:Set("bigwigs:merathilisui:labelpoints", nil)
	end

	local iconBackdrop = frame:Get("bigwigs:merathilisui:iconbackdrop")
	if iconBackdrop then
		pool:Release(iconBackdrop)
		iconBackdrop:Hide()
		frame:Set("bigwigs:merathilisui:iconbackdrop", nil)
	end

	local iconPoints = frame:Get("bigwigs:merathilisui:iconpoints")
	if iconPoints then
		applyPoints(frame.candyBarIconFrame, iconPoints)
		frame:Set("bigwigs:merathilisui:iconpoints", nil)
	end

	local tex = frame:Get("bigwigs:merathilisui:tex")
	if tex then
		frame:SetIcon(tex)
		frame:Set("bigwigs:merathilisui:tex", nil)
	end

	local barBackgroundIsShown = frame:Get("bigwigs:merathilisui:barbackgroundisshown")
	if barBackgroundIsShown then
		frame.candyBarBackground:SetShown(barBackgroundIsShown)
		frame:Set("bigwigs:merathilisui:barbackgroundisshown", nil)
	end

	local barBackdrop = frame:Get("bigwigs:merathilisui:barbackdrop")
	if barBackdrop then
		pool:Release(barBackdrop)
		barBackdrop:Hide()
		frame:Set("bigwigs:merathilisui:barbackdrop", nil)
	end

	releaseSpark(frame)

	local barColor = frame:Get("bigwigs:merathilisui:barcolor")
	if barColor then
		frame.candyBarBar:GetStatusBarTexture():SetVertexColor(unpack(barColor))
		frame:Set("bigwigs:merathilisui:barcolor", nil)
	end

	E:SetSmoothing(frame.candyBarBar, false)

	local height = frame:Get("bigwigs:merathilisui:originalheight")
	if height then
		frame:SetHeight(height)
	end
end

function module:BigWigs_Plugins()
	if not isEnabled() then
		return
	end

	if not _G.BigWigs or not _G.BigWigsAPI then
		return
	end

	_G.BigWigsAPI:RegisterBarStyle(MER.Title, {
		apiVersion = 1,
		version = 1,
		barSpacing = function(bar)
			return bar:GetHeight() + 7
		end,
		fontSizeNormal = 13,
		fontSizeEmphasized = 15,
		fontOutline = "SHADOWOUTLINE",
		ApplyStyle = applyStyle,
		BarStopped = barStopped,
		GetStyleName = function()
			return MER.Title
		end,
	})
end

--[[
	LFG timer (BigWigs > Tools > LFG Timer)
	The BigWigs options decide how the bar looks. So our look is written into them once per BigWigs
	profile, and only where nothing was changed yet; from then on every setting there stays as it is.
]]
local function getLFGTimerBar()
	local popup = _G.LFGDungeonReadyPopup
	if not popup then
		return
	end

	for _, child in next, { popup:GetChildren() } do
		if child:IsObjectType("StatusBar") then
			return child
		end
	end
end

local function isSameValue(value, default)
	if type(value) ~= "table" or type(default) ~= "table" then
		return value == default
	end

	for i = 1, 4 do
		if value[i] ~= default[i] then
			return false
		end
	end
	return true
end

local function getLFGTimerStyle()
	local db = E.private.mui.skins.addonSkins.bw
	local style = {
		texture = E.private.general.normTex,
		fontName = E.db.general.font,
		width = Clamp(floor(_G.LFGDungeonReadyPopup:GetWidth() + 0.5), 80, 550), -- limits of BigWigs
	}

	if db.normalBar.colorOverride then
		local color = db.normalBar.colorLeft
		style.barColor = { color.r, color.g, color.b, 1 }
	end
	if db.emphasizedBar.colorOverride then
		local color = db.emphasizedBar.colorLeft
		style.emphasizeBarColor = { color.r, color.g, color.b, 1 }
	end

	return style
end

local function applyLFGTimerStyle(namespace)
	local options = _G.BigWigsAPI.GetToolOptionsTable().LFGTimer
	if not options or not options.set then
		return
	end

	local profile, defaults = namespace.profile, namespace.defaults.profile
	for key, value in next, getLFGTimerStyle() do
		if isSameValue(profile[key], defaults[key]) then
			profile[key] = value
		end
	end
	E.global.mui.skins.bigWigsLFGTimer[_G.BigWigsLoader.db:GetCurrentProfile()] = true

	-- BigWigs has no function to restyle the bar, but setting any of its options does it
	options.set({ "height" }, profile.height)
end

-- Our colors are gradients, BigWigs only knows plain ones. A color picked in its options stays plain
local function updateLFGTimerGradient(bar, r, g, b)
	for _, db in ipairs({
		E.private.mui.skins.addonSkins.bw.normalBar,
		E.private.mui.skins.addonSkins.bw.emphasizedBar,
	}) do
		local left = db.colorLeft
		if db.colorOverride and r == left.r and g == left.g and b == left.b then
			bar:GetStatusBarTexture()
				:SetGradient("HORIZONTAL", C.CreateColorFromTable(left), C.CreateColorFromTable(db.colorRight))
			return
		end
	end
end

function module:BigWigs_LFGTimer()
	local db = _G.BigWigsLoader and _G.BigWigsLoader.db
	local namespace = db and db:GetNamespace("LFGTimer", true)
	local bar = namespace and namespace.defaults and getLFGTimerBar()
	if not bar then
		return
	end

	if not E.global.mui.skins.bigWigsLFGTimer[db:GetCurrentProfile()] then
		applyLFGTimerStyle(namespace)
	end

	WS:CreateShadow(bar)
	hooksecurefunc(bar, "SetStatusBarColor", updateLFGTimerGradient)
	updateLFGTimerGradient(bar, unpack(namespace.profile.barColor)) -- already styled at login

	-- "Start Test" hangs the bar below a placeholder window
	hooksecurefunc(bar, "SetParent", function(_, parent)
		if parent ~= _G.LFGDungeonReadyPopup and not parent.__MERSkinned then
			parent:SetTemplate("Transparent")
			WS:CreateShadow(parent)
			parent.__MERSkinned = true
		end
	end)
end

-- The BigWigs dialogs have no names: they are told apart by their fixed strata, level and width
local function findDialog(strata, level)
	for _, frame in next, { _G.UIParent:GetChildren() } do
		if
			not frame:IsForbidden()
			and not frame:GetName()
			and frame:GetFrameStrata() == strata
			and frame:GetFrameLevel() == level
		then
			local width = frame:GetWidth()
			if E:NotSecretValue(width) and floor(width + 0.5) == 400 then
				return frame
			end
		end
	end
end

local function skinDialog(strata, level)
	local frame = findDialog(strata, level)
	if not frame or frame.__MERSkinned then
		return
	end

	frame:StripTextures()
	for _, child in next, { frame:GetChildren() } do
		if child:IsObjectType("Button") then
			S:HandleButton(child)
		elseif child ~= frame.TitleContainer then
			child:Hide() -- border and portrait
		end
	end

	frame:SetTemplate("Transparent")
	WS:CreateShadow(frame)
	frame.__MERSkinned = true
end

function module:BigWigs()
	if not isEnabled() then
		return
	end

	module:BigWigs_LFGTimer()

	skinDialog("TOOLTIP", 120) -- another addon switches the profile
	skinDialog("DIALOG", 305) -- auto invite: convert to raid
end

-- A copy of AceGUI's dropdown under another name, which is why ElvUI passes it by
local function skinSharedDropdown(widget)
	local widgetType = widget.type
	widget.type = "Dropdown"
	S:Ace3_RegisterAsWidget(widget)
	widget.type = widgetType
end

local function skinShareButton(widget)
	S:HandleButton(widget.exportInstanceBtn)
end

local function hookWidget(AceGUI, name, skin)
	local constructor = AceGUI.WidgetRegistry[name]
	if not constructor then
		return
	end

	AceGUI.WidgetRegistry[name] = function()
		local widget = constructor()
		skin(widget)
		return widget
	end
end

-- All shared dropdowns open the same list, with a search box on top. The box gets its template
-- directly: BigWigs raises every child frame of the list, a backdrop would cover the text
local function skinSharedPullout(AceGUI)
	for i = 1, AceGUI:GetWidgetCount("Dropdown-Pullout") do
		local pullout = _G["AceGUI30Pullout" .. i]
		local children = pullout and { pullout:GetChildren() } or {}
		for _, child in next, children do
			if child:IsObjectType("EditBox") and child.searchIcon then
				for _, key in ipairs({ "Left", "Middle", "Right" }) do
					if child[key] then
						child[key]:SetAlpha(0)
					end
				end

				child:SetTemplate()
				child:SetHeight(18)
				child:SetPoint("TOPLEFT", pullout, "TOPLEFT", 12, -10)
				child:SetPoint("TOPRIGHT", pullout, "TOPRIGHT", -12, -10)
				return
			end
		end
	end
end

function module:BigWigs_Options()
	if not isEnabled() then
		return
	end

	TT:SetStyle(_G.BigWigsOptionsTooltip)
	skinDialog("TOOLTIP", 110) -- an addon wants to import a profile

	local AceGUI = _G.LibStub("AceGUI-3.0", true)
	if AceGUI and E.private.skins.ace3Enable then
		hookWidget(AceGUI, "BigWigsSharedDropdown", skinSharedDropdown)
		hookWidget(AceGUI, "BossDropdownGroup", skinShareButton)
		skinSharedPullout(AceGUI)
	end
end

module:AddCallbackForAddon("BigWigs")
module:AddCallbackForAddon("BigWigs_Plugins")
module:AddCallbackForAddon("BigWigs_Options")
