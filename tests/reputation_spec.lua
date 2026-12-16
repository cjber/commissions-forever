-- Run from the repository root: luajit tests/reputation_spec.lua
-- The standing the client reports, and the rows and route that follow it.
local factions = {}
rawset(_G, "C_Reputation", {
	GetFactionDataByID = function(factionID)
		return factions[factionID]
	end,
})
rawset(_G, "FACTION_STANDING_LABEL6", "Honored")
rawset(_G, "FACTION_STANDING_LABEL7", "Revered")

local ns = {
	TurnIns = {
		{ key = "argentDawn", reputationFactions = { "ARGENT_DAWN" }, items = { 12844 } },
		{ key = "morrowgrain", reputationFactions = { "DARNASSUS", "THUNDER_BLUFF" }, items = { 11040 } },
	},
}
assert(loadfile("Core/Reputation.lua"))("CommissionsForever", ns)
local Reputation = ns.Reputation

assert(Reputation.Standing(529) == nil, "a faction the client has no data for has no standing")
factions[529] = {
	name = "Argent Dawn",
	reaction = 6,
	currentReactionThreshold = 9000,
	nextReactionThreshold = 21000,
	currentStanding = 12500,
}
local honored = assert(Reputation.Standing(529))
assert(honored.name == "Argent Dawn" and not honored.exalted, "Honored is below Exalted")
assert(honored.toNext == 8500 and honored.nextLabel == "Revered", "what is left to the next standing, from the client")
assert(honored.value == 12500, "the total standing")
factions[529].reaction, factions[529].nextReactionThreshold = 8, 42000
local exalted = assert(Reputation.Standing(529))
assert(exalted.exalted and exalted.toNext == 0 and exalted.nextLabel == nil, "Exalted has nothing left")
rawset(_G, "C_Reputation", nil)
assert(Reputation.Standing(529) == nil, "a client without the faction API answers nothing")
rawset(_G, "C_Reputation", {
	GetFactionDataByID = function()
		error("secret")
	end,
})
assert(Reputation.Standing(529) == nil, "a refused read answers nothing instead of failing the refresh")

-- Rows and the route: the model drops what is Exalted and keeps what the client cannot answer for.
ns.Questie = {
	CommissionCategory = function(questID)
		return questID == 7 and "argentDawn" or nil
	end,
}
assert(loadfile("Core/Model.lua"))("CommissionsForever", ns)
local Model = ns.Model
local standings = {
	[529] = { name = "Argent Dawn", exalted = false, toNext = 8500, nextLabel = "Revered" },
	[69] = { name = "Darnassus", exalted = true, toNext = 0 },
	[911] = { name = "Thunder Bluff", exalted = true, toNext = 0 },
}
local rewards = { [7] = { { factionID = 529, amount = 75 } }, [8] = { { factionID = 69, amount = 25 } } }
local ids = { ARGENT_DAWN = 529, DARNASSUS = 69, THUNDER_BLUFF = 911 }
local context = {
	rewards = function(questID)
		return rewards[questID] or {}
	end,
	standing = function(factionID)
		return standings[factionID]
	end,
	factionID = function(name)
		return ids[name]
	end,
}
local function Held()
	return 3
end
local rows = Model.Inventory(Held, { { questID = 7, questName = "Writ", itemID = 5, required = 4 } }, context)
local active
for _, row in ipairs(rows) do
	active = row.questID == 7 and row or active
end
assert(
	active and active.reputation[1].amount == 75 and active.reputation[1].name == "Argent Dawn",
	"the row shows what it gives"
)
assert(
	active.reputation[1].toNext == 8500 and active.reputation[1].nextLabel == "Revered",
	"and what is left to the next standing"
)
standings[529] = { name = "Argent Dawn", exalted = true, toNext = 0 }
rows = Model.Inventory(Held, { { questID = 7, questName = "Writ", itemID = 5, required = 4 } }, context)
for _, row in ipairs(rows) do
	assert(row.questID ~= 7, "a commission whose only faction is Exalted leaves the list")
	assert(row.itemID ~= 12844, "and so do the bag-only items of an Exalted category")
end
ids.ARGENT_DAWN = nil
standings[529] = nil
rows = Model.Inventory(Held, {}, context)
local kept = false
for _, row in ipairs(rows) do
	kept = kept or row.itemID == 12844
end
assert(kept, "a standing the client cannot answer never hides a category")
-- A category whose factions are not all Exalted stays: Darnassus alone is not Thunder Bluff.
standings[911].exalted = false
rows = Model.Inventory(Held, {}, context)
local morrow = false
for _, row in ipairs(rows) do
	morrow = morrow or row.itemID == 11040
end
assert(morrow, "one faction below Exalted keeps the category")
standings[911].exalted = true
rows = Model.Inventory(Held, {}, context)
for _, row in ipairs(rows) do
	assert(row.itemID ~= 11040, "every faction of the category Exalted removes it")
end

-- Two rewarded factions: the Exalted one is not listed, the other still is.
rewards[7] = { { factionID = 69, amount = 25 }, { factionID = 529, amount = 75 } }
standings[529] = { name = "Argent Dawn", exalted = false, toNext = 10 }
local list = Model.QuestReputation(context, 7)
assert(#list == 1 and list[1].factionID == 529, "only the faction that still pays is listed")
print("Commissions Forever reputation specs passed")
