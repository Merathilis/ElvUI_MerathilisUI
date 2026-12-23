local MER, W, WF, F, E, I, V, P, G, L = unpack(ElvUI_MerathilisUI)
local module = MER:GetModule("MER_Profiles") ---@class Profiles
local Splash = MER:GetModule("MER_SplashScreen") ---@class SplashScreen

local _G = _G
local pairs = pairs

-- MapNotes keeps its AceDB object to itself, only the saved variable is global.
-- AceDB lists every database it created, the right one is found by that table.
local function GetMapNotesDB()
	local sv = _G.HandyNotes_MapNotesRetailDB or _G.HandyNotes_MapNotesForeverDB
	if not sv then
		return
	end

	for db in pairs(LibStub("AceDB-3.0").db_registry) do
		if db.sv == sv then
			return db
		end
	end
end

function module:LoadMapNotesProfile()
	local db = GetMapNotesDB()
	-- worldMapLayout came with MapNotes 3.8, older versions have nothing to turn off
	if not db or not db.profile.worldMapLayout then
		F.Developer.LogWarning("MapNotes database or its world map UI not found. Will not apply profile.")
		return
	end

	-- Written into the active profile instead of an own one: it is a single setting, and a new
	-- profile would hide the icon choices and deleted icons of the user
	db.profile.worldMapLayout.enabled = false
	db.callbacks:Fire("OnProfileChanged", db, db:GetCurrentProfile())
end

function module:ApplyMapNotesProfile()
	if not E:IsAddOnEnabled("HandyNotes_MapNotes") then
		F.Developer.LogWarning("MapNotes is not enabled. Will not apply profile.")
		return
	end

	Splash:Wrap("Applying MapNotes Profile ...", function()
		self:LoadMapNotesProfile()

		E:UpdateMedia()
		E:UpdateFontTemplates()

		-- execute elvui update, callback later
		self:ExecuteElvUIUpdate(function()
			Splash:Hide()

			F.Event.TriggerEvent("MER.DatabaseUpdate")
		end, true)
	end, true, "MapNotes")
end
