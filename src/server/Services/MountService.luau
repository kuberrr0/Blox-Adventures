--!nonstrict
-- Mounts: taming wild horses, whistle to summon/dismiss, galloping, mounted attacks.
-- Horse: tame one in Hollowmere. War-Boar: build the Stable at camp. Wyvern: defeat the Tidewarden Colossus.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local Mounts = require(Shared.Config.Mounts)
local Visuals = require(Shared.Visuals)
local VisualConfig = require(Shared.Config.Visuals)
local DataService = require(script.Parent.DataService)
local CharacterService = require(script.Parent.CharacterService)
local EnemyService = require(script.Parent.EnemyService)
local EventBus = require(script.Parent.EventBus)
local FxService = require(script.Parent.FxService)

local MountService = {}

local taming = {} -- [player] = { started, spot, mount }

function MountService:Available(player)
	local profile = DataService:Get(player)
	local out = {}
	if not profile then
		return out
	end
	if profile.mounts.Horse then
		table.insert(out, "Horse")
	end
	if profile.camp.stations.Stable then
		table.insert(out, "WarBoar")
	end
	if profile.unlocks.Wyvern then
		table.insert(out, "Wyvern")
	end
	return out
end

local function buildMount(id, def)
	local size = def.Size
	local model = Instance.new("Model")
	model.Name = "Mount_" .. id
	local body = Instance.new("Part")
	body.Name = "MountRoot"
	body.Size = size
	body.Color = def.Color
	body.Material = Enum.Material.Fabric
	body.CanCollide = false
	body.CanQuery = false
	body.Massless = true
	body.Parent = model
	local function add(name, psize, cf, color, material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = psize
		p.Color = color or def.Color
		p.Material = material or Enum.Material.Fabric
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		local w = Instance.new("Weld")
		w.Part0 = body
		w.Part1 = p
		w.C0 = cf
		w.Parent = p
		p.Parent = model
		return p
	end
	add("Head", Vector3.new(size.X * 0.6, size.Y * 0.7, size.Z * 0.3), CFrame.new(0, size.Y * 0.55, -size.Z * 0.55) * CFrame.Angles(math.rad(-25), 0, 0))
	add("Saddle", Vector3.new(size.X + 0.2, 0.4, size.Z * 0.3), CFrame.new(0, size.Y / 2, 0), Color3.fromRGB(90, 50, 30), Enum.Material.Leather)
	if def.Flying then
		for _, sx in { -1, 1 } do
			add("Wing", Vector3.new(size.Z * 0.9, 0.3, size.Z * 0.5), CFrame.new(sx * (size.X / 2 + size.Z * 0.42), size.Y * 0.3, 0) * CFrame.Angles(0, 0, sx * math.rad(-12)), def.Color:Lerp(Color3.new(0, 0, 0), 0.2))
		end
		add("Tail", Vector3.new(0.8, 0.8, size.Z * 0.7), CFrame.new(0, 0, size.Z * 0.8))
	end
	if id == "WarBoar" then
		for _, sx in { -1, 1 } do
			add("Tusk", Vector3.new(0.4, 0.4, 2), CFrame.new(sx * size.X * 0.25, size.Y * 0.2, -size.Z * 0.75) * CFrame.Angles(math.rad(25), 0, 0), Color3.fromRGB(235, 225, 200), Enum.Material.SmoothPlastic)
		end
	end
	model.PrimaryPart = body
	return model, body, add
end

function MountService:Mount(player, id)
	local state = CharacterService:Get(player)
	local character = player.Character
	local hum = Util.getHumanoid(character)
	local root = Util.getRoot(character)
	local def = Mounts[id]
	if not state or not hum or not root or hum.Health <= 0 or not def or state.mounted then
		return
	end
	if not table.find(self:Available(player), id) then
		Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = "You don't have that mount yet." })
		return
	end
	if state.grabbed then
		require(script.Parent.CombatService):ReleaseGrab(player)
	end
	state.mountRestore = { HipHeight = hum.HipHeight, JumpHeight = hum.JumpHeight, JumpPower = hum.JumpPower }
	local model, body, add = buildMount(id, def)
	-- body sits under the rider; legs reach down to the ground
	local riderOffset = 3
	local rootHeight = state.mountRestore.HipHeight + root.Size.Y / 2 + def.HipHeight
	local bottom = rootHeight - riderOffset - def.Size.Y / 2
	if not def.Flying and bottom > 0.5 then
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				add("Leg", Vector3.new(def.Size.X * 0.25, bottom, def.Size.X * 0.25), CFrame.new(sx * def.Size.X * 0.32, -def.Size.Y / 2 - bottom / 2, sz * def.Size.Z * 0.35), def.Color:Lerp(Color3.new(0, 0, 0), 0.3))
			end
		end
	end
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = body
	weld.C0 = CFrame.new(0, -riderOffset, 0.4)
	weld.Parent = body
	body.CFrame = root.CFrame * weld.C0
	-- 3D model: saddle under the rider's hips, hooves on the ground (keeps the greybox if not imported)
	pcall(function()
		local hipY = root.Position.Y - root.Size.Y / 2
		local groundY = root.Position.Y - rootHeight
		local seat = CFrame.new(body.Position.X, hipY - 0.3, body.Position.Z)
		Visuals.dressCreature(model, VisualConfig.Mounts[id], { root = body, seat = seat, groundY = groundY })
	end)
	model.Parent = character
	hum.HipHeight = state.mountRestore.HipHeight + def.HipHeight
	hum.WalkSpeed = def.Speed
	hum.UseJumpPower = true
	hum.JumpPower = def.JumpPower
	state.mounted = id
	state.mountModel = model
	state.mountDrain = def.GallopStaminaPerSec
	player:SetAttribute("Mounted", id)
	FxService:Emit("Mount", { P = player, Id = id, Pos = root.Position })
	local profile = DataService:Get(player)
	if profile and profile.activeMount ~= id then
		profile.activeMount = id
		DataService:MarkDirty(player)
	end
end

function MountService:Dismount(player)
	local state = CharacterService:Get(player)
	if not state or not state.mounted then
		return
	end
	local hum = Util.getHumanoid(player.Character)
	FxService:Emit("Dismount", { P = player, Id = state.mounted, Pos = Util.getRoot(player.Character) and Util.getRoot(player.Character).Position })
	if state.mountModel then
		state.mountModel:Destroy()
	end
	if hum and state.mountRestore then
		hum.HipHeight = state.mountRestore.HipHeight
		hum.JumpPower = state.mountRestore.JumpPower
		hum.JumpHeight = state.mountRestore.JumpHeight
		hum.UseJumpPower = false
		hum.WalkSpeed = 16
		hum.PlatformStand = false
	end
	state.mounted = nil
	state.mountModel = nil
	player:SetAttribute("Mounted", nil)
end

function MountService:Whistle(player, id)
	local state = CharacterService:Get(player)
	if not state then
		return
	end
	if state.mounted then
		self:Dismount(player)
		return
	end
	local available = self:Available(player)
	if #available == 0 then
		Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = "You have no mount. Tame a wild horse north of Millbrook." })
		return
	end
	local profile = DataService:Get(player)
	if type(id) ~= "string" or not table.find(available, id) then
		id = (profile and table.find(available, profile.activeMount)) and profile.activeMount or available[1]
	end
	FxService:Emit("Whistle", { P = player, Id = id })
	self:Mount(player, id)
end

function MountService:MountAttack(player)
	local state = CharacterService:Get(player)
	local root = Util.getRoot(player.Character)
	local def = state and state.mounted and Mounts[state.mounted]
	if not def or not root then
		return
	end
	local now = os.clock()
	if now < (state.mountAttackReady or 0) then
		return
	end
	state.mountAttackReady = now + def.Attack.Cooldown
	local stats = CharacterService:GetStats(player)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local center = root.Position + (look.Magnitude > 0 and look.Unit or Vector3.zero) * (def.Attack.Radius * 0.6)
	if def.Flying then
		center = root.Position + look * 6 - Vector3.new(0, 10, 0)
	end
	local hits = {}
	for _, e in EnemyService:QueryRadius(center, def.Attack.Radius) do
		local dealt = EnemyService:Damage(e, def.Attack.Damage * stats.Damage * stats.WeaponPower, {
			player = player, stagger = def.Attack.Knockdown and 1.8 or 0.4, knockback = def.Attack.Knockdown and 55 or 20, direction = look,
			burn = def.Flying,
		})
		table.insert(hits, { Position = e.root.Position, Damage = dealt, Heavy = def.Attack.Knockdown })
	end
	if #hits > 0 then
		CharacterService:MarkCombat(player)
		Remotes.get("HitFeedback"):FireClient(player, hits)
	end
	Remotes.get("CombatState"):FireClient(player, { MountAttack = def.Attack.Name })
	FxService:Emit("MountAttack", { P = player, Id = state.mounted, Pos = center, Radius = def.Attack.Radius })
end

-- Wild mounts + taming ----------------------------------------------------------------------
local function spawnWild(spot)
	local id = spot:GetAttribute("Mount") or "Horse"
	local def = Mounts[id]
	if not def then
		return
	end
	local model, body, add = buildMount(id, def)
	model.Name = "Wild " .. def.Name
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			add("Leg", Vector3.new(def.Size.X * 0.25, 3.5, def.Size.X * 0.25), CFrame.new(sx * def.Size.X * 0.32, -def.Size.Y / 2 - 1.75, sz * def.Size.Z * 0.35), def.Color:Lerp(Color3.new(0, 0, 0), 0.3))
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
		end
	end
	body.Anchored = true
	body.CanCollide = true
	model:PivotTo(CFrame.new(spot.Position + Vector3.new(0, 3.5 + def.Size.Y / 2, 0)) * CFrame.Angles(0, math.random() * 6, 0))
	pcall(function()
		local cf, size = model:GetBoundingBox()
		Visuals.dressCreature(model, VisualConfig.WildMounts[id] or VisualConfig.Mounts[id], {
			root = body, seat = CFrame.new(body.Position + Vector3.new(0, def.Size.Y / 2, 0)), groundY = cf.Position.Y - size.Y / 2,
		})
	end)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Tame"
	prompt.ObjectText = "Wild " .. def.Name
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	model.Parent = workspace
	prompt.Triggered:Connect(function(player)
		local profile = DataService:Get(player)
		if not profile then
			return
		end
		if profile.mounts[id] then
			Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = "You already have a " .. def.Name .. ". Whistle with H." })
			return
		end
		if taming[player] then
			return
		end
		taming[player] = { started = os.clock(), spot = spot, mount = id, model = model }
		Remotes.get("MinigameStart"):FireClient(player, { Game = "Tame", Duration = Mounts.TameTime, Mount = id })
	end)
	-- gentle idle wander
	task.spawn(function()
		while model.Parent do
			task.wait(math.random(4, 9))
			if model.Parent then
				local offset = Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
				model:PivotTo(model:GetPivot() * CFrame.Angles(0, math.rad(math.random(-60, 60)), 0) + offset * 0.5)
			end
		end
	end)
end

function MountService:Start()
	for _, s in CollectionService:GetTagged("WildMount") do
		spawnWild(s)
	end
	CollectionService:GetInstanceAddedSignal("WildMount"):Connect(spawnWild)

	Remotes.get("TameResult").OnServerEvent:Connect(function(player, success)
		local t = taming[player]
		taming[player] = nil
		if not t then
			return
		end
		local root = Util.getRoot(player.Character)
		local elapsed = os.clock() - t.started
		if success ~= true or elapsed < Mounts.TameTime - 1 or not root or (root.Position - t.spot.Position).Magnitude > 40 then
			Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = "The horse bucked you off. Try again." })
			return
		end
		local profile = DataService:Get(player)
		if not profile then
			return
		end
		profile.mounts[t.mount] = true
		if profile.activeMount == "" then
			profile.activeMount = t.mount
		end
		DataService:MarkDirty(player)
		EventBus.Tamed:Fire(player, t.mount)
		Remotes.get("Notify"):FireClient(player, { Kind = "Unlock", Text = "Tamed a " .. Mounts[t.mount].Name .. "! Press H to whistle." })
		-- the wild one runs off and comes back later
		if t.model.Parent then
			t.model.Parent = nil
			task.delay(90, function()
				t.model.Parent = workspace
			end)
		end
	end)
	Remotes.get("Whistle").OnServerEvent:Connect(function(player, id)
		self:Whistle(player, id)
	end)
	Remotes.get("Dismount").OnServerEvent:Connect(function(player)
		self:Dismount(player)
	end)
	Remotes.get("Sprint").OnServerEvent:Connect(function(player)
		-- CharacterService stores the sprint flag; apply mount speed right away
		task.defer(function()
			self:_applySpeed(player)
		end)
	end)
	Players.PlayerRemoving:Connect(function(p)
		taming[p] = nil
	end)
	while true do
		task.wait(0.25)
		for _, p in Players:GetPlayers() do
			self:_applySpeed(p)
		end
	end
end

function MountService:_applySpeed(player)
	local state = CharacterService:Get(player)
	if not state or not state.mounted then
		return
	end
	local def = Mounts[state.mounted]
	local hum = Util.getHumanoid(player.Character)
	if hum and def then
		local gallop = state.sprinting and state.stamina > 1
		hum.WalkSpeed = gallop and def.GallopSpeed or def.Speed
	end
end

return MountService
