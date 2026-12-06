--!nonstrict
-- Inventory basics: add/remove/count items. Equipment, food and the shop live here too (Phase 3 expands it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Items = require(Shared.Config.Items)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local EventBus = require(script.Parent.EventBus)

local InventoryService = {}

function InventoryService:Count(player, itemId)
	local profile = DataService:Get(player)
	return profile and (profile.inventory[itemId] or 0) or 0
end

function InventoryService:Add(player, itemId, count, source)
	local profile = DataService:Get(player)
	if not profile or not Items[itemId] or count <= 0 then
		return false
	end
	profile.inventory[itemId] = (profile.inventory[itemId] or 0) + count
	DataService:MarkDirty(player)
	EventBus.ItemGained:Fire(player, itemId, count, source or "other")
	Remotes.get("Notify"):FireClient(player, { Kind = "Item", Text = string.format("+%d %s", count, Items[itemId].Name) })
	return true
end

function InventoryService:Remove(player, itemId, count)
	local profile = DataService:Get(player)
	if not profile or (profile.inventory[itemId] or 0) < count then
		return false
	end
	profile.inventory[itemId] -= count
	if profile.inventory[itemId] <= 0 then
		profile.inventory[itemId] = nil
	end
	DataService:MarkDirty(player)
	return true
end

-- cost = { ItemId = count, ... }
function InventoryService:Has(player, cost)
	for itemId, n in cost do
		if self:Count(player, itemId) < n then
			return false
		end
	end
	return true
end

function InventoryService:Pay(player, cost)
	if not self:Has(player, cost) then
		return false
	end
	for itemId, n in cost do
		self:Remove(player, itemId, n)
	end
	return true
end

return InventoryService
