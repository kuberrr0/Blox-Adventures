--!nonstrict
-- Client bootstrap: require every controller, call Init on all, then Start on all.
local Controllers = script.Parent:WaitForChild("Controllers")

local ORDER = {
	"ProfileController", "HUDController", "CameraController", "MovementController", "CombatController",
	"TraversalController", "MenuController", "MountController", "CampController", "DialogueController",
	"MinigameController", "QuestController", "PartyController",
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

for _, entry in loaded do
	if type(entry.controller) == "table" and entry.controller.Init then
		local ok, err = pcall(entry.controller.Init, entry.controller)
		if not ok then
			task.spawn(error, "[Lanternfall] Init failed " .. entry.name .. ": " .. tostring(err))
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
