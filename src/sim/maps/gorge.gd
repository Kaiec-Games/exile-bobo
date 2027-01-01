extends Plan
## Two ends and three ways between them, parted by high ridges with gaps. The middle one lies lowest and floods first;
## a footbridge joins the ridges above it.

const RIDGE := 18.0          # distance of the ridges from the middle
const TOP := 16.5
const GAPS := [-22.0, 18.0]

func outline() -> void:
	_place("middle", 0, 0, 8.0)
	for x in [-58.0, 58.0]:
		for z in [-22.0, 22.0]:
			_place("camp", x, z, 8.0)
	for z in [-36.0, 36.0]:
		_place("lane", 0, z, 7.0)

func ground(x: float, z: float) -> float:
	var ends := smoothstep(40.0, 52.0, absf(x))
	var low := lerpf(6.0, 9.0, smoothstep(7.0, 13.0, absf(z)))
	var lanes := 12.0 if z < -RIDGE else 9.0
	var h := lerpf(lanes if absf(z) > RIDGE else low, 9.0, ends)
	# ridges, steep at the sides and sloping at their ends
	var d := absf(absf(z) - RIDGE) + island.wobble(x * 3.0, z * 3.0) * 0.8
	var ridge := smoothstep(4.6, 2.6, d) * smoothstep(50.0, 36.0, absf(x))
	for g: float in GAPS:
		ridge *= smoothstep(3.5, 6.0, absf(x - g * signf(z)))
	h = lerpf(h, TOP, ridge)
	var r := Vector2(x * 0.82, z * 1.25).length() + island.wobble(x, z) * 5.0
	return minf(h, _coast(r, 17.0, 64.0, 92.0))

func build() -> void:
	for j in range(-4, 4):
		deck(Vector2i(-1, j), TOP + LIFT, "bridge")
	for q: Array in [[Vector2i(-17, -8), 2], [Vector2i(-17, 4), 3], [Vector2i(14, -8), 3], [Vector2i(14, 4), 2]]:
		house(q[0], Vector2i(3, 3), height(q[0] + Vector2i.ONE), q[1], "house", [Color.WHITE, Color(1.0, 0.8, 0.72), Color(0.76, 0.93, 0.92), Color(1.0, 0.9, 0.66)][rng.randi() % 4])
	for x in [-9, -3, 2, 7]:
		for z in [-9, 8]:
			if rng.randf() < 0.7:
				var c := Vector2i(x, z + rng.randi() % 2)
				var turned := rng.randf() < 0.5
				var size := Vector2i(2, 1) if turned else Vector2i(1, 2)
				block("cargo", c, size, height(c) - 0.05, 3.0, PI / 2 if turned else 0.0)
	for x in [-7, 5]:
		wall("stone_parapet", Vector2i(x, -1), E, height(Vector2i(x, -1)), 1.0)
		wall("stone_parapet", Vector2i(x, 0), E, height(Vector2i(x, 0)), 1.0)
	for i in range(-18, 18):
		for j in [-10, -9, -1, 0, 8, 9]:
			_pave(Vector2i(i, j), 0.35)
	for side in [-1.0, 1.0]:
		for z: float in [-36.0, -10.0, 10.0, 36.0]:
			_spawn(side * 76.0 if absf(z) < 20 else side * 62.0, z * side)
	island.scatter(rng, {"pine": 60, "palm": 50, "rock": 26, "boat": 5, "barrels": 12, "bush": 70})
