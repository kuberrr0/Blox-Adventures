--!nonstrict
-- Combat input, procedural swing animations, bow aiming and combat feedback.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Config = require(Shared.Config.Combat)
local Animations = require(Shared.Config.Animations)
local AnimClips = require(Shared.AnimClips)
local AnimPlayer = require(Shared.AnimPlayer)
local Audio = require(Shared.Audio)
local ClientState = require(script.Parent.Parent.ClientState)
local Input = require(script.Parent.Parent.Input)
local CameraController = require(script.Parent.CameraController)
local HUDController = require(script.Parent.HUDController)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local rad = math.rad

local CombatController = {}

local busyUntil = 0
local buffered = nil
local comboIndex = 0
local lastAttackEnd = 0
local blocking = false
local drawing = false
local drawStart = 0

-- Procedural poses ---------------------------------------------------------------------------
local joints = {} -- name -> { motor, base }
local tracks = {}

local POSES = {
	Rest = {},
	Light1Wind = { RightShoulder = CFrame.Angles(rad(70), 0, rad(60)), Waist = CFrame.Angles(0, rad(-30), 0) },
	Light1Hit = { RightShoulder = CFrame.Angles(rad(80), 0, rad(-40)), Waist = CFrame.Angles(0, rad(35), 0) },
	Light2Wind = { RightShoulder = CFrame.Angles(rad(80), 0, rad(-40)), Waist = CFrame.Angles(0, rad(35), 0) },
	Light2Hit = { RightShoulder = CFrame.Angles(rad(70), 0, rad(70)), Waist = CFrame.Angles(0, rad(-30), 0) },
	Light3Wind = { RightShoulder = CFrame.Angles(rad(170), 0, 0), Waist = CFrame.Angles(rad(-10), 0, 0) },
	Light3Hit = { RightShoulder = CFrame.Angles(rad(40), 0, 0), Waist = CFrame.Angles(rad(20), 0, 0) },
	Light4Wind = { RightShoulder = CFrame.Angles(rad(50), 0, rad(20)), Waist = CFrame.Angles(0, rad(-25), 0) },
	Light4Hit = { RightShoulder = CFrame.Angles(rad(95), 0, 0), Waist = CFrame.Angles(0, rad(20), 0) },
	HeavyWind = { RightShoulder = CFrame.Angles(rad(175), 0, rad(-15)), LeftShoulder = CFrame.Angles(rad(160), 0, rad(15)), Waist = CFrame.Angles(rad(-20), 0, 0) },
	HeavyHit = { RightShoulder = CFrame.Angles(rad(30), 0, 0), LeftShoulder = CFrame.Angles(rad(30), 0, 0), Waist = CFrame.Angles(rad(30), 0, 0) },
	Block = { RightShoulder = CFrame.Angles(rad(90), 0, rad(-60)), LeftShoulder = CFrame.Angles(rad(90), 0, rad(60)) },
	Bow = { RightShoulder = CFrame.Angles(rad(90), 0, rad(45)), LeftShoulder = CFrame.Angles(rad(90), 0, rad(-10)) },
	Grab = { RightShoulder = CFrame.Angles(rad(90), 0, 0), LeftShoulder = CFrame.Angles(rad(90), 0, 0) },
}

local function cacheJoints(character)
	joints = {}
	tracks = {}
	local map = { RightShoulder = "RightUpperArm", LeftShoulder = "LeftUpperArm", Waist = "UpperTorso" }
	for name, partName in map do
		local part = character:WaitForChild(partName, 5)
		local motor = part and part:FindFirstChild(name)
		-- only classic Motor6D joints with a writable C0 can be posed; skip anything else
		if motor and motor:IsA("Motor6D") then
			local ok = pcall(function()
				motor.C0 = motor.C0
			end)
			if ok then
				joints[name] = { motor = motor, base = motor.C0 }
			end
		end
	end
	local hum = character:WaitForChild("Humanoid", 5)
	local animator = hum and hum:WaitForChild("Animator", 5)
	if animator then
		for key, id in Animations do
			if id ~= "" then
				local anim = Instance.new("Animation")
				anim.AnimationId = id
				local ok, track = pcall(function()
					return animator:LoadAnimation(anim)
				end)
				if ok then
					tracks[key] = track
				end
			end
		end
	end
end

-- Held poses use the keyframe clips (AnimPlayer) when available; the C0 tweens below are the old fallback.
local HELD = { Block = "Block", Bow = "BowDraw", Grab = "Grab" }
local function clipPose(name)
	local character = player.Character
	if not character then
		return false
	end
	for _, clip in HELD do
		if clip ~= HELD[name] then
			AnimPlayer.stop(character, clip, 0.15)
		end
	end
	local clip = HELD[name]
	if clip and AnimClips[clip] then
		if not AnimPlayer.isPlaying(character, clip) then
			AnimPlayer.play(character, clip, { hold = true, fade = 0.1 })
		end
		return true
	end
	return name == "Rest"
end

local function pose(name, time)
	if clipPose(name) then
		return
	end
	local p = POSES[name] or POSES.Rest
	for jointName, j in joints do
		local target = j.base * (p[jointName] or CFrame.identity)
		local ok = pcall(function()
			TweenService:Create(j.motor, TweenInfo.new(time or 0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { C0 = target }):Play()
		end)
		if not ok then
			joints[jointName] = nil -- this joint can't be posed; stop trying
		end
	end
end

-- Play an uploaded animation if configured, else the keyframe clip (else the old procedural pose), plus the
-- whoosh and slash arc (FxController). The clip is stretched so its strike lands when the server resolves the hit.
local function playSwing(key, windKey, hitKey, windup, recovery)
	local character = player.Character
	local heavy = key == "Heavy" or key == "Finisher"
	local combo = tonumber(string.match(key, "^Light(%d)$")) or 1
	if character and key ~= "Finisher" then
		require(script.Parent.FxController):Swing(character, heavy, windup, combo, false)
	end
	if tracks[key] then
		tracks[key]:Play(0.05)
		return
	end
	if AnimClips[key] and character then
		local clip = AnimClips[key]
		local strike = (clip.Hit and clip.Hit > 0) and clip.Hit or 0.48 * clip.Length
		AnimPlayer.play(character, key, { speed = strike / math.max(windup, 0.05), fade = 0.05 })
		return
	end
	pose(windKey, windup * 0.9)
	task.delay(windup, function()
		pose(hitKey, 0.08)
		task.delay(math.max(0.12, recovery * 0.6), function()
			if not blocking and not drawing and not ClientState.Grabbing then
				pose("Rest", 0.2)
			end
		end)
	end)
end

-- Attacks -----------------------------------------------------------------------------------
local function canFight()
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	return hum and hum.Health > 0 and not ClientState.MenuOpen and not ClientState.InMinigame and not ClientState.Climbing
end

function CombatController:TryAttack(kind)
	if not canFight() then
		return
	end
	if ClientState.Grabbing or ClientState.Mounted then
		Remotes.get("Attack"):FireServer(kind)
		return
	end
	if ClientState.Gliding then
		if kind == "Heavy" and player:GetAttribute("Skyfall") then
			require(script.Parent.TraversalController):Skyfall()
		end
		return
	end
	local now = os.clock()
	if now < busyUntil then
		buffered = kind
		return
	end
	if blocking then
		return
	end
	local weaponType = player:GetAttribute("WeaponType") or "Fists"
	local weapon = Config.Weapons[weaponType] or Config.Weapons.Fists
	local step, key, wind, hit
	if kind == "Heavy" then
		step = weapon.Heavy
		key, wind, hit = "Heavy", "HeavyWind", "HeavyHit"
	else
		if now - lastAttackEnd > Config.ComboResetTime then
			comboIndex = 0
		end
		comboIndex = comboIndex % #weapon.Light + 1
		step = weapon.Light[comboIndex]
		local n = math.min(comboIndex, 4)
		if weaponType == "Spear" and comboIndex < #weapon.Light then
			n = 4
		end
		key, wind, hit = "Light" .. comboIndex, "Light" .. n .. "Wind", "Light" .. n .. "Hit"
	end
	if (player:GetAttribute("Stamina") or 0) < step.Stamina then
		HUDController:Callout("Out of stamina", Color3.fromRGB(150, 200, 120))
		return
	end
	CameraController:FaceAim()
	Remotes.get("Attack"):FireServer(kind)
	busyUntil = now + step.Windup + step.Recovery * 0.7
	lastAttackEnd = now + step.Windup + step.Recovery
	playSwing(key, wind, hit, step.Windup, step.Recovery)
end

function CombatController:SetBlock(on)
	if on and not canFight() then
		return
	end
	if blocking == on then
		return
	end
	blocking = on
	Remotes.get("Block"):FireServer(on)
	if on then
		CameraController:FaceAim()
		if tracks.Block then
			tracks.Block:Play(0.05)
		else
			pose("Block", 0.08)
		end
	else
		if tracks.Block then
			tracks.Block:Stop(0.1)
		end
		pose("Rest", 0.15)
	end
end

local function aimPoint()
	local ray = camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, camera }
	local result = workspace:Raycast(ray.Origin, ray.Direction * Config.Bow.Range, params)
	return result and result.Position or ray.Origin + ray.Direction * Config.Bow.Range
end

function CombatController:StartDraw()
	if not canFight() or ClientState.Mounted or drawing then
		return
	end
	drawing = true
	drawStart = os.clock()
	Audio.play("BowDraw")
	if tracks.BowDraw then
		tracks.BowDraw:Play(0.1)
	else
		pose("Bow", 0.15)
	end
	TweenService:Create(camera, TweenInfo.new(Config.Bow.DrawTime), { FieldOfView = 50 }):Play()
end

function CombatController:Release()
	if not drawing then
		return
	end
	drawing = false
	local charge = math.clamp((os.clock() - drawStart) / Config.Bow.DrawTime, 0, 1)
	local head = player.Character and player.Character:FindFirstChild("Head")
	if head then
		CameraController:FaceAim()
		local target = aimPoint()
		Remotes.get("Attack"):FireServer("Bow", { Direction = (target - head.Position).Unit, Charge = charge })
	end
	if tracks.BowDraw then
		tracks.BowDraw:Stop(0.1)
	end
	pose("Rest", 0.2)
	TweenService:Create(camera, TweenInfo.new(0.2), { FieldOfView = 70 }):Play()
end

function CombatController:Init()
	player.CharacterAdded:Connect(function(c)
		blocking, drawing, buffered = false, false, nil
		ClientState:set("Grabbing", false)
		task.spawn(cacheJoints, c)
	end)
	if player.Character then
		task.spawn(cacheJoints, player.Character)
	end
end

function CombatController:Start()
	Input.bind("Light", function(state)
		if state == Enum.UserInputState.Begin then
			if ClientState.MenuOpen or ClientState.FreeCursor then
				return true
			end
			self:TryAttack("Light")
		end
	end, true)
	Input.bind("Heavy", function(state)
		if state == Enum.UserInputState.Begin then
			self:TryAttack("Heavy")
		end
	end, true)
	Input.bind("Block", function(state)
		if ClientState.MenuOpen or ClientState.FreeCursor then
			return true
		end
		self:SetBlock(state == Enum.UserInputState.Begin)
	end, true)
	Input.bind("Grab", function(state)
		if state == Enum.UserInputState.Begin and canFight() then
			CameraController:FaceAim()
			Remotes.get("Grab"):FireServer()
		end
	end, true)
	Input.bind("Finisher", function(state)
		if state == Enum.UserInputState.Begin and canFight() then
			CameraController:FaceAim()
			Remotes.get("Finisher"):FireServer()
		end
	end)
	Input.bind("Bow", function(state)
		if state == Enum.UserInputState.Begin then
			self:StartDraw()
		elseif state == Enum.UserInputState.End then
			self:Release()
		end
	end)

	-- buffered input: fire the queued attack as soon as the current one allows
	RunService.Heartbeat:Connect(function()
		if buffered and os.clock() >= busyUntil then
			local kind = buffered
			buffered = nil
			self:TryAttack(kind)
		end
	end)

	Remotes.get("HitFeedback").OnClientEvent:Connect(function(hits)
		local heavy = false
		for _, h in hits do
			heavy = heavy or h.Heavy
		end
		CameraController:Shake(heavy and 0.5 or 0.25)
	end)

	Remotes.get("CombatState").OnClientEvent:Connect(function(s)
		if s.Parry then
			HUDController:Callout("PARRY", Color3.fromRGB(255, 220, 120))
			HUDController:Flash(Color3.fromRGB(255, 230, 170), 0.25)
			CameraController:Shake(0.4)
		elseif s.PerfectDodge then
			HUDController:Callout("PERFECT DODGE", Color3.fromRGB(150, 210, 255))
			HUDController:Flash(Color3.fromRGB(170, 200, 255), 0.2)
		elseif s.GuardBreak then
			HUDController:Callout("GUARD BROKEN", Color3.fromRGB(255, 90, 80))
			self:SetBlock(false)
		elseif s.Blocked then
			CameraController:Shake(0.2)
		elseif s.Hurt then
			CameraController:Shake(math.clamp(s.Hurt / 20, 0.3, 1.2))
		elseif s.LastStand then
			HUDController:Callout("LAST STAND", Color3.fromRGB(255, 120, 60))
		elseif s.Grab ~= nil then
			ClientState:set("Grabbing", s.Grab)
			if s.Grab then
				pose("Grab", 0.1)
				HUDController:Hint(string.format("%s slam  |  %s throw", Input.label("Light"), Input.label("Grab")))
			else
				pose("Rest", 0.2)
				HUDController:Hint(nil)
			end
		elseif s.Finisher then
			playSwing("Finisher", "HeavyWind", "HeavyHit", Config.FinisherTime * 0.6, 0.3)
			busyUntil = os.clock() + Config.FinisherTime
		end
	end)
end

return CombatController
