# The fighter: a fat, bald-faced dodo with an ammunition belt, one rigidly skinned mesh.
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from rig import *
reset()

BRASS, BRASS_LOW = "#f2b544", "#c9783f"
WOOD, WOOD_DARK, WOOD_LIGHT = "#a5653b", "#6e3f35", "#d99a5b"
INK, CLOTH, CORAL, FOAM = "#14233f", "#fff0cf", "#ff6b57", "#eafcff"
SKIN, SKIN_LOW = mix(CLOTH, WOOD_LIGHT, 0.35), mix(CLOTH, WOOD, 0.6)

EYE = (0.15, 0.15, 1.755)
BONES = [("hips", None, (0, 0, 0.62)), ("spine", "hips", (0, 0, 0.78)), ("chest", "spine", (0, 0, 0.92)),
    ("head", "chest", (0, 0.03, 1.36)), ("tail1", "hips", (0, -0.40, 0.86)), ("tail2", "tail1", (0, -0.56, 1.0))]
for s, k in (("L", -1), ("R", 1)):
    BONES += [("upper_arm_" + s, "chest", (0.35 * k, 0.02, 1.13)), ("lower_arm_" + s, "upper_arm_" + s, (0.52 * k, 0, 0.90)),
        ("hand_" + s, "lower_arm_" + s, (0.60 * k, 0.03, 0.62)),
        ("upper_leg_" + s, "hips", (0.2 * k, 0, 0.55)), ("lower_leg_" + s, "upper_leg_" + s, (0.21 * k, 0.03, 0.34)),
        ("foot_" + s, "lower_leg_" + s, (0.22 * k, 0, 0.10))]
BONES += [("lids", "head", (0, EYE[1], EYE[2])), ("jaw", "head", (0, 0.12, 1.53))]
B = {n: Vector(h) for n, _, h in BONES}
parts = []

def feather(p0, p1, w, color=SUIT, color2=SUIT_LOW, flat=0.45, seg=7):
    return aimed(p0, p1, [(w * .5, -0.05), (w * .95, 0.3), (w, 0.6), (w * .62, 0.88), (w * .2, 1.0)], seg=seg, sy=flat, color=color, color2=color2)

# legs: feathered thighs, scaly shins, big three-toed feet
for s, k in (("L", -1), ("R", 1)):
    th, kn, ft = B["upper_leg_" + s], B["lower_leg_" + s], B["foot_" + s]
    parts += on("upper_leg_" + s, [limb(th, kn, 0.175, 0.11, seg=10, color=TROUSER, color2=TROUSER_LOW)])
    parts += on("lower_leg_" + s, [limb(kn, ft, 0.068, 0.062, color=BRASS, color2=BRASS_LOW),
        ring(0.066, 0.018, tuple(kn.lerp(ft, 0.55)), "z", seg=8, side=4, color=BRASS_LOW)])
    for turn, length in ((-0.5, 0.25), (0.05, 0.31), (0.6, 0.25)):
        d = Vector((math.sin(turn * k), math.cos(turn * k), 0))
        a, b = Vector((ft.x, 0, 0.09)), Vector((ft.x, 0, 0.052)) + d * length
        parts += on("foot_" + s, [limb(a, b, 0.062, 0.055, seg=7, color=BRASS, color2=BRASS_LOW),
            aimed(b + d * 0.02, b + d * 0.12 - Vector((0, 0, 0.02)), [(0.044, 0), (0.034, 0.5), (0.01, 1)], seg=6, color=INK)])
    parts += on("foot_" + s, [limb((ft.x, 0, 0.08), (ft.x, -0.13, 0.045), 0.05, 0.035, seg=6, color=BRASS, color2=BRASS_LOW)])

# body: two fat overlapping balls with a pale belly
HIP, HIP_R = Vector((0, -0.04, 0.72)), Vector((0.47, 0.48, 0.41))
TOP, TOP_R = Vector((0, 0.02, 1.03)), Vector((0.375, 0.36, 0.33))
def egg(c, r, seg, color, color2):
    return lathe([(math.sin(math.pi * i / 10), -math.cos(math.pi * i / 10) * r.z) if 0 < i < 10 else (0.02, (-1 if i == 0 else 1) * r.z) for i in range(11)], tuple(c), seg=seg, sx=r.x, sy=r.y, color=color, color2=color2)
parts += on("hips", [egg(HIP, HIP_R, 20, SUIT, SUIT_LOW), egg(HIP + Vector((0, 0.20, -0.0)), Vector((0.35, 0.335, 0.33)), 18, ACCENT, ACCENT_LOW)])
parts += on("chest", [egg(TOP, TOP_R, 18, SUIT, SUIT_LOW), egg(TOP + Vector((0, 0.16, -0.04)), Vector((0.255, 0.245, 0.27)), 16, ACCENT, ACCENT_LOW)])

# tail: a curled plume the game swings
def plume(p0, p1, w):
    return aimed(p0, p1, [(w * .7, -0.15), (w, 0.35), (w * .8, 0.85), (w * .4, 1.1)], seg=8, color=ACCENT, color2=ACCENT_LOW)
parts += on("tail1", [plume((0, -0.38, 0.84), (0, -0.56, 1.02), 0.15), plume((-0.05, -0.38, 0.86), (-0.16, -0.54, 1.0), 0.1), plume((0.05, -0.38, 0.86), (0.16, -0.54, 1.0), 0.1)])
for x, y, z in ((0, -0.56, 0.02), (-0.17, -0.55, -0.06), (0.17, -0.55, -0.06)):
    # each feather rises and curls over in an arc
    path = [(x * (0.3 + 0.8 * t / 7), y - 0.13 + 0.17 * math.cos(math.pi * (0.0 + 1.35 * t / 7)), 1.03 + z + 0.17 * math.sin(math.pi * (0.0 + 1.35 * t / 7))) for t in range(8)]
    parts += on("tail2", [tube(path, 0, 9, color=ACCENT, color2=ACCENT_LOW, radii=[0.07, 0.092, 0.1, 0.1, 0.094, 0.08, 0.058, 0.02])])

# ammunition belt, laid around the body on a slanted plane
def surface(d):
    best = 0
    for c, r in ((HIP, HIP_R), (HIP + Vector((0, .20, 0)), Vector((.35, .335, .33))), (TOP, TOP_R), (TOP + Vector((0, .16, -.04)), Vector((.255, .245, .27)))):
        o = TOP - Vector((0, 0, 0.05)) - c
        A = sum((d[i] / r[i]) ** 2 for i in range(3)); H = sum(d[i] * o[i] / r[i] ** 2 for i in range(3)); C = sum((o[i] / r[i]) ** 2 for i in range(3)) - 1
        q = H * H - A * C
        if q >= 0: best = max(best, (-H + math.sqrt(q)) / A)
    return best
MID = TOP - Vector((0, 0, 0.05)); U = Vector((0.78, 0, 0.62)).normalized()
def around(a, lift):
    d = (U * math.cos(a) + Vector((0, 1, 0)) * math.sin(a)).normalized()
    return MID + d * (surface(d) + lift), d
parts += on("chest", [tube([around(math.tau * i / 24, -0.006)[0] for i in range(24)], 0.036, 6, color=WOOD_DARK, color2=WOOD_DARK, closed=True)])
across = U.cross(Vector((0, 1, 0))).normalized()
for i in range(9):
    p, d = around(math.radians(28 + i * 15.5), 0.03)
    n = across if across.z < 0 else -across
    parts += on("chest", [aimed(p - n * 0.065, p + n * 0.045, [(0.03, 0), (0.032, 0.1), (0.032, 1)], seg=7, color=BRASS, color2=BRASS_LOW),
        aimed(p - n * 0.12, p - n * 0.06, [(0.008, 0), (0.026, 0.6), (0.03, 1)], seg=7, color=CORAL)])

# neck with a ruff of feathers
parts += on("head", [limb((0, 0.015, 1.24), (0, 0.03, 1.58), 0.215, 0.2, seg=12, color=SUIT, color2=SUIT_LOW)])
for i in range(11):
    a = math.tau * (i + 0.5) / 11; c, q = math.cos(a), math.sin(a)
    parts += on("chest", [aimed((c * 0.16, 0.02 + q * 0.15, 1.36), (c * 0.34, 0.02 + q * 0.33, 1.2), [(0.05, 0), (0.08, 0.45), (0.055, 0.85), (0.015, 1.05)], seg=6, color=SUIT, color2=SUIT_LOW)])

# stubby wings; the last feathers work as fingers
for s, k in (("L", -1), ("R", 1)):
    sh, el, ha = B["upper_arm_" + s], B["lower_arm_" + s], B["hand_" + s]
    down = (ha - el).normalized()
    parts += on("upper_arm_" + s, [ball(0.15, tuple(sh), scale=(0.95, 1, 1), color=SUIT, color2=SUIT_LOW, detail=2), limb(sh, el, 0.135, 0.115, color=SUIT, color2=SUIT_LOW)])
    parts += on("lower_arm_" + s, [limb(el, ha, 0.115, 0.105, color=SUIT, color2=SUIT_LOW)])
    for i in range(3):
        a = el.lerp(ha, 0.1 + i * 0.33)
        parts += on("lower_arm_" + s, [feather(a, a + Vector((0.07 * k, -0.2, -0.1)), 0.075, ACCENT, ACCENT_LOW, 0.5, 6)])
    c = ha + down * 0.06
    parts += on("hand_" + s, [ball(0.112, tuple(c), color=SUIT, color2=SUIT_LOW, detail=2)])
    for q, z in ((-0.07, 0.0), (0.0, -0.03), (0.07, 0.0)):
        parts += on("hand_" + s, [limb(c + Vector((0.03 * k, q, 0)), c + Vector((-0.03 * k, q * 1.4 + 0.03, -0.13 + z)), 0.05, 0.036, seg=6, color=ACCENT, color2=ACCENT_LOW)])
    parts += on("hand_" + s, [limb(c + Vector((-0.05 * k, 0.05, 0.02)), c + Vector((-0.11 * k, 0.1, -0.03)), 0.045, 0.036, seg=6, color=ACCENT, color2=ACCENT_LOW)])

# head: feathered hood, bare face, enormous hooked beak
parts += on("head", [ball(0.25, (0, 0, 1.645), scale=(1.0, 0.98, 0.95), color=SUIT, color2=SUIT_LOW, detail=3),
    ball(0.215, (0, 0.075, 1.61), scale=(1.0, 0.95, 0.95), color=SKIN, color2=SKIN_LOW, detail=2),
    tube([(0, 0.12, 1.60), (0, 0.27, 1.61), (0, 0.40, 1.605), (0, 0.51, 1.585)], 0, 12, color=BRASS, color2=BRASS_LOW, radii=[0.17, 0.145, 0.122, 0.13]),
    tube([(0, 0.48, 1.59), (0, 0.555, 1.572), (0, 0.615, 1.51), (0, 0.62, 1.43), (0, 0.59, 1.375)], 0, 12, color=WOOD_DARK, color2=INK, radii=[0.128, 0.132, 0.105, 0.06, 0.015])])
parts += on("jaw", [tube([(0, 0.10, 1.50), (0, 0.27, 1.475), (0, 0.42, 1.462), (0, 0.52, 1.462)], 0, 10, color=BRASS_LOW, color2=WOOD, radii=[0.13, 0.105, 0.082, 0.03]),
    soft((0.1, 0.3, 0.05), (0, 0.29, 1.545), color=CORAL, bevel=0.02)])
for k in (-1, 1):
    parts += on("head", [ball(0.022, (0.095 * k, 0.40, 1.672), scale=(0.7, 1.5, 0.7), color=WOOD_DARK, detail=1),
        ball(0.128, (EYE[0] * k, EYE[1], EYE[2]), color="#ffffff", color2=FOAM, detail=2),
        ball(0.062, (EYE[0] * k + 0.022 * k, EYE[1] + 0.086, EYE[2] + 0.0), scale=(0.95, 0.72, 1.12), color=INK, detail=2),
        limb((0.055 * k, 0.262, 1.822), (0.245 * k, 0.17, 1.905), 0.034, 0.042, seg=7, color=SUIT_LOW, color2=SUIT_LOW)])
    dome = [(0.14 * math.cos(math.pi / 2 * i / 6) if i < 6 else 0.006, 0.14 * math.sin(math.pi / 2 * i / 6)) for i in range(7)]
    parts += on("lids", [lathe(dome, (EYE[0] * k, EYE[1], EYE[2]), seg=14, rot=(0.35, 0, 0), color=SUIT, color2=SUIT_LOW)])

body = join("fighter", parts, auto_smooth=62)
occlude(body, rays=28, reach=0.3, strength=0.75)
# eyes stay bright under their lids
at = body.data.color_attributes["Col"]
for d in at.data:
    c = d.color
    if min(c[0], c[1], c[2]) > 0.9: d.color = (c[0], c[1], c[2], 1.0)
rig_o = armature(BONES)
skin(body, rig_o)
export([rig_o, body], "assets/actors/fighter.glb")
