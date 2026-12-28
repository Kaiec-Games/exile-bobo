# Loot signs floating over supply buoys. Painted in greys: the game multiplies them with the loot colour.
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from rig import lathe, tube, soft

def save(name, parts):
    o = join(name, parts); o.scale = (1.2, 1.2, 1.2); bpy.ops.object.transform_apply(scale=True); export([o], "assets/props/%s.glb" % name)

def plate(outline, t, color):
    """A flat shape in the XZ plane with thickness t."""
    n = len(outline)
    verts = [(x, -t / 2, z) for x, z in outline] + [(x, t / 2, z) for x, z in outline]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i + n, (i + 1) % n + n, (i + 1) % n, i) for i in range(n)]
    return mesh(verts, faces, color, smooth=False)

SHIELD = [(0, -0.42), (0.24, -0.25), (0.34, 0.02), (0.36, 0.34), (0.18, 0.3), (0, 0.4), (-0.18, 0.3), (-0.36, 0.34), (-0.34, 0.02), (-0.24, -0.25)]
reset()
save("shield", [plate(SHIELD, 0.1, "#b0b0b0"), plate([(x * 0.66, z * 0.66 + 0.012) for x, z in SHIELD], 0.17, "#ffffff")])
reset()
w, l = 0.13, 0.37
CROSS = [(-w, -l), (w, -l), (w, -w), (l, -w), (l, w), (w, w), (w, l), (-w, l), (-w, w), (-l, w), (-l, -w), (-w, -w)]
save("cross", [plate(CROSS, 0.16, "#ffffff")])
reset()
p = []
for x, z in ((-0.18, -0.15), (0.18, -0.15), (0.0, 0.16)):
    p.append(lathe([(0.14, -0.33), (0.165, -0.29), (0.165, 0.29), (0.14, 0.33)], (x, 0, z), seg=9, rot=(math.pi / 2, 0, 0), color="#8a8a8a"))
    p.append(lathe([(0.1, -0.345), (0.1, 0.345)], (x, 0, z), seg=9, rot=(math.pi / 2, 0, 0), color="#ffffff"))
save("log", p)
