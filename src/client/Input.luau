--!nonstrict
-- Binds named actions from Config/Controls via ContextActionService.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Controls = require(ReplicatedStorage:WaitForChild("Shared").Config.Controls)

local Input = {}

local byAction = {}
for _, c in Controls do
	byAction[c.Action] = c
end

-- handler(inputState, inputObject) -> return true to let the input pass through to other bindings
function Input.bind(action, handler, touchButton, priority)
	local def = byAction[action]
	assert(def, "Unknown action " .. action)
	local function cb(_, state, obj)
		local pass = handler(state, obj)
		return pass and Enum.ContextActionResult.Pass or Enum.ContextActionResult.Sink
	end
	if priority then
		ContextActionService:BindActionAtPriority("LF_" .. action, cb, touchButton == true, priority, table.unpack(def.Keys))
	else
		ContextActionService:BindAction("LF_" .. action, cb, touchButton == true, table.unpack(def.Keys))
	end
	if touchButton then
		ContextActionService:SetTitle("LF_" .. action, def.Label == "LMB" and "Hit" or action)
	end
end

function Input.unbind(action)
	ContextActionService:UnbindAction("LF_" .. action)
end

function Input.label(action)
	local def = byAction[action]
	return def and def.Label or "?"
end

return Input
