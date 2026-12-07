--!nonstrict
-- Sprint and dodge roll (client moves the character, the server grants i-frames and spends stamina).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local CombatConfig = require(Shared.Config.Combat)
local ClientState = require(script.Parent.Parent.ClientState)
local Input = require(script.Parent.Parent.Input)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local MovementController = {}
local lastDodge = 0

local function charParts()
	local c = player.Character
	return c, c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart")
end

function MovementController:Dodge()
	local _, hum, root = charParts()
	if not hum or hum.Health <= 0 or ClientState.Gliding or ClientState.Climbing or ClientState.Mounted or ClientState.Grabbing then
		return
	end
	local now = os.clock()
	if now - lastDodge < CombatConfig.DodgeCooldown or (player:GetAttribute("Stamina") or 0) < CombatConfig.DodgeCost then
		return
	end
	lastDodge = now
	local dir = hum.MoveDirection * Vector3.new(1, 0, 1)
	local forward = dir.Magnitude >= 0.1
	if not forward then
		dir = -(root.CFrame.LookVector * Vector3.new(1, 0, 1)) -- backstep
	end
	dir = dir.Unit
	Remotes.get("Dodge"):FireServer(dir)
	-- roll toward the move direction (turn the body that way for the roll), or hop back
	if forward then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
	end
	require(script.Parent.FxController):Dodge(player.Character, forward)

	local duration = 0.28
	local att = Instance.new("Attachment")
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 1e6
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
	lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
	lv.PlaneVelocity = Vector2.new(dir.X, dir.Z) * (CombatConfig.DodgeDistance / duration)
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = root
	-- quick crouch-roll feel: drop the camera a touch and widen FOV
	local fov = camera.FieldOfView
	TweenService:Create(camera, TweenInfo.new(0.12), { FieldOfView = fov + 6 }):Play()
	task.delay(duration, function()
		lv:Destroy()
		att:Destroy()
		TweenService:Create(camera, TweenInfo.new(0.25), { FieldOfView = 70 }):Play()
	end)
end

function MovementController:Start()
	local sprinting = false
	Input.bind("Sprint", function(state)
		local on = state == Enum.UserInputState.Begin
		if on ~= sprinting then
			sprinting = on
			Remotes.get("Sprint"):FireServer(on)
		end
		return true
	end)
	Input.bind("Dodge", function(state)
		if state == Enum.UserInputState.Begin and not ClientState.MenuOpen then
			self:Dodge()
		end
	end, true)
	Input.bind("Lantern", function(state)
		if state == Enum.UserInputState.Begin then
			Remotes.get("ToggleLantern"):FireServer()
		end
	end)
	player.CharacterAdded:Connect(function()
		sprinting = false
		camera.FieldOfView = 70
	end)
end

return MovementController
