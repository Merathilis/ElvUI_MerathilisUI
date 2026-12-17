local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local S = E:GetModule("Skins")
local WS = W:GetModule("Skins")

-- The ping system does not exist on Forever
if E.Forever then
	return
end

local _G = _G
local ipairs = ipairs

-- The ping tutorial (Settings > Ping System > tutorial button) is not skinned by ElvUI.
-- Its picture is a texture of the frame itself, so the frame must not be stripped.
function module:PingSystemTutorial()
	if not (E.private.skins.blizzard.enable and E.private.skins.blizzard.blizzardOptions) then
		return
	end

	local frame = _G.PingSystemTutorial
	if not frame or frame.__MERSkinned then
		return
	end
	frame.__MERSkinned = true

	for _, key in ipairs({ "NineSlice", "Inset" }) do
		local child = frame[key]
		if child then
			child:StripTextures()
		end
	end

	for _, key in ipairs({ "Bg", "TopTileStreaks", "PortraitContainer" }) do
		local region = frame[key]
		if region then
			region:SetAlpha(0)
		end
	end

	-- Button frame bottom art, only reachable by name
	for _, suffix in ipairs({ "BtnCornerLeft", "BtnCornerRight", "ButtonBottomBorder" }) do
		local region = _G["PingSystemTutorial" .. suffix]
		if region then
			region:SetAlpha(0)
		end
	end

	S:HandlePortraitFrame(frame, nil, true)
	WS:CreateShadow(frame)
end

module:AddCallbackForAddon("Blizzard_SettingsDefinitions_Frame", "PingSystemTutorial")
