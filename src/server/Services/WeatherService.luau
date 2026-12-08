--!nonstrict
-- Rolls weather for each region (Config/Weather) and publishes it as workspace attributes
-- "Weather_<Region>" so every client shows the same sky. Cosmetic only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config.Weather)

local WeatherService = {}

local function roll(weights)
	local total = 0
	for _, w in weights do
		total += w
	end
	local r = math.random() * total
	for kind, w in weights do
		r -= w
		if r <= 0 then
			return kind
		end
	end
	return "Clear"
end

function WeatherService:Set(region, kind)
	workspace:SetAttribute("Weather_" .. region, kind)
end

function WeatherService:Start()
	if not Config.Enabled then
		return
	end
	for region, weights in Config.Regions do
		task.spawn(function()
			-- start clear-ish so the first minutes are readable, then roll
			self:Set(region, weights.Clear and "Clear" or roll(weights))
			while true do
				task.wait(math.random(Config.Duration[1], Config.Duration[2]))
				self:Set(region, roll(weights))
			end
		end)
	end
end

return WeatherService
