--!nonstrict
return {
	Horse = {
		Name = "Horse", Speed = 42, GallopSpeed = 64, GallopStaminaPerSec = 10, JumpPower = 60,
		Size = Vector3.new(3, 4, 8), Color = Color3.fromRGB(120, 80, 50), HipHeight = 5.5,
		Attack = { Name = "Mounted Slash", Damage = 16, Radius = 9, Cooldown = 0.8 },
	},
	WarBoar = {
		Name = "War-Boar", Speed = 36, GallopSpeed = 50, GallopStaminaPerSec = 8, JumpPower = 45,
		Size = Vector3.new(4, 3.5, 7), Color = Color3.fromRGB(80, 55, 40), HipHeight = 4.5,
		Attack = { Name = "Tusk Charge", Damage = 30, Radius = 8, Cooldown = 3, Knockdown = true },
	},
	Wyvern = {
		Name = "Ashwing Wyvern", Speed = 50, GallopSpeed = 80, GallopStaminaPerSec = 6, JumpPower = 60, Flying = true,
		Size = Vector3.new(6, 4, 12), Color = Color3.fromRGB(60, 50, 60), HipHeight = 6,
		Attack = { Name = "Cinder Breath", Damage = 22, Radius = 14, Cooldown = 4 },
	},
	TameTime = 6, -- seconds of balancing in the taming minigame
}
