local _, ns = ...

if ns.broken then
	return
end

local Model = {}
ns.Model = Model

-- The window's have-versus-need rows as fresh rows: a caller may keep or change them, and the internal turnIn table
-- never leaves the addon.
---@param rows {turnIn: table, category: string, itemID: integer, count: integer, need: integer?, questID: integer?,
---pickup: boolean?, reputation: table[]?}[]
---@return {category: string, itemID: integer, have: integer, need: integer?, questID: integer?, pickup: boolean?,
---reputation: table[]?}[]
function Model.Materials(rows)
	local materials = {}
	for index, row in ipairs(rows) do
		local reputation
		if row.reputation and #row.reputation > 0 then
			reputation = {}
			for position, entry in ipairs(row.reputation) do
				reputation[position] = {
					factionID = entry.factionID,
					amount = entry.amount,
					name = entry.name,
					toNext = entry.toNext,
				}
			end
		end
		materials[index] = {
			category = row.category,
			itemID = row.itemID,
			have = row.count,
			need = row.need,
			questID = row.questID,
			pickup = row.pickup,
			reputation = reputation,
		}
	end
	return materials
end

-- What the window and route read about reputation and pickups, each answered by QuestieDB or the client. Without it a
-- row carries no reputation and nothing is hidden.
---@class CommissionsModelContext
---@field pickups CommissionsPickup[]? repeatable commissions the player could pick up
---@field rewards fun(questID: integer): {factionID: integer, amount: integer}[]
---@field standing fun(factionID: integer): CommissionsStanding?
---@field factionID fun(name: string): integer?

-- The reputation a quest still gives: its rewards to factions below Exalted, each with the client's standing. A quest
-- whose every rewarded faction is Exalted gives nothing, so it has no entry and `open` is false; one with no known
-- reward stays, since nothing says it gives none.
---@param context CommissionsModelContext
---@param questID integer
---@return {factionID: integer, amount: integer, name: string?, toNext: integer?, nextLabel: string?}[] reputation
---@return boolean open
function Model.QuestReputation(context, questID)
	local rewards = context.rewards(questID)
	local list = {}
	for _, reward in ipairs(rewards) do
		local standing = context.standing(reward.factionID)
		if not (standing and standing.exalted) then
			list[#list + 1] = {
				factionID = reward.factionID,
				amount = reward.amount,
				name = standing and standing.name,
				toNext = standing and standing.toNext,
				nextLabel = standing and standing.nextLabel,
			}
		end
	end
	return list, #rewards == 0 or #list > 0
end

-- Whether every faction of a category that this character can earn is Exalted, so a bag-only row of its items has
-- nothing to hand in for. A faction whose standing the client does not report is one this character cannot earn (the
-- opposing side's), so it does not count either way.
---@param context CommissionsModelContext
---@param turnIn table
---@return boolean
local function CategoryExalted(context, turnIn)
	local any = false
	for _, name in ipairs(turnIn.reputationFactions or {}) do
		local factionID = context.factionID(name)
		local standing = factionID and context.standing(factionID)
		if standing then
			if not standing.exalted then
				return false
			end
			any = true
		end
	end
	return any
end

---@param getCount fun(itemID: integer): integer
---@param objectives table[] the active quest item objectives (ns.Questie.ActiveObjectives)
---@param context CommissionsModelContext?
---@return {turnIn: table, category: string, itemID: integer, count: integer, need: integer?, questID: integer?,
---pickup: boolean?, giverIDs: integer[]?, reputation: table[]?}[]
function Model.Inventory(getCount, objectives, context)
	local rows, active, offered = {}, {}, {}
	for _, objective in ipairs(objectives) do
		-- QuestieDB's classifier owns the answer: a quest's own ID decides whether it is a commission, never its title.
		local category = ns.Questie.CommissionCategory(objective.questID)
		if category then
			local reputation, open = {}, true
			if context then
				reputation, open = Model.QuestReputation(context, objective.questID)
			end
			if open then
				active[objective.itemID] = true
				rows[#rows + 1] = {
					-- The quest's own name stands in the window's turn-in column; its category is what it counts as.
					turnIn = { key = "active:" .. objective.questID, faction = objective.questName },
					category = category,
					itemID = objective.itemID,
					count = getCount(objective.itemID) or 0,
					need = objective.required,
					questID = objective.questID,
					reputation = reputation,
				}
			end
		end
	end
	-- A commission not yet in the log lists its items too, with no required count: only the log says how many it asks.
	for _, pickup in ipairs(context and context.pickups or {}) do
		local reputation, open = Model.QuestReputation(assert(context), pickup.questID)
		if open then
			for _, itemID in ipairs(pickup.itemIDs) do
				offered[itemID] = true
				rows[#rows + 1] = {
					turnIn = { key = "pickup:" .. pickup.questID, faction = pickup.name },
					category = pickup.category,
					itemID = itemID,
					count = getCount(itemID) or 0,
					questID = pickup.questID,
					pickup = true,
					giverIDs = pickup.giverIDs,
					reputation = reputation,
				}
			end
		end
	end
	-- An item an active or offered commission asks for shows on its own Have / Need row, not twice.
	for _, turnIn in ipairs(ns.TurnIns) do
		if not (context and CategoryExalted(context, turnIn)) then
			for _, itemID in ipairs(turnIn.items) do
				local count = not (active[itemID] or offered[itemID]) and getCount(itemID) or 0
				if count > 0 then
					rows[#rows + 1] = { turnIn = turnIn, category = turnIn.key, itemID = itemID, count = count }
				end
			end
		end
	end
	table.sort(rows, function(a, b)
		if a.pickup ~= b.pickup then
			return not a.pickup
		end
		if a.turnIn.key == b.turnIn.key then
			return a.itemID < b.itemID
		end
		return a.turnIn.key < b.turnIn.key
	end)
	return rows
end

return Model
