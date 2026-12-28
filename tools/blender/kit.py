"""Shared modelling helpers. Run scripts with:
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P tools/blender/<script>.py
Everything is Z up, front is +Y in Blender, which becomes Y up, front -Z in Godot.
Colours are sRGB hex from src/view/look.gd; they are stored unconverted (sRGB) in a colour attribute, as the renderer wants, with occlusion in alpha."""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix, Euler
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

def rgb(hexcol):
    h = hexcol.lstrip("#")
    return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def _finish(o, color, color2=None, bevel=0.0, smooth=True, segments=2):
    """color2 blends in towards the bottom of the part."""
    bpy.context.view_layer.objects.active = o
    if bevel > 0:
        m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = segments; m.limit_method = "ANGLE"; m.angle_limit = math.radians(40)
        bpy.ops.object.modifier_apply(modifier="b")
    me = o.data
    for p in me.polygons: p.use_smooth = smooth
    paint(o, color, color2)
    return o

def paint(o, color, color2=None):
    me = o.data
    at = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    a = rgb(color); b = rgb(color2) if color2 else a
    zs = [(o.matrix_basis @ v.co).z for v in me.vertices]; lo, hi = min(zs), max(zs)
    for l in me.loops:
        t = (zs[l.vertex_index] - lo) / max(hi - lo, 1e-6)
        at.data[l.index].color = [b[i] + (a[i] - b[i]) * t for i in range(3)] + [1.0]

def box(size, at=(0, 0, 0), rot=(0, 0, 0), color="#ffffff", color2=None, bevel=0.06, taper=1.0):
    """taper scales the top face."""
    bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object
    for v in o.data.vertices:
        k = taper if v.co.z > 0 else 1.0
        v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
    o.location = at; o.rotation_euler = rot
    return _finish(o, color, color2, bevel)

def cyl(r_bottom, r_top, h, at=(0, 0, 0), rot=(0, 0, 0), color="#ffffff", color2=None, seg=14, bevel=0.04):
    bpy.ops.mesh.primitive_cone_add(vertices=seg, radius1=r_bottom, radius2=r_top, depth=h); o = bpy.context.object
    o.location = at; o.rotation_euler = rot
    return _finish(o, color, color2, bevel)

def ball(r, at=(0, 0, 0), scale=(1, 1, 1), color="#ffffff", color2=None, detail=2, noise=0.0, seed=0):
    """Icosphere; noise pushes vertices for rocks and tree crowns."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=detail, radius=r); o = bpy.context.object
    rnd = random.Random(seed)
    if noise:
        for v in o.data.vertices: v.co *= 1 + rnd.uniform(-noise, noise)
    for v in o.data.vertices: v.co = Vector([v.co[i] * scale[i] for i in range(3)])
    o.location = at
    return _finish(o, color, color2, 0)

def mesh(verts, faces, color="#ffffff", color2=None, bevel=0.0, smooth=True):
    me = bpy.data.meshes.new("m"); me.from_pydata(verts, [], faces); me.update()
    o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o)
    return _finish(o, color, color2, bevel, smooth)

def join(name, parts, auto_smooth=40):
    """Applies transforms and merges parts into one object with one material slot."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(parts) > 1: bpy.ops.object.join()
    o = bpy.context.object; o.name = name; o.data.name = name
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(auto_smooth))
    return o

def occlude(o, rays=40, reach=1.2, strength=1.0, ground=True, inset=0.0, lift=None):
    """Bakes occlusion into the colour alpha by casting rays from every corner. ground: the plane z=0 also blocks.
    inset pulls the sample into its face, so corners buried in a neighbouring part do not blacken the whole face.
    lift is the lowest sample height, so parts reaching into the ground stay bright above it."""
    dg = bpy.context.evaluated_depsgraph_get(); bm = bmesh.new(); bm.from_mesh(o.data); tree = BVHTree.FromBMesh(bm); bm.free()
    rnd = random.Random(1); dirs = []
    while len(dirs) < rays:
        d = Vector([rnd.gauss(0, 1) for _ in range(3)])
        if d.length > 0.01: dirs.append(d.normalized())
    me = o.data; at = me.color_attributes["Col"]; cache = {}
    normals = [Vector(n.vector) for n in me.corner_normals]
    owner = {}
    if inset:
        for f in me.polygons:
            for i in f.loop_indices: owner[i] = f
    for l in me.loops:
        n = normals[l.index]; p = me.vertices[l.vertex_index].co
        k = (l.vertex_index, round(n.x, 1), round(n.y, 1), round(n.z, 1))
        if inset: k += (owner[l.index].index,)
        if k not in cache:
            s = p + n * 0.02; hit = tot = 0.0
            if inset:
                c = owner[l.index].center - p
                if c.length > 1e-4: s = s + c.normalized() * min(inset, c.length * 0.6)
            if lift is not None and s.z < lift: s = Vector((s.x, s.y, lift))
            for d in dirs:
                if d.dot(n) < 0: d = -d
                w = d.dot(n); tot += w
                r = tree.ray_cast(s, d, reach); dist = r[3]
                if ground and d.z < 0 and s.z / -d.z < reach:
                    g = max(s.z, 0) / -d.z; dist = g if dist is None else min(dist, g)
                if dist is not None: hit += w * (1 - dist / reach)
            cache[k] = max(0.0, 1 - strength * hit / tot)
        c = at.data[l.index].color; at.data[l.index].color = (c[0], c[1], c[2], cache[k])

def mix(a, b, t):
    x = rgb(a); y = rgb(b)
    return "#" + "".join("%02x" % round((x[i] + (y[i] - x[i]) * t) * 255) for i in range(3))

def shade(c, t=0.28):
    """Darker, cooler version for the bottom of a part."""
    return mix(c, "#2b2a66", t)

def poly(verts, faces, colors, smooth=True, recalc=True, fade=0.22):
    """Mesh from data. colors: one hex, one per face, or with per_vertex(list) one per vertex.
    Corners darken towards the bottom of the part by `fade`."""
    me = bpy.data.meshes.new("m"); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    if recalc:
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o)
    at = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    zs = [v.co.z for v in me.vertices]; lo, hi = min(zs), max(zs)
    for f in me.polygons:
        f.use_smooth = smooth
        for i in f.loop_indices:
            vi = me.loops[i].vertex_index
            if isinstance(colors, str): c = colors
            elif isinstance(colors, per_vertex): c = colors.list[vi]
            else: c = colors[f.index]
            t = (me.vertices[vi].co.z - lo) / max(hi - lo, 1e-6)
            a = rgb(c); b = rgb(shade(c, fade))
            at.data[i].color = [b[j] + (a[j] - b[j]) * t for j in range(3)] + [1.0]
    return o

class per_vertex:
    def __init__(self, list): self.list = list

def hull(points, color, smooth=False, fade=0.22):
    bm = bmesh.new()
    for p in points: bm.verts.new(p)
    r = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=list({v for v in r["geom_interior"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
    bm.verts.index_update()
    verts = [v.co.copy() for v in bm.verts]; faces = [[v.index for v in f.verts] for f in bm.faces]; bm.free()
    return poly(verts, faces, color, smooth, True, fade)

def place(o, at, rot):
    o.location = at; o.rotation_euler = rot
    return o

def cbox(size, at=(0, 0, 0), rot=(0, 0, 0), color="#ffffff", ch=0.05, taper=1.0, fade=0.22):
    """Box with all edges chamfered once (44 triangles)."""
    x, y, z = [s / 2 for s in size]; pts = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                k = taper if sz > 0 else 1.0
                pts += [(sx * x * k, sy * (y * k - ch), sz * (z - ch)), (sx * (x * k - ch), sy * y * k, sz * (z - ch)), (sx * (x * k - ch), sy * (y * k - ch), sz * z)]
    return place(hull(pts, color, False, fade), at, rot)

def plank(size, at=(0, 0, 0), rot=(0, 0, 0), color="#ffffff", ch=0.03, face="z", fade=0.18, skip=()):
    """Board with a chamfer on one face only (20 triangles). face: x, y, z, -x, -y.
    skip drops edge sides that are hidden: 0 and 2 are the ends of the second in-plane axis, 1 and 3 of the first.
    ch=0 gives a plain box without its back (10 triangles)."""
    axis = "xyz".index(face[-1]); sign = -1 if face[0] == "-" else 1
    u, v = [i for i in range(3) if i != axis]; h = [s / 2 for s in size]
    def pt(a, b, c):
        p = [0, 0, 0]; p[u] = a; p[v] = b; p[axis] = c * sign; return p
    q = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    verts = [pt(a * h[u], b * h[v], -h[axis]) for a, b in q] + [pt(a * h[u], b * h[v], h[axis] - ch) for a, b in q] + [pt(a * (h[u] - ch), b * (h[v] - ch), h[axis]) for a, b in q]
    faces = [[0, 3, 2, 1], [8, 9, 10, 11]]
    for i in range(4):
        j = (i + 1) % 4
        if i not in skip: faces += [[i, j, 4 + j, 4 + i], [4 + i, 4 + j, 8 + j, 8 + i]]
    if not ch: faces = [[0, 1, 2, 3]] + [[i, (i + 1) % 4, (i + 1) % 4 + 4, i + 4] for i in range(4) if i not in skip]; verts = [pt(a * h[u], b * h[v], c) for c in (h[axis], -h[axis]) for a, b in q]
    outward = not skip and ch
    if not outward:
        # open shapes cannot be oriented automatically
        for n, f in enumerate(faces):
            a, b, c = [Vector(verts[i]) for i in f[:3]]; mid = sum((Vector(verts[i]) for i in f), Vector()) / len(f)
            if (b - a).cross(c - a).dot(mid) < 0: faces[n] = f[::-1]
    return place(poly(verts, faces, color, False, bool(outward), fade), at, rot)

def lathe(profile, seg=16, at=(0, 0, 0), rot=(0, 0, 0), smooth=True, turn=0.0, fade=0.15):
    """profile: (radius, z, colour of the band up to the next point), bottom to top. Radius 0 closes."""
    verts = []; rings = []
    for r, z, _ in profile:
        if r <= 0: rings.append([len(verts)]); verts.append((0, 0, z)); continue
        ring = []
        for i in range(seg):
            a = turn + math.tau * i / seg; ring.append(len(verts)); verts.append((r * math.cos(a), r * math.sin(a), z))
        rings.append(ring)
    faces = []; cols = []
    for k in range(len(profile) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(seg):
            j = (i + 1) % seg
            if len(a) == 1: f = [a[0], b[j], b[i]]
            elif len(b) == 1: f = [a[i], a[j], b[0]]
            else: f = [a[i], a[j], b[j], b[i]]
            faces.append(f); cols.append(profile[k][2])
    for ring, idx, flip in ((rings[0], 0, True), (rings[-1], -1, False)):
        if len(ring) > 1: faces.append(ring[::-1] if flip else ring[:]); cols.append(profile[idx if idx == 0 else -2][2])
    return place(poly(verts, faces, cols, smooth, False, fade), at, rot)

def tube(path, radii, color, seg=6, smooth=True, caps=True, fade=0.15):
    """Round bar along points; radii one number or one per point."""
    pts = [Vector(p) for p in path]; n = len(pts)
    if not isinstance(radii, (list, tuple)): radii = [radii] * n
    closed = (pts[0] - pts[-1]).length < 1e-5
    if closed: pts = pts[:-1]; n -= 1
    verts = []; side = None
    for i in range(n):
        d = pts[(i + 1) % n] - pts[i - 1] if closed else pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
        d.normalize()
        if side is None: side = d.orthogonal().normalized()
        side = (side - d * side.dot(d)).normalized(); up = d.cross(side)
        for k in range(seg):
            a = math.tau * k / seg; verts.append(pts[i] + (side * math.cos(a) + up * math.sin(a)) * radii[i])
    faces = []
    for i in range(n if closed else n - 1):
        for k in range(seg):
            j = (k + 1) % seg; m = (i + 1) % n
            faces.append([i * seg + k, i * seg + j, m * seg + j, m * seg + k])
    if caps and not closed:
        faces.append(list(range(seg))[::-1]); faces.append([(n - 1) * seg + k for k in range(seg)])
    return poly(verts, faces, color, smooth, True, fade)

def cull_inside(parts, centres, radii, scales, margin=0.9):
    """Removes faces of overlapping puffs that lie well inside another puff."""
    for i, o in enumerate(parts):
        bm = bmesh.new(); bm.from_mesh(o.data); gone = []
        for f in bm.faces:
            def inside(p):
                w = p + o.location
                return any(j != i and Vector([(w[a] - centres[j][a]) / (radii[j] * scales[j][a]) for a in range(3)]).length < margin for j in range(len(parts)))
            if all(inside(v.co) for v in f.verts): gone.append(f)
        bmesh.ops.delete(bm, geom=gone, context="FACES"); bm.to_mesh(o.data); bm.free()

def glow(o, color):
    """Lamps and lit windows keep full brightness: no occlusion on corners of that colour."""
    at = o.data.color_attributes["Col"]; t = rgb(color)
    for d in at.data:
        c = d.color
        if c[0] > t[0] * 0.8 and abs(c[1] / max(c[0], 1e-6) - t[1] / t[0]) < 0.03 and abs(c[2] / max(c[0], 1e-6) - t[2] / t[0]) < 0.03:
            d.color = (c[0], c[1], c[2], 1.0)

def triangles(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)

def export(objects, path):
    """path relative to the repo, e.g. assets/props/hut.glb"""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects: o.select_set(True)
    full = os.path.join(ROOT, path); os.makedirs(os.path.dirname(full), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=full, use_selection=True, export_format="GLB", export_yup=True, export_materials="NONE",
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_animations=False, export_skins=True, export_texcoords=False)
    print("EXPORTED", path, [(o.name, triangles(o)) for o in objects if o.type == "MESH"])
