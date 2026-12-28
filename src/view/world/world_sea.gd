class_name WorldSea
extends Node3D
## One big water surface at the tide level. Depth and shore come from the island's height texture.

const NEAR := 128.0      # half width of the part with vertices for waves
const CELLS := 64
const FAR := 2400.0

var material := ShaderMaterial.new()
var _surface := MeshInstance3D.new()
var _meshes: Array[ArrayMesh] = []
var _shaders: Array[Shader] = []

func setup(data: WorldData) -> void:
	_shaders = [preload("res://src/view/world/shaders/sea_low.gdshader"), preload("res://src/view/world/shaders/sea.gdshader")]
	material.shader = _shaders[0]
	data.apply_to(material)
	material.set_shader_parameter("shallow_color", Look.WATER)
	material.set_shader_parameter("deep_color", Look.WATER_DEEP)
	material.set_shader_parameter("foam_color", Look.FOAM)
	material.set_shader_parameter("far_color", Look.SKY_LOW)
	_meshes = [_grid(1), _grid(CELLS)]
	_surface.material_override = material
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_surface)

func apply_quality() -> void:
	var w: int = Quality.now.water
	material.shader = _shaders[w]
	_surface.mesh = _meshes[w]

func set_tide(y: float) -> void:
	position.y = y
	material.set_shader_parameter("tide", y)

## A grid of `cells` x `cells` in the middle, stretched out to the horizon by one ring of long cells.
func _grid(cells: int) -> ArrayMesh:
	var line := PackedFloat32Array([-FAR])
	for i in cells + 1:
		line.append(-NEAR + 2.0 * NEAR * i / cells)
	line.append(FAR)
	var w := line.size()
	var verts := PackedVector3Array()
	for z in line:
		for x in line:
			verts.append(Vector3(x, 0, z))
	var index := PackedInt32Array()
	for j in w - 1:
		for i in w - 1:
			var a := j * w + i
			index.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
