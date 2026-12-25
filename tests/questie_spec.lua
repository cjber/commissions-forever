local db = {
	Meta = {
		QuestMeta = { questKeys = { name = 1, objectives = 2, finishedBy = 3 } },
		NpcMeta = { npcKeys = { name = 1, spawns = 2, zoneID = 3 } },
	},
	Support = {
		Get = function()
			return {
				private = {
					areaIdToUiMapId = "return {[120] = 1}",
					subZoneToParentZone = "return {}",
				},
			}
		end,
	},
	Quest = {
		GetAll = function()
			return {
				"Logistics Task Briefing IV",
				{ [3] = { { 54321, "Bring material" }, { 54322 }, { 54323 } } },
				{ { 42 }, {} },
			}
		end,
	},
	Npc = {
		GetAll = function()
			return { "Quartermaster", { [120] = { { 43, 61 } } }, 120 }
		end,
	},
}
local log = { questID = 123, title = "Logistics Task Briefing IV (log)" }
rawset(_G, "C_QuestLog", {
	GetNumQuestLogEntries = function()
		return 1, 1
	end,
	GetInfo = function()
		return { questID = log.questID, title = log.title }
	end,
	GetQuestObjectives = function()
		-- The quest log lists its objectives in its own order, not QuestieDB's, and the third item is not cached yet.
		return {
			{ type = "item", text = "Thorium Bar: 20/20", numRequired = 20, finished = true },
			{ type = "monster", text = "Quartermaster slain: 0/1", numRequired = 1, finished = false },
			{ type = "item", text = "Runecloth: 3/10", numRequired = 10, finished = false },
		}
	end,
})
local names = { [54321] = "Runecloth", [54322] = "Thorium Bar" }
rawset(_G, "C_Item", {
	GetItemNameByID = function(itemID)
		return names[itemID]
	end,
})

-- QuestieDB is asked for once per load of the integration, so a spec that changes the library loads it again.
local ns
local Load = assert(loadfile("Integrations/Questie.lua"))
local function Fit(library)
	rawset(_G, "GetLibQuestieDB", function(contract, addonName)
		assert(contract == 6 and addonName == "CommissionsForever", "the addon asks for contract 6 by name")
		return library
	end)
	ns = {}
	Load("CommissionsForever", ns)
end
Fit(db)
local rows = ns.Questie.ActiveObjectives()
assert(#rows == 3, "reads every item objective of an active quest")
assert(rows[1].questID == 123 and rows[1].itemID == 54321 and rows[1].required == 10, "returns quest and count")
assert(not rows[1].finished, "Runecloth is paired with its own objective, not the first in the log")
assert(rows[2].itemID == 54322 and rows[2].required == 20 and rows[2].finished, "Thorium Bar keeps its own progress")
assert(rows[3].required == nil and not rows[3].finished, "an item the client has not named yet claims no progress")
assert(rows[1].questName == "Logistics Task Briefing IV", "QuestieDB names the quest")
local questDB = db.Quest
local questieGetAll = questDB.GetAll
questDB.GetAll = function()
	local values = questieGetAll()
	values[1] = nil
	return values
end
-- A quest's row is read once per ID, so a changed reader is asked about a quest the log has not shown yet.
log.questID = 124
assert(
	ns.Questie.ActiveObjectives()[1].questName == "Logistics Task Briefing IV (log)",
	"the quest log's title fills a name QuestieDB lacks"
)
questDB.GetAll = questieGetAll
local questKeys = db.Meta.QuestMeta.questKeys
questKeys.sourceItemId = 11
questDB.GetAll = function(_, fields)
	assert(fields[4] == "sourceItemId", "requests optional source item through the public reader")
	local values = questieGetAll()
	values[4] = 20806
	return values
end
log.questID = 125
assert(ns.Questie.ActiveObjectives()[1].sourceItemID == 20806, "briefing source reaches the model")
questKeys.sourceItemId = nil
questDB.GetAll = questieGetAll
assert(ns.Questie.Available(), "QuestieDB is available")
local npc = ns.Questie.NPC(42)
assert(npc and npc.name == "Quartermaster" and npc.map == 1, "reads a finisher's map from QuestieDB")
assert(math.abs(npc.x - 0.43) < 0.001 and math.abs(npc.y - 0.61) < 0.001, "converts QuestieDB coordinates")

local function ZoneDB(areaMaps, parents)
	return function()
		return { private = { areaIdToUiMapId = areaMaps, subZoneToParentZone = parents } }
	end
end
local function Npc(spawns)
	return function()
		return { "Quartermaster", spawns, 120 }
	end
end
local NAME_ONLY = { name = "Quartermaster" }
local npcCases = {
	{
		name = "the lowest numeric area wins",
		getAll = Npc({ [130] = { { 10, 20 } }, [120] = { { 43, 61 } } }),
		support = ZoneDB("return {[120] = 1, [130] = 2}", "return {}"),
		want = { name = "Quartermaster", map = 1, x = 0.43, y = 0.61 },
	},
	{
		name = "a subzone falls back to its parent zone's map",
		getAll = Npc({ [121] = { { 50, 25 } } }),
		support = ZoneDB("return {[120] = 1}", "return {[121] = 120}"),
		want = { name = "Quartermaster", map = 1, x = 0.5, y = 0.25 },
	},
	{
		name = "a coordinate above 100 keeps the name only",
		getAll = Npc({ [120] = { { 101, 50 } } }),
		want = NAME_ONLY,
	},
	{
		-- An area QuestieDB places on no map (an instance, say) falls through to the next one that is placed.
		name = "the lowest area with a map wins",
		getAll = Npc({ [110] = { { 10, 20 } }, [120] = { { 43, 61 } } }),
		support = ZoneDB("return {[120] = 1}", "return {}"),
		want = { name = "Quartermaster", map = 1, x = 0.43, y = 0.61 },
	},
	{
		name = "a point off the map falls through to the area's next point",
		getAll = Npc({ [120] = { { 101, 50 }, { 43, 61 } } }),
		want = { name = "Quartermaster", map = 1, x = 0.43, y = 0.61 },
	},
	{
		name = "an area with no valid point falls through to the next mapped area",
		getAll = Npc({ [120] = { { 101, 50 } }, [130] = { { 10, 20 } } }),
		support = ZoneDB("return {[120] = 1, [130] = 2}", "return {}"),
		want = { name = "Quartermaster", map = 2, x = 0.1, y = 0.2 },
	},
	{ name = "a negative coordinate keeps the name only", getAll = Npc({ [120] = { { 50, -1 } } }), want = NAME_ONLY },
	{ name = "no spawns keeps the name only", getAll = Npc(nil), want = NAME_ONLY },
	{
		name = "an unparsable area map keeps the name only",
		getAll = Npc({ [120] = { { 43, 61 } } }),
		support = ZoneDB("not lua", "return {}"),
		want = NAME_ONLY,
	},
	{
		name = "a non-string name is no NPC",
		getAll = function()
			return { 7, { [120] = { { 43, 61 } } }, 120 }
		end,
	},
	{
		name = "an erroring reader is no NPC",
		getAll = function()
			error("broken")
		end,
	},
	{ name = "a contract without the spawns field is no NPC", npcKeys = { name = 1, zoneID = 3 } },
}
for _, case in ipairs(npcCases) do
	-- Each case is its own library: QuestieDB is fitted and its zone tables run once, so they cannot change
	-- under a library that has already been read.
	local variant = {}
	for key, value in pairs(db) do
		variant[key] = value
	end
	variant.Npc = case.getAll and { GetAll = case.getAll } or db.Npc
	variant.Support = case.support and { Get = case.support } or db.Support
	variant.Meta = case.npcKeys and { QuestMeta = db.Meta.QuestMeta, NpcMeta = { npcKeys = case.npcKeys } } or db.Meta
	Fit(variant)
	local got = ns.Questie.NPC(42)
	local want = case.want
	if want == nil then
		assert(got == nil, case.name)
	else
		assert(got and got.name == want.name and got.map == want.map, case.name)
		assert((got.x == nil) == (want.x == nil) and (got.y == nil) == (want.y == nil), case.name)
		if want.x then
			assert(math.abs(got.x - want.x) < 0.001 and math.abs(got.y - want.y) < 0.001, case.name)
		end
	end
end
Fit(db)

-- The route reads every commission in the log by its ID, item objectives or not: a commission whose objectives are
-- kills or a briefing alone has no item row, and still has a finisher to hand in to (cjber/commissions-forever#350).
local classify = ns.Questie.Category
local unanswered = false
ns.Questie.Category = function(questID)
	if unanswered then
		return nil
	end
	return questID == 126 and "cenarionCircle" or false
end
questDB.GetAll = function()
	return { "Combat Assignment", { [1] = { { 11880, "Twilight Avenger slain" } } }, { { 42 }, {} } }
end
log.questID = 126
assert(#ns.Questie.ActiveObjectives() == 0, "a commission with no item objective has no item row")
local commissions = ns.Questie.ActiveCommissions()
assert(#commissions == 1 and commissions[1].questID == 126, "a commission with no item objective is still listed")
assert(commissions[1].npcIDs[1] == 42 and #commissions[1].npcIDs == 1, "it carries its finishers")
commissions[1].npcIDs[1] = 7
assert(ns.Questie.ActiveCommissions()[1].npcIDs[1] == 42, "each list is a fresh copy")
log.questID = 125
assert(#ns.Questie.ActiveCommissions() == 0, "a quest that is not a commission is not listed")
-- A quest QuestieDB cannot classify is no answer, never "not a commission".
unanswered = true
assert(ns.Questie.ActiveCommissions() == nil, "an unclassifiable quest in the log answers nothing")
ns.Questie.Category = classify
questDB.GetAll = questieGetAll

Fit(nil)
assert(not ns.Questie.Available(), "QuestieDB is unavailable without the library")
assert(next((ns.Questie.ActiveObjectives())) == nil, "no library lists no objectives")
assert(ns.Questie.ActiveCommissions() == nil, "no library cannot classify the log")
-- An installed library whose quest fields cannot be read has not said the log holds no commission.
local readable = db.Meta.QuestMeta.questKeys
db.Meta.QuestMeta.questKeys = { name = 1, finishedBy = 3 }
Fit(db)
assert(ns.Questie.Available(), "the library is installed")
assert(ns.Questie.ActiveCommissions() == nil, "unreadable quest fields cannot classify the log")
db.Meta.QuestMeta.questKeys = readable
Fit(nil)
assert(ns.Questie.NPC(42) == nil, "no library finds no NPC")

-- A refused contract (GetLibQuestieDB answers nil) and a QuestieDB from before contract 6 (only the global) both
-- degrade silently, and the old global still serves.
rawset(_G, "GetLibQuestieDB", nil)
ns = {}
Load("CommissionsForever", ns)
assert(not ns.Questie.Available(), "neither the function nor the global is unavailable")
rawset(_G, "LibQuestieDB", db)
assert(ns.Questie.Available(), "a QuestieDB that loads later through the global is picked up")
assert(ns.Questie.NPC(42).name == "Quartermaster", "the old global serves")
rawset(_G, "LibQuestieDB", nil)
local asked = 0
rawset(_G, "GetLibQuestieDB", function()
	asked = asked + 1
end)
ns = {}
Load("CommissionsForever", ns)
assert(not ns.Questie.Available() and ns.Questie.NPC(42) == nil, "a refused contract is unavailable")
assert(next((ns.Questie.ActiveObjectives())) == nil, "a refused contract lists nothing")
assert(asked == 1, "a refused contract is asked once, not on every read")
Fit(db)
print("Commissions Forever Questie specs passed")
