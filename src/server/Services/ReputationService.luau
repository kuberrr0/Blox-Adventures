--!nonstrict
-- Crime and bounties: hurting villagers or guards adds a bounty; guards attack wanted players.
-- Pay it off at a town Bounty Board, or lose a share of your coins if you die while wanted.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local EventBus = require(script.Parent.EventBus)

local ReputationService = {}

local FINES = { Assault = 40, Murder = 200 }
local lastAssault = {} -- [player][model] = true, so one fight = one assault fine

local function setBounty(player, amount)
	local profile = DataService:Get(player)
	if not profile then
		return
	end
	profile.bounty = math.max(0, math.floor(amount))
	player:SetAttribute("Bounty", profile.bounty)
	DataService:MarkDirty(player)
end

function ReputationService:Crime(player, kind, model)
	local profile = DataService:Get(player)
	if not profile then
		return
	end
	lastAssault[player] = lastAssault[player] or {}
	if kind == "Assault" then
		if lastAssault[player][model] then
			return
		end
		lastAssault[player][model] = true
	end
	setBounty(player, profile.bounty + (FINES[kind] or 40))
	Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = string.format("Crime: %s. Bounty is now %d coins. Guards will attack you.", kind, profile.bounty) })
end

function ReputationService:Pay(player)
	local profile = DataService:Get(player)
	if not profile or profile.bounty <= 0 then
		Remotes.get("Notify"):FireClient(player, { Kind = "Item", Text = "You're not wanted. Nothing to pay." })
		return
	end
	if InventoryService:Remove(player, "Coins", profile.bounty) then
		Remotes.get("Notify"):FireClient(player, { Kind = "Unlock", Text = "Bounty paid. The guards stand down." })
		setBounty(player, 0)
		lastAssault[player] = {}
		self:_calmGuards(player)
	else
		Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = string.format("You need %d coins to pay your bounty.", profile.bounty) })
	end
end

function ReputationService:_calmGuards(player)
	local EnemyService = require(script.Parent.EnemyService)
	for _, e in EnemyService.ByModel do
		if (e.cfg.Guard or e.cfg.Civilian) and e.provokedBy then
			e.provokedBy[player] = nil
			if e.target == player then
				e.target = nil
			end
		end
	end
end

function ReputationService:Start()
	EventBus.CrimeCommitted:Connect(function(player, kind, model)
		self:Crime(player, kind, model)
	end)
	for _, board in CollectionService:GetTagged("BountyBoard") do
		local p = Instance.new("ProximityPrompt")
		p.ActionText = "Pay bounty"
		p.ObjectText = "Bounty Board"
		p.MaxActivationDistance = 10
		p.RequiresLineOfSight = false
		p.Parent = board
		p.Triggered:Connect(function(player)
			self:Pay(player)
		end)
	end
	local function hook(player)
		local profile = DataService:WaitFor(player)
		if not profile then
			return
		end
		player:SetAttribute("Bounty", profile.bounty)
		local function onChar(character)
			local hum = character:WaitForChild("Humanoid", 10)
			if not hum then
				return
			end
			hum.Died:Connect(function()
				local prof = DataService:Get(player)
				if prof and prof.bounty > 0 then
					local coins = prof.inventory.Coins or 0
					local fine = math.floor(coins * 0.3)
					if fine > 0 then
						InventoryService:Remove(player, "Coins", fine)
					end
					setBounty(player, 0)
					lastAssault[player] = {}
					self:_calmGuards(player)
					Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = string.format("The guards took %d coins as your fine. Bounty cleared.", fine) })
				end
			end)
		end
		player.CharacterAdded:Connect(onChar)
		if player.Character then
			onChar(player.Character)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		task.spawn(hook, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		lastAssault[p] = nil
	end)
end

return ReputationService
