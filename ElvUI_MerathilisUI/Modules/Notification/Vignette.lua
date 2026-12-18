local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Notification")
local LSM = E.Libs.LSM

local _G = _G
local format = format
local GetTime = GetTime
local strfind, strlower, strmatch, strsplit = strfind, strlower, strmatch, strsplit
local tonumber = tonumber
local floor = math.floor
local utf8sub = string.utf8sub or utf8sub

local GetAtlasInfo = C_Texture.GetAtlasInfo
local GetBestMapForUnit = C_Map.GetBestMapForUnit
local GetVignetteInfo = C_VignetteInfo.GetVignetteInfo
local GetVignettePosition = C_VignetteInfo.GetVignettePosition
local InCombatLockdown = InCombatLockdown
local IsInGroup, IsInRaid, IsPartyLFG = IsInGroup, IsInRaid, IsPartyLFG
local IsPartyWalkIn = C_PartyInfo.IsPartyWalkIn
local FlashClientIcon = FlashClientIcon
local PlaySound = PlaySound
local PlaySoundFile = PlaySoundFile

local function isUsefulAtlas(info)
	local atlas = info.atlasName
	if not atlas then
		return false
	end
	return strfind(atlas, "[Vv]ignette") or atlas == "nazjatar-nagaevent"
end

-- Rare, treasure or event by the vignette's atlas, nil for anything else
local function GetVignetteType(atlas)
	atlas = strlower(atlas)
	if strfind(atlas, "kill") then
		return "rare"
	elseif strfind(atlas, "loot") or strfind(atlas, "treasure") or strfind(atlas, "chest") then
		return "treasure"
	elseif strfind(atlas, "event") then
		return "event"
	end
end

-- NPC ID of a rare's creature, nil for objects and secret GUIDs
local function GetCreatureID(guid)
	if not guid or E:IsSecretValue(guid) then
		return
	end

	local unitType, _, _, _, _, npcID = strsplit("-", guid)
	if unitType == "Creature" or unitType == "Vehicle" then
		return tonumber(npcID)
	end
end

local VignetteExclusionMapIDs = {
	[579] = true, -- Lunarfall: Alliance garrison
	[585] = true, -- Frostwall: Horde garrison
	[646] = true, -- Scenario: The Broken Shore
}

-- Game sounds offered next to the LibSharedMedia ones, stored as "game:<sound kit ID>"
module.VignetteGameSounds = {
	{ id = 12197, name = L["Boss Emote Warning"] },
	{ id = 37666, name = L["Boss Whisper Warning"] },
	{ id = 8959, name = L["Raid Warning"] },
	{ id = 44292, name = L["Invasion Alert"] },
	{ id = 38326, name = L["Dig Site Complete"] },
	{ id = 120, name = L["Loot Coins"] },
	{ id = 218228, name = L["Collecting Coins"] },
	{ id = 187607, name = L["Item Upgraded"] },
	{ id = 278769, name = L["Event Chime"] },
	{ id = 45142, name = L["Bonus Event"] },
	{ id = 73275, name = L["World Quest Start"] },
	{ id = 73280, name = L["Order Hall Toast"] },
}

---Plays a sound setting of the vignette types: a game sound, a LibSharedMedia sound or nothing
---@param sound string?
function module:PlayVignetteSound(sound)
	if not sound or sound == "None" then
		return
	end

	local kitID = tonumber(strmatch(sound, "^game:(%d+)$"))
	if kitID then
		PlaySound(kitID, "Master")
		return
	end

	local file = LSM:Fetch("sound", sound, true)
	if file then
		PlaySoundFile(file, "Master")
	else
		PlaySound(_G.SOUNDKIT.UI_EVENT_SCHEDULER_CHIME or _G.SOUNDKIT.RAID_WARNING, "Master")
	end
end

-- Pins the vignette on the world map and tracks it, like a shift click on the map does
local function SetWaypoint(mapID, x, y)
	if not (mapID and x and y and _G.UiMapPoint and C_Map.CanSetUserWaypointOnMap(mapID)) then
		_G.UIErrorsFrame:AddMessage(_G.MAP_PIN_INVALID_MAP, _G.RED_FONT_COLOR:GetRGBA())
		return
	end

	C_Map.SetUserWaypoint(_G.UiMapPoint.CreateFromCoordinates(mapID, x, y))
	if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
		C_SuperTrack.SetSuperTrackedUserWaypoint(true)
	end
end

local function AddToBlacklist(vignetteID, name)
	local db = E.db.mui.notification.vignette
	-- The name is kept as the value, so the options can list it
	db.blacklist[vignetteID] = name or true
	F.Print(format(L["%s will no longer be announced."], name or vignetteID))
end

function module:VIGNETTE_MINIMAP_UPDATED(_, vignetteGUID, onMinimap)
	if not onMinimap then
		return
	end

	local db = E.db.mui.notification
	if not db or not db.enable or not db.vignette or not db.vignette.enable or InCombatLockdown() then
		return
	end

	local mapID = GetBestMapForUnit("player")
	if VignetteExclusionMapIDs[mapID] then
		return
	end

	if not db.vignette.inGroup and (IsInGroup() or IsInRaid() or IsPartyLFG() or IsPartyWalkIn()) then
		return
	end

	local vignetteInfo = GetVignetteInfo(vignetteGUID)
	if not vignetteInfo or not vignetteInfo.name then
		return
	end

	if db.vignette.blacklist[vignetteInfo.vignetteID] or not isUsefulAtlas(vignetteInfo) then
		return
	end

	local vignetteType = GetVignetteType(vignetteInfo.atlasName)
	if vignetteType and db.vignette.types and db.vignette.types[vignetteType] == false then
		return
	end

	local atlasInfo = GetAtlasInfo(vignetteInfo.atlasName)
	if not atlasInfo then
		return
	end

	local tex = F.GetTextureStrByAtlas(atlasInfo, 15, 15)
	if not tex then
		return
	end

	if vignetteGUID == self.lastMinimapRare.id then
		return
	end

	local time = GetTime()
	if time <= (self.lastMinimapRare.time + (db.vignette.timeOut or 20)) then
		self.lastMinimapRare.id = vignetteGUID
		return
	end

	local x, y
	local position = mapID and GetVignettePosition(vignetteInfo.vignetteGUID, mapID)
	if position then
		x, y = position:GetXY()
	end

	local vignetteID, vignetteName = vignetteInfo.vignetteID, vignetteInfo.name
	local displayName = format("|cff00c0fa%s|r", utf8sub(vignetteName, 1, 28))
	local toast = self:DisplayToast(displayName, L["has appeared on the MiniMap!"], function()
		SetWaypoint(mapID, x, y)
	end, vignetteInfo.atlasName)

	if toast then
		self:SetToastHint(toast, L["Click: waypoint, right click: ignore"])

		local npcID = db.vignette.model and vignetteType == "rare" and GetCreatureID(vignetteInfo.objectGUID)
		if npcID then
			self:SetToastModel(toast, npcID, vignetteInfo.atlasName)
		end

		toast.rightClickFunc = function(clicked)
			AddToBlacklist(vignetteID, vignetteName)
			self:HideToast(clicked)
		end
	end

	self:Debug("Vignette-ID:", vignetteID, "Vignette-Name:", vignetteName, "Atlas:", vignetteInfo.atlasName)

	if db.vignette.print then
		local nameString
		if x and y then
			nameString = format(
				"|Hworldmap:%d:%d:%d|h[%s (%.1f, %.1f)]|h",
				mapID,
				floor(x * 10000),
				floor(y * 10000),
				vignetteName,
				x * 100,
				y * 100
			)
		end
		F.Print(tex .. " " .. F.String.MERATHILISUI(nameString or vignetteName))
	end

	if not db.noSound then
		local sounds = db.vignette.sounds
		self:PlayVignetteSound(vignetteType and sounds and sounds[vignetteType] or "game:278769")
	end

	if db.vignette.flash and FlashClientIcon then
		FlashClientIcon()
	end

	self.lastMinimapRare.time = time
	self.lastMinimapRare.id = vignetteGUID
end
