"""Pack the per-asset GLBs into three bundles (creatures, characters, props) so Studio needs only three imports.
Each asset becomes a child Model named after its key inside the bundle.
  python3 tools/blender/bundle.py
"""
import glob
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)
import bpy  # noqa: E402
import lib  # noqa: E402

MODELS = os.path.join(ROOT, "assets", "models")
GROUPS = {
    "Lanternfall_Creatures": lambda k: k.startswith("Creature_"),
    "Lanternfall_Characters": lambda k: k.startswith("Outfit_") or k.startswith("Weapon_"),
    "Lanternfall_Props": lambda k: not (k.startswith("Creature_") or k.startswith("Outfit_") or k.startswith("Weapon_")),
}


def main():
    keys = sorted(os.path.basename(p)[:-4] for p in glob.glob(os.path.join(MODELS, "*.glb")) if not os.path.basename(p).startswith("Lanternfall_"))
    os.makedirs(os.path.join(ROOT, "assets", "bundles"), exist_ok=True)
    for bundle, match in GROUPS.items():
        lib.reset()
        sel = []
        for i, key in enumerate(k for k in keys if match(k)):
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, key + ".glb"))
            new = [o for o in bpy.data.objects if o not in before]
            parent = bpy.data.objects.new(key, None)
            bpy.context.scene.collection.objects.link(parent)
            for o in new:
                if o.parent is None:
                    o.parent = parent
            parent.location = ((i % 6) * 40, (i // 6) * 40, 0)
            sel += new + [parent]
        bpy.ops.object.select_all(action="DESELECT")
        for o in sel:
            o.select_set(True)
        out = os.path.join(ROOT, "assets", "bundles", bundle + ".glb")
        bpy.ops.export_scene.gltf(filepath=out, use_selection=True, export_format="GLB", export_yup=True)
        print(bundle, len([k for k in keys if match(k)]), "assets ->", os.path.relpath(out, ROOT))


if __name__ == "__main__":
    main()
