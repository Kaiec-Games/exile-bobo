"""Parts of the maps on the building grid (src/sim/maps): 4 wide, 3 high. Sizes belong to Island.PROPS. Few triangles: a town has over a thousand."""
import sys, os, math, random
sys.path.append(os.path.dirname(__file__))
from kit import *

CORAL = "#ff6b57"; TEAL = "#1fa7a8"; WOOD = "#a5653b"; WOOD_DARK = "#6e3f35"; WOOD_LIGHT = "#d99a5b"; CLOTH = "#fff0cf"; SAND = "#f7dda0"
ROCK = "#8c86a8"; GRASS = "#6fc24a"; GRASS_DARK = "#2f8f56"; BRASS = "#f2b544"; STEEL = "#54628a"; LAMP = "#ffe08a"; DIRT = "#b9805a"
STONE = mix(ROCK, SAND, 0.45); STONE_LIGHT = mix(ROCK, SAND, 0.68); STONE_DARK = mix(ROCK, SAND, 0.18)

def both(parts, size, at, color, ch=0.0, out=0.15, rot=0.0):
    """The same board on the outside and the inside of a wall; out: how far its middle is from the middle of the wall."""
    for s in (1, -1):
        parts.append(plank(size, (at[0], s * out, at[1]), (0, s * rot, 0), color, face="y" if s > 0 else "-y", ch=ch))

def slab(x0, x1, z0, z1, color, t=0.3, fade=0.1):
    return cbox0((x1 - x0, t, z1 - z0), ((x0 + x1) / 2, 0, (z0 + z1) / 2), color, fade)

def cbox0(size, at, color, fade=0.1):
    x, y, z = [s / 2 for s in size]
    v = [(a * x, b * y, c * z) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    return place(poly(v, [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], color, False, True, fade), at, (0, 0, 0))

# ---------------------------------------------------------------- houses

def timbers(parts, skip_middle=False):
    if skip_middle:
        for s in (-1, 1): both(parts, (0.9, 0.1, 0.34), (s * 1.55, 0.18), WOOD_DARK, out=0.14)
    else:
        both(parts, (4.0, 0.1, 0.34), (0, 0.18), WOOD_DARK, out=0.14)
    both(parts, (4.0, 0.14, 0.3), (0, 2.62), WOOD, out=0.15)

def house_wall():
    parts = [slab(-2, 2, 0, 3, CLOTH)]
    timbers(parts)
    for s in (1, -1):
        parts.append(plank((0.2, 0.1, 2.5), (s * 0.95, 0.145, 1.45), (0, s * 0.62, 0), WOOD, face="y", ch=0))
    both(parts, (0.22, 0.12, 2.3), (0, 1.42), WOOD_DARK, out=0.15)
    return parts

def opening(parts, x0, x1, z0, z1, color, t=0.15, foot=True):
    """Frame around a hole, a little thicker than the wall."""
    for x in (x0, x1): parts.append(cbox0((t, 0.44, z1 - z0 + t), (x, 0, (z0 + z1) / 2), color))
    parts.append(cbox0((x1 - x0 + t * 2.6, 0.46, t * 1.2), ((x0 + x1) / 2, 0, z1), color))
    if foot: parts.append(cbox0((x1 - x0 + t * 3, 0.56, t), ((x0 + x1) / 2, 0, z0), color))

def house_window():
    parts = [slab(-2, 2, 0, 0.95, CLOTH), slab(-2, 2, 2.4, 3, CLOTH), slab(-2, -1, 0.95, 2.4, CLOTH, fade=0), slab(1, 2, 0.95, 2.4, CLOTH, fade=0)]
    timbers(parts)
    opening(parts, -1, 1, 0.95, 2.4, WOOD_LIGHT)
    for s in (-1, 1): # shutters, wide open
        parts.append(plank((0.72, 0.1, 1.42), (s * 1.47, 0.2, 1.68), color=TEAL, face="y", ch=0.03))
    return parts

def house_door():
    parts = [slab(-2, -1.1, 0, 3, CLOTH), slab(1.1, 2, 0, 3, CLOTH), slab(-1.1, 1.1, 2.5, 3, CLOTH, fade=0)]
    timbers(parts, True)
    opening(parts, -1.1, 1.1, 0.0, 2.5, WOOD_LIGHT, 0.18, False)
    # a small roof above the door
    v = [(-1.5, 0.15, 2.95), (1.5, 0.15, 2.95), (1.6, 0.95, 2.62), (-1.6, 0.95, 2.62), (-1.5, 0.15, 2.85), (1.5, 0.15, 2.85), (1.6, 0.95, 2.5), (-1.6, 0.95, 2.5)]
    parts.append(poly(v, [[0, 1, 2, 3], [4, 7, 6, 5], [3, 2, 6, 7], [0, 3, 7, 4], [1, 5, 6, 2]], CORAL, False))
    return parts

def house_parapet():
    parts = [slab(-2, 2, 0.0, 0.16, WOOD)]
    for x in (-2, 2): parts.append(cbox0((0.36, 0.36, 1.1), (x, 0, 0.55), WOOD_DARK))
    parts.append(cbox0((0.2, 0.22, 0.9), (0, 0, 0.45), WOOD_DARK))
    parts.append(cbox0((3.7, 0.16, 0.2), (0, 0, 0.9), WOOD_LIGHT)); parts.append(cbox0((3.7, 0.12, 0.18), (0, 0, 0.5), WOOD_LIGHT))
    return parts

def house_post():
    return [cbox((0.5, 0.5, 3.0), (0, 0, 1.47), color=WOOD_DARK, ch=0.06)]

# ---------------------------------------------------------------- castle

def stones(parts, fields, seed):
    """Raised blocks in fields (x0, x1, z0, z1) of a wall, outside and inside."""
    rnd = random.Random(seed)
    for x0, x1, z0, z1 in fields:
        for s in (1, -1):
            n = max(1, round((x1 - x0) * (z1 - z0) / 2.4))
            for i in range(n):
                w = rnd.uniform(0.55, 0.95); h = rnd.uniform(0.32, 0.46)
                w = min(w, x1 - x0 - 0.1); h = min(h, z1 - z0 - 0.1)
                x = x0 + (x1 - x0) * (i + 0.5) / n; x = min(max(x, x0 + w / 2 + 0.05), x1 - w / 2 - 0.05)
                z = rnd.uniform(z0 + h / 2 + 0.05, z1 - h / 2 - 0.05)
                parts.append(plank((w, 0.1, h), (x, s * 0.14, z), color=(STONE_LIGHT, STONE_DARK, STONE_LIGHT)[rnd.randrange(3)], face="y" if s > 0 else "-y", ch=0))

def stone_base(parts, middle=True):
    if middle: both(parts, (4.0, 0.12, 0.4), (0, 0.2), STONE_DARK, out=0.16)
    else:
        for s in (-1, 1): both(parts, (0.9, 0.12, 0.4), (s * 1.55, 0.2), STONE_DARK, out=0.16)
    both(parts, (4.0, 0.14, 0.22), (0, 2.58), STONE_LIGHT, out=0.16)

def stone_wall():
    parts = [slab(-2, 2, 0, 3, STONE)]
    stone_base(parts); stones(parts, [(-1.9, 1.9, 0.45, 1.4), (-1.9, 1.9, 1.5, 2.4)], 3)
    return parts

def stone_window():
    parts = [slab(-2, 2, 0, 0.95, STONE), slab(-2, 2, 2.4, 3, STONE), slab(-2, -1, 0.95, 2.4, STONE, fade=0), slab(1, 2, 0.95, 2.4, STONE, fade=0)]
    stone_base(parts); stones(parts, [(-1.9, -1.15, 0.5, 2.3), (1.15, 1.9, 0.5, 2.3)], 5)
    opening(parts, -1, 1, 0.95, 2.4, STONE_LIGHT, 0.2)
    return parts

def stone_door():
    parts = [slab(-2, -1.1, 0, 3, STONE), slab(1.1, 2, 0, 3, STONE), slab(-1.1, 1.1, 2.5, 3, STONE, fade=0)]
    stone_base(parts, False); stones(parts, [(-1.95, -1.25, 0.5, 2.4), (1.25, 1.95, 0.5, 2.4)], 8)
    opening(parts, -1.1, 1.1, 0.0, 2.5, STONE_LIGHT, 0.2, False)
    parts.append(cbox0((0.5, 0.6, 0.6), (0, 0, 2.52), STONE_DARK)) # keystone
    return parts

def stone_parapet():
    parts = [slab(-2, 2, 0, 0.62, STONE)]
    for x in (-2, 2): parts.append(cbox((0.62, 0.42, 1.12), (x, 0, 0.56), color=STONE_LIGHT, ch=0.05))
    parts.append(cbox((1.3, 0.4, 0.55), (0, 0, 0.82), color=STONE_LIGHT, ch=0.05))
    return parts

def stone_post():
    return [cbox((0.62, 0.62, 3.0), (0, 0, 1.47), color=STONE_LIGHT, ch=0.07)]

# ---------------------------------------------------------------- floors and ways up

def boards(top, colors, gap, joint, z_low=None, n=4, half=2.0):
    """Top of a floor from n boards along Y with dark joints, and its sides and underside if z_low is given."""
    verts = []; faces = []; cols = []
    w = 2 * half / n
    def quad(a, b, c, d, col):
        k = len(verts); verts.extend([a, b, c, d]); faces.append([k, k + 1, k + 2, k + 3]); cols.append(col)
    for i in range(n):
        x0 = -half + w * i; x1 = x0 + w
        quad((x0, -half, top), (x1 - gap, -half, top), (x1 - gap, half, top), (x0, half, top), colors[i % len(colors)])
        quad((x1 - gap, -half, top), (x1, -half, top), (x1, half, top), (x1 - gap, half, top), joint)
    if z_low is not None:
        h = half; l = z_low
        quad((-h, h, l), (h, h, l), (h, -h, l), (-h, -h, l), WOOD_DARK)
        for a, b in (((-h, -h), (h, -h)), ((h, -h), (h, h)), ((h, h), (-h, h)), ((-h, h), (-h, -h))):
            quad((*a, l), (*b, l), (*b, top), (*a, top), WOOD)
    return poly(verts, faces, cols, False, False, 0.0)

def floor():
    parts = [boards(0.0, (WOOD_LIGHT, mix(WOOD_LIGHT, WOOD, 0.3), mix(WOOD_LIGHT, SAND, 0.25)), 0.07, WOOD_DARK, -0.3)]
    for y in (-1.0, 1.0): parts.append(plank((3.9, 0.24, 0.2), (0, y, -0.38), color=WOOD_DARK, face="y", ch=0))
    return parts

def ground_floor():
    return [boards(0.0, (STONE_LIGHT, STONE, mix(STONE_LIGHT, SAND, 0.4)), 0.09, STONE_DARK, None, 3)]

def bridge():
    """Boards across, a rope on each side. It is walked along Y."""
    rnd = random.Random(4); parts = []
    for i in range(6):
        parts.append(cbox0((3.5 + rnd.uniform(-0.15, 0.15), 0.6, 0.16), (rnd.uniform(-0.05, 0.05), -2 + 4 / 6 * (i + 0.5), -0.08 - 0.012 * (i % 2)), (WOOD_LIGHT, WOOD, mix(WOOD_LIGHT, SAND, 0.3))[i % 3]))
    for s in (-1, 1):
        parts.append(cbox0((0.24, 4.0, 0.26), (s * 1.4, 0, -0.27), WOOD_DARK))
        parts.append(cbox((0.24, 0.24, 1.3), (s * 1.78, 0, 0.35), color=WOOD_DARK, ch=0.04))
        parts.append(tube([(s * 1.78, -2, 0.72), (s * 1.78, -1, 0.78), (s * 1.78, 0, 0.9), (s * 1.78, 1, 0.78), (s * 1.78, 2, 0.72)], 0.055, CLOTH, seg=4, smooth=False, caps=False))
    return parts

def stairs():
    """Ramp with cleats; climbs towards +Y."""
    a = math.atan2(3, 4); parts = []
    v = [(-1.8, -2, 0.0), (1.8, -2, 0.0), (1.8, 2, 3.0), (-1.8, 2, 3.0), (-1.8, -2, -0.22), (1.8, -2, -0.22), (1.8, 2, 2.78), (-1.8, 2, 2.78)]
    parts.append(poly(v, [[0, 1, 2, 3], [7, 6, 5, 4], [0, 3, 7, 4], [1, 5, 6, 2]], WOOD_LIGHT, False, False, 0.1))
    for i in range(9):
        t = (i + 0.5) / 9
        parts.append(plank((3.3, 0.16, 0.1), (0, -2 + 4 * t, 3 * t + 0.03), (a, 0, 0), WOOD, face="z", ch=0))
    for s in (-1, 1):
        parts.append(cbox0((0.18, 5.0, 0.36), (0, 0, 0), WOOD_DARK)); place(parts[-1], (s * 1.8, 0, 1.44), (a, 0, 0))
    return parts

# ---------------------------------------------------------------- labyrinth and cargo

def maze_wall():
    """Coral stone below, a hedge on top."""
    rnd = random.Random(21); parts = [cbox((7.0, 0.96, 5.1), (0, 0, 1.05), color=STONE, ch=0.06)]
    for s in (1, -1):
        for z in (0.35, 1.2, 2.05, 2.9):
            x = -3.3 + rnd.uniform(0, 0.5)
            while x < 2.7:
                w = rnd.uniform(0.9, 1.5)
                if rnd.random() < 0.55: parts.append(plank((w, 0.1, 0.62), (x + w / 2, s * 0.47, z), color=(STONE_LIGHT, STONE_DARK, mix(STONE, CORAL, 0.18))[rnd.randrange(3)], face="y" if s > 0 else "-y", ch=0))
                x += w + 0.12
    for i in range(6):
        x = -2.9 + i * 1.16
        parts.append(hull([(x + math.cos(k * math.tau / 7 + i) * 0.78 * r, math.sin(k * math.tau / 7 + i) * 0.66 * r, z) for k in range(7) for r, z in ((1.0, 3.5), (1.08, 3.95), (0.6, 4.42 + 0.06 * (i % 2)))], (GRASS_DARK, mix(GRASS_DARK, GRASS, 0.4))[i % 2], fade=0.3))
    return parts

def maze_post():
    parts = [cbox((1.5, 1.5, 5.9), (0, 0, 1.55), color=STONE_LIGHT, ch=0.1), cbox((1.74, 1.74, 0.34), (0, 0, 4.55), color=CORAL, ch=0.07), cbox((1.7, 1.7, 0.7), (0, 0, 0.1), color=STONE_DARK, ch=0.08)]
    parts.append(hull([(math.cos(k * math.tau / 6) * 0.5 * r, math.sin(k * math.tau / 6) * 0.5 * r, z) for k in range(6) for r, z in ((1, 4.72), (0.9, 5.0), (0.2, 5.18))], BRASS))
    return parts

def cargo():
    """A big box of boards with a tarpaulin colour, as it stands in a harbour."""
    parts = [cbox0((3.3, 7.3, 2.9), (0, 0, 1.45), mix(TEAL, STEEL, 0.15))]
    for sx in (-1, 1):
        for sy in (-1, 1): parts.append(cbox((0.36, 0.36, 3.04), (sx * 1.64, sy * 3.64, 1.5), color=WOOD_DARK, ch=0.05))
        for z in (0.2, 2.82): parts.append(cbox0((0.3, 7.0, 0.3), (sx * 1.64, 0, z), WOOD_DARK))
        for i in range(6): parts.append(plank((0.12, 0.62, 2.3), (sx * 1.66, -2.9 + i * 1.16, 1.5), color=(CORAL if i % 2 else CLOTH), face="x" if sx > 0 else "-x", ch=0))
    for sy in (-1, 1):
        for z in (0.2, 2.82): parts.append(cbox0((3.0, 0.3, 0.3), (0, sy * 3.64, z), WOOD_DARK))
        parts.append(plank((3.5, 0.14, 0.3), (0, sy * 3.67, 1.5), (0, 0.66, 0), WOOD, face="y" if sy > 0 else "-y", ch=0))
    return parts

KINDS = {f.__name__: f for f in (house_wall, house_window, house_door, house_parapet, house_post, stone_wall, stone_window, stone_door, stone_parapet, stone_post,
    floor, ground_floor, bridge, stairs, maze_wall, maze_post, cargo)}
wanted = (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) or list(KINDS)
for kind in wanted:
    reset()
    o = join(kind, KINDS[kind]())
    if kind not in ("floor", "ground_floor"): occlude(o, rays=40, reach=0.9, strength=0.6, ground=kind in ("maze_wall", "maze_post", "cargo"), inset=0.16, lift=0.1)
    export([o], "assets/props/%s.glb" % kind)
    print("TRIS", kind, triangles(o))
