extends Plan
## A castle on a hill: gates, corner towers joined by two storeys of galleries, a yard and a keep.

const Y := 9.0
const R := 9                 # cells from the middle to the outer wall

func outline() -> void:
	_place("keep", 0, 0, 11.0)
	for q: Vector2 in [Vector2(-30, -30), Vector2(30, -30), Vector2(30, 30), Vector2(-30, 30)]:
		_place("tower", q.x, q.y, 7.0)
	loot = 26

func ground(x: float, z: float) -> float:
	var hill := lerpf(4.5, Y, smoothstep(58.0, 41.0, square(x, z)))
	hill += island.wobble(x * 2.0, z * 2.0) * 2.5 * smoothstep(46.0, 60.0, square(x, z))
	return minf(hill, _land(x, z, 9.0, 74.0, 100.0))

func build() -> void:
	# towers: 3 x 3 in the corners, and where the galleries reach them
	var gaps := {}
	for s in 3:
		for m in [-R, R - 1]:
			for q: Array in [[Vector2i(-R + 2, m), E], [Vector2i(R - 3, m), W], [Vector2i(m, -R + 2), SOUTH], [Vector2i(m, R - 3), NORTH]]:
				gaps[[q[0], q[1], s]] = true
	for c: Vector2i in [Vector2i(-R, -R), Vector2i(R - 3, -R), Vector2i(R - 3, R - 3), Vector2i(-R, R - 3)]:
		house(c, Vector2i(3, 3), Y, 3, "stone", Color.WHITE, gaps)
	house(Vector2i(-2, -2), Vector2i(4, 4), Y, 4, "stone", Color(1.0, 0.93, 0.84))
	for side in SIDES:
		_curtain(side)
	for i in range(-R, R):
		for j in range(-R, R):
			_pave(Vector2i(i, j))
	for side in SIDES: # the way up to the gates
		for n in range(R, R + 5):
			for k in [-1, 0]:
				paved[(side * n if side.x + side.y > 0 else side * (n + 1)) + (Vector2i(0, k) if side.x else Vector2i(k, 0))] = true
	for q: Vector2i in [Vector2i(-5, -5), Vector2i(4, -5), Vector2i(4, 4), Vector2i(-5, 4)]:
		var m := middle(q)
		island._add(["barrels", "boat", "pine", "palm"][rng.randi() % 4], m.x, m.y, rng.randf() * TAU)
		island._add("barrels", m.x + 3.5, m.y - 2.0, rng.randf() * TAU)
	block("cargo", Vector2i(-6, -1), Vector2i(1, 2), Y, 3.0)
	block("cargo", Vector2i(5, -1), Vector2i(1, 2), Y, 3.0)
	for i in Rules.ACTORS:
		var d := Vector2.from_angle(TAU * i / Rules.ACTORS + 0.2) * 66.0
		_spawn(d.x, d.y)
	var was := covered.duplicate()
	for i in range(-R, R):
		for j in range(-R, R):
			covered[Vector2i(i, j)] = true
	island.scatter(rng, {"palm": 50, "pine": 70, "rock": 24, "cliff": 5, "boat": 4, "barrels": 8, "bush": 80})
	covered = was

## One side between two towers: outside walled, inside open, with stairs along it and a double gate.
func _curtain(side: Vector2i) -> void:
	var along := Vector2i(side.y, side.x).abs()
	var row := side * (R - 1) if side.x + side.y > 0 else side * R
	for k in range(-R + 3, R - 3):
		var c := row + along * k
		var gate := k in [-1, 0]
		for s in 2:
			var y := Y + s * S
			wall("stone_door" if gate and s == 0 else ("stone_window" if s == 1 or k % 3 == 0 else "stone_wall"), c, side, y, S, gate and s == 0)
			if k != [2, 4][s] - R + 3:
				deck(c, y + S)
			if k % 2 == 0:
				post("stone_post", c + Vector2i(int(side.x < 0), int(side.y < 0)) if side.x + side.y < 0 else c, y)
		deck(c, Y + LIFT, "ground_floor")
		wall("stone_parapet", c, side, Y + 2 * S, 1.0)
	stairs(row + along * (-R + 5), along, Y)
	stairs(row + along * (-R + 7), along, Y + S)
