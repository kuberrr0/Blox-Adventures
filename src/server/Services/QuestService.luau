--!nonstrict
-- Data-driven quests (Config/Quests). Listens to EventBus and advances objectives.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local Quests = require(Shared.Config.Quests)
local Regions = require(Shared.Config.Regions)
local Items = require(Shared.Config.Items)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local EventBus = require(script.Parent.EventBus)

local QuestService = {}

local function notify(player, data)
	Remotes.get("Notify"):FireClient(player, data)
end

local function target(obj)
	return obj.Count or 1
end

function QuestService:IsActive(player, qid)
	local profile = DataService:Get(player)
	return profile ~= nil and profile.quests.active[qid] ~= nil
end

function QuestService:IsDone(player, qid)
	local profile = DataService:Get(player)
	return profile ~= nil and profile.quests.completed[qid] == true
end

function QuestService:StartQuest(player, qid)
	local profile = DataService:Get(player)
	local q = Quests[qid]
	if not profile or not q or profile.quests.active[qid] or profile.quests.completed[qid] then
		return false
	end
	local progress = {}
	for i = 1, #q.Objectives do
		progress[i] = 0
	end
	profile.quests.active[qid] = { progress = progress }
	DataService:MarkDirty(player)
	notify(player, { Banner = q.Title, Text = q.Desc })
	-- objectives that may already be satisfied
	for i, obj in q.Objectives do
		if obj.Type == "Build" and profile.camp.stations[obj.Station] then
			self:_advance(player, qid, i, 1)
		elseif obj.Type == "Tame" and next(profile.mounts) ~= nil then
			self:_advance(player, qid, i, 1)
		end
	end
	return true
end

function QuestService:_advance(player, qid, index, amount)
	local profile = DataService:Get(player)
	local entry = profile and profile.quests.active[qid]
	if not entry then
		return
	end
	local q = Quests[qid]
	local obj = q.Objectives[index]
	local before = entry.progress[index] or 0
	if before >= target(obj) then
		return
	end
	entry.progress[index] = math.min(target(obj), before + amount)
	DataService:MarkDirty(player)
	if entry.progress[index] >= target(obj) then
		notify(player, { Kind = "Quest", Text = "✓ " .. obj.Text })
	elseif target(obj) > 1 then
		notify(player, { Kind = "Quest", Text = string.format("%s  %d/%d", obj.Text, entry.progress[index], target(obj)) })
	end
	for i, o in q.Objectives do
		if (entry.progress[i] or 0) < target(o) then
			return
		end
	end
	self:Complete(player, qid)
end

function QuestService:Complete(player, qid)
	local profile = DataService:Get(player)
	local q = Quests[qid]
	if not profile or not q or not profile.quests.active[qid] then
		return
	end
	profile.quests.active[qid] = nil
	profile.quests.completed[qid] = true
	local r = q.Rewards or {}
	if r.Coins then
		InventoryService:Add(player, "Coins", r.Coins, "quest")
	end
	if r.Emberglass then
		InventoryService:Add(player, "Emberglass", r.Emberglass, "quest")
	end
	for itemId, n in r.Items or {} do
		if Items[itemId] then
			InventoryService:Add(player, itemId, n, "quest")
		end
	end
	if r.Recruits then
		local CampService = require(script.Parent.CampService)
		for _, id in r.Recruits do
			CampService:AddRecruit(player, id)
		end
	end
	DataService:MarkDirty(player)
	notify(player, { Banner = "Quest complete", Text = q.Title })
	if q.Ending then
		task.delay(4, function()
			notify(player, { Banner = "The Lantern Company Endures", Text = "Sable Varr is fallen and the Rift grows quiet. Thanks for playing Lanternfall. Free roam continues." })
		end)
	end
	if q.Next then
		task.delay(q.Ending and 0 or 3, function()
			self:StartQuest(player, q.Next)
		end)
	end
end

-- Iterate active objectives of a type: fn(qid, index, obj)
function QuestService:_each(player, typeName, fn)
	local profile = DataService:Get(player)
	if not profile then
		return
	end
	for qid in table.clone(profile.quests.active) do
		local q = Quests[qid]
		if q then
			for i, obj in q.Objectives do
				if obj.Type == typeName then
					fn(qid, i, obj)
				end
			end
		end
	end
end

-- Which active quest wants the player to talk to this NPC? (used by NpcService for quest lines)
function QuestService:TalkQuestFor(player, npcId)
	local found
	self:_each(player, "Talk", function(qid, i, obj)
		local profile = DataService:Get(player)
		if obj.Npc == npcId and profile.quests.active[qid].progress[i] < 1 then
			found = qid
		end
	end)
	return found
end

function QuestService:Start()
	local function begin(player, profile)
		if not profile.quests.completed.MQ1_Ambush and not profile.quests.active.MQ1_Ambush then
			task.delay(4, function()
				notify(player, { Banner = "Lanternfall", Text = "The Lantern Company has been scattered by the Red Pike. Find your people, Captain." })
				task.wait(5)
				self:StartQuest(player, "MQ1_Ambush")
			end)
		end
	end
	EventBus.ProfileLoaded:Connect(begin)
	-- profiles that loaded before this service started (e.g. Studio play solo)
	for player, profile in DataService.Profiles do
		begin(player, profile)
	end
	EventBus.Talked:Connect(function(player, npcId)
		self:_each(player, "Talk", function(qid, i, obj)
			if obj.Npc == npcId then
				self:_advance(player, qid, i, 1)
			end
		end)
	end)
	EventBus.EnemyKilled:Connect(function(player, enemyId)
		self:_each(player, "Kill", function(qid, i, obj)
			if obj.Enemy == enemyId then
				self:_advance(player, qid, i, 1)
			end
		end)
	end)
	EventBus.ItemGained:Connect(function(player, itemId, count, source)
		if source ~= "gather" and source ~= "loot" and source ~= "fish" then
			return
		end
		self:_each(player, "Gather", function(qid, i, obj)
			if obj.Item == itemId then
				self:_advance(player, qid, i, count)
			end
		end)
	end)
	EventBus.StationBuilt:Connect(function(player, stationId)
		self:_each(player, "Build", function(qid, i, obj)
			if obj.Station == stationId then
				self:_advance(player, qid, i, 1)
			end
		end)
	end)
	EventBus.Tamed:Connect(function(player)
		self:_each(player, "Tame", function(qid, i)
			self:_advance(player, qid, i, 1)
		end)
	end)
	EventBus.MinigameWon:Connect(function(player, gameId)
		self:_each(player, "Minigame", function(qid, i, obj)
			if obj.Game == gameId then
				self:_advance(player, qid, i, 1)
			end
		end)
	end)
	EventBus.FishCaught:Connect(function(player)
		self:_each(player, "Fish", function(qid, i)
			self:_advance(player, qid, i, 1)
		end)
	end)
	EventBus.Crafted:Connect(function(player, itemId)
		self:_each(player, "Craft", function(qid, i, obj)
			if obj.Item == itemId then
				self:_advance(player, qid, i, 1)
			end
		end)
	end)
	Remotes.get("GetQuestLog").OnServerInvoke = function(player)
		local profile = DataService:WaitFor(player)
		return profile and profile.quests
	end

	-- Reach objectives
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			local root = Util.getRoot(player.Character)
			if root then
				self:_each(player, "Reach", function(qid, i, obj)
					local pos = Regions.Markers[obj.Marker]
					if pos and Util.flatDistance(root.Position, pos) <= (obj.Radius or 30) then
						self:_advance(player, qid, i, 1)
					end
				end)
			end
		end
	end
end

return QuestService
