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

def occlude(o, rays=40, reach=1.2, strength=1.0, ground=True):
    """Bakes occlusion into the colour alpha by casting rays from every corner. ground: the plane z=0 also blocks."""
    dg = bpy.context.evaluated_depsgraph_get(); bm = bmesh.new(); bm.from_mesh(o.data); tree = BVHTree.FromBMesh(bm); bm.free()
    rnd = random.Random(1); dirs = []
    while len(dirs) < rays:
        d = Vector([rnd.gauss(0, 1) for _ in range(3)])
        if d.length > 0.01: dirs.append(d.normalized())
    me = o.data; at = me.color_attributes["Col"]; cache = {}
    normals = [Vector(n.vector) for n in me.corner_normals]
    for l in me.loops:
        n = normals[l.index]; p = me.vertices[l.vertex_index].co
        k = (l.vertex_index, round(n.x, 1), round(n.y, 1), round(n.z, 1))
        if k not in cache:
            s = p + n * 0.02; hit = tot = 0.0
            for d in dirs:
                if d.dot(n) < 0: d = -d
                w = d.dot(n); tot += w
                r = tree.ray_cast(s, d, reach); dist = r[3]
                if ground and d.z < 0 and s.z / -d.z < reach: dist = min(dist or 9, max(s.z, 0) / -d.z)
                if dist is not None: hit += w * (1 - dist / reach)
            cache[k] = max(0.0, 1 - strength * hit / tot)
        c = at.data[l.index].color; at.data[l.index].color = (c[0], c[1], c[2], cache[k])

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
