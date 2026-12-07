--!nonstrict
-- Client-side visual effect primitives built only from Roblox parts, lights and particles (no uploads needed).
-- Everything made here is local to this client and cleans itself up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config.Fx)

local FxLib = {}
FxLib.Config = Config

local function folder()
	local cam = workspace.CurrentCamera
	local f = cam:FindFirstChild("LanternfallFx")
	if not f then
		f = Instance.new("Folder")
		f.Name = "LanternfallFx"
		f.Parent = cam
	end
	return f
end
FxLib.folder = folder

local function tween(inst, t, props, style, dir)
	local tw = TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
FxLib.tween = tween

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	for k, v in props do
		p[k] = v
	end
	p.Parent = props.Parent or folder()
	return p
end
FxLib.part = part

local function seq(a, b)
	if typeof(a) == "number" then
		return NumberSequence.new(a, b or a)
	end
	return a
end

local function colorSeq(a, b)
	if typeof(a) == "Color3" then
		return ColorSequence.new(a, b or a)
	end
	return a
end

-- Visible budget: skip effects far from the camera.
function FxLib.near(pos, range)
	local cam = workspace.CurrentCamera
	return pos and cam and (cam.CFrame.Position - pos).Magnitude <= (range or Config.Range)
end

local function quality()
	local ok, q = pcall(function()
		return UserSettings().GameSettings.SavedQualityLevel.Value
	end)
	q = ok and q or 0
	if q == 0 then
		return 1 -- automatic
	end
	return math.clamp(q / 7, 0.35, 1)
end

-- An emitter at a point (or on an attachment/part when `at` is an Instance).
-- opts: texture, color(s), size(s), transparency(s), speed {min,max}, lifetime {min,max}, spread, accel, drag,
--       light (LightEmission), rot (RotSpeed range), squash, orientation, direction (EmissionDirection), shape...
function FxLib.emitter(at, opts)
	local holder, att
	if typeof(at) == "Vector3" then
		att = Instance.new("Attachment")
		att.WorldPosition = at
		att.Parent = workspace.Terrain
		holder = att
	elseif at:IsA("Attachment") or at:IsA("BasePart") then
		att = at
	end
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = opts.texture or Config.Textures.Spark
	e.Color = colorSeq(opts.color or Color3.new(1, 1, 1), opts.color2)
	e.Size = seq(opts.size or 0.4, opts.size2 or 0)
	e.Transparency = seq(opts.transparency or 0, opts.transparency2 or 1)
	local sp = opts.speed or { 10, 20 }
	e.Speed = NumberRange.new(sp[1], sp[2])
	local lt = opts.lifetime or { 0.2, 0.4 }
	e.Lifetime = NumberRange.new(lt[1], lt[2])
	e.SpreadAngle = opts.spread or Vector2.new(180, 180)
	e.Acceleration = opts.accel or Vector3.zero
	e.Drag = opts.drag or 0
	e.LightEmission = opts.light or 0
	e.LightInfluence = opts.lightInfluence or (opts.light and opts.light > 0 and 0 or 1)
	if opts.rot then
		e.RotSpeed = NumberRange.new(opts.rot[1], opts.rot[2])
		e.Rotation = NumberRange.new(0, 360)
	end
	if opts.squash then
		e.Squash = seq(opts.squash)
	end
	if opts.orientation then
		e.Orientation = opts.orientation
	end
	if opts.direction then
		e.EmissionDirection = opts.direction
	end
	if opts.rate then
		e.Rate = opts.rate
	end
	if opts.zoffset then
		e.ZOffset = opts.zoffset
	end
	if opts.lockedToPart then
		e.LockedToPart = true
	end
	e.Parent = att
	return e, holder
end

-- One-shot burst of n particles. Returns nothing; cleans up after the longest lifetime.
function FxLib.burst(at, n, opts)
	if typeof(at) == "Vector3" and not FxLib.near(at) then
		return
	end
	local e, holder = FxLib.emitter(at, opts)
	e:Emit(math.max(1, math.floor(n * quality() + 0.5)))
	local life = (opts.lifetime and opts.lifetime[2] or 0.4) + 0.1
	Debris:AddItem(holder or e, life)
end

-- Neon ball that pops and fades, with an optional light.
function FxLib.flash(pos, color, size, duration, lightRange)
	if not FxLib.near(pos) then
		return
	end
	duration = duration or 0.15
	local p = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * (size or 2) * 0.4, Color = color, Transparency = 0.1, CFrame = CFrame.new(pos) })
	tween(p, duration, { Size = Vector3.one * (size or 2), Transparency = 1 })
	if lightRange then
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = lightRange
		l.Brightness = 4
		l.Shadows = false
		l.Parent = p
		tween(l, duration * 1.5, { Brightness = 0 })
	end
	Debris:AddItem(p, duration * 1.6)
end

-- Flat ring on the ground that grows from 0 to radius and fades.
function FxLib.ring(pos, radius, color, duration, opts)
	if not FxLib.near(pos, (opts and opts.range) or nil) then
		return
	end
	opts = opts or {}
	duration = duration or 0.35
	local cf = opts.cframe or (CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)))
	local thick = opts.thickness or 0.25
	local p = part({
		Shape = Enum.PartType.Cylinder, Size = Vector3.new(thick, 1, 1), Color = color, CFrame = cf,
		Transparency = opts.transparency or 0.2, Material = opts.material or Enum.Material.Neon,
	})
	tween(p, duration, { Size = Vector3.new(thick * 0.4, radius * 2, radius * 2), Transparency = 1 })
	Debris:AddItem(p, duration + 0.05)
end

-- Shockwave: a ground ring + a vertical dust skirt.
function FxLib.shockwave(pos, radius, color, duration)
	FxLib.ring(pos + Vector3.new(0, 0.2, 0), radius, color, duration, { thickness = 0.35, transparency = 0.15 })
	FxLib.ring(pos + Vector3.new(0, 0.3, 0), radius * 0.7, Color3.new(1, 1, 1), duration * 0.7, { thickness = 0.2, transparency = 0.4 })
	FxLib.dust(pos, radius, 1)
end

-- Ground dust puff scaled to a radius.
function FxLib.dust(pos, radius, strength, color)
	FxLib.burst(pos + Vector3.new(0, 0.5, 0), 6 + radius * 1.5 * (strength or 1), {
		texture = Config.Textures.Smoke, color = color or Config.DustColor, size = radius * 0.35, size2 = radius * 0.6,
		transparency = 0.45, transparency2 = 1, speed = { radius * 0.8, radius * 2 }, lifetime = { 0.5, 1.1 },
		spread = Vector2.new(80, 80), drag = 3, accel = Vector3.new(0, 2, 0), rot = { -40, 40 },
	})
end

-- Sparks flying from a point.
function FxLib.sparks(pos, n, color, speed, size)
	FxLib.burst(pos, n, {
		color = color or Color3.fromRGB(255, 220, 150), size = size or 0.35, size2 = 0, light = 1,
		speed = { (speed or 25) * 0.5, speed or 25 }, lifetime = { 0.12, 0.35 }, accel = Vector3.new(0, -60, 0), drag = 2,
		squash = 1.5, orientation = Enum.ParticleOrientation.VelocityParallel,
	})
end

-- Small physical pebbles/shards thrown outward (local only, gone in ~1.5 s).
function FxLib.debris(pos, n, color, material, size, power)
	if not FxLib.near(pos, 150) then
		return
	end
	n = math.floor(n * quality() + 0.5)
	for _ = 1, n do
		local s = (size or 0.5) * (0.5 + math.random())
		local p = Instance.new("Part")
		p.Size = Vector3.new(s, s * 0.7, s)
		p.Color = color or Color3.fromRGB(110, 100, 90)
		p.Material = material or Enum.Material.Slate
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = CFrame.new(pos + Vector3.new(math.random() - 0.5, 0.5, math.random() - 0.5)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		p.CollisionGroup = Config.DebrisGroup
		p.Parent = folder()
		local dir = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5)
		dir = dir.Magnitude > 0.01 and dir.Unit or Vector3.new(1, 0, 0)
		local pw = power or 30
		p.AssemblyLinearVelocity = dir * pw * (0.4 + math.random() * 0.6) + Vector3.new(0, pw * (0.6 + math.random() * 0.6), 0)
		p.AssemblyAngularVelocity = Vector3.new(math.random() * 20, math.random() * 20, math.random() * 20)
		task.delay(1.0, function()
			if p.Parent then
				tween(p, 0.4, { Transparency = 1 })
			end
		end)
		Debris:AddItem(p, 1.5)
	end
end

-- A curved slash arc in front of a CFrame (e.g. the attacker's root), drawn with thin neon segments.
-- from/to are angles in degrees around the CFrame's up axis; tilt rolls the arc (degrees).
function FxLib.slash(cf, radius, from, to, color, duration, tilt, width)
	if not FxLib.near(cf.Position) then
		return
	end
	local segs = 9
	duration = duration or 0.18
	local base = cf * CFrame.Angles(0, 0, math.rad(tilt or 0))
	for i = 0, segs - 1 do
		local a0 = math.rad(from + (to - from) * i / segs)
		local a1 = math.rad(from + (to - from) * (i + 1) / segs)
		local p0 = base * Vector3.new(math.sin(a0) * radius, 0, -math.cos(a0) * radius)
		local p1 = base * Vector3.new(math.sin(a1) * radius, 0, -math.cos(a1) * radius)
		local len = (p1 - p0).Magnitude
		local w = (width or 0.35) * (0.3 + 0.7 * math.sin(math.pi * (i + 0.5) / segs))
		local p = part({
			Size = Vector3.new(w, 0.08, len + 0.05), Color = color, Transparency = 0.15,
			CFrame = CFrame.lookAt((p0 + p1) / 2, p1, base.UpVector),
		})
		task.delay(duration * i / segs * 0.5, function()
			tween(p, duration, { Transparency = 1, Size = Vector3.new(0.02, 0.02, len) })
		end)
		Debris:AddItem(p, duration * 1.6)
	end
end

-- Ghost copy of a character that fades out (dodges).
function FxLib.afterimage(character, color, duration, transparency)
	if not character or not character:FindFirstChild("HumanoidRootPart") then
		return
	end
	if not FxLib.near(character.HumanoidRootPart.Position) then
		return
	end
	duration = duration or 0.35
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Transparency < 0.9 and d.Size.Magnitude < 12 then
			local g = part({
				Size = d.Size, CFrame = d.CFrame, Color = color, Material = Enum.Material.ForceField,
				Transparency = transparency or 0.3,
			})
			tween(g, duration, { Transparency = 1 })
			Debris:AddItem(g, duration + 0.05)
		end
	end
end

-- A beam (chain, tether) between two points for a moment.
function FxLib.tether(fromInst, toPos, color, duration, width)
	local a0
	if typeof(fromInst) == "Instance" then
		a0 = Instance.new("Attachment")
		a0.Parent = fromInst
	else
		a0 = Instance.new("Attachment")
		a0.WorldPosition = fromInst
		a0.Parent = workspace.Terrain
	end
	local a1 = Instance.new("Attachment")
	a1.WorldPosition = toPos
	a1.Parent = workspace.Terrain
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Width0 = width or 0.25
	b.Width1 = width or 0.25
	b.FaceCamera = true
	b.Segments = 2
	b.Color = ColorSequence.new(color or Color3.fromRGB(150, 140, 130))
	b.Parent = a1
	Debris:AddItem(a0, duration or 0.35)
	Debris:AddItem(a1, duration or 0.35)
end

-- A short bright streak travelling from a to b (arrows, bolts).
function FxLib.streak(a, b, color, speed)
	local dist = (b - a).Magnitude
	if dist < 1 or not (FxLib.near(a) or FxLib.near(b)) then
		return
	end
	local len = math.min(4, dist)
	local p = part({ Size = Vector3.new(0.12, 0.12, len), Color = color, CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -len / 2) })
	local t = dist / (speed or 400)
	tween(p, t, { CFrame = CFrame.lookAt(b, b + (b - a).Unit) * CFrame.new(0, 0, len / 2) }, Enum.EasingStyle.Linear)
	task.delay(t, function()
		tween(p, 0.1, { Transparency = 1 })
	end)
	Debris:AddItem(p, t + 0.15)
end

-- A local light pulse at a point.
function FxLib.light(pos, color, range, brightness, duration)
	if not FxLib.near(pos) then
		return
	end
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range or 16
	l.Brightness = brightness or 3
	l.Shadows = false
	l.Parent = a
	tween(l, duration or 0.4, { Brightness = 0 })
	Debris:AddItem(a, (duration or 0.4) + 0.05)
end

-- Screen colour pulse (local player only), e.g. a parry or perfect dodge.
function FxLib.grade(props, duration)
	local Lighting = game:GetService("Lighting")
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "FxGrade"
	for k, v in props do
		cc[k] = v
	end
	cc.Parent = Lighting
	tween(cc, duration or 0.4, { Saturation = 0, Contrast = 0, Brightness = 0, TintColor = Color3.new(1, 1, 1) }, Enum.EasingStyle.Sine)
	Debris:AddItem(cc, (duration or 0.4) + 0.05)
end

return FxLib
