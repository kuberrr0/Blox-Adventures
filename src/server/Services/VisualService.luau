--!nonstrict
-- Realistic lighting/post-processing, and the Lantern Company outfit on player characters (Config/Visuals).
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Visuals = require(Shared.Visuals)
local Config = require(Shared.Config.Visuals)

local VisualService = {}

local function effect(className, props)
	local e = Lighting:FindFirstChildOfClass(className) or Instance.new(className)
	for k, v in props do
		pcall(function()
			e[k] = v
		end)
	end
	e.Parent = Lighting
	return e
end

function VisualService:ApplyLighting()
	local L = Config.Lighting
	if not Config.Enabled or not L then
		return
	end
	for _, k in { "Brightness", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ShadowSoftness", "Ambient", "OutdoorAmbient" } do
		if L[k] ~= nil then
			pcall(function()
				Lighting[k] = L[k]
			end)
		end
	end
	Lighting.GlobalShadows = true
	-- The best lighting (Lighting.LightingStyle = Realistic, PrioritizeLightingQuality on) is set in Studio; docs/MODELS.md says how.
	effect("Atmosphere", L.Atmosphere)
	effect("BloomEffect", L.Bloom)
	effect("ColorCorrectionEffect", L.ColorCorrection)
	effect("SunRaysEffect", L.SunRays)
	effect("DepthOfFieldEffect", L.DepthOfField)
	if not Lighting:FindFirstChildOfClass("Sky") then
		local sky = Instance.new("Sky")
		sky.SunAngularSize = 14
		sky.MoonAngularSize = 9
		sky.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("Clouds") and workspace.Terrain then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Color = Color3.fromRGB(235, 230, 225)
		clouds.Parent = workspace.Terrain
	end
end

local function dressPlayer(player, character)
	local key = Config.PlayerOutfit
	if not Config.Enabled or not key or key == "" or not Visuals.has(key) then
		return
	end
	if not player:HasAppearanceLoaded() then
		player.CharacterAppearanceLoaded:Wait()
	end
	if player.Character ~= character then
		return
	end
	character:WaitForChild("UpperTorso", 5)
	local ok, err = pcall(Visuals.dressOutfit, character, key, {})
	if not ok then
		warn("[VisualService] outfit failed", err)
	end
end

function VisualService:Init()
	self:ApplyLighting()
end

function VisualService:Start()
	local function onPlayer(player)
		player.CharacterAdded:Connect(function(character)
			task.spawn(dressPlayer, player, character)
		end)
		if player.Character then
			task.spawn(dressPlayer, player, player.Character)
		end
	end
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerAdded:Connect(onPlayer)
end

return VisualService
