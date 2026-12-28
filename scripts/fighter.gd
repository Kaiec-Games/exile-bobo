class_name Fighter
extends CharacterBody3D
## A lantern-headed diver. The player and the bots share all rules; only who fills in the intent differs.

const WEAPONS := [
	{"name": "Hook", "dmg": 18.0, "rate": 2.2, "mag": 0, "pellets": 1, "spread": 0.0, "range": 3.4, "reload": 0.0, "snd": "chop"},
	{"name": "Rattler", "dmg": 10.0, "rate": 8.0, "mag": 28, "pellets": 1, "spread": 0.018, "range": 110.0, "reload": 1.7, "snd": "shot"},
	{"name": "Blunderhorn", "dmg": 9.0, "rate": 1.15, "mag": 5, "pellets": 9, "spread": 0.075, "range": 26.0, "reload": 2.3, "snd": "horn"},
	{"name": "Longglass", "dmg": 72.0, "rate": 0.75, "mag": 4, "pellets": 1, "spread": 0.002, "range": 220.0, "reload": 2.6, "snd": "glass"}]
const TIER_MULT := [0.0, 1.0, 1.2, 1.4]
const COST := 10
const SPEED := 7.0
const HURT := [0.6, 1.0, 1.35] # damage the player takes: easy, normal, hard

var main: Node3D
var is_player := false
var display_name := ""
var color := Color.WHITE
# intent
var wish := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var want_jump := false
var want_fire := false
var aiming := false
# state
var hp := 100.0
var shell := 0.0
var timber := 100
var tiers := [1, 1, 0, 0]
var ammo := [0, 28, 0, 0]
var weapon := 1
var cooldown := 0.0
var reloading := 0.0
var in_water := false
var alive := true
var kills := 0
var brain: RefCounted
var _walk := 0.0
var _body: Node3D
var _legs: Array[Node3D] = []
var _arm: Node3D
var _gun: MeshInstance3D
var _swing := 0.0

func setup(m: Node3D, player: bool, n: String, c: Color) -> void:
	main = m
	is_player = player
	display_name = n
	color = c
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	floor_max_angle = deg_to_rad(54)
	floor_snap_length = 0.45
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	_make_model()
	if not player:
		brain = Brain.new(self)

func _make_model() -> void:
	_body = Node3D.new()
	add_child(_body)
	var dark := color.darkened(0.45)
	var brass := Color("c9a04a")
	var torso := MeshInstance3D.new()
	torso.mesh = Kit.merge([
		[Kit.cyl(0.3, 0.42, 0.72, 10), Kit.at(0, 0.88, 0), color],
		[Kit.cyl(0.43, 0.43, 0.1, 10), Kit.at(0, 0.62, 0), dark],
		[Kit.cyl(0.36, 0.36, 0.09, 10), Kit.at(0, 1.25, 0), brass],
		[Kit.cyl(0.2, 0.33, 0.16, 6), Kit.at(0, 1.82, 0), brass],
		[Kit.cyl(0.05, 0.05, 0.16, 6), Kit.at(0, 1.95, 0), dark],
		[Kit.box(Vector3(0.44, 0.5, 0.2)), Kit.at(0, 0.95, 0.4), dark]])
	_body.add_child(torso)
	var lamp := MeshInstance3D.new()
	lamp.mesh = Kit.cyl(0.27, 0.27, 0.46, 6)
	lamp.position.y = 1.52
	lamp.material_override = Kit.glow(color.lerp(Color("ffe9a8"), 0.7))
	_body.add_child(lamp)
	for s in [-1, 1]:
		var l := Node3D.new()
		l.position = Vector3(s * 0.18, 0.55, 0)
		var lm := MeshInstance3D.new()
		lm.mesh = Kit.merge([[Kit.cyl(0.11, 0.13, 0.45, 7), Kit.at(0, -0.22, 0), dark], [Kit.box(Vector3(0.24, 0.14, 0.4)), Kit.at(0, -0.48, -0.07), Color("37424c")]])
		l.add_child(lm)
		_body.add_child(l)
		_legs.append(l)
	_arm = Node3D.new()
	_arm.position = Vector3(0.42, 1.12, 0)
	_body.add_child(_arm)
	var am := MeshInstance3D.new()
	am.mesh = Kit.merge([[Kit.cyl(0.09, 0.1, 0.5, 7), Kit.at(0, 0, -0.25, Vector3(PI / 2, 0, 0)), dark]])
	_arm.add_child(am)
	_gun = MeshInstance3D.new()
	_gun.position = Vector3(0, 0.05, -0.5)
	_arm.add_child(_gun)
	_gun.mesh = Kit.gun(weapon)

func eye() -> Vector3:
	return global_position + Vector3(0, 1.55, 0)

func flat_forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

func look_dir() -> Vector3:
	return (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)) * Vector3.FORWARD

func _physics_process(dt: float) -> void:
	if not alive or not main.running:
		return
	if brain:
		brain.think(dt)
	in_water = global_position.y + 0.9 < main.tide
	var sp := SPEED * (0.5 if in_water else (0.6 if aiming else 1.0))
	var h := Vector3(velocity.x, 0, velocity.z).move_toward(wish.limit_length(1.0) * sp, (60.0 if is_on_floor() else 28.0) * dt)
	velocity.x = h.x
	velocity.z = h.z
	if in_water:
		velocity.y = move_toward(velocity.y, 3.4 if want_jump else 0.9, 14.0 * dt)
		hurt((3.0 + main.stage * 1.5) * dt, null, true)
	else:
		velocity.y -= 24.0 * dt
		if want_jump and is_on_floor():
			velocity.y = 9.4
	want_jump = false
	if not alive:
		return
	move_and_slide()
	var lim: float = main.HALF - 3.0
	global_position.x = clampf(global_position.x, -lim, lim)
	global_position.z = clampf(global_position.z, -lim, lim)
	# weapon
	cooldown -= dt
	if reloading > 0:
		reloading -= dt
		if reloading <= 0:
			ammo[weapon] = WEAPONS[weapon].mag
	if want_fire and cooldown <= 0 and reloading <= 0:
		_attack()
	_animate(dt)

func _animate(dt: float) -> void:
	_body.rotation.y = lerp_angle(_body.rotation.y, yaw, minf(1.0, 16.0 * dt))
	var s := Vector2(velocity.x, velocity.z).length()
	_walk += s * dt * 1.7
	var amp := minf(s / SPEED, 1.0) * 0.8
	if not is_on_floor():
		amp = 0.35
	_legs[0].rotation.x = sin(_walk) * amp
	_legs[1].rotation.x = -sin(_walk) * amp
	_body.position.y = absf(sin(_walk)) * 0.05 * amp
	_swing = move_toward(_swing, 0.0, dt * 5.0)
	_arm.rotation.x = pitch + (-_swing * 1.3 if weapon == 0 else _swing * 0.25) - (0.7 if reloading > 0 else 0.0)

func select(i: int) -> void:
	if i == weapon or tiers[i] == 0:
		return
	weapon = i
	reloading = 0.0
	cooldown = 0.25
	_gun.mesh = Kit.gun(i)

func reload() -> void:
	if weapon > 0 and reloading <= 0 and ammo[weapon] < WEAPONS[weapon].mag:
		reloading = WEAPONS[weapon].reload

func _attack() -> void:
	var w: Dictionary = WEAPONS[weapon]
	if weapon > 0 and ammo[weapon] <= 0:
		reload()
		return
	cooldown = 1.0 / w.rate
	_swing = 1.0
	var from := eye()
	var dir := look_dir()
	if is_player:
		var r: Array = main.aim_ray()
		from = r[0]
		dir = r[1]
	if weapon > 0:
		ammo[weapon] -= 1
	main.play(w.snd, eye(), -6.0 if is_player else -2.0)
	var spread: float = w.spread * (0.45 if aiming else 1.0) * (1.0 + Vector2(velocity.x, velocity.z).length() * 0.06)
	var reach: float = w.range + (from.distance_to(eye()) if is_player else 0.0)
	var muzzle := _gun.global_position - _gun.global_basis.z * 0.7
	for i in w.pellets:
		var d := (dir + Vector3(randfn(0, spread), randfn(0, spread), randfn(0, spread))).normalized()
		var q := PhysicsRayQueryParameters3D.create(from, from + d * reach, 1 | 2 | 4, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var end: Vector3 = hit.position if hit else from + d * reach
		if weapon > 0:
			main.tracer(muzzle, end, color)
		if hit:
			_apply_hit(hit, w)
	if weapon > 0 and ammo[weapon] <= 0:
		reload()

func _apply_hit(hit: Dictionary, w: Dictionary) -> void:
	var o: Object = hit.collider
	var dmg: float = w.dmg * TIER_MULT[tiers[weapon]] * (1.0 if is_player else 0.6)
	if o is Fighter:
		var f := o as Fighter
		var lamp: bool = hit.position.y > f.global_position.y + 1.32
		var total := dmg * (1.5 if lamp else 1.0)
		if is_player:
			main.hit_marker(hit.position, total, lamp)
		f.hurt(total, self)
	elif o is Piece:
		(o as Piece).hurt(dmg * (2.6 if weapon == 0 else 1.0))
		main.puff(hit.position, Kit.SAIL)
	elif weapon == 0 and o.has_meta("timber"):
		timber = mini(timber + 24, 500)
		main.harvest(o as Node3D, hit.position)
		if is_player:
			main.toast(tr("+%d timber") % 24)
	else:
		main.puff(hit.position, Color("cbbf9d"))

func hurt(d: float, by: Fighter, water := false) -> void:
	if not alive or not main.running:
		return
	if not water:
		if is_player and by:
			d *= HURT[Prefs.choice("bots", 1, 3)]
		var s := minf(shell, d)
		shell -= s
		d -= s
	hp -= d
	if brain and by:
		brain.on_hurt(by)
	if is_player and not water:
		main.play("hurt", eye(), -4.0)
		main.hud.flash = 1.0
	if hp <= 0:
		hp = 0
		alive = false
		main.on_out(self, by)

## ---- building ----
func _under() -> Piece:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.6, global_position + Vector3.DOWN * 1.0, 2)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.collider as Piece if h else null

func build_target(kind: String) -> Dictionary:
	var f := flat_forward()
	var d := Vector2i(int(signf(f.x)), 0) if absf(f.x) > absf(f.z) else Vector2i(0, int(signf(f.z)))
	var p := global_position
	var c := Vector2i(floori(p.x / 4.0), floori(p.z / 4.0))
	var q := snappedf(p.y, 1.5)
	var under := _under()
	var on_ramp: bool = under != null and under.kind == "ramp"
	if under != null and under.kind == "deck":
		q = under.base
	var mid := Vector2((c.x + 0.5) * 4.0, (c.y + 0.5) * 4.0)
	match kind:
		"wall":
			var gap := 2.0 - (Vector2(p.x, p.z) - mid).dot(Vector2(d))
			if gap < 0.8:
				c += d
			var e := c * 2 + d # edge id: midpoint between two cells
			for tier in 3:
				var b := q + tier * 3.0
				var k := "w%d_%d_%d" % [e.x, e.y, roundi(b * 2)]
				if not main.pieces.has(k):
					var pos := Vector3((c.x + 0.5) * 4.0 + d.x * 2.0, b, (c.y + 0.5) * 4.0 + d.y * 2.0)
					return {"kind": kind, "key": k, "cell": c, "base": b, "dir": d, "xf": Transform3D(Basis(Vector3.UP, PI / 2 if d.x != 0 else 0.0), pos)}
			return {}
		"ramp":
			var b2 := q
			if on_ramp and under.dir == d:
				c = under.cell + d
				b2 = under.base + 3.0
			else:
				c += d
			return _cell_target(kind, c, b2, d)
		_:
			var b3 := q
			if on_ramp:
				c = under.cell + d
				b3 = under.base + (3.0 if under.dir == d else 0.0)
			elif pitch > 0.45:
				b3 = q + 3.0
			else:
				c += d
			return _cell_target(kind, c, b3, d)

func _cell_target(kind: String, c: Vector2i, b: float, d: Vector2i) -> Dictionary:
	var k := "%s%d_%d_%d" % [kind[0], c.x, c.y, roundi(b * 2)]
	if main.pieces.has(k):
		return {}
	var rot := atan2(-d.x, -d.y)
	return {"kind": kind, "key": k, "cell": c, "base": b, "dir": d, "xf": Transform3D(Basis(Vector3.UP, rot), Vector3((c.x + 0.5) * 4.0, b, (c.y + 0.5) * 4.0))}

func try_build(kind: String) -> bool:
	if not alive or timber < COST:
		if is_player and alive:
			main.toast(tr("Not enough timber: use the hook on kelp and wrecks"))
			main.play("dry", eye(), -8.0)
		return false
	var t := build_target(kind)
	if t.is_empty():
		return false
	timber -= COST
	main.place_piece(t)
	return true

func give(l: Dictionary) -> void:
	var msg := ""
	match l.type:
		"weapon":
			if l.tier > tiers[l.id]:
				tiers[l.id] = l.tier
				ammo[l.id] = WEAPONS[l.id].mag
				msg = "%s · %s" % [tr(WEAPONS[l.id].name), tr(main.TIERS[l.tier])]
				if brain and weapon == 1 and l.id == 3:
					select(3)
			else:
				timber = mini(timber + 40, 500)
				msg = tr("+%d timber") % 40
		"shell":
			shell = minf(shell + 50, 100)
			msg = tr("+%d armor") % 50
		"mend":
			hp = minf(hp + 45, 100)
			msg = tr("+%d health") % 45
		"timber":
			timber = mini(timber + 60, 500)
			msg = tr("+%d timber") % 60
	if is_player:
		main.toast(msg)
	main.play("loot", eye(), -8.0)
