extends SceneTree
## Contact sheets of every effect, or a stress run.
##   OUT=/abs/dir LEVEL=low tests/run.sh --resolution 1280x720 -s tests/fx.gd [-- name ...]
##   MODE=stress LEVEL=low tests/run.sh --resolution 1280x720 -s tests/fx.gd
const DT := 1.0 / 60.0
var fx: Fx
var cam: Camera3D
var spots := {}
var out_dir := "."

func _initialize() -> void: go()

func go() -> void:
	await process_frame
	var world := WorldEnvironment.new()
	world.environment = Look.make_environment()
	root.add_child(world)
	Quality.use(OS.get_environment("LEVEL") if OS.has_environment("LEVEL") else "high")
	Quality.apply_viewport(root)
	var sun := Look.make_sun()
	Quality.apply_sun(sun)
	Look.balance(sun, world.environment)
	root.add_child(sun)
	_scenery()
	cam = Camera3D.new()
	cam.fov = 50
	root.add_child(cam)
	cam.current = true
	fx = Fx.new()
	root.add_child(fx)
	fx.setup(func(id: int) -> Vector3: return spots.get(id, Vector3(0, 1.2, 0)))
	if OS.has_environment("OUT"):
		out_dir = OS.get_environment("OUT")
	if OS.get_environment("MODE") == "stress":
		await _stress()
	else:
		await _sheets()
	quit()

func _scenery() -> void:
	_box(Vector3(200, 1, 200), Vector3(0, -0.5, 0), Look.GRASS)
	_box(Vector3(2.0, 2.0, 0.4), Vector3(5.2, 1.0, -0.2), Look.WOOD)
	_box(Vector3(0.5, 4.0, 0.5), Vector3(-6, 2.0, -3), Look.WOOD_DARK)
	_box(Vector3(30, 8, 1), Vector3(0, 0, -30), Look.GRASS_DARK)

func _box(size: Vector3, at: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	m.position = at
	root.add_child(m)

func _look(from: Vector3, at: Vector3) -> void:
	cam.look_at_from_position(from, at)

func _shot() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

## One row: the effect at several ages.
func _row(start: Callable, times: Array, from: Vector3, at: Vector3, water := -100.0) -> Array:
	fx.setup(fx._muzzle)
	fx.set_tide(water)
	_look(from, at)
	fx.set_process(false)
	var row := []
	var t := 0.0
	await process_frame
	start.call()
	for want in times:
		fx.advance(want - t)
		t = want
		row.append(await _shot())
	return row

func _sheet(name: String, rows: Array) -> void:
	var w := 480
	var h := 270
	var sheet := Image.create(w * rows[0].size(), h * rows.size(), false, Image.FORMAT_RGB8)
	for j in rows.size():
		for i in rows[j].size():
			var im: Image = rows[j][i]
			im.convert(Image.FORMAT_RGB8)
			# centre crop to see the small things
			var c := im.get_region(Rect2i(im.get_width() / 4, im.get_height() / 4, im.get_width() / 2, im.get_height() / 2))
			c.resize(w - 4, h - 4)
			sheet.blit_rect(c, Rect2i(0, 0, w - 4, h - 4), Vector2i(i * w, j * h))
	sheet.save_png(out_dir + "/" + name + ".png")
	print("saved ", name)

func _sheets() -> void:
	var want := OS.get_cmdline_user_args()
	var side := Vector3(0.5, 2.0, 7.0)
	var mid := Vector3(0, 1.2, 0)
	spots = {0: Vector3(-2.2, 1.2, 0)}
	if want.is_empty() or "shots" in want:
		var rows := []
		for w in [1, 2, 3]:
			var ends := PackedVector3Array()
			for i in (9 if w == 2 else 1):
				ends.append(Vector3(14, 1.4, -2) + (Vector3(0, randf_range(-1.2, 1.2), randf_range(-1.2, 1.2)) if w == 2 else Vector3.ZERO))
			rows.append(await _row(func() -> void: fx.on_event({"type": "fire", "actor": 0, "weapon": w, "ends": ends}, 0), [0.012, 0.035, 0.09, 0.25], Vector3(-1.2, 1.9, 5.2), Vector3(-0.9, 1.2, 0)))
		# as the shooter sees it
		for w in [1, 2]:
			rows.append(await _row(func() -> void: fx.on_event({"type": "fire", "actor": 0, "weapon": w, "ends": PackedVector3Array([Vector3(6, 0.5, -12)])}, 0), [0.012, 0.035, 0.09, 0.25], Vector3(-3.4, 2.2, 3.0), Vector3(-1.4, 1.3, 0)))
		_sheet("shots", rows)
	if want.is_empty() or "impacts" in want:
		var rows := []
		for what in ["ground", "prop", "piece"]:
			var at := Vector3(0, 0.02, 0) if what == "ground" else Vector3(0, 1.0, 0)
			var n := Vector3.UP if what == "ground" else Vector3(0, 0, 1)
			rows.append(await _row(func() -> void: fx.on_event({"type": "impact", "at": at, "normal": n, "what": what, "by": 0}, 0), [0.03, 0.1, 0.22, 0.45], Vector3(1.4, 2.0, 4.2), Vector3(0, 0.8, 0)))
		_sheet("impacts", rows)
	if want.is_empty() or "hits" in want:
		var rows := []
		for head in [false, true]:
			rows.append(await _row(func() -> void: fx.on_event({"type": "hit", "actor": 1 if head else 3, "by": 0, "damage": 20.0, "head": head, "at": Vector3(0, 1.4, 0)}, 0), [0.02, 0.07, 0.18, 0.4], Vector3(0.8, 2.0, 4.6), mid))
		rows.append(await _row(func() -> void: fx.on_event({"type": "harvest", "prop": 1, "at": Vector3(0, 1.1, 0), "actor": 0, "amount": 24, "left": 3}, 0), [0.03, 0.12, 0.28, 0.5], Vector3(1.0, 2.6, 5.5), Vector3(0, 1.4, 0)))
		_sheet("hits", rows)
	if want.is_empty() or "building" in want:
		var rows := []
		var xf := Transform3D(Basis(), Vector3(0, 0, 0))
		for kind in [Rules.Kind.WALL, Rules.Kind.DECK]:
			rows.append(await _row(func() -> void: fx.on_event({"type": "built", "piece": 1, "kind": kind, "xf": xf, "actor": 0}, 0), [0.05, 0.14, 0.26, 0.42], Vector3(3.0, 4.5, 8.5), Vector3(0, 1.0, 0)))
		for kind in [Rules.Kind.WALL, Rules.Kind.RAMP]:
			rows.append(await _row(func() -> void:
				fx.on_event({"type": "built", "piece": 2, "kind": kind, "xf": xf, "actor": 0}, 0)
				fx.advance(2.0)
				fx.on_event({"type": "broken", "piece": 2}, 0), [0.05, 0.2, 0.55, 1.0], Vector3(5.0, 4.5, 9.0), Vector3(0, 1.0, 0)))
		_sheet("building", rows)
	if want.is_empty() or "loot" in want:
		var rows := []
		for loot in [{"type": "health", "amount": 45}, {"type": "armor", "amount": 50}, {"type": "weapon", "id": 3, "tier": 3}]:
			rows.append(await _row(func() -> void:
				fx.on_event({"type": "crate", "crate": 5, "at": Vector3.ZERO, "loot": loot}, 0)
				fx.on_event({"type": "pickup", "actor": 0, "crate": 5, "loot": loot}, 0), [0.08, 0.2, 0.34, 0.5], Vector3(1.0, 2.8, 5.5), Vector3(0, 1.0, 0)))
		_sheet("loot", rows)
	if want.is_empty() or "out" in want:
		spots = {2: Vector3(0, 1.2, 0)}
		var rows := []
		rows.append(await _row(func() -> void: fx.on_event({"type": "out", "actor": 2, "by": 0, "place": 5}, 0), [0.04, 0.16, 0.45, 1.0], Vector3(1.5, 3.5, 11), Vector3(0, 2.6, 0)))
		rows.append(await _row(func() -> void: fx.on_event({"type": "jump", "actor": 2}, 0), [0.04, 0.12, 0.22, 0.38], Vector3(1.0, 2.4, 4.5), Vector3(0, 0.3, 0)))
		spots = {2: Vector3(0, 1.3, 0)}
		rows.append(await _row(func() -> void: fx.splash(Vector3.ZERO), [0.05, 0.16, 0.3, 0.45], Vector3(1.0, 3.0, 6.0), Vector3(0, 0.6, 0), 0.02))
		rows.append(await _row(func() -> void: fx.on_event({"type": "over", "winner": 2}, 0), [0.15, 0.5, 1.1, 2.0], Vector3(1.0, 4.0, 12), Vector3(0, 2.6, 0)))
		_sheet("out", rows)

func _stress() -> void:
	_look(Vector3(0, 10, 20), Vector3(0, 1, 0))
	var rng := RandomNumberGenerator.new()
	for i in 8:
		spots[i] = Vector3(cos(TAU * i / 8), 0, sin(TAU * i / 8)) * 8.0 + Vector3(0, 1.2, 0)
	for i in 10:
		await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 30:
		await process_frame
	var base_draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var base_tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		await process_frame
	var idle := (Time.get_ticks_usec() - t0) / 200000.0
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var draws := 0
	var tris := 0
	var cpu := 0
	var worst := 0
	var worst_at := 0
	var frames := 0
	var elapsed := 0.0
	var next := []
	next.resize(8)
	next.fill(0.0)
	var piece := 0
	var alive := []
	var last := Time.get_ticks_usec()
	t0 = last
	while elapsed < 10.0:
		var t := Time.get_ticks_usec()
		for i in 8:
			if elapsed >= next[i]:
				var w: int = 1 + i % 3
				next[i] = elapsed + 1.0 / Rules.WEAPONS[w].rate
				var target: Vector3 = spots[(i + 3) % 8] + Vector3(rng.randfn(), rng.randfn() * 0.5, rng.randfn())
				var ends := PackedVector3Array()
				for p in (9 if w == 2 else 1):
					ends.append(target + Vector3(rng.randfn(0, 0.5), rng.randfn(0, 0.3), rng.randfn(0, 0.5)))
				fx.on_event({"type": "fire", "actor": i, "weapon": w, "ends": ends}, 0)
				for p in ends:
					var roll := rng.randf()
					if roll < 0.3:
						fx.on_event({"type": "hit", "actor": (i + 3) % 8, "by": i, "damage": 9.0, "head": roll < 0.05, "at": p}, 0)
					else:
						fx.on_event({"type": "impact", "at": Vector3(p.x, 0, p.z), "normal": Vector3.UP, "what": ["ground", "prop", "piece"][int(roll * 30) % 3], "by": i}, 0)
				if rng.randf() < 0.06:
					piece += 1
					alive.append(piece)
					fx.on_event({"type": "built", "piece": piece, "kind": 1 + piece % 3, "xf": Transform3D(Basis(), spots[i] - Vector3(0, 1.2, 0)), "actor": i}, 0)
				if alive.size() > 4:
					fx.on_event({"type": "broken", "piece": alive.pop_front()}, 0)
				if rng.randf() < 0.01:
					fx.on_event({"type": "out", "actor": i, "by": 0, "place": 3}, 0)
		cpu += Time.get_ticks_usec() - t
		await process_frame
		var now := Time.get_ticks_usec()
		if now - last > worst:
			worst = now - last
			worst_at = frames
		last = now
		elapsed = (now - t0) / 1000000.0
		frames += 1
		draws = maxi(draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		tris = maxi(tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if frames == int(400) and OS.has_environment("OUT"):
			(await _shot()).save_png(out_dir + "/stress.png")
			last = Time.get_ticks_usec() # saving is not part of the frame time
	print("level %s: scene alone %d draws %d tris, %.2f ms/frame" % [Quality.level, base_draws, base_tris, idle])
	print("stress: max %d draws, %d tris, avg %.2f ms/frame, worst %.1f ms (frame %d), events cpu %.1f ms per second" % [draws, tris, elapsed * 1000.0 / frames, worst / 1000.0, worst_at, cpu / 1000.0 / elapsed])
	print("nodes %d -> %d, objects %d -> %d" % [nodes, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), objects, Performance.get_monitor(Performance.OBJECT_COUNT)])
