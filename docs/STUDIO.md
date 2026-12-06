# Running Lanternfall in Studio

## First run
1. In this repo folder: `rojo serve` (or `aftman install` first if you use Aftman, which installs the pinned Rojo).
2. Open Roblox Studio with a new **Baseplate** place, delete the default `Baseplate` part, and connect with the Rojo plugin.
3. Press **Play**. The server builds a greybox world (four regions) on startup. The Output window should show
   `[WorldBuilder] greybox world built`, `[Lanternfall] server started with N services` and `[Lanternfall] client started ...`.

## Saving
- To test DataStore saving in Studio: **Game Settings → Security → Enable Studio Access to API Services** (place must be published).
- Without it, profiles are kept in memory only (a warning is printed) and everything else still works.

## Replacing the greybox with a real map
Build your map in Studio inside `Workspace.Map` (a Folder) and set the folder attribute `Handmade = true`. The WorldBuilder then leaves it alone.
Everything in the game finds the world by CollectionService tags, so tag your parts the same way:

| Tag | Put it on | Attributes |
|---|---|---|
| `EnemySpawn` | invisible part where enemies spawn | `Enemy` (id from Config/Enemies), `Count`, `Radius`, `Respawn` (sec), optional `ArenaRadius` for bosses |
| `GatherNode` | ore rock, log pile, herb bush | `Item`, `Amount`, `Respawn` |
| `EmberglassShard` (+ `GatherNode`) | collectible shard | `Item = "Emberglass"`, `ShardId` (unique) |
| `GrapplePoint` | small part the Chainhook can latch to | |
| `Climbable` | walls, cliffs, towers you can climb | |
| `LanternPost` | Model for fast travel | `PostId` (matches Config/Regions LanternPosts), `PostName` |
| `CampPlot` | flat area for Lantern Camp | |
| `WildMount` | spot where a wild mount spawns | `Mount` (e.g. `Horse`) |
| `FishingSpot` | dock / shore part | |
| `ArmWrestle` | tavern table | |
| `BountyBoard` | town notice board | |
| `Marker` | invisible part used by quests | `MarkerId` (e.g. `Millbrook`) |

## Things only you can do in Studio
- Publish the place (needed for DataStores).
- Animations: Roblox only plays animations owned by the game owner. Upload your own in the Animation Editor and paste the ids into `src/shared/Config/Animations.luau` (added in Phase 1). Until then the game uses simple procedural swings.
