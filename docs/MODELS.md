# 3D models, terrain and animation

Lanternfall now replaces the greybox blocks with smooth 3D models, Roblox Terrain and keyframed animations.
Everything falls back to the greybox when a model isn't imported yet, so the game always runs.

![All models](models_preview.jpg)

## What's in the repo

| Path | What |
|---|---|
| `assets/bundles/*.glb` | **Import these 3 files.** Creatures (9), Characters (10 outfits + 3 weapons), Props (30). |
| `assets/models/*.glb` | The same 52 models one file each (use if a bundle import misbehaves). |
| `assets/animations/*.rbxmx` | 53 R15 KeyframeSequences (locomotion, attacks, riding, climbing, enemy swings) for optional upload. See docs/AUDIO.md. |
| `src/shared/Visuals.luau` | Loader: fits each model to its greybox placeholder, rig or R15 limbs. |
| `src/shared/Config/Visuals.luau` | Which model replaces what, fit rules, lighting, terrain on/off, player outfit. |
| `src/shared/Config/AssetManifest.luau` | Generated layout data (part sizes, joint pivots). Don't edit by hand. |
| `src/server/Services/TerrainBuilder.luau` | Grass/snow/sand/basalt terrain, hills, mountain ring, pond and sea. |
| `src/client/Controllers/VisualController.luau` | Creature gaits and enemy attack swings (client-side). Player locomotion/riding/traversal poses: `AnimationController.luau`. |
| `tools/blender/` | Python scripts that build every model (`pip install bpy`, then `python3 tools/blender/build_assets.py`). |

Budgets: every mesh part is under 15k triangles (Roblox's limit is 20k); a whole creature is 7k to 25k, a
character outfit 5k to 10k, most props under 3k. Parts get `RenderFidelity = Automatic` so far ones are simplified.

## Steps for you in Studio (about 10 minutes)

1. **Make the folder.** In the Explorer, right-click **ReplicatedStorage → Insert Object → Folder**, name it `Assets`.
2. **Import the three bundles.** Home tab → **Import 3D** (or File → Import 3D). Pick
   `assets/bundles/Lanternfall_Creatures.glb`. In the import window:
   - leave **Anchored** off, set **Scale unit** to **Stud** if offered (the game resizes everything anyway),
   - leave "Add model to Workspace" on, click **Import**.
   Repeat for `Lanternfall_Characters.glb` and `Lanternfall_Props.glb`.
3. **Move them into Assets.** The three imported models appear in Workspace. Drag each into `ReplicatedStorage.Assets`.
   Inside you should see models named like `Creature_Horse`, `Outfit_RedPike`, `Tree_Oak`.
   (If a bundle comes in flattened, with no `Creature_...` sub-models, import those models from `assets/models/` one by one instead.)
4. **Lighting (one click, big difference).** Select **Lighting** and in Properties set **LightingStyle** to **Realistic**
   and tick **PrioritizeLightingQuality**. (Older Studio versions call this **Technology = Future**.)
5. **Play.** The Output shows `[WorldBuilder] greybox world built`; trees, houses, rocks, walls, enemies, NPCs,
   mounts and your character now use the models. Anything that still looks blocky has no model imported under its name.
6. **Keep the models in Rojo (optional).** Right-click `ReplicatedStorage.Assets` → **Save to File** →
   `assets/Assets.rbxm` in this repo, then in `default.project.json` add under `ReplicatedStorage`:
   `"Assets": { "$path": "assets/Assets.rbxm" }`. Now `rojo build` includes them.

### Optional: upload the animations

All clips, including your swings, already animate on everyone's screen with no upload (each client plays them
from the `Fx` events). Uploading is only needed if you want Roblox's own Animator to play them instead.

1. Drag `assets/animations/Light1.rbxmx` (and Light2-4, Heavy, Finisher, Dodge, Block, Grab, BowDraw) into Studio.
   Each appears as a KeyframeSequence in Workspace.
2. Right-click one → **Save to Roblox** → publish. Copy the asset id it shows.
3. Paste it into `src/shared/Config/Animations.luau`, e.g. `Light1 = "rbxassetid://1234567890"`.

## Tuning

- `Config/Visuals.luau`: `PlayerOutfit = ""` keeps players' own avatars. `UseTerrain = false` brings back flat plates.
  `PropScale` makes a model bigger or smaller than its placeholder. `Enemies`/`Mounts`/`Npcs` choose models.
- Using your own model (e.g. from the Creator Store): name it the same as the key (say `Creature_Horse`) and put it in
  `Assets`. Without manifest data it's scaled as a whole and welded on, so legs won't animate; everything else works.
- A creature facing backwards after import means the importer flipped the axis: tell Claude and it'll add a fix.

## How it fits together

- Placeholders stay: they still collide, carry the `Climbable` tags, hitboxes and prompts. They're only made invisible.
- Creatures are split into Body, Head, four legs, Tail and Wings, joined with Motor6Ds at the joints in the manifest;
  each client swings them from the creature's speed (and rears or lunges when it attacks).
- Outfits are armour/clothing pieces welded to the 15 R15 limbs, so all R15 animations drive them.
- Mount models are sized so the saddle sits under the rider's hips and the hooves touch the ground.
- Rocky masses (the cliff, Frostspine mountains, ridge, den) become terrain rock inside their invisible collider,
  1.5 studs in from the edge, so climbing raycasts still reach the tagged part.
