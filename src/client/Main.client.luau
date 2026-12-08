--!nonstrict
-- Client bootstrap: require every controller, call Init on all, then Start on all.
local Controllers = script.Parent:WaitForChild("Controllers")

local ORDER = {
	"ProfileController", "HUDController", "CameraController", "MovementController", "CombatController",
	"TraversalController", "MenuController", "MountController", "CampController", "DialogueController",
	"MinigameController", "QuestController", "PartyController", "VisualController", "FxController",
	"AnimationController", "WeatherController", "AmbienceController",
}

local loaded = {}
for _, name in ORDER do
	local module = Controllers:FindFirstChild(name)
	if module then
		local ok, controller = pcall(require, module)
		if ok then
			table.insert(loaded, { name = name, controller = controller })
		else
			task.spawn(error, "[Lanternfall] failed to load " .. name .. ": " .. tostring(controller))
		end
	end
end

-- Init each in order, but never let one that yields block the rest for more than 3 seconds.
for _, entry in loaded do
	local m = entry.controller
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
	if type(entry.controller) == "table" and entry.controller.Start then
		task.spawn(function()
			local ok, err = pcall(entry.controller.Start, entry.controller)
			if not ok then
				task.spawn(error, "[Lanternfall] Start failed " .. entry.name .. ": " .. tostring(err))
			end
		end)
	end
end

print("[Lanternfall] client started with", #loaded, "controllers")
