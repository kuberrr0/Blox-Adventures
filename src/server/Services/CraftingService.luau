--!nonstrict
-- Forge (craft + upgrade gear) and cookfire (food). Requires standing near the right station:
-- the village forge/cookfire in Millbrook, or your own built station at Lantern Camp.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Items = require(Shared.Config.Items)
local Recipes = require(Shared.Config.Recipes)
local Regions = require(Shared.Config.Regions)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local EventBus = require(script.Parent.EventBus)

local CraftingService = {}

local STATION_RANGE = 18
local CAMP_RANGE = 45

function CraftingService:NearStation(player, station)
	local root = Util.getRoot(player.Character)
	if not root then
		return false
	end
	for _, part in CollectionService:GetTagged("CraftStation") do
		if part:GetAttribute("Station") == station and (part.Position - root.Position).Magnitude <= STATION_RANGE then
			return true
		end
	end
	local profile = DataService:Get(player)
	if profile and profile.camp.stations[station] then
		local plot = Regions.Markers.CampPlot
		return (plot - root.Position).Magnitude <= CAMP_RANGE
	end
	return false
end

local function adjustedCost(profile, cost)
	local out = {}
	local smith = profile.camp.recruits.Bram
	for id, n in cost do
		if smith and (id == "IronOre" or id == "SaltIron") then
			out[id] = math.ceil(n * 0.75)
		else
			out[id] = n
		end
	end
	return out
end

function CraftingService:UpgradeCost(profile, itemId)
	local item = Items[itemId]
	if not item then
		return nil
	end
	local kind = (item.Kind == "Weapon" or item.Kind == "Bow") and "Weapon" or (item.Kind == "Armor" and "Armor" or nil)
	if not kind then
		return nil
	end
	local tier = profile.tiers[itemId] or 1
	if tier >= Items.MaxTier then
		return nil
	end
	local cost = Recipes.Upgrade[kind][tier]
	return cost and adjustedCost(profile, cost) or nil
end

local function warn(player, text)
	Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = text })
end

function CraftingService:Forge(player, itemId)
	local profile = DataService:Get(player)
	local recipe = Recipes.Forge[itemId]
	if not profile or not recipe then
		return
	end
	if not self:NearStation(player, "Forge") then
		return warn(player, "You need to be at a forge.")
	end
	local item = Items[itemId]
	if item.Kind ~= "Key" and (profile.inventory[itemId] or 0) > 0 then
		return warn(player, "You already own " .. item.Name .. ".")
	end
	if not InventoryService:Pay(player, adjustedCost(profile, recipe)) then
		return warn(player, "Missing materials.")
	end
	InventoryService:Add(player, itemId, 1, "craft")
	EventBus.Crafted:Fire(player, itemId)
end

function CraftingService:Upgrade(player, itemId)
	local profile = DataService:Get(player)
	if not profile or (profile.inventory[itemId] or 0) < 1 then
		return
	end
	if not self:NearStation(player, "Forge") then
		return warn(player, "You need to be at a forge.")
	end
	local cost = self:UpgradeCost(profile, itemId)
	if not cost then
		return warn(player, "Already at max tier.")
	end
	if not InventoryService:Pay(player, cost) then
		return warn(player, "Missing materials.")
	end
	profile.tiers[itemId] = (profile.tiers[itemId] or 1) + 1
	DataService:MarkDirty(player)
	require(script.Parent.CharacterService):Refresh(player)
	Remotes.get("Notify"):FireClient(player, { Kind = "Unlock", Text = string.format("%s upgraded to tier %d", Items[itemId].Name, profile.tiers[itemId]) })
	EventBus.Crafted:Fire(player, itemId)
end

function CraftingService:Cook(player, itemId, count)
	local profile = DataService:Get(player)
	local recipe = Recipes.Cook[itemId]
	if not profile or not recipe then
		return
	end
	if not self:NearStation(player, "Cookfire") then
		return warn(player, "You need to be at a cookfire.")
	end
	count = math.clamp(tonumber(count) or 1, 1, 10)
	local made = 0
	for _ = 1, count do
		if not InventoryService:Pay(player, recipe) then
			break
		end
		made += 1
	end
	if made == 0 then
		return warn(player, "Missing ingredients.")
	end
	local bonus = profile.camp.recruits.Odette and made or 0 -- Odette: one extra portion each time
	InventoryService:Add(player, itemId, made + bonus, "craft")
	EventBus.Crafted:Fire(player, itemId)
end

function CraftingService:Start()
	Remotes.get("Craft").OnServerEvent:Connect(function(player, mode, itemId)
		if type(itemId) ~= "string" then
			return
		end
		if mode == "Forge" then
			self:Forge(player, itemId)
		elseif mode == "Upgrade" then
			self:Upgrade(player, itemId)
		end
	end)
	Remotes.get("Cook").OnServerEvent:Connect(function(player, itemId, count)
		if type(itemId) == "string" then
			self:Cook(player, itemId, count)
		end
	end)
end

return CraftingService
