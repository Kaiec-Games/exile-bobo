class_name ChaseCamera
extends Camera3D
## Looks over a fighter's shoulder. Sits exactly on the line shots start from (Rules.pivot), and is never inside rock
## or houses: they shorten the arm at once, it grows back slowly. Built parts only push it in as far as ROOM; what is still in
## the way is cut out of the picture (BuildView.see_through). Trunks are ignored.

const ARM := 4.3
const ARM_AIM := 2.3
const FOV := 72.0
const ROOM := 0.6            # of the arm is kept in front of built parts

var kick := 0.0              # recoil, picture only
var focus := Vector3.ZERO    # the middle of the fighter it looks at
var blocked := false         # a built part is between the two
var _arm := ARM
var _aim := 0.0
var _side := 1.0
var _size := 1.0
var _low := 0.0
var _probe := SphereShape3D.new()

func _init() -> void:
	near = 0.1 # its corners stay within the probe, even on the widest screens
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
	var pos := a.shown(alpha)
	_size = _ease(_size, a.size, 5, dt)
	_low = _ease(_low, a.low if a.alive else 0.0, 16, dt)
	var waiting := instead != Vector3.INF
	if waiting:
		pos = instead - Vector3(0, 1.0, 0)
	_aim = _ease(_aim, 1.0 if a.aiming and not waiting else 0.0, 14, dt)
	var head := pos + Vector3(0, 1.75 - _low * (Rules.HEIGHT - Rules.DUCK_HEIGHT), 0) * lerpf(_size, 1.0, 0.15)
	var shoulder := Rules.pivot(pos, yaw, false, _size, _low).lerp(Rules.pivot(pos, yaw, true, _size, _low), _aim)
	var free := _reach(head, shoulder)
	_side = minf(_ease(_side, free, 6, dt), free)
	var pivot := head.lerp(shoulder, _side)
	var b := Rules.look_basis(yaw, pitch)
	var arm := lerpf(ARM, ARM_AIM, _aim) * lerpf(_size, 1.0, 0.45)
	var most := arm * _reach(pivot, pivot + b.z * arm, Rules.L_SOLID)
	var want := minf(most, arm * maxf(_reach(pivot, pivot + b.z * arm, Rules.L_PIECE), ROOM))
	_arm = minf(_ease(_arm, want, 14 if want < _arm else 5, dt), most)
	kick = _ease(kick, 0.0, 14, dt)
	global_transform = Transform3D(b * Basis(Vector3.RIGHT, kick), pivot + b.z * _arm)
	focus = pos + Vector3(0, 1.2 - _low * 0.4, 0) * _size
	var eye := pivot + b.z * (_arm + 0.1)
	blocked = _reach(pivot, eye, Rules.L_PIECE) < 1.0 or _reach(head, eye, Rules.L_PIECE) < 1.0
	fov = lerpf(FOV, 26.0 if a.weapon == Rules.Weapon.GLASS else 52.0, _aim)

## Slow flight around the island behind the menu.
func orbit(t: float, top: float) -> void:
	var a := t * 0.035
	position = Vector3(cos(a) * 88, 24 + sin(t * 0.1) * 3, sin(a) * 88)
	look_at(Vector3(cos(a + 1.35) * 24, top * 0.45, sin(a + 1.35) * 24))
	fov = 55.0

func _reach(from: Vector3, to: Vector3, mask := Rules.L_SOLID | Rules.L_PIECE) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform.origin = from
	q.motion = to - from
	q.collision_mask = mask
	return get_world_3d().direct_space_state.cast_motion(q)[0]

static func _ease(from: float, to: float, rate: float, dt: float) -> float:
	return lerpf(to, from, exp(-rate * dt))
