--!nonstrict
-- Day/night cycle. Nights are darker; enemies see further and hit harder (CombatService/EnemyService read IsNight).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DayNightService = {}

local DAY_LENGTH = 20 * 60 -- real seconds per in-game day
local DAY_AMBIENT = Color3.fromRGB(120, 115, 110)
local NIGHT_AMBIENT = Color3.fromRGB(25, 28, 45)

local function isNight(t)
	return t >= 19 or t < 6
end

function DayNightService:Start()
	Lighting.ClockTime = 9
	workspace:SetAttribute("IsNight", false)
	local last = false
	while true do
		local dt = task.wait(0.5)
		local t = (Lighting.ClockTime + dt * 24 / DAY_LENGTH) % 24
		Lighting.ClockTime = t
		-- blend ambient: darkest at midnight
		local nightFactor = 0
		if t >= 18 then
			nightFactor = math.clamp((t - 18) / 2, 0, 1)
		elseif t < 7 then
			nightFactor = math.clamp((7 - t) / 2, 0, 1)
		end
		Lighting.OutdoorAmbient = DAY_AMBIENT:Lerp(NIGHT_AMBIENT, nightFactor)
		Lighting.Brightness = 2 - nightFactor * 1.4
		local night = isNight(t)
		if night ~= last then
			last = night
			workspace:SetAttribute("IsNight", night)
			for _, p in Players:GetPlayers() do
				Remotes.get("Notify"):FireClient(p, {
					Kind = night and "Warn" or "Item",
					Text = night and "Night falls. Enemies grow bolder. (L for your lantern)" or "Dawn breaks over the Marches.",
				})
			end
		end
	end
end

return DayNightService
