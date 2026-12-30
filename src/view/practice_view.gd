class_name PracticeView
extends Node3D
## The mark of the practice island: a ring on the ground with an arrow bobbing above it.

var _ring := MeshInstance3D.new()
var _arrow := MeshInstance3D.new()
var _clock := 0.0

func _init() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Look.BRASS
	mat.emission_enabled = true
	mat.emission = Look.BRASS
	mat.emission_energy_multiplier = 0.35
	var t := TorusMesh.new()
	t.inner_radius = 1.45
	t.outer_radius = 1.8
	t.rings = 32
	t.ring_segments = 8
	_ring.mesh = t
	var c := CylinderMesh.new()
	c.top_radius = 0.55
	c.bottom_radius = 0.0
	c.height = 1.1
	c.radial_segments = 12
	_arrow.mesh = c
	for m in [_ring, _arrow]:
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)

func update_from(sim: Practice, dt: float) -> void:
	_clock += dt
	visible = sim.mark != Vector3.INF
	if visible:
		position = sim.mark
		_ring.position.y = 0.08
		_arrow.position.y = 3.3 + sin(_clock * 3.0) * 0.25
