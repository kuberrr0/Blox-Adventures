--!nonstrict
-- Lantern Camp: stations built with materials, recruits rescued through the story, timed jobs.
return {
	Stations = {
		Cookfire = { Name = "Cookfire", Cost = { Wood = 5 }, Offset = Vector3.new(-12, 0, 0), Desc = "Cook food that heals and buffs." },
		Forge = { Name = "Forge", Cost = { Wood = 5, IronOre = 5 }, Offset = Vector3.new(12, 0, 0), Desc = "Craft and upgrade gear." },
		TrainingDummy = { Name = "Training Dummy", Cost = { Wood = 3 }, Offset = Vector3.new(0, 0, 14), Desc = "Practice combos. Respec skills here." },
		CommandTable = { Name = "Command Table", Cost = { Wood = 8, Coins = 50 }, Offset = Vector3.new(0, 0, -14), Desc = "Send recruits on jobs." },
		Stable = { Name = "Stable", Cost = { Wood = 10, Hide = 4 }, Offset = Vector3.new(22, 0, -16), Desc = "Keep tamed mounts. Unlocks the War-Boar." },
	},
	Recruits = {
		Odette = { Name = "Odette", Role = "Cook", Perk = "Cooking makes 1 extra portion." },
		Bram = { Name = "Bram", Role = "Smith", Perk = "Forge costs 25% less ore." },
		Wren = { Name = "Wren", Role = "Scout", Perk = "Jobs finish 25% faster." },
		Hale = { Name = "Hale", Role = "Hunter", Perk = "Hunting jobs bring double hide." },
		Isolde = { Name = "Isolde", Role = "Quartermaster", Perk = "Jobs bring 50% more coins." },
	},
	Jobs = {
		Hunting = { Name = "Hunting Trip", Duration = 300, Rewards = { RawMeat = 4, Hide = 3 } },
		Logging = { Name = "Logging", Duration = 240, Rewards = { Wood = 8 } },
		Mining = { Name = "Mining Run", Duration = 360, Rewards = { IronOre = 6 } },
		Fishing = { Name = "Fishing", Duration = 240, Rewards = { Fish = 4 } },
		Sabotage = { Name = "Sabotage the Red Pike", Duration = 600, Rewards = { Coins = 60, PikeInsignia = 2 }, Weaken = true },
	},
	WeakenDuration = 1800, -- Red Pike enemies have -25% health for 30 minutes after a sabotage
	WeakenAmount = 0.25,
}
