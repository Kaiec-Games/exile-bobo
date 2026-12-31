class_name Rewind
extends RefCounted
## Where everybody was during the last ticks. A shot from another device is judged by what its player saw.

const KEEP := 40
const FAR := 6.0             # moved further than this: hatched elsewhere, not walked

var now := 0
var _then := {}              # tick -> PackedVector3Array

func keep(tick: int, actors: Array[Actor]) -> void:
	now = tick
	var p := PackedVector3Array()
	for a in actors:
		p.append(a.global_position)
	_then[tick] = p
	_then.erase(tick - KEEP)

## The first other fighter on this line, standing where the shooter saw them. Like MatchSim.ray, plus "feet": the height
## they stood at. Worked out here, because the physics engine moves bodies only with its next step.
func ray(shooter: Actor, actors: Array[Actor], from: Vector3, to: Vector3) -> Dictionary:
	var seen := clampf(shooter.cmd.seen, now - KEEP + 2, now)
	var a: PackedVector3Array = _then.get(floori(seen), PackedVector3Array())
	var b: PackedVector3Array = _then.get(ceili(seen), PackedVector3Array())
	var best := {}
	if a.is_empty() or b.is_empty():
		return best
	for o in actors:
		if o == shooter or not o.alive:
			continue
		var p := a[o.id].lerp(b[o.id], seen - floorf(seen))
		if p.distance_to(o.global_position) > FAR:
			p = o.global_position
		var hit := _capsule(from - p, to - p, o.height(), 0.42 * o.size)
		if hit and (best.is_empty() or from.distance_to(p + hit[0]) < from.distance_to(best.position)):
			best = {"collider": o, "position": p + hit[0], "normal": hit[1], "feet": p.y}
	return best

## Upright, standing on the origin.
static func _capsule(from: Vector3, to: Vector3, height: float, radius: float) -> PackedVector3Array:
	var best := PackedVector3Array()
	var middle := Vector3(0, height * 0.5, 0)
	# the engine's cylinder lies along z
	var side := Geometry3D.segment_intersects_cylinder(_lie(from - middle), _lie(to - middle), height - 2.0 * radius, radius)
	if side:
		best = PackedVector3Array([_lie(side[0]) + middle, _lie(side[1])])
	for y in [radius, height - radius]:
		var c := Vector3(0, y, 0)
		var end := Geometry3D.segment_intersects_sphere(from, to, c, radius)
		if end and (best.is_empty() or from.distance_squared_to(end[0]) < from.distance_squared_to(best[0])):
			best = end
	return best

static func _lie(v: Vector3) -> Vector3:
	return Vector3(v.x, v.z, v.y)
