--!nonstrict
-- Sound setup. Every sound in the game comes from ONE uploaded file, assets/audio/Lanternfall_Audio.ogg
-- (built by tools/audio/build_sounds.py; Config/AudioAtlas says where each sound sits inside it).
--
-- To turn sound on (docs/AUDIO.md): upload that .ogg once (Creator Dashboard > Development Items > Audio, or
-- Studio's Asset Manager > Bulk Import), then paste its id below, e.g. AtlasId = "rbxassetid://1234567890".
-- Until then the game is silent apart from Roblox's own footsteps, and nothing errors.
--
-- Want a different sound for one effect (e.g. a Creator Store sound)? Put its id under Overrides with the same key:
--   Overrides = { Parry = "rbxassetid://..." }   -- the whole file is played, not a region
return {
	Enabled = true,
	AtlasId = "rbxassetid://91142296189115",
	Overrides = {},

	-- Mixer: each group is a SoundGroup in SoundService. Players can't change these yet; tweak here.
	Groups = { Master = 1, SFX = 0.9, Ambience = 0.55, Music = 0.35, UI = 0.6 },

	-- Per-sound settings. Group defaults to SFX. Pitch = random range around 1 so repeats don't sound robotic.
	-- Range = distance in studs at which a 3D sound fades out (RollOffMaxDistance).
	Sounds = {
		SwingLight = { Volume = 0.55, Pitch = { 0.92, 1.12 }, Range = 80 },
		SwingHeavy = { Volume = 0.7, Pitch = { 0.9, 1.05 }, Range = 90 },
		Hit = { Volume = 0.8, Pitch = { 0.9, 1.15 }, Range = 110 },
		HitHeavy = { Volume = 0.9, Pitch = { 0.9, 1.05 }, Range = 130 },
		HitCrit = { Volume = 0.9, Pitch = { 0.97, 1.05 }, Range = 130 },
		Block = { Volume = 0.75, Pitch = { 0.9, 1.1 }, Range = 100 },
		Parry = { Volume = 1, Pitch = { 0.97, 1.04 }, Range = 160 },
		GuardBreak = { Volume = 0.9, Range = 130 },
		Dodge = { Volume = 0.5, Pitch = { 0.9, 1.15 }, Range = 60 },
		PerfectDodge = { Volume = 0.7, Range = 80 },
		Hurt = { Volume = 0.7, Pitch = { 0.9, 1.1 }, Range = 80 },
		BowDraw = { Volume = 0.45, Range = 50 },
		BowRelease = { Volume = 0.7, Pitch = { 0.95, 1.08 }, Range = 100 },
		ArrowHit = { Volume = 0.7, Pitch = { 0.9, 1.1 }, Range = 90 },
		Grab = { Volume = 0.7, Range = 70 },
		Slam = { Volume = 1, Range = 150 },
		Throw = { Volume = 0.7, Range = 90 },
		Finisher = { Volume = 1, Range = 160 },
		Ignite = { Volume = 0.6, Range = 90 },
		Skyfall = { Volume = 1, Range = 220 },
		LastStand = { Volume = 0.9, Group = "UI" },
		Telegraph = { Volume = 0.55, Pitch = { 0.95, 1.1 }, Range = 120 },
		TelegraphDanger = { Volume = 0.75, Range = 160 },
		EnemyDeath = { Volume = 0.7, Pitch = { 0.85, 1.1 }, Range = 120 },
		Stagger = { Volume = 0.7, Range = 110 },
		ChainThrow = { Volume = 0.6, Range = 90 },
		ChainLatch = { Volume = 0.7, Range = 110 },
		GlideOpen = { Volume = 0.6, Range = 70 },
		ClimbGrip = { Volume = 0.35, Pitch = { 0.85, 1.2 }, Range = 50 },
		Mantle = { Volume = 0.5, Range = 50 },
		LandHeavy = { Volume = 0.6, Pitch = { 0.9, 1.1 }, Range = 80 },
		Whistle = { Volume = 0.6, Range = 260 },
		Saddle = { Volume = 0.5, Range = 60 },
		WingFlap = { Volume = 0.7, Pitch = { 0.85, 1.05 }, Range = 200 },
		WyvernRoar = { Volume = 0.9, Pitch = { 0.92, 1.05 }, Range = 320 },
		FireBreath = { Volume = 0.9, Range = 200 },
		BoarCharge = { Volume = 0.9, Range = 160 },
		GallopLoop = { Volume = 0.55, Range = 140 },
		TrotLoop = { Volume = 0.45, Range = 110 },
		Thunder1 = { Volume = 1, Group = "Ambience" },
		Thunder2 = { Volume = 1, Group = "Ambience" },
		RainLoop = { Volume = 0.6, Group = "Ambience" },
		StormLoop = { Volume = 0.75, Group = "Ambience" },
		WindLoop = { Volume = 0.55, Group = "Ambience" },
		SandWindLoop = { Volume = 0.55, Group = "Ambience" },
		GlideWindLoop = { Volume = 0.6 },
		BirdsLoop = { Volume = 0.5, Group = "Ambience" },
		CricketsLoop = { Volume = 0.45, Group = "Ambience" },
		OceanLoop = { Volume = 0.55, Group = "Ambience" },
		RiftLoop = { Volume = 0.6, Group = "Ambience" },
		DripLoop = { Volume = 0.5, Group = "Ambience" },
		FireLoop = { Volume = 0.6, Range = 40 },
		MusicExplore = { Volume = 0.8, Group = "Music" },
		MusicNight = { Volume = 0.8, Group = "Music" },
		MusicCombat = { Volume = 0.9, Group = "Music" },
		MusicBoss = { Volume = 1, Group = "Music" },
		UIClick = { Volume = 0.5, Group = "UI" },
		UINotify = { Volume = 0.5, Group = "UI" },
		UIUnlock = { Volume = 0.7, Group = "UI" },
		UIItem = { Volume = 0.5, Group = "UI" },
		UIQuest = { Volume = 0.7, Group = "UI" },
		UIWarn = { Volume = 0.6, Group = "UI" },
		LanternLit = { Volume = 0.8, Range = 120 },
		Coins = { Volume = 0.5, Group = "UI" },
	},

	-- Ambience beds by region (the player's Region attribute), day and night. Weather adds its own layer on top.
	Ambience = {
		Hollowmere = { Day = { "BirdsLoop" }, Night = { "CricketsLoop" } },
		Frostspine = { Day = { "WindLoop" }, Night = { "WindLoop" } },
		Saltreach = { Day = { "OceanLoop", "BirdsLoop" }, Night = { "OceanLoop", "CricketsLoop" } },
		TheRift = { Day = { "RiftLoop" }, Night = { "RiftLoop" } },
		Default = { Day = { "BirdsLoop" }, Night = { "CricketsLoop" } },
	},

	-- Music: explore beds by time of day, combat when you've been in a fight in the last few seconds, boss when a boss
	-- bar is up. Set a value to "" to turn that music off.
	Music = { Day = "MusicExplore", Night = "MusicNight", Combat = "MusicCombat", Boss = "MusicBoss", Fade = 2.5 },
}
