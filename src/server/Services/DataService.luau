--!nonstrict
-- Player profiles with DataStore saving and a simple session lock.
-- If DataStores are unavailable (Studio without API access) profiles live in memory only.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local EventBus = require(script.Parent.EventBus)

local STORE_NAME = "Lanternfall_Profiles_v1"
local AUTOSAVE = 60
local LOCK_STALE = 150

local TEMPLATE = {
	version = 1,
	inventory = { RustySword = 1, LeatherVest = 1, Ration = 3, Coins = 10 },
	equipped = { Weapon = "RustySword", Chest = "LeatherVest" },
	tiers = {},
	skills = {},
	shards = {},
	litPosts = { Camp = true },
	mounts = {},
	activeMount = "",
	camp = { stations = {}, recruits = {}, jobs = {} },
	quests = { active = {}, completed = {} },
	bounty = 0,
	weakenUntil = 0,
	unlocks = {},
	stats = { kills = 0, deaths = 0 },
	settings = {},
}

local DataService = {}
DataService.Profiles = {} -- [Player] = profile data table
DataService.Template = TEMPLATE

local store
local jobId = game.JobId ~= "" and game.JobId or HttpService:GenerateGUID(false)
local useMemory = false
local syncQueued = {}

local function key(player)
	return "p_" .. player.UserId
end

function DataService:Init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		useMemory = true
		warn("[DataService] DataStores unavailable, using memory profiles:", result)
	end
end

local function loadProfile(player)
	if useMemory then
		return Util.deepCopy(TEMPLATE)
	end
	for attempt = 1, 5 do
		local data
		local ok, err = pcall(function()
			store:UpdateAsync(key(player), function(old)
				old = old or {}
				local lock = old.__lock
				if lock and lock.job ~= jobId and os.time() - (lock.time or 0) < LOCK_STALE and attempt < 5 then
					data = nil
					return nil -- someone else still holds it; don't write
				end
				old.__lock = { job = jobId, time = os.time() }
				old.data = old.data or Util.deepCopy(TEMPLATE)
				data = old.data
				return old
			end)
		end)
		if ok and data then
			return Util.reconcile(data, TEMPLATE)
		end
		if not ok then
			warn("[DataService] load failed", err)
			local msg = tostring(err)
			if string.find(msg, "API Services") or string.find(msg, "403") or string.find(msg, "publish") then
				useMemory = true
				return Util.deepCopy(TEMPLATE)
			end
		end
		task.wait(3)
	end
	return nil
end

local function saveProfile(player, release)
	local profile = DataService.Profiles[player]
	if not profile or useMemory then
		return
	end
	local ok, err = pcall(function()
		store:UpdateAsync(key(player), function(old)
			old = old or {}
			if old.__lock and old.__lock.job ~= jobId then
				return nil -- lost the lock; never overwrite another server
			end
			old.data = profile
			old.__lock = (not release) and { job = jobId, time = os.time() } or nil
			return old
		end)
	end)
	if not ok then
		warn("[DataService] save failed for", player.Name, err)
	end
end

function DataService:Get(player)
	return self.Profiles[player]
end

-- Wait for a profile to load (or the player to leave).
function DataService:WaitFor(player)
	while player.Parent and not self.Profiles[player] do
		task.wait(0.2)
	end
	return self.Profiles[player]
end

-- Queue a sync of the profile to its owner (debounced).
function DataService:MarkDirty(player)
	if syncQueued[player] then
		return
	end
	syncQueued[player] = true
	task.delay(0.15, function()
		syncQueued[player] = nil
		local profile = self.Profiles[player]
		if profile and player.Parent then
			Remotes.get("ProfileSync"):FireClient(player, profile)
			EventBus.ProfileChanged:Fire(player)
		end
	end)
end

local function onPlayerAdded(player)
	local profile = loadProfile(player)
	if not profile then
		player:Kick("Your save is busy in another server. Please rejoin in a minute.")
		return
	end
	if not player.Parent then
		return
	end
	DataService.Profiles[player] = profile
	EventBus.ProfileLoaded:Fire(player, profile)
	DataService:MarkDirty(player)
end

function DataService:Start()
	Remotes.get("GetProfile").OnServerInvoke = function(player)
		return self:WaitFor(player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		saveProfile(player, true)
		self.Profiles[player] = nil
	end)
	game:BindToClose(function()
		if RunService:IsStudio() and useMemory then
			return
		end
		local threads = 0
		for player in self.Profiles do
			threads += 1
			task.spawn(function()
				saveProfile(player, true)
				threads -= 1
			end)
		end
		local t = os.clock()
		while threads > 0 and os.clock() - t < 25 do
			task.wait(0.1)
		end
	end)
	while true do
		task.wait(AUTOSAVE)
		for player in self.Profiles do
			task.spawn(saveProfile, player, false)
		end
	end
end

return DataService
