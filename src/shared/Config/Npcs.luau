--!nonstrict
-- NPCs placed in the world. `Lines` is spoken on interaction; quest-specific lines override.
return {
	Maren = {
		Name = "Elder Maren", Marker = "Millbrook", Offset = Vector3.new(6, 0, 6), Color = Color3.fromRGB(150, 130, 170),
		Lines = { "Millbrook remembers the Lantern Company. You kept the Red Pike off us once." },
		QuestLines = { MQ1_Ambush = "You're Rook? Your people scattered in all directions. One fled to the pond, one was dragged to the raider camp, and one climbed the cliffs to hide." },
		Gives = { "SQ_Wolves", "SQ_Raiders" },
	},
	Gus = {
		Name = "Gus the Ox", Marker = "Millbrook", Offset = Vector3.new(-14, 0, 10), Color = Color3.fromRGB(170, 120, 90),
		Lines = { "Arm of steel, heart of gold. Mostly steel." },
		Gives = { "SQ_Arm" },
	},
	Merchant = {
		Name = "Tilda the Trader", Marker = "Millbrook", Offset = Vector3.new(14, 0, -6), Color = Color3.fromRGB(200, 170, 90),
		Lines = { "Rations, five coins each. Cheaper than starving." },
		Shop = { Ration = 5, Herb = 3, Wood = 2, TamingRope = 25 },
	},
	Odette = {
		Name = "Odette", Marker = "Pond", Offset = Vector3.new(10, 0, 0), Color = Color3.fromRGB(230, 180, 120), Recruit = true,
		Lines = { "Captain! The wolves had me trapped. I'll keep a pot warm at camp." },
		QuestLines = { MQ2_Survivors = "Captain! Thank the light. I'll head to camp, find the others." },
		Gives = { "SQ_Fish" },
		RequiresClear = "Wolf", -- talk only once nearby enemies of this kind are dead
	},
	Bram = {
		Name = "Bram", Marker = "RaiderCamp", Offset = Vector3.new(0, 0, 0), Color = Color3.fromRGB(110, 100, 90), Recruit = true,
		Lines = { "Cut these ropes and I'll forge you the finest blade in Hollowmere." },
		QuestLines = { MQ2_Survivors = "Took you long enough. I'll get a forge going at camp." },
		Gives = { "SQ_Supplies" },
		RequiresClear = "RedPikeGrunt",
	},
	Wren = {
		Name = "Wren", Marker = "Cliff", Offset = Vector3.new(0, 60, 0), Color = Color3.fromRGB(80, 150, 110), Recruit = true,
		Lines = { "Nobody climbs up here. Except you, apparently." },
		QuestLines = { MQ2_Survivors = "I watched them from up here. The Red Pike are digging for Emberglass. I'll scout for the Company." },
		Gives = { "SQ_Horse" },
	},
	Hale = {
		Name = "Hale", Marker = "FrostVillage", Offset = Vector3.new(10, 0, 8), Color = Color3.fromRGB(120, 90, 60), Recruit = true,
		Lines = { "The Matriarch's den is up the ridge. She's been eating Emberglass." },
		QuestLines = { MQ6_Frost = "Captain. The Rime Matriarch guards the pass. Glide down from the ridge to reach her den." },
	},
	Isolde = {
		Name = "Isolde", Marker = "SaltHarbor", Offset = Vector3.new(-8, 0, 0), Color = Color3.fromRGB(70, 90, 160), Recruit = true,
		Lines = { "The colossus in the plaza. They woke it with Emberglass." },
		QuestLines = { MQ7_Salt = "You came! The Tidewarden in the plaza is what keeps them safe. Break it." },
		RequiresClear = "RedPikeGrunt",
	},
	CampKeeper = {
		Name = "Lantern Camp Board", Marker = "CampPlot", Offset = Vector3.new(0, 0, 0), Color = Color3.fromRGB(255, 200, 90), Board = true,
		Lines = { "Build stations with materials. Recruits you rescue will show up here." },
	},
}
