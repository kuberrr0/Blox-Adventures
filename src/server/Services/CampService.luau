--!nonstrict
-- Lantern Camp: build stations, keep recruits, send them on timed jobs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local Camp = require(Shared.Config.Camp)
local Regions = require(Shared.Config.Regions)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local EventBus = require(script.Parent.EventBus)

local CampService = {}

local CAMP_RANGE = 50

local function notify(player, text, kind)
	Remotes.get("Notify"):FireClient(player, { Kind = kind or "Warn", Text = text })
end

function CampService:AtCamp(player)
	local root = Util.getRoot(player.Character)
	return root ~= nil and (root.Position - Regions.Markers.CampPlot).Magnitude <= CAMP_RANGE
end

function CampService:Build(player, stationId)
	local profile = DataService:Get(player)
	local def = Camp.Stations[stationId]
	if not profile or not def then
		return
	end
	if profile.camp.stations[stationId] then
		return notify(player, def.Name .. " is already built.")
	end
	if not self:AtCamp(player) then
		return notify(player, "Go to Lantern Camp to build.")
	end
	if not InventoryService:Pay(player, def.Cost) then
		return notify(player, "Missing materials for " .. def.Name .. ".")
	end
	profile.camp.stations[stationId] = true
	DataService:MarkDirty(player)
	EventBus.StationBuilt:Fire(player, stationId)
	notify(player, "Built " .. def.Name .. (stationId == "Stable" and ". The War-Boar is yours!" or ""), "Unlock")
end

function CampService:AddRecruit(player, recruitId)
	local profile = DataService:Get(player)
	if not profile or not Camp.Recruits[recruitId] or profile.camp.recruits[recruitId] then
		return
	end
	profile.camp.recruits[recruitId] = true
	DataService:MarkDirty(player)
	local r = Camp.Recruits[recruitId]
	notify(player, string.format("%s the %s joined Lantern Camp. %s", r.Name, r.Role, r.Perk), "Unlock")
end

local function busy(profile, recruitId)
	for _, job in profile.camp.jobs do
		if job.recruit == recruitId then
			return true
		end
	end
	return false
end

function CampService:SendJob(player, jobId, recruitId)
	local profile = DataService:Get(player)
	local def = Camp.Jobs[jobId]
	if not profile or not def then
		return
	end
	if not profile.camp.stations.CommandTable then
		return notify(player, "Build the Command Table first.")
	end
	if not profile.camp.recruits[recruitId] then
		return notify(player, "That recruit hasn't joined yet.")
	end
	if busy(profile, recruitId) then
		return notify(player, Camp.Recruits[recruitId].Name .. " is already on a job.")
	end
	local duration = def.Duration
	if profile.camp.recruits.Wren then
		duration *= 0.75
	end
	table.insert(profile.camp.jobs, { job = jobId, recruit = recruitId, endsAt = os.time() + math.floor(duration) })
	DataService:MarkDirty(player)
	notify(player, string.format("%s left for: %s", Camp.Recruits[recruitId].Name, def.Name), "Item")
end

function CampService:Claim(player, index)
	local profile = DataService:Get(player)
	index = tonumber(index)
	local job = profile and index and profile.camp.jobs[index]
	if not job then
		return
	end
	if os.time() < job.endsAt then
		return notify(player, "That job isn't finished yet.")
	end
	table.remove(profile.camp.jobs, index)
	local def = Camp.Jobs[job.job]
	for itemId, n in def.Rewards do
		local amount = n
		if itemId == "Hide" and job.job == "Hunting" and profile.camp.recruits.Hale then
			amount *= 2
		end
		if itemId == "Coins" and profile.camp.recruits.Isolde then
			amount = math.floor(amount * 1.5)
		end
		InventoryService:Add(player, itemId, amount, "job")
	end
	if def.Weaken then
		profile.weakenUntil = os.time() + Camp.WeakenDuration
		notify(player, "The Red Pike are weakened for 30 minutes (-25% health).", "Unlock")
	end
	DataService:MarkDirty(player)
end

function CampService:Start()
	Remotes.get("BuildStation").OnServerEvent:Connect(function(player, stationId)
		if type(stationId) == "string" then
			self:Build(player, stationId)
		end
	end)
	Remotes.get("SendJob").OnServerEvent:Connect(function(player, jobId, recruitId)
		if type(jobId) == "string" and type(recruitId) == "string" then
			self:SendJob(player, jobId, recruitId)
		end
	end)
	Remotes.get("ClaimJob").OnServerEvent:Connect(function(player, index)
		self:Claim(player, index)
	end)
	Remotes.get("GetCampState").OnServerInvoke = function(player)
		local profile = DataService:WaitFor(player)
		return profile and profile.camp, os.time()
	end
end

return CampService
