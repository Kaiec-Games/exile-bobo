"""Extra shapes (lathe, tube, ring, soft box), rigid skinning and the key colours that the fighter shader repaints."""
from kit import *
from kit import _finish

# Pure channels never occur in the palette: fighter.gdshader repaints them, their value stays as shading.
SUIT, SUIT_LOW = "#00ff00", "#00b800"      # fighter colour (weapons: tier colour)
TROUSER, TROUSER_LOW = "#00cc00", "#009000"
ACCENT, ACCENT_LOW = "#ff0000", "#c00000"  # belly, tail, wing tips
GLASS, GLASS_LOW = "#0000ff", "#0000b0"    # glows


# joints of the fighter, also for what is skinned to it
EYE = (0.15, 0.15, 1.755)
BONES = [("hips", None, (0, 0, 0.62)), ("spine", "hips", (0, 0, 0.78)), ("chest", "spine", (0, 0, 0.92)),
    ("head", "chest", (0, 0.03, 1.36)), ("tail1", "hips", (0, -0.40, 0.86)), ("tail2", "tail1", (0, -0.56, 1.0))]
for s, k in (("L", -1), ("R", 1)):
    BONES += [("upper_arm_" + s, "chest", (0.35 * k, 0.02, 1.13)), ("lower_arm_" + s, "upper_arm_" + s, (0.52 * k, 0, 0.90)),
        ("hand_" + s, "lower_arm_" + s, (0.60 * k, 0.03, 0.62)),
        ("upper_leg_" + s, "hips", (0.2 * k, 0, 0.55)), ("lower_leg_" + s, "upper_leg_" + s, (0.21 * k, 0.03, 0.34)),
        ("foot_" + s, "lower_leg_" + s, (0.22 * k, 0, 0.10))]
BONES += [("lids", "head", (0, EYE[1], EYE[2])), ("jaw", "head", (0, 0.12, 1.53))]


def _object(verts, faces):
    me = bpy.data.meshes.new("m"); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o)
    return o


def lathe(profile, at=(0, 0, 0), seg=12, sx=1.0, sy=1.0, rot=(0, 0, 0), color="#ffffff", color2=None, smooth=True):
    """profile: (radius, height) pairs from bottom to top. Both ends are closed."""
    verts = []; faces = []
    for r, z in profile:
        for j in range(seg):
            a = math.tau * j / seg
            verts.append((math.cos(a) * r * sx, math.sin(a) * r * sy, z))
    for i in range(len(profile) - 1):
        for j in range(seg):
            k = (j + 1) % seg
            faces.append((i * seg + j, i * seg + k, (i + 1) * seg + k, (i + 1) * seg + j))
    faces.append(tuple(range(seg - 1, -1, -1)))
    n = (len(profile) - 1) * seg
    faces.append(tuple(range(n, n + seg)))
    o = _object(verts, faces)
    o.location = at; o.rotation_euler = rot
    return _finish(o, color, color2, 0.0, smooth)


def aimed(p0, p1, profile, **kw):
    """Lathe whose axis runs from p0 to p1; profile heights are 0..1 along it, and may overshoot."""
    a = Vector(p0); d = Vector(p1) - a
    rot = d.to_track_quat("Z", "Y").to_euler()
    return lathe([(r, t * d.length) for r, t in profile], at=a, rot=rot, **kw)


def limb(p0, p1, r0, r1, seg=8, **kw):
    """Fat capsule that reaches past both joints so that bent joints stay closed."""
    L = (Vector(p1) - Vector(p0)).length
    u0 = r0 / L; u1 = r1 / L
    return aimed(p0, p1, [(r0 * .45, -u0 * .8), (r0 * .86, -u0 * .42), (r0, 0.08), ((r0 + r1) * .53, 0.5), (r1, 0.92), (r1 * .86, 1 + u1 * .42), (r1 * .45, 1 + u1 * .8)], seg=seg, **kw)


def tube(points, r, seg=6, color="#ffffff", color2=None, closed=False, radii=None):
    """Sweeps a circle along a polyline: ropes, hoses, bars, hooks."""
    pts = [Vector(p) for p in points]; n = len(pts)
    verts = []; faces = []; side = None
    for i in range(n):
        if closed: t = pts[(i + 1) % n] - pts[i - 1]
        else: t = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
        t.normalize()
        if side is None:
            side = t.orthogonal().normalized()
        else:
            side = side - t * side.dot(t)
            side = side.normalized() if side.length > 1e-5 else t.orthogonal().normalized()
        up = t.cross(side)
        rr = radii[i] if radii else r
        for j in range(seg):
            a = math.tau * j / seg
            verts.append(pts[i] + (side * math.cos(a) + up * math.sin(a)) * rr)
    for i in range(n if closed else n - 1):
        m = (i + 1) % n
        for j in range(seg):
            k = (j + 1) % seg
            faces.append((i * seg + j, i * seg + k, m * seg + k, m * seg + j))
    if not closed:
        faces.append(tuple(range(seg - 1, -1, -1)))
        faces.append(tuple(range((n - 1) * seg, n * seg)))
    o = _object(verts, faces)
    return _finish(o, color, color2)


def ring(R, r, at=(0, 0, 0), axis="z", seg=14, side=6, sx=1.0, sy=1.0, color="#ffffff", color2=None):
    pts = []
    for i in range(seg):
        a = math.tau * i / seg
        u, v = math.cos(a) * R * sx, math.sin(a) * R * sy
        p = {"z": (u, v, 0), "y": (u, 0, v), "x": (0, u, v)}[axis]
        pts.append(Vector(at) + Vector(p))
    return tube(pts, r, side, color, color2, closed=True)


def soft(size, at=(0, 0, 0), rot=(0, 0, 0), color="#ffffff", color2=None, bevel=0.05, taper=1.0, segments=1):
    """kit.box with a cheaper bevel."""
    bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object
    for v in o.data.vertices:
        k = taper if v.co.z > 0 else 1.0
        v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
    o.location = at; o.rotation_euler = rot
    return _finish(o, color, color2, bevel, True, segments)


def on(bone, parts):
    """Rigid weights: every vertex of these parts follows one bone."""
    for o in parts:
        o.vertex_groups.new(name=bone).add(range(len(o.data.vertices)), 1.0, "REPLACE")
    return parts


def armature(bones):
    """bones: (name, parent or None, head). Tails only point up: the animation code does not care."""
    ad = bpy.data.armatures.new("rig"); ob = bpy.data.objects.new("rig", ad)
    bpy.context.collection.objects.link(ob)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head in bones:
        b = ad.edit_bones.new(name); b.head = head; b.tail = (head[0], head[1], head[2] + 0.12)
        if parent: b.parent = ad.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def skin(mesh_object, rig_object):
    mesh_object.parent = rig_object
    mesh_object.modifiers.new("rig", "ARMATURE").object = rig_object
