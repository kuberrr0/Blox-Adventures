--!nonstrict
-- Roblox Terrain landscape for the generated world (used by WorldBuilder when Config/Visuals.UseTerrain is on).
-- Play areas stay flat at y = 0 (everything is placed there); hills and mountains rise between and around regions.
-- Rocky greybox masses (cliffs, mountains, ridges) get a terrain rock body inside their invisible collider,
-- so climbing keeps working exactly as before.
local TerrainBuilder = {}

local terrain = workspace.Terrain
local rng = Random.new(4242)

local REGION_MATERIAL = {
	Hollowmere = Enum.Material.Grass,
	Frostspine = Enum.Material.Snow,
	Saltreach = Enum.Material.Sand,
	TheRift = Enum.Material.Basalt,
}

local function fillTop(center: Vector3, size: Vector3, material, rot)
	terrain:FillBlock(CFrame.new(center) * (rot or CFrame.identity), size, material)
end

-- a lumpy hill: stacked balls with jittered centres
local function hill(pos: Vector3, height: number, radius: number, material, cap)
	local steps = math.max(3, math.floor(height / 12))
	for i = 0, steps do
		local t = i / steps
		local r = radius * (1 - t * 0.75)
		local c = pos + Vector3.new(rng:NextNumber(-0.15, 0.15) * radius, -radius * 0.55 + height * t, rng:NextNumber(-0.15, 0.15) * radius)
		terrain:FillBall(c, r, (cap and t > 0.6) and cap or material)
	end
end

local function inPlayArea(pos: Vector3, regions, margin)
	for _, r in regions do
		local half = r.Size / 2 + margin
		if math.abs(pos.X - r.Center.X) < half and math.abs(pos.Z - r.Center.Z) < half then
			return true
		end
	end
	return false
end

function TerrainBuilder.colors()
	local set = {
		[Enum.Material.Grass] = Color3.fromRGB(86, 116, 58),
		[Enum.Material.LeafyGrass] = Color3.fromRGB(96, 120, 60),
		[Enum.Material.Ground] = Color3.fromRGB(102, 86, 64),
		[Enum.Material.Mud] = Color3.fromRGB(70, 58, 46),
		[Enum.Material.Rock] = Color3.fromRGB(110, 106, 100),
		[Enum.Material.Slate] = Color3.fromRGB(96, 96, 96),
		[Enum.Material.Snow] = Color3.fromRGB(232, 238, 245),
		[Enum.Material.Glacier] = Color3.fromRGB(170, 205, 230),
		[Enum.Material.Sand] = Color3.fromRGB(196, 178, 140),
		[Enum.Material.Sandstone] = Color3.fromRGB(170, 140, 104),
		[Enum.Material.Basalt] = Color3.fromRGB(46, 38, 38),
		[Enum.Material.CrackedLava] = Color3.fromRGB(230, 90, 30),
	}
	for mat, color in set do
		pcall(function()
			terrain:SetMaterialColor(mat, color)
		end)
	end
	terrain.WaterColor = Color3.fromRGB(38, 74, 82)
	terrain.WaterTransparency = 0.55
	terrain.WaterReflectance = 0.6
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 8
	pcall(function()
		terrain.Decoration = true -- animated grass blades on Grass
	end)
end

-- regions: the Config/Regions table (entries with Center/Size). markers: Regions.Markers.
function TerrainBuilder.build(regions, markers)
	terrain:Clear()
	TerrainBuilder.colors()
	local list = {}
	for id, r in regions do
		if type(r) == "table" and r.Center and r.Size then
			list[id] = r
		end
	end

	-- 1. base ground everywhere, then each region's own surface
	fillTop(Vector3.new(0, -8, 0), Vector3.new(3200, 16, 3200), Enum.Material.Ground)
	fillTop(Vector3.new(0, -2, 0), Vector3.new(3200, 4, 3200), Enum.Material.LeafyGrass)
	for id, r in list do
		fillTop(Vector3.new(r.Center.X, -2, r.Center.Z), Vector3.new(r.Size + 40, 4, r.Size + 40), REGION_MATERIAL[id] or Enum.Material.Grass)
	end

	-- 2. surface variation (flat, just material patches) inside play areas
	for id, r in list do
		local half = r.Size / 2
		for _ = 1, 40 do
			local pos = r.Center + Vector3.new(rng:NextNumber(-half, half), -1, rng:NextNumber(-half, half))
			local mat = ({
				Hollowmere = Enum.Material.LeafyGrass, Frostspine = Enum.Material.Glacier,
				Saltreach = Enum.Material.Sandstone, TheRift = Enum.Material.CrackedLava,
			})[id] or Enum.Material.Ground
			if id == "TheRift" and rng:NextNumber() < 0.6 then
				mat = Enum.Material.Slate
			end
			fillTop(pos, Vector3.new(rng:NextNumber(16, 48), 2, rng:NextNumber(16, 48)), mat, CFrame.Angles(0, rng:NextNumber(0, 3), 0))
		end
	end

	-- 3. roads (dirt) from Hollowmere to each gate, and village paths
	local road = Enum.Material.Ground
	fillTop(Vector3.new(0, -1, -470), Vector3.new(26, 2, 360), road)
	fillTop(Vector3.new(470, -1, 0), Vector3.new(360, 2, 26), road)
	fillTop(Vector3.new(0, -1, 470), Vector3.new(26, 2, 360), road)
	fillTop(Vector3.new(-70, -1, 35), Vector3.new(160, 2, 12), road, CFrame.Angles(0, math.rad(25), 0))
	fillTop(Vector3.new(110, -1, 110), Vector3.new(12, 2, 230), road, CFrame.Angles(0, math.rad(-40), 0))

	-- 4. water: the pond and the Saltreach sea
	if markers and markers.Pond then
		local p = markers.Pond
		terrain:FillBlock(CFrame.new(p.X, -4, p.Z), Vector3.new(64, 8, 48), Enum.Material.Air)
		terrain:FillBlock(CFrame.new(p.X, -10, p.Z), Vector3.new(72, 4, 56), Enum.Material.Mud)
		terrain:FillBlock(CFrame.new(p.X, -4.5, p.Z), Vector3.new(60, 7, 44), Enum.Material.Water)
	end
	if list.Saltreach then
		local c = list.Saltreach.Center
		terrain:FillBlock(CFrame.new(c.X + 600, -6, c.Z), Vector3.new(640, 12, 1600), Enum.Material.Air)
		terrain:FillBlock(CFrame.new(c.X + 600, -14, c.Z), Vector3.new(640, 4, 1600), Enum.Material.Sand)
		terrain:FillBlock(CFrame.new(c.X + 600, -6.5, c.Z), Vector3.new(640, 11, 1600), Enum.Material.Water)
	end

	-- 5. hills between regions and a mountain range around the world
	for _ = 1, 90 do
		local pos = Vector3.new(rng:NextNumber(-1400, 1400), 0, rng:NextNumber(-1400, 1400))
		local radius = rng:NextNumber(40, 90)
		-- keep clear of play areas and the roads (which run along the x and z axes)
		local clear = not inPlayArea(pos, list, radius * 0.9) and math.abs(pos.X) > radius + 25 and math.abs(pos.Z) > radius + 25
		local saltSea = list.Saltreach and pos.X > list.Saltreach.Center.X + 200
		if clear and not saltSea then
			local snowy = pos.Z < -500
			local rift = pos.Z > 500
			local mat = snowy and Enum.Material.Snow or (rift and Enum.Material.Basalt or Enum.Material.Grass)
			hill(pos, rng:NextNumber(18, 60), radius, mat, snowy and Enum.Material.Snow or Enum.Material.Rock)
		end
	end
	for i = 1, 64 do
		local a = i / 64 * math.pi * 2
		local d = rng:NextNumber(1450, 1600)
		local pos = Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local east = pos.X > 1100 and math.abs(pos.Z) < 900
		if not east then
			local northern = pos.Z < -400
			hill(pos, rng:NextNumber(120, 260), rng:NextNumber(150, 230), Enum.Material.Rock, northern and Enum.Material.Snow or Enum.Material.Slate)
		end
	end
end

-- Put a natural rock body inside a box-shaped placeholder (cliff, mountain, ridge). The placeholder stays as the
-- invisible collider; the terrain stays 1.5 studs inside it so climbing raycasts still hit the tagged part.
function TerrainBuilder.rockMass(part: BasePart, material, cap)
	local inset = 1.5
	local size = part.Size - Vector3.new(inset * 2, inset, inset * 2)
	if size.X < 4 or size.Y < 4 or size.Z < 4 then
		return
	end
	terrain:FillBlock(part.CFrame * CFrame.new(0, -inset / 2, 0), size, material)
	-- rounded, lumpy top edge
	local top = part.CFrame * CFrame.new(0, part.Size.Y / 2 - inset, 0)
	local n = math.clamp(math.floor((part.Size.X + part.Size.Z) / 14), 3, 14)
	for _ = 1, n do
		local x = rng:NextNumber(-0.5, 0.5) * (size.X - 6)
		local z = rng:NextNumber(-0.5, 0.5) * (size.Z - 6)
		local r = math.min(size.X, size.Z) * rng:NextNumber(0.12, 0.22)
		terrain:FillBall((top * CFrame.new(x, -r * 0.8, z)).Position, r, cap or material)
	end
end

return TerrainBuilder
