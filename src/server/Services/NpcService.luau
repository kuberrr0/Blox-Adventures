--!nonstrict
-- Story NPCs: spawns them, handles talking (quest progress, side-quest offers) and the merchant shop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Util = require(Shared.Util)
local Remotes = require(Shared.Remotes)
local Npcs = require(Shared.Config.Npcs)
local Quests = require(Shared.Config.Quests)
local Items = require(Shared.Config.Items)
local Regions = require(Shared.Config.Regions)
local Enemies = require(Shared.Config.Enemies)
local Visuals = require(Shared.Visuals)
local VisualConfig = require(Shared.Config.Visuals)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local EnemyService = require(script.Parent.EnemyService)
local EventBus = require(script.Parent.EventBus)

local NpcService = {}
NpcService.Models = {}

local TALK_RANGE = 16
local folder

function NpcService:Position(npcId)
	local def = Npcs[npcId]
	local base = def and Regions.Markers[def.Marker]
	return base and (base + def.Offset) or nil
end

local function buildNpc(id, def)
	local pos = NpcService:Position(id)
	if not pos then
		return
	end
	local model
	if def.Board then
		model = Instance.new("Model")
		local board = Util.part({ Name = "Head", Size = Vector3.new(5, 4, 0.5), CFrame = CFrame.new(pos + Vector3.new(0, 4, -8)), Color = Color3.fromRGB(120, 90, 60), Material = Enum.Material.WoodPlanks })
		board.Parent = model
		model.PrimaryPart = board
	else
		local desc = Instance.new("HumanoidDescription")
		desc.TorsoColor = def.Color
		desc.LeftLegColor = def.Color:Lerp(Color3.new(0, 0, 0), 0.4)
		desc.RightLegColor = def.Color:Lerp(Color3.new(0, 0, 0), 0.4)
		local skin = Color3.fromRGB(210, 170, 140)
		desc.HeadColor, desc.LeftArmColor, desc.RightArmColor = skin, skin, skin
		local ok, m = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		if not ok then
			warn("[NpcService] rig failed", m)
			return
		end
		model = m
		local hum = model:FindFirstChildOfClass("Humanoid")
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		model.HumanoidRootPart.Anchored = true
		model:PivotTo(CFrame.new(pos + Vector3.new(0, 3, 0)))
	end
	model.Name = def.Name
	model:SetAttribute("NpcId", id)
	pcall(function()
		if def.Board then
			Visuals.dressProp(model.PrimaryPart, "BountyBoard", { fit = "Stretch", parent = model })
		else
			Visuals.dressOutfit(model, VisualConfig.Npcs[id] or VisualConfig.Npcs.Default, { tint = def.Color })
		end
	end)
	local head = model:FindFirstChild("Head") or model.PrimaryPart
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(180, 24)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
	bb.MaxDistance = 70
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.TextColor3 = def.Recruit and Color3.fromRGB(255, 184, 77) or Color3.fromRGB(240, 232, 220)
	label.TextStrokeTransparency = 0.4
	label.Text = def.Name
	label.Parent = bb
	bb.Parent = head
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = def.Board and "Read" or "Talk"
	prompt.ObjectText = def.Name
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = model.PrimaryPart or head
	prompt.Triggered:Connect(function(player)
		NpcService:Talk(player, id)
	end)
	model.Parent = folder
	NpcService.Models[id] = model
end

local function enemiesNear(enemyId, pos, radius)
	for _, e in EnemyService.ByModel do
		if e.id == enemyId and not e.dead and (e.root.Position - pos).Magnitude <= radius then
			return true
		end
	end
	return false
end

function NpcService:Talk(player, npcId)
	local def = Npcs[npcId]
	local profile = DataService:Get(player)
	if not def or not profile then
		return
	end
	local QuestService = require(script.Parent.QuestService)
	local pos = self:Position(npcId)
	local text = def.Lines[1]
	local questId = QuestService:TalkQuestFor(player, npcId)
	if def.RequiresClear and questId and enemiesNear(def.RequiresClear, pos, 60) then
		local enemyName = Enemies[def.RequiresClear] and Enemies[def.RequiresClear].Name or "enemies"
		text = string.format("Help! Deal with the %ss first!", enemyName)
		questId = nil
	elseif questId then
		text = (def.QuestLines and def.QuestLines[questId]) or text
		EventBus.Talked:Fire(player, npcId)
	else
		EventBus.Talked:Fire(player, npcId)
	end
	local choices = {}
	for _, qid in def.Gives or {} do
		local q = Quests[qid]
		if q and not profile.quests.active[qid] and not profile.quests.completed[qid] then
			table.insert(choices, { Id = "quest:" .. qid, Text = "Quest: " .. q.Title })
		end
	end
	if def.Shop then
		local ids = {}
		for itemId in def.Shop do
			table.insert(ids, itemId)
		end
		table.sort(ids)
		for _, itemId in ids do
			table.insert(choices, { Id = "buy:" .. itemId, Text = string.format("Buy %s  (%d coins)", Items[itemId].Name, def.Shop[itemId]) })
		end
	end
	table.insert(choices, { Id = "bye", Text = "Goodbye" })
	Remotes.get("Dialogue"):FireClient(player, { Npc = npcId, Name = def.Name, Text = text, Choices = choices })
end

function NpcService:Choose(player, npcId, choiceId)
	local def = Npcs[npcId]
	local root = Util.getRoot(player.Character)
	local pos = self:Position(npcId)
	if not def or not root or not pos or (root.Position - pos).Magnitude > TALK_RANGE + 10 or type(choiceId) ~= "string" then
		return
	end
	local kind, arg = string.match(choiceId, "^(%a+):(.+)$")
	if kind == "quest" and table.find(def.Gives or {}, arg) then
		local q = Quests[arg]
		require(script.Parent.QuestService):StartQuest(player, arg)
		Remotes.get("Dialogue"):FireClient(player, { Npc = npcId, Name = def.Name, Text = q.Desc, Choices = { { Id = "bye", Text = "I'll see to it." } } })
	elseif kind == "buy" and def.Shop and def.Shop[arg] then
		if InventoryService:Pay(player, { Coins = def.Shop[arg] }) then
			InventoryService:Add(player, arg, 1, "shop")
		else
			Remotes.get("Notify"):FireClient(player, { Kind = "Warn", Text = "Not enough coins." })
		end
	end
end

function NpcService:Start()
	folder = Instance.new("Folder")
	folder.Name = "NPCs"
	folder.Parent = workspace
	for id, def in Npcs do
		task.spawn(buildNpc, id, def)
	end
	Remotes.get("DialogueChoice").OnServerEvent:Connect(function(player, npcId, choiceId)
		self:Choose(player, npcId, choiceId)
	end)
end

return NpcService
