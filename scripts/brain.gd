class_name Brain
extends RefCounted
## Bot decisions: loot, fight, and stay above the water.

var me: Fighter
var target: Fighter
var goal := Vector3.ZERO
var t_think := 0.0
var t_goal := 0.0
var t_build := 0.0
var strafe := 1.0
var seen := 0.0
var err := Vector3.ZERO
var skill := 0.5
var stuck := 0.0
var last := Vector3.ZERO
var visible := false

func _init(f: Fighter) -> void:
	me = f
	var level := 1 if f.main.auto else Prefs.choice("bots", 1, 3)
	skill = randf_range(0.25, 0.8) + [-0.2, 0.0, 0.2][level]
	t_think = randf() * 0.2

func on_hurt(by: Fighter) -> void:
	if target == null or randf() < 0.5:
		target = by
		seen = 0.0
	if t_build <= 0 and randf() < 0.25 + skill * 0.4:
		_face(by.global_position)
		me.try_build("wall")
		t_build = 1.6

func _face(p: Vector3) -> void:
	var d := p - me.global_position
	me.yaw = atan2(-d.x, -d.z)

func _sees(f: Fighter) -> bool:
	var q := PhysicsRayQueryParameters3D.create(me.eye(), f.global_position + Vector3(0, 1.1, 0), 1 | 2)
	return me.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func think(dt: float) -> void:
	t_think -= dt
	t_goal -= dt
	t_build -= dt
	if t_think <= 0:
		t_think = 0.18
		_decide()
	var p := me.global_position
	var danger: bool = p.y < me.main.tide + 2.2
	var peak: bool = me.main.ground_top < me.main.tide + 4.0
	me.want_fire = false
	var to := goal - p
	to.y = 0
	if target and visible:
		seen += dt
		var aim: Vector3 = target.global_position + Vector3(0, 1.0, 0) + err * maxf(0.45, 2.0 - seen * (0.25 + skill * 0.6))
		var d := aim - me.eye()
		me.yaw = lerp_angle(me.yaw, atan2(-d.x, -d.z), minf(1.0, (5.0 + skill * 7.0) * dt))
		me.pitch = lerpf(me.pitch, atan2(d.y, Vector2(d.x, d.z).length()), minf(1.0, 10.0 * dt))
		me.want_fire = seen > 1.0 - skill * 0.5 and fmod(seen, 1.9) < 1.15 and me.look_dir().angle_to(d) < 0.12
		if not danger:
			var side := me.flat_forward().cross(Vector3.UP) * strafe
			var dist := d.length()
			to = side + me.flat_forward() * (1.0 if dist > 22 else (-0.7 if dist < 7 else 0.0))
	else:
		seen = 0.0
		me.pitch = lerpf(me.pitch, 0.0, 4.0 * dt)
		if to.length() > 0.5:
			me.yaw = lerp_angle(me.yaw, atan2(-to.x, -to.z), minf(1.0, 7.0 * dt))
	if danger and peak and not me.in_water:
		# nothing left to climb: build upwards
		me.wish = me.flat_forward()
		if t_build <= 0:
			t_build = 0.32
			me.timber = maxi(me.timber, 20)
			if not me.try_build("ramp"):
				me.yaw += PI / 2
		return
	if me.in_water:
		me.want_jump = true
		if t_build <= 0:
			t_build = 0.9
			me.timber = maxi(me.timber, 10)
			me.try_build("ramp")
	me.wish = to.normalized() if to.length() > 0.8 else Vector3.ZERO
	# unstick
	if me.wish != Vector3.ZERO and p.distance_to(last) < 0.04:
		stuck += dt
		if stuck > 0.25:
			me.want_jump = true
		if stuck > 1.1:
			stuck = 0
			strafe = -strafe
			t_goal = 0
			if me.timber >= 30 and randf() < 0.6:
				me.try_build("ramp")
	else:
		stuck = maxf(0.0, stuck - dt)
	last = p

func _decide() -> void:
	var p := me.global_position
	if target and (not is_instance_valid(target) or not target.alive or p.distance_to(target.global_position) > 60):
		target = null
	var best: float = 24.0 + skill * 10.0 + me.main.stage * 4.0
	var pick: Fighter = null
	for f in me.main.fighters:
		if f != me and f.alive:
			var d := p.distance_to(f.global_position)
			if d < best and _sees(f):
				best = d
				pick = f
	if pick and (target == null or not _sees(target) or randf() < 0.05):
		if pick != target:
			seen = 0.0
		target = pick
	visible = target != null and _sees(target)
	if randf() < 0.12:
		strafe = -strafe
	if randf() < 0.3:
		err = Vector3(randfn(0, 1), randfn(0, 0.6), randfn(0, 1)) * (1.2 - skill)
	if visible:
		var dist := p.distance_to(target.global_position)
		if dist < 13 and me.tiers[2] > 0:
			me.select(2)
		elif dist > 34 and me.tiers[3] > 0:
			me.select(3)
		else:
			me.select(1)
	elif me.weapon > 0 and me.ammo[me.weapon] < Fighter.WEAPONS[me.weapon].mag * 0.5:
		me.reload()
	if t_goal > 0 and p.distance_to(goal) > 2.0:
		return
	t_goal = randf_range(4, 9)
	if p.y < me.main.tide + 3.5:
		goal = me.main.higher_ground(p)
		t_goal = 2.5
		return
	var c: Node3D = me.main.nearest_crate(p, 45.0)
	if c and randf() < 0.8:
		goal = c.global_position
	else:
		goal = me.main.dry_point()
