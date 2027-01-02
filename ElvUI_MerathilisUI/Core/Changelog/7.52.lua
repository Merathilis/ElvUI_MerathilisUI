local MER = unpack(ElvUI_MerathilisUI)

MER.Changelog[752] = {
	RELEASE_DATE = "TBD",
	FIXES = {
		"[Notifications]: The zone and level-up banners no longer show a black square on the left.",
		"[HoverCast]: On WoW Forever, the item list for bindings now also shows usable items from a profession bag, like the Enchanting Bag.",
		"[Skins]: The ls_Toasts skin works again with the new skin system of ls_Toasts. It is stored as a custom skin in your ls_Toasts profile and is used after one more reload.",
		"[Teleport Prompt]: The prompt now closes as soon as a fight starts instead of staying open until it is over.",
		"[Raid Buff Check]: The window keeps updating after you hide and show the interface with Alt+Z.",
		"[HoverCast]: Long macros of your own no longer stop working because of the conditions HoverCast adds in front of them.",
		"[Bags]: The list view now marks warbound items that report bind on pickup as WB instead of BoP.",
		"[Bags]: Caged pets in the Offline Bank show their tooltip.",
	},
	NEW = {
		"[Compare Profiles]: New tab in the Settings Tools. Compares your active profile with another ElvUI profile, another private profile or a preset code and lists every setting that differs, sorted by area and with a search. Tick the settings you like and take over only those. With the Settings History on, you can undo it. Also with /muicompare.",
		"[Buff Reminder]: My Reminders. Pick any buff or item and get an icon while the buff is missing or about to end, while you carry too few of the item, or once its cooldown is over. The list is saved per character.",
		"[Buff Reminder]: On WoW Forever, it can also remind you of weapon enchants, food, your pet and its mood, and of the reagents of your class. Warriors can also be reminded to go back to the stance of their main talent tree. Off by default.",
	},
	IMPROVEMENTS = {
		"[Buff Reminder]: Long names under icons next to each other no longer overlap, they wrap onto a second line.",
		"[Skins]: The MapNotes skin now also covers the new MapNotes UI on the world map: the header with its dropdowns and buttons, the controls in its options menu, the search filters, the result list and the question whether to turn it on. The windows for your own icons are skinned too, like the editor, the icon selection and the sharing and restore windows.",
	},
}
