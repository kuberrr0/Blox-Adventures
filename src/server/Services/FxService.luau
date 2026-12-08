--!nonstrict
-- Broadcasts gameplay moments (hits, parries, dodges, mounts, skills...) to every client, which turn them into
-- sounds, particles and animations (client FxController). Purely cosmetic: nothing here changes game state.
-- Clients skip events too far from their camera, so it's cheap to call often.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PhysicsService = game:GetService("PhysicsService")
local FxConfig = require(ReplicatedStorage.Shared.Config.Fx)

local FxService = {}

function FxService:Init()
	-- client-side debris pebbles: collide with the world but not with each other
	pcall(function()
		PhysicsService:RegisterCollisionGroup(FxConfig.DebrisGroup)
		PhysicsService:CollisionGroupSetCollidable(FxConfig.DebrisGroup, FxConfig.DebrisGroup, false)
	end)
end

local remote

-- kind: string; data: table of plain values / Instances (P = the player it's about, Pos = where it happens)
function FxService:Emit(kind, data)
	remote = remote or Remotes.get("Fx")
	data = data or {}
	data.K = kind
	remote:FireAllClients(data)
end

return FxService
