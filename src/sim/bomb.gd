class_name Bomb
extends CharacterBody3D
## Thrown by a dodo, rolls out and waits. Goes off when its thrower presses the trigger, when another dodo
## touches it, or when it is shot. The sea takes it.

const RADIUS := 0.24
const DRAG := 22.0           # a few metres after landing, then it lies still
const TOUCH := 0.12          # as far beyond the bodies as counts as touching

var sim: MatchSim
var id := 0
var by := 0                  # actor id of the thrower
var last_pos := Vector3.ZERO
var _still := false

func _init() -> void:
	collision_layer = Rules.L_BOMB
	collision_mask = Rules.L_WORLD | Rules.L_PIECE
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = RADIUS
	cs.shape = s
	add_child(cs)

func step(dt: float) -> void:
	last_pos = global_position
	if touched():
		sim.blast(self)
		return
	if not _still or sim.tick % 6 == 0: # lying ones only look now and then whether the floor is still there
		_roll(dt)
	if global_position.y < sim.tide:
		sim.sink(self)

func touched() -> bool:
	for a in sim.actors:
		if not a.alive or a.id == by or a.safe > 0:
			continue
		var d := global_position - a.global_position
		if d.y > -RADIUS - TOUCH and d.y < a.height() + RADIUS and Vector2(d.x, d.z).length() < 0.42 * a.size + RADIUS + TOUCH:
			return true
	return false

func _roll(dt: float) -> void:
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
			velocity -= n * into * (1.35 if into < -2.5 else 1.0)
		grounded = grounded or n.y > 0.6
		motion = c.get_remainder().slide(n)
		if motion.length_squared() < 0.0000001:
			break
	if grounded:
		velocity = velocity.move_toward(Vector3.ZERO, DRAG * dt)
	_still = grounded and velocity.length() < 0.05
	var lim := Island.HALF - 3.0
	global_position.x = clampf(global_position.x, -lim, lim)
	global_position.z = clampf(global_position.z, -lim, lim)
