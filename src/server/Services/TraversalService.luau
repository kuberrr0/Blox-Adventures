--!nonstrict
-- Server side of traversal: Lantern Posts (light + fast travel), Chainhook yank, Skyfall slam, glider visual.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local Regions = require(Shared.Config.Regions)
local DataService = require(script.Parent.DataService)
local CharacterService = require(script.Parent.CharacterService)
local EnemyService = require(script.Parent.EnemyService)
local FxService = require(script.Parent.FxService)

local TraversalService = {}

local HOOK_RANGE = 60
local SKYFALL_DAMAGE = 35
local SKYFALL_RADIUS = 12

local postsById = {}

local function postPosition(id)
	local model = postsById[id]
	if model and model.PrimaryPart then
		return model.PrimaryPart.Position
	end
	for _, def in Regions.LanternPosts do
		if def.Id == id then
			return def.Position
		end
	end
	return nil
end

local function setupPost(model)
	local id = model:GetAttribute("PostId")
	if not id then
		return
	end
	postsById[id] = model
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not anchor then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LanternPrompt"
	prompt.ActionText = "Lantern Post"
	prompt.ObjectText = model:GetAttribute("PostName") or id
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	prompt.Triggered:Connect(function(player)
		local profile = DataService:Get(player)
		if not profile then
			return
		end
		if not profile.litPosts[id] then
			profile.litPosts[id] = true
			DataService:MarkDirty(player)
			Remotes.get("Notify"):FireClient(player, { Kind = "Unlock", Text = "Lantern lit: " .. (model:GetAttribute("PostName") or id) .. ". Fast travel unlocked." })
			Remotes.get("LanternPostLit"):FireClient(player, { Lit = id })
			FxService:Emit("LanternLit", { P = player, Pos = anchor.Position })
		else
			Remotes.get("LanternPostLit"):FireClient(player, { Open = true, From = id })
		end
	end)
end

function TraversalService:FastTravel(player, id)
	local profile = DataService:Get(player)
	local character = player.Character
	if not profile or not Util.isAlive(character) then
		return false, "Not ready."
	end
	if type(id) ~= "string" or not profile.litPosts[id] then
		return false, "That lantern isn't lit yet."
	end
	if CharacterService:InCombat(player) then
		return false, "Can't travel during combat."
	end
	local pos = postPosition(id)
	if not pos then
		return false, "Unknown post."
	end
	local state = CharacterService:Get(player)
	if state and state.grabbed then
		require(script.Parent.CombatService):ReleaseGrab(player)
	end
	character:PivotTo(CFrame.new(pos + Vector3.new(5, 4, 5)))
	return true
end

local function yank(player, model)
	local stats = CharacterService:GetStats(player)
	if not stats.Yank then
		return
	end
	local root = Util.getRoot(player.Character)
	local e = typeof(model) == "Instance" and EnemyService:Get(model)
	if not root or not e or e.dead or e.cfg.Boss or not e.cfg.Grabbable then
		return
	end
	local range = HOOK_RANGE * stats.HookRange
	local offset = root.Position - e.root.Position
	if offset.Magnitude > range then
		return
	end
	EnemyService:Stagger(e, 1.2)
	FxService:Emit("Chain", { P = player, To = e.root.Position, Yank = true })
	e.root.AssemblyLinearVelocity = offset.Unit * math.min(90, offset.Magnitude * 3) + Vector3.new(0, 18, 0)
	CharacterService:MarkCombat(player)
end

local function glideVisual(player, on)
	local character = player.Character
	local torso = character and (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso"))
	if not torso then
		return
	end
	local old = character:FindFirstChild("Ashcloak")
	if old then
		old:Destroy()
	end
	if not on then
		return
	end
	local cloak = Instance.new("Part")
	cloak.Name = "Ashcloak"
	cloak.Size = Vector3.new(9, 0.2, 3.5)
	cloak.Color = Color3.fromRGB(70, 55, 50)
	cloak.Material = Enum.Material.Fabric
	cloak.CanCollide = false
	cloak.CanQuery = false
	cloak.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0 = torso
	weld.Part1 = cloak
	weld.C0 = CFrame.new(0, 1.2, 0.8) * CFrame.Angles(math.rad(-10), 0, 0)
	weld.Parent = cloak
	cloak.Parent = character
end

function TraversalService:Start()
	for _, m in CollectionService:GetTagged("LanternPost") do
		setupPost(m)
	end
	CollectionService:GetInstanceAddedSignal("LanternPost"):Connect(setupPost)

	Remotes.get("FastTravel").OnServerInvoke = function(player, id)
		return self:FastTravel(player, id)
	end
	Remotes.get("Chainhook").OnServerEvent:Connect(function(player, data)
		if type(data) == "table" and data.Kind == "Enemy" then
			yank(player, data.Model)
		elseif type(data) == "table" and data.Kind == "Point" and typeof(data.Pos) == "Vector3" then
			-- cosmetic only: show the chain to other players
			local root = Util.getRoot(player.Character)
			if root and (root.Position - data.Pos).Magnitude < 250 then
				FxService:Emit("Chain", { P = player, To = data.Pos })
			end
		end
	end)
	Remotes.get("Glide").OnServerEvent:Connect(function(player, on)
		glideVisual(player, on == true)
	end)
	Remotes.get("SkyfallLand").OnServerEvent:Connect(function(player, phase)
		local state = CharacterService:Get(player)
		local stats = CharacterService:GetStats(player)
		if not state or not stats.Skyfall then
			return
		end
		if phase == "start" then
			if state.gliding or os.clock() - state.glideEndedAt < 1 then
				state.skyfallArmed = os.clock()
			end
		elseif phase == "land" and state.skyfallArmed and os.clock() - state.skyfallArmed < 8 then
			state.skyfallArmed = nil
			local root = Util.getRoot(player.Character)
			if not root then
				return
			end
			FxService:Emit("Skyfall", { P = player, Pos = root.Position - Vector3.new(0, 2.5, 0), Radius = SKYFALL_RADIUS })
			local hits = {}
			for _, e in EnemyService:QueryRadius(root.Position, SKYFALL_RADIUS) do
				local dir = e.root.Position - root.Position
				local dealt = EnemyService:Damage(e, SKYFALL_DAMAGE * stats.Damage, { player = player, stagger = 1.5, knockback = 50, direction = dir, heavy = true })
				table.insert(hits, { Position = e.root.Position, Damage = dealt, Heavy = true })
			end
			if #hits > 0 then
				CharacterService:MarkCombat(player)
				Remotes.get("HitFeedback"):FireClient(player, hits)
			end
		end
	end)
end

return TraversalService
