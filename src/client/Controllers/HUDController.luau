--!nonstrict
-- Health/stamina bars, notifications, region banner, boss bar, damage numbers, combat callouts.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Regions = require(Shared.Config.Regions)
local Controls = require(Shared.Config.Controls)
local UI = require(script.Parent.Parent.UI.UI)
local Input = require(script.Parent.Parent.Input)
local T = UI.Theme

local player = Players.LocalPlayer
local HUDController = {}

local gui, setHealth, setStamina, healthText, gearText, notifyList, banner, bannerSub, center, bossFrame, setBoss, bossName
local vignette, frost, controlsPanel, hint

function HUDController:Notify(text, kind)
	local color = kind == "Warn" and T.Danger or (kind == "Unlock" and T.Accent or (kind == "Quest" and T.Accent or T.Text))
	local item = UI.frame({
		Size = UDim2.fromOffset(280, 30), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.25, Corner = 6, Parent = notifyList,
		Children = { UI.label({ Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), Text = text, TextColor3 = color, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd }) },
	})
	task.delay(4, function()
		local tw = TweenService:Create(item, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
		tw:Play()
		for _, c in item:GetDescendants() do
			if c:IsA("TextLabel") then
				TweenService:Create(c, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			end
		end
		tw.Completed:Wait()
		item:Destroy()
	end)
end

function HUDController:Banner(title, sub)
	banner.Text = title
	bannerSub.Text = sub or ""
	banner.TextTransparency = 1
	bannerSub.TextTransparency = 1
	TweenService:Create(banner, TweenInfo.new(0.6), { TextTransparency = 0 }):Play()
	TweenService:Create(bannerSub, TweenInfo.new(0.6), { TextTransparency = 0 }):Play()
	local token = os.clock()
	self._bannerToken = token
	task.delay(3.5, function()
		if self._bannerToken == token then
			TweenService:Create(banner, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
			TweenService:Create(bannerSub, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
		end
	end)
end

function HUDController:Callout(text, color)
	center.Text = text
	center.TextColor3 = color or T.Accent
	center.TextTransparency = 0
	center.Size = UDim2.fromOffset(400, 40)
	TweenService:Create(center, TweenInfo.new(0.15), { Size = UDim2.fromOffset(400, 52) }):Play()
	local token = os.clock()
	self._calloutToken = token
	task.delay(0.9, function()
		if self._calloutToken == token then
			TweenService:Create(center, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		end
	end)
end

function HUDController:Hint(text)
	hint.Text = text or ""
	hint.Visible = text ~= nil and text ~= ""
end

function HUDController:Flash(color, strength)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.TintColor = color
	cc.Brightness = strength or 0.1
	cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.35), { Brightness = 0, TintColor = Color3.new(1, 1, 1) }):Play()
	task.delay(0.4, function()
		cc:Destroy()
	end)
end

function HUDController:DamageNumber(pos, amount, crit, heavy)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.1, 0.1, 0.1)
	anchor.Position = pos + Vector3.new(math.random() * 2 - 1, 3, math.random() * 2 - 1)
	anchor.Parent = workspace.CurrentCamera
	local bb = UI.new("BillboardGui", { Size = UDim2.fromOffset(80, 30), AlwaysOnTop = true, Adornee = anchor, Parent = anchor })
	local l = UI.label({
		Size = UDim2.fromScale(1, 1), Text = tostring(amount) .. (crit and "!" or ""), Font = T.FontBold,
		TextSize = crit and 26 or (heavy and 22 or 18), TextColor3 = crit and T.Accent or Color3.new(1, 1, 1), TextStrokeTransparency = 0.3, Parent = bb,
	})
	TweenService:Create(anchor, TweenInfo.new(0.7), { Position = anchor.Position + Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(0.75, function()
		anchor:Destroy()
	end)
end

function HUDController:Init()
	gui = UI.screen("HUD", 1)

	-- vitals (bottom left)
	local vitals = UI.frame({ Position = UDim2.new(0, 24, 1, -96), Size = UDim2.fromOffset(300, 72), BackgroundTransparency = 1, Parent = gui })
	local hb
	hb, setHealth = UI.bar({ Position = UDim2.fromOffset(0, 18), Size = UDim2.fromOffset(300, 16), Corner = 4, Parent = vitals }, T.Health)
	healthText = UI.label({ Size = UDim2.fromScale(1, 1), Text = "100 / 100", TextSize = 12, Font = T.FontBold, Parent = hb, ZIndex = 2 })
	local _, setSt = UI.bar({ Position = UDim2.fromOffset(0, 40), Size = UDim2.fromOffset(240, 9), Corner = 4, Parent = vitals }, T.Stamina)
	setStamina = setSt
	gearText = UI.label({ Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(300, 16), Text = "Rook Halden  |  Gear 0", TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = T.Accent, Parent = vitals })

	-- notifications (right)
	notifyList = UI.frame({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0.35, 0), Size = UDim2.fromOffset(280, 300), BackgroundTransparency = 1, Parent = gui })
	UI.list(notifyList, 4)

	-- region banner (top centre)
	banner = UI.label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.12, 0), Size = UDim2.fromOffset(600, 50), Text = "", Font = T.Title, TextSize = 42, TextColor3 = T.Accent, TextStrokeTransparency = 0.5, TextTransparency = 1, Parent = gui })
	bannerSub = UI.label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.12, 52), Size = UDim2.fromOffset(600, 24), Text = "", TextSize = 18, TextTransparency = 1, TextStrokeTransparency = 0.6, Parent = gui })

	-- callouts (centre)
	center = UI.label({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38), Size = UDim2.fromOffset(400, 40), Text = "", Font = T.Title, TextScaled = true, TextTransparency = 1, TextStrokeTransparency = 0.4, Parent = gui })

	-- context hint (bottom centre)
	hint = UI.label({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -110), Size = UDim2.fromOffset(500, 24), Text = "", TextSize = 16, BackgroundTransparency = 0.4, BackgroundColor3 = T.Bg, Visible = false, Parent = gui, Corner = 6 })

	-- boss bar
	bossFrame = UI.frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(620, 44), BackgroundTransparency = 1, Visible = false, Parent = gui })
	bossName = UI.label({ Size = UDim2.new(1, 0, 0, 22), Text = "", Font = T.Title, TextSize = 24, TextColor3 = T.Text, TextStrokeTransparency = 0.5, Parent = bossFrame })
	local _, sb = UI.bar({ Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 12), Corner = 3, Parent = bossFrame }, Color3.fromRGB(170, 30, 30))
	setBoss = sb

	-- screen effects
	vignette = UI.frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(160, 0, 0), BackgroundTransparency = 1, Parent = gui })
	frost = UI.frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(180, 220, 255), BackgroundTransparency = 1, Parent = gui })
	UI.label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.fromOffset(400, 20), Name = "FrostText", Text = "", TextColor3 = Color3.fromRGB(190, 230, 255), Parent = frost })

	-- controls panel
	controlsPanel = UI.frame({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 20, 0.45, 0), Size = UDim2.fromOffset(330, 40 + #Controls * 20), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.25, Corner = 8, Padding = 10, Parent = gui })
	UI.list(controlsPanel, 2)
	UI.label({ Size = UDim2.new(1, 0, 0, 22), Text = "Controls  (F1 to hide)", Font = T.FontBold, TextColor3 = T.Accent, TextXAlignment = Enum.TextXAlignment.Left, Parent = controlsPanel })
	for i, c in Controls do
		UI.label({ LayoutOrder = i, Size = UDim2.new(1, 0, 0, 18), Text = string.format("%-6s  %s", c.Label, c.Desc), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Code, Parent = controlsPanel })
	end
end

function HUDController:Start()
	Input.bind("Help", function(state)
		if state == Enum.UserInputState.Begin then
			controlsPanel.Visible = not controlsPanel.Visible
		end
	end)
	task.delay(45, function()
		controlsPanel.Visible = false
	end)

	Remotes.get("Notify").OnClientEvent:Connect(function(data)
		if data.Banner then
			self:Banner(data.Banner, data.Text)
		else
			self:Notify(data.Text, data.Kind)
		end
	end)
	Remotes.get("HitFeedback").OnClientEvent:Connect(function(hits)
		for _, h in hits do
			self:DamageNumber(h.Position, h.Damage, h.Crit, h.Heavy)
		end
	end)

	local lastRegion = nil
	local lastHealth = 100
	RunService.RenderStepped:Connect(function()
		local character = player.Character
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if hum then
			setHealth(hum.Health / hum.MaxHealth)
			healthText.Text = string.format("%d / %d", math.ceil(hum.Health), hum.MaxHealth)
			if hum.Health < lastHealth - 0.5 then
				vignette.BackgroundTransparency = 0.75
				TweenService:Create(vignette, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
			end
			lastHealth = hum.Health
		end
		local maxSt = player:GetAttribute("MaxStamina") or 100
		setStamina((player:GetAttribute("Stamina") or maxSt) / maxSt)
		gearText.Text = string.format("Rook Halden  |  Gear %d", player:GetAttribute("GearScore") or 0)

		local region = player:GetAttribute("Region")
		if region and region ~= "" and region ~= lastRegion then
			lastRegion = region
			local r = Regions[region]
			local gs = player:GetAttribute("GearScore") or 0
			local sub = string.format("Recommended gear %d  |  yours %d", r.RecommendedGear, gs)
			self:Banner(r.Name, sub)
		end

		local freezing = player:GetAttribute("Freezing")
		frost.BackgroundTransparency = freezing and 0.82 or 1
		frost.FrostText.Text = freezing and "Freezing! Wear a Rime-Fur Cloak or eat Warm Broth." or ""

		local bossValue = player:FindFirstChild("BossTarget")
		local boss = bossValue and bossValue.Value
		local bhum = boss and boss:FindFirstChildOfClass("Humanoid")
		if bhum and bhum.Health > 0 then
			bossFrame.Visible = true
			bossName.Text = boss.Name
			setBoss(bhum.Health / bhum.MaxHealth)
		else
			bossFrame.Visible = false
		end
	end)
end

return HUDController
