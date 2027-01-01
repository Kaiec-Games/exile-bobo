class_name Actor
extends CharacterBody3D
## One fighter: state and rules, no picture, no sound, no input device.

var sim: MatchSim
var id := 0
var title := ""
var bot: Bot                # null for people
var cmd := Command.new()
var inbox: Inbox            # set for a player on another device: commands come from there

# state everybody may see
var last_pos := Vector3.ZERO # position, yaw and pitch one tick ago, for smooth drawing
var last_yaw := 0.0
var last_pitch := 0.0
var drift := Vector3.ZERO    # what is left of a correction from the network; only for drawing
var last_drift := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var hp := 100.0
var armor := 0.0
var weapon := Rules.Weapon.RATTLER
var aiming := false
var reloading := 0.0
var in_water := false
var grounded := false
var slope := Vector3.UP      # of what it stands on
var alive := true
var hatching := 0.0         # knocked out, but the egg hatches in this many seconds
var chick := false
var size := 1.0
var low := 0.0              # 0 standing to 1 ducking
var running := false
var safe := 0.0             # seconds without damage after hatching
var laying := 0.0           # seconds left of laying the egg
var egg: Egg
var held: Egg               # the egg in the wings, own or foreign
var kills := 0
var place := 0               # final rank, 0 while still in
# state only its owner needs
var timber := 100
var tiers := [1, 1, 0, 0, 0]
var ammo := [0, 28, 0, 0, 0]
var spare := 0              # sniper shots besides those loaded
var _egg_held := false
var _aim_held := false
var _shape := CollisionShape3D.new()
var _cool := 0.0
var _build_wait := 0.0
var _build_last := Rules.Kind.NONE

func _init() -> void:
	collision_layer = Rules.L_ACTOR
	collision_mask = Rules.L_WORLD | Rules.L_PIECE | Rules.L_ACTOR
	floor_max_angle = deg_to_rad(54)
	floor_snap_length = 0.45
	_shape.shape = CapsuleShape3D.new()
	add_child(_shape)
	_resize(1.0)

func _resize(s: float) -> void:
	size = s
	var cap := _shape.shape as CapsuleShape3D
	cap.radius = 0.42 * s
	cap.height = height()
	_shape.position.y = height() * 0.5

func height() -> float:
	return lerpf(Rules.HEIGHT, Rules.DUCK_HEIGHT, low) * size

## Goes down at once, but up only where there is room.
func _duck(dt: float) -> void:
	var want := 1.0 if cmd.has(Command.DUCK) and laying <= 0 else 0.0
	if want == low:
		return
	if want < low:
		var up := (Rules.HEIGHT - Rules.DUCK_HEIGHT) * low * size + 0.03
		if test_move(global_transform, Vector3(0, up, 0)):
			return
	low = move_toward(low, want, dt / Rules.DUCK_TIME)
	_resize(size)

func max_hp() -> float:
	return Rules.CHICK_HP if chick else 100.0

func max_armor() -> float:
	return Rules.CHICK_ARMOR if chick else 100.0

## Still in the match: on its feet or about to hatch.
func in_match() -> bool:
	return alive or hatching > 0

## Both wings are needed for something else.
func busy() -> bool:
	return held != null or laying > 0

func hatch_from(at: Vector3) -> void:
	alive = true
	hatching = 0.0
	chick = true
	safe = Rules.HATCH_SAFE
	low = 0.0
	_resize(Rules.CHICK_SIZE)
	hp = max_hp()
	armor = 0.0
	tiers = [1, 0, 0, 0, 0]
	ammo = [0, 0, 0, 0, 0]
	spare = 0
	weapon = Rules.Weapon.HOOK
	aiming = false
	reloading = 0.0
	collision_layer = Rules.L_ACTOR
	collision_mask = Rules.L_WORLD | Rules.L_PIECE | Rules.L_ACTOR
	global_position = at
	last_pos = at
	velocity = Vector3(0, 5.5, 0)

## On its feet and full size, as at the start.
func restore(to: Vector3) -> void:
	alive = true
	hatching = 0.0
	chick = false
	low = 0.0
	_resize(1.0)
	hp = max_hp()
	armor = 0.0
	collision_layer = Rules.L_ACTOR
	collision_mask = Rules.L_WORLD | Rules.L_PIECE | Rules.L_ACTOR
	global_position = to
	last_pos = to
	velocity = Vector3.ZERO

## Where to draw it between two ticks.
func shown(alpha: float) -> Vector3:
	return last_pos.lerp(position, alpha) + last_drift.lerp(drift, alpha)

## Everything the own device works out ahead of the host, to compare and to put right.
func core() -> Array:
	return [global_position, velocity, low, chick, alive, grounded, weapon, _cool, reloading, laying, spare, ammo.duplicate(),
		held.id if held else -1, _egg_held, tiers.duplicate()]

func set_core(k: Array) -> void:
	alive = k[4]
	collision_layer = Rules.L_ACTOR if alive else 0
	collision_mask = Rules.L_WORLD | Rules.L_PIECE | Rules.L_ACTOR if alive else 0
	chick = k[3]
	low = k[2]
	_resize(Rules.CHICK_SIZE if chick else 1.0)
	global_position = k[0]
	velocity = k[1]
	grounded = k[5]
	weapon = k[6]
	_cool = k[7]
	reloading = k[8]
	laying = k[9]
	spare = k[10]
	ammo = k[11].duplicate()
	held = sim.eggs[k[12]] if k[12] >= 0 else null
	_egg_held = k[13]
	tiers = k[14].duplicate()

static func same_core(a: Array, b: Array) -> bool:
	return a[0].distance_squared_to(b[0]) < 0.0004 and a[1].distance_squared_to(b[1]) < 0.04 and absf(a[2] - b[2]) < 0.01 \
		and absf(a[8] - b[8]) < 0.03 and absf(a[9] - b[9]) < 0.03 and a.slice(3, 5) == b.slice(3, 5) and a[6] == b[6] and a.slice(10, 13) == b.slice(10, 13) and a[14] == b[14]

## Body and size of a fighter that is only shown here.
func pose(to: Vector3, up: bool, small: bool, down: float) -> void:
	if up != alive:
		alive = up
		collision_layer = Rules.L_ACTOR if up else 0
		collision_mask = Rules.L_WORLD | Rules.L_PIECE | Rules.L_ACTOR if up else 0
	if small != chick or down != low:
		chick = small
		low = down
		_resize(Rules.CHICK_SIZE if small else 1.0)
	global_position = to

func eye() -> Vector3:
	return global_position + Vector3(0, (Rules.EYE - low * (Rules.HEIGHT - Rules.DUCK_HEIGHT)) * size, 0)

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
	safe = maxf(0.0, safe - dt)
	_use_egg(dt)
	if cmd.weapon >= 0 and not busy():
		_select(cmd.weapon)
	aiming = cmd.has(Command.AIM) and weapon not in [Rules.Weapon.HOOK, Rules.Weapon.BOMB] and not busy()
	if cmd.has(Command.AIM) and not _aim_held and weapon == Rules.Weapon.BOMB and not busy():
		sim.tell({"type": "trigger", "actor": id})
		sim.trigger(self)
		if not alive: # stood too close
			return
	_aim_held = cmd.has(Command.AIM)
	_duck(dt)
	in_water = global_position.y + 0.9 * size < sim.tide
	_walk(dt)
	if not alive:
		return
	if in_water:
		sim.damage(self, (3.0 + sim.stage * 1.5) * dt, null, true)
		if not alive:
			return
	_cool -= dt
	if reloading > 0:
		reloading -= dt
		if reloading <= 0:
			_fill()
	if busy():
		reloading = 0.0
		return
	if cmd.has(Command.RELOAD):
		_reload()
	if cmd.has(Command.FIRE) and _cool <= 0 and reloading <= 0:
		_attack()
	_build(dt)

func _fill() -> void:
	var need := maxi(Rules.WEAPONS[weapon].mag - ammo[weapon], 0)
	if weapon == Rules.Weapon.GLASS:
		need = mini(need, spare)
		spare -= need
	ammo[weapon] += need

## One button: let go of an egg, pick one up, take a bomb, or lay the own egg.
func _use_egg(dt: float) -> void:
	var pressed := cmd.has(Command.EGG) and not _egg_held
	_egg_held = cmd.has(Command.EGG)
	if laying > 0:
		laying -= dt
		if laying <= 0 or in_water:
			laying = 0.0
			sim.lay_egg(self)
	elif not pressed:
		return
	elif sim.guest and (held or sim.egg_near(global_position, Rules.EGG_REACH) or bomb_near()):
		return # the host decides who has an egg or a bomb
	elif held:
		held.put_down(forward() * 1.2 + velocity * 0.5)
	else:
		var near := sim.egg_near(global_position, Rules.EGG_REACH)
		var b := bomb_near()
		if b:
			sim.take_bomb(b, self)
		elif near:
			near.pick_up(self)
		elif can_lay():
			laying = Rules.LAY_TIME
			sim.tell({"type": "laying", "actor": id})

## The bomb the egg button would take now: within reach, in sight and closer than any egg. Null without room for one more.
func bomb_near() -> Bomb:
	if not alive or busy() or ammo[Rules.Weapon.BOMB] >= Rules.BOMB_MOST:
		return null
	var from := global_position + Vector3(0, 0.4, 0)
	var best: Bomb = null
	var reach := Rules.BOMB_REACH
	for b in sim.bombs:
		var d := b.global_position.distance_to(from)
		if d < reach:
			reach = d
			best = b
	if best == null:
		return null
	var g := sim.egg_near(global_position, Rules.EGG_REACH)
	if g and g.global_position.distance_to(from) < reach or sim.ray(eye(), best.global_position, Rules.L_WORLD | Rules.L_PIECE):
		return null
	return best

func can_lay() -> bool:
	return egg.state == Egg.State.UNLAID and grounded and not in_water and laying <= 0 and held == null

func _walk(dt: float) -> void:
	var speed := Rules.SPEED * (Rules.WATER_SPEED if in_water else (Rules.AIM_SPEED if aiming else 1.0))
	speed *= (Rules.CHICK_SPEED if chick else 1.0) * (Rules.CARRY_SPEED if held else 1.0)
	running = cmd.has(Command.RUN) and not cmd.has(Command.FIRE) and cmd.move.y > 0.3 and low <= 0.0 and not aiming and not in_water and not busy()
	speed *= Rules.RUN_SPEED if running else lerpf(1.0, Rules.DUCK_SPEED, low)
	var m := cmd.move.limit_length(1.0) if laying <= 0 else Vector2.ZERO
	var want := Basis(Vector3.UP, yaw) * Vector3(m.x, 0, -m.y) * speed
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(want, (60.0 if grounded else 28.0) * dt)
	velocity.x = flat.x
	velocity.z = flat.z
	if in_water:
		velocity.y = move_toward(velocity.y, 3.4 if cmd.has(Command.JUMP) else 0.9, 14.0 * dt)
	else:
		velocity.y -= Rules.GRAVITY * dt
		if cmd.has(Command.JUMP) and grounded and laying <= 0:
			velocity.y = Rules.JUMP
			sim.tell({"type": "jump", "actor": id})
	var falling := -velocity.y
	var above := not grounded
	move_and_slide()
	grounded = is_on_floor()
	if grounded:
		slope = get_floor_normal()
	_slip(want, dt)
	if falling > Rules.STOMP_SPEED and not chick:
		_stomp()
	var share := Rules.fall_share(falling) if above and grounded and global_position.y + 0.9 * size >= sim.tide else 0.0
	if share > 0.0:
		sim.fell(self, share)
	var lim := Island.HALF - 3.0
	global_position.x = clampf(global_position.x, -lim, lim)
	global_position.z = clampf(global_position.z, -lim, lim)

## Whoever small is under the feet of a falling dodo is flattened, and the dodo bounces.
func _stomp() -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var a := hit.get_collider() as Actor
		if a and a.chick and a.alive and a.safe <= 0 and hit.get_normal().y > 0.3:
			velocity.y = 6.5
			sim.tell({"type": "stomp", "actor": a.id, "by": id})
			sim.damage(a, 999.0, self)
			return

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
	sim.tell({"type": "weapon", "actor": id, "weapon": i})

func _reload() -> void:
	if weapon > 0 and weapon != Rules.Weapon.BOMB and reloading <= 0 and ammo[weapon] < Rules.WEAPONS[weapon].mag:
		if weapon == Rules.Weapon.GLASS and spare <= 0:
			return
		reloading = reload_time()
		sim.tell({"type": "reload", "actor": id, "time": reloading})

func reload_time() -> float:
	var t: float = Rules.WEAPONS[weapon].reload
	return t / Rules.TIER_FACTOR[tiers[weapon]] if weapon == Rules.Weapon.GLASS else t

func _attack() -> void:
	var w: Dictionary = Rules.WEAPONS[weapon]
	if weapon > 0 and ammo[weapon] <= 0:
		_reload()
		return
	_cool = 1.0 / w.rate
	if sim.quiet: # going over old commands again: only the numbers count
		if weapon > 0:
			ammo[weapon] -= 1
			if ammo[weapon] <= 0:
				_reload()
		return
	var dir := look_dir()
	var from := Rules.pivot(global_position, yaw, aiming, size, low) if bot == null else eye()
	if bot == null:
		# the shoulder may poke through a wall: then shoot from in front of the head instead
		var block := sim.ray(eye(), from, Rules.L_WORLD | Rules.L_PIECE, self)
		if block:
			from = eye()
	if weapon > 0:
		ammo[weapon] -= 1
	if weapon == Rules.Weapon.BOMB:
		sim.tell({"type": "fire", "actor": id, "weapon": weapon, "ends": PackedVector3Array()})
		sim.place_bomb(self, from)
		return
	var spread: float = w.spread * (0.45 if aiming else 1.0) * lerpf(1.0, Rules.DUCK_SPREAD, low) * (1.0 + Vector2(velocity.x, velocity.z).length() * 0.06)
	if weapon == Rules.Weapon.GLASS:
		spread = w.spread + Rules.GLASS_WALK * Vector2(velocity.x, velocity.z).length() / Rules.SPEED if aiming else Rules.GLASS_LOOSE
	var ends := PackedVector3Array()
	var hits := []
	var late := sim.rewind != null and cmd.seen >= 0
	for i in w.pellets:
		var d := (dir + Vector3(sim.rng.randfn(0, spread), sim.rng.randfn(0, spread), sim.rng.randfn(0, spread))).normalized()
		var to: Vector3 = from + d * w.range
		var hit := _first(from, to, Rules.L_WORLD | Rules.L_PIECE | Rules.L_EGG | Rules.L_BOMB, late)
		if weapon == Rules.Weapon.HOOK:
			hit = _swing(w.range, hit, late)
		ends.append(hit.position if hit else to)
		if hit:
			hits.append(hit)
	sim.tell({"type": "fire", "actor": id, "weapon": weapon, "ends": ends})
	for h in hits:
		sim.strike(self, h, w)
	if weapon > 0 and ammo[weapon] <= 0:
		_reload()

## What a line hits first. late: others stand where a player on another device saw them.
func _first(from: Vector3, to: Vector3, mask: int, late: bool) -> Dictionary:
	var hit := sim.ray(from, to, mask | (0 if late else Rules.L_ACTOR), self)
	if late:
		var body := sim.rewind.ray(self, sim.actors, from, hit.position if hit else to)
		hit = body if body else hit
	return hit

## The hook swings wide: a fighter beside the crosshair is hit, too, then something to harvest. Parts, eggs and bombs have
## to be aimed at, so that nobody breaks the own ones by accident.
func _swing(reach: float, straight: Dictionary, late: bool) -> Dictionary:
	var tree: bool = straight and straight.collider.has_meta("prop")
	if straight and not tree and not _is_ground(straight):
		return straight
	var timber_at := straight if tree else {}
	var from := eye() # from the middle, so that both sides reach equally far
	for side: float in [0.0] + Rules.HOOK_WIDE:
		for turn: float in ([0.0] if side == 0.0 else [side, -side]):
			for up: float in [-0.3, 0.0, 0.3, -0.65]:
				var d := -Rules.look_basis(yaw + turn, clampf(pitch + up, -1.5, 1.5)).z
				var hit := _first(from, from + d * reach, Rules.L_WORLD | Rules.L_PIECE, late)
				if hit and hit.collider is Actor:
					return hit
				if timber_at.is_empty() and hit and hit.collider.has_meta("prop"):
					timber_at = hit
	return timber_at if timber_at else straight

static func _is_ground(hit: Dictionary) -> bool:
	return not (hit.collider is Actor or hit.collider is Egg or hit.collider is Bomb or hit.collider is Piece or hit.collider.has_meta("prop"))

func _build(dt: float) -> void:
	if sim.guest:
		return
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
			sim.tell({"type": "no_timber", "actor": id})
		return
	var t := sim.grid.target(self, cmd.build, fresh)
	if t:
		timber -= Rules.BUILD_COST
		sim.grid.place(t, self)

## Applies a pickup and says what it became.
func take(l: Dictionary) -> Dictionary:
	match l.type:
		"weapon":
			if l.id == Rules.Weapon.BOMB:
				if ammo[l.id] >= Rules.BOMB_MOST:
					return {"type": "timber", "amount": add_timber(40)}
				tiers[l.id] = 1
				ammo[l.id] = mini(ammo[l.id] + Rules.WEAPONS[l.id].mag, Rules.BOMB_MOST)
				return l
			if l.id == Rules.Weapon.HORN and tiers[l.id] > 0 and ammo[l.id] < Rules.HORN_MOST:
				var was: int = ammo[l.id]
				ammo[l.id] = mini(was + Rules.WEAPONS[l.id].mag, Rules.HORN_MOST)
				var got := l.duplicate()
				if l.tier <= tiers[l.id]:
					got.more = ammo[l.id] - was
				tiers[l.id] = maxi(tiers[l.id], l.tier)
				return got
			if l.tier > tiers[l.id]:
				tiers[l.id] = l.tier
				ammo[l.id] = maxi(ammo[l.id], Rules.WEAPONS[l.id].mag)
				if l.id == Rules.Weapon.GLASS:
					spare = Rules.GLASS_SHOTS - ammo[l.id]
				return l
			if l.id == Rules.Weapon.GLASS and ammo[3] + spare < Rules.GLASS_SHOTS:
				spare = Rules.GLASS_SHOTS - ammo[3]
				return l
			return {"type": "timber", "amount": add_timber(40)}
		"armor":
			armor = minf(armor + 50, max_armor())
			return {"type": "armor", "amount": 50}
		"health":
			hp = minf(hp + 45, max_hp())
			return {"type": "health", "amount": 45}
	return {"type": "timber", "amount": add_timber(60)}

## Only so much can be carried. Returns what fitted.
func add_timber(n: int) -> int:
	var was := timber
	timber = clampi(timber + n, timber, maxi(timber, Rules.MAX_TIMBER))
	return timber - was
