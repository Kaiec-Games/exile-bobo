class_name Replica
extends MatchSim
## A match that runs on another device, shown here. The same views read it as any other match.
##
## Others are drawn a few ticks in the past, between two states that have already arrived, so they move evenly.
## The own fighter does not wait: it obeys at once by the same rules as on the host. When a state arrives, it is
## compared with what was worked out here for the same command; if it differs, the newer commands are gone over again.

const CLOSE := 4.0             # ticks in the past, at best
const FAR := 16.0
const OWN := ["jump", "laying", "weapon", "reload", "fire", "trigger"] # events the own fighter causes here

var me: Actor
var corrections := 0
var _pending: Array[Dictionary] = [] # states whose events have not arrived yet
var _states: Array[Dictionary] = []  # oldest first
var _batches := []             # [clock, events] not shown yet
var _batch := 0                # events up to here have arrived
var _now := -1.0               # the moment shown, in ticks of the host
var _delay := CLOSE
var _fresh: Array[Command] = []
var _past := []                # [command, core after it]; the first one has been confirmed

func _init() -> void:
	guest = true

func start() -> void:
	pass # the first state starts it

func shown_at() -> float:
	return _now

func push(c: Command) -> void:
	_fresh.append(c)

func take_events(clock: int, batch: int, list: Array) -> void:
	_batch = batch
	_batches.append([clock, list])

func take_state(s: Dictionary) -> void:
	_pending.append(s)
	if _pending.size() > 60:
		_pending.pop_front()

## ---- what only the host may do ----
func tell(e: Dictionary) -> void:
	if not quiet and e.type in OWN:
		event.emit(e)

func damage(_a: Actor, _d: float, _by: Actor, _pure := false) -> void:
	pass

func fell(_a: Actor, _share: float) -> void:
	pass

func lay_egg(_a: Actor) -> void:
	pass

func place_bomb(_a: Actor, _from: Vector3) -> void:
	pass

func take_bomb(_b: Bomb, _a: Actor) -> void:
	pass

func trigger(_a: Actor) -> void:
	pass

## Sparks at once; what the shot did to somebody the host will tell.
func strike(by: Actor, hit: Dictionary, _w: Dictionary) -> void:
	var o: Object = hit.collider
	if not (o is Actor or o is Egg or o is Bomb):
		event.emit({"type": "impact", "at": hit.position, "normal": hit.normal, "what": "piece" if o is Piece else ("prop" if o.has_meta("prop") else "ground"), "by": by.id})

## ---- one tick ----
func _physics_process(dt: float) -> void:
	_accept()
	if _states.is_empty():
		_fresh.clear()
		return
	_advance()
	_show_others(dt)
	_show_events()
	_move_own(dt)
	for g in eggs: # an egg in someone's wings goes where they are drawn
		if g.state == Egg.State.CARRIED and actors[g.carrier].alive:
			g._carry(actors[g.carrier])

func _accept() -> void:
	var newest := {}
	while _pending and _pending[0].batch <= _batch:
		newest = _pending.pop_front()
		_states.append(newest)
	if newest.is_empty():
		return
	running = newest.running
	var mine: Dictionary = newest.actors[me.id]
	me.hp = newest.given[0]
	me.armor = newest.given[1]
	me.timber = newest.given[2]
	me.safe = newest.given[3]
	me.kills = mine.kills
	me.place = mine.place
	me.hatching = mine.hatching
	_compare(newest.ack, newest.core)

func _compare(ack: int, core: Array) -> void:
	while _past.size() > 1 and _past[0][0].tick < ack:
		_past.pop_front()
	if _past and _past[0][0].tick == ack and Actor.same_core(_past[0][1], core):
		return
	corrections += 1
	var was := me.global_position
	var last := me.last_pos
	me.set_core(core)
	quiet = true
	for p in _past:
		if p[0].tick > ack:
			me.cmd = p[0]
			if me.alive:
				me.step(1.0 / Rules.TICK)
			p[1] = me.core()
		elif p[0].tick == ack:
			p[1] = core
	quiet = false
	me.last_pos = last
	var off := was - me.global_position
	# small errors fade away unseen, big ones are real: hatched somewhere else
	me.drift = me.drift + off if off.length() < 3.0 else Vector3.ZERO

func _advance() -> void:
	var newest: float = _states[-1].clock
	if _now < 0 or absf(newest - _delay - _now) > 40.0:
		_now = maxf(newest - _delay, 0.0)
	else:
		if _now >= newest and running:
			_delay = minf(_delay + 0.5, FAR) # they arrive unevenly: stay further behind
		else:
			_delay = maxf(_delay - 0.003, CLOSE)
		_now = minf(_now + 1.0 + clampf((newest - _delay - _now) * 0.05, -0.4, 0.4), newest)
	while _states.size() > 1 and _states[1].clock <= _now:
		_states.pop_front()
	tick = int(_now)

func _show_others(_dt: float) -> void:
	var a := _states[0]
	var b: Dictionary = _states[1] if _states.size() > 1 else a
	var t := clampf((_now - a.clock) / maxf(b.clock - a.clock, 1.0), 0.0, 1.0)
	last_tide = tide
	tide = lerpf(a.tide, b.tide, t)
	time = lerpf(a.time, b.time, t)
	stage = a.stage
	rising = a.rising
	dry = a.dry
	phase_length = a.phase_length
	phase_left = lerpf(a.phase_left, b.phase_left, t) if a.phase_length == b.phase_length and a.rising == b.rising else a.phase_left
	for f in actors:
		if f == me:
			continue
		var p: Dictionary = a.actors[f.id]
		var q: Dictionary = b.actors[f.id]
		var jumped: bool = p.pos.distance_squared_to(q.pos) > 9.0
		var to: Vector3 = p.pos if jumped else p.pos.lerp(q.pos, t)
		f.last_pos = f.global_position if f.global_position.distance_squared_to(to) < 9.0 else to
		f.last_yaw = f.yaw
		f.last_pitch = f.pitch
		f.pose(to, p.flags & Wire.ALIVE != 0, p.flags & Wire.CHICK != 0, lerpf(p.low, q.low, t))
		f.velocity = p.vel
		f.yaw = lerp_angle(p.yaw, q.yaw, t)
		f.pitch = lerpf(p.pitch, q.pitch, t)
		f.aiming = p.flags & Wire.AIMING != 0
		f.running = p.flags & Wire.RUNNING != 0
		f.in_water = p.flags & Wire.WET != 0
		f.grounded = p.flags & Wire.GROUNDED != 0
		f.slope = island.normal(to.x, to.z) if to.y < island.height(to.x, to.z) + 0.4 else Vector3.UP
		f.laying = 1.0 if p.flags & Wire.LAYING != 0 else 0.0
		f.weapon = p.weapon
		f.tiers[p.weapon] = p.tier
		f.reloading = maxf(f.reloading - 1.0 / Rules.TICK, 0.01) if p.flags & Wire.RELOADING != 0 else 0.0
		f.hp = p.hp
		f.armor = p.armor
		f.hatching = p.hatching
		f.kills = p.kills
		f.place = p.place
		f.held = null
	for g in eggs:
		var p: Dictionary = a.eggs[g.id]
		var q: Dictionary = b.eggs[g.id]
		var was := g.intact()
		g.state = p.state
		g.carrier = p.carrier
		g.last_touch = p.touch
		g.hp = p.hp
		g.collision_layer = Rules.L_EGG if g.state == Egg.State.FREE else 0
		if g.state == Egg.State.CARRIED and g.carrier >= 0:
			if g.carrier != me.id:
				actors[g.carrier].held = g
			g.last_pos = g.global_position
		elif g.intact():
			var to: Vector3 = p.pos.lerp(q.pos, t) if q.state == Egg.State.FREE else p.pos
			g.last_pos = g.global_position if was and g.global_position.distance_squared_to(to) < 9.0 else to
			g.global_position = to
			g.velocity = (to - g.last_pos) * Rules.TICK

	_show_bombs(a.bombs, b.bombs, t)

func _show_bombs(now: Dictionary, next: Dictionary, t: float) -> void:
	for m in bombs.duplicate():
		if not now.has(m.id):
			_drop(m)
	for id: int in now:
		var to: Vector3 = now[id][1].lerp(next[id][1], t) if next.has(id) else now[id][1]
		var m: Bomb = null
		for o in bombs:
			if o.id == id:
				m = o
		if m == null:
			m = Bomb.new()
			m.sim = self
			m.id = id
			m.by = now[id][0]
			add_child(m)
			m.global_position = to
			bombs.append(m)
		m.last_pos = m.global_position
		m.global_position = to

## Whatever concerns the own fighter or the things around shows at once, the rest when the picture gets there.
func _show_events() -> void:
	var known: int = _states[-1].clock
	for b in _batches:
		var later := []
		for e: Dictionary in b[1]:
			if b[0] <= _now or (b[0] <= known and _is_urgent(e)):
				_happen(e)
			else:
				later.append(e)
		b[1] = later
	_batches = _batches.filter(func(b): return not b[1].is_empty())

func _is_urgent(e: Dictionary) -> bool:
	return e.type in ["built", "piece_hurt", "broken", "crate", "crate_gone", "pickup", "harvest"] \
		or e.get("actor") == me.id or e.get("by") == me.id or e.get("egg") == me.id

func _happen(e: Dictionary) -> void:
	match e.type:
		"built":
			grid.add(e.slot, e.piece)
		"broken":
			for k in grid.pieces:
				if grid.pieces[k].id == e.piece:
					grid.pieces[k].queue_free()
					grid.pieces.erase(k)
					break
		"harvest":
			if e.left == 0 and _props.has(e.prop):
				_props[e.prop].body.queue_free()
				_props.erase(e.prop)
		"crate":
			crates[e.crate] = {"pos": e.at, "loot": e.loot}
		"crate_gone", "pickup":
			crates.erase(e.crate)
		"out":
			actors[e.actor].place = e.place
		"over":
			actors[e.winner].place = 1
			if e.has("places"): # the time was up with several left
				for f in actors:
					f.place = e.places[f.id]
			over = true
			running = false
	event.emit(e)

func _move_own(dt: float) -> void:
	me.last_drift = me.drift
	me.drift *= 0.86
	if _fresh.is_empty() or not running:
		me.last_pos = me.global_position
		_fresh.clear()
		return
	var from := me.global_position
	for c in _fresh:
		me.cmd = c
		if me.alive:
			me.step(dt)
		_past.append([c, me.core()])
	me.last_pos = from
	_fresh.clear()
	if _past.size() > 120: # nothing heard for two seconds
		_past.pop_front()
