# One piece of headgear per fighter, so that eight birds can be told apart. Modelled in place on the fighter's
# head and moved so that the head joint is the origin. Object order is the number of the hat in
# src/app/outfit.gd, less one. Below: what floats above the head, and shoes, which have the foot joint as origin.
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from rig import *

BRASS, BRASS_LOW, STEEL, INK = "#f2b544", "#a5653b", "#54628a", "#14233f"
WOOD, WOOD_DARK, WOOD_LIGHT, CLOTH, CORAL, TEAL = "#a5653b", "#6e3f35", "#d99a5b", "#fff0cf", "#ff6b57", "#1fa7a8"
GREY, SKY = "#b8c7d9", "#bfe9f5"
JOINT = Vector((0, 0.03, 1.36))
T = (0, -0.045, 1.80)      # top of the head
TILT = (0.2, 0, 0)

def dome(r, h, n=6): return [(r * math.cos(math.pi / 2 * i / n) if i < n else 0.01, h * math.sin(math.pi / 2 * i / n)) for i in range(n + 1)]
def hat(profile, **kw): return lathe(profile, T, rot=TILT, **kw)

def steel():
    return [hat([(0.34, -0.05), (0.345, -0.025)] + dome(0.262, 0.23), seg=18, color="#6f8a5a", color2="#3f5a4a"),
        hat([(0.268, 0.0), (0.275, 0.025), (0.262, 0.05)], seg=18, color=WOOD_DARK), soft((0.09, 0.05, 0.12), (0.19, 0.12, 1.92), (0.2, 0, -0.9), color=CLOTH, color2=WOOD_LIGHT, bevel=0.02)]
def captain():
    return [hat([(0.23, -0.03), (0.25, 0.09), (0.36, 0.17), (0.35, 0.22), (0.2, 0.26), (0.02, 0.265)], seg=18, color=CLOTH, color2=GREY),
        hat([(0.245, -0.03), (0.268, 0.0), (0.27, 0.08), (0.24, 0.09)], seg=18, color=INK),
        soft((0.36, 0.2, 0.035), (0, 0.235, 1.825), (-0.35, 0, 0), color=INK, bevel=0.015),
        lathe([(0.06, 0), (0.05, 0.035)], (0, 0.215, 1.90), seg=8, rot=(-1.4, 0, 0), color=BRASS)]
def bandana():
    p = [hat([(0.262, -0.04), (0.268, 0.0)] + dome(0.262, 0.17), seg=18, color=CORAL, color2="#b03a48"),
        ball(0.06, (0, -0.31, 1.76), color=CORAL, color2="#b03a48")]
    for k in (-1, 1): p.append(aimed((0.02 * k, -0.31, 1.76), (0.15 * k, -0.52, 1.60), [(0.03, 0), (0.075, 0.6), (0.085, 0.95), (0.03, 1.0)], seg=6, sy=0.5, color=CORAL, color2="#b03a48"))
    for x, y, z in ((0.1, 0.1, 1.965), (-0.12, 0.05, 1.96), (0.0, -0.1, 1.985), (0.2, -0.06, 1.90), (-0.2, -0.1, 1.885)): p.append(ball(0.03, (x, y, z - 0.012), color=CLOTH, detail=1))
    return p
def pilot():
    p = [hat([(0.262, -0.09), (0.268, 0.0)] + dome(0.266, 0.21), seg=18, color=WOOD, color2=WOOD_DARK), hat([(0.272, 0.02), (0.282, 0.045), (0.268, 0.07)], seg=18, color=INK)]
    for k in (-1, 1):
        p += [lathe([(0.1, -0.02), (0.112, 0.02), (0.1, 0.06), (0.078, 0.062)], (0.11 * k, 0.155, 1.945), seg=12, rot=(-1.05, 0, -0.35 * k), color=BRASS, color2=BRASS_LOW),
            ball(0.078, (0.115 * k, 0.195, 1.965), scale=(1, 0.75, 0.9), color=SKY, detail=2),
            soft((0.06, 0.17, 0.24), (0.255 * k, -0.06, 1.64), (0, 0.12 * k, 0), color=WOOD, color2=WOOD_DARK, bevel=0.028)]
    return p
def pot():
    return [hat([(0.285, -0.04), (0.305, -0.02), (0.29, 0.0), (0.275, 0.22), (0.24, 0.26), (0.02, 0.265)], seg=18, color=GREY, color2=STEEL),
        tube([(0.26, -0.03, 1.94), (0.42, -0.05, 1.97), (0.62, -0.07, 1.98)], 0.034, 6, color=WOOD_DARK), ball(0.045, (0.63, -0.07, 1.98), color=WOOD_DARK, detail=1)]
def horns():
    p = [hat([(0.262, -0.06), (0.268, 0.0)] + dome(0.262, 0.24), seg=18, color=STEEL, color2=INK), hat([(0.27, -0.05), (0.29, -0.02), (0.27, 0.04)], seg=18, color=BRASS, color2=BRASS_LOW)]
    for k in (-1, 1): p.append(tube([(0.2 * k, -0.06, 1.88), (0.33 * k, -0.06, 1.92), (0.42 * k, -0.05, 2.02), (0.42 * k, -0.04, 2.17)], 0, 9, color=CLOTH, color2=WOOD_LIGHT, radii=[0.085, 0.078, 0.055, 0.01]))
    return p
def crest():
    p = [hat([(0.262, -0.02), (0.274, 0.01), (0.262, 0.045)], seg=18, color=WOOD_DARK)]
    for i, (y, z, dy, h) in enumerate(((0.10, 1.84, 0.06, 0.24), (0.02, 1.87, 0.0, 0.33), (-0.07, 1.87, -0.09, 0.36), (-0.15, 1.84, -0.18, 0.31), (-0.21, 1.77, -0.24, 0.22))):
        p.append(aimed((0, y, z), (0, y + dy, z + h), [(0.045, 0), (0.075, 0.45), (0.055, 0.8), (0.01, 1.0)], seg=7, color=BRASS if i % 2 else CORAL, color2="#b03a48"))
    return p
def straw():
    return [hat([(0.27, 0.0), (0.50, -0.035), (0.51, -0.01), (0.28, 0.045), (0.255, 0.19), (0.19, 0.235), (0.02, 0.24)], seg=20, color="#f7dda0", color2=WOOD_LIGHT),
        hat([(0.283, 0.035), (0.29, 0.06), (0.275, 0.11), (0.25, 0.115)], seg=20, color=TEAL)]

def top():
    return [hat([(0.27, -0.02), (0.43, 0.0), (0.44, 0.025), (0.28, 0.05), (0.262, 0.2), (0.29, 0.46), (0.27, 0.485), (0.02, 0.49)], seg=20, color="#3a4468", color2="#1c2440"),
        hat([(0.285, 0.045), (0.292, 0.06), (0.276, 0.13), (0.26, 0.135)], seg=20, color=CORAL)]
def crown():
    p = [hat([(0.262, -0.02), (0.285, 0.0), (0.285, 0.1), (0.262, 0.12)], seg=20, color=BRASS, color2=BRASS_LOW)]
    turn = Euler(TILT).to_matrix()
    for i in range(7):
        a = math.tau * i / 7
        foot, tip = (turn @ Vector((math.sin(a) * r, math.cos(a) * r, z)) + Vector(T) for r, z in ((0.262, 0.08), (0.30, 0.27)))
        p += [aimed(foot, tip, [(0.075, 0), (0.045, 0.5), (0.012, 1.0)], seg=6, color=BRASS), ball(0.032, tuple(tip), color=CORAL if i % 2 else SKY, detail=1)]
    return p

def witch():
    cloth, low = "#5a3d92", "#2c1f55"
    turn = Euler(TILT).to_matrix()
    at = lambda x, y, z: tuple(turn @ Vector((x, y, z)) + Vector(T))
    # the tip has a kink and hangs to the back
    cone = tube([at(0, 0, 0.04), at(0, 0, 0.16), at(0, 0.01, 0.30), at(0.01, 0.0, 0.42), at(0.03, -0.06, 0.52), at(0.05, -0.16, 0.57), at(0.06, -0.25, 0.54)],
        0, 14, color=cloth, color2=low, radii=[0.275, 0.235, 0.18, 0.135, 0.10, 0.06, 0.012])
    return [hat([(0.27, 0.0), (0.50, -0.03), (0.53, -0.015), (0.52, 0.008), (0.29, 0.05)], seg=24, color=cloth, color2=low), cone,
        hat([(0.272, 0.04), (0.288, 0.055), (0.268, 0.125), (0.25, 0.13)], seg=20, color=CORAL, color2="#b03a48"),
        soft((0.13, 0.035, 0.1), at(0, 0.272, 0.088), (TILT[0] + 0.25, 0, 0), color=BRASS, color2=BRASS_LOW, bevel=0.012),
        soft((0.07, 0.035, 0.045), at(0, 0.282, 0.088), (TILT[0] + 0.25, 0, 0), color=INK, bevel=0.006)]

def unicorn():
    foot, tip = Vector((0, 0.09, 1.84)), Vector((0, 0.37, 2.36))
    along = (tip - foot).normalized(); side = Vector((1, 0, 0)); up = along.cross(side)
    r = lambda t: 0.082 * (1 - t) + 0.006
    turns = [0.05 + 0.87 * i / 48 for i in range(49)]
    wind = [foot.lerp(tip, t) + (side * math.cos(t * 30) + up * math.sin(t * 30)) * r(t) * 0.93 for t in turns]
    return [aimed(foot, tip, [(r(t) if t < 1 else 0.004, t) for t in (-0.05, 0.25, 0.5, 0.75, 1.0)], seg=14, color="#fffaf0", color2="#ffd9ec"),
        tube(wind, 0, 6, color="#ffe08a", color2="#f2a5cf", radii=[0.010 + 0.016 * (1 - t) for t in turns])]
def devil():
    return [tube([(0.13 * k, 0.0, 1.79), (0.215 * k, 0.005, 1.875), (0.285 * k, 0.01, 1.965), (0.305 * k, 0.02, 2.07), (0.275 * k, 0.035, 2.19)], 0, 12,
        color="#ff4a3d", color2="#a81c2c", radii=[0.088, 0.085, 0.068, 0.042, 0.006]) for k in (-1, 1)]

def on_head(path, parts):
    o = join("hat", parts, auto_smooth=50)
    occlude(o, rays=24, reach=0.25, strength=0.7, ground=False)
    for v in o.data.vertices: v.co -= JOINT
    export([o], path)

for i, make in enumerate((steel, captain, bandana, pilot, pot, horns, crest, straw, top, crown, witch, unicorn, devil)):
    reset()
    on_head("assets/actors/hat_%d.glb" % i, make())

# ---- in front of the eyes, moves with the head like a hat ----
def rim(k, r, thick, color, low): return ring(r, thick, (0.162 * k, 0.272, 1.757), "y", seg=24, side=7, color=color, color2=low)
def monocle():
    path = [Vector(p) for p in ((0.295, 0.268, 1.73), (0.325, 0.25, 1.66), (0.325, 0.23, 1.58), (0.305, 0.215, 1.50), (0.275, 0.225, 1.43), (0.25, 0.25, 1.37))]
    return [rim(1, 0.128, 0.021, BRASS, BRASS_LOW)] + [ball(0.019, tuple(path[int(q)].lerp(path[min(int(q) + 1, 5)], q % 1)), color=BRASS, color2=BRASS_LOW, detail=1) for q in (i * 5 / 11 for i in range(12))]
def glasses():
    p = [rim(k, 0.122, 0.02, INK, INK) for k in (-1, 1)] + [tube([(-0.055, 0.277, 1.805), (0, 0.296, 1.825), (0.055, 0.277, 1.805)], 0.017, 7, color=INK)]
    return p + [tube([(0.282 * k, 0.268, 1.775), (0.293 * k, 0.17, 1.78), (0.272 * k, 0.03, 1.785), (0.235 * k, -0.08, 1.755)], 0.016, 6, color=INK) for k in (-1, 1)]
for name, make in (("monocle", monocle), ("glasses", glasses)):
    reset()
    on_head("assets/actors/%s.glb" % name, make())

# ---- above the head, origin in its middle ----
def star(at, r, turn):
    out = []
    for i in range(10):
        a, q = math.pi * i / 5, r if i % 2 == 0 else r * 0.48
        out.append(Vector((math.sin(a) * q, 0, math.cos(a) * q)))
    m = Matrix.Rotation(turn, 3, "Z")
    v = [tuple(m @ p + Vector(at)) for p in out] + [tuple(m @ Vector((0, y, 0)) + Vector(at)) for y in (-r * 0.36, r * 0.36)]
    f = []
    for i in range(10): f += [((i + 1) % 10, i, 10), (i, (i + 1) % 10, 11)]
    return mesh(v, f, color="#fff08a", color2="#ffd24a", smooth=False)

def save(name, parts, shade=0.3, smooth=50):
    o = join(name, parts, auto_smooth=smooth)
    occlude(o, rays=24, reach=0.2, strength=shade, ground=False)
    export([o], "assets/actors/%s.glb" % name)

reset()
save("halo", [tube([(math.sin(a) * 0.3, math.cos(a) * 0.3, 0) for a in (math.tau * i / 28 for i in range(28))], 0.042, 8, color="#ffe27a", color2="#ffc23c", closed=True)])
reset()
save("stars", [star((math.sin(a) * 0.42, math.cos(a) * 0.42, 0.05 if i % 2 else -0.04), 0.125, -a) for i, a in ((i, math.tau * i / 5) for i in range(5))], smooth=10)

# ---- a shoe ----
reset()
RED, RED_LOW = CORAL, "#c23c48"
save("shoe", [lathe([(0.96, 0), (1.0, 0.02), (1.0, 0.05), (0.95, 0.07)], (0, 0.13, -0.098), seg=22, sx=0.168, sy=0.35, color=CLOTH, color2=GREY),
    ball(0.19, (0, 0.27, -0.02), scale=(0.86, 1.02, 0.78), color=RED, color2=RED_LOW),
    ball(0.17, (0, -0.02, 0.0), scale=(0.84, 1.1, 0.9), color=RED, color2=RED_LOW),
    lathe([(0.105, 0), (0.125, 0.03), (0.105, 0.07)], (0, -0.03, 0.10), seg=14, color=CLOTH, color2=GREY),
    ball(0.12, (0, 0.375, -0.035), scale=(1.0, 0.85, 0.6), color=CLOTH, color2=GREY)]
    + [tube([(-0.09, y, z), (0, y + 0.012, z + 0.03), (0.09, y, z)], 0.017, 5, color=CLOTH) for y, z in ((0.10, 0.115), (0.17, 0.12))], shade=0.6)
