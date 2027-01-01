extends Plan
## Small, flat and open, with a lot of timber: made for building against each other.

const Y := 10.5

func outline() -> void:
	timber = Rules.MAX_TIMBER
	loot = 22
	_place("stand", 0, 0, 8.0)

func ground(x: float, z: float) -> float:
	return _land(x, z, Y, 43.0, 76.0)

func build() -> void:
	stand(Vector2i(-1, -1), Vector2i(2, 2), Y)
	# four rooms without a roof
	for q: Vector2i in [Vector2i(-7, -7), Vector2i(4, -7), Vector2i(4, 4), Vector2i(-7, 4)]:
		for i in 3:
			for j in 3:
				var k := Vector2i(i, j)
				deck(q + k, Y + LIFT, "ground_floor")
				for side in SIDES:
					var n := k + side
					if n.x < 0 or n.y < 0 or n.x > 2 or n.y > 2:
						var open_ := 1 in [k.x, k.y] and (k.x == 1 if side.x == 0 else k.y == 1)
						wall("house_door" if open_ else ["house_wall", "house_window"][rng.randi() % 2], q + k, side, Y, S, open_)
		for k: Vector2i in [Vector2i.ZERO, Vector2i(3, 0), Vector2i(0, 3), Vector2i(3, 3)]:
			post("house_post", q + k, Y)
	for q: Array in [[Vector2i(-1, -6), NORTH], [Vector2i(0, -6), NORTH], [Vector2i(-1, 5), SOUTH], [Vector2i(0, 5), SOUTH], [Vector2i(-6, -1), W], [Vector2i(-6, 0), W], [Vector2i(5, -1), E], [Vector2i(5, 0), E]]:
		wall("stone_parapet", q[0], q[1], Y, 1.0)
	for i in Rules.ACTORS:
		var d := Vector2.from_angle(TAU * i / Rules.ACTORS) * 38.0
		_spawn(d.x, d.y)
	for i in range(-10, 10):
		for j in range(-10, 10):
			if Vector2(i + 0.5, j + 0.5).length() < 9.5:
				_pave(Vector2i(i, j), 0.2)
	var was := covered.duplicate()
	for c: Vector2i in paved:
		covered[c] = true
	island.scatter(rng, {"palm": 44, "pine": 12, "rock": 8, "boat": 3, "barrels": 12, "bush": 30})
	covered = was
	for i in 8:
		var d := Vector2.from_angle(TAU * (i + 0.5) / 8) * 30.0
		island._add("barrels", d.x, d.y, rng.randf() * TAU)
