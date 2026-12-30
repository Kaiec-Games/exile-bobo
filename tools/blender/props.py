# All scenery. Rebuild some only with: ... -P tools/blender/props.py -- hut boat
# Sizes follow Island.PROPS; Blender (x, y, z) is Godot (x, z, -y), front is +Y.
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kit import *

GRASS, GRASS_DARK, SAND, ROCK, DIRT = "#6fc24a", "#2f8f56", "#f7dda0", "#8c86a8", "#b9805a"
WOOD, WOOD_DARK, WOOD_LIGHT, CLOTH = "#a5653b", "#6e3f35", "#d99a5b", "#fff0cf"
CORAL, TEAL, BRASS, STEEL, LAMP, INK = "#ff6b57", "#1fa7a8", "#f2b544", "#54628a", "#ffe08a", "#14233f"
LEAF_TIP = mix(GRASS, LAMP, 0.35)
STONE = mix(ROCK, SAND, 0.3)

def lerp(a, b, t): return a + (b - a) * t

def curve(table, x):
    """Piecewise linear lookup in [(x, y), ...]."""
    if x <= table[0][0]: return table[0][1]
    for (a, va), (b, vb) in zip(table, table[1:]):
        if x <= b: return lerp(va, vb, (x - a) / (b - a))
    return table[-1][1]

# ---------------------------------------------------------------- plants and stone

def palm():
    rnd = random.Random(3); parts = []
    H = 6.3
    def axis(t): return Vector((1.25 * t * t, 0.25 * math.sin(t * 2.6) * t, H * t))
    segs = 9; n = 8; verts = []; faces = []; cols = []
    for k in range(segs):
        t0 = k / segs; t1 = (k + 1) / segs
        for t, f in ((t0, 0.86), (t1, 1.1)):
            c = axis(t)
            if k == 0 and t == t0: c = c + Vector((0, 0, -0.5)); f = 1.25
            r = lerp(0.42, 0.25, t) * f
            verts += [c + Vector((r * math.cos(math.tau * (i + k * 0.5) / n), r * math.sin(math.tau * (i + k * 0.5) / n), 0)) for i in range(n)]
        base = k * 2 * n
        col = mix(DIRT, SAND, 0.3) if k % 2 == 0 else mix(DIRT, WOOD_LIGHT, 0.35)
        for i in range(n):
            j = (i + 1) % n
            faces.append([base + i, base + j, base + n + j, base + n + i]); cols.append(col)
        faces.append([base + n + i for i in range(n)]); cols.append(mix(DIRT, SAND, 0.65))
    parts.append(poly(verts, faces, cols, smooth=False, recalc=False, fade=0.18))
    top = axis(1.0)
    def leaf(yaw, length, rise, droop, width, tone, z):
        d = Vector((math.cos(yaw), math.sin(yaw), 0)); s = Vector((-d.y, d.x, 0))
        verts = []; cs = []; faces = []
        steps = 6
        for k in range(steps):
            t = k / steps
            p = top + Vector((0, 0, z)) + d * (length * t) + Vector((0, 0, rise * math.sin(t * math.pi * 0.62) - droop * t * t))
            w = width * math.sin(math.pi * (0.12 + 0.86 * t)) * (1.0 if k % 2 else 0.78)
            sag = w * 0.42
            verts += [p + s * w - Vector((0, 0, sag)), p + Vector((0, 0, 0.07)), p - s * w - Vector((0, 0, sag)), p - Vector((0, 0, 0.07))]
            edge = mix(tone, LEAF_TIP, t * 0.8)
            cs += [edge, mix(tone, GRASS_DARK, 0.5 * (1 - t)), edge, mix(tone, GRASS_DARK, 0.75)]
        tip = len(verts)
        verts.append(top + Vector((0, 0, z)) + d * length + Vector((0, 0, rise * math.sin(math.pi * 0.62) - droop))); cs.append(LEAF_TIP)
        for k in range(steps - 1):
            a = k * 4; b = a + 4
            for i in range(4):
                j = (i + 1) % 4; faces.append([a + i, a + j, b + j, b + i])
        a = (steps - 1) * 4
        for i in range(4): faces.append([a + i, a + (i + 1) % 4, tip])
        faces.append([0, 3, 2, 1])
        return poly(verts, faces, per_vertex(cs), smooth=False, fade=0.1)
    for i in range(8):
        low = i % 2
        parts.append(leaf(math.tau * i / 8 + rnd.uniform(-0.18, 0.18) + 0.2, rnd.uniform(3.2, 3.6) if low else rnd.uniform(2.6, 3.0),
            0.75 if low else 1.35, 1.9 if low else 1.2, rnd.uniform(0.82, 0.95), GRASS if i % 4 else mix(GRASS, GRASS_DARK, 0.3), 0.15 if low else 0.3))
    parts.append(ball(0.34, top + Vector((0, 0, 0.12)), (1, 1, 1.25), color=mix(GRASS_DARK, WOOD, 0.4), detail=1))
    for i, a in enumerate((0.4, 2.5, 4.4)):
        parts.append(ball(0.25, top + Vector((0.4 * math.cos(a), 0.4 * math.sin(a), -0.38 - 0.07 * i)), color=WOOD, color2=WOOD_DARK, detail=2 if i == 0 else 1))
    return parts, {"reach": 0.9, "strength": 0.8, "lift": 0.25}

def pine():
    rnd = random.Random(5); parts = []
    parts.append(lathe([(0.66, -0.5, WOOD_DARK), (0.5, 0.25, WOOD), (0.42, 1.2, WOOD), (0.26, 3.6, WOOD_DARK), (0.1, 5.5, WOOD_DARK)], seg=8, smooth=False))
    tiers = [(1.95, 2.55, 2.0), (3.15, 2.2, 1.9), (4.35, 1.85, 1.75), (5.45, 1.45, 1.6), (6.45, 1.08, 1.55)]
    for k, (z, r, h) in enumerate(tiers):
        n = 11 - k // 2; off = Vector((0.09 * k * k / 4, -0.03 * k, 0)); spin = k * 0.55
        verts = []; cs = []; faces = []
        body = mix(GRASS_DARK, GRASS, 0.3 + k * 0.1)
        for i in range(n * 2):
            a = spin + math.tau * i / (n * 2); tip = i % 2 == 0
            rr = r * (rnd.uniform(0.95, 1.08) if tip else 0.74)
            verts.append(off + Vector((rr * math.cos(a), rr * math.sin(a), z + (-0.22 if tip else 0.08) + rnd.uniform(-0.05, 0.05))))
            cs.append(mix(GRASS, LEAF_TIP, 0.7 + 0.07 * k) if tip else body)
        for i in range(n):
            a = spin + math.tau * (i + 0.25) / n
            verts.append(off + Vector((r * 0.5 * math.cos(a), r * 0.5 * math.sin(a), z + h * 0.45))); cs.append(body)
        apex = len(verts); verts.append(off * 1.25 + Vector((0, 0, z + h if k < 4 else 8.15))); cs.append(mix(body, GRASS, 0.4) if k < 4 else LEAF_TIP)
        under = len(verts); verts.append(off + Vector((0, 0, z + 0.45))); cs.append(shade(GRASS_DARK, 0.4))
        for i in range(n):
            m0 = n * 2 + i; m1 = n * 2 + (i + 1) % n
            a, b, c = i * 2, i * 2 + 1, (i * 2 + 2) % (n * 2)
            faces += [[a, b, m0], [b, c, m1], [b, m1, m0], [m0, m1, apex]]
        for i in range(n * 2): faces.append([(i + 1) % (n * 2), i, under])
        parts.append(poly(verts, faces, per_vertex(cs), smooth=False, recalc=False, fade=0.12))
    return parts, {"reach": 1.1, "strength": 0.85, "lift": 0.2}

def bush():
    spec = [((0, 0, 0.55), 0.72, (1, 1, 0.95)), ((0.68, 0.18, 0.34), 0.52, (1, 1, 0.9)), ((-0.66, 0.06, 0.38), 0.56, (1, 1, 0.9)),
            ((0.1, -0.56, 0.3), 0.47, (1, 1, 0.9)), ((-0.12, 0.55, 0.33), 0.5, (1, 1, 0.9))]
    puffs = []
    for i, (at, r, sc) in enumerate(spec):
        col = mix(GRASS, LEAF_TIP, 0.45) if i in (0, 3) else GRASS
        puffs.append(ball(r, at, sc, color=col, color2=shade(GRASS_DARK, 0.15), detail=2, noise=0.09, seed=i + 2))
    cull_inside(puffs, [Vector(s[0]) for s in spec], [s[1] for s in spec], [s[2] for s in spec], 0.96)
    parts = list(puffs)
    for at in ((0.2, 0.62, 0.72), (0.98, 0.28, 0.55), (-0.45, 0.35, 0.9), (0.3, -0.9, 0.52)):
        p = Vector(at); r = 0.11
        parts.append(hull([p + Vector(v) * r for v in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))], CORAL, fade=0.3))
    return parts, {"reach": 0.6, "strength": 0.75, "lift": 0.12}

def boulder(at, rx, ry, top, seed, col, n=7, bevel=0.0):
    rnd = random.Random(seed); pts = []
    for z, k, cnt, phase in ((-0.5, 0.95, n, 0), (top * 0.3, 1.0, n, 0.5), (top * 0.78, 0.9, n, 0.1), (top, 0.74, max(n - 2, 4), 0.4)):
        for i in range(cnt):
            a = math.tau * (i + phase + rnd.uniform(-0.22, 0.22)) / cnt
            rr = k * rnd.uniform(0.9, 1.05)
            zz = z if z in (-0.5, top) else z + rnd.uniform(-0.12, 0.12) * top
            pts.append(Vector(at) + Vector((rx * rr * math.cos(a), ry * rr * math.sin(a), zz)))
    o = hull(pts, col, fade=0.3)
    if bevel:
        bpy.context.view_layer.objects.active = o
        m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = 1; m.limit_method = "ANGLE"; m.angle_limit = math.radians(25)
        bpy.ops.object.modifier_apply(modifier="b")
    return o

def moss(cx, cy, z, rx, ry, seed, n=9, drop=0.22, col=GRASS, out=1.0):
    """Cushion of grass with a drooping, uneven edge; its flat top sits at z."""
    rnd = random.Random(seed); verts = []; cs = []; faces = []
    for i in range(n):
        a = math.tau * i / n
        k = rnd.uniform(0.9, 1.08) * out
        d = drop * (1.5 if i % 2 else 0.6) * rnd.uniform(0.8, 1.2)
        verts += [(cx + rx * k * 0.86 * math.cos(a), cy + ry * k * 0.86 * math.sin(a), z), (cx + rx * k * math.cos(a), cy + ry * k * math.sin(a), z - 0.07),
                  (cx + rx * k * 0.99 * math.cos(a), cy + ry * k * 0.99 * math.sin(a), z - d - 0.08), (cx + rx * k * 0.8 * math.cos(a), cy + ry * k * 0.8 * math.sin(a), z - 0.1)]
        cs += [mix(col, LEAF_TIP, 0.35), col, mix(col, GRASS_DARK, 0.6), GRASS_DARK]
    for i in range(n):
        a = i * 4; b = ((i + 1) % n) * 4
        for k in range(3): faces.append([a + k + 1, b + k + 1, b + k, a + k])
    faces.append([i * 4 for i in range(n)])
    return poly(verts, faces, per_vertex(cs), smooth=False, fade=0.05)

def rock():
    parts = [boulder((0, 0, 0), 1.45, 1.4, 1.98, 11, STONE, 7, bevel=0.09),
             boulder((1.0, 0.75, 0), 0.62, 0.55, 0.85, 4, mix(ROCK, SAND, 0.5), 4),
             boulder((-1.05, -0.75, 0), 0.52, 0.5, 0.6, 8, mix(ROCK, SAND, 0.15), 4),
             moss(-0.05, 0.02, 2.02, 1.18, 1.13, 2, n=7, drop=0.34)]
    return parts, {"reach": 0.9, "strength": 0.8, "lift": 0.15, "smooth": 20, "inset": 0.12}

def slab(z0, z1, hx, hy, seed, col, off=(0, 0), ch=0.16, n=10):
    """Irregular rounded-rectangle layer of rock with a chamfered top edge."""
    rnd = random.Random(seed); ring = []
    for i in range(n):
        a = math.tau * (i + 0.5 + rnd.uniform(-0.4, 0.4)) / n
        c, s = math.cos(a), math.sin(a)
        k = (abs(c) ** 4 + abs(s) ** 4) ** -0.25 * rnd.uniform(0.82, 1.04)
        ring.append((off[0] + hx * c * k, off[1] + hy * s * k))
    verts = []; faces = []; cols = []
    for z, k in ((z0, 0.95), (z1 - ch, 1.0), (z1, 0.9)):
        verts += [(off[0] + (x - off[0]) * k, off[1] + (y - off[1]) * k, z) for x, y in ring]
    for row, c in ((0, col), (1, mix(col, SAND, 0.3))):
        for i in range(n):
            j = (i + 1) % n; a = row * n
            faces.append([a + i, a + j, a + n + j, a + n + i]); cols.append(mix(c, ROCK, 0.3) if i % 3 == 0 and row == 0 else c)
    faces.append([2 * n + i for i in range(n)]); cols.append(mix(col, SAND, 0.2))
    faces.append([i for i in range(n)][::-1]); cols.append(shade(col, 0.3))
    return poly(verts, faces, cols, smooth=False, fade=0.25)

def cliff():
    warm = mix(ROCK, DIRT, 0.65); cool = mix(ROCK, DIRT, 0.25)
    parts = [slab(-0.5, 0.95, 2.25, 1.65, 1, cool), slab(0.86, 1.6, 1.88, 1.34, 2, warm, (0.22, -0.12)),
             slab(1.5, 2.85, 2.08, 1.55, 3, STONE, (-0.12, 0.04)), slab(2.75, 3.76, 2.2, 1.6, 4, mix(ROCK, SAND, 0.45)),
             moss(0, 0, 3.8, 2.14, 1.55, 7, n=13, drop=0.3),
             boulder((-1.55, 0.95, 0), 0.62, 0.62, 2.5, 13, STONE, 5), boulder((1.7, 1.25, 0), 0.55, 0.45, 0.85, 3, warm, 4), boulder((-1.85, -1.1, 0), 0.5, 0.5, 0.6, 9, cool, 4),
             moss(-1.0, 1.42, 1.66, 0.6, 0.28, 5, n=6, drop=0.16), moss(1.2, -1.4, 2.91, 0.65, 0.3, 6, n=6, drop=0.16)]
    return parts, {"reach": 1.0, "strength": 0.75, "lift": 0.15, "smooth": 20, "inset": 0.2}

# ---------------------------------------------------------------- boat and cargo

def strip_hull(ys, profile, rows, colors, lip=0.04, skip=None):
    """Clinker hull: one band per plank row, each overlapping the one below by a small lip.
    profile(y, f) -> (half width, z) for f from 0 (keel) to 1 (rail)."""
    verts = []; faces = []; cols = []
    for sx in (-1, 1):
        for r in range(rows):
            f0 = r / rows; f1 = (r + 1) / rows; base = len(verts)
            for y in ys:
                w0, z0 = profile(y, f0); w1, z1 = profile(y, f1)
                verts += [(sx * (w0 + (lip if r else 0)), y, z0), (sx * w1, y, z1), (sx * (w1 + lip), y, z1)]
            for i in range(len(ys) - 1):
                if skip and skip(sx, r, (ys[i] + ys[i + 1]) / 2): continue
                a = base + i * 3; b = a + 3
                q = [a, b, b + 1, a + 1]; l = [a + 1, b + 1, b + 2, a + 2]
                c = colors[r]
                faces.append(q if sx > 0 else q[::-1]); cols.append(c)
                if r < rows - 1:
                    faces.append(l if sx > 0 else l[::-1]); cols.append(shade(c, 0.4))
    return poly(verts, faces, cols, smooth=False, recalc=False, fade=0.12)

def boat():
    ys = [-2.55, -2.0, -1.2, -0.3, 0.7, 1.55, 2.15, 2.55, 2.75]
    width = [(-2.55, 0.8), (-2.0, 1.02), (-0.8, 1.17), (0.4, 1.17), (1.55, 0.88), (2.15, 0.56), (2.55, 0.27), (2.75, 0.04)]
    rail = [(-2.55, 1.52), (-1.6, 1.34), (-0.3, 1.24), (0.9, 1.31), (1.9, 1.5), (2.75, 1.74)]
    keel = [(-2.55, 0.34), (-1.8, 0.13), (1.4, 0.13), (2.15, 0.34), (2.75, 1.0)]
    def prof(y, f):
        w = curve(width, y); k = curve(keel, y); r = curve(rail, y)
        return w * curve([(0, 0.06), (0.25, 0.66), (0.5, 0.9), (0.75, 0.98), (1, 1.0)], f), lerp(k, r, f ** 1.15)
    parts = [strip_hull(ys, prof, 4, [WOOD_DARK, TEAL, TEAL, CORAL], lip=0.035)]
    # inside, facing inwards
    verts = []; faces = []; cols = []; fr = (0.06, 0.3, 0.65, 1.0)
    for sx in (-1, 1):
        base = len(verts)
        for y in ys:
            for f in fr:
                w, z = prof(y, f); verts.append((sx * max(w - 0.11, 0.0), y, z + (0.08 if f < 0.2 else 0)))
        for i in range(len(ys) - 1):
            for r in range(3):
                a = base + i * 4 + r; q = [a, a + 1, a + 5, a + 4]
                faces.append(q if sx > 0 else q[::-1]); cols.append(WOOD if r % 2 else WOOD_LIGHT)
    n = len(ys) * 4
    for i in range(len(ys) - 1):
        a = i * 4; b = a + n
        faces.append([a, b, b + 4, a + 4]); cols.append(WOOD)
    parts.append(poly(verts, faces, cols, smooth=False, recalc=False, fade=0.1))
    # transom
    tv = []
    for sx in (1, -1):
        col = [prof(-2.55, i / 4) for i in range(5)]
        col = col if sx > 0 else col[::-1]
        tv += [(sx * (w + 0.02), -2.55, z) for w, z in col]
    back = [(x, -2.42, z) for x, _, z in tv]
    k = len(tv)
    parts.append(poly(tv + back, [list(range(k)), [k + i for i in range(k)][::-1]] + [[i, k + i, k + (i + 1) % k, (i + 1) % k] for i in range(k)], WOOD, smooth=False))
    for sx in (-1, 1):
        path = [(sx * (prof(y, 1)[0] + 0.0), y, prof(y, 1)[1] + 0.03) for y in ys[:-1]] + [(0, 2.76, 1.76)]
        parts.append(tube(path, 0.11, CLOTH, seg=4, smooth=False))
    parts.append(tube([(-0.84, -2.55, 1.55), (0.84, -2.55, 1.55)], 0.09, CLOTH, seg=6, smooth=False))
    parts.append(tube([(0, 2.7, 0.9), (0, 2.82, 1.93)], [0.1, 0.12], WOOD_DARK, seg=6, smooth=False))
    parts.append(plank((2.02, 0.34, 0.1), (0, 0.55, 1.02), color=WOOD_LIGHT))
    parts.append(plank((1.76, 0.34, 0.1), (0, 1.55, 1.1), color=WOOD_LIGHT))
    # tarp over the stern half: what one stands on
    verts = []; faces = []; cols = []; tys = [-2.35, -1.75, -1.1, -0.55, -0.1]; m = 5
    for j, y in enumerate(tys):
        w, z = prof(y, 1)
        crown = (1.64, 1.7, 1.66, 1.62, 1.46)[j]
        for i in range(m):
            u = -1 + 2 * i / (m - 1)
            verts.append((u * (w + 0.05), y, z + 0.11 + (crown - z - 0.11) * (1 - u * u)))
    for j in range(len(tys) - 1):
        for i in range(m - 1):
            a = j * m + i; faces.append([a, a + 1, a + m + 1, a + m]); cols.append(SAND if (j + 0) % 2 else CLOTH)
    edge = [i for i in range(m)] + [j * m + m - 1 for j in range(1, len(tys))] + [(len(tys) - 1) * m + i for i in range(m - 2, -1, -1)] + [j * m for j in range(len(tys) - 2, 0, -1)]
    low = {}
    for i in edge:
        low[i] = len(verts); x, y, z = verts[i]; verts.append((x, y, z - 0.2))
    for a, b in zip(edge, edge[1:] + edge[:1]):
        faces.append([b, a, low[a], low[b]]); cols.append(mix(SAND, DIRT, 0.3))
    parts.append(poly(verts, faces, cols, smooth=False, recalc=False, fade=0.1))
    def oar(a, b):
        a = Vector(a); b = Vector(b); d = (b - a).normalized()
        o = [tube([a, b], 0.055, WOOD_LIGHT, seg=6, smooth=False)]
        side = d.orthogonal().normalized(); up = d.cross(side)
        pts = []
        for t, w in ((-0.05, 0.06), (0.25, 0.17), (0.7, 0.19), (0.8, 0.12)):
            c = b + d * t
            for s in (-1, 1):
                for u in (-1, 1): pts.append(c + side * s * w + up * u * 0.035)
        o.append(hull(pts, CORAL))
        o.append(tube([a - d * 0.02, a + d * 0.24], 0.08, WOOD_DARK, seg=6, smooth=False))
        return o
    parts += oar((-1.05, 1.3, 1.42), (0.8, 0.12, 1.46))
    parts += oar((1.62, -1.5, 0.08), (1.24, -0.2, 1.15))
    for y in (-1.45, 1.25):
        parts.append(cbox((1.5, 0.42, 0.62), (0, y, -0.12), color=WOOD_DARK, ch=0.07, taper=0.8))
    return parts, {"reach": 0.8, "strength": 0.75, "lift": 0.1, "inset": 0.1}

def barrel(at, r, h, col, hoop=STEEL, seg=12, rot=(0, 0, 0)):
    p = [(r * 0.8, 0, col), (r * 0.94, h * 0.13, hoop), (r * 1.01, h * 0.26, col), (r, h * 0.5, col), (r * 1.01, h * 0.74, hoop),
         (r * 0.94, h * 0.87, col), (r * 0.82, h, WOOD_LIGHT), (r * 0.66, h - 0.03, WOOD_LIGHT)]
    return lathe(p, seg, at, rot, smooth=False, fade=0.2)

def crate(c, size, col=mix(WOOD_LIGHT, SAND, 0.4)):
    cx, cy = c; sx, sy, h = size
    parts = [cbox((sx - 0.08, sy - 0.08, h - 0.06), (cx, cy, (h - 0.06) / 2), color=col, ch=0.02)]
    for dx in (-1, 1):
        for dy in (-1, 1):
            parts.append(plank((0.13, 0.13, h), (cx + dx * (sx / 2 - 0.065), cy + dy * (sy / 2 - 0.065), h / 2), color=WOOD_LIGHT))
    for dy in (-1, 1):
        parts.append(plank((0.12, 0.04, h * 0.95), (cx, cy + dy * (sy / 2 - 0.035), h / 2), rot=(0, math.radians(42), 0), color=WOOD, face=("-" if dy < 0 else "") + "y", ch=0.015))
    return parts

def barrels():
    parts = [barrel((-0.48, 0.06, 0), 0.5, 1.3, mix(WOOD_LIGHT, CORAL, 0.3))]
    parts += crate((0.52, -0.08), (0.9, 1.0, 0.74))
    a = math.radians(90)
    parts.append(barrel((0.56, -0.54, 0.72 + 0.29), 0.29, 0.92, TEAL, BRASS, 10, rot=(-a, 0, 0)))
    for dy in (-0.3, 0.24):
        parts.append(cbox((0.56, 0.12, 0.14), (0.54, dy - 0.08, 0.78), color=WOOD_DARK, ch=0.03))
    ring = [(-0.48 + 0.25 * math.cos(t), 0.06 + 0.25 * math.sin(t), 1.31) for t in [math.tau * i / 10 for i in range(11)]]
    parts.append(tube(ring, 0.045, SAND, seg=5))
    ring = [(-0.46 + 0.14 * math.cos(t), 0.08 + 0.14 * math.sin(t), 1.33) for t in [math.tau * i / 8 for i in range(9)]]
    parts.append(tube(ring, 0.04, mix(SAND, DIRT, 0.3), seg=4))
    parts.append(tube([(-0.24, 0.1, 1.33), (0.02, 0.2, 1.28), (0.08, 0.3, 0.8), (0.2, 0.55, 0.05), (0.5, 0.62, 0.04)], 0.04, SAND, seg=5))
    return parts, {"reach": 0.6, "strength": 0.8, "lift": 0.1, "inset": 0.08}

def pier():
    rnd = random.Random(8); parts = []
    y = -7.0; i = 0
    while y < 6.99:
        d = min(rnd.uniform(0.66, 0.84), 7.0 - y)
        if 7.0 - y - d < 0.3: d = 7.0 - y
        col = (WOOD_LIGHT, mix(WOOD_LIGHT, WOOD, 0.5), mix(WOOD_LIGHT, SAND, 0.35))[(i + rnd.randrange(2)) % 3]
        parts.append(plank((rnd.uniform(2.9, 3.08), d - 0.04, 0.16), (rnd.uniform(-0.04, 0.04), y + d / 2, 1.12 - rnd.uniform(0, 0.012)),
            rot=(0, 0, rnd.uniform(-0.012, 0.012)), color=col, ch=0.035))
        y += d; i += 1
    for x in (-1.1, 1.1):
        parts.append(plank((0.3, 13.9, 0.26), (x, 0, 0.91), color=WOOD_DARK, face="x" if x > 0 else "-x", ch=0.05))
    ys = (-6.6, -3.3, 0, 3.3, 6.6)
    for y in ys:
        for sx in (-1, 1):
            tall = 1.62 + rnd.uniform(-0.08, 0.2); x = sx * 1.58
            lean = (rnd.uniform(-0.035, 0.035), rnd.uniform(-0.035, 0.035), rnd.uniform(0, 1))
            parts.append(lathe([(0.27, -1.6, GRASS_DARK), (0.23, 0.5, WOOD), (0.21, tall - 0.28, CLOTH), (0.24, tall - 0.12, WOOD_LIGHT), (0.21, tall, WOOD_LIGHT), (0.1, tall + 0.1, WOOD_LIGHT)],
                6, (x, y, 0), lean, smooth=False))
    for y in (ys[0], ys[-1]):
        parts.append(plank((2.9, 0.2, 0.2), (0, y, 0.72), color=WOOD_DARK, face="y", ch=0))
    for a, b in ((-3.3, 0), (0, 3.3)):
        for sx in (-1, 1):
            parts.append(tube([(sx * 1.6, a + (b - a) * t, 1.42 - 0.3 * math.sin(math.pi * t)) for t in (0, 0.3, 0.7, 1)], 0.055, SAND, seg=3, smooth=False, caps=False))
    return parts, {"reach": 0.8, "strength": 0.75, "ground": False, "inset": 0.12}

def gate():
    """Two posts and a heavy beam with a cloth: walk under it ducking."""
    parts = []
    for i, (z, h, col) in enumerate(((1.69, 0.46, WOOD_LIGHT), (2.2, 0.5, WOOD), (2.74, 0.5, WOOD_LIGHT))):
        parts.append(cbox((12.0, 0.42, h), (0, 0.02 * (i - 1), z), (0, 0.004 * (i - 1), 0), color=col, ch=0.06))
    for sx in (-1, 1):
        parts.append(lathe([(0.42, -0.4, GRASS_DARK), (0.36, 0.3, WOOD_DARK), (0.3, 3.0, WOOD_DARK), (0.37, 3.08, CLOTH), (0.37, 3.3, CLOTH), (0.16, 3.45, CORAL)], 8, (sx * 6.2, 0, 0), smooth=False))
    for i in range(12):
        parts.append(cbox((0.8, 0.5, 0.2), (-5.5 + i, 0, 1.56), color=CORAL if i % 2 else CLOTH, ch=0.03))
    return parts, {"reach": 0.8, "strength": 0.6}

# ---------------------------------------------------------------- buildings

def frame(centre, w, h, along, out, col=CLOTH, pane=LAMP, t=0.16, cross=True, depth=0.14):
    """Fat window on a wall: `along` is the wall direction, `out` its outward normal (both axis aligned)."""
    a = Vector(along); n = Vector(out); c = Vector(centre); up = Vector((0, 0, 1))
    face = ("-" if n.x + n.y < 0 else "") + ("x" if abs(n.x) > 0.5 else "y")
    def board(u, z, lu, lz, d, lift, color, ch=0.0):
        size = [abs(a[i]) * lu + abs(n[i]) * d for i in range(3)]; size[2] = lz
        return plank(size, c + a * u + up * z + n * lift, color=color, face=face, ch=ch)
    parts = [board(0, 0, w, h, 0.05, 0.02, pane, 0.012),
             board(0, h / 2 + t * 0.4, w + t * 2.6, t * 1.2, depth * 1.25, depth * 0.55, col, 0.025), board(0, -h / 2 - t * 0.4, w + t * 2.2, t, depth * 1.5, depth * 0.65, col, 0.025),
             board(-w / 2 - t * 0.3, 0, t, h - t * 0.3, depth, depth * 0.45, col), board(w / 2 + t * 0.3, 0, t, h - t * 0.3, depth, depth * 0.45, col)]
    if cross:
        parts += [board(0, 0.03, 0.07, h - 0.05, 0.04, 0.075, WOOD_DARK), board(0, 0.03, w - 0.03, 0.07, 0.04, 0.062, WOOD_DARK)]
    return parts

def lantern(at):
    x, y, z = at
    return [tube([(x, y, z + 0.55), (x, y, z + 0.3)], 0.025, INK, seg=4),
            lathe([(0.0, z + 0.34, BRASS), (0.2, z + 0.2, BRASS), (0.18, z + 0.16, LAMP), (0.14, z + 0.16, LAMP), (0.17, z - 0.14, BRASS),
                   (0.19, z - 0.16, BRASS), (0.12, z - 0.26, BRASS), (0.0, z - 0.3, BRASS)], 6, (x, y, 0), smooth=False, fade=0.05)]

def awning(y, sign, width, col, x=0.0):
    """Striped cloth sloping away from the roof edge, scalloped hem."""
    parts = []; n = 6; w = width / n
    for i in range(n):
        x0 = x - width / 2 + i * w; x1 = x0 + w - 0.001; c = col if i % 2 == 0 else CLOTH
        prof = [(y - sign * 0.06, 3.19), (y + sign * 0.55, 3.05), (y + sign * 1.02, 2.8)]
        verts = []
        for px in (x0, x1):
            verts += [(px, py, pz) for py, pz in prof] + [(px, py, pz - 0.06) for py, pz in prof]
        faces = [[0, 1, 7, 6], [1, 2, 8, 7], [3, 9, 10, 4], [4, 10, 11, 5], [2, 5, 11, 8]]
        if i == 0: faces += [[0, 3, 4, 1], [1, 4, 5, 2]]
        if i == n - 1: faces += [[6, 7, 10, 9], [7, 8, 11, 10]]
        if sign > 0: faces = [f[::-1] for f in faces]
        parts.append(poly(verts, faces, c, smooth=False, recalc=False, fade=0.05))
        ey, ez = prof[-1]; m = (x0 + x1) / 2
        flap = [(x0, ey + sign * 0.001, ez - 0.02), (x1, ey + sign * 0.001, ez - 0.02), (x1, ey + sign * 0.02, ez - 0.17), (m, ey + sign * 0.03, ez - 0.27), (x0, ey + sign * 0.02, ez - 0.17)]
        verts = flap + [(vx, vy - sign * 0.05, vz) for vx, vy, vz in flap]
        parts.append(poly(verts, [[0, 1, 2, 3, 4], [9, 8, 7, 6, 5]], c, smooth=False, recalc=False, fade=0.15))
    for px in (x - width / 2 + 0.06, x + width / 2 - 0.06):
        parts.append(tube([(px, y + sign * 0.94, 2.68), (px, y - sign * 0.55, 2.35)], 0.05, WOOD_DARK, seg=5, smooth=False))
    return parts

def hut():
    rnd = random.Random(12); parts = []
    woods = (WOOD_LIGHT, mix(WOOD_LIGHT, WOOD, 0.45), mix(WOOD_LIGHT, SAND, 0.25))
    def wall(axis, fixed, a, b, face):
        n = max(1, round((b - a) / 0.56)); w = (b - a) / n
        for i in range(n):
            d = 0.3 if i % 2 else 0.25
            size = (w, d, 3.42) if axis == 0 else (d, w, 3.42)
            at = [0, 0, 1.21]; at[axis] = a + w * (i + 0.5); at[1 - axis] = fixed
            col = woods[rnd.randrange(3)]
            parts.append(plank(size, at, color=col, face=face, ch=0.045, skip=(0, 2)))
    for sx in (-1, 1):
        wall(1, sx * 3.84, -2.7, 2.7, "x" if sx > 0 else "-x")
    for sy in (-1, 1):
        for x0, x1 in ((-3.7, -1.3), (1.3, 3.7)):
            wall(0, sy * 2.84, x0, x1, "y" if sy > 0 else "-y")
    def beam(size, at, col=WOOD_DARK, rot=(0, 0, 0), ch=0.06):
        parts.append(cbox(size, at, rot, col, ch))
    for sx in (-1, 1):
        for sy in (-1, 1):
            beam((0.46, 0.46, 3.72), (sx * 3.82, sy * 2.82, 1.35), rot=(sy * 0.006, sx * 0.008, 0), ch=0.09)
    for sy in (-1, 1):
        for sx in (-1, 1):
            beam((0.32, 0.42, 3.55), (sx * 1.17, sy * 2.83, 1.27), rot=(0, sx * 0.006, 0))
        beam((7.5, 0.36, 0.34), (0, sy * 2.84, 3.04), WOOD, (0, rnd.uniform(-0.006, 0.006), 0))
        for sx in (-1, 1):
            parts.append(plank((2.3, 0.12, 0.2), (sx * 2.5, sy * 3.0, 0.42), (0, -0.018 * sx * sy, 0), WOOD_DARK, face=("" if sy > 0 else "-") + "y"))
    for sx in (-1, 1):
        beam((0.36, 5.3, 0.33), (sx * 3.85, 0, 3.035), WOOD)
        parts.append(plank((0.12, 5.2, 0.2), (sx * 4.01, 0, 0.42), color=WOOD_DARK, face="x" if sx > 0 else "-x"))
        # coloured panel with a window and braces either side
        face = "x" if sx > 0 else "-x"
        col = CORAL if sx > 0 else TEAL
        for dy in (-1, 1):
            parts.append(plank((0.1, 1.0, 2.2), (sx * 4.0, dy * 1.95, 1.72), color=col, face=face, ch=0))
            parts.append(plank((0.12, 0.17, 2.5), (sx * 4.06, dy * 1.95, 1.7), (dy * 0.38, 0, 0), WOOD_DARK, face=face, ch=0))
        parts += frame((sx * 4.0, 0, 1.75), 1.2, 1.1, (0, 1, 0), (sx, 0, 0))
    for sy, col in ((1, TEAL), (-1, CORAL)):
        for sx in (-1, 1):
            face = "y" if sy > 0 else "-y"
            parts.append(plank((1.9, 0.1, 1.75), (sx * 2.48, sy * 3.0, 1.66), color=col, face=face, ch=0.035))
            parts += frame((sx * 2.48, sy * 3.05, 1.68), 0.95, 0.95, (1, 0, 0), (0, sy, 0))
    # terrace: the collision slab is 9 x 7, 3.2 to 3.5
    for sy in (-1, 1):
        parts.append(cbox((9.0, 0.3, 0.2), (0, sy * 3.35, 3.3), color=CORAL, ch=0.06))
    for sx in (-1, 1):
        parts.append(cbox((0.3, 6.4, 0.19), (sx * 4.35, 0, 3.295), color=CORAL, ch=0.05))
    for x in (-2.9, -1.45, 0, 1.45, 2.9):
        parts.append(plank((0.22, 6.4, 0.16), (x, 0, 3.29), color=WOOD_DARK, face="x", ch=0))
    n = 10; d = 7.0 / n
    for i in range(n):
        parts.append(plank((9.0 - 0.08 * (i % 2), d - 0.02, 0.13), (0, -3.5 + d * (i + 0.5), 3.437), color=woods[(i * 2) % 3], ch=0.03))
    for sx in (-1, 1):
        for y in (-2.0, 2.0):
            parts.append(tube([(sx * 3.95, y, 2.55), (sx * 4.32, y, 3.18)], 0.08, WOOD_DARK, seg=4, smooth=False))
    for sy in (-1, 1):
        for x in (-3.3, 3.3):
            parts.append(tube([(x, sy * 2.95, 2.55), (x, sy * 3.32, 3.18)], 0.08, WOOD_DARK, seg=4, smooth=False))
    # low crooked parapet
    def post(x, y):
        h = rnd.uniform(0.5, 0.6)
        parts.append(plank((0.24, 0.24, h), (x, y, 3.48 + h / 2), (rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05), 0), WOOD_DARK, ch=0))
    for x in (-4.32, -2.16, 0, 2.16, 4.32):
        for sy in (-1, 1): post(x, sy * 3.32)
    for y in (-1.66, 0, 1.66):
        for sx in (-1, 1): post(sx * 4.32, y)
    for sy in (-1, 1):
        for x0, x1 in ((-4.45, 0.02), (-0.02, 4.45)):
            parts.append(tube([(x0, sy * 3.32, 3.9 + rnd.uniform(-0.02, 0.03)), (x1, sy * 3.32, 3.9 + rnd.uniform(-0.02, 0.03))], 0.075 if x0 < -1 else 0.062, CLOTH, seg=4, smooth=False))
    for sx in (-1, 1):
        parts.append(tube([(sx * 4.32, -3.4, 3.875), (sx * 4.32, 0, 3.85), (sx * 4.32, 3.4, 3.875)], 0.07, CLOTH, seg=4, smooth=False))
    parts += awning(3.5, 1, 2.9, CORAL)
    parts += awning(-3.5, -1, 2.9, TEAL)
    parts += lantern((1.72, 3.3, 2.62))
    parts.append(tube([(1.72, 3.02, 3.14), (1.72, 3.34, 3.18)], 0.04, INK, seg=4))
    return parts, {"reach": 1.0, "strength": 0.65, "lift": 0.15, "inset": 0.16}

def lighthouse():
    rnd = random.Random(4); parts = []
    stone = mix(ROCK, SAND, 0.25)
    parts.append(lathe([(2.95, -0.5, stone), (2.9, 0.55, stone), (2.68, 0.75, mix(stone, CLOTH, 0.3)), (2.6, 0.75, stone)], 16, smooth=False))
    for i in range(10):
        a = math.tau * (i + 0.3) / 10
        if abs(math.atan2(math.sin(a - math.pi / 2), math.cos(a - math.pi / 2))) < 0.55: continue
        parts.append(boulder((2.75 * math.cos(a), 2.75 * math.sin(a), 0), rnd.uniform(0.35, 0.55), rnd.uniform(0.35, 0.55), rnd.uniform(0.5, 1.05), i, mix(ROCK, STEEL, rnd.uniform(0, 0.35)), 5))
    def radius(z): return lerp(2.55, 1.92, (z - 0.7) / 11.9)
    prof = [(2.62, 0.7, CORAL)]; bands = 5; bh = 11.9 / bands
    for k in range(bands):
        z0 = 0.7 + k * bh; z1 = z0 + bh; col = CORAL if k % 2 == 0 else CLOTH
        mid = (z0 + z1) / 2
        prof += [(radius(z0) + 0.07, z0 + 0.02, col), (radius(mid) + 0.04, mid, col), (radius(z1) + 0.07, z1 - 0.1, col), (radius(z1) - 0.02, z1, col)]
    parts.append(lathe(prof, 16, fade=0.1))
    # gallery
    parts.append(lathe([(1.9, 12.45, WOOD_DARK), (2.05, 12.7, WOOD_DARK), (2.62, 13.0, TEAL), (2.68, 13.3, TEAL), (2.55, 13.36, WOOD_LIGHT), (1.5, 13.36, WOOD_LIGHT)], 16, smooth=False))
    for i in range(12):
        a = math.tau * i / 12
        parts.append(cbox((0.16, 0.16, 0.85), (2.4 * math.cos(a), 2.4 * math.sin(a), 13.74), (0, 0, a), CLOTH, 0.035))
    parts.append(tube([(2.4 * math.cos(math.tau * i / 24), 2.4 * math.sin(math.tau * i / 24), 14.16) for i in range(0, 25, 2)], 0.11, CLOTH, seg=6))
    # lantern room
    parts.append(lathe([(1.55, 13.34, CLOTH), (1.55, 13.82, BRASS), (1.62, 13.84, BRASS), (1.62, 13.96, BRASS), (1.2, 13.98, BRASS)], 16, smooth=False))
    parts.append(lathe([(1.18, 13.96, LAMP), (1.26, 14.6, LAMP), (1.18, 15.25, LAMP)], 16, fade=0.0))
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        parts.append(cbox((0.13, 0.13, 1.45), (1.4 * math.cos(a), 1.4 * math.sin(a), 14.62), (0, 0, a), INK, 0.025))
    parts.append(tube([(1.38 * math.cos(math.tau * i / 16), 1.38 * math.sin(math.tau * i / 16), 14.62) for i in range(17)], 0.05, INK, seg=4))
    # cap
    parts.append(lathe([(1.3, 15.2, WOOD_DARK), (2.05, 15.24, TEAL), (2.1, 15.42, TEAL), (1.62, 15.66, mix(TEAL, CLOTH, 0.15)), (1.3, 16.0, TEAL), (0.8, 16.34, mix(TEAL, CLOTH, 0.15)), (0.26, 16.52, BRASS), (0.14, 16.62, BRASS)], 16))
    parts.append(ball(0.26, (0, 0, 16.74), color=BRASS, color2=shade(BRASS), detail=2))
    # door on the front
    def arch(w, h, y, col, depth):
        pts = [(-w / 2, -0.4)] + [(w / 2 * math.cos(math.pi - math.pi * i / 8), h - w / 2 + w / 2 * math.sin(math.pi - math.pi * i / 8)) for i in range(9)] + [(w / 2, -0.4)]
        m = len(pts)
        verts = [(x, y + depth, z) for x, z in pts] + [(x, y - 0.4, z) for x, z in pts]
        faces = [list(range(m)), [m + i for i in range(m)][::-1]] + [[i, m + i, m + (i + 1) % m, (i + 1) % m] for i in range(m)]
        return poly(verts, faces, col, smooth=False)
    parts.append(arch(2.1, 3.1, 2.58, mix(stone, CLOTH, 0.35), 0.16))
    parts.append(arch(1.55, 2.78, 2.62, WOOD, 0.19))
    for x in (-0.39, 0.0, 0.39):
        parts.append(plank((0.06, 0.05, 2.05 if x else 2.35), (x, 2.82, 0.95 if x else 1.1), color=WOOD_DARK, face="y", ch=0.015))
    for z in (0.75, 1.8):
        parts.append(plank((1.35, 0.06, 0.14), (0, 2.85, z), color=STEEL, face="y", ch=0.02))
    parts.append(ball(0.09, (0.45, 2.92, 1.3), color=BRASS, detail=1))
    parts.append(cbox((2.4, 0.9, 0.42), (0, 2.9, -0.02), color=stone, ch=0.1))
    parts += lantern((1.35, 2.85, 2.55))
    parts.append(tube([(1.35, 2.4, 3.1), (1.35, 2.87, 3.12)], 0.05, INK, seg=4))
    # windows: front, sides and back at rising heights
    for z, along, out in ((5.1, (1, 0, 0), (0, 1, 0)), (7.4, (0, 1, 0), (1, 0, 0)), (9.8, (1, 0, 0), (0, -1, 0)), (7.4, (0, 1, 0), (-1, 0, 0)), (10.6, (1, 0, 0), (0, 1, 0))):
        r = radius(z) + 0.02
        parts += frame(Vector(out) * r + Vector((0, 0, z)), 0.6, 0.85, along, out, col=STEEL if 3 < z < 5.4 or 7.9 < z < 10.3 else CLOTH, depth=0.2)
        top = Vector(out) * (r + 0.05) + Vector((0, 0, z + 0.55))
        parts.append(tube([top - Vector(along) * 0.45, top + Vector((0, 0, 0.3)), top + Vector(along) * 0.45], 0.1, TEAL, seg=6, smooth=False))
    return parts, {"reach": 1.2, "strength": 0.75, "lift": 0.15, "inset": 0.12}

def shipwreck():
    rnd = random.Random(21); parts = []
    ys = [-9.0, -7.0, -5.0, -3.4, -2.0, -0.6, 0.8, 2.2, 3.8, 5.6, 7.2, 8.6, 9.5, 10.1]
    width = [(-9.0, 2.85), (-7.0, 3.2), (-4, 3.36), (3, 3.34), (6, 3.12), (7.6, 2.72), (8.6, 2.15), (9.5, 1.2), (10.1, 0.14)]
    keel = [(-9.0, 0.1), (-7, -0.5), (7.2, -0.5), (8.6, 0.2), (9.5, 1.2), (10.1, 2.4)]
    rows = 7
    def prof(y, f):
        w = curve(width, y); k = curve(keel, y)
        return w * curve([(0, 0.25), (0.15, 0.66), (0.3, 0.87), (0.55, 1.0), (0.8, 1.0), (1, 0.965)], f), lerp(k, 4.0, f)
    holes = {1: (-2.0, 0.8), 2: (-3.4, 2.2), 3: (-2.0, 2.2), 4: (-2.0, 0.8)}
    def skip(sx, r, y): return sx > 0 and r in holes and holes[r][0] < y < holes[r][1]
    cols = [mix(WOOD_DARK, GRASS_DARK, 0.6), mix(WOOD_DARK, GRASS_DARK, 0.35), WOOD, mix(WOOD, WOOD_DARK, 0.4), WOOD, TEAL, CORAL]
    parts.append(strip_hull(ys, prof, rows, cols, lip=0.08, skip=skip))
    # dark inner wall and ribs behind the breach
    iv = []; idx = []
    iy = [-3.6, -2.0, -0.6, 0.8, 2.4]
    for y in iy:
        for f in (0.0, 0.3, 0.55, 0.8):
            w, z = prof(y, f); iv.append((w - 0.75, y, z))
    faces = [[i * 4 + r, i * 4 + r + 4, i * 4 + r + 5, i * 4 + r + 1] for i in range(len(iy) - 1) for r in range(3)]
    parts.append(poly(iv, faces, shade(WOOD_DARK, 0.65), smooth=False, recalc=False))
    for y in (-2.6, -1.3, 0.1, 1.5):
        path = []
        for f in (0.05, 0.2, 0.36, 0.55, 0.75, 0.9):
            w, z = prof(y, f); path.append((w - 0.2, y + rnd.uniform(-0.05, 0.05), z))
        parts.append(tube(path, [0.19, 0.18, 0.17, 0.17, 0.16, 0.16], WOOD_LIGHT, seg=5, smooth=False))
    # splintered plank ends hanging out
    for x, y, z, rx, l in ((3.4, -2.7, 2.1, 0.35, 1.5), (3.35, 1.7, 1.45, -0.3, 1.3), (3.9, -0.5, 0.25, 0.08, 2.4)):
        parts.append(plank((0.14, l, 0.34), (x, y, z), rot=(rx, 0, 0.12), color=WOOD, face="x", ch=0.04))
    # stern
    k = []
    for f in [i / rows for i in range(rows + 1)]:
        w, z = prof(-9.0, f); k.append((w, z))
    outline = [(w, z) for w, z in k] + [(-w, z) for w, z in k[::-1]]
    m = len(outline)
    verts = [(x, -9.0, z) for x, z in outline] + [(x, -8.8, z) for x, z in outline]
    parts.append(poly(verts, [list(range(m)), [m + i for i in range(m)][::-1]] + [[i, m + i, m + (i + 1) % m, (i + 1) % m] for i in range(m)], WOOD, smooth=False))
    # deck
    y = -9.0; i = 0
    deck = (WOOD_LIGHT, mix(WOOD_LIGHT, WOOD, 0.5), mix(WOOD_LIGHT, SAND, 0.3))
    while y < 9.4:
        d = 0.74
        w0 = curve(width, y) * 0.965 + 0.02; w1 = curve(width, y + d) * 0.965 + 0.02
        x0, x1, ya, yb = w0, w1, y + 0.015, y + d - 0.015
        v = [(-x0, ya, 3.8), (x0, ya, 3.8), (x1, yb, 3.8), (-x1, yb, 3.8), (-x0, ya, 3.97), (x0, ya, 3.97), (x1, yb, 3.97), (-x1, yb, 3.97),
             (-x0 + 0.03, ya + 0.04, 4.0), (x0 - 0.03, ya + 0.04, 4.0), (x1 - 0.03, yb - 0.04, 4.0), (-x1 + 0.03, yb - 0.04, 4.0)]
        f = [[8, 9, 10, 11]]
        for a in range(4):
            b = (a + 1) % 4; f += [[a, b, 4 + b, 4 + a], [4 + a, 4 + b, 8 + b, 8 + a]]
        parts.append(poly(v, f, deck[(i + rnd.randrange(2)) % 3], smooth=False, recalc=False, fade=0.1))
        y += d; i += 1
    # low broken gunwale
    for sx in (-1, 1):
        for a, b in (((-9.05, -4.2), (-3.3, 2.8), (4.0, 8.7)) if sx < 0 else ((-9.05, -3.6), (2.5, 8.7))):
            pts = [a] + [v for v in ys if a < v < b] + [b]
            parts.append(tube([(sx * (curve(width, v) * 0.965 - 0.02), v, 4.11) for v in pts], 0.16, WOOD_DARK, seg=6, smooth=False))
        for v in (-8.6, -6.4, -4.6, 3.0, 5.0, 6.9, 8.4):
            parts.append(plank((0.28, 0.28, 0.6), (sx * (curve(width, v) * 0.965 - 0.02), v, 4.1), (rnd.uniform(-0.08, 0.08), sx * rnd.uniform(0, 0.1), 0), WOOD_DARK, ch=0.06))
    parts.append(tube([(0, 9.7, 1.8), (0, 10.25, 3.2), (0, 10.35, 4.45)], [0.24, 0.22, 0.2], WOOD_DARK, seg=6, smooth=False))
    parts.append(tube([(0, 9.2, 3.9), (0.1, 10.6, 4.6), (0.25, 11.7, 5.15)], [0.26, 0.2, 0.15], WOOD, seg=6, smooth=False))
    # cabin hanging off the stern
    parts.append(cbox((5.2, 1.15, 2.1), (0, -9.5, 2.75), color=mix(TEAL, WOOD_DARK, 0.25), ch=0.12))
    parts.append(cbox((5.55, 1.45, 0.24), (0, -9.52, 3.83), color=CORAL, ch=0.08))
    parts.append(cbox((5.45, 1.35, 0.22), (0, -9.52, 1.68), color=BRASS, ch=0.07))
    parts.append(cbox((4.4, 0.9, 0.5), (0, -9.35, 1.36), color=WOOD_DARK, ch=0.12, taper=1.15))
    for x in (-1.65, 0, 1.65):
        parts += frame((x, -10.07, 2.72), 0.85, 0.9, (1, 0, 0), (0, -1, 0), col=CLOTH)
    for x in (-2.45, -0.82, 0.82, 2.45):
        parts.append(cbox((0.2, 0.16, 1.85), (x, -10.09, 2.76), color=WOOD_DARK, ch=0.05))
    for sx in (-1, 1):
        parts += frame((sx * 2.6, -9.5, 2.75), 0.5, 0.75, (0, 1, 0), (sx, 0, 0), col=CLOTH, cross=False)
        parts += lantern((sx * 2.9, -9.9, 3.25))
    parts.append(hull([(x, y, z) for x in (-0.13, 0.13) for y, z in ((-9.05, -0.4), (-10.0, -0.4), (-10.15, 0.7), (-9.6, 1.45), (-9.05, 1.5))], WOOD_DARK))
    # portholes
    for sx in (-1, 1):
        for y in ((-6.6, -4.9, 3.6, 5.4) if sx > 0 else (-6.0, -3.6, -1.2, 1.2, 3.6)):
            w, z = prof(y, 0.64); c = Vector((sx * (w + 0.1), y, z))
            ring = [c + Vector((0, 0.36 * math.cos(math.tau * i / 8), 0.36 * math.sin(math.tau * i / 8))) for i in range(9)]
            parts.append(tube(ring, 0.085, BRASS, seg=4, smooth=False))
            disc = [Vector((c.x - sx * 0.01, v.y, v.z)) for v in ring[:-1]]
            parts.append(poly(disc, [list(range(8))[::sx]], INK, smooth=False, recalc=False, fade=0.0))
    # mast, footprint 0.8 square around y = -1
    my = -1.0
    parts.append(lathe([(0.52, 3.9, BRASS), (0.52, 4.25, WOOD), (0.4, 4.3, WOOD), (0.33, 8.9, BRASS), (0.38, 8.95, BRASS), (0.38, 9.15, WOOD), (0.3, 9.2, WOOD), (0.2, 12.5, BRASS), (0.28, 12.6, BRASS), (0.0, 12.85, BRASS)], 10, (0, my, 0), smooth=False))
    parts.append(lathe([(0.35, 11.35, WOOD_DARK), (0.82, 11.55, WOOD_LIGHT), (0.95, 12.05, CORAL), (0.95, 12.2, CORAL), (0.82, 12.2, WOOD_LIGHT), (0.75, 11.75, WOOD_DARK)], 10, (0, my, 0), smooth=False))
    parts.append(tube([(-3.6, my + 0.42, 10.45), (0, my + 0.45, 10.62), (3.6, my + 0.42, 10.8)], [0.13, 0.21, 0.13], WOOD_DARK, seg=6, smooth=False))
    # torn sail with a patch
    nx = 12; nz = 6; verts = []; cs = []; faces = []; hem = [2.0, 2.4, 3.6, 3.0, 4.5, 4.3, 4.7, 3.9, 4.4, 2.8, 3.3, 2.3, 2.6]
    def sail_point(i, j, back):
        u = i / nx; v = j / nz; x = lerp(-3.3, 3.3, u)
        top = 10.4 + 0.33 * u; drop = hem[i]
        z = top - drop * v
        bulge = math.sin(math.pi * u) * math.sin(math.pi * min(v * 0.75 + 0.08, 1)) * 1.0
        return (x * (1 - 0.06 * v), my + 0.55 + bulge - (0.06 if back else 0), z)
    for back in (0, 1):
        for j in range(nz + 1):
            for i in range(nx + 1): verts.append(sail_point(i, j, back))
    off = (nx + 1) * (nz + 1)
    hole = {(3, 2), (8, 1)}
    cell = lambda i, j: 0 <= i < nx and 0 <= j < nz and (i, j) not in hole
    fc = []
    for j in range(nz):
        for i in range(nx):
            if not cell(i, j): continue
            a = j * (nx + 1) + i; b = a + 1; c = b + nx + 1; d = a + nx + 1
            col = CORAL if i // 2 % 2 else CLOTH
            if i in (7, 8) and j == 3: col = SAND
            faces.append([a, b, c, d]); fc.append(col)
            faces.append([off + a, off + d, off + c, off + b]); fc.append(mix(col, DIRT, 0.12))
            for (p, q), nb in (((a, b), (i, j - 1)), ((b, c), (i + 1, j)), ((c, d), (i, j + 1)), ((d, a), (i - 1, j))):
                if not cell(*nb): faces.append([q, p, off + p, off + q]); fc.append(mix(col, DIRT, 0.35))
    parts.append(poly(verts, faces, fc, smooth=False, recalc=False, fade=0.06))
    # flag
    flag = [(0, 12.8), (1.0, 12.68), (1.9, 12.85), (1.45, 12.5), (1.95, 12.15), (1.0, 12.22), (0, 12.1)]
    n = len(flag)
    verts = [(x, my + 0.03 + 0.12 * math.sin(x * 3), z) for x, z in flag] + [(x, my - 0.03 + 0.12 * math.sin(x * 3), z) for x, z in flag]
    faces = [[0, 1, 5, 6], [1, 2, 3, 4, 5], [7, 13, 12, 8], [8, 12, 11, 10, 9]] + [[i, i + n, (i + 1) % n + n, (i + 1) % n] for i in range(n)]
    parts.append(poly(verts, faces, TEAL, smooth=False, fade=0.0))
    for a, b in (((0, my, 11.4), (0.1, 10.4, 4.55)), ((0, my, 11.4), (0, -9.0, 4.25)), ((-0.3, my, 11.3), (-3.15, my - 1.6, 4.1)), ((0.3, my, 11.3), (3.15, my - 1.6, 4.1))):
        parts.append(tube([a, b], 0.06, SAND, seg=3, smooth=False))
    # moss and sand washed against the hull
    parts.append(boulder((-3.5, 4.0, 0), 0.9, 1.3, 0.85, 3, mix(ROCK, SAND, 0.3), 6))
    parts.append(boulder((3.4, -6.4, 0), 0.8, 1.0, 0.75, 6, mix(ROCK, SAND, 0.15), 6))
    parts += [barrel((3.55, 3.3, -0.05), 0.42, 1.1, mix(WOOD, CORAL, 0.2), rot=(0.12, -0.1, 0))]
    return parts, {"reach": 1.3, "strength": 0.7, "lift": 0.6, "inset": 0.2}

# ----------------------------------------------------------------

KINDS = {"palm": palm, "pine": pine, "bush": bush, "rock": rock, "cliff": cliff, "boat": boat, "barrels": barrels, "hut": hut,
         "lighthouse": lighthouse, "shipwreck": shipwreck, "pier": pier, "gate": gate}
BUDGET = {"bush": 350, "rock": 250, "palm": 900, "pine": 700, "cliff": 500, "boat": 900, "barrels": 900, "hut": 3000, "lighthouse": 4000, "shipwreck": 5000, "pier": 1200, "gate": 1200}

wanted = (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) or list(KINDS)
for kind in wanted:
    reset()
    parts, ao = KINDS[kind]()
    o = join(kind, parts, ao.pop("smooth", 40))
    occlude(o, rays=48, **ao)
    glow(o, LAMP)
    export([o], "assets/props/%s.glb" % kind)
    print("TRIS", kind, triangles(o), "budget", BUDGET[kind], "OVER" if triangles(o) > BUDGET[kind] else "")
