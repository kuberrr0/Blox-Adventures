--!nonstrict
-- Over-the-shoulder camera with locked mouse, lock-on targeting and camera shake.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local ClientState = require(script.Parent.Parent.ClientState)
local Input = require(script.Parent.Parent.Input)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CombatConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.Combat)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local CameraController = {}

local SHOULDER = Vector3.new(1.8, 0.8, 0)
local shake = 0
local reticle

function CameraController:Shake(amount)
	shake = math.max(shake, amount)
end

local function enemyFolder()
	return workspace:FindFirstChild("Enemies")
end

local function validTarget(model)
	if not model or not model.Parent then
		return false
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return hum and hum.Health > 0 and root and myRoot and (root.Position - myRoot.Position).Magnitude <= CombatConfig.LockOnRange
end

-- Pick the enemy closest to the centre of the screen.
function CameraController:FindTarget(exclude)
	local folder = enemyFolder()
	if not folder then
		return nil
	end
	local best, bestScore
	local viewport = camera.ViewportSize
	for _, model in folder:GetChildren() do
		if model ~= exclude and validTarget(model) and model:GetAttribute("EnemyId") ~= "Villager" then
			local root = model.HumanoidRootPart
			local screen, onScreen = camera:WorldToViewportPoint(root.Position)
			if onScreen then
				local d = (Vector2.new(screen.X, screen.Y) - viewport / 2).Magnitude + screen.Z * 2
				if not bestScore or d < bestScore then
					best, bestScore = model, d
				end
			end
		end
	end
	return best
end

function CameraController:SetLock(model)
	ClientState:set("LockTarget", model)
	if reticle then
		reticle.Adornee = model and model:FindFirstChild("HumanoidRootPart") or nil
		reticle.Enabled = model ~= nil
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.AutoRotate = model == nil
	end
end

-- Face the character toward a world position (used by attacks).
function CameraController:FaceToward(pos)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local flat = Vector3.new(pos.X, root.Position.Y, pos.Z)
	if (flat - root.Position).Magnitude > 0.1 then
		root.CFrame = CFrame.lookAt(root.Position, flat)
	end
end

function CameraController:FaceAim()
	local target = ClientState.LockTarget
	if target and validTarget(target) then
		self:FaceToward(target.HumanoidRootPart.Position)
	else
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude > 0.01 then
				self:FaceToward(root.Position + look.Unit * 10)
			end
		end
	end
end

function CameraController:Init()
	reticle = Instance.new("BillboardGui")
	reticle.Name = "LockReticle"
	reticle.Size = UDim2.fromOffset(26, 26)
	reticle.AlwaysOnTop = true
	reticle.ResetOnSpawn = false
	reticle.Enabled = false
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(12, 12)
	dot.Rotation = 45
	dot.BackgroundColor3 = Color3.fromRGB(255, 184, 77)
	dot.BorderSizePixel = 0
	dot.Parent = reticle
	reticle.Parent = player:WaitForChild("PlayerGui")
end

function CameraController:Start()
	Input.bind("LockOn", function(state)
		if state ~= Enum.UserInputState.Begin or ClientState.MenuOpen then
			return true
		end
		if ClientState.LockTarget then
			-- switch to another target if one exists, otherwise release
			local other = self:FindTarget(ClientState.LockTarget)
			self:SetLock(nil)
			if other and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
				self:SetLock(other)
			end
		else
			self:SetLock(self:FindTarget())
		end
	end)
	Input.bind("Cursor", function(state)
		if state == Enum.UserInputState.Begin then
			ClientState:set("FreeCursor", not ClientState.FreeCursor)
		end
	end)

	player.CharacterAdded:Connect(function()
		self:SetLock(nil)
		camera.CameraType = Enum.CameraType.Custom
	end)

	RunService:BindToRenderStep("LanternfallCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local character = player.Character
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not hum or not root then
			return
		end
		local freeMouse = ClientState.MenuOpen or ClientState.FreeCursor or ClientState.InMinigame
		UserInputService.MouseBehavior = freeMouse and Enum.MouseBehavior.Default or Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = freeMouse

		-- lock-on
		local target = ClientState.LockTarget
		if target and not validTarget(target) then
			self:SetLock(nil)
			target = nil
		end
		local offset = SHOULDER
		if shake > 0 then
			offset += Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * shake
			shake = math.max(0, shake - dt * 4)
		end
		hum.CameraOffset = hum.CameraOffset:Lerp(offset, math.min(1, dt * 12))
		if target then
			local tpos = target.HumanoidRootPart.Position
			local flat = (tpos - root.Position) * Vector3.new(1, 0, 1)
			if flat.Magnitude > 0.5 and not ClientState.Mounted then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
			end
			-- steer the default camera so the target stays in view
			local camPos = camera.CFrame.Position
			local desired = CFrame.lookAt(camPos, (tpos + root.Position) / 2 + Vector3.new(0, 2, 0))
			camera.CFrame = camera.CFrame:Lerp(desired, math.min(1, dt * 6))
		end
	end)
end

return CameraController
