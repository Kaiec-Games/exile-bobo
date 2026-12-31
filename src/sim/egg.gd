class_name Egg
extends CharacterBody3D
## The one egg of an actor. Rolls over ground and pieces on the fixed tick; views only draw it.

enum State { UNLAID, FREE, CARRIED, LOST, HATCHED }

const RADIUS := 0.4
const APART := 0.88          # between the middles of two eggs; they are longer than wide
const HOLD := Vector3(0, 0.9, -0.76) # in the wings, in front of the belly and below the beak

var sim: MatchSim
var id := 0                  # the owner's actor id
var state := State.UNLAID
var carrier := -1
var hp := Rules.EGG_HP
var last_pos := Vector3.ZERO
var last_touch := -1         # actor who last kicked, shot or dropped it
var _kick_wait := 0.0

func _init() -> void:
	collision_layer = 0
	collision_mask = Rules.L_WORLD | Rules.L_PIECE
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = RADIUS
	cs.shape = s
	add_child(cs)

func intact() -> bool:
	return state == State.FREE or state == State.CARRIED

func lay(at: Vector3) -> void:
	global_position = at
	last_pos = at
	last_touch = id
	_release(Vector3.ZERO)

func pick_up(a: Actor) -> void:
	state = State.CARRIED
	carrier = a.id
	last_touch = a.id
	collision_layer = 0
	a.held = self
	sim.event.emit({"type": "egg_taken", "egg": id, "actor": a.id})

## Whoever holds it lets go; it keeps a little of the speed, so a slope can take it away.
func put_down(push := Vector3.ZERO) -> void:
	var a := sim.actors[carrier]
	a.held = null
	carrier = -1
	_release(push)
	sim.event.emit({"type": "egg_down", "egg": id, "actor": a.id})

func _release(push: Vector3) -> void:
	state = State.FREE
	velocity = push
	collision_layer = Rules.L_EGG

func step(dt: float) -> void:
	last_pos = global_position
	if state == State.CARRIED:
		_carry(sim.actors[carrier])
	elif state == State.FREE:
		_kick_wait -= dt
		_push()
		_make_room(dt)
		_roll(dt)
	if intact() and global_position.y < sim.tide:
		lose("tide")

func _carry(a: Actor) -> void:
	var to := a.global_position + (Vector3.UP * HOLD.y - a.forward() * HOLD.z) * a.size
	# never through a wall
	var hit := sim.ray(a.eye(), to, Rules.L_WORLD | Rules.L_PIECE, a)
	global_position = to.lerp(a.eye(), 0.5) if hit else to

## Walking into an egg kicks it. The own dodo nudges it, everyone else means it.
func _push() -> void:
	for a in sim.actors:
		if not a.alive or a.held != null:
			continue
		var d := global_position - a.global_position
		if d.y < -RADIUS or d.y > 1.8 * a.size + RADIUS:
			continue
		d.y = 0.0
		var reach := RADIUS + 0.42 * a.size + 0.06
		if d.length_squared() > reach * reach:
			continue
		var out := d.normalized() if d.length_squared() > 0.0001 else a.forward()
		var toward := Vector3(a.velocity.x, 0, a.velocity.z).dot(out)
		if toward < 0.3:
			continue
		var want := minf(toward * (1.05 if a.id == id else 1.35) + 0.5, Rules.EGG_KICK)
		var have := velocity.dot(out)
		if have < want:
			velocity += out * (want - have)
			last_touch = a.id
			if _kick_wait <= 0 and want > 3.0:
				_kick_wait = 0.45
				sim.event.emit({"type": "egg_kick", "egg": id, "actor": a.id, "at": global_position})

## Nothing lies inside an egg: others and dodos who just stand there shift it aside, walls permitting.
func _make_room(dt: float) -> void:
	var aside := Vector3.ZERO
	for g in sim.eggs:
		if g == self or not g.intact():
			continue
		var d := global_position - g.global_position
		var gap := APART - d.length()
		if gap > 0:
			d.y = 0.0
			var out := d.normalized() if d.length_squared() > 0.0001 else Vector3.RIGHT.rotated(Vector3.UP, id * 2.4)
			aside += out * gap * (0.5 if g.state == State.FREE else 1.0)
			var into := velocity.dot(out)
			if into < 0: # passes its speed on
				velocity -= out * into * 0.9
				if g.state == State.FREE:
					g.velocity += out * into * 0.8
	for a in sim.actors:
		if not a.alive or a.held == self:
			continue
		var d := global_position - a.global_position
		if d.y < -RADIUS or d.y > 1.8 * a.size + RADIUS:
			continue
		d.y = 0.0
		var gap := RADIUS + 0.5 * a.size - d.length()
		if gap > 0:
			var out := d.normalized() if d.length_squared() > 0.0001 else a.forward()
			aside += out * gap
			velocity -= out * minf(velocity.dot(out), 0.0)
	if aside != Vector3.ZERO:
		move_and_collide(aside.limit_length(3.0 * dt))

func _roll(dt: float) -> void:
	var before := Vector2(velocity.x, velocity.z).length()
	velocity.y -= Rules.GRAVITY * dt
	var motion := velocity * dt
	var grounded := false
	for i in 4:
		var c := move_and_collide(motion)
		if c == null:
			break
		var n := c.get_normal()
		var into := velocity.dot(n)
		if into < 0:
			if -into > Rules.EGG_BREAK_SPEED and n.y > 0.5:
				lose("fall")
				return
			velocity -= n * into * (1.35 if into < -2.5 else 1.0)
		grounded = grounded or n.y > 0.6
		motion = c.get_remainder().slide(n)
		if motion.length_squared() < 0.0000001:
			break
	if grounded:
		velocity = velocity.move_toward(Vector3.ZERO, Rules.EGG_DRAG * dt)
	var flat := Vector2(velocity.x, velocity.z)
	# a kick may be faster for a moment, but no slope makes it faster than a running dodo
	var most := maxf(Rules.EGG_SPEED, before - 6.0 * dt)
	if flat.length() > most:
		flat = flat.limit_length(most)
		velocity.x = flat.x
		velocity.z = flat.y
	var lim := Island.HALF - 3.0
	global_position.x = clampf(global_position.x, -lim, lim)
	global_position.z = clampf(global_position.z, -lim, lim)

## A shot or a blow. The sniper only makes it roll.
func hurt(damage: float, dir: Vector3, by: Actor, only_roll := false) -> void:
	if state != State.FREE:
		return
	last_touch = by.id
	dir.y = 0.0
	velocity = (velocity + dir.normalized() * clampf(damage * 0.12, 0.6, 5.0)).limit_length(Rules.EGG_KICK)
	if not only_roll:
		hp -= damage
	if hp <= 0:
		lose("broken")
	else:
		sim.event.emit({"type": "egg_hurt", "egg": id, "hp": hp / Rules.EGG_HP, "at": global_position, "by": by.id})

## how: "tide", "fall" or "broken"
func lose(how: String) -> void:
	_free_carrier()
	state = State.LOST
	collision_layer = 0
	var by := last_touch if last_touch != id else -1
	sim.event.emit({"type": "egg_lost", "egg": id, "how": how, "by": by, "at": global_position})
	sim.egg_lost(self)

func hatch() -> void:
	_free_carrier()
	state = State.HATCHED
	collision_layer = 0

func _free_carrier() -> void:
	if carrier >= 0:
		sim.actors[carrier].held = null
		carrier = -1
