# One piece of headgear per fighter, so that eight birds can be told apart. Modelled in place on the fighter's
# head and moved so that the head joint is the origin. Object order is the actor id.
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

for i, make in enumerate((steel, captain, bandana, pilot, pot, horns, crest, straw)):
    reset()
    o = join("hat", make(), auto_smooth=50)
    occlude(o, rays=24, reach=0.25, strength=0.7, ground=False)
    for v in o.data.vertices: v.co -= JOINT
    export([o], "assets/actors/hat_%d.glb" % i)
