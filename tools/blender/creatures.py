"""Quadruped and wyvern meshes built from skin-modifier skeletons (smooth, organic, ~5-20k tris each).
Segments (Body, Head, LegFL/FR/BL/BR, Tail, WingL/WingR) are separate parts so the game can animate them."""
import math
from mathutils import Vector
from lib import chain, skin, finish, displace, sphere, cyl, box, join, mirror_x, bake, apply_transform

# Leg segment pivots are recorded per creature in SEGS[name] = (kind, pivot Vector)


def leg(name, x, pts, radii, mat, col, hoof=None, subdiv=2):
    p = [(x, y, z) for (y, z) in pts]
    ob = chain(name, p, radii, subdiv)
    finish(ob, name, mat, col)
    parts = [ob]
    if hoof:
        y, z = pts[-1]
        h = cyl(name + "_h", radii[-1] * 1.15, 0.12 * hoof[2], loc=(x, y + 0.02, 0.06 * hoof[2]), r2=radii[-1] * 0.95, verts=20, bevel=0.01)
        finish(h, name + "_Hoof", hoof[0], hoof[1])
        parts.append(h)
    return parts, Vector((x, pts[0][0], pts[0][1]))


def quadruped(spec):
    """spec: dict with body/neck/legs/tail definitions. Returns (objects, segments, seat)."""
    objs, segs = [], {}
    s = spec
    # body: spine graph
    body = chain("Body", [(0, y, z) for (y, z, _) in s["spine"]], [r for (_, _, r) in s["spine"]], 3)
    displace(body, s.get("bump", 0.015), 0.35, 1)
    finish(body, "Body", s["mat"], s["col"])
    objs.append(body)
    # belly / chest shading part (lighter underside) optional
    # head + neck
    hp = s["head"]
    head = skin("Head", hp["pts"], hp["edges"], hp["radii"], 3)
    finish(head, "Head", s["mat"], s["col"])
    objs.append(head)
    segs["Head"] = ("Head", Vector(hp["pts"][0]))
    for extra in hp.get("extras", []):
        objs.append(extra())
    # mane / ridge
    if "mane" in s:
        m = s["mane"]
        mo = chain("mane", m["pts"], m["radii"], 2)
        displace(mo, 0.03, 0.08, 4)
        finish(mo, m.get("seg", "Head") + "_Mane", m.get("mat", "Fabric"), m["col"])
        objs.append(mo)
    # legs
    for nm, x, pts, radii in s["legs"]:
        parts, pivot = leg(nm, x, pts, radii, s["mat"], s.get("legcol", s["col"]), s.get("hoof"))
        objs += parts
        segs[nm] = ("Leg", pivot)
    # tail
    if "tail" in s:
        t = s["tail"]
        to = chain("Tail", t["pts"], t["radii"], 2)
        if t.get("bushy"):
            displace(to, 0.03, 0.06, 2)
        finish(to, "Tail", t.get("mat", s["mat"]), t.get("col", s["col"]))
        objs.append(to)
        segs["Tail"] = ("Tail", Vector(t["pts"][0]))
    for extra in s.get("extras", []):
        r = extra()
        objs += r if isinstance(r, list) else [r]
    return objs, segs, s.get("seat")


def eyes(y, z, x, r=0.035):
    def mk():
        e = join([sphere("e1", r, (x, y, z), subdiv=2), sphere("e2", r, (-x, y, z), subdiv=2)], "eyes")
        return finish(e, "Head_Eyes", "Glass", "141010")
    return mk


# ---------------------------------------------------------------------------------- horse
def horse(saddle=True, col="7A4A2A", mane="1E1410"):
    spine = [(-0.8, 1.34, 0.3), (-0.6, 1.38, 0.5), (-0.2, 1.3, 0.52),
             (0.2, 1.32, 0.53), (0.5, 1.36, 0.5), (0.74, 1.3, 0.36)]
    head = {
        "pts": [(0, 0.55, 1.42), (0, 0.82, 1.78), (0, 1.0, 2.04), (0, 1.2, 1.9), (0, 1.4, 1.64), (0, 1.5, 1.52),
                (0.08, 0.98, 2.24), (-0.08, 0.98, 2.24)],
        "edges": [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (2, 6), (2, 7)],
        "radii": [0.4, 0.27, 0.2, 0.18, 0.14, 0.12, 0.035, 0.035],
        "extras": [eyes(1.14, 1.93, 0.13)],
    }
    F, H = 0.18, 0.2
    fl = [(0.55, 1.22), (0.6, 0.86), (0.57, 0.52), (0.6, 0.18), (0.63, 0.07)]
    hl = [(-0.55, 1.24), (-0.42, 0.86), (-0.66, 0.55), (-0.62, 0.18), (-0.6, 0.07)]
    fr = [0.24, 0.14, 0.09, 0.08, 0.085]
    hr = [0.28, 0.18, 0.095, 0.08, 0.085]
    spec = {
        "mat": "Fabric", "col": col, "legcol": col, "spine": spine, "head": head, "bump": 0.02,
        "hoof": ("Slate", "2A2420", 1),
        "legs": [("LegFL", F, fl, fr), ("LegFR", -F, fl, fr), ("LegBL", H, hl, hr), ("LegBR", -H, hl, hr)],
        "tail": {"pts": [(0, -0.85, 1.4), (0, -1.02, 1.12), (0, -1.06, 0.75), (0, -1.0, 0.42)],
                 "radii": [0.09, 0.15, 0.13, 0.06], "col": mane, "bushy": True},
        "mane": {"pts": [(0, 0.5, 1.75), (0, 0.76, 1.98), (0, 0.95, 2.2)], "radii": [(0.07, 0.12), (0.07, 0.1), (0.05, 0.07)], "col": mane},
        "seat": Vector((0, 0.1, 1.78)),
    }
    if saddle:
        def tack():
            sad = skin("sad", [(0, -0.2, 1.72), (0, 0.15, 1.74), (0, 0.38, 1.8)], [(0, 1), (1, 2)],
                       [(0.33, 0.06), (0.36, 0.05), (0.2, 0.1)], 2)
            finish(sad, "Body_Saddle", "Leather", "4A2C18")
            blanket = skin("bl", [(0, -0.3, 1.7), (0, 0.05, 1.69), (0, 0.4, 1.74)], [(0, 1), (1, 2)],
                           [(0.46, 0.05), (0.48, 0.05), (0.4, 0.05)], 2)
            finish(blanket, "Body_Blanket", "Fabric", "6E1E1E")
            stir = join([cyl("s1", 0.02, 0.55, (0.36, 0.12, 1.42)), cyl("s2", 0.02, 0.55, (-0.36, 0.12, 1.42)),
                         box("s3", (0.12, 0.08, 0.03), (0.36, 0.12, 1.14)), box("s4", (0.12, 0.08, 0.03), (-0.36, 0.12, 1.14))], "st")
            finish(stir, "Body_Stirrups", "Metal", "3A3A3A")
            bridle = join([cyl("b1", 0.105, 0.04, (0, 1.36, 1.68), rot=(math.radians(60), 0, 0), r2=0.105)], "br")
            finish(bridle, "Head_Bridle", "Leather", "2A1A10")
            return [sad, blanket, stir, bridle]
        spec["extras"] = [tack]
    return quadruped(spec)


# ---------------------------------------------------------------------------------- stag
def stag():
    col = "6E5034"
    spine = [(-0.6, 1.2, (0.2, 0.2)), (-0.45, 1.24, (0.28, 0.3)), (0, 1.2, (0.3, 0.33)), (0.4, 1.28, (0.3, 0.33)), (0.6, 1.22, (0.2, 0.24))]
    head = {
        "pts": [(0, 0.5, 1.32), (0, 0.72, 1.72), (0, 0.85, 1.98), (0, 1.05, 1.9), (0, 1.25, 1.78),
                (0.14, 0.82, 2.1), (-0.14, 0.82, 2.1)],
        "edges": [(0, 1), (1, 2), (2, 3), (3, 4), (2, 5), (2, 6)],
        "radii": [0.22, 0.14, 0.12, 0.1, 0.07, (0.03, 0.06), (0.03, 0.06)],
        "extras": [eyes(1.0, 1.98, 0.09)],
    }

    def antlers():
        parts = []
        for sx in (1, -1):
            b = (0.07 * sx, 0.84, 2.08)
            pts = [b, (0.25 * sx, 0.78, 2.45), (0.4 * sx, 0.7, 2.85), (0.48 * sx, 0.78, 3.2),
                   (0.38 * sx, 0.98, 2.55), (0.62 * sx, 0.62, 2.75), (0.3 * sx, 1.02, 2.95), (0.62 * sx, 0.9, 3.25)]
            edges = [(0, 1), (1, 2), (2, 3), (1, 4), (2, 5), (2, 6), (3, 7)]
            radii = [0.05, 0.045, 0.035, 0.02, 0.022, 0.02, 0.02, 0.015]
            a = skin("ant", pts, edges, radii, 2)
            bake(a)
            parts.append(a)
        j = join(parts, "ant")
        displace(j, 0.01, 0.03, 9)
        return finish(j, "Head_Antlers", "Wood", "D8CCAA")
    head["extras"].append(antlers)
    fl = [(0.42, 1.08), (0.46, 0.72), (0.43, 0.42), (0.46, 0.12), (0.48, 0.05)]
    hl = [(-0.45, 1.12), (-0.33, 0.75), (-0.55, 0.45), (-0.5, 0.12), (-0.48, 0.05)]
    fr = [0.13, 0.07, 0.045, 0.04, 0.045]
    hr = [0.16, 0.1, 0.05, 0.04, 0.045]
    spec = {"mat": "Fabric", "col": col, "spine": spine, "head": head, "hoof": ("Slate", "1E1A16", 0.8),
            "legs": [("LegFL", 0.14, fl, fr), ("LegFR", -0.14, fl, fr), ("LegBL", 0.16, hl, hr), ("LegBR", -0.16, hl, hr)],
            "tail": {"pts": [(0, -0.62, 1.26), (0, -0.7, 1.12)], "radii": [0.06, 0.05], "col": "E8E0D0"},
            "mane": {"pts": [(0, 0.45, 1.2), (0, 0.66, 1.62)], "radii": [(0.2, 0.2), (0.15, 0.14)], "col": "C8B89A", "mat": "Fabric"},
            "bump": 0.02}
    return quadruped(spec)


# ---------------------------------------------------------------------------------- wolf
def wolf(col="6B6660", dark="3C3834"):
    spine = [(-0.5, 0.72, (0.16, 0.17)), (-0.3, 0.74, (0.2, 0.22)), (0.05, 0.75, (0.22, 0.25)), (0.32, 0.8, (0.24, 0.27)), (0.48, 0.78, (0.2, 0.22))]
    head = {
        "pts": [(0, 0.4, 0.8), (0, 0.56, 0.96), (0, 0.66, 1.0), (0, 0.8, 0.95), (0, 0.92, 0.9)],
        "edges": [(0, 1), (1, 2), (2, 3), (3, 4)],
        "radii": [0.2, 0.15, 0.12, 0.07, 0.05],
        "extras": [eyes(0.75, 1.02, 0.065, 0.02)],
    }

    def ears():
        es = [cyl("ear", 0.05, 0.13, (0.07 * sx, 0.62, 1.14), rot=(0.2, 0.25 * sx, 0), r2=0.0, verts=12) for sx in (1, -1)]
        return finish(join(es, "ears"), "Head_Ears", "Fabric", "4A4642")
    head["extras"].append(ears)

    def nose():
        n = sphere("n", 0.035, (0, 0.95, 0.9), subdiv=2)
        return finish(n, "Head_Nose", "SmoothPlastic", "111111")
    head["extras"].append(nose)
    fl = [(0.38, 0.7), (0.4, 0.42), (0.38, 0.18), (0.41, 0.04)]
    hl = [(-0.38, 0.7), (-0.3, 0.45), (-0.45, 0.22), (-0.42, 0.04)]
    fr = [0.08, 0.05, 0.04, 0.045]
    hr = [0.1, 0.065, 0.04, 0.045]
    spec = {"mat": "Fabric", "col": col, "legcol": dark, "spine": spine, "head": head, "bump": 0.025,
            "legs": [("LegFL", 0.1, fl, fr), ("LegFR", -0.1, fl, fr), ("LegBL", 0.11, hl, hr), ("LegBR", -0.11, hl, hr)],
            "tail": {"pts": [(0, -0.5, 0.75), (0, -0.68, 0.6), (0, -0.78, 0.42)], "radii": [0.06, 0.09, 0.05], "col": dark, "bushy": True},
            "mane": {"pts": [(0, 0.3, 0.88), (0, 0.48, 0.98)], "radii": [(0.2, 0.2), (0.17, 0.16)], "col": col, "seg": "Body"}}
    return quadruped(spec)


# ---------------------------------------------------------------------------------- boar
def boar(armored=False):
    col = "4E3828"
    spine = [(-0.55, 0.7, (0.24, 0.26)), (-0.3, 0.76, (0.34, 0.36)), (0.05, 0.82, (0.38, 0.42)), (0.35, 0.82, (0.36, 0.4)), (0.55, 0.72, (0.28, 0.3))]
    head = {
        "pts": [(0, 0.5, 0.72), (0, 0.75, 0.66), (0, 0.95, 0.52), (0, 1.05, 0.47), (0.12, 0.66, 0.9), (-0.12, 0.66, 0.9)],
        "edges": [(0, 1), (1, 2), (2, 3), (1, 4), (1, 5)],
        "radii": [0.3, 0.22, 0.12, 0.11, (0.05, 0.03), (0.05, 0.03)],
        "extras": [eyes(0.82, 0.74, 0.13, 0.025)],
    }

    def tusks():
        ts = []
        for sx in (1, -1):
            t = chain("t", [(0.08 * sx, 0.98, 0.45), (0.14 * sx, 1.06, 0.55), (0.12 * sx, 1.02, 0.68)], [0.03, 0.022, 0.008], 2)
            bake(t)
            ts.append(t)
        return finish(join(ts, "tu"), "Head_Tusks", "Marble", "E8DFC8")

    def snout():
        n = cyl("sn", 0.11, 0.05, (0, 1.08, 0.47), rot=(math.radians(90), 0, 0), verts=20, bevel=0.02)
        return finish(n, "Head_Snout", "SmoothPlastic", "3A2420")
    head["extras"] += [tusks, snout]
    fl = [(0.38, 0.6), (0.4, 0.3), (0.4, 0.04)]
    hl = [(-0.38, 0.6), (-0.34, 0.32), (-0.4, 0.04)]
    lr = [0.12, 0.07, 0.06]
    spec = {"mat": "Fabric", "col": col, "legcol": "2E2018", "spine": spine, "head": head, "bump": 0.035,
            "hoof": ("Slate", "1A1410", 0.6),
            "legs": [("LegFL", 0.17, fl, lr), ("LegFR", -0.17, fl, lr), ("LegBL", 0.18, hl, lr), ("LegBR", -0.18, hl, lr)],
            "tail": {"pts": [(0, -0.58, 0.78), (0, -0.66, 0.62)], "radii": [0.03, 0.02]},
            "mane": {"pts": [(0, -0.3, 1.1), (0, 0.1, 1.24), (0, 0.45, 1.12)], "radii": [(0.04, 0.08), (0.05, 0.1), (0.04, 0.08)],
                     "col": "1C1410", "seg": "Body"},
            "seat": Vector((0, 0.05, 1.26))}
    if armored:
        def armor():
            plates = []
            for i, y in enumerate((-0.35, -0.05, 0.25)):
                p = skin("pl", [(0, y - 0.1, 1.18), (0, y + 0.1, 1.2)], [(0, 1)], [(0.42, 0.04), (0.42, 0.04)], 2)
                bake(p)
                plates.append(p)
            a = finish(join(plates, "ar"), "Body_Armor", "Metal", "5A5550")
            sad = skin("sad", [(0, -0.15, 1.26), (0, 0.2, 1.28)], [(0, 1)], [(0.3, 0.06), (0.26, 0.07)], 2)
            finish(sad, "Body_Saddle", "Leather", "4A2C18")
            hel = skin("hm", [(0, 0.72, 0.8), (0, 0.98, 0.62)], [(0, 1)], [(0.24, 0.06), (0.13, 0.05)], 2)
            finish(hel, "Head_Helm", "Metal", "4A4540")
            spikes = []
            for i in range(5):
                sp = cyl("sp", 0.04, 0.16, (0, -0.4 + i * 0.2, 1.36), r2=0.0, verts=10)
                spikes.append(sp)
            spk = finish(join(spikes, "spk"), "Body_Spikes", "Metal", "2E2C2A")
            return [a, sad, hel, spk]
        spec["extras"] = [armor]
    return quadruped(spec)


# ---------------------------------------------------------------------------------- bear
def bear(col="EDEFF2", dark="B8C0CC", ice=False):
    spine = [(-0.85, 0.95, 0.36), (-0.55, 1.0, 0.5), (-0.1, 1.05, 0.55), (0.3, 1.2, 0.56), (0.62, 1.08, 0.42)]
    head = {
        "pts": [(0, 0.62, 1.05), (0, 0.88, 1.1), (0, 1.08, 1.02), (0, 1.25, 0.95)],
        "edges": [(0, 1), (1, 2), (2, 3)],
        "radii": [0.36, 0.26, 0.15, 0.11],
        "extras": [eyes(1.0, 1.16, 0.12, 0.03)],
    }

    def ears():
        es = [sphere("ear", 0.07, (0.17 * sx, 0.86, 1.32), scale=(1, 0.5, 1), subdiv=2) for sx in (1, -1)]
        return finish(join(es, "ears"), "Head_Ears", "Fabric", dark)
    head["extras"].append(ears)

    def nose():
        return finish(sphere("n", 0.06, (0, 1.32, 0.99), subdiv=2), "Head_Nose", "SmoothPlastic", "1A1A1E")
    head["extras"].append(nose)
    fl = [(0.45, 0.95), (0.5, 0.5), (0.5, 0.16), (0.58, 0.06)]
    hl = [(-0.6, 0.9), (-0.52, 0.5), (-0.64, 0.18), (-0.56, 0.06)]
    lr = [0.24, 0.16, 0.13, 0.13]
    spec = {"mat": "Fabric", "col": col, "legcol": dark, "spine": spine, "head": head, "bump": 0.06,
            "legs": [("LegFL", 0.28, fl, lr), ("LegFR", -0.28, fl, lr), ("LegBL", 0.3, hl, lr), ("LegBR", -0.3, hl, lr)],
            "tail": {"pts": [(0, -0.82, 1.0), (0, -0.9, 0.95)], "radii": [0.08, 0.05]}}
    if ice:
        def spikes():
            sp = []
            rnd = __import__("random").Random(4)
            for i in range(16):
                y = -0.6 + i * 0.08
                x = rnd.uniform(-0.25, 0.25)
                h = rnd.uniform(0.25, 0.6)
                c = cyl("c", 0.07, h, (x, y, 1.45 + h * 0.4), rot=(rnd.uniform(-0.4, 0.4), rnd.uniform(-0.3, 0.3), 0), r2=0.0, verts=6)
                sp.append(c)
            return finish(join(sp, "ice"), "Body_IceSpikes", "Ice", "A8D8FF", smooth=False)
        spec["extras"] = [spikes]
    return quadruped(spec)


# ---------------------------------------------------------------------------------- wyvern
def wyvern(col="3C3440", belly="6A5A50", membrane="5A2E2A"):
    objs, segs = [], {}
    body = chain("Body", [(0, -0.8, 1.2), (0, -0.4, 1.3), (0, 0.1, 1.38), (0, 0.55, 1.42)], [0.3, 0.42, 0.45, 0.33], 3)
    displace(body, 0.02, 0.2, 2)
    finish(body, "Body", "Slate", col)
    objs.append(body)
    head = skin("Head", [(0, 0.6, 1.45), (0, 0.95, 1.75), (0, 1.3, 2.0), (0, 1.55, 2.05), (0, 1.9, 1.98), (0.12, 1.45, 2.3), (-0.12, 1.45, 2.3)],
                [(0, 1), (1, 2), (2, 3), (3, 4), (3, 5), (3, 6)], [0.28, 0.2, 0.16, 0.16, 0.08, 0.04, 0.04], 3)
    displace(head, 0.015, 0.1, 3)
    finish(head, "Head", "Slate", col)
    objs.append(head)
    segs["Head"] = ("Head", Vector((0, 0.6, 1.45)))
    horns = []
    for sx in (1, -1):
        h = chain("h", [(0.1 * sx, 1.5, 2.18), (0.18 * sx, 1.3, 2.4), (0.2 * sx, 1.05, 2.48)], [0.05, 0.03, 0.005], 2)
        bake(h)
        horns.append(h)
    objs.append(finish(join(horns, "hn"), "Head_Horns", "Marble", "D0C8B0"))
    objs.append(eyes(1.72, 2.08, 0.1, 0.03)())
    # tail
    tail = chain("Tail", [(0, -0.85, 1.2), (0, -1.5, 1.1), (0, -2.2, 0.95), (0, -2.8, 0.85)], [0.26, 0.17, 0.1, 0.04], 3)
    finish(tail, "Tail", "Slate", col)
    spade = skin("sp", [(0, -2.8, 0.85), (0, -3.05, 0.85)], [(0, 1)], [(0.18, 0.02), (0.01, 0.01)], 2)
    finish(spade, "Tail_Spade", "Slate", "2A242C")
    objs += [tail, spade]
    segs["Tail"] = ("Tail", Vector((0, -0.85, 1.2)))
    # hind legs
    for nm, sx in (("LegBL", 1), ("LegBR", -1)):
        lg = chain(nm, [(0.28 * sx, -0.4, 1.15), (0.34 * sx, -0.15, 0.7), (0.32 * sx, -0.45, 0.35), (0.32 * sx, -0.3, 0.06)], [0.18, 0.11, 0.07, 0.08], 2)
        finish(lg, nm, "Slate", col)
        objs.append(lg)
        segs[nm] = ("Leg", Vector((0.28 * sx, -0.4, 1.15)))
    # wings: arm bone + fingers, membrane between
    for nm, sx in (("WingL", 1), ("WingR", -1)):
        sh = Vector((0.3 * sx, 0.35, 1.55))
        el = Vector((1.3 * sx, 0.25, 1.85))
        wr = Vector((2.3 * sx, 0.45, 1.75))
        tips = [Vector((3.6 * sx, 0.1, 1.6)), Vector((3.2 * sx, -0.6, 1.45)), Vector((2.5 * sx, -1.1, 1.35)), Vector((1.4 * sx, -1.0, 1.3))]
        bones = skin(nm + "b", [sh, el, wr] + tips, [(0, 1), (1, 2), (2, 3), (2, 4), (2, 5), (2, 6)],
                     [0.09, 0.06, 0.05, 0.015, 0.015, 0.015, 0.02], 2)
        finish(bones, nm, "Slate", col)
        # membrane: fan of quads between consecutive fingers + body edge
        import bmesh, bpy
        bm = bmesh.new()
        root_pts = [wr, *tips, Vector((0.35 * sx, -0.6, 1.3)), sh]
        vs = [bm.verts.new(p) for p in root_pts]
        n = len(vs)
        for i in range(1, n - 1):
            # triangle fan from wrist, sagging middle
            mid = (vs[i].co + vs[i + 1].co) / 2
            m = bm.verts.new(mid.lerp(vs[0].co, 0.25) - Vector((0, 0, 0.08)))
            bm.faces.new((vs[0], vs[i], m))
            bm.faces.new((vs[0], m, vs[i + 1]))
            bm.faces.new((vs[i], vs[i + 1], m)) if False else None
        me = bpy.data.meshes.new(nm + "m")
        bm.to_mesh(me)
        bm.free()
        mem = bpy.data.objects.new(nm + "m", me)
        bpy.context.scene.collection.objects.link(mem)
        so = mem.modifiers.new("sol", "SOLIDIFY")
        so.thickness = 0.02
        sub = mem.modifiers.new("sub", "SUBSURF")
        sub.levels = 2
        finish(mem, nm + "_Membrane", "Fabric", membrane)
        objs += [bones, mem]
        segs[nm] = ("Wing", sh)
    sad = skin("sad", [(0, 0.0, 1.78), (0, 0.4, 1.82)], [(0, 1)], [(0.34, 0.07), (0.28, 0.08)], 2)
    finish(sad, "Body_Saddle", "Leather", "3A2418")
    objs.append(sad)
    return objs, segs, Vector((0, 0.15, 1.86))
