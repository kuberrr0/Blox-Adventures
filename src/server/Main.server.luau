--!nonstrict
-- Server bootstrap: require every service, call Init on all, then Start on all.
local Services = script.Parent:WaitForChild("Services")

local ORDER = {
	"EventBus", "DataService", "WorldBuilder", "CharacterService", "InventoryService", "SkillService",
	"EnemyService", "CombatService", "GatherService", "CraftingService", "TraversalService",
	"MountService", "CampService", "QuestService", "NpcService", "DayNightService",
	"MinigameService", "ReputationService", "PartyService",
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

for _, entry in loaded do
	if type(entry.service) == "table" and entry.service.Init then
		local ok, err = pcall(entry.service.Init, entry.service)
		if not ok then
			task.spawn(error, "[Lanternfall] Init failed " .. entry.name .. ": " .. tostring(err))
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
