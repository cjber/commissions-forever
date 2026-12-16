local _, ns = ...

if ns.broken then
	return
end

local Reputation = {}
ns.Reputation = Reputation

-- The client's highest reaction (MAX_REPUTATION_REACTION, 8 = Exalted): a hand-in past it gives nothing.
local EXALTED = 8

---@class CommissionsStanding
---@field name string? the faction's name
---@field exalted boolean
---@field toNext integer reputation left to the next standing, 0 at Exalted
---@field nextLabel string? the next standing's name
---@field value integer the character's total reputation with the faction

-- The character's standing with one faction, read from the client's own faction data. nil when the client has no answer
-- for the faction: nothing here guesses a standing.
---@param factionID integer
---@return CommissionsStanding?
function Reputation.Standing(factionID)
	local get = C_Reputation and C_Reputation.GetFactionDataByID
	if type(get) ~= "function" then
		return nil
	end
	local ok, data = pcall(get, factionID)
	if not (ok and type(data) == "table" and type(data.reaction) == "number") then
		return nil
	end
	local exalted = data.reaction >= EXALTED
	local standing = tonumber(data.currentStanding) or 0
	return {
		name = data.name,
		exalted = exalted,
		toNext = exalted and 0 or math.max(0, (tonumber(data.nextReactionThreshold) or standing) - standing),
		nextLabel = not exalted and _G["FACTION_STANDING_LABEL" .. (data.reaction + 1)] or nil,
		value = standing,
	}
end

return Reputation
