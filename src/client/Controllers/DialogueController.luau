--!nonstrict
-- NPC dialogue box with choice buttons.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local ClientState = require(script.Parent.Parent.ClientState)
local UI = require(script.Parent.Parent.UI.UI)
local T = UI.Theme

local player = Players.LocalPlayer
local DialogueController = {}

local gui, box, nameLabel, textLabel, choiceList

function DialogueController:Close()
	box.Visible = false
	ClientState:set("MenuOpen", false)
end

function DialogueController:Show(data)
	box.Visible = true
	ClientState:set("MenuOpen", true)
	nameLabel.Text = data.Name
	textLabel.Text = data.Text
	for _, c in choiceList:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	for i, choice in data.Choices or {} do
		local b = UI.button({ LayoutOrder = i, Size = UDim2.new(1, 0, 0, 32), Text = choice.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = choiceList })
		UI.new("UIPadding", { PaddingLeft = UDim.new(0, 12), Parent = b })
		b.MouseButton1Click:Connect(function()
			if choice.Id == "bye" then
				self:Close()
				return
			end
			Remotes.get("DialogueChoice"):FireServer(data.Npc, choice.Id)
			if string.sub(choice.Id, 1, 4) ~= "buy:" then
				self:Close()
			end
		end)
	end
end

function DialogueController:Init()
	gui = UI.screen("Dialogue", 15)
	box = UI.frame({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -30), Size = UDim2.fromOffset(640, 260), BackgroundColor3 = T.Bg, BackgroundTransparency = 0.08, Corner = 10, Stroke = T.Accent, Padding = 16, Visible = false, Parent = gui })
	nameLabel = UI.label({ Size = UDim2.new(1, 0, 0, 28), Font = T.Title, TextSize = 26, TextColor3 = T.Accent, TextXAlignment = Enum.TextXAlignment.Left, Parent = box })
	textLabel = UI.label({ Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 70), TextWrapped = true, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = box })
	choiceList = UI.new("ScrollingFrame", { Position = UDim2.fromOffset(0, 108), Size = UDim2.new(1, 0, 1, -108), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = box })
	UI.list(choiceList, 4)
end

function DialogueController:Start()
	Remotes.get("Dialogue").OnClientEvent:Connect(function(data)
		self:Show(data)
	end)
	player.CharacterAdded:Connect(function()
		if box.Visible then
			self:Close()
		end
	end)
end

return DialogueController
