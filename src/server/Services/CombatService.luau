--!nonstrict
-- Server-authoritative player combat: light/heavy combos, bow, block/parry, dodge i-frames,
-- grab/slam/throw, finishers, and damage to players.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local Config = require(Shared.Config.Combat)
local Items = require(Shared.Config.Items)
local DataService = require(script.Parent.DataService)
local CharacterService = require(script.Parent.CharacterService)
local EnemyService = require(script.Parent.EnemyService)
local EventBus = require(script.Parent.EventBus)
local FxService = require(script.Parent.FxService)

local CombatService = {}

local HitFeedback, CombatState

local function flatLook(root)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	return look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
end

local function canAct(player)
	local state = CharacterService:Get(player)
	local character = player.Character
	if not state or not Util.isAlive(character) then
		return nil
	end
	return state, Util.getRoot(character), Util.getHumanoid(character)
end

local function feedback(player, hits)
	if #hits > 0 then
		HitFeedback:FireClient(player, hits)
	end
end

-- Damage the enemies in a box in front of the player.
local function strike(player, root, step, opts)
	local stats = CharacterService:GetStats(player)
	local state = CharacterService:Get(player)
	local look = flatLook(root)
	local center = root.Position + look * (step.Range / 2)
	local cf = CFrame.lookAt(center, center + look)
	local size = Vector3.new(step.Width, 8, step.Range + 1)
	local hits = {}
	for _, e in EnemyService:QueryBox(cf, size) do
		local dmg = step.Damage * stats.WeaponPower * stats.Damage
		local crit = false
		if os.clock() < state.riposteUntil and stats.Riposte then
			dmg *= 2
			crit = true
		end
		if EnemyService:IsStaggered(e) then
			dmg *= 1.25
		end
		local stagger = step.Stagger
		if stagger and stats.HeavyStagger > 0 and opts.heavy then
			stagger += stats.HeavyStagger
		end
		local dealt = EnemyService:Damage(e, dmg, {
			player = player, stagger = stagger, knockback = step.Knockback, direction = look,
			heavy = opts.heavy, burn = opts.burn, crit = crit,
		})
		table.insert(hits, { Position = e.root.Position, Damage = dealt, Crit = crit, Heavy = opts.heavy })
	end
	if #hits > 0 then
		CharacterService:MarkCombat(player)
	end
	feedback(player, hits)
	return hits
end

function CombatService:Attack(player, kind, payload)
	local state, root = canAct(player)
	if not state then
		return
	end
	local now = os.clock()
	if state.grabbed then
		if kind == "Light" then
			self:Slam(player)
		else
			self:Throw(player)
		end
		return
	end
	if state.mounted then
		local module = script.Parent:FindFirstChild("MountService")
		if module then
			require(module):MountAttack(player)
		end
		return
	end
	if now < state.busyUntil or state.blocking then
		return
	end
	local stats = CharacterService:GetStats(player)

	if kind == "Bow" then
		self:FireBow(player, state, root, payload)
		return
	end

	local weapon = Config.Weapons[stats.WeaponType] or Config.Weapons.Fists
	local step, comboIndex
	if kind == "Heavy" then
		step = weapon.Heavy
		comboIndex = 0
	else
		if now - state.lastAttackEnd > Config.ComboResetTime then
			state.comboIndex = 0
		end
		state.comboIndex = state.comboIndex % #weapon.Light + 1
		comboIndex = state.comboIndex
		step = weapon.Light[comboIndex]
	end
	if not CharacterService:SpendStamina(player, step.Stamina) then
		return
	end
	state.busyUntil = now + step.Windup + step.Recovery * 0.7
	state.lastAttackEnd = now + step.Windup + step.Recovery
	CharacterService:MarkCombat(player)
	CombatState:FireClient(player, { Swing = comboIndex, Heavy = kind == "Heavy", Windup = step.Windup })
	FxService:Emit("Swing", { P = player, Heavy = kind == "Heavy", Combo = comboIndex, Windup = step.Windup, Weapon = stats.WeaponType })

	task.delay(step.Windup, function()
		if not Util.isAlive(player.Character) then
			return
		end
		CharacterService:SetTrail(player, true)
		local isFinal = kind == "Light" and comboIndex == #weapon.Light
		strike(player, root, step, { heavy = kind == "Heavy", burn = isFinal and stats.Burn })
		task.delay(0.2, function()
			CharacterService:SetTrail(player, false)
		end)
	end)
end

function CombatService:FireBow(player, state, root, payload)
	local profile = DataService:Get(player)
	if not profile or not profile.equipped.Bow then
		Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = "No bow equipped. Craft one at the forge." })
		return
	end
	local bow = Config.Bow
	if os.clock() < (state.bowReadyAt or 0) then
		return
	end
	if not CharacterService:SpendStamina(player, bow.Stamina) then
		return
	end
	state.bowReadyAt = os.clock() + bow.Cooldown
	local dir = typeof(payload) == "table" and typeof(payload.Direction) == "Vector3" and payload.Direction or root.CFrame.LookVector
	if dir.Magnitude < 0.01 then
		return
	end
	dir = dir.Unit
	local charge = typeof(payload) == "table" and tonumber(payload.Charge) or 0
	charge = math.clamp(charge, 0, 1)
	local item = Items[profile.equipped.Bow]
	local tier = profile.tiers[profile.equipped.Bow] or 1
	local stats = CharacterService:GetStats(player)
	local dmg = (bow.Damage + (bow.HeavyDamage - bow.Damage) * charge) * item.Power * (1 + 0.2 * (tier - 1)) * stats.Damage
	local head = player.Character:FindFirstChild("Head") or root
	local origin = head.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character }
	local result = workspace:Raycast(origin, dir * bow.Range, params)
	local endPos = result and result.Position or origin + dir * bow.Range
	-- arrow tracer
	local dist = (endPos - origin).Magnitude
	local tracer = Instance.new("Part")
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = Color3.fromRGB(255, 230, 170)
	tracer.Size = Vector3.new(0.15, 0.15, dist)
	tracer.CFrame = CFrame.lookAt(origin, endPos) * CFrame.new(0, 0, -dist / 2)
	tracer.Parent = workspace
	Debris:AddItem(tracer, 0.12)
	FxService:Emit("Bow", { P = player, From = origin, To = endPos, Charge = charge })
	CharacterService:MarkCombat(player)
	if result then
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		local e = model and EnemyService:Get(model)
		if e then
			local headshot = result.Instance.Name == "Head"
			local dealt = EnemyService:Damage(e, dmg * (headshot and 1.5 or 1), { player = player, poise = dmg * 0.5, crit = headshot, arrow = true })
			feedback(player, { { Position = result.Position, Damage = dealt, Crit = headshot } })
		end
	end
end

function CombatService:Dodge(player, direction)
	local state = canAct(player)
	if not state or state.grabbed then
		return
	end
	local now = os.clock()
	if now - state.dodgeStart < Config.DodgeCooldown then
		return
	end
	if not CharacterService:SpendStamina(player, Config.DodgeCost) then
		return
	end
	state.dodgeStart = now
	state.iframeUntil = now + Config.DodgeIFrames
	state.busyUntil = math.max(state.busyUntil, now + 0.25)
	state.blocking = false
	FxService:Emit("Dodge", { P = player, Dir = typeof(direction) == "Vector3" and direction or nil })
end

function CombatService:SetBlock(player, on)
	local state = canAct(player)
	if not state then
		return
	end
	if on and not state.blocking and not state.grabbed then
		state.blocking = true
		state.blockStart = os.clock()
	elseif not on then
		state.blocking = false
	end
	player:SetAttribute("Blocking", state.blocking)
end

-- Grab --------------------------------------------------------------------------------------
function CombatService:Grab(player)
	local state, root = canAct(player)
	if not state or state.grabbed or state.mounted or os.clock() < state.busyUntil then
		return
	end
	local stats = CharacterService:GetStats(player)
	local look = flatLook(root)
	local best, bestDist
	for _, e in EnemyService:QueryRadius(root.Position + look * 3, Config.GrabRange) do
		if e.cfg.Grabbable and not e.grabbedBy and e.hum.Health > 0 then
			local frac = e.hum.Health / e.hum.MaxHealth
			if EnemyService:IsStaggered(e) or frac <= 0.5 or not e.busy then
				local d = (e.root.Position - root.Position).Magnitude
				if not bestDist or d < bestDist then
					best, bestDist = e, d
				end
			end
		end
	end
	if not best then
		return
	end
	if not stats.Wrestler and not CharacterService:SpendStamina(player, Config.GrabCost) then
		return
	end
	best.grabbedBy = player
	best.busy = true
	best.hum.PlatformStand = true
	for _, d in best.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = true
			d.CanCollide = false
		end
	end
	local weld = Instance.new("Weld")
	weld.Name = "GrabWeld"
	weld.Part0 = root
	weld.Part1 = best.root
	weld.C0 = CFrame.new(0, 0.5, -3.5) * CFrame.Angles(0, math.pi, 0)
	weld.Parent = best.root
	state.grabbed = best
	state.grabAt = os.clock()
	CharacterService:MarkCombat(player)
	CombatState:FireClient(player, { Grab = true })
	FxService:Emit("Grab", { P = player })
	-- auto-throw after 3 seconds
	task.delay(3, function()
		if state.grabbed == best and state.grabAt and os.clock() - state.grabAt >= 2.9 then
			self:Throw(player)
		end
	end)
end

function CombatService:ReleaseGrab(player)
	local state = CharacterService:Get(player)
	if not state or not state.grabbed then
		return nil
	end
	local e = state.grabbed
	state.grabbed = nil
	state.grabAt = nil
	if e.model.Parent then
		local weld = e.root:FindFirstChild("GrabWeld")
		if weld then
			weld:Destroy()
		end
		for _, d in e.model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Massless = d.Name == "EnemyWeapon"
				if d.Name == "HumanoidRootPart" then
					d.CanCollide = true
				end
			end
		end
		e.hum.PlatformStand = false
		pcall(function()
			e.root:SetNetworkOwner(nil)
		end)
	end
	e.grabbedBy = nil
	e.busy = false
	CombatState:FireClient(player, { Grab = false })
	return e
end

function CombatService:Throw(player)
	local state, root = canAct(player)
	if not state or not state.grabbed then
		return
	end
	local e = self:ReleaseGrab(player)
	if not e or e.dead then
		return
	end
	local look = flatLook(root)
	local stats = CharacterService:GetStats(player)
	e.root.CFrame = root.CFrame * CFrame.new(0, 1, -5)
	e.root.AssemblyLinearVelocity = look * 70 + Vector3.new(0, 30, 0)
	FxService:Emit("Throw", { P = player })
	local hits = {}
	local dealt = EnemyService:Damage(e, Config.ThrowDamage * stats.Damage, { player = player, stagger = 1.5 })
	table.insert(hits, { Position = e.root.Position, Damage = dealt, Heavy = true })
	-- thrown body bowls over others in the path
	task.delay(0.35, function()
		if not e.root.Parent then
			return
		end
		for _, other in EnemyService:QueryRadius(e.root.Position, 6) do
			if other ~= e then
				local d = EnemyService:Damage(other, Config.ThrowDamage * 0.6 * stats.Damage, { player = player, stagger = 1.2, knockback = 40, direction = look })
				feedback(player, { { Position = other.root.Position, Damage = d } })
			end
		end
	end)
	feedback(player, hits)
end

function CombatService:Slam(player)
	local state, root = canAct(player)
	if not state or not state.grabbed then
		return
	end
	local e = self:ReleaseGrab(player)
	if not e or e.dead then
		return
	end
	local stats = CharacterService:GetStats(player)
	e.root.CFrame = root.CFrame * CFrame.new(0, -1, -3)
	FxService:Emit("Slam", { P = player, Pos = e.root.Position, Wide = stats.Wrestler })
	local hits = {}
	local dealt = EnemyService:Damage(e, Config.SlamDamage * stats.Damage, { player = player, stagger = 2.0 })
	table.insert(hits, { Position = e.root.Position, Damage = dealt, Heavy = true })
	if stats.Wrestler then
		for _, other in EnemyService:QueryRadius(root.Position, 10) do
			if other ~= e then
				local d = EnemyService:Damage(other, Config.SlamDamage * 0.5 * stats.Damage, { player = player, stagger = 1.0, knockback = 30, direction = (other.root.Position - root.Position) })
				table.insert(hits, { Position = other.root.Position, Damage = d })
			end
		end
	end
	feedback(player, hits)
end

-- Finisher ----------------------------------------------------------------------------------
function CombatService:Finisher(player)
	local state, root = canAct(player)
	if not state or state.grabbed or os.clock() < state.busyUntil then
		return
	end
	local stats = CharacterService:GetStats(player)
	local best
	for _, e in EnemyService:QueryRadius(root.Position, 8) do
		local frac = e.hum.Health / e.hum.MaxHealth
		if not e.cfg.Boss and (frac <= stats.FinisherThreshold or EnemyService:IsStaggered(e) and frac <= stats.FinisherThreshold + 0.15) then
			best = e
			break
		end
	end
	if not best then
		return
	end
	local now = os.clock()
	state.busyUntil = now + Config.FinisherTime
	state.iframeUntil = now + Config.FinisherTime
	EnemyService:Stagger(best, Config.FinisherTime + 0.2)
	CombatState:FireClient(player, { Finisher = true, Target = best.model })
	FxService:Emit("Finisher", { P = player, Target = best.model, Time = Config.FinisherTime })
	task.delay(Config.FinisherTime * 0.6, function()
		if best.hum.Health > 0 then
			local weapon = Config.Weapons[stats.WeaponType] or Config.Weapons.Fists
			local dmg = weapon.Heavy.Damage * stats.WeaponPower * stats.Damage * Config.FinisherDamageMultiplier
			local dealt = EnemyService:Damage(best, math.max(dmg, best.hum.Health + 1), { player = player, crit = true, heavy = true, finisher = true })
			feedback(player, { { Position = best.root.Position, Damage = dealt, Crit = true, Heavy = true } })
		end
	end)
end

-- Damage to players -------------------------------------------------------------------------
-- opts: { enemy, unblockable, position }
function CombatService:DamagePlayer(player, amount, opts)
	local state, root, hum = canAct(player)
	if not state then
		return "none"
	end
	opts = opts or {}
	local now = os.clock()
	CharacterService:MarkCombat(player)

	-- dodge i-frames, perfect dodge
	if now < state.iframeUntil then
		if now - state.dodgeStart <= Config.PerfectDodgeWindow + 0.05 then
			state.riposteUntil = now + 1.5
			CombatState:FireClient(player, { PerfectDodge = true })
			FxService:Emit("PerfectDodge", { P = player })
		end
		return "dodged"
	end

	-- block / parry (only when facing the attacker)
	if state.blocking and not opts.unblockable and opts.position then
		local toSource = (opts.position - root.Position) * Vector3.new(1, 0, 1)
		local facing = toSource.Magnitude < 0.1 or toSource.Unit:Dot(flatLook(root)) > 0.2
		if facing then
			if now - state.blockStart <= Config.ParryWindow then
				state.riposteUntil = now + 1.5
				if opts.enemy then
					EnemyService:Stagger(opts.enemy, Config.ParryStagger)
				end
				CombatState:FireClient(player, { Parry = true })
				FxService:Emit("Parry", { P = player, Pos = root.Position:Lerp(opts.position, 0.35) + Vector3.new(0, 1, 0) })
				return "parried"
			end
			amount *= Config.BlockDamageMultiplier
			if not CharacterService:SpendStamina(player, Config.BlockStaminaPerHit) then
				-- guard break
				state.blocking = false
				player:SetAttribute("Blocking", false)
				state.busyUntil = now + 1.0
				CombatState:FireClient(player, { GuardBreak = true })
				FxService:Emit("GuardBreak", { P = player })
				amount /= Config.BlockDamageMultiplier
			else
				CombatState:FireClient(player, { Blocked = true })
				FxService:Emit("Block", { P = player, Pos = root.Position:Lerp(opts.position, 0.3) + Vector3.new(0, 1, 0) })
			end
		end
	end

	local stats = CharacterService:GetStats(player)
	amount *= 1 - math.min(0.6, stats.Defense / 60)
	amount *= 1 - math.clamp(stats.DamageReduction, 0, 0.5)
	if workspace:GetAttribute("IsNight") then
		amount *= 1.2
	end
	amount = math.max(1, math.floor(amount + 0.5))

	if amount >= hum.Health and stats.LastStand and now - state.lastStandAt > 60 then
		state.lastStandAt = now
		hum.Health = 1
		CombatState:FireClient(player, { LastStand = true })
		FxService:Emit("LastStand", { P = player })
		return "laststand"
	end
	-- getting hit drops a grabbed enemy
	if state.grabbed then
		self:ReleaseGrab(player)
	end
	hum.Health -= amount
	CombatState:FireClient(player, { Hurt = amount })
	FxService:Emit("Hurt", { P = player, Amount = amount, From = opts.position })
	return "hit"
end

function CombatService:Start()
	HitFeedback = Remotes.get("HitFeedback")
	CombatState = Remotes.get("CombatState")
	Remotes.get("Attack").OnServerEvent:Connect(function(player, kind, payload)
		if kind == "Light" or kind == "Heavy" or kind == "Bow" then
			self:Attack(player, kind, payload)
		end
	end)
	Remotes.get("Block").OnServerEvent:Connect(function(player, on)
		self:SetBlock(player, on == true)
	end)
	Remotes.get("Dodge").OnServerEvent:Connect(function(player, dir)
		self:Dodge(player, dir)
	end)
	Remotes.get("Grab").OnServerEvent:Connect(function(player)
		local state = CharacterService:Get(player)
		if state and state.grabbed then
			self:Throw(player)
		else
			self:Grab(player)
		end
	end)
	Remotes.get("Finisher").OnServerEvent:Connect(function(player)
		self:Finisher(player)
	end)

	-- boss bar: point each player's BossTarget at the boss they are fighting
	local lastEngaged = {}
	EventBus.BossEngaged:Connect(function(player, e)
		local value = player:FindFirstChild("BossTarget")
		if not value then
			value = Instance.new("ObjectValue")
			value.Name = "BossTarget"
			value.Parent = player
		end
		value.Value = e.model
		lastEngaged[player] = os.clock()
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for player, t in lastEngaged do
				if os.clock() - t > 4 or not player.Parent then
					local value = player.Parent and player:FindFirstChild("BossTarget")
					if value then
						value.Value = nil
					end
					lastEngaged[player] = nil
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		lastEngaged[p] = nil
	end)
end

return CombatService
