local MER = unpack(ElvUI_MerathilisUI)

MER.Changelog[749] = {
	RELEASE_DATE = "13.12.2026",
	FIXES = {
		"[Name Hover]: Hovering units in combat (for example in a Delve) no longer throws a Lua error about a secret number value when the combat icon is shown.",
		"[Armory]: On WoW Forever, stats like Hit Chance or Mainhand Damage set to Always Show no longer stay hidden in the character stats.",
		"[Profiles]: The WindTools profile now keeps the objective tracker text size after the installer reloads the UI, so it no longer has to be applied a second time.",
		"[Quick Grid]: A grid opened while holding the right mouse button to turn the camera can now be steered, and the camera keeps turning after the grid closes while the button is still held.",
		"[Loot Feed]: Blizzard's internal tracking currencies, like the 'EVERGREEN Delves - Tracker' entry in Delves, no longer show up as loot.",
		"[Skins]: The BugSack version line shows up again with the new BugSack window. It now sits in its own bar above the window, because the title bar is full with the search box and send button, and also shows the WoW version and build.",
	},
	NEW = {
		"[Misc]: New Paragon Rewards, on by default. The tooltip of a paragon faction in the reputation panel lists the mounts, pets, toys and other collectables its reward cache can hold, with a check mark for the ones you already have. Based on the list of NDui_Plus.",
		"[Aura Watch]: New module, off by default, Retail only. Shows important auras as icons where you want them: buffs of your spec, your debuffs on the target with a pandemic highlight, the buffs of your on use trinkets and up to 8 own groups of spell IDs for buffs, debuffs or cooldowns. Uses Midnight's aura containers, so it keeps working in combat.",
		"[Raid Info]: New role icon style Vector on Retail. The icons are SVG files and stay sharp at any size.",
		"[ActionBars]: New Action Bar Layouts, off by default. Save what is on your action bars as a layout for the whole account, put it back on any spec or character, undo the last apply and share layouts as a code. Also with /muibars <layout>.",
		"[Fishing Helper]: New Misc module, off by default. Your first Fishing cast starts a session in which a double right-click on the game world recasts Fishing and master/effects volume go up while music and ambience are muted. Everything goes back when you stop fishing for a while, enter combat or see a loading screen.",
		"[NamePlates]: New NPC Role Icons. Friendly NPCs show what they offer next to their name (vendor, repair, trainer, flight master, innkeeper, banker...), using the same icon your mouse cursor shows over them.",
		"[Quick Grid]: New Pets deck for warlocks and hunters with your known demons or Call Pet 1-5, clockwise from the top.",
		"[Settings History]: New module, off by default. A time machine for your settings: every change to ElvUI, WindTools, MerathilisUI and other ElvUI plugins is recorded with its old and new value when you close the options, at loading screens and on profile switches, copies and resets. Undo a whole entry, like a profile reset or an import, or a single setting. Also with /muihistory and /muiundo.",
		"[Settings Finder]: New. Point at any part of your interface and it shows which options page belongs to it, Enter opens that page. Start it with /muifind, a key binding or from its options.",
		"[Settings Tools]: Settings Finder and Settings History share one new options tab under Modules, each on its own sub-tab.",
		"[Misc]: New Auto-Confirm Bind on Pickup Rolls, off by default. Rolling Need, Greed or Transmog on a bind on pickup item skips the confirmation, each roll kind can be picked. Stays off while ProjectAzilroka's Loot Confirm is enabled.",
	},
	IMPROVEMENTS = {
		"[Key Bindings]: The MerathilisUI category in the game's key bindings is now shown in MerathilisUI's colors.",
		"[Loot Feed]: Reagents and crafted items now show their profession quality icon before or after the name, so different ranks of the same herb or ore can be told apart. New options for the spacing between cards and the timer bar height.",
		"[Bags]: Other characters' bags and banks now color item levels and item borders by quality like your own bags, and use the same item level font and position.",
		"[Bags]: Dim Unusable Items now also darkens what the auction house, the mailbox's Send tab or a vendor won't take: items that can't be auctioned, bound items that can't be mailed and items without a sell price. Can be turned off separately.",
		"[Profiles]: The SkironCooldownManager profile now sizes the top cooldown row for each specialization, so it ends flush with the player power bar no matter how many icons the spec shows.",
		"[Installer]: Friendly NPC nameplates now show their names in the NPC's reaction color.",
		"[HoverCast]: The macro picker no longer lists macros that only cast spells this character doesn't know. Macros with items or anything it can't judge stay listed.",
		"[Installer]: The target frame now shows all important buffs of your target: boss auras, big defensives (Ice Block, Barkskin...), externals (Pain Suppression, Ironbark...), important buffs like offensive cooldowns, buffs you or your group can purge or steal, and your own buffs, in up to two rows.",
		"[Loadout Manager]: Talent loadouts can now each be linked to an action bar layout. When a loadout becomes active, by the Loadout Manager or by hand, its layout goes on your bars. On WoW Forever the links are per dual spec group.",
		"[UnitFrames]: New Health Ring option for portraits, off by default. On Retail the ring around the portrait shows the unit's health, also in combat, the missing part stays dark.",
		"[Cursor]: On Retail the GCD and cast rings now fill as a real ring (new 12.1 radial bars) instead of the cooldown swipe, also while timings are hidden in combat. WoW Forever keeps the old swipe.",
	},
}
