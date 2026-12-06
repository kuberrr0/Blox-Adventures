"""Build every Lanternfall mesh and its layout manifest.

  pip install bpy           # Blender as a Python module (4.x/5.x)
  python3 tools/blender/build_assets.py            # all assets
  python3 tools/blender/build_assets.py Creature_Horse Tree_Oak   # some

Writes assets/models/<Key>.glb (import these with Studio's 3D Importer) and
src/shared/Config/AssetManifest.luau (part layout the game uses to fit each model to its rig/placeholder).
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
import lib  # noqa: E402
import creatures  # noqa: E402
import outfits  # noqa: E402
import props  # noqa: E402

OUT = os.path.join(ROOT, "assets", "models")
PREVIEW = os.path.join(ROOT, "assets", "previews")
MANIFEST = os.path.join(ROOT, "src", "shared", "Config", "AssetManifest.luau")
MANIFEST_JSON = os.path.join(HERE, "manifest.json")
CREATURE_SCALE = 3.0  # creatures are modelled in metres; 1 m ~ 3 studs

CREATURES = {
    "Creature_Horse": lambda: creatures.horse(saddle=True),
    "Creature_WildHorse": lambda: creatures.horse(saddle=False, col="5A3A22"),
    "Creature_Stag": creatures.stag,
    "Creature_Wolf": creatures.wolf,
    "Creature_Boar": lambda: creatures.boar(False),
    "Creature_WarBoar": lambda: creatures.boar(True),
    "Creature_Bear": lambda: creatures.bear(),
    "Creature_IceBear": lambda: creatures.bear("DCEBFA", "9AB8D8", ice=True),
    "Creature_Wyvern": creatures.wyvern,
}


def scale_all(objs, k):
    for o in objs:
        o.data.transform(__import__("mathutils").Matrix.Scale(k, 4))


def base_name(o):
    return o.name.split("__")[0]


def rb(v):
    return [round(x, 4) for x in lib.to_rbx(v)]


def manifest_parts(objs, origin):
    parts = {}
    for o in objs:
        lo, hi = lib.bounds([o])
        c = (lo + hi) / 2 - origin
        parts[o.name] = {"C": rb(c), "S": [round(x, 4) for x in lib.size_rbx(hi - lo)]}
    return parts


def build_creature(key):
    objs, segs, seat = CREATURES[key]()
    scale_all(objs, CREATURE_SCALE)
    lo, hi = lib.bounds(objs)
    origin = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))  # bottom centre
    m = {"Kind": "Creature", "Size": list(lib.size_rbx(hi - lo)), "Parts": manifest_parts(objs, origin), "Segs": {}}
    for name, (kind, pivot) in segs.items():
        m["Segs"][name] = {"Kind": kind, "Pivot": rb(pivot * CREATURE_SCALE - origin)}
    if seat is not None:
        m["Seat"] = rb(seat * CREATURE_SCALE - origin)
    return objs, m


def build_outfit(key):
    objs = outfits.OUTFITS[key]()
    m = {"Kind": "Outfit", "KeepHead": key in outfits.KEEP_HEAD, "Parts": {}}
    for o in objs:
        limb = base_name(o).split("_")[0]
        (cx, cy, cz), (sx, sy, sz) = outfits.LIMBS[limb]
        lo, hi = lib.bounds([o])
        c = lib.to_rbx((lo + hi) / 2)
        s = lib.size_rbx(hi - lo)
        m["Parts"][o.name] = {"Limb": limb,
                              "Offset": [round((c[0] - cx) / sx, 4), round((c[1] - cy) / sy, 4), round((c[2] - cz) / sz, 4)],
                              "Ratio": [round(s[0] / sx, 4), round(s[1] / sy, 4), round(s[2] / sz, 4)]}
    return objs, m


def build_prop(key, fn, kind="Prop"):
    objs = fn()
    lo, hi = lib.bounds(objs)
    origin = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    return objs, {"Kind": kind, "Size": list(lib.size_rbx(hi - lo)), "Parts": manifest_parts(objs, origin)}


def all_builders():
    b = {}
    for k in CREATURES:
        b[k] = lambda k=k: build_creature(k)
    for k in outfits.OUTFITS:
        b[k] = lambda k=k: build_outfit(k)
    for k, fn in props.PROPS.items():
        b[k] = lambda k=k, fn=fn: build_prop(k, fn)
    for k, fn in outfits.weapons().items():
        b[k] = lambda k=k, fn=fn: build_prop(k, fn, "Weapon")
    return b


def lua(v, ind=""):
    if isinstance(v, dict):
        inner = ind + "\t"
        items = []
        for k in sorted(v):
            key = k if k.isidentifier() else '["%s"]' % k
            items.append(f"{inner}{key} = {lua(v[k], inner)},")
        return "{\n" + "\n".join(items) + "\n" + ind + "}"
    if isinstance(v, list) and len(v) == 3 and all(isinstance(x, (int, float)) for x in v):
        return "Vector3.new(%s, %s, %s)" % tuple(round(x, 4) for x in v)
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, str):
        return '"%s"' % v
    return repr(v)


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PREVIEW, exist_ok=True)
    builders = all_builders()
    wanted = sys.argv[1:] or list(builders)
    manifest = {}
    if os.path.exists(MANIFEST_JSON):
        manifest = json.load(open(MANIFEST_JSON))
    report = []
    for key in wanted:
        lib.reset()
        objs, m = builders[key]()
        tris = [lib.tri_count(o) for o in objs]
        m["Tris"] = sum(tris)
        manifest[key] = m
        lib.export_glb(os.path.join(OUT, key + ".glb"), objs)
        if os.environ.get("PREVIEW"):
            ang = 160 if m["Kind"] == "Outfit" else 35
            lib.render_preview(os.path.join(PREVIEW, key + ".png"), objs, angle=ang, elev=15, res=320, samples=8)
        report.append(f"{key}: {len(objs)} parts, {sum(tris)} tris (max {max(tris)} per part)")
    json.dump(manifest, open(MANIFEST_JSON, "w"), indent=1, sort_keys=True)
    with open(MANIFEST, "w") as f:
        f.write("--!nonstrict\n-- GENERATED by tools/blender/build_assets.py. Do not edit by hand.\n")
        f.write("-- Layout of each model in assets/models: part centres/sizes (studs, relative to the model's bottom centre),\n")
        f.write("-- creature joint pivots, and outfit pieces relative to their R15 limb.\n")
        f.write("return " + lua(manifest) + "\n")
    print("\n".join(report))


if __name__ == "__main__":
    main()
