# Lanternfall: Implementation Plan

> **Status (2026-12-06):** Phases 0–7 are implemented in code on this branch. They are untested in Studio; see [STUDIO.md](STUDIO.md) for the test checklist.

An original open-world action RPG for Roblox, built with Rojo.

## 1. Inspiration and the line we don't cross

This game is **inspired by the genre** of Pearl Abyss's *Crimson Desert* (open-world action RPG, mercenary hero, combo combat, grappling traversal, mounts, a camp that grows). It is **not a recreation** of it. We do not use its name, characters (Kliff, Myurdin, etc.), factions (Greymanes, Black Bears), story, place names (Pywel, Hernand, ...), map, art, UI or music. Everything below is original. This also keeps the game safe under Roblox's IP rules.

### Genre features we borrow (mechanics only)
| Crimson Desert-style mechanic | Our original version |
|---|---|
| Mercenary leader rebuilding a scattered band | Rook Halden reassembling the **Lantern Company** |
| Combo combat, timed dodge/parry, grabs | Light/heavy combo chains, perfect dodge, parry, shove/throw |
| Skill points from artifacts, no XP levels | **Emberglass** shards found in the world unlock skill-tree nodes |
| Grapple hook, glide, climb | **Chainhook** grapple, **Ashcloak** glider, ledge climb |
| Mounts with their own attacks | Horse first, then a war-boar and a late-game wyvern |
| Camp you build and send members on jobs | **Lantern Camp**: build stations, recruit, send squads on timed jobs |
| Food-based healing, gathering, cooking | Gather, cook rations at camp, eat to heal and buff |
| Bosses that unlock abilities | Each region boss grants a traversal or combat ability |

## 2. Original setting

- **World:** *The Cinder Marches*, a frontier of kingdoms split apart by the **Rift**, a glowing scar in the earth that leaks embers and twisted beasts.
- **Protagonist:** **Rook Halden**, captain of the Lantern Company, a sell-sword band that "carries light into dark places."
- **Premise:** The Company is ambushed and scattered by the **Red Pike**, a warband led by **Warlord Sable Varr**, who is mining Emberglass from the Rift to forge an unstoppable army. Rook must find the survivors, rebuild camp, gain power from Emberglass, and stop Varr before the Rift widens.
- **Regions (one per milestone tier, each a small Roblox-friendly zone):**
  1. **Hollowmere** — green farmland and woods, the starter region and camp site.
  2. **Frostspine** — snowy peaks, glider and climbing focus.
  3. **Saltreach** — a ruined coastal city with Red Pike forts.
  4. **The Rift** — ember-lit badlands, final region.

## 3. Technical foundation

- **Tooling:** Rojo (sync code from repo), Roblox Studio for maps and models. Optional: Wally for packages, Selene + StyLua for lint/format.
- **Layout:**
  ```
  default.project.json
  src/
    server/        -- ServerScriptService: services (Combat, Data, Camp, Mounts...)
    client/        -- StarterPlayerScripts: controllers (Input, Camera, HUD, Traversal...)
    shared/        -- ReplicatedStorage: config, types, util, Remotes
  assets/          -- .rbxm models exported from Studio (optional)
  docs/
  ```
- **Architecture:** a light service/controller pattern (one ModuleScript per system, started by a single bootstrap Script/LocalScript). Server is authoritative for damage, loot and saves; client handles input, animation, camera and VFX.
- **Data:** ProfileStore-style DataStore wrapper with session locking (skills, inventory, camp state, quests).
- **Multiplayer:** the game is designed solo-first but each server holds up to ~8 players who can co-op in the same world. Camp is per-player.
- **Map:** regions are built in Studio (terrain + parts) and kept in a place file; code never depends on exact positions, only on tagged parts (CollectionService tags like `GrapplePoint`, `Enemy_Spawn`, `Gather_Ore`).

## 4. Milestones

Each milestone is small enough to ship as one PR and test in Studio via `rojo serve`. ✅ = acceptance test.

### Phase 0 — Foundation
- **M0.1 Project scaffold:** `default.project.json`, folder layout, bootstrap scripts, Remotes module, config module. ✅ `rojo serve` syncs and prints "server/client started".
- **M0.2 Data saving:** player profile (inventory, emberglass, skills, camp) with load/save and session lock. ✅ Values persist across rejoin.
- **M0.3 Test map:** a greybox Hollowmere slice with tagged spawn points, enemies and grapple points.

### Phase 1 — Core combat (the heart of the game)
- **M1.1 Third-person controller:** over-the-shoulder camera, sprint, dodge roll with i-frames, stamina bar.
- **M1.2 Melee combos:** sword light combo (3 hits), heavy attack, hitboxes via server-validated shapecasts, damage numbers.
- **M1.3 Defense:** block, timed parry (stagger the enemy), perfect dodge (brief slow-mo).
- **M1.4 Enemy AI:** state machine (idle, patrol, chase, attack, stagger, dead) for a Red Pike grunt and a wolf. Telegraphed attacks.
- **M1.5 Grab and throw:** grab a staggered human enemy, throw or slam. Not allowed on large beasts.
- **M1.6 Lock-on and finishers:** target lock, a fast finisher on low-health enemies (kept short; reviews called long executions tedious).

### Phase 2 — Traversal
- **M2.1 Climb and vault:** ledge grab, mantle, wall climb with stamina drain.
- **M2.2 Chainhook:** grapple to `GrapplePoint` tags, and yank light enemies toward you.
- **M2.3 Ashcloak glider:** deploy midair, stamina-limited.
- **M2.4 Fast travel:** **Lantern Posts** you light to unlock, travel between lit posts. Available from the start (a common complaint was gating fast travel too late).

### Phase 3 — Progression and items
- **M3.1 Inventory and equipment:** weapons (sword, greatsword, spear, bow), armor slots, fixed stats per item (no random rolls).
- **M3.2 Emberglass and skill tree:** pick up Emberglass, spend on a three-branch tree (Blade, Body, Hook). Respec at camp.
- **M3.3 Gathering:** ore, wood, herbs and hunting via tagged nodes with respawn timers.
- **M3.4 Crafting and cooking:** upgrade gear at forge; cook rations (heal + buff) at camp. Rations stack, and a small base self-heal keeps boss fights from becoming a food grind.
- **M3.5 Clear power signals:** show a recommended gear score on quests and bosses (reviews noted it was hard to know when you were ready).

### Phase 4 — Mounts
- **M4.1 Horse:** summon with a whistle, ride, gallop with stamina, mounted sword swings.
- **M4.2 Taming:** wild horses in Hollowmere, simple timing minigame.
- **M4.3 War-boar:** charge attack that knocks enemies down (unlocked later).

### Phase 5 — Lantern Camp
- **M5.1 Camp plot:** a buildable area with stations (forge, cookfire, training dummy, command table).
- **M5.2 Recruits:** rescued Company members appear at camp, each with a role.
- **M5.3 Jobs:** send recruits on timed jobs (real-time minutes) for coins and materials, or to weaken a Red Pike fort before you assault it.

### Phase 6 — World, quests and bosses (Hollowmere vertical slice)
- **M6.1 Quest system:** data-driven quests (talk, kill, gather, reach), quest log and tracker.
- **M6.2 Main story chapter 1:** ambush intro, find three survivors, set up camp.
- **M6.3 Fort assault:** a Red Pike fort with a captain mini-boss.
- **M6.4 Boss: the Thornback Stag** — charge and sweep patterns, breakable antlers. Reward: Chainhook upgrade.
- **M6.5 Day/night cycle:** darker nights, stronger enemies, a lantern you can hold.
- **M6.6 Side activities:** arm-wrestling minigame and a fishing spot.

**End of Phase 6 = playable vertical slice. Good point to publish a test version.**

### Phase 7 — Expansion (after the slice is fun)
- Frostspine region + boss (rewards glider upgrade), Saltreach + boss, the Rift + Sable Varr final fight.
- Wyvern mount (unlocked by a boss), flight.
- Bounties and reputation for crimes in towns.
- Co-op polish: shared quests, party UI.

## 5. Scope notes for Roblox
- Keep regions compact and use StreamingEnabled; each region is its own zone rather than one huge seamless map.
- Animations: start with Roblox's built-in/marketplace-free placeholder animations, then replace with custom ones made in the Animation Editor (must be owned by the game owner to play).
- Art: low-poly stylized look; all models, sounds and music must be original or properly licensed from the Creator Store.
- Performance: hit detection server-side with client prediction for feel; VFX client-only.

## 6. What the user does vs. what Claude does
- **Claude:** writes all Luau code, project config and data files in this repo, one milestone per PR.
- **KV:** runs `rojo serve` + Studio to play-test each PR, builds/greyboxes maps in Studio (Claude can provide layouts and tag lists), and imports animations/models that must be owned by their account.
