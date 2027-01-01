extends Plan
## Streets and houses of up to five storeys with stairs, open roofs and footbridges between them.

const Y := 7.5
const LOTS := 5              # per side, each five cells: three for the house, two for the street
const TINTS := [Color(1, 1, 1), Color(1.0, 0.8, 0.72), Color(0.76, 0.93, 0.92), Color(1.0, 0.9, 0.66), Color(0.86, 0.84, 1.0)]

func outline() -> void:
	_place("tower", 0, 0, 12.0)
	_place("square", 0, 0, 7.0)
	loot = 30

func ground(x: float, z: float) -> float:
	return _land(x, z, Y, 71.0, 98.0)

static func _lot(i: int, j: int) -> Vector2i:
	return Vector2i(-11 + i * 5, -11 + j * 5)

func build() -> void:
	var high := {}           # lot -> storeys
	var free: Array[Vector2i] = []
	for i in LOTS:
		for j in LOTS:
			var k := Vector2i(i, j)
			if (i % 4 == 0 and j % 4 == 0) or (i + j) % 2 == 1 and rng.randf() < 0.55:
				free.append(k)
			else:
				high[k] = 1 + rng.randi() % 3 if i % 4 == 0 or j % 4 == 0 else 2 + rng.randi() % 3
	high[Vector2i(2, 2)] = 5
	free.erase(Vector2i(2, 2))
	# footbridges between neighbours, where the lower one ends or below
	var gaps := {}
	for k: Vector2i in high:
		for side: Vector2i in [E, SOUTH]:
			if not high.has(k + side) or rng.randf() < 0.35:
				continue
			var s: int = mini(high[k], high[k + side])
			if s < 2 and rng.randf() < 0.5:
				continue
			var from := _lot(k.x, k.y) + (Vector2i(2, 2) if side == E else Vector2i(1, 2))
			gaps[[from, side, s]] = true
			gaps[[from + side * 3, -side, s]] = true
			for n in [1, 2]:
				deck(from + side * n, Y + s * S, "bridge")
				if side == E:
					island.props[-1].xf = island.props[-1].xf.rotated_local(Vector3.UP, PI / 2)
	for k: Vector2i in high:
		house(_lot(k.x, k.y), Vector2i(3, 3), Y, high[k], "stone" if k == Vector2i(2, 2) else "house", Color.WHITE if k == Vector2i(2, 2) else TINTS[rng.randi() % TINTS.size()], gaps)
	for i in range(-13, 14):
		for j in range(-13, 14):
			paved[Vector2i(i, j)] = true
	for k in free:
		var c := middle(_lot(k.x, k.y) + Vector2i.ONE)
		_place("square", c.x, c.y, 6.0)
		for i in range(-1, 2):
			for j in range(-1, 2):
				paved.erase(_lot(k.x, k.y) + Vector2i(1 + i, 1 + j))
		match rng.randi() % 3:
			0:
				for q in 4:
					var d := Vector2.from_angle(q * PI / 2 + 0.7) * 4.0
					island._add("palm", c.x + d.x, c.y + d.y, rng.randf() * TAU)
				island._add("barrels", c.x, c.y, rng.randf() * TAU)
			1:
				block("cargo", _lot(k.x, k.y), Vector2i(1, 2), Y, 3.0)
				block("cargo", _lot(k.x, k.y) + Vector2i(1, 2), Vector2i(2, 1), Y, 3.0, PI / 2)
				island._add("barrels", c.x + 3.0, c.y - 3.0, 0.4)
			_:
				island._add("boat", c.x, c.y, rng.randf() * TAU)
				for q in 3:
					var d := Vector2.from_angle(q * 2.1) * 5.0
					island._add("pine", c.x + d.x, c.y + d.y, rng.randf() * TAU)
	for p in island.places:
		p.pos.y = island.height(p.pos.x, p.pos.z)
	for i in Rules.ACTORS:
		var d := Vector2.from_angle(TAU * i / Rules.ACTORS) * 64.0
		_spawn(d.x, d.y)
	# streets stay free
	var was := covered.duplicate()
	for c: Vector2i in paved:
		covered[c] = true
	island.scatter(rng, {"pine": 45, "palm": 60, "rock": 14, "boat": 5, "barrels": 8, "bush": 60})
	covered = was
	for i in 14:
		var c := Vector2i(rng.randi_range(-12, 12), rng.randi_range(-12, 12))
		if not covered.has(c) and paved.has(c):
			var m := middle(c)
			island._add("barrels", m.x + 1.0, m.y + 1.0, rng.randf() * TAU)
