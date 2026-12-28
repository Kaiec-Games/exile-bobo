class_name Footwork
extends RefCounted
## Steps, landings and splashes, read off how the fighters move. The simulation does not need to report them.

const STRIDE := 2.3
const HEARING := 45.0

var _fx: Fx
var _sounds: Sounds
var _sim: MatchSim
var _way := PackedFloat32Array()
var _air := PackedFloat32Array()    # falling speed while in the air, 0 on the ground
var _wet := PackedByteArray()

func _init(sim: MatchSim, fx: Fx, sounds: Sounds) -> void:
	_sim = sim
	_fx = fx
	_sounds = sounds
	_way.resize(sim.actors.size())
	_air.resize(sim.actors.size())
	_wet.resize(sim.actors.size())

## Once per tick.
func step(dt: float, ear: Vector3) -> void:
	for a in _sim.actors:
		if not a.alive or a.position.distance_squared_to(ear) > HEARING * HEARING:
			continue
		var i := a.id
		if a.in_water != (_wet[i] == 1):
			_wet[i] = int(a.in_water)
			if a.in_water:
				var top := Vector3(a.position.x, _sim.tide, a.position.z)
				_fx.splash(top)
				_sounds.splash(top)
		if a.is_on_floor():
			if _air[i] < -5.0 and not a.in_water:
				_fx.dust(a.position, clampf(-_air[i] / 12.0, 0.5, 1.5))
				_sounds.step(a.position, _surface(a))
			_air[i] = 0.0
			_way[i] += Vector2(a.velocity.x, a.velocity.z).length() * dt
			if _way[i] > STRIDE:
				_way[i] = 0.0
				_sounds.step(a.position, "water" if a.in_water else _surface(a))
		else:
			_air[i] = a.velocity.y

func _surface(a: Actor) -> String:
	var p := a.position
	var ground := _sim.island.height(p.x, p.z)
	if p.y > ground + 0.5:
		return "wood"
	if _sim.island.normal(p.x, p.z).y < 0.8:
		return "rock"
	return "sand" if ground < 2.4 else "grass"
