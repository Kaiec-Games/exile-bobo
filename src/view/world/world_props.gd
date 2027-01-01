class_name WorldProps
extends Node3D
## One MultiMesh per kind (common kinds also per map region). The instance of a prop is moved to wobble or remove it.

const SPLIT := ["palm", "pine", "bush", "rock"]   # common enough to be worth culling by region
const REGIONS := 3
## kind -> [sway in metres at the top, height at which it starts, height of the top]
const SWAY := {"palm": [0.22, 2.0, 7.0], "pine": [0.11, 2.0, 8.0], "bush": [0.06, 0.1, 1.2]}
const WOBBLE := 0.45
const SHRINK := 0.3

var _where := {}       # prop id -> [Swarm, index, Transform3D]
var _busy := {}        # prop id -> [seconds, removing]
var _groups: Array[MultiMeshInstance3D] = []
var _materials := {}   # kind -> ShaderMaterial
var _gone := {}

func setup(island: Island) -> void:
	var groups := {}
	for id in island.props.size():
		var p: Dictionary = island.props[id]
		var o: Vector3 = p.xf.origin
		var key := [p.kind, 0]
		if p.kind in SPLIT:
			var cell := 2.0 * Island.HALF / REGIONS
			key[1] = int((o.x + Island.HALF) / cell) + REGIONS * int((o.z + Island.HALF) / cell)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(id)
	var meshes := {}
	for key in groups:
		var kind: String = key[0]
		if not meshes.has(kind):
			var path := "res://assets/props/%s.glb" % kind
			meshes[kind] = Look.mesh_of(path) if ResourceLoader.exists(path) else WorldPlaceholder.make(kind)
		var ids: Array = groups[key]
		var tinted := ids.any(func(id: int) -> bool: return island.props[id].has("tint"))
		var swarm := Swarm.new(meshes[kind], ids.size(), ids.size(), tinted, false)
		for i in ids.size():
			var p: Dictionary = island.props[ids[i]]
			var t := Transform3D(p.xf.basis * Basis.from_scale(Vector3.ONE * p.scale), p.xf.origin)
			swarm.place(i, t)
			if tinted:
				swarm.paint(i, p.get("tint", Color.WHITE))
			_where[ids[i]] = [swarm, i, t]
		var node := swarm.node
		swarm.flush()
		node.material_override = _material(kind)
		node.set_meta("kind", kind)
		add_child(node)
		_groups.append(node)
	set_process(false)

## Everything that is drawn with the shared material: no trees and bushes.
func solid_nodes() -> Array:
	return _groups.filter(func(n: Node) -> bool: return not SWAY.has(n.get_meta("kind")))

func _material(kind: String) -> ShaderMaterial:
	if not SWAY.has(kind):
		return Look.solid()
	if not _materials.has(kind):
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/view/world/shaders/sway.gdshader")
		m.set_shader_parameter("sway", SWAY[kind][0])
		m.set_shader_parameter("from_height", SWAY[kind][1])
		m.set_shader_parameter("to_height", SWAY[kind][2])
		_materials[kind] = m
	return _materials[kind]

func apply_quality() -> void:
	# small things disappear in the distance, shrinking in the shader before the node is dropped
	var far: float = Quality.now.far_detail
	if _materials.has("bush"):
		_materials["bush"].set_shader_parameter("far_end", far)
	for node in _groups:
		if node.get_meta("kind") == "bush":
			var box := node.multimesh.get_aabb()
			node.visibility_range_end = far + Vector2(box.size.x, box.size.z).length() * 0.5 + 4.0

func hit(id: int) -> void:
	if _where.has(id) and not _gone.has(id):
		_busy[id] = [0.0, false]
		set_process(true)

func remove(id: int) -> bool:
	if not _where.has(id) or _gone.has(id):
		return false
	_gone[id] = true
	_busy[id] = [0.0, true]
	set_process(true)
	return true

func _process(dt: float) -> void:
	for id in _busy.keys():
		var b: Array = _busy[id]
		var w: Array = _where[id]
		var swarm: Swarm = w[0]
		var base: Transform3D = w[2]
		b[0] += dt
		var t: Transform3D = base
		if b[1]:
			var k := clampf(b[0] / SHRINK, 0.0, 1.0)
			# a last little puff, then gone
			t.basis = base.basis * Basis.from_scale(Vector3.ONE * maxf((1.0 - k * k) * (1.0 + 0.5 * sin(k * PI)), 0.0))
			if k >= 1.0:
				_busy.erase(id)
		else:
			var k := clampf(b[0] / WOBBLE, 0.0, 1.0)
			var fade := (1.0 - k) * (1.0 - k)
			t.basis = Basis(Vector3(1, 0, 0.4).normalized(), sin(k * 22.0) * 0.09 * fade) * base.basis \
				* Basis.from_scale(Vector3(1.0 + 0.06 * fade, 1.0 - 0.07 * fade, 1.0 + 0.06 * fade))
			if k >= 1.0:
				t = base
				_busy.erase(id)
		swarm.place(w[1], t)
	if _busy.is_empty():
		set_process(false)
