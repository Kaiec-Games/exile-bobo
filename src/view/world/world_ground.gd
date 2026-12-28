class_name WorldGround
extends Node3D
## The island mesh, triangle for triangle the collision ground, cut into chunks for culling.

const CHUNK := 26   # cells per side of a chunk; few chunks, as draw calls cost more than these triangles

var material := ShaderMaterial.new()

func setup(island: Island, data: WorldData) -> void:
	material.shader = preload("res://src/view/world/shaders/ground.gdshader")
	data.apply_to(material)
	material.set_shader_parameter("grass_a", Look.GRASS)
	material.set_shader_parameter("grass_b", Look.GRASS_DARK)
	material.set_shader_parameter("sand_color", Look.SAND)
	material.set_shader_parameter("rock_color", Look.ROCK)
	material.set_shader_parameter("dirt_color", Look.DIRT)
	for cz in Island.N / CHUNK:
		for cx in Island.N / CHUNK:
			_chunk(island, cx * CHUNK, cz * CHUNK)

func _chunk(island: Island, i0: int, j0: int) -> void:
	var n := Island.N
	var h := island.heights
	var highest := -1e9
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for j in range(j0, j0 + CHUNK + 1):
		for i in range(i0, i0 + CHUNK + 1):
			var o := j * (n + 1) + i
			var y := h[o]
			highest = maxf(highest, y)
			verts.append(Vector3(i * Island.STEP - Island.HALF, y, j * Island.STEP - Island.HALF))
			var l := h[o - 1] if i > 0 else y
			var r := h[o + 1] if i < n else y
			var u := h[o - n - 1] if j > 0 else y
			var d := h[o + n + 1] if j < n else y
			normals.append(Vector3(l - r, 2.0 * Island.STEP, u - d).normalized())
	# sea bed this deep is never seen through the water
	if highest < -4.0:
		return
	var index := PackedInt32Array()
	var w := CHUNK + 1
	for j in CHUNK:
		for i in CHUNK:
			var a := j * w + i
			var b := a + 1
			var c := a + w
			var d := c + 1
			# the diagonal of Island.height()
			index.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
