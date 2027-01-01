class_name ActorView
extends Node3D
## Picture of one dodo. All motion is computed here from the actor's state: the joints are placed in
## model space (arms and legs by two-bone IK) and then written to the skeleton as one rigid skin.

const FIGHTER := preload("res://assets/actors/fighter.glb")
const SHADER := preload("res://src/view/shaders/fighter.gdshader")
const AURA := preload("res://src/view/shaders/aura.gdshader")
const BLOB := preload("res://src/view/shaders/blob.gdshader")
const HATS := [preload("res://assets/actors/hat_0.glb"), preload("res://assets/actors/hat_1.glb"), preload("res://assets/actors/hat_2.glb"), preload("res://assets/actors/hat_3.glb"),
	preload("res://assets/actors/hat_4.glb"), preload("res://assets/actors/hat_5.glb"), preload("res://assets/actors/hat_6.glb"), preload("res://assets/actors/hat_7.glb"),
	preload("res://assets/actors/hat_8.glb"), preload("res://assets/actors/hat_9.glb"), preload("res://assets/actors/hat_10.glb"), preload("res://assets/actors/hat_11.glb"),
	preload("res://assets/actors/hat_12.glb")]
const ABOVES := [preload("res://assets/actors/halo.glb"), preload("res://assets/actors/stars.glb")]
const GLASSES := [preload("res://assets/actors/monocle.glb"), preload("res://assets/actors/glasses.glb")]
const CAPE := preload("res://assets/actors/cape.glb") # has the joints of the fighter
const SHOE := preload("res://assets/actors/shoe.glb")
const HAT_TOPS := [0.0, 0.0, 0.05, 0.0, 0.0, 0.05, 0.1, 0.2, 0.03, 0.27, 0.1, 0.5, 0.2, 0.05] # room between head and what floats above
const WEAPONS := [preload("res://assets/actors/hook.glb"), preload("res://assets/actors/rattler.glb"), preload("res://assets/actors/horn.glb"), preload("res://assets/actors/glass.glb"),
	preload("res://assets/actors/bomb.glb")]
## Barrel tip and left-hand grip in weapon space, as modelled by tools/blender/weapons.py.
const MUZZLE := [Vector3(0, 0.2, -1.0), Vector3(0, 0.12, -0.8), Vector3(0, 0.13, -0.82), Vector3(0, 0.16, -1.12), Vector3(0, 0.1, -0.42)]
const FORE := [Vector3.ZERO, Vector3(-0.04, 0.05, -0.34), Vector3(-0.05, 0.05, -0.34), Vector3(-0.02, 0.07, -0.34), Vector3(-0.2, 0.0, -0.24)]
const WEAPON_SIZE := 1.15     # the birds are small for their guns
const GIRTH := [0.2, 0.14, 0.24, 0.14, 0.24] # thickest part, for keeping it out of walls
const KICK := [0.0, 0.45, 1.0, 1.2, -1.2]
const BONES := ["hips", "spine", "chest", "head", "tail1", "tail2", "upper_arm_L", "lower_arm_L", "hand_L", "upper_arm_R", "lower_arm_R", "hand_R",
	"upper_leg_L", "lower_leg_L", "foot_L", "upper_leg_R", "lower_leg_R", "foot_R", "lids", "jaw"]
enum B { HIPS, SPINE, CHEST, HEAD, TAIL1, TAIL2, ARM_L, FORE_L, HAND_L, ARM_R, FORE_R, HAND_R, LEG_L, SHIN_L, FOOT_L, LEG_R, SHIN_R, FOOT_R, LIDS, JAW }

## Only a slim capsule collides, but beak, tail and barrel reach further. These keep them out of walls.
const BEAK := 0.72
const TAIL := 0.80
const SHY := 0.3             # how far the bird moves away from a wall it touches
const PULL := 0.24           # how far a weapon is drawn in before its barrel is tipped away

const FAR := 60.0
const FAR_EVERY := 4

static var _blobs: MultiMeshInstance3D
static var _blob_swarm: Swarm
static var _body: ArrayMesh  # shared by all

var id := 0
var shadowless := false     # alone in a menu, without the shared contact shadows
var updates := 0            # skeleton updates so far, for tests and profiling
var _model: Node3D
var _skeleton: Skeleton3D
var _mesh: MeshInstance3D
var _weapons: Array[MeshInstance3D] = []
var _body_mat: ShaderMaterial
var _weapon_mat: ShaderMaterial

var _index := PackedInt32Array()
var _parent := PackedInt32Array()
var _rest: Array[Vector3] = []     # joint positions in model space
var _rest_rot: Array[Quaternion] = []
var _g: Array[Quaternion] = []     # current rotation of each joint away from rest, in model space
var _p: Array[Vector3] = []        # current joint positions

var _weapon := 1
var _time := 0.0
var _frame := 0
var _pending := 0.0
var _fresh := true
var _phase := 0.0
var _move := Vector3.ZERO     # smoothed velocity in model space
var _hip_world := 0.0
var _hip_yaw := 0.0
var _last_yaw := 0.0
var _turn := 0.0
var _pitch := 0.0
var _aim := 0.0
var _air := 0.0
var _water := 0.0
var _grounded := true
var _air_hold := 0.0
var _fall_speed := 0.0
var _squash := Vector2.ZERO   # value, speed
var _recoil := Vector2.ZERO
var _flinch := Vector2.ZERO
var _head_lag := Vector2.ZERO
var _lift := Vector2.ZERO     # tail
var _swing_side := Vector2.ZERO
var _flash := 0.0
var _swing := 1.0             # hook, 0..1
var _reload_len := 0.0
var _reload := 0.0            # 0..1 progress
var _reload_on := 0.0
var _gesture := 0.0
var _gesture_w := 0.0
var _draw := 0.0
var _dead := -1.0
var _size := 1.0             # small for a chick, whose head and weapon stay large
var _hold := 0.0             # an egg in both arms
var _low := 0.0              # ducking
var _squat := 0.0            # laying
var _shy := 0.0              # moved back (+) or forward (-)
var _tuck := 0.0             # weapon moved towards the body
var _pull := 0.0
var _tip := 0.0              # barrel tipped away, up (+) or down (-)
var _down := false
var _probe := SphereShape3D.new()
var _hidden := false
var _hat: MeshInstance3D
var _above: MeshInstance3D
var _glasses: MeshInstance3D
var _cape: MeshInstance3D
var _shoes: Array[MeshInstance3D] = []
var _lift_above := 0.0
var _aura: MeshInstance3D    # only while it glows
var _beak := 0.0             # how far it is open
var _blink := 1.0            # seconds until the next one

func setup(actor_id: int) -> void:
	id = actor_id
	_model = Node3D.new()
	add_child(_model)
	var scene: Node3D = FIGHTER.instantiate()
	_model.add_child(scene)
	_skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	_mesh = scene.find_children("*", "MeshInstance3D", true, false)[0]
	if _body == null:
		_body = _with_rest(_mesh.mesh)
	_mesh.mesh = _body
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = SHADER
	_mesh.material_override = _body_mat
	# the bent and fallen poses reach outside the rest box
	_mesh.custom_aabb = AABB(Vector3(-1.4, -0.6, -1.4), Vector3(2.8, 3.2, 2.8))
	for i in 5:
		var m := MeshInstance3D.new()
		m.material_override = Look.solid()
		_model.add_child(m)
		if i == 0:
			_hat = m
		elif i == 1:
			_above = m
		elif i == 2:
			_glasses = m
		else:
			_shoes.append(m)
	_cape = MeshInstance3D.new()
	_cape.material_override = Look.solid()
	_cape.custom_aabb = _mesh.custom_aabb
	_mesh.get_parent().add_child(_cape)
	_cape.skin = _mesh.skin
	_cape.skeleton = _cape.get_path_to(_skeleton)
	_weapon_mat = ShaderMaterial.new()
	_weapon_mat.shader = SHADER
	_weapon_mat.set_shader_parameter("lamp", Look.FOAM)
	for w in WEAPONS:
		var m := MeshInstance3D.new()
		var src: Node = w.instantiate()
		m.mesh = (src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		src.free()
		m.material_override = _weapon_mat
		m.visible = false
		_model.add_child(m)
		_weapons.append(m)
	for n in BONES:
		var i := _skeleton.find_bone(n)
		_index.append(i)
		var rest := _skeleton.get_bone_global_rest(i)
		_rest.append(rest.origin)
		_rest_rot.append(rest.basis.get_rotation_quaternion())
		_g.append(Quaternion.IDENTITY)
		_p.append(rest.origin)
	for n in BONES:
		_parent.append(BONES.find(_skeleton.get_bone_name(_skeleton.get_bone_parent(_skeleton.find_bone(n)))) if n != "hips" else -1)
	if not shadowless:
		_make_blobs()
	dress(Outfit.of(id))
	apply_quality()

## Puts on an Outfit; may be called again at any time.
func dress(o: Array) -> void:
	var colour: Color = Outfit.COLOURS[o[Outfit.COLOUR]][1]
	var second: Color = Outfit.COLOURS[o[Outfit.SECOND]][1]
	var belly: bool = o[Outfit.PATTERN] == 1
	_body_mat.set_shader_parameter("suit", colour)
	_body_mat.set_shader_parameter("second", second)
	_body_mat.set_shader_parameter("accent", second if belly else colour.lerp(Look.CLOTH, 0.82))
	_body_mat.set_shader_parameter("pattern", o[Outfit.PATTERN])
	_glow(o[Outfit.PATTERN] == Outfit.GLOW, colour.lerp(second, 0.3))
	_hat.mesh = _part(HATS[o[Outfit.HAT] - 1]) if o[Outfit.HAT] > 0 else null
	_above.mesh = _part(ABOVES[o[Outfit.ABOVE] - 1]) if o[Outfit.ABOVE] > 0 else null
	_glasses.mesh = _part(GLASSES[o[Outfit.GLASSES] - 1]) if o[Outfit.GLASSES] > 0 else null
	_cape.mesh = _part(CAPE) if o[Outfit.CAPE] > 0 else null
	_lift_above = HAT_TOPS[o[Outfit.HAT]]
	for s in _shoes:
		s.mesh = _part(SHOE) if o[Outfit.SHOES] > 0 else null
	for b: int in [B.FOOT_L, B.FOOT_R]: # the shoes are not made for toes
		_skeleton.set_bone_pose_scale(_index[b], Vector3.ONE * (0.01 if o[Outfit.SHOES] > 0 else 1.0))

func _glow(on: bool, colour: Color) -> void:
	if on and _aura == null:
		var quad := QuadMesh.new()
		quad.size = Vector2(3.4, 3.4)
		_aura = MeshInstance3D.new()
		_aura.mesh = quad
		_aura.material_override = ShaderMaterial.new()
		(_aura.material_override as ShaderMaterial).shader = AURA
		_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aura.custom_aabb = AABB(Vector3.ONE * -1.8, Vector3.ONE * 3.6) # it turns towards the camera
		_aura.position.y = 0.95
		_model.add_child(_aura)
	if _aura:
		_aura.visible = on
		(_aura.material_override as ShaderMaterial).set_shader_parameter("tint", colour.lightened(0.3))

static func _part(scene: PackedScene) -> Mesh:
	var n: Node = scene.instantiate()
	var m := (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	n.free()
	return m

## The same mesh that also knows where each point is at rest, so that patterns stay on the feathers while the bird moves.
static func _with_rest(from: Mesh) -> ArrayMesh:
	var a := from.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var flat := PackedVector2Array()
	var deep := PackedVector2Array()
	for p in points:
		flat.append(Vector2(p.x, p.y))
		deep.append(Vector2(p.z, 0))
	a[Mesh.ARRAY_TEX_UV] = flat
	a[Mesh.ARRAY_TEX_UV2] = deep
	a[Mesh.ARRAY_TANGENT] = null
	var lods := {}
	for l: Dictionary in RenderingServer.mesh_get_surface(from.get_rid(), 0).get("lods", []):
		var b: PackedByteArray = l.index_data
		var wide := points.size() > 65535
		var index := PackedInt32Array()
		for i in b.size() / (4 if wide else 2):
			index.append(b.decode_u32(i * 4) if wide else b.decode_u16(i * 2))
		lods[l.edge_length] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods)
	return m

func apply_quality() -> void:
	var shadows: bool = Quality.now.shadows > 0
	var cast := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.cast_shadow = cast
	for m: MeshInstance3D in [_hat, _above, _glasses, _cape] + _shoes:
		m.cast_shadow = cast
	for w in _weapons:
		w.cast_shadow = cast
	if is_instance_valid(_blobs) and not shadowless:
		_blobs.visible = not shadows

func muzzle() -> Vector3:
	var at: Vector3 = _model.transform * (_weapons[_weapon].transform * MUZZLE[_weapon])
	return global_transform * at if is_inside_tree() else transform * at

func on_event(e: Dictionary) -> void:
	match e.type:
		"fire":
			if e.weapon == Rules.Weapon.HOOK:
				_swing = 0.0
			else:
				_recoil.y += KICK[e.weapon] * 16.0
			_beak = maxf(_beak, 0.45)
		"reload":
			_reload_len = e.time
		"weapon":
			_reload_len = 0.0
		"jump":
			_grounded = false
			_air_hold = 0.2
			_squash.y -= 4.0
		"hit":
			_flash = 1.0
			_beak = 1.0
			_flinch.y += clampf(e.damage / 12.0, 1.0, 4.0) * 2.2
		"fell":
			_flash = 1.0
			_beak = 1.0
			_squash.y += 6.0
		"built":
			_gesture = 0.4
		"pickup":
			_squash.y += 2.5
		"down", "out":
			if _dead < 0.0:
				_dead = 0.0

static func _ease(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)

## Damped spring towards a target; s is (value, speed). Substeps keep it stable at low frame rates.
static func _spring(s: Vector2, target: float, stiffness: float, damping: float, dt: float) -> Vector2:
	var n := ceili(dt * 90.0)
	var h := dt / maxi(n, 1)
	for i in n:
		s.y += ((target - s.x) * stiffness - s.y * damping) * h
		s.x += s.y * h
	return s

func update_from(actor: Actor, alpha: float, dt: float) -> void:
	var alive := actor.alive
	var at := actor.shown(alpha) if alive else actor.position
	var yaw := lerp_angle(actor.last_yaw, actor.yaw, alpha) if alive else actor.yaw
	position = at
	rotation.y = yaw
	if actor.size != _size:
		_grow(actor.size)
	_frame += 1
	_pending += dt
	if alive and _dead >= 0.0:
		_revive()
	var far := false
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		far = cam.global_position.distance_squared_to(at) > FAR * FAR
	# in tight places the camera ends up inside the bird: then look out of it instead
	_hidden = cam != null and _dead < 0.0 and Vector2(cam.global_position.x - at.x, cam.global_position.z - at.z).length() < 0.72 * _size and absf(cam.global_position.y - at.y - 1.0) < 1.4
	_place_blob(actor, at)
	if far and not _fresh and (_frame + id) % FAR_EVERY != 0:
		return
	var step := minf(_pending, 0.1)
	_pending = 0.0
	_read(actor, yaw, lerpf(actor.last_pitch, actor.pitch, alpha) if alive else actor.pitch, step)
	_fresh = false
	if _model.visible:
		_pose(actor, step)
		updates += 1

func _grow(s: float) -> void:
	_size = s
	scale = Vector3.ONE * s
	_skeleton.set_bone_pose_scale(_index[B.HEAD], Vector3.ONE * (1.4 if s < 1.0 else 1.0))

func _revive() -> void:
	_dead = -1.0
	_fresh = true
	_model.visible = true
	_model.transform = Transform3D.IDENTITY

## Turns state into the smoothed numbers the pose is made of.
func _read(actor: Actor, yaw: float, pitch: float, dt: float) -> void:
	_time += dt
	if not actor.alive and _dead < 0.0:
		_dead = 0.0
	var vel := (actor.position - actor.last_pos) * Rules.TICK if actor.alive else Vector3.ZERO
	var local := Basis(Vector3.UP, -yaw) * vel / _size # small legs run faster
	_hold = lerpf(_hold, float(actor.held != null), _ease(14.0, dt))
	_low = lerpf(_low, actor.low if actor.alive else 0.0, _ease(20.0, dt))
	_squat = lerpf(_squat, float(actor.laying > 0), _ease(8.0, dt))
	if actor.weapon != _weapon or _fresh:
		_weapons[_weapon].visible = false
		_weapon = actor.weapon
		_weapons[_weapon].visible = true
		_draw = 0.0 if _fresh else 1.0
	var tier: int = clampi(actor.tiers[_weapon], 1, 3)
	_weapon_mat.set_shader_parameter("suit", Look.TIERS[tier])
	if _fresh:
		_move = local
		_hip_world = yaw
		_last_yaw = yaw
		_pitch = pitch
		_aim = float(actor.aiming)
		_water = float(actor.in_water)

	_move = _move.lerp(local, _ease(12.0, dt))
	_pitch = lerpf(_pitch, pitch, _ease(30.0, dt))
	_aim = lerpf(_aim, float(actor.aiming), _ease(14.0, dt))
	_water = lerpf(_water, float(actor.in_water), _ease(6.0, dt))

	# ground contact; the short hold bridges the top of a jump, where vertical speed is near zero
	var was := _grounded
	_air_hold -= dt
	if actor.grounded and _air_hold <= 0.0:
		_grounded = true
	elif absf(vel.y) > 2.0 and not actor.grounded:
		_grounded = false
		_air_hold = 0.12
	elif _air_hold <= 0.0:
		_grounded = true
	if not _grounded:
		_fall_speed = minf(vel.y, _fall_speed)
	elif not was:
		_squash.y += clampf(-_fall_speed * 0.5, 1.0, 7.0)
		_fall_speed = 0.0
	_air = lerpf(_air, 0.0 if _grounded or actor.in_water else 1.0, _ease(14.0, dt))

	# the legs follow the movement, the chest keeps facing the aim
	var speed := Vector2(_move.x, _move.z).length()
	var target := _hip_world
	if speed > 0.8:
		var dir := atan2(-_move.x, -_move.z)
		if absf(dir) > 1.75:
			dir = wrapf(dir + PI, -PI, PI)
		target = yaw + clampf(dir, -1.0, 1.0)
	elif absf(angle_difference(_hip_world, yaw)) > 0.75:
		target = yaw
	_hip_world = lerp_angle(_hip_world, target, _ease(11.0, dt))
	_hip_yaw = clampf(angle_difference(yaw, _hip_world), -1.1, 1.1)
	_hip_world = yaw + _hip_yaw
	_turn = lerpf(_turn, clampf(angle_difference(_last_yaw, yaw) / maxf(dt, 0.001), -8.0, 8.0), _ease(10.0, dt))
	_last_yaw = yaw
	_phase = fposmod(_phase + minf(speed, 11.5) / 2.7 * TAU * dt, TAU)

	_squash = _spring(_squash, 0.0, 190.0, 15.0, dt)
	_recoil = _spring(_recoil, 0.0, 260.0, 24.0, dt)
	_flinch = _spring(_flinch, 0.0, 200.0, 17.0, dt)
	_head_lag = _spring(_head_lag, _move.z * 0.022 + _squash.x * 0.4, 120.0, 11.0, dt)
	var back := clampf(-_move.z * 0.13 - _move.y * 0.0, -0.15, 0.95)
	_lift = _spring(_lift, clampf(back + absf(_move.x) * 0.05 + _air * clampf(-_fall_speed * 0.08, 0.0, 0.7), -0.1, 1.2), 90.0, 9.0, dt)
	_swing_side = _spring(_swing_side, clampf(-_turn * 0.12 - _move.x * 0.05, -0.7, 0.7), 70.0, 7.0, dt)
	_flash = move_toward(_flash, 0.0, dt * 6.0)
	_swing = minf(_swing + dt / 0.42, 1.0)
	_beak = move_toward(_beak, 0.0, dt * 3.5)
	_blink -= dt
	if _blink < -0.13:
		_blink = 1.5 + fposmod(_time * 7.3 + id * 1.7, 3.0)
	_draw = move_toward(_draw, 0.0, dt * 4.5)
	_gesture -= dt
	_gesture_w = lerpf(_gesture_w, 1.0 if _gesture > 0.0 else 0.0, _ease(16.0, dt))
	if actor.reloading > 0.0:
		_reload = clampf(1.0 - actor.reloading / maxf(_reload_len, actor.reloading), 0.0, 1.0)
		_reload_on = lerpf(_reload_on, 1.0, _ease(14.0, dt))
	else:
		_reload_on = lerpf(_reload_on, 0.0, _ease(14.0, dt))

	if _dead >= 0.0:
		_dead += dt
	_body_mat.set_shader_parameter("flash", _flash)
	_weapon_mat.set_shader_parameter("flash", _flash * 0.4)
	_model.visible = _dead < 1.6 and not _hidden

static func _q(axis: Vector3, angle: float) -> Quaternion:
	return Quaternion(axis, angle)

## Places a joint on its parent with the given rotation.
func _join(b: int, g: Quaternion) -> void:
	_g[b] = g
	var up := _parent[b]
	_p[b] = _p[up] + _g[up] * (_rest[b] - _rest[up])

## Two-bone IK from the joint `root` (already placed) to target; pole says where the middle joint points.
## The bones may stretch a little, which the fat overlapping parts hide.
func _reach(root: int, target: Vector3, pole: Vector3) -> void:
	var mid := root + 1
	var end := root + 2
	var up := _parent[root]
	var a := _rest[root].distance_to(_rest[mid])
	var b := _rest[mid].distance_to(_rest[end])
	var start := _p[up] + _g[up] * (_rest[root] - _rest[up])
	# the shoulder comes forward when the hand cannot get there otherwise
	var over := start.distance_to(target) - (a + b) * 1.12
	if over > 0.0 and (root == B.ARM_L or root == B.ARM_R):
		start += (target - start).normalized() * minf(over, 0.22)
	var to := target - start
	var d := clampf(to.length(), 0.12, (a + b) * 1.3)
	var dir := to.normalized()
	var k := maxf(1.0, d / ((a + b) * 0.995))
	a *= k
	b *= k
	var cosine := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var side := pole - dir * pole.dot(dir)
	side = side.normalized() if side.length_squared() > 0.0001 else dir.cross(Vector3.RIGHT).normalized()
	var elbow := start + (dir * cosine + side * sqrt(1.0 - cosine * cosine)) * a
	var hand := start + dir * d
	_p[root] = start
	var carried := _g[up]
	_g[root] = Quaternion((carried * (_rest[mid] - _rest[root])).normalized(), (elbow - start).normalized()) * carried
	_p[mid] = elbow
	_g[mid] = Quaternion((_g[root] * (_rest[end] - _rest[mid])).normalized(), (hand - elbow).normalized()) * _g[root]
	_p[end] = hand
	_g[end] = _g[mid]

func _pose(actor: Actor, dt: float) -> void:
	var speed := Vector2(_move.x, _move.z).length()
	var run := clampf(speed / Rules.SPEED, 0.0, 1.0) * (1.0 - _air)
	var walk := clampf(speed / 2.0, 0.0, 1.0) * (1.0 - _air)
	var breath := sin(_time * 2.3 + id)
	var limp := clampf(_dead / 0.35, 0.0, 1.0) if _dead >= 0.0 else 0.0
	var gun := _weapon != Rules.Weapon.HOOK
	_keep_off(dt)
	var hips_turn := _q(Vector3.UP, _hip_yaw)

	# hips and torso
	var bob := (absf(sin(_phase)) - 0.55) * 0.11 * run
	var crouch := maxf(_squash.x, -0.3) * 0.2 + maxf(_squat * (0.3 + sin(_time * 38.0) * 0.012), _low * 0.3)
	_p[B.HIPS] = _rest[B.HIPS] + Vector3(sin(_phase) * 0.06 * walk, bob - crouch - 0.035 * walk + sin(_time * 2.0 + id) * 0.03 * _water, 0)
	var lean := Vector3(clampf(_move.z * 0.028, -0.22, 0.12), 0, clampf(-_move.x * 0.02, -0.16, 0.16))
	_g[B.HIPS] = _q(Vector3.BACK, lean.z) * _q(Vector3.RIGHT, lean.x * 0.5) * hips_turn * _q(Vector3.BACK, sin(_phase) * -0.15 * walk)
	var carry := -0.4 if gun else -0.1
	var twist := carry * (1.0 - _gesture_w * 0.5) - cos(_phase) * 0.09 * run * (0.4 if gun else 1.6)
	if _weapon == Rules.Weapon.HOOK and _swing < 1.0:
		twist += _swing_curve(-0.8, 0.7, 0.0)
	var nod := lerpf(_pitch, clampf(_pitch, 0.0, 0.6) + 0.08, _hold) # with an egg in its wings it looks over it, not into it
	var chest_pitch := nod * 0.25 + lean.x * 0.7 - _squash.x * 0.18 + _flinch.x * 0.11 + breath * 0.018 * (1.0 - walk) - 0.05 * run
	_join(B.SPINE, _q(Vector3.BACK, lean.z * 0.6) * _q(Vector3.UP, lerp_angle(_hip_yaw, twist, 0.55)) * _q(Vector3.RIGHT, chest_pitch * 0.4))
	_join(B.CHEST, _q(Vector3.BACK, lean.z * 0.5 - sin(_phase) * 0.08 * walk) * _q(Vector3.UP, twist) * _q(Vector3.RIGHT, chest_pitch))
	_p[B.CHEST].y += breath * 0.008
	var head_pitch := nod * 0.75 - _head_lag.x + _flinch.x * 0.18 + lean.x * 0.3
	_join(B.HEAD, _q(Vector3.BACK, sin(_phase) * 0.05 * run + _swing_side.x * 0.12) * _q(Vector3.UP, twist * 0.12 + sin(_time * 0.6 + id) * 0.12 * (1.0 - walk) * (1.0 - _aim)) * _q(Vector3.RIGHT, head_pitch))
	_p[B.HEAD].y += absf(cos(_phase)) * 0.018 * run
	# ducking pulls the head in between the shoulders
	_p[B.HEAD] += Vector3(0, -0.24, -0.05) * _low
	# the head pecks forward at every step
	_p[B.HEAD].z -= (0.5 - 0.5 * cos(_phase * 2.0)) * 0.07 * walk
	var closed := clampf(1.0 - absf(_blink + 0.065) / 0.065, 0.0, 1.0)
	if _dead >= 0.0:
		closed = 1.0
	_join(B.LIDS, _g[B.HEAD] * _q(Vector3.RIGHT, -lerpf(0.12 + _aim * 0.25 + _squat * 0.5, 1.45, closed)))
	var open := maxf(_beak, maxf(_squat * (0.6 + 0.4 * sin(_time * 21.0)), maxf(run * 0.12, limp)))
	_join(B.JAW, _g[B.HEAD] * _q(Vector3.RIGHT, -open * 0.5))

	var flutter := sin(_time * 13.0 + id) * 0.14 * clampf(speed / 5.0, 0.0, 1.0) + sin(_time * 1.7) * 0.04
	_join(B.TAIL1, _g[B.HIPS] * _q(Vector3.UP, _swing_side.x * 0.6) * _q(Vector3.RIGHT, _lift.x * 0.3 - flutter * 0.4))
	_join(B.TAIL2, _g[B.TAIL1] * _q(Vector3.UP, _swing_side.x * 0.7 + flutter * 0.5) * _q(Vector3.RIGHT, _lift.x * 0.3 - flutter))

	# legs: planted on a gait cycle that runs in the direction of travel
	var travel := Vector3(_move.x, 0, _move.z)
	travel = travel / maxf(speed, 0.001)
	for i in 2:
		var side := 1.0 if i == 1 else -1.0
		var p := _phase + (PI if i == 1 else 0.0)
		var foot_rest := _rest[B.FOOT_R if i == 1 else B.FOOT_L]
		var foot := hips_turn * foot_rest
		var stride := (0.27 * run + 0.06 * walk)
		var up := maxf(0.0, -sin(p))
		foot += travel * cos(p) * stride
		foot.y += up * (0.2 * walk + 0.06 * run) - _squash.x * 0.02
		var toe := -up * 0.8 * walk + maxf(0.0, sin(p)) * cos(p) * 0.35 * run
		# in the air: one knee up, one leg trailing; falling spreads them
		var rising := clampf((actor.position.y - actor.last_pos.y) * Rules.TICK / Rules.JUMP + 0.4, 0.0, 1.0)
		var tuck := Vector3(side * 0.04, 0.26 if i == 0 else 0.11, -0.2 if i == 0 else 0.22)
		var reach_down := Vector3(side * 0.09, 0.05, -0.06 if i == 0 else 0.1)
		foot = foot.lerp(hips_turn * (foot_rest + reach_down.lerp(tuck, rising)), _air)
		toe = lerpf(toe, -0.6 if i == 1 else 0.15, _air)
		foot = foot.lerp(hips_turn * (foot_rest + Vector3(0, 0.12 + sin(_time * 4.0 + PI * i) * 0.09, cos(_time * 4.0 + PI * i) * 0.14)), _water * (1.0 - walk * 0.6))
		foot = foot.lerp(foot_rest + Vector3(side * 0.16, 0.05, -0.12), limp)
		var leg := B.LEG_R if i == 1 else B.LEG_L
		_reach(leg, foot, hips_turn * Vector3(side * 0.3, 0, -1))
		_g[leg + 2] = hips_turn * _q(Vector3.RIGHT, toe)

	_pose_arms(dt, run, walk, breath, limp, gun)
	_apply()

	# squash, the fall when knocked out, then shrinking away
	var s := clampf(_squash.x, -0.5, 0.8)
	var t := Transform3D(Basis.from_scale(Vector3(1.0 + s * 0.09, 1.0 - s * 0.11, 1.0 + s * 0.09)), Vector3.ZERO)
	if _dead >= 0.0:
		var fall := minf(_dead / 0.55, 1.0)
		var angle := fall * fall * 1.5 - (sin(clampf((_dead - 0.55) / 0.25, 0.0, 1.0) * PI) * 0.14)
		var shrink := 1.0 - smoothstep(1.2, 1.6, _dead)
		t = Transform3D(Basis(Vector3.RIGHT, angle).scaled(Vector3.ONE * maxf(shrink, 0.01)), Vector3(0, sin(angle) * 0.45 * shrink, sin(angle) * 0.2))
	_model.transform = Transform3D(t.basis, t.origin + Vector3(0, 0, _shy))

## Value of a hook swing: wind up to a, slash to b, settle back to rest.
func _swing_curve(a: float, b: float, rest: float) -> float:
	if _swing < 0.16:
		return lerpf(rest, a, smoothstep(0.0, 0.16, _swing))
	if _swing < 0.45:
		return lerpf(a, b, smoothstep(0.16, 0.45, _swing))
	return lerpf(b, rest, smoothstep(0.45, 1.0, _swing))

## How much of the way between two points in view space is free for a ball of this radius, 0..1.
func _free(from: Vector3, to: Vector3, radius: float) -> float:
	if not is_inside_tree():
		return 1.0
	_probe.radius = radius * _size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform.origin = global_transform * from
	q.motion = global_transform * to - q.transform.origin
	q.collision_mask = Rules.L_WORLD | Rules.L_PIECE
	return get_world_3d().direct_space_state.cast_motion(q)[0]

## Beak or tail against a wall: the whole bird shifts the other way.
func _keep_off(dt: float) -> void:
	var want := 0.0
	if _dead < 0.0:
		const R := 0.1
		var front := BEAK * (1.0 - _free(Vector3(0, 1.5 - _low * 0.54, 0), Vector3(0, 1.5 - _low * 0.54, R - BEAK), R))
		var rear := TAIL * (1.0 - _free(Vector3(0, 1.05 - _low * 0.3, 0), Vector3(0, 1.05 - _low * 0.3, TAIL - R), R))
		want = clampf(front - rear, -SHY, SHY)
	_shy = lerpf(_shy, want, 1.0 if _fresh else _ease(28.0, dt))

## Tips a barrel further until nothing is in its way, up to a limit. Returns the angle and how much is free then.
func _swing_clear(start: Vector3, barrel: Vector3, angle: float, limit: float) -> Vector2:
	var sign_of := -1.0 if limit < 0.0 else 1.0
	var free := 0.0
	for i in 5:
		angle = sign_of * minf(absf(angle), absf(limit))
		free = _free(start, start + _q(Vector3.RIGHT, angle) * barrel, GIRTH[_weapon] * 0.6)
		if free > 0.99 or absf(angle) >= absf(limit):
			break
		angle += sign_of * (0.06 + (1.0 - free) * 0.8)
	return Vector2(angle, free)

## Draws a weapon in and tips its barrel away from whatever is in front of it. Returns its new place.
func _dodge(at: Vector3, turn: Quaternion, dt: float) -> Transform3D:
	const R := 0.14
	const BACK := 0.4
	var shift := Vector3(0, 0, _shy)
	var along := turn * Vector3.FORWARD
	var length: float = -MUZZLE[_weapon].z * WEAPON_SIZE * (1.45 if _size < 1.0 else 1.0)
	# sideways first: the hand is as far out as the body is wide
	var mid := Vector3(0, at.y, 0)
	var side := at.x * _free(mid + shift, Vector3(at.x + 0.12, at.y, 0) + shift, R)
	_tuck = lerpf(_tuck, at.x - minf(side, at.x), _ease(28.0, dt))
	at.x -= _tuck
	var from := at - along * BACK + shift
	var reach := BACK + length
	var look := reach + 0.2 # sees a wall a little before the barrel gets there
	var free := look * _free(from, from + along * look, GIRTH[_weapon])
	var pull := 0.0
	var tip := 0.0
	if free < reach:
		pull = minf(reach - free, PULL)
		tip = acos(clampf((free - BACK + pull) / length, 0.0, 1.0))
		var rise := asin(clampf(along.y, -1.0, 1.0))
		var start := at + shift + Vector3(0, 0, pull)
		var up := _swing_clear(start, along * length, tip, maxf(1.5 - rise, 0.0))
		tip = up.x
		if _down or up.y < 0.95:
			var low := _swing_clear(start, along * length, -tip, -maxf(1.3 + rise, 0.0))
			_down = low.y > up.y
			if _down:
				tip = low.x
	else:
		_down = false
	# fast in, slow out, so that nothing pokes through and nothing trembles
	_pull = lerpf(_pull, pull, _ease(30.0 if pull > _pull else 9.0, dt))
	_tip = lerpf(_tip, tip, _ease(30.0 if absf(tip) > absf(_tip) else 9.0, dt))
	return Transform3D(Basis(_q(Vector3.RIGHT, _tip) * turn), at + Vector3(0, 0, _pull))

func _pose_arms(dt: float, run: float, walk: float, breath: float, limp: float, gun: bool) -> void:
	var weapon := _weapons[_weapon]
	var shoulder_y := _p[B.CHEST].y - _rest[B.CHEST].y
	var aim := _q(Vector3.RIGHT, _pitch)
	var pivot := Vector3(0.36, 1.2 + shoulder_y, -0.02).lerp(Vector3(0.36, 1.27 + shoulder_y, -0.02), _aim)
	var sway := Vector3(cos(_phase) * 0.02, sin(_phase * 2.0) * 0.025, 0) * run * (1.0 - _aim) + Vector3(0, breath * 0.008, 0)
	var turn := aim
	var at: Vector3
	var left: Vector3
	var right: Vector3
	if gun:
		var hold := Vector3(0.0, -0.06, -0.40).lerp(Vector3(-0.02, 0.0, -0.42), _aim)
		at = pivot + aim * (hold + Vector3(0, 0, _recoil.x * 0.17)) + sway
		turn = aim * _q(Vector3.RIGHT, _recoil.x * 0.34) * _q(Vector3.UP, 0.04 * (1.0 - _aim))
		at.y += _water * 0.12
		# reload: the weapon rolls inwards while the free hand fetches from the belt and slaps it home
		var roll := _reload_on
		turn = turn * _q(Vector3.BACK, roll * 0.75) * _q(Vector3.RIGHT, roll * (0.35 + sin(clampf((_reload - 0.72) / 0.28, 0.0, 1.0) * PI) * 0.35))
		at += Vector3(-0.08, -0.03, 0.05) * roll
		var clear := _dodge(at, turn, dt)
		at = clear.origin
		turn = clear.basis.get_rotation_quaternion()
		left = at + turn * FORE[_weapon] * WEAPON_SIZE
		var fetch := sin(clampf(_reload / 0.7, 0.0, 1.0) * PI)
		var load_at := at + turn * Vector3(-0.1, -0.08, -0.2)
		var belt := Vector3(-0.34, 0.9 + shoulder_y, -0.14)
		left = left.lerp(load_at.lerp(belt, fetch), roll * (1.0 - smoothstep(0.85, 1.0, _reload)))
		right = at
	else:
		var swinging := _swing < 1.0
		var carry_at := Vector3(0.53, 0.98 + shoulder_y, -0.22 + cos(_phase) * 0.22 * run)
		var tilt := 0.85 - cos(_phase) * 0.25 * run + _pitch * 0.3
		at = carry_at + sway
		if swinging:
			at.x = _swing_curve(0.5, 0.05, carry_at.x)
			at.y = _swing_curve(1.62, 1.0, carry_at.y) + _pitch * 0.3
			at.z = _swing_curve(0.05, -0.62, carry_at.z)
			tilt = _swing_curve(1.9, -0.55, tilt) + _pitch * 0.5
		turn = _q(Vector3.BACK, _swing_curve(-0.5, 0.5, 0.0) if swinging else -0.12) * _q(Vector3.RIGHT, tilt)
		if not swinging:
			var clear := _dodge(at, turn, dt)
			at = clear.origin
			turn = clear.basis.get_rotation_quaternion()
		right = at
		left = Vector3(-0.56, 0.92 + shoulder_y + breath * 0.01, -cos(_phase) * 0.34 * run - 0.06)
		left.y += absf(cos(_phase)) * 0.12 * run
	# drawing a weapon lifts it from below
	at.y -= _draw * _draw * 0.35
	right.y -= _draw * _draw * 0.35
	turn = turn * _q(Vector3.RIGHT, -_draw * 0.9)

	# one hand waves the new part into place
	var build := Vector3(-0.3, 1.38 + shoulder_y + sin(_time * 18.0) * 0.07 + _pitch * 0.4, -0.62)
	left = left.lerp(build, _gesture_w)
	# arms out for balance in the air; flung wide when knocked out
	if not gun:
		left = left.lerp(Vector3(-0.8, 1.35, -0.1), _air)
		left = left.lerp(Vector3(-0.7, 1.25 + sin(_time * 4.0) * 0.08, -0.2), _water)
	left = left.lerp(Vector3(-0.85, 1.55, 0.05), limp)
	right = right.lerp(Vector3(0.85, 1.55, 0.05), limp)
	at = at.lerp(right, limp)
	# both wings around an egg, or stretched out while laying one
	left = left.lerp(Vector3(-0.36, 0.88, -0.72), _hold).lerp(Vector3(-0.75, 0.85 + sin(_time * 30.0) * 0.03, -0.3), _squat)
	right = right.lerp(Vector3(0.36, 0.88, -0.72), _hold).lerp(Vector3(0.75, 0.85 - sin(_time * 30.0) * 0.03, -0.3), _squat)
	weapon.visible = _hold < 0.5 and _squat < 0.5

	for i in 2:
		var side := 1.0 if i == 1 else -1.0
		var arm := B.ARM_R if i == 1 else B.ARM_L
		var goal := right if i == 1 else left
		var from := _p[B.CHEST] + _g[B.CHEST] * (_rest[arm] - _rest[B.CHEST])
		# the wrist stops short so that the glove closes around the grip
		goal -= (goal - from).normalized() * 0.08
		_reach(arm, goal, _g[B.CHEST] * Vector3(side, -0.7, 0.45))
	weapon.transform = Transform3D(Basis(turn).scaled_local(Vector3.ONE * WEAPON_SIZE * (1.45 if _size < 1.0 else 1.0)), at)

func _apply() -> void:
	# a chick wears a hat that is far too big for it
	_hat.transform = Transform3D(Basis(_g[B.HEAD]).scaled_local(Vector3.ONE * (1.65 if _size < 1.0 else 1.0)), _p[B.HEAD] - _g[B.HEAD] * Vector3(0, 0.1 if _size < 1.0 else 0.0, 0))
	_glasses.transform = _hat.transform
	if _above.mesh:
		var over := Vector3(0, 0.84 + _lift_above + sin(_time * 2.2 + id) * 0.02, 0) * (1.4 if _size < 1.0 else 1.0)
		_above.transform = Transform3D(Basis(_g[B.HEAD] * _q(Vector3.UP, _time * 1.6)), _p[B.HEAD] + _g[B.HEAD] * over)
	if _shoes[0].mesh:
		for i in 2:
			var foot: int = [B.FOOT_L, B.FOOT_R][i]
			_shoes[i].transform = Transform3D(Basis(_g[foot]), _p[foot])
	for b in BONES.size():
		var up := _parent[b]
		var global := _g[b] * _rest_rot[b]
		var i := _index[b]
		if up < 0:
			_skeleton.set_bone_pose_rotation(i, global)
			_skeleton.set_bone_pose_position(i, _p[b])
		else:
			var inv := (_g[up] * _rest_rot[up]).inverse()
			_skeleton.set_bone_pose_rotation(i, inv * global)
			_skeleton.set_bone_pose_position(i, inv * (_p[b] - _p[up]))

## All contact shadows share one draw call, owned by whichever view is set up first.
func _make_blobs() -> void:
	if is_instance_valid(_blobs) and not _blobs.is_queued_for_deletion():
		return
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.5, 1.5)
	var mat := ShaderMaterial.new()
	mat.shader = BLOB
	quad.material = mat
	_blob_swarm = Swarm.new(quad, Rules.ACTORS, Rules.ACTORS, false, false) # all of size zero
	_blobs = _blob_swarm.node
	_blobs.top_level = true
	_blobs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blobs.custom_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 100, 400))
	add_child(_blobs)

func _place_blob(actor: Actor, at: Vector3) -> void:
	if shadowless or not is_instance_valid(_blobs) or not _blobs.visible:
		return
	var floor_at := at
	var normal := Vector3.UP
	var size := actor.size if actor.alive else (1.0 - clampf(_dead, 0.0, 1.0)) * actor.size
	if actor.in_water:
		size = 0.0
	elif actor.grounded:
		normal = actor.slope
	elif not _grounded and actor.is_inside_tree():
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 8.0, Rules.L_WORLD | Rules.L_PIECE)
		var hit := actor.get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			floor_at = hit.position
			normal = hit.normal
			size *= clampf(1.0 - (at.y - floor_at.y) / 9.0, 0.35, 1.0)
		else:
			size = 0.0
	var basis := Basis(Quaternion(Vector3.UP, normal.normalized())) * Basis.from_scale(Vector3.ONE * maxf(size, 0.0))
	_blob_swarm.place(id % Rules.ACTORS, Transform3D(basis, floor_at + normal * 0.06))
