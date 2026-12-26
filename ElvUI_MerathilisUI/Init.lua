local E, _, V, P, G = unpack(ElvUI) ---@type ElvUI
local addon, Engine = ...

local EP = E.Libs.EP
local PI = E:GetModule("PluginInstaller")
local AceAddon = E.Libs.AceAddon
local L = E.Libs.ACL:GetLocale("ElvUI", E.global.general.locale)

local _G = _G
local next = next
local format = string.format
local print = print
local strfind, strmatch = string.find, string.match
local collectgarbage = collectgarbage

local GetAddOnMetadata = C_AddOns.GetAddOnMetadata

---@class ElvUI_MerathilisUI : AceAddon, AceConsole-3.0, AceEvent-3.0, AceTimer-3.0, AceHook-3.0
local MER = AceAddon:NewAddon(addon, "AceConsole-3.0", "AceEvent-3.0", "AceHook-3.0", "AceTimer-3.0")
local W, WF = unpack(WindTools or {})

V.mui = {} -- MER.db.char
P.mui = {} -- MER.db.profile
G.mui = {} -- MER.db.global

local I = {}

Engine[1] = MER
Engine[2] = W
Engine[3] = WF
Engine[4] = {} ---@class Functions
Engine[5] = E
Engine[6] = I
Engine[7] = V.mui
Engine[8] = P.mui
Engine[9] = G.mui
Engine[10] = L
_G[addon] = Engine

-- ElvUI's AceLocale keeps every language that gets registered. Only the ones that can be shown are
-- worth the memory: the game's, the one picked in ElvUI's options (a change there asks for a
-- reload) and enUS, which is always registered as the fallback.
local gameLocale, pickedLocale = E:GetLocale(), E.global.general.locale
function MER.IsLocaleUsed(locale)
	return locale == gameLocale or locale == pickedLocale
end

local versionString = GetAddOnMetadata(addon, "Version")
local xVersionString = GetAddOnMetadata(addon, "X-Version")
local metaFlavor = GetAddOnMetadata(addon, "X-Flavor")

-- Forever shares the Mainline client, so the TOC flavor alone cannot tell them apart
MER.MetaFlavor = E.Forever and "Forever" or metaFlavor
MER.ElvUIVersion = tonumber(E.version)
MER.RequiredVersion = tonumber(GetAddOnMetadata(addon, "X-ElvUIVersion"))

local function getVersion()
	local version, variant, subversion

	-- Git
	if strfind(versionString, "project%-version") then
		return xVersionString, "git", nil
	end

	version, variant = strmatch(versionString, "^(%d+%.%d+)(.*)$")

	if not version then
		return xVersionString, nil, nil
	end

	if not variant or variant == "" then
		return version, nil, nil
	end

	local variantName, subversionNum = strmatch(variant, "^%-([%w]+)%-?(%d*)$")
	if variantName and subversionNum then
		variant = variantName
		subversion = subversionNum ~= "" and subversionNum or nil
	end

	return version, variant, subversion
end

MER.Version, MER.Variant, MER.SubVersion = getVersion()

MER.DisplayVersion = MER.Version
if MER.Variant then
	MER.DisplayVersion = MER.DisplayVersion .. "-" .. MER.Variant
	if MER.SubVersion then
		MER.DisplayVersion = MER.DisplayVersion .. "-" .. MER.SubVersion
	end
end

do
	-- when packager packages a new version for release
	-- "@project-version@" is replaced with the version number
	-- which is the latest tag
	Engine.version = "@project-version@"

	MER.AddOnName = addon
	MER.DiscordURL = "https://discord.gg/28We6esE9v"
	MER.WebsiteURL = "https://merathilisui.com"
	MER.Title = format("|cffffffff%s|r|cffff7d0a%s|r ", "Merathilis", "UI")

	-- Colored category name in Blizzard's key bindings (Bindings.xml)
	_G.BINDING_CATEGORY_ELVUI_MERATHILISUI = strtrim(MER.Title)
end

-- Modules
MER.Modules = {}
MER.Modules.ActionBars = MER:NewModule("MER_Actionbars", "AceEvent-3.0", "AceHook-3.0")
MER.Modules.ActionBarLayouts = MER:NewModule("MER_ActionBarLayouts", "AceEvent-3.0")
MER.Modules.AddonManager = MER:NewModule("MER_AddonManager")
MER.Modules.Armory = MER:NewModule("MER_Armory", "AceHook-3.0", "AceEvent-3.0", "AceTimer-3.0")
MER.Modules.Auras = MER:NewModule("MER_Auras", "AceHook-3.0", "AceEvent-3.0", "AceTimer-3.0")
MER.Modules.AuraWatch = MER:NewModule("MER_AuraWatch", "AceEvent-3.0", "AceTimer-3.0")
MER.Modules.BagCategories = MER:NewModule("MER_BagCategories", "AceHook-3.0", "AceEvent-3.0")
MER.Modules.BuffReminder = MER:NewModule("MER_BuffReminder", "AceEvent-3.0", "AceTimer-3.0")
MER.Modules.Changelog = MER:NewModule("MER_Changelog", "AceEvent-3.0", "AceTimer-3.0")
MER.Modules.Chat = MER:NewModule("MER_Chat", "AceHook-3.0", "AceEvent-3.0")
MER.Modules.ColorModifiers = MER:NewModule("MER_ColorModifiers")
MER.Modules.Cursor = MER:NewModule("MER_Cursor", "AceEvent-3.0")
MER.Modules.DamageMeter = MER:NewModule("MER_DamageMeter")
MER.Modules.EquipManager = MER:NewModule("MER_EquipManager", "AceHook-3.0", "AceEvent-3.0")
MER.Modules.FarmGoals = MER:NewModule("MER_FarmGoals", "AceEvent-3.0")
MER.Modules.FriendsWindow = MER:NewModule("MER_FriendsWindow", "AceEvent-3.0")
MER.Modules.GroupFinder = MER:NewModule("MER_GroupFinder", "AceEvent-3.0")
MER.Modules.HoverCast = MER:NewModule("MER_HoverCast", "AceEvent-3.0")
MER.Modules.ItemLevel = MER:NewModule("MER_ItemLevel", "AceHook-3.0", "AceEvent-3.0")
MER.Modules.KeybindProfiles = MER:NewModule("MER_KeybindProfiles", "AceEvent-3.0")
MER.Modules.LoadoutManager = MER:NewModule("MER_LoadoutManager")
MER.Modules.LocationPanel = MER:NewModule("MER_LocationPanel")
MER.Modules.Loot = MER:NewModule("MER_Loot", "AceEvent-3.0")
MER.Modules.LootFeed = MER:NewModule("MER_LootFeed")
MER.Modules.LootRoll = MER:NewModule("MER_LootRoll", "AceEvent-3.0")
MER.Modules.Mail = MER:NewModule("MER_Mail", "AceHook-3.0", "AceEvent-3.0")
MER.Modules.MediaPlayer = MER:NewModule("MER_MediaPlayer", "AceEvent-3.0")
MER.Modules.MinimapButtons = MER:NewModule("MER_MinimapButtons")
MER.Modules.Misc = MER:NewModule("MER_Misc", "AceEvent-3.0", "AceHook-3.0", "AceTimer-3.0")
MER.Modules.MovementAlert = MER:NewModule("MER_MovementAlert", "AceEvent-3.0")
MER.Modules.NameHover = MER:NewModule("MER_NameHover")
MER.Modules.Nameplates = MER:NewModule("MER_Nameplates", "AceHook-3.0", "AceEvent-3.0", "AceTimer-3.0")
MER.Modules.Notification = MER:NewModule("MER_Notification", "AceEvent-3.0")
MER.Modules.Options = MER:NewModule("MER_Options")
MER.Modules.Panels = MER:NewModule("MER_Panels")
MER.Modules.PetBattleScripts = MER:NewModule("MER_PetBattleScripts")
MER.Modules.Profiles = MER:NewModule("MER_Profiles", "AceHook-3.0")
MER.Modules.QuickGrid = MER:NewModule("MER_QuickGrid", "AceEvent-3.0")
MER.Modules.RaidInfoFrame = MER:NewModule("MER_RaidInfoFrame")
MER.Modules.Skins = MER:NewModule("MER_Skins", "AceHook-3.0", "AceEvent-3.0", "AceTimer-3.0")
MER.Modules.SettingsFinder = MER:NewModule("MER_SettingsFinder", "AceEvent-3.0")
MER.Modules.SettingsHistory = MER:NewModule("MER_SettingsHistory", "AceEvent-3.0")
MER.Modules.SplashScreen = MER:NewModule("MER_SplashScreen", "AceTimer-3.0")
MER.Modules.Style = MER:NewModule("MER_Style", "AceHook-3.0")
MER.Modules.Theme = MER:NewModule("MER_Theme", "AceHook-3.0")
MER.Modules.Tooltip = MER:NewModule("MER_Tooltip")
MER.Modules.Tracker = MER:NewModule("MER_Tracker", "AceEvent-3.0")
MER.Modules.UnitFrames = MER:NewModule("MER_UnitFrames", "AceHook-3.0", "AceEvent-3.0", "AceTimer-3.0")
MER.Modules.UnlockMode = MER:NewModule("MER_UnlockMode", "AceEvent-3.0")
MER.Modules.VehicleBar = MER:NewModule("MER_VehicleBar", "AceHook-3.0")

-- Pre register Datatexts
MER.DatatextString = "|CFF6559F1m|r|CFFA037E9M|r|CFFDD14E0T|r-Datatexts"

_G.MerathilisUI_OnAddonCompartmentClick = function()
	E:ToggleOptions()
	E.Libs["AceConfigDialog"]:SelectGroup("ElvUI", "mui")
end

function MER:Initialize()
	if not self:CheckElvUIVersion() then
		return
	end

	for _, module in self:IterateModules() do
		Engine[4].Developer.InjectLogger(module)
	end

	hooksecurefunc(MER, "NewModule", function(_, name)
		local module = MER:GetModule(name, true)
		if module then
			Engine[4].Developer.InjectLogger(module)
		end
	end)

	-- No need to do the ElvUI install, so hide it
	local ElvUIInstallFrame = _G.ElvUIInstallFrame
	if ElvUIInstallFrame and ElvUIInstallFrame:IsShown() then
		ElvUIInstallFrame:Hide()
	end

	-- Set the db key to the actual ElvUI Version
	if E.private.install_complete == nil then
		E.private.install_complete = E.version
	end

	-- My stuff not yet installed? Here we go...
	if E.db.mui.core.installed == nil then
		PI:Queue(MER.installTable)
	end

	self.initialized = true

	self:UpdateScripts()
	self:AddMoverCategories()

	-- Pass the parsed version, otherwise ElvUI falls back to the raw TOC "Version" field,
	-- which is still "@project-version@" in a git checkout. Numeric only (no variant suffix)
	-- so ElvUI's outdated check can still compare it.
	EP:RegisterPlugin(addon, function()
		return self:GetModule("MER_Options"):OnElvUIOptionsLoaded()
	end, false, MER.Version)

	self:SecureHook(E, "UpdateAll", "UpdateModules")
	self:RegisterEvent("PLAYER_ENTERING_WORLD")
	self:RegisterEvent("PLAYER_LOGIN")

	-- The profile callbacks come from ElvUI's AceDB, E.callbacks never fires them
	E.data.RegisterCallback(self, "OnProfileChanged", "UpdateProfiles")
	E.data.RegisterCallback(self, "OnProfileCopied", "UpdateProfiles")
	E.data.RegisterCallback(self, "OnProfileReset", "UpdateProfiles")
end

function MER:AutoCopyPrivateProfile()
	if
		not E.global.mui.core.autoCopyPrivateProfile.enable
		or E.global.mui.core.autoCopyPrivateProfile.initializedCharacters[E.mynameRealm]
	then
		return
	end

	local copyFrom = E.global.mui.core.autoCopyPrivateProfile.copyFrom
	if not copyFrom or E.charSettings:GetCurrentProfile() == copyFrom then
		return
	end

	local profiles = E.charSettings:GetProfiles()
	if tContains(profiles, copyFrom) then
		E.charSettings:CopyProfile(copyFrom)
		E.global.mui.core.autoCopyPrivateProfile.initializedCharacters[E.mynameRealm] = true
	end
end

function MER:PLAYER_ENTERING_WORLD(_, isInitialLogin, _)
	-- Runtime safeguard: on initial login ensure the mui DB subtree exists and defaults are merged.
	-- This covers edge cases where load-order caused defaults not to be applied earlier.
	if isInitialLogin then
		self:AutoCopyPrivateProfile()
		E:Delay(6, self.ChangelogReadAlert, self)

		local icon = Engine[4].GetIconString([[Interface\AddOns\ElvUI_MerathilisUI\Media\Textures\pepeSmall]], 14)
		if E.db.mui.core.installed and E.global.mui.core.loginMsg then
			-- Clickable [url] links, handled by ElvUI's chat
			local function URL(url)
				return format("|cFF00c0fa[|Hurl:%s|h%s|h]|r", url, url)
			end

			print(
				icon
					.. self.Title
					.. format("|cff00c0fa%s|r", self.Version)
					.. L[" is loaded. For any issues or suggestions join my discord: "]
					.. URL(self.DiscordURL)
					.. L[" or visit my homepage: "]
					.. URL(self.WebsiteURL)
			)
		end

		self:LoginLogo()
	end

	if _G.ElvDB then
		-- Keep the addons disabled by /muidebug across logins, /muidebug off needs them
		_G.ElvDB.MER = _G.ElvDB.MER or {}
		_G.ElvDB.MER.DisabledAddOns = _G.ElvDB.MER.DisabledAddOns or {}

		if next(_G.ElvDB.MER.DisabledAddOns) then
			E:Delay(4, self.PrintDebugEnviromentTip)
		end
	end

	if isInitialLogin then
		E:Delay(1, collectgarbage, "collect")
	end
end

EP:HookInitialize(MER, MER.Initialize)
