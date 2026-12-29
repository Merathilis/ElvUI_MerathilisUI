local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)

local floor, ipairs, next, pairs, pcall, type = math.floor, ipairs, next, pairs, pcall, type

local CreateFontFamily = CreateFontFamily
local CreateFrame = CreateFrame
local C_Timer_NewTicker = C_Timer.NewTicker
local GetLocale = GetLocale
local GetTime = GetTime

-------------------------------------------------------------------------------
--  Font families for text other players write (names, chat lines).
--
--  Most fonts in the media packs only carry Latin letters, so a Russian,
--  Korean or Chinese name shows as boxes. A font family has one member per
--  alphabet and the engine draws a whole string with the member that fits
--  its letters: Latin text keeps the chosen font, Cyrillic, Korean and Chinese
--  fall back to Blizzard's own faces for those scripts.
--
--  A plain SetFont pins a string's face, a later SetFontObject no longer
--  changes it. So a string that should use a family takes it from its first
--  font write on and every later write goes through F.SetFontFamily again,
--  never through SetFont or FontTemplate.
-------------------------------------------------------------------------------

local ALPHABETS = { "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }

-- Blizzard's faces for the scripts the chosen font may lack
local FALLBACK_FILES = {
	russian = "Fonts\\FRIZQT___CYR.TTF",
	korean = "Fonts\\2002.TTF",
	simplifiedchinese = "Fonts\\ARKai_T.ttf",
	traditionalchinese = "Fonts\\bLEI00D.ttf",
}

-- On a client in one of those languages the chosen font is already the
-- client's own font for it, so that member keeps it
local CLIENT_ALPHABET = ({
	ruRU = "russian",
	koKR = "korean",
	zhCN = "simplifiedchinese",
	zhTW = "traditionalchinese",
})[GetLocale()]

-- path -> size -> flags -> shadow -> family, false when it could not be made
local families = {}
local count = 0
local probe

local function SetShadow(object, shadow)
	object:SetShadowColor(0, 0, 0, shadow and 1 or 0)
	object:SetShadowOffset(shadow and 1 or 0, shadow and -1 or 0)
end

-- A file the client cannot load leaves SetFont returning false. That also
-- happens after a fresh game start while the client is still reading the file,
-- so only a success is final. A failed path is tested again once a second for a
-- while, after every loading screen and when one of its families is asked for.
local RETRY_SECONDS = 30
local loads = {}
local pending = {} -- path -> families built without it, { family, size, flags, shadow }
local retestAt = {}
local retryFrame, retryTicker, retryLeft

local function TestPath(path)
	if not probe then
		local holder = CreateFrame("Frame")
		holder:Hide()
		probe = holder:CreateFontString()
	end
	local ok, loaded = pcall(probe.SetFont, probe, path, 12, "")
	return ok and loaded ~= false
end

-- Puts the font into the families that had to do without it, their texts follow
local function TakePath(path)
	local waiting = pending[path]
	pending[path] = nil
	retestAt[path] = nil
	loads[path] = true

	for _, entry in ipairs(waiting) do
		local family = entry.family
		for _, alphabet in ipairs(ALPHABETS) do
			if alphabet == "roman" or alphabet == CLIENT_ALPHABET then
				local member = family.GetFontObjectForAlphabet and family:GetFontObjectForAlphabet(alphabet)
				if member then
					pcall(member.SetFont, member, path, entry.size, entry.flags)
					SetShadow(member, entry.shadow)
				end
			end
		end
		pcall(family.SetFont, family, path, entry.size, entry.flags)
		SetShadow(family, entry.shadow)
	end
end

local function StopRetry()
	if retryTicker then
		retryTicker:Cancel()
		retryTicker = nil
	end
end

local function RetryPass()
	-- TakePath only clears the current key, which is safe while iterating
	for path in pairs(pending) do
		if TestPath(path) then
			TakePath(path)
		end
	end

	retryLeft = retryLeft - 1
	if not next(pending) then
		StopRetry()
		retryFrame:UnregisterAllEvents()
	elseif retryLeft <= 0 then
		StopRetry()
	end
end

local function StartRetry()
	retryLeft = RETRY_SECONDS
	if not retryTicker then
		retryTicker = C_Timer_NewTicker(1, RetryPass)
	end
end

local function PathLoads(path)
	if loads[path] then
		return true
	end

	if pending[path] then
		-- A missing file stays cheap: one test a second at most
		local now = GetTime()
		if now < retestAt[path] then
			return false
		end
		retestAt[path] = now + 1
		if TestPath(path) then
			TakePath(path)
			return true
		end
		return false
	end

	if TestPath(path) then
		loads[path] = true
		return true
	end

	pending[path] = {}
	retestAt[path] = GetTime() + 1
	if not retryFrame then
		retryFrame = CreateFrame("Frame")
		retryFrame:SetScript("OnEvent", StartRetry)
	end
	retryFrame:RegisterEvent("LOADING_SCREEN_DISABLED")
	StartRetry()
	return false
end

local function Build(path, size, flags, shadow)
	local wantedPath = path
	local loaded = PathLoads(path)
	if not loaded then
		path = E.media.normFont
	end

	local members = {}
	for i, alphabet in ipairs(ALPHABETS) do
		local file = path
		if alphabet ~= "roman" and alphabet ~= CLIENT_ALPHABET then
			file = FALLBACK_FILES[alphabet]
		end
		members[i] = { alphabet = alphabet, file = file, height = size, flags = flags }
	end

	count = count + 1
	local ok, family = pcall(CreateFontFamily, "MER_FontFamily" .. count, members)
	if not (ok and family) then
		return false
	end

	-- A drop shadow only renders from the font object
	SetShadow(family, shadow)
	for _, alphabet in ipairs(ALPHABETS) do
		local member = family.GetFontObjectForAlphabet and family:GetFontObjectForAlphabet(alphabet)
		if member then
			SetShadow(member, shadow)
		end
	end

	if not loaded then
		local waiting = pending[wantedPath]
		waiting[#waiting + 1] = { family = family, size = size, flags = flags, shadow = shadow }
	end
	return family
end

---The font family for a font file, size, outline and shadow, built once per
---combination. nil when the client has no font families.
---@param path string
---@param size number
---@param flags string|nil "" or nil for no outline
---@param shadow boolean|nil
function F.GetFontFamily(path, size, flags, shadow)
	if type(CreateFontFamily) ~= "function" or type(path) ~= "string" or type(size) ~= "number" or size <= 0 then
		return
	end

	flags = flags or ""
	if flags == "NONE" then
		flags = ""
	end
	shadow = shadow and true or false
	-- Kept per quarter point, a font object is never freed
	size = floor(size * 4 + 0.5) / 4

	local bySize = families[path] or {}
	families[path] = bySize
	local byFlags = bySize[size] or {}
	bySize[size] = byFlags
	local byShadow = byFlags[flags] or {}
	byFlags[flags] = byShadow

	local family = byShadow[shadow]
	if family == nil then
		family = Build(path, size, flags, shadow)
		byShadow[shadow] = family
	elseif pending[path] then
		PathLoads(path)
	end
	return family or nil
end

---Sets a font string's font as a font family, so names and text in Cyrillic,
---Korean or Chinese draw instead of showing boxes. Falls back to a plain
---SetFont where the client has no font families. Keeps the string's color and
---justification.
---@param fs FontString
---@param path string
---@param size number
---@param flags string|nil
---@param shadow boolean|nil without an outline a shadow is what ElvUI's texts use
function F.SetFontFamily(fs, path, size, flags, shadow)
	local family = F.GetFontFamily(path, size, flags, shadow)
	if not family then
		fs:SetFont(path, size, (flags and flags ~= "NONE") and flags or "")
		SetShadow(fs, shadow)
		return
	end

	if fs:GetFontObject() == family then
		return
	end

	local justifyH, justifyV = fs:GetJustifyH(), fs:GetJustifyV()
	local r, g, b, a = fs:GetTextColor()
	fs:SetFontObject(family)
	fs:SetJustifyH(justifyH)
	fs:SetJustifyV(justifyV)
	if not E:IsSecretValue(r) then
		fs:SetTextColor(r, g, b, a)
	end
end

---F.SetFontFamily from a font setting table { name, size, style } with ElvUI's
---font styles (NONE, OUTLINE, SHADOW, SHADOWOUTLINE, ...)
---@param fs FontString
---@param db table
function F.SetFontFamilyWithDB(fs, db)
	local path = E.LSM:Fetch("font", db.name) or E.media.normFont
	local style = db.style or "NONE"
	local shadow = style == "NONE" or style:find("SHADOW") ~= nil
	local flags = style:gsub("SHADOW", "")
	if flags:find("^MONOCHROME.") then
		flags = "MONOCHROME," .. flags:sub(11)
	end
	F.SetFontFamily(fs, path, db.size or 12, flags, shadow)
end
