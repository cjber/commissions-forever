local _, ns = ...

---@type table<string, string | boolean>
ns.L = {
	["Commissions Forever"] = true,
	["Open turn-in route"] = true,
	["Install QuestieDB to find where your commissions are handed in."] = true,
	["QuestieDB cannot tell which of your quests are commissions. Update QuestieDB."] = true,
	["No quest in your log is a commission. Accept one, then try again."] = true,
	["Every commission in your log is for a faction you have at Exalted."] = true,
	["QuestieDB's quests are still being read. Try again in a moment."] = true,
	["QuestieDB does not know where your commissions are handed in."] = true,
	["Install Shortest Path Forever to get a turn-in route."] = true,
	["Shortest Path Forever could not start the route."] = true,
	["+%d %s"] = true,
	["+%d reputation"] = true,
	["Not picked up: %s"] = true,
	["Not picked up yet"] = true,
	["Not picked up yet. Get it from %s."] = true,
	["Not picked up yet. QuestieDB does not know who gives it."] = true,
	["Need shows once the quest is in your log, because only the log says how many it asks."] = true,
	["Handing this in gives %s."] = true,
	["%d to %s"] = true,
	["%d more reputation reaches %s."] = true,
	["Hand-ins to a faction you have at Exalted give nothing, so they are left out."] = true,
	["Install QuestieDB to see your active turn-ins."] = true,
	["Commissions opens when combat ends."] = true,
	["Commissions opens in the Professions window. Learn a profession to use it."] = true,
	["Commissions opens in the Professions window. Open it from your spellbook."] = true,
	["Material"] = true,
	["Turn-in"] = true,
	["Have"] = true,
	["Need"] = true,
	["Item %d"] = true,
	["Turn-ins recorded on this character: %d"] = true,
	["Nothing to gather for your commissions. Press Open turn-in route to hand them in."] = true,
	["QuestieDB's quests are still being read. Commissions show here when it finishes."] = true,
	["Every commission you can pick up is for a faction you have at Exalted."] = true,
	["Nothing to gather for the commissions you can pick up. Press Open turn-in route to get them."] = true,
	["Commissions you cannot take yet are hidden. The next one opens at level %d."] = true,
	["Commissions you cannot take yet are hidden. Raise your profession skill to open more."] = true,
	["Commissions you cannot take yet are hidden. Raise your reputation to open more."] = true,
	["Commissions you cannot take yet are hidden. Each needs a higher level and something more, such as an earlier quest or reputation."] = true,
	["Commissions you cannot take yet are hidden. Each needs more than one step, such as an earlier quest and reputation."] = true,
	["Commissions you cannot take yet are hidden. Finish their earlier quests to open them."] = true,
	["No commission is open to this character. Turn-in materials in your bags show here."] = true,
	["No material or turn-in matches your search. Clear it to see every row."] = true,

	-- The shared report window's title; ForeverCore owns its other phrases.
	["Commissions Forever report"] = true,

	-- The shared out-of-date warning (Core/ForeverRequire.lua).
	["%s needs ForeverCore. Install it from CurseForge, or choose Reinstall on ForeverCore in the CurseForge app."] = true,
	["%s: ForeverCore is turned off. Enable it in the AddOns list to fix this."] = true,
	["%s: the installed ForeverCore is another addon (%s). Remove it and install ForeverCore from CurseForge."] = true,
	["%s: %s is out of date. Update it to fix this."] = true,
	["%s: %s are out of date. Update them to fix this."] = true,
	["%s could not start. Reinstall %s to fix this."] = true,
}

-- `true` marks a phrase that reads as its own English key.
for key, value in pairs(ns.L) do
	if value == true then
		ns.L[key] = key
	end
end
