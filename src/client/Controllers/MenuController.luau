--!nonstrict
-- Main menu (M): Gear, Skills, Forge, Cook, Map. Other phases add tabs with MenuController:AddTab.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Items = require(Shared.Config.Items)
local Skills = require(Shared.Config.Skills)
local Recipes = require(Shared.Config.Recipes)
local Regions = require(Shared.Config.Regions)
local ClientState = require(script.Parent.Parent.ClientState)
local Input = require(script.Parent.Parent.Input)
local UI = require(script.Parent.Parent.UI.UI)
local ProfileController = require(script.Parent.ProfileController)
local HUDController = require(script.Parent.HUDController)
local T = UI.Theme

local player = Players.LocalPlayer
local MenuController = {}

local gui, window, tabBar, content
local tabs = {} -- ordered { name, render }
local current = "Gear"

-- helpers --------------------------------------------------------------------------------------
local function count(id)
	local p = ProfileController.Profile
	return p and (p.inventory[id] or 0) or 0
end

function MenuController.costText(cost)
	local parts = {}
	local ok = true
	for id, n in cost do
		local have = count(id)
		if have < n then
			ok = false
		end
		local name = Items[id] and Items[id].Name or id
		table.insert(parts, string.format('<font color="%s">%d %s</font> (%d)', have >= n and "#D8D0C0" or "#E65A50", n, name, have))
	end
	return table.concat(parts, ", "), ok
end

local function scroller(parent)
	local s = UI.new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = parent,
	})
	UI.list(s, 6)
	return s
end

function MenuController.row(parent, order, title, sub, buttons)
	local row = UI.frame({ LayoutOrder = order, Size = UDim2.new(1, -10, 0, sub and 52 or 36), BackgroundColor3 = T.Panel, Corner = 6, Parent = parent })
	UI.label({ Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -230, 0, 22), Text = title, Font = T.FontBold, TextXAlignment = Enum.TextXAlignment.Left, RichText = true, Parent = row })
	if sub then
		UI.label({ Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -230, 0, 20), Text = sub, TextSize = 13, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left, RichText = true, TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	end
	local x = -10
	for i = #(buttons or {}), 1, -1 do
		local b = buttons[i]
		local btn = UI.button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, x, 0.5, 0), Size = UDim2.fromOffset(b.Width or 90, 28), Text = b.Text, TextSize = 14, BackgroundColor3 = b.Disabled and T.Panel or (b.Accent and T.Accent or T.PanelLight), TextColor3 = b.Disabled and T.Muted or (b.Accent and T.Bg or T.Text), Parent = row })
		btn.MouseButton1Click:Connect(function()
			if not b.Disabled then
				b.Click()
			end
		end)
		x -= (b.Width or 90) + 6
	end
	return row
end

local function header(parent, order, text)
	return UI.label({ LayoutOrder = order, Size = UDim2.new(1, -10, 0, 26), Text = text, Font = T.Title, TextSize = 22, TextColor3 = T.Accent, TextXAlignment = Enum.TextXAlignment.Left, Parent = parent })
end
MenuController.header = header
MenuController.scroller = scroller

-- tabs -----------------------------------------------------------------------------------------
local function renderGear(parent, profile)
	local s = scroller(parent)
	local o = 0
	local function nexto()
		o += 1
		return o
	end
	header(s, nexto(), string.format("Equipped  —  Gear score %d", Items.gearScore(profile.equipped, profile.tiers)))
	for _, slot in { "Weapon", "Bow", "Head", "Chest", "Legs" } do
		local id = profile.equipped[slot]
		local item = id and Items[id]
		MenuController.row(s, nexto(), slot .. ":  " .. (item and item.Name or "—"), item and ("Tier " .. (profile.tiers[id] or 1)) or nil, item and {
			{ Text = "Unequip", Click = function()
				Remotes.get("Equip"):FireServer(nil, slot)
			end },
		} or nil)
	end
	header(s, nexto(), "Coins " .. count("Coins") .. "   |   Emberglass " .. count("Emberglass"))

	local groups = { { "Weapons", { Weapon = true, Bow = true } }, { "Armor", { Armor = true } }, { "Food", { Food = true } }, { "Materials", { Material = true, Key = true } } }
	for _, g in groups do
		local ids = {}
		for id, n in profile.inventory do
			if n > 0 and Items[id] and g[2][Items[id].Kind] then
				table.insert(ids, id)
			end
		end
		table.sort(ids)
		if #ids > 0 then
			header(s, nexto(), g[1])
			for _, id in ids do
				local item = Items[id]
				local sub
				local buttons = {}
				if item.Kind == "Weapon" or item.Kind == "Bow" then
					sub = string.format("Power %.2f  |  Tier %d", item.Power, profile.tiers[id] or 1)
				elseif item.Kind == "Armor" then
					sub = string.format("%s  |  Defense %d  |  Tier %d%s", item.Slot, item.Defense, profile.tiers[id] or 1, item.ColdResist and "  |  Cold resist" or "")
				elseif item.Kind == "Food" then
					sub = "Heals " .. (item.Heal or 0) .. (item.Buff and string.format("  |  +%s for %ds", item.Buff.Stat, item.Buff.Duration) or "")
					table.insert(buttons, { Text = "Eat", Accent = true, Click = function()
						Remotes.get("UseItem"):FireServer(id)
					end })
				end
				if item.Kind == "Weapon" or item.Kind == "Bow" or item.Kind == "Armor" then
					local equipped = false
					for _, v in profile.equipped do
						if v == id then
							equipped = true
						end
					end
					table.insert(buttons, { Text = equipped and "Equipped" or "Equip", Disabled = equipped, Accent = not equipped, Click = function()
						Remotes.get("Equip"):FireServer(id)
					end })
				end
				MenuController.row(s, nexto(), string.format("%s  x%d", item.Name, profile.inventory[id]), sub, buttons)
			end
		end
	end
end

local function renderSkills(parent, profile)
	local top = UI.frame({ Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Parent = parent })
	UI.label({ Size = UDim2.new(1, -150, 1, 0), Text = "Emberglass: " .. count("Emberglass") .. "   (find shards in the world, defeat bosses)", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = T.Accent, Font = T.FontBold, Parent = top })
	local respec = UI.button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(140, 30), Text = "Reset (" .. Skills.RespecCost.Coins .. "c)", Parent = top })
	respec.MouseButton1Click:Connect(function()
		Remotes.get("Respec"):FireServer()
	end)
	local cols = UI.frame({ Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 1, -46), BackgroundTransparency = 1, Parent = parent })
	UI.list(cols, 8, true)
	for bi, branch in Skills.Branches do
		local col = UI.frame({ LayoutOrder = bi, Size = UDim2.new(1 / 3, -6, 1, 0), BackgroundColor3 = T.Panel, Corner = 8, Padding = 8, Parent = cols })
		UI.list(col, 6)
		UI.label({ Size = UDim2.new(1, 0, 0, 26), Text = branch, Font = T.Title, TextSize = 22, TextColor3 = T.Accent, Parent = col })
		local ids = {}
		for id, node in Skills.Nodes do
			if node.Branch == branch then
				table.insert(ids, id)
			end
		end
		table.sort(ids, function(a, b)
			local na, nb = Skills.Nodes[a], Skills.Nodes[b]
			if na.Cost ~= nb.Cost then
				return na.Cost < nb.Cost
			end
			return a < b
		end)
		for i, id in ids do
			local node = Skills.Nodes[id]
			local owned = profile.skills[id] == true
			local available = not owned
			for _, req in node.Requires do
				if not profile.skills[req] then
					available = false
				end
			end
			local b = UI.button({
				LayoutOrder = i + 1, Size = UDim2.new(1, 0, 0, 74), TextWrapped = true, TextSize = 13, RichText = true,
				Text = string.format("<b>%s</b>  (%d)\n%s", node.Name, node.Cost, node.Desc),
				BackgroundColor3 = owned and T.Accent or (available and T.PanelLight or T.Bg),
				TextColor3 = owned and T.Bg or (available and T.Text or T.Muted), Parent = col,
			})
			b.MouseButton1Click:Connect(function()
				if not owned then
					Remotes.get("UnlockSkill"):FireServer(id)
				end
			end)
		end
	end
end

local function upgradeCost(profile, id)
	local item = Items[id]
	local kind = (item.Kind == "Weapon" or item.Kind == "Bow") and "Weapon" or (item.Kind == "Armor" and "Armor" or nil)
	local tier = profile.tiers[id] or 1
	if not kind or tier >= Items.MaxTier then
		return nil
	end
	local cost = {}
	for k, n in Recipes.Upgrade[kind][tier] do
		cost[k] = (profile.camp.recruits.Bram and (k == "IronOre" or k == "SaltIron")) and math.ceil(n * 0.75) or n
	end
	return cost
end

local function renderForge(parent, profile)
	local s = scroller(parent)
	local o = 0
	local function nexto()
		o += 1
		return o
	end
	header(s, nexto(), "Forge  (stand at a forge: Millbrook or your camp)")
	local ids = {}
	for id in Recipes.Forge do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local item = Items[id]
		local text, ok = MenuController.costText(Recipes.Forge[id])
		local owned = item.Kind ~= "Key" and count(id) > 0
		MenuController.row(s, nexto(), item.Name .. (owned and "  (owned)" or ""), text, {
			{ Text = "Craft", Accent = ok and not owned, Disabled = owned, Click = function()
				Remotes.get("Craft"):FireServer("Forge", id)
			end },
		})
	end
	header(s, nexto(), "Upgrades")
	for id, n in profile.inventory do
		local item = Items[id]
		if n > 0 and item and (item.Kind == "Weapon" or item.Kind == "Bow" or item.Kind == "Armor") then
			local cost = upgradeCost(profile, id)
			local tier = profile.tiers[id] or 1
			if cost then
				local text, ok = MenuController.costText(cost)
				MenuController.row(s, nexto(), string.format("%s  tier %d → %d", item.Name, tier, tier + 1), text, {
					{ Text = "Upgrade", Accent = ok, Click = function()
						Remotes.get("Craft"):FireServer("Upgrade", id)
					end },
				})
			else
				MenuController.row(s, nexto(), item.Name .. "  (max tier)", nil, nil)
			end
		end
	end
end

local function renderCook(parent, profile)
	local s = scroller(parent)
	local o = 0
	header(s, 0, "Cookfire  (stand at a cookfire: Millbrook or your camp)")
	local ids = {}
	for id in Recipes.Cook do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		o += 1
		local item = Items[id]
		local text, ok = MenuController.costText(Recipes.Cook[id])
		local sub = text .. "  →  heals " .. (item.Heal or 0) .. (item.Buff and (", +" .. item.Buff.Stat) or "")
		MenuController.row(s, o, item.Name .. "  (have " .. count(id) .. ")", sub, {
			{ Text = "Cook 1", Accent = ok, Width = 70, Click = function()
				Remotes.get("Cook"):FireServer(id, 1)
			end },
			{ Text = "Cook 5", Width = 70, Click = function()
				Remotes.get("Cook"):FireServer(id, 5)
			end },
		})
	end
end

local function renderMap(parent, profile)
	local s = scroller(parent)
	local o = 0
	local function nexto()
		o += 1
		return o
	end
	header(s, nexto(), "Regions")
	local gs = player:GetAttribute("GearScore") or 0
	for _, id in { "Hollowmere", "Frostspine", "Saltreach", "TheRift" } do
		local r = Regions[id]
		local ready = gs >= r.RecommendedGear
		MenuController.row(s, nexto(), r.Name, string.format('Recommended gear %d  |  <font color="%s">yours %d</font>%s', r.RecommendedGear, ready and "#78D26E" or "#E65A50", gs, r.Cold and "  |  Cold: bring warm gear" or ""), nil)
	end
	header(s, nexto(), "Lantern Posts (fast travel)")
	for _, def in Regions.LanternPosts do
		local lit = profile.litPosts[def.Id] == true
		MenuController.row(s, nexto(), def.Name, lit and "Lit" or "Not lit yet. Find it and light it.", {
			{ Text = "Travel", Accent = lit, Disabled = not lit, Click = function()
				local ok, msg = Remotes.get("FastTravel"):InvokeServer(def.Id)
				if ok then
					MenuController:Close()
				else
					HUDController:Notify(msg or "Can't travel now.", "Warn")
				end
			end },
		})
	end
end

-- window -----------------------------------------------------------------------------------------
function MenuController:AddTab(name, render, order)
	table.insert(tabs, { name = name, render = render, order = order or (#tabs + 1) * 10 })
	table.sort(tabs, function(a, b)
		return a.order < b.order
	end)
	if tabBar then
		self:BuildTabs()
	end
end

function MenuController:BuildTabs()
	for _, c in tabBar:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	for i, t in tabs do
		local b = UI.button({ LayoutOrder = i, Size = UDim2.new(1, 0, 0, 38), Text = t.name, BackgroundColor3 = t.name == current and T.Accent or T.PanelLight, TextColor3 = t.name == current and T.Bg or T.Text, Parent = tabBar })
		b.MouseButton1Click:Connect(function()
			current = t.name
			self:Render()
		end)
	end
end

function MenuController:Render()
	if not window or not window.Visible then
		return
	end
	self:BuildTabs()
	for _, c in content:GetChildren() do
		c:Destroy()
	end
	local profile = ProfileController.Profile
	if not profile then
		return
	end
	for _, t in tabs do
		if t.name == current then
			local ok, err = pcall(t.render, content, profile)
			if not ok then
				warn("[Menu] render failed", t.name, err)
			end
		end
	end
end

function MenuController:Open(tab)
	if tab then
		current = tab
	end
	window.Visible = true
	ClientState:set("MenuOpen", true)
	self:Render()
end

function MenuController:Close()
	window.Visible = false
	ClientState:set("MenuOpen", false)
end

function MenuController:IsOpen(tab)
	return window ~= nil and window.Visible and (tab == nil or current == tab)
end

function MenuController:Toggle()
	if window.Visible then
		self:Close()
	else
		self:Open()
	end
end

function MenuController:Init()
	gui = UI.screen("Menu", 10)
	window = UI.frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.8, 0, 0.8, 0), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.05, Corner = 12, Stroke = T.Accent, Visible = false, Parent = gui })
	UI.new("UISizeConstraint", { MaxSize = Vector2.new(1100, 720), Parent = window })
	UI.label({ Position = UDim2.fromOffset(20, 10), Size = UDim2.new(1, -40, 0, 40), Text = "Lantern Company", Font = T.Title, TextSize = 34, TextColor3 = T.Accent, TextXAlignment = Enum.TextXAlignment.Left, Parent = window })
	local close = UI.button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), Size = UDim2.fromOffset(34, 34), Text = "X", Parent = window })
	close.MouseButton1Click:Connect(function()
		self:Close()
	end)
	tabBar = UI.frame({ Position = UDim2.fromOffset(20, 60), Size = UDim2.new(0, 150, 1, -80), BackgroundTransparency = 1, Parent = window })
	UI.list(tabBar, 6)
	content = UI.frame({ Position = UDim2.fromOffset(186, 60), Size = UDim2.new(1, -206, 1, -80), BackgroundTransparency = 1, Parent = window })

	self:AddTab("Gear", renderGear, 10)
	self:AddTab("Skills", renderSkills, 20)
	self:AddTab("Forge", renderForge, 30)
	self:AddTab("Cook", renderCook, 40)
	self:AddTab("Map", renderMap, 60)
end

local function stationPrompt(part)
	if not part:IsA("BasePart") then
		return
	end
	local station = part:GetAttribute("Station")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = station == "Forge" and "Use forge" or "Cook"
	prompt.ObjectText = station
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function()
		MenuController:Open(station == "Forge" and "Forge" or "Cook")
	end)
end
MenuController.stationPrompt = stationPrompt

function MenuController:Start()
	Input.bind("Menu", function(state)
		if state == Enum.UserInputState.Begin then
			self:Toggle()
		end
	end)
	Input.bind("Eat", function(state)
		if state == Enum.UserInputState.Begin then
			Remotes.get("UseItem"):FireServer("__quick")
		end
	end, true)
	ProfileController.Changed:Connect(function()
		self:Render()
	end)
	for _, p in CollectionService:GetTagged("CraftStation") do
		stationPrompt(p)
	end
	CollectionService:GetInstanceAddedSignal("CraftStation"):Connect(stationPrompt)

	-- hide Emberglass shards you already collected
	local function refreshShards()
		local profile = ProfileController.Profile
		if not profile then
			return
		end
		for _, shard in CollectionService:GetTagged("EmberglassShard") do
			local taken = profile.shards[shard:GetAttribute("ShardId")] == true
			shard.Transparency = taken and 1 or 0
			local light = shard:FindFirstChildOfClass("PointLight")
			if light then
				light.Enabled = not taken
			end
			local prompt = shard:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				prompt.Enabled = not taken
			end
		end
	end
	ProfileController.Changed:Connect(refreshShards)
	refreshShards()
end

return MenuController
