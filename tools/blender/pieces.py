# The three building parts, sized as in src/sim/piece.gd. Front (+Y) is Godot -Z.
# Parts tile: everything ends a few centimetres inside its cell, and no two neighbours share a surface.
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from kit import _finish
from rig import *

WOOD, WOOD_DARK, WOOD_LIGHT = "#a5653b", "#6e3f35", "#d99a5b"
CLOTH, CORAL, TEAL, INK = "#fff0cf", "#ff6b57", "#1fa7a8", "#14233f"
ROPE, ROPE_LOW = "#f7dda0", "#b9805a"

def nail(at, n):
    """A square head, four triangles, pointing along n."""
    n = Vector(n).normalized(); u = n.orthogonal().normalized(); v = n.cross(u); c = Vector(at)
    verts = [c + u * 0.045, c + v * 0.045, c - u * 0.045, c - v * 0.045, c + n * 0.028]
    return mesh([tuple(q) for q in verts], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], INK, smooth=False)

def save(name, parts, ground):
    o = join(name, parts)
    occlude(o, rays=24, reach=0.5, strength=0.75, ground=ground)
    export([o], "assets/pieces/%s.glb" % name)

def log(points, r, color=WOOD, color2=WOOD_DARK, seg=6):
    """Driftwood: a crooked pole, thicker at the start, closed by its own ends."""
    n = len(points)
    return tube(points, r, seg, color, color2, radii=[r * (1.08 - 0.2 * i / (n - 1)) for i in range(n)])

def sheet(xs, zs, y_of, color, color2, flip):
    verts = [(x, y_of(x, z), z) for z in zs for x in xs]; faces = []; n = len(xs)
    for j in range(len(zs) - 1):
        for i in range(n - 1):
            q = (j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i)
            faces.append(q if flip else q[::-1])
    o = mesh(verts, faces, color, color2)
    return o

def steps(a, b, n): return [a + (b - a) * i / n for i in range(n + 1)]

# wall: patched sailcloth stretched on a crooked frame above a plank skirt
reset()
p = []
for k in (-1, 1):
    p.append(log([(1.83 * k, 0, 0.0), (1.8 * k, 0.015, 1.1), (1.84 * k, -0.01, 2.1), (1.82 * k, 0.0, 2.97)], 0.14))
p.append(log([(-1.96, 0, 2.78), (-0.9, 0.01, 2.83), (0.5, -0.01, 2.77), (1.96, 0.0, 2.79)], 0.11, WOOD_LIGHT, WOOD))
for i, (z, tilt, c) in enumerate(((0.19, 0.008, WOOD), (0.52, -0.012, WOOD_LIGHT), (0.85, 0.01, WOOD))):
    p.append(soft((3.72 - 0.03 * i, 0.17 + 0.02 * (i % 2), 0.3), (0.03 * (i - 1), 0, z), (0, tilt, 0), color=c, color2=WOOD_DARK, bevel=0.05))
    for k in (-1, 1):
        p.append(nail((1.52 * k, 0.083 + 0.01 * (i % 2), z), (0, 1, 0)))
        p.append(nail((1.52 * k, -0.083 - 0.01 * (i % 2), z), (0, -1, 0)))
def belly(x, z):
    return math.cos(x / 1.75 * math.pi / 2) * math.sin((z - 1.0) / 1.72 * math.pi) * 0.07 + math.sin(x * 4.1 + z) * 0.008
xs = steps(-1.74, 1.74, 6); zs = steps(1.03, 2.74, 3)
p.append(sheet(xs, zs, lambda x, z: belly(x, z) + 0.022, CLOTH, "#f7dda0", False))
p.append(sheet(xs, zs, lambda x, z: belly(x, z) - 0.022, CLOTH, "#f7dda0", True))
for x0, x1, z0, z1, c, c2 in ((-1.3, -0.55, 1.2, 1.9, CORAL, "#ff6b57"), (0.45, 1.05, 1.95, 2.45, TEAL, "#1fa7a8")):
    p.append(sheet(steps(x0, x1, 1), steps(z0, z1, 1), lambda x, z: belly(x, z) + 0.047, c, c2, False))
    p.append(sheet(steps(x0, x1, 1), steps(z0, z1, 1), lambda x, z: belly(x, z) - 0.047, c, c2, True))
# ropes lacing the sail to the posts, and lashings on the joints
for k in (-1, 1):
    for z0, z1 in ((1.15, 1.35), (2.6, 2.4), (1.9, 1.9)):
        p.append(tube([(1.68 * k, 0.05, z0), (1.83 * k, 0.155, z1)], 0.036, 3, ROPE, ROPE_LOW))
        p.append(tube([(1.68 * k, -0.05, z0), (1.83 * k, -0.155, z1)], 0.036, 3, ROPE, ROPE_LOW))
    for z in (2.7, 2.86):
        p.append(ring(0.16, 0.04, (1.81 * k, 0, z), "z", seg=7, side=3, color=ROPE, color2=ROPE_LOW))
save("wall", p, True)

# ramp: fat planks across two side beams, climbing 3 m over 4 m towards +Y
reset()
p = []
A = math.atan2(3, 4)
def top(y): return 1.55 + 0.75 * y
for i in range(9):
    y = -1.72 + i * 0.43
    lift = (0.0, -0.014, 0.01)[i % 3]
    p.append(soft((3.5 + (0.03, -0.02, 0.0)[i % 3], 0.5, 0.13), (0, y + 0.04, top(y) - 0.08 + lift), (A, 0, (0.006, -0.008, 0.004)[i % 3]),
        color=(WOOD_LIGHT, WOOD, WOOD_LIGHT)[i % 3], color2=WOOD, bevel=0.035))
    for k in (-1, 1):
        p.append(nail((1.55 * k, y + 0.001, top(y) - 0.012 + lift - 0.028), (0, -math.sin(A), math.cos(A))))
for k in (-1, 1):
    p.append(log([(1.82 * k, -1.86, 0.11), (1.81 * k, -0.6, top(-0.6) - 0.05), (1.83 * k, 0.7, top(0.7) - 0.07), (1.82 * k, 1.88, top(1.88) - 0.09)], 0.13))
    p.append(log([(1.73 * k, 1.66, 0.0), (1.69 * k, 1.7, 1.3), (1.74 * k, 1.68, top(1.68) - 0.18)], 0.11))
    p.append(log([(1.66 * k, -0.45, 0.1), (1.68 * k, 1.66, 1.75)], 0.08, seg=5))
    for y in (-1.45, 1.45):
        p.append(ring(0.155, 0.04, (1.82 * k, y, top(y) - 0.06), "y", seg=7, side=3, color=ROPE, color2=ROPE_LOW))
p.append(log([(-1.73, 1.71, 1.2), (0, 1.69, 1.27), (1.73, 1.71, 1.2)], 0.08, seg=6))
save("ramp", p, False)

# deck: lashed planks on two logs, walking surface at +0.08
reset()
p = []
widths = (0.52, 0.46, 0.5, 0.48, 0.54, 0.44, 0.5, 0.46)
x = -1.975
for i, w in enumerate(widths):
    w *= 3.95 / sum(widths)
    hi = (0.072, 0.055, 0.08, 0.062, 0.07, 0.052, 0.078, 0.06)[i]
    long = (3.96, 3.9, 3.94, 3.88, 3.95, 3.92, 3.96, 3.9)[i]
    p.append(soft((w - 0.025, long, 0.16), (x + w / 2, (0.0, 0.02, -0.015)[i % 3], hi - 0.08), color=(WOOD_LIGHT, WOOD, WOOD_LIGHT, "#b9805a")[i % 4], color2=WOOD_DARK, bevel=0.035))
    x += w
for y in (-1.45, 1.45):
    p.append(log([(-1.94, y, -0.13), (0, y + 0.03, -0.14), (1.94, y, -0.13)], 0.11, seg=6))
    pts = [(-1.93 + 3.86 * i / 8, y + (0.02 if i % 2 else -0.02), 0.078 if i % 2 else 0.062) for i in range(9)]
    p.append(tube(pts, 0.048, 4, "#d99a5b", "#a5653b"))
save("deck", p, False)
