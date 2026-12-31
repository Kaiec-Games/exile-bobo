class_name EggView
extends Node3D
## Picture of all eggs: speckled in the owner's colour, rolling as they move, trembling before they hatch.

const HALF := Vector3(0.36, 0.46, 0.36)

var _eggs: Array[MeshInstance3D] = []
var _turn: Array[Quaternion] = []
var _at := PackedVector3Array()
var _clock := 0.0
var _warm := 0               # frames in which the first egg is drawn unseen, so that laying never stutters

func setup(sim: MatchSim) -> void:
	for g in sim.eggs:
		var m := MeshInstance3D.new()
		m.material_override = Look.solid()
		m.visible = false
		add_child(m)
		_eggs.append(m)
		_turn.append(Quaternion(Vector3.BACK, 1.2 + g.id))
		_at.append(Vector3.ZERO)
	dress()
	apply_quality()
	_warm = 6

## In the colours of their owners.
func dress() -> void:
	for i in _eggs.size():
		_eggs[i].mesh = _mesh(Outfit.colour(i), i)

func apply_quality() -> void:
	for m in _eggs:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Quality.now.shadows > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Where the picture of an egg is right now, for the camera and the marker.
func place_of(id: int) -> Vector3:
	return _at[id]

func update_from(sim: MatchSim, alpha: float, dt: float) -> void:
	_clock += dt
	if _warm > 0 and not sim.eggs[0].intact():
		_warm -= 1
		_eggs[0].transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.ZERO)
		_eggs[0].visible = _warm > 0
		return
	for g in sim.eggs:
		var m := _eggs[g.id]
		if not g.intact():
			m.visible = false
			continue
		var at := g.last_pos.lerp(g.position, alpha)
		if m.visible and g.state == Egg.State.FREE:
			var way := at - _at[g.id]
			way.y = 0.0
			if way.length() > 0.0005 and way.length() < 1.0:
				_turn[g.id] = (Quaternion(Vector3.UP.cross(way).normalized(), way.length() / Egg.RADIUS) * _turn[g.id]).normalized()
		elif g.state == Egg.State.CARRIED:
			_turn[g.id] = _turn[g.id].slerp(Quaternion(Vector3.UP, sim.actors[g.carrier].yaw), minf(1.0, dt * 8.0))
		m.visible = true
		_at[g.id] = at
		var turn := _turn[g.id]
		if sim.actors[g.id].hatching > 0:
			turn = Quaternion(Vector3.BACK, sin(_clock * 34.0) * 0.16) * Quaternion(Vector3.RIGHT, sin(_clock * 27.0) * 0.12) * turn
		# an egg is not a ball: lift it so that it always touches the ground
		var down := (turn.inverse() * Vector3.DOWN) * HALF
		m.transform = Transform3D(Basis(turn), at + Vector3(0, down.length() - Egg.RADIUS, 0))

static func _mesh(colour: Color, seed_no: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_no * 31 + 5
	var spots := []
	for i in 13:
		spots.append([Vector3(r.randfn(), r.randfn(), r.randfn()).normalized(), r.randf_range(0.2, 0.42)])
	var plain := Look.CLOTH if colour.get_luminance() < 0.88 else Color("8794b8") # white spots need a dark shell
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 36
	const ROWS := 26
	for j in ROWS + 1:
		for i in SEG + 1:
			var a := PI * j / ROWS
			var b := TAU * i / SEG
			var n := Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
			var shell := plain
			for s in spots:
				if n.angle_to(s[0]) < s[1]:
					shell = colour
			var narrow := 1.0 - 0.16 * n.y
			st.set_color(Color(shell.lerp(shell.darkened(0.2), 0.5 - n.y * 0.5), 1.0))
			st.set_normal((n / HALF).normalized())
			st.add_vertex(Vector3(n.x * narrow, n.y, n.z * narrow) * HALF)
	for j in ROWS:
		for i in SEG:
			var o := j * (SEG + 1) + i
			for k in [o, o + SEG + 1, o + 1, o + 1, o + SEG + 1, o + SEG + 2]:
				st.add_index(k)
	return st.commit()
