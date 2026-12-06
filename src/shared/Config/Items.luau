--!nonstrict
-- Every item has fixed stats (no random rolls). Weapons and armor can be upgraded to tier 3 at the forge.
local Items = {
	-- Weapons
	RustySword = { Name = "Rusty Sword", Kind = "Weapon", WeaponType = "Sword", Power = 1.0, Color = Color3.fromRGB(140, 120, 100) },
	CompanyBlade = { Name = "Company Blade", Kind = "Weapon", WeaponType = "Sword", Power = 1.25, Color = Color3.fromRGB(220, 200, 150) },
	ThornCleaver = { Name = "Thorn Cleaver", Kind = "Weapon", WeaponType = "Greatsword", Power = 1.3, Color = Color3.fromRGB(110, 70, 50) },
	FrostfangSpear = { Name = "Frostfang Spear", Kind = "Weapon", WeaponType = "Spear", Power = 1.45, Color = Color3.fromRGB(170, 220, 255) },
	PikeBreaker = { Name = "Pikebreaker", Kind = "Weapon", WeaponType = "Greatsword", Power = 1.7, Color = Color3.fromRGB(180, 40, 40) },
	HuntersBow = { Name = "Hunter's Bow", Kind = "Bow", Power = 1.0, Color = Color3.fromRGB(120, 85, 50) },

	-- Armor
	LeatherCap = { Name = "Leather Cap", Kind = "Armor", Slot = "Head", Defense = 2 },
	LeatherVest = { Name = "Leather Vest", Kind = "Armor", Slot = "Chest", Defense = 4 },
	LeatherBoots = { Name = "Leather Boots", Kind = "Armor", Slot = "Legs", Defense = 2 },
	IronHelm = { Name = "Iron Helm", Kind = "Armor", Slot = "Head", Defense = 5 },
	IronMail = { Name = "Iron Mail", Kind = "Armor", Slot = "Chest", Defense = 9 },
	IronGreaves = { Name = "Iron Greaves", Kind = "Armor", Slot = "Legs", Defense = 5 },
	RimeFurCloak = { Name = "Rime-Fur Cloak", Kind = "Armor", Slot = "Chest", Defense = 12, ColdResist = true },

	-- Materials
	Wood = { Name = "Wood", Kind = "Material" },
	IronOre = { Name = "Iron Ore", Kind = "Material" },
	Herb = { Name = "Wild Herb", Kind = "Material" },
	Hide = { Name = "Hide", Kind = "Material" },
	RawMeat = { Name = "Raw Meat", Kind = "Material" },
	Fish = { Name = "Fish", Kind = "Material" },
	FrostCrystal = { Name = "Frost Crystal", Kind = "Material" },
	SaltIron = { Name = "Salt-Iron", Kind = "Material" },
	StagAntler = { Name = "Stag Antler", Kind = "Material" },
	PikeInsignia = { Name = "Red Pike Insignia", Kind = "Material" },

	-- Food (heal + buff). Buff: { Stat, Amount, Duration }
	Ration = { Name = "Trail Ration", Kind = "Food", Heal = 30 },
	HerbStew = { Name = "Herb Stew", Kind = "Food", Heal = 45, Buff = { Stat = "StaminaRegen", Amount = 0.3, Duration = 120 } },
	GrilledFish = { Name = "Grilled Fish", Kind = "Food", Heal = 40 },
	HuntersFeast = { Name = "Hunter's Feast", Kind = "Food", Heal = 80, Buff = { Stat = "Damage", Amount = 0.15, Duration = 180 } },
	WarmBroth = { Name = "Warm Broth", Kind = "Food", Heal = 35, Buff = { Stat = "ColdResist", Amount = 1, Duration = 240 } },

	-- Key items
	Emberglass = { Name = "Emberglass", Kind = "Currency" },
	Coins = { Name = "Coins", Kind = "Currency" },
	TamingRope = { Name = "Taming Rope", Kind = "Key" },
}

for id, item in Items do
	item.Id = id
end

Items.MaxTier = 3

-- Gear score: rough power level shown on quests and bosses so players know if they are ready.
function Items.gearScore(equipped, tiers)
	local score = 0
	local weapon = equipped.Weapon and Items[equipped.Weapon]
	if weapon then
		score += weapon.Power * 40 * (1 + 0.2 * ((tiers[equipped.Weapon] or 1) - 1))
	end
	for _, slot in { "Head", "Chest", "Legs" } do
		local id = equipped[slot]
		local armor = id and Items[id]
		if armor then
			score += armor.Defense * 3 * (1 + 0.2 * ((tiers[id] or 1) - 1))
		end
	end
	return math.floor(score)
end

return Items
