--!nonstrict
-- Three-branch skill tree, paid with Emberglass. No XP levels.
-- Effect keys are read by the services that care about them.
return {
	Branches = { "Blade", "Body", "Hook" },
	Nodes = {
		-- Blade: offense
		BladeEdge = { Branch = "Blade", Name = "Honed Edge", Desc = "+10% weapon damage.", Cost = 1, Requires = {}, Effect = { Damage = 0.1 } },
		BladeHeavy = { Branch = "Blade", Name = "Crushing Blow", Desc = "Heavy attacks stagger longer.", Cost = 2, Requires = { "BladeEdge" }, Effect = { HeavyStagger = 0.5 } },
		BladeCounter = { Branch = "Blade", Name = "Riposte", Desc = "Attacks right after a parry deal double damage.", Cost = 2, Requires = { "BladeEdge" }, Effect = { Riposte = true } },
		BladeFinisher = { Branch = "Blade", Name = "Executioner", Desc = "Finishers work below 30% health.", Cost = 3, Requires = { "BladeHeavy" }, Effect = { FinisherThreshold = 0.3 } },
		BladeEmber = { Branch = "Blade", Name = "Ember Edge", Desc = "Third combo hit sets enemies alight.", Cost = 4, Requires = { "BladeCounter", "BladeFinisher" }, Effect = { Burn = true } },

		-- Body: defense + stamina
		BodyVigor = { Branch = "Body", Name = "Vigor", Desc = "+25 max health.", Cost = 1, Requires = {}, Effect = { MaxHealth = 25 } },
		BodyWind = { Branch = "Body", Name = "Second Wind", Desc = "+25 max stamina.", Cost = 1, Requires = {}, Effect = { MaxStamina = 25 } },
		BodyIron = { Branch = "Body", Name = "Iron Hide", Desc = "Take 10% less damage.", Cost = 2, Requires = { "BodyVigor" }, Effect = { DamageReduction = 0.1 } },
		BodyWrestler = { Branch = "Body", Name = "Wrestler", Desc = "Grabs cost no stamina and slams hit nearby enemies.", Cost = 2, Requires = { "BodyWind" }, Effect = { Wrestler = true } },
		BodyLastStand = { Branch = "Body", Name = "Last Stand", Desc = "Once per minute, survive a lethal hit with 1 HP.", Cost = 4, Requires = { "BodyIron", "BodyWrestler" }, Effect = { LastStand = true } },

		-- Hook: traversal
		HookReach = { Branch = "Hook", Name = "Long Chain", Desc = "Chainhook range +50%.", Cost = 1, Requires = {}, Effect = { HookRange = 0.5 } },
		HookYank = { Branch = "Hook", Name = "Yank", Desc = "Chainhook pulls light enemies to you.", Cost = 2, Requires = { "HookReach" }, Effect = { Yank = true } },
		HookGlide = { Branch = "Hook", Name = "Updraft", Desc = "Gliding drains 40% less stamina.", Cost = 2, Requires = { "HookReach" }, Effect = { GlideEfficiency = 0.4 } },
		HookClimb = { Branch = "Hook", Name = "Sure Grip", Desc = "Climbing drains 40% less stamina.", Cost = 2, Requires = { "HookGlide" }, Effect = { ClimbEfficiency = 0.4 } },
		HookSlam = { Branch = "Hook", Name = "Skyfall", Desc = "Press heavy while gliding to slam down, damaging enemies below.", Cost = 4, Requires = { "HookYank", "HookClimb" }, Effect = { Skyfall = true } },
	},
	RespecCost = { Coins = 100 },
}
