--!nonstrict
-- Builds a greybox world from Config/Regions so the game is playable straight from Rojo.
-- If Workspace already has a Folder named "Map" with attribute Handmade = true, nothing is built:
-- the hand-made map just needs the same CollectionService tags (see docs/STUDIO.md).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local Regions = require(ReplicatedStorage.Shared.Config.Regions)
local Visuals = require(ReplicatedStorage.Shared.Visuals)
local TerrainBuilder = require(script.Parent.TerrainBuilder)
local M = Regions.Markers
local useTerrain = Visuals.Config.Enabled and Visuals.Config.UseTerrain

local WorldBuilder = {}

local rng = Random.new(1337)
local visRng = Random.new(7) -- separate stream so model choices never shift the greybox layout
local map: Folder
local shardCount = 0

local function tag(inst, ...)
	for _, t in { ... } do
		CollectionService:AddTag(inst, t)
	end
	return inst
end

local function block(parent, name, size, cf, color, material, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color or Color3.fromRGB(150, 150, 150)
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function folder(name, parent)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent or map
	return f
end

local function at(pos: Vector3, y: number?)
	return CFrame.new(pos.X, y or pos.Y, pos.Z)
end

local function marker(name, pos)
	local p = block(map.Markers, name, Vector3.new(1, 1, 1), at(pos, pos.Y + 0.5), nil, nil, { Transparency = 1, CanCollide = false, CanQuery = false })
	p:SetAttribute("MarkerId", name)
	tag(p, "Marker")
	return p
end

-- Visuals (3D models over the greybox; no-ops when a model isn't imported) ----------------------
local function dress(target, key, opts)
	local ok, err = pcall(Visuals.dressProp, target, key, opts)
	if not ok then
		warn("[WorldBuilder] could not dress", key, err)
	end
end

local function pick(...)
	local keys = { ... }
	return keys[visRng:NextInteger(1, #keys)]
end

-- Turn a box placeholder into a terrain rock body (it stays as the invisible collider).
local function rockify(part, material, cap)
	if not useTerrain then
		return
	end
	local ok, err = pcall(TerrainBuilder.rockMass, part, material, cap)
	if ok then
		part.Transparency = 1
	else
		warn("[WorldBuilder] rockMass failed", err)
	end
end

local function hideForTerrain(part)
	if useTerrain then
		part.Transparency = 1
	end
end

-- Ground ---------------------------------------------------------------------------------
local function buildGround()
	if useTerrain then
		local ok, err = pcall(TerrainBuilder.build, Regions, M)
		if ok then
			return
		end
		warn("[WorldBuilder] terrain failed, using flat ground:", err)
	end
	local g = folder("Ground")
	for id, r in Regions do
		if type(r) == "table" and r.Center then
			local plate = block(g, id, Vector3.new(r.Size, 4, r.Size), at(r.Center, -2), r.Ground,
				id == "Frostspine" and Enum.Material.Snow or (id == "TheRift" and Enum.Material.Basalt or (id == "Saltreach" and Enum.Material.Sand or Enum.Material.Grass)))
			plate:SetAttribute("Region", id)
		end
	end
	-- roads from Hollowmere to each region
	local roadColor = Color3.fromRGB(140, 115, 80)
	block(g, "RoadNorth", Vector3.new(30, 4, 340), CFrame.new(0, -1.9, -470), roadColor, Enum.Material.Ground)
	block(g, "RoadEast", Vector3.new(340, 4, 30), CFrame.new(470, -1.9, 0), roadColor, Enum.Material.Ground)
	block(g, "RoadSouth", Vector3.new(30, 4, 340), CFrame.new(0, -1.9, 470), roadColor, Enum.Material.Ground)
	-- local paths in Hollowmere
	block(g, "PathVillage", Vector3.new(160, 4.05, 14), CFrame.new(-70, -1.9, 35) * CFrame.Angles(0, math.rad(25), 0), roadColor, Enum.Material.Ground)
	block(g, "PathFort", Vector3.new(14, 4.05, 230), CFrame.new(110, -1.9, 110) * CFrame.Angles(0, math.rad(-40), 0), roadColor, Enum.Material.Ground)
end

-- Props ----------------------------------------------------------------------------------
local function tree(parent, pos, style)
	local m = Instance.new("Model")
	m.Name = "Tree"
	local h = rng:NextNumber(14, 24)
	local trunkColor = style == "dead" and Color3.fromRGB(50, 35, 30) or Color3.fromRGB(95, 70, 45)
	m.PrimaryPart = block(m, "Trunk", Vector3.new(2.5, h, 2.5), at(pos, h / 2), trunkColor, Enum.Material.Wood)
	if style == "pine" then
		for i = 0, 2 do
			local s = 14 - i * 4
			block(m, "Leaves" .. i, Vector3.new(s, 6, s), at(pos, h - 4 + i * 4), Color3.fromRGB(40, 80, 60), Enum.Material.Grass)
		end
	elseif style ~= "dead" then
		local leaves = block(m, "Leaves", Vector3.new(12, 12, 12), at(pos, h + 2), Color3.fromRGB(60, 120, 50), Enum.Material.Grass)
		leaves.Shape = Enum.PartType.Ball
	end
	m.Parent = parent
	dress(m, style == "pine" and "Tree_Pine" or (style == "dead" and "Tree_Dead" or pick("Tree_Oak", "Tree_Oak2")), { yaw = visRng:NextNumber(0, 360) })
	return m
end

local function rock(parent, pos, size, color)
	local r = block(parent, "Rock", size, at(pos, size.Y / 2 - 0.5) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), color or Color3.fromRGB(110, 110, 115), Enum.Material.Slate)
	dress(r, size.Y > size.X * 1.5 and "Spire" or pick("Rock", "Rock2", "Rock_Moss"))
	return r
end

local function house(parent, pos, rot, color, key)
	local m = Instance.new("Model")
	m.Name = "House"
	local base = CFrame.new(pos) * CFrame.Angles(0, math.rad(rot or 0), 0)
	block(m, "Walls", Vector3.new(18, 12, 14), base * CFrame.new(0, 6, 0), color or Color3.fromRGB(200, 185, 150), Enum.Material.WoodPlanks)
	local roof1 = Instance.new("WedgePart")
	roof1.Anchored = true
	roof1.Size = Vector3.new(18, 6, 8)
	roof1.CFrame = base * CFrame.new(0, 15, -3.5)
	roof1.Color = Color3.fromRGB(130, 60, 45)
	roof1.Material = Enum.Material.Slate
	roof1.Parent = m
	local roof2 = roof1:Clone()
	roof2.CFrame = base * CFrame.new(0, 15, 3.5) * CFrame.Angles(0, math.pi, 0)
	roof2.Parent = m
	tag(m.Walls, "Climbable")
	m.PrimaryPart = m.Walls
	m.Parent = parent
	dress(m, key or "House")
	return m
end

local function enemySpawn(parent, enemy, pos, count, radius, respawn)
	local p = block(parent, "Spawn_" .. enemy, Vector3.new(2, 1, 2), at(pos, 0.5), Color3.new(1, 0, 0), nil, { Transparency = 1, CanCollide = false, CanQuery = false })
	p:SetAttribute("Enemy", enemy)
	p:SetAttribute("Count", count or 1)
	p:SetAttribute("Radius", radius or 10)
	p:SetAttribute("Respawn", respawn or 60)
	tag(p, "EnemySpawn")
	return p
end

local function gatherNode(parent, item, pos, amount, respawn)
	local looks = {
		Wood = { Vector3.new(6, 3, 3), Color3.fromRGB(120, 85, 50), Enum.Material.Wood },
		IronOre = { Vector3.new(5, 4, 5), Color3.fromRGB(120, 100, 90), Enum.Material.Slate },
		Herb = { Vector3.new(3, 2, 3), Color3.fromRGB(80, 170, 80), Enum.Material.Grass },
		FrostCrystal = { Vector3.new(3, 5, 3), Color3.fromRGB(160, 220, 255), Enum.Material.Ice },
		SaltIron = { Vector3.new(5, 4, 5), Color3.fromRGB(90, 120, 130), Enum.Material.Slate },
	}
	local look = looks[item] or looks.Herb
	local p = block(parent, item .. "Node", look[1], at(pos, pos.Y + look[1].Y / 2), look[2], look[3])
	local models = { Wood = "LogPile", IronOre = "Ore_Iron", Herb = "HerbBush", FrostCrystal = "Crystal_Frost", SaltIron = "Ore_SaltIron" }
	dress(p, models[item], { yaw = visRng:NextNumber(0, 360) })
	p:SetAttribute("Item", item)
	p:SetAttribute("Amount", amount or 2)
	p:SetAttribute("Respawn", respawn or 45)
	tag(p, "GatherNode")
	return p
end

local function shard(parent, pos)
	shardCount += 1
	local p = block(parent, "Emberglass", Vector3.new(1.5, 3, 1.5), at(pos, pos.Y + 2) * CFrame.Angles(0, 0, math.rad(15)),
		Color3.fromRGB(255, 140, 40), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 140, 40)
	light.Range = 14
	light.Parent = p
	p:SetAttribute("Item", "Emberglass")
	p:SetAttribute("Amount", 1)
	p:SetAttribute("ShardId", "shard" .. shardCount)
	tag(p, "GatherNode", "EmberglassShard")
	dress(p, "Crystal_Emberglass", { cframe = at(pos, pos.Y + 1.5), yaw = visRng:NextNumber(0, 360) })
	return p
end

local function grapplePoint(parent, pos)
	local p = block(parent, "GrapplePoint", Vector3.new(1.5, 1.5, 1.5), at(pos), Color3.fromRGB(255, 210, 90), Enum.Material.Neon, { Shape = Enum.PartType.Ball, CanCollide = false })
	tag(p, "GrapplePoint")
	return p
end

local function pillar(parent, pos, height, withHook)
	local p = block(parent, "Pillar", Vector3.new(8, height, 8), at(pos, height / 2), Color3.fromRGB(140, 135, 125), Enum.Material.Cobblestone)
	tag(p, "Climbable")
	dress(p, "Pillar", { yaw = visRng:NextNumber(0, 360) })
	if withHook then
		grapplePoint(parent, pos + Vector3.new(0, height + 4, 0))
	end
	return p
end

local function lanternPost(parent, def)
	local m = Instance.new("Model")
	m.Name = "LanternPost_" .. def.Id
	local pole = block(m, "Pole", Vector3.new(1, 10, 1), at(def.Position, 5), Color3.fromRGB(60, 45, 35), Enum.Material.Wood)
	local lamp = block(m, "Lamp", Vector3.new(2, 2, 2), at(def.Position, 10.5), Color3.fromRGB(80, 70, 60), Enum.Material.Glass)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 190, 90)
	light.Range = 20
	light.Enabled = false
	light.Parent = lamp
	m.PrimaryPart = pole
	m:SetAttribute("PostId", def.Id)
	m:SetAttribute("PostName", def.Name)
	tag(m, "LanternPost")
	m.Parent = parent
	dress(m, "LanternPost", { fit = "Height" })
end

local function walls(parent, center, size, height, color, gateSide)
	local half = size / 2
	local t = 4
	local segs = {
		{ Vector3.new(size, height, t), Vector3.new(0, 0, -half) },
		{ Vector3.new(size, height, t), Vector3.new(0, 0, half), gateSide == "S" },
		{ Vector3.new(t, height, size), Vector3.new(-half, 0, 0) },
		{ Vector3.new(t, height, size), Vector3.new(half, 0, 0) },
	}
	for i, s in segs do
		local pos = center + s[2]
		if s[3] then
			-- leave a gate gap in the middle
			local w = (size - 20) / 2
			local a = block(parent, "Wall", Vector3.new(w, height, t), at(pos + Vector3.new(-(w / 2 + 10), 0, 0), height / 2), color, Enum.Material.WoodPlanks)
			local b = block(parent, "Wall", Vector3.new(w, height, t), at(pos + Vector3.new(w / 2 + 10, 0, 0), height / 2), color, Enum.Material.WoodPlanks)
			tag(a, "Climbable")
			tag(b, "Climbable")
			dress(a, "Palisade")
			dress(b, "Palisade")
		else
			local w = block(parent, "Wall" .. i, s[1], at(pos, height / 2), color, Enum.Material.WoodPlanks)
			tag(w, "Climbable")
			dress(w, "Palisade")
		end
	end
	for _, c in { Vector3.new(-half, 0, -half), Vector3.new(half, 0, -half), Vector3.new(-half, 0, half), Vector3.new(half, 0, half) } do
		local tower = block(parent, "Tower", Vector3.new(10, height + 10, 10), at(center + c, (height + 10) / 2), color, Enum.Material.WoodPlanks)
		tag(tower, "Climbable")
		dress(tower, "Watchtower")
		grapplePoint(parent, center + c + Vector3.new(0, height + 14, 0))
	end
end

local function scatter(parent, regionId, count, fn)
	local r = Regions[regionId]
	local half = r.Size / 2 - 20
	for _ = 1, count do
		local pos = r.Center + Vector3.new(rng:NextNumber(-half, half), 0, rng:NextNumber(-half, half))
		fn(parent, pos)
	end
end

-- Regions --------------------------------------------------------------------------------
local function buildHollowmere()
	local f = folder("Hollowmere")
	local props = folder("Props", f)

	-- spawn
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = at(M.Spawn, 0.5)
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(255, 200, 90)
	spawn.Material = Enum.Material.Slate
	spawn.Parent = f

	-- ambush site: burnt wagons
	for i = 1, 3 do
		local wagon = block(props, "BurntWagon", Vector3.new(6, 4, 10), at(M.AmbushSite + Vector3.new(i * 9 - 18, 0, rng:NextNumber(-6, 6)), 2) * CFrame.Angles(0, rng:NextNumber(0, 3), math.rad(10)), Color3.fromRGB(45, 35, 30), Enum.Material.Wood)
		dress(wagon, "Wagon_Burnt")
	end

	-- Millbrook village
	local village = folder("Millbrook", f)
	for i, off in { Vector3.new(-30, 0, -20), Vector3.new(30, 0, -25), Vector3.new(-35, 0, 30), Vector3.new(35, 0, 28), Vector3.new(0, 0, 45) } do
		house(village, M.Millbrook + off, i * 37, nil, "House")
	end
	local tavernTable = block(village, "ArmWrestleTable", Vector3.new(4, 3, 3), at(M.Millbrook + Vector3.new(-14, 0, 4), 1.5), Color3.fromRGB(110, 80, 50), Enum.Material.Wood)
	tag(tavernTable, "ArmWrestle")
	local board = block(village, "BountyBoard", Vector3.new(6, 6, 0.6), at(M.Millbrook + Vector3.new(0, 0, -10), 3), Color3.fromRGB(120, 90, 60), Enum.Material.WoodPlanks)
	tag(board, "BountyBoard")
	dress(board, "BountyBoard")
	local forge = block(village, "VillageForge", Vector3.new(6, 4, 4), at(M.Millbrook + Vector3.new(22, 0, 12), 2), Color3.fromRGB(70, 65, 65), Enum.Material.Slate)
	forge:SetAttribute("Station", "Forge")
	tag(forge, "CraftStation")
	dress(forge, "Forge", { scale = 1.4 })
	local fireLight = Instance.new("PointLight")
	fireLight.Color = Color3.fromRGB(255, 130, 50)
	fireLight.Range = 12
	fireLight.Parent = forge
	local cookfire = block(village, "VillageCookfire", Vector3.new(4, 1, 4), at(M.Millbrook + Vector3.new(-6, 0, -22), 0.5), Color3.fromRGB(255, 120, 40), Enum.Material.Neon)
	cookfire:SetAttribute("Station", "Cookfire")
	tag(cookfire, "CraftStation")
	dress(cookfire, "Cookfire", { fit = "Footprint" })
	enemySpawn(village, "Villager", M.Millbrook, 4, 30, 90)
	enemySpawn(village, "TownGuard", M.Millbrook + Vector3.new(0, 0, -15), 2, 10, 120)
	marker("Millbrook", M.Millbrook)

	-- camp plot
	local plot = block(f, "CampPlot", Vector3.new(60, 0.4, 60), at(M.CampPlot, 0.2), Color3.fromRGB(130, 105, 75), Enum.Material.Ground)
	tag(plot, "CampPlot")
	marker("CampPlot", M.CampPlot)

	-- pond
	local pond = block(f, "Pond", Vector3.new(60, 1, 45), at(M.Pond, 0.1), Color3.fromRGB(60, 110, 160), Enum.Material.Water, { Transparency = 0.2, CanCollide = false })
	hideForTerrain(pond)
	local spot = block(f, "FishingSpot", Vector3.new(6, 0.6, 4), at(M.Pond + Vector3.new(0, 0, 26), 0.6), Color3.fromRGB(120, 90, 60), Enum.Material.WoodPlanks)
	tag(spot, "FishingSpot")
	dress(spot, "Dock", { fit = "Stretch" })
	marker("Pond", M.Pond)
	enemySpawn(f, "Wolf", M.Pond + Vector3.new(20, 0, -10), 3, 12, 60)
	gatherNode(props, "Herb", M.Pond + Vector3.new(-35, 0, 10), 2)
	gatherNode(props, "Herb", M.Pond + Vector3.new(30, 0, 20), 2)

	-- raider camp
	local raid = folder("RaiderCamp", f)
	for i = 1, 4 do
		local a = i * math.pi / 2
		local tent = block(raid, "Tent", Vector3.new(10, 7, 10), at(M.RaiderCamp + Vector3.new(math.cos(a) * 22, 0, math.sin(a) * 22), 3.5) * CFrame.Angles(0, a, 0), Color3.fromRGB(140, 40, 40), Enum.Material.Fabric)
		dress(tent, "Tent")
	end
	local campfire = block(raid, "Campfire", Vector3.new(3, 1, 3), at(M.RaiderCamp + Vector3.new(0, 0, 8), 0.5), Color3.fromRGB(255, 120, 40), Enum.Material.Neon)
	dress(campfire, "Cookfire", { fit = "Footprint" })
	enemySpawn(raid, "RedPikeGrunt", M.RaiderCamp, 3, 14, 60)
	enemySpawn(raid, "RedPikeArcher", M.RaiderCamp + Vector3.new(0, 0, -20), 1, 5, 60)
	marker("RaiderCamp", M.RaiderCamp)

	-- cliff (climb / grapple practice), Wren on top
	local cliff = block(f, "Cliff", Vector3.new(50, 60, 40), at(M.Cliff, 30), Color3.fromRGB(120, 110, 100), Enum.Material.Rock)
	tag(cliff, "Climbable")
	rockify(cliff, Enum.Material.Rock, Enum.Material.Grass)
	grapplePoint(f, M.Cliff + Vector3.new(0, 64, -18))
	grapplePoint(f, M.Cliff + Vector3.new(-22, 64, 0))
	shard(props, M.Cliff + Vector3.new(15, 60, 10))
	marker("Cliff", M.Cliff + Vector3.new(0, 60, 0))
	pillar(f, M.Cliff + Vector3.new(-50, 0, 30), 30, true)
	pillar(f, M.Cliff + Vector3.new(-35, 0, 55), 22, true)

	-- fort
	local fort = folder("Fort", f)
	walls(fort, M.Fort, 90, 18, Color3.fromRGB(100, 70, 50), "S")
	local keep = block(fort, "Keep", Vector3.new(26, 22, 22), at(M.Fort + Vector3.new(0, 0, -20), 11), Color3.fromRGB(90, 60, 45), Enum.Material.WoodPlanks)
	dress(keep, "Keep")
	enemySpawn(fort, "RedPikeGrunt", M.Fort + Vector3.new(0, 0, 25), 4, 18, 90)
	enemySpawn(fort, "RedPikeArcher", M.Fort + Vector3.new(-30, 0, 0), 2, 6, 90)
	enemySpawn(fort, "RedPikeCaptain", M.Fort, 1, 1, 180)
	shard(fort, M.Fort + Vector3.new(0, 22, -20))
	marker("Fort", M.Fort)

	-- stag arena: ring of stones
	local arena = folder("StagArena", f)
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2
		rock(arena, M.StagArena + Vector3.new(math.cos(a) * 60, 0, math.sin(a) * 60), Vector3.new(10, rng:NextNumber(14, 26), 10), Color3.fromRGB(80, 90, 70))
	end
	local bossSpawn = enemySpawn(arena, "ThornbackStag", M.StagArena, 1, 1, 300)
	bossSpawn:SetAttribute("ArenaRadius", 70)
	marker("StagArena", M.StagArena)
	shard(arena, M.StagArena + Vector3.new(0, 0, 45))

	-- wild horses
	for i = 1, 3 do
		local p = block(f, "WildHorseSpot", Vector3.new(2, 1, 2), at(M.WildHorses + Vector3.new(i * 15 - 30, 0, rng:NextNumber(-10, 10)), 0.5), nil, nil, { Transparency = 1, CanCollide = false })
		p:SetAttribute("Mount", "Horse")
		tag(p, "WildMount")
	end
	marker("WildHorses", M.WildHorses)
	enemySpawn(f, "Boar", Vector3.new(-200, 0, 120), 2, 15, 60)
	enemySpawn(f, "Wolf", Vector3.new(-230, 0, -60), 3, 12, 60)
	enemySpawn(f, "RedPikeGrunt", Vector3.new(120, 0, 120), 2, 10, 60)

	-- resources
	scatter(props, "Hollowmere", 70, function(parent, pos)
		if (pos - M.CampPlot).Magnitude > 45 and (pos - M.Millbrook).Magnitude > 70 and (pos - M.Fort).Magnitude > 70 and (pos - M.Pond).Magnitude > 40 and pos.Magnitude > 25 then
			tree(parent, pos)
		end
	end)
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		gatherNode(props, "Wood", Vector3.new(math.cos(a) * 140, 0, math.sin(a) * 140 - 30), 2)
		gatherNode(props, "IronOre", Vector3.new(math.cos(a + 0.4) * 230, 0, math.sin(a + 0.4) * 230), 2)
		gatherNode(props, "Herb", Vector3.new(math.cos(a + 0.2) * 100, 0, math.sin(a + 0.2) * 100), 1)
	end
	-- ruined pillars with hooks and shards above
	pillar(f, Vector3.new(-120, 0, -60), 40, true)
	shard(props, Vector3.new(-120, 40, -60))
	pillar(f, Vector3.new(240, 0, -100), 35, true)
	shard(props, Vector3.new(240, 35, -100))
end

local function buildFrostspine()
	local f = folder("Frostspine")
	local c = Regions.Frostspine.Center
	local snow = Color3.fromRGB(235, 240, 250)
	-- mountains along the north edge
	for i = -4, 4 do
		local h = rng:NextNumber(60, 120)
		local m = block(f, "Mountain", Vector3.new(70, h, 70), at(c + Vector3.new(i * 60, 0, -230), h / 2) * CFrame.Angles(0, rng:NextNumber(0, 1), 0), snow, Enum.Material.Snow)
		tag(m, "Climbable")
		rockify(m, Enum.Material.Rock, Enum.Material.Snow)
	end
	-- ridge you climb, then glide from to the den
	local ridge = block(f, "Ridge", Vector3.new(60, 90, 40), at(c + Vector3.new(-40, 0, -60), 45), Color3.fromRGB(200, 210, 225), Enum.Material.Rock)
	tag(ridge, "Climbable")
	rockify(ridge, Enum.Material.Rock, Enum.Material.Snow)
	grapplePoint(f, c + Vector3.new(-40, 95, -40))
	shard(f, c + Vector3.new(-50, 90, -70))
	local den = block(f, "DenPlateau", Vector3.new(110, 60, 110), at(M.MatriarchDen, 30), Color3.fromRGB(190, 200, 215), Enum.Material.Glacier)
	tag(den, "Climbable")
	rockify(den, Enum.Material.Glacier, Enum.Material.Snow)
	local boss = enemySpawn(f, "RimeMatriarch", M.MatriarchDen, 1, 1, 300)
	boss.CFrame = at(M.MatriarchDen, 60.5)
	boss:SetAttribute("ArenaRadius", 55)
	grapplePoint(f, M.MatriarchDen + Vector3.new(-56, 66, 0))
	marker("MatriarchDen", M.MatriarchDen)
	-- village
	for i, off in { Vector3.new(-25, 0, -15), Vector3.new(25, 0, -10), Vector3.new(0, 0, 30) } do
		house(f, M.FrostVillage + off, i * 50, Color3.fromRGB(170, 150, 130), "House_Frost")
	end
	marker("FrostVillage", M.FrostVillage)
	marker("FrostGate", M.FrostGate)
	enemySpawn(f, "FrostBear", c + Vector3.new(120, 0, 60), 2, 20, 90)
	enemySpawn(f, "FrostBear", c + Vector3.new(-180, 0, 120), 1, 10, 90)
	enemySpawn(f, "Wolf", c + Vector3.new(60, 0, 180), 4, 15, 60)
	enemySpawn(f, "RedPikeGrunt", c + Vector3.new(100, 0, -120), 3, 12, 90)
	scatter(f, "Frostspine", 40, function(parent, pos)
		if (pos - M.FrostVillage).Magnitude > 50 then
			tree(parent, pos, "pine")
		end
	end)
	for i = 1, 8 do
		gatherNode(f, "FrostCrystal", c + Vector3.new(rng:NextNumber(-220, 220), 0, rng:NextNumber(-150, 220)), 1, 60)
	end
end

local function buildSaltreach()
	local f = folder("Saltreach")
	local c = Regions.Saltreach.Center
	-- sea on the east side
	local sea = block(f, "Sea", Vector3.new(200, 1, 560), at(c + Vector3.new(380, 0, 0), -0.4), Color3.fromRGB(40, 90, 130), Enum.Material.Water, { Transparency = 0.15, CanCollide = false })
	hideForTerrain(sea)
	-- ruined city grid
	for x = -3, 3 do
		for z = -3, 3 do
			if rng:NextNumber() < 0.55 and not (x == 0 and z == 0) then
				local h = rng:NextNumber(10, 45)
				local b = block(f, "Ruin", Vector3.new(24, h, 24), at(c + Vector3.new(x * 55, 0, z * 55), h / 2), Color3.fromRGB(175, 165, 140), Enum.Material.Sandstone)
				tag(b, "Climbable")
				dress(b, "Ruin", { yaw = visRng:NextInteger(0, 3) * 90 })
				if h > 30 then
					grapplePoint(f, c + Vector3.new(x * 55, h + 4, z * 55))
				end
			end
		end
	end
	-- harbor docks
	for i = 0, 3 do
		local dockPart = block(f, "Dock", Vector3.new(12, 1, 40), at(M.SaltHarbor + Vector3.new(160 + i * 0, 0, i * 30 - 45), 0.5), Color3.fromRGB(110, 85, 60), Enum.Material.WoodPlanks)
		dress(dockPart, "Dock")
	end
	enemySpawn(f, "RedPikeGrunt", M.SaltHarbor + Vector3.new(0, 0, 12), 4, 14, 90)
	enemySpawn(f, "RedPikeArcher", M.SaltHarbor + Vector3.new(-20, 0, -15), 2, 8, 90)
	enemySpawn(f, "EmberHusk", c + Vector3.new(-150, 0, 150), 2, 12, 90)
	marker("SaltHarbor", M.SaltHarbor)
	marker("SaltGate", M.SaltGate)
	-- plaza
	block(f, "Plaza", Vector3.new(120, 0.5, 120), at(M.WardenPlaza, 0.25), Color3.fromRGB(200, 195, 180), Enum.Material.Cobblestone)
	local boss = enemySpawn(f, "SaltreachWarden", M.WardenPlaza, 1, 1, 300)
	boss:SetAttribute("ArenaRadius", 60)
	marker("WardenPlaza", M.WardenPlaza)
	shard(f, M.WardenPlaza + Vector3.new(50, 0, 50))
	for i = 1, 8 do
		gatherNode(f, "SaltIron", c + Vector3.new(rng:NextNumber(-220, 200), 0, rng:NextNumber(-220, 220)), 1, 60)
	end
end

local function buildRift()
	local f = folder("TheRift")
	local c = Regions.TheRift.Center
	-- glowing cracks
	for i = 1, 18 do
		local crack = block(f, "RiftCrack", Vector3.new(rng:NextNumber(30, 90), 0.3, rng:NextNumber(2, 5)),
			at(c + Vector3.new(rng:NextNumber(-240, 240), 0, rng:NextNumber(-240, 240)), 0.15) * CFrame.Angles(0, rng:NextNumber(0, 3), 0),
			Color3.fromRGB(255, 90, 30), Enum.Material.Neon)
		crack.CanCollide = false
	end
	for i = 1, 12 do
		local h = rng:NextNumber(20, 60)
		local spire = block(f, "Spire", Vector3.new(10, h, 10), at(c + Vector3.new(rng:NextNumber(-240, 240), 0, rng:NextNumber(-240, 240)), h / 2) * CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), 0, math.rad(rng:NextNumber(-8, 8))), Color3.fromRGB(45, 30, 30), Enum.Material.Basalt)
		tag(spire, "Climbable")
		dress(spire, "Spire")
		if h > 40 then
			grapplePoint(f, spire.Position + Vector3.new(0, h / 2 + 4, 0))
		end
	end
	scatter(f, "TheRift", 25, function(parent, pos)
		tree(parent, pos, "dead")
	end)
	-- throne
	local throne = block(f, "ThronePlatform", Vector3.new(100, 4, 100), at(M.VarrThrone, 2), Color3.fromRGB(60, 20, 20), Enum.Material.Basalt)
	dress(throne, "Throne", { fit = "Footprint" })
	local boss = enemySpawn(f, "SableVarr", M.VarrThrone + Vector3.new(0, 4, 0), 1, 1, 600)
	boss.CFrame = at(M.VarrThrone, 4.5)
	boss:SetAttribute("ArenaRadius", 55)
	marker("VarrThrone", M.VarrThrone)
	marker("RiftCamp", M.RiftCamp)
	marker("RiftGate", M.RiftGate)
	enemySpawn(f, "EmberHusk", c + Vector3.new(60, 0, -60), 3, 15, 90)
	enemySpawn(f, "EmberHusk", c + Vector3.new(-120, 0, 120), 3, 15, 90)
	enemySpawn(f, "RedPikeGrunt", c + Vector3.new(120, 0, 40), 4, 15, 90)
	shard(f, c + Vector3.new(-200, 0, -200))
end

function WorldBuilder:Init()
	local existing = workspace:FindFirstChild("Map")
	if existing and existing:GetAttribute("Handmade") then
		map = existing
		return
	end
	if existing then
		existing:Destroy()
	end
	map = Instance.new("Folder")
	map.Name = "Map"
	folder("Markers")
	buildGround()
	buildHollowmere()
	buildFrostspine()
	buildSaltreach()
	buildRift()
	local posts = folder("LanternPosts")
	for _, def in Regions.LanternPosts do
		lanternPost(posts, def)
	end
	map.Parent = workspace

	Lighting.Ambient = Color3.fromRGB(70, 70, 80)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 115, 110)
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.3
		atmo.Haze = 1
		atmo.Parent = Lighting
	end
	print("[WorldBuilder] greybox world built")
end

function WorldBuilder:GetMarker(name)
	return M[name]
end

return WorldBuilder
