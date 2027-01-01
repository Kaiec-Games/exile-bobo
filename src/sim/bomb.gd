class_name Bomb
extends CharacterBody3D
## Put down by a dodo, stays there and waits. Goes off when its owner presses the trigger, when another dodo
## touches it, or when it is shot. Whoever presses the egg button in time takes it and may use it again. The sea takes it, too.

const RADIUS := 0.24
const TOUCH := 0.12          # as far beyond the bodies as counts as touching

var sim: MatchSim
var id := 0
var by := 0                  # actor id of whoever put it there
var last_pos := Vector3.ZERO
var _still := false
var _arm := Rules.BOMB_ARM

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
	_arm -= dt
	if _arm <= 0 and touched():
		sim.blast(self)
		return
	if not _still or sim.tick % 6 == 0: # lying ones only look now and then whether the floor is still there
		_fall(dt)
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

## Straight down and no further: it never rolls.
func _fall(dt: float) -> void:
	velocity = Vector3(0, velocity.y - Rules.GRAVITY * dt, 0)
	_still = move_and_collide(velocity * dt) != null
	if _still:
		velocity = Vector3.ZERO
