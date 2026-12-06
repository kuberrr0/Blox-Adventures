--!nonstrict
-- Co-op party: invites, party member health frames, Party menu tab. Also shows your bounty.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local ClientState = require(script.Parent.Parent.ClientState)
local UI = require(script.Parent.Parent.UI.UI)
local MenuController = require(script.Parent.MenuController)
local T = UI.Theme

local player = Players.LocalPlayer
local PartyController = {}

local gui, frames, wanted

local function partyMembers()
	local ids = player:GetAttribute("PartyIds")
	local out = {}
	if not ids then
		return out
	end
	for idText in string.gmatch(ids, "%d+") do
		local p = Players:GetPlayerByUserId(tonumber(idText))
		if p and p ~= player then
			table.insert(out, p)
		end
	end
	return out
end

local function renderParty(parent)
	local s = MenuController.scroller(parent)
	local o = 0
	local function nexto()
		o += 1
		return o
	end
	local members = partyMembers()
	MenuController.header(s, nexto(), "Your party")
	if #members == 0 then
		MenuController.row(s, nexto(), "Solo", "Invite someone below. Party members near a kill share quest credit.", nil)
	else
		for _, m in members do
			MenuController.row(s, nexto(), m.DisplayName, "@" .. m.Name, nil)
		end
		MenuController.row(s, nexto(), "Leave party", nil, {
			{ Text = "Leave", Click = function()
				Remotes.get("PartyInvite"):FireServer("leave")
				task.delay(0.3, function()
					MenuController:Render()
				end)
			end },
		})
	end
	MenuController.header(s, nexto(), "Players in this server")
	for _, p in Players:GetPlayers() do
		if p ~= player and not table.find(members, p) then
			MenuController.row(s, nexto(), p.DisplayName, "@" .. p.Name, {
				{ Text = "Invite", Accent = true, Click = function()
					Remotes.get("PartyInvite"):FireServer(p)
				end },
			})
		end
	end
end

local function showInvite(from)
	local popup = UI.frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 140), Size = UDim2.fromOffset(360, 100), BackgroundColor3 = T.Bg, Corner = 10, Stroke = T.Accent, Parent = gui })
	UI.label({ Size = UDim2.new(1, 0, 0, 44), Text = from.DisplayName .. " invited you to their party", TextWrapped = true, Parent = popup })
	ClientState:set("FreeCursor", true)
	local function answer(yes)
		Remotes.get("PartyRespond"):FireServer(from, yes)
		popup:Destroy()
		ClientState:set("FreeCursor", false)
	end
	local yes = UI.button({ Position = UDim2.new(0, 20, 0, 52), Size = UDim2.new(0.5, -30, 0, 34), Text = "Accept", BackgroundColor3 = T.Accent, TextColor3 = T.Bg, Parent = popup })
	local no = UI.button({ Position = UDim2.new(0.5, 10, 0, 52), Size = UDim2.new(0.5, -30, 0, 34), Text = "Decline", Parent = popup })
	yes.MouseButton1Click:Connect(function()
		answer(true)
	end)
	no.MouseButton1Click:Connect(function()
		answer(false)
	end)
	task.delay(30, function()
		if popup.Parent then
			answer(false)
		end
	end)
end

function PartyController:Init()
	gui = UI.screen("Party", 3)
	frames = UI.frame({ Position = UDim2.new(0, 24, 1, -260), Size = UDim2.fromOffset(200, 150), BackgroundTransparency = 1, Parent = gui })
	UI.list(frames, 4)
	wanted = UI.label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(300, 26), Text = "", Font = T.FontBold, TextColor3 = T.Danger, TextStrokeTransparency = 0.4, Visible = false, Parent = gui })
	MenuController:AddTab("Party", renderParty, 70)
end

function PartyController:Start()
	Remotes.get("PartyInvite").OnClientEvent:Connect(function(data)
		if data.From then
			showInvite(data.From)
		end
	end)
	local bars = {}
	local function rebuild()
		for _, c in frames:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		bars = {}
		for i, m in partyMembers() do
			local f = UI.frame({ LayoutOrder = i, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = frames })
			UI.label({ Size = UDim2.new(1, 0, 0, 14), Text = m.DisplayName, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
			local _, set = UI.bar({ Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 8), Corner = 3, Parent = f }, T.Health)
			bars[m] = set
		end
	end
	player:GetAttributeChangedSignal("PartyIds"):Connect(function()
		rebuild()
		if MenuController:IsOpen("Party") then
			MenuController:Render()
		end
	end)
	rebuild()
	RunService.Heartbeat:Connect(function()
		for m, set in bars do
			local hum = m.Character and m.Character:FindFirstChildOfClass("Humanoid")
			set(hum and hum.Health / hum.MaxHealth or 0)
		end
		local bounty = player:GetAttribute("Bounty") or 0
		wanted.Visible = bounty > 0
		wanted.Text = bounty > 0 and string.format("WANTED  —  bounty %d coins (pay at a Bounty Board)", bounty) or ""
	end)
end

return PartyController
