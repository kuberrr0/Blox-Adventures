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

## Test checklist
Nothing here has been run yet: the code was written without a Luau toolchain, so expect a few runtime errors on first Play. Check the Output window and paste any red errors back to Claude.

**Boot**
- [ ] Output shows `[WorldBuilder] greybox world built`, `server started with 19 services`, `client started with 13 controllers`, and no red errors.
- [ ] You spawn on the amber pad. After ~10 s the "Lanternfall" banner shows, then the quest "After the Ambush" appears top-right with a waypoint.

**Combat (Phase 1)**
- [ ] Mouse is locked to the centre and moving it turns the camera (Alt frees it). F1 toggles the controls panel.
- [ ] LMB chains a 3-hit sword combo; F does a heavy; damage numbers appear on Red Pike raiders (raider camp east of spawn).
- [ ] Enemy attacks flash red (orange = unblockable). Holding RMB blocks; tapping RMB just before a hit shows "PARRY".
- [ ] Q dodges; dodging right as a hit lands shows "PERFECT DODGE".
- [ ] G grabs a raider, LMB slams, G throws. X finishes a low-health raider. T locks on.
- [ ] Wolves at the pond hunt in a pack; archers back away and shoot.

**Traversal (Phase 2)**
- [ ] Space at a house wall or the big cliff starts climbing; WASD moves; reaching the top pulls you up. Stamina drains.
- [ ] Jump off the cliff and press Space mid-air to glide.
- [ ] C pulls you to a glowing hook point (the pillars near the cliff).
- [ ] Interact with a Lantern Post to light it; interact again (or Map tab) to fast travel.

**Progression (Phase 3)**
- [ ] M opens the menu: Gear, Skills, Forge, Cook, Mounts, Camp, Map, Party, Quests tabs.
- [ ] Chop/mine/pick nodes; take the Emberglass shard on top of the cliff and spend it in Skills.
- [ ] At the Millbrook forge (west), craft a Hunter's Bow and equip it; hold/release R to shoot.
- [ ] At the Millbrook cookfire, cook a Trail Ration from Raw Meat (wolf drop); V eats.

**Mounts (Phase 4)**
- [ ] North of Millbrook, Tame a wild horse (A/D balance game). H summons/dismisses, Shift gallops, LMB attacks while riding.

**Camp (Phase 5)**
- [ ] At the camp site (amber banner pole, north-east of spawn) the glowing blueprints can be built.
- [ ] After "Lost Lanterns", Odette, Bram and Wren appear at camp; Command Table lets you send them on jobs.

**Story and world (Phase 6–7)**
- [ ] Main quests advance: Millbrook → three survivors → build camp → Captain Brannoc at the fort → Thornback Stag (south-west arena) → Frostspine → Saltreach → The Rift.
- [ ] Talk to Elder Maren / Gus / Tilda for side quests and the shop. Arm-wrestle Gus (mash Space). Fish at the pond dock.
- [ ] Night falls every ~20 min (darker, enemies stronger). L toggles your lantern.
- [ ] Frostspine hurts you without a Rime-Fur Cloak or Warm Broth.
- [ ] Hitting a villager or guard gives a bounty; guards attack; pay at the Bounty Board in Millbrook.
- [ ] With two players (Test → Clients and Servers, 2 players), invite from the Party tab; party members share kill credit.

**Saving**
- [ ] With API access on (published place), leave and rejoin: inventory, skills, camp and quests persist.

## Known placeholders
- Characters and enemies use simple procedural swings (no custom animations yet); enemies use Roblox's default walk/idle.
- Riders stand on the mount rather than sitting; add a Ride animation id in `Config/Animations.luau`.
- The world is greybox geometry; replace it with a handmade map using the tags above.

## Things only you can do in Studio
- Publish the place (needed for DataStores).
- Animations: Roblox only plays animations owned by the game owner. Upload your own in the Animation Editor and paste the ids into `src/shared/Config/Animations.luau` (added in Phase 1). Until then the game uses simple procedural swings.
