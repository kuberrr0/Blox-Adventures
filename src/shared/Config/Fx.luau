--!nonstrict
-- Visual effect settings. Every effect is built from Roblox parts, lights and particles, so none of it needs an
-- upload. Particle textures default to the ones built into Roblox (the same ones Fire/Smoke/Sparkles use);
-- swap in your own "rbxassetid://..." images here for a different look.
return {
	Enabled = true,
	Range = 220, -- effects further than this from your camera are skipped
	DebrisGroup = "FxDebris",
	DustColor = Color3.fromRGB(170, 155, 135),

	Textures = {
		Spark = "rbxasset://textures/particles/sparkles_main.dds",
		Smoke = "rbxasset://textures/particles/smoke_main.dds",
		Fire = "rbxasset://textures/particles/fire_main.dds",
		Rain = "rbxasset://textures/particles/sparkles_main.dds",
		Snow = "rbxasset://textures/particles/sparkles_main.dds",
	},

	Colors = {
		Hit = Color3.fromRGB(255, 225, 170),
		Heavy = Color3.fromRGB(255, 170, 90),
		Crit = Color3.fromRGB(255, 205, 80),
		Parry = Color3.fromRGB(255, 225, 120),
		Block = Color3.fromRGB(190, 215, 255),
		GuardBreak = Color3.fromRGB(255, 80, 60),
		Dodge = Color3.fromRGB(200, 200, 210),
		PerfectDodge = Color3.fromRGB(140, 200, 255),
		Hurt = Color3.fromRGB(150, 20, 20),
		Ember = Color3.fromRGB(255, 140, 50),
		Lantern = Color3.fromRGB(255, 200, 110),
		Slash = Color3.fromRGB(255, 240, 210),
		Telegraph = Color3.fromRGB(255, 210, 90),
		Unblockable = Color3.fromRGB(255, 50, 30),
	},

	-- Hit-stop: a tiny freeze of the attacker's and target's animation on impact (seconds). 0 turns it off.
	HitStop = { Light = 0.045, Heavy = 0.085, Parry = 0.12 },
}
