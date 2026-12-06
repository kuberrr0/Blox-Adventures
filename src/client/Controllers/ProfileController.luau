--!nonstrict
-- Holds the latest copy of the local player's profile, synced from the server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Signal)

local ProfileController = {}
ProfileController.Profile = nil
ProfileController.Changed = Signal.new()

function ProfileController:Init()
	Remotes.get("ProfileSync").OnClientEvent:Connect(function(profile)
		self.Profile = profile
		self.Changed:Fire(profile)
	end)
end

function ProfileController:Start()
	if not self.Profile then
		local ok, profile = pcall(function()
			return Remotes.get("GetProfile"):InvokeServer()
		end)
		if ok and profile and not self.Profile then
			self.Profile = profile
			self.Changed:Fire(profile)
		end
	end
end

-- Returns the profile, yielding until it has arrived.
function ProfileController:Wait()
	while not self.Profile do
		self.Changed:Wait()
	end
	return self.Profile
end

function ProfileController:Count(itemId)
	return self.Profile and self.Profile.inventory[itemId] or 0
end

return ProfileController
