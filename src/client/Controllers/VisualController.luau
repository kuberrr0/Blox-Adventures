--!nonstrict
-- Client-side animation for the 3D models: creature gaits (legs, head, tail, wings), riding poses for every mounted
-- player, climbing/gliding poses, and enemy attack swings. All of it runs locally on each client, so it works in a
-- live game without uploading any animation.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local VisualConfig = require(Shared.Config.Visuals)
local AnimClips = require(Shared.AnimClips)
local AnimPlayer = require(Shared.AnimPlayer)
local ClientState = require(script.Parent.Parent.ClientState)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local VisualController = {}

-- Creature rigs ---------------------------------------------------------------------------------
local rigs = {} -- [visualModel] = state

local LEG_PHASE = { LegFL = 0, LegBR = 0, LegFR = math.pi, LegBL = math.pi }

local function addRig(visual)
	if rigs[visual] then
		return
	end
	local motors = {}
	for _, d in visual:GetDescendants() do
		if d:IsA("Motor6D") and string.sub(d.Name, 1, 5) == "Proc_" then
			table.insert(motors, {
				motor = d, kind = d:GetAttribute("Kind"), seg = d:GetAttribute("Seg"),
				side = (d.C0.Position.X >= 0) and 1 or -1,
			})
		end
	end
	if #motors == 0 then
		return
	end
	rigs[visual] = {
		motors = motors, phase = math.random() * 6, owner = visual.Parent,
		height = visual:GetAttribute("Height") or 6, attackAt = 0, attack = nil, windup = 0.8,
	}
end

local function rigRoot(state)
	local m = state.motors[1]
	return m and m.motor.Part0
end

local function stepRig(visual, state, dt, now)
	local root = rigRoot(state)
	if not root or not visual.Parent then
		rigs[visual] = nil
		return
	end
	local camPos = camera.CFrame.Position
	if (root.Position - camPos).Magnitude > (VisualConfig.AnimateRange or 260) then
		return
	end
	local owner = state.owner
	local hum = owner and owner:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		return
	end
	local vel = root.AssemblyLinearVelocity
	local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local h = state.height
	local stride = math.max(2, h * 1.1)
	local moving = math.clamp(speed / (h * 0.8), 0, 1)
	state.phase += dt * 2 * math.pi * math.clamp(speed / stride, 0, 3.2)
	local amp = 0.55 * moving
	local airborne = math.abs(vel.Y) > 8 or (owner and owner:GetAttribute("Flying"))

	-- attack reaction (enemy creatures)
	local attack = owner and owner:GetAttribute("Attack")
	if attack ~= state.attack then
		state.attack = attack
		state.attackAt = now
		state.windup = owner:GetAttribute("AttackWindup") or 0.8
	end
	local a = attack and math.clamp((now - state.attackAt) / math.max(state.windup, 0.1), 0, 1.4) or nil

	for _, m in state.motors do
		local cf = CFrame.identity
		if m.kind == "Leg" then
			local off = LEG_PHASE[m.seg] or 0
			local swing = math.sin(state.phase + off) * amp
			if attack == "Slam" and a and a < 1 and string.find(m.seg, "F") then
				swing = -0.9 * a -- front legs lift as it rears
			end
			cf = CFrame.Angles(swing, 0, 0)
		elseif m.kind == "Head" then
			local nod = math.sin(state.phase * 2) * 0.06 * moving
			local look = math.sin(now * 0.4 + state.phase * 0.1) * 0.18 * (1 - moving)
			local graze = (1 - moving) * (math.sin(now * 0.13) > 0.85 and 0.25 or 0)
			local rx = nod + graze
			if a then
				if attack == "Charge" then
					rx = 0.35
				elseif a < 1 then
					rx = -0.3 * a -- rear the head back
					look = 0
				else
					rx = 0.55 * (1.4 - a) / 0.4 -- strike
				end
				if attack == "Sweep" then
					look = math.sin(a * math.pi * 2) * 0.6
				end
			end
			cf = CFrame.Angles(-rx, look, 0)
		elseif m.kind == "Tail" then
			cf = CFrame.Angles(-0.12 + 0.06 * math.sin(now * 2), math.sin(now * 2.6 + state.phase * 0.5) * (0.15 + 0.2 * moving), 0)
		elseif m.kind == "Wing" then
			if airborne or speed > h * 4 then
				local flap = math.sin(now * (airborne and 4 or 6)) * 0.65
				cf = CFrame.Angles(0, 0, m.side * flap)
			else
				cf = CFrame.Angles(0, m.side * -0.5, m.side * -0.55 + math.sin(now * 1.5) * 0.03)
			end
		end
		m.motor.Transform = cf
	end
end

-- Riding / traversal poses --------------------------------------------------------------------
local RIDE_CLIPS = { "Ride", "Gallop", "Fly" }

local function updateRider(p)
	local character = p.Character
	if not character then
		return
	end
	local mounted = p:GetAttribute("Mounted")
	local want = nil
	if mounted then
		local root = character:FindFirstChild("HumanoidRootPart")
		local speed = root and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude or 0
		if mounted == "Wyvern" and root and (math.abs(root.AssemblyLinearVelocity.Y) > 2 or speed > 45) then
			want = "Fly"
		elseif speed > 38 then
			want = "Gallop"
		else
			want = "Ride"
		end
	end
	for _, clip in RIDE_CLIPS do
		if clip == want then
			if not AnimPlayer.isPlaying(character, clip) then
				AnimPlayer.play(character, clip, { fade = 0.25 })
			end
		elseif AnimPlayer.isPlaying(character, clip) then
			AnimPlayer.stop(character, clip, 0.25)
		end
	end
end

-- Enemy humanoid attack swings ---------------------------------------------------------------
local ENEMY_CLIPS = { Melee = "EnemyMelee", Sweep = "EnemySweep", Slam = "EnemySlam", Charge = "EnemyCharge", Shot = "EnemyShot" }

local function watchEnemy(model)
	if not model:IsA("Model") or model:GetAttribute("VisualWatched") then
		return
	end
	model:SetAttribute("VisualWatched", true)
	model:GetAttributeChangedSignal("Attack"):Connect(function()
		local kind = model:GetAttribute("Attack")
		if not kind or not model:FindFirstChild("UpperTorso") then
			return
		end
		local clipName = ENEMY_CLIPS[kind]
		local clip = clipName and AnimClips[clipName]
		if not clip then
			return
		end
		local windup = model:GetAttribute("AttackWindup") or 0.8
		local hit = (clip.Hit and clip.Hit > 0) and clip.Hit or clip.Length * 0.7
		AnimPlayer.play(model, clipName, { speed = hit / math.max(windup, 0.1), fade = 0.1, hold = kind == "Charge" })
	end)
	model:GetAttributeChangedSignal("Staggered"):Connect(function()
		if model:GetAttribute("Staggered") and model:FindFirstChild("UpperTorso") then
			for _, c in ENEMY_CLIPS do
				AnimPlayer.stop(model, c, 0.05)
			end
			AnimPlayer.play(model, "Stagger", { fade = 0.05 })
		end
	end)
end

function VisualController:Init() end

function VisualController:Start()
	for _, v in CollectionService:GetTagged("ProcRig") do
		addRig(v)
	end
	CollectionService:GetInstanceAddedSignal("ProcRig"):Connect(function(v)
		task.defer(addRig, v)
	end)
	CollectionService:GetInstanceRemovedSignal("ProcRig"):Connect(function(v)
		rigs[v] = nil
	end)

	task.spawn(function()
		local enemies = workspace:WaitForChild("Enemies", 30)
		if enemies then
			for _, m in enemies:GetChildren() do
				watchEnemy(m)
			end
			enemies.ChildAdded:Connect(watchEnemy)
		end
	end)

	-- local traversal poses
	ClientState.Changed:Connect(function(key, value)
		local character = player.Character
		if not character then
			return
		end
		if key == "Climbing" then
			if value then
				AnimPlayer.play(character, "Climb", { fade = 0.15 })
			else
				AnimPlayer.stop(character, "Climb", 0.2)
			end
		elseif key == "Gliding" then
			if value then
				AnimPlayer.play(character, "Glide", { fade = 0.2 })
			else
				AnimPlayer.stop(character, "Glide", 0.2)
			end
		end
	end)
	Remotes.get("CombatState").OnClientEvent:Connect(function(s)
		if type(s) == "table" and s.MountAttack and player.Character then
			AnimPlayer.play(player.Character, "MountedSlash", { fade = 0.05 })
		end
	end)

	local riderClock = 0
	RunService.Stepped:Connect(function(now, dt)
		for visual, state in rigs do
			stepRig(visual, state, dt, now)
		end
		riderClock += dt
		if riderClock > 0.15 then
			riderClock = 0
			for _, p in Players:GetPlayers() do
				updateRider(p)
			end
		end
	end)
end

return VisualController
