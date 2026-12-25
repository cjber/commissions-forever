-- The turn-in route: Core/Core.lua against stubbed client frames, Questie and Shortest Path.
local Toc = dofile("tests/toc.lua")
Toc.install(_G, "CommissionsForever")
local frame = {
	RegisterEvent = function() end,
	SetScript = function(self, event, handler)
		self[event] = handler
	end,
}
_G.CreateFrame = function()
	return frame
end
local sent
local ns = {
	TurnIns = {},
	L = setmetatable({}, {
		__index = function(_, key)
			return key
		end,
	}),
	Model = {
		Inventory = function()
			return {}
		end,
	},
	Questie = {
		Available = function()
			return true
		end,
		CommissionCategory = function(questID)
			return questID == 7 and "timbermawHold" or nil
		end,
		ActiveObjectives = function()
			return {}
		end,
		NPC = function(npcID)
			return { name = "NPC " .. npcID, map = 1, x = 0.5, y = 0.5 }
		end,
		Pickups = function()
			return {}
		end,
		Rewards = function()
			return {}
		end,
		FactionID = function() end,
	},
	Reputation = {
		Standing = function() end,
	},
	ShortestPath = {
		Navigate = function(_, stops)
			sent = stops
			return true
		end,
	},
}
-- The one ForeverCore service Core/Core.lua registers: its report window and the saved table Attach takes.
local attached
_G.ForeverCore = {
	Register = function(name, spec)
		assert(name == "CommissionsForever", "registers under the addon's folder name")
		assert(spec.title == "Commissions Forever report", "registers the addon's report title")
		assert(spec.lines == ns.ReportLines, "registers the addon's own report lines")
		return {
			Attach = function(db)
				attached = db
			end,
			Report = {
				Command = function(command)
					return command == "report"
				end,
			},
		}
	end,
}
assert(loadfile("Core/Report.lua"))("CommissionsForever", ns)
assert(loadfile("Core/Model.lua"))("CommissionsForever", ns)
assert(loadfile("Core/Core.lua"))("CommissionsForever", ns)
local identity = Toc.get("CommissionsForever", "X-Forever-Icon")
assert(identity and identity ~= "", "the TOC declares the addon's identity icon")
assert(ns.ICON == identity, "Core reads the TOC's identity icon once onto the namespace")

-- What the route reads: QuestieDB, the log's commissions with their finishers, and Shortest Path Forever.
local questie, commissions, installed, accepts = true, {}, true, true
ns.Questie.Available = function()
	return questie
end
ns.Questie.ActiveCommissions = function()
	return commissions
end
ns.ShortestPath.Installed = function()
	return installed
end
ns.ShortestPath.Navigate = function(_, stops)
	sent = stops
	return accepts
end

local function Route(list)
	sent, commissions = nil, list
	return ns.NavigateActiveAssignments()
end

assert(Route({ { questID = 7, npcIDs = { 7 } } }) and #sent == 1, "a commission routes to its finisher")
-- The route never reads the window's item rows: a commission with no item objective has none and still routes
-- (cjber/commissions-forever#350).
ns.ActiveObjectives = {}
assert(Route({ { questID = 7, npcIDs = { 7 } } }) and #sent == 1, "a commission with no item row routes")
assert(
	Route({ { questID = 7, npcIDs = { 7 } }, { questID = 9, npcIDs = { 7, 9 } } }) and #sent == 2,
	"a finisher shared by two commissions is one stop"
)

-- Each way the route cannot start names its own reason, so the window can tell the player what to do.
local function Refused(list, want, name)
	local ok, reason = Route(list)
	assert(ok == false and reason == want, name .. ": got " .. tostring(ok) .. ", " .. tostring(reason))
end
questie = false
Refused({ { questID = 7, npcIDs = { 7 } } }, "questie", "no QuestieDB")
questie = true
Refused(nil, "unclassified", "QuestieDB cannot classify a quest in the log")
Refused({}, "none", "no commission in the log")
assert(sent == nil, "no commission sends nothing")
local npc = ns.Questie.NPC
ns.Questie.NPC = function(npcID)
	return { name = "NPC " .. npcID }
end
Refused({ { questID = 7, npcIDs = { 7 } } }, "unplaced", "no finisher has a place")
Refused({ { questID = 7, npcIDs = {} } }, "unplaced", "no finisher at all")
ns.Questie.NPC = npc
installed = false
Refused({ { questID = 7, npcIDs = { 7 } } }, "shortestPath", "no Shortest Path Forever")
assert(sent == nil, "nothing is sent without Shortest Path Forever")
installed = true
accepts = false
Refused({ { questID = 7, npcIDs = { 7 } } }, "declined", "Shortest Path Forever declined")
accepts = true

-- The route also visits the givers of the commissions not yet picked up, and skips a commission whose every rewarded
-- faction is Exalted (cjber/commissions-forever#339, #340).
local pickups, rewards, standings = nil, {}, {}
ns.Questie.Pickups = function()
	return pickups
end
ns.Questie.Rewards = function(questID)
	return rewards[questID] or {}
end
ns.Reputation.Standing = function(factionID)
	return standings[factionID]
end
pickups = { { questID = 20, giverIDs = { 21 } } }
assert(
	Route({ { questID = 7, npcIDs = { 7 } } }) and #sent == 2 and sent[2].title == "NPC 21",
	"a pickup's giver is a stop"
)
assert(Route({}) and #sent == 1 and sent[1].title == "NPC 21", "a pickup alone is a route")
rewards[7], rewards[20] = { { factionID = 1, amount = 10 } }, { { factionID = 1, amount = 10 } }
standings[1] = { exalted = true }
Refused({ { questID = 7, npcIDs = { 7 } } }, "exalted", "every commission in the log is for an Exalted faction")
Refused({}, "none", "an Exalted pickup alone is no route")
pickups = nil
Refused({}, "scanning", "nothing to route while the pickup walk runs says so")
pickups = { { questID = 20, giverIDs = { 21 } } }
standings[1] = { exalted = false }
assert(Route({ { questID = 7, npcIDs = { 7 } } }) and #sent == 2, "a faction below Exalted keeps both")
pickups, rewards, standings = nil, {}, {}

-- Every refresh tells the API's hub that the rows may have changed; the hub compares them itself.
local announced
ns.APIChanged = function(kind)
	announced = kind
end
frame.OnEvent(frame, "BAG_UPDATE_DELAYED")
assert(announced == "refresh" and ns.Refreshed == true, "a refresh is announced to the API's hub")

-- With no row on the page, a refresh says why, naming only what would open a commission
-- (cjber/commissions-forever#515).
local locked = {}
ns.Questie.Pickups = function()
	return pickups, locked
end
local function Empty(list, want, level, name)
	commissions = list
	ns.Refresh(true)
	local empty = ns.Empty or {}
	assert(
		empty.reason == want and empty.level == level,
		name .. ": got " .. tostring(empty.reason) .. " " .. tostring(empty.level)
	)
end
local function Gated(questID, requiredLevel, ...)
	local gates = {}
	for _, gate in ipairs({ ... }) do
		gates[gate] = true
	end
	return { questID = questID, requiredLevel = requiredLevel, gates = gates }
end
Empty(nil, "unclassified", nil, "QuestieDB cannot classify a quest in the log")
Empty({ { questID = 7 } }, "noItems", nil, "a commission in the log with no item")
rewards[7], standings[1] = { { factionID = 1, amount = 10 } }, { exalted = true }
Empty({ { questID = 7 } }, "exalted", nil, "an Exalted commission in the log")
Empty({ { questID = 7 }, { questID = 8 } }, "noItems", nil, "an Exalted commission beside one with no item")
Empty({}, "scanning", nil, "the pickup walk still running")
pickups = { { questID = 7, giverIDs = {}, itemIDs = {} } }
Empty({}, "pickupExalted", nil, "only Exalted pickups")
locked = { Gated(9, 30, "standing") }
Empty({}, "standing", nil, "a step that opens one, beside Exalted pickups")
pickups = { { questID = 9, giverIDs = {}, itemIDs = {} } }
Empty({}, "pickupNoItems", nil, "a pickup with no item")

pickups = {}
locked = { Gated(9, 45, "level", "earlier"), Gated(10, 60, "level", "standing") }
Empty({}, "later", nil, "no level is named where nothing opens")
locked[3] = Gated(11, 50, "level")
locked[4] = Gated(12, 47, "level")
Empty({}, "level", 47, "the lowest level that alone opens one")
locked[5] = Gated(13, 1, "earlier")
Empty({}, "earlier", nil, "a step to take now comes before a level")
locked[6] = Gated(14, 1, "standing", "earlier")
Empty({}, "earlier", nil, "a gate beside another one is no step on its own")
locked[6] = Gated(14, 1, "standing")
Empty({}, "standing", nil, "then reputation")
locked[7] = Gated(15, 1, "skill")
Empty({}, "skill", nil, "a profession rank first")
locked = { Gated(9, 1, "standing", "earlier") }
Empty({}, "combined", nil, "no one step opens anything, and the level is met")
locked[2] = Gated(10, 60, "level", "standing")
Empty({}, "combined", nil, "no level is claimed for all when one needs none")
-- A commission for an Exalted faction never shows, whatever it waits on.
locked = { Gated(7, 30, "level"), Gated(7, 1, "skill"), Gated(7, 1, "standing"), Gated(7, 1, "earlier") }
Empty({}, "none", nil, "only Exalted commissions are locked")

-- The reason is read with the rows, so it never describes a later state than they do.
locked = { Gated(9, 30, "level") }
Empty({}, "level", 30, "a level")
locked = {}
assert(ns.Empty.reason == "level", "the reason changes only with a refresh")
questie = false
ns.Refresh()
assert(ns.Empty == nil, "without QuestieDB the notice alone says what to do")
questie = true

-- The reason comes from the same scan as the rows: a bag change between accepting a commission and the log's own
-- event reads neither again. A log QuestieDB could not classify is read again.
ns.Questie.ActiveObjectives = function()
	return {}, true
end
pickups, locked = {}, {}
Empty({}, "none", nil, "an empty log")
commissions = { { questID = 8 } }
ns.Refresh()
assert(ns.Empty.reason == "none", "a bag change reads the log no later than its rows")
ns.Refresh(true)
assert(ns.Empty.reason == "noItems", "a log change reads both again")
Empty(nil, "unclassified", nil, "a log that cannot be classified")
commissions = {}
ns.Refresh()
assert(ns.Empty.reason == "none", "an unclassified log is read again on a bag change")
pickups, rewards, standings = nil, {}, {}

-- Any command the shared report does not claim opens the Commissions page, including the commands Forever
-- Leaderboards used to have.
_G.SlashCmdList = {}
local toggled
ns.Window = {
	Toggle = function()
		toggled = true
	end,
}
-- A startup step that fails after the slash command still leaves /commissions answering.
local startStats = ns.StartStats
ns.StartStats = function()
	error("stats failed")
end
assert(not pcall(frame.OnEvent, frame, "PLAYER_LOGIN"), "the startup error reaches the client")
ns.StartStats = startStats
assert(attached == CommissionsForeverDB, "PLAYER_LOGIN hands the saved table to ForeverCore")
for _, command in ipairs({ "leaderboard", "stats", "share off" }) do
	toggled = false
	SlashCmdList.COMMISSIONSFOREVER(command)
	assert(toggled, command .. " falls through to opening the Commissions page")
end
print("Commissions Forever specs passed")
