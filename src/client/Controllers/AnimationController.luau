--!nonstrict
-- Full-body animation for every R15 character near you (players and humanoid enemies), from the clips in
-- shared/AnimClips (tools/anim/build_clips.py):
--   locomotion  Idle / IdleCombat (when in a fight) / Walk / Run / Sprint, blended by speed, plus Jump and Fall
--   riding      RideIdle / Ride / Trot / Gallop, or Fly on the wyvern
--   traversal   Climb / ClimbIdle, Glide with banking into turns, ChainPull while hooking, Skyfall dive
-- Everything runs locally on each client from replicated positions and attributes, so it needs no uploaded
-- animations and everyone sees everyone. Attacks and reactions are layered on top by CombatController/FxController.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnimPlayer = require(Shared.AnimPlayer)
local VisualConfig = require(Shared.Config.Visuals)
local ClientState = require(script.Parent.Parent.ClientState)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local AnimationController = {}

-- Speed ladder: clip, reference speed (studs/s) the clip's stride was authored for
local GROUND = { { "Idle", 0 }, { "Walk", 8 }, { "Run", 16 }, { "Sprint", 25 } }
local RIDE = { "RideIdle", "Ride", "Trot", "Gallop", "Fly" }
local TRAVERSAL = { "Climb", "ClimbIdle", "Glide", "GlideBankL", "GlideBankR", "ChainPull", "SkyfallDive" }
local FADE = 0.18
-- draw order inside the locomotion layer, so blends always stack lower rung -> higher rung
local ORDER = { Idle = 0, IdleCombat = 0.05, Walk = 0.1, Run = 0.2, Sprint = 0.3, Fall = 0.4 }

local tracked = {} -- [model] = { hum, root, player, started, lastYaw, bank, airTime }

local function ensure(model, clip, weight, speed, fade)
	if weight <= 0.001 then
		if AnimPlayer.isPlaying(model, clip) then
			AnimPlayer.setWeight(model, clip, 0, fade or FADE)
		end
		return
	end
	if not AnimPlayer.isPlaying(model, clip) then
		AnimPlayer.play(model, clip, { fade = fade or FADE, weight = weight, loop = true, priority = ORDER[clip] })
	else
		AnimPlayer.setWeight(model, clip, weight, fade or FADE)
	end
	if speed then
		AnimPlayer.setSpeed(model, clip, speed)
	end
end

local function stopAll(model, list, fade)
	for _, clip in list do
		if AnimPlayer.isPlaying(model, clip) then
			AnimPlayer.setWeight(model, clip, 0, fade or FADE)
		end
	end
end

local function groundNames()
	local out = {}
	for _, g in GROUND do
		table.insert(out, g[1])
	end
	table.insert(out, "IdleCombat")
	table.insert(out, "Fall")
	return out
end
local GROUND_NAMES = groundNames()

-- Ground locomotion: the two neighbouring clips on the speed ladder; the lower at full weight, the upper on top
-- at the blend fraction (AnimPlayer applies later-started clips on top, and these start in ladder order).
local function locomotion(model, s, speed, combat)
	local x
	if speed <= 0.6 then
		x = 0
	elseif speed <= 8 then
		x = (speed - 0.6) / 7.4
	elseif speed <= 16 then
		x = 1 + (speed - 8) / 8
	else
		x = math.min(3, 2 + (speed - 16) / 8)
	end
	local lower = math.floor(x)
	local frac = x - lower
	for i, g in GROUND do
		local idx = i - 1
		local w = 0
		if idx == lower then
			w = 1
		elseif idx == lower + 1 then
			w = frac
		end
		local clip = g[1]
		if clip == "Idle" and combat then
			ensure(model, "Idle", 0)
			ensure(model, "IdleCombat", w)
		else
			if clip == "Idle" then
				ensure(model, "IdleCombat", 0)
			end
			local rate = g[2] > 0 and math.clamp(speed / g[2], 0.6, 1.6) or 1
			ensure(model, clip, w, rate)
		end
	end
	ensure(model, "Fall", 0)
end

local function airborne(model, s, vy, dt)
	s.airTime += dt
	for _, g in GROUND do
		ensure(model, g[1], 0, nil, 0.25)
	end
	ensure(model, "IdleCombat", 0, nil, 0.25)
	if vy > 4 and s.airTime < 0.5 then
		if not AnimPlayer.isPlaying(model, "Jump") then
			AnimPlayer.play(model, "Jump", { fade = 0.08, hold = true, priority = 0 })
		end
		ensure(model, "Fall", 0)
	else
		AnimPlayer.stop(model, "Jump", 0.25)
		ensure(model, "Fall", 1, nil, 0.3)
	end
end

local function riding(model, s, mounted, speed, vy)
	local want
	if mounted == "Wyvern" and (math.abs(vy) > 2 or speed > 45) then
		want = "Fly"
	elseif speed < 2 then
		want = "RideIdle"
	elseif speed < 18 then
		want = "Ride"
	elseif speed < 46 then
		want = "Trot"
	else
		want = "Gallop"
	end
	for _, clip in RIDE do
		ensure(model, clip, clip == want and 1 or 0, nil, 0.25)
	end
	if want == "Ride" then
		AnimPlayer.setSpeed(model, "Ride", math.clamp(speed / 10, 0.7, 1.5))
	elseif want == "Trot" then
		AnimPlayer.setSpeed(model, "Trot", math.clamp(speed / 32, 0.8, 1.4))
	end
end

local function yawOf(root)
	local look = root.CFrame.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function gliding(model, s, dt)
	ensure(model, "Glide", 1, nil, 0.2)
	-- bank into turns from how fast the body is yawing
	local yaw = yawOf(s.root)
	local dyaw = s.lastYaw and (yaw - s.lastYaw) or 0
	if dyaw > math.pi then
		dyaw -= 2 * math.pi
	elseif dyaw < -math.pi then
		dyaw += 2 * math.pi
	end
	local rate = dt > 0 and dyaw / dt or 0
	s.bank += (math.clamp(rate / 2.2, -1, 1) - s.bank) * math.min(1, dt * 6)
	ensure(model, "GlideBankL", math.max(0, s.bank), nil, 0.1)
	ensure(model, "GlideBankR", math.max(0, -s.bank), nil, 0.1)
end

local function step(model, s, dt)
	local hum, root = s.hum, s.root
	if not root.Parent or hum.Health <= 0 then
		return false
	end
	local camPos = camera.CFrame.Position
	if (root.Position - camPos).Magnitude > (VisualConfig.AnimateRange or 260) then
		return true
	end
	local p = s.player
	local isLocal = p == player
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local state = hum:GetState()

	local mounted = p and p:GetAttribute("Mounted")
	local climbing = isLocal and ClientState.Climbing or (p and p:GetAttribute("Climbing"))
	local glidingNow = isLocal and ClientState.Gliding or (p and p:GetAttribute("Gliding"))
	local hooking = isLocal and ClientState.Hooking

	-- traversal / riding own the whole body; locomotion fades out under them
	if mounted then
		stopAll(model, GROUND_NAMES, 0.15)
		stopAll(model, TRAVERSAL, 0.15)
		riding(model, s, mounted, speed, v.Y)
		s.lastYaw = yawOf(root)
		return true
	end
	stopAll(model, RIDE, 0.25)

	if climbing then
		stopAll(model, GROUND_NAMES, 0.12)
		local moving = v.Magnitude > 1.5
		ensure(model, "Climb", moving and 1 or 0, math.clamp(v.Magnitude / 10, 0.6, 1.5), 0.15)
		ensure(model, "ClimbIdle", moving and 0 or 1, nil, 0.25)
		stopAll(model, { "Glide", "GlideBankL", "GlideBankR", "ChainPull" })
		s.lastYaw = yawOf(root)
		return true
	end
	stopAll(model, { "Climb", "ClimbIdle" }, 0.2)

	if glidingNow then
		stopAll(model, GROUND_NAMES, 0.2)
		gliding(model, s, dt)
		s.lastYaw = yawOf(root)
		return true
	end
	stopAll(model, { "Glide", "GlideBankL", "GlideBankR" }, 0.2)
	s.bank = 0

	if hooking then
		ensure(model, "ChainPull", 1, nil, 0.1)
	else
		ensure(model, "ChainPull", 0, nil, 0.2)
	end

	s.lastYaw = yawOf(root)
	local inAir
	if isLocal then
		if state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Seated
			or state == Enum.HumanoidStateType.Climbing or state == Enum.HumanoidStateType.PlatformStanding then
			-- let Roblox's default animation handle these
			stopAll(model, GROUND_NAMES, 0.2)
			return true
		end
		inAir = hum.FloorMaterial == Enum.Material.Air
			and (state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping)
	else
		-- other characters' humanoid state doesn't replicate reliably: probe the ground instead
		if not s.params then
			s.params = RaycastParams.new()
			s.params.FilterType = Enum.RaycastFilterType.Exclude
			s.params.FilterDescendantsInstances = { model }
		end
		local reach = hum.HipHeight + root.Size.Y / 2 + 1.5
		inAir = math.abs(v.Y) > 6 and workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), s.params) == nil
	end
	if inAir then
		airborne(model, s, v.Y, dt)
		return true
	end
	s.airTime = 0
	AnimPlayer.stop(model, "Jump", 0.12)
	local combat = p and p:GetAttribute("InCombat") or (not p and model:GetAttribute("Attack") ~= nil)
	locomotion(model, s, speed, combat)
	return true
end

local function track(model, p)
	if tracked[model] or not model:IsA("Model") then
		return
	end
	task.spawn(function()
		local hum = model:WaitForChild("Humanoid", 10)
		local root = model:WaitForChild("HumanoidRootPart", 10)
		local torso = model:WaitForChild("UpperTorso", 10)
		if not hum or not root or not torso or hum.RigType ~= Enum.HumanoidRigType.R15 then
			return
		end
		tracked[model] = { hum = hum, root = root, player = p, lastYaw = nil, bank = 0, airTime = 0 }
		model.AncestryChanged:Connect(function(_, parent)
			if not parent then
				tracked[model] = nil
			end
		end)
	end)
end

-- Skyfall dive pose for your own character (TraversalController calls these).
function AnimationController:SkyfallStart()
	local c = player.Character
	if c then
		AnimPlayer.play(c, "SkyfallDive", { fade = 0.1, hold = true })
	end
end

function AnimationController:SkyfallLand()
	local c = player.Character
	if c then
		AnimPlayer.stop(c, "SkyfallDive", 0.05)
		AnimPlayer.play(c, "SkyfallLand", { fade = 0.03 })
	end
end

function AnimationController:Init() end

function AnimationController:Start()
	if VisualConfig.Locomotion == false then
		return
	end
	local function onPlayer(p)
		p.CharacterAdded:Connect(function(c)
			track(c, p)
		end)
		if p.Character then
			track(p.Character, p)
		end
	end
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerAdded:Connect(onPlayer)

	task.spawn(function()
		local enemies = workspace:WaitForChild("Enemies", 30)
		if enemies then
			for _, m in enemies:GetChildren() do
				track(m, nil)
			end
			enemies.ChildAdded:Connect(function(m)
				track(m, nil)
			end)
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		for model, s in tracked do
			local ok, alive = pcall(step, model, s, dt)
			if not ok then
				warn("[AnimationController]", alive)
				tracked[model] = nil
			elseif not alive then
				tracked[model] = nil
			end
		end
	end)
end

return AnimationController
