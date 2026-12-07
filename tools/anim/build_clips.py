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
ALL = ["Root", "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist",
       "RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle"]
# Signs (checked against CFrame.Angles on R15 joints): for the TORSO and HEAD, rx+ tilts BACK, so a forward lean is
# a negative Waist rx. For limbs hanging down, rx+ swings them forward. Use lean()/look() so it reads naturally.
SWORD = {"RightWrist": (-70, 0, 0), "RightElbow": (15, 0, 0)}


def k(t, pose, ease="Cubic"):
    return (t, pose, ease)


def merge(*ds):
    out = {}
    for d in ds:
        out.update(d)
    return out


def full(p):
    """Key every joint (zeros where unset) so a locomotion clip fully replaces Roblox's default animation."""
    return merge({j: (0, 0, 0) for j in ALL}, p)


def lean(fwd=0.0, turn=0.0, roll=0.0):
    return {"Waist": (-fwd, turn, roll)}


def look(down=0.0, turn=0.0):
    return {"Neck": (-down, turn, 0)}


def root(x=0.0, y=0.0, z=0.0, pitch=0.0, yaw=0.0, roll=0.0):
    """pitch+ = whole body tips forward."""
    return {"Root": ((x, y, z), (-pitch, yaw, roll))}


def arms(r, l, re=0, le=0):
    """r/l = (forward, outward) degrees for each upper arm; re/le = elbow bend."""
    return {"RightShoulder": (r[0], 0, r[1]), "LeftShoulder": (l[0], 0, -l[1]), "RightElbow": (re, 0, 0), "LeftElbow": (le, 0, 0)}


def legs(rh, rk, lh, lk, ra=0, la=0, spread=0):
    """hip = forward swing, knee = bend (positive number = bent), ankle = toe up."""
    return {"RightHip": (rh, 0, spread), "RightKnee": (-rk, 0, 0), "RightAnkle": (ra, 0, 0),
            "LeftHip": (lh, 0, -spread), "LeftKnee": (-lk, 0, 0), "LeftAnkle": (la, 0, 0)}


# ---------------------------------------------------------------------------------------------- locomotion
def idle_pose(breath):
    return full(merge(arms((4, 7 + breath * 2), (4, 7 + breath * 2), 12, 12), legs(0, 2, 0, 2, spread=4),
                      lean(-1.5 * breath), look(1.5 * breath), root(y=-0.03 * breath)))


def guard_pose(breath):
    return full(merge(SWORD, arms((35, 14), (28, 18), 50 + breath * 3, 65), {"RightWrist": (-60, 0, 0)},
                      legs(-6, 22, 26, 26, ra=-6, la=8, spread=7), lean(6 - breath, 22), look(0, -20),
                      root(y=-0.35 - 0.05 * breath, yaw=-10)))


def walk_pose(phase):
    """phase 0: right foot forward; 1: passing (left leg lifting); mirrored for the other half."""
    if phase == 0:
        return full(merge(arms((-16, 5), (18, 5), 12, 18), legs(24, 4, -18, 14, ra=8, la=-10), lean(3, -5), look(-1, 5), root(y=-0.05)))
    if phase == 1:
        return full(merge(arms((0, 5), (2, 5), 14, 14), legs(-2, 6, 12, 42, la=10), lean(3, 0), root(y=0.1)))
    if phase == 2:
        return full(merge(arms((18, 5), (-16, 5), 18, 12), legs(-18, 14, 24, 4, ra=-10, la=8), lean(3, 5), look(-1, -5), root(y=-0.05)))
    return full(merge(arms((2, 5), (0, 5), 14, 14), legs(12, 42, -2, 6, ra=10), lean(3, 0), root(y=0.1)))


def run_pose(phase, big=1.0, tilt=9):
    s = big
    if phase == 0:
        return full(merge(arms((-42 * s, 8), (46 * s, 8), 75, 85), legs(42 * s, 15, -32 * s, 40, ra=10, la=-20), lean(tilt, -9), look(-tilt * 0.6, 9), root(y=-0.18)))
    if phase == 1:
        return full(merge(arms((-5, 8), (8, 8), 80, 80), legs(-8, 20, 30 * s, 95 * s, la=15), lean(tilt, 0), look(-tilt * 0.6), root(y=0.22)))
    if phase == 2:
        return full(merge(arms((46 * s, 8), (-42 * s, 8), 85, 75), legs(-32 * s, 40, 42 * s, 15, ra=-20, la=10), lean(tilt, 9), look(-tilt * 0.6, -9), root(y=-0.18)))
    return full(merge(arms((8, 8), (-5, 8), 80, 80), legs(30 * s, 95 * s, -8, 20, ra=15), lean(tilt, 0), look(-tilt * 0.6), root(y=0.22)))


def cycle(fn, length, **kw):
    q = length / 4
    return [k(0, fn(0, **kw)), k(q, fn(1, **kw), "Linear"), k(2 * q, fn(2, **kw)), k(3 * q, fn(3, **kw), "Linear"), k(length, fn(0, **kw))]


# ---------------------------------------------------------------------------------------------- riding
SEAT = merge(legs(80, 85, 80, 85, ra=15, la=15, spread=24), arms((40, 8), (40, 8), 55, 55))


def seat(fwd=6, bob=0.0, extra=None, roll=0.0):
    p = full(merge(SEAT, lean(fwd), look(-fwd * 0.7), root(y=bob, roll=roll)))
    if extra:
        p.update(extra)
    return p


CLIPS = {
    # ---- locomotion (priority 0: actions layer on top; arms keep swinging under an upper-body attack)
    "Idle": {"len": 3.2, "loop": True, "prio": 0, "keys": [k(0, idle_pose(0)), k(1.6, idle_pose(1), "Linear"), k(3.2, idle_pose(0))]},
    "IdleCombat": {"len": 1.8, "loop": True, "prio": 0, "keys": [k(0, guard_pose(0)), k(0.9, guard_pose(1)), k(1.8, guard_pose(0))]},
    "Walk": {"len": 1.0, "loop": True, "prio": 0, "keys": cycle(walk_pose, 1.0)},
    "Run": {"len": 0.66, "loop": True, "prio": 0, "keys": cycle(run_pose, 0.66)},
    "Sprint": {"len": 0.54, "loop": True, "prio": 0, "keys": cycle(run_pose, 0.54, big=1.3, tilt=17)},
    "Jump": {"len": 0.3, "prio": 0, "keys": [
        k(0, full(merge(arms((10, 10), (10, 10), 20, 20), legs(10, 25, 10, 25), lean(6)))),
        k(0.3, full(merge(arms((35, 28), (25, 32), 35, 30), legs(38, 70, 14, 30, ra=-15, la=-10), lean(-4), look(-6))))]},
    "Fall": {"len": 1.2, "loop": True, "prio": 0, "keys": [
        k(0, full(merge(arms((45, 55), (30, 62), 30, 25), legs(20, 30, -5, 15, ra=-20, la=-20), lean(-6), look(-8)))),
        k(0.6, full(merge(arms((30, 62), (45, 55), 25, 30), legs(-5, 15, 20, 30, ra=-20, la=-20), lean(-4), look(-8)))),
        k(1.2, full(merge(arms((45, 55), (30, 62), 30, 25), legs(20, 30, -5, 15, ra=-20, la=-20), lean(-6), look(-8))))]},
    "Land": {"len": 0.45, "prio": 2, "fadeOut": 0.2, "keys": [
        k(0, REST),
        k(0.08, merge(arms((30, 25), (30, 25), 40, 40), legs(50, 85, 45, 80), lean(22), look(-14), root(y=-0.9)), "Quad"),
        k(0.45, merge(arms((0, 5), (0, 5), 10, 10), legs(0, 0, 0, 0), lean(0), look(0), root()))]},

    # ---- player attacks. "hit" = strike time; CombatController stretches the clip so it lands with the server hit.
    "Light1": {"len": 0.55, "hit": 0.2, "keys": [
        k(0.0, REST),
        k(0.1, merge(SWORD, arms((85, 80), (25, 20), 35, 30), lean(0, -40), look(0, 25), legs(10, 15, -10, 15))),
        k(0.2, merge(SWORD, arms((88, -50), (-20, 30), 5, 30), {"RightElbow": (5, 0, 0)}, lean(8, 35), look(0, -20),
                     legs(-15, 10, 30, 35), root(y=-0.15, z=-0.5)), "Quad"),
        k(0.32, merge(SWORD, arms((70, -70), (-15, 30), 20, 30), lean(6, 45), look(0, -25), legs(-15, 10, 30, 35), root(y=-0.15, z=-0.5))),
        k(0.55, REST)]},
    "Light2": {"len": 0.55, "hit": 0.2, "keys": [
        k(0.0, REST),
        k(0.1, merge(SWORD, arms((80, -60), (15, 10), 80, 20), lean(0, 40), look(0, -25))),
        k(0.2, merge(SWORD, arms((110, 75), (-10, 25), 5, 25), {"RightElbow": (5, 0, 0)}, lean(6, -35), look(0, 20),
                     legs(30, 30, -10, 10), root(y=-0.1, z=-0.4)), "Quad"),
        k(0.32, merge(SWORD, arms((120, 85), (-10, 25), 10, 25), lean(4, -45), look(0, 25), legs(30, 30, -10, 10), root(y=-0.1, z=-0.4))),
        k(0.55, REST)]},
    "Light3": {"len": 0.65, "hit": 0.26, "keys": [
        k(0.0, REST),
        k(0.14, merge(SWORD, arms((170, 10), (160, 10), 50, 50), lean(-10), look(-6), root(y=0.1, z=0.2))),
        k(0.26, merge(SWORD, arms((40, -5), (40, 5), 5, 5), {"RightElbow": (5, 0, 0)}, lean(28), look(-15),
                      legs(45, 60, -25, 20), root(y=-0.6, z=-0.8)), "Quad"),
        k(0.42, merge(SWORD, arms((35, -5), (35, 5), 10, 10), lean(26), look(-14), legs(45, 60, -25, 20), root(y=-0.6, z=-0.8))),
        k(0.65, REST)]},
    "Light4": {"len": 0.6, "hit": 0.26, "keys": [
        k(0.0, REST),
        k(0.15, merge(SWORD, arms((50, 20), (70, 20), 100, 40), lean(0, -40), look(0, 30), legs(0, 0, 20, 30))),
        k(0.26, merge(SWORD, arms((92, 0), (-30, 20), 0, 20), {"RightWrist": (-90, 0, 0), "RightElbow": (0, 0, 0)}, lean(12, 25), look(-4, -20),
                      legs(-30, 15, 50, 55), root(y=-0.35, z=-1.1)), "Quad"),
        k(0.38, merge(SWORD, arms((90, 0), (-30, 20), 5, 20), {"RightWrist": (-90, 0, 0)}, lean(12, 25), legs(-30, 15, 50, 55), root(y=-0.35, z=-1.1))),
        k(0.6, REST)]},
    "Heavy": {"len": 1.0, "hit": 0.5, "keys": [
        k(0.0, REST),
        k(0.2, merge(SWORD, arms((40, 30), (40, 20), 50, 50), lean(4, -20), legs(10, 22, 10, 22), root(y=-0.3, z=0.2))),
        k(0.42, merge(SWORD, arms((175, -20), (165, 20), 40, 40), lean(-12, -35), look(6, 30), legs(-10, 10, 20, 25))),
        k(0.5, merge(SWORD, arms((35, -35), (45, -10), 10, 10), lean(32, 40), look(-18, -30), legs(-25, 25, 55, 70),
                     root(y=-0.8, z=-1.0)), "Quad"),
        k(0.66, merge(SWORD, arms((30, -40), (40, -10), 15, 15), lean(28, 48), look(-16, -32), legs(-25, 25, 55, 70), root(y=-0.8, z=-1.0))),
        k(1.0, REST)]},
    "Finisher": {"len": 1.1, "hit": 0.6, "keys": [
        k(0.0, REST),
        k(0.25, merge(SWORD, arms((-30, 20), (-30, 20), 30, 30), lean(15), legs(40, 70, 40, 70), root(y=-0.6))),
        k(0.45, merge(arms((175, 0), (175, 0), 20, 20), {"RightWrist": (110, 0, 0)}, lean(-10), look(8), legs(30, 60, 30, 60), root(y=1.2, z=-0.6))),
        k(0.6, merge(arms((60, -10), (60, 10), 10, 10), {"RightWrist": (110, 0, 0)}, lean(40), look(-25), legs(75, 100, 10, 85),
                     root(y=-1.3, z=-1.0)), "Quad"),
        k(0.85, merge(arms((55, -10), (55, 10), 15, 15), {"RightWrist": (110, 0, 0)}, lean(38), look(-22), legs(75, 100, 10, 85), root(y=-1.3, z=-1.0))),
        k(1.1, REST)]},

    # ---- defence & reactions
    "Dodge": {"len": 0.5, "fadeOut": 0.1, "keys": [  # forward roll
        k(0.0, REST),
        k(0.08, merge(arms((60, 20), (60, 20), 90, 90), legs(80, 110, 70, 110), lean(30), look(-30), root(y=-0.6, pitch=60))),
        k(0.18, merge(arms((60, 20), (60, 20), 90, 90), legs(100, 130, 100, 130), lean(35), look(-30), root(y=0.2, pitch=150)), "Linear"),
        k(0.28, merge(arms((60, 20), (60, 20), 90, 90), legs(100, 130, 100, 130), lean(35), look(-30), root(y=-0.2, pitch=240)), "Linear"),
        k(0.38, merge(arms((40, 20), (40, 20), 60, 60), legs(70, 100, 50, 80), lean(25), look(-20), root(y=-0.9, pitch=330))),
        k(0.5, REST)]},
    "Backstep": {"len": 0.42, "keys": [
        k(0.0, REST),
        k(0.1, merge(arms((35, 15), (35, 15), 40, 40), legs(-25, 30, 20, 30), lean(-10), look(8), root(y=-0.3, z=0.6, pitch=-10))),
        k(0.42, REST)]},
    "Block": {"len": 0.2, "loop": True, "keys": [
        k(0.0, merge(SWORD, arms((100, -35), (95, 30), 60, 70), {"RightWrist": (-20, 0, 60)}, lean(-4, 10), legs(15, 20, -5, 10))),
        k(0.2, merge(SWORD, arms((100, -35), (95, 30), 60, 70), {"RightWrist": (-20, 0, 60)}, lean(-4, 10), legs(15, 20, -5, 10)))]},
    "Parry": {"len": 0.45, "prio": 3, "keys": [
        k(0.0, merge(SWORD, arms((100, -35), (95, 30), 60, 70), {"RightWrist": (-20, 0, 60)})),
        k(0.07, merge(SWORD, arms((150, -40), (60, 30), 40, 50), {"RightWrist": (-20, 0, 75)}, lean(-6, 25), root(z=0.3)), "Quad"),
        k(0.45, REST)]},
    "GuardBreak": {"len": 0.8, "prio": 3, "keys": [
        k(0.0, REST),
        k(0.15, merge(arms((60, 80), (60, 80), 20, 20), lean(-20), look(-15), legs(-20, 25, 25, 25), root(y=-0.3, z=0.8, pitch=-10)), "Quad"),
        k(0.5, merge(arms((30, 50), (30, 50), 30, 30), lean(-10), look(-6), legs(-10, 20, 15, 20), root(y=-0.2, z=0.4))),
        k(0.8, REST)]},
    "Hurt": {"len": 0.35, "prio": 3, "keys": [
        k(0.0, REST),
        k(0.07, merge(lean(-12, 10), look(-12), {"RightShoulder": (20, 0, 25), "LeftShoulder": (20, 0, -25)}, root(z=0.25)), "Quad"),
        k(0.35, REST)]},
    "Stagger": {"len": 0.6, "prio": 3, "keys": [
        k(0.0, REST),
        k(0.15, merge(lean(-22, 15), look(-15), arms((30, 40), (30, 40), 20, 20), root(y=-0.2, z=0.5, pitch=-8)), "Quad"),
        k(0.6, REST)]},
    "LastStand": {"len": 1.2, "prio": 3, "keys": [
        k(0.0, REST),
        k(0.15, merge(arms((20, 30), (60, 10), 20, 80), legs(80, 110, -5, 80), lean(30), look(-25), root(y=-1.5))),
        k(0.8, merge(arms((20, 30), (60, 10), 20, 80), legs(80, 110, -5, 80), lean(25), look(10), root(y=-1.5))),
        k(1.2, REST)]},

    # ---- grabs, bow, skills
    "Grab": {"len": 0.3, "keys": [
        k(0.0, REST),
        k(0.15, merge(arms((88, -10), (88, -10), 25, 25), lean(15))),
        k(0.3, merge(arms((75, -15), (75, -15), 60, 60), lean(5)))]},
    "Throw": {"len": 0.55, "keys": [
        k(0.0, merge(arms((75, -15), (75, -15), 60, 60), lean(5))),
        k(0.15, merge(arms((100, 10), (100, 10), 30, 30), lean(-10, -30), legs(-10, 15, 10, 15))),
        k(0.28, merge(arms((110, 40), (110, 40), 0, 0), lean(20, 35), legs(-15, 10, 30, 35), root(y=-0.2, z=-0.6)), "Quad"),
        k(0.55, REST)]},
    "Slam": {"len": 0.6, "keys": [
        k(0.0, merge(arms((75, -15), (75, -15), 60, 60), lean(5))),
        k(0.15, merge(arms((170, 15), (170, 15), 30, 30), lean(-12), legs(0, 10, 0, 10), root(y=0.2))),
        k(0.3, merge(arms((40, 15), (40, 15), 10, 10), lean(40), look(-20), legs(50, 80, 40, 70), root(y=-1.0, z=-0.4)), "Quad"),
        k(0.6, REST)]},
    "BowDraw": {"len": 0.5, "keys": [
        k(0.0, REST),
        k(0.5, merge({"LeftShoulder": (90, 0, -5), "LeftElbow": (5, 0, 0), "RightShoulder": (90, 0, -25), "RightElbow": (125, 0, 0)},
                     lean(0, 55), look(0, -50), {"RightHip": (0, 0, 10), "LeftHip": (0, 0, -10)}))]},
    "BowRelease": {"len": 0.4, "prio": 3, "keys": [
        k(0.0, merge({"LeftShoulder": (90, 0, -5), "LeftElbow": (5, 0, 0), "RightShoulder": (90, 0, -25), "RightElbow": (125, 0, 0)}, lean(0, 55), look(0, -50))),
        k(0.06, merge({"LeftShoulder": (92, 0, -5), "LeftElbow": (0, 0, 0), "RightShoulder": (85, 0, 60), "RightElbow": (40, 0, 0)}, lean(-3, 58), look(0, -52)), "Quad"),
        k(0.4, REST)]},
    "ChainThrow": {"len": 0.35, "keys": [
        k(0.0, REST),
        k(0.1, merge(arms((150, 25), (20, 15), 60, 20), lean(-6, -15))),
        k(0.2, merge(arms((105, 0), (30, 15), 0, 20), lean(6, 15)), "Quad"),
        k(0.35, merge(arms((110, 0), (40, 15), 5, 30), lean(4, 10)))]},
    "ChainPull": {"len": 0.6, "loop": True, "prio": 1, "keys": [
        k(0.0, merge(arms((120, 0), (110, 10), 10, 20), lean(-10), look(10), legs(-20, 40, 10, 60))),
        k(0.3, merge(arms((122, 0), (112, 10), 12, 22), lean(-12), look(12), legs(-15, 50, 15, 50))),
        k(0.6, merge(arms((120, 0), (110, 10), 10, 20), lean(-10), look(10), legs(-20, 40, 10, 60)))]},
    "SkyfallDive": {"len": 0.4, "prio": 1, "keys": [
        k(0.0, merge(arms((150, 10), (150, 10), 10, 10), legs(-10, 10, -10, 10), lean(10), look(-25), root(pitch=50))),
        k(0.4, merge(SWORD, arms((165, 5), (165, 5), 5, 5), legs(-15, 5, -15, 5), lean(10), look(-30), root(pitch=70)))]},
    "SkyfallLand": {"len": 0.8, "prio": 2, "keys": [
        k(0.0, merge(SWORD, arms((165, 5), (165, 5), 5, 5), lean(10), root(pitch=30))),
        k(0.07, merge(SWORD, arms((40, 10), (-30, 40), 10, 30), legs(80, 120, 10, 95, spread=8), lean(35), look(-30), root(y=-1.6)), "Quad"),
        k(0.5, merge(SWORD, arms((40, 10), (-30, 40), 10, 30), legs(80, 120, 10, 95, spread=8), lean(30), look(-20), root(y=-1.5))),
        k(0.8, REST)]},
    "Mantle": {"len": 0.4, "prio": 2, "keys": [
        k(0.0, merge(arms((160, 15), (160, 15), 30, 30), legs(40, 60, 10, 20))),
        k(0.18, merge(arms((40, 20), (40, 20), 90, 90), legs(70, 100, 20, 40), lean(25), look(-15), root(y=-0.4)), "Quad"),
        k(0.4, REST)]},
    "Whistle": {"len": 1.0, "prio": 2, "keys": [
        k(0.0, REST),
        k(0.18, merge({"RightShoulder": (60, 0, -30), "RightElbow": (140, 0, 0), "RightWrist": (0, 0, 0)}, look(-8))),
        k(0.75, merge({"RightShoulder": (62, 0, -30), "RightElbow": (142, 0, 0), "RightWrist": (0, 0, 0)}, look(-12))),
        k(1.0, REST)]},
    "Mount": {"len": 0.45, "prio": 2, "keys": [
        k(0.0, merge(legs(30, 50, 30, 50), arms((40, 10), (40, 10), 30, 30), root(y=-0.5))),
        k(0.2, merge(legs(60, 90, 20, 30, spread=20), arms((60, 15), (60, 15), 40, 40), lean(15), root(y=0.6)), "Quad"),
        k(0.45, seat(6))]},
    "Dismount": {"len": 0.4, "prio": 2, "keys": [
        k(0.0, seat(6)),
        k(0.15, merge(legs(40, 50, 10, 20, spread=10), arms((50, 25), (50, 25), 30, 30), lean(10), root(y=0.4)), "Quad"),
        k(0.4, REST)]},

    # ---- traversal (priority 1: above locomotion, under attacks)
    "Climb": {"len": 0.8, "loop": True, "prio": 1, "keys": [
        k(0.0, full(merge(arms((165, 15), (115, 15), 25, 60), legs(55, 75, 10, 25), lean(4), look(10)))),
        k(0.4, full(merge(arms((115, 15), (165, 15), 60, 25), legs(10, 25, 55, 75), lean(4), look(10))), "Linear"),
        k(0.8, full(merge(arms((165, 15), (115, 15), 25, 60), legs(55, 75, 10, 25), lean(4), look(10))))]},
    "ClimbIdle": {"len": 2.4, "loop": True, "prio": 1, "keys": [
        k(0.0, full(merge(arms((150, 18), (145, 18), 40, 45), legs(35, 55, 25, 45), lean(3), look(6)))),
        k(1.2, full(merge(arms((148, 18), (143, 18), 44, 48), legs(36, 58, 26, 47), lean(4), look(4), root(y=-0.05)))),
        k(2.4, full(merge(arms((150, 18), (145, 18), 40, 45), legs(35, 55, 25, 45), lean(3), look(6))))]},
    "Glide": {"len": 1.6, "loop": True, "prio": 1, "keys": [
        k(0.0, full(merge(arms((10, 85), (10, 85), 5, 5), legs(-12, 22, -8, 18, spread=6), lean(4), look(-6), root(roll=-3)))),
        k(0.8, full(merge(arms((12, 80), (12, 80), 8, 8), legs(-8, 18, -12, 22, spread=6), lean(4), look(-6), root(roll=3, y=0.05)))),
        k(1.6, full(merge(arms((10, 85), (10, 85), 5, 5), legs(-12, 22, -8, 18, spread=6), lean(4), look(-6), root(roll=-3))))]},
    "GlideBankL": {"len": 0.2, "loop": True, "prio": 1, "keys": [
        k(0.0, merge(arms((10, 95), (14, 68), 5, 12), lean(4, 8, 6), look(-6, 12), root(roll=22))),
        k(0.2, merge(arms((10, 95), (14, 68), 5, 12), lean(4, 8, 6), look(-6, 12), root(roll=22)))]},
    "GlideBankR": {"len": 0.2, "loop": True, "prio": 1, "keys": [
        k(0.0, merge(arms((14, 68), (10, 95), 12, 5), lean(4, -8, -6), look(-6, -12), root(roll=-22))),
        k(0.2, merge(arms((14, 68), (10, 95), 12, 5), lean(4, -8, -6), look(-6, -12), root(roll=-22)))]},

    # ---- riding (priority 1)
    "RideIdle": {"len": 2.4, "loop": True, "prio": 1, "keys": [k(0.0, seat(3, 0.0)), k(1.2, seat(4, -0.04)), k(2.4, seat(3, 0.0))]},
    "Ride": {"len": 1.0, "loop": True, "prio": 1, "keys": [
        k(0.0, seat(6, 0.0, roll=-2)), k(0.25, seat(7, -0.08)), k(0.5, seat(6, 0.0, roll=2)), k(0.75, seat(7, -0.08)), k(1.0, seat(6, 0.0, roll=-2))]},
    "Trot": {"len": 0.6, "loop": True, "prio": 1, "keys": [
        k(0.0, seat(10, 0.12)), k(0.15, seat(11, -0.16), "Quad"), k(0.3, seat(10, 0.12)), k(0.45, seat(11, -0.16), "Quad"), k(0.6, seat(10, 0.12))]},
    "Gallop": {"len": 0.45, "loop": True, "prio": 1, "keys": [
        k(0.0, seat(24, 0.1, {"RightKnee": (-70, 0, 0), "LeftKnee": (-70, 0, 0), "RightShoulder": (50, 0, 8), "LeftShoulder": (50, 0, -8)})),
        k(0.22, seat(30, -0.3, {"RightShoulder": (45, 0, 8), "LeftShoulder": (45, 0, -8)}), "Quad"),
        k(0.45, seat(24, 0.1, {"RightKnee": (-70, 0, 0), "LeftKnee": (-70, 0, 0), "RightShoulder": (50, 0, 8), "LeftShoulder": (50, 0, -8)}))]},
    "Fly": {"len": 1.6, "loop": True, "prio": 1, "keys": [k(0.0, seat(18, 0.0)), k(0.8, seat(20, 0.25, roll=2)), k(1.6, seat(18, 0.0))]},
    "MountedSlash": {"len": 0.6, "hit": 0.3, "keys": [
        k(0.0, seat(10)),
        k(0.15, seat(5, 0, merge(SWORD, {"RightShoulder": (170, 0, 30)}, lean(5, -30)))),
        k(0.3, seat(25, 0, merge(SWORD, {"RightShoulder": (50, 0, 60)}, lean(25, 30, 15))), "Quad"),
        k(0.6, seat(10))]},
    "MountedCharge": {"len": 0.8, "keys": [
        k(0.0, seat(10)),
        k(0.2, seat(-12, 0.2, {"RightShoulder": (120, 0, 20), "LeftShoulder": (60, 0, -10)})),
        k(0.38, seat(32, -0.3, {"RightShoulder": (60, 0, 10), "LeftShoulder": (50, 0, -10)}), "Quad"),
        k(0.8, seat(10))]},
    "MountedBreath": {"len": 1.0, "keys": [
        k(0.0, seat(18)),
        k(0.2, seat(26, 0, {"RightShoulder": (100, 0, 10), "RightElbow": (0, 0, 0)})),
        k(0.8, seat(26, 0, {"RightShoulder": (102, 0, 12), "RightElbow": (0, 0, 0)})),
        k(1.0, seat(18))]},

    # ---- enemies (humanoid)
    "EnemyMelee": {"len": 1.0, "hit": 0.7, "keys": [
        k(0.0, REST),
        k(0.65, merge(SWORD, arms((160, 25), (30, 20), 40, 20), lean(-10, -25), legs(-5, 10, 15, 20))),
        k(0.78, merge(SWORD, arms((45, -20), (-10, 20), 15, 20), lean(20, 20), legs(25, 30, -10, 10), root(y=-0.2, z=-0.5)), "Quad"),
        k(1.0, REST)]},
    "EnemySweep": {"len": 1.0, "hit": 0.7, "keys": [
        k(0.0, REST),
        k(0.65, merge(SWORD, arms((90, 95), (20, 20), 15, 20), lean(0, -60), legs(10, 30, 10, 30), root(y=-0.4))),
        k(0.8, merge(SWORD, arms((88, -60), (20, 40), 15, 20), lean(5, 70), legs(10, 30, 10, 30), root(y=-0.4)), "Quad"),
        k(1.0, REST)]},
    "EnemySlam": {"len": 1.0, "hit": 0.7, "keys": [
        k(0.0, REST),
        k(0.62, merge(SWORD, arms((178, -10), (178, -10), 20, 20), lean(-22), root(y=0.4))),
        k(0.75, merge(SWORD, arms((35, -10), (35, -10), 10, 10), lean(38), look(-15), legs(60, 80, 20, 60), root(y=-1.0)), "Quad"),
        k(1.0, REST)]},
    "EnemyCharge": {"len": 1.0, "keys": [
        k(0.0, REST),
        k(0.3, merge(SWORD, arms((60, 20), (60, 20), 30, 30), lean(30), look(-15), legs(40, 50, -10, 20))),
        k(1.0, merge(SWORD, arms((70, 20), (70, 20), 30, 30), lean(30), look(-15), legs(40, 50, -10, 20)))]},
    "EnemyShot": {"len": 1.0, "hit": 0.9, "keys": [
        k(0.0, REST),
        k(0.85, merge({"LeftShoulder": (90, 0, -5), "RightShoulder": (90, 0, -25), "RightElbow": (125, 0, 0)}, lean(0, 55), look(0, -50))),
        k(1.0, merge({"LeftShoulder": (90, 0, -5), "RightShoulder": (80, 0, 30), "RightElbow": (20, 0, 0)}, lean(0, 55), look(0, -50)))]},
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
        lines.append(f"\t{name} = {{ Length = {lua_num(c['len'])}, Looped = {'true' if c.get('loop') else 'false'}, Hit = {lua_num(c.get('hit', 0))}, Priority = {c.get('prio', 2)}, FadeOut = {lua_num(c.get('fadeOut', 0.12))}, Keys = {{")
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
               f'<bool name="Loop">{"true" if c.get("loop") else "false"}</bool><token name="Priority">{ {0: 0, 1: 1, 2: 2, 3: 3}[c.get("prio", 2)] }</token></Properties>'
               + "".join(kf_xml) + "</Item></roblox>")
        open(os.path.join(out_dir, name + ".rbxmx"), "w").write(xml)


if __name__ == "__main__":
    write_luau()
    write_rbxmx()
    print("clips:", ", ".join(CLIPS))
