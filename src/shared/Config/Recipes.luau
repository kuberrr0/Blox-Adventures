--!nonstrict
return {
	-- Forge upgrades: cost to go from tier N to N+1, by item kind.
	Upgrade = {
		Weapon = {
			[1] = { IronOre = 4, Wood = 2 },
			[2] = { IronOre = 8, Hide = 3, StagAntler = 1 },
		},
		Armor = {
			[1] = { Hide = 4, IronOre = 2 },
			[2] = { Hide = 6, IronOre = 6 },
		},
	},
	-- Forge crafting of new gear.
	Forge = {
		CompanyBlade = { IronOre = 6, Wood = 3, Coins = 40 },
		ThornCleaver = { IronOre = 8, StagAntler = 2, Wood = 4 },
		FrostfangSpear = { IronOre = 8, FrostCrystal = 4, Wood = 4 },
		PikeBreaker = { SaltIron = 8, PikeInsignia = 6, IronOre = 10 },
		HuntersBow = { Wood = 6, Hide = 2 },
		IronHelm = { IronOre = 5, Hide = 1 },
		IronMail = { IronOre = 9, Hide = 2 },
		IronGreaves = { IronOre = 5, Hide = 1 },
		RimeFurCloak = { Hide = 6, FrostCrystal = 3 },
		TamingRope = { Hide = 3, Wood = 1 },
	},
	-- Cookfire recipes.
	Cook = {
		Ration = { RawMeat = 1 },
		HerbStew = { Herb = 2, RawMeat = 1 },
		GrilledFish = { Fish = 1 },
		HuntersFeast = { RawMeat = 3, Herb = 2, Fish = 1 },
		WarmBroth = { Herb = 1, Fish = 1, FrostCrystal = 1 },
	},
}
