class_name Kit
## Procedural meshes and sounds. Everything in the game is generated here: no imported art.

static var _mat: StandardMaterial3D
static var _cache := {}

static func mat() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.9
	return _mat

static func glow(c: Color, energy := 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

## parts: Array of [Mesh, Transform3D, Color]. Merged into one mesh to keep draw calls low.
static func merge(parts: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for p in parts:
		var a: Array = (p[0] as Mesh).surface_get_arrays(0)
		var t: Transform3D = p[1]
		var base := v.size()
		var nb := t.basis.inverse().transposed()
		for q in a[Mesh.ARRAY_VERTEX]:
			v.append(t * q)
			c.append(p[2])
		for q in a[Mesh.ARRAY_NORMAL]:
			n.append((nb * q).normalized())
		for i in a[Mesh.ARRAY_INDEX]:
			ix.append(base + i)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mat())
	return m

static func box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

static func cyl(top: float, bottom: float, h: float, seg := 10) -> CylinderMesh:
	var b := CylinderMesh.new()
	b.top_radius = top
	b.bottom_radius = bottom
	b.height = h
	b.radial_segments = seg
	b.rings = 1
	return b

static func at(x: float, y: float, z: float, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), Vector3(x, y, z))

const WOOD := Color("7a5338")
const WOOD2 := Color("9a6f4a")
const SAIL := Color("f0e2c4")
const RUST := Color("b4553a")
const TEAL := Color("2f7f86")

static func piece(kind: String) -> ArrayMesh:
	if _cache.has(kind):
		return _cache[kind]
	var p := []
	match kind:
		"wall": # a sail lashed to a driftwood frame
			p.append([box(Vector3(3.7, 2.7, 0.08)), at(0, 1.5, 0), SAIL])
			p.append([box(Vector3(3.72, 0.5, 0.1)), at(0, 1.5, 0), RUST])
			for x in [-1.9, 1.9]:
				p.append([cyl(0.1, 0.13, 3.1, 6), at(x, 1.5, 0), WOOD])
			for y in [0.12, 2.9]:
				p.append([cyl(0.09, 0.09, 4.0, 6), at(0, y, 0, Vector3(0, 0, PI / 2)), WOOD2])
		"deck": # a raft
			for i in 7:
				p.append([cyl(0.2, 0.2, 4.0, 7), at(-1.72 + i * 0.573, -0.1, 0, Vector3(PI / 2, 0, 0)), WOOD if i % 2 else WOOD2])
			for z in [-1.3, 1.3]:
				p.append([box(Vector3(4.0, 0.08, 0.16)), at(0, 0.06, z), SAIL.darkened(0.25)])
		"ramp": # a gangway, rises towards -Z
			var a := atan2(3.0, 4.0)
			var t := Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, 1.5, 0))
			for i in 9:
				p.append([box(Vector3(3.5, 0.12, 0.44)), t * at(0, -0.02, -2.2 + i * 0.55), WOOD2 if i % 2 else WOOD])
			for x in [-1.82, 1.82]:
				p.append([box(Vector3(0.16, 0.24, 5.0)), t * at(x, 0.02, 0), RUST])
	_cache[kind] = merge(p)
	return _cache[kind]

static func prop(kind: String) -> ArrayMesh:
	if _cache.has(kind):
		return _cache[kind]
	var p := []
	match kind:
		"kelp": # giant land-kelp: stacked bulbs with paddle leaves
			for i in 5:
				p.append([cyl(0.16, 0.26, 1.1, 7), at(sin(i * 0.9) * 0.18, 0.5 + i * 1.0, 0), Color("4c7a4a").lerp(Color("88a94f"), i / 5.0)])
			for i in 9:
				var y := 1.6 + i * 0.45
				p.append([box(Vector3(0.42, 0.05, 1.25)), Transform3D(Basis.from_euler(Vector3(-0.5, i * 2.2, 0)), Vector3(0, y, 0)) * at(0, 0, -0.7), Color("d98f4e").lerp(Color("e8c15f"), (i % 3) / 2.0)])
		"wreck": # ribs of a broken hull
			p.append([box(Vector3(0.4, 0.4, 5.6)), at(0, 0.2, 0), WOOD])
			for i in 5:
				for s in [-1, 1]:
					p.append([box(Vector3(0.2, 2.4 - abs(i - 2) * 0.35, 0.24)), at(s * 0.95, 1.05, -2.2 + i * 1.1, Vector3(0, 0, -s * 0.5)), WOOD2])
			p.append([box(Vector3(0.12, 0.6, 4.2)), at(1.35, 1.3, -0.3, Vector3(0, 0, -0.5)), RUST])
		"rock":
			p.append([cyl(0.7, 1.7, 1.9, 6), at(0, 0.7, 0, Vector3(0.12, 0.4, 0.1)), Color("6d7480")])
			p.append([cyl(0.4, 1.0, 1.2, 5), at(1.2, 0.4, 0.5, Vector3(0, 1, 0.2)), Color("858b92")])
			p.append([cyl(0.5, 0.6, 0.12, 6), at(0, 1.65, 0, Vector3(0.12, 0.4, 0.1)), Color("d77a6a")])
		"crate": # a buoy with supplies
			p.append([cyl(0.42, 0.5, 0.5, 8), at(0, 0.3, 0), RUST])
			p.append([cyl(0.44, 0.44, 0.16, 8), at(0, 0.42, 0), SAIL])
			p.append([cyl(0.06, 0.3, 0.6, 6), at(0, 0.85, 0), WOOD])
	_cache[kind] = merge(p)
	return _cache[kind]

static func gun(i: int) -> ArrayMesh:
	var k := "gun%d" % i
	if _cache.has(k):
		return _cache[k]
	var p := []
	var brass := Color("c9a04a")
	var dark := Color("37424c")
	match i:
		0: # salvage hook
			p.append([cyl(0.04, 0.05, 1.0, 6), at(0, 0.1, -0.2, Vector3(-0.9, 0, 0)), WOOD])
			p.append([box(Vector3(0.07, 0.4, 0.09)), at(0, 0.5, -0.68, Vector3(0.7, 0, 0)), dark])
		1: # rattler
			p.append([box(Vector3(0.12, 0.17, 0.62)), at(0, 0, -0.25), dark])
			p.append([cyl(0.15, 0.15, 0.13, 9), at(0, -0.1, -0.22, Vector3(0, 0, PI / 2)), brass])
			p.append([cyl(0.035, 0.035, 0.4, 6), at(0, 0.03, -0.7, Vector3(PI / 2, 0, 0)), brass])
		2: # blunderhorn
			p.append([cyl(0.05, 0.2, 0.6, 9), at(0, 0, -0.6, Vector3(PI / 2, 0, 0)), brass])
			p.append([box(Vector3(0.12, 0.18, 0.5)), at(0, -0.02, -0.08), WOOD])
		3: # longglass
			p.append([cyl(0.04, 0.05, 1.3, 7), at(0, 0, -0.65, Vector3(PI / 2, 0, 0)), dark])
			p.append([cyl(0.06, 0.08, 0.42, 8), at(0, 0.14, -0.25, Vector3(PI / 2, 0, 0)), brass])
			p.append([box(Vector3(0.1, 0.2, 0.42)), at(0, -0.04, 0.08), WOOD])
	_cache[k] = merge(p)
	return _cache[k]

## Tiny synth. kind selects the recipe.
static func sound(kind: String) -> AudioStreamWAV:
	var k := "snd_" + kind
	if _cache.has(k):
		return _cache[k]
	var r := {"shot": [0.13, 900.0, 160.0, 0.75], "horn": [0.32, 300.0, 60.0, 0.85], "glass": [0.38, 1500.0, 90.0, 0.6],
		"hit": [0.07, 1250.0, 900.0, 0.05], "hurt": [0.16, 260.0, 120.0, 0.35], "build": [0.12, 210.0, 330.0, 0.3],
		"loot": [0.3, 520.0, 1040.0, 0.0], "chop": [0.1, 190.0, 80.0, 0.6], "dry": [0.05, 400.0, 380.0, 0.2],
		"tide": [1.5, 110.0, 82.0, 0.12], "win": [1.0, 392.0, 784.0, 0.0], "out": [0.7, 330.0, 100.0, 0.1]}[kind] as Array
	var rate := 22050
	var count := int(r[0] * rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	var ph := 0.0
	var lp := 0.0
	for i in count:
		var t := float(i) / count
		ph += TAU * lerpf(r[1], r[2], t) / rate
		lp = lerpf(lp, randf_range(-1, 1), 0.45)
		var env := pow(1.0 - t, 2.0) * minf(1.0, i / 60.0)
		var s: float = (lerpf(sin(ph) * 0.7 + sin(ph * 2.01) * 0.2, lp * 1.3, r[3])) * env
		data.encode_s16(i * 2, int(clampf(s, -1, 1) * 26000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	_cache[k] = w
	return w
