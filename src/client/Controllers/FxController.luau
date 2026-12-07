--!nonstrict
-- Turns gameplay moments into sound, particles and animation on every client: hits, parries, blocks, dodges,
-- grabs, finishers, bow shots, Skyfall, the chainhook, mounts (summon, gallop, wing beats, breath), enemy
-- attack tells, deaths, burning and lit lanterns. The server reports them through the "Fx" remote (FxService);
-- a few things that must feel instant for you (your own swing and dodge) are called here directly instead.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Audio = require(Shared.Audio)
local FxLib = require(Shared.FxLib)
local AnimClips = require(Shared.AnimClips)
local AnimPlayer = require(Shared.AnimPlayer)
local CameraController = require(script.Parent.CameraController)
local HUDController = require(script.Parent.HUDController)
local ClientState = require(script.Parent.Parent.ClientState)

local Config = FxLib.Config
local C = Config.Colors
local player = Players.LocalPlayer

local FxController = {}

local function rootOf(model)
	return model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
end

local function charOf(p)
	return typeof(p) == "Instance" and p:IsA("Player") and p.Character or nil
end

local function isMe(p)
	return p == player
end

local function distTo(pos)
	local cam = workspace.CurrentCamera
	return pos and (cam.CFrame.Position - pos).Magnitude or math.huge
end

-- shake the camera when something big happens near you
local function shakeNear(pos, strength, radius)
	local d = distTo(pos)
	if d < radius then
		CameraController:Shake(strength * (1 - d / radius))
	end
end

local function hitstop(models, duration)
	if not duration or duration <= 0 then
		return
	end
	for _, m in models do
		if m then
			AnimPlayer.hitstop(m, duration)
		end
	end
end

-- Swings ---------------------------------------------------------------------------------------
-- Plays the attack clip on a character so its strike lands after `windup`, plus the whoosh and a slash arc.
function FxController:Swing(character, heavy, windup, combo, animate)
	local root = rootOf(character)
	if not root then
		return
	end
	local clipName = heavy and "Heavy" or ("Light" .. math.clamp(combo or 1, 1, 4))
	if animate then
		local clip = AnimClips[clipName]
		if clip then
			local strike = (clip.Hit and clip.Hit > 0) and clip.Hit or clip.Length * 0.48
			AnimPlayer.play(character, clipName, { speed = strike / math.max(windup, 0.05), fade = 0.05 })
		end
	end
	task.delay(math.max(0, windup * 0.75), function()
		if not root.Parent then
			return
		end
		Audio.play(heavy and "SwingHeavy" or "SwingLight", root)
	end)
	task.delay(windup, function()
		if not root.Parent then
			return
		end
		local cf = root.CFrame * CFrame.new(0, 0.6, 0)
		if heavy then
			FxLib.slash(cf, 6, -70, 80, C.Slash, 0.22, 35, 0.6)
		elseif combo == 2 then
			FxLib.slash(cf, 5, 75, -60, C.Slash, 0.16, -20, 0.35)
		elseif combo == 3 then
			FxLib.slash(cf, 5, -20, 20, C.Slash, 0.18, 85, 0.45)
		else
			FxLib.slash(cf, 5, -75, 60, C.Slash, 0.16, 15, 0.35)
		end
	end)
end

-- Your own dodge (called by MovementController the moment you press it).
function FxController:Dodge(character, forward)
	local root = rootOf(character)
	if not root then
		return
	end
	AnimPlayer.play(character, forward and "Dodge" or "Backstep", { fade = 0.04, length = forward and 0.42 or 0.36 })
	Audio.play("Dodge", root)
	FxLib.afterimage(character, C.Dodge, 0.3, 0.55)
	FxLib.dust(root.Position - Vector3.new(0, 2.8, 0), 3, 0.6)
end

-- Event handlers --------------------------------------------------------------------------------
local H = {}

function H.Swing(d)
	if isMe(d.P) then
		return -- already played the moment you clicked
	end
	FxController:Swing(charOf(d.P), d.Heavy, d.Windup or 0.2, d.Combo, true)
end

function H.Hit(d)
	local pos = d.Pos
	if not FxLib.near(pos) then
		return
	end
	if d.Tick then
		FxLib.burst(pos, 4, { color = C.Ember, size = 0.3, light = 1, speed = { 2, 6 }, lifetime = { 0.4, 0.8 }, accel = Vector3.new(0, 8, 0) })
		return
	end
	local heavy, crit = d.Heavy, d.Crit
	local color = crit and C.Crit or (heavy and C.Heavy or C.Hit)
	FxLib.sparks(pos, crit and 22 or (heavy and 16 or 9), color, heavy and 38 or 26)
	FxLib.flash(pos, color, crit and 4 or (heavy and 3.2 or 2.2), 0.1, crit and 14 or nil)
	if d.Finisher then
		Audio.play("Finisher", pos)
		FxLib.ring(pos - Vector3.new(0, 2, 0), 12, C.GuardBreak, 0.45, { thickness = 0.4 })
		FxLib.flash(pos, Color3.new(1, 1, 1), 7, 0.25, 30)
		shakeNear(pos, 0.9, 60)
	elseif d.Arrow then
		Audio.play("ArrowHit", pos)
	elseif crit then
		Audio.play("HitCrit", pos)
		FxLib.ring(pos, 4, C.Crit, 0.2, { cframe = CFrame.lookAt(pos, workspace.CurrentCamera.CFrame.Position) * CFrame.Angles(0, math.rad(90), 0) })
	else
		Audio.play(heavy and "HitHeavy" or "Hit", pos)
	end
	if heavy or d.Big then
		FxLib.dust(pos - Vector3.new(0, 2.5, 0), heavy and 4 or 3, 0.7)
	end
	if isMe(d.P) then
		local hs = Config.HitStop
		hitstop({ player.Character, d.Model }, d.Finisher and hs.Parry or (heavy and hs.Heavy or hs.Light))
	end
	if d.Model and d.Model:FindFirstChild("UpperTorso") and not AnimPlayer.isPlaying(d.Model, "Stagger") then
		AnimPlayer.play(d.Model, "Hurt", { fade = 0.03, weight = heavy and 1 or 0.6 })
	end
end

function H.Parry(d)
	local c = charOf(d.P)
	local pos = d.Pos or (rootOf(c) and rootOf(c).Position)
	if not pos then
		return
	end
	Audio.play("Parry", pos)
	FxLib.sparks(pos, 30, C.Parry, 45, 0.45)
	FxLib.flash(pos, C.Parry, 5, 0.18, 24)
	FxLib.ring(pos, 6, C.Parry, 0.3, { cframe = CFrame.lookAt(pos, workspace.CurrentCamera.CFrame.Position) * CFrame.Angles(0, math.rad(90), 0), thickness = 0.15 })
	if c then
		AnimPlayer.play(c, "Parry", { fade = 0.03 })
	end
	if isMe(d.P) then
		hitstop({ c }, Config.HitStop.Parry)
		FxLib.grade({ Saturation = -0.35, Contrast = 0.2, Brightness = 0.08 }, 0.45)
	end
end

function H.Block(d)
	local c = charOf(d.P)
	local pos = d.Pos or (rootOf(c) and rootOf(c).Position)
	if not pos then
		return
	end
	Audio.play("Block", pos)
	FxLib.sparks(pos, 7, C.Block, 22, 0.3)
	FxLib.flash(pos, C.Block, 1.6, 0.08)
end

function H.GuardBreak(d)
	local c = charOf(d.P)
	local root = rootOf(c)
	if not root then
		return
	end
	local pos = root.Position + root.CFrame.LookVector * 1.5 + Vector3.new(0, 1, 0)
	Audio.play("GuardBreak", pos)
	FxLib.sparks(pos, 18, C.GuardBreak, 30, 0.4)
	FxLib.debris(pos, 6, C.GuardBreak, Enum.Material.Neon, 0.25, 18)
	AnimPlayer.play(c, "GuardBreak", { fade = 0.04 })
end

function H.Dodge(d)
	if isMe(d.P) then
		return
	end
	local c = charOf(d.P)
	local root = rootOf(c)
	if not root then
		return
	end
	local forward = true
	if typeof(d.Dir) == "Vector3" then
		forward = d.Dir:Dot(root.CFrame.LookVector) > -0.5
	end
	FxController:Dodge(c, forward)
end

function H.PerfectDodge(d)
	local c = charOf(d.P)
	local root = rootOf(c)
	if not root then
		return
	end
	Audio.play("PerfectDodge", root)
	for i = 0, 2 do
		task.delay(i * 0.06, function()
			FxLib.afterimage(c, C.PerfectDodge, 0.45, 0.25 + i * 0.15)
		end)
	end
	if isMe(d.P) then
		FxLib.grade({ TintColor = Color3.fromRGB(190, 215, 255), Saturation = -0.5, Contrast = 0.1 }, 0.7)
	end
end

function H.Hurt(d)
	local c = charOf(d.P)
	local root = rootOf(c)
	if not root then
		return
	end
	Audio.play("Hurt", isMe(d.P) and nil or root, { volume = math.clamp((d.Amount or 10) / 20, 0.5, 1.2) })
	FxLib.burst(root.Position + Vector3.new(0, 1, 0), 6, { color = C.Hurt, size = 0.35, speed = { 6, 14 }, lifetime = { 0.2, 0.4 }, accel = Vector3.new(0, -40, 0) })
	if (d.Amount or 0) >= 6 then
		AnimPlayer.play(c, "Hurt", { fade = 0.03 })
	end
end

function H.LastStand(d)
	local c = charOf(d.P)
	local root = rootOf(c)
	if not root then
		return
	end
	if isMe(d.P) then
		Audio.play("LastStand")
		FxLib.grade({ TintColor = Color3.fromRGB(255, 170, 150), Saturation = -0.6, Contrast = 0.25 }, 1.5)
	end
	FxLib.ring(root.Position - Vector3.new(0, 2.8, 0), 8, C.Ember, 0.6, { thickness = 0.3 })
	FxLib.burst(root.Position, 20, { color = C.Ember, size = 0.4, light = 1, speed = { 4, 10 }, lifetime = { 0.6, 1.2 }, accel = Vector3.new(0, 10, 0) })
	AnimPlayer.play(c, "LastStand", { fade = 0.05 })
end

function H.Bow(d)
	local c = charOf(d.P)
	if d.From and d.To then
		FxLib.streak(d.From, d.To, Color3.fromRGB(255, 235, 190), 500)
		Audio.play("BowRelease", d.From)
	end
	if c then
		AnimPlayer.stop(c, "BowDraw", 0.1)
		AnimPlayer.play(c, "BowRelease", { fade = 0.02 })
	end
end

function H.Grab(d)
	local c = charOf(d.P)
	local root = rootOf(c)
	if root then
		Audio.play("Grab", root)
	end
	if c and not isMe(d.P) then
		AnimPlayer.play(c, "Grab", { fade = 0.05, hold = true })
		task.delay(3.2, function()
			AnimPlayer.stop(c, "Grab", 0.2)
		end)
	end
end

function H.Throw(d)
	local c = charOf(d.P)
	local root = rootOf(c)
	if not root then
		return
	end
	Audio.play("Throw", root)
	AnimPlayer.stop(c, "Grab", 0.05)
	AnimPlayer.play(c, "Throw", { fade = 0.03 })
end

function H.Slam(d)
	local c = charOf(d.P)
	if c then
		AnimPlayer.stop(c, "Grab", 0.05)
		AnimPlayer.play(c, "Slam", { fade = 0.03 })
	end
	local pos = d.Pos
	if not pos then
		return
	end
	task.delay(0.12, function()
		Audio.play("Slam", pos)
		local ground = pos - Vector3.new(0, 2.5, 0)
		FxLib.shockwave(ground, d.Wide and 10 or 6, Config.DustColor, 0.4)
		FxLib.debris(ground, 6, nil, nil, 0.4, 25)
		shakeNear(pos, 0.6, 50)
	end)
end

function H.Finisher(d)
	if isMe(d.P) then
		return -- CombatController plays your finisher the moment the server confirms it
	end
	local c = charOf(d.P)
	if c then
		local clip = AnimClips.Finisher
		AnimPlayer.play(c, "Finisher", { speed = clip.Hit / math.max((d.Time or 0.6) * 0.6, 0.1), fade = 0.05 })
	end
end

function H.Skyfall(d)
	local pos = d.Pos
	if not pos then
		return
	end
	local r = d.Radius or 14
	Audio.play("Skyfall", pos)
	FxLib.shockwave(pos, r, C.Ember, 0.5)
	FxLib.ring(pos + Vector3.new(0, 0.4, 0), r * 1.4, Color3.new(1, 1, 1), 0.7, { thickness = 0.15, transparency = 0.5 })
	FxLib.flash(pos + Vector3.new(0, 1, 0), C.Ember, 8, 0.25, 40)
	FxLib.debris(pos, 14, nil, nil, 0.6, 45)
	FxLib.dust(pos, r, 1.5)
	shakeNear(pos, 1.2, 120)
	local c = charOf(d.P)
	if c and not isMe(d.P) then
		AnimPlayer.play(c, "SkyfallLand", { fade = 0.03 })
	end
end

function H.Chain(d)
	local c = charOf(d.P)
	local hand = c and (c:FindFirstChild("RightHand") or rootOf(c))
	if not hand or not d.To then
		return
	end
	Audio.play("ChainThrow", hand)
	task.delay(0.12, function()
		Audio.play("ChainLatch", d.To)
		FxLib.sparks(d.To, 6, Color3.fromRGB(220, 220, 220), 15, 0.25)
	end)
	if not isMe(d.P) then
		FxLib.tether(hand, d.To, Color3.fromRGB(150, 140, 130), d.Yank and 0.35 or 0.8, 0.25)
		AnimPlayer.play(c, "ChainThrow", { fade = 0.04 })
	end
end

function H.LanternLit(d)
	local pos = d.Pos
	if not pos then
		return
	end
	Audio.play("LanternLit", pos)
	FxLib.flash(pos, C.Lantern, 5, 0.5, 30)
	FxLib.burst(pos, 30, { color = C.Lantern, color2 = C.Ember, size = 0.35, light = 1, speed = { 3, 8 }, lifetime = { 1, 2 },
		accel = Vector3.new(0, 6, 0), spread = Vector2.new(60, 60), drag = 1 })
	FxLib.ring(pos - Vector3.new(0, 3, 0), 10, C.Lantern, 0.8, { thickness = 0.2 })
end

function H.Whistle(d)
	local c = charOf(d.P)
	local root = rootOf(c)
	if not root then
		return
	end
	Audio.play("Whistle", isMe(d.P) and nil or root)
	AnimPlayer.play(c, "Whistle", { fade = 0.1 })
end

function H.Mount(d)
	local c = charOf(d.P)
	local root = rootOf(c)
	if not root then
		return
	end
	AnimPlayer.play(c, "Mount", { fade = 0.05 })
	task.delay(0.15, function()
		Audio.play("Saddle", root)
		FxLib.dust(root.Position - Vector3.new(0, 5, 0), 6, 1)
		if d.Id == "Wyvern" then
			Audio.play("WyvernRoar", root)
		elseif d.Id == "WarBoar" then
			Audio.play("BoarCharge", root, { volume = 0.5 })
		end
	end)
end

function H.Dismount(d)
	local c = charOf(d.P)
	local root = rootOf(c)
	if not root then
		return
	end
	Audio.play("Saddle", root)
	AnimPlayer.play(c, "Dismount", { fade = 0.05 })
	FxLib.dust(root.Position - Vector3.new(0, 3, 0), 4, 0.6)
end

function H.MountAttack(d)
	local c = charOf(d.P)
	local root = rootOf(c)
	if not root then
		return
	end
	local pos = d.Pos or root.Position
	if d.Id == "Wyvern" then
		AnimPlayer.play(c, "MountedBreath", { fade = 0.08 })
		Audio.play("FireBreath", root)
		local mouth = root.Position + root.CFrame.LookVector * 9 - Vector3.new(0, 2, 0)
		local dir = (pos - mouth)
		local e, holder = FxLib.emitter(mouth, {
			texture = Config.Textures.Fire, color = Color3.fromRGB(255, 200, 90), color2 = Color3.fromRGB(200, 50, 20),
			size = 2, size2 = 6, transparency = 0.1, transparency2 = 1, speed = { 45, 65 }, lifetime = { 0.4, 0.7 },
			spread = Vector2.new(12, 12), light = 1, rate = 120, rot = { -90, 90 }, drag = 1,
		})
		if holder and dir.Magnitude > 0.1 then
			holder.WorldCFrame = CFrame.lookAt(mouth, mouth + dir.Unit) * CFrame.Angles(math.rad(-90), 0, 0)
		end
		e.Enabled = true
		task.delay(0.8, function()
			e.Enabled = false
		end)
		Debris:AddItem(holder or e, 1.6)
		task.delay(0.35, function()
			FxLib.flash(pos, C.Ember, 10, 0.4, 40)
			FxLib.burst(pos, 25, { color = C.Ember, size = 0.5, light = 1, speed = { 6, 16 }, lifetime = { 0.5, 1.2 }, accel = Vector3.new(0, 12, 0) })
		end)
	elseif d.Id == "WarBoar" then
		AnimPlayer.play(c, "MountedCharge", { fade = 0.05 })
		Audio.play("BoarCharge", root)
		task.delay(0.35, function()
			FxLib.shockwave(pos - Vector3.new(0, 3, 0), d.Radius or 8, Config.DustColor, 0.4)
			Audio.play("HitHeavy", pos)
			shakeNear(pos, 0.5, 50)
		end)
	else
		AnimPlayer.play(c, "MountedSlash", { fade = 0.05 })
		Audio.play("SwingHeavy", root)
		task.delay(0.2, function()
			FxLib.slash(root.CFrame * CFrame.new(0, 1.5, 0), 8, -80, 80, C.Slash, 0.22, 20, 0.6)
		end)
	end
end

function H.EnemyDeath(d)
	local pos = d.Pos
	if not pos then
		return
	end
	Audio.play("EnemyDeath", pos, { pitch = d.Big and 0.7 or nil })
	local s = (d.Boss or d.Big) and 3 or 1
	FxLib.burst(pos, 14 * s, {
		texture = Config.Textures.Smoke, color = Color3.fromRGB(90, 80, 75), size = 1.5 * s, size2 = 3 * s, transparency = 0.4,
		speed = { 2, 6 * s }, lifetime = { 0.8, 1.6 }, accel = Vector3.new(0, 4, 0), rot = { -30, 30 }, drag = 2,
	})
	FxLib.burst(pos, 10 * s, { color = C.Ember, size = 0.3, light = 1, speed = { 3, 9 }, lifetime = { 0.6, 1.4 }, accel = Vector3.new(0, 8, 0) })
	if d.Boss then
		FxLib.shockwave(pos - Vector3.new(0, 3, 0), 30, C.Lantern, 1.2)
		shakeNear(pos, 1, 150)
	end
end

function H.Ignite(d)
	local root = rootOf(d.Model)
	if not root then
		return
	end
	Audio.play("Ignite", root)
	local e = FxLib.emitter(root, {
		color = C.Ember, size = 0.35, light = 1, speed = { 2, 5 }, lifetime = { 0.5, 1.0 }, accel = Vector3.new(0, 10, 0), rate = 25,
	})
	e.Enabled = true
	Debris:AddItem(e, 4)
end

-- Enemy attack tells (glint + sound when an enemy winds up) --------------------------------------
local function watchEnemy(model)
	if not model:IsA("Model") or model:GetAttribute("FxWatched") then
		return
	end
	model:SetAttribute("FxWatched", true)
	model:GetAttributeChangedSignal("Attack"):Connect(function()
		local kind = model:GetAttribute("Attack")
		local root = rootOf(model)
		if not kind or not root or not FxLib.near(root.Position, 150) then
			return
		end
		local danger = model:GetAttribute("AttackUnblockable") == true
		local windup = model:GetAttribute("AttackWindup") or 0.8
		Audio.play(danger and "TelegraphDanger" or "Telegraph", root)
		local at = model:FindFirstChild("RightHand") or model:FindFirstChild("Head") or root
		local color = danger and C.Unblockable or C.Telegraph
		-- the glint shows just before the hit: the moment to parry or dodge
		task.delay(math.max(0, windup - 0.32), function()
			if at.Parent then
				FxLib.flash(at.Position, color, danger and 4 or 2.6, 0.22, danger and 18 or 10)
				FxLib.sparks(at.Position, 5, color, 10, 0.3)
			end
		end)
	end)
	model:GetAttributeChangedSignal("Staggered"):Connect(function()
		local root = rootOf(model)
		if model:GetAttribute("Staggered") and root and FxLib.near(root.Position, 150) then
			Audio.play("Stagger", root)
			FxLib.burst(root.Position + Vector3.new(0, 3, 0), 6, { color = Color3.fromRGB(255, 240, 160), size = 0.4, light = 1, speed = { 3, 6 }, lifetime = { 0.4, 0.7 } })
		end
	end)
end

-- Continuous effects: mount gaits, wing beats, sprint dust, climbing, gliding wind, hard landings ---------
local mountLoops = {} -- [player] = { handle, key }
local lastPuff = {}
local lastFlap = {}

local function updateMountAudio(p, now)
	local c = p.Character
	local root = rootOf(c)
	local mounted = p:GetAttribute("Mounted")
	local entry = mountLoops[p]
	local want
	local speed = 0
	if mounted and root and FxLib.near(root.Position, 160) then
		local v = root.AssemblyLinearVelocity
		speed = Vector3.new(v.X, 0, v.Z).Magnitude
		if mounted == "Wyvern" then
			local airborne = math.abs(v.Y) > 2 or speed > 45
			local interval = airborne and (speed > 60 and 0.45 or 0.6) or 2.4
			if (airborne or speed > 5) and now - (lastFlap[p] or 0) > interval then
				lastFlap[p] = now
				Audio.play("WingFlap", root, { volume = airborne and 1 or 0.6 })
				if not airborne or (root.Position.Y < 40) then
					FxLib.dust(root.Position - Vector3.new(0, 6, 0), 5, 0.5)
				end
			end
		elseif speed > 38 then
			want = "GallopLoop"
		elseif speed > 6 then
			want = "TrotLoop"
		end
		if speed > 38 and mounted ~= "Wyvern" and now - (lastPuff[p] or 0) > 0.18 then
			lastPuff[p] = now
			FxLib.dust(root.Position - Vector3.new(0, 5.5, 0) - root.CFrame.LookVector * 3, 2, 0.5)
		end
	end
	if entry and entry.key ~= want then
		entry.handle:Stop(0.3)
		mountLoops[p] = nil
		entry = nil
	end
	if want and not entry then
		mountLoops[p] = { key = want, handle = Audio.loop(want, root, { fade = 0.2 }) }
	end
end

local glideWind, lastGrip = nil, 0

local function updateLocal(dt, now)
	local c = player.Character
	local root = rootOf(c)
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return
	end
	local v = root.AssemblyLinearVelocity
	-- gliding wind follows your speed
	if ClientState.Gliding then
		if not glideWind then
			glideWind = Audio.loop("GlideWindLoop", nil, { fade = 0.4 })
		end
		glideWind:SetVolume(math.clamp(v.Magnitude / 60, 0.3, 1), 0.2)
		glideWind:SetPitch(math.clamp(0.85 + v.Magnitude / 200, 0.85, 1.25))
	elseif glideWind then
		glideWind:Stop(0.6)
		glideWind = nil
	end
	-- climbing: a grip sound and a little grit every reach
	if ClientState.Climbing then
		local moving = v.Magnitude > 1.5
		if moving and now - lastGrip > 0.4 then
			lastGrip = now
			Audio.play("ClimbGrip", root)
			FxLib.burst(root.Position + Vector3.new(0, 1.5, 0) + root.CFrame.LookVector * 1.2, 3, {
				texture = Config.Textures.Smoke, color = Config.DustColor, size = 0.4, size2 = 0.8, transparency = 0.5,
				speed = { 1, 3 }, lifetime = { 0.5, 0.9 }, accel = Vector3.new(0, -10, 0),
			})
		end
	end
	-- sprint dust
	local flat = Vector3.new(v.X, 0, v.Z).Magnitude
	if flat > 22 and hum.FloorMaterial ~= Enum.Material.Air and not ClientState.Mounted and now - (lastPuff[player] or 0) > 0.28 then
		lastPuff[player] = now
		FxLib.dust(root.Position - Vector3.new(0, 2.8, 0), 1.6, 0.4)
	end
end

local function watchLanding(character)
	local hum = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not hum or not root then
		return
	end
	local minVel = 0
	hum.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Freefall then
			minVel = 0
		elseif new == Enum.HumanoidStateType.Landed then
			if minVel < -60 and not ClientState.Mounted then
				Audio.play("LandHeavy", root)
				FxLib.dust(root.Position - Vector3.new(0, 2.8, 0), math.clamp(-minVel / 20, 3, 8), 1)
				AnimPlayer.play(character, "Land", { fade = 0.03 })
			end
		end
	end)
	RunService.Heartbeat:Connect(function()
		if root.Parent and hum:GetState() == Enum.HumanoidStateType.Freefall then
			minVel = math.min(minVel, root.AssemblyLinearVelocity.Y)
		end
	end)
end

function FxController:Init()
	Audio.preload()
end

function FxController:Start()
	if not Config.Enabled then
		return
	end
	Remotes.get("Fx").OnClientEvent:Connect(function(d)
		if type(d) ~= "table" then
			return
		end
		local fn = H[d.K]
		if fn then
			local ok, err = pcall(fn, d)
			if not ok then
				warn("[FxController]", d.K, err)
			end
		end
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

	player.CharacterAdded:Connect(function(c)
		task.spawn(watchLanding, c)
	end)
	if player.Character then
		task.spawn(watchLanding, player.Character)
	end

	-- other players start gliding: cloak snap
	local function watchPlayer(p)
		p:GetAttributeChangedSignal("Gliding"):Connect(function()
			local root = rootOf(p.Character)
			if p:GetAttribute("Gliding") and root then
				Audio.play("GlideOpen", root)
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		watchPlayer(p)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(p)
		local entry = mountLoops[p]
		if entry then
			entry.handle:Stop(0)
		end
		mountLoops[p], lastPuff[p], lastFlap[p] = nil, nil, nil
	end)

	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		updateLocal(dt, now)
		clock += dt
		if clock >= 0.1 then
			clock = 0
			for _, p in Players:GetPlayers() do
				updateMountAudio(p, now)
			end
		end
	end)
end

return FxController
