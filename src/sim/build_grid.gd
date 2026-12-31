class_name BuildGrid
extends RefCounted
## Where parts snap to and which ones stand.

var sim: MatchSim
var pieces := {}            # key -> Piece, oldest first
var _next := 1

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
func target(a: Actor, kind: int, stack := true) -> Dictionary:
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
		remove(pieces.values()[0])

func add(t: Dictionary, id: int) -> Piece:
	var p := Piece.new()
	p.id = id
	p.build(t)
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
