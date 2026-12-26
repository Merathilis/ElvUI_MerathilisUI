local MER = unpack(ElvUI_MerathilisUI)

MER.Changelog[751] = {
	RELEASE_DATE = "TBD",
	FIXES = {
		"[Buff Reminder]: Reminders no longer stay hidden after landing from a flight master flight.",
		"[HoverCast]: Umlaut keys bound by pressing them over a spell in the picker now cast on clients that report them in lowercase. Such a binding has to be set again once.",
		'[Loot Feed]: Internal Blizzard tracking currencies such as "11.0 Delves - System - Season ..." no longer show up.',
		"[Location Panel]: Opening and closing the world map with a click on the panel no longer taints the map, which caused 'secret number' errors on map tooltips (quest hubs, area events). The map can now also be opened and closed this way in combat.",
		"[Movement Alert]: Prepared for patch 12.2, which no longer accepts the old way of hiding an alert during short lockouts in combat.",
		"[Nameplates]: Prepared for patch 12.2: Cast on You leaves the castbar unmarked instead of throwing a Lua error while the game keeps the cast target hidden from addons.",
		"[Skins]: The MapNotes skin fits the reworked search bar of MapNotes 3.8 again: no more double border, no box around the MapNotes logo and the icons of the new search options stay visible.",
	},
	NEW = {
		"[Profiles]: New MapNotes profile in the installer and under Profiles > AddOns. It turns off the new world map interface of MapNotes, your other MapNotes settings are kept.",
		"[Player Aliases]: Give players your own name for them via 'Set Alias' in their right-click menu. The new tags [name:MER:alias] and [name:MER:alias:gradient] show it on your unit frames, aliases are shared by all your characters. Idea from bdUI.",
		"[HoverCast]: New 'Self Cast Without Target' option for helpful mouseover spells set to Friendly only. With no friendly unit under the mouse, the key casts the spell on yourself instead of doing nothing. If Smart Rez and the self cast do not fit into one macro together, Smart Rez is kept.",
		"[Error Filter]: Hide chosen red error messages like 'Not enough rage', 'Spell is not ready yet' or 'Out of range', together with their voice line, optionally only in combat. Idea from bdUI.",
		"[Farm Goals]: A small bar for the items and currencies you are farming, each with a target amount. It shows your count and progress, the tooltip adds what this session brought and about how many more pickups you need. Drop an item on the bar or use '/muifarm [link] [amount]' to add one. Goals are saved per character. Idea from NihilistzscheUI.",
		"[Friends Window]: An own window for your Battle.net and character friends with custom groups, nicknames, a search and sorting. Open it with '/muifriends', a key binding, the friends button of the Chat Sidebar or the new button in Blizzard's friends window. Groups and nicknames are shared by all your characters, Blizzard's friends window stays as it is. Idea from BetterFriendlist.",
		"[Armory]: New wide layout of the character window. The item page is wider and shows the item names in quality color beside the slots, below them item level, sockets and enchant, over a glow in quality color. It is off by default, turn it on under Armory > General > Wide Layout, where you can also change the width.",
		"[Armory]: A pink corner on the item icon marks transmogrified items. Hover over it to see the item of the appearance, its size can be changed in the options.",
	},
	IMPROVEMENTS = {
		"[Performance]: The gradient theme no longer recolors a health bar on every health change, only when its color can have changed.",
		"[Performance]: Bags and bank only rewrite the fonts and click actions of a slot when they changed, which makes looting and sorting with open bags lighter.",
		"[Performance]: Only the languages you use stay in memory, about 1.5 MB less for most players.",
		"[Performance]: The options are now their own addon 'ElvUI_MerathilisUI_Options', which only loads when you open the ElvUI options. Until then it saves about 2 MB of memory and a bit of loading time. If you install MerathilisUI by hand, copy both folders.",
		"[Performance]: Less work for the Cursor Ring while the mouse rests, the Buff Reminder in combat and Name Hover on units without a quest.",
		"[Buff Reminder]: The Raid Buff Overview only re-counts a member when a raid buff was gained or lost, instead of on every aura change in the group.",
		"[HoverCast]: The middle options column scrolls with the mouse wheel when a binding's options run past the bottom of the window, and keeps its position while you edit the same binding.",
	},
}
