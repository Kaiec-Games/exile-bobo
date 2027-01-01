class_name Plan
extends RefCounted
## A map laid out on the building grid, as data: ground, walls, floors, stairs, and the paths through them for bots.
## Each map extends it: outline() says what the ground looks like, build() puts things on it.
## Cells are CELL wide, the cell (0, 0) lies between 0 and CELL. Storeys are STOREY high, as what players build.

const C := Rules.CELL
const S := Rules.STOREY
const E := Vector2i(1, 0)
const W := Vector2i(-1, 0)
const SOUTH := Vector2i(0, 1)
const NORTH := Vector2i(0, -1)
const SIDES: Array[Vector2i] = [E, SOUTH, W, NORTH]
const LIFT := 0.06           # floors on the ground lie that much above it, so nothing flickers

var island: Island
var rng: RandomNumberGenerator
var timber := 100            # what everybody starts with
var loot := 24               # crates besides those at the places
var covered := {}            # cell -> true: something is built here, no plants
var paved := {}              # cell -> true: trodden ground
var lines: Array = []        # [from, to] of the walls on the ground, for the small map
var roofs: Array[Vector2i] = []
var spots: Array[Vector3] = [] # where one can stand and get to
var paths := AStar3D.new()
var _shut := {}              # edge between two cells -> [[from, to], ...] heights that are walled up
var _floors := {}            # cell -> [height, ...]
var _stairs: Array = []      # [cell, direction, height]
var _blocked := {}           # cell -> [[from, to], ...]
var _nodes := {}             # cell -> [[height, id], ...]
var _flooded := -1e9

## ---- what a map says ----
func outline() -> void: pass                             # places and random choices, before the ground is made
func ground(_x: float, _z: float) -> float: return 0.0
func build() -> void: pass

## ---- places on the grid ----
static func middle(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * C

static func cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / C), floori(z / C))

func _place(kind: String, x: float, z: float, radius: float) -> void:
	island.places.append({"kind": kind, "pos": Vector3(x, 0, z), "radius": radius})

func _spawn(x: float, z: float) -> void:
	island.spawns.append(Vector3(x, island.height(x, z), z))

func put(kind: String, at: Vector3, yaw := 0.0, tint := Color.WHITE) -> void:
	var p := {"kind": kind, "xf": Transform3D(Basis(Vector3.UP, yaw), at), "scale": 1.0}
	if tint != Color.WHITE:
		p.tint = tint
	island.props.append(p)

## ---- parts ----
static func _edge(c: Vector2i, side: Vector2i) -> Vector2i:
	return c * 2 + side

func shut(c: Vector2i, side: Vector2i, from: float, to: float) -> void:
	_shut.get_or_add(_edge(c, side), []).append([from, to])

## A part that stands between two cells. open: one can walk through it.
func wall(kind: String, c: Vector2i, side: Vector2i, y: float, high := S, open := false, tint := Color.WHITE) -> void:
	var m := middle(c) + Vector2(side) * C * 0.5
	put(kind, Vector3(m.x, y, m.y), atan2(-side.x, -side.y), tint)
	if not open:
		shut(c, side, y, y + high)
	var along := Vector2(-side.y, side.x) * C * 0.5
	if y < island.height(m.x, m.y) + 1.0:
		lines.append([m - along, m + along])

func deck(c: Vector2i, y: float, kind := "floor", tint := Color.WHITE) -> void:
	var m := middle(c)
	put(kind, Vector3(m.x, y, m.y), 0.0, tint)
	_floors.get_or_add(c, []).append(y)
	covered[c] = true
	if y > island.height(m.x, m.y) + 1.0 and c not in roofs:
		roofs.append(c)

## Up by one storey across this cell, in this direction.
func stairs(c: Vector2i, dir: Vector2i, y: float, kind := "stairs") -> void:
	var m := middle(c)
	put(kind, Vector3(m.x, y, m.y), atan2(-dir.x, -dir.y))
	_stairs.append([c, dir, y])
	_blocked.get_or_add(c, []).append([y - 0.5, y + 2.4])
	covered[c] = true
	for side in [Vector2i(dir.y, dir.x), Vector2i(-dir.y, -dir.x)]: # only from its ends
		shut(c, side, y, y + S - 0.3)

## Something solid that fills whole cells.
func block(kind: String, from: Vector2i, size: Vector2i, y: float, high: float, yaw := 0.0) -> void:
	var m := (Vector2(from) + Vector2(size) * 0.5) * C
	put(kind, Vector3(m.x, y, m.y), yaw)
	for i in size.x:
		for j in size.y:
			var c := from + Vector2i(i, j)
			covered[c] = true
			_blocked.get_or_add(c, []).append([y - 1.0, y + high])

func post(kind: String, corner: Vector2i, y: float, tint := Color.WHITE) -> void:
	put(kind, Vector3(corner.x * C, y, corner.y * C), 0.0, tint)

## ---- houses ----
## Storeys above each other with stairs inside up to the roof, at least 3 x 3 cells.
## style: "house" or "stone". gaps: {[cell, side, storey]: true} walls that another building or a bridge joins.
## The stairs take turns in the cells (0, 1) and (1, 1), so every floor stays in one piece.
func house(at: Vector2i, size: Vector2i, y: float, storeys: int, style := "house", tint := Color.WHITE, gaps := {}) -> void:
	for s in storeys + 1:
		var base := y + s * S
		for i in size.x:
			for j in size.y:
				var c := at + Vector2i(i, j)
				if s == 0:
					deck(c, base + LIFT, "ground_floor")
					paved[c] = true
				elif Vector2i(i, j) != Vector2i((s - 1) % 2, 1):
					deck(c, base)
				for side in SIDES:
					var n := Vector2i(i, j) + side
					if n.x >= 0 and n.y >= 0 and n.x < size.x and n.y < size.y:
						continue
					_outer(c, side, Vector2i(i, j), size, s, base, s == storeys, style, tint, gaps.has([c, side, s]))
		if s < storeys:
			stairs(at + Vector2i(s % 2, 1), SOUTH if s % 2 == 0 else NORTH, base)
			for k: Vector2i in [Vector2i.ZERO, Vector2i(size.x, 0), Vector2i(0, size.y), size]:
				post(style + "_post", at + k, base, tint)

func _outer(c: Vector2i, side: Vector2i, k: Vector2i, size: Vector2i, s: int, base: float, roof: bool, style: String, tint: Color, gap: bool) -> void:
	if roof:
		if not gap:
			wall(style + "_parapet", c, side, base, 1.0, false, tint)
		return
	var door := gap
	if s == 0:
		# west: beside the stairs, the other sides: in the middle
		door = door or (k.y == 0 if side == W else (k.y == size.y / 2 if side == E else k.x == size.x / 2))
	if door:
		wall(style + "_door", c, side, base, S, true, tint)
	else:
		wall(style + ("_window" if s > 0 and rng.randf() < 0.65 or s == 0 and rng.randf() < 0.3 else "_wall"), c, side, base, S, false, tint)

## A raised stand in the open, on posts, with stairs on two sides. size in cells.
func stand(at: Vector2i, size: Vector2i, y: float, style := "house") -> void:
	for i in size.x:
		for j in size.y:
			deck(at + Vector2i(i, j), y + S)
	for i in size.x + 1:
		for j in size.y + 1:
			if i in [0, size.x] or j in [0, size.y]:
				post(style + "_post", at + Vector2i(i, j), y)
	stairs(at + Vector2i(-1, 0), E, y)
	stairs(at + Vector2i(size.x, size.y - 1), W, y)
	for i in size.x:
		for q: Array in [[Vector2i(i, 0), NORTH], [Vector2i(i, size.y - 1), SOUTH]]:
			if (i + int(q[1] == SOUTH)) % 2 == 0:
				wall(style + "_parapet", at + q[0], q[1], y + S, 1.0)

## ---- the paths ----
func height(c: Vector2i) -> float:
	var m := middle(c)
	return island.height(m.x, m.y)

func _free(list: Array, y: float) -> bool:
	for r: Array in list:
		if r[0] < y + 1.4 and r[1] > y + 0.6:
			return false
	return true

func open(c: Vector2i, side: Vector2i, y: float) -> bool:
	return _free(_shut.get(_edge(c, side), []), y)

func _node(c: Vector2i, y: float) -> int:
	var id := paths.get_point_count()
	var m := middle(c)
	paths.add_point(id, Vector3(m.x, y, m.y))
	_nodes.get_or_add(c, []).append([y, id])
	return id

func _slope_ok(c: Vector2i, side: Vector2i) -> bool:
	var a := middle(c)
	var last := island.height(a.x, a.y)
	for k in range(1, 5):
		var p := a + Vector2(side) * k
		var h := island.height(p.x, p.y)
		if absf(h - last) > 1.15:
			return false
		last = h
	return true

func connect_all() -> void:
	var n := int(Island.HALF / C)
	for i in range(-n + 1, n - 1):
		for j in range(-n + 1, n - 1):
			var c := Vector2i(i, j)
			var y := height(c)
			var floors: Array = _floors.get(c, [])
			if y > 0.6 and _free(_blocked.get(c, []), y) and not floors.any(func(f: float) -> bool: return absf(f - y) < 1.9):
				_node(c, y)
			for f: float in floors:
				if _free(_blocked.get(c, []), f):
					_node(c, f)
	for c: Vector2i in _nodes:
		for side in SIDES:
			for a: Array in _nodes[c]:
				var drop := -1
				var low := -1e9
				var even := false
				for b: Array in _nodes.get(c + side, []):
					var dy: float = b[0] - a[0]
					if absf(dy) < 2.6 and (absf(dy) < 0.4 or _slope_ok(c, side)):
						even = true
						if open(c, side, maxf(a[0], b[0])):
							paths.connect_points(a[1], b[1])
					elif dy < 0 and dy > -6.5 and b[0] > low:
						low = b[0]
						drop = b[1]
				# nothing in the way: one can jump down, but not back
				if not even and drop >= 0 and a[0] > height(c) + 1.0 and open(c, side, a[0]):
					paths.connect_points(a[1], drop, false)
	for q: Array in _stairs:
		var m := middle(q[0])
		var id := paths.get_point_count()
		paths.add_point(id, Vector3(m.x, q[2] + S * 0.5, m.y))
		for end: Array in [[q[0] - q[1], q[2]], [q[0] + q[1], q[2] + S]]:
			for b: Array in _nodes.get(end[0], []):
				if absf(b[0] - end[1]) < 0.8:
					paths.connect_points(id, b[1])
	_find_spots()

func _find_spots() -> void:
	var start := at(island.spawns[0])
	var seen := {start: true}
	var line := [start]
	while line:
		for q in paths.get_point_connections(line.pop_back()):
			if not seen.has(q):
				seen[q] = true
				line.append(q)
	for c: Vector2i in _nodes:
		for b: Array in _nodes[c]:
			if seen.has(b[1]) and b[0] > 1.2:
				var m := middle(c)
				spots.append(Vector3(m.x, b[0], m.y))
				island.top = maxf(island.top, b[0])

## The path point one stands on.
func at(p: Vector3) -> int:
	var best := -1
	var far := 2.2
	for b: Array in _nodes.get(cell(p.x, p.z), []):
		if absf(b[0] - p.y) < far and not paths.is_point_disabled(b[1]):
			far = absf(b[0] - p.y)
			best = b[1]
	return best if best >= 0 else paths.get_closest_point(p)

func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := at(from)
	var b := at(to)
	return paths.get_point_path(a, b, true) if a >= 0 and b >= 0 else PackedVector3Array()

## What the sea has taken is no path any more.
func flood(tide: float) -> void:
	if tide < _flooded + 1.0:
		return
	_flooded = tide
	for id in paths.get_point_count():
		if paths.get_point_position(id).y < tide - 0.5:
			paths.set_point_disabled(id)

## ---- ground ----
## Land up to y that runs out into the sea between the radii, with a beach.
func _land(x: float, z: float, y: float, inner: float, outer: float) -> float:
	return _coast(Vector2(x, z).length() + island.wobble(x, z) * 5.0, y, inner, outer)

static func _coast(r: float, y: float, inner: float, outer: float) -> float:
	var beach := lerpf(outer, inner, 0.4)
	return lerpf(-6.0, 2.4, smoothstep(outer, beach, r)) + (y - 2.4) * smoothstep(beach + 1.0, inner, r)

## Trodden ground with patches of grass left in it.
func _pave(c: Vector2i, grass := 0.3) -> void:
	paved[c] = island.wobble(c.x * 31.0, c.y * 31.0 + 500.0) > grass * 2.0 - 1.0 + 0.25

static func square(x: float, z: float) -> float:
	return maxf(absf(x), absf(z))
