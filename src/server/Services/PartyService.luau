--!nonstrict
-- Co-op parties (up to 4). Party members near a kill share quest credit for it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local EventBus = require(script.Parent.EventBus)

local PartyService = {}

local MAX = 4
local SHARE_RANGE = 150
local partyOf = {} -- [player] = party { members = { players } }
local invites = {} -- [target] = { [from] = os.clock() }

local function sync(party)
	local names = {}
	for _, m in party.members do
		table.insert(names, m.UserId)
	end
	for _, m in party.members do
		m:SetAttribute("PartyIds", table.concat(names, ","))
	end
end

function PartyService:Leave(player)
	local party = partyOf[player]
	if not party then
		return
	end
	partyOf[player] = nil
	local i = table.find(party.members, player)
	if i then
		table.remove(party.members, i)
	end
	if player.Parent then
		player:SetAttribute("PartyIds", nil)
	end
	if #party.members == 1 then
		local last = party.members[1]
		partyOf[last] = nil
		last:SetAttribute("PartyIds", nil)
		Remotes.get("Notify"):FireClient(last, { Kind = "Item", Text = "Your party disbanded." })
	elseif #party.members > 1 then
		sync(party)
	end
end

function PartyService:Invite(from, target)
	if typeof(target) ~= "Instance" or not target:IsA("Player") or target == from or not target.Parent then
		return
	end
	local party = partyOf[from]
	if party and #party.members >= MAX then
		Remotes.get("Notify"):FireClient(from, { Kind = "Warn", Text = "Your party is full." })
		return
	end
	if partyOf[target] then
		Remotes.get("Notify"):FireClient(from, { Kind = "Warn", Text = target.DisplayName .. " is already in a party." })
		return
	end
	invites[target] = invites[target] or {}
	invites[target][from] = os.clock()
	Remotes.get("PartyInvite"):FireClient(target, { From = from })
	Remotes.get("Notify"):FireClient(from, { Kind = "Item", Text = "Invited " .. target.DisplayName })
end

function PartyService:Respond(target, from, accept)
	local pending = invites[target]
	if not pending or typeof(from) ~= "Instance" or not pending[from] or os.clock() - pending[from] > 60 then
		return
	end
	pending[from] = nil
	if not accept or not from.Parent then
		return
	end
	local party = partyOf[from]
	if not party then
		party = { members = { from } }
		partyOf[from] = party
	end
	if #party.members >= MAX then
		return
	end
	if partyOf[target] then
		self:Leave(target)
	end
	table.insert(party.members, target)
	partyOf[target] = party
	sync(party)
	for _, m in party.members do
		Remotes.get("Notify"):FireClient(m, { Kind = "Unlock", Text = target.DisplayName .. " joined the party." })
	end
end

function PartyService:Members(player)
	local party = partyOf[player]
	return party and party.members or { player }
end

function PartyService:Start()
	Remotes.get("PartyInvite").OnServerEvent:Connect(function(player, target)
		if target == "leave" then
			self:Leave(player)
		else
			self:Invite(player, target)
		end
	end)
	Remotes.get("PartyRespond").OnServerEvent:Connect(function(player, from, accept)
		self:Respond(player, from, accept == true)
	end)
	-- share kill credit with nearby party members who didn't hit the enemy themselves
	EventBus.EnemyKilled:Connect(function(player, enemyId, model, shared)
		if shared then
			return
		end
		local party = partyOf[player]
		if not party then
			return
		end
		local EnemyService = require(script.Parent.EnemyService)
		local e = model and EnemyService.ByModel[model]
		local pos = model and model:GetPivot().Position
		for _, m in party.members do
			if m ~= player and not (e and e.contributors[m]) then
				local root = Util.getRoot(m.Character)
				if root and pos and (root.Position - pos).Magnitude <= SHARE_RANGE then
					EventBus.EnemyKilled:Fire(m, enemyId, model, true)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		self:Leave(p)
		invites[p] = nil
	end)
end

return PartyService
