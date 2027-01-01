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
var _high: Actor              # somebody on top of something built, whom it goes after
var _high_until := 0.0
var _high_next := 0.0       # when it looks for the next one
var _stuck_at := Vector3.INF
var _walked := 0.0          # how long it has tried to get away from there
var _walked_from := Vector3.ZERO
var _fails := 0             # times it got stuck at the same place
var _aside := Vector3.ZERO
var _aside_until := 0.0
var _climb := PackedVector3Array() # the way up there over built parts
var _step := 0
var _break: Piece           # the part it wants to destroy
var _sap := Vector3.INF     # it has put a bomb there and stays away
var _route := PackedVector3Array()
var _route_goal := Vector3.INF
var _route_until := 0.0
var _leg := 0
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
	_high = null
	_break = null
	_sap = Vector3.INF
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
	while _step > 0 and _step < _climb.size() and Vector2(_climb[_step].x - p.x, _climb[_step].z - p.z).length() < 0.9:
		_step += 1
	if _step > 0 and (_step >= _climb.size() or p.y < _climb[_step - 1].y - 3.5): # up there, or fallen off
		_let_go()
		_t_goal = 0.0
	var to := _way(p) - p
	to.y = 0
	if target and visible and not me.held:
		_seen += dt
		to = _fight(dt, c, to, danger or _step > 0)
	elif _tear_down(dt, c, p):
		to = Vector3.ZERO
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
	# hopping on the spot is not getting anywhere either
	_walked = _walked + dt if walks and not (target and visible) else 0.0
	if _walked == 0.0 or Vector2(p.x - _walked_from.x, p.z - _walked_from.z).length() > 1.2:
		_walked = 0.0
		_walked_from = p
	elif _walked > 1.6:
		_walked = 0.0
		_give_way()
	c.yaw = _yaw
	c.pitch = _pitch
	var local := Basis(Vector3.UP, -_yaw) * (to.normalized() if walks else Vector3.ZERO)
	c.move = Vector2(local.x, -local.z)
	if to.length() > 6.0 and not (target and visible):
		c.buttons |= Command.RUN
	c.build = _build
	_build = Rules.Kind.NONE

## Where to go next: straight to the goal on the island, along the paths on maps with walls and storeys.
func _way(p: Vector3) -> Vector3:
	if sim.time < _aside_until:
		_route_until = 0.0
		return _aside
	if _climb and _step > 0:
		return _climb[mini(_step, _climb.size() - 1)]
	var plan := sim.island.plan
	if plan == null:
		return goal
	if goal.distance_squared_to(_route_goal) > 2.0 or sim.time > _route_until:
		_route = plan.route(p, goal)
		_route_goal = goal
		_route_until = sim.time + 4.0
		_leg = 0
	while _leg < _route.size():
		var q := _route[_leg]
		if absf(q.y - p.y) > 2.0 or Vector2(q.x - p.x, q.z - p.z).length() > (1.5 if _leg == 0 else 0.9):
			return q
		_leg += 1
	return goal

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
		_give_way()

func _give_way() -> void:
	_stuck = 0.0
	if me.global_position.distance_to(_stuck_at) > 3.0:
		_stuck_at = me.global_position
		_fails = 0
	_fails += 1
	if _wall_ahead():
		return
	_strafe = -_strafe
	_t_goal = 0.0
	_route_until = 0.0
	if _fails > 1:
		_step_aside()
	if me.timber >= 30 and sim.rng.randf() < (0.6 if sim.island.plan == null or _fails > 3 else 0.0):
		_build = Rules.Kind.RAMP

## The straight way does not work here: a few metres to where there is room, then on from there.
func _step_aside() -> void:
	var p := me.global_position
	var best := 0.0
	var first := sim.rng.randf() * TAU
	for i in 10:
		var d := Vector3.FORWARD.rotated(Vector3.UP, first + i * TAU / 10.0)
		var hit := sim.ray(p + Vector3.UP * 0.9, p + Vector3.UP * 0.9 + d * 7.0, Rules.L_WORLD | Rules.L_PIECE)
		var free: float = (hit.position.distance_to(p + Vector3.UP * 0.9) if hit else 7.0) * sim.rng.randf_range(0.6, 1.0)
		if free > best:
			best = free
			_aside = p + d * free
	_aside_until = sim.time + 0.5 + minf(_fails, 5) * 0.3

func _decide(c: Command) -> void:
	var p := me.global_position
	if target and (not target.alive or p.distance_to(target.global_position) > 60):
		target = null
	var best := 26.0 + _skill * 10.0 + maxf(sim.stage, sim.time / 45.0 if sim.dry else 0.0) * 4.0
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
	if _go_after(p):
		return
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
	if sim.dry and sim.time > 60.0 and sim.rng.randf() < 0.6: # no sea brings them together
		var others := sim.actors.filter(func(a: Actor) -> bool: return a != me and a.in_match())
		if others:
			var a: Actor = others[sim.rng.randi() % others.size()]
			goal = a.global_position if a.alive else a.egg.global_position
			_t_goal = 9.0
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
		worth = worth or b.global_position.distance_to(_sap) < 4.0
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

## ---- somebody who has built high up ----
## Waiting on top of a ramp is no way out: it climbs after them or brings down what they stand on.
func _go_after(p: Vector3) -> bool:
	if me.held or me.laying > 0 or p.y < sim.tide - 1.0 and _step == 0 and not me.in_water:
		return false
	if _high and (not _high.alive or sim.time > _high_until or _high.global_position.y < p.y + 1.0 and _step == 0):
		_let_go()
	if _high == null:
		if sim.time < _high_next:
			return false
		_high_next = sim.time + sim.rng.randf_range(1.0, 2.0)
		_choose_high(p)
		if _high == null:
			return false
	if _sap != Vector3.INF:
		if not sim.bombs.any(func(b: Bomb) -> bool: return b.by == me.id):
			_sap = Vector3.INF
			_plan_attack(p)
		else: # away from the bomb
			goal = p + ((p - _sap) * Vector3(1, 0, 1)).normalized() * 8.0
			return true
	if _climb:
		if _step == 0:
			goal = _climb[0]
			if Vector2(p.x - goal.x, p.z - goal.z).length() < 1.3 and absf(p.y - goal.y) < 2.5:
				_step = 1
		return true
	if not is_instance_valid(_break) or _break.hp <= 0 or _break.is_queued_for_deletion():
		_plan_attack(p)
	if is_instance_valid(_break):
		goal = _break.global_position
	return _high != null

func _let_go() -> void:
	_high = null
	_climb.clear()
	_step = 0
	_break = null
	_sap = Vector3.INF

func _choose_high(p: Vector3) -> void:
	var best := 55.0
	var after := 0
	for b in sim.actors:
		after += int(b.bot != null and b.alive and b.bot._high != null)
	if after >= 4:
		return
	for a in sim.actors:
		if a == me or not a.alive or a.global_position.y < p.y + 2.5:
			continue
		var q := a.global_position
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < best and q.y > maxf(sim.island.height(q.x, q.z), sim.tide) + 3.5 and sim.grid._under(a):
			best = d
			_high = a
	if _high and sim.rng.randf() > 0.35 + _skill * 0.4:
		_high = null
	if _high:
		_high_until = sim.time + 30.0
		_plan_attack(p)

## Up after them if there is a way, or at the parts that hold everything.
func _plan_attack(p: Vector3) -> void:
	_climb.clear()
	_step = 0
	_break = null
	var on := sim.grid._under(_high)
	if on == null:
		_high = null
		return
	var parts := sim.grid.whole(on)
	var way := sim.grid.way_up(on)
	var mine := sim.grid._under(me)
	var feet := [] if mine in parts else sim.grid.feet(parts).filter(func(f: Piece) -> bool: return f.position.y + 2.5 > sim.tide)
	if way and (feet.is_empty() or feet.size() > 8 or sim.rng.randf() < 0.5):
		_climb = way
		return
	var best := 1e9
	for f: Piece in feet:
		var d := f.global_position.distance_to(p)
		if d < best:
			best = d
			_break = f
	if _break == null:
		_high = null

## Stands still and breaks the part, if it is in reach. True while it does.
func _tear_down(dt: float, c: Command, p: Vector3) -> bool:
	if not is_instance_valid(_break) or _break.hp <= 0 or me.held:
		return false
	var mid := _break.global_position + Vector3(0, 1.3, 0)
	if _break.kind == Rules.Kind.DECK:
		mid.y -= 1.3
	var d := mid - me.eye()
	var flat := Vector2(d.x, d.z).length()
	if flat > 16.0 or sim.time < _places:
		return false
	var hit := sim.ray(me.eye(), me.eye() + d * 1.1, Rules.L_WORLD | Rules.L_PIECE)
	if hit and not hit.collider is Piece:
		return false
	# a bomb does it at once
	if flat < 4.0 and me.ammo[Rules.Weapon.BOMB] > 0 and me.tiers[Rules.Weapon.BOMB] > 0 and _sap == Vector3.INF:
		_places = sim.time + 0.8
		_sap = p
		c.weapon = Rules.Weapon.BOMB
		return true
	var near: float = hit.position.distance_to(me.eye()) if hit else d.length()
	var w := Rules.Weapon.HOOK
	for i: int in [Rules.Weapon.RATTLER, Rules.Weapon.HORN]:
		if me.tiers[i] > 0 and w == Rules.Weapon.HOOK and near > 2.6:
			w = i as Rules.Weapon
	if w == Rules.Weapon.HOOK and near > 2.6:
		return false
	if me.weapon != w:
		c.weapon = w
	_yaw = lerp_angle(_yaw, atan2(-d.x, -d.z), minf(1.0, 8.0 * dt))
	_pitch = lerpf(_pitch, atan2(d.y, flat), minf(1.0, 8.0 * dt))
	if me.weapon == w and (-Rules.look_basis(_yaw, _pitch).z).angle_to(d) < 0.25:
		c.buttons |= Command.FIRE
	return true

## Something built bars the way: that goes first.
func _wall_ahead() -> bool:
	var to := _way(me.global_position) - me.global_position
	to.y = 0.0
	for h: float in [0.9, 0.3, 1.6]:
		var from := me.global_position + Vector3.UP * h
		var hit := sim.ray(from, from + to.normalized() * 2.5, Rules.L_PIECE)
		if hit:
			_break = hit.collider as Piece
			return true
	return false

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
