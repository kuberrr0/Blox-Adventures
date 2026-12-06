"""World props: trees, rocks, buildings, camp gear. Sizes roughly match the greybox they replace;
the game fits each one to its placeholder's footprint/height anyway."""
import math
import random
from mathutils import Vector
from lib import chain, skin, finish, displace, sphere, cyl, box, join, bake, apply_transform


def _tree_branches(rnd, base, height, spread, levels=2):
    """Trunk + branch skeleton for the skin modifier."""
    pts, edges, radii = [base, (base[0], base[1], height * 0.45)], [(0, 1)], [height * 0.06, height * 0.05]
    tips = []

    def grow(i0, dirv, length, r, lvl):
        p0 = Vector(pts[i0])
        p1 = p0 + dirv.normalized() * length
        pts.append(tuple(p1))
        i1 = len(pts) - 1
        edges.append((i0, i1))
        radii.append(r)
        if lvl == 0:
            tips.append(p1)
            return
        for k in range(2 + (lvl > 1)):
            a = rnd.uniform(0, 2 * math.pi)
            d = dirv.normalized() + Vector((math.cos(a) * spread, math.sin(a) * spread, rnd.uniform(0.1, 0.5)))
            grow(i1, d, length * rnd.uniform(0.55, 0.75), r * 0.6, lvl - 1)
    for k in range(3):
        a = k * 2.1 + rnd.uniform(-0.3, 0.3)
        grow(1, Vector((math.cos(a) * 0.6, math.sin(a) * 0.6, 1.0)), height * 0.3, height * 0.035, levels)
    return pts, edges, radii, tips


def tree_oak(seed=1):
    rnd = random.Random(seed)
    h = 18
    pts, edges, radii, tips = _tree_branches(rnd, (0, 0, 0), h, 0.9)
    radii[0] = 1.3
    trunk = skin("Trunk", pts, edges, radii, 2)
    displace(trunk, 0.15, 1.2, seed)
    trunk = finish(trunk, "Trunk", "Wood", "5A4030")
    blobs = []
    for t in tips:
        s = sphere("lf", rnd.uniform(3.6, 4.8), tuple(t + Vector((0, 0, 1.2))), scale=(1, 1, 0.75), subdiv=3)
        displace(s, 1.1, 1.8, rnd.randint(0, 99), 4)
        blobs.append(s)
    crown = sphere("cr", 7.5, (0, 0, h * 0.95), scale=(1, 1, 0.6), subdiv=3)
    displace(crown, 1.4, 2.2, seed + 3, 4)
    blobs.append(crown)
    leaves = finish(join(blobs, "lv"), "Leaves", "Grass", "4A6E2E", decimate_to=7000)
    trunk = finish(trunk, "Trunk", "Wood", "5A4030", decimate_to=3000)
    return [trunk, leaves]


def tree_pine(seed=2):
    rnd = random.Random(seed)
    h = 24
    trunk = finish(cyl("tr", 0.7, h, (0, 0, h / 2), r2=0.15, verts=16), "Trunk", "Wood", "4A3424")
    tiers = []
    for i in range(6):
        z = 5 + i * 3.1
        r = 6.2 - i * 0.95
        c = cyl("t", r, 4.6, (0, 0, z + 2), r2=0.3, verts=18)
        for v in c.data.vertices:
            if v.co.z < z + 0.5:
                v.co.z -= rnd.uniform(0, 1.0)
                v.co.x *= rnd.uniform(0.85, 1.15)
                v.co.y *= rnd.uniform(0.85, 1.15)
        tiers.append(c)
    needles = join(tiers, "nd")
    displace(needles, 0.25, 0.8, seed)
    return [trunk, finish(needles, "Needles", "Grass", "2E4A34", decimate_to=12000)]


def tree_dead(seed=3):
    rnd = random.Random(seed)
    pts, edges, radii, tips = _tree_branches(rnd, (0, 0, 0), 16, 1.2, 3)
    radii[0] = 1.0
    t = skin("tr", pts, edges, radii, 2)
    displace(t, 0.12, 1.0, seed)
    return [finish(t, "Trunk", "Wood", "2E2420", decimate_to=5000)]


def rock(seed=4, col="7A7670"):
    rnd = random.Random(seed)
    r = sphere("rk", 3, (0, 0, 2.2), scale=(1.3, 1.0, 0.8), subdiv=4)
    displace(r, 1.0, 2.5, seed, 4)
    displace(r, 0.25, 0.6, seed + 1, 2)
    for v in r.data.vertices:
        if v.co.z < 0.3:
            v.co.z = 0.3 - (0.3 - v.co.z) * 0.3
    return [finish(r, "Rock", "Rock", col, smooth=True, decimate_to=6000)]


def ore_rock(seed=5, vein="B07A50", vein_mat="Metal"):
    objs = rock(seed, "6A6660")
    rnd = random.Random(seed)
    veins = []
    for i in range(7):
        a = rnd.uniform(0, 6.28)
        p = (math.cos(a) * 2.6, math.sin(a) * 2.0, rnd.uniform(1.2, 3.2))
        c = sphere("v", rnd.uniform(0.4, 0.7), p, subdiv=1)
        veins.append(c)
    objs.append(finish(join(veins, "vn"), "Ore", vein_mat, vein, smooth=False))
    return objs


def crystal_cluster(col="FF8C28", mat="Neon", n=7, seed=6):
    rnd = random.Random(seed)
    cs = []
    for i in range(n):
        h = rnd.uniform(1.2, 3.0)
        c = cyl("c", rnd.uniform(0.25, 0.45), h, (0, 0, h / 2), r2=0.02, verts=6)
        c.rotation_euler = (rnd.uniform(-0.5, 0.5), rnd.uniform(-0.5, 0.5), rnd.uniform(0, 3))
        c.location = (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), 0)
        apply_transform(c)
        cs.append(c)
    base = sphere("b", 0.8, (0, 0, 0.1), scale=(1, 1, 0.4), subdiv=2)
    displace(base, 0.2, 0.5, seed)
    return [finish(join(cs, "cr"), "Crystal", mat, col, smooth=False), finish(base, "Base", "Rock", "4A4440")]


def log_pile():
    logs = []
    for i, (x, z) in enumerate([(-0.9, 0.5), (0, 0.5), (0.9, 0.5), (-0.45, 1.3), (0.45, 1.3), (0, 2.05)]):
        logs.append(cyl("l", 0.48, 5.5, (x, 0, z), rot=(math.radians(90), 0, 0), verts=14, bevel=0.06))
    ends = []
    return [finish(join(logs, "lg"), "Logs", "Wood", "6A4A30")]


def herb_bush(seed=7):
    rnd = random.Random(seed)
    leaves = []
    for i in range(14):
        a = rnd.uniform(0, 6.28)
        l = skin("lf", [(0, 0, 0), (math.cos(a) * 0.8, math.sin(a) * 0.8, rnd.uniform(0.8, 1.6))], [(0, 1)], [(0.03, 0.03), (0.12, 0.01)], 1)
        bake(l)
        leaves.append(l)
    flowers = join([sphere("f", 0.12, (rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), rnd.uniform(1.2, 1.7)), subdiv=1) for _ in range(6)], "fl")
    return [finish(join(leaves, "hb"), "Leaves", "Grass", "4E8A3E", decimate_to=1500), finish(flowers, "Flowers", "SmoothPlastic", "D8C850")]


def house(wall="CFC0A0", roof="5A3A2E"):
    out = []
    W, D, H = 18, 14, 12
    base = box("bs", (W + 0.6, D + 0.6, 2.0), (0, 0, 1.0), bevel=0.15)
    displace(base, 0.08, 0.5, 2)
    out.append(finish(base, "Foundation", "Cobblestone", "6A6660"))
    walls = box("wl", (W, D, H - 2), (0, 0, 2 + (H - 2) / 2), bevel=0.05)
    out.append(finish(walls, "Walls", "Plaster", wall, smooth=False))
    beams = []
    for x in (-W / 2, -W / 6, W / 6, W / 2):
        for y in (-D / 2, D / 2):
            beams.append(box("bm", (0.6, 0.6, H - 2), (x, y, 2 + (H - 2) / 2)))
    for y in (-D / 2, D / 2):
        for z in (2.3, 7, H - 0.2):
            beams.append(box("bh", (W + 0.4, 0.62, 0.5), (0, y, z)))
    for x in (-W / 2, W / 2):
        for z in (2.3, 7, H - 0.2):
            beams.append(box("bh", (0.62, D + 0.4, 0.5), (x, 0, z)))
        for k in (-1, 1):
            b = box("br", (0.62, 0.45, 6.5), (x, k * D / 4, 4.6), rot=(k * 0.6, 0, 0))
            beams.append(b)
    out.append(finish(join(beams, "bms"), "Beams", "Wood", "3A2A1E", smooth=False))
    # gable roof with overhang
    ro = 1.2
    import bmesh, bpy
    bm = bmesh.new()
    hw, hd, top = W / 2 + ro, D / 2 + ro, H + 6.5
    pts = [(-hw, -hd, H - 0.4), (hw, -hd, H - 0.4), (hw, 0, top), (-hw, 0, top), (-hw, hd, H - 0.4), (hw, hd, H - 0.4)]
    vs = [bm.verts.new(p) for p in pts]
    bm.faces.new((vs[0], vs[1], vs[2], vs[3]))
    bm.faces.new((vs[3], vs[2], vs[5], vs[4]))
    me = bpy.data.meshes.new("rf")
    bm.to_mesh(me)
    bm.free()
    r = bpy.data.objects.new("rf", me)
    bpy.context.scene.collection.objects.link(r)
    so = r.modifiers.new("s", "SOLIDIFY")
    so.thickness = 0.6
    sub = r.modifiers.new("sb", "SUBSURF")
    sub.levels = 2
    sub.subdivision_type = "SIMPLE"
    bake(r)
    displace(r, 0.12, 0.7, 5)
    out.append(finish(r, "Roof", "Slate", roof, smooth=False))
    gables = []
    for x in (-W / 2, W / 2):
        g = bmesh.new()
        a, b_, c = g.verts.new((x, -D / 2, H - 0.3)), g.verts.new((x, D / 2, H - 0.3)), g.verts.new((x, 0, top - 0.4))
        g.faces.new((a, b_, c))
        gm = bpy.data.meshes.new("g")
        g.to_mesh(gm)
        g.free()
        go = bpy.data.objects.new("g", gm)
        bpy.context.scene.collection.objects.link(go)
        so = go.modifiers.new("s", "SOLIDIFY")
        so.thickness = 0.4
        gables.append(go)
    out.append(finish(join(gables, "gb"), "Gables", "WoodPlanks", "6A5038", smooth=False))
    chim = box("ch", (1.8, 1.8, 7), (W / 3, D / 4, H + 3.5), bevel=0.1)
    out.append(finish(chim, "Chimney", "Brick", "6A4A3A", smooth=False))
    door = box("dr", (3.2, 0.4, 5.5), (0, -D / 2 - 0.05, 2 + 2.75), bevel=0.1)
    win = join([box("w", (2.4, 0.3, 2.4), (x, -D / 2 - 0.05, 7.2)) for x in (-W / 3, W / 3)] +
               [box("w", (0.3, 2.4, 2.4), (sx * (W / 2 + 0.05), 0, 7.2)) for sx in (-1, 1)], "wn")
    out.append(finish(door, "Door", "WoodPlanks", "4A3020", smooth=False))
    out.append(finish(win, "Windows", "Glass", "2A3036", smooth=False))
    return out


def tent(col="8A2A26"):
    import bmesh, bpy
    bm = bmesh.new()
    pts = [(-5, -5, 0), (5, -5, 0), (5, 5, 0), (-5, 5, 0), (0, -5.6, 7), (0, 5.6, 7)]
    v = [bm.verts.new(p) for p in pts]
    bm.faces.new((v[0], v[1], v[5], v[4])) if False else None
    bm.faces.new((v[1], v[2], v[5], v[4]))
    bm.faces.new((v[3], v[0], v[4], v[5]))
    bm.faces.new((v[0], v[1], v[4]))
    me = bpy.data.meshes.new("t")
    bm.to_mesh(me)
    bm.free()
    t = bpy.data.objects.new("t", me)
    bpy.context.scene.collection.objects.link(t)
    s = t.modifiers.new("so", "SOLIDIFY")
    s.thickness = 0.15
    sb = t.modifiers.new("sb", "SUBSURF")
    sb.levels = 3
    sb.subdivision_type = "SIMPLE"
    bake(t)
    for vv in t.data.vertices:
        vv.co.z -= 0.35 * math.sin(math.pi * min(1, max(0, vv.co.z / 7))) * (1 - abs(vv.co.y) / 6)
    displace(t, 0.06, 0.5, 3)
    poles = join([cyl("p", 0.15, 7.6, (0, y, 3.8), verts=8) for y in (-5.6, 5.6)] +
                 [cyl("r", 0.12, 11.4, (0, 0, 7.05), rot=(math.radians(90), 0, 0), verts=8)], "pl")
    return [finish(t, "Canvas", "Fabric", col, smooth=False), finish(poles, "Poles", "Wood", "4A3424")]


def wagon(burnt=False):
    wood = "2A201C" if burnt else "6A4A30"
    bed = box("bd", (5.4, 9, 0.5), (0, 0, 2.2), bevel=0.05)
    sides = join([box("s", (0.3, 9, 1.4), (sx * 2.6, 0, 3.1), bevel=0.04) for sx in (-1, 1)] +
                 [box("s", (5.4, 0.3, 1.4), (0, sy * 4.4, 3.1), bevel=0.04) for sy in (-1, 1)], "sd")
    wheels = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            w = cyl("w", 1.5, 0.35, (sx * 3.0, sy * 3.0, 1.5), rot=(0, math.radians(90), 0), verts=24, bevel=0.05)
            wheels.append(w)
    out = [finish(join([bed, sides], "bd"), "Bed", "WoodPlanks", wood, smooth=False), finish(join(wheels, "wh"), "Wheels", "Wood", "3A2A1E", smooth=False)]
    if not burnt:
        hoops = [cyl("h", 2.6, 0.12, (0, y, 3.6), rot=(math.radians(90), 0, 0), verts=24) for y in (-3.6, 0, 3.6)]
        cover = cyl("cv", 2.75, 8.6, (0, 0, 3.6), rot=(math.radians(90), 0, 0), verts=32)
        for v in cover.data.vertices:
            if v.co.z < 3.6:
                v.co.z = 3.6
        displace(cover, 0.05, 0.5, 2)
        out.append(finish(join([cover] + hoops, "cv"), "Cover", "Fabric", "CFC2A0", smooth=False))
    return out


def lantern_post():
    pole = cyl("p", 0.35, 10, (0, 0, 5), r2=0.25, verts=12, bevel=0.03)
    arm = box("a", (0.3, 2.2, 0.3), (0, 0.9, 9.6))
    cage = join([cyl("c", 0.75, 1.6, (0, 1.9, 8.6), verts=6), cyl("t", 0.95, 0.6, (0, 1.9, 9.6), r2=0.1, verts=6)], "cg")
    glass = cyl("g", 0.6, 1.4, (0, 1.9, 8.6), verts=6)
    base = cyl("b", 0.9, 1.0, (0, 0, 0.5), r2=0.6, verts=12, bevel=0.05)
    return [finish(join([pole, arm], "pl"), "Pole", "Wood", "3A2A1E", smooth=False), finish(cage, "Cage", "Metal", "2A2826", smooth=False),
            finish(glass, "Lamp", "Glass", "F0C080", smooth=False), finish(base, "Base", "Cobblestone", "6A6660")]


def palisade(length=20, height=18, seed=8):
    """A log wall segment 20 studs long; the game tiles it along longer walls."""
    rnd = random.Random(seed)
    logs = []
    n = int(length / 1.6)
    for i in range(n):
        x = -length / 2 + 0.8 + i * 1.6
        h = height + rnd.uniform(-0.8, 0.8)
        c = cyl("l", 0.78, h, (x, 0, h / 2), verts=10)
        tip = cyl("t", 0.78, 1.6, (x, 0, h + 0.8), r2=0.05, verts=10)
        logs += [c, tip]
    rails = [box("r", (length, 0.5, 0.6), (0, 0.85, z)) for z in (3, height - 4)]
    walk = box("wk", (length, 3, 0.4), (0, 2.2, height - 4.5))
    return [finish(join(logs, "lg"), "Logs", "Wood", "6A4A30", smooth=False),
            finish(join(rails + [walk], "rl"), "Rails", "WoodPlanks", "5A4028", smooth=False)]


def watchtower(height=28):
    legs = [cyl("l", 0.6, height, (sx * 4, sy * 4, height / 2), verts=10) for sx in (-1, 1) for sy in (-1, 1)]
    braces = []
    for z in (6, 14, 22):
        for (a, b) in (((-4, -4), (4, -4)), ((4, -4), (4, 4)), ((4, 4), (-4, 4)), ((-4, 4), (-4, -4))):
            mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z)
            ln = 8
            rot = (0, 0, 0) if a[1] == b[1] else (0, 0, math.radians(90))
            braces.append(box("b", (ln, 0.4, 0.4), mid, rot=rot))
    deck = box("d", (10, 10, 0.6), (0, 0, height - 3), bevel=0.05)
    rail = join([box("r", (10, 0.4, 2.4), (0, sy * 5, height - 1.6)) for sy in (-1, 1)] + [box("r", (0.4, 10, 2.4), (sx * 5, 0, height - 1.6)) for sx in (-1, 1)], "rl")
    roof = cyl("rf", 8, 4.5, (0, 0, height + 3.5), r2=0.2, verts=4, )
    roof.rotation_euler = (0, 0, math.radians(45))
    apply_transform(roof)
    return [finish(join(legs + braces, "lg"), "Frame", "Wood", "5A4028", smooth=False),
            finish(join([deck, rail], "dk"), "Deck", "WoodPlanks", "6A5034", smooth=False),
            finish(roof, "Roof", "Slate", "4A3A30", smooth=False)]


def keep():
    body = box("k", (26, 22, 22), (0, 0, 11), bevel=0.2)
    displace(body, 0.12, 1.0, 3)
    merlons = []
    for x in range(-12, 13, 4):
        for y in (-11, 11):
            merlons.append(box("m", (2, 1.2, 2.2), (x, y, 23)))
    for y in range(-10, 11, 4):
        for x in (-13, 13):
            merlons.append(box("m", (1.2, 2, 2.2), (x, y, 23)))
    door = box("d", (5, 1, 8), (0, -11.2, 4), bevel=0.2)
    slits = join([box("s", (0.8, 0.6, 3), (x, -11.15, 14)) for x in (-8, -3, 3, 8)], "sl")
    return [finish(body, "Walls", "Cobblestone", "7A7068", smooth=False), finish(join(merlons, "mr"), "Merlons", "Cobblestone", "6E6660", smooth=False),
            finish(door, "Door", "WoodPlanks", "3A2618", smooth=False), finish(slits, "Slits", "SmoothPlastic", "141210", smooth=False)]


def ruin(seed=9):
    rnd = random.Random(seed)
    b = box("r", (24, 24, 30), (0, 0, 15), bevel=0.3)
    import bmesh
    for v in b.data.vertices:
        if v.co.z > 20:
            v.co.z -= rnd.uniform(0, 7)
    sub = b.modifiers.new("s", "SUBSURF")
    sub.levels = 3
    sub.subdivision_type = "SIMPLE"
    bake(b)
    displace(b, 0.5, 2.5, seed)
    arches = join([box("a", (5, 1.2, 8), (x, -12.1, 5), bevel=1.0) for x in (-6, 6)], "ar")
    return [finish(b, "Stone", "Sandstone", "B8A888", decimate_to=8000), finish(arches, "Arches", "SmoothPlastic", "2A241E", smooth=False)]


def spire(seed=10):
    c = cyl("s", 5, 40, (0, 0, 20), r2=1.5, verts=7)
    sub = c.modifiers.new("s", "SUBSURF")
    sub.levels = 3
    sub.subdivision_type = "SIMPLE"
    bake(c)
    displace(c, 0.8, 3.0, seed)
    return [finish(c, "Rock", "Basalt", "2E2222", decimate_to=8000)]


def pillar(seed=11):
    col = cyl("c", 3.2, 30, (0, 0, 15), r2=2.8, verts=16, bevel=0.1)
    for v in col.data.vertices:
        if v.co.z > 25:
            v.co.z -= random.Random(int(v.co.x * 10 + v.co.y)).uniform(0, 4)
    sub = col.modifiers.new("s", "SUBSURF")
    sub.levels = 2
    sub.subdivision_type = "SIMPLE"
    bake(col)
    displace(col, 0.3, 1.2, seed)
    basep = box("b", (8, 8, 2), (0, 0, 1), bevel=0.2)
    return [finish(col, "Column", "Cobblestone", "8A847A", decimate_to=8000), finish(basep, "Plinth", "Cobblestone", "6E6A62", smooth=False)]


def forge():
    hearth = box("h", (6, 4, 3), (0, 0, 1.5), bevel=0.2)
    displace(hearth, 0.1, 0.5, 2)
    coals = box("c", (4.2, 2.6, 0.4), (0, 0, 3.05))
    hood = cyl("hd", 2.6, 3, (0, 0.6, 5.5), r2=0.6, verts=4)
    flue = box("f", (1.2, 1.2, 4), (0, 0.6, 8.5))
    anvil = join([box("a1", (0.9, 2.2, 0.7), (4.2, 0, 2.2), bevel=0.05), box("a2", (0.6, 1.0, 1.4), (4.2, 0, 1.2)), cyl("a3", 0.35, 0.9, (4.2, 1.4, 2.3), rot=(math.radians(90), 0, 0), r2=0.02, verts=12)], "an")
    return [finish(hearth, "Hearth", "Brick", "6A4A3A"), finish(coals, "Coals", "Neon", "FF6A20", smooth=False),
            finish(join([hood, flue], "hf"), "Hood", "Slate", "3A3634", smooth=False), finish(anvil, "Anvil", "Metal", "3A3A3E")]


def cookfire():
    rnd = random.Random(12)
    stones = [sphere("s", 0.4, (math.cos(a) * 1.6, math.sin(a) * 1.6, 0.25), scale=(1.2, 1, 0.7), subdiv=2) for a in [i * 0.63 for i in range(10)]]
    for s in stones:
        displace(s, 0.08, 0.3, rnd.randint(0, 50))
    logs = [cyl("l", 0.22, 2.6, (0, 0, 0.6), rot=(math.radians(70), 0, a), verts=8) for a in (0, 2.1, 4.2)]
    flame = join([cyl("f", 0.6, 1.6, (0, 0, 1.2), r2=0.0, verts=8), cyl("f2", 0.4, 1.2, (0.3, 0.2, 1.0), r2=0.0, verts=8)], "fl")
    pot = join([sphere("pt", 0.8, (0, 0, 2.4), scale=(1, 1, 0.8), subdiv=2), cyl("tr", 0.08, 3.6, (0, 0, 1.8), rot=(0, math.radians(90), 0), verts=6)], "pt")
    return [finish(join(stones, "st"), "Stones", "Slate", "5A5652"), finish(join(logs, "lg"), "Logs", "Wood", "3A2A1E"),
            finish(flame, "Flame", "Neon", "FF8A2A", smooth=False), finish(pot, "Pot", "Metal", "2A2826")]


def bounty_board():
    posts = join([cyl("p", 0.25, 7, (sx * 2.8, 0, 3.5), verts=8) for sx in (-1, 1)], "ps")
    board = box("b", (5.6, 0.3, 3.6), (0, 0, 4.4), bevel=0.05)
    roof = box("r", (6.6, 1.4, 0.25), (0, 0, 6.6), rot=(0.25, 0, 0))
    notes = join([box("n", (0.9, 0.05, 1.1), (x, -0.18, z), rot=(0, rnd_a, 0)) for x, z, rnd_a in ((-1.8, 4.9, 0.1), (-0.5, 4.2, -0.05), (0.9, 5.0, 0.08), (1.9, 4.0, -0.1), (0.2, 3.4, 0.03))], "nt")
    return [finish(join([posts, roof], "pr"), "Frame", "Wood", "4A3424", smooth=False), finish(board, "Board", "WoodPlanks", "7A5A3A", smooth=False),
            finish(notes, "Notices", "Fabric", "E8DCC0", smooth=False)]


def dock():
    planks = join([box("p", (12, 0.9, 0.3), (0, -19.5 + i * 1.0, 0.85), bevel=0.03) for i in range(40)], "pl")
    posts = join([cyl("p", 0.4, 6, (sx * 5.6, y, -1.5), verts=8) for sx in (-1, 1) for y in range(-18, 20, 6)], "ps")
    return [finish(planks, "Planks", "WoodPlanks", "6A5038", smooth=False), finish(posts, "Posts", "Wood", "3A2A1E", smooth=False)]


def throne():
    plat = cyl("pl", 50, 4, (0, 0, 2), verts=12, bevel=0.3)
    displace(plat, 0.3, 3.0, 4)
    seat = join([box("s", (8, 6, 3), (0, 30, 5.5), bevel=0.2), box("b", (8, 1.5, 14), (0, 33, 11), bevel=0.2),
                 cyl("sp1", 0.8, 6, (-3.5, 33, 20), r2=0.0, verts=6), cyl("sp2", 0.8, 8, (0, 33, 21), r2=0.0, verts=6), cyl("sp3", 0.8, 6, (3.5, 33, 20), r2=0.0, verts=6)], "th")
    braziers = join([cyl("br", 1.4, 4, (x, y, 6), r2=2.2, verts=10) for x, y in ((-30, 20), (30, 20), (-30, -20), (30, -20))], "bz")
    fires = join([cyl("f", 1.4, 3, (x, y, 9.5), r2=0.0, verts=8) for x, y in ((-30, 20), (30, 20), (-30, -20), (30, -20))], "fr")
    return [finish(plat, "Platform", "Basalt", "3A1A1A", decimate_to=8000), finish(seat, "Throne", "Basalt", "1E1414", smooth=False),
            finish(braziers, "Braziers", "Metal", "2A2222", smooth=False), finish(fires, "Fire", "Neon", "FF5A1A", smooth=False)]


PROPS = {
    "Tree_Oak": lambda: tree_oak(1),
    "Tree_Oak2": lambda: tree_oak(21),
    "Tree_Pine": lambda: tree_pine(2),
    "Tree_Dead": lambda: tree_dead(3),
    "Rock": lambda: rock(4),
    "Rock2": lambda: rock(14, "6E6A62"),
    "Rock_Moss": lambda: rock(24, "5A6A4E"),
    "Ore_Iron": lambda: ore_rock(5, "A06A48", "CorrodedMetal"),
    "Ore_SaltIron": lambda: ore_rock(15, "6A8A94", "Metal"),
    "Crystal_Frost": lambda: crystal_cluster("A8DCFF", "Ice", 6, 6),
    "Crystal_Emberglass": lambda: crystal_cluster("FF8C28", "Neon", 5, 16),
    "LogPile": log_pile,
    "HerbBush": herb_bush,
    "House": lambda: house(),
    "House_Frost": lambda: house("B8A890", "4A5058"),
    "Tent": tent,
    "Wagon": lambda: wagon(False),
    "Wagon_Burnt": lambda: wagon(True),
    "LanternPost": lantern_post,
    "Palisade": palisade,
    "Watchtower": watchtower,
    "Keep": keep,
    "Ruin": ruin,
    "Spire": spire,
    "Pillar": pillar,
    "Forge": forge,
    "Cookfire": cookfire,
    "BountyBoard": bounty_board,
    "Dock": dock,
    "Throne": throne,
}
