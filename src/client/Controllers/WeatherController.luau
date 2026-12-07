--!nonstrict
-- Shows the weather of the region you're in (WeatherService publishes it per region): clouds, fog and haze,
-- a darker grade, rain / snow / blowing dust / falling ash around the camera, lightning with thunder, and the
-- weather's sound bed. Everything fades over Config/Weather.Blend seconds. Local only.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.Weather)
local Audio = require(Shared.Audio)
local FxLib = require(Shared.FxLib)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Textures = FxLib.Config.Textures

local WeatherController = {}

local current = "Clear"
local base = {} -- the lighting the game started with
local cur = { fog = 0, haze = 0, dim = 0, cover = nil, density = nil, tint = 0, tintColor = Color3.new(1, 1, 1) }
local grade
local emitterPart
local emitters = {}
local sounds = {} -- [key] = handle
local nextThunder = math.huge

local function kindDef(kind)
	return Config.Kinds[kind] or Config.Kinds.Clear
end

local function regionKey()
	local r = player:GetAttribute("Region")
	if type(r) == "string" and r ~= "" and Config.Regions[r] then
		return r
	end
	return "Default"
end

local function captureBase()
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	base.atm = atm
	base.clouds = clouds
	base.density = atm and atm.Density or 0.3
	base.haze = atm and atm.Haze or 1
	base.color = atm and atm.Color or Color3.fromRGB(199, 190, 180)
	base.cover = clouds and clouds.Cover or 0.5
	base.cdensity = clouds and clouds.Density or 0.6
	cur.cover, cur.density = base.cover, base.cdensity
end

-- Precipitation emitters live on one invisible slab that follows the camera.
local function makeEmitters()
	emitterPart = Instance.new("Part")
	emitterPart.Name = "WeatherEmitter"
	emitterPart.Anchored = true
	emitterPart.CanCollide = false
	emitterPart.CanQuery = false
	emitterPart.CanTouch = false
	emitterPart.Transparency = 1
	emitterPart.Size = Vector3.new(110, 1, 110)
	emitterPart.Parent = FxLib.folder()

	local function add(name, props)
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Rate = 0
		e.Enabled = true
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		for k, v in props do
			e[k] = v
		end
		e.Parent = emitterPart
		emitters[name] = e
		return e
	end
	add("Rain", {
		Texture = Textures.Rain, Color = ColorSequence.new(Color3.fromRGB(200, 210, 225)), LightInfluence = 1,
		Size = NumberSequence.new(0.12), Squash = NumberSequence.new(3), Transparency = NumberSequence.new(0.35),
		Speed = NumberRange.new(95, 115), Lifetime = NumberRange.new(0.7, 0.9), EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(2, 2), Orientation = Enum.ParticleOrientation.VelocityParallel,
	})
	add("Snow", {
		Texture = Textures.Snow, Color = ColorSequence.new(Color3.fromRGB(245, 248, 255)), LightInfluence = 1,
		Size = NumberSequence.new(0.28), Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.1), NumberSequenceKeypoint.new(0.9, 0.1), NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(6, 11), Lifetime = NumberRange.new(5, 7), EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(25, 25), RotSpeed = NumberRange.new(-90, 90), Rotation = NumberRange.new(0, 360),
	})
	add("Dust", {
		Texture = Textures.Smoke, Color = ColorSequence.new(Color3.fromRGB(205, 175, 130)), LightInfluence = 1,
		Size = NumberSequence.new(7, 11), Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1),
		}),
		Speed = NumberRange.new(0, 2), Lifetime = NumberRange.new(3, 5), RotSpeed = NumberRange.new(-20, 20), Rotation = NumberRange.new(0, 360),
	})
	add("Ash", {
		Texture = Textures.Snow, Color = ColorSequence.new(Color3.fromRGB(75, 68, 66)), LightInfluence = 1,
		Size = NumberSequence.new(0.3), Transparency = NumberSequence.new(0.15),
		Speed = NumberRange.new(3, 6), Lifetime = NumberRange.new(6, 9), EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(30, 30), RotSpeed = NumberRange.new(-120, 120), Rotation = NumberRange.new(0, 360),
	})
	add("Embers", {
		Texture = Textures.Spark, Color = ColorSequence.new(Color3.fromRGB(255, 150, 60)), LightEmission = 1, LightInfluence = 0,
		Size = NumberSequence.new(0.25, 0), Transparency = NumberSequence.new(0, 1),
		Speed = NumberRange.new(2, 5), Lifetime = NumberRange.new(4, 6), EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(40, 40),
	})
end

local function quality()
	local ok, q = pcall(function()
		return UserSettings().GameSettings.SavedQualityLevel.Value
	end)
	q = ok and q or 0
	return q == 0 and 1 or math.clamp(q / 7, 0.3, 1)
end

local function setPrecip(def)
	local want = def.Precip
	local rate = (def.Rate or 0) * quality()
	local wind = def.Wind or Vector3.zero
	for name, e in emitters do
		local target = 0
		if name == want then
			target = rate
		elseif name == "Embers" and want == "Ash" then
			target = rate * 0.15
		end
		e.Rate = target
		e.Acceleration = name == "Dust" and wind or wind * (name == "Rain" and 1 or 0.35)
	end
end

-- Lightning: a jagged bolt somewhere in view, a flash, then thunder (later the further away it struck).
local function lightning()
	local camPos = camera.CFrame.Position
	local ang = math.random() * math.pi * 2
	local dist = math.random(120, 420)
	local ground = camPos + Vector3.new(math.cos(ang) * dist, 0, math.sin(ang) * dist)
	local hit = workspace:Raycast(ground + Vector3.new(0, 400, 0), Vector3.new(0, -800, 0))
	local bottom = hit and hit.Position or Vector3.new(ground.X, camPos.Y - 20, ground.Z)
	local top = bottom + Vector3.new(math.random(-40, 40), 320, math.random(-40, 40))
	local prev = top
	local color = Color3.fromRGB(220, 225, 255)
	for i = 1, 8 do
		local a = i / 8
		local p = top:Lerp(bottom, a) + (i < 8 and Vector3.new(math.random(-18, 18), 0, math.random(-18, 18)) or Vector3.zero)
		local len = (p - prev).Magnitude
		local seg = FxLib.part({ Size = Vector3.new(0.8, 0.8, len), Color = color, CFrame = CFrame.lookAt((p + prev) / 2, p) })
		FxLib.tween(seg, 0.35, { Transparency = 1 })
		game:GetService("Debris"):AddItem(seg, 0.4)
		prev = p
	end
	FxLib.light(bottom + Vector3.new(0, 30, 0), color, 60, 8, 0.4)
	FxLib.grade({ Brightness = 0.35, Contrast = 0.15 }, 0.15)
	task.delay(0.12, function()
		FxLib.grade({ Brightness = 0.2 }, 0.3)
	end)
	task.delay(math.clamp(dist / 340, 0.3, 2.5), function()
		Audio.playAny({ "Thunder1", "Thunder2" }, nil, { volume = math.clamp(1.3 - dist / 600, 0.5, 1) })
	end)
end

local function setSounds(def, fade)
	local want = def.Sound
	for key, h in sounds do
		if not want or want[1] ~= key then
			h:Stop(fade)
			sounds[key] = nil
		end
	end
	if want then
		local h = sounds[want[1]]
		if not h then
			sounds[want[1]] = Audio.loop(want[1], nil, { volume = want[2], fade = fade })
		else
			h:SetVolume(want[2], fade)
		end
	end
end

local function apply(kind)
	current = kind
	local def = kindDef(kind)
	setPrecip(def)
	setSounds(def, Config.Blend * 0.5)
	if def.Thunder then
		nextThunder = math.min(nextThunder, os.clock() + math.random(def.Thunder[1], def.Thunder[2]) * 0.5)
	else
		nextThunder = math.huge
	end
	workspace:SetAttribute("LocalWeather", kind) -- other client scripts can read it
end

local function approach(a, b, k)
	return a + (b - a) * k
end

local function step(dt)
	local key = regionKey()
	local kind = workspace:GetAttribute("Weather_" .. key) or "Clear"
	if kind ~= current then
		apply(kind)
	end
	local def = kindDef(kind)
	local k = math.min(1, dt / math.max(Config.Blend, 0.1) * 3)
	cur.fog = approach(cur.fog, def.Fog or 0, k)
	cur.haze = approach(cur.haze, def.Haze or 0, k)
	cur.dim = approach(cur.dim, def.Dim or 0, k)
	cur.tint = approach(cur.tint, def.Tint and 1 or 0, k)
	if def.Tint then
		cur.tintColor = def.Tint
	end
	cur.cover = approach(cur.cover, def.Clouds and def.Clouds[1] or base.cover, k)
	cur.density = approach(cur.density, def.Clouds and def.Clouds[2] or base.cdensity, k)

	local atm = base.atm
	if atm and atm.Parent then
		atm.Density = math.clamp(base.density + cur.fog, 0, 1)
		atm.Haze = math.clamp(base.haze + cur.haze, 0, 10)
		atm.Color = base.color:Lerp(cur.tintColor, cur.tint * 0.7)
	end
	local clouds = base.clouds
	if clouds and clouds.Parent then
		clouds.Cover = cur.cover
		clouds.Density = cur.density
	end
	if grade then
		grade.Brightness = -0.12 * cur.dim
		grade.Saturation = -0.35 * cur.dim
		grade.Contrast = 0.05 * cur.dim
	end

	-- follow the camera (upwind, so drifting particles reach you)
	if emitterPart then
		local camPos = camera.CFrame.Position
		local wind = def.Wind or Vector3.zero
		local height = def.Precip == "Rain" and 45 or (def.Precip == "Dust" and 0 or 30)
		emitterPart.Size = def.Precip == "Dust" and Vector3.new(140, 30, 140) or Vector3.new(110, 1, 110)
		emitterPart.CFrame = CFrame.new(camPos + Vector3.new(0, height, 0) - wind * (def.Precip == "Dust" and 1.5 or 0.6))
	end

	if os.clock() >= nextThunder then
		local t = def.Thunder
		nextThunder = t and os.clock() + math.random(t[1], t[2]) or math.huge
		if t then
			lightning()
		end
	end
end

function WeatherController:Init() end

function WeatherController:Start()
	if not Config.Enabled then
		return
	end
	task.wait(1) -- let VisualService's lighting replicate first
	captureBase()
	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "WeatherGrade"
	grade.Parent = Lighting
	makeEmitters()
	apply(workspace:GetAttribute("Weather_" .. regionKey()) or "Clear")
	RunService.Heartbeat:Connect(step)
end

return WeatherController
