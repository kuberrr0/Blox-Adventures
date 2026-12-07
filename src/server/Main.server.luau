--!nonstrict
-- Server bootstrap: require every service, call Init on all, then Start on all.
local Services = script.Parent:WaitForChild("Services")

local ORDER = {
	"EventBus", "FxService", "DataService", "WorldBuilder", "CharacterService", "InventoryService", "SkillService",
	"EnemyService", "CombatService", "GatherService", "CraftingService", "TraversalService",
	"MountService", "CampService", "QuestService", "NpcService", "DayNightService",
	"MinigameService", "ReputationService", "PartyService", "VisualService", "WeatherService",
}

local loaded = {}
for _, name in ORDER do
	local module = Services:FindFirstChild(name)
	if module then
		local ok, service = pcall(require, module)
		if ok then
			table.insert(loaded, { name = name, service = service })
		else
			task.spawn(error, "[Lanternfall] failed to load " .. name .. ": " .. tostring(service))
		end
	end
end

-- Init each in order, but never let one that yields block the rest for more than 3 seconds.
for _, entry in loaded do
	local m = entry.service
	if type(m) == "table" and m.Init then
		local done = false
		task.spawn(function()
			local ok, err = pcall(m.Init, m)
			done = true
			if not ok then
				task.spawn(error, "[Lanternfall] Init failed " .. entry.name .. ": " .. tostring(err))
			end
		end)
		local t0 = os.clock()
		while not done and os.clock() - t0 < 3 do
			task.wait()
		end
		if not done then
			warn("[Lanternfall] Init of " .. entry.name .. " is still waiting; continuing startup")
		end
	end
end

for _, entry in loaded do
	if type(entry.service) == "table" and entry.service.Start then
		task.spawn(function()
			local ok, err = pcall(entry.service.Start, entry.service)
			if not ok then
				task.spawn(error, "[Lanternfall] Start failed " .. entry.name .. ": " .. tostring(err))
			end
		end)
	end
end

print("[Lanternfall] server started with", #loaded, "services")
