class_name MatchSim
extends Node3D
## The authoritative match. Runs without window, camera or sound; everything visible reacts to `event` and reads state.
##
## Events (Dictionary, "type" first):
##   fire {actor, weapon, ends}            weapon {actor, weapon}       reload {actor, time}      jump {actor}
##   hit {actor, by, damage, head, at}     hurt_water is silent, fell {actor, damage, at}         impact {at, normal, what: "ground"|"prop"|"piece", by}
##   built {piece, kind, xf, actor}        piece_hurt {piece, hp 0..1}  broken {piece}            no_timber {actor}
##   harvest {prop, at, actor, amount, left}                            crate {crate, at, loot}   crate_gone {crate}
##   pickup {actor, crate, loot}           out {actor, by or -1, place} tide {stage}              over {winner}
## The key "egg" is the owner's actor id; "out" means finally out, "down" that the egg still has to hatch.
##   laying {actor}  laid {egg, actor, at}  egg_taken {egg, actor}  egg_down {egg, actor}  egg_kick {egg, actor, at}
##   egg_hurt {egg, hp 0..1, at, by}  egg_lost {egg, how: "tide"|"fall"|"broken", by or -1, at}
##   trigger {actor}  blast {at, by}  bomb_lost {at}  bomb_taken {actor, by: who put it there, at}
##   left {actor}  a player on another device is gone
##   down {actor, by or -1}  hatch {actor, at}  stomp {actor, by}

signal event(e: Dictionary)

var island: Island
var rng := RandomNumberGenerator.new()
var grid: BuildGrid
var actors: Array[Actor] = []
var eggs: Array[Egg] = []    # index is the owner's id
var bombs: Array[Bomb] = []
var crates := {}            # id -> {pos: Vector3, loot: Dictionary}
var bot_level := 1          # 0 easy, 1 normal, 2 hard
var running := false        # false before the start, while paused and after the end
var over := false
var tick := 0
var time := 0.0
var tide := 0.0
var last_tide := 0.0
var stage := 0
var rising := false
var phase_left := Rules.CALM
var phase_length := Rules.CALM
var guest := false          # only shows a match that another device runs, see Replica
var quiet := false          # nothing to see or hear while old commands are gone over again
var rewind: Rewind          # host of a network match
var dry := false            # no flood; phase_left is the time limit, if phase_length is not 0
var steady := false         # the sea rises without a break
var pace := 1.0             # above 1: slower than the rules say
var _tide_from := 0.0
var _next_crate := 1
var _next_bomb := 1
var _own_bomb := -1         # who is being hurt by a bomb of their own right now
var _fallen := -1           # who is being hurt by a fall right now
var _props := {}            # id -> {body, left}

const BOT_NAMES := ["Brindle", "Osk", "Merrow", "Tansy", "Quill", "Bosun", "Fenn", "Pim", "Sorrel"]

## people: names of human players; bots fill up the rest.
func setup(map_seed: int, people: PackedStringArray, level := 1, total := Rules.ACTORS) -> void:
	rng.seed = map_seed
	bot_level = level
	island = Island.new(map_seed)
	grid = BuildGrid.new(self)
	_make_ground()
	for i in island.props.size():
		_make_prop(i)
	var names := BOT_NAMES.duplicate()
	for i in total:
		var spawn := island.spawns[i * Rules.ACTORS / total] # as far apart as possible
		var a := Actor.new()
		a.sim = self
		a.id = i
		if i < people.size():
			a.title = people[i]
		else:
			a.title = names.pop_at(rng.randi() % names.size())
			a.bot = Bot.new(a, atan2(spawn.x, spawn.z))
		add_child(a)
		a.position = spawn + Vector3.UP * 0.6
		a.last_pos = a.position
		a.yaw = atan2(spawn.x, spawn.z)
		a.last_yaw = a.yaw
		if island.plan:
			a.timber = island.plan.timber
		a.cmd.yaw = a.yaw
		actors.append(a)
		var g := Egg.new()
		g.sim = self
		g.id = i
		a.egg = g
		eggs.append(g)
		add_child(g)

## Separate from setup so that a view can connect first and miss nothing.
func start() -> void:
	var plan := island.plan
	if plan:
		for p in island.places:
			var near := plan.spots.filter(func(q: Vector3) -> bool: return Vector2(q.x - p.pos.x, q.z - p.pos.z).length() < p.radius)
			for i in 3:
				if near:
					add_crate(near.pop_at(rng.randi() % near.size()))
		for i in plan.loot:
			add_crate(dry_point(1.0))
		running = true
		return
	for p in island.places:
		for i in 3:
			var q: Vector3 = p.pos + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * p.radius * 0.7
			add_crate(_on_ground(q))
	for i in 22:
		add_crate(dry_point(1.0))
	running = true

func _physics_process(dt: float) -> void:
	if not running:
		return
	tick += 1
	time += dt
	_move_tide(dt)
	for a in actors:
		if a.inbox:
			_step_remote(a, dt)
		elif a.alive:
			if a.bot:
				a.bot.think(dt)
			a.step(dt)
	grid.step()
	for g in eggs:
		if g.intact():
			g.step(dt)
	for b in bombs.duplicate():
		if b in bombs: # another one may have set it off
			b.step(dt)
	for a in actors:
		if a.hatching > 0 and running:
			a.hatching -= dt
			if a.hatching <= 0:
				_hatch(a)
	if tick % 6 == 0:
		_check_crates()

## Another device's fighter moves by its commands, not by our clock: usually one per tick, sometimes none or two.
func _step_remote(a: Actor, dt: float) -> void:
	var from := a.global_position
	var yaw := a.yaw
	var pitch := a.pitch
	for c in a.inbox.take():
		a.cmd = c
		if a.alive:
			a.step(dt)
	a.last_pos = from
	a.last_yaw = yaw
	a.last_pitch = pitch

func tell(e: Dictionary) -> void:
	event.emit(e)

## Out for good, for example because the player has left.
func forfeit(a: Actor) -> void:
	if not a.in_match() or not running:
		return
	event.emit({"type": "left", "actor": a.id})
	a.inbox = null
	a.cmd = Command.new()
	if a.egg.intact():
		a.egg.lose("broken") # ends it if it was waiting to hatch
	if a.alive:
		_out(a, null)

## ---- questions ----
func ray(from: Vector3, to: Vector3, mask: int, skip: CollisionObject3D = null) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	if skip:
		q.exclude = [skip.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

func alive_count() -> int:
	var n := 0
	for a in actors:
		n += int(a.in_match())
	return n

func _on_ground(p: Vector3) -> Vector3:
	p.y = island.height(p.x, p.z)
	return p

func dry_point(margin := 2.5) -> Vector3:
	if island.plan:
		var spots := island.plan.spots
		var most := spots[0]
		for i in 20:
			var q := spots[rng.randi() % spots.size()]
			if q.y > tide + margin:
				return q
			if q.y > most.y:
				most = q
		return most
	var best := _on_ground(Vector3.ZERO)
	for i in 30:
		var p := _on_ground(Vector3(rng.randf_range(-80, 80), 0, rng.randf_range(-80, 80)))
		if p.y > tide + margin:
			return p
		if p.y > best.y:
			best = p
	return best

func higher_ground(from: Vector3) -> Vector3:
	if island.plan:
		var high := from
		for i in 60:
			var q := island.plan.spots[rng.randi() % island.plan.spots.size()]
			if q.y > high.y + 0.2 * Vector2(q.x - from.x, q.z - from.z).length() * 0.5 and q.y > tide:
				high = q
		return high
	var best := _on_ground(from)
	for r in [5.0, 10.0, 18.0]:
		for i in 10:
			var p := _on_ground(from + Vector3(cos(TAU * i / 10), 0, sin(TAU * i / 10)) * r)
			if p.y > best.y:
				best = p
	return best

## Position of the nearest crate within limit, or null.
func nearest_crate(p: Vector3, limit: float) -> Variant:
	var best: Variant = null
	for c in crates.values():
		var d := p.distance_to(c.pos)
		if d < limit and c.pos.y > tide:
			limit = d
			best = c.pos
	return best

## The free egg closest to p within reach, or null.
func egg_near(p: Vector3, reach: float) -> Egg:
	var best: Egg = null
	for g in eggs:
		if g.state == Egg.State.FREE:
			var d := g.global_position.distance_to(p + Vector3(0, 0.4, 0))
			if d < reach:
				reach = d
				best = g
	return best

## ---- eggs ----
func lay_egg(a: Actor) -> void:
	# it comes out behind, unless there is a wall
	var from := a.global_position + Vector3(0, Egg.RADIUS + 0.1, 0)
	var back := from - a.forward() * 0.95
	a.egg.lay(from if ray(from, back - a.forward() * Egg.RADIUS, Rules.L_WORLD | Rules.L_PIECE, a) else back)
	event.emit({"type": "laid", "egg": a.id, "actor": a.id, "at": a.egg.global_position})
	for b in actors:
		if b.bot and b != a and b.alive and b.global_position.distance_to(a.global_position) < 28.0:
			b.bot.knows[a.id] = true

func _hatch(a: Actor) -> void:
	var at := a.egg.global_position
	a.egg.hatch()
	a.hatch_from(at - Vector3(0, Egg.RADIUS - 0.05, 0))
	if a.bot:
		a.bot.reborn()
	event.emit({"type": "hatch", "actor": a.id, "at": at})

func egg_lost(g: Egg) -> void:
	var a := actors[g.id]
	if a.hatching > 0:
		_extinct(a, actors[g.last_touch] if g.last_touch != g.id else null)

## ---- consequences ----
func strike(by: Actor, hit: Dictionary, w: Dictionary) -> void:
	var o: Object = hit.collider
	var tier: float = Rules.TIER_FACTOR[by.tiers[by.weapon]] if by.weapon != Rules.Weapon.GLASS else 1.0
	var dmg: float = w.dmg * tier * (Rules.BOT_DAMAGE if by.bot else 1.0)
	if o is Actor:
		var a := o as Actor
		var head: bool = hit.position.y > hit.get("feet", a.global_position.y) + (Rules.HEAD - a.low * (Rules.HEIGHT - Rules.DUCK_HEIGHT)) * a.size
		if head:
			dmg *= Rules.GLASS_HEAD if by.weapon == Rules.Weapon.GLASS else Rules.HEAD_FACTOR
		if by.bot and not a.bot:
			dmg *= Rules.BOT_DAMAGE_TO_HUMANS[bot_level]
		event.emit({"type": "hit", "actor": a.id, "by": by.id, "damage": dmg, "head": head, "at": hit.position})
		damage(a, dmg, by)
		return
	if o is Egg:
		(o as Egg).hurt(dmg, hit.position - by.global_position, by, by.weapon == Rules.Weapon.GLASS)
		return
	if o is Bomb:
		blast(o as Bomb)
		return
	var what := "ground"
	if o is Piece:
		what = "piece"
		grid.hurt(o as Piece, dmg * (Rules.HOOK_ON_PARTS if by.weapon == 0 else (0.3 if by.weapon == Rules.Weapon.GLASS else 1.0)))
	elif o.has_meta("prop"):
		what = "prop"
		if by.weapon == 0:
			_harvest(o.get_meta("prop"), by, hit.position)
	event.emit({"type": "impact", "at": hit.position, "normal": hit.normal, "what": what, "by": by.id})

## ---- bombs ----
## Where a dodo that looks there would let go of one; it falls down from there.
func bomb_spot(from: Vector3, yaw: float, pitch: float, reach: float) -> Vector3:
	var to := from - Rules.look_basis(yaw, pitch).z * reach
	var hit := ray(from, to, Rules.L_WORLD | Rules.L_PIECE)
	return hit.position + hit.normal * (Bomb.RADIUS + 0.03) if hit else to

func place_bomb(a: Actor, from: Vector3) -> void:
	var b := Bomb.new()
	b.sim = self
	b.id = _next_bomb
	_next_bomb += 1
	b.by = a.id
	add_child(b)
	bombs.append(b)
	b.global_position = bomb_spot(from, a.yaw, a.pitch, Rules.BOMB_PLACE * a.size)
	b.last_pos = b.global_position

## Safe again and in somebody's wings.
func take_bomb(b: Bomb, a: Actor) -> void:
	a.tiers[Rules.Weapon.BOMB] = 1
	a.ammo[Rules.Weapon.BOMB] += 1
	event.emit({"type": "bomb_taken", "actor": a.id, "by": b.by, "at": b.global_position})
	_drop(b)

## Sets off everything this dodo has put down.
func trigger(a: Actor) -> void:
	for b in bombs.duplicate():
		if b.by == a.id and b in bombs:
			blast(b)

func _drop(b: Bomb) -> void:
	bombs.erase(b)
	b.collision_layer = 0
	b.queue_free()

func sink(b: Bomb) -> void:
	event.emit({"type": "bomb_lost", "at": b.global_position})
	_drop(b)

func blast(b: Bomb) -> void:
	var at := b.global_position
	var by := actors[b.by]
	_drop(b)
	event.emit({"type": "blast", "at": at, "by": by.id})
	var from := at + Vector3(0, 0.35, 0)
	for a in actors:
		if a.alive:
			_blast_actor(a, from, by)
	for g in eggs:
		var share := _blast_share(from.distance_to(g.global_position))
		if g.state == Egg.State.FREE and share > 0:
			g.hurt(Rules.WEAPONS[Rules.Weapon.BOMB].dmg * share * _cover(from, g.global_position), g.global_position - at, by)
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = Rules.BLAST_PIECES
	q.shape = s
	q.transform.origin = at
	q.collision_mask = Rules.L_PIECE
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 64):
		grid.hurt(hit.collider as Piece, 999.0)
	for other in bombs.duplicate():
		if other in bombs and other.global_position.distance_to(at) < Rules.BLAST_PIECES:
			blast(other)

static func _blast_share(d: float) -> float:
	return lerpf(1.0, Rules.BLAST_EDGE, clampf((d - 1.0) / (Rules.BLAST - 1.0), 0, 1)) if d < Rules.BLAST else 0.0

## Ground and scenery hold a blast off, built parts only some of it.
func _cover(from: Vector3, to: Vector3) -> float:
	if ray(from, to, Rules.L_WORLD):
		return 0.0
	return Rules.BLAST_COVER if ray(from, to, Rules.L_PIECE) else 1.0

func _blast_actor(a: Actor, from: Vector3, by: Actor) -> void:
	var middle := a.global_position + Vector3(0, a.height() * 0.5, 0)
	var share := _blast_share(maxf(from.distance_to(middle) - 0.4, 0.0))
	if share <= 0 or a.safe > 0:
		return
	share *= maxf(_cover(from, middle), _cover(from, a.eye()))
	if share <= 0:
		return
	var own := a == by
	var dmg: float = Rules.WEAPONS[Rules.Weapon.BOMB].dmg * share * (Rules.BLAST_OWN if own else 1.0)
	if by.bot and not own:
		dmg *= Rules.BOT_DAMAGE * (1.0 if a.bot else Rules.BOT_DAMAGE_TO_HUMANS[bot_level])
	a.velocity += (middle - from).normalized() * Rules.SHOVE * share + Vector3(0, 5.0 * share, 0)
	event.emit({"type": "hit", "actor": a.id, "by": -1 if own else by.id, "damage": dmg, "head": false, "at": middle, "weapon": Rules.Weapon.BOMB})
	_own_bomb = a.id if own else -1
	damage(a, dmg, null if own else by)
	_own_bomb = -1

## Down from too high. Armor does not help.
func fell(a: Actor, share: float) -> void:
	if not a.alive or not running or a.safe > 0:
		return
	event.emit({"type": "fell", "actor": a.id, "damage": share * a.max_hp(), "at": a.global_position})
	_fallen = a.id
	damage(a, share * a.max_hp(), null, true)
	_fallen = -1

## pure: sea or fall, which no armor holds off.
func damage(a: Actor, d: float, by: Actor, pure := false) -> void:
	if not a.alive or not running or (a.safe > 0 and not pure):
		return
	if not pure:
		var s := minf(a.armor, d)
		a.armor -= s
		d -= s
	a.hp -= d
	if a.bot and by:
		a.bot.on_hurt(by)
	if a.hp <= 0:
		_out(a, by)

func _out(a: Actor, by: Actor) -> void:
	a.hp = 0
	a.alive = false
	a.laying = 0.0
	a.collision_layer = 0
	a.collision_mask = 0
	if a.held:
		a.held.put_down(a.velocity * 0.4)
	if by:
		by.kills += 1
	if a.egg.intact():
		a.hatching = Rules.HATCH_TIME
		event.emit({"type": "down", "actor": a.id, "by": by.id if by else -1, "fell": _fallen == a.id, "own": _own_bomb == a.id})
	if a.global_position.y > tide:
		add_crate(a.global_position)
	if a.hatching <= 0:
		_extinct(a, by)

func _extinct(a: Actor, by: Actor) -> void:
	a.hatching = 0.0
	a.place = alive_count() + 1
	event.emit({"type": "out", "actor": a.id, "by": by.id if by else -1, "place": a.place, "fell": _fallen == a.id, "own": _own_bomb == a.id})
	if alive_count() == 1 and not over:
		running = false
		over = true
		for b in actors:
			if b.in_match():
				if not b.alive:
					_hatch(b)
				b.place = 1
				event.emit({"type": "over", "winner": b.id})

func _harvest(prop: int, by: Actor, at: Vector3) -> void:
	var p: Dictionary = _props.get(prop, {})
	if p.is_empty() or p.left <= 0:
		return
	p.left -= 1
	event.emit({"type": "harvest", "prop": prop, "at": at, "actor": by.id, "amount": by.add_timber(24), "left": p.left})
	if p.left == 0:
		grid.lost_ground(p.body.global_position)
		p.body.queue_free()
		_props.erase(prop)

func add_crate(p: Vector3) -> void:
	var r := rng.randf()
	var loot := {"type": "timber"}
	if r < 0.46:
		loot = {"type": "weapon", "id": [1, 2, 2, 3, 4][rng.randi() % 5], "tier": 1 + int(rng.randf() < 0.45) + int(rng.randf() < 0.15)}
		if loot.id == Rules.Weapon.BOMB:
			loot.tier = 1
	elif r < 0.66:
		loot = {"type": "armor"}
	elif r < 0.8:
		loot = {"type": "health"}
	crates[_next_crate] = {"pos": p, "loot": loot}
	event.emit({"type": "crate", "crate": _next_crate, "at": p, "loot": loot})
	_next_crate += 1

func _check_crates() -> void:
	for id in crates.keys():
		var c: Dictionary = crates[id]
		if c.pos.y < tide - 1.0:
			crates.erase(id)
			event.emit({"type": "crate_gone", "crate": id})
			continue
		for a in actors:
			if a.alive and a.global_position.distance_to(c.pos) < 1.9:
				crates.erase(id)
				event.emit({"type": "pickup", "actor": a.id, "crate": id, "loot": a.take(c.loot)})
				break

## Before the start. way: "steps", "steady" (the sea rises without a break) or "off". minutes: until the highest ground is
## under water (0: as the rules say); without a flood until the match ends (0: when only one is left).
func set_flood(minutes: float, way := "steps") -> void:
	steady = way == "steady"
	dry = way == "off"
	if dry:
		phase_length = minutes * 60.0
		phase_left = phase_length
		return
	pace = minutes * 60.0 / _time_to(island.top) if minutes > 0.0 else 1.0
	if steady:
		phase_length = _time_to(island.top) * pace * Rules.RISE_BY / island.top
		phase_left = phase_length
	else:
		phase_length = Rules.CALM * pace
		phase_left = phase_length

static func _calm(after: int) -> float:
	return maxf(Rules.CALM - after * Rules.CALM_STEP, 6.0) if after > 0 else Rules.CALM

## Seconds until the sea reaches this height in steps, as the rules say.
static func _time_to(y: float) -> float:
	var t := 0.0
	var n := 0
	while y > 0.0:
		t += _calm(n) + Rules.RISE * minf(y / Rules.RISE_BY, 1.0)
		y -= Rules.RISE_BY
		n += 1
	return maxf(t, 1.0)

func _move_tide(dt: float) -> void:
	last_tide = tide
	if dry:
		if phase_length > 0:
			phase_left -= dt
			if phase_left <= 0:
				_time_up()
		return
	phase_left -= dt
	if steady and not rising:
		_rise()
	elif rising:
		tide = _tide_from + Rules.RISE_BY * (1.0 - clampf(phase_left / phase_length, 0, 1))
		if phase_left <= 0:
			if steady:
				_rise()
			else:
				rising = false
				phase_length = _calm(stage) * pace
				phase_left = phase_length
	elif phase_left <= 0:
		phase_length = Rules.RISE * pace
		_rise()

## The best of those who are left wins: most knocked out, then most health.
func _time_up() -> void:
	if over:
		return
	var left := actors.filter(func(a: Actor) -> bool: return a.in_match())
	left.sort_custom(func(a: Actor, b: Actor) -> bool: return a.kills > b.kills if a.kills != b.kills else a.hp + a.armor > b.hp + b.armor)
	running = false
	over = true
	for i in left.size():
		if not left[i].alive:
			_hatch(left[i])
		left[i].place = i + 1
	event.emit({"type": "over", "winner": left[0].id, "places": actors.map(func(a: Actor) -> int: return a.place)})

func _rise() -> void:
	stage += 1
	_tide_from = tide
	phase_left = phase_length
	if island.plan:
		island.plan.flood(tide + Rules.RISE_BY * (0.5 if not steady else 0.0))
	if not steady or not rising: # without a break it is only said once
		event.emit({"type": "tide", "stage": stage})
	rising = true

## ---- collision world ----
func _make_ground() -> void:
	var f := PackedVector3Array()
	var n := Island.N
	var h := island.heights
	for j in n:
		for i in n:
			var o := j * (n + 1) + i
			var x := i * Island.STEP - Island.HALF
			var z := j * Island.STEP - Island.HALF
			var a := Vector3(x, h[o], z)
			var b := Vector3(x + Island.STEP, h[o + 1], z)
			var c := Vector3(x, h[o + n + 1], z + Island.STEP)
			var d := Vector3(x + Island.STEP, h[o + n + 2], z + Island.STEP)
			f.append_array([a, b, c, b, d, c])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(f)
	var s := StaticBody3D.new()
	s.collision_layer = Rules.L_WORLD | Rules.L_GROUND
	s.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	s.add_child(cs)
	add_child(s)

func _make_prop(id: int) -> void:
	var p: Dictionary = island.props[id]
	var spec: Dictionary = Island.PROPS[p.kind]
	var s := StaticBody3D.new()
	s.collision_layer = Rules.L_WORLD | (Rules.L_SOLID if spec.has("boxes") else 0)
	s.collision_mask = 0
	s.set_meta("prop", id)
	if spec.has("radius"):
		s.set_meta("round", true)
		var c := CylinderShape3D.new()
		c.radius = spec.radius * p.scale
		c.height = spec.height * p.scale
		_add_shape(s, c, Vector3(0, c.height / 2, 0))
	for b in spec.get("boxes", []):
		var x := BoxShape3D.new()
		x.size = b[0] * p.scale
		_add_shape(s, x, b[1] * p.scale)
		if b.size() > 2:
			(s.get_child(-1) as Node3D).rotation.x = b[2]
	if s.get_child_count() == 0:
		s.free()
		return
	s.transform = p.xf
	add_child(s)
	if spec.timber > 0:
		_props[id] = {"body": s, "left": spec.timber}

func _add_shape(s: StaticBody3D, shape: Shape3D, at: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = at
	s.add_child(cs)
