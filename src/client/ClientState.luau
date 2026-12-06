--!nonstrict
-- Shared client-side state between controllers.
local Signal = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Signal)

return {
	MenuOpen = false, -- a full-screen menu is open (cursor free, combat input off)
	FreeCursor = false, -- Left Alt toggles a free cursor
	LockTarget = nil, -- enemy Model the camera is locked on
	Gliding = false,
	Climbing = false,
	Hooking = false,
	Mounted = false,
	Grabbing = false,
	InMinigame = false,
	Changed = Signal.new(), -- (key, value)
	set = function(self, key, value)
		if self[key] ~= value then
			self[key] = value
			self.Changed:Fire(key, value)
		end
	end,
}
