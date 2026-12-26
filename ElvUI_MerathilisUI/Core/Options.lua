local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Options") ---@class Options

local format = format
local min, max, floor = min, max, floor

local EnableAddOn = C_AddOns.EnableAddOn
local IsAddOnLoaded = C_AddOns.IsAddOnLoaded
local LoadAddOn = C_AddOns.LoadAddOn

-- The option pages and their widgets are an own addon, loaded on demand like ElvUI_Options
local OPTIONS_ADDON = "ElvUI_MerathilisUI_Options"

---Loads the options addon if needed, says so in the chat when that is not possible
---@return boolean loaded
function module:Load()
	if IsAddOnLoaded(OPTIONS_ADDON) then
		return true
	end

	EnableAddOn(OPTIONS_ADDON, E.myguid)
	if LoadAddOn(OPTIONS_ADDON) then
		return true
	end

	F.Print(
		format(
			L["The addon %s could not be loaded, so the options are not available. Please install MerathilisUI again, both folders are needed."],
			F.String.Warning(OPTIONS_ADDON)
		)
	)
	return false
end

-- Called by LibElvUIPlugin when ElvUI's options load
function module:OnElvUIOptionsLoaded()
	if self:Load() then
		self:OptionsCallback()
	end
end

-- ElvUI opens its options at a fixed 1024x768 until the window is moved or
-- resized by hand (that size is saved in E.global). As long as nothing is
-- saved, the default follows the screen instead. All in UI units, so a larger
-- UI scale gets a proportionally smaller window. ElvUI's own 800x600 minimum
-- and the screen minus 50 stay the bounds. ElvUI_Options reads the size before
-- it loads its plugins, so this can't be part of the options addon.
local OPTIONS_WIDTH_RATIO, OPTIONS_HEIGHT_RATIO = 0.6, 0.75
local OPTIONS_MAX_WIDTH, OPTIONS_MAX_HEIGHT = 1600, 1100

function module:ScaleConfigDefaultSize()
	local stockGetDefaultSize = E.Config_GetDefaultSize
	local defaults = E.DF.global.general.AceGUI
	if not stockGetDefaultSize or not defaults then
		return
	end

	function E:Config_GetDefaultSize()
		local width, height = self:Config_GetSize()
		if width ~= defaults.width or height ~= defaults.height then
			return stockGetDefaultSize(self)
		end

		local maxWidth, maxHeight = E.UIParent:GetSize()
		width = min(max(maxWidth * OPTIONS_WIDTH_RATIO, defaults.width), OPTIONS_MAX_WIDTH)
		height = min(max(maxHeight * OPTIONS_HEIGHT_RATIO, defaults.height), OPTIONS_MAX_HEIGHT)
		return floor(min(maxWidth - 50, width)), floor(min(maxHeight - 50, height))
	end
end

function module:Initialize()
	if self.Initialized then
		return
	end

	self:ScaleConfigDefaultSize()

	self.Initialized = true
end

MER:RegisterModule(module:GetName())
