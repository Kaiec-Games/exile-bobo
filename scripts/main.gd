extends Node3D
## Match flow, island, tide, loot and effects.

const HALF := 88.0
const STEP := 2.0
const TIERS := ["", "Tin", "Coral", "Pearl"]
const TIER_COL := [Color.WHITE, Color("b9c4c9"), Color("ff8b6b"), Color("cfe8ff")]
const CALM := 38.0
const RISE := 14.0
const NAMES := ["Brindle", "Osk", "Merrow", "Tansy", "Quill", "Bosun", "Fenn", "Pim", "Sorrel"]
const COLS := ["e2794f", "5aa9c9", "8fbf5a", "c77dc0", "e8c04f", "6f86d6", "d65f74", "57b99a"]

var fighters: Array[Fighter] = []
var player: Fighter
var pieces := {}
var crates: Array[Node3D] = []
var running := false
var tide := 0.0
var stage := 0
var phase_t := CALM
var rising := false
var tide_from := 0.0
var ground_top := 20.0
var placed := 0
var match_time := 0.0
var hud: Control
var cam: Camera3D
var noise := FastNoiseLite.new()
var arena: Node3D
var water: MeshInstance3D
var ghost: MeshInstance3D
var _players_3d: Array[AudioStreamPlayer3D] = []
var _snd_i := 0
var _tr_mat := {}
var _loot_t := 0.0
var _spect: Fighter
var auto := false

func _ready() -> void:
	randomize()
	Texts.install()
	Prefs.apply_sound()
	auto = OS.get_cmdline_user_args().has("--auto")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("3b6f8f")
	sm.sky_horizon_color = Color("f3c9a0")
	sm.ground_horizon_color = Color("e7b893")
	sm.ground_bottom_color = Color("28566a")
	sm.sun_angle_max = 12.0
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("a9b9cf")
	e.ambient_light_energy = 0.42
	e.fog_enabled = true
	e.fog_light_color = Color("e6bf9f")
	e.fog_density = 0.0028
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.9, 0)
	sun.light_color = Color("ffe2bd")
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	cam = Camera3D.new()
	cam.far = 420.0
	cam.fov = 70
	add_child(cam)
	water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(700, 700)
	pm.subdivide_width = 90
	pm.subdivide_depth = 90
	water.mesh = pm
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode cull_disabled, shadows_disabled;
varying vec3 wp;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; VERTEX.y+=sin(wp.x*0.22+TIME*1.3)*0.13+cos(wp.z*0.27+TIME)*0.13; }
void fragment(){ float w=sin(wp.x*0.7+TIME*1.1+sin(wp.z*0.5+TIME*0.6)*1.6)*cos(wp.z*0.62-TIME*0.8);
ALBEDO=mix(vec3(0.03,0.26,0.32),vec3(0.13,0.52,0.52),w*0.5+0.5)+vec3(0.32)*smoothstep(0.86,0.98,w); ROUGHNESS=0.25; SPECULAR=0.4; ALPHA=0.86; }"
	var wm := ShaderMaterial.new()
	wm.shader = sh
	water.material_override = wm
	add_child(water)
	ghost = MeshInstance3D.new()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.5, 1.0, 0.9, 0.28)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.material_override = gm
	ghost.visible = false
	add_child(ghost)
	for i in 14:
		var a := AudioStreamPlayer3D.new()
		a.unit_size = 14.0
		a.max_distance = 110.0
		add_child(a)
		_players_3d.append(a)
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = preload("res://scripts/hud.gd").new()
	hud.main = self
	cl.add_child(hud)
	build_island()
	if auto:
		start_match()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if hud:
			hud.go_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or (what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("mobile")):
		if hud:
			hud.pause()

## ---- island ----
func height(x: float, z: float) -> float:
	var r := Vector2(x, z).length() / 80.0
	var t := clampf(1.0 - r, 0.0, 1.0)
	var h := -5.0 + 27.0 * pow(t, 0.95) + noise.get_noise_2d(x, z) * 9.0 * smoothstep(0.0, 0.35, t)
	var f := fposmod(h, 3.0) / 3.0
	return lerpf(h, (floorf(h / 3.0) + smoothstep(0.2, 0.8, f)) * 3.0, 0.5)

func build_island() -> void:
	if arena:
		arena.queue_free()
	arena = Node3D.new()
	add_child(arena)
	fighters.clear()
	crates.clear()
	pieces.clear()
	noise.seed = randi()
	noise.frequency = 0.021
	var n := int(HALF * 2 / STEP)
	var hs := PackedFloat32Array()
	hs.resize((n + 1) * (n + 1))
	ground_top = -99.0
	for j in n + 1:
		for i in n + 1:
			var y := height(i * STEP - HALF, j * STEP - HALF)
			hs[j * (n + 1) + i] = y
			ground_top = maxf(ground_top, y)
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	for j in n:
		for i in n:
			var a := Vector3(i * STEP - HALF, hs[j * (n + 1) + i], j * STEP - HALF)
			var b := Vector3(a.x + STEP, hs[j * (n + 1) + i + 1], a.z)
			var c := Vector3(a.x, hs[(j + 1) * (n + 1) + i], a.z + STEP)
			var d := Vector3(a.x + STEP, hs[(j + 1) * (n + 1) + i + 1], a.z + STEP)
			for tri in [[a, b, c], [b, d, c]]:
				var nor: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
				var my: float = (tri[0].y + tri[1].y + tri[2].y) / 3.0
				var col := Color("ecd2a0") if my < 1.6 else (Color("8fae62") if my < 9 else (Color("c78f58") if my < 15 else Color("d8b9a8")))
				if nor.y < 0.78:
					col = Color("8d6f66")
				col = col.lightened(randf() * 0.07)
				for q in tri:
					v.append(q)
					nn.append(nor)
					cc.append(col)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = cc
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, Kit.mat())
	var mi := MeshInstance3D.new()
	mi.mesh = m
	arena.add_child(mi)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	cs.shape = m.create_trimesh_shape()
	sb.add_child(cs)
	arena.add_child(sb)
	for i in 105:
		var p := dry_point(0.6)
		if _near_spawn(p):
			continue
		_prop(["kelp", "kelp", "kelp", "wreck", "rock"][i % 5], p)
	tide = 0.0
	water.position.y = 0.0

## Keeps scenery out of the ring where the eight divers start.
func _near_spawn(p: Vector3) -> bool:
	for i in 8:
		var d := Vector2.from_angle(TAU * i / 8.0)
		var q := Vector2(p.x, p.z)
		if q.dot(d) > 30.0 and absf(q.cross(d)) < 5.5:
			return true
	return false

func _prop(kind: String, p: Vector3) -> void:
	var s := StaticBody3D.new()
	s.collision_layer = 1
	var cs := CollisionShape3D.new()
	if kind == "wreck":
		var b := BoxShape3D.new()
		b.size = Vector3(2.4, 1.8, 5.4)
		cs.shape = b
		cs.position.y = 0.9
	else:
		var c := CylinderShape3D.new()
		c.radius = 0.35 if kind == "kelp" else 1.35
		c.height = 5.0 if kind == "kelp" else 1.9
		cs.shape = c
		cs.position.y = c.height / 2 - 0.2
	s.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.prop(kind)
	s.add_child(mi)
	s.rotation.y = randf() * TAU
	arena.add_child(s)
	s.position = p - Vector3(0, 0.15, 0)
	if kind != "rock":
		s.set_meta("timber", 5)

func dry_point(margin := 2.5) -> Vector3:
	var best := Vector3(0, height(0, 0), 0)
	for i in 30:
		var p := Vector3(randf_range(-70, 70), 0, randf_range(-70, 70))
		p.y = height(p.x, p.z)
		if p.y > tide + margin:
			return p
		if p.y > best.y:
			best = p
	return best

func higher_ground(from: Vector3) -> Vector3:
	var best := from
	best.y = height(from.x, from.z)
	for r in [5.0, 10.0, 18.0]:
		for i in 10:
			var a: float = TAU * i / 10.0
			var p := from + Vector3(cos(a) * r, 0, sin(a) * r)
			p.y = height(p.x, p.z)
			if p.y > best.y:
				best = p
	return best

func nearest_crate(p: Vector3, limit: float) -> Node3D:
	var best: Node3D = null
	for c in crates:
		var d := p.distance_to(c.global_position)
		if d < limit and c.global_position.y > tide:
			limit = d
			best = c
	return best

## ---- match ----
func start_match() -> void:
	build_island()
	stage = 0
	phase_t = CALM
	rising = false
	match_time = 0.0
	placed = 0
	_spect = null
	var names := NAMES.duplicate()
	names.shuffle()
	for i in 8:
		var f := Fighter.new()
		f.setup(self, i == 0 and not auto, tr("You") if i == 0 and not auto else names[i], Color(COLS[i]))
		arena.add_child(f)
		var a := TAU * i / 8.0
		var p := Vector3.ZERO
		for r in [58.0, 50.0, 42.0, 34.0]:
			p = Vector3(cos(a) * r, 0, sin(a) * r)
			p.y = height(p.x, p.z)
			if p.y > 1.5:
				break
		f.global_position = p + Vector3.UP * 1.5
		f.yaw = atan2(p.x, p.z)
		fighters.append(f)
	player = fighters[0]
	for i in 26:
		spawn_crate(dry_point(1.0))
	running = true
	hud.show_game()

func roll_loot() -> Dictionary:
	var r := randf()
	if r < 0.46:
		return {"type": "weapon", "id": [1, 2, 2, 3][randi() % 4], "tier": 1 + int(randf() < 0.45) + int(randf() < 0.15)}
	if r < 0.66:
		return {"type": "shell"}
	if r < 0.8:
		return {"type": "mend"}
	return {"type": "timber"}

func spawn_crate(p: Vector3) -> void:
	var c := Node3D.new()
	var l := roll_loot()
	c.set_meta("loot", l)
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.prop("crate")
	c.add_child(mi)
	var orb := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.34
	tm.rings = 14
	tm.ring_segments = 6
	orb.mesh = tm
	orb.name = "orb"
	orb.position.y = 1.5
	var col: Color = {"shell": Color("63d2ff"), "mend": Color("8df07a"), "timber": Color("e0a35a")}.get(l.type, TIER_COL[l.get("tier", 0)])
	orb.material_override = Kit.glow(col)
	c.add_child(orb)
	arena.add_child(c)
	c.global_position = p
	crates.append(c)

func alive_count() -> int:
	var n := 0
	for f in fighters:
		if f.alive:
			n += 1
	return n

func on_out(f: Fighter, by: Fighter) -> void:
	var left := alive_count()
	if by:
		by.kills += 1
		if by == player:
			hud.feed(tr("You beat %s") % f.display_name)
		else:
			hud.feed(tr("%s beat %s") % [by.display_name, tr("you") if f == player else f.display_name])
	else:
		hud.feed(tr("The tide took %s") % (tr("you") if f == player else f.display_name))
	play("out", f.global_position, 0.0)
	puff(f.eye(), Color("ffe9a8"), 26)
	var p := f.global_position
	if p.y > tide:
		spawn_crate(p)
	f.visible = false
	f.collision_layer = 0
	f.collision_mask = 0
	if f == player:
		placed = left + 1
		_record()
		_spect = by if by and by.alive else null
	if auto:
		print("OUT %s by %s left=%d t=%.0f tide=%.1f stage=%d pieces=%d" % [f.display_name, by.display_name if by else "tide", left, match_time, tide, stage, pieces.size()])
	if left <= 1:
		running = false
		if player.alive:
			placed = 1
			_record()
		play("win" if player.alive else "tide", cam.global_position, 0.0)
		for q in fighters:
			if q.alive:
				hud.winner = q.display_name
				if auto:
					print("WINNER ", q.display_name, " t=", int(match_time))
					get_tree().quit()
		hud.show_end()
	elif f == player:
		hud.show_end()

func _record() -> void:
	if auto:
		return
	Prefs.put("matches", Prefs.value("matches", 0) + 1)
	if placed == 1:
		Prefs.put("wins", Prefs.value("wins", 0) + 1)

func _process(dt: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for c in crates:
		var o := c.get_node("orb") as Node3D
		o.rotation = Vector3(t * 1.4, t * 2.0, 0)
	if running:
		match_time += dt
		_tide(dt)
		_loot(dt)
	water.position.y = tide
	_camera(dt)

func _tide(dt: float) -> void:
	phase_t -= dt
	if rising:
		tide = lerpf(tide_from + 3.6, tide_from, clampf(phase_t / RISE, 0, 1))
		if phase_t <= 0:
			rising = false
			tide = tide_from + 3.6
			phase_t = maxf(CALM - stage * 6.0, 6.0)
	elif phase_t <= 0:
		rising = true
		stage += 1
		tide_from = tide
		phase_t = RISE
		play("tide", cam.global_position, 2.0)
		hud.toast(tr("The tide is rising!"))

func _loot(dt: float) -> void:
	_loot_t -= dt
	if _loot_t > 0:
		return
	_loot_t = 0.1
	for c in crates.duplicate():
		if c.global_position.y < tide - 1.0:
			crates.erase(c)
			c.queue_free()
			continue
		for f in fighters:
			if f.alive and f.global_position.distance_to(c.global_position) < 1.9:
				f.give(c.get_meta("loot"))
				crates.erase(c)
				c.queue_free()
				break

## ---- camera ----
func _camera(dt: float) -> void:
	if fighters.is_empty() or hud.screen == "menu":
		var a := Time.get_ticks_msec() * 0.00006
		cam.position = Vector3(cos(a) * 74, 25, sin(a) * 74)
		cam.look_at(Vector3(0, 9, 0))
		ghost.visible = false
		return
	var f := player
	if not player.alive or auto:
		if _spect == null or not _spect.alive:
			_spect = null
			for q in fighters:
				if q.alive:
					_spect = q
					break
		if _spect:
			f = _spect
	var b := Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, clampf(f.pitch, -1.35, 1.35))
	var head := f.global_position + Vector3(0, 1.75, 0)
	var zoom := f.aiming
	var side := head + b.x * (0.75 if not zoom else 0.6)
	var want := side + b.z * (3.7 if not zoom else 2.0) + Vector3(0, 0.35, 0)
	var q2 := PhysicsRayQueryParameters3D.create(head, want, 1 | 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(q2)
	if hit:
		want = head + (hit.position - head) * 0.88
	cam.global_position = want if f == player else cam.global_position.lerp(want, minf(1.0, 12 * dt))
	cam.global_basis = b
	var fov := 70.0
	if zoom:
		fov = 28.0 if f.weapon == 3 else 52.0
	cam.fov = lerpf(cam.fov, fov, minf(1.0, 14 * dt))
	ghost.visible = false
	if hud.ghost_kind != "" and player.alive and running:
		var g := player.build_target(hud.ghost_kind)
		if not g.is_empty():
			ghost.visible = true
			ghost.mesh = Kit.piece(hud.ghost_kind)
			ghost.global_transform = g.xf

## Ray from the crosshair, started level with the player so nothing behind them is hit.
func aim_ray() -> Array:
	var d := -cam.global_basis.z
	var o := cam.global_position
	return [o + d * maxf(0.0, (player.eye() - o).dot(d)), d]

## ---- pieces & effects ----
func place_piece(t: Dictionary) -> void:
	var p := Piece.new()
	p.main = self
	arena.add_child(p)
	p.build(t)
	pieces[p.key] = p
	play("build", p.global_position, -8.0)
	if pieces.size() > 420:
		remove_piece(pieces.values()[0])

func remove_piece(p: Piece) -> void:
	if pieces.get(p.key) == p:
		pieces.erase(p.key)
		puff(p.global_position + Vector3.UP * 1.2, Kit.SAIL, 14)
		play("chop", p.global_position, -4.0)
		p.queue_free()

func harvest(n: Node3D, at: Vector3) -> void:
	puff(at, Kit.WOOD2)
	var left: int = n.get_meta("timber") - 1
	n.set_meta("timber", left)
	if left <= 0:
		n.queue_free()

func play(s: String, at: Vector3, db := 0.0) -> void:
	var a := _players_3d[_snd_i]
	_snd_i = (_snd_i + 1) % _players_3d.size()
	a.stream = Kit.sound(s)
	a.volume_db = db
	a.pitch_scale = randf_range(0.93, 1.07)
	a.global_position = at
	a.play()

func tracer(a: Vector3, b: Vector3, c: Color) -> void:
	if a.distance_to(b) < 0.6:
		return
	if not _tr_mat.has(c):
		var m := Kit.glow(c.lightened(0.5), 2.0)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tr_mat[c] = m
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.box(Vector3(0.035, 0.035, 1))
	mi.material_override = _tr_mat[c]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena.add_child(mi)
	mi.global_position = (a + b) / 2
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.98 else Vector3.RIGHT
	mi.look_at(b, up)
	mi.scale.z = a.distance_to(b)
	get_tree().create_timer(0.05).timeout.connect(mi.queue_free)

func puff(at: Vector3, c: Color, n := 7) -> void:
	var p := CPUParticles3D.new()
	p.mesh = Kit.box(Vector3.ONE * 0.12)
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	p.material_override = m
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = n
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 80
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 5.0
	arena.add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(0.9).timeout.connect(p.queue_free)

func hit_marker(at: Vector3, d: float, crit: bool) -> void:
	hud.hits.append({"p": at, "t": 0.8, "d": roundi(d), "c": crit})
	hud.mark = 0.15
	play("hit", cam.global_position, -10.0)

func toast(s: String) -> void:
	hud.toast(s)
