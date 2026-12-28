extends SceneTree
## Plays the real game by script and measures what the eye would notice.
##   TW_HOME=/tmp/x OUT=/abs/folder tests/run.sh --resolution 1280x720 -s tests/play.gd -- --level=low --seed=7
var m: Node
var out := OS.get_environment("OUT")
var fails := 0

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func key(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = on
	Input.parse_input_event(e)

func shot(n: String) -> void:
	RenderingServer.force_draw() # a covered window is not drawn by itself
	if out: root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func wait(s: float) -> void:
	await create_timer(s).timeout

func go() -> void:
	await process_frame
	if not DisplayServer.window_can_draw(): print("note  window is covered, frame times mean nothing")
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await wait(1.5)
	await shot("1_home")
	m.play()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE # never take the user's mouse
	var me: Actor = m.session.me
	check("match runs", m.session.sim.running and m.input.active)
	await wait(1.0)
	await shot("2_start")
	await smoothness(me)
	await shot("3_run")
	me.timber = 500
	var had: int = m.session.sim.grid.pieces.size()
	key(KEY_Q, true); await wait(0.5); await shot("4_wall"); key(KEY_Q, false)
	key(KEY_E, true); await wait(0.5); key(KEY_E, false); await wait(0.4); await shot("5_ramp")
	check("building works", m.session.sim.grid.pieces.size() > had + 1)
	await fight(me)
	m.pause(); await wait(0.2)
	var t: float = m.session.sim.time
	await wait(0.4)
	check("pause stops time", m.session.sim.time == t)
	await shot("7_pause")
	m.resume(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await wait(0.2)
	check("resume", m.session.sim.time > t)
	me.armor = 0.0
	m.session.sim.damage(me, 9999.0, m.session.sim.actors[1])
	await wait(1.0); await shot("8_out")
	await wait(1.2)
	check("result shown", m.menus.visible and not m.input.active)
	await shot("9_result")
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	m.play(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await wait(1.0)
	var now := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	check("second match starts, nodes %d -> %d" % [nodes, now], m.session.me.alive and m.session.sim.running and now < nodes * 1.2)
	print("FAILED" if fails else "ALL OK")
	quit(fails)

## Runs straight ahead and looks at the camera in every drawn frame.
func smoothness(me: Actor) -> void:
	key(KEY_W, true)
	await wait(0.6)
	var last: Vector3 = m.camera.position
	var still := 0; var n := 0; var pops := 0; var arm := -1.0
	var speeds := PackedFloat32Array()
	var lt := Time.get_ticks_usec(); var t0 := lt
	while Time.get_ticks_usec() - t0 < 6_000_000:
		await process_frame
		var now := Time.get_ticks_usec(); var dt := (now - lt) / 1e6; lt = now
		var d: float = m.camera.position.distance_to(last); last = m.camera.position
		var a: float = m.camera.position.distance_to(me.last_pos.lerp(me.position, Engine.get_physics_interpolation_fraction()))
		if arm > 0 and absf(a - arm) > 0.3: pops += 1
		arm = a
		if me.position.distance_to(me.last_pos) > 0.08:
			n += 1; still += int(d < 0.0005); speeds.append(d / dt)
		else:
			m.input.yaw += 1.2 * dt
	key(KEY_W, false)
	var mean := 0.0
	for s in speeds: mean += s
	mean /= maxf(1, speeds.size())
	print("      %d frames running, mean camera speed %.1f m/s" % [n, mean])
	check("camera never freezes while running: %.1f %%" % (100.0 * still / maxf(1, n)), still < n * 0.02)
	check("no camera jumps: %d" % pops, pops == 0)

## Drops everyone near the player and measures the busiest moment.
func fight(me: Actor) -> void:
	var sim: MatchSim = m.session.sim
	for a in sim.actors:
		if a != me:
			var p := me.position + Vector3(cos(a.id) * 9, 0, sin(a.id) * 9)
			p.y = sim.island.height(p.x, p.z) + 1.0
			a.position = p; a.last_pos = p
	var ms := PackedFloat32Array(); var draws := 0; var tris := 0
	var lt := Time.get_ticks_usec(); var t0 := lt; var shot_done := false
	while Time.get_ticks_usec() - t0 < 6_000_000:
		me.hp = 100.0
		if fmod((Time.get_ticks_usec() - t0) / 1e6, 2.0) < 1.0: m.input._fire = true
		await process_frame
		var now := Time.get_ticks_usec(); ms.append((now - lt) / 1000.0); lt = now
		draws = maxi(draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		tris = maxi(tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		m.input.yaw += 0.3 / 120.0
		if not shot_done and now - t0 > 1_500_000:
			shot_done = true; await shot("6_fight"); lt = Time.get_ticks_usec()
	ms.sort()
	print("      fight on %s: median %.1f ms, 99%% %.1f ms, worst %.1f ms, draw calls %d, triangles %d" % [Quality.level, ms[ms.size() / 2], ms[int(ms.size() * 0.99)], ms[-1], draws, tris])
	if Quality.level == "low": check("budget low", draws <= 150 and tris <= 200000)
