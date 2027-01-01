class_name BuildGrid
extends RefCounted
## Where parts snap to and which ones stand. What has lost every connection to the ground falls.

const FEET := 0.5            # that far below the feet there must be something to stand on
const DEEP := 2.0            # parts snap to half storeys and may start above the ground where it falls away
const FALL_EVERY := 4       # ticks from one part to the next when a building comes down

var sim: MatchSim
var pieces := {}            # key -> Piece, oldest first
var _next := 1
var _falling := false
var _lost := []

func _init(s: MatchSim) -> void:
	sim = s

## Key of a slot. Coordinates and heights are small, so they pack into one integer.
static func _key(kind: int, x: int, z: int, base: float) -> int:
	return kind | (x + 512) << 2 | (z + 512) << 12 | (roundi(base * 2) + 512) << 22

func _under(a: Actor) -> Piece:
	var p := a.global_position
	var h := sim.ray(p + Vector3.UP * 0.6, p + Vector3.DOWN, Rules.L_PIECE, a)
	return h.collider as Piece if h else null

## The slot a part of this kind would go to, or {} if there is none. Also used for the preview.
## stack: a wall that already stands gets another one on top; not while a key is merely held.
## Nothing can be built in mid-air: the builder has to stand or swim and the part has to touch the ground, scenery or another part.
func target(a: Actor, kind: int, stack := true) -> Dictionary:
	var feet := a.global_position
	if not a.in_water and sim.ray(feet + Vector3.UP * 0.6, feet + Vector3.DOWN * FEET, Rules.L_WORLD | Rules.L_PIECE, a).is_empty():
		return {}
	var t := _aim(a, kind, stack)
	return t if t and _supported(t) else {}

func _supported(t: Dictionary) -> bool:
	if _on_ground(t.kind, t.xf):
		return true
	var b := _box(t.kind, t.xf)
	for p in pieces.values():
		if p.fall < 0 and p.box.intersects(b):
			return true
	return false

## Whether a part stands on or in the ground or scenery. Its shape reaches down a little further, to where the ground may be.
func _on_ground(kind: int, xf: Transform3D) -> bool:
	# the ground itself: also counts where a slope has swallowed the part
	for x in [-2.0, 0.0, 2.0]:
		for z in ([0.0] if kind == Rules.Kind.WALL else [-2.0, 0.0, 2.0]):
			var p := xf * Vector3(x, (1.5 - z * 0.75) if kind == Rules.Kind.RAMP else 0.0, z)
			if sim.island.height(p.x, p.z) > p.y - DEEP:
				return true
	# scenery
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	var at := Transform3D.IDENTITY
	match kind:
		Rules.Kind.WALL:
			b.size = Vector3(4.2, 3.0 + DEEP, 0.5)
			at.origin.y = (3.0 - DEEP) / 2
		Rules.Kind.DECK:
			b.size = Vector3(4.2, 0.1 + DEEP, 4.2)
			at.origin.y = (0.1 - DEEP) / 2
		Rules.Kind.RAMP:
			b.size = Vector3(4.2, 0.2 + DEEP, 5.1)
			at = Transform3D(Basis(Vector3.RIGHT, atan2(3.0, 4.0)), Vector3(0, 1.45 - DEEP / 2, 0))
	q.shape = b
	q.transform = xf * at
	q.collision_mask = Rules.L_WORLD
	return not sim.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## Two parts hold each other when these boxes meet.
static func _box(kind: int, xf: Transform3D) -> AABB:
	var b := AABB(Vector3(-2, 0, -2), Vector3(4, 3, 4))
	if kind == Rules.Kind.WALL:
		b = AABB(Vector3(-2, 0, -0.1), Vector3(4, 3, 0.2))
	elif kind == Rules.Kind.DECK:
		b = AABB(Vector3(-2, -0.1, -2), Vector3(4, 0.2, 4))
	return (xf * b).grow(0.08)

func _touching(p: Piece) -> Array:
	return pieces.values().filter(func(o: Piece) -> bool: return o != p and o.fall < 0 and o.box.intersects(p.box))

## Everything that hangs together with these parts comes down if none of it reaches the ground any more, nearest first.
func _check(parts: Array) -> void:
	var known := {}
	for start: Piece in parts:
		if known.has(start) or start.fall >= 0 or pieces.get(start.key) != start:
			continue
		var group := {start: 0}
		var line: Array = [start]
		var holds := false
		var i := 0
		while i < line.size():
			var p: Piece = line[i]
			i += 1
			if _on_ground(p.kind, p.transform):
				holds = true
				break
			for o in _touching(p):
				if not group.has(o):
					group[o] = group[p] + 1
					line.append(o)
		for p in group:
			known[p] = true
			if not holds:
				p.fall = sim.tick + 6 + group[p] * FALL_EVERY
				_falling = true

## ---- for bots: what somebody up there stands on ----
## Everything that hangs together with a part, and which of it holds it up.
func whole(start: Piece) -> Array:
	var group := {start: true}
	var line: Array = [start]
	while line and group.size() < 120:
		for o in _touching(line.pop_back()):
			if not group.has(o):
				group[o] = true
				line.append(o)
	return group.keys()

func feet(parts: Array) -> Array:
	return parts.filter(func(p: Piece) -> bool: return _on_ground(p.kind, p.transform))

## Where one can step from a part to the next: both ends of a ramp, the sides of a floor.
static func _ends(p: Piece) -> Array[Vector3]:
	if p.kind == Rules.Kind.RAMP:
		return [p.transform * Vector3(0, 0, 2), p.transform * Vector3(0, 3, -2)]
	return [p.transform * Vector3(0, 0, 2), p.transform * Vector3(0, 0, -2), p.transform * Vector3(2, 0, 0), p.transform * Vector3(-2, 0, 0)]

## The way on foot over built parts from the ground (or the sea) to this one; empty if there is none.
func way_up(to: Piece) -> PackedVector3Array:
	var from := {to: null}   # part -> [the one after it, where one steps over]
	var line: Array = [to]
	var i := 0
	while i < line.size() and i < 120:
		var p: Piece = line[i]
		i += 1
		if p.kind == Rules.Kind.RAMP:
			var low := _ends(p)[0]
			if low.y < maxf(sim.island.height(low.x, low.z), sim.tide) + 1.3 or sim.ray(low + Vector3.UP * 0.8, low + Vector3.DOWN * 1.2, Rules.L_WORLD):
				var out := PackedVector3Array([low])
				var q := p
				while from[q] != null:
					out.append(from[q][1])
					q = from[q][0]
				out.append(q.transform * Vector3(0, 1.5 if q.kind == Rules.Kind.RAMP else 0.0, 0))
				return out
		for o: Piece in _touching(p):
			if from.has(o) or o.kind == Rules.Kind.WALL:
				continue
			for a in _ends(p):
				for b in _ends(o):
					if not from.has(o) and a.distance_squared_to(b) < 1.5:
						from[o] = [p, a]
						line.append(o)
	return PackedVector3Array()

## Scenery is gone: what stood on it may have lost its hold.
func lost_ground(at: Vector3) -> void:
	_lost.append([sim.tick + 2, at]) # the physics world knows a tick later

func step() -> void:
	while _lost and _lost[0][0] <= sim.tick:
		var at: Vector3 = _lost.pop_front()[1]
		_check(pieces.values().filter(func(p: Piece) -> bool: return p.position.distance_to(at) < 14.0))
	if not _falling:
		return
	_falling = false
	for p: Piece in pieces.values():
		if p.fall >= 0:
			if p.fall <= sim.tick:
				remove(p)
			else:
				_falling = true

func _aim(a: Actor, kind: int, stack: bool) -> Dictionary:
	var f := a.forward()
	var d := Vector2i(int(signf(f.x)), 0) if absf(f.x) > absf(f.z) else Vector2i(0, int(signf(f.z)))
	var p := a.global_position
	var c := Vector2i(floori(p.x / Rules.CELL), floori(p.z / Rules.CELL))
	var q := snappedf(p.y, 1.5)
	var under := _under(a)
	var on_ramp := under != null and under.kind == Rules.Kind.RAMP
	if under != null and under.kind == Rules.Kind.DECK:
		q = under.base
	match kind:
		Rules.Kind.WALL:
			var mid := Vector2((c.x + 0.5) * Rules.CELL, (c.y + 0.5) * Rules.CELL)
			if 2.0 - (Vector2(p.x, p.z) - mid).dot(Vector2(d)) < 0.8:
				c += d
			var e := c * 2 + d # edge between two cells
			for tier in (3 if stack else 1):
				var b := q + tier * Rules.STOREY
				var k := _key(kind, e.x, e.y, b)
				if not pieces.has(k):
					var pos := Vector3((c.x + 0.5) * Rules.CELL + d.x * 2.0, b, (c.y + 0.5) * Rules.CELL + d.y * 2.0)
					return {"kind": kind, "key": k, "cell": c, "base": b, "dir": d, "xf": Transform3D(Basis(Vector3.UP, PI / 2 if d.x != 0 else 0.0), pos)}
			return {}
		Rules.Kind.RAMP:
			if on_ramp and under.dir == d:
				return _slot(kind, under.cell + d, under.base + Rules.STOREY, d)
			return _slot(kind, c + d, q, d)
	if on_ramp:
		return _slot(kind, under.cell + d, under.base + (Rules.STOREY if under.dir == d else 0.0), d)
	if a.pitch > 0.45:
		return _slot(kind, c, q + Rules.STOREY, d)
	return _slot(kind, c + d, q, d)

func _slot(kind: int, c: Vector2i, b: float, d: Vector2i) -> Dictionary:
	var k := _key(kind, c.x, c.y, b)
	if pieces.has(k):
		return {}
	return {"kind": kind, "key": k, "cell": c, "base": b, "dir": d, "xf": Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), Vector3((c.x + 0.5) * Rules.CELL, b, (c.y + 0.5) * Rules.CELL))}

func place(t: Dictionary, by: Actor) -> void:
	var p := add(t, _next)
	_next += 1
	sim.event.emit({"type": "built", "piece": p.id, "kind": p.kind, "xf": p.transform, "actor": by.id if by else -1, "slot": t})
	if pieces.size() > Rules.MAX_PIECES:
		remove(_least())

## The oldest part that nothing else depends on, so that the limit does not bring down a building.
func _least() -> Piece:
	for p: Piece in pieces.values():
		if _touching(p).size() < 2 and p.id != _next - 1:
			return p
	return pieces.values()[0]

func add(t: Dictionary, id: int) -> Piece:
	var p := Piece.new()
	p.id = id
	p.build(t)
	p.box = _box(p.kind, p.transform)
	sim.add_child(p)
	pieces[p.key] = p
	return p

func hurt(p: Piece, d: float) -> void:
	if p.hp <= 0:
		return
	p.hp -= d
	if p.hp <= 0:
		remove(p)
	else:
		sim.event.emit({"type": "piece_hurt", "piece": p.id, "hp": p.hp / Rules.PIECE_HP})

func remove(p: Piece) -> void:
	if pieces.get(p.key) == p:
		pieces.erase(p.key)
		sim.event.emit({"type": "broken", "piece": p.id})
		p.queue_free()
		_check(_touching(p))
