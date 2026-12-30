class_name ChaseCamera
extends Camera3D
## Looks over a fighter's shoulder. Sits exactly on the line shots start from (Rules.pivot), and never jumps:
## walls shorten the arm quickly, it grows back slowly, and trunks are ignored.

const ARM := 4.3
const ARM_AIM := 2.3
const FOV := 72.0

var kick := 0.0              # recoil, picture only
var _arm := ARM
var _aim := 0.0
var _side := 1.0
var _size := 1.0
var _low := 0.0
var _probe := SphereShape3D.new()

func _init() -> void:
	near = 0.12
	far = 900.0
	fov = FOV
	_probe.radius = 0.22

func snap() -> void:
	_arm = ARM
	_aim = 0.0
	_side = 1.0
	_size = 1.0
	_low = 0.0

## instead: a place to look at while the actor waits to hatch.
func follow(a: Actor, yaw: float, pitch: float, alpha: float, dt: float, instead := Vector3.INF) -> void:
	var pos := a.last_pos.lerp(a.position, alpha)
	_size = _ease(_size, a.size, 5, dt)
	_low = _ease(_low, a.low if a.alive else 0.0, 16, dt)
	var waiting := instead != Vector3.INF
	if waiting:
		pos = instead - Vector3(0, 1.0, 0)
	_aim = _ease(_aim, 1.0 if a.aiming and not waiting else 0.0, 14, dt)
	var head := pos + Vector3(0, 1.75 - _low * (Rules.HEIGHT - Rules.DUCK_HEIGHT), 0) * lerpf(_size, 1.0, 0.15)
	var shoulder := Rules.pivot(pos, yaw, false, _size, _low).lerp(Rules.pivot(pos, yaw, true, _size, _low), _aim)
	var free := _reach(head, shoulder)
	_side = _ease(_side, free, 30 if free < _side else 6, dt)
	var pivot := head.lerp(shoulder, _side)
	var b := Rules.look_basis(yaw, pitch)
	var arm := lerpf(ARM, ARM_AIM, _aim) * lerpf(_size, 1.0, 0.45)
	var want := arm * _reach(pivot, pivot + b.z * arm)
	_arm = _ease(_arm, want, 40 if want < _arm else 5, dt)
	kick = _ease(kick, 0.0, 14, dt)
	global_transform = Transform3D(b * Basis(Vector3.RIGHT, kick), pivot + b.z * _arm)
	fov = lerpf(FOV, 26.0 if a.weapon == Rules.Weapon.GLASS else 52.0, _aim)

## Slow flight around the island behind the menu.
func orbit(t: float, top: float) -> void:
	var a := t * 0.035
	position = Vector3(cos(a) * 88, 24 + sin(t * 0.1) * 3, sin(a) * 88)
	look_at(Vector3(cos(a + 1.35) * 24, top * 0.45, sin(a + 1.35) * 24))
	fov = 55.0

func _reach(from: Vector3, to: Vector3) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform.origin = from
	q.motion = to - from
	q.collision_mask = Rules.L_SOLID | Rules.L_PIECE
	return get_world_3d().direct_space_state.cast_motion(q)[0]

static func _ease(from: float, to: float, rate: float, dt: float) -> float:
	return lerpf(to, from, exp(-rate * dt))
