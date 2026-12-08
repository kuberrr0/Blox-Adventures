"""Render Lanternfall's Roblox game icon and thumbnails from the game's own Blender models.

  pip install bpy pillow
  python3 tools/marketing/render_marketing.py            # all shots
  python3 tools/marketing/render_marketing.py icon       # one shot (icon, hollowmere, boss, rift)
  python3 tools/marketing/add_titles.py                  # adds the title text -> assets/marketing/*.png

Raw renders go to assets/marketing/raw/. Uses Cycles on the CPU (a few minutes per shot).
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
MODELS = os.path.join(ROOT, "assets", "models")
RAW = os.path.join(ROOT, "assets", "marketing", "raw")


# ---------------------------------------------------------------- helpers
def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.lights, bpy.data.cameras, bpy.data.worlds):
        for d in list(coll):
            if d.users == 0:
                coll.remove(d)


def hexcol(h, a=1.0):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x ** 2.2 for x in c] + [a]


def load(name, loc=(0, 0, 0), yaw=0.0, scale=1.0, glow=1.0):
    """Import assets/models/<name>.glb, place it, return its mesh objects. Models face +Y, Z up."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, name + ".glb"))
    objs = [o for o in bpy.data.objects if o not in before]
    m = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(scale, 4)
    for o in objs:
        if o.parent is None:
            o.matrix_world = m @ o.matrix_world
        if o.type == "MESH":
            tune_materials(o, glow)
    bpy.context.view_layer.update()
    return [o for o in objs if o.type == "MESH"]


def tune_materials(o, glow):
    for slot in o.material_slots:
        mat = slot.material
        if not mat or not mat.use_nodes:
            continue
        bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if not bsdf:
            continue
        name = o.name
        if "Neon" in name or "Glow" in name:
            col = bsdf.inputs["Base Color"].default_value
            bsdf.inputs["Emission Color"].default_value = col
            bsdf.inputs["Emission Strength"].default_value = 6.0 * glow
        elif "Metal" in name or "DiamondPlate" in name:
            bsdf.inputs["Metallic"].default_value = 0.75
            bsdf.inputs["Roughness"].default_value = 0.35
        elif "Glass" in name:
            bsdf.inputs["Roughness"].default_value = 0.1
        else:
            bsdf.inputs["Roughness"].default_value = max(bsdf.inputs["Roughness"].default_value, 0.7)


def rotate_about(objs, pivot, axis, deg):
    m = Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-pivot)
    for o in objs:
        o.matrix_world = m @ o.matrix_world


def character(outfit, loc, yaw=0.0, scale=1.0, sword=None, sword_raise=0.0, left_raise=0.0, stride=0.0, glow=1.0):
    """An outfit model (R15 armour pieces), optionally posed: right arm raised forward by sword_raise degrees,
    holding a weapon. Built at the origin, then moved."""
    parts = load(outfit, glow=glow)
    by = lambda *keys: [o for o in parts if o.name.startswith(keys)]
    held = []
    if sword:
        held = load(sword)
        # grip at the fist, blade pointing forward out of the fist
        for o in held:
            o.matrix_world = Matrix.Translation(Vector((1.45, 0.05, -0.72))) @ Matrix.Rotation(math.radians(-80), 4, "X") @ Matrix.Scale(0.85, 4) @ o.matrix_world
    right = by("RightUpperArm", "RightLowerArm", "RightHand") + held
    if sword_raise:
        rotate_about(right, Vector((1.45, 0, 1.3)), "X", sword_raise)
        rotate_about(right, Vector((1.45, 0, 1.3)), "Y", 12)
    if left_raise:
        rotate_about(by("LeftUpperArm", "LeftLowerArm", "LeftHand"), Vector((-1.45, 0, 1.3)), "X", left_raise)
        rotate_about(by("LeftUpperArm", "LeftLowerArm", "LeftHand"), Vector((-1.45, 0, 1.3)), "Y", -15)
    if stride:
        rotate_about(by("LeftUpperLeg", "LeftLowerLeg", "LeftFoot"), Vector((-0.45, 0, -0.6)), "X", stride)
        rotate_about(by("RightUpperLeg", "RightLowerLeg", "RightFoot"), Vector((0.45, 0, -0.6)), "X", -stride * 0.7)
    allp = parts + held
    # stand on the ground: feet are ~3.04 below the model origin
    m = Matrix.Translation(Vector(loc) + Vector((0, 0, 3.04 * scale))) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(scale, 4)
    for o in allp:
        if o.parent is None:
            o.matrix_world = m @ o.matrix_world
    return allp


def material(name, color, rough=0.9, emit=None, emit_strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = mat.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hexcol(color)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = hexcol(emit)
        b.inputs["Emission Strength"].default_value = emit_strength
    return mat


def ground(color, size=600, bump=2.5, color2=None, seed=0, emissive_cracks=None):
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=220, y_subdivisions=220, size=size)
    g = bpy.context.object
    g.name = "Ground"
    tex = bpy.data.textures.new("GroundNoise", "CLOUDS")
    tex.noise_scale = 18
    d = g.modifiers.new("Displace", "DISPLACE")
    d.texture = tex
    d.strength = bump
    g.modifiers.new("Smooth", "SUBSURF").levels = 1
    bpy.ops.object.shade_smooth()
    mat = bpy.data.materials.new("GroundMat")
    mat.use_nodes = True
    nt = mat.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.95
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 0.08
    noise.inputs["Detail"].default_value = 8
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = hexcol(color)
    ramp.color_ramp.elements[1].color = hexcol(color2 or color)
    coord = nt.nodes.new("ShaderNodeTexCoord")
    nt.links.new(coord.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])
    if emissive_cracks:
        vor = nt.nodes.new("ShaderNodeTexVoronoi")
        vor.feature = "DISTANCE_TO_EDGE"
        vor.inputs["Scale"].default_value = 0.12
        nt.links.new(coord.outputs["Object"], vor.inputs["Vector"])
        cr = nt.nodes.new("ShaderNodeValToRGB")
        cr.color_ramp.elements[0].position = 0.0
        cr.color_ramp.elements[0].color = (1, 1, 1, 1)
        cr.color_ramp.elements[1].position = 0.035
        cr.color_ramp.elements[1].color = (0, 0, 0, 1)
        mul = nt.nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = 4.0
        nt.links.new(vor.outputs["Distance"], cr.inputs["Fac"])
        nt.links.new(cr.outputs["Color"], mul.inputs[0])
        b.inputs["Emission Color"].default_value = hexcol(emissive_cracks)
        nt.links.new(mul.outputs[0], b.inputs["Emission Strength"])
    g.data.materials.append(mat)
    return g


def sky(top, horizon, bottom=None, strength=1.0):
    w = bpy.data.worlds.new("Sky")
    bpy.context.scene.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    bg.inputs["Strength"].default_value = strength
    coord = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.5
    ramp.color_ramp.elements[0].color = hexcol(horizon)
    ramp.color_ramp.elements[1].position = 0.8
    ramp.color_ramp.elements[1].color = hexcol(top)
    if bottom:
        e = ramp.color_ramp.elements.new(0.42)
        e.color = hexcol(bottom)
    mr = nt.nodes.new("ShaderNodeMapRange")  # z in [-1,1] -> [0,1]
    mr.inputs["From Min"].default_value = -1
    nt.links.new(coord.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])


def sun(rot_deg, color, energy, angle=2.0):
    bpy.ops.object.light_add(type="SUN", rotation=[math.radians(a) for a in rot_deg])
    l = bpy.context.object.data
    l.color = hexcol(color)[:3]
    l.energy = energy
    l.angle = math.radians(angle)


def point(loc, color, energy, radius=0.5):
    bpy.ops.object.light_add(type="POINT", location=loc)
    l = bpy.context.object.data
    l.color = hexcol(color)[:3]
    l.energy = energy
    l.shadow_soft_size = radius


def camera(loc, target, lens=35):
    bpy.ops.object.camera_add(location=loc)
    cam = bpy.context.object
    d = Vector(target) - Vector(loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    bpy.context.scene.camera = cam
    return cam


def mist(color, density):
    """Thin aerial-perspective haze as a world volume (cheap with few bounces)."""
    w = bpy.context.scene.world
    nt = w.node_tree
    vol = nt.nodes.new("ShaderNodeVolumePrincipled")
    vol.inputs["Color"].default_value = hexcol(color)
    vol.inputs["Density"].default_value = density
    nt.links.new(vol.outputs[0], nt.nodes["World Output"].inputs["Volume"])


def scatter(names, n, center, rmin, rmax, seed, scale=(0.8, 1.3), avoid=None, zfn=None):
    rng = random.Random(seed)
    for _ in range(n):
        for _try in range(20):
            a = rng.uniform(0, math.tau)
            r = rng.uniform(rmin, rmax)
            p = Vector((center[0] + math.cos(a) * r, center[1] + math.sin(a) * r, 0))
            if not avoid or all((p.xy - Vector(c).xy).length > rad for c, rad in avoid):
                break
        load(rng.choice(names), (p.x, p.y, -0.6), rng.uniform(0, 360), rng.uniform(*scale))


def render(name, w, h, samples=96):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 6
    s.cycles.volume_bounces = 0
    s.cycles.volume_step_rate = 4
    s.render.resolution_x = w
    s.render.resolution_y = h
    s.render.resolution_percentage = 100
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Medium High Contrast"
    s.render.image_settings.file_format = "PNG"
    os.makedirs(RAW, exist_ok=True)
    s.render.filepath = os.path.join(RAW, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("rendered", s.render.filepath)


# ---------------------------------------------------------------- shots
def shot_hollowmere():
    """Golden hour in Hollowmere: Rook with sword raised beside a saddled horse, Millbrook behind."""
    clear()
    sky("4A78B8", "F2B66E", strength=1.0)
    sun((62, 0, 205), "FFC98A", 4.5)
    ground("4E7A2E", color2="6E8A3A", bump=3.0)
    # mist("E8C9A0", 0.0025)
    character("Outfit_Hero", (0, 0, 0), yaw=-160, sword="Weapon_Sword", sword_raise=108, left_raise=25, stride=14)
    load("Creature_Horse", (6.5, 4, 0), yaw=-125)
    load("House", (-30, 48, -0.5), yaw=200)
    load("House", (8, 66, -0.5), yaw=165, scale=1.1)
    load("Watchtower", (40, 70, -0.5), yaw=10)
    load("LanternPost", (-5, 8, -0.3), yaw=30)
    load("LanternPost", (-14, 30, -0.3), yaw=30)
    load("Wagon", (-14, 18, -0.3), yaw=70)
    load("Palisade", (-40, 95, -0.4), yaw=5)
    load("Palisade", (-24, 97, -0.4), yaw=-5)
    for i, (x, y) in enumerate([(-45, 40), (30, 30), (-60, 90), (60, 110), (-20, 120), (90, 60), (-90, 60)]):
        load("Tree_Oak" if i % 2 else "Tree_Oak2", (x, y, -0.8), yaw=i * 47, scale=1.0 + 0.1 * (i % 3))
    for i, (x, y) in enumerate([(-200, 330), (-60, 380), (120, 360), (260, 320)]):
        load("Rock", (x, y, -10), yaw=i * 70, scale=14 + i * 2)
    scatter(["HerbBush", "Rock_Moss", "Rock2"], 22, (0, 30), 12, 70, 3, scale=(0.6, 1.1), avoid=[((0, 0), 10), ((-28, 55), 18), ((14, 78), 18)])
    point((-5, 8.8, 9.2), "FFB050", 120)
    camera((9.5, -13.5, 4.8), (0.5, 7, 5.6), lens=28)
    render("thumb_hollowmere", 1920, 1080)


def shot_boss():
    """The Thornback Stag boss towering over Rook in dead Stagwood, Emberglass glowing in the antlers' shadow."""
    clear()
    sky("1A1220", "C4502A", bottom="2A1A18", strength=0.9)
    sun((65, 0, 200), "FF9A60", 4.5)
    sun((40, 0, -30), "6A80C0", 0.6)
    ground("3A3426", color2="4E4230", bump=2.0)
    # mist("B05A3A", 0.006)
    load("Creature_Stag", (-2, 26, 0), yaw=200, scale=3.3)
    character("Outfit_Hero", (6, 2, 0), yaw=15, sword="Weapon_Greatsword", sword_raise=100, left_raise=60, stride=22)
    for i, (x, y) in enumerate([(-22, 30), (24, 38), (-36, 60), (40, 70), (-10, 75), (55, 25), (-55, 20)]):
        load("Tree_Dead", (x, y, -0.6), yaw=i * 61, scale=1.2 + 0.15 * (i % 3))
    for i, (x, y) in enumerate([(-8, 12), (12, 10), (-16, 4)]):
        load("Crystal_Emberglass", (x, y, -0.2), yaw=i * 50, scale=1.6, glow=1.4)
        point((x, y, 3), "FF8C28", 300)
    scatter(["Rock", "Rock2", "Rock_Moss"], 16, (0, 40), 18, 70, 7, scale=(0.3, 0.7), avoid=[((-2, 26), 16), ((6, 2), 8)])
    load("Wagon_Burnt", (-14, 18, -0.3), yaw=40)
    point((0, 8, 14), "FFB080", 4000, radius=4)
    point((-12, 4, 6), "FF8040", 1500, radius=3)
    camera((-3, -12, 2.4), (0, 20, 12), lens=22)
    render("thumb_boss", 1920, 1080)


def shot_rift():
    """The Rift: a wyvern overhead, Warlord Sable Varr waiting among basalt spires and Emberglass."""
    clear()
    sky("2A1018", "C04A26", bottom="2A1210", strength=1.2)
    sun((55, 0, 200), "FF7A4A", 4.0)
    sun((60, 0, -40), "6070B0", 0.4)
    ground("1E1614", color2="2E201A", bump=4.0, emissive_cracks="FF5A1A")
    # mist("6A2A1A", 0.007)
    character("Outfit_Varr", (0, 30, 0), yaw=180, scale=1.5, sword="Weapon_Greatsword", sword_raise=40, glow=2.5)
    character("Outfit_Hero", (-11, 6, 0), yaw=-20, sword="Weapon_Sword", sword_raise=70, left_raise=40, stride=18)
    load("Creature_Wyvern", (12, 34, 17), yaw=-130, scale=1.3)
    for i, (x, y, s) in enumerate([(-34, 70, 1.4), (34, 76, 1.8), (-60, 110, 2.4), (70, 120, 2.6), (-10, 140, 2.2), (110, 80, 2.0), (-100, 70, 1.8)]):
        load("Spire", (x, y, -1), yaw=i * 53, scale=s)
    for i, (x, y) in enumerate([(-12, 20), (10, 24), (-20, 38), (16, 40), (4, 12)]):
        load("Crystal_Emberglass", (x, y, -0.2), yaw=i * 70, scale=2.0, glow=1.6)
        point((x, y, 3), "FF7A20", 250)
    scatter(["Rock", "Rock2"], 14, (0, 40), 12, 80, 11, scale=(0.4, 1.2), avoid=[((0, 30), 10), ((-4, 2), 6)])
    point((0, 24, 8), "FF9050", 2500, radius=3)
    point((10, 22, 24), "FFB070", 3000, radius=4)
    point((0, 22, 6), "FF6030", 1200, radius=2)
    camera((-9, -14, 3.5), (3, 22, 11), lens=24)
    render("thumb_rift", 1920, 1080)


def shot_icon():
    """512x512 icon: Rook, sword raised, lit by a big Emberglass crystal against a night-blue sky."""
    clear()
    sky("0E1830", "2A3A68", strength=0.7)
    sun((50, 0, 220), "8AA0E0", 1.2)
    ground("2A3A24", bump=0.6)
    character("Outfit_Hero", (0, 0, 0), yaw=-150, sword="Weapon_Sword", sword_raise=112, left_raise=20, stride=10)
    load("Crystal_Emberglass", (-4.6, 4.5, -0.1), yaw=30, scale=2.0, glow=0.25)
    load("Crystal_Emberglass", (4.2, 5.5, -0.1), yaw=200, scale=1.3, glow=0.25)
    point((-2.4, -1.5, 3.8), "FF8C28", 900, radius=1.0)
    point((-1.5, 4, 9), "7AA0FF", 900, radius=1.5)  # cool rim light from behind
    load("Tree_Pine", (6, 14, -0.5), yaw=10, scale=0.9)
    load("Tree_Pine", (-9, 16, -0.5), yaw=60, scale=1.1)
    point((0.5, -5, 6), "FFE0C0", 120, radius=2.5)
    camera((0.6, -10.5, 3.4), (0.1, 0, 5.4), lens=48)
    render("icon", 512, 512, samples=160)


SHOTS = {"icon": shot_icon, "hollowmere": shot_hollowmere, "boss": shot_boss, "rift": shot_rift}

if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if a in SHOTS] or list(SHOTS)
    for a in args:
        SHOTS[a]()
