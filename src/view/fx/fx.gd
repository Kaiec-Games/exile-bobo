class_name Fx
extends Node3D
## All effects of a match, drawn by five ring buffers (one MultiMesh per shape) that are animated
## entirely in vertex shaders. Nothing is created during play; a full buffer overwrites its oldest.

var water_y := 0.0
var clock := 0.0            # own time, so that effects stop with the game
var _muzzle := Callable()
var _chunk: Bucket
var _blob: Bucket
var _spark: Bucket
var _ring: Bucket
var _streak: Bucket
var _all: Array[Bucket] = []
var _rng := RandomNumberGenerator.new()
var _pieces := {}           # id -> [kind, xf]; `broken` only names the id
var _crates := {}           # id -> position
var _armor := {}            # id -> armour left, followed through the events

class Bucket:
	var node: MultiMeshInstance3D
	var mm: MultiMesh
	var mat: ShaderMaterial
	var cap := 0
	var head := 0
	var used := 0
	var ends := 0.0

	func _init(owner_node: Node, mesh: Mesh, shader: Shader, count: int) -> void:
		cap = count
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = cap
		mm.visible_instance_count = 0
		mat = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("sun_dir", Basis.from_euler(Look.SUN_ANGLES).z)
		node = MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# the matrices hold data, not places, so the engine must not cull by them
		node.custom_aabb = AABB(Vector3(-200, -40, -200), Vector3(400, 160, 400))
		node.visible = false
		node.top_level = true
		owner_node.add_child(node)

	func add(pos: Vector3, vel: Vector3, birth: float, life: float, gravity: float, size: Vector3, color: Color, custom: Color) -> void:
		var i := head
		head = (head + 1) % cap
		used = mini(maxi(used, i + 1), cap)
		ends = maxf(ends, birth + life)
		mm.set_instance_transform(i, Transform3D(Basis(vel, Vector3(birth, life, gravity), size), pos))
		mm.set_instance_color(i, color)
		mm.set_instance_custom_data(i, custom)
		mm.visible_instance_count = used
		node.visible = true

	func tick(now: float) -> void:
		if used == 0:
			return
		if now > ends:
			clear()
		else:
			mat.set_shader_parameter("clock", now)

	func clear() -> void:
		head = 0
		used = 0
		ends = 0.0
		mm.visible_instance_count = 0
		node.visible = false

func setup(muzzle: Callable) -> void:
	_muzzle = muzzle
	_pieces.clear()
	_crates.clear()
	_armor.clear()
	water_y = 0.0
	if _all.is_empty():
		_rng.seed = 7
		_chunk = Bucket.new(self, _chunk_mesh(), preload("res://src/view/fx/fx_chunk.gdshader"), 480)
		_blob = Bucket.new(self, _blob_mesh(), preload("res://src/view/fx/fx_blob.gdshader"), 220)
		_spark = Bucket.new(self, _spindle_mesh(), preload("res://src/view/fx/fx_spark.gdshader"), 420)
		_ring = Bucket.new(self, _ring_mesh(), preload("res://src/view/fx/fx_ring.gdshader"), 40)
		_streak = Bucket.new(self, _streak_mesh(), preload("res://src/view/fx/fx_streak.gdshader"), 96)
		_all = [_chunk, _blob, _spark, _ring, _streak]
	for b in _all:
		b.clear()
		# draw each buffer once, unseen, so its shader is built now and not at the first shot
		b.add(Vector3.ZERO, Vector3.ZERO, clock + 0.5, 0.01, 0.0, Vector3.ZERO, Color.BLACK, Color(0, 0, 0, 0))

## Amounts are read from Quality.now at every effect, so there is nothing to rebuild.
func apply_quality() -> void:
	pass

func set_tide(y: float) -> void:
	water_y = y

func _process(dt: float) -> void:
	advance(dt)

func advance(dt: float) -> void:
	clock += dt
	for b in _all:
		b.tick(clock)

## ---- events ----
func on_event(e: Dictionary, me: int) -> void:
	if _all.is_empty():
		return
	match e.type:
		"fire":
			_fire(e.actor, e.weapon, e.ends)
		"impact":
			_impact(e.at, e.normal, e.what)
		"hit":
			_hit(e.actor, e.at, e.damage, e.head, e.by == me)
		"harvest":
			_harvest(e.at)
		"built":
			_pieces[e.piece] = [e.kind, e.xf]
			_built(e.kind, e.xf)
		"broken":
			if _pieces.has(e.piece):
				_broken(_pieces[e.piece][0], _pieces[e.piece][1])
				_pieces.erase(e.piece)
		"crate":
			_crates[e.crate] = e.at
		"crate_gone":
			_crates.erase(e.crate)
		"pickup":
			if e.loot.type == "armor":
				_armor[e.actor] = minf(_armor.get(e.actor, 0.0) + e.loot.amount, 100.0)
			if _crates.has(e.crate):
				_pickup(_crates[e.crate], e.loot)
				_crates.erase(e.crate)
		"blast":
			_blast(e.at)
		"bomb_lost":
			splash(e.at, 0.6)
		"laid":
			_ringfx(e.at - Vector3(0, 0.3, 0), Vector3.UP, 1.1, 0.16, 0.35, Look.CLOTH)
			dust(e.at - Vector3(0, 0.35, 0), 0.8)
		"egg_kick":
			dust(e.at - Vector3(0, 0.35, 0), 0.6)
		"egg_hurt":
			_shell(e.at, e.egg, 5.0)
		"egg_lost":
			if e.how == "tide":
				splash(e.at, 1.2)
			else:
				_shell(e.at, e.egg, 20.0)
				for i in _n(9.0): # yolk
					_fly(e.at, _around(Vector3.UP, 1.3) * _rng.randf_range(2.0, 5.0), 0.12, 0.2, 0.6, Color("ffc52e"), 14.0, 0.8)
		"hatch":
			_shell(e.at, e.actor, 22.0)
			_ringfx(e.at, Vector3.UP, 1.6, 0.2, 0.4, Look.LAMP)
		"stomp":
			dust(_where(e.actor) - Vector3(0, 0.4, 0), 1.5)
		"down":
			_out(_where(e.actor) + Vector3(0, 0.35, 0), e.actor)
		"out":
			_out(_where(e.actor) + Vector3(0, 0.35, 0), e.actor)
		"jump":
			var feet := _where(e.actor) - Vector3(0, 1.15, 0)
			if feet.y < water_y + 0.15:
				splash(feet, 0.7)
			else:
				dust(feet, 0.7)
		"over":
			_confetti(_where(e.winner))

func _where(id: int) -> Vector3:
	return _muzzle.call(id) if _muzzle.is_valid() else Vector3.ZERO

## ---- public extras ----
## Ring of dust on the ground, for jumps and landings.
func dust(pos: Vector3, amount := 1.0) -> void:
	var c := Look.SAND.lerp(Look.DIRT, 0.15)
	var n := _n(7.0 * amount)
	var turn := _rng.randf() * TAU
	for i in n:
		var d := Vector3(cos(turn + TAU * i / n), 0, sin(turn + TAU * i / n))
		_puff(pos + d * 0.3 + Vector3(0, 0.08, 0), d * _rng.randf_range(1.6, 2.8) * amount + Vector3(0, 0.5, 0),
			_rng.randf_range(0.14, 0.24) * sqrt(amount), _rng.randf_range(0.35, 0.55), c, -0.3, 3.5)

## Something dropped into the water; the splash sits on the surface.
func splash(pos: Vector3, amount := 1.0) -> void:
	var p := Vector3(pos.x, water_y + 0.06, pos.z)
	_ringfx(p, Vector3.UP, 1.5 * amount, 0.22, 0.55, Look.FOAM)
	_ringfx(p + Vector3(0, 0.03, 0), Vector3.UP, 0.9 * amount, 0.16, 0.45, Look.FOAM, 0.12)
	for i in _n(14.0 * amount):
		var d := _around(Vector3.UP, 0.55)
		_fly(p, d * _rng.randf_range(3.0, 7.0) * sqrt(amount), 0.09, _rng.randf_range(0.2, 0.4), 0.55, Look.FOAM.lerp(Look.WATER, _rng.randf() * 0.6), 18.0, 0.5)
	for i in _n(6.0 * amount):
		var d := _around(Vector3.UP, 1.2)
		_puff(p + Vector3(d.x, 0.05, d.z) * 0.35, Vector3(d.x, 1.2, d.z) * _rng.randf_range(0.8, 1.8), _rng.randf_range(0.16, 0.3) * amount, 0.45, Look.FOAM, 6.0, 1.0)

## ---- effects ----
func _fire(actor: int, weapon: int, ends: PackedVector3Array) -> void:
	if weapon == Rules.Weapon.HOOK or ends.is_empty():
		return
	var from := _where(actor)
	var dir := Vector3.ZERO
	for p in ends:
		dir += (p - from).normalized()
	dir = dir.normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir)
	var warm := Color("ffb43a")
	var speed := 120.0
	var tail := 3.5
	var width := 0.05
	match weapon:
		Rules.Weapon.RATTLER:
			# small and warm on purpose: eight a second must not strobe
			var roll := _rng.randf() * TAU
			_spike(from, dir, 0.08, 0.42, 0.045, warm)
			for i in 4:
				var a := roll + TAU * i / 4
				_spike(from, (dir * 0.2 + side * cos(a) + up * sin(a)).normalized(), 0.04, 0.2, 0.045, warm)
			_core(from + dir * 0.06, 0.085, 0.05, Color("ffd873"))
		Rules.Weapon.HORN:
			speed = 90.0
			tail = 1.6
			width = 0.035
			var roll := _rng.randf() * TAU
			_spike(from, dir, 0.15, 0.55, 0.06, warm)
			for i in 8:
				var a := roll + TAU * i / 8
				_spike(from, (dir * 0.4 + side * cos(a) + up * sin(a)).normalized(), 0.09, 0.36 if i % 2 == 0 else 0.24, 0.06, Color("ff8a2e"))
			_core(from + dir * 0.1, 0.15, 0.07, Color("ffd873"))
			var smoke := Color("e9e2f2")
			for i in _n(9.0):
				var v := (dir * _rng.randf_range(1.0, 5.0) + side * _rng.randf_range(-1.2, 1.2) + up * _rng.randf_range(-0.6, 1.2))
				_puff(from + dir * 0.25, v, _rng.randf_range(0.09, 0.2), _rng.randf_range(0.45, 0.8), smoke, -0.8, 4.0, 0.02)
		Rules.Weapon.GLASS:
			speed = 320.0
			tail = 16.0
			width = 0.075
			_spike(from, dir, 0.09, 0.95, 0.07, Color("ffd45e"))
			_spike(from, side, 0.05, 0.34, 0.07, Color("ffd45e"))
			_spike(from, -side, 0.05, 0.34, 0.07, Color("ffd45e"))
			_glint(from - dir * 0.35 + up * 0.08, 0.3, 0.22, Look.BRASS.lightened(0.25), 0.05)
	for p in ends:
		var v := p - from
		var d := v.length()
		if d > 1.2:
			var start := from + v / d * 0.35
			_streak.add(start, p - start, clock, (d + tail) / speed, 0.0, Vector3(width, tail, speed), warm if weapon != Rules.Weapon.GLASS else Color("ffd45e"), Color(0, 0, 0, 0))
			if weapon == Rules.Weapon.GLASS:
				_streak.add(start, p - start, clock, 0.28, 0.0, Vector3(0.045, 0, 0), Color("fff3c4"), Color(2, 0, 0, 0))
		if from.y > water_y and p.y < water_y:
			var cross_at := from.lerp(p, (from.y - water_y) / (from.y - p.y))
			splash(cross_at, 0.35)

func _blast(at: Vector3) -> void:
	var p := at + Vector3(0, 0.25, 0)
	_core(p, 0.9, 0.1, Color("ffd873"))
	for i in 9:
		_spike(p, _around(Vector3.UP, 1.4), 0.3, _rng.randf_range(1.6, 2.6), 0.12, Color("ff9a35"))
	_ringfx(at + Vector3(0, 0.1, 0), Vector3.UP, 4.2, 0.45, 0.4, Look.LAMP)
	_ringfx(at + Vector3(0, 0.15, 0), Vector3.UP, 2.8, 0.3, 0.5, Look.SAND, 0.06)
	for i in _n(16.0): # fire turns into smoke
		var d := _around(Vector3.UP, 1.5)
		_puff(p + d * 0.4, d * _rng.randf_range(2.0, 6.5), _rng.randf_range(0.35, 0.7), _rng.randf_range(0.25, 0.45), [Color("ffb43a"), Color("ff7a35"), Color("ffd873")][i % 3], -1.0, 4.5)
	for i in _n(16.0):
		var d := _around(Vector3.UP, 1.3)
		_puff(p + d * 0.5, d * _rng.randf_range(1.2, 3.6), _rng.randf_range(0.4, 0.8), _rng.randf_range(0.8, 1.4), Color("5d5a78").lerp(Look.SAND, _rng.randf() * 0.5), -1.4, 2.6, _rng.randf_range(0.05, 0.14))
	for i in _n(22.0):
		_fly(p, _around(Vector3.UP, 1.2) * _rng.randf_range(6.0, 13.0), 0.08, _rng.randf_range(0.3, 0.6), _rng.randf_range(0.35, 0.7), [Look.LAMP, Color("ffb43a")][i % 2], 14.0, 1.4)
	for i in _n(14.0):
		var s := _rng.randf_range(0.12, 0.28)
		_bit(p, _around(Vector3.UP, 1.0) * _rng.randf_range(4.0, 9.0), Vector3(s, s * 0.7, s), [Look.DIRT, Look.INK.lightened(0.15), Look.BRASS][i % 3], _rng.randf_range(0.7, 1.2), -0.2)

func _impact(at: Vector3, normal: Vector3, what: String) -> void:
	if at.y < water_y - 0.05:
		return # the tracer already splashed where it went under
	var out := normal.normalized()
	var p := at + out * 0.04
	for i in _n(3.0):
		var v := (_around(out, 0.7)) * _rng.randf_range(2.0, 5.0)
		_fly(p, v, 0.045, 0.34, 0.14, Look.LAMP, 6.0, 3.0)
	match what:
		"ground":
			_ringfx(p, out, 0.6, 0.2, 0.22, Look.SAND)
			for i in _n(8.0):
				var s := _rng.randf_range(0.08, 0.18)
				_bit(p, _around(out, 0.7) * _rng.randf_range(2.5, 5.5), Vector3(s, s * 0.8, s), [Look.DIRT, Look.WOOD_DARK, Look.DIRT.lightened(0.15)][i % 3], _rng.randf_range(0.45, 0.75), -0.05)
			for i in _n(4.0):
				_puff(p, _around(out, 0.9) * _rng.randf_range(0.8, 2.0), _rng.randf_range(0.1, 0.22), _rng.randf_range(0.35, 0.55), Look.DIRT.lerp(Look.SAND, 0.65), -0.3, 3.0)
		"prop":
			_glint(at + out * 0.12, 0.2, 0.08, Look.CLOTH)
			for i in _n(9.0):
				_bit(p, _around(out, 0.8) * _rng.randf_range(2.0, 5.5), Vector3(_rng.randf_range(0.16, 0.3), 0.055, 0.1), Look.WOOD_LIGHT if i % 3 != 0 else Look.WOOD, _rng.randf_range(0.4, 0.7), -1.5)
			for i in _n(2.0):
				_puff(p, _around(out, 0.8), _rng.randf_range(0.09, 0.15), 0.3, Look.WOOD_LIGHT.lerp(Look.CLOTH, 0.3), 0.0, 3.0)
		_:
			_glint(at + out * 0.12, 0.2, 0.08, Look.CLOTH)
			for i in _n(6.0):
				_bit(p, _around(out, 0.8) * _rng.randf_range(2.0, 5.0), Vector3(0.32, 0.05, 0.07), Look.WOOD_LIGHT if i % 2 == 0 else Look.WOOD, _rng.randf_range(0.4, 0.7), -2.0)
			for i in _n(5.0):
				_bit(p, _around(out, 0.8) * _rng.randf_range(1.5, 3.5), Vector3(0.18, 0.025, 0.15), Look.CLOTH if i % 2 == 0 else Look.CORAL, _rng.randf_range(0.6, 0.9), -2.0, 2.5, 8.0)

func _hit(actor: int, at: Vector3, damage: float, head: bool, mine: bool) -> void:
	var c: Color = Outfit.colour(actor)
	var armor: float = _armor.get(actor, 0.0)
	_armor[actor] = maxf(armor - damage, 0.0)
	var spark := Look.LOOT.armor as Color if armor > 0 else c.lightened(0.15)
	var big := 1.6 if head else 1.0
	for i in _n(9.0 * big):
		_fly(at, _around(Vector3.UP, 1.6) * _rng.randf_range(3.0, 7.5) * (1.15 if head else 1.0), 0.055 * sqrt(big), _rng.randf_range(0.25, 0.45), _rng.randf_range(0.2, 0.34), spark, 9.0, 3.0)
	for i in _n(5.0 * big):
		var s := _rng.randf_range(0.08, 0.14) * sqrt(big)
		_bit(at, _around(Vector3.UP, 1.4) * _rng.randf_range(2.0, 4.5), Vector3(s, 0.025, s * 0.7), [Look.LAMP, Look.FOAM, c][i % 3], _rng.randf_range(0.5, 0.8), -1.4, 14.0)
	# a short star right at the point of contact, larger for head hits and for one's own shots
	var r := (0.42 if head else 0.26) * (1.15 if mine else 1.0)
	_glint(at, r, 0.14 if head else 0.1, Look.LAMP if head else spark)
	if head:
		_ringfx(at, Vector3.UP, 0.75, 0.11, 0.22, Look.LAMP)

func _harvest(at: Vector3) -> void:
	for i in _n(10.0):
		var d := _around(Vector3.UP, 1.3)
		_bit(at, d * _rng.randf_range(2.5, 5.0), Vector3(_rng.randf_range(0.12, 0.22), 0.05, 0.1), Look.WOOD_LIGHT if i % 3 != 0 else Look.CLOTH, _rng.randf_range(0.45, 0.75), -1.6)
	# three little logs hop up: the timber you just earned
	for i in 3:
		var a := TAU * i / 3 + _rng.randf()
		_bit(at + Vector3(cos(a), 0.6, sin(a)) * 0.25, Vector3(cos(a) * 1.8, _rng.randf_range(4.5, 5.5), sin(a) * 1.8), Vector3(0.3, 0.12, 0.12), Look.LOOT.timber, 0.6, -2.0, 0.3, 6.0, i * 0.06)
	_ringfx(at, Vector3.UP, 0.7, 0.14, 0.25, Look.LOOT.timber)

func _built(kind: int, xf: Transform3D) -> void:
	var edges: Array = []
	match kind:
		Rules.Kind.WALL:
			edges = [[Vector3(-2, 0.1, 0.18), Vector3(2, 0.1, 0.18), Vector3.BACK], [Vector3(-2, 0.1, -0.18), Vector3(2, 0.1, -0.18), Vector3.FORWARD]]
		Rules.Kind.DECK:
			edges = [[Vector3(-2, 0, 2), Vector3(2, 0, 2), Vector3.BACK], [Vector3(-2, 0, -2), Vector3(2, 0, -2), Vector3.FORWARD],
				[Vector3(2, 0, -2), Vector3(2, 0, 2), Vector3.RIGHT], [Vector3(-2, 0, -2), Vector3(-2, 0, 2), Vector3.LEFT]]
		_:
			edges = [[Vector3(-2, 0.1, 2), Vector3(2, 0.1, 2), Vector3.BACK], [Vector3(-2, 3.0, -2), Vector3(2, 3.0, -2), Vector3.FORWARD]]
	var c := Look.SAND.lerp(Look.DIRT, 0.22)
	for e in edges:
		var n := _n(8.0 if edges.size() < 3 else 5.0)
		for i in n:
			var p: Vector3 = xf * (e[0] as Vector3).lerp(e[1], (i + _rng.randf()) / n)
			var v: Vector3 = xf.basis * (e[2] as Vector3) * _rng.randf_range(0.6, 1.8) + Vector3(0, _rng.randf_range(0.1, 0.9), 0)
			_puff(p, v, _rng.randf_range(0.12, 0.26), _rng.randf_range(0.3, 0.55), c, -0.2, 3.0)
	var mid := xf * Vector3(0, 0.1 if kind == Rules.Kind.DECK else 1.5, 0)
	for i in _n(6.0):
		var p := mid + xf.basis * Vector3(_rng.randf_range(-2, 2), _rng.randf_range(-1.2, 1.4) if kind != Rules.Kind.DECK else 0.1, 0.0 if kind == Rules.Kind.WALL else _rng.randf_range(-2, 2))
		_glint(p, 0.22, 0.28, Look.CLOTH, _rng.randf() * 0.12)

func _broken(kind: int, xf: Transform3D) -> void:
	var flat := kind == Rules.Kind.DECK
	var mid_y := 0.0 if flat else 1.5
	var floor_y := xf.origin.y + 0.06
	for i in _n(30.0):
		var local := Vector3(_rng.randf_range(-1.8, 1.8), mid_y, 0)
		if flat:
			local.z = _rng.randf_range(-1.8, 1.8)
		else:
			local.y += _rng.randf_range(-1.3, 1.3)
			if kind == Rules.Kind.RAMP:
				local.z = -(local.y - 1.5) * 4.0 / 3.0
		var p := xf * local
		var v := (xf.basis * Vector3(local.x * 0.9, _rng.randf_range(0.0, 3.5), _rng.randf_range(-2.5, 2.5))) + Vector3(0, 1.0, 0)
		var fall := minf(floor_y - p.y, -0.02)
		if i % 3 == 0:
			var cloth: Color = [Look.CLOTH, Look.CORAL, Look.CLOTH][(i / 3) % 3]
			_bit(p, v * 0.8, Vector3(_rng.randf_range(0.35, 0.65), 0.035, _rng.randf_range(0.3, 0.5)), cloth, _rng.randf_range(1.0, 1.5), fall, 5.0, 2.2)
		else:
			var wood: Color = [Look.WOOD, Look.WOOD_LIGHT, Look.WOOD_DARK][i % 3 - 1 if i % 5 != 0 else 2]
			_bit(p, v, Vector3(_rng.randf_range(0.6, 1.3), 0.1, _rng.randf_range(0.16, 0.26)), wood, _rng.randf_range(0.9, 1.4), fall, 16.0, 0.4, 0.0, 6.0)
	for i in _n(11.0):
		var p := xf * Vector3(_rng.randf_range(-1.8, 1.8), mid_y + (0.0 if flat else _rng.randf_range(-1.2, 1.0)), _rng.randf_range(-1.8, 1.8) if flat else 0.0)
		_puff(p, _around(Vector3.UP, 1.5) * _rng.randf_range(0.5, 2.2), _rng.randf_range(0.16, 0.34), _rng.randf_range(0.45, 0.7), Look.SAND.lerp(Look.CLOTH, 0.4), -0.3, 3.0)

func _pickup(at: Vector3, loot: Dictionary) -> void:
	var c: Color = Look.TIERS[loot.tier] if loot.type == "weapon" else Look.LOOT.get(loot.type, Look.LAMP)
	var base := at + Vector3(0, 0.15, 0)
	for i in 3:
		_ring.add(base + Vector3(0, i * 0.15, 0), Vector3(0, 3.2, 0), clock + i * 0.09, 0.45, 0.0, Vector3.UP, c if i != 1 else c.lightened(0.45), Color(1.25 - i * 0.15, 0.2, 0, 0))
	for i in _n(10.0):
		var a := _rng.randf() * TAU
		var p := base + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.35, 1.0) + Vector3(0, _rng.randf_range(0.1, 1.8), 0)
		_glint(p, _rng.randf_range(0.14, 0.26), 0.32, c.lightened(_rng.randf() * 0.4), _rng.randf() * 0.3, Vector3(0, 1.2, 0))
	for i in _n(8.0):
		var d := _around(Vector3.UP, 0.7)
		_fly(base, d * _rng.randf_range(3.0, 5.5), 0.06, 0.3, _rng.randf_range(0.35, 0.55), c, 5.0, 2.0)

func _out(at: Vector3, actor: int) -> void:
	var c: Color = Outfit.colour(actor)
	_streak.add(at - Vector3(0, 0.9, 0), Vector3.UP, clock, 1.3, 0.0, Vector3(0.8, 7.0, 0), Color("ffc642"), Color(1, 0, 0, 0))
	_streak.add(at - Vector3(0, 0.9, 0), Vector3.UP, clock, 0.9, 0.0, Vector3(0.35, 9.0, 0), Color("ffe066"), Color(1, 0, 0, 0))
	_glint(at + Vector3(0, 0.3, 0), 1.0, 0.22, Look.LAMP)
	_ringfx(at - Vector3(0, 0.9, 0), Vector3.UP, 2.6, 0.35, 0.5, Look.LAMP)
	_ringfx(at, Vector3.UP, 1.5, 0.22, 0.4, c, 0.06)
	for i in _n(34.0): # embers drifting upwards
		var d := _around(Vector3.UP, 1.4)
		_fly(at + d * 0.3, d * _rng.randf_range(1.5, 6.0), _rng.randf_range(0.06, 0.11), _rng.randf_range(0.22, 0.42), _rng.randf_range(0.9, 1.8), [Look.LAMP, Color("ffb43a"), c][i % 3], -2.2, 2.2, _rng.randf() * 0.15)
	for i in _n(16.0):
		var s := _rng.randf_range(0.12, 0.26)
		_bit(at + Vector3(0, 0.3, 0), _around(Vector3.UP, 1.5) * _rng.randf_range(3.0, 6.5), Vector3(s, 0.035, s * 0.7), [Look.LAMP, Look.FOAM, Look.BRASS, c][i % 4], _rng.randf_range(0.8, 1.3), -1.4, 15.0, 0.3, 0.0, 9.0)
	for i in _n(10.0):
		var d := _around(Vector3.UP, 1.8)
		_puff(at + d * 0.25, d * _rng.randf_range(1.2, 2.8), _rng.randf_range(0.22, 0.4), _rng.randf_range(0.45, 0.8), c.lerp(Look.CLOTH, 0.55), -0.8, 3.0)

func _shell(at: Vector3, owner_id: int, amount: float) -> void:
	var c: Color = Outfit.colour(owner_id)
	for i in _n(amount):
		var s := _rng.randf_range(0.1, 0.2)
		_bit(at, _around(Vector3.UP, 1.4) * _rng.randf_range(2.0, 5.0), Vector3(s, 0.03, s * 0.8), c if i % 3 == 0 else Look.CLOTH, _rng.randf_range(0.6, 1.0), -0.4)

func _confetti(at: Vector3) -> void:
	var colors := [Look.CORAL, Look.BRASS, Look.TEAL, Look.CLOTH, Look.LOOT.armor, Look.LOOT.health]
	for i in _n(90.0):
		var d := _around(Vector3.UP, 0.8)
		_bit(at + Vector3(0, 0.6, 0), d * _rng.randf_range(4.0, 10.0), Vector3(0.22, 0.02, 0.14), colors[i % colors.size()], _rng.randf_range(2.0, 3.2), -1.2, 9.0, 1.8, (i % 3) * 0.35, 12.0)

## ---- building blocks ----
func _n(base: float) -> int:
	return maxi(1, roundi(base * Quality.now.particles))

## Random unit vector around a direction; spread 0 is straight, about 1.5 a hemisphere.
func _around(dir: Vector3, spread: float) -> Vector3:
	var r := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
	var v := (dir + r * spread).normalized()
	return v if v.dot(dir) > -0.2 else v.bounce(dir.normalized())

## floor_rel: how far below the start the bit comes to rest
func _bit(pos: Vector3, vel: Vector3, size: Vector3, color: Color, life: float, floor_rel: float, gravity := 15.0, drag := 0.6, delay := 0.0, spin := 11.0) -> void:
	_chunk.add(pos, vel, clock + delay, life, gravity, size, color, Color(floor_rel, spin * (_rng.randf() - 0.5) * 2.0, drag, _rng.randf()))

func _puff(pos: Vector3, vel: Vector3, radius: float, life: float, color: Color, gravity := 0.0, drag := 2.5, delay := 0.0) -> void:
	_blob.add(pos, vel, clock + delay, life, gravity, Vector3(radius, radius * 0.85, radius), color, Color(drag, 0, 0, _rng.randf()))

func _fly(pos: Vector3, vel: Vector3, width: float, length: float, life: float, color: Color, gravity: float, drag: float, delay := 0.0) -> void:
	_spark.add(pos, vel, clock + delay, life, gravity, Vector3(width, length, 0), color, Color(drag, 0, 0, 0))

func _spike(pos: Vector3, dir: Vector3, width: float, length: float, life: float, color: Color) -> void:
	_spark.add(pos, dir, clock, life, 0.0, Vector3(width, length, 0), color, Color(0, 0, 0, 1))

## A short round heart for muzzle flashes, so that they read from behind the shooter too.
func _core(pos: Vector3, radius: float, life: float, color: Color) -> void:
	_spark.add(pos - Vector3(0, radius, 0), Vector3.UP, clock, life, 0.0, Vector3(radius, radius * 2.0, 0), color, Color(0, 0, 0, 1))

## Four-pointed star that swells and vanishes.
func _glint(pos: Vector3, radius: float, life: float, color: Color, delay := 0.0, drift := Vector3.ZERO) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var x := cam.global_basis.x if cam else Vector3.RIGHT
	var y := cam.global_basis.y if cam else Vector3.UP
	var roll := _rng.randf_range(-0.4, 0.4)
	for i in 4:
		var a := roll + TAU * i / 4
		var d := x * cos(a) + y * sin(a)
		_spark.add(pos + drift * delay, d, clock + delay, life, 0.0, Vector3(radius * 0.22, radius * (1.0 if i % 2 == 1 else 0.7), 0), color, Color(0, 0, 0, 2))

func _ringfx(pos: Vector3, normal: Vector3, radius: float, thickness: float, life: float, color: Color, delay := 0.0) -> void:
	_ring.add(pos, Vector3.ZERO, clock + delay, life, 0.0, normal, color, Color(radius, thickness, 0, 0))

## ---- meshes ----
static func _mesh(v: PackedVector3Array, n: PackedVector3Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## Flat triangle, wound so that its front faces away from `inside`.
static func _tri(v: PackedVector3Array, n: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, inside: Vector3) -> void:
	var nn := (b - a).cross(c - a).normalized()
	if nn.dot((a + b + c) / 3.0 - inside) < 0:
		nn = -nn
		var t := b
		b = c
		c = t
	for p in [a, c, b]: # front faces are clockwise here
		v.append(p)
		n.append(nn)

## A slightly crooked unit box.
static func _chunk_mesh() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var p: Array[Vector3] = []
	for i in 8:
		p.append(Vector3((i & 1) - 0.5, ((i >> 1) & 1) - 0.5, ((i >> 2) & 1) - 0.5) * Vector3(r.randf_range(0.75, 1.15), r.randf_range(0.75, 1.15), r.randf_range(0.75, 1.15)))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for q in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		_tri(v, n, p[q[0]], p[q[1]], p[q[2]], Vector3.ZERO)
		_tri(v, n, p[q[0]], p[q[2]], p[q[3]], Vector3.ZERO)
	return _mesh(v, n)

## Lumpy low-poly ball of radius 1.
static func _blob_mesh() -> ArrayMesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 9
	s.rings = 5
	var a := s.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var d := v[i]
		v[i] = d * (1.0 + 0.16 * sin(d.x * 4.1 + 1.0) * sin(d.y * 3.7 + 2.0) + 0.12 * sin(d.z * 5.3))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL]
	out[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m

## Four-sided diamond along +z from 0 to 1, widest near the root.
static func _spindle_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ring := [Vector3(1, 0, 0.3), Vector3(0, 1, 0.3), Vector3(-1, 0, 0.3), Vector3(0, -1, 0.3)]
	for i in 4:
		_tri(v, n, ring[i], ring[(i + 1) % 4], Vector3(0, 0, 1), Vector3(0, 0, 0.3))
		_tri(v, n, ring[i], ring[(i + 1) % 4], Vector3(0, 0, 0), Vector3(0, 0, 0.3))
	return _mesh(v, n)

## Tapered six-sided rod along +z from 0 to 1, thin at the tail.
static func _streak_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in 6:
		var a := Vector3(cos(TAU * i / 6), sin(TAU * i / 6), 0)
		var b := Vector3(cos(TAU * (i + 1) / 6), sin(TAU * (i + 1) / 6), 0)
		var at := a * 0.25
		var bt := b * 0.25
		var ah := a + Vector3(0, 0, 0.9)
		var bh := b + Vector3(0, 0, 0.9)
		_tri(v, n, at, bt, bh, Vector3(0, 0, 0.5))
		_tri(v, n, at, bh, ah, Vector3(0, 0, 0.5))
		_tri(v, n, ah, bh, Vector3(0, 0, 1.0), Vector3(0, 0, 0.5))
	return _mesh(v, n)

## Unit circle as a band: y = 0 is the outer edge, y = 1 the inner one.
static func _ring_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in 20:
		var a := Vector3(cos(TAU * i / 20), 0, sin(TAU * i / 20))
		var b := Vector3(cos(TAU * (i + 1) / 20), 0, sin(TAU * (i + 1) / 20))
		for p in [a, b, b + Vector3.UP, a, b + Vector3.UP, a + Vector3.UP]:
			v.append(p)
			n.append(Vector3.UP)
	return _mesh(v, n)
