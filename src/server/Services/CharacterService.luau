--!nonstrict
-- Per-player runtime state (stamina, buffs, combat flags), derived stats, character setup.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local CombatConfig = require(Shared.Config.Combat)
local Items = require(Shared.Config.Items)
local Skills = require(Shared.Config.Skills)
local Regions = require(Shared.Config.Regions)
local DataService = require(script.Parent.DataService)
local EventBus = require(script.Parent.EventBus)

local CharacterService = {}
CharacterService.State = {} -- [Player] = runtime state

local BASE_WALK = 16
local SPRINT_WALK = 24

local function newState()
	return {
		stamina = CombatConfig.MaxStamina,
		regenAt = 0,
		sprinting = false,
		gliding = false,
		glideEndedAt = 0,
		climbing = false,
		blocking = false,
		blockStart = 0,
		dodgeStart = -10,
		iframeUntil = 0,
		busyUntil = 0,
		comboIndex = 0,
		lastAttackEnd = 0,
		lastCombat = 0,
		buffs = {},
		grabbed = nil,
		riposteUntil = 0,
		lastStandAt = -100,
		mounted = nil, -- mount id while riding
		deathPos = nil,
	}
end

function CharacterService:Get(player)
	return self.State[player]
end

-- Derived stats from gear, tiers, skills and buffs.
function CharacterService:GetStats(player)
	local profile = DataService:Get(player)
	local state = self.State[player]
	local stats = {
		MaxHealth = 100, MaxStamina = CombatConfig.MaxStamina, Damage = 1, Defense = 0, DamageReduction = 0,
		StaminaRegen = 1, ColdResist = false, HookRange = 1, GlideEfficiency = 0, ClimbEfficiency = 0,
		FinisherThreshold = CombatConfig.FinisherHealthFraction, HeavyStagger = 0,
		Riposte = false, Burn = false, Wrestler = false, LastStand = false, Yank = false, Skyfall = false,
		WeaponType = "Fists", WeaponPower = 1,
	}
	if not profile then
		return stats
	end
	local eq = profile.equipped
	local weapon = eq.Weapon and Items[eq.Weapon]
	if weapon then
		stats.WeaponType = weapon.WeaponType
		stats.WeaponPower = weapon.Power * (1 + 0.2 * ((profile.tiers[eq.Weapon] or 1) - 1))
	end
	for _, slot in { "Head", "Chest", "Legs" } do
		local armor = eq[slot] and Items[eq[slot]]
		if armor then
			stats.Defense += armor.Defense * (1 + 0.2 * ((profile.tiers[eq[slot]] or 1) - 1))
			if armor.ColdResist then
				stats.ColdResist = true
			end
		end
	end
	for nodeId in profile.skills do
		local node = Skills.Nodes[nodeId]
		if node then
			for k, v in node.Effect do
				if type(v) == "number" then
					if k == "MaxHealth" or k == "MaxStamina" then
						stats[k] += v
					elseif k == "FinisherThreshold" then
						stats[k] = math.max(stats[k], v)
					else
						stats[k] = (stats[k] or 0) + v
					end
				else
					stats[k] = v
				end
			end
		end
	end
	if state then
		local now = os.clock()
		for stat, buff in state.buffs do
			if buff.expires > now then
				if stat == "ColdResist" then
					stats.ColdResist = true
				else
					stats[stat] = (stats[stat] or 0) + buff.amount
				end
			else
				state.buffs[stat] = nil
			end
		end
	end
	return stats
end

function CharacterService:AddBuff(player, stat, amount, duration)
	local state = self.State[player]
	if state then
		state.buffs[stat] = { amount = amount, expires = os.clock() + duration }
		player:SetAttribute("Buff_" .. stat, os.time() + duration)
		self:Refresh(player)
	end
end

function CharacterService:SpendStamina(player, amount)
	local state = self.State[player]
	if not state or state.stamina < amount then
		return false
	end
	state.stamina -= amount
	state.regenAt = os.clock() + CombatConfig.StaminaRegenDelay
	player:SetAttribute("Stamina", state.stamina)
	return true
end

function CharacterService:MarkCombat(player)
	local state = self.State[player]
	if state then
		state.lastCombat = os.clock()
		if not player:GetAttribute("InCombat") then
			player:SetAttribute("InCombat", true) -- music / idle stance on clients
		end
	end
end

function CharacterService:InCombat(player)
	local state = self.State[player]
	return state ~= nil and os.clock() - state.lastCombat < CombatConfig.OutOfCombatDelay
end

function CharacterService:RegionAt(pos: Vector3)
	for id, r in Regions do
		if type(r) == "table" and r.Center then
			local d = pos - r.Center
			if math.abs(d.X) <= r.Size / 2 and math.abs(d.Z) <= r.Size / 2 then
				return id, r
			end
		end
	end
	return nil, nil
end

-- Weapon visual welded to the right hand, with a trail toggled during swings.
local WEAPON_SHAPES = {
	Sword = Vector3.new(0.35, 0.35, 4),
	Greatsword = Vector3.new(0.6, 0.6, 6.5),
	Spear = Vector3.new(0.3, 0.3, 8.5),
}

function CharacterService:UpdateWeaponVisual(player)
	local character = player.Character
	local profile = DataService:Get(player)
	if not character or not profile then
		return
	end
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand then
		return
	end
	local old = character:FindFirstChild("WeaponModel")
	if old then
		old:Destroy()
	end
	local item = profile.equipped.Weapon and Items[profile.equipped.Weapon]
	if not item or not WEAPON_SHAPES[item.WeaponType] then
		return
	end
	local size = WEAPON_SHAPES[item.WeaponType]
	local blade = Instance.new("Part")
	blade.Name = "WeaponModel"
	blade.Size = size
	blade.Color = item.Color or Color3.new(0.8, 0.8, 0.8)
	blade.Material = Enum.Material.Metal
	blade.CanCollide = false
	blade.CanQuery = false
	blade.CanTouch = false
	blade.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = blade
	weld.C0 = CFrame.new(0, -0.3, -size.Z / 2 + 0.6)
	weld.Parent = blade
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0, size.Z / 2 - 0.8)
	a0.Parent = blade
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 0, -size.Z / 2)
	a1.Parent = blade
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.18
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 230, 180))
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.Enabled = false
	trail.Parent = blade
	blade.Parent = character
end

function CharacterService:SetTrail(player, on)
	local character = player.Character
	local w = character and character:FindFirstChild("WeaponModel")
	local trail = w and w:FindFirstChildOfClass("Trail")
	if trail then
		trail.Enabled = on
	end
end

-- Re-apply derived stats to the character.
function CharacterService:Refresh(player)
	local stats = self:GetStats(player)
	player:SetAttribute("MaxStamina", stats.MaxStamina)
	player:SetAttribute("WeaponType", stats.WeaponType)
	player:SetAttribute("HookRange", stats.HookRange)
	player:SetAttribute("GlideEfficiency", stats.GlideEfficiency)
	player:SetAttribute("ClimbEfficiency", stats.ClimbEfficiency)
	player:SetAttribute("Skyfall", stats.Skyfall)
	player:SetAttribute("Yank", stats.Yank)
	local profile = DataService:Get(player)
	if profile then
		player:SetAttribute("GearScore", Items.gearScore(profile.equipped, profile.tiers))
	end
	local hum = Util.getHumanoid(player.Character)
	if hum and hum.Health > 0 then
		local frac = hum.Health / math.max(hum.MaxHealth, 1)
		hum.MaxHealth = stats.MaxHealth
		hum.Health = math.clamp(frac * stats.MaxHealth, 1, stats.MaxHealth)
	end
end

function CharacterService:SetSprint(player, on)
	local state = self.State[player]
	if not state then
		return
	end
	state.sprinting = on and true or false
	if state.mounted then
		return -- MountService handles speed while riding
	end
	local hum = Util.getHumanoid(player.Character)
	if hum then
		hum.WalkSpeed = (state.sprinting and state.stamina > 0) and SPRINT_WALK or BASE_WALK
	end
end

local function onCharacter(player, character)
	local state = CharacterService.State[player]
	if not state then
		return
	end
	state.stamina = player:GetAttribute("MaxStamina") or CombatConfig.MaxStamina
	state.blocking = false
	state.grabbed = nil
	state.mounted = nil
	state.mountModel = nil
	state.sprinting = false
	state.gliding = false
	state.climbing = false
	player:SetAttribute("Mounted", nil)
	player:SetAttribute("Blocking", false)
	player:SetAttribute("Gliding", false)
	player:SetAttribute("Climbing", false)
	player:SetAttribute("Stamina", state.stamina)
	local hum = character:WaitForChild("Humanoid", 10)
	if not hum then
		return
	end
	hum.WalkSpeed = BASE_WALK
	DataService:WaitFor(player)
	CharacterService:Refresh(player)
	hum.Health = hum.MaxHealth
	CharacterService:UpdateWeaponVisual(player)

	-- respawn at the nearest lit lantern post to where we died
	if state.deathPos then
		local profile = DataService:Get(player)
		local best, bestDist
		for _, def in Regions.LanternPosts do
			if profile and profile.litPosts[def.Id] then
				local d = (def.Position - state.deathPos).Magnitude
				if not bestDist or d < bestDist then
					best, bestDist = def, d
				end
			end
		end
		state.deathPos = nil
		if best then
			task.defer(function()
				character:PivotTo(CFrame.new(best.Position + Vector3.new(4, 4, 4)))
			end)
		end
	end

	hum.Died:Connect(function()
		local root = Util.getRoot(character)
		state.deathPos = root and root.Position or nil
		local profile = DataService:Get(player)
		if profile then
			profile.stats.deaths += 1
		end
	end)
end

function CharacterService:Start()
	Players.RespawnTime = CombatConfig.RespawnTime
	local function added(player)
		self.State[player] = newState()
		player:SetAttribute("Stamina", CombatConfig.MaxStamina)
		player:SetAttribute("MaxStamina", CombatConfig.MaxStamina)
		player.CharacterAdded:Connect(function(c)
			onCharacter(player, c)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		task.spawn(added, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		self.State[p] = nil
	end)
	EventBus.ProfileChanged:Connect(function(player)
		self:Refresh(player)
	end)

	Remotes.get("Sprint").OnServerEvent:Connect(function(player, on)
		self:SetSprint(player, on == true)
	end)
	Remotes.get("Glide").OnServerEvent:Connect(function(player, on)
		local state = self.State[player]
		if state then
			if state.gliding and not on then
				state.glideEndedAt = os.clock()
			end
			state.gliding = on == true
			player:SetAttribute("Gliding", state.gliding) -- other clients animate it
		end
	end)
	Remotes.get("Climb").OnServerEvent:Connect(function(player, on)
		local state = self.State[player]
		if state then
			state.climbing = on == true
			player:SetAttribute("Climbing", state.climbing)
		end
	end)
	Remotes.get("ToggleLantern").OnServerEvent:Connect(function(player)
		local root = Util.getRoot(player.Character)
		if not root then
			return
		end
		local light = root:FindFirstChild("Lantern")
		if light then
			light.Enabled = not light.Enabled
		else
			light = Instance.new("PointLight")
			light.Name = "Lantern"
			light.Color = Color3.fromRGB(255, 190, 110)
			light.Range = 28
			light.Brightness = 1.6
			light.Shadows = true
			light.Parent = root
		end
	end)

	-- stamina + regen + cold loop
	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for player, state in self.State do
			local stats -- computed lazily
			local drain = 0
			local hum = Util.getHumanoid(player.Character)
			local moving = hum and hum.MoveDirection.Magnitude > 0.1
			if state.sprinting and moving then
				if state.mounted then
					drain += (state.mountDrain or 10)
				else
					drain += CombatConfig.SprintCost
				end
			end
			if state.gliding then
				stats = stats or self:GetStats(player)
				drain += 9 * (1 - stats.GlideEfficiency)
			end
			if state.climbing then
				stats = stats or self:GetStats(player)
				drain += 14 * (1 - stats.ClimbEfficiency)
			end
			if drain > 0 then
				state.stamina = math.max(0, state.stamina - drain * dt)
				state.regenAt = now + CombatConfig.StaminaRegenDelay
				if state.stamina <= 0 and state.sprinting then
					self:SetSprint(player, false)
				end
			elseif now >= state.regenAt and not state.blocking then
				stats = stats or self:GetStats(player)
				local max = stats.MaxStamina
				if state.stamina < max then
					state.stamina = math.min(max, state.stamina + CombatConfig.StaminaRegen * stats.StaminaRegen * dt)
				end
			end
			if math.abs((player:GetAttribute("Stamina") or 0) - state.stamina) > 0.5 then
				player:SetAttribute("Stamina", state.stamina)
			end
		end
		accum += dt
		if accum >= 1 then
			accum = 0
			for player, state in self.State do
				local character = player.Character
				local hum = Util.getHumanoid(character)
				local root = Util.getRoot(character)
				if hum and root and hum.Health > 0 then
					local regionId, region = self:RegionAt(root.Position)
					if player:GetAttribute("Region") ~= (regionId or "") then
						player:SetAttribute("Region", regionId or "")
					end
					local stats = self:GetStats(player)
					local freezing = region and region.Cold and not stats.ColdResist
					player:SetAttribute("Freezing", freezing and true or false)
					if player:GetAttribute("InCombat") and now - state.lastCombat > CombatConfig.OutOfCombatDelay then
						player:SetAttribute("InCombat", false)
					end
					if freezing then
						hum:TakeDamage(2)
					elseif now - state.lastCombat > CombatConfig.OutOfCombatDelay and hum.Health < hum.MaxHealth then
						hum.Health = math.min(hum.MaxHealth, hum.Health + CombatConfig.BaseSelfHealPerSecond)
					end
				end
			end
		end
	end)
end

return CharacterService
