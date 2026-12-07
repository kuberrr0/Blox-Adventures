--!nonstrict
-- Named RemoteEvents / RemoteFunctions. The server creates them, clients wait for them.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EVENTS = {
	-- combat
	"Attack", "Block", "Dodge", "Grab", "Finisher", "Sprint", "LockOn",
	"HitFeedback", "EnemyTelegraph", "CombatState",
	-- traversal
	"Chainhook", "Glide", "LanternPostLit", "Climb",
	-- inventory / progression
	"Equip", "UseItem", "UnlockSkill", "Respec", "Craft", "Cook",
	-- mounts
	"Whistle", "Dismount", "TameResult", "MountAttack",
	-- camp
	"BuildStation", "SendJob", "ClaimJob",
	-- quests / npc
	"QuestUpdate", "Dialogue", "DialogueChoice", "Notify",
	-- minigames
	"MinigameStart", "MinigameInput", "MinigameEnd",
	-- world
	"PayBounty", "PartyInvite", "PartyRespond", "ToggleLantern", "SkyfallLand",
	-- data sync
	"ProfileSync",
	-- cosmetic broadcast (sounds, particles, other players' swings)
	"Fx",
}

local FUNCTIONS = {
	"GetProfile", "FastTravel", "GetCampState", "GetQuestLog",
}

local Remotes = {}

local folder: Folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in EVENTS do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
	end
	for _, name in FUNCTIONS do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteFunction")
			r.Name = name
			r.Parent = folder
		end
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes")
end

function Remotes.get(name: string)
	local r = folder:FindFirstChild(name) or folder:WaitForChild(name, 10)
	assert(r, "Unknown remote: " .. name)
	return r
end

return Remotes
