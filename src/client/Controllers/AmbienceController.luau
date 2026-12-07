--!nonstrict
-- The soundscape: region ambience by day and night (birds, crickets, wind, surf, the Rift's drone), music that
-- follows what you're doing (explore by day/night, combat, boss), crackling cookfires, and UI sounds for
-- notifications, quests and button clicks. All settings in Config/Audio.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Audio = require(Shared.Audio)
local Config = Audio.Config

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local AmbienceController = {}

local beds = {} -- [key] = handle
local music = { key = nil, handle = nil }
local fires = {} -- [part] = handle

local function regionKey()
	local r = player:GetAttribute("Region")
	if type(r) == "string" and Config.Ambience[r] then
		return r
	end
	return "Default"
end

local function wantedBeds()
	local set = Config.Ambience[regionKey()] or Config.Ambience.Default
	local night = workspace:GetAttribute("IsNight")
	local list = (night and set.Night) or set.Day or {}
	-- heavy weather drowns out birds and crickets
	local weather = workspace:GetAttribute("LocalWeather")
	local loud = weather == "Storm" or weather == "Blizzard" or weather == "Rain" or weather == "Dust"
	local out = {}
	for _, key in list do
		out[key] = (loud and (key == "BirdsLoop" or key == "CricketsLoop")) and 0.25 or 1
	end
	return out
end

local function updateBeds()
	local want = wantedBeds()
	for key, h in beds do
		if not want[key] then
			h:Stop(4)
			beds[key] = nil
		end
	end
	for key, vol in want do
		local h = beds[key]
		if not h then
			beds[key] = Audio.loop(key, nil, { volume = vol, fade = 4 })
		else
			h:SetVolume(vol, 3)
		end
	end
end

local function musicKey()
	local M = Config.Music
	local boss = player:FindFirstChild("BossTarget")
	if boss and boss.Value then
		return M.Boss
	end
	if player:GetAttribute("InCombat") then
		return M.Combat
	end
	return workspace:GetAttribute("IsNight") and M.Night or M.Day
end

local function updateMusic()
	local key = musicKey()
	if key == "" then
		key = nil
	end
	if key == music.key then
		return
	end
	local fade = Config.Music.Fade or 2.5
	if music.handle then
		-- leave combat quickly, enter it fast
		music.handle:Stop(key == Config.Music.Combat and 0.8 or fade)
	end
	music.key = key
	music.handle = key and Audio.loop(key, nil, { fade = (key == Config.Music.Combat or key == Config.Music.Boss) and 0.6 or fade, randomStart = false }) or nil
end

local FIRE_RANGE = 60
local function isFire(inst)
	local n = string.lower(inst.Name)
	return string.find(n, "fire") ~= nil or string.find(n, "forge") ~= nil
end

local function updateFires()
	local camPos = camera.CFrame.Position
	local seen = {}
	for _, inst in CollectionService:GetTagged("CraftStation") do
		if isFire(inst) then
			local part = inst:IsA("BasePart") and inst or inst:FindFirstChildWhichIsA("BasePart", true)
			if part then
				local near = (part.Position - camPos).Magnitude < FIRE_RANGE
				seen[part] = true
				if near and not fires[part] then
					fires[part] = Audio.loop("FireLoop", part, { fade = 1 })
				elseif not near and fires[part] then
					fires[part]:Stop(1)
					fires[part] = nil
				end
			end
		end
	end
	for part, h in fires do
		if not seen[part] then
			h:Stop(0.5)
			fires[part] = nil
		end
	end
end

-- UI sounds -------------------------------------------------------------------------------------
local NOTIFY = { Unlock = "UIUnlock", Item = "UIItem", Warn = "UIWarn", Quest = "UIQuest" }

local function hookButton(b)
	if b:IsA("GuiButton") and not b:GetAttribute("NoClickSound") then
		b.Activated:Connect(function()
			Audio.play("UIClick")
		end)
	end
end

function AmbienceController:Init() end

function AmbienceController:Start()
	Remotes.get("Notify").OnClientEvent:Connect(function(data)
		if type(data) ~= "table" then
			return
		end
		local key = NOTIFY[data.Kind] or "UINotify"
		if data.Kind == "Item" and type(data.Text) == "string" and string.find(string.lower(data.Text), "coin") then
			key = "Coins"
		end
		Audio.play(key)
	end)
	Remotes.get("QuestUpdate").OnClientEvent:Connect(function()
		Audio.play("UIQuest")
	end)
	local gui = player:WaitForChild("PlayerGui")
	for _, d in gui:GetDescendants() do
		hookButton(d)
	end
	gui.DescendantAdded:Connect(hookButton)

	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		if clock < 0.5 then
			return
		end
		clock = 0
		updateBeds()
		updateMusic()
		updateFires()
	end)
end

return AmbienceController
