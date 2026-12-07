--!nonstrict
-- Weather per region. The server (WeatherService) rolls a new weather for each region every few minutes from the
-- weights below; each client (WeatherController) fades the sky, fog and precipitation to it when you're there.
return {
	Enabled = true,
	Duration = { 180, 420 }, -- seconds each weather lasts (random in this range)
	Blend = 8, -- seconds to fade from one weather to the next

	-- Region -> { [Kind] = weight }. Regions come from Config/Regions; anything outside them uses Default.
	Regions = {
		Hollowmere = { Clear = 5, Cloudy = 3, Rain = 2, Storm = 1, Fog = 1 },
		Frostspine = { Clear = 2, Cloudy = 2, Snow = 4, Blizzard = 2, Fog = 1 },
		Saltreach = { Clear = 5, Cloudy = 2, Dust = 2, Rain = 1, Storm = 1 },
		TheRift = { Ashfall = 5, Fog = 2, Storm = 1 },
		Default = { Clear = 4, Cloudy = 2, Rain = 1 },
	},

	-- How each weather looks and sounds.
	--   Clouds: cover/density of the Clouds object. Fog: Atmosphere Density add + Haze add (+ optional tint).
	--   Dim: how much darker the world gets (0..1). Precip: particle preset (see WeatherController).
	--   Sound: ambience loop + volume. Thunder: seconds between lightning strikes {min, max}.
	Kinds = {
		Clear = { Clouds = { 0.45, 0.5 }, Fog = 0, Haze = 0, Dim = 0 },
		Cloudy = { Clouds = { 0.75, 0.75 }, Fog = 0.05, Haze = 0.6, Dim = 0.15, Sound = { "WindLoop", 0.25 } },
		Rain = { Clouds = { 0.85, 0.85 }, Fog = 0.12, Haze = 1.2, Dim = 0.3, Precip = "Rain", Rate = 500, Sound = { "RainLoop", 1 } },
		Storm = {
			Clouds = { 0.95, 0.95 }, Fog = 0.18, Haze = 1.8, Dim = 0.5, Precip = "Rain", Rate = 1100, Wind = Vector3.new(12, 0, 4),
			Sound = { "StormLoop", 1 }, Thunder = { 8, 22 },
		},
		Fog = { Clouds = { 0.7, 0.6 }, Fog = 0.35, Haze = 2.5, Dim = 0.2, Tint = Color3.fromRGB(200, 205, 210), Sound = { "WindLoop", 0.15 } },
		Snow = { Clouds = { 0.85, 0.8 }, Fog = 0.12, Haze = 1.5, Dim = 0.15, Precip = "Snow", Rate = 350, Sound = { "WindLoop", 0.5 } },
		Blizzard = {
			Clouds = { 0.95, 0.9 }, Fog = 0.4, Haze = 3, Dim = 0.35, Precip = "Snow", Rate = 1400, Wind = Vector3.new(28, 0, 10),
			Tint = Color3.fromRGB(215, 225, 240), Sound = { "WindLoop", 1 },
		},
		Dust = {
			Clouds = { 0.5, 0.4 }, Fog = 0.3, Haze = 2.2, Dim = 0.15, Precip = "Dust", Rate = 60, Wind = Vector3.new(30, 0, 8),
			Tint = Color3.fromRGB(215, 185, 140), Sound = { "SandWindLoop", 1 },
		},
		Ashfall = {
			Clouds = { 0.9, 0.85 }, Fog = 0.2, Haze = 1.6, Dim = 0.3, Precip = "Ash", Rate = 220, Wind = Vector3.new(3, 0, 2),
			Tint = Color3.fromRGB(150, 110, 95), Sound = { "WindLoop", 0.3 },
		},
	},
}
