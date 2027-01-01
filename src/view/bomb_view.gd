class_name BombView
extends Node3D
## Picture of all bombs that lie around, with a band in the colour of whoever put them there, and the ring where the next one will lie.

const MODEL := preload("res://assets/actors/bomb.glb")
const CENTRE := Vector3(0, 0.04, -0.2) # of the ball, as modelled for the wings

var _mesh: Mesh
var _mats: Array[ShaderMaterial] = []
var _shown := {}             # bomb id -> MeshInstance3D
var _ring := MeshInstance3D.new()
var _spare: Array[MeshInstance3D] = []
var _warm := 6               # frames in which one is drawn unseen, so that the first one never stutters

func setup(sim: MatchSim) -> void:
	_mesh = ActorView._part(MODEL)
	for a in sim.actors:
		var m := ShaderMaterial.new()
		m.shader = ActorView.SHADER
		m.set_shader_parameter("lamp", Color("ff4a3a"))
		_mats.append(m)
	dress()
	var t := TorusMesh.new()
	t.inner_radius = 0.3
	t.outer_radius = 0.38
	t.rings = 28
	t.ring_segments = 6
	_ring.mesh = t
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color("fff6df")
	_ring.material_override = rm
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)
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
		var shown: MeshInstance3D = _shown[b.id]
		var turn := Basis(Vector3.UP, b.id * 2.4)
		shown.transform = Transform3D(turn, at - turn * CENTRE)
	for id in _shown.keys():
		if not there.has(id):
			var m: MeshInstance3D = _shown[id]
			m.visible = false
			_spare.append(m)
			_shown.erase(id)

## Shows where a bomb put down now would end up; only for the own fighter with bombs in hand.
func aim(sim: MatchSim, a: Actor, on: bool, yaw: float, pitch: float, alpha: float) -> void:
	_ring.visible = false
	if not on or not a.alive or a.busy() or a.weapon != Rules.Weapon.BOMB or a.ammo[Rules.Weapon.BOMB] <= 0:
		return
	var at := sim.bomb_spot(Rules.pivot(a.shown(alpha), yaw, false, a.size, a.low), yaw, pitch, Rules.BOMB_PLACE * a.size)
	var hit := sim.ray(at, at - Vector3(0, 30, 0), Rules.L_WORLD | Rules.L_PIECE)
	if hit:
		_ring.visible = true
		_ring.transform = Transform3D(Basis(Quaternion(Vector3.UP, hit.normal)) * Basis.from_scale(Vector3(1, 0.5, 1)), hit.position + hit.normal * 0.03)
