--!nonstrict
-- Arm wrestling (button mashing vs. an NPC) and fishing (wait for the bite, then reel).
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local EventBus = require(script.Parent.EventBus)

local MinigameService = {}
local active = {} -- [player] = session

local ARM_TIME = 10
local ARM_BET = 10
local MAX_TAPS_PER_SEC = 14

local function finish(player, gameId, won, text)
	active[player] = nil
	Remotes.get("MinigameEnd"):FireClient(player, { Game = gameId, Won = won, Text = text })
	if won then
		EventBus.MinigameWon:Fire(player, gameId)
	end
end

function MinigameService:StartArm(player)
	if active[player] then
		return
	end
	if not InventoryService:Remove(player, "Coins", ARM_BET) then
		Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = "Arm wrestling costs a " .. ARM_BET .. " coin bet." })
		return
	end
	local session = { game = "ArmWrestle", taps = 0, pos = 0.5 }
	active[player] = session
	Remotes.get("MinigameStart"):FireClient(player, { Game = "ArmWrestle", Duration = ARM_TIME })
	task.spawn(function()
		local t0 = os.clock()
		local strength = 7.5 + math.random() * 2 -- Gus taps per second
		local lastTaps = 0
		while active[player] == session do
			local dt = task.wait(0.2)
			local taps = math.min(session.taps - lastTaps, MAX_TAPS_PER_SEC * dt + 1)
			lastTaps = session.taps
			local surge = (os.clock() - t0) % 3 < 0.6 and 1.6 or 1 -- Gus surges every few seconds
			session.pos = math.clamp(session.pos + (taps - strength * surge * dt) * 0.025, 0, 1)
			Remotes.get("MinigameInput"):FireClient(player, { Pos = session.pos })
			if session.pos >= 1 then
				InventoryService:Add(player, "Coins", ARM_BET * 3, "minigame")
				finish(player, "ArmWrestle", true, "You beat Gus!")
			elseif session.pos <= 0 then
				finish(player, "ArmWrestle", false, "Gus slams your arm down.")
			elseif os.clock() - t0 > ARM_TIME then
				local won = session.pos > 0.5
				if won then
					InventoryService:Add(player, "Coins", ARM_BET * 2, "minigame")
				end
				finish(player, "ArmWrestle", won, won and "Gus concedes. Barely." or "Gus wins on points.")
			end
		end
	end)
end

function MinigameService:StartFish(player)
	if active[player] then
		return
	end
	local session = { game = "Fish", biteAt = nil }
	active[player] = session
	Remotes.get("MinigameStart"):FireClient(player, { Game = "Fish" })
	task.delay(2 + math.random() * 4, function()
		if active[player] == session then
			session.biteAt = os.clock()
			Remotes.get("MinigameInput"):FireClient(player, { Bite = true })
			task.delay(1.2, function()
				if active[player] == session then
					finish(player, "Fish", false, "It got away.")
				end
			end)
		end
	end)
end

function MinigameService:Input(player, data)
	local session = active[player]
	if not session or type(data) ~= "table" then
		return
	end
	if session.game == "ArmWrestle" and tonumber(data.Taps) then
		session.taps += math.clamp(tonumber(data.Taps), 0, 10)
	elseif session.game == "Fish" and data.Reel then
		if not session.biteAt then
			finish(player, "Fish", false, "Too early! You scared it off.")
		elseif os.clock() - session.biteAt <= 1.0 then
			InventoryService:Add(player, "Fish", 1, "fish")
			EventBus.FishCaught:Fire(player)
			finish(player, "Fish", true, "Caught a fish!")
		end
	elseif data.Quit then
		finish(player, session.game, false, nil)
	end
end

local function prompt(part, action, object, fn)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.MaxActivationDistance = 10
	p.RequiresLineOfSight = false
	p.Parent = part
	p.Triggered:Connect(fn)
end

function MinigameService:Start()
	for _, part in CollectionService:GetTagged("ArmWrestle") do
		prompt(part, "Arm wrestle (" .. ARM_BET .. "c)", "Gus the Ox", function(player)
			self:StartArm(player)
		end)
	end
	for _, part in CollectionService:GetTagged("FishingSpot") do
		prompt(part, "Fish", "Fishing spot", function(player)
			self:StartFish(player)
		end)
	end
	Remotes.get("MinigameInput").OnServerEvent:Connect(function(player, data)
		self:Input(player, data)
	end)
	Players.PlayerRemoving:Connect(function(p)
		active[p] = nil
	end)
end

return MinigameService
