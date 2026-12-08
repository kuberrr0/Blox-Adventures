--!nonstrict
-- Data-driven quests. Objective types:
--   Talk {Npc}  Kill {Enemy, Count}  Gather {Item, Count}  Reach {Marker, Radius}
--   Build {Station}  Tame {Count}  Minigame {Game}  Fish {Count}  Craft {Item}
-- Main quests chain through `Next`. Side quests are offered by an NPC (`Giver`).
return {
	-- Chapter 1: Scattered Embers (Hollowmere)
	MQ1_Ambush = {
		Title = "After the Ambush", Main = true, Chapter = 1,
		Desc = "The Red Pike scattered the Lantern Company. Get to Millbrook and find help.",
		Objectives = { { Type = "Reach", Marker = "Millbrook", Radius = 40, Text = "Reach Millbrook" }, { Type = "Talk", Npc = "Maren", Text = "Speak with Elder Maren" } },
		Rewards = { Coins = 20, Items = { Ration = 3 } },
		Next = "MQ2_Survivors",
	},
	MQ2_Survivors = {
		Title = "Lost Lanterns", Main = true, Chapter = 1,
		Desc = "Three Company members were seen nearby. Find them.",
		Objectives = {
			{ Type = "Talk", Npc = "Odette", Text = "Find Odette by the pond" },
			{ Type = "Talk", Npc = "Bram", Text = "Free Bram from the raider camp" },
			{ Type = "Talk", Npc = "Wren", Text = "Reach Wren atop the cliff" },
		},
		Rewards = { Coins = 40, Emberglass = 1, Recruits = { "Odette", "Bram", "Wren" } },
		Next = "MQ3_Camp",
		RecommendedGear = 40,
	},
	MQ3_Camp = {
		Title = "A Light in the Dark", Main = true, Chapter = 1,
		Desc = "Set up Lantern Camp so the Company has a home again.",
		Objectives = {
			{ Type = "Reach", Marker = "CampPlot", Radius = 30, Text = "Go to the camp site" },
			{ Type = "Build", Station = "Cookfire", Text = "Build a Cookfire" },
			{ Type = "Build", Station = "Forge", Text = "Build a Forge" },
		},
		Rewards = { Coins = 50, Items = { CompanyBlade = 1 } },
		Next = "MQ4_Fort",
	},
	MQ4_Fort = {
		Title = "Break the Pike", Main = true, Chapter = 1,
		Desc = "Captain Brannoc holds the old fort. Take it back. (Tip: a Sabotage job from the Command Table weakens the garrison.)",
		Objectives = { { Type = "Kill", Enemy = "RedPikeCaptain", Count = 1, Text = "Defeat Captain Brannoc" } },
		Rewards = { Coins = 100, Emberglass = 1 },
		Next = "MQ5_Stag",
		RecommendedGear = 70,
	},
	MQ5_Stag = {
		Title = "The Thornback", Main = true, Chapter = 1,
		Desc = "Brannoc's map shows the Red Pike feeding Emberglass to a great stag in Stagwood. End it.",
		Objectives = { { Type = "Kill", Enemy = "ThornbackStag", Count = 1, Text = "Defeat the Thornback Stag" } },
		Rewards = { Coins = 150, Emberglass = 2, Items = { TamingRope = 1 } },
		Next = "MQ6_Frost",
		RecommendedGear = 110,
	},
	-- Chapter 2: Frostspine
	MQ6_Frost = {
		Title = "Cold Trail", Main = true, Chapter = 2,
		Desc = "Hale, the Company's hunter, fled north into Frostspine. Dress warm.",
		Objectives = {
			{ Type = "Reach", Marker = "FrostVillage", Radius = 50, Text = "Reach Frostspine Village" },
			{ Type = "Talk", Npc = "Hale", Text = "Find Hale" },
			{ Type = "Kill", Enemy = "RimeMatriarch", Count = 1, Text = "Defeat the Rime Matriarch" },
		},
		Rewards = { Coins = 200, Emberglass = 2, Recruits = { "Hale" } },
		Next = "MQ7_Salt",
		RecommendedGear = 150,
	},
	-- Chapter 3: Saltreach
	MQ7_Salt = {
		Title = "Drowned Crown", Main = true, Chapter = 3,
		Desc = "Isolde is held in Saltreach, guarded by an ancient colossus the Red Pike woke with Emberglass.",
		Objectives = {
			{ Type = "Reach", Marker = "SaltHarbor", Radius = 50, Text = "Reach Saltreach Harbor" },
			{ Type = "Talk", Npc = "Isolde", Text = "Free Isolde" },
			{ Type = "Kill", Enemy = "SaltreachWarden", Count = 1, Text = "Defeat the Tidewarden Colossus" },
		},
		Rewards = { Coins = 300, Emberglass = 2, Recruits = { "Isolde" } },
		Next = "MQ8_Rift",
		RecommendedGear = 165,
	},
	-- Chapter 4: The Rift
	MQ8_Rift = {
		Title = "Into the Rift", Main = true, Chapter = 4,
		Desc = "Sable Varr is at the heart of the Rift. Carry the light in.",
		Objectives = {
			{ Type = "Reach", Marker = "RiftCamp", Radius = 50, Text = "Reach Rift's Edge" },
			{ Type = "Kill", Enemy = "SableVarr", Count = 1, Text = "Defeat Warlord Sable Varr" },
		},
		Rewards = { Coins = 1000, Emberglass = 3 },
		RecommendedGear = 185,
		Ending = true,
	},

	-- Side quests
	SQ_Wolves = {
		Title = "Wolves at the Door", Giver = "Maren",
		Desc = "Marsh wolves have been taking Millbrook's sheep.",
		Objectives = { { Type = "Kill", Enemy = "Wolf", Count = 5, Text = "Hunt marsh wolves" } },
		Rewards = { Coins = 40, Items = { HerbStew = 2 } },
	},
	SQ_Supplies = {
		Title = "Supplies for the Company", Giver = "Bram",
		Desc = "Bram needs materials to get the forge going.",
		Objectives = { { Type = "Gather", Item = "Wood", Count = 6, Text = "Gather wood" }, { Type = "Gather", Item = "IronOre", Count = 4, Text = "Mine iron ore" } },
		Rewards = { Coins = 30, Items = { IronOre = 3 } },
	},
	SQ_Horse = {
		Title = "Taming the Wild", Giver = "Wren",
		Desc = "Every captain needs a horse. Wild ones graze north of Millbrook.",
		Objectives = { { Type = "Tame", Count = 1, Text = "Tame a wild horse" } },
		Rewards = { Coins = 30 },
	},
	SQ_Arm = {
		Title = "Arm of Iron", Giver = "Gus",
		Desc = "Gus at the tavern says nobody can beat him at arm wrestling.",
		Objectives = { { Type = "Minigame", Game = "ArmWrestle", Text = "Win an arm-wrestling match" } },
		Rewards = { Coins = 60 },
	},
	SQ_Fish = {
		Title = "Gone Fishing", Giver = "Odette",
		Desc = "Odette wants fresh fish for the Company.",
		Objectives = { { Type = "Fish", Count = 3, Text = "Catch fish at the pond" } },
		Rewards = { Items = { GrilledFish = 3 }, Coins = 20 },
	},
	SQ_Raiders = {
		Title = "Road Toll", Giver = "Maren",
		Desc = "Red Pike raiders are robbing travelers on the fort road.",
		Objectives = { { Type = "Kill", Enemy = "RedPikeGrunt", Count = 8, Text = "Defeat Red Pike raiders" } },
		Rewards = { Coins = 80, Emberglass = 1 },
	},
}
