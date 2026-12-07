--!nonstrict
-- Which 3D model replaces which greybox. Models live in ReplicatedStorage.Assets (import the .glb files from
-- assets/models with Studio's 3D Importer, see docs/MODELS.md). Any key with no model in Assets keeps its greybox,
-- so the game always runs. Swap a key to a model of your own (e.g. from the Creator Store) by giving it that name.
return {
	Enabled = true,
	-- Roblox Terrain landscape (grass, snow, sand, water, rock masses) instead of flat ground plates.
	UseTerrain = true,
	-- Give every player the Lantern Company outfit. Set to "" to keep players' own avatars.
	PlayerOutfit = "Outfit_Hero",
	-- Procedural creature animation (legs, head, tail, wings) is drawn on clients within this range.
	AnimateRange = 260,
	Locomotion = true, -- full-body idle/walk/run/sprint/jump clips for every character (AnimationController); false = Roblox default

	Enemies = {
		RedPikeGrunt = "Outfit_RedPike",
		RedPikeArcher = "Outfit_RedPikeArcher",
		RedPikeCaptain = "Outfit_Captain",
		SaltreachWarden = "Outfit_Warden",
		EmberHusk = "Outfit_Husk",
		SableVarr = "Outfit_Varr",
		TownGuard = "Outfit_Guard",
		Villager = "Outfit_Villager",
		Wolf = "Creature_Wolf",
		Boar = "Creature_Boar",
		ThornbackStag = "Creature_Stag",
		FrostBear = "Creature_Bear",
		RimeMatriarch = "Creature_IceBear",
	},
	EnemyWeapons = {
		RedPikeCaptain = "Weapon_Greatsword",
		SaltreachWarden = "Weapon_Greatsword",
		SableVarr = "Weapon_Halberd",
		Default = "Weapon_Sword",
	},
	Npcs = {
		Default = "Outfit_Villager",
		Maren = "Outfit_Elder",
	},
	Mounts = {
		Horse = "Creature_Horse",
		WarBoar = "Creature_WarBoar",
		Wyvern = "Creature_Wyvern",
	},
	WildMounts = {
		Horse = "Creature_WildHorse",
	},

	-- How a prop model is fitted to its placeholder:
	--   Height  : uniform scale to the placeholder's height (trees, posts)
	--   Fit     : uniform scale to fit inside the placeholder box (buildings)
	--   Stretch : scale each axis to the placeholder (ruins, rocks, docks)
	--   Footprint : uniform scale to the placeholder's width/depth (camp fires, the throne dais)
	--   Tile    : repeat along the placeholder's long side (walls)
	PropFit = {
		Tree_Oak = "Height", Tree_Oak2 = "Height", Tree_Pine = "Height", Tree_Dead = "Height",
		LanternPost = "Height", Watchtower = "Height", Pillar = "Stretch", Spire = "Stretch",
		House = "Fit", House_Frost = "Fit", Keep = "Stretch", Tent = "Stretch", Forge = "Fit",
		Ruin = "Stretch", Rock = "Stretch", Rock2 = "Stretch", Rock_Moss = "Stretch", Dock = "Stretch",
		Palisade = "Tile", Wagon = "Stretch", Wagon_Burnt = "Stretch", BountyBoard = "Stretch",
		Cookfire = "Fit", Throne = "Stretch", LogPile = "Stretch", HerbBush = "Fit",
		Ore_Iron = "Stretch", Ore_SaltIron = "Stretch", Crystal_Frost = "Fit", Crystal_Emberglass = "Fit",
	},
	-- Placeholder size multiplier for the model (some meshes read better a bit larger than their collider).
	PropScale = {
		Tree_Oak = 1.25, Tree_Oak2 = 1.25, Tree_Pine = 1.3, Tree_Dead = 1.1,
		Crystal_Emberglass = 1.6, Crystal_Frost = 1.4, HerbBush = 1.5, Cookfire = 1.6,
	},

	Lighting = {
		ClockTime = 14.5,
		Brightness = 3,
		EnvironmentDiffuseScale = 1,
		EnvironmentSpecularScale = 1,
		ShadowSoftness = 0.15,
		Ambient = Color3.fromRGB(60, 60, 70),
		OutdoorAmbient = Color3.fromRGB(110, 110, 120),
		Atmosphere = { Density = 0.32, Offset = 0.25, Color = Color3.fromRGB(199, 190, 180), Decay = Color3.fromRGB(106, 112, 125), Glare = 0.25, Haze = 1.6 },
		Bloom = { Intensity = 0.6, Size = 28, Threshold = 1.6 },
		ColorCorrection = { Brightness = 0.02, Contrast = 0.12, Saturation = -0.05, TintColor = Color3.fromRGB(255, 248, 240) },
		SunRays = { Intensity = 0.06, Spread = 0.7 },
		DepthOfField = { FarIntensity = 0.12, FocusDistance = 60, InFocusRadius = 80, NearIntensity = 0 },
	},
}
