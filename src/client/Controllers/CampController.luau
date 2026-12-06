--!nonstrict
-- Draws your own Lantern Camp (each player sees their own camp), build prompts, recruits and the Camp menu tab.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Camp = require(Shared.Config.Camp)
local Regions = require(Shared.Config.Regions)
local Util = require(Shared.Util)
local UI = require(script.Parent.Parent.UI.UI)
local ProfileController = require(script.Parent.ProfileController)
local MenuController = require(script.Parent.MenuController)
local T = UI.Theme

local player = Players.LocalPlayer
local CampController = {}

local campFolder
local timerLabels = {}
local PLOT = Regions.Markers.CampPlot

local STATION_ORDER = { "Cookfire", "Forge", "TrainingDummy", "CommandTable", "Stable" }
local RECRUIT_SPOTS = {
	Odette = Vector3.new(-16, 0, 6), Bram = Vector3.new(16, 0, 6), Wren = Vector3.new(-6, 0, -20),
	Hale = Vector3.new(26, 0, -6), Isolde = Vector3.new(6, 0, -20),
}

local function part(parent, name, size, cf, color, material, props)
	local p = Util.part({ Name = name, Size = size, CFrame = cf, Color = color, Material = material or Enum.Material.SmoothPlastic })
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function prompt(parent, action, object, onTrigger)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = action
	pr.ObjectText = object
	pr.MaxActivationDistance = 10
	pr.RequiresLineOfSight = false
	pr.Parent = parent
	pr.Triggered:Connect(onTrigger)
	return pr
end

local function nameTag(adornee, text, color)
	local bb = UI.new("BillboardGui", { Size = UDim2.fromOffset(160, 24), StudsOffset = Vector3.new(0, 3, 0), AlwaysOnTop = false, MaxDistance = 60, Adornee = adornee, Parent = adornee })
	UI.label({ Size = UDim2.fromScale(1, 1), Text = text, Font = T.FontBold, TextSize = 14, TextColor3 = color or T.Text, TextStrokeTransparency = 0.4, Parent = bb })
end

local function buildStation(id, built)
	local def = Camp.Stations[id]
	local base = CFrame.new(PLOT + def.Offset)
	local m = Instance.new("Model")
	m.Name = id
	local main
	if id == "Cookfire" then
		main = part(m, "Fire", Vector3.new(4, 1, 4), base * CFrame.new(0, 0.5, 0), Color3.fromRGB(255, 120, 40), Enum.Material.Neon)
		part(m, "Pot", Vector3.new(2.5, 2, 2.5), base * CFrame.new(0, 2, 0), Color3.fromRGB(50, 50, 55), Enum.Material.Metal)
	elseif id == "Forge" then
		main = part(m, "Anvil", Vector3.new(3, 3, 2), base * CFrame.new(0, 1.5, 0), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
		part(m, "Furnace", Vector3.new(5, 6, 5), base * CFrame.new(4.5, 3, 0), Color3.fromRGB(90, 80, 75), Enum.Material.Brick)
	elseif id == "TrainingDummy" then
		main = part(m, "Post", Vector3.new(1, 6, 1), base * CFrame.new(0, 3, 0), Color3.fromRGB(120, 90, 60), Enum.Material.Wood)
		part(m, "Body", Vector3.new(2.5, 3, 1.2), base * CFrame.new(0, 4.5, 0), Color3.fromRGB(200, 180, 130), Enum.Material.Fabric)
	elseif id == "CommandTable" then
		main = part(m, "Table", Vector3.new(8, 3, 5), base * CFrame.new(0, 1.5, 0), Color3.fromRGB(110, 80, 55), Enum.Material.WoodPlanks)
		part(m, "Map", Vector3.new(6, 0.1, 3.5), base * CFrame.new(0, 3.05, 0), Color3.fromRGB(220, 200, 150), Enum.Material.Fabric)
	elseif id == "Stable" then
		main = part(m, "Roof", Vector3.new(14, 1, 10), base * CFrame.new(0, 8, 0), Color3.fromRGB(120, 70, 45), Enum.Material.WoodPlanks)
		for _, x in { -6, 6 } do
			for _, z in { -4, 4 } do
				part(m, "Beam", Vector3.new(1, 8, 1), base * CFrame.new(x, 4, z), Color3.fromRGB(90, 60, 40), Enum.Material.Wood)
			end
		end
	end
	if not built then
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") then
				p.Transparency = 0.75
				p.CanCollide = false
				p.Material = Enum.Material.ForceField
				p.Color = T.Accent
			end
		end
		local costParts = {}
		for item, n in def.Cost do
			table.insert(costParts, n .. " " .. item)
		end
		prompt(main, "Build " .. def.Name, table.concat(costParts, ", "), function()
			Remotes.get("BuildStation"):FireServer(id)
		end).HoldDuration = 0.6
	else
		nameTag(main, def.Name, T.Accent)
		if id == "Cookfire" or id == "Forge" then
			main:SetAttribute("Station", id)
			MenuController.stationPrompt(main)
		elseif id == "TrainingDummy" then
			prompt(main, "Train", "Skills", function()
				MenuController:Open("Skills")
			end)
		elseif id == "CommandTable" then
			prompt(main, "Plan jobs", "Command Table", function()
				MenuController:Open("Camp")
			end)
		elseif id == "Stable" then
			prompt(main, "Ride War-Boar", "Stable", function()
				Remotes.get("Dismount"):FireServer()
				task.wait(0.1)
				Remotes.get("Whistle"):FireServer("WarBoar")
			end)
		end
	end
	m.Parent = campFolder
end

local function buildRecruit(id)
	local r = Camp.Recruits[id]
	local pos = PLOT + (RECRUIT_SPOTS[id] or Vector3.zero)
	local m = Instance.new("Model")
	m.Name = r.Name
	local color = Color3.fromHSV((#id * 0.13) % 1, 0.4, 0.75)
	part(m, "Legs", Vector3.new(2, 2, 1), CFrame.new(pos + Vector3.new(0, 1, 0)), Color3.fromRGB(60, 50, 45))
	local body = part(m, "Torso", Vector3.new(2, 2, 1), CFrame.new(pos + Vector3.new(0, 3, 0)), color, Enum.Material.Fabric)
	local head = part(m, "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(pos + Vector3.new(0, 4.6, 0)), Color3.fromRGB(210, 170, 140))
	nameTag(head, r.Name .. "  (" .. r.Role .. ")")
	prompt(body, "Talk", r.Name, function()
		MenuController:Open("Camp")
	end)
	m.Parent = campFolder
end

function CampController:Draw()
	local profile = ProfileController.Profile
	if not profile then
		return
	end
	if campFolder then
		campFolder:Destroy()
	end
	campFolder = Instance.new("Folder")
	campFolder.Name = "MyLanternCamp"
	-- decor: banner and tents
	part(campFolder, "BannerPole", Vector3.new(0.6, 14, 0.6), CFrame.new(PLOT + Vector3.new(0, 7, 0)), Color3.fromRGB(70, 50, 35), Enum.Material.Wood)
	part(campFolder, "Banner", Vector3.new(0.2, 4, 6), CFrame.new(PLOT + Vector3.new(0, 11.5, 3)), T.Accent, Enum.Material.Fabric)
	local recruitCount = 0
	for _ in profile.camp.recruits do
		recruitCount += 1
	end
	for i = 1, math.max(1, recruitCount) do
		local a = i / 6 * math.pi + math.pi
		part(campFolder, "Tent", Vector3.new(7, 5, 7), CFrame.new(PLOT + Vector3.new(math.cos(a) * 26, 2.5, math.sin(a) * 26)) * CFrame.Angles(0, a, 0), Color3.fromRGB(200, 180, 140), Enum.Material.Fabric)
	end
	for _, id in STATION_ORDER do
		buildStation(id, profile.camp.stations[id] == true)
	end
	for id in profile.camp.recruits do
		buildRecruit(id)
	end
	campFolder.Parent = workspace
end

-- Camp tab -----------------------------------------------------------------------------------
local function renderCamp(parent, profile)
	timerLabels = {}
	local s = MenuController.scroller(parent)
	local o = 0
	local function nexto()
		o += 1
		return o
	end
	MenuController.header(s, nexto(), "Stations  (build them at Lantern Camp)")
	for _, id in STATION_ORDER do
		local def = Camp.Stations[id]
		local built = profile.camp.stations[id] == true
		local text, ok = MenuController.costText(def.Cost)
		MenuController.row(s, nexto(), def.Name .. (built and "  (built)" or ""), built and def.Desc or (text .. "  —  " .. def.Desc), not built and {
			{ Text = "Build", Accent = ok, Click = function()
				Remotes.get("BuildStation"):FireServer(id)
			end },
		} or nil)
	end

	MenuController.header(s, nexto(), "Recruits")
	local idle = {}
	local onJob = {}
	for _, job in profile.camp.jobs do
		onJob[job.recruit] = true
	end
	local any = false
	for id, r in Camp.Recruits do
		if profile.camp.recruits[id] then
			any = true
			MenuController.row(s, nexto(), string.format("%s  —  %s", r.Name, r.Role), r.Perk .. (onJob[id] and "  |  on a job" or "  |  idle"), nil)
			if not onJob[id] then
				table.insert(idle, id)
			end
		end
	end
	if not any then
		MenuController.row(s, nexto(), "No recruits yet", "Rescue scattered Company members during the story.", nil)
	end
	table.sort(idle)

	MenuController.header(s, nexto(), "Jobs" .. (profile.camp.stations.CommandTable and "" or "  (build the Command Table first)"))
	local now = workspace:GetServerTimeNow()
	for i, job in profile.camp.jobs do
		local def = Camp.Jobs[job.job]
		local row = MenuController.row(s, nexto(), string.format("%s  —  %s", def.Name, Camp.Recruits[job.recruit].Name), "", {
			{ Text = "Claim", Accent = now >= job.endsAt, Click = function()
				Remotes.get("ClaimJob"):FireServer(i)
			end },
		})
		local sub = row:FindFirstChildOfClass("TextLabel")
		for _, c in row:GetChildren() do
			if c:IsA("TextLabel") and c.Text == "" then
				sub = c
			end
		end
		table.insert(timerLabels, { label = sub, endsAt = job.endsAt })
	end
	local jobIds = {}
	for id in Camp.Jobs do
		table.insert(jobIds, id)
	end
	table.sort(jobIds)
	for _, id in jobIds do
		local def = Camp.Jobs[id]
		local rewards = {}
		for item, n in def.Rewards do
			table.insert(rewards, n .. " " .. item)
		end
		local buttons = {}
		for _, rid in idle do
			if #buttons < 3 then
				table.insert(buttons, { Text = "Send " .. Camp.Recruits[rid].Name, Width = 110, Accent = profile.camp.stations.CommandTable == true, Disabled = not profile.camp.stations.CommandTable, Click = function()
					Remotes.get("SendJob"):FireServer(id, rid)
				end })
			end
		end
		MenuController.row(s, nexto(), string.format("%s  (%s)", def.Name, Util.formatTime(def.Duration)), table.concat(rewards, ", ") .. (def.Weaken and "  |  weakens the Red Pike" or ""), buttons)
	end
end

function CampController:Init()
	MenuController:AddTab("Camp", renderCamp, 50)
end

function CampController:Start()
	local lastSig = nil
	local function onProfile(profile)
		-- only rebuild the camp when stations or recruits change
		local keys = {}
		for k in profile.camp.stations do
			table.insert(keys, "s:" .. k)
		end
		for k in profile.camp.recruits do
			table.insert(keys, "r:" .. k)
		end
		table.sort(keys)
		local sig = table.concat(keys, ",")
		if sig ~= lastSig then
			lastSig = sig
			self:Draw()
		end
	end
	ProfileController.Changed:Connect(onProfile)
	if ProfileController.Profile then
		onProfile(ProfileController.Profile)
	end
	-- tick job timers in the open Camp tab
	while true do
		task.wait(1)
		if MenuController:IsOpen("Camp") then
			local now = workspace:GetServerTimeNow()
			for _, t in timerLabels do
				if t.label and t.label.Parent then
					local left = t.endsAt - now
					t.label.Text = left > 0 and ("Back in " .. Util.formatTime(left)) or "Done! Claim the rewards."
				end
			end
		end
	end
end

return CampController
