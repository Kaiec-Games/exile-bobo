extends Plan
## Nine small islands in a square, joined by footbridges. The middle one is the highest.

const Y := 7.5
const APART := 13            # cells from one island to the next

func outline() -> void:
	_place("lighthouse", 2, 2, 7.0)
	for i in range(-1, 2):
		for j in range(-1, 2):
			if i or j:
				var m := middle(Vector2i(i, j) * APART)
				_place("islet", m.x, m.y, 9.0)
	loot = 20

func ground(x: float, z: float) -> float:
	var h := -5.0
	for i in range(-1, 2):
		for j in range(-1, 2):
			var d := Vector2(x, z).distance_to(middle(Vector2i(i, j) * APART))
			if d < 30.0:
				h = maxf(h, lerpf(-5.0, Y, smoothstep(27.0, 14.0, d + island.wobble(x * 2.0, z * 2.0) * (2.0 if d > 15.0 else 0.0))))
				if i == 0 and j == 0:
					h += 6.0 * smoothstep(14.0, 4.0, d)
	return h

func build() -> void:
	for i in range(-1, 2):
		for j in range(-1, 2):
			for side: Vector2i in [E, SOUTH]:
				var k := Vector2i(i, j)
				if maxi(k.x + side.x, k.y + side.y) > 1:
					continue
				for n in range(3, APART - 2):
					deck(k * APART + side * n, Y + LIFT, "bridge")
					if side == E:
						island.props[-1].xf = island.props[-1].xf.rotated_local(Vector3.UP, PI / 2)
	island._add("lighthouse", 2, 2, rng.randf() * TAU)
	var what := ["house", "house", "stand", "hut", "hut", "grove", "cargo", "rocks"]
	for i in range(what.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var keep: String = what[i]
		what[i] = what[k]
		what[k] = keep
	# in a ring, so that those who start far apart are far apart
	for ring: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0)]:
		var c := ring * APART
		var m := middle(c)
		var out := Vector2(ring).normalized() * 11.0
		_spawn(m.x + out.x, m.y + out.y)
		match what.pop_back():
			"house":
				house(c - Vector2i.ONE, Vector2i(3, 3), Y, 2 + rng.randi() % 2, "house", [Color.WHITE, Color(1.0, 0.8, 0.72), Color(0.76, 0.93, 0.92)][rng.randi() % 3])
			"stand":
				stand(c - Vector2i(1, 1), Vector2i(2, 2), Y)
			"hut":
				island._add("hut", m.x, m.y, rng.randi() % 4 * PI / 2, 1.0, 0.05)
			"cargo":
				block("cargo", c + Vector2i(-1, -1), Vector2i(1, 2), Y, 3.0)
				block("cargo", c + Vector2i(0, 1), Vector2i(2, 1), Y, 3.0, PI / 2)
			"rocks":
				for q in 3:
					var d := Vector2.from_angle(q * 2.1 + 0.4) * 5.0
					island._add("cliff", m.x + d.x, m.y + d.y, rng.randf() * TAU)
			_:
				for q in 5:
					var d := Vector2.from_angle(q * 1.26 + 0.3) * 5.5
					island._add("pine", m.x + d.x, m.y + d.y, rng.randf() * TAU)
	island.scatter(rng, {"palm": 46, "pine": 26, "rock": 16, "boat": 4, "barrels": 12, "bush": 50})
