--!nonstrict
-- Small helpers for building UI in code, plus the shared colour theme.
local Players = game:GetService("Players")

local UI = {}

UI.Theme = {
	Bg = Color3.fromRGB(22, 19, 17),
	Panel = Color3.fromRGB(38, 33, 29),
	PanelLight = Color3.fromRGB(58, 50, 43),
	Accent = Color3.fromRGB(255, 184, 77), -- lantern amber
	Text = Color3.fromRGB(240, 232, 220),
	Muted = Color3.fromRGB(170, 160, 145),
	Health = Color3.fromRGB(196, 58, 50),
	Stamina = Color3.fromRGB(110, 190, 90),
	Danger = Color3.fromRGB(230, 70, 60),
	Good = Color3.fromRGB(120, 210, 110),
	Font = Enum.Font.GothamMedium,
	FontBold = Enum.Font.GothamBold,
	Title = Enum.Font.Fantasy,
}

local function apply(inst, props)
	for k, v in props do
		if k ~= "Parent" and k ~= "Children" and k ~= "Corner" and k ~= "Stroke" and k ~= "Padding" then
			inst[k] = v
		end
	end
	if props.Corner then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, props.Corner)
		c.Parent = inst
	end
	if props.Stroke then
		local s = Instance.new("UIStroke")
		s.Color = props.Stroke
		s.Thickness = 1.5
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = inst
	end
	if props.Padding then
		local p = Instance.new("UIPadding")
		local u = UDim.new(0, props.Padding)
		p.PaddingTop, p.PaddingBottom, p.PaddingLeft, p.PaddingRight = u, u, u, u
		p.Parent = inst
	end
	if props.Children then
		for _, child in props.Children do
			child.Parent = inst
		end
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function UI.new(className, props)
	return apply(Instance.new(className), props or {})
end

function UI.screen(name, order)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order or 0
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

function UI.frame(props)
	props.BorderSizePixel = 0
	if props.BackgroundColor3 == nil then
		props.BackgroundColor3 = UI.Theme.Panel
	end
	return UI.new("Frame", props)
end

function UI.label(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or UI.Theme.Font
	props.TextColor3 = props.TextColor3 or UI.Theme.Text
	props.TextSize = props.TextSize or 16
	return UI.new("TextLabel", props)
end

function UI.button(props)
	props.BackgroundColor3 = props.BackgroundColor3 or UI.Theme.PanelLight
	props.Font = props.Font or UI.Theme.FontBold
	props.TextColor3 = props.TextColor3 or UI.Theme.Text
	props.TextSize = props.TextSize or 16
	props.AutoButtonColor = true
	props.BorderSizePixel = 0
	props.Corner = props.Corner or 6
	return UI.new("TextButton", props)
end

-- A bar with a fill frame; returns (container, setFraction)
function UI.bar(props, color)
	local back = UI.frame(props)
	back.BackgroundColor3 = Color3.fromRGB(25, 20, 18)
	local fill = UI.frame({ Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, Parent = back, Corner = props.Corner })
	return back, function(f)
		fill.Size = UDim2.fromScale(math.clamp(f, 0, 1), 1)
	end
end

function UI.list(parent, padding, horizontal)
	return UI.new("UIListLayout", {
		Padding = UDim.new(0, padding or 6),
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

return UI
