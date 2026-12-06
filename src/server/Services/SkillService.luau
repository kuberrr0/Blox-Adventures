--!nonstrict
-- Emberglass skill tree: unlock nodes, respec.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Skills = require(Shared.Config.Skills)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local CharacterService = require(script.Parent.CharacterService)

local SkillService = {}

function SkillService:Unlock(player, nodeId)
	local profile = DataService:Get(player)
	local node = Skills.Nodes[nodeId]
	if not profile or not node or profile.skills[nodeId] then
		return false, "Can't learn that."
	end
	for _, req in node.Requires do
		if not profile.skills[req] then
			return false, "Learn " .. Skills.Nodes[req].Name .. " first."
		end
	end
	if not InventoryService:Remove(player, "Emberglass", node.Cost) then
		return false, "Not enough Emberglass."
	end
	profile.skills[nodeId] = true
	DataService:MarkDirty(player)
	CharacterService:Refresh(player)
	Remotes.get("Notify"):FireClient(player, { Kind = "Unlock", Text = "Learned " .. node.Name })
	return true
end

function SkillService:Respec(player)
	local profile = DataService:Get(player)
	if not profile or next(profile.skills) == nil then
		return false, "Nothing to reset."
	end
	if CharacterService:InCombat(player) then
		return false, "Not during combat."
	end
	if not InventoryService:Pay(player, Skills.RespecCost) then
		return false, "Respec costs " .. Skills.RespecCost.Coins .. " coins."
	end
	local refund = 0
	for nodeId in profile.skills do
		local node = Skills.Nodes[nodeId]
		refund += node and node.Cost or 0
	end
	profile.skills = {}
	profile.inventory.Emberglass = (profile.inventory.Emberglass or 0) + refund
	DataService:MarkDirty(player)
	CharacterService:Refresh(player)
	Remotes.get("Notify"):FireClient(player, { Kind = "Unlock", Text = "Skills reset. " .. refund .. " Emberglass returned." })
	return true
end

function SkillService:Start()
	Remotes.get("UnlockSkill").OnServerEvent:Connect(function(player, nodeId)
		local ok, msg = self:Unlock(player, nodeId)
		if not ok and msg then
			Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = msg })
		end
	end)
	Remotes.get("Respec").OnServerEvent:Connect(function(player)
		local ok, msg = self:Respec(player)
		if not ok and msg then
			Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = msg })
		end
	end)
end

return SkillService
