class_name Bot
extends RefCounted
## Fills in an actor's Command like a player would: loot, fight, stay above the water.

var me: Actor
var sim: MatchSim
var target: Actor
var goal := Vector3.ZERO
var visible := false
var _skill := 0.5
var _t_think := 0.0
var _t_goal := 0.0
var _t_build := 0.0
var _strafe := 1.0
var _seen := 0.0
var _err := Vector3.ZERO
var _stuck := 0.0
var _last := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _build := Rules.Kind.NONE

func _init(a: Actor, facing: float) -> void:
	me = a
	_yaw = facing
	sim = a.sim
	_skill = sim.rng.randf_range(0.25, 0.8) + [-0.2, 0.0, 0.2][sim.bot_level]
	_t_think = sim.rng.randf() * 0.2 # spreads the bots' expensive ticks

func on_hurt(by: Actor) -> void:
	if target == null or sim.rng.randf() < 0.5:
		if target != by:
			_seen = 0.0
		target = by
	if _t_build <= 0 and sim.rng.randf() < 0.25 + _skill * 0.4:
		_yaw = _yaw_to(by.global_position)
		_build = Rules.Kind.WALL
		_t_build = 1.6

func _yaw_to(p: Vector3) -> float:
	var d := p - me.global_position
	return atan2(-d.x, -d.z)

func _sees(a: Actor) -> bool:
	return sim.ray(me.eye(), a.global_position + Vector3(0, 1.1, 0), Rules.L_WORLD | Rules.L_PIECE).is_empty()

func think(dt: float) -> void:
	var c := me.cmd
	c.buttons = 0
	c.weapon = -1
	_t_think -= dt
	_t_goal -= dt
	_t_build -= dt
	if _t_think <= 0:
		_t_think = 0.18
		_decide(c)
	var p := me.global_position
	var danger := p.y < sim.tide + 2.2
	var to := goal - p
	to.y = 0
	if target and visible:
		_seen += dt
		to = _fight(dt, c, to, danger)
	else:
		_seen = 0.0
		_pitch = lerpf(_pitch, 0.0, 4.0 * dt)
		if to.length() > 0.5:
			_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), minf(1.0, 7.0 * dt))
	if danger and sim.island.top < sim.tide + 4.0 and not me.in_water:
		# nothing left to climb: build upwards
		to = Vector3(-sin(_yaw), 0, -cos(_yaw)) * 2.0
		if _t_build <= 0:
			_t_build = 0.32
			me.timber = maxi(me.timber, 20)
			if sim.grid.target(me, Rules.Kind.RAMP):
				_build = Rules.Kind.RAMP
			else:
				_yaw += PI / 2
	elif me.in_water:
		c.buttons |= Command.JUMP
		if _t_build <= 0:
			_t_build = 0.9
			me.timber = maxi(me.timber, 10)
			_build = Rules.Kind.RAMP
	var walks := to.length() > 0.8
	if walks and p.distance_to(_last) < 0.04:
		_unstick(dt, c)
	else:
		_stuck = maxf(0.0, _stuck - dt)
	_last = p
	c.yaw = _yaw
	c.pitch = _pitch
	var local := Basis(Vector3.UP, -_yaw) * (to.normalized() if walks else Vector3.ZERO)
	c.move = Vector2(local.x, -local.z)
	c.build = _build
	_build = Rules.Kind.NONE

func _fight(dt: float, c: Command, to: Vector3, danger: bool) -> Vector3:
	var aim := target.global_position + Vector3(0, 1.0, 0) + _err * maxf(0.45, 2.0 - _seen * (0.25 + _skill * 0.6))
	var d := aim - me.eye()
	_yaw = lerp_angle(_yaw, atan2(-d.x, -d.z), minf(1.0, (5.0 + _skill * 7.0) * dt))
	_pitch = lerpf(_pitch, atan2(d.y, Vector2(d.x, d.z).length()), minf(1.0, 10.0 * dt))
	if _seen > 1.0 - _skill * 0.5 and fmod(_seen, 1.9) < 1.15 and (-Rules.look_basis(_yaw, _pitch).z).angle_to(d) < 0.12:
		c.buttons |= Command.FIRE
	if danger:
		return to
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var dist := d.length()
	return fwd.cross(Vector3.UP) * _strafe + fwd * (1.0 if dist > 22 else (-0.7 if dist < 7 else 0.0))

func _unstick(dt: float, c: Command) -> void:
	_stuck += dt
	if _stuck > 0.25:
		c.buttons |= Command.JUMP
	if _stuck > 1.1:
		_stuck = 0.0
		_strafe = -_strafe
		_t_goal = 0.0
		if me.timber >= 30 and sim.rng.randf() < 0.6:
			_build = Rules.Kind.RAMP

func _decide(c: Command) -> void:
	var p := me.global_position
	if target and (not target.alive or p.distance_to(target.global_position) > 60):
		target = null
	var best := 26.0 + _skill * 10.0 + sim.stage * 4.0
	var pick: Actor = null
	for a in sim.actors:
		if a != me and a.alive:
			var d := p.distance_to(a.global_position)
			if d < best and _sees(a):
				best = d
				pick = a
	if pick and pick != target and (target == null or not _sees(target) or sim.rng.randf() < 0.05):
		target = pick
		_seen = 0.0
	visible = target != null and _sees(target)
	if sim.rng.randf() < 0.12:
		_strafe = -_strafe
	if sim.rng.randf() < 0.3:
		_err = Vector3(sim.rng.randfn(0, 1), sim.rng.randfn(0, 0.6), sim.rng.randfn(0, 1)) * maxf(0.2, 1.2 - _skill)
	if visible:
		var dist := p.distance_to(target.global_position)
		c.weapon = 2 if dist < 13 and me.tiers[2] > 0 else (3 if dist > 34 and me.tiers[3] > 0 else 1)
	elif me.weapon > 0 and me.ammo[me.weapon] < Rules.WEAPONS[me.weapon].mag * 0.5:
		c.buttons |= Command.RELOAD
	if _t_goal > 0 and p.distance_to(goal) > 2.0:
		return
	_t_goal = sim.rng.randf_range(4, 9)
	if p.y < sim.tide + 3.5:
		goal = sim.higher_ground(p)
		_t_goal = 2.5
		return
	var crate: Variant = sim.nearest_crate(p, 45.0)
	goal = crate if crate != null and sim.rng.randf() < 0.8 else sim.dry_point()
