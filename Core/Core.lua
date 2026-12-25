local addonName, ns = ...

if ns.broken then
	return
end

-- The one client icon every in-game identity surface draws: the Professions side tab. The TOC declares it once, and
-- the drawn media/Icon stays the addon list, compartment and store identity.
ns.ICON = C_AddOns.GetAddOnMetadata(addonName, "X-Forever-Icon") --[[@as string]]

-- The shared services, registered once: the report window's title, this addon's own report lines, and later the
-- journal and log that live in CommissionsForeverDB.
ns.core = ForeverCore.Register(addonName, {
	title = ns.ReportTitle,
	lines = ns.ReportLines,
})

-- Hands the generated player credits to the shared Thanks page (WFA-31). An older core has no Credits module, and the
-- addon loads as before.
if type(ForeverCore.Credits) == "table" then
	ns.core.SafeCall("credits", ForeverCore.Credits.Register, "Commissions Forever", ns.Credits)
end

local addon = CreateFrame("Frame")
ns.Addon = addon

local function ItemCount(itemID)
	return C_Item.GetItemCount(itemID) or 0
end

-- True once a scan read QuestieDB's quest fields and classified the log: a bag change cannot change the quest log, so
-- it reuses that scan and only recounts the bags. A scan that could not settles nothing, so the next refresh scans
-- again until it can, and a scan from a library since replaced is not reused either.
local objectivesScanned = false
local scannedGeneration ---@type integer?
-- The log's commissions from the same scan as ns.ActiveObjectives, so the empty page never reads a later log than the
-- rows. nil when QuestieDB could not classify it.
local scannedCommissions ---@type {questID: integer, npcIDs: integer[]}[]?
-- Objective items whose names had not cached at the last scan: the scan matches objectives by name, so a name
-- arriving for one of them rescans.
local waitingNames = {} ---@type table<integer, true>

-- Whether the last scan is waiting on this item's name: Core rescans when it arrives, so other listeners leave it.
---@param itemID integer?
---@return boolean
function ns.AwaitingName(itemID)
	return waitingNames[tonumber(itemID)] == true
end

-- The first scan of QuestieDB's quests calls back when it finishes, and the window then draws the pickups.
local function RefreshWhenScanned()
	ns.Refresh()
end

---@param pickups CommissionsPickup[]?
---@return CommissionsModelContext
local function ModelContext(pickups)
	return {
		pickups = pickups,
		rewards = ns.Questie.Rewards,
		standing = ns.Reputation.Standing,
		factionID = ns.Questie.FactionID,
	}
end

-- Whether a hand-in still earns reputation: false once its faction is Exalted.
local function IsOpen(context, questID)
	return (select(2, ns.Model.QuestReputation(context, questID)))
end

-- The step that opens one of the locked commissions still worth taking. A step is named only for a commission that
-- nothing else holds back, so taking it does open one; a step the player can take now comes before a level.
---@param context CommissionsModelContext
---@param locked CommissionsLockedPickup[]
---@return string reason
---@return integer? level
local function LockedReason(context, locked)
	local single, level, several = {}, nil, nil
	for _, pickup in ipairs(locked) do
		if IsOpen(context, pickup.questID) then
			local gates = pickup.gates
			local gate = next(gates)
			if next(gates, gate) then
				several = (several == "combined" or not gates.level) and "combined" or "later"
			elseif gate == "level" then
				level = math.min(level or pickup.requiredLevel, pickup.requiredLevel)
			elseif gate then
				single[gate] = true
			end
		end
	end
	local reason = single.skill and "skill" or single.standing and "standing" or single.earlier and "earlier"
	if reason then
		return reason
	elseif level then
		return "level", level
	end
	return several or "none"
end

-- Why the page has no row at all: the first of these that holds. The log's commissions come first, since the player
-- already has them, then what an NPC would give now, then a step towards the rest. A commission for an Exalted faction
-- never shows, so it opens nothing.
---@param pickups CommissionsPickup[]?
---@param locked CommissionsLockedPickup[]?
---@return string reason a key of UI/Window.lua's EMPTY_REASONS
---@return integer? level the level a commission opens at, with "level"
local function EmptyReason(pickups, locked)
	local commissions = scannedCommissions
	if not commissions then
		return "unclassified"
	end
	local context = ModelContext()
	local function AnyOpen(list)
		for _, quest in ipairs(list) do
			if IsOpen(context, quest.questID) then
				return true
			end
		end
		return false
	end
	if #commissions > 0 then
		return AnyOpen(commissions) and "noItems" or "exalted"
	end
	if not pickups then
		return "scanning"
	end
	if AnyOpen(pickups) then
		return "pickupNoItems"
	end
	local reason, level = LockedReason(context, locked or {})
	if reason == "none" and #pickups > 0 then
		return "pickupExalted"
	end
	return reason, level
end

---@param scanObjectives boolean? true when the quest log or the item names it matches on may have changed
function ns.Refresh(scanObjectives)
	local generation = ns.Questie.Generation and ns.Questie.Generation()
	if scanObjectives or not objectivesScanned or generation ~= scannedGeneration then
		local read, waiting
		ns.ActiveObjectives, read, waiting = ns.Questie.ActiveObjectives()
		scannedCommissions = ns.Questie.ActiveCommissions()
		objectivesScanned, waitingNames = read == true and scannedCommissions ~= nil, waiting or {}
		scannedGeneration = generation
	end
	local pickups, locked = ns.Questie.Pickups(RefreshWhenScanned)
	ns.Rows = ns.Model.Inventory(ItemCount, ns.ActiveObjectives, ModelContext(pickups))
	-- Why the page has no row, read with the rows so it never describes a later state than they do. Without QuestieDB
	-- the page's own notice covers it.
	ns.Empty = nil
	if #ns.Rows == 0 and ns.Questie.Available() then
		local reason, level = EmptyReason(pickups, locked)
		ns.Empty = { reason = reason, level = level }
	end
	ns.Refreshed = true
	ns.APIChanged("refresh")
	if ns.Window and ns.Window.Refresh then
		ns.Window.Refresh()
	end
end

function ns.Toggle()
	if ns.Window then
		ns.Window.Toggle()
	end
end

-- Every commission in the log sends its finishers as one route, whatever its objectives: a kill or briefing
-- assignment has no item row and still has someone to hand in to. The givers of the commissions not yet picked up join
-- it. A commission whose every rewarded faction is Exalted gives nothing, so it is left out. A route that cannot
-- start says why:
-- "questie" (QuestieDB is not loaded), "unclassified" (it cannot classify a quest in the log), "none" (no commission
-- in the log), "exalted" (the log holds commissions, every one for an Exalted faction), "scanning" (nothing to route
-- yet, and QuestieDB's quests are still being read for pickups), "unplaced" (no finisher has a known place),
-- "shortestPath" (Shortest Path Forever is not loaded) or "declined" (it would not start the route).
---@return boolean, ("questie"|"unclassified"|"none"|"exalted"|"scanning"|"unplaced"|"shortestPath"|"declined")?
function ns.NavigateActiveAssignments()
	if not ns.Questie.Available() then
		return false, "questie"
	end
	local commissions = ns.Questie.ActiveCommissions()
	if not commissions then
		return false, "unclassified"
	end
	local stops, seen, any = {}, {}, false
	local function AddStops(npcIDs)
		any = true
		for _, npcID in ipairs(npcIDs) do
			if not seen[npcID] then
				seen[npcID] = true
				local npc = ns.Questie.NPC(npcID)
				if npc and npc.map and npc.x and npc.y then
					stops[#stops + 1] = { map = npc.map, x = npc.x, y = npc.y, title = npc.name, kind = "quest" }
				end
			end
		end
	end
	local context = ModelContext()
	for _, commission in ipairs(commissions) do
		if IsOpen(context, commission.questID) then
			AddStops(commission.npcIDs)
		end
	end
	local pickups = ns.Questie.Pickups(RefreshWhenScanned)
	for _, pickup in ipairs(pickups or {}) do
		if IsOpen(context, pickup.questID) then
			AddStops(pickup.giverIDs)
		end
	end
	if not any then
		if not pickups then
			return false, "scanning"
		end
		return false, #commissions > 0 and "exalted" or "none"
	end
	if #stops == 0 then
		return false, "unplaced"
	end
	if not ns.ShortestPath.Installed() then
		return false, "shortestPath"
	end
	if not ns.ShortestPath.Navigate("CommissionsForever", stops) then
		return false, "declined"
	end
	return true
end

local started = false
function ns.Start()
	if started then
		return
	end
	started = true
	-- The slash command goes in first, so a startup error below still leaves /commissions answering.
	_G.SLASH_COMMISSIONSFOREVER1 = "/commissions"
	SlashCmdList.COMMISSIONSFOREVER = function(message)
		local command = (message or ""):lower():match("^%s*(.-)%s*$")
		if ns.core.Report.Command(command) then
			return
		end
		ns.Toggle()
	end
	CommissionsForeverDB = type(CommissionsForeverDB) == "table" and CommissionsForeverDB or {}
	ns.core.Attach(CommissionsForeverDB)
	if ns.StartStats then
		ns.StartStats()
	end
	ns.Refresh(true)
end

addon:RegisterEvent("PLAYER_LOGIN")
addon:RegisterEvent("BAG_UPDATE_DELAYED")
addon:RegisterEvent("QUEST_LOG_UPDATE")
addon:RegisterEvent("ADDON_LOADED")
addon:RegisterEvent("GET_ITEM_INFO_RECEIVED")
addon:SetScript("OnEvent", function(_, event, arg)
	if event == "PLAYER_LOGIN" then
		ns.Start()
	elseif event == "QUEST_LOG_UPDATE" then
		ns.Refresh(true)
	elseif event == "ADDON_LOADED" then
		-- QuestieDB loading after the login scan (late, or replaced) has no quest or bag event of its own, so the rows
		-- it would change are read once it can answer.
		if ns.Refreshed and ns.Questie.Available() then
			local generation = ns.Questie.Generation and ns.Questie.Generation()
			if not objectivesScanned or generation ~= scannedGeneration then
				ns.Refresh(true)
			end
		end
	elseif event == "GET_ITEM_INFO_RECEIVED" then
		if ns.Refreshed and ns.AwaitingName(arg) then
			ns.Refresh(true)
		end
	else
		ns.Refresh()
	end
end)

_G.CommissionsForever_OnAddonCompartmentClick = function()
	ns.Toggle()
end

return addonName
