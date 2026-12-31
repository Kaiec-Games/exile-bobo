class_name BombView
extends Node3D
## Picture of all bombs that lie around, with a band in the colour of whoever threw them.

const MODEL := preload("res://assets/actors/bomb.glb")
const CENTRE := Vector3(0, 0.04, -0.2) # of the ball, as modelled for the wings

var _mesh: Mesh
var _mats: Array[ShaderMaterial] = []
var _shown := {}             # bomb id -> MeshInstance3D
var _turn := {}              # bomb id -> Quaternion
var _spare: Array[MeshInstance3D] = []
var _warm := 6               # frames in which one is drawn unseen, so that the first throw never stutters

func setup(sim: MatchSim) -> void:
	_mesh = ActorView._part(MODEL)
	for a in sim.actors:
		var m := ShaderMaterial.new()
		m.shader = ActorView.SHADER
		m.set_shader_parameter("lamp", Color("ff4a3a"))
		_mats.append(m)
	dress()
	for i in 8:
		_spare.append(_make())
	_spare[0].material_override = _mats[0]
	_spare[0].transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO)
	_spare[0].visible = true

func dress() -> void:
	for i in _mats.size():
		_mats[i].set_shader_parameter("suit", Outfit.colour(i))

func _make() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = _mesh
	m.visible = false
	add_child(m)
	return m

func update_from(sim: MatchSim, alpha: float) -> void:
	if _warm > 0:
		_warm -= 1
		if _warm == 0:
			_spare[0].visible = false
	var there := {}
	for b in sim.bombs:
		there[b.id] = true
		var at := b.last_pos.lerp(b.position, alpha)
		if not _shown.has(b.id):
			var m: MeshInstance3D = _spare.pop_back() if _spare.size() > 1 else _make()
			m.material_override = _mats[b.by]
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Quality.now.shadows > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visible = true
			_shown[b.id] = m
			_turn[b.id] = Quaternion(Vector3.UP, b.id * 2.4)
		var shown: MeshInstance3D = _shown[b.id]
		var way := at - (shown.get_meta("at", at) as Vector3)
		way.y = 0.0
		if way.length() > 0.0005 and way.length() < 1.0:
			_turn[b.id] = (Quaternion(Vector3.UP.cross(way).normalized(), way.length() / Bomb.RADIUS) * _turn[b.id]).normalized()
		shown.set_meta("at", at)
		var turn := Basis(_turn[b.id] as Quaternion)
		shown.transform = Transform3D(turn, at - turn * CENTRE)
	for id in _shown.keys():
		if not there.has(id):
			var m: MeshInstance3D = _shown[id]
			m.visible = false
			m.remove_meta("at")
			_spare.append(m)
			_shown.erase(id)
			_turn.erase(id)
