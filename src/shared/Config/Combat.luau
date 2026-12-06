--!nonstrict
-- Tunables for player combat. All times in seconds.
return {
	MaxStamina = 100,
	StaminaRegen = 22, -- per second
	StaminaRegenDelay = 0.8, -- after spending
	SprintCost = 12, -- per second
	DodgeCost = 20,
	DodgeIFrames = 0.35,
	DodgeDistance = 16,
	DodgeCooldown = 0.45,
	PerfectDodgeWindow = 0.18, -- dodge this close to an enemy hit => slow-mo + counter bonus
	BlockDamageMultiplier = 0.25,
	BlockStaminaPerHit = 15,
	ParryWindow = 0.2, -- first moments of a block count as a parry
	ParryStagger = 1.6,
	GrabRange = 7,
	GrabCost = 15,
	ThrowDamage = 18,
	SlamDamage = 26,
	FinisherHealthFraction = 0.2,
	FinisherDamageMultiplier = 4,
	FinisherTime = 0.6, -- kept short on purpose
	LockOnRange = 60,
	BaseSelfHealPerSecond = 1.5, -- slow regen out of combat, so fights are not a food grind
	OutOfCombatDelay = 6,
	RespawnTime = 4,

	-- Per weapon type: a light combo chain + one heavy attack.
	-- range: reach in studs in front of the player; width: hitbox width.
	Weapons = {
		Sword = {
			Light = {
				{ Damage = 10, Range = 7, Width = 6, Windup = 0.12, Recovery = 0.25, Stamina = 6 },
				{ Damage = 11, Range = 7, Width = 6, Windup = 0.12, Recovery = 0.25, Stamina = 6 },
				{ Damage = 16, Range = 8, Width = 7, Windup = 0.18, Recovery = 0.4, Stamina = 9, Knockback = 25 },
			},
			Heavy = { Damage = 24, Range = 8, Width = 8, Windup = 0.45, Recovery = 0.5, Stamina = 18, Knockback = 40, Stagger = 0.8 },
		},
		Greatsword = {
			Light = {
				{ Damage = 18, Range = 9, Width = 9, Windup = 0.3, Recovery = 0.45, Stamina = 12 },
				{ Damage = 22, Range = 9, Width = 10, Windup = 0.32, Recovery = 0.5, Stamina = 13 },
				{ Damage = 32, Range = 10, Width = 11, Windup = 0.4, Recovery = 0.65, Stamina = 16, Knockback = 55, Stagger = 0.6 },
			},
			Heavy = { Damage = 45, Range = 10, Width = 12, Windup = 0.8, Recovery = 0.7, Stamina = 28, Knockback = 70, Stagger = 1.2 },
		},
		Spear = {
			Light = {
				{ Damage = 9, Range = 11, Width = 3, Windup = 0.1, Recovery = 0.22, Stamina = 5 },
				{ Damage = 9, Range = 11, Width = 3, Windup = 0.1, Recovery = 0.22, Stamina = 5 },
				{ Damage = 12, Range = 12, Width = 3, Windup = 0.12, Recovery = 0.25, Stamina = 6 },
				{ Damage = 18, Range = 12, Width = 8, Windup = 0.2, Recovery = 0.45, Stamina = 10, Knockback = 30 },
			},
			Heavy = { Damage = 26, Range = 14, Width = 4, Windup = 0.4, Recovery = 0.45, Stamina = 16, Knockback = 45, Stagger = 0.7 },
		},
		Fists = {
			Light = {
				{ Damage = 5, Range = 5, Width = 5, Windup = 0.08, Recovery = 0.18, Stamina = 4 },
				{ Damage = 5, Range = 5, Width = 5, Windup = 0.08, Recovery = 0.18, Stamina = 4 },
				{ Damage = 9, Range = 5, Width = 5, Windup = 0.12, Recovery = 0.3, Stamina = 6, Knockback = 20 },
			},
			Heavy = { Damage = 14, Range = 5, Width = 6, Windup = 0.35, Recovery = 0.4, Stamina = 12, Knockback = 35, Stagger = 0.9 },
		},
	},

	Bow = {
		Damage = 14,
		HeavyDamage = 30, -- fully drawn
		DrawTime = 0.9,
		Range = 180,
		Stamina = 5,
		Cooldown = 0.45,
	},

	ComboResetTime = 0.9,
}
