--!nonstrict
-- Layout anchors for the greybox world. WorldBuilder builds from these; quests use the marker ids.
-- When you replace the greybox with a hand-built map in Studio, keep the CollectionService tags
-- (see docs/STUDIO.md) and these positions stop mattering.
return {
	Hollowmere = {
		Name = "Hollowmere", Center = Vector3.new(0, 0, 0), Size = 640,
		Ground = Color3.fromRGB(96, 140, 70), RecommendedGear = 40, Cold = false,
	},
	Frostspine = {
		Name = "Frostspine", Center = Vector3.new(0, 0, -900), Size = 560,
		Ground = Color3.fromRGB(230, 235, 245), RecommendedGear = 120, Cold = true,
	},
	Saltreach = {
		Name = "Saltreach", Center = Vector3.new(900, 0, 0), Size = 560,
		Ground = Color3.fromRGB(190, 180, 150), RecommendedGear = 150, Cold = false,
	},
	TheRift = {
		Name = "The Rift", Center = Vector3.new(0, 0, 900), Size = 560,
		Ground = Color3.fromRGB(70, 35, 30), RecommendedGear = 175, Cold = false,
	},

	-- Named points. Quests "Reach" these; NPCs and stations are placed relative to them.
	Markers = {
		Spawn = Vector3.new(0, 3, 0),
		AmbushSite = Vector3.new(30, 0, 40),
		Millbrook = Vector3.new(-140, 0, 70),
		CampPlot = Vector3.new(80, 0, -60),
		Pond = Vector3.new(-80, 0, -160),
		RaiderCamp = Vector3.new(170, 0, 60),
		Cliff = Vector3.new(160, 0, -210),
		Fort = Vector3.new(200, 0, 200),
		StagArena = Vector3.new(-220, 0, -220),
		WildHorses = Vector3.new(-60, 0, 220),
		FrostGate = Vector3.new(0, 0, -640),
		FrostVillage = Vector3.new(-120, 0, -900),
		MatriarchDen = Vector3.new(150, 60, -1050),
		SaltGate = Vector3.new(640, 0, 0),
		SaltHarbor = Vector3.new(900, 0, 120),
		WardenPlaza = Vector3.new(1020, 0, -60),
		RiftGate = Vector3.new(0, 0, 640),
		RiftCamp = Vector3.new(-100, 0, 860),
		VarrThrone = Vector3.new(80, 0, 1080),
	},

	LanternPosts = {
		{ Id = "Millbrook", Name = "Millbrook", Position = Vector3.new(-120, 0, 50) },
		{ Id = "Camp", Name = "Lantern Camp", Position = Vector3.new(60, 0, -40) },
		{ Id = "FortRoad", Name = "Fort Road", Position = Vector3.new(150, 0, 150) },
		{ Id = "StagWood", Name = "Stagwood", Position = Vector3.new(-180, 0, -170) },
		{ Id = "FrostVillage", Name = "Frostspine Village", Position = Vector3.new(-100, 0, -880) },
		{ Id = "SaltHarbor", Name = "Saltreach Harbor", Position = Vector3.new(880, 0, 100) },
		{ Id = "RiftCamp", Name = "Rift's Edge", Position = Vector3.new(-80, 0, 840) },
	},
}
