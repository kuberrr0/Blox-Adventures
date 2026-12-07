--!nonstrict
-- Climbing, ledge mantle, Ashcloak glider, Chainhook grapple and the fast-travel panel.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Regions = require(Shared.Config.Regions)
local Audio = require(Shared.Audio)
local AnimPlayer = require(Shared.AnimPlayer)
local ClientState = require(script.Parent.Parent.ClientState)
local Input = require(script.Parent.Parent.Input)
local UI = require(script.Parent.Parent.UI.UI)
local HUDController = require(script.Parent.HUDController)
local CameraController = require(script.Parent.CameraController)
local ProfileController = require(script.Parent.ProfileController)
local T = UI.Theme

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local TraversalController = {}

local CLIMB_SPEED = 10
local GLIDE_SPEED = 42
local GLIDE_SINK = 7
local HOOK_RANGE = 60
local HOOK_SPEED = 95
local HOOK_COOLDOWN = 0.8

local controls
local climbForce, climbAtt, climbNormal
local glideVel, glideAtt
local lastJumpRequest = 0
local lastHook = 0
local hookTarget -- GrapplePoint part currently aimed at
local hookHighlight
local travelGui

local function parts()
	local c = player.Character
	return c, c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart")
end

local function rayParams()
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local list = { player.Character, camera }
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then
		table.insert(list, enemies)
	end
	p.FilterDescendantsInstances = list
	return p
end

local function isClimbable(inst)
	if not inst then
		return false
	end
	if CollectionService:HasTag(inst, "Climbable") then
		return true
	end
	local model = inst:FindFirstAncestorOfClass("Model")
	return model ~= nil and CollectionService:HasTag(model, "Climbable")
end

local function moveVector()
	if controls then
		return controls:GetMoveVector()
	end
	-- fallback: read WASD / arrows / left stick directly (x = right, z = -forward)
	local x, z = 0, 0
	if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
		z -= 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
		z += 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
		x -= 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
		x += 1
	end
	for _, s in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if s.KeyCode == Enum.KeyCode.Thumbstick1 and s.Position.Magnitude > 0.2 then
			x, z = s.Position.X, -s.Position.Y
		end
	end
	return Vector3.new(x, 0, z)
end

local function stamina()
	return player:GetAttribute("Stamina") or 0
end

local function heightAboveGround(root)
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), rayParams())
	return hit and (root.Position.Y - hit.Position.Y) or 60
end

-- Climbing ----------------------------------------------------------------------------------
local function wallAhead(root, heightOffset, dist)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 then
		return nil
	end
	local origin = root.Position + Vector3.new(0, heightOffset, 0)
	local hit = workspace:Raycast(origin, look.Unit * (dist or 3), rayParams())
	if hit and math.abs(hit.Normal.Y) < 0.5 then
		return hit
	end
	return nil
end

function TraversalController:StopClimb(jumpOff)
	if not ClientState.Climbing then
		return
	end
	ClientState:set("Climbing", false)
	Remotes.get("Climb"):FireServer(false)
	if climbForce then
		climbForce:Destroy()
		climbForce = nil
	end
	if climbAtt then
		climbAtt:Destroy()
		climbAtt = nil
	end
	local _, hum, root = parts()
	if hum then
		hum.PlatformStand = false
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	if jumpOff and root and climbNormal then
		root.AssemblyLinearVelocity = climbNormal * 25 + Vector3.new(0, 35, 0)
	end
	climbNormal = nil
end

function TraversalController:StartClimb(hit)
	local _, hum, root = parts()
	if not hum or ClientState.Climbing or ClientState.Mounted or stamina() < 5 then
		return
	end
	if ClientState.Gliding then
		self:StopGlide()
	end
	ClientState:set("Climbing", true)
	Remotes.get("Climb"):FireServer(true)
	climbNormal = hit.Normal
	hum.PlatformStand = true
	climbAtt = Instance.new("Attachment")
	climbAtt.Parent = root
	climbForce = Instance.new("VectorForce")
	climbForce.Attachment0 = climbAtt
	climbForce.RelativeTo = Enum.ActuatorRelativeTo.World
	climbForce.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity, 0)
	climbForce.Parent = root
	root.CFrame = CFrame.lookAt(root.Position, root.Position - climbNormal)
	root.AssemblyLinearVelocity = Vector3.zero
end

function TraversalController:Mantle(wallHit)
	local _, hum, root = parts()
	if not root then
		return
	end
	local facing = -wallHit.Normal
	local probe = wallHit.Position + facing * 1.5 + Vector3.new(0, 10, 0)
	local top = workspace:Raycast(probe, Vector3.new(0, -14, 0), rayParams())
	if not top then
		return false
	end
	local wasClimbing = ClientState.Climbing
	if wasClimbing then
		self:StopClimb(false)
	end
	local goal = CFrame.lookAt(top.Position + Vector3.new(0, 3, 0), top.Position + Vector3.new(0, 3, 0) + facing)
	AnimPlayer.play(player.Character, "Mantle", { fade = 0.05 })
	Audio.play("Mantle", root)
	hum.PlatformStand = true
	root.Anchored = true
	local tw = TweenService:Create(root, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = goal })
	tw:Play()
	tw.Completed:Wait()
	root.Anchored = false
	hum.PlatformStand = false
	root.AssemblyLinearVelocity = Vector3.zero
	return true
end

local function climbStep(dt)
	local _, hum, root = parts()
	if not root or not climbNormal then
		TraversalController:StopClimb(false)
		return
	end
	if stamina() <= 0 or hum.Health <= 0 then
		HUDController:Callout("Lost grip", Color3.fromRGB(200, 200, 200))
		TraversalController:StopClimb(false)
		return
	end
	local facing = -climbNormal
	local center = workspace:Raycast(root.Position, facing * 4, rayParams())
	if not center or not isClimbable(center.Instance) then
		-- reached the top? try to mantle over it
		local low = workspace:Raycast(root.Position - Vector3.new(0, 2.5, 0), facing * 4, rayParams())
		if low then
			task.spawn(function()
				if not TraversalController:Mantle(low) then
					TraversalController:StopClimb(false)
				end
			end)
		else
			TraversalController:StopClimb(false)
		end
		return
	end
	climbNormal = center.Normal
	local mv = moveVector()
	local up = -mv.Z
	local side = mv.X
	local frame = CFrame.lookAt(root.Position, root.Position + facing)
	local stick = (center.Distance - 1.4) * 6
	local vel = Vector3.new(0, up * CLIMB_SPEED, 0) + frame.RightVector * side * CLIMB_SPEED + facing * stick
	root.CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.new(facing.X, 0, facing.Z))
	root.AssemblyLinearVelocity = vel
	-- climbed down to the floor
	if up < -0.5 and heightAboveGround(root) < 3.2 then
		TraversalController:StopClimb(false)
	end
end

-- Gliding -----------------------------------------------------------------------------------
function TraversalController:StartGlide()
	local _, hum, root = parts()
	if not root or ClientState.Gliding or ClientState.Climbing or ClientState.Mounted or stamina() < 5 then
		return
	end
	ClientState:set("Gliding", true)
	Remotes.get("Glide"):FireServer(true)
	Audio.play("GlideOpen")
	glideAtt = Instance.new("Attachment")
	glideAtt.Parent = root
	glideVel = Instance.new("LinearVelocity")
	glideVel.Attachment0 = glideAtt
	glideVel.MaxForce = root.AssemblyMass * workspace.Gravity * 3
	glideVel.RelativeTo = Enum.ActuatorRelativeTo.World
	glideVel.VectorVelocity = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1) + Vector3.new(0, -GLIDE_SINK, 0)
	glideVel.Parent = root
	hum.AutoRotate = false
end

function TraversalController:StopGlide()
	if not ClientState.Gliding then
		return
	end
	ClientState:set("Gliding", false)
	Remotes.get("Glide"):FireServer(false)
	if glideVel then
		glideVel:Destroy()
		glideVel = nil
	end
	if glideAtt then
		glideAtt:Destroy()
		glideAtt = nil
	end
	local _, hum = parts()
	if hum then
		hum.AutoRotate = ClientState.LockTarget == nil
	end
end

local function glideStep(dt)
	local _, hum, root = parts()
	if not root or not glideVel then
		TraversalController:StopGlide()
		return
	end
	if stamina() <= 0 or hum.FloorMaterial ~= Enum.Material.Air or heightAboveGround(root) < 3 then
		TraversalController:StopGlide()
		return
	end
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.01 then
		return
	end
	look = look.Unit
	local mv = moveVector()
	local speed = GLIDE_SPEED * (mv.Z < -0.3 and 1.15 or (mv.Z > 0.3 and 0.6 or 0.9))
	local target = look * speed + Vector3.new(0, -GLIDE_SINK, 0)
	glideVel.VectorVelocity = glideVel.VectorVelocity:Lerp(target, math.min(1, dt * 3))
	root.CFrame = CFrame.lookAt(root.Position, root.Position + look) * CFrame.Angles(math.rad(-15), 0, 0)
end

-- Skyfall: dive straight down from a glide and slam (needs the Skyfall skill)
function TraversalController:Skyfall()
	local _, hum, root = parts()
	if not ClientState.Gliding or not root then
		return
	end
	Remotes.get("SkyfallLand"):FireServer("start")
	self:StopGlide()
	require(script.Parent.AnimationController):SkyfallStart()
	root.AssemblyLinearVelocity = Vector3.new(0, -140, 0)
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 6 do
			task.wait()
			if hum.FloorMaterial ~= Enum.Material.Air then
				break
			end
		end
		Remotes.get("SkyfallLand"):FireServer("land")
		require(script.Parent.AnimationController):SkyfallLand()
		CameraController:Shake(1.2)
		HUDController:Flash(Color3.fromRGB(255, 180, 100), 0.2)
	end)
end

-- Chainhook ---------------------------------------------------------------------------------
local function findHookTarget(root)
	local range = HOOK_RANGE * (player:GetAttribute("HookRange") or 1)
	local viewport = camera.ViewportSize
	local best, bestScore
	for _, p in CollectionService:GetTagged("GrapplePoint") do
		if p:IsA("BasePart") then
			local d = (p.Position - root.Position).Magnitude
			if d <= range and d > 4 then
				local screen, onScreen = camera:WorldToViewportPoint(p.Position)
				if onScreen then
					local off = (Vector2.new(screen.X, screen.Y) - viewport / 2).Magnitude
					if off < viewport.Y * 0.35 then
						local score = off + d * 2
						if not bestScore or score < bestScore then
							-- line of sight
							local dir = p.Position - root.Position
							local hit = workspace:Raycast(root.Position, dir * 0.95, rayParams())
							if not hit or hit.Instance == p then
								best, bestScore = p, score
							end
						end
					end
				end
			end
		end
	end
	return best
end

local function makeRope(root, targetPos)
	local hand = player.Character:FindFirstChild("RightHand") or root
	local a0 = Instance.new("Attachment")
	a0.Parent = hand
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = targetPos
	anchor.Parent = camera
	local a1 = Instance.new("Attachment")
	a1.Parent = anchor
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 0.25
	beam.Width1 = 0.25
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(Color3.fromRGB(150, 140, 130))
	beam.Parent = anchor
	return function()
		a0:Destroy()
		anchor:Destroy()
	end
end

function TraversalController:Hook()
	local _, hum, root = parts()
	if not root or hum.Health <= 0 or ClientState.Hooking or ClientState.Mounted or ClientState.MenuOpen then
		return
	end
	if os.clock() - lastHook < HOOK_COOLDOWN then
		return
	end
	-- yank a locked-on enemy if we have the skill
	local target = ClientState.LockTarget
	if target and player:GetAttribute("Yank") then
		lastHook = os.clock()
		local troot = target:FindFirstChild("HumanoidRootPart")
		if troot then
			local cleanup = makeRope(root, troot.Position)
			AnimPlayer.play(player.Character, "ChainThrow", { fade = 0.04 })
			Remotes.get("Chainhook"):FireServer({ Kind = "Enemy", Model = target })
			task.delay(0.35, cleanup)
		end
		return
	end
	local point = hookTarget or findHookTarget(root)
	if not point then
		HUDController:Callout("No hook point in range", Color3.fromRGB(200, 200, 200))
		return
	end
	lastHook = os.clock()
	if ClientState.Climbing then
		self:StopClimb(false)
	end
	if ClientState.Gliding then
		self:StopGlide()
	end
	ClientState:set("Hooking", true)
	local cleanup = makeRope(root, point.Position)
	Remotes.get("Chainhook"):FireServer({ Kind = "Point", Pos = point.Position }) -- others see the chain, everyone hears it
	AnimPlayer.play(player.Character, "ChainThrow", { fade = 0.04 })
	local att = Instance.new("Attachment")
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 1e6
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = root
	local goal = point.Position + Vector3.new(0, 2.5, 0)
	local t0 = os.clock()
	while os.clock() - t0 < 2.5 do
		local offset = goal - root.Position
		if offset.Magnitude < 4 or not root.Parent or hum.Health <= 0 then
			break
		end
		lv.VectorVelocity = offset.Unit * HOOK_SPEED
		RunService.Heartbeat:Wait()
	end
	lv:Destroy()
	att:Destroy()
	cleanup()
	-- small hop at the end so you land on top of ledges
	if root.Parent then
		local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		root.AssemblyLinearVelocity = Vector3.new(0, 30, 0) + (look.Magnitude > 0 and look.Unit * 12 or Vector3.zero)
	end
	ClientState:set("Hooking", false)
end

-- Fast travel panel -------------------------------------------------------------------------
function TraversalController:OpenTravel()
	if travelGui then
		travelGui:Destroy()
	end
	local profile = ProfileController.Profile
	if not profile then
		return
	end
	travelGui = UI.screen("FastTravel", 20)
	ClientState:set("MenuOpen", true)
	local panel = UI.frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 420), BackgroundColor3 = T.Bg, Corner = 10, Stroke = T.Accent, Padding = 14, Parent = travelGui })
	UI.list(panel, 6)
	UI.label({ Size = UDim2.new(1, 0, 0, 34), Text = "Fast Travel", Font = T.Title, TextSize = 30, TextColor3 = T.Accent, Parent = panel })
	for i, def in Regions.LanternPosts do
		local lit = profile.litPosts[def.Id]
		local b = UI.button({ LayoutOrder = i, Size = UDim2.new(1, 0, 0, 36), Text = lit and def.Name or (def.Name .. "  (unlit)"), TextColor3 = lit and T.Text or T.Muted, Parent = panel })
		b.Active = lit == true
		b.MouseButton1Click:Connect(function()
			if not lit then
				return
			end
			local ok, msg = Remotes.get("FastTravel"):InvokeServer(def.Id)
			if ok then
				self:CloseTravel()
			else
				HUDController:Notify(msg or "Can't travel now.", "Warn")
			end
		end)
	end
	local close = UI.button({ LayoutOrder = 99, Size = UDim2.new(1, 0, 0, 32), Text = "Close", BackgroundColor3 = T.Panel, Parent = panel })
	close.MouseButton1Click:Connect(function()
		self:CloseTravel()
	end)
end

function TraversalController:CloseTravel()
	if travelGui then
		travelGui:Destroy()
		travelGui = nil
	end
	ClientState:set("MenuOpen", false)
end

local function refreshLamps()
	local profile = ProfileController.Profile
	if not profile then
		return
	end
	for _, m in CollectionService:GetTagged("LanternPost") do
		local lit = profile.litPosts[m:GetAttribute("PostId")] == true
		local lamp = m:FindFirstChild("Lamp")
		if lamp then
			lamp.Material = lit and Enum.Material.Neon or Enum.Material.Glass
			lamp.Color = lit and Color3.fromRGB(255, 190, 90) or Color3.fromRGB(80, 70, 60)
			local light = lamp:FindFirstChildOfClass("PointLight")
			if light then
				light.Enabled = lit
			end
		end
	end
end

-- Wiring ------------------------------------------------------------------------------------
function TraversalController:Init()
	-- Don't block startup waiting for Roblox's PlayerModule; use it if/when it shows up.
	task.spawn(function()
		local scripts = player:WaitForChild("PlayerScripts")
		local pm = scripts:FindFirstChild("PlayerModule") or scripts:WaitForChild("PlayerModule", 30)
		if pm then
			local ok, module = pcall(require, pm)
			if ok and module and module.GetControls then
				controls = module:GetControls()
			end
		end
	end)
	hookHighlight = Instance.new("Highlight")
	hookHighlight.FillColor = Color3.fromRGB(255, 210, 90)
	hookHighlight.OutlineColor = Color3.fromRGB(255, 255, 255)
	hookHighlight.FillTransparency = 0.2
	hookHighlight.Enabled = false
	hookHighlight.Parent = camera
end

function TraversalController:Start()
	UserInputService.JumpRequest:Connect(function()
		if ClientState.MenuOpen or ClientState.Mounted or ClientState.InMinigame then
			return
		end
		local now = os.clock()
		if now - lastJumpRequest < 0.25 then
			return
		end
		lastJumpRequest = now
		local _, hum, root = parts()
		if not hum or hum.Health <= 0 then
			return
		end
		if ClientState.Climbing then
			-- jump off, or mantle if near the top
			local headHit = wallAhead(root, 2.5, 3)
			if not headHit then
				local low = wallAhead(root, -1, 3)
				if low and self:Mantle(low) then
					return
				end
			end
			self:StopClimb(true)
			return
		end
		if ClientState.Gliding then
			self:StopGlide()
			return
		end
		local wall = wallAhead(root, 0, 2.8)
		if wall and isClimbable(wall.Instance) then
			-- low obstacle: vault over it; tall wall: climb
			local chest = wallAhead(root, 2.5, 2.8)
			if not chest then
				self:Mantle(wall)
			else
				self:StartClimb(wall)
			end
			return
		end
		if wall and not wallAhead(root, 2.5, 2.8) then
			self:Mantle(wall) -- vault any low ledge
			return
		end
		if hum.FloorMaterial == Enum.Material.Air and heightAboveGround(root) > 8 then
			self:StartGlide()
		end
	end)

	Input.bind("Hook", function(state)
		if state == Enum.UserInputState.Begin then
			task.spawn(function()
				self:Hook()
			end)
		end
	end, true)

	Remotes.get("LanternPostLit").OnClientEvent:Connect(function(data)
		if data.Open then
			self:OpenTravel()
		end
		refreshLamps()
	end)
	ProfileController.Changed:Connect(refreshLamps)

	player.CharacterAdded:Connect(function()
		ClientState:set("Climbing", false)
		ClientState:set("Gliding", false)
		ClientState:set("Hooking", false)
		climbForce, climbAtt, climbNormal, glideVel, glideAtt = nil, nil, nil, nil, nil
	end)

	RunService.Heartbeat:Connect(function(dt)
		local _, hum, root = parts()
		if not root then
			return
		end
		if ClientState.Climbing then
			climbStep(dt)
		elseif ClientState.Gliding then
			glideStep(dt)
		elseif hum.FloorMaterial == Enum.Material.Air and not ClientState.Hooking and not ClientState.Mounted then
			-- grab onto a climbable wall when falling/jumping into it while pushing forward
			if moveVector().Z < -0.5 and root.AssemblyLinearVelocity.Y < 5 then
				local wall = wallAhead(root, 0.5, 2.2)
				if wall and isClimbable(wall.Instance) then
					self:StartClimb(wall)
				end
			end
		end
		-- highlight the current hook target
		if not ClientState.Hooking and not ClientState.MenuOpen then
			hookTarget = findHookTarget(root)
			hookHighlight.Adornee = hookTarget
			hookHighlight.Enabled = hookTarget ~= nil
		else
			hookHighlight.Enabled = false
		end
	end)
end

return TraversalController
