# Blox Adventures — Lanternfall

An original open-world action RPG for Roblox, built with Rojo. See [docs/PLAN.md](docs/PLAN.md).

**Getting it running and launched:** follow [docs/SETUP_GUIDE.md](docs/SETUP_GUIDE.md), a click-by-click list of
everything left to do in Studio and on create.roblox.com.

## 3D models, terrain and animation
The greybox is replaced by 52 smooth 3D models (creatures, mounts, armour, buildings, trees), Roblox Terrain and
keyframed attack/riding animations. Import the three files in `assets/bundles/` once in Studio: see
[docs/MODELS.md](docs/MODELS.md). Without them the game still runs on the greybox.

## Sound, effects and animation
64 original sounds (combat, mounts, traversal, weather, region ambience, music beds, UI) are generated from code
into one file, `assets/audio/Lanternfall_Audio.ogg`. It's uploaded and its id is set in `Config/Audio.luau`
(see [docs/AUDIO.md](docs/AUDIO.md) if you ever rebuild the sounds).
Visual effects, region weather and 53 full-body animation clips work with no upload at all.

## Store page
Icon (512x512) and three 1920x1080 thumbnails are in `assets/marketing/`, rendered in Blender from the game's own
models by `tools/marketing/render_marketing.py` (then `add_titles.py` adds the text). Name, description and
maturity answers: [docs/STORE_PAGE.md](docs/STORE_PAGE.md).
