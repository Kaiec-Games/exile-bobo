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
var knows := {}             # foreign eggs it has seen or heard being laid: owner id -> true
var _lay_after := 0.0       # match time from which it wants to lay
var _lay_margin := 0.0      # metres above the sea it would like to have there
var _thief := false         # carries foreign eggs away instead of kicking them
var _raids := 0.0           # how keen it is on foreign eggs
var _prey := -1             # the egg it is after
var _prey_until := 0.0
var _carry_until := 0.0
var _places := 0.0          # match time until which it tries to put down a bomb
var _rest_until := 0.0      # leaves its own egg alone until then

func _init(a: Actor, facing: float) -> void:
	me = a
	_yaw = facing
	sim = a.sim
	_skill = sim.rng.randf_range(0.25, 0.8) + [-0.2, 0.0, 0.2][sim.bot_level]
	_t_think = sim.rng.randf() * 0.2 # spreads the bots' expensive ticks
	_lay_after = sim.rng.randf_range(12.0, 65.0)
	_lay_margin = sim.rng.randf_range(5.0, 11.0)
	_thief = sim.rng.randf() < 0.4
	_raids = sim.rng.randf_range(0.2, 0.9)

func reborn() -> void:
	target = null
	visible = false
	_prey = -1
	_t_goal = 0.0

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
	if target and visible and not me.held:
		_seen += dt
		to = _fight(dt, c, to, danger)
	else:
		_seen = 0.0
		_pitch = lerpf(_pitch, 0.0, 4.0 * dt)
		if to.length() > 0.5:
			_yaw = lerp_angle(_yaw, atan2(-to.x, -to.z), minf(1.0, 7.0 * dt))
	if me.held:
		pass
	elif danger and sim.island.top < sim.tide + 4.0 and not me.in_water:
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
	if sim.time < _places and me.weapon == Rules.Weapon.BOMB and me._cool <= 0 and me.ammo[me.weapon] > 0:
		c.buttons |= Command.FIRE
		_places = 0.0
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
	if to.length() > 6.0 and not (target and visible):
		c.buttons |= Command.RUN
	c.build = _build
	_build = Rules.Kind.NONE

func _fight(dt: float, c: Command, to: Vector3, danger: bool) -> Vector3:
	var aim := target.global_position + Vector3(0, 1.0, 0) + _err * maxf(0.45, 2.0 - _seen * (0.25 + _skill * 0.6))
	var d := aim - me.eye()
	_yaw = lerp_angle(_yaw, atan2(-d.x, -d.z), minf(1.0, (5.0 + _skill * 7.0) * dt))
	_pitch = lerpf(_pitch, atan2(d.y, Vector2(d.x, d.z).length()), minf(1.0, 10.0 * dt))
	if me.weapon != Rules.Weapon.BOMB and _seen > 1.0 - _skill * 0.5 and fmod(_seen, 1.9) < 1.15 and (-Rules.look_basis(_yaw, _pitch).z).angle_to(d) < 0.12:
		c.buttons |= Command.FIRE
	if me.weapon == Rules.Weapon.GLASS:
		c.buttons |= Command.AIM
		return to if danger else Vector3.ZERO
	if danger:
		return to
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var dist := d.length()
	if me.weapon == Rules.Weapon.HOOK:
		return fwd * (1.0 if dist > 2.2 else 0.0) + fwd.cross(Vector3.UP) * _strafe * 0.5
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
		c.weapon = _choose(dist)
	elif me.weapon > 0 and me.ammo[me.weapon] < Rules.WEAPONS[me.weapon].mag * 0.5:
		c.buttons |= Command.RELOAD
	_watch_bombs(c, p)
	_plan_bomb(c, p)
	_look_for_eggs()
	if _egg_errand(c, p):
		return
	if _t_goal > 0 and p.distance_to(goal) > 2.0:
		return
	_t_goal = sim.rng.randf_range(4, 9)
	if p.y < sim.tide + 3.5:
		goal = sim.higher_ground(p)
		_t_goal = 2.5
		return
	if me.egg.state == Egg.State.FREE and not me.chick and sim.rng.randf() < 0.35:
		# stay around the own egg
		goal = me.egg.global_position + Vector3(sim.rng.randf_range(-9, 9), 0, sim.rng.randf_range(-9, 9))
		return
	var crate: Variant = sim.nearest_crate(p, 45.0)
	goal = crate if crate != null and sim.rng.randf() < 0.8 else sim.dry_point()

## Best weapon it has for this distance; without any it is the hook.
func _choose(dist: float) -> int:
	var order := [2, 1, 3] if dist < 13 else ([3, 1, 2] if dist > 34 else [1, 2, 3])
	for i in order:
		if me.tiers[i] > 0 and (me.ammo[i] > 0 or i != 3 or me.spare > 0):
			return i
	return 0

## Presses the trigger when somebody is close to one of its bombs and it stands far enough away itself.
func _watch_bombs(c: Command, p: Vector3) -> void:
	if me.tiers[Rules.Weapon.BOMB] == 0 or me.busy():
		return
	var worth := false
	for b in sim.bombs:
		if b.by != me.id:
			continue
		if b.global_position.distance_to(p) < Rules.BLAST + 0.5:
			return
		for a in sim.actors:
			worth = worth or (a != me and a.alive and a.global_position.distance_to(b.global_position) < 2.6)
	if not worth or sim.rng.randf() > 0.3 + _skill * 0.5:
		return
	if me.weapon == Rules.Weapon.BOMB:
		c.buttons |= Command.AIM
	else:
		c.weapon = Rules.Weapon.BOMB

## Leaves one behind: in front of somebody who comes close, sometimes simply on its way. Takes those of others if it sees them in time.
func _plan_bomb(c: Command, p: Vector3) -> void:
	if me.busy() or me.in_water:
		return
	var near := me.bomb_near()
	if near and near.by != me.id and sim.rng.randf() < 0.15 + _skill * 0.4:
		c.buttons |= Command.EGG
		return
	if sim.time < _places:
		c.weapon = Rules.Weapon.BOMB
		return
	if me.ammo[Rules.Weapon.BOMB] == 0:
		return
	var close := visible and p.distance_to(target.global_position) < 10.0
	if sim.rng.randf() > (0.1 if close else (0.0 if visible else 0.012)):
		return
	if me.egg.state == Egg.State.FREE and me.egg.global_position.distance_to(p) < Rules.BLAST + Rules.BOMB_PLACE:
		return
	if sim.bombs.any(func(b: Bomb): return b.by == me.id and b.global_position.distance_to(p) < 8.0):
		return
	_places = sim.time + 0.8
	c.weapon = Rules.Weapon.BOMB

func _look_for_eggs() -> void:
	for g in sim.eggs:
		if g.id == me.id or knows.has(g.id):
			continue
		if g.state == Egg.State.FREE and g.global_position.distance_to(me.global_position) < 18.0 and sim.ray(me.eye(), g.global_position, Rules.L_WORLD | Rules.L_PIECE).is_empty():
			knows[g.id] = true

## Everything to do with eggs. True if it has decided where to go.
func _egg_errand(c: Command, p: Vector3) -> bool:
	if me.laying > 0:
		return true
	var foe_near := visible and p.distance_to(target.global_position) < 16.0
	if me.held:
		_t_goal = 0.0
		if foe_near or sim.time > _carry_until or me.in_water:
			c.buttons |= Command.EGG
			_rest_until = sim.time + 5.0
			_prey = -1
			_prey_until = sim.time + 10.0
		elif me.held == me.egg:
			var up := _refuge(p)
			if p.y > sim.tide + 7.5 or p.distance_to(up) < 2.5:
				c.buttons |= Command.EGG
				_rest_until = sim.time + 12.0
			else:
				goal = up
		else:
			# out to the sea with it
			var out := Vector3(p.x, 0, p.z).normalized()
			goal = p + out * 12.0
			if sim.island.height(p.x + out.x * 1.6, p.z + out.z * 1.6) < sim.tide - 0.4:
				c.buttons |= Command.EGG
				# leave it to the sea instead of picking it up again and again
				_prey = -1
				_prey_until = sim.time + 12.0
		return true
	if visible or p.y < sim.tide + 1.0:
		return false
	# the same button would pick up an egg that lies here
	if sim.time > _lay_after and me.can_lay() and sim.egg_near(p, Rules.EGG_REACH) == null and me.bomb_near() == null and (p.y > sim.tide + _lay_margin or me.hp < 45 or sim.time > _lay_after + 35) and me.get_floor_normal().y > 0.97:
		c.buttons |= Command.EGG
		return true
	var own := me.egg
	if own.state == Egg.State.FREE and sim.time > _rest_until and _refuge(own.global_position).y > own.global_position.y + 1.2 and own.global_position.y < sim.tide + 4.2 and own.global_position.y > sim.tide + 0.2 and p.distance_to(own.global_position) < 40.0:
		return _fetch(c, own, 20.0)
	return _raid(c, p)

## Where an egg is safer: uphill, and from the top of a small hill towards the highest place of the island.
func _refuge(p: Vector3) -> Vector3:
	var up := sim.higher_ground(p)
	if up.y > p.y + 1.0:
		return up
	var peak: Vector3 = sim.island.places[0].pos
	var d := p - peak
	d.y = 0.0
	return p if d.length() < 9.0 or peak.y < p.y else peak + d.normalized() * 6.0

func _fetch(c: Command, g: Egg, time: float) -> bool:
	goal = g.global_position
	if sim.egg_near(me.global_position, Rules.EGG_REACH) == g:
		_carry_until = sim.time + time
		c.buttons |= Command.EGG
	return true

func _raid(c: Command, p: Vector3) -> bool:
	if _prey >= 0:
		var g := sim.eggs[_prey]
		if g.state != Egg.State.FREE or sim.time > _prey_until:
			_prey = -1
			_prey_until = sim.time + sim.rng.randf_range(5, 15) # something else for a while
			return false
		if _thief:
			return _fetch(c, g, 22.0)
		# run right through it, and after it
		goal = g.global_position + (g.global_position - p).normalized() * 2.5
		return true
	if sim.time < _prey_until or sim.rng.randf() > _raids * 0.25:
		return false
	var best := 38.0
	for id: int in knows:
		var g := sim.eggs[id]
		var d := g.global_position.distance_to(p)
		if g.state == Egg.State.FREE and d < best:
			best = d
			_prey = id
	_prey_until = sim.time + 16.0
	return false
