local addonName, ns = ...

if ns.broken then
	return
end

local Questie = {}
ns.Questie = Questie

-- The contract this file was written against, asked of QuestieDB by name through GetLibQuestieDB.
local CONTRACT = 6

local function ParseTable(source)
	if type(source) ~= "string" then
		return nil
	end
	local chunk = loadstring(source)
	if not chunk then
		return nil
	end
	setfenv(chunk, {})
	local ok, value = pcall(chunk)
	return ok and type(value) == "table" and value or nil
end

-- QuestieDB's ZoneDB as this file reads it: the area and parent tables, and the overrides every Forever addon
-- applies over them, each run once from the Lua source QuestieDB keeps them as.
---@class CommissionsQuestieZones
---@field area table<integer, integer>
---@field areaOverride table<integer, integer>
---@field parent table<integer, integer>
---@field parentOverride table<integer, integer>

---@param db table
---@return CommissionsQuestieZones?
local function Zones(db)
	local support = type(db.Support) == "table" and db.Support
	local get = support and support.Get
	local zoneDB = type(get) == "function" and get("ZoneDB")
	local private = type(zoneDB) == "table" and zoneDB.private
	if type(private) ~= "table" then
		return nil
	end
	local area, parent = ParseTable(private.areaIdToUiMapId), ParseTable(private.subZoneToParentZone)
	if not (area and parent) then
		return nil
	end
	return {
		area = area,
		areaOverride = ParseTable(private.areaIdToUiMapIdOverride) or {},
		parent = parent,
		parentOverride = ParseTable(private.subZoneToParentZoneOverride) or {},
	}
end

-- Each quest's row as QuestieDB holds it, kept per quest ID; false is a quest QuestieDB does not have. The
-- bag and log events re-ask for the same quests, and QuestieDB hands out fresh table copies on every read.
---@class CommissionsQuestieQuest
---@field name string?
---@field objectives table[]
---@field finishers integer[]
---@field sourceItemID integer?
---@type table<integer, CommissionsQuestieQuest|false>
local quests = {}

-- Each quest's commission category, and "not a commission", kept per quest ID for the session like its row: the bag
-- and log events re-ask about the same quests, and classification does not change while the library stays installed.
-- false is the answer "not a commission", and the library is fitted once.
---@type table<integer, string|false>
local categories = {}

-- The reputation each quest gives, kept per quest ID like its row: positive rewards only.
---@type table<integer, {factionID: integer, amount: integer}[]>
local rewards = {}

-- The finished walk's commissions, kept for the session: the library is fitted once, so one walk answers for it.
---@type CommissionsPickup[]?
local pickups
local scanning = false

-- Each NPC's name and place, kept per NPC ID for the session like the quest rows: a route re-asks for the same
-- finishers, and an NPC does not move while the library stays installed. false is an NPC QuestieDB does not have.
---@type table<integer, {name: string, map: integer?, x: number?, y: number?}|false>
local npcs = {}

-- QuestieDB as this file reads it, fitted once so its zone tables cost one pass. GetLibQuestieDB is asked once, since
-- a refused contract makes QuestieDB tell the player; until QuestieDB can answer at all (it may load after this
-- addon) nothing is settled, so the next call asks again.
---@type table?
local library
---@type CommissionsQuestieZones?
local libraryZones
local settled = false
-- Rises when a library is fitted, so a caller holding answers read before it can tell.
local generation = 0

---@return table?, CommissionsQuestieZones?
local function Library()
	if not settled then
		local lib
		if GetLibQuestieDB then
			lib = GetLibQuestieDB(CONTRACT, addonName) -- nil when refused
		else
			lib = rawget(_G, "LibQuestieDB") -- a QuestieDB from before contract 6
		end
		if lib == nil and not GetLibQuestieDB then
			return nil, nil
		end
		settled = true
		generation = generation + 1
		if type(lib) == "table" and type(lib.Quest) == "table" and type(lib.Quest.GetAll) == "function" then
			library, libraryZones = lib, Zones(lib)
		end
	end
	return library, libraryZones
end

local function Fields(db, entity, wanted)
	local meta = db.Meta and db.Meta[entity .. "Meta"]
	local keys = meta and meta[entity:lower() .. "Keys"]
	if type(keys) ~= "table" then
		return nil
	end
	for _, field in ipairs(wanted) do
		if not keys[field] then
			return nil
		end
	end
	return wanted
end

-- An area's zone map, or its parent zone's, with the overrides QuestieDB applies over both. An override of 0
-- suppresses the area's map, so the NPC keeps its name and no place.
---@param zones CommissionsQuestieZones?
---@param area integer?
---@return integer?
local function Map(zones, area)
	if not (zones and area) then
		return nil
	end
	local map = zones.areaOverride[area] or zones.area[area]
	if map == nil then
		local parent = zones.parentOverride[area] or zones.parent[area]
		map = parent and (zones.areaOverride[parent] or zones.area[parent])
	end
	return type(map) == "number" and map > 0 and map or nil
end

-- Access one QuestieDB NPC through the documented reader only. The repository stores no Questie data.
---@param npcID integer
---@return {name: string, map: integer?, x: number?, y: number?}?
function Questie.NPC(npcID)
	local db, zones = Library()
	if not db then
		return nil
	end
	local cached = npcs[npcID]
	if cached ~= nil then
		return cached or nil
	end
	-- Only a reader that answered settles the cache: a missing reader, missing fields or a failed read is asked
	-- again next time, never kept as "no such NPC".
	if not (type(db.Npc) == "table" and type(db.Npc.GetAll) == "function") then
		return nil
	end
	local fields = Fields(db, "Npc", { "name", "spawns", "zoneID" })
	if not fields then
		return nil
	end
	local ok, values = pcall(db.Npc.GetAll, npcID, fields)
	if not ok then
		return nil
	end
	local npc = false ---@type {name: string, map: integer?, x: number?, y: number?}|false
	if type(values) == "table" and type(values[1]) == "string" then
		npc = { name = values[1] }
		local spawns = values[2]
		-- The first valid spawn point of the lowest numbered area QuestieDB places on a map: an area with no map (an
		-- instance, or one QuestieDB suppresses) or a point off the map leaves the NPC's other spawns to place it.
		local areas = {}
		for candidate, points in pairs(type(spawns) == "table" and spawns or {}) do
			if type(candidate) == "number" and type(points) == "table" then
				areas[#areas + 1] = candidate
			end
		end
		table.sort(areas)
		for _, area in ipairs(areas) do
			local mapID = Map(zones, area)
			for _, spot in ipairs(mapID and spawns[area] or {}) do
				local x, y = type(spot) == "table" and tonumber(spot[1]), type(spot) == "table" and tonumber(spot[2])
				if x and y and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
					npc.map, npc.x, npc.y = mapID, x / 100, y / 100
					break
				end
			end
			if npc.map then
				break
			end
		end
	end
	npcs[npcID] = npc
	return npc or nil
end

-- QuestieDB is the only source of quest requirements and NPC places, so the window says when it is missing.
---@return boolean
function Questie.Available()
	return Library() ~= nil
end

-- The fitted library's generation: it rises when the library is fitted, so a scan read before it is not reused.
---@return integer
function Questie.Generation()
	Library()
	return generation
end

-- An item objective's words without its count ("Runecloth: 3/10" reads "Runecloth"), so it can be matched by name.
---@param text string
---@return string
local function ObjectiveLabel(text)
	return (text:gsub("%s*:?%s*%d+%s*/%s*%d+%s*", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- The quest log's item objectives keyed by the item they ask for, so a QuestieDB objective finds its own entry
-- whatever order either list is in. An item the client has not cached yet has no name and stays unmatched.
---@param live table[]
---@return table<string, table>
local function LiveItemsByName(live)
	local byName = {}
	for _, objective in ipairs(live) do
		if objective.type == "item" and type(objective.text) == "string" then
			byName[ObjectiveLabel(objective.text)] = objective
		end
	end
	return byName
end

-- QuestieDB's row for one quest, read once per ID: what a quest needs does not change while its library stays
-- installed, and GetAll hands out fresh table copies on every call.
---@param db table
---@param fields string[]
---@param questID integer
---@return CommissionsQuestieQuest?
local function QuestRow(db, fields, questID)
	local quest = quests[questID]
	if quest == nil then
		local ok, values = pcall(db.Quest.GetAll, questID, fields)
		if ok and type(values) == "table" and type(values[2]) == "table" then
			quest = {
				name = values[1],
				objectives = values[2][3] or {},
				finishers = type(values[3]) == "table" and values[3][1] or {},
				sourceItemID = values[4],
			}
		end
		quests[questID] = quest or false
	end
	return quest or nil
end

-- The cached finisher IDs as a fresh list, so no caller can change what a later refresh reads.
---@param ids integer[]
---@return integer[]
local function Finishers(ids)
	local copy = {}
	for index, id in ipairs(ids) do
		copy[index] = id
	end
	return copy
end

-- Calls `visit(info, quest)` for every quest in the log that QuestieDB has a row for.
---@param visit fun(info: table, quest: CommissionsQuestieQuest)
---@return boolean read whether QuestieDB's quest fields could be read
local function EachLogQuest(visit)
	local db = Library()
	local fields = db and Fields(db, "Quest", { "name", "objectives", "finishedBy" })
	if not (db and fields and C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then
		return false
	end
	-- Older compatible contracts may omit this optional field.
	local questMeta = db.Meta and db.Meta.QuestMeta
	if questMeta and questMeta.questKeys and questMeta.questKeys.sourceItemId then
		fields[#fields + 1] = "sourceItemId"
	end
	for index = 1, C_QuestLog.GetNumQuestLogEntries() do
		local info = C_QuestLog.GetInfo(index)
		if info and not info.isHeader and info.questID then
			local quest = QuestRow(db, fields, info.questID)
			if quest then
				visit(info, quest)
			end
		end
	end
	return true
end

-- Every commission in the log with its finishers, whatever its objectives: kills and briefings have no item row in
-- ActiveObjectives and still have someone to hand in to. nil when QuestieDB cannot read its quest fields or classify
-- a quest in the log, so an unanswered quest never reads as "not a commission".
---@return {questID: integer, npcIDs: integer[]}[]?
function Questie.ActiveCommissions()
	local rows, unknown = {}, false
	local read = EachLogQuest(function(info, quest)
		local category = Questie.Category(info.questID)
		if category == nil then
			unknown = true
		elseif category then
			rows[#rows + 1] = { questID = info.questID, npcIDs = Finishers(quest.finishers) }
		end
	end)
	return read and not unknown and rows or nil
end

---@return table[] rows active quest item objectives and finisher NPC IDs
---@return boolean read whether QuestieDB's quest fields were read, so the rows can stand until the log changes
---@return table<integer, true> waiting the objective items whose names the client has not cached yet
function Questie.ActiveObjectives()
	local rows, waiting = {}, {}
	local read = EachLogQuest(function(info, quest)
		local questID = info.questID
		local live = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(questID) or {}
		local liveItems = LiveItemsByName(live)
		for _, itemObjective in ipairs(quest.objectives) do
			local itemID = tonumber(itemObjective[1])
			if itemID then
				local name = C_Item.GetItemNameByID(itemID)
				if not name then
					waiting[itemID] = true
				end
				local objective = name and liveItems[name]
				rows[#rows + 1] = {
					questID = questID,
					sourceItemID = quest.sourceItemID,
					questName = quest.name or info.title or ("Quest " .. questID),
					itemID = itemID,
					required = objective and objective.numRequired,
					finished = objective and objective.finished or false,
					npcIDs = Finishers(quest.finishers),
				}
			end
		end
	end)
	return rows, read, waiting
end

-- Classify the completed ID after it has left the quest log. Titles never establish a completion.
local function Contains(values, wanted)
	for _, value in ipairs(type(values) == "table" and values or {}) do
		if value == wanted then
			return true
		end
	end
	return false
end

local function PositiveReputation(db, category, rewardPairs)
	local factions = db.Enum and db.Enum.factionIDs
	if type(factions) ~= "table" or type(rewardPairs) ~= "table" then
		return false
	end
	for _, name in ipairs(category.reputationFactions or {}) do
		local factionID = factions[name]
		for _, reward in ipairs(rewardPairs) do
			if
				type(reward) == "table"
				and factionID
				and reward[1] == factionID
				and type(reward[2]) == "number"
				and reward[2] > 0
			then
				return true
			end
		end
	end
	return false
end

-- The category a quest belongs to, read from QuestieDB now. false is a quest that is not a commission; nil is a
-- library that cannot answer yet, so the answer is not cached and the caller can ask again.
---@param questID integer
---@return string|false|nil
local function Classify(questID)
	local db = Library()
	local fields = db
		and Fields(db, "Quest", {
			"specialFlags",
			"finishedBy",
			"reputationReward",
			"objectives",
			"sourceItemId",
			"startedBy",
		})
	if not db or not fields then
		return nil
	end
	local ok, values = pcall(db.Quest.GetAll, questID, fields)
	if not ok then
		return nil
	end
	if type(values) ~= "table" then
		return false
	end
	local flags, finishers = values[1], values[2]
	if type(flags) ~= "number" or flags < 0 or flags % 2 ~= 1 or type(finishers) ~= "table" then
		return false
	end
	local hasFinisher = false
	for _, ids in pairs(finishers) do
		if type(ids) == "table" and #ids > 0 then
			hasFinisher = true
		end
	end
	if not hasFinisher then
		return false
	end
	local objectives = type(values[4]) == "table" and values[4][3]
	local starters = type(values[6]) == "table" and values[6][3]
	local matched
	for _, category in ipairs(ns.TurnIns) do
		if PositiveReputation(db, category, values[3]) then
			local starterMatch = false
			if
				Contains(category.sourceItems, values[5])
				and Contains(starters, values[5])
				and db.Item
				and type(db.Item.startQuest) == "function"
			then
				local itemOK, startedQuest = pcall(db.Item.startQuest, values[5])
				starterMatch = itemOK and startedQuest == questID
			end
			local objectiveMatch = type(objectives) == "table" and #objectives > 0
			for _, objective in ipairs(type(objectives) == "table" and objectives or {}) do
				if type(objective) ~= "table" or not Contains(category.items, objective[1]) then
					objectiveMatch = false
				end
			end
			if starterMatch or objectiveMatch then
				if matched then
					return false
				end
				matched = category.key
			end
		end
	end
	return matched or false
end

---@param pairs_ table?
---@return {factionID: integer, amount: integer}[]
local function PositiveRewards(pairs_)
	local list = {}
	for _, reward in ipairs(type(pairs_) == "table" and pairs_ or {}) do
		if
			type(reward) == "table"
			and type(reward[1]) == "number"
			and type(reward[2]) == "number"
			and reward[2] > 0
		then
			list[#list + 1] = { factionID = reward[1], amount = reward[2] }
		end
	end
	return list
end

-- The reputation a quest gives, read from QuestieDB's reputationReward (raw reputation points, as the client counts
-- them). Callers treat the list as read-only. An unreadable quest has none and is asked again.
---@param questID integer
---@return {factionID: integer, amount: integer}[]
function Questie.Rewards(questID)
	local list = rewards[questID]
	if list then
		return list
	end
	local db = Library()
	local fields = db and Fields(db, "Quest", { "reputationReward" })
	if not (db and fields) then
		return {}
	end
	local ok, values = pcall(db.Quest.GetAll, questID, fields)
	if not ok then
		return {}
	end
	list = PositiveRewards(type(values) == "table" and values[1] or nil)
	rewards[questID] = list
	return list
end

-- QuestieDB's faction ID for a name in Data/TurnIns.lua's reputationFactions.
---@param name string
---@return integer?
function Questie.FactionID(name)
	local db = Library()
	local factions = db and db.Enum and db.Enum.factionIDs
	local id = type(factions) == "table" and factions[name]
	return type(id) == "number" and id or nil
end

-- A repeatable commission QuestieDB says an NPC starts, found by Questie.Pickups, once per session.
---@class CommissionsPickup
---@field questID integer
---@field name string
---@field category string
---@field giverIDs integer[] the NPCs that start it
---@field itemIDs integer[] its item objectives, in QuestieDB's order
---@field requiredLevel integer
---@field requiredRaces integer race mask, 0 for any
---@field minRep {factionID: integer, value: integer}? the standing it needs at least
---@field maxRep {factionID: integer, value: integer}? the standing at which it is no longer offered
---@field requiredClasses integer class mask, 0 for any
---@field requiredMaxLevel integer level above which it is no longer offered, 0 for none
---@field skill {skillID: integer, rank: integer}? the profession and rank it needs
---@field preSingle integer[] quests of which one must be completed
---@field preGroup integer[] quests that must all be completed
---@field exclusive integer[] quests that, completed or in the log, rule it out

---@class CommissionsGates
---@field level true?
---@field standing true?
---@field skill true?
---@field earlier true?

---@class CommissionsLockedPickup
---@field questID integer
---@field requiredLevel integer
---@field gates CommissionsGates

-- Each quest ID is read for three small fields until the scan has seen them all. A slice stops at this many
-- milliseconds, inside WFA-13's frame budget, and the next one runs on the following frame.
local SLICE_MS = 2

-- Gates a contract may not carry: each is read when QuestieDB lists it and skipped when it does not.
local OPTIONAL_GATES = {
	"requiredMaxRep",
	"requiredClasses",
	"requiredSkill",
	"requiredMaxLevel",
	"preQuestSingle",
	"preQuestGroup",
	"exclusiveTo",
}

---@param value any
---@return {factionID: integer, value: integer}?
local function RepGate(value)
	if type(value) == "table" and type(value[1]) == "number" and type(value[2]) == "number" then
		return { factionID = value[1], value = value[2] }
	end
	return nil
end

---@param value any
---@return integer[]
local function IDList(value)
	local list = {}
	for _, id in ipairs(type(value) == "table" and value or {}) do
		if type(id) == "number" and id > 0 then
			list[#list + 1] = id
		end
	end
	return list
end

---@param db table
---@param questID integer
---@param category string
---@return CommissionsPickup?
local function ReadPickup(db, questID, category)
	local fields = Fields(db, "Quest", {
		"name",
		"startedBy",
		"objectives",
		"requiredLevel",
		"requiredRaces",
		"requiredMinRep",
	})
	if not fields then
		return nil
	end
	fields = { unpack(fields) }
	for _, gate in ipairs(OPTIONAL_GATES) do
		if Fields(db, "Quest", { gate }) then
			fields[#fields + 1] = gate
		end
	end
	local ok, values = pcall(db.Quest.GetAll, questID, fields)
	if not (ok and type(values) == "table" and type(values[1]) == "string") then
		return nil
	end
	local byName = {}
	for index, field in ipairs(fields) do
		byName[field] = values[index]
	end
	local givers = {}
	for _, npcID in ipairs(type(values[2]) == "table" and type(values[2][1]) == "table" and values[2][1] or {}) do
		givers[#givers + 1] = npcID
	end
	local itemIDs = {}
	for _, objective in ipairs(type(values[3]) == "table" and type(values[3][3]) == "table" and values[3][3] or {}) do
		local itemID = type(objective) == "table" and tonumber(objective[1])
		if itemID then
			itemIDs[#itemIDs + 1] = itemID
		end
	end
	local skill = byName.requiredSkill
	return {
		questID = questID,
		name = values[1],
		category = category,
		giverIDs = givers,
		itemIDs = itemIDs,
		requiredLevel = tonumber(values[4]) or 0,
		requiredRaces = tonumber(values[5]) or 0,
		minRep = RepGate(values[6]),
		maxRep = RepGate(byName.requiredMaxRep),
		requiredClasses = tonumber(byName.requiredClasses) or 0,
		requiredMaxLevel = tonumber(byName.requiredMaxLevel) or 0,
		skill = type(skill) == "table" and type(skill[1]) == "number" and type(skill[2]) == "number" and {
			skillID = skill[1],
			rank = skill[2],
		} or nil,
		preSingle = IDList(byName.preQuestSingle),
		preGroup = IDList(byName.preQuestGroup),
		exclusive = IDList(byName.exclusiveTo),
	}
end

-- Walks QuestieDB's quest IDs a slice per frame. A quest is a candidate when it is repeatable (special flag 1), an NPC
-- starts it and it rewards reputation to a faction in Data/TurnIns.lua; the classifier then has the last word, so a
-- title never picks one. Item-started briefings have no giver to walk to and are not pickups.
---@param db table
---@param ids integer[]
---@param fields string[]
---@param wanted table<integer, true>
---@param index integer
---@param found CommissionsPickup[]
---@param onReady fun()? runs when a later slice finishes the walk; a first-slice walk is returned instead
---@param later boolean? true for a slice a timer runs
local function ScanSlice(db, ids, fields, wanted, index, found, onReady, later)
	local function Walk()
		local started = debugprofilestop()
		while index <= #ids and debugprofilestop() - started < SLICE_MS do
			local questID = ids[index]
			index = index + 1
			local ok, values = pcall(db.Quest.GetAll, questID, fields)
			if
				ok
				and type(values) == "table"
				and type(values[1]) == "number"
				and values[1] >= 0
				and values[1] % 2 == 1
			then
				local givers = type(values[2]) == "table" and values[2][1]
				local rewarded = false
				for _, reward in ipairs(PositiveRewards(values[3])) do
					rewarded = rewarded or wanted[reward.factionID] == true
				end
				if type(givers) == "table" and #givers > 0 and rewarded then
					local category = Questie.Category(questID)
					local pickup = category and ReadPickup(db, questID, category)
					if pickup then
						found[#found + 1] = pickup
					end
				end
			end
		end
	end
	-- A failed slice settles what was found so far, so the walk never stays "running" for the session; the error goes
	-- to the addon's journal.
	local ok = ns.core.SafeCall("pickup scan", Walk)
	if ok and index <= #ids then
		C_Timer.After(0, function()
			ScanSlice(db, ids, fields, wanted, index, found, onReady, true)
		end)
		return
	end
	pickups, scanning = found, false
	if later and onReady then
		onReady()
	end
end

-- Every repeatable commission an NPC starts, or nil while the walk of this library's quests is still running
-- (`onReady` runs once it finishes). One walk per session, never one per refresh.
---@param onReady fun()?
---@return CommissionsPickup[]?
local function AllPickups(onReady)
	local db = Library()
	if not db then
		return nil
	end
	if pickups then
		return pickups
	end
	if not scanning then
		scanning = true
		local fields = Fields(db, "Quest", { "specialFlags", "startedBy", "reputationReward" })
		local getIds = db.Quest.GetAllIds
		local ids = fields and type(getIds) == "function" and getIds()
		local wanted = {}
		for _, category in ipairs(ns.TurnIns) do
			for _, name in ipairs(category.reputationFactions or {}) do
				local factionID = Questie.FactionID(name)
				if factionID then
					wanted[factionID] = true
				end
			end
		end
		if not (fields and type(ids) == "table") then
			-- A library with no ID list cannot be walked: no pickups, settled for the session.
			pickups, scanning = {}, false
			return pickups
		end
		ScanSlice(db, ids, fields, wanted, 1, {}, onReady)
	end
	return pickups
end

-- The player's race bit in QuestieDB's requiredRaces masks, nil when it cannot tell.
---@param db table
---@return integer?
local function RaceMask(db)
	local raceID = select(3, UnitRace("player"))
	local masks = db.Enum and db.Enum.raceMaskById
	return type(masks) == "table" and masks[raceID] or nil
end

-- The player's rank in a skill line, read from the client's skill lines; 0 for a profession the character does not
-- have. nil when the client cannot say: no skill API, or a collapsed header that hides the lines under it.
---@param skillID integer
---@return integer?
local function SkillRank(skillID)
	local info = C_SkillInfo
	if not (info and info.GetNumSkillLines and info.GetSkillLineInfo) then
		return nil
	end
	for index = 1, info.GetNumSkillLines() or 0 do
		local line = info.GetSkillLineInfo(index)
		if type(line) ~= "table" or (line.isHeader and line.isCollapsed) then
			return nil
		end
		if not line.isHeader and line.skillID == skillID then
			return line.rank
		end
	end
	return 0
end

-- Whether the client has the quest flagged completed; nil when it cannot say.
---@param questID integer
---@return boolean?
local function Completed(questID)
	local flagged = C_QuestLog.IsQuestFlaggedCompleted
	if type(flagged) ~= "function" then
		return nil
	end
	return flagged(questID) == true
end

-- What the player's own state puts between them and a pickup: "never" for what progress cannot change (or a quest
-- already in the log), else every gate still to clear, empty when there is none. Every gate the client cannot answer
-- lets the quest stay.
---@param pickup CommissionsPickup
---@param player {level: integer, race: integer?, class: integer?}
---@return "never"|CommissionsGates
local function Gates(pickup, player)
	if C_QuestLog.IsOnQuest(pickup.questID) then
		return "never"
	end
	if pickup.requiredMaxLevel > 0 and player.level > pickup.requiredMaxLevel then
		return "never"
	end
	if player.race and pickup.requiredRaces > 0 and bit.band(pickup.requiredRaces, player.race) == 0 then
		return "never"
	end
	if player.class and pickup.requiredClasses > 0 and bit.band(pickup.requiredClasses, player.class) == 0 then
		return "never"
	end
	local maxStanding = pickup.maxRep and ns.Reputation.Standing(pickup.maxRep.factionID)
	if maxStanding and maxStanding.value >= pickup.maxRep.value then
		return "never"
	end
	for _, id in ipairs(pickup.exclusive) do
		if Completed(id) or C_QuestLog.IsOnQuest(id) then
			return "never"
		end
	end
	-- Another profession's quest is no gate to wait out: it must not stand in front of the player's own.
	local rank = pickup.skill and SkillRank(pickup.skill.skillID)
	if rank == 0 then
		return "never"
	end
	local gates = {} ---@type CommissionsGates
	if player.level < pickup.requiredLevel then
		gates.level = true
	end
	local minStanding = pickup.minRep and ns.Reputation.Standing(pickup.minRep.factionID)
	if minStanding and minStanding.value < pickup.minRep.value then
		gates.standing = true
	end
	if rank and rank < pickup.skill.rank then
		gates.skill = true
	end
	if #pickup.preSingle > 0 then
		local any, answered = false, false
		for _, id in ipairs(pickup.preSingle) do
			local done = Completed(id)
			answered = answered or done ~= nil
			any = any or done == true
		end
		if answered and not any then
			gates.earlier = true
		end
	end
	for _, id in ipairs(pickup.preGroup) do
		if Completed(id) == false then
			gates.earlier = true
		end
	end
	return gates
end

-- The commissions the player could pick up now: repeatables an NPC starts that are not in the log, within the
-- character's level, race and class, with the profession rank, reputation and quest history QuestieDB lists for them.
-- nil while the first scan is running. A gate the client cannot answer never removes a quest. The second value holds
-- the others that progress can still open, each with its gates to clear.
---@param onReady fun()? runs when the first scan finishes
---@return CommissionsPickup[]?, CommissionsLockedPickup[]?
function Questie.Pickups(onReady)
	local all = AllPickups(onReady)
	local db = Library()
	if not (all and db) then
		return nil
	end
	local classID = select(3, UnitClass("player"))
	local player = {
		level = UnitLevel("player"),
		race = RaceMask(db),
		class = type(classID) == "number" and 2 ^ (classID - 1) or nil,
	}
	local available, locked = {}, {}
	for _, pickup in ipairs(all) do
		local gates = Gates(pickup, player)
		if type(gates) == "table" then
			if next(gates) then
				locked[#locked + 1] = { questID = pickup.questID, requiredLevel = pickup.requiredLevel, gates = gates }
			else
				available[#available + 1] = pickup
			end
		end
	end
	return available, locked
end

-- A quest's commission category, false for a quest that is not a commission, or nil when QuestieDB cannot answer
-- yet. The answer is kept per ID for the session.
---@param questID integer
---@return string|false|nil
function Questie.Category(questID)
	if type(questID) ~= "number" or questID <= 0 or questID % 1 ~= 0 then
		return nil
	end
	-- Fit the library first: a library that replaced the one read before clears the session's answers, not just the
	-- next refresh's.
	if not Library() then
		return nil
	end
	---@type string|false|nil
	local category = categories[questID]
	if category == nil then
		category = Classify(questID)
		if category == nil then
			return nil
		end
		categories[questID] = category
	end
	return category
end

-- The commission category a quest ID belongs to, the same answer the window, the route and the completion record
-- use. Titles never classify a quest.
---@param questID integer
---@return string? category
function Questie.CommissionCategory(questID)
	return Questie.Category(questID) or nil
end

return Questie
