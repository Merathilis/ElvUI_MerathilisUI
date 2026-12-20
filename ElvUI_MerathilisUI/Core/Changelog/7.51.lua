local MER = unpack(ElvUI_MerathilisUI)

MER.Changelog[751] = {
	RELEASE_DATE = "TBD",
	FIXES = {
		'[Loot Feed]: Internal Blizzard tracking currencies such as "11.0 Delves - System - Season ..." no longer show up.',
	},
	NEW = {
		"[Player Aliases]: Give players your own name for them via 'Set Alias' in their right-click menu. The new tags [name:MER:alias] and [name:MER:alias:gradient] show it on your unit frames, aliases are shared by all your characters. Idea from bdUI.",
		"[Error Filter]: Hide chosen red error messages like 'Not enough rage', 'Spell is not ready yet' or 'Out of range', together with their voice line, optionally only in combat. Idea from bdUI.",
	},
	IMPROVEMENTS = {
		"[Buff Reminder]: The Raid Buff Overview only re-counts a member when a raid buff was gained or lost, instead of on every aura change in the group.",
	},
}
