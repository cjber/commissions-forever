-- Run from the repository root: luajit tests/pickups_spec.lua
-- Repeatable commissions an NPC starts, found once per library generation in bounded slices, and the reputation a
-- quest gives.
local TURN_INS = { { key = "thoriumBrotherhood", reputationFactions = { "THORIUM_BROTHERHOOD" }, items = { 11370 } } }
local FACTIONS = { THORIUM_BROTHERHOOD = 59, ARGENT_DAWN = 529 }

-- The quest table: every ID QuestieDB lists, by quest.
local quests = {
	[100] = { name = "Dark Iron Ore", flags = 1, givers = { 42 }, rep = { { 59, 75 } }, items = { 11370 }, level = 40 },
	[101] = { name = "Not repeatable", flags = 0, givers = { 42 }, rep = { { 59, 75 } }, items = { 11370 }, level = 1 },
	[102] = { name = "Item-started", flags = 1, givers = {}, rep = { { 59, 75 } }, items = { 11370 }, level = 1 },
	[103] = {
		name = "Other faction rep",
		flags = 1,
		givers = { 42 },
		rep = { { 529, 75 } },
		items = { 11370 },
		level = 1,
	},
	[104] = { name = "In the log", flags = 1, givers = { 43 }, rep = { { 59, 75 } }, items = { 11370 }, level = 1 },
	[105] = {
		name = "Too high a level",
		flags = 1,
		givers = { 42 },
		rep = { { 59, 75 } },
		items = { 11370 },
		level = 60,
	},
	[106] = {
		name = "Horde only",
		flags = 1,
		givers = { 42 },
		rep = { { 59, 75 } },
		items = { 11370 },
		level = 1,
		races = 2,
	},
	[107] = {
		name = "Needs Honored",
		flags = 1,
		givers = { 42 },
		rep = { { 59, 75 } },
		items = { 11370 },
		level = 1,
		minRep = { 59, 9000 },
	},
	[108] = { name = "Kill quest", flags = 1, givers = { 42 }, rep = { { 59, 75 } }, items = { 99999 }, level = 1 },
}
local order = {}
for id in pairs(quests) do
	order[#order + 1] = id
end
table.sort(order)

local reads, now = 0, 0
local KEYS = {
	specialFlags = 1,
	startedBy = 2,
	reputationReward = 3,
	name = 4,
	objectives = 5,
	requiredLevel = 6,
	requiredRaces = 7,
	requiredMinRep = 8,
	finishedBy = 9,
	sourceItemId = 10,
	requiredClasses = 11,
	requiredMaxLevel = 12,
	requiredMaxRep = 13,
	requiredSkill = 14,
	preQuestSingle = 15,
	preQuestGroup = 16,
	exclusiveTo = 17,
}
-- The optional gates, by field, as the quest table names them.
local GATES = {
	requiredClasses = "classes",
	requiredMaxLevel = "maxLevel",
	requiredMaxRep = "maxRep",
	requiredSkill = "skill",
	preQuestSingle = "preSingle",
	preQuestGroup = "preGroup",
	exclusiveTo = "exclusive",
}
local library = {
	Meta = { QuestMeta = { questKeys = KEYS } },
	Enum = { factionIDs = FACTIONS, raceMaskById = { [1] = 1, [2] = 2 } },
	Quest = {
		GetAllIds = function()
			return order
		end,
		GetAll = function(id, fields)
			reads = reads + 1
			now = now + 0.5 -- every read costs half a millisecond on the fake clock
			local quest = quests[id]
			if not quest then
				return nil
			end
			local values = {}
			for index, field in ipairs(fields) do
				if field == "specialFlags" then
					values[index] = quest.flags
				elseif field == "startedBy" then
					values[index] = { quest.givers, {}, {} }
				elseif field == "reputationReward" then
					values[index] = quest.rep
				elseif field == "name" then
					values[index] = quest.name
				elseif field == "objectives" then
					local items = {}
					for _, itemID in ipairs(quest.items) do
						items[#items + 1] = { itemID, "Item" }
					end
					values[index] = { [3] = items }
				elseif field == "requiredLevel" then
					values[index] = quest.level
				elseif field == "requiredRaces" then
					values[index] = quest.races
				elseif field == "requiredMinRep" then
					values[index] = quest.minRep
				elseif field == "finishedBy" then
					values[index] = { { 42 } }
				elseif GATES[field] then
					values[index] = quest[GATES[field]]
				end
			end
			return values
		end,
	},
}
rawset(_G, "GetLibQuestieDB", function()
	return library
end)
rawset(_G, "debugprofilestop", function()
	return now
end)
local timers = {}
rawset(_G, "C_Timer", {
	After = function(_, callback)
		timers[#timers + 1] = callback
	end,
})
local inLog = { [104] = true }
local completed = {}
rawset(_G, "C_QuestLog", {
	IsOnQuest = function(questID)
		return inLog[questID] == true
	end,
	IsQuestFlaggedCompleted = function(questID)
		return completed[questID] == true
	end,
})
rawset(_G, "UnitLevel", function()
	return 45
end)
local classID = 1
rawset(_G, "UnitClass", function()
	return "Warrior", "WARRIOR", classID
end)
local skillLines = { { skillID = 164, rank = 150 } }
rawset(_G, "C_SkillInfo", {
	GetNumSkillLines = function()
		return #skillLines
	end,
	GetSkillLineInfo = function(index)
		return skillLines[index]
	end,
})
local raceID = 1
rawset(_G, "UnitRace", function()
	return "Human", "Human", raceID
end)
local standings = { [59] = { value = 100 } }
local journal = {}
local ns = {
	TurnIns = TURN_INS,
	core = {
		SafeCall = function(name, callback)
			local ok, err = pcall(callback)
			if not ok then
				journal[#journal + 1] = name .. ": " .. tostring(err)
			end
			return ok
		end,
	},
	Reputation = {
		Standing = function(factionID)
			return standings[factionID]
		end,
	},
}
-- Classification belongs to QuestieDB's classifier in Questie.lua; this spec feeds it a library it accepts.
local chunk = assert(loadfile("Integrations/Questie.lua"))
chunk("CommissionsForever", ns)
local Questie = ns.Questie

-- A quest's reputation: positive rewards only, kept per quest.
local rewards = Questie.Rewards(100)
assert(#rewards == 1 and rewards[1].factionID == 59 and rewards[1].amount == 75, "reads QuestieDB's reputationReward")
assert(Questie.Rewards(100) == rewards, "a quest's reward is read once")
quests[109] = { name = "Enemy", flags = 1, givers = {}, rep = { { 59, -50 }, { 529, 0 } }, items = {}, level = 1 }
assert(#Questie.Rewards(109) == 0, "a negative or empty reward is not a reward")
assert(Questie.FactionID("THORIUM_BROTHERHOOD") == 59 and Questie.FactionID("NOBODY") == nil, "faction IDs by name")
quests[109] = nil

-- The first ask starts a walk and answers nothing yet; it finishes in slices of a few milliseconds.
local ready = 0
local function OnReady()
	ready = ready + 1
end
assert(Questie.Pickups(OnReady) == nil, "the first ask starts the walk")
assert(#timers == 1 and reads > 0 and reads < #order * 2, "the walk yields after a slice, not in one frame")
local slices = 1
while #timers > 0 do
	local callback = table.remove(timers)
	callback()
	slices = slices + 1
	assert(slices < 100, "the walk ends")
end
assert(ready == 1, "the walk says when it is done")
assert(slices >= 3, "a walk of many quests spans several frames")

local function Names(list)
	local names = {}
	for _, pickup in ipairs(list) do
		names[#names + 1] = pickup.name
	end
	return table.concat(names, ", ")
end
local found = Questie.Pickups()
assert(found, "the finished walk answers")
-- 100 qualifies. 101 is not repeatable, 102 has no NPC, 103 rewards another faction, 104 is in the log, 105 is above
-- the character's level, 106 is another race, 107 needs more standing than the character has, 108 is no item hand-in
-- of the category (the classifier turns it away).
assert(Names(found) == "Dark Iron Ore", "the commissions an NPC starts that the player could pick up: " .. Names(found))
assert(
	found[1].giverIDs[1] == 42 and found[1].itemIDs[1] == 11370 and found[1].category == "thoriumBrotherhood",
	"its giver, items and category"
)

local before = reads
Questie.Pickups()
Questie.Pickups()
assert(reads == before, "later refreshes never walk QuestieDB's quests again")

-- Level, race and the standing the client reports decide what the player could take, read at ask time.
quests[100].level = 50
assert(#Questie.Pickups() == 1, "the walk keeps the quest; only the player's own state removes it")
inLog[100] = true
assert(#Questie.Pickups() == 0, "a quest in the log is not a pickup")
inLog[100] = nil
standings[59] = { value = 9000 }
assert(Names(Questie.Pickups()) == "Dark Iron Ore, Needs Honored", "a character with the standing can take it")
standings[59] = nil
assert(#Questie.Pickups() == 2, "a standing the client cannot answer never removes a quest")
quests[100].level = 40

-- The other gates QuestieDB lists: class, level cap, standing cap, profession rank and quest history. The walk reads
-- each quest once a session, so each case loads the file afresh and walks again.
local function Fresh()
	local fresh = { TurnIns = TURN_INS, Reputation = ns.Reputation, core = ns.core }
	assert(loadfile("Integrations/Questie.lua"))("CommissionsForever", fresh)
	fresh.Questie.Pickups()
	while #timers > 0 do
		table.remove(timers)()
	end
	return fresh.Questie.Pickups()
end
local function Gate(field, value, want, name)
	quests[100][field] = value
	local list = Fresh()
	assert((list[1] ~= nil and list[1].name == "Dark Iron Ore") == want, name .. ": " .. Names(list))
	quests[100][field] = nil
end
standings[59] = { value = 100 }
Gate("classes", 2, false, "another class's quest is not offered")
Gate("classes", 1, true, "the character's class keeps it")
Gate("maxLevel", 40, false, "a quest capped below the character's level is not offered")
Gate("maxRep", { 59, 50 }, false, "a standing past the cap rules it out")
Gate("skill", { 164, 200 }, false, "a profession rank below the requirement rules it out")
Gate("skill", { 164, 100 }, true, "a high enough rank keeps it")
Gate("skill", { 197, 1 }, false, "a profession the character lacks rules it out")
Gate("preSingle", { 50, 51 }, false, "none of the single prerequisites done rules it out")
completed[51] = true
Gate("preSingle", { 50, 51 }, true, "one single prerequisite done keeps it")
Gate("preGroup", { 50, 51 }, false, "a group prerequisite not done rules it out")
completed[50] = true
Gate("preGroup", { 50, 51 }, true, "every group prerequisite done keeps it")
Gate("exclusive", { 52 }, true, "an exclusive quest not taken keeps it")
inLog[52] = true
Gate("exclusive", { 52 }, false, "an exclusive quest in the log rules it out")
inLog[52] = nil
skillLines = { { isHeader = true, isCollapsed = true } }
Gate("skill", { 164, 200 }, true, "a collapsed header hides the lines, so the quest stays")

-- What the others still need: each with every gate it has yet to clear, never one progress cannot clear.
local function Locked(field, value)
	local was = quests[100][field]
	quests[100][field] = value
	local fresh = { TurnIns = TURN_INS, Reputation = ns.Reputation, core = ns.core }
	assert(loadfile("Integrations/Questie.lua"))("CommissionsForever", fresh)
	fresh.Questie.Pickups()
	while #timers > 0 do
		table.remove(timers)()
	end
	local _, locked = fresh.Questie.Pickups()
	quests[100][field] = was
	local gates = {}
	for _, pickup in ipairs(locked) do
		local names = {}
		for gate in pairs(pickup.gates) do
			names[#names + 1] = gate
		end
		table.sort(names)
		gates[pickup.questID] = table.concat(names, " ")
	end
	return gates, locked
end
skillLines = { { skillID = 164, rank = 150 } }
completed[60] = nil
-- 105 opens at 60 and 107 needs Honored; 106 is another race.
local gates, list = Locked("name", "Dark Iron Ore")
assert(gates[105] == "level" and gates[107] == "standing" and not gates[106], "the gates still to clear")
for _, pickup in ipairs(list) do
	assert(pickup.questID ~= 105 or pickup.requiredLevel == 60, "a locked pickup keeps its level")
end
assert(Locked("preGroup", { 60 })[100] == "earlier", "an earlier quest still to finish")
quests[100].level = 50
assert(Locked("preGroup", { 60 })[100] == "earlier level", "a level does not hide the gate behind it")
assert(Locked("skill", { 164, 200 })[100] == "level skill", "a profession rank behind a level")
assert(Locked("minRep", { 59, 9000 })[100] == "level standing", "a standing behind a level")
assert(Locked("skill", { 197, 1 })[100] == nil, "another profession's quest is no gate to wait out")
quests[100].level = 40

-- A slice that fails settles what the walk found, so it never stays running, and the error reaches the journal.
local clock = rawget(_G, "debugprofilestop")
rawset(_G, "debugprofilestop", function()
	error("broken clock")
end)
assert(Fresh(), "a failed walk still answers")
assert(#journal == 1 and journal[1]:find("pickup scan", 1, true), "the failure is journaled under the scan's name")
rawset(_G, "debugprofilestop", clock)
print("Commissions Forever pickup specs passed")
