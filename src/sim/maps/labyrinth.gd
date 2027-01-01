extends Plan
## Walls too high to jump, different every time, without dead ends, around an arena. The ground rises towards the middle.

const N := 13                # fields per side, each two cells wide
const ARENA := 5             # first field of the arena, which is three wide
const HIGH := 4.5

var _open := {}              # field * 2 + side -> true

func outline() -> void:
	timber = 60
	_place("arena", 0, 0, 11.0)
	for k in 4:
		var d := Vector2.from_angle(PI / 4 + k * PI / 2) * 42.0
		_place("corner", d.x, d.y, 9.0)

func ground(x: float, z: float) -> float:
	return minf(7.0 + 4.5 * smoothstep(50.0, 13.0, square(x, z)), _land(x, z, 12.0, 76.0, 101.0))

static func _arena(f: Vector2i) -> bool:
	return f.x >= ARENA and f.x < ARENA + 3 and f.y >= ARENA and f.y < ARENA + 3

static func _in(f: Vector2i) -> bool:
	return f.x >= 0 and f.y >= 0 and f.x < N and f.y < N and not _arena(f)

func _ways(f: Vector2i) -> int:
	return SIDES.filter(func(s: Vector2i) -> bool: return _open.has(f * 2 + s)).size()

func _carve() -> void:
	var start := Vector2i(rng.randi() % 4, rng.randi() % 4)
	var seen := {start: true}
	var line := [start]
	while line:
		var f: Vector2i = line[-1]
		var to := SIDES.filter(func(s: Vector2i) -> bool: return _in(f + s) and not seen.has(f + s))
		if to.is_empty():
			line.pop_back()
			continue
		var s: Vector2i = to[rng.randi() % to.size()]
		_open[f * 2 + s] = true
		seen[f + s] = true
		line.append(f + s)
	# no dead ends, and some more ways round
	for i in N:
		for j in N:
			var f := Vector2i(i, j)
			if _in(f) and (_ways(f) < 2 or rng.randf() < 0.12):
				var to := SIDES.filter(func(s: Vector2i) -> bool: return _in(f + s) and not _open.has(f * 2 + s))
				if to:
					_open[f * 2 + to[rng.randi() % to.size()]] = true
	for s in SIDES:
		var mid := Vector2i(6, 6)
		_open[(mid + s) * 2 + s] = true      # into the arena
		_open[(mid + s * 6) * 2 + s] = true  # out to the beach
	for f: Vector2i in [Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5), Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6), Vector2i(5, 7), Vector2i(6, 7), Vector2i(7, 7)]:
		for s in SIDES:
			if _arena(f + s):
				_open[f * 2 + s] = true

func build() -> void:
	_carve()
	var posts := {}
	for i in range(-1, N):
		for j in range(-1, N):
			var f := Vector2i(i, j)
			for s: Vector2i in [E, SOUTH]:
				var k := Vector2i(j, i)[int(s == SOUTH)]
				if k < 0 or _open.has(f * 2 + s):
					continue
				# the corner this wall starts at, in fields, and the one where it ends
				var a := f + (Vector2i(1, 0) if s == E else Vector2i(0, 1))
				var b := f + Vector2i.ONE
				posts[a] = true
				posts[b] = true
				var p := Vector2(a * 8 - Vector2i(52, 52))
				var q := Vector2(b * 8 - Vector2i(52, 52))
				var m := (p + q) * 0.5
				put("maze_wall", Vector3(m.x, island.height(m.x, m.y), m.y), PI / 2 if s == E else 0.0)
				lines.append([p, q])
				var c := Vector2i(-13, -13) + f * 2 + Vector2i.ONE # the cell of this field next to the wall
				for e: Vector2i in [c, c - (Vector2i(0, 1) if s == E else Vector2i(1, 0))]:
					shut(e, s, island.height(m.x, m.y) - 1.5, island.height(m.x, m.y) + HIGH)
	for c: Vector2i in posts:
		var p := Vector2(c * 8 - Vector2i(52, 52))
		put("maze_post", Vector3(p.x, island.height(p.x, p.y), p.y))
	for i in range(-13, 13):
		for j in range(-13, 13):
			_pave(Vector2i(i, j), 0.0 if square(i + 0.5, j + 0.5) < 3.0 else 0.3)
	var y := island.height(0, 0)
	stand(Vector2i(-1, -1), Vector2i(2, 2), y, "stone")
	for d: Vector2i in [Vector2i(-3, -3), Vector2i(2, -3), Vector2i(-3, 2), Vector2i(2, 2)]:
		wall("stone_parapet", d, E if d.x < 0 else W, height(d), 1.0)
	for k: Vector2i in [Vector2i(0, 0), Vector2i(6, 0), Vector2i(12, 0), Vector2i(12, 6), Vector2i(12, 12), Vector2i(6, 12), Vector2i(0, 12), Vector2i(0, 6)]:
		var m := Vector2(k * 8) - Vector2(48, 48)
		_spawn(m.x, m.y)
	for i in range(-13, 13): # only bushes in the corridors, trees around
		for j in range(-13, 13):
			covered[Vector2i(i, j)] = true
	island.scatter(rng, {"pine": 60, "palm": 50, "rock": 12, "boat": 4, "barrels": 8, "bush": 30})
	for i in range(-13, 13):
		for j in range(-13, 13):
			covered.erase(Vector2i(i, j))
			if rng.randf() < 0.05 and square(i + 0.5, j + 0.5) > 3.0:
				var m := middle(Vector2i(i, j))
				island._add(["barrels", "bush", "bush"][rng.randi() % 3], m.x + rng.randf_range(-0.8, 0.8), m.y + rng.randf_range(-0.8, 0.8), rng.randf() * TAU)
