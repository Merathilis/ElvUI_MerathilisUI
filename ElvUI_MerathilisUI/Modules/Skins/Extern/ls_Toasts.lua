local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Skins") ---@type Skins
local WS = W:GetModule("Skins")

local _G = _G
local pairs = pairs
local type = type
local unpack = unpack

local SKIN_ID = "MerathilisUI"

-- ls_Toasts fills everything that is missing here from its default skin.
-- Border offsets: 12 puts a 1px border directly around the frame.
local function GetSkinData()
	return {
		name = MER.Title,
		template = "default",
		border = {
			asset = "Solid",
			size = 1,
			offset = 12,
			color = { 0, 0, 0, 0.75 },
		},
		title = {
			asset = I.Fonts.Primary,
			size = 11,
		},
		title_bg = {
			asset = "",
		},
		text = {
			asset = I.Fonts.Primary,
			size = 11,
		},
		text_bg = {
			asset = "",
		},
		leaves = {
			{ point = { x = 0, y = 1 }, color = { 0, 0, 0 } },
			{ point = { x = 1, y = 1 }, color = { 0, 0, 0 } },
			{ point = { x = 0, y = -1 }, color = { 0, 0, 0 } },
		},
		dragon = {
			enabled = false,
		},
		icon = {
			tex_coords = { 0.08, 0.92, 0.08, 0.92 },
		},
		icon_border = {
			asset = "Solid",
			size = 1,
			offset = 13,
			color = { 0, 0, 0 },
		},
		icon_text = {
			asset = I.Fonts.Primary,
			size = 11,
			outline = true,
			shadow = true,
		},
		slots = {
			point = { p = "BOTTOMRIGHT", x = 0, y = -9 },
			spacing = 2,
		},
		slots_border = {
			asset = "Solid",
			size = 1,
			offset = 12,
			color = { 0, 0, 0 },
		},
		bg = {
			default = {
				asset = "Interface/Buttons/WHITE8X8",
				color = { 0, 0, 0, 0.75 },
			},
		},
	}
end

local function FillMissing(dest, src)
	for key, value in pairs(src) do
		if type(value) == "table" then
			if type(dest[key]) ~= "table" then
				dest[key] = {}
			end
			FillMissing(dest[key], value)
		elseif dest[key] == nil then
			dest[key] = value
		end
	end

	return dest
end

-- Since 120107 skins can no longer be registered from outside. ls_Toasts only reads the custom skins saved in its
-- profile, once while loading. So the skin is stored there and is available from the next reload on.
local function SetupSkin(db)
	local registered = db.profile.skins[SKIN_ID]
	local snapshot = registered and FillMissing({}, registered)
	local needsActivation

	local function StoreSkin()
		local skins = db.profile.skins
		needsActivation = not registered or not skins[SKIN_ID]

		if registered then
			-- ls_Toasts strips the default values from the skin in use when the profile changes
			FillMissing(registered, snapshot)
			skins[SKIN_ID] = FillMissing(skins[SKIN_ID] or registered, snapshot)
		elseif not skins[SKIN_ID] then
			skins[SKIN_ID] = GetSkinData()
		end
	end

	-- ls_Toasts resets anchors with an unknown skin to "default", so select a new skin only when the profile is closed
	local function ActivateSkin()
		if not needsActivation then
			return
		end

		for _, layout in pairs(db.profile.layouts) do
			for _, anchor in pairs(layout.anchors) do
				if anchor.skin == "default" then
					anchor.skin = SKIN_ID
				end
			end
		end

		needsActivation = false
	end

	StoreSkin()

	-- Own callback target, ls_Toasts registers the same events on the database itself
	db.RegisterCallback(module, "OnProfileChanged", StoreSkin)
	db.RegisterCallback(module, "OnProfileCopied", StoreSkin)
	db.RegisterCallback(module, "OnProfileReset", StoreSkin)
	db.RegisterCallback(module, "OnProfileShutdown", ActivateSkin)
	db.RegisterCallback(module, "OnDatabaseShutdown", ActivateSkin)
end

function module:ls_Toasts()
	if not E.private.mui.skins.addonSkins.enable or not E.private.mui.skins.addonSkins.ls then
		return
	end

	local LST, LC = unpack(_G.ls_Toasts)
	if not LST then
		return
	end

	if LC and LC.db and LC.db.profile.skins then
		SetupSkin(LC.db)
	end

	LST.RegisterCallback(module, "SkinSet", function(_, toast)
		if toast and not toast.__MERSkin then
			F.CreateStyle(toast)
			WS:CreateShadow(toast)

			toast.__MERSkin = true
		end
	end)
end

module:AddCallbackForAddon("ls_Toasts")
