--!nonstrict
-- Server-side events shared between services (mostly feeding QuestService).
local Signal = require(game:GetService("ReplicatedStorage").Shared.Signal)

return {
	EnemyKilled = Signal.new(), -- (player, enemyId, model)
	ItemGained = Signal.new(), -- (player, itemId, count, source) source: "gather" | "loot" | "craft" | ...
	Talked = Signal.new(), -- (player, npcId)
	StationBuilt = Signal.new(), -- (player, stationId)
	Tamed = Signal.new(), -- (player, mountId)
	MinigameWon = Signal.new(), -- (player, gameId)
	FishCaught = Signal.new(), -- (player)
	Crafted = Signal.new(), -- (player, itemId)
	ProfileLoaded = Signal.new(), -- (player, profile)
	ProfileChanged = Signal.new(), -- (player)
	CrimeCommitted = Signal.new(), -- (player, kind, model) kind: "Assault" | "Murder"
	BossEngaged = Signal.new(), -- (player, enemyId)
}
