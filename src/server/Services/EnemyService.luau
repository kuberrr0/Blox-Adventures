--!nonstrict
-- Spawns enemies at EnemySpawn tags and runs their AI (idle, patrol, chase, attack, stagger, return, dead).
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Enemies = require(Shared.Config.Enemies)
local Visuals = require(Shared.Visuals)
local VisualConfig = require(Shared.Config.Visuals)
local CampConfig = require(Shared.Config.Camp)
local DataService = require(script.Parent.DataService)
local EventBus = require(script.Parent.EventBus)
local InventoryService = require(script.Parent.InventoryService)
local FxService = require(script.Parent.FxService)

local EnemyService = {}
EnemyService.ByModel = {} -- [Model] = entity

local folder: Folder
local CombatService -- set in Start (circular)
local rng = Random.new()
local TICK = 0.1

-- Model building -------------------------------------------------------------------------
local function healthBar(model, cfg, head)
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthBar"
	gui.Size = UDim2.fromOffset(110, 26)
	gui.StudsOffsetWorldSpace = Vector3.new(0, (head.Size.Y / 2) + 1.6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 80
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0, 14)
	name.Text = cfg.Name
	name.Font = Enum.Font.GothamBold
	name.TextSize = 12
	name.TextColor3 = cfg.Hostile and Color3.fromRGB(255, 120, 110) or Color3.fromRGB(230, 230, 230)
	name.TextStrokeTransparency = 0.5
	name.Parent = gui
	local back = Instance.new("Frame")
	back.Position = UDim2.fromOffset(5, 16)
	back.Size = UDim2.new(1, -10, 0, 6)
	back.BackgroundColor3 = Color3.fromRGB(30, 20, 20)
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(200, 50, 45)
	fill.BorderSizePixel = 0
	fill.Parent = back
	gui.Parent = head
	return fill
end

-- Roblox's own default R15 idle/walk animations (public, usable in any game).
local DEFAULT_IDLE = "rbxassetid://507766388"
local DEFAULT_WALK = "rbxassetid://507777826"

local function animateHuman(model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local function load(id)
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, track = pcall(function()
			return animator:LoadAnimation(a)
		end)
		return ok and track or nil
	end
	local idle, walk = load(DEFAULT_IDLE), load(DEFAULT_WALK)
	if idle then
		idle.Looped = true
		idle:Play()
	end
	if walk then
		walk.Looped = true
		hum.Running:Connect(function(speed)
			if speed > 0.5 then
				if not walk.IsPlaying then
					walk:Play(0.15)
				end
				walk:AdjustSpeed(math.clamp(speed / 14, 0.6, 2))
			elseif walk.IsPlaying then
				walk:Stop(0.2)
			end
		end)
	end
end
local function buildHuman(cfg)
	local desc = Instance.new("HumanoidDescription")
	local skin = Color3.fromRGB(200, 160, 130)
	desc.HeadColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.TorsoColor = cfg.Color
	desc.LeftLegColor = cfg.Color:Lerp(Color3.new(0, 0, 0), 0.4)
	desc.RightLegColor = cfg.Color:Lerp(Color3.new(0, 0, 0), 0.4)
	local s = cfg.Scale or 1
	desc.HeightScale = s
	desc.WidthScale = s
	desc.DepthScale = s
	desc.HeadScale = s
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn("[EnemyService] could not build human rig:", model)
		return nil
	end
	-- simple weapon
	local hand = model:FindFirstChild("RightHand")
	if hand and ((cfg.Attacks and #cfg.Attacks > 0) or cfg.Phases) then
		local blade = Instance.new("Part")
		blade.Name = "EnemyWeapon"
		blade.Size = Vector3.new(0.4, 0.4, 4 * s)
		blade.Color = Color3.fromRGB(90, 90, 95)
		blade.Material = Enum.Material.Metal
		blade.CanCollide = false
		blade.Massless = true
		local w = Instance.new("Weld")
		w.Part0 = hand
		w.Part1 = blade
		w.C0 = CFrame.new(0, -0.3, -blade.Size.Z / 2 + 0.5)
		w.Parent = blade
		blade.Parent = model
	end
	return model
end

local function buildBeast(cfg)
	local size = cfg.Size or Vector3.new(3, 3, 5)
	local model = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = size
	root.Color = cfg.Color
	root.Material = Enum.Material.Fabric
	root.Parent = model
	local legH = size.Y * 0.6
	local function attach(name, psize, offset, color, material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = psize
		p.Color = color or cfg.Color
		p.Material = material or Enum.Material.Fabric
		p.CanCollide = false
		p.Massless = true
		local w = Instance.new("Weld")
		w.Part0 = root
		w.Part1 = p
		w.C0 = typeof(offset) == "CFrame" and offset or CFrame.new(offset)
		w.Parent = p
		p.Parent = model
		return p
	end
	local head = attach("Head", Vector3.new(size.X * 0.7, size.Y * 0.6, size.Z * 0.35), Vector3.new(0, size.Y * 0.35, -size.Z * 0.6))
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			attach("Leg", Vector3.new(size.X * 0.22, legH, size.X * 0.22), Vector3.new(sx * size.X * 0.35, -size.Y / 2 - legH / 2 + 0.2, sz * size.Z * 0.35), cfg.Color:Lerp(Color3.new(0, 0, 0), 0.3))
		end
	end
	if cfg.BreakablePart then
		for _, sx in { -1, 1 } do
			attach(cfg.BreakablePart.Name, Vector3.new(0.6, size.Y * 0.7, 0.6),
				CFrame.new(sx * size.X * 0.3, size.Y * 0.9, -size.Z * 0.6) * CFrame.Angles(0, 0, sx * 0.4),
				Color3.fromRGB(200, 190, 160), Enum.Material.Wood)
		end
	end
	local hum = Instance.new("Humanoid")
	hum.RequiresNeck = false
	hum.HipHeight = legH - 0.2
	hum.RigType = Enum.HumanoidRigType.R15
	hum.Parent = model
	model.PrimaryPart = root
	return model
end

-- Swap the greybox for a 3D model when one is imported (no-op otherwise).
local function dressEnemy(model, id, cfg)
	local key = VisualConfig.Enemies[id]
	if not key then
		return
	end
	local ok, err = pcall(function()
		if cfg.Body == "Human" then
			Visuals.dressOutfit(model, key, { tint = cfg.Color })
			local blade = model:FindFirstChild("EnemyWeapon")
			if blade then
				Visuals.dressWeapon(blade, VisualConfig.EnemyWeapons[id] or VisualConfig.EnemyWeapons.Default)
			end
		else
			Visuals.dressCreature(model, key, { breakable = cfg.BreakablePart and cfg.BreakablePart.Name })
		end
	end)
	if not ok then
		warn("[EnemyService] could not dress", id, err)
	end
end

-- Entities -------------------------------------------------------------------------------
local function currentAttacks(e)
	if e.cfg.Phases then
		return e.cfg.Phases[e.phase].Attacks
	end
	return e.cfg.Attacks
end

local function spawnEnemy(spawner, id)
	local cfg = Enemies[id]
	if not cfg then
		warn("[EnemyService] unknown enemy", id)
		return
	end
	local model = cfg.Body == "Human" and buildHuman(cfg) or buildBeast(cfg)
	if not model then
		return
	end
	dressEnemy(model, id, cfg)
	model.Name = cfg.Name
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local head = model:FindFirstChild("Head") or root
	hum.MaxHealth = cfg.Health
	hum.Health = cfg.Health
	hum.WalkSpeed = cfg.Speed
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.BreakJointsOnDeath = false
	model:SetAttribute("EnemyId", id)
	model:SetAttribute("Boss", cfg.Boss == true)
	model:SetAttribute("Hostile", cfg.Hostile == true)
	model:SetAttribute("Grabbable", cfg.Grabbable == true)
	model:SetAttribute("Staggered", false)

	local radius = spawner:GetAttribute("Radius") or 8
	local offset = Vector3.new(rng:NextNumber(-radius, radius), 0, rng:NextNumber(-radius, radius))
	local home = spawner.Position + offset
	model:PivotTo(CFrame.new(home + Vector3.new(0, 4 * (cfg.Scale or 1) + (cfg.Size and cfg.Size.Y or 0), 0)))
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)

	local e = {
		id = id, cfg = cfg, model = model, hum = hum, root = root, spawner = spawner, home = home,
		state = "Idle", target = nil, cooldowns = {}, nextAttack = 0, busy = false, staggerUntil = 0,
		poise = cfg.Poise or 20, contributors = {}, phase = 1, grabbedBy = nil, burnUntil = 0,
		breakHealth = cfg.BreakablePart and cfg.BreakablePart.Health or nil, wanderAt = 0, lostTargetAt = nil,
		provokedBy = nil, arenaRadius = spawner:GetAttribute("ArenaRadius"),
	}
	if not cfg.Boss then
		e.healthFill = healthBar(model, cfg, head)
	end
	EnemyService.ByModel[model] = e
	if cfg.Body == "Human" then
		task.spawn(animateHuman, model)
	end

	hum.HealthChanged:Connect(function(h)
		if e.healthFill then
			e.healthFill.Size = UDim2.fromScale(math.clamp(h / hum.MaxHealth, 0, 1), 1)
		end
	end)
	hum.Died:Connect(function()
		EnemyService:_onDeath(e)
	end)
	return e
end

local function alivePlayersNear(pos, range)
	local out = {}
	for _, p in Players:GetPlayers() do
		local root = Util.getRoot(p.Character)
		if root and Util.isAlive(p.Character) then
			local d = (root.Position - pos).Magnitude
			if d <= range then
				table.insert(out, { player = p, root = root, dist = d })
			end
		end
	end
	table.sort(out, function(a, b)
		return a.dist < b.dist
	end)
	return out
end

function EnemyService:Get(model)
	return self.ByModel[model]
end

function EnemyService:IsHostileTo(e, player)
	if e.cfg.Civilian then
		return false
	end
	if e.provokedBy and e.provokedBy[player] then
		return true
	end
	if e.cfg.Guard then
		local profile = DataService:Get(player)
		return profile ~= nil and profile.bounty > 0
	end
	return e.cfg.Hostile == true
end

function EnemyService:Stagger(e, duration)
	if not e or e.hum.Health <= 0 then
		return
	end
	if e.cfg.Boss then
		duration *= 0.5
	end
	e.staggerUntil = math.max(e.staggerUntil, os.clock() + duration)
	e.model:SetAttribute("Staggered", true)
	e.hum:MoveTo(e.root.Position)
	task.delay(duration, function()
		if os.clock() >= e.staggerUntil - 0.01 and e.model.Parent then
			e.model:SetAttribute("Staggered", false)
		end
	end)
end

function EnemyService:IsStaggered(e)
	return os.clock() < e.staggerUntil
end

-- info: { player, stagger, knockback, direction, poise, burn, heavy, source }
function EnemyService:Damage(e, amount, info)
	if not e or e.hum.Health <= 0 then
		return 0
	end
	info = info or {}
	local player = info.player
	if player then
		e.contributors[player] = (e.contributors[player] or 0) + amount
		e.provokedBy = e.provokedBy or {}
		if not e.cfg.Hostile then
			e.provokedBy[player] = true
			if e.cfg.Civilian or e.cfg.Guard then
				EventBus.CrimeCommitted:Fire(player, "Assault", e.model)
			end
		end
		if not e.target and not e.cfg.Civilian then
			e.target = player
		end
		local profile = DataService:Get(player)
		if profile and (profile.weakenUntil or 0) > os.time() and string.sub(e.id, 1, 7) == "RedPike" then
			amount *= 1 / (1 - CampConfig.WeakenAmount)
		end
	end
	local defense = e.cfg.Defense or 0
	local dmg = math.max(1, amount - defense * 0.5)
	if workspace:GetAttribute("IsNight") and e.cfg.Hostile then
		dmg *= 0.9
	end
	dmg = math.floor(dmg + 0.5)
	e.hum.Health -= dmg
	FxService:Emit("Hit", {
		P = player, Pos = e.root.Position, Model = e.model, Dmg = dmg, Heavy = info.heavy, Crit = info.crit, Tick = info.poise == 0,
		Arrow = info.arrow, Finisher = info.finisher, Big = (e.cfg.Scale or 1) > 1.6,
	})

	-- breakable part (e.g. antlers)
	if e.breakHealth and e.breakHealth > 0 then
		e.breakHealth -= dmg * (info.heavy and 0.6 or 0.3)
		if e.breakHealth <= 0 then
			local bp = e.cfg.BreakablePart
			for _, part in e.model:GetChildren() do
				if part.Name == bp.Name then
					part:Destroy()
				end
			end
			self:Stagger(e, bp.StaggerOnBreak * 2) -- halved for bosses inside Stagger
			e.model:SetAttribute("PartBroken", true)
			for p in e.contributors do
				InventoryService:Add(p, bp.DropItem, 1, "loot")
			end
		end
	end

	-- poise / stagger
	e.poise -= (info.poise or dmg)
	if info.stagger and not e.cfg.Boss then
		self:Stagger(e, info.stagger)
	end
	if e.poise <= 0 then
		e.poise = e.cfg.Poise or 20
		self:Stagger(e, 1.0)
	end
	-- knockback
	if info.knockback and info.direction and not e.cfg.Boss and not e.grabbedBy then
		local dir = Vector3.new(info.direction.X, 0, info.direction.Z)
		if dir.Magnitude > 0 then
			e.root.AssemblyLinearVelocity = dir.Unit * info.knockback + Vector3.new(0, info.knockback * 0.35, 0)
		end
	end
	-- burn
	if info.burn and e.burnUntil < os.clock() then
		e.burnUntil = os.clock() + 4
		local fire = Instance.new("Fire")
		fire.Size = 4
		fire.Parent = e.root
		Debris:AddItem(fire, 4)
		FxService:Emit("Ignite", { Model = e.model, Pos = e.root.Position })
		task.spawn(function()
			while os.clock() < e.burnUntil and e.hum.Health > 0 do
				task.wait(1)
				self:Damage(e, 4, { player = player, poise = 0 })
			end
		end)
	end
	return dmg
end

function EnemyService:_onDeath(e)
	if e.dead then
		return
	end
	e.dead = true
	local cfg = e.cfg
	FxService:Emit("EnemyDeath", { Pos = e.root.Position, Model = e.model, Boss = cfg.Boss, Big = (cfg.Scale or 1) > 1.6 })
	if e.grabbedBy and CombatService then
		CombatService:ReleaseGrab(e.grabbedBy)
	end
	-- credit everyone who helped
	for player, dmg in e.contributors do
		if player.Parent and dmg > 0 then
			local profile = DataService:Get(player)
			if profile then
				profile.stats.kills += 1
				if cfg.Civilian or cfg.Guard then
					EventBus.CrimeCommitted:Fire(player, "Murder", e.model)
				end
				for _, drop in cfg.Drops or {} do
					if rng:NextNumber() <= drop.Chance then
						InventoryService:Add(player, drop.Item, rng:NextInteger(drop.Min, drop.Max), "loot")
					end
				end
				if cfg.Emberglass then
					InventoryService:Add(player, "Emberglass", cfg.Emberglass, "loot")
				end
				if cfg.Unlock and not profile.unlocks[cfg.Unlock] then
					profile.unlocks[cfg.Unlock] = true
					ReplicatedStorage.Remotes.Notify:FireClient(player, { Kind = "Unlock", Text = "Unlocked: " .. cfg.Unlock })
					DataService:MarkDirty(player)
				end
			end
			EventBus.EnemyKilled:Fire(player, e.id, e.model)
		end
	end
	for _, d in e.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
		end
	end
	if e.root then
		e.root.Anchored = true
	end
	task.delay(3, function()
		self.ByModel[e.model] = nil
		e.model:Destroy()
	end)
	-- respawn
	local spawner = e.spawner
	task.delay(spawner:GetAttribute("Respawn") or 60, function()
		if spawner.Parent then
			spawnEnemy(spawner, e.id)
		end
	end)
end

-- Telegraph helpers ----------------------------------------------------------------------
local function flash(e, unblockable, duration)
	local h = Instance.new("Highlight")
	h.FillColor = unblockable and Color3.fromRGB(255, 140, 0) or Color3.fromRGB(255, 40, 40)
	h.OutlineColor = h.FillColor
	h.FillTransparency = 0.55
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = e.model
	Debris:AddItem(h, duration)
end

local function groundCircle(pos, radius, duration, color)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Material = Enum.Material.Neon
	p.Color = color or Color3.fromRGB(255, 60, 40)
	p.Transparency = 0.6
	p.Size = Vector3.new(0.2, radius * 2, radius * 2)
	p.CFrame = CFrame.new(pos.X, pos.Y + 0.15, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = workspace
	Debris:AddItem(p, duration)
	return p
end

local function groundY(pos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	local hit = workspace:Raycast(pos + Vector3.new(0, 20, 0), Vector3.new(0, -200, 0), params)
	return hit and hit.Position.Y or pos.Y
end

local function face(e, pos)
	local r = e.root.Position
	local look = Vector3.new(pos.X, r.Y, pos.Z)
	if (look - r).Magnitude > 0.1 then
		e.root.CFrame = CFrame.lookAt(r, look)
	end
end

local function hitPlayer(e, player, dmg, attack)
	if CombatService then
		CombatService:DamagePlayer(player, dmg, { enemy = e, unblockable = attack.Unblockable, position = e.root.Position })
	end
end

-- Attack execution -----------------------------------------------------------------------
local function waitWindup(e, t)
	local endAt = os.clock() + t
	while os.clock() < endAt do
		task.wait(0.05)
		if e.dead or EnemyService:IsStaggered(e) or e.grabbedBy then
			return false
		end
	end
	return true
end

local function doAttack(e, attack, targetRoot, targetPlayer)
	e.busy = true
	e.hum:MoveTo(e.root.Position)
	e.hum.AutoRotate = false
	face(e, targetRoot.Position)
	-- clients animate the model from these (VisualController)
	e.model:SetAttribute("AttackWindup", attack.Windup)
	e.model:SetAttribute("AttackUnblockable", attack.Unblockable == true)
	e.model:SetAttribute("Attack", attack.Kind)
	local scale = e.cfg.Scale or 1
	local bodyReach = (e.cfg.Size and e.cfg.Size.Z / 2 or 1) + scale

	if attack.Kind == "Melee" or attack.Kind == "Sweep" then
		flash(e, attack.Unblockable, attack.Windup)
		if attack.Kind == "Sweep" then
			groundCircle(Vector3.new(e.root.Position.X, groundY(e.root.Position), e.root.Position.Z), attack.Radius, attack.Windup, attack.Unblockable and Color3.fromRGB(255, 140, 0) or nil)
		end
		if waitWindup(e, attack.Windup) then
			for _, info in alivePlayersNear(e.root.Position, (attack.Range or attack.Radius or 8) + bodyReach + 4) do
				local hit = false
				if attack.Kind == "Sweep" then
					hit = info.dist <= attack.Radius + 1.5
				else
					local rel = e.root.CFrame:PointToObjectSpace(info.root.Position)
					hit = -rel.Z >= -1.5 and -rel.Z <= attack.Range + bodyReach and math.abs(rel.X) <= attack.Width / 2 + 1.5 and math.abs(rel.Y) < 8 * scale
				end
				if hit then
					hitPlayer(e, info.player, attack.Damage, attack)
				end
			end
		end
	elseif attack.Kind == "Charge" then
		for _ = 1, attack.Repeat or 1 do
			if e.dead then
				break
			end
			face(e, targetRoot.Position)
			flash(e, attack.Unblockable, attack.Windup)
			if not waitWindup(e, attack.Windup) then
				break
			end
			local dir = (targetRoot.Position - e.root.Position) * Vector3.new(1, 0, 1)
			dir = dir.Magnitude > 0.1 and dir.Unit or e.root.CFrame.LookVector
			face(e, e.root.Position + dir)
			local speed = math.max(60, attack.Distance / 0.55)
			local already = {}
			local t0 = os.clock()
			local duration = attack.Distance / speed
			while os.clock() - t0 < duration and not e.dead do
				e.root.AssemblyLinearVelocity = dir * speed + Vector3.new(0, e.root.AssemblyLinearVelocity.Y, 0)
				for _, info in alivePlayersNear(e.root.Position, attack.Width / 2 + bodyReach + 2) do
					if not already[info.player] then
						already[info.player] = true
						hitPlayer(e, info.player, attack.Damage, attack)
					end
				end
				RunService.Heartbeat:Wait()
			end
			e.root.AssemblyLinearVelocity = Vector3.zero
			task.wait(0.25)
		end
	elseif attack.Kind == "Slam" then
		flash(e, attack.Unblockable, attack.Windup)
		local spots = {}
		for i = 1, attack.Count or 1 do
			local base = targetRoot.Position
			if i > 1 then
				base += Vector3.new(rng:NextNumber(-14, 14), 0, rng:NextNumber(-14, 14))
			end
			local spot = Vector3.new(base.X, groundY(base), base.Z)
			table.insert(spots, spot)
			groundCircle(spot, attack.Radius, attack.Windup, Color3.fromRGB(255, 90, 30))
		end
		if waitWindup(e, attack.Windup) then
			local already = {}
			for _, spot in spots do
				local burst = groundCircle(spot, attack.Radius, 0.3, Color3.fromRGB(255, 200, 120))
				burst.Transparency = 0.2
				for _, info in alivePlayersNear(spot, attack.Radius + 1.5) do
					if not already[info.player] and math.abs(info.root.Position.Y - spot.Y) < 10 then
						already[info.player] = true
						hitPlayer(e, info.player, attack.Damage, attack)
					end
				end
			end
		end
	elseif attack.Kind == "Shot" then
		flash(e, false, attack.Windup)
		if waitWindup(e, attack.Windup) then
			for i = 1, attack.Count or 1 do
				local from = (e.model:FindFirstChild("Head") or e.root).Position
				local aim = targetRoot.Position
				if i > 1 then
					aim += Vector3.new(rng:NextNumber(-8, 8), 0, rng:NextNumber(-8, 8))
				end
				local dir = (aim - from).Unit
				local proj = Instance.new("Part")
				proj.Size = Vector3.new(0.4, 0.4, 2.5)
				proj.Anchored = true
				proj.CanCollide = false
				proj.CanQuery = false
				proj.Material = Enum.Material.Neon
				proj.Color = e.cfg.Boss and Color3.fromRGB(170, 220, 255) or Color3.fromRGB(240, 220, 160)
				proj.CFrame = CFrame.lookAt(from, from + dir)
				proj.Parent = workspace
				task.spawn(function()
					local travelled = 0
					while travelled < attack.Range and proj.Parent do
						local step = attack.ProjectileSpeed * RunService.Heartbeat:Wait()
						travelled += step
						proj.CFrame += dir * step
						local hitSomeone = false
						for _, info in alivePlayersNear(proj.Position, 3) do
							hitPlayer(e, info.player, attack.Damage, attack)
							hitSomeone = true
							break
						end
						if hitSomeone then
							break
						end
					end
					proj:Destroy()
				end)
				task.wait(0.15)
			end
		end
	end

	task.wait(attack.Recovery or 0.5)
	e.model:SetAttribute("Attack", nil)
	e.hum.AutoRotate = true
	e.busy = false
end

local function chooseAttack(e, dist)
	local now = os.clock()
	local options = {}
	for i, a in currentAttacks(e) do
		if (e.cooldowns[i] or 0) <= now then
			local reach = (e.cfg.Size and e.cfg.Size.Z / 2 or 1) + (e.cfg.Scale or 1)
			local ok = false
			if a.Kind == "Melee" then
				ok = dist <= a.Range + reach + 1
			elseif a.Kind == "Sweep" then
				ok = dist <= a.Radius
			elseif a.Kind == "Charge" then
				ok = dist >= 10 and dist <= a.Distance + 5
			elseif a.Kind == "Slam" then
				ok = dist <= 60
			elseif a.Kind == "Shot" then
				ok = dist <= a.Range and dist >= 8
			end
			if ok then
				table.insert(options, i)
			end
		end
	end
	if #options == 0 then
		return nil
	end
	local i = options[rng:NextInteger(1, #options)]
	return i, currentAttacks(e)[i]
end

-- AI tick --------------------------------------------------------------------------------
local function updatePhase(e)
	if not e.cfg.Phases then
		return
	end
	local frac = e.hum.Health / e.hum.MaxHealth
	for i, phase in e.cfg.Phases do
		if frac > phase.Above then
			if i ~= e.phase then
				e.phase = i
				e.cooldowns = {}
				if phase.Speed then
					e.hum.WalkSpeed = phase.Speed
				end
				local h = Instance.new("Highlight")
				h.FillColor = Color3.fromRGB(255, 255, 255)
				h.FillTransparency = 0.3
				h.Parent = e.model
				Debris:AddItem(h, 0.6)
			end
			return
		end
	end
end

local function resetEnemy(e)
	e.target = nil
	e.contributors = {}
	e.provokedBy = nil
	e.hum.Health = e.hum.MaxHealth
	e.phase = 1
	e.hum.WalkSpeed = e.cfg.Speed
	e.state = "Return"
end

local function tick(e)
	if e.dead or e.hum.Health <= 0 or e.grabbedBy then
		return
	end
	if e.busy or EnemyService:IsStaggered(e) then
		return
	end
	local cfg = e.cfg
	local pos = e.root.Position
	local now = os.clock()
	updatePhase(e)

	-- leash
	if Util.flatDistance(pos, e.home) > cfg.LeashRange then
		resetEnemy(e)
	end

	if e.state == "Return" then
		e.hum:MoveTo(e.home)
		if Util.flatDistance(pos, e.home) < 6 then
			e.state = "Idle"
		end
		return
	end

	-- validate / acquire target
	local targetRoot
	if e.target then
		local c = e.target.Character
		targetRoot = Util.getRoot(c)
		if not e.target.Parent or not Util.isAlive(c) or not targetRoot or (targetRoot.Position - pos).Magnitude > cfg.LeashRange then
			e.target = nil
			targetRoot = nil
		end
	end
	if not e.target then
		local range = cfg.AggroRange
		if workspace:GetAttribute("IsNight") then
			range *= 1.2
		end
		for _, info in alivePlayersNear(pos, math.max(range, 30)) do
			if EnemyService:IsHostileTo(e, info.player) and (info.dist <= range or (e.provokedBy and e.provokedBy[info.player])) then
				e.target = info.player
				targetRoot = info.root
				break
			end
		end
		-- pack aggro: wolves alert each other
		if e.target and cfg.Pack then
			for _, other in EnemyService.ByModel do
				if other ~= e and other.id == e.id and not other.target and (other.root.Position - pos).Magnitude < 30 then
					other.target = e.target
				end
			end
		end
	end

	-- civilians flee from anyone who attacked them
	if cfg.Civilian then
		if e.provokedBy then
			for p in e.provokedBy do
				local r = Util.getRoot(p.Character)
				if r and (r.Position - pos).Magnitude < 40 then
					local away = (pos - r.Position) * Vector3.new(1, 0, 1)
					if away.Magnitude > 0.1 then
						e.hum:MoveTo(pos + away.Unit * 20)
					end
					return
				end
			end
		end
	end

	if not e.target then
		-- idle wander
		if e.cfg.Boss and e.hum.Health < e.hum.MaxHealth then
			resetEnemy(e)
			return
		end
		if now >= e.wanderAt then
			e.wanderAt = now + rng:NextNumber(3, 7)
			if not cfg.Boss then
				local r = (e.spawner:GetAttribute("Radius") or 8) + 4
				e.hum:MoveTo(e.home + Vector3.new(rng:NextNumber(-r, r), 0, rng:NextNumber(-r, r)))
			end
		end
		return
	end

	-- boss: tell players in the arena
	if cfg.Boss then
		for _, info in alivePlayersNear(e.spawner.Position, (e.arenaRadius or 60) + 20) do
			EventBus.BossEngaged:Fire(info.player, e)
		end
	end

	local dist = (targetRoot.Position - pos).Magnitude
	if now >= e.nextAttack then
		local i, attack = chooseAttack(e, dist)
		if attack then
			e.cooldowns[i] = now + (attack.Cooldown or 2)
			e.nextAttack = now + (cfg.Boss and 0.4 or rng:NextNumber(0.4, 1.0))
			task.spawn(doAttack, e, attack, targetRoot, e.target)
			return
		end
	end
	-- movement
	if cfg.KeepDistance and dist < cfg.KeepDistance then
		local away = (pos - targetRoot.Position) * Vector3.new(1, 0, 1)
		if away.Magnitude > 0.1 then
			e.hum:MoveTo(pos + away.Unit * 10)
		end
	elseif dist > 5 + (cfg.Size and cfg.Size.Z / 2 or 0) then
		-- circle a bit when close so groups don't stack in one spot
		local goal = targetRoot.Position
		if dist < 14 and not cfg.Boss then
			local side = (e.root.CFrame.RightVector * (e.model:GetAttribute("Side") or 1)) * 3
			goal += side
		end
		e.hum:MoveTo(goal)
	else
		e.hum:MoveTo(pos)
		face(e, targetRoot.Position)
	end
end

function EnemyService:Init()
	folder = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
	folder.Name = "Enemies"
	folder.Parent = workspace
end

function EnemyService:Start()
	CombatService = require(script.Parent.CombatService)
	local function setup(spawner)
		local id = spawner:GetAttribute("Enemy")
		for _ = 1, spawner:GetAttribute("Count") or 1 do
			local e = spawnEnemy(spawner, id)
			if e then
				e.model:SetAttribute("Side", rng:NextNumber() < 0.5 and -1 or 1)
			end
		end
	end
	for _, s in CollectionService:GetTagged("EnemySpawn") do
		task.spawn(setup, s)
	end
	CollectionService:GetInstanceAddedSignal("EnemySpawn"):Connect(setup)

	while true do
		task.wait(TICK)
		for _, e in self.ByModel do
			local ok, err = pcall(tick, e)
			if not ok then
				warn("[EnemyService] tick error", e.id, err)
			end
		end
	end
end

-- Find living enemy entities inside a box in front of a CFrame.
function EnemyService:QueryBox(cf: CFrame, size: Vector3)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	local found, out = {}, {}
	for _, part in workspace:GetPartBoundsInBox(cf, size, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		local e = model and self.ByModel[model]
		if e and not found[e] and not e.dead then
			found[e] = true
			table.insert(out, e)
		end
	end
	return out
end

function EnemyService:QueryRadius(pos: Vector3, radius: number)
	local out = {}
	for _, e in self.ByModel do
		if not e.dead and (e.root.Position - pos).Magnitude <= radius + (e.cfg.Size and e.cfg.Size.Z / 2 or 1) then
			table.insert(out, e)
		end
	end
	return out
end

function EnemyService:Folder()
	return folder
end

return EnemyService
