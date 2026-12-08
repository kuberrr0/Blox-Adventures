--!nonstrict
-- Client sound player. Plays named sounds from Config/Audio: a region of the one uploaded atlas file
-- (Config/AudioAtlas) or a per-sound override id. Silent no-op when nothing is uploaded yet.
--
--   Audio.play("Parry")                       -- 2D (UI / your own character)
--   Audio.play("Hit", position)               -- 3D at a point (Vector3)
--   Audio.play("Hit", part)                   -- 3D, follows a part or attachment
--   local h = Audio.loop("RainLoop") ; h:SetVolume(0.5, 2) ; h:Stop(1)
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.Audio)
local okAtlas, Atlas = pcall(require, Shared.Config.AudioAtlas)
if not okAtlas then
	Atlas = {}
end

local Audio = {}
Audio.Config = Config

local groups = {}
local function group(name)
	if groups[name] then
		return groups[name]
	end
	local folder = SoundService:FindFirstChild("LanternfallAudio")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "LanternfallAudio"
		folder.Parent = SoundService
	end
	local g = folder:FindFirstChild(name)
	if not g then
		g = Instance.new("SoundGroup")
		g.Name = name
		g.Volume = (Config.Groups[name] or 1) * (Config.Groups.Master or 1)
		g.Parent = folder
	end
	groups[name] = g
	return g
end

local function hasId(id)
	return type(id) == "string" and id ~= ""
end

-- Returns (soundId, region or nil) for a key, or nil when it can't be played.
local function source(key)
	if not Config.Enabled then
		return nil
	end
	local override = Config.Overrides and Config.Overrides[key]
	if hasId(override) then
		return override, nil
	end
	local entry = Atlas[key]
	if entry and hasId(Config.AtlasId) then
		return Config.AtlasId, entry
	end
	return nil
end

function Audio.has(key)
	return source(key) ~= nil
end

local function listenerPos()
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position or Vector3.zero
end

local function targetPos(target)
	if typeof(target) == "Vector3" then
		return target
	elseif typeof(target) == "Instance" then
		if target:IsA("BasePart") then
			return target.Position
		elseif target:IsA("Attachment") then
			return target.WorldPosition
		end
	end
	return nil
end

local function make(key, target, opts)
	local id, region = source(key)
	if not id then
		return nil
	end
	opts = opts or {}
	local s = Config.Sounds[key] or {}
	local pos = targetPos(target)
	local range = s.Range or 120
	if pos and (pos - listenerPos()).Magnitude > range * 1.15 then
		return nil -- too far to hear
	end
	local sound = Instance.new("Sound")
	sound.Name = key
	sound.SoundId = id
	sound.Volume = math.clamp((s.Volume or 0.7) * (opts.volume or 1), 0, 10)
	local p = opts.pitch
	if not p and s.Pitch then
		p = s.Pitch[1] + math.random() * (s.Pitch[2] - s.Pitch[1])
	end
	sound.PlaybackSpeed = p or 1
	sound.SoundGroup = group(s.Group or "SFX")
	if region then
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = NumberRange.new(region.Start, region.Start + region.Length)
		if region.Loop then
			sound.LoopRegion = NumberRange.new(region.Start, region.Start + region.Length)
		end
	end
	if pos then
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = s.Near or 10
		sound.RollOffMaxDistance = range
		if typeof(target) == "Vector3" then
			local att = Instance.new("Attachment")
			att.Name = "Sfx_" .. key
			att.WorldPosition = target
			att.Parent = workspace.Terrain
			sound.Parent = att
			return sound, att
		end
		sound.Parent = target
	else
		sound.Parent = SoundService
	end
	return sound, nil
end

-- One-shot. Returns the Sound (already playing) or nil.
function Audio.play(key, target, opts)
	local sound, holder = make(key, target, opts)
	if not sound then
		return nil
	end
	local id, region = source(key)
	local length = region and region.Length or 6
	sound:Play()
	local life = length / math.max(sound.PlaybackSpeed, 0.1) + 0.25
	Debris:AddItem(holder or sound, life)
	if not region and id then
		-- override files: clean up when they finish, whatever their length
		sound.Ended:Connect(function()
			(holder or sound):Destroy()
		end)
	end
	return sound
end

-- Pick one of several keys at random, e.g. Audio.playAny({ "Thunder1", "Thunder2" }).
function Audio.playAny(keys, target, opts)
	return Audio.play(keys[math.random(1, #keys)], target, opts)
end

-- Looping sound with fades. The handle is safe to use even when the sound couldn't be made.
local Handle = {}
Handle.__index = Handle

function Handle:SetVolume(v, fade)
	self.level = v
	if not self.sound then
		return
	end
	local goal = math.clamp(self.base * v, 0, 10)
	if fade and fade > 0 then
		TweenService:Create(self.sound, TweenInfo.new(fade), { Volume = goal }):Play()
	else
		self.sound.Volume = goal
	end
end

function Handle:SetPitch(p)
	if self.sound then
		self.sound.PlaybackSpeed = p
	end
end

function Handle:Stop(fade)
	local sound, holder = self.sound, self.holder
	self.sound = nil
	if not sound then
		return
	end
	if fade and fade > 0 then
		TweenService:Create(sound, TweenInfo.new(fade), { Volume = 0 }):Play()
		Debris:AddItem(holder or sound, fade + 0.1)
	else
		(holder or sound):Destroy()
	end
end

function Handle:IsPlaying()
	return self.sound ~= nil
end

-- opts: volume (0..1 of the configured volume), fade (fade-in seconds), pitch
function Audio.loop(key, target, opts)
	opts = opts or {}
	local sound, holder = make(key, target, { pitch = opts.pitch or 1 })
	local h = setmetatable({ key = key, sound = sound, holder = holder, base = 0, level = opts.volume or 1 }, Handle)
	if not sound then
		return h
	end
	h.base = sound.Volume
	sound.Looped = true
	sound.Volume = 0
	sound:Play()
	-- start somewhere random inside the loop so layered loops don't phase together
	local _, region = source(key)
	if region and opts.randomStart ~= false then
		sound.TimePosition = region.Start + math.random() * region.Length * 0.9
	end
	h:SetVolume(h.level, opts.fade or 0.5)
	return h
end

-- Load the atlas early so the first sounds aren't late.
function Audio.preload()
	local list = {}
	if hasId(Config.AtlasId) then
		local s = Instance.new("Sound")
		s.SoundId = Config.AtlasId
		table.insert(list, s)
	end
	for _, id in Config.Overrides or {} do
		if hasId(id) then
			local s = Instance.new("Sound")
			s.SoundId = id
			table.insert(list, s)
		end
	end
	if #list > 0 then
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(list)
			end)
		end)
	elseif Config.Enabled then
		print("[Lanternfall] no sound uploaded yet: set AtlasId in Config/Audio (see docs/AUDIO.md)")
	end
end

return Audio
