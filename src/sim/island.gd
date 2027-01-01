class_name Island
extends RefCounted
## The island as pure data, fully determined by its seed: heights, places, props, spawns.
## Simulation (collision) and view (meshes) both read it, so a server only has to send the seed.

const HALF := 104.0
const STEP := 2.0
const PRACTICE := -1                # the seed of the practice island, which is laid out by hand
const N := int(HALF * 2 / STEP)   # cells per side; there are N + 1 height samples

## kind -> collision boxes [size, centre] or a trunk {radius, height}; timber = hook hits it survives (0: cannot be harvested).
## Models must fit these sizes. Origin is on the ground, front is -Z.
const WALL := [[Vector3(4, 3, 0.3), Vector3(0, 1.5, 0)]]
const WINDOW := [[Vector3(4, 0.95, 0.3), Vector3(0, 0.475, 0)], [Vector3(4, 0.6, 0.3), Vector3(0, 2.7, 0)], [Vector3(1, 1.5, 0.3), Vector3(-1.5, 1.7, 0)], [Vector3(1, 1.5, 0.3), Vector3(1.5, 1.7, 0)]]
const DOOR := [[Vector3(0.9, 3, 0.3), Vector3(-1.55, 1.5, 0)], [Vector3(0.9, 3, 0.3), Vector3(1.55, 1.5, 0)], [Vector3(2.2, 0.5, 0.3), Vector3(0, 2.75, 0)]]
const PARAPET := [[Vector3(4, 1, 0.3), Vector3(0, 0.5, 0)]]
const FLOOR := [[Vector3(4, 0.3, 4), Vector3(0, -0.15, 0)]]
const PROPS := {
	"palm": {"radius": 0.4, "height": 6.5, "timber": 5},
	"pine": {"radius": 0.5, "height": 8.0, "timber": 6},
	"bush": {"timber": 0},
	"rock": {"radius": 1.5, "height": 2.0, "timber": 0},
	"cliff": {"boxes": [[Vector3(4.4, 4.0, 3.2), Vector3(0, 1.8, 0)]], "timber": 0},
	"boat": {"boxes": [[Vector3(2.4, 1.7, 5.4), Vector3(0, 0.85, 0)]], "timber": 6},
	"barrels": {"boxes": [[Vector3(2.0, 1.3, 1.4), Vector3(0, 0.65, 0)]], "timber": 3},
	# a hut 8 x 6, walls 3 high, doorways 2 wide in front (-Z) and back
	"hut": {"boxes": [
		[Vector3(0.3, 3.2, 6.0), Vector3(-3.85, 1.6, 0)], [Vector3(0.3, 3.2, 6.0), Vector3(3.85, 1.6, 0)],
		[Vector3(3.0, 3.2, 0.3), Vector3(-2.5, 1.6, -2.85)], [Vector3(3.0, 3.2, 0.3), Vector3(2.5, 1.6, -2.85)],
		[Vector3(3.0, 3.2, 0.3), Vector3(-2.5, 1.6, 2.85)], [Vector3(3.0, 3.2, 0.3), Vector3(2.5, 1.6, 2.85)],
		[Vector3(9.0, 0.3, 7.0), Vector3(0, 3.35, 0)]], "timber": 0},
	# tower 5 m wide and 17 high, solid
	"lighthouse": {"boxes": [[Vector3(5.0, 17.0, 5.0), Vector3(0, 8.5, 0)]], "timber": 0},
	# big hull lying on the beach, 7 wide, 20 long, deck at 4 m
	"shipwreck": {"boxes": [[Vector3(6.4, 4.0, 18.0), Vector3(0, 2.0, 0)], [Vector3(0.8, 9.0, 0.8), Vector3(0, 8.0, 1.0)]], "timber": 0},
	# a beam to duck under: free below 1.45 m, too high to jump
	"gate": {"boxes": [[Vector3(12.0, 1.6, 0.6), Vector3(0, 2.25, 0)], [Vector3(0.6, 3.2, 0.8), Vector3(-6.2, 1.6, 0)], [Vector3(0.6, 3.2, 0.8), Vector3(6.2, 1.6, 0)]], "timber": 0},
	# jetty 3 wide, 14 long, walkway top at 1.2 m
	"pier": {"boxes": [[Vector3(3.0, 0.3, 14.0), Vector3(0, 1.05, 0)]], "timber": 0},
	# parts of the maps in src/sim/maps, on the building grid: 4 wide, 3 high, between two cells. A third entry of a box is its slope.
	"house_wall": {"boxes": WALL, "timber": 0}, "house_window": {"boxes": WINDOW, "timber": 0}, "house_door": {"boxes": DOOR, "timber": 0},
	"house_parapet": {"boxes": PARAPET, "timber": 0}, "house_post": {"timber": 0},
	"stone_wall": {"boxes": WALL, "timber": 0}, "stone_window": {"boxes": WINDOW, "timber": 0}, "stone_door": {"boxes": DOOR, "timber": 0},
	"stone_parapet": {"boxes": PARAPET, "timber": 0}, "stone_post": {"timber": 0},
	"floor": {"boxes": FLOOR, "timber": 0}, "ground_floor": {"boxes": FLOOR, "timber": 0}, "bridge": {"boxes": FLOOR, "timber": 0},
	"stairs": {"boxes": [[Vector3(3.7, 0.2, 5.0), Vector3(0, 1.42, 0), 0.6435]], "timber": 0},
	# walls of the labyrinth, 8 long with the posts between them; they reach into the ground because it slopes
	"maze_wall": {"boxes": [[Vector3(7.0, 6.0, 1.0), Vector3(0, 1.5, 0)]], "timber": 0},
	"maze_post": {"boxes": [[Vector3(1.5, 6.6, 1.5), Vector3(0, 1.8, 0)]], "timber": 0},
	"cargo": {"boxes": [[Vector3(3.6, 3.0, 7.6), Vector3(0, 1.5, 0)]], "timber": 0},
}

var seed_value := 0
var heights := PackedFloat32Array()     # (N+1)^2, row by row along z
var top := 0.0
var places: Array[Dictionary] = []      # {kind, pos: Vector3, radius}
var props: Array[Dictionary] = []       # {kind, xf: Transform3D, scale: float}; the index is the prop's id
var spawns: Array[Vector3] = []
var plan: Plan                          # a map laid out on the building grid; null: the island that grows from the seed
var _noise := FastNoiseLite.new()
var _fine := FastNoiseLite.new()

func _init(s: int) -> void:
	seed_value = s
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	plan = Maps.plan(s)
	if plan:
		plan.island = self
		plan.rng = rng
	_noise.seed = s & 0x7fffffff
	_noise.frequency = 0.016
	_noise.fractal_octaves = 3
	_fine.seed = (s + 7) & 0x7fffffff
	_fine.frequency = 0.05
	if s == PRACTICE:
		places = [{"kind": "lighthouse", "pos": Vector3(-46, 6, -22), "radius": 9.0}]
	elif plan:
		plan.outline()
	else:
		_choose_places(rng)
	heights.resize((N + 1) * (N + 1))
	for j in N + 1:
		for i in N + 1:
			var h := _shape(i * STEP - HALF, j * STEP - HALF)
			heights[j * (N + 1) + i] = h
			top = maxf(top, h)
	for p in places:
		p.pos.y = height(p.pos.x, p.pos.z)
	if s == PRACTICE:
		_furnish_practice(rng)
	elif plan:
		plan.build()
		plan.connect_all()
		plan.island = null # or the two would keep each other alive
	else:
		_choose_spawns()
		_furnish(rng)

## Ground height exactly as meshed: the same two triangles per cell as the collision and the picture.
func height(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / STEP, 0, N - 0.001)
	var fz := clampf((z + HALF) / STEP, 0, N - 0.001)
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var o := j * (N + 1) + i
	var a := heights[o]
	var b := heights[o + 1]
	var c := heights[o + N + 1]
	var d := heights[o + N + 2]
	if fx + fz <= 1.0:
		return a + (b - a) * fx + (c - a) * fz
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)

func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 1, z) - height(x + 1, z), 2.0, height(x, z - 1) - height(x, z + 1)).normalized()

## A flat round island with one hill in the north-east.
func _plain(x: float, z: float) -> float:
	var h := -6.0 + 12.0 * smoothstep(94.0, 68.0, Vector2(x, z).length() + _noise.get_noise_2d(x, z) * 7.0)
	h += 9.0 * smoothstep(24.0, 4.0, Vector2(x - 46, z + 30).length())
	return h + _fine.get_noise_2d(x, z) * 0.3

func _natural(x: float, z: float) -> float:
	if seed_value == PRACTICE:
		return _plain(x, z)
	var r := Vector2(x, z).length() + _noise.get_noise_2d(x * 0.7 + 300, z * 0.7) * 16.0
	var t := clampf(1.0 - r / 96.0, 0.0, 1.0)
	var h := -6.0 + 9.0 * smoothstep(0.0, 0.22, t) + 19.0 * pow(maxf(0.0, t - 0.12) / 0.88, 1.25)
	h += _noise.get_noise_2d(x, z) * 10.0 * smoothstep(0.1, 0.4, t)
	h += _fine.get_noise_2d(x, z) * 0.7 * smoothstep(0.1, 0.3, t)
	# soft terraces: flat ground to build on, slopes in between
	var s := 3.5
	var f := fposmod(h, s) / s
	return lerpf(h, (floorf(h / s) + smoothstep(0.25, 0.75, f)) * s, 0.6)

## Soft unevenness between -1 and 1 for the coast of a plan.
func wobble(x: float, z: float) -> float:
	return _noise.get_noise_2d(x, z)

func _shape(x: float, z: float) -> float:
	if plan:
		return plan.ground(x, z)
	var h := _natural(x, z)
	for p in places:
		var d := Vector2(x - p.pos.x, z - p.pos.z).length()
		h = lerpf(p.pos.y, h, smoothstep(p.radius * 0.75, p.radius * 1.5, d))
	return h

func _choose_places(rng: RandomNumberGenerator) -> void:
	var a := rng.randf() * TAU
	var plan := [["lighthouse", 14.0, 9.0, 1.5], ["village", 46.0, 19.0, 0.0], ["village", 44.0, 16.0, 2.4], ["wreck", 74.0, 12.0, 4.2]]
	for q in plan:
		var ang: float = a + q[3]
		var p := Vector3(cos(ang) * q[1], 0, sin(ang) * q[1])
		p.y = maxf(_natural(p.x, p.z), 2.2 if q[0] == "wreck" else 5.0)
		places.append({"kind": q[0], "pos": p, "radius": q[2]})

func _choose_spawns() -> void:
	for i in Rules.ACTORS:
		var d := Vector2.from_angle(TAU * i / Rules.ACTORS)
		var p := Vector3.ZERO
		for r in range(76, 30, -3):
			p = Vector3(d.x * r, 0, d.y * r)
			p.y = height(p.x, p.z)
			if p.y > 2.0:
				break
		spawns.append(p)

func _add(kind: String, x: float, z: float, yaw: float, s := 1.0, sink := 0.12) -> void:
	props.append({"kind": kind, "xf": Transform3D(Basis(Vector3.UP, yaw), Vector3(x, height(x, z) - sink, z)), "scale": s})

func _furnish_practice(rng: RandomNumberGenerator) -> void:
	spawns.append(Vector3(0, height(0, 46), 46))
	for i in range(1, Rules.ACTORS):
		var t: Vector2 = Practice.TARGETS[i]
		spawns.append(Vector3(t.x, height(t.x, t.y), t.y))
	_add("lighthouse", -46, -22, 0.6)
	for i in 6:
		_add("barrels", -5.0 + i * 2.0, Practice.BARRELS_Z, PI * (i % 2))
	_add("gate", 0, Practice.GATE_Z, 0.0, 1.0, 0.02)
	for q in [[-9.5, Practice.BARRELS_Z], [9.5, Practice.BARRELS_Z], [-9.5, Practice.GATE_Z + 0.5], [9.0, Practice.GATE_Z - 1.0]]:
		_add("rock", q[0], q[1], rng.randf() * TAU, 1.3)
	for q in [Vector2(-13, -6), Vector2(-15, -2), Vector2(-12, -10)]:
		_add("pine", q.x, q.y, rng.randf() * TAU)
	_add("boat", -16, 8, 0.7)
	_add("hut", 24, 4, 0.0, 1.0, 0.05)
	for q in [Vector2(18, -13), Vector2(27, -14), Vector2(30, -20)]:
		_add("bush", q.x, q.y, rng.randf() * TAU, 1.2)
	var want := {"palm": 34, "pine": 40, "rock": 14, "bush": 50}
	for kind in want:
		for i in want[kind]:
			var x := rng.randf_range(-88, 88)
			var z := rng.randf_range(-88, 88)
			var y := height(x, z)
			var beach := y < 4.8
			if y < 1.0 or beach != (kind == "palm") or (absf(x) < 34 and z > -62 and z < 52) or _taken(x, z, 3.2):
				continue
			_add(kind, x, z, rng.randf() * TAU, rng.randf_range(0.85, 1.2))

func _furnish(rng: RandomNumberGenerator) -> void:
	for p in places:
		var c: Vector3 = p.pos
		var out := atan2(c.x, c.z)
		match p.kind:
			"lighthouse":
				_add("lighthouse", c.x, c.z, rng.randf() * TAU)
			"wreck":
				_add("shipwreck", c.x, c.z, out + 0.7, 1.0, 0.5)
				var q: Vector3 = c + Vector3(sin(out + 1.6), 0, cos(out + 1.6)) * 12.0
				_add("barrels", q.x, q.z, 0.5)
			"village":
				var n := 4 if p.radius > 17 else 3
				var turn := rng.randf() * TAU
				for i in n:
					var a := turn + TAU * i / n
					var q: Vector3 = c + Vector3(sin(a), 0, cos(a)) * (p.radius * 0.62)
					_add("hut", q.x, q.z, a, 1.0, 0.05)
				_add("barrels", c.x + 1.5, c.z, rng.randf() * TAU)
				_add("boat", c.x - 3.0, c.z + 1.0, rng.randf() * TAU)
	scatter(rng, {"palm": 46, "pine": 60, "rock": 26, "cliff": 9, "boat": 5, "bush": 90, "barrels": 6})

func scatter(rng: RandomNumberGenerator, want: Dictionary) -> void:
	var tries := 0
	for kind in want:
		var left: int = want[kind]
		if plan:
			tries = 5000 # a share for every kind
		while left > 0 and tries < 6000:
			tries += 1
			var x := rng.randf_range(-88, 88)
			var z := rng.randf_range(-88, 88)
			var y := height(x, z)
			var fits := false
			match kind:
				"palm": fits = y > 0.9 and y < 5.5
				"pine": fits = y > 5.0 and _noise.get_noise_2d(x * 2.2, z * 2.2) > -0.08
				"boat": fits = y > 0.6 and y < 3.0
				"cliff": fits = y > 5.0 and normal(x, z).y < 0.9
				_: fits = y > 1.0
			if not fits or (normal(x, z).y < 0.8 and kind != "cliff") or _taken(x, z, 1.2 if kind == "bush" else 3.2):
				continue
			_add(kind, x, z, rng.randf() * TAU, rng.randf_range(0.85, 1.2))
			left -= 1

func _taken(x: float, z: float, gap: float) -> bool:
	var p := Vector2(x, z)
	if plan:
		for dx in [-gap, gap]:
			for dz in [-gap, gap]:
				if plan.covered.has(Plan.cell(x + dx * 0.5, z + dz * 0.5)):
					return true
	for q in places:
		if p.distance_to(Vector2(q.pos.x, q.pos.z)) < q.radius + 1.0:
			return true
	for s in spawns:
		if p.distance_to(Vector2(s.x, s.z)) < 4.5:
			return true
	for q in props:
		if p.distance_to(Vector2(q.xf.origin.x, q.xf.origin.z)) < gap:
			return true
	return false
