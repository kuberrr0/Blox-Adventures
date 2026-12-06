"""Character outfits: armour/clothing pieces fitted to Roblox's R15 limbs.
Each piece is named `<Limb>_<Piece>__<Material>__<RRGGBB>` and is welded to that limb in game,
so every R15 animation (walk, attack, ride) moves it. Pieces whose name contains `Tint` are recoloured
per NPC. Layout uses a nominal R15 rig (Roblox coords below); the game rescales to each real rig."""
import math
from mathutils import Vector
from lib import chain, skin, finish, displace, sphere, cyl, box, join, bake

# nominal R15 limbs in Roblox coordinates: center, size
LIMBS = {
    "Head": ((0, 2.0, 0), (1.2, 1.2, 1.2)),
    "UpperTorso": ((0, 0.6, 0), (2, 1.6, 1)),
    "LowerTorso": ((0, -0.4, 0), (2, 0.4, 1)),
    "LeftUpperArm": ((-1.5, 0.85, 0), (1, 1.1, 1)),
    "RightUpperArm": ((1.5, 0.85, 0), (1, 1.1, 1)),
    "LeftLowerArm": ((-1.5, -0.1, 0), (1, 0.8, 1)),
    "RightLowerArm": ((1.5, -0.1, 0), (1, 0.8, 1)),
    "LeftHand": ((-1.5, -0.65, 0), (1, 0.3, 1)),
    "RightHand": ((1.5, -0.65, 0), (1, 0.3, 1)),
    "LeftUpperLeg": ((-0.5, -1.15, 0), (1, 1.1, 1)),
    "RightUpperLeg": ((0.5, -1.15, 0), (1, 1.1, 1)),
    "LeftLowerLeg": ((-0.5, -2.2, 0), (1, 1.0, 1)),
    "RightLowerLeg": ((0.5, -2.2, 0), (1, 1.0, 1)),
    "LeftFoot": ((-0.5, -2.85, 0), (1, 0.3, 1)),
    "RightFoot": ((0.5, -2.85, 0), (1, 0.3, 1)),
}


def B(x, y, z):
    """Roblox -> Blender coordinates."""
    return (x, -z, y)


def capsule(limb, r, top, bottom, x=None, z=0.0, rz=None, subdiv=2):
    (cx, cy, cz), (sx, sy, sz) = LIMBS[limb]
    x = cx if x is None else x
    rz = r if rz is None else rz
    return chain("cap", [B(x, top, cz + z), B(x, bottom, cz + z)], [(r, rz), (r * 0.95, rz * 0.95)], subdiv)


def piece(ob, limb, name, mat, col, **kw):
    return finish(ob, f"{limb}_{name}", mat, col, **kw)


def side(fn):
    """Build a left/right pair from a function of (prefix, sign)."""
    return [fn("Left", -1), fn("Right", 1)]


def body_base(p, c):
    """Clothed body under the armour: torso, sleeves, trousers, boots, gloves. Pieces overlap at the
    joints so no gaps open up when limbs rotate."""
    out = []
    sm, sc, tag = c.get("shirt_mat", "Fabric"), c["shirt"], c.get("shirt_tag", "")
    t = chain("t", [B(0, -0.3, 0), B(0, 0.3, -0.02), B(0, 1.0, -0.04), B(0, 1.42, 0)],
              [(0.82, 0.5), (0.9, 0.54), (1.05, 0.58), (0.95, 0.5)], 2)
    out.append(piece(t, "UpperTorso", "Shirt" + tag, sm, sc))
    neck = cyl("nk", 0.32, 0.5, B(0, 1.5, 0), verts=20)
    out.append(piece(neck, "UpperTorso", "Collar" + tag, sm, sc))
    lt = chain("lt", [B(0, -0.05, 0), B(0, -0.45, 0), B(0, -0.82, 0)], [(0.86, 0.52), (0.92, 0.55), (0.95, 0.56)], 2)
    out.append(piece(lt, "LowerTorso", "Hips", "Fabric", c.get("pants", "4A4038")))
    belt = cyl("bt", 0.98, 0.22, B(0, -0.3, 0), verts=32, bevel=0.03)
    for v in belt.data.vertices:
        v.co.y *= 0.6
    out.append(piece(belt, "LowerTorso", "Belt", "Leather", c.get("belt", "3A2618")))
    for s, sx in (("Left", -1), ("Right", 1)):
        x = 1.45 * sx
        ua = chain("ua", [B(x, 1.45, 0), B(x, 0.85, 0), B(x, 0.22, 0)], [(0.5, 0.5), (0.44, 0.44), (0.38, 0.38)], 2)
        out.append(piece(ua, s + "UpperArm", "Sleeve" + tag, sm, sc))
        la = chain("la", [B(x, 0.42, 0), B(x, -0.1, 0), B(x, -0.55, 0)], [(0.38, 0.38), (0.36, 0.36), (0.3, 0.3)], 2)
        out.append(piece(la, s + "LowerArm", "Sleeve" + tag, sm, sc))
        g = chain("g", [B(x, -0.45, 0), B(x, -0.7, -0.03), B(x, -0.92, -0.06)], [(0.3, 0.33), (0.32, 0.26), (0.22, 0.2)], 2)
        out.append(piece(g, s + "Hand", "Glove", "Leather", c.get("glove", "3A2A1E")))
        lx = 0.48 * sx
        ul = chain("ul", [B(lx, -0.45, 0), B(lx, -1.1, 0), B(lx, -1.8, 0)], [(0.55, 0.56), (0.5, 0.52), (0.42, 0.44)], 2)
        out.append(piece(ul, s + "UpperLeg", "Trousers", "Fabric", c.get("pants", "4A4038")))
        ll = chain("ll", [B(lx, -1.55, -0.02), B(lx, -2.15, 0), B(lx, -2.78, 0)], [(0.45, 0.47), (0.42, 0.44), (0.38, 0.4)], 2)
        out.append(piece(ll, s + "LowerLeg", "Boot", "Leather", c.get("boot", "2E2016")))
        f = chain("f", [B(lx, -2.8, 0.3), B(lx, -2.86, -0.15), B(lx, -2.9, -0.6)], [(0.4, 0.26), (0.38, 0.2), (0.32, 0.14)], 2)
        out.append(piece(f, s + "Foot", "Boot", "Leather", c.get("boot", "2E2016")))
    return out


def cuirass(col, mat="Metal"):
    a = chain("cu", [B(0, -0.25, 0), B(0, 0.35, -0.03), B(0, 1.0, -0.05), B(0, 1.4, 0)],
              [(0.88, 0.57), (0.96, 0.61), (1.1, 0.65), (1.0, 0.56)], 2)
    return piece(a, "UpperTorso", "Cuirass", mat, col)


def tabard(col, length=0.9, tag="Tint"):
    obs = []
    for z in (-0.62, 0.62):
        p = box("tb", (0.95, 0.04, 1.4 + length), B(0, 0.5 - length / 2, z * 1.08), bevel=0.02)
        bake(p)
        obs.append(p)
    return piece(join(obs, "tab"), "UpperTorso", "Tabard" + tag, "Fabric", col)


def skirt(col, length=0.9, mat="Fabric", tag=""):
    s = chain("sk", [B(0, -0.2, 0), B(0, -0.3 - length, 0)], [(1.0, 0.62), (1.15, 0.74)], 2)
    return piece(s, "LowerTorso", "Skirt" + tag, mat, col)


def pauldrons(col, mat="Metal", big=1.0):
    def mk(s, sx):
        d = sphere("pd", 0.6 * big, B(1.4 * sx, 1.32, 0), scale=(1.05, 0.95, 0.62), subdiv=3)
        return piece(d, s + "UpperArm", "Pauldron", mat, col)
    return side(mk)


def bracers(col, mat="Metal"):
    return side(lambda s, sx: piece(cyl("br", 0.42, 0.62, B(1.45 * sx, -0.2, 0), verts=24, r2=0.36, bevel=0.03), s + "LowerArm", "Bracer", mat, col))


def greaves(col, mat="Metal"):
    return side(lambda s, sx: piece(chain("gr", [B(0.48 * sx, -1.62, -0.04), B(0.48 * sx, -2.55, -0.04)], [(0.5, 0.52), (0.44, 0.46)], 2), s + "LowerLeg", "Greave", mat, col))


def cape(col, length=2.6):
    c = box("cape", (1.9, 0.06, length), B(0, 1.3 - length / 2, 0.62), bevel=0.02)
    # flare the bottom and curve it
    for v in c.data.vertices:
        t = (1.3 - v.co.z) / length
        v.co.x *= 1 + 0.25 * t
        v.co.y += 0.25 * t * t
    return piece(c, "UpperTorso", "Cape", "Fabric", col)


def helm(kind, col, accent="8A1A1A"):
    out = []
    if kind == "kettle":
        dome = sphere("dome", 0.7, B(0, 2.15, 0), scale=(1, 1, 0.85), subdiv=3)
        brim = cyl("brim", 1.0, 0.06, B(0, 1.95, 0), rot=(math.radians(90), 0, 0), verts=32, r2=0.9)
        out.append(piece(join([dome, brim], "h"), "Head", "Helm", "Metal", col))
        mask = sphere("m", 0.6, B(0, 1.9, 0), scale=(1, 1, 0.95), subdiv=3)
        out.append(piece(mask, "Head", "Coif", "DiamondPlate", "5A5A5E"))
    elif kind == "great":
        h = chain("gh", [B(0, 1.4, 0), B(0, 2.65, 0)], [(0.68, 0.7), (0.62, 0.64)], 2)
        out.append(piece(h, "Head", "Helm", "Metal", col))
        slit = box("sl", (1.0, 0.1, 0.1), B(0, 2.15, -0.66), bevel=0.02)
        out.append(piece(slit, "Head", "Visor", "SmoothPlastic", "0A0A0A"))
        crest = chain("cr", [B(0, 2.7, 0.35), B(0, 3.05, -0.1), B(0, 2.75, -0.45)], [(0.06, 0.12), (0.08, 0.2), (0.05, 0.1)], 2)
        displace(crest, 0.02, 0.05, 3)
        out.append(piece(crest, "Head", "Plume", "Fabric", accent))
    elif kind == "horned":
        h = chain("hh", [B(0, 1.4, 0), B(0, 2.6, 0)], [(0.7, 0.72), (0.6, 0.62)], 2)
        out.append(piece(h, "Head", "Helm", "Metal", col))
        slit = box("sl", (0.9, 0.08, 0.12), B(0, 2.1, -0.68), bevel=0.02)
        out.append(piece(slit, "Head", "VisorGlow", "Neon", "FF3A1A"))
        horns = []
        for sx in (1, -1):
            hn = chain("hn", [B(0.5 * sx, 2.4, 0), B(1.0 * sx, 2.75, 0.1), B(1.15 * sx, 3.35, -0.1)], [0.16, 0.1, 0.01], 2)
            bake(hn)
            horns.append(hn)
        out.append(piece(join(horns, "hns"), "Head", "Horns", "Marble", "2A2220"))
    elif kind == "hood":
        hd = sphere("hood", 0.7, B(0, 2.05, 0.05), scale=(1, 1.08, 1.02), subdiv=3)
        # open the face: push front vertices back to form a recess
        for v in hd.data.vertices:
            if v.co.y < -0.35 and abs(v.co.x) < 0.42 and 1.65 < v.co.z < 2.35:
                v.co.y += 0.3
        out.append(piece(hd, "Head", "HoodTint", "Fabric", "3A2E28"))
        face = sphere("face", 0.5, B(0, 2.0, -0.12), scale=(0.9, 1.1, 0.9), subdiv=3)
        out.append(piece(face, "Head", "Shadow", "SmoothPlastic", "141210"))
        mask = chain("mk", [B(-0.42, 1.82, -0.38), B(0.42, 1.82, -0.38)], [(0.2, 0.2), (0.2, 0.2)], 2)
        out.append(piece(mask, "Head", "Scarf", "Fabric", "2A2A30"))
    elif kind == "cowl":
        hd = sphere("cowl", 0.74, B(0, 2.0, 0.18), scale=(1, 1.05, 0.95), subdiv=3)
        for v in hd.data.vertices:
            if v.co.y < -0.2:
                v.co.y = -0.2 + (v.co.y + 0.2) * 0.2
        out.append(piece(hd, "Head", "HoodTint", "Fabric", "5A4A3A"))
    return out


def husk_body():
    out = body_base(None, {"shirt": "221A16", "shirt_mat": "Basalt", "pants": "1E1714", "boot": "1A1412", "glove": "FF6A1A", "belt": "141010"})
    for o in out:
        if "Glove" in o.name:
            o.name = o.name.replace("Glove__Leather", "Ember__Neon")
            o.data.materials.clear()
            from lib import material
            o.data.materials.append(material("Neon", "FF6A1A"))
    cracks = chain("cr", [B(-0.3, 1.1, -0.6), B(0.1, 0.6, -0.62), B(-0.15, 0.0, -0.58)], [(0.06, 0.04)] * 3, 2)
    out.append(piece(cracks, "UpperTorso", "Ember", "Neon", "FF6A1A"))
    hd = sphere("hd", 0.62, B(0, 2.0, 0), scale=(0.95, 1.1, 1), subdiv=3)
    displace(hd, 0.06, 0.2, 3)
    out.append(piece(hd, "Head", "Char", "Basalt", "1E1714"))
    eyes = join([sphere("e", 0.09, B(0.22 * sx, 2.08, -0.55), subdiv=2) for sx in (1, -1)], "ey")
    out.append(piece(eyes, "Head", "EyesGlow", "Neon", "FFB040"))
    return out


OUTFITS = {
    "Outfit_Hero": lambda: body_base(None, {"shirt": "2E3A4A", "pants": "3A342E", "boot": "2A1C12"})
    + [cuirass("6A6E74", "Metal"), tabard("1E3550", 0.8, ""), cape("4A3624", 2.4)] + pauldrons("5E6268") + bracers("4A4E52", "Leather")
    + greaves("5E6268") + helm("hood", "3A2E28"),
    "Outfit_RedPike": lambda: body_base(None, {"shirt": "5A5A5E", "shirt_mat": "DiamondPlate", "pants": "3A2A24"})
    + [tabard("8A1E1E", 0.9)] + pauldrons("4A4A4E", "Leather", 0.85) + helm("kettle", "5E5E62"),
    "Outfit_RedPikeArcher": lambda: body_base(None, {"shirt": "6A3020", "shirt_mat": "Leather", "pants": "3A2A24"})
    + [skirt("5A1A16", 0.6, "Fabric")] + bracers("3A2418", "Leather") + helm("hood", "6E1A16"),
    "Outfit_Captain": lambda: body_base(None, {"shirt": "3A3A3E", "shirt_mat": "DiamondPlate", "pants": "2A1E1A"})
    + [cuirass("4A1414"), tabard("6E1010", 1.1), cape("5A0E0E", 2.8)] + pauldrons("3A3A3E", "Metal", 1.2) + bracers("3A3A3E")
    + greaves("3A3A3E") + helm("great", "4A4A4E", "8A1010"),
    "Outfit_Guard": lambda: body_base(None, {"shirt": "5A5A5E", "shirt_mat": "DiamondPlate", "pants": "2E2E3A"})
    + [tabard("26407A", 0.9), cuirass("7A7E84")] + pauldrons("6A6E74") + helm("kettle", "7A7E84"),
    "Outfit_Villager": lambda: body_base(None, {"shirt": "A08A66", "shirt_tag": "Tint", "pants": "5A4A3A", "boot": "3A2A1E"})
    + [skirt("8A7456", 0.5, "Fabric", "Tint")],
    "Outfit_Elder": lambda: body_base(None, {"shirt": "6A5A7A", "shirt_tag": "Tint", "pants": "4A4038"})
    + [skirt("5A4A6A", 2.0, "Fabric", "Tint"), cape("3A3040", 2.6)] + helm("cowl", "4A3A5A"),
    "Outfit_Husk": husk_body,
    "Outfit_Warden": lambda: body_base(None, {"shirt": "3A5A60", "shirt_mat": "Slate", "pants": "2A3A3E", "boot": "2A3A3E", "glove": "3A5A60"})
    + [cuirass("4A6A70", "Slate"), skirt("2E4448", 0.8, "Slate")] + pauldrons("5A8088", "Rock", 1.5) + bracers("4A6A70", "Slate")
    + greaves("4A6A70", "Slate") + helm("great", "4A6A70", "1E8A8A"),
    "Outfit_Varr": lambda: body_base(None, {"shirt": "1A1616", "shirt_mat": "DiamondPlate", "pants": "140E0E", "boot": "140E0E", "glove": "1A1414"})
    + [cuirass("1E1818"), cape("6A0A0A", 3.0), skirt("2A1010", 1.0, "Metal")] + pauldrons("241C1C", "Metal", 1.4) + bracers("241C1C")
    + greaves("241C1C") + helm("horned", "1E1818"),
}

KEEP_HEAD = {"Outfit_Villager"}


def weapons():
    out = {}

    def sword(scale=1.0, col="B8BCC4"):
        blade = skin("bl", [(0, 0, 0.0), (0, 0, 3.0 * scale), (0, 0, 3.35 * scale)], [(0, 1), (1, 2)], [(0.14, 0.03), (0.12, 0.025), (0.01, 0.01)], 1)
        guard = box("gd", (0.9 * scale, 0.14, 0.12), (0, 0, -0.05), bevel=0.03)
        grip = cyl("gp", 0.07, 0.8 * scale, (0, 0, -0.5 * scale), verts=12)
        pom = sphere("pm", 0.12, (0, 0, -0.95 * scale), subdiv=2)
        return [finish(blade, "Blade", "Metal", col), finish(guard, "Guard", "Metal", "6A5A3A"),
                finish(grip, "Grip", "Leather", "3A2418"), finish(pom, "Pommel", "Metal", "6A5A3A")]
    out["Weapon_Sword"] = sword
    out["Weapon_Greatsword"] = lambda: sword(1.5, "8A8E96")

    def halberd():
        shaft = cyl("sh", 0.08, 6.0, (0, 0, 1.0), verts=12)
        axe = skin("ax", [(0, 0, 3.6), (0.0, 0.7, 3.5)], [(0, 1)], [(0.03, 0.5), (0.03, 0.7)], 1)
        spike = cyl("sp", 0.1, 1.0, (0, 0, 4.4), r2=0.0, verts=12)
        return [finish(shaft, "Shaft", "Wood", "3A2418"), finish(join([axe, spike], "hd"), "Blade", "Metal", "5A5A60")]
    out["Weapon_Halberd"] = halberd
    return out
