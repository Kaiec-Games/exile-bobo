# The five tools of the trade. Grip at the origin, barrel along +Y (Godot -Z). Green keys show the tier colour.
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from rig import *

BRASS, BRASS_LOW = "#f2b544", "#a5653b"
WOOD, WOOD_DARK, WOOD_LIGHT = "#a5653b", "#6e3f35", "#d99a5b"
STEEL, INK, CLOTH, CORAL, FOAM = "#54628a", "#14233f", "#fff0cf", "#ff6b57", "#eafcff"
FWD = (-math.pi / 2, 0, 0)

def along(profile, z=0.0, x=0.0, **kw):
    """Lathe lying along the barrel; profile heights are y positions."""
    return lathe(profile, (x, 0, z), rot=FWD, **kw)

def band(y, r, w, z=0.0, color=BRASS, color2=BRASS_LOW, seg=10):
    return along([(r * 0.92, y - w / 2), (r, y - w / 4), (r, y + w / 4), (r * 0.92, y + w / 2)], z, seg=seg, color=color, color2=color2)

def grip():
    return soft((0.075, 0.1, 0.2), (0, -0.015, -0.015), (-0.35, 0, 0), color=WOOD, color2=WOOD_DARK, bevel=0.03)

def stock(z):
    return [soft((0.09, 0.3, 0.13), (0, -0.19, z - 0.03), (0.22, 0, 0), color=WOOD, color2=WOOD_DARK, bevel=0.035),
        soft((0.115, 0.075, 0.2), (0, -0.345, z - 0.075), (0.22, 0, 0), color=BRASS, color2=BRASS_LOW, bevel=0.025)]

def save(name, parts):
    o = join(name, parts)
    occlude(o, rays=24, reach=0.25, strength=0.8, ground=False)
    export([o], "assets/actors/%s.glb" % name)

# salvage hook: a long pole with a fat iron hook
reset()
p = [along([(0.042, -0.34), (0.05, -0.3), (0.046, 0.2), (0.052, 0.68), (0.045, 0.7)], seg=8, color=WOOD_LIGHT, color2=WOOD_DARK),
    ball(0.085, (0, -0.37, 0), color=CORAL, detail=2),
    band(0.64, 0.085, 0.11, color=SUIT, color2=SUIT_LOW), band(0.55, 0.072, 0.04), band(0.73, 0.072, 0.04)]
for i in range(4):
    p.append(ring(0.055, 0.02, (0, -0.14 + i * 0.075, 0), "y", seg=9, side=4, color=CLOTH, color2=WOOD_LIGHT))
pts = [(0, 0.68, 0), (0, 0.84, 0.01)]
for i in range(1, 10):
    a = math.radians(95 - i * 27)
    pts.append((0, 0.83 + math.cos(a) * 0.2, -0.19 + math.sin(a) * 0.2))
p.append(tube(pts, 0.06, 8, color="#8c86a8", color2=STEEL, radii=[0.062, 0.062, 0.064, 0.066, 0.064, 0.058, 0.05, 0.042, 0.032, 0.022, 0.006]))
p.append(tube([(0, 0.8, 0.02), (0, 0.9, 0.16), (0, 1.0, 0.2)], 0.035, 6, color="#8c86a8", color2=STEEL, radii=[0.045, 0.032, 0.006]))
save("hook", p)

# rattler: drum-fed, three barrels, a hand crank
reset()
p = [grip(), soft((0.15, 0.4, 0.17), (0, 0.11, 0.115), color=BRASS, color2=BRASS_LOW, bevel=0.045),
    soft((0.165, 0.09, 0.19), (0, 0.05, 0.115), color=SUIT, color2=SUIT_LOW, bevel=0.02),
    band(0.36, 0.1, 0.1, 0.12, STEEL, INK), band(0.62, 0.095, 0.05, 0.12, STEEL, INK), band(0.73, 0.1, 0.05, 0.12)]
for a in (90, 210, 330):
    p.append(along([(0.032, 0.3), (0.032, 0.74), (0.04, 0.745), (0.04, 0.79), (0.015, 0.78)], 0.12 + math.sin(math.radians(a)) * 0.047, math.cos(math.radians(a)) * 0.047, seg=7, color="#8c86a8", color2=STEEL))
# drum below, axis across the gun
def disc(r, w, x, color, color2, seg=14):
    return lathe([(r * 0.85, -w / 2), (r, -w / 2 + 0.025), (r, w / 2 - 0.025), (r * 0.85, w / 2)], (x, 0.21, -0.06), seg=seg, rot=(0, math.pi / 2, 0), color=color, color2=color2)
p += [disc(0.165, 0.15, 0, STEEL, INK), disc(0.075, 0.19, 0, BRASS, BRASS_LOW, 10), disc(0.03, 0.22, 0, CORAL, CORAL, 8)]
for i in range(6):
    a = math.tau * i / 6
    p.append(ball(0.022, (0.076, 0.21 + math.cos(a) * 0.117, -0.06 + math.sin(a) * 0.117), color=CLOTH, detail=1))
    p.append(ball(0.022, (-0.076, 0.21 + math.cos(a) * 0.117, -0.06 + math.sin(a) * 0.117), color=CLOTH, detail=1))
p += stock(0.11)
p += [ring(0.065, 0.016, (0.13, -0.02, 0.13), "x", seg=10, side=4, color=CORAL),
    along([(0.02, 0), (0.02, 0.01)], 0.13, seg=6, color=BRASS),
    tube([(0.06, -0.02, 0.13), (0.13, -0.02, 0.13)], 0.022, 6, color=BRASS),
    tube([(0, 0.02, 0.2), (0, 0.06, 0.26), (0, 0.2, 0.26), (0, 0.24, 0.2)], 0.022, 6, color=WOOD_DARK)]
save("rattler", p)

# blunderhorn: a ship's foghorn on a stock
reset()
p = [grip(), soft((0.13, 0.24, 0.14), (0, 0.07, 0.1), color=WOOD_LIGHT, color2=WOOD, bevel=0.04),
    along([(0.09, 0.12), (0.092, 0.3), (0.08, 0.42), (0.098, 0.55), (0.145, 0.66), (0.245, 0.76), (0.25, 0.79), (0.21, 0.795)], 0.13, seg=14, color=BRASS, color2=BRASS_LOW),
    along([(0.205, 0.8), (0.206, 0.805)], 0.13, seg=14, color=INK),
    along([(0.085, 0.806), (0.086, 0.808)], 0.13, seg=10, color="#54628a"),
    ring(0.232, 0.032, (0, 0.792, 0.13), "y", seg=14, side=6, color=BRASS),
    band(0.2, 0.12, 0.09, 0.13, SUIT, SUIT_LOW), band(0.11, 0.108, 0.04, 0.13),
    ball(0.07, (0, -0.06, 0.15), color=STEEL, color2=INK, detail=2)]
for i in range(4):
    p.append(ring(0.098, 0.022, (0, 0.33 + i * 0.045, 0.13), "y", seg=10, side=4, color=CLOTH, color2=WOOD_LIGHT))
p += [tube([(0, 0.02, 0.19), (0.02, -0.02, 0.27), (0.01, 0.04, 0.29)], 0.022, 6, color=STEEL, color2=INK)]
p += stock(0.11)
save("horn", p)

# longglass: a spyglass rifle
reset()
p = [grip(), soft((0.1, 0.34, 0.09), (0, 0.13, 0.065), color=WOOD, color2=WOOD_DARK, bevel=0.03),
    along([(0.052, -0.1), (0.062, -0.06), (0.062, 0.36), (0.055, 0.37)], 0.16, seg=10, color=BRASS, color2=BRASS_LOW),
    along([(0.074, 0.34), (0.076, 0.66), (0.066, 0.67)], 0.16, seg=10, color=WOOD_LIGHT, color2=WOOD_DARK),
    along([(0.088, 0.65), (0.092, 0.94), (0.118, 0.98), (0.118, 1.08), (0.095, 1.09)], 0.16, seg=12, color=BRASS, color2=BRASS_LOW),
    along([(0.092, 1.088), (0.06, 1.108), (0.02, 1.116)], 0.16, seg=12, color=GLASS, color2=GLASS_LOW),
    band(0.36, 0.092, 0.06, 0.16, SUIT, SUIT_LOW), band(0.66, 0.108, 0.07, 0.16, SUIT, SUIT_LOW),
    band(0.48, 0.09, 0.03, 0.16), band(0.56, 0.09, 0.03, 0.16),
    along([(0.045, -0.2), (0.068, -0.19), (0.072, -0.12), (0.05, -0.09)], 0.16, seg=10, color=STEEL, color2=INK),
    soft((0.05, 0.05, 0.07), (0, 0.04, 0.11), color=STEEL, color2=INK, bevel=0.012),
    soft((0.05, 0.05, 0.07), (0, 0.27, 0.11), color=STEEL, color2=INK, bevel=0.012),
    tube([(0, 0.42, 0.09), (0.0, 0.47, -0.02), (0, 0.56, -0.02), (0, 0.6, 0.09)], 0.02, 5, color=CORAL)]
p += stock(0.08)
save("glass", p)

# bomb: a small sea mine with studs, carried in both wings; the green band becomes the colour of its thrower
reset()
C = Vector((0, 0.2, 0.04))
p = [ball(0.2, tuple(C), color=STEEL, color2=INK, detail=3),
    lathe([(0.198, -0.032), (0.213, -0.022), (0.213, 0.022), (0.198, 0.032)], tuple(C), seg=22, color=SUIT, color2=SUIT_LOW),
    lathe([(0.085, 0.175), (0.09, 0.2), (0.06, 0.215), (0.055, 0.23)], tuple(C), seg=12, color=BRASS, color2=BRASS_LOW),
    ball(0.05, (0, C.y, C.z + 0.245), color=GLASS, color2=GLASS_LOW, detail=2)]
for up in (0.62, -0.62):
    for i in range(5):
        a = math.tau * (i + (0.5 if up < 0 else 0)) / 5
        d = Vector((math.sin(a) * math.cos(up), math.cos(a) * math.cos(up), math.sin(up)))
        p.append(aimed(tuple(C + d * 0.18), tuple(C + d * 0.255), [(0.042, 0), (0.036, 0.55), (0.024, 0.9), (0.01, 1.0)], seg=8, color=BRASS, color2=BRASS_LOW))
save("bomb", p)
