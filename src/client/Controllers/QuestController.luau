--!nonstrict
-- Quest tracker (top right), waypoint marker for the current objective, and the Quests menu tab.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared.Config.Quests)
local Npcs = require(Shared.Config.Npcs)
local Regions = require(Shared.Config.Regions)
local UI = require(script.Parent.Parent.UI.UI)
local ProfileController = require(script.Parent.ProfileController)
local MenuController = require(script.Parent.MenuController)
local T = UI.Theme

local player = Players.LocalPlayer
local QuestController = {}

local gui, tracker, trackerTitle, trackerBody
local waypointPart, waypointGui, waypointText
local tracked -- quest id
local targetPos -- Vector3 or nil

local function goal(obj)
	return obj.Count or 1
end

-- Main quest first, then any side quest.
local function pickTracked(profile)
	if tracked and profile.quests.active[tracked] then
		return tracked
	end
	local side
	for qid in profile.quests.active do
		if Quests[qid] and Quests[qid].Main then
			return qid
		end
		side = side or qid
	end
	return side
end

local function enemySpawnPos(enemyId)
	for _, s in CollectionService:GetTagged("EnemySpawn") do
		if s:GetAttribute("Enemy") == enemyId then
			return s.Position
		end
	end
	return nil
end

local function objectivePos(obj)
	if obj.Type == "Reach" then
		return Regions.Markers[obj.Marker]
	elseif obj.Type == "Talk" then
		local def = Npcs[obj.Npc]
		local base = def and Regions.Markers[def.Marker]
		return base and base + def.Offset or nil
	elseif obj.Type == "Kill" then
		return enemySpawnPos(obj.Enemy)
	elseif obj.Type == "Build" then
		return Regions.Markers.CampPlot
	elseif obj.Type == "Tame" then
		return Regions.Markers.WildHorses
	elseif obj.Type == "Fish" then
		return Regions.Markers.Pond
	elseif obj.Type == "Minigame" then
		return Regions.Markers.Millbrook
	end
	return nil
end

function QuestController:Refresh()
	local profile = ProfileController.Profile
	if not profile then
		return
	end
	tracked = pickTracked(profile)
	for _, c in trackerBody:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	targetPos = nil
	if not tracked then
		tracker.Visible = false
		return
	end
	local q = Quests[tracked]
	local entry = profile.quests.active[tracked]
	tracker.Visible = true
	local gs = player:GetAttribute("GearScore") or 0
	trackerTitle.Text = q.Title .. (q.RecommendedGear and string.format("  (gear %d/%d)", gs, q.RecommendedGear) or "")
	trackerTitle.TextColor3 = (q.RecommendedGear and gs < q.RecommendedGear) and T.Danger or T.Accent
	for i, obj in q.Objectives do
		local done = (entry.progress[i] or 0) >= goal(obj)
		local text = (done and "✓ " or "• ") .. obj.Text .. (goal(obj) > 1 and string.format("  %d/%d", entry.progress[i] or 0, goal(obj)) or "")
		UI.label({ LayoutOrder = i, Size = UDim2.new(1, 0, 0, 18), Text = text, TextSize = 14, TextColor3 = done and T.Muted or T.Text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = trackerBody })
		if not done and not targetPos then
			targetPos = objectivePos(obj)
		end
	end
end

local function renderQuests(parent, profile)
	local s = MenuController.scroller(parent)
	local o = 0
	local function nexto()
		o += 1
		return o
	end
	MenuController.header(s, nexto(), "Active")
	for qid, entry in profile.quests.active do
		local q = Quests[qid]
		if q then
			local parts = {}
			for i, obj in q.Objectives do
				local done = (entry.progress[i] or 0) >= goal(obj)
				table.insert(parts, (done and "✓ " or "") .. obj.Text)
			end
			MenuController.row(s, nexto(), (q.Main and "[Story] " or "") .. q.Title, table.concat(parts, "   "), {
				{ Text = tracked == qid and "Tracking" or "Track", Accent = tracked ~= qid, Disabled = tracked == qid, Click = function()
					tracked = qid
					QuestController:Refresh()
					MenuController:Render()
				end },
			})
		end
	end
	MenuController.header(s, nexto(), "Completed")
	for qid in profile.quests.completed do
		local q = Quests[qid]
		if q then
			MenuController.row(s, nexto(), q.Title, nil, nil)
		end
	end
end

function QuestController:Init()
	gui = UI.screen("Quests", 2)
	tracker = UI.frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 70), Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = T.Bg, BackgroundTransparency = 0.35, Corner = 8, Padding = 10, Visible = false, Parent = gui })
	UI.list(tracker, 4)
	trackerTitle = UI.label({ LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 20), Font = T.FontBold, TextSize = 16, TextColor3 = T.Accent, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = tracker })
	trackerBody = UI.frame({ LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = tracker })
	UI.list(trackerBody, 2)

	waypointPart = Instance.new("Part")
	waypointPart.Anchored = true
	waypointPart.CanCollide = false
	waypointPart.CanQuery = false
	waypointPart.Transparency = 1
	waypointPart.Size = Vector3.new(0.2, 0.2, 0.2)
	waypointPart.Parent = workspace.CurrentCamera
	waypointGui = UI.new("BillboardGui", { Size = UDim2.fromOffset(120, 46), AlwaysOnTop = true, ResetOnSpawn = false, Adornee = waypointPart, Enabled = false, Parent = player:WaitForChild("PlayerGui") })
	UI.frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(14, 14), Rotation = 45, BackgroundColor3 = T.Accent, Parent = waypointGui })
	waypointText = UI.label({ Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 22), TextSize = 14, Font = T.FontBold, TextStrokeTransparency = 0.4, Parent = waypointGui })

	MenuController:AddTab("Quests", renderQuests, 5)
end

function QuestController:Start()
	ProfileController.Changed:Connect(function()
		self:Refresh()
	end)
	player:GetAttributeChangedSignal("GearScore"):Connect(function()
		self:Refresh()
	end)
	self:Refresh()
	RunService.RenderStepped:Connect(function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if targetPos and root then
			local dist = (targetPos - root.Position).Magnitude
			waypointPart.Position = targetPos + Vector3.new(0, 8, 0)
			waypointText.Text = string.format("%dm", math.floor(dist))
			waypointGui.Enabled = dist > 12
		else
			waypointGui.Enabled = false
		end
	end)
end

return QuestController
