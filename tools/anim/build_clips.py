"""Lanternfall R15 animation clips: one source of truth for
  - src/shared/AnimClips.luau       (played procedurally in game, no upload needed)
  - assets/animations/<Clip>.rbxmx  (KeyframeSequences: right-click > Save to Roblox to get an animation id,
                                     then paste it in src/shared/Config/Animations.luau so other players see it too)

Angles are degrees, applied as CFrame.Angles(rx, ry, rz) on the joint's Transform:
  shoulder/hip  rx+ swings the limb forward/up, rz+ moves a RIGHT limb outward (LEFT limb: rz-)
  with rx=90, rz=phi points an arm horizontally (phi>0 to the right, phi<0 across to the left)
  elbow rx+ bends the forearm up, knee rx- bends the shin back, waist ry+ turns the chest left
  wrist rx-70 makes a held sword continue the line of the arm.
Run: python3 tools/anim/build_clips.py
"""
import math
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

# joint name -> the R15 part that owns that Motor6D (Pose name in a KeyframeSequence)
JOINT_PART = {
    "Root": "LowerTorso", "Waist": "UpperTorso", "Neck": "Head",
    "RightShoulder": "RightUpperArm", "RightElbow": "RightLowerArm", "RightWrist": "RightHand",
    "LeftShoulder": "LeftUpperArm", "LeftElbow": "LeftLowerArm", "LeftWrist": "LeftHand",
    "RightHip": "RightUpperLeg", "RightKnee": "RightLowerLeg", "RightAnkle": "RightFoot",
    "LeftHip": "LeftUpperLeg", "LeftKnee": "LeftLowerLeg", "LeftAnkle": "LeftFoot",
}
PARENT = {
    "LowerTorso": "HumanoidRootPart", "UpperTorso": "LowerTorso", "Head": "UpperTorso",
    "RightUpperArm": "UpperTorso", "RightLowerArm": "RightUpperArm", "RightHand": "RightLowerArm",
    "LeftUpperArm": "UpperTorso", "LeftLowerArm": "LeftUpperArm", "LeftHand": "LeftLowerArm",
    "RightUpperLeg": "LowerTorso", "RightLowerLeg": "RightUpperLeg", "RightFoot": "RightLowerLeg",
    "LeftUpperLeg": "LowerTorso", "LeftLowerLeg": "LeftUpperLeg", "LeftFoot": "LeftLowerLeg",
}

REST = {}
SWORD = {"RightWrist": (-70, 0, 0), "RightElbow": (15, 0, 0)}


def k(t, pose, ease="Cubic"):
    return (t, pose, ease)


def merge(*ds):
    out = {}
    for d in ds:
        out.update(d)
    return out


# Riding: thighs forward and apart around the mount, shins down, hands on the reins.
SEAT = {"RightHip": (82, 0, 22), "LeftHip": (82, 0, -22), "RightKnee": (-88, 0, 0), "LeftKnee": (-88, 0, 0),
        "RightAnkle": (15, 0, 0), "LeftAnkle": (15, 0, 0),
        "RightShoulder": (38, 0, 8), "LeftShoulder": (38, 0, -8), "RightElbow": (55, 0, 0), "LeftElbow": (55, 0, 0)}


def seat(lean=8, bob=0.0, extra=None):
    p = merge(SEAT, {"Waist": (lean, 0, 0), "Neck": (-lean * 0.6, 0, 0), "Root": ((0, bob, 0), (0, 0, 0))})
    if extra:
        p.update(extra)
    return p


CLIPS = {
    # ---- player sword combo (fast, readable)
    "Light1": {"len": 0.5, "keys": [
        k(0.0, REST),
        k(0.12, merge(SWORD, {"RightShoulder": (90, 0, 75), "Waist": (0, -35, 0), "LeftShoulder": (20, 0, -15)})),
        k(0.24, merge(SWORD, {"RightShoulder": (88, 0, -45), "Waist": (5, 28, 0), "LeftShoulder": (10, 0, -25)}), "Quad"),
        k(0.5, REST)]},
    "Light2": {"len": 0.5, "keys": [
        k(0.0, REST),
        k(0.12, merge(SWORD, {"RightShoulder": (90, 0, -55), "RightElbow": (60, 0, 0), "Waist": (0, 32, 0)})),
        k(0.24, merge(SWORD, {"RightShoulder": (85, 0, 70), "RightElbow": (5, 0, 0), "Waist": (5, -30, 0)}), "Quad"),
        k(0.5, REST)]},
    "Light3": {"len": 0.55, "keys": [
        k(0.0, REST),
        k(0.15, merge(SWORD, {"RightShoulder": (165, 0, 10), "RightElbow": (40, 0, 0), "Waist": (-12, -10, 0), "LeftShoulder": (40, 0, -10)})),
        k(0.27, merge(SWORD, {"RightShoulder": (35, 0, 0), "Waist": (22, 0, 0), "RightHip": (25, 0, 0), "RightKnee": (-30, 0, 0)}), "Quad"),
        k(0.55, REST)]},
    "Light4": {"len": 0.6, "keys": [
        k(0.0, REST),
        k(0.16, merge(SWORD, {"RightShoulder": (55, 0, 15), "RightElbow": (95, 0, 0), "Waist": (0, -35, 0), "LeftShoulder": (60, 0, -20),
                              "LeftHip": (30, 0, 0), "LeftKnee": (-35, 0, 0)})),
        k(0.28, merge(SWORD, {"RightShoulder": (92, 0, 0), "RightElbow": (0, 0, 0), "RightWrist": (-90, 0, 0), "Waist": (12, 25, 0),
                              "Root": ((0, -0.3, -0.8), (0, 0, 0)), "LeftHip": (45, 0, 0), "LeftKnee": (-50, 0, 0), "RightHip": (-20, 0, 0)}), "Quad"),
        k(0.6, REST)]},
    "Heavy": {"len": 0.9, "keys": [
        k(0.0, REST),
        k(0.35, merge(SWORD, {"RightShoulder": (175, 0, -12), "LeftShoulder": (170, 0, 12), "RightElbow": (35, 0, 0), "LeftElbow": (35, 0, 0),
                              "Waist": (-20, 0, 0), "Neck": (10, 0, 0)})),
        k(0.48, merge(SWORD, {"RightShoulder": (40, 0, -15), "LeftShoulder": (40, 0, 15), "Waist": (32, 0, 0), "Root": ((0, -0.6, -0.4), (0, 0, 0)),
                              "RightHip": (40, 0, 0), "RightKnee": (-55, 0, 0), "LeftHip": (-15, 0, 0), "LeftKnee": (-25, 0, 0)}), "Quad"),
        k(0.9, REST)]},
    "Finisher": {"len": 1.0, "keys": [
        k(0.0, REST),
        k(0.4, merge(SWORD, {"RightShoulder": (175, 0, 0), "LeftShoulder": (175, 0, 0), "RightWrist": (110, 0, 0), "Waist": (-15, 0, 0)})),
        k(0.55, merge(SWORD, {"RightShoulder": (60, 0, -10), "LeftShoulder": (60, 0, 10), "RightWrist": (110, 0, 0), "Waist": (40, 0, 0),
                              "Root": ((0, -1.2, 0), (0, 0, 0)), "RightHip": (70, 0, 0), "RightKnee": (-100, 0, 0), "LeftHip": (10, 0, 0), "LeftKnee": (-80, 0, 0)}), "Quad"),
        k(1.0, REST)]},
    "Dodge": {"len": 0.45, "keys": [
        k(0.0, REST),
        k(0.15, {"Waist": (30, 0, 0), "Root": ((0, -1.0, 0), (20, 0, 0)), "RightHip": (70, 0, 0), "LeftHip": (40, 0, 0),
                 "RightKnee": (-90, 0, 0), "LeftKnee": (-70, 0, 0), "RightShoulder": (60, 0, 20), "LeftShoulder": (60, 0, -20)}),
        k(0.45, REST)]},
    "Block": {"len": 0.2, "loop": True, "keys": [
        k(0.0, merge(SWORD, {"RightShoulder": (100, 0, -35), "LeftShoulder": (95, 0, 30), "RightElbow": (60, 0, 0), "LeftElbow": (70, 0, 0),
                             "RightWrist": (-20, 0, 60), "Waist": (5, 10, 0), "RightHip": (15, 0, 0), "RightKnee": (-20, 0, 0)})),
        k(0.2, merge(SWORD, {"RightShoulder": (100, 0, -35), "LeftShoulder": (95, 0, 30), "RightElbow": (60, 0, 0), "LeftElbow": (70, 0, 0),
                             "RightWrist": (-20, 0, 60), "Waist": (5, 10, 0), "RightHip": (15, 0, 0), "RightKnee": (-20, 0, 0)}))]},
    "Grab": {"len": 0.3, "keys": [
        k(0.0, REST),
        k(0.15, {"RightShoulder": (88, 0, -10), "LeftShoulder": (88, 0, 10), "RightElbow": (25, 0, 0), "LeftElbow": (25, 0, 0), "Waist": (15, 0, 0)}),
        k(0.3, {"RightShoulder": (75, 0, -15), "LeftShoulder": (75, 0, 15), "RightElbow": (60, 0, 0), "LeftElbow": (60, 0, 0), "Waist": (5, 0, 0)})]},
    "BowDraw": {"len": 0.5, "keys": [
        k(0.0, REST),
        k(0.5, {"LeftShoulder": (90, 0, -5), "LeftElbow": (5, 0, 0), "RightShoulder": (90, 0, -25), "RightElbow": (125, 0, 0),
                "Waist": (0, 55, 0), "Neck": (0, -50, 0), "RightHip": (0, 0, 10), "LeftHip": (0, 0, -10)})]},
    "Climb": {"len": 0.8, "loop": True, "keys": [
        k(0.0, {"RightShoulder": (160, 0, 15), "LeftShoulder": (110, 0, -15), "RightHip": (50, 0, 0), "RightKnee": (-70, 0, 0), "LeftHip": (10, 0, 0)}),
        k(0.4, {"RightShoulder": (110, 0, 15), "LeftShoulder": (160, 0, -15), "LeftHip": (50, 0, 0), "LeftKnee": (-70, 0, 0), "RightHip": (10, 0, 0)}),
        k(0.8, {"RightShoulder": (160, 0, 15), "LeftShoulder": (110, 0, -15), "RightHip": (50, 0, 0), "RightKnee": (-70, 0, 0), "LeftHip": (10, 0, 0)})]},
    "Glide": {"len": 1.0, "loop": True, "keys": [
        k(0.0, {"RightShoulder": (10, 0, 85), "LeftShoulder": (10, 0, -85), "Waist": (-10, 0, 0), "RightHip": (-10, 0, 5), "LeftHip": (-10, 0, -5), "RightKnee": (-20, 0, 0), "LeftKnee": (-20, 0, 0)}),
        k(0.5, {"RightShoulder": (10, 0, 80), "LeftShoulder": (10, 0, -80), "Waist": (-8, 0, 0), "RightHip": (-12, 0, 5), "LeftHip": (-12, 0, -5), "RightKnee": (-25, 0, 0), "LeftKnee": (-25, 0, 0)}),
        k(1.0, {"RightShoulder": (10, 0, 85), "LeftShoulder": (10, 0, -85), "Waist": (-10, 0, 0), "RightHip": (-10, 0, 5), "LeftHip": (-10, 0, -5), "RightKnee": (-20, 0, 0), "LeftKnee": (-20, 0, 0)})]},
    # ---- riding
    "Ride": {"len": 1.2, "loop": True, "keys": [k(0.0, seat(8, 0.0)), k(0.6, seat(10, -0.12)), k(1.2, seat(8, 0.0))]},
    "Gallop": {"len": 0.45, "loop": True, "keys": [
        k(0.0, seat(24, 0.0, {"Neck": (-18, 0, 0)})), k(0.22, seat(30, -0.35, {"Neck": (-22, 0, 0)}), "Quad"), k(0.45, seat(24, 0.0, {"Neck": (-18, 0, 0)}))]},
    "Fly": {"len": 1.6, "loop": True, "keys": [k(0.0, seat(18, 0.0)), k(0.8, seat(20, 0.25)), k(1.6, seat(18, 0.0))]},
    "MountedSlash": {"len": 0.6, "keys": [
        k(0.0, seat(10)),
        k(0.15, seat(5, 0, merge(SWORD, {"RightShoulder": (170, 0, 30), "Waist": (-5, -30, 0)}))),
        k(0.3, seat(25, 0, merge(SWORD, {"RightShoulder": (50, 0, 60), "Waist": (25, 30, 15)})), "Quad"),
        k(0.6, seat(10))]},
    # ---- enemies (humanoid)
    "EnemyMelee": {"len": 1.0, "hit": 0.7, "keys": [
        k(0.0, REST),
        k(0.65, merge(SWORD, {"RightShoulder": (160, 0, 25), "RightElbow": (40, 0, 0), "Waist": (-10, -25, 0), "LeftShoulder": (30, 0, -20)})),
        k(0.78, merge(SWORD, {"RightShoulder": (45, 0, -20), "Waist": (20, 20, 0), "RightHip": (25, 0, 0), "RightKnee": (-30, 0, 0)}), "Quad"),
        k(1.0, REST)]},
    "EnemySweep": {"len": 1.0, "hit": 0.7, "keys": [
        k(0.0, REST),
        k(0.65, merge(SWORD, {"RightShoulder": (90, 0, 95), "Waist": (0, -60, 0), "Root": ((0, -0.4, 0), (0, 0, 0)), "RightKnee": (-30, 0, 0), "LeftKnee": (-30, 0, 0)})),
        k(0.8, merge(SWORD, {"RightShoulder": (88, 0, -60), "Waist": (5, 70, 0), "Root": ((0, -0.4, 0), (0, 0, 0))}), "Quad"),
        k(1.0, REST)]},
    "EnemySlam": {"len": 1.0, "hit": 0.7, "keys": [
        k(0.0, REST),
        k(0.62, merge(SWORD, {"RightShoulder": (178, 0, -10), "LeftShoulder": (178, 0, 10), "Waist": (-22, 0, 0), "Root": ((0, 0.4, 0), (0, 0, 0))})),
        k(0.75, merge(SWORD, {"RightShoulder": (35, 0, -10), "LeftShoulder": (35, 0, 10), "Waist": (38, 0, 0), "Root": ((0, -1.0, 0), (0, 0, 0)),
                              "RightHip": (60, 0, 0), "RightKnee": (-80, 0, 0), "LeftHip": (20, 0, 0), "LeftKnee": (-60, 0, 0)}), "Quad"),
        k(1.0, REST)]},
    "EnemyCharge": {"len": 1.0, "loop": False, "keys": [
        k(0.0, REST),
        k(0.3, merge(SWORD, {"Waist": (30, 0, 0), "RightShoulder": (60, 0, 20), "LeftShoulder": (60, 0, -20), "RightHip": (40, 0, 0), "RightKnee": (-50, 0, 0)})),
        k(1.0, merge(SWORD, {"Waist": (30, 0, 0), "RightShoulder": (70, 0, 20), "LeftShoulder": (70, 0, -20), "RightHip": (40, 0, 0), "RightKnee": (-50, 0, 0)}))]},
    "EnemyShot": {"len": 1.0, "hit": 0.9, "keys": [
        k(0.0, REST),
        k(0.85, {"LeftShoulder": (90, 0, -5), "RightShoulder": (90, 0, -25), "RightElbow": (125, 0, 0), "Waist": (0, 55, 0), "Neck": (0, -50, 0)}),
        k(1.0, {"LeftShoulder": (90, 0, -5), "RightShoulder": (80, 0, 30), "RightElbow": (20, 0, 0), "Waist": (0, 55, 0), "Neck": (0, -50, 0)})]},
    "Stagger": {"len": 0.6, "keys": [
        k(0.0, REST),
        k(0.15, {"Waist": (-25, 15, 0), "Neck": (-20, 0, 0), "RightShoulder": (30, 0, 40), "LeftShoulder": (30, 0, -40), "Root": ((0, -0.2, 0.5), (-8, 0, 0))}),
        k(0.6, REST)]},
}


def norm(pose):
    """joint -> (pos(x,y,z), rot(rx,ry,rz))"""
    out = {}
    for j, v in pose.items():
        if isinstance(v[0], tuple):
            out[j] = (v[0], v[1])
        else:
            out[j] = ((0, 0, 0), v)
    return out


def lua_num(x):
    return ("%.3f" % x).rstrip("0").rstrip(".") if x != int(x) else str(int(x))


def write_luau():
    lines = ["--!nonstrict", "-- GENERATED by tools/anim/build_clips.py. R15 keyframe clips played in game by shared/AnimPlayer.",
             "-- Each key: T (seconds), E (easing), J = { [jointName] = { pos, rot (degrees) } }.", "return {"]
    for name, c in CLIPS.items():
        joints = sorted({j for (_, p, _) in c["keys"] for j in p})
        lines.append(f"\t{name} = {{ Length = {lua_num(c['len'])}, Looped = {'true' if c.get('loop') else 'false'}, Hit = {lua_num(c.get('hit', 0))}, Keys = {{")
        for t, pose, ease in c["keys"]:
            n = norm(pose)
            js = []
            for j in joints:
                p, r = n.get(j, ((0, 0, 0), (0, 0, 0)))
                js.append(f"{j} = {{ Vector3.new({', '.join(lua_num(x) for x in p)}), Vector3.new({', '.join(lua_num(x) for x in r)}) }}")
            lines.append(f"\t\t{{ T = {lua_num(t)}, E = \"{ease}\", J = {{ {', '.join(js)} }} }},")
        lines.append("\t} },")
    lines.append("}")
    path = os.path.join(ROOT, "src", "shared", "AnimClips.luau")
    open(path, "w").write("\n".join(lines) + "\n")


def cframe_xml(pos, rot):
    rx, ry, rz = (math.radians(a) for a in rot)
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    # CFrame.Angles(rx, ry, rz) = Rx * Ry * Rz
    m = [[cy * cz, -cy * sz, sy],
         [cx * sz + sx * sy * cz, cx * cz - sx * sy * sz, -sx * cy],
         [sx * sz - cx * sy * cz, sx * cz + cx * sy * sz, cx * cy]]
    vals = list(pos) + [m[0][0], m[0][1], m[0][2], m[1][0], m[1][1], m[1][2], m[2][0], m[2][1], m[2][2]]
    tags = ["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]
    return "".join(f"<{t}>{v:.6f}</{t}>" for t, v in zip(tags, vals))


EASE = {"Cubic": ("Cubic", "InOut"), "Quad": ("Cubic", "Out"), "Linear": ("Linear", "In")}


def write_rbxmx():
    out_dir = os.path.join(ROOT, "assets", "animations")
    os.makedirs(out_dir, exist_ok=True)
    ref = [0]

    def nref():
        ref[0] += 1
        return f"RBX{ref[0]:08d}"
    for name, c in CLIPS.items():
        joints = sorted({j for (_, p, _) in c["keys"] for j in p})
        parts_used = {JOINT_PART[j] for j in joints}
        # include ancestors so the hierarchy is complete
        needed = set()
        for p in parts_used:
            while p != "HumanoidRootPart":
                needed.add(p)
                p = PARENT[p]
        kf_xml = []
        for t, pose, ease in c["keys"]:
            n = norm(pose)
            by_part = {JOINT_PART[j]: v for j, v in n.items()}
            style, direction = EASE.get(ease, ("Cubic", "InOut"))

            def pose_xml(part):
                pos, rot = by_part.get(part, ((0, 0, 0), (0, 0, 0)))
                kids = "".join(pose_xml(ch) for ch in sorted(needed) if PARENT[ch] == part)
                weight = 1 if part in by_part or part in needed else 0
                es = {"Linear": 0, "Constant": 2, "Elastic": 3, "Cubic": 4, "Bounce": 5}.get(style, 4)
                ed = {"In": 0, "Out": 1, "InOut": 2}[direction]
                return (f'<Item class="Pose" referent="{nref()}"><Properties><string name="Name">{part}</string>'
                        f'<CoordinateFrame name="CFrame">{cframe_xml(pos, rot)}</CoordinateFrame>'
                        f'<token name="EasingDirection">{ed}</token><token name="EasingStyle">{es}</token>'
                        f'<float name="Weight">{weight}</float></Properties>{kids}</Item>')
            root = (f'<Item class="Pose" referent="{nref()}"><Properties><string name="Name">HumanoidRootPart</string>'
                    f'<CoordinateFrame name="CFrame">{cframe_xml((0, 0, 0), (0, 0, 0))}</CoordinateFrame><float name="Weight">0</float></Properties>'
                    + pose_xml("LowerTorso") + "</Item>")
            kf_xml.append(f'<Item class="Keyframe" referent="{nref()}"><Properties><string name="Name">Keyframe</string>'
                          f'<float name="Time">{t:.4f}</float></Properties>{root}</Item>')
            if c.get("hit") and abs(t - c["hit"]) < 1e-6:
                pass
        markers = ""
        if c.get("hit"):
            markers = (f'<Item class="Keyframe" referent="{nref()}"><Properties><string name="Name">Hit</string>'
                       f'<float name="Time">{c["hit"]:.4f}</float></Properties></Item>')
        xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
               'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
               f'<Item class="KeyframeSequence" referent="{nref()}"><Properties><string name="Name">{name}</string>'
               f'<bool name="Loop">{"true" if c.get("loop") else "false"}</bool><token name="Priority">2</token></Properties>'
               + "".join(kf_xml) + "</Item></roblox>")
        open(os.path.join(out_dir, name + ".rbxmx"), "w").write(xml)


if __name__ == "__main__":
    write_luau()
    write_rbxmx()
    print("clips:", ", ".join(CLIPS))
