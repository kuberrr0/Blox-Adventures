--!nonstrict
-- Gather nodes (wood, ore, herbs, crystals) and one-time Emberglass shards.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Items = require(Shared.Config.Items)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)

local GatherService = {}

local VERBS = { Wood = "Chop", IronOre = "Mine", SaltIron = "Mine", FrostCrystal = "Harvest", Herb = "Pick", Emberglass = "Take" }

local function setup(node)
	if not node:IsA("BasePart") then
		return
	end
	local item = node:GetAttribute("Item")
	if not item or not Items[item] then
		return
	end
	local shardId = node:GetAttribute("ShardId")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GatherPrompt"
	prompt.ActionText = VERBS[item] or "Gather"
	prompt.ObjectText = Items[item].Name
	prompt.HoldDuration = shardId and 0.4 or 0.8
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = node
	local originalTransparency = node.Transparency
	local depleted = false
	prompt.Triggered:Connect(function(player)
		local profile = DataService:Get(player)
		if not profile then
			return
		end
		if shardId then
			if profile.shards[shardId] then
				Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = "You already took this shard." })
				return
			end
			profile.shards[shardId] = true
			InventoryService:Add(player, "Emberglass", node:GetAttribute("Amount") or 1, "gather")
			return
		end
		if depleted then
			return
		end
		depleted = true
		InventoryService:Add(player, item, node:GetAttribute("Amount") or 1, "gather")
		prompt.Enabled = false
		-- nodes with a 3D model are invisible placeholders: the model fades via the Depleted attribute
		node:SetAttribute("Depleted", true)
		if not node:GetAttribute("HasVisual") then
			node.Transparency = 0.85
		end
		node.CanCollide = false
		task.delay(node:GetAttribute("Respawn") or 45, function()
			depleted = false
			prompt.Enabled = true
			node:SetAttribute("Depleted", false)
			if not node:GetAttribute("HasVisual") then
				node.Transparency = originalTransparency
			end
			node.CanCollide = true
		end)
	end)
end

function GatherService:Start()
	for _, n in CollectionService:GetTagged("GatherNode") do
		setup(n)
	end
	CollectionService:GetInstanceAddedSignal("GatherNode"):Connect(setup)
end

return GatherService
