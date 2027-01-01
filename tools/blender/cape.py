# The cape: skinned to the joints of the fighter, so that it turns with the shoulders and swings with the tail.
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from rig import *
reset()

RED, RED_LOW, GOLD, GOLD_LOW, INK = "#f0443e", "#a5222f", "#ffd24a", "#f2a53c", "#14233f"
# middle line from the neck over the back and the tail, and half the width there
LINE = [(-0.13, 1.42, 0.20), (-0.30, 1.40, 0.33), (-0.48, 1.385, 0.41), (-0.66, 1.385, 0.46), (-0.83, 1.35, 0.50), (-0.97, 1.24, 0.53), (-1.05, 1.08, 0.56), (-1.10, 0.90, 0.59), (-1.16, 0.74, 0.62)]
WIDE, LONG, THICK = 16, 24, 0.018

def line(v):
    """smooth curve through LINE"""
    q = min(max(v, 0.0), 1.0) * (len(LINE) - 1); i = min(int(q), len(LINE) - 2); t = q - i
    a, b, c, d = (LINE[min(max(j, 0), len(LINE) - 1)] for j in (i - 1, i, i + 1, i + 2))
    return [0.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t ** 3) for k in range(3)]
def at(u, v):
    """u: -1..1 across, v: 0..1 from the neck to the hem"""
    y, z, w = line(v)
    fold = math.cos(u * math.pi * 3.0) * 0.028 * v ** 1.5
    drop = (0.30 - 0.12 * v) * abs(u) ** 2.2    # falls over the shoulders
    fore = 0.16 * (1 - v) ** 3 * abs(u) ** 2    # and reaches round the neck
    return Vector((u * w, y + fore - fold * v, z - drop * (1 - 0.75 * max(0, v - 0.6) / 0.4) + fold * (1 - v)))
def normal(u, v):
    return (at(u + 0.01, v) - at(u - 0.01, v)).cross(at(u, v - 0.01) - at(u, v + 0.01)).normalized()

def sheet(lift, flip):
    vs = [tuple(at(2 * i / WIDE - 1, j / LONG) + normal(min(max(2 * i / WIDE - 1, -0.98), 0.98), min(max(j / LONG, 0.012), 0.988)) * lift) for j in range(LONG + 1) for i in range(WIDE + 1)]
    fs = []
    for j in range(LONG):
        for i in range(WIDE):
            a = j * (WIDE + 1) + i; f = (a, a + WIDE + 1, a + WIDE + 2, a + 1)
            fs.append(f[::-1] if flip else f)
    return vs, fs
n = (WIDE + 1) * (LONG + 1)
v1, f1 = sheet(THICK, False); v2, f2 = sheet(0, True)
edge = [i for i in range(WIDE + 1)] + [j * (WIDE + 1) + WIDE for j in range(1, LONG + 1)] + [LONG * (WIDE + 1) + i for i in range(WIDE - 1, -1, -1)] + [j * (WIDE + 1) for j in range(LONG - 1, 0, -1)]
rim = [(a, b, b + n, a + n) for a, b in zip(edge, edge[1:] + edge[:1])]
cloth = mesh(v1 + v2, f1 + [tuple(q + n for q in f) for f in f2] + rim, color=RED, color2=RED_LOW)

# the letter lies on the cloth where somebody behind the bird sees it
MID, SIZE = 0.70, 0.185
def on_cloth(x, y, lift):
    """x to the right, y up, both in letter heights, seen from behind"""
    u, v = x * SIZE / 0.53, MID - y * SIZE / 0.86
    return at(u, v) + normal(u, v) * (THICK + lift)
def patch(ring_of, rows, lift, color, low):
    """fills between two closed outlines, or up to a point"""
    k = len(ring_of(0.0)); vs = [tuple(on_cloth(x, y, lift)) for r in range(rows + 1) for x, y in ring_of(r / rows)]
    return mesh(vs, [(r * k + i, r * k + (i + 1) % k, (r + 1) * k + (i + 1) % k, (r + 1) * k + i) for r in range(rows) for i in range(k)], color=color, color2=low)
def disc(t): return [(math.cos(a) * 1.35 * (1 - t * 0.999), math.sin(a) * 1.35 * (1 - t * 0.999)) for a in (math.tau * i / 32 for i in range(32))]
def letter(t):
    """from the outer to the inner outline of a D"""
    x0, x1, h = -0.62 + 0.30 * t, 0.72 - 0.30 * t, 0.86 - 0.27 * t
    bow = [(x0 + (x1 - x0) * (0.3 + 0.7 * math.cos(a)), h * math.sin(a)) for a in (math.pi * (i / 16 - 0.5) for i in range(17))]
    return bow + [(x0, h), (x0, h * 0.5), (x0, 0), (x0, -h * 0.5), (x0, -h)]
parts = [cloth, patch(disc, 6, 0.006, GOLD, GOLD_LOW), patch(letter, 2, 0.014, INK, INK)]

# tied under the beak
for k in (-1, 1):
    a = at(k, 0.0)
    parts.append(tube([tuple(a + Vector((-0.02 * k, -0.02, 0.0))), (0.235 * k, 0.16, 1.27), (0.13 * k, 0.33, 1.235), (0, 0.385, 1.225)], 0, 7, color=RED, color2=RED_LOW, radii=[0.05, 0.045, 0.036, 0.03]))
    parts.append(aimed((0, 0.40, 1.225), (0.15 * k, 0.40, 1.27), [(0.016, 0), (0.05, 0.55), (0.045, 0.85), (0.012, 1.0)], seg=8, sy=0.5, color=RED, color2=RED_LOW))
    parts.append(aimed((0, 0.40, 1.22), (0.075 * k, 0.43, 1.09), [(0.014, 0), (0.03, 0.6), (0.036, 1.0)], seg=6, sy=0.45, color=RED, color2=RED_LOW))
parts.append(ball(0.036, (0, 0.415, 1.225), color=RED_LOW, detail=1))

body = join("cape", parts, auto_smooth=60)
occlude(body, rays=28, reach=0.3, strength=0.6, ground=False)
# from the shoulders over to the two joints of the tail
groups = {b: body.vertex_groups.new(name=b) for b in ("chest", "tail1", "tail2")}
def step(a, b, x): t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t)
for v in body.data.vertices:
    back = step(0.25, 0.75, -v.co.y); far = step(0.6, 1.05, -v.co.y) * 0.7
    for b, w in (("chest", 1 - back), ("tail1", back * (1 - far)), ("tail2", back * far)):
        if w > 0.001: groups[b].add([v.index], w, "REPLACE")
rig_o = armature(BONES)
skin(body, rig_o)
export([rig_o, body], "assets/actors/cape.glb")
