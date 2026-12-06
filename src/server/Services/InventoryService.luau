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

local SLOT_FOR = { Weapon = "Weapon", Bow = "Bow" }

function InventoryService:Equip(player, itemId, slot)
	local profile = DataService:Get(player)
	if not profile then
		return
	end
	if itemId == nil then
		-- unequip a slot
		if type(slot) == "string" and profile.equipped[slot] ~= nil then
			profile.equipped[slot] = nil
		else
			return
		end
	else
		local item = Items[itemId]
		if not item or self:Count(player, itemId) < 1 then
			return
		end
		local target = SLOT_FOR[item.Kind] or (item.Kind == "Armor" and item.Slot)
		if not target then
			return
		end
		profile.equipped[target] = itemId
	end
	DataService:MarkDirty(player)
	local CharacterService = require(script.Parent.CharacterService)
	CharacterService:UpdateWeaponVisual(player)
	CharacterService:Refresh(player)
end

function InventoryService:UseItem(player, itemId)
	local profile = DataService:Get(player)
	local item = Items[itemId]
	if not profile or not item or item.Kind ~= "Food" then
		return false
	end
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	local CharacterService = require(script.Parent.CharacterService)
	local state = CharacterService:Get(player)
	if state and os.clock() < (state.eatReadyAt or 0) then
		return false
	end
	if not self:Remove(player, itemId, 1) then
		return false
	end
	if state then
		state.eatReadyAt = os.clock() + 1.2
	end
	hum.Health = math.min(hum.MaxHealth, hum.Health + (item.Heal or 0))
	if item.Buff then
		CharacterService:AddBuff(player, item.Buff.Stat, item.Buff.Amount, item.Buff.Duration)
	end
	Remotes.get("Notify"):FireClient(player, { Kind = "Item", Text = "Ate " .. item.Name })
	return true
end

-- Eat the smallest food that heals most of the missing health (quick-eat key).
function InventoryService:QuickEat(player)
	local profile = DataService:Get(player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not profile or not hum then
		return
	end
	local missing = hum.MaxHealth - hum.Health
	local best, bestHeal
	for id, n in profile.inventory do
		local item = Items[id]
		if n > 0 and item and item.Kind == "Food" then
			local heal = item.Heal or 0
			local score = math.abs(heal - missing)
			if not bestHeal or score < bestHeal then
				best, bestHeal = id, score
			end
		end
	end
	if best then
		self:UseItem(player, best)
	else
		Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = "No food. Cook some at a cookfire." })
	end
end

function InventoryService:Start()
	Remotes.get("Equip").OnServerEvent:Connect(function(player, itemId, slot)
		if itemId ~= nil and type(itemId) ~= "string" then
			return
		end
		self:Equip(player, itemId, slot)
	end)
	Remotes.get("UseItem").OnServerEvent:Connect(function(player, itemId)
		if itemId == "__quick" then
			self:QuickEat(player)
		elseif type(itemId) == "string" then
			self:UseItem(player, itemId)
		end
	end)
end

return InventoryService
