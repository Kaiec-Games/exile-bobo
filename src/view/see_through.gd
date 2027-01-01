class_name SeeThrough
extends Node
## Dissolves what stands between the camera and the fighter it follows: built parts, houses, walls, boulders. They wear a
## shader with a hole only meanwhile, as discarding costs phones time even where nothing is cut.

var open := 0.0              # how far it is dissolved
var _worn := []              # [node, usual material, the one with the hole]
var _cuts: Array[ShaderMaterial] = []

func add(nodes: Array, usual: Material, shader: Shader) -> void:
	var cut := ShaderMaterial.new()
	cut.shader = shader
	_cuts.append(cut)
	for n: GeometryInstance3D in nodes:
		_worn.append([n, usual, cut])

## Shows the other shaders once, so that the first wall in the way does not cost a tenth of a second.
func _ready() -> void:
	for i in 6:
		if i == 3:
			_wear(true)
		await get_tree().process_frame
	_wear(open > 0.0)

func _wear(cut: bool) -> void:
	for w in _worn:
		if is_instance_valid(w[0]):
			w[0].material_override = w[2] if cut else w[1]

func update(eye: Vector3, focus: Vector3, blocked: bool, dt: float) -> void:
	var was := open
	open = move_toward(open, 1.0 if blocked else 0.0, dt * (25.0 if blocked else 5.0))
	if open > 0.0:
		for m in _cuts:
			m.set_shader_parameter("eye", eye)
			m.set_shader_parameter("focus", focus)
			m.set_shader_parameter("open", open)
	if (open > 0.0) != (was > 0.0):
		_wear(open > 0.0)
