class_name Actor
extends CharacterBody3D
## One fighter: state and rules, no picture, no sound, no input device.

var sim: MatchSim
var id := 0
var title := ""
var bot: Bot                # null for people
var cmd := Command.new()

# state everybody may see
var last_pos := Vector3.ZERO # position, yaw and pitch one tick ago, for smooth drawing
var last_yaw := 0.0
var last_pitch := 0.0
var yaw := 0.0
var pitch := 0.0
var hp := 100.0
var armor := 0.0
var weapon := Rules.Weapon.RATTLER
var aiming := false
var reloading := 0.0
var in_water := false
var alive := true
var kills := 0
var place := 0               # final rank, 0 while still in
# state only its owner needs
var timber := 100
var tiers := [1, 1, 0, 0]
var ammo := [0, 28, 0, 0]
var _cool := 0.0
var _build_wait := 0.0
var _build_last := Rules.Kind.NONE

func _init() -> void:
	collision_layer = Rules.L_ACTOR
	collision_mask = Rules.L_WORLD | Rules.L_PIECE | Rules.L_ACTOR
	floor_max_angle = deg_to_rad(54)
	floor_snap_length = 0.45
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)

func eye() -> Vector3:
	return global_position + Vector3(0, Rules.EYE, 0)

func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

func look_dir() -> Vector3:
	return -Rules.look_basis(yaw, pitch).z

func step(dt: float) -> void:
	last_pos = global_position
	last_yaw = yaw
	last_pitch = pitch
	yaw = cmd.yaw
	pitch = clampf(cmd.pitch, -1.35, 1.35)
	if cmd.weapon >= 0:
		_select(cmd.weapon)
	aiming = cmd.has(Command.AIM) and weapon != Rules.Weapon.HOOK
	in_water = global_position.y + 0.9 < sim.tide
	_walk(dt)
	if in_water:
		sim.damage(self, (3.0 + sim.stage * 1.5) * dt, null, true)
		if not alive:
			return
	_cool -= dt
	if reloading > 0:
		reloading -= dt
		if reloading <= 0:
			ammo[weapon] = Rules.WEAPONS[weapon].mag
	if cmd.has(Command.RELOAD):
		_reload()
	if cmd.has(Command.FIRE) and _cool <= 0 and reloading <= 0:
		_attack()
	_build(dt)

func _walk(dt: float) -> void:
	var speed := Rules.SPEED * (Rules.WATER_SPEED if in_water else (Rules.AIM_SPEED if aiming else 1.0))
	var m := cmd.move.limit_length(1.0)
	var want := Basis(Vector3.UP, yaw) * Vector3(m.x, 0, -m.y) * speed
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(want, (60.0 if is_on_floor() else 28.0) * dt)
	velocity.x = flat.x
	velocity.z = flat.z
	if in_water:
		velocity.y = move_toward(velocity.y, 3.4 if cmd.has(Command.JUMP) else 0.9, 14.0 * dt)
	else:
		velocity.y -= Rules.GRAVITY * dt
		if cmd.has(Command.JUMP) and is_on_floor():
			velocity.y = Rules.JUMP
			sim.event.emit({"type": "jump", "actor": id})
	move_and_slide()
	_slip(want, dt)
	var lim := Island.HALF - 3.0
	global_position.x = clampf(global_position.x, -lim, lim)
	global_position.z = clampf(global_position.z, -lim, lim)

## Trunks stop a fighter who runs straight at them. Nobody wants that, so push gently past.
func _slip(want: Vector3, dt: float) -> void:
	if not is_on_wall() or want == Vector3.ZERO:
		return
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_collider() is Node and hit.get_collider().has_meta("round"):
			var n := hit.get_normal()
			n.y = 0.0
			if want.dot(n) < 0:
				var side := n.normalized().cross(Vector3.UP)
				move_and_collide(side * (1.0 if side.dot(want) >= 0 else -1.0) * want.length() * 0.6 * dt)
			return

func _select(i: int) -> void:
	if i == weapon or tiers[i] == 0:
		return
	weapon = i as Rules.Weapon
	reloading = 0.0
	_cool = 0.25
	sim.event.emit({"type": "weapon", "actor": id, "weapon": i})

func _reload() -> void:
	if weapon > 0 and reloading <= 0 and ammo[weapon] < Rules.WEAPONS[weapon].mag:
		reloading = Rules.WEAPONS[weapon].reload
		sim.event.emit({"type": "reload", "actor": id, "time": reloading})

func _attack() -> void:
	var w: Dictionary = Rules.WEAPONS[weapon]
	if weapon > 0 and ammo[weapon] <= 0:
		_reload()
		return
	_cool = 1.0 / w.rate
	var dir := look_dir()
	var from := Rules.pivot(global_position, yaw, aiming) if bot == null else eye()
	if bot == null:
		# the shoulder may poke through a wall: then shoot from in front of the head instead
		var block := sim.ray(eye(), from, Rules.L_WORLD | Rules.L_PIECE, self)
		if block:
			from = eye()
	if weapon > 0:
		ammo[weapon] -= 1
	var spread: float = w.spread * (0.45 if aiming else 1.0) * (1.0 + Vector2(velocity.x, velocity.z).length() * 0.06)
	var ends := PackedVector3Array()
	var hits := []
	for i in w.pellets:
		var d := (dir + Vector3(sim.rng.randfn(0, spread), sim.rng.randfn(0, spread), sim.rng.randfn(0, spread))).normalized()
		var to: Vector3 = from + d * w.range
		var hit := sim.ray(from, to, Rules.L_WORLD | Rules.L_PIECE | Rules.L_ACTOR, self)
		ends.append(hit.position if hit else to)
		if hit:
			hits.append(hit)
	sim.event.emit({"type": "fire", "actor": id, "weapon": weapon, "ends": ends})
	for h in hits:
		sim.strike(self, h, w)
	if weapon > 0 and ammo[weapon] <= 0:
		_reload()

func _build(dt: float) -> void:
	_build_wait -= dt
	if cmd.build == Rules.Kind.NONE:
		_build_last = Rules.Kind.NONE
		return
	if cmd.build == _build_last and _build_wait > 0:
		return
	var fresh := cmd.build != _build_last
	_build_last = cmd.build
	_build_wait = Rules.BUILD_REPEAT
	if timber < Rules.BUILD_COST:
		if fresh:
			sim.event.emit({"type": "no_timber", "actor": id})
		return
	var t := sim.grid.target(self, cmd.build, fresh)
	if t:
		timber -= Rules.BUILD_COST
		sim.grid.place(t, self)

## Applies a pickup and says what it became.
func take(l: Dictionary) -> Dictionary:
	match l.type:
		"weapon":
			if l.tier > tiers[l.id]:
				tiers[l.id] = l.tier
				ammo[l.id] = Rules.WEAPONS[l.id].mag
				return l
			timber = mini(timber + 40, Rules.MAX_TIMBER)
			return {"type": "timber", "amount": 40}
		"armor":
			armor = minf(armor + 50, 100)
			return {"type": "armor", "amount": 50}
		"health":
			hp = minf(hp + 45, 100)
			return {"type": "health", "amount": 45}
	timber = mini(timber + 60, Rules.MAX_TIMBER)
	return {"type": "timber", "amount": 60}
