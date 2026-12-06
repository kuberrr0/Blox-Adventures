--!nonstrict
-- Arm wrestling (mash Space / click) and fishing (click when it bites).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local ClientState = require(script.Parent.Parent.ClientState)
local UI = require(script.Parent.Parent.UI.UI)
local HUDController = require(script.Parent.HUDController)
local T = UI.Theme

local MinigameController = {}

local gui, panel, title, status, setBar, barFrame
local current = nil
local taps = 0
local inputConn

local function open(name, text, showBar)
	current = name
	ClientState:set("InMinigame", true)
	panel.Visible = true
	title.Text = name
	status.Text = text
	barFrame.Visible = showBar
	setBar(0.5)
end

local function close()
	current = nil
	panel.Visible = false
	ClientState:set("InMinigame", false)
end

function MinigameController:Init()
	gui = UI.screen("Minigame", 25)
	panel = UI.frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.72), Size = UDim2.fromOffset(460, 140), BackgroundColor3 = T.Bg, Corner = 10, Stroke = T.Accent, Visible = false, Parent = gui })
	title = UI.label({ Size = UDim2.new(1, 0, 0, 34), Font = T.Title, TextSize = 26, TextColor3 = T.Accent, Parent = panel })
	status = UI.label({ Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 30), TextSize = 18, Parent = panel })
	barFrame, setBar = UI.bar({ Position = UDim2.fromOffset(20, 80), Size = UDim2.new(1, -40, 0, 20), Corner = 5, Parent = panel }, T.Accent)
	local quit = UI.button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, -8), Size = UDim2.fromOffset(70, 24), Text = "Quit", TextSize = 13, Parent = panel })
	quit.MouseButton1Click:Connect(function()
		Remotes.get("MinigameInput"):FireServer({ Quit = true })
		close()
	end)
end

function MinigameController:Start()
	Remotes.get("MinigameStart").OnClientEvent:Connect(function(data)
		if data.Game == "ArmWrestle" then
			taps = 0
			open("Arm Wrestling", "Mash SPACE or click to push!", true)
			task.spawn(function()
				while current == "Arm Wrestling" do
					task.wait(0.2)
					if taps > 0 then
						Remotes.get("MinigameInput"):FireServer({ Taps = taps })
						taps = 0
					end
				end
			end)
		elseif data.Game == "Fish" then
			open("Fishing", "Waiting for a bite... (don't click yet)", false)
		end
	end)
	Remotes.get("MinigameInput").OnClientEvent:Connect(function(data)
		if data.Pos and current == "Arm Wrestling" then
			setBar(data.Pos)
		elseif data.Bite and current == "Fishing" then
			status.Text = "BITE! Click now!"
			status.TextColor3 = T.Accent
		end
	end)
	Remotes.get("MinigameEnd").OnClientEvent:Connect(function(data)
		status.TextColor3 = T.Text
		close()
		if data.Text then
			HUDController:Callout(data.Text, data.Won and T.Good or T.Danger)
		end
	end)
	inputConn = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if not current or (gameProcessed and input.KeyCode ~= Enum.KeyCode.Space) then
			return
		end
		local press = input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonA
		if not press then
			return
		end
		if current == "Arm Wrestling" then
			taps += 1
		elseif current == "Fishing" then
			Remotes.get("MinigameInput"):FireServer({ Reel = true })
		end
	end)
end

return MinigameController
