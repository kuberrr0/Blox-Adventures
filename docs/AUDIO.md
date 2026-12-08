# Sound, effects and animation

Everything here is original: the sounds are synthesised by a Python script (no samples), the effects are
built from Roblox parts/lights/particles, and the animations are keyframed in `tools/anim/build_clips.py`.

## Turn the sound on (one upload, about 3 minutes)

All 64 sounds live back to back in **one file**, so you only upload once (Roblox limits audio uploads per month).

1. Go to the [Creator Dashboard](https://create.roblox.com/dashboard/creations) → **Development Items → Audio → Upload Asset**
   (or in Studio: **View → Asset Manager → Bulk Import**).
2. Pick `assets/audio/Lanternfall_Audio.ogg` from this repo. Name it e.g. "Lanternfall Audio". Wait for moderation
   (usually a few minutes).
3. (Already done: the current file is uploaded as `91142296189115`.) Copy its asset id and paste it in `src/shared/Config/Audio.luau`:
   `AtlasId = "rbxassetid://1234567890",`
4. Play. Swing, parry, whistle (H), stand in the rain. If it's silent, the Output says
   `no sound uploaded yet` (id missing) or shows a failed asset load (id wrong / still in moderation).

Each effect plays a slice of that file (`Sound.PlaybackRegion`), listed in `Config/AudioAtlas.luau` (generated).

**Swap a single sound** for one you like better (your own upload or a Creator Store sound):
`Overrides = { Parry = "rbxassetid://..." }` in `Config/Audio.luau`. Volumes, pitch variation, hearing range and
the mixer (SFX / Ambience / Music / UI) are in the same file.

**Rebuild the sounds** after editing a recipe: `pip install numpy` then `python3 tools/audio/build_sounds.py`
(add `--wav` to also get each sound as its own .wav in `assets/audio/wav/` to listen to). Re-upload the .ogg and
update `AtlasId` (start times change when lengths change).

### What you'll hear
| Where | Sounds |
|---|---|
| Combat | light/heavy swing whooshes, hits, heavy hits, crits, block, parry clang, guard break, dodge, perfect dodge, hurt, grab, throw, slam, finisher, burn, Last Stand heartbeat, enemy wind-up tells (a darker horn for unblockable attacks), stagger, enemy death |
| Bow & skills | bow creak and twang, arrow hits, chainhook rattle and latch, Skyfall impact |
| Mounts | whistle, saddle, hoofbeats (trot / gallop loops), war-boar charge, wyvern roar, wing beats, fire breath |
| Traversal | glider snap and wind (pitch rises with speed), climbing grips, mantle, hard landings |
| World | Hollowmere birds by day and crickets/frogs by night, Frostspine wind, Saltreach surf, the Rift's drone, cookfire crackle, rain, storm, thunder, sandstorm wind |
| Music | explore (day), night, combat (kicks in when you fight), boss |
| UI | clicks, notifications, unlocks, items, coins, quests, warnings, lantern lit |

## Visual effects (no setup)
Client-side, from the `Fx` remote (server `FxService` → client `FxController`), so every player sees everyone's:
hit sparks and impact flashes (gold for crits), hit-stop on impact, slash arcs, parry burst with a colour pulse,
block sparks, guard-break shards, dodge afterimages (blue triple ghost on a perfect dodge), Skyfall shockwave with
flying rocks, slam dust rings, finisher ring, arrow streaks, chains for everyone's chainhook, burning embers,
enemy death ash, lantern-lighting embers, mount summon dust, gallop hoof dust, wyvern fire breath, boar stomp,
sprint dust, climbing grit, landing dust, and an orange (blockable) or red (unblockable) glint just before an
enemy's hit lands: that's your cue to parry or dodge.

Settings: `src/shared/Config/Fx.luau` (colours, hit-stop length, draw range, particle textures).

## Weather
`WeatherService` rolls weather per region every 3 to 7 minutes (`Config/Weather.luau`):
Hollowmere clear / cloudy / rain / storm / fog, Frostspine snow and blizzards, Saltreach dust storms,
the Rift falling ash with embers. Clients fade clouds, fog, haze and colour grading, spawn rain/snow/dust/ash around
the camera, and storms throw lightning bolts with thunder delayed by distance. Weights, durations and looks are all
in the config.

## Animation
53 R15 clips (`tools/anim/build_clips.py` → `src/shared/AnimClips.luau` + `assets/animations/*.rbxmx`):

- **Locomotion** (new, every player and humanoid enemy): Idle, IdleCombat (guard stance while in a fight), Walk,
  Run, Sprint blended by speed with stride-matched playback, Jump, Fall, Land.
- **Combat**: 4 light attacks and Heavy with footwork and lunges, Finisher leap, forward roll Dodge, Backstep,
  Block, Parry, GuardBreak, Hurt, Stagger, LastStand, Grab, Throw, Slam, BowDraw, BowRelease.
- **Traversal**: Climb, ClimbIdle, Mantle, Glide with banking into turns, ChainThrow, ChainPull, SkyfallDive,
  SkyfallLand, Whistle.
- **Riding**: Mount, Dismount, RideIdle, Ride, Trot, Gallop, Fly, MountedSlash, MountedCharge (boar), MountedBreath (wyvern).
- **Enemies**: Melee, Sweep, Slam, Charge, Shot.
- Creature models now gallop with a bounding gait at speed and shift their weight when standing.

They play on every client from replicated movement (`AnimationController`, `FxController`), so other players see
your swings, rolls and riding without uploading anything. Earlier clips leaned the torso the wrong way
(backwards on "forward" leans); that's fixed. To turn the new locomotion off and keep Roblox's default walk:
`Locomotion = false` in `Config/Visuals.luau`.

## Not tested yet
The sandbox can't run Studio, so none of this has run in a live game. Things to check in a first play test:
the audio slices start at the right moments, rain/snow particle look (the built-in sparkle texture is used as a
streak/flake), roll and glide-bank poses on your avatar, and performance with many players. Paste anything red
from the Output into the project chat.
