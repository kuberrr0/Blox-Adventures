--!nonstrict
-- Enemy archetypes. Attack kinds:
--   Melee  : hit in front of the enemy (Range, Width)
--   Sweep  : wide arc around the enemy (Radius)
--   Charge : dash forward (Distance) hitting anything in the path
--   Slam   : AoE circle at the target's position after windup (Radius)
--   Shot   : projectile toward the target
-- Windup is also the telegraph time shown to players (red flash). Unblockable attacks flash orange.
return {
	RedPikeGrunt = {
		Name = "Red Pike Raider", Body = "Human", Color = Color3.fromRGB(150, 40, 40),
		Health = 60, Speed = 13, AggroRange = 45, LeashRange = 90, Defense = 0,
		Grabbable = true, Poise = 20, Hostile = true,
		Attacks = {
			{ Kind = "Melee", Damage = 9, Range = 6, Width = 5, Windup = 0.55, Recovery = 0.8, Cooldown = 1.4 },
			{ Kind = "Melee", Damage = 14, Range = 7, Width = 6, Windup = 0.9, Recovery = 1.0, Cooldown = 2.4 },
		},
		Drops = { { Item = "Coins", Min = 3, Max = 8, Chance = 1 }, { Item = "PikeInsignia", Min = 1, Max = 1, Chance = 0.3 }, { Item = "Ration", Min = 1, Max = 1, Chance = 0.15 } },
		GearScore = 40,
	},
	RedPikeArcher = {
		Name = "Red Pike Archer", Body = "Human", Color = Color3.fromRGB(120, 30, 30),
		Health = 40, Speed = 12, AggroRange = 70, LeashRange = 100, Defense = 0, KeepDistance = 25,
		Grabbable = true, Poise = 10, Hostile = true,
		Attacks = {
			{ Kind = "Shot", Damage = 8, Range = 80, Windup = 0.9, Recovery = 0.6, Cooldown = 2.2, ProjectileSpeed = 110 },
		},
		Drops = { { Item = "Coins", Min = 3, Max = 6, Chance = 1 }, { Item = "Wood", Min = 1, Max = 2, Chance = 0.5 } },
		GearScore = 40,
	},
	Wolf = {
		Name = "Marsh Wolf", Body = "Beast", Size = Vector3.new(2.5, 2.5, 5), Color = Color3.fromRGB(90, 85, 80),
		Health = 45, Speed = 20, AggroRange = 40, LeashRange = 80, Defense = 0,
		Grabbable = false, Poise = 10, Hostile = true, Pack = true,
		Attacks = {
			{ Kind = "Melee", Damage = 7, Range = 5, Width = 4, Windup = 0.4, Recovery = 0.6, Cooldown = 1.2 },
			{ Kind = "Charge", Damage = 10, Distance = 18, Width = 4, Windup = 0.6, Recovery = 0.9, Cooldown = 4 },
		},
		Drops = { { Item = "Hide", Min = 1, Max = 2, Chance = 1 }, { Item = "RawMeat", Min = 1, Max = 2, Chance = 0.8 } },
		GearScore = 30,
	},
	Boar = {
		Name = "Bristleback Boar", Body = "Beast", Size = Vector3.new(3.5, 3, 5.5), Color = Color3.fromRGB(100, 70, 50),
		Health = 70, Speed = 16, AggroRange = 20, LeashRange = 60, Defense = 2,
		Grabbable = false, Poise = 30, Hostile = false, -- only fights back
		Attacks = {
			{ Kind = "Charge", Damage = 14, Distance = 22, Width = 5, Windup = 0.7, Recovery = 1.0, Cooldown = 3 },
		},
		Drops = { { Item = "RawMeat", Min = 2, Max = 3, Chance = 1 }, { Item = "Hide", Min = 1, Max = 3, Chance = 1 } },
		GearScore = 35,
	},
	RedPikeCaptain = {
		Name = "Captain Brannoc", Body = "Human", Color = Color3.fromRGB(90, 10, 10), Scale = 1.3,
		Health = 260, Speed = 14, AggroRange = 50, LeashRange = 80, Defense = 3,
		Grabbable = false, Poise = 80, Hostile = true, MiniBoss = true,
		Attacks = {
			{ Kind = "Melee", Damage = 14, Range = 8, Width = 7, Windup = 0.5, Recovery = 0.7, Cooldown = 1.3 },
			{ Kind = "Sweep", Damage = 18, Radius = 11, Windup = 0.9, Recovery = 1.0, Cooldown = 5 },
			{ Kind = "Charge", Damage = 20, Distance = 24, Width = 5, Windup = 0.8, Recovery = 1.2, Cooldown = 7, Unblockable = true },
		},
		Drops = { { Item = "Coins", Min = 60, Max = 80, Chance = 1 }, { Item = "PikeInsignia", Min = 3, Max = 4, Chance = 1 }, { Item = "IronOre", Min = 4, Max = 6, Chance = 1 } },
		Emberglass = 1,
		GearScore = 70,
	},
	ThornbackStag = {
		Name = "The Thornback Stag", Body = "Beast", Size = Vector3.new(6, 8, 12), Color = Color3.fromRGB(70, 95, 60),
		Health = 900, Speed = 18, AggroRange = 70, LeashRange = 140, Defense = 4,
		Grabbable = false, Poise = 999, Hostile = true, Boss = true,
		BreakablePart = { Name = "Antlers", Health = 150, StaggerOnBreak = 4, DropItem = "StagAntler" },
		Phases = {
			{ Above = 0.5, Attacks = {
				{ Kind = "Melee", Damage = 18, Range = 10, Width = 9, Windup = 0.7, Recovery = 0.9, Cooldown = 2 },
				{ Kind = "Charge", Damage = 28, Distance = 45, Width = 8, Windup = 1.1, Recovery = 1.6, Cooldown = 6, Unblockable = true },
				{ Kind = "Sweep", Damage = 22, Radius = 16, Windup = 1.0, Recovery = 1.0, Cooldown = 7 },
			} },
			{ Above = 0, Speed = 22, Attacks = {
				{ Kind = "Charge", Damage = 30, Distance = 50, Width = 8, Windup = 0.9, Recovery = 1.2, Cooldown = 4, Unblockable = true, Repeat = 2 },
				{ Kind = "Slam", Damage = 26, Radius = 12, Windup = 1.2, Recovery = 1.0, Cooldown = 5, Count = 3 },
				{ Kind = "Sweep", Damage = 22, Radius = 16, Windup = 0.8, Recovery = 0.9, Cooldown = 5 },
			} },
		},
		Drops = { { Item = "StagAntler", Min = 2, Max = 2, Chance = 1 }, { Item = "Hide", Min = 5, Max = 5, Chance = 1 } },
		Emberglass = 3,
		Unlock = "HookUpgrade",
		GearScore = 110,
	},
	FrostBear = {
		Name = "Rimebear", Body = "Beast", Size = Vector3.new(5, 5, 7), Color = Color3.fromRGB(220, 230, 240),
		Health = 160, Speed = 15, AggroRange = 40, LeashRange = 80, Defense = 4,
		Grabbable = false, Poise = 60, Hostile = true,
		Attacks = {
			{ Kind = "Melee", Damage = 18, Range = 7, Width = 7, Windup = 0.7, Recovery = 0.9, Cooldown = 1.8 },
			{ Kind = "Slam", Damage = 22, Radius = 9, Windup = 1.0, Recovery = 1.0, Cooldown = 5 },
		},
		Drops = { { Item = "Hide", Min = 2, Max = 4, Chance = 1 }, { Item = "FrostCrystal", Min = 1, Max = 2, Chance = 0.6 } },
		GearScore = 120,
	},
	RimeMatriarch = {
		Name = "The Rime Matriarch", Body = "Beast", Size = Vector3.new(9, 9, 13), Color = Color3.fromRGB(190, 220, 255),
		Health = 1500, Speed = 16, AggroRange = 70, LeashRange = 140, Defense = 7,
		Grabbable = false, Poise = 999, Hostile = true, Boss = true,
		Phases = {
			{ Above = 0.5, Attacks = {
				{ Kind = "Melee", Damage = 26, Range = 11, Width = 10, Windup = 0.8, Recovery = 0.9, Cooldown = 2 },
				{ Kind = "Shot", Damage = 20, Range = 100, Windup = 1.0, Recovery = 0.8, Cooldown = 5, ProjectileSpeed = 80, Count = 3 },
				{ Kind = "Slam", Damage = 30, Radius = 14, Windup = 1.3, Recovery = 1.1, Cooldown = 7 },
			} },
			{ Above = 0, Speed = 20, Attacks = {
				{ Kind = "Sweep", Damage = 30, Radius = 18, Windup = 0.9, Recovery = 0.9, Cooldown = 4 },
				{ Kind = "Slam", Damage = 30, Radius = 12, Windup = 1.0, Recovery = 0.8, Cooldown = 4, Count = 4 },
				{ Kind = "Charge", Damage = 34, Distance = 50, Width = 10, Windup = 1.0, Recovery = 1.4, Cooldown = 6, Unblockable = true },
			} },
		},
		Drops = { { Item = "FrostCrystal", Min = 6, Max = 6, Chance = 1 }, { Item = "Hide", Min = 6, Max = 6, Chance = 1 } },
		Emberglass = 4,
		Unlock = "GliderUpgrade",
		GearScore = 160,
	},
	SaltreachWarden = {
		Name = "Tidewarden Colossus", Body = "Human", Color = Color3.fromRGB(70, 100, 110), Scale = 2.6,
		Health = 2200, Speed = 12, AggroRange = 70, LeashRange = 140, Defense = 10,
		Grabbable = false, Poise = 999, Hostile = true, Boss = true,
		Phases = {
			{ Above = 0.6, Attacks = {
				{ Kind = "Melee", Damage = 30, Range = 14, Width = 12, Windup = 0.9, Recovery = 1.0, Cooldown = 2 },
				{ Kind = "Slam", Damage = 34, Radius = 16, Windup = 1.4, Recovery = 1.2, Cooldown = 6 },
			} },
			{ Above = 0, Speed = 15, Attacks = {
				{ Kind = "Sweep", Damage = 32, Radius = 20, Windup = 1.0, Recovery = 1.0, Cooldown = 4 },
				{ Kind = "Slam", Damage = 34, Radius = 12, Windup = 1.0, Recovery = 0.8, Cooldown = 5, Count = 5 },
				{ Kind = "Shot", Damage = 22, Range = 110, Windup = 0.8, Recovery = 0.6, Cooldown = 4, ProjectileSpeed = 100, Count = 5 },
			} },
		},
		Drops = { { Item = "SaltIron", Min = 8, Max = 8, Chance = 1 } },
		Emberglass = 5,
		Unlock = "Wyvern",
		GearScore = 200,
	},
	EmberHusk = {
		Name = "Ember Husk", Body = "Human", Color = Color3.fromRGB(255, 110, 40),
		Health = 120, Speed = 15, AggroRange = 50, LeashRange = 90, Defense = 5,
		Grabbable = true, Poise = 30, Hostile = true,
		Attacks = {
			{ Kind = "Melee", Damage = 20, Range = 7, Width = 6, Windup = 0.5, Recovery = 0.8, Cooldown = 1.5 },
			{ Kind = "Slam", Damage = 24, Radius = 8, Windup = 1.1, Recovery = 1.0, Cooldown = 6 },
		},
		Drops = { { Item = "Coins", Min = 10, Max = 20, Chance = 1 }, { Item = "SaltIron", Min = 1, Max = 2, Chance = 0.4 } },
		GearScore = 180,
	},
	SableVarr = {
		Name = "Warlord Sable Varr", Body = "Human", Color = Color3.fromRGB(40, 10, 10), Scale = 1.5,
		Health = 3000, Speed = 17, AggroRange = 80, LeashRange = 160, Defense = 12,
		Grabbable = false, Poise = 999, Hostile = true, Boss = true, Final = true,
		Phases = {
			{ Above = 0.66, Attacks = {
				{ Kind = "Melee", Damage = 28, Range = 9, Width = 8, Windup = 0.5, Recovery = 0.6, Cooldown = 1.2 },
				{ Kind = "Charge", Damage = 32, Distance = 35, Width = 6, Windup = 0.7, Recovery = 1.0, Cooldown = 5 },
				{ Kind = "Sweep", Damage = 30, Radius = 13, Windup = 0.8, Recovery = 0.9, Cooldown = 5 },
			} },
			{ Above = 0.33, Speed = 20, Attacks = {
				{ Kind = "Melee", Damage = 30, Range = 9, Width = 8, Windup = 0.45, Recovery = 0.5, Cooldown = 1.0 },
				{ Kind = "Slam", Damage = 34, Radius = 10, Windup = 1.0, Recovery = 0.8, Cooldown = 4, Count = 4 },
				{ Kind = "Shot", Damage = 22, Range = 100, Windup = 0.7, Recovery = 0.5, Cooldown = 4, ProjectileSpeed = 120, Count = 3 },
			} },
			{ Above = 0, Speed = 23, Attacks = {
				{ Kind = "Charge", Damage = 36, Distance = 45, Width = 7, Windup = 0.6, Recovery = 0.9, Cooldown = 3, Unblockable = true, Repeat = 3 },
				{ Kind = "Sweep", Damage = 34, Radius = 18, Windup = 0.8, Recovery = 0.8, Cooldown = 4 },
				{ Kind = "Slam", Damage = 36, Radius = 10, Windup = 0.9, Recovery = 0.7, Cooldown = 4, Count = 6 },
			} },
		},
		Drops = { { Item = "Coins", Min = 500, Max = 500, Chance = 1 } },
		Emberglass = 6,
		GearScore = 240,
	},
	-- Town NPCs that can fight
	TownGuard = {
		Name = "Town Guard", Body = "Human", Color = Color3.fromRGB(60, 80, 140),
		Health = 120, Speed = 15, AggroRange = 50, LeashRange = 120, Defense = 4,
		Grabbable = true, Poise = 40, Hostile = false, Guard = true,
		Attacks = {
			{ Kind = "Melee", Damage = 15, Range = 7, Width = 6, Windup = 0.5, Recovery = 0.7, Cooldown = 1.3 },
		},
		Drops = {},
		GearScore = 80,
	},
	Villager = {
		Name = "Villager", Body = "Human", Color = Color3.fromRGB(170, 150, 110),
		Health = 40, Speed = 12, AggroRange = 0, LeashRange = 60, Defense = 0,
		Grabbable = true, Poise = 5, Hostile = false, Civilian = true,
		Attacks = {},
		Drops = {},
		GearScore = 0,
	},
}
