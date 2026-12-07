--!nonstrict
-- Model-loading layer: swaps greybox blocks for real 3D models when they exist in ReplicatedStorage.Assets.
-- Every function returns nil and changes nothing when the model is missing, so the greybox keeps working.
--
-- Placeholders keep doing their job (collision, Climbable tags, hitboxes, prompts); they are only made invisible.
-- Model parts are named `<Part>__<Material>__<RRGGBB>` (see tools/blender); the material and colour are applied here
-- unless the part already has its own texture. Layout comes from Config/AssetManifest, so the import settings
-- (scale, recentring) don't matter. Models without a manifest entry (e.g. your own Creator Store models) are
-- scaled as a whole and welded on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.Visuals)
local okManifest, Manifest = pcall(require, Shared.Config.AssetManifest)
if not okManifest then
	Manifest = {}
end

local Visuals = {}
Visuals.Config = Config

local R15_PARTS = {
	"Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm",
	"RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
}

-- Lookup ------------------------------------------------------------------------------------
local function assets()
	return ReplicatedStorage:FindFirstChild("Assets")
end

function Visuals.template(key)
	if not Config.Enabled or type(key) ~= "string" or key == "" then
		return nil
	end
	local folder = assets()
	if not folder then
		return nil
	end
	local t = folder:FindFirstChild(key, true)
	if t and (t:IsA("Model") or t:IsA("BasePart") or t:IsA("Folder")) then
		return t
	end
	return nil
end

function Visuals.has(key)
	return Visuals.template(key) ~= nil
end

-- Blender/importers add ".001"-style suffixes to repeated names; strip them before matching.
local function cleanName(name)
	return (string.gsub(name, "%.%d+$", ""))
end

local function baseName(name)
	return (string.match(name, "^(.-)__") or name)
end

local function templateParts(t)
	local out = {}
	if t:IsA("BasePart") then
		table.insert(out, t)
	end
	for _, d in t:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

-- Look ----------------------------------------------------------------------------------------
local function hasOwnTexture(p)
	if p:FindFirstChildOfClass("SurfaceAppearance") then
		return true
	end
	local ok, tex = pcall(function()
		return p.TextureID
	end)
	return ok and tex ~= nil and tex ~= ""
end

local function styleOf(p)
	local mat, hex = string.match(p.Name, "__(%a+)__(%x%x%x%x%x%x)")
	return mat, hex
end

local function prep(p, anchored, opts)
	p.Anchored = anchored
	p.CanCollide = opts and opts.collide or false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
	if not hasOwnTexture(p) then
		local mat, hex = styleOf(p)
		if mat then
			pcall(function()
				p.Material = Enum.Material[mat]
			end)
		end
		if hex then
			p.Color = Color3.fromHex(hex)
		end
	end
	if opts and opts.tint and string.find(baseName(p.Name), "Tint") then
		p.Color = opts.tint
	end
	if p.Material == Enum.Material.Neon then
		p.CastShadow = false
	end
	-- let Roblox swap in lower detail far away
	pcall(function()
		p.RenderFidelity = Enum.RenderFidelity.Automatic
	end)
end

-- Clone the template's parts into a new Model, laid out from the manifest around `baseCF`
-- (bottom centre of the model). `scale` is a number or a Vector3 (per-axis stretch).
local function build(key, baseCF, scale, anchored, opts)
	local t = Visuals.template(key)
	if not t then
		return nil
	end
	local entry = Manifest[key]
	local model = Instance.new("Model")
	model.Name = "Visual_" .. key
	local sv = typeof(scale) == "Vector3" and scale or Vector3.new(scale, scale, scale)
	local parts = {}
	local laidOut = entry and entry.Parts
	if laidOut then
		for _, src in templateParts(t) do
			local info = entry.Parts[cleanName(src.Name)]
			if info then
				local p = src:Clone()
				p.Name = cleanName(src.Name)
				for _, c in p:GetChildren() do
					if c:IsA("BasePart") or c:IsA("Script") or c:IsA("LocalScript") then
						c:Destroy()
					end
				end
				p.Size = info.S * sv
				p.CFrame = baseCF * CFrame.new(info.C * sv)
				prep(p, anchored, opts)
				p.Parent = model
				parts[p] = info
			end
		end
	end
	if next(parts) == nil then
		-- no manifest (custom model): clone whole, scale uniformly to its own bounding box
		local c = t:Clone()
		local m = c
		if c:IsA("BasePart") then
			m = Instance.new("Model")
			c.Parent = m
		end
		for _, d in m:GetDescendants() do
			if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Humanoid") then
				d:Destroy()
			end
		end
		local cf, size = m:GetBoundingBox()
		local target = opts and opts.targetSize
		local k = typeof(scale) == "number" and scale or 1
		if target then
			k = math.min(target.X / size.X, target.Y / size.Y, target.Z / size.Z)
		end
		pcall(function()
			m:ScaleTo(m:GetScale() * k)
		end)
		cf, size = m:GetBoundingBox()
		m:PivotTo(baseCF * CFrame.new(0, size.Y / 2, 0) * cf:ToObjectSpace(m:GetPivot()))
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				prep(d, anchored, opts)
				d.Parent = model
				parts[d] = false
			end
		end
		m:Destroy()
	end
	return model, parts, entry
end

local function hide(inst)
	local list = {}
	local function one(p)
		if p:IsA("BasePart") and not p:GetAttribute("IsVisual") then
			p.Transparency = 1
			table.insert(list, p)
		elseif p:IsA("Decal") or p:IsA("Texture") then
			p.Transparency = 1
		end
	end
	one(inst)
	for _, d in inst:GetDescendants() do
		one(d)
	end
	return list
end

local function markVisual(model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("IsVisual", true)
		end
	end
	model:SetAttribute("IsVisual", true)
end

-- Props ---------------------------------------------------------------------------------------
local function proxyBox(target)
	if target:IsA("BasePart") then
		return target.CFrame, target.Size
	end
	return target:GetBoundingBox()
end

-- Replace a placeholder part/model with a static prop. Returns the visual Model or nil.
function Visuals.dressProp(target, key, opts)
	opts = opts or {}
	if not target or not Visuals.has(key) then
		return nil
	end
	local entry = Manifest[key]
	local cf, realSize = proxyBox(target)
	if opts.cframe then
		cf = opts.cframe
	end
	local size = realSize * (opts.scale or Config.PropScale[key] or 1)
	local fit = opts.fit or Config.PropFit[key] or "Fit"
	local msize = entry and entry.Size or size
	-- bottom centre of the placeholder, in its own orientation
	local bottom = cf * CFrame.new(0, -realSize.Y / 2, 0) * CFrame.Angles(0, math.rad(opts.yaw or 0), 0)
	local visual
	if fit == "Tile" and entry then
		-- repeat the segment along the longer horizontal axis
		local alongX = size.X >= size.Z
		local length = alongX and size.X or size.Z
		local k = size.Y / msize.Y
		local seg = msize.X * k
		local n = math.max(1, math.floor(length / seg + 0.5))
		local stretch = length / (n * seg)
		visual = Instance.new("Model")
		visual.Name = "Visual_" .. key
		local turn = alongX and CFrame.identity or CFrame.Angles(0, math.rad(90), 0)
		for i = 1, n do
			local offset = (-length / 2) + seg * stretch * (i - 0.5)
			local segCF = bottom * turn * CFrame.new(offset, 0, 0)
			local m = build(key, segCF, Vector3.new(k * stretch, k, k), true, opts)
			if m then
				for _, p in m:GetChildren() do
					p.Parent = visual
				end
				m:Destroy()
			end
		end
	else
		local scale
		if fit == "Stretch" then
			scale = Vector3.new(size.X / msize.X, size.Y / msize.Y, size.Z / msize.Z)
		elseif fit == "Height" then
			scale = size.Y / msize.Y
		elseif fit == "Footprint" then
			scale = math.min(size.X / msize.X, size.Z / msize.Z)
		else
			scale = math.min(size.X / msize.X, size.Y / msize.Y, size.Z / msize.Z)
		end
		visual = build(key, bottom, scale, true, { collide = opts.collide, tint = opts.tint, targetSize = size })
	end
	if not visual then
		return nil
	end
	markVisual(visual)
	visual.Parent = opts.parent or (target:IsA("Model") and target or target.Parent)
	if opts.hide ~= false then
		hide(target)
	end
	target:SetAttribute("HasVisual", true)
	-- mirror gathering state (GatherService sets Depleted instead of fading the hidden placeholder)
	target:GetAttributeChangedSignal("Depleted"):Connect(function()
		local gone = target:GetAttribute("Depleted") == true
		for _, p in visual:GetDescendants() do
			if p:IsA("BasePart") then
				p.Transparency = gone and 0.85 or 0
			end
		end
	end)
	-- lamps light up with the placeholder's light
	for _, light in target:GetDescendants() do
		if light:IsA("PointLight") or light:IsA("SpotLight") then
			local function sync()
				for _, p in visual:GetDescendants() do
					if p:IsA("BasePart") and baseName(p.Name) == "Lamp" then
						p.Material = light.Enabled and Enum.Material.Neon or Enum.Material.Glass
					end
				end
			end
			light:GetPropertyChangedSignal("Enabled"):Connect(sync)
			sync()
		end
	end
	return visual
end

-- Creatures (beasts, mounts) --------------------------------------------------------------------
-- opts: root (BasePart), seat (world CFrame where the rider sits, for mounts), groundY, breakable (name),
--       scale (override)
function Visuals.dressCreature(model, key, opts)
	opts = opts or {}
	if not model or not Visuals.has(key) then
		return nil
	end
	local entry = Manifest[key]
	local root = opts.root or model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local cf, size = model:GetBoundingBox()
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local rot = look.Magnitude > 0.01 and CFrame.lookAt(Vector3.zero, look.Unit) or CFrame.identity
	local s, baseCF
	if entry and entry.Seat and opts.seat then
		local groundY = opts.groundY or (cf.Position.Y - size.Y / 2)
		local seatPos = opts.seat.Position
		s = opts.scale or math.max(0.2, (seatPos.Y - groundY) / entry.Seat.Y)
		baseCF = CFrame.new(seatPos) * rot * CFrame.new(-entry.Seat * s)
	else
		local msize = entry and entry.Size or size
		s = opts.scale or (size.Z / msize.Z)
		if msize.Y * s > size.Y * 1.7 then
			s = size.Y * 1.7 / msize.Y
		end
		local bottomY = cf.Position.Y - size.Y / 2
		baseCF = CFrame.new(root.Position.X, bottomY, root.Position.Z) * rot
	end
	local hidden = hide(model)
	local visual, parts = build(key, baseCF, s, false, { targetSize = size })
	if not visual then
		for _, p in hidden do
			p.Transparency = 0
		end
		return nil
	end
	-- joints: one Motor6D per segment, pivoting where the manifest says
	local segParts = {}
	if entry and entry.Segs then
		for p in parts do
			local b = baseName(p.Name)
			if entry.Segs[b] then
				segParts[b] = p
			end
		end
		for segName, seg in entry.Segs do
			local p = segParts[segName]
			if p then
				local pivot = baseCF * CFrame.new(seg.Pivot * s)
				local m = Instance.new("Motor6D")
				m.Name = "Proc_" .. segName
				m.Part0 = root
				m.Part1 = p
				m.C0 = root.CFrame:ToObjectSpace(pivot)
				m.C1 = p.CFrame:ToObjectSpace(pivot)
				m:SetAttribute("Kind", seg.Kind)
				m:SetAttribute("Seg", segName)
				m.Parent = p
			end
		end
	end
	for p in parts do
		local b = baseName(p.Name)
		if not segParts[b] then
			local owner = root
			for segName, sp in segParts do
				if string.sub(b, 1, #segName + 1) == segName .. "_" then
					owner = sp
					break
				end
			end
			local w = Instance.new("WeldConstraint")
			w.Part0 = owner
			w.Part1 = p
			w.Parent = p
		end
	end
	markVisual(visual)
	visual:SetAttribute("Scale", s)
	visual:SetAttribute("Height", (entry and entry.Size and entry.Size.Y or size.Y) * s)
	visual.Parent = model
	CollectionService:AddTag(visual, "ProcRig")
	if opts.breakable then
		local function check()
			if model:GetAttribute("PartBroken") then
				for p in parts do
					if p.Parent and string.find(p.Name, opts.breakable, 1, true) then
						p:Destroy()
					end
				end
			end
		end
		model:GetAttributeChangedSignal("PartBroken"):Connect(check)
		check()
	end
	return visual
end

-- Outfits (R15 humanoids) -----------------------------------------------------------------------
-- opts: tint (Color3 for *Tint pieces), keepAccessories (bool)
function Visuals.dressOutfit(character, key, opts)
	opts = opts or {}
	if not character or not Visuals.has(key) then
		return nil
	end
	local entry = Manifest[key]
	if not entry or entry.Kind ~= "Outfit" then
		return nil
	end
	local old = character:FindFirstChild("Visual_Outfit")
	if old then
		old:Destroy()
	end
	local t = Visuals.template(key)
	local outfit = Instance.new("Model")
	outfit.Name = "Visual_Outfit"
	local count = 0
	for _, src in templateParts(t) do
		local info = entry.Parts[cleanName(src.Name)]
		local limb = info and character:FindFirstChild(info.Limb)
		if limb and limb:IsA("BasePart") then
			local p = src:Clone()
			p.Name = cleanName(src.Name)
			for _, c in p:GetChildren() do
				if c:IsA("BasePart") then
					c:Destroy()
				end
			end
			p.Size = limb.Size * info.Ratio
			local offset = CFrame.new(limb.Size * info.Offset)
			p.CFrame = limb.CFrame * offset
			prep(p, false, opts)
			local w = Instance.new("Weld")
			w.Part0 = limb
			w.Part1 = p
			w.C0 = offset
			w.Parent = p
			p.Parent = outfit
			count += 1
		end
	end
	if count == 0 then
		outfit:Destroy()
		return nil
	end
	for _, name in R15_PARTS do
		local limb = character:FindFirstChild(name)
		if limb and limb:IsA("BasePart") and not (entry.KeepHead and name == "Head") then
			limb.Transparency = 1
			for _, d in limb:GetChildren() do
				if d:IsA("Decal") then
					d.Transparency = 1
				end
			end
		end
	end
	if not opts.keepAccessories then
		for _, d in character:GetChildren() do
			if d:IsA("Accessory") and not (entry.KeepHead and d.AccessoryType == Enum.AccessoryType.Hair) then
				d:Destroy()
			end
		end
	end
	markVisual(outfit)
	outfit.Parent = character
	return outfit
end

-- Weapons: fit a weapon model along a blade/handle placeholder (long axis = placeholder's Z, grip at +Z end).
function Visuals.dressWeapon(blade, key)
	if not blade or not Visuals.has(key) then
		return nil
	end
	local entry = Manifest[key]
	local length = blade.Size.Z
	local s = entry and (length / entry.Size.Y) or 1
	local baseCF = blade.CFrame * CFrame.new(0, 0, length / 2) * CFrame.Angles(math.rad(-90), 0, 0)
	local visual, parts = build(key, baseCF, s, false, { targetSize = Vector3.new(length, length, length) })
	if not visual then
		return nil
	end
	for p in parts do
		local w = Instance.new("WeldConstraint")
		w.Part0 = blade
		w.Part1 = p
		w.Parent = p
	end
	blade.Transparency = 1
	markVisual(visual)
	visual.Parent = blade.Parent
	return visual
end

return Visuals
