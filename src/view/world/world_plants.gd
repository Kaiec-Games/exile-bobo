class_name WorldPlants
extends Node3D
## Grass tufts and flowers, one MultiMesh per chunk. Only the near ones exist on screen: they shrink away
## in the shader before their chunk is culled.

const CHUNKS := 8
const SPACING := 0.85
const NEAR_END := 45.0
const REACH := {"hut": 4.6, "lighthouse": 3.6, "shipwreck": 8.0, "cliff": 2.6, "rock": 1.6, "boat": 2.4, "barrels": 1.3, "maze_wall": 1.5}

var material := ShaderMaterial.new()
var _nodes: Array[MultiMeshInstance3D] = []

func setup(island: Island, data: WorldData) -> void:
	material.shader = preload("res://src/view/world/shaders/grass.gdshader")
	data.apply_to(material)
	material.set_shader_parameter("grass_a", Look.GRASS)
	material.set_shader_parameter("grass_b", Look.GRASS_DARK)
	material.set_shader_parameter("far_end", NEAR_END)
	var mesh := _tuft()
	var rng := RandomNumberGenerator.new()
	rng.seed = island.seed_value + 31
	var clumps := FastNoiseLite.new()
	clumps.seed = (island.seed_value + 5) & 0x7fffffff
	clumps.frequency = 0.07
	var size := 2.0 * Island.HALF / CHUNKS
	var chunks: Array = []
	for i in CHUNKS * CHUNKS:
		chunks.append([])
	var built := _footprints(island)
	var side := int(2.0 * Island.HALF)
	var count := int(side / SPACING)
	for j in count:
		for i in count:
			var x := (i + rng.randf()) * SPACING - Island.HALF
			var z := (j + rng.randf()) * SPACING - Island.HALF
			# the last cell may stick out over the edge, far out at sea
			x = minf(x, Island.HALF - 0.01)
			z = minf(z, Island.HALF - 0.01)
			var y := island.height(x, z)
			if y < 1.5 or island.normal(x, z).y < 0.85 or data.dirt_at(x, z) > 0.2 or built[int(z + Island.HALF) * side + int(x + Island.HALF)] == 1:
				continue
			# thick clumps with open lawn between them reads better than an even carpet
			var dense := clumps.get_noise_2d(x, z)
			if rng.randf() > 0.5 + dense * 1.4:
				continue
			var flower := 0.0
			if clumps.get_noise_2d(x * 1.3 + 90.0, z * 1.3) > 0.33 and rng.randf() < 0.55:
				flower = float(1 + int(absf(clumps.get_noise_2d(x * 0.4, z * 0.4 + 40.0)) * 9.0) % 3)
			var s := rng.randf_range(0.75, 1.15) * (1.0 + maxf(dense, 0.0) * 0.5)
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s)), Vector3(x, y - 0.03, z))
			var c := mini(int((x + Island.HALF) / size), CHUNKS - 1) + CHUNKS * mini(int((z + Island.HALF) / size), CHUNKS - 1)
			chunks[c].append([t, flower])
	for list: Array in chunks:
		if list.is_empty():
			continue
		# random order, so that showing only the first part thins evenly
		for i in range(list.size() - 1, 0, -1):
			var k := rng.randi_range(0, i)
			var keep: Array = list[i]
			list[i] = list[k]
			list[k] = keep
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_custom_data(i, Color(list[i][1], 0, 0, 0))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := mm.get_aabb()
		node.visibility_range_end = NEAR_END + box.size.length() * 0.5 + 2.0
		add_child(node)
		_nodes.append(node)

## One byte per square metre, set where something solid stands.
func _footprints(island: Island) -> PackedByteArray:
	var side := int(2.0 * Island.HALF)
	var out := PackedByteArray()
	out.resize(side * side)
	if island.plan:
		for c: Vector2i in island.plan.covered:
			for j in 4:
				for i in 4:
					out[(c.y * 4 + j + int(Island.HALF)) * side + c.x * 4 + i + int(Island.HALF)] = 1
	for p in island.props:
		if not REACH.has(p.kind):
			continue
		var reach: float = REACH[p.kind] * p.scale
		var c := Vector2(p.xf.origin.x + Island.HALF, p.xf.origin.z + Island.HALF)
		for j in range(maxi(int(c.y - reach), 0), mini(int(c.y + reach) + 1, side)):
			for i in range(maxi(int(c.x - reach), 0), mini(int(c.x + reach) + 1, side)):
				if c.distance_to(Vector2(i + 0.5, j + 0.5)) < reach:
					out[j * side + i] = 1
	return out

func apply_quality() -> void:
	var part: float = Quality.now.grass
	for node in _nodes:
		node.visible = part > 0.0
		node.multimesh.visible_instance_count = int(node.multimesh.instance_count * part)

## Five fat blades and one flower. UV.x: 0 blade, 1 stalk, 2 petal, 3 heart. UV.y: height along the blade.
func _tuft() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tri := func(a: Vector3, b: Vector3, c: Vector3, part: float, ha: float, hb: float, hc: float) -> void:
		for q: Array in [[a, ha], [b, hb], [c, hc]]:
			verts.append(q[0])
			normals.append(Vector3.UP)
			uvs.append(Vector2(part, q[1]))
	for k in 5:
		var a := TAU * k / 5.0 + 0.4 * sin(k * 2.3)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var root := out * 0.09
		var tall := 0.3 + 0.13 * fposmod(k * 0.618, 1.0)
		var mid := root + out * 0.07 + Vector3.UP * tall * 0.62
		var tip := root + out * 0.2 + Vector3.UP * tall
		tri.call(root - side * 0.1, root + side * 0.1, mid + side * 0.065, 0.0, 0.0, 0.0, 0.62)
		tri.call(root - side * 0.1, mid + side * 0.065, mid - side * 0.065, 0.0, 0.0, 0.62, 0.62)
		tri.call(mid - side * 0.065, mid + side * 0.065, tip, 0.0, 0.62, 0.62, 1.0)
	var head := Vector3(0.02, 0.46, 0.01)
	tri.call(Vector3(-0.02, 0, 0), Vector3(0.02, 0, 0), head, 1.0, 0.0, 0.0, 1.0)
	for k in 5:
		var a := TAU * k / 5.0
		var b := a + TAU / 5.0
		var m := (a + b) * 0.5
		var pa := head + Vector3(cos(a), 0.12, sin(a)) * 0.075
		var pb := head + Vector3(cos(b), 0.12, sin(b)) * 0.075
		var pm := head + Vector3(cos(m) * 0.13, 0.03, sin(m) * 0.13)
		tri.call(head, pa, pm, 2.0, 1.0, 1.0, 1.0)
		tri.call(head, pm, pb, 2.0, 1.0, 1.0, 1.0)
	for k in 5:
		var a := TAU * k / 5.0
		var b := a + TAU / 5.0
		tri.call(head + Vector3(0, 0.035, 0), head + Vector3(cos(a) * 0.045, 0.022, sin(a) * 0.045), head + Vector3(cos(b) * 0.045, 0.022, sin(b) * 0.045), 3.0, 1.0, 1.0, 1.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
