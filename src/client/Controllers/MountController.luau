--!nonstrict
-- Whistle for mounts, wyvern flight, the taming minigame, and the Mounts menu tab.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Mounts = require(Shared.Config.Mounts)
local ClientState = require(script.Parent.Parent.ClientState)
local Input = require(script.Parent.Parent.Input)
local UI = require(script.Parent.Parent.UI.UI)
local HUDController = require(script.Parent.HUDController)
local MenuController = require(script.Parent.MenuController)
local T = UI.Theme

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local MountController = {}

local flying = false
local flyVel, flyAtt, flyAlign

local function parts()
	local c = player.Character
	return c, c and c:FindFirstChildOfClass("Humanoid"), c and c:FindFirstChild("HumanoidRootPart")
end

-- Wyvern flight -----------------------------------------------------------------------------
function MountController:StartFlight()
	local _, hum, root = parts()
	if not root or flying then
		return
	end
	flying = true
	hum.PlatformStand = true
	flyAtt = Instance.new("Attachment")
	flyAtt.Parent = root
	flyVel = Instance.new("LinearVelocity")
	flyVel.Attachment0 = flyAtt
	flyVel.MaxForce = 1e6
	flyVel.RelativeTo = Enum.ActuatorRelativeTo.World
	flyVel.VectorVelocity = Vector3.new(0, 30, 0)
	flyVel.Parent = root
	flyAlign = Instance.new("AlignOrientation")
	flyAlign.Mode = Enum.OrientationAlignmentMode.OneAttachment
	flyAlign.Attachment0 = flyAtt
	flyAlign.MaxTorque = 1e6
	flyAlign.Responsiveness = 20
	flyAlign.Parent = root
	HUDController:Hint("Flying: Space up, Ctrl down, Shift to speed up, H to dismount")
end

function MountController:StopFlight()
	if not flying then
		return
	end
	flying = false
	for _, inst in { flyVel, flyAlign, flyAtt } do
		if inst then
			inst:Destroy()
		end
	end
	flyVel, flyAlign, flyAtt = nil, nil, nil
	local _, hum = parts()
	if hum then
		hum.PlatformStand = false
	end
	HUDController:Hint(nil)
end

local function flightStep(dt)
	local _, hum, root = parts()
	if not root or not flyVel then
		MountController:StopFlight()
		return
	end
	local def = Mounts.Wyvern
	local look = camera.CFrame.LookVector
	local speed = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and def.GallopSpeed or def.Speed
	local vertical = 0
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
		vertical = 25
	elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
		vertical = -30
	end
	local target = look * speed + Vector3.new(0, vertical, 0)
	flyVel.VectorVelocity = flyVel.VectorVelocity:Lerp(target, math.min(1, dt * 2.5))
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 0.01 then
		flyAlign.CFrame = CFrame.lookAt(Vector3.zero, flat.Unit)
	end
	-- land when close to the ground while descending
	if vertical < 0 then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character }
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -12, 0), params)
		if hit then
			MountController:StopFlight()
		end
	end
end

-- Taming minigame ---------------------------------------------------------------------------
-- Keep the needle inside the green zone with A/D (or left/right) until the bar fills.
function MountController:Tame(data)
	ClientState:set("InMinigame", true)
	local gui = UI.screen("Taming", 30)
	local panel = UI.frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromOffset(460, 130), BackgroundColor3 = T.Bg, Corner = 10, Stroke = T.Accent, Parent = gui })
	UI.label({ Size = UDim2.new(1, 0, 0, 30), Text = "Taming: keep your balance!  (A / D)", Font = T.FontBold, TextColor3 = T.Accent, Parent = panel })
	local track = UI.frame({ Position = UDim2.fromOffset(20, 44), Size = UDim2.new(1, -40, 0, 26), BackgroundColor3 = T.Panel, Corner = 6, Parent = panel })
	UI.frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.3, 1), BackgroundColor3 = T.Good, BackgroundTransparency = 0.4, Parent = track })
	local needle = UI.frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = T.Text, Parent = track })
	local _, setProgress = UI.bar({ Position = UDim2.fromOffset(20, 86), Size = UDim2.new(1, -40, 0, 14), Corner = 4, Parent = panel }, T.Accent)

	local pos, vel = 0.5, 0
	local progress = 0
	local duration = data.Duration or 6
	local t0 = os.clock()
	local result = nil
	local drift = 0
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		drift += (math.random() - 0.5) * dt * 6
		drift = math.clamp(drift, -1.2, 1.2)
		local push = 0
		if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
			push -= 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
			push += 1
		end
		local gamepad = UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)
		for _, s in gamepad do
			if s.KeyCode == Enum.KeyCode.Thumbstick1 then
				push += s.Position.X
			end
		end
		vel += (drift + push * 1.6) * dt
		vel *= 0.96
		pos = math.clamp(pos + vel * dt, 0, 1)
		needle.Position = UDim2.fromScale(pos, 0)
		if math.abs(pos - 0.5) <= 0.15 then
			progress += dt / duration
		else
			progress = math.max(0, progress - dt / (duration * 2))
		end
		setProgress(progress)
		if progress >= 1 then
			result = true
		elseif pos <= 0 or pos >= 1 or os.clock() - t0 > duration * 3 then
			result = false
		end
		if result ~= nil then
			conn:Disconnect()
			gui:Destroy()
			ClientState:set("InMinigame", false)
			Remotes.get("TameResult"):FireServer(result)
		end
	end)
end

-- Menu tab ----------------------------------------------------------------------------------
local function renderMounts(parent, profile)
	local s = MenuController.scroller(parent)
	MenuController.header(s, 0, "Mounts  (H to whistle / dismount)")
	local order = 0
	local list = {
		{ Id = "Horse", Have = profile.mounts.Horse == true, How = "Tame a wild horse north of Millbrook." },
		{ Id = "WarBoar", Have = profile.camp.stations.Stable == true, How = "Build the Stable at Lantern Camp." },
		{ Id = "Wyvern", Have = profile.unlocks.Wyvern == true, How = "Defeat the Tidewarden Colossus in Saltreach." },
	}
	for _, m in list do
		order += 1
		local def = Mounts[m.Id]
		local sub = m.Have and string.format("Speed %d / gallop %d  |  %s", def.Speed, def.GallopSpeed, def.Attack.Name) or m.How
		local active = profile.activeMount == m.Id
		MenuController.row(s, order, def.Name .. (active and "  (active)" or ""), sub, {
			{ Text = "Ride", Accent = m.Have, Disabled = not m.Have, Click = function()
				Remotes.get("Dismount"):FireServer()
				task.wait(0.1)
				Remotes.get("Whistle"):FireServer(m.Id)
				MenuController:Close()
			end },
		})
	end
end

function MountController:Init()
	MenuController:AddTab("Mounts", renderMounts, 35)
end

function MountController:Start()
	Input.bind("Whistle", function(state)
		if state == Enum.UserInputState.Begin and not ClientState.MenuOpen then
			if flying then
				self:StopFlight()
			end
			Remotes.get("Whistle"):FireServer()
		end
	end, true)

	player:GetAttributeChangedSignal("Mounted"):Connect(function()
		local id = player:GetAttribute("Mounted")
		ClientState:set("Mounted", id ~= nil)
		if id then
			HUDController:Hint(Mounts[id].Flying and "Press Space twice to take off" or string.format("Shift gallop  |  LMB %s  |  H dismount", Mounts[id].Attack.Name))
			task.delay(4, function()
				if not flying then
					HUDController:Hint(nil)
				end
			end)
		else
			self:StopFlight()
			HUDController:Hint(nil)
		end
	end)

	local lastSpace = 0
	UserInputService.JumpRequest:Connect(function()
		if player:GetAttribute("Mounted") == "Wyvern" and not flying then
			local now = os.clock()
			if now - lastSpace < 0.4 then
				self:StartFlight()
			end
			lastSpace = now
		end
	end)

	Remotes.get("MinigameStart").OnClientEvent:Connect(function(data)
		if data.Game == "Tame" then
			self:Tame(data)
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		if flying then
			flightStep(dt)
		end
	end)
	player.CharacterAdded:Connect(function()
		flying = false
		flyVel, flyAlign, flyAtt = nil, nil, nil
		ClientState:set("Mounted", false)
	end)
end

return MountController
