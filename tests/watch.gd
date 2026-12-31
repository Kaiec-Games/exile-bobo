extends SceneTree
## Out in a match in the local network: watching the others, choosing whom, and the result only at the end.
##   TW_HOME=/tmp/x OUT=/abs/folder tests/run.sh --resolution 1280x720 -s tests/watch.gd -- --level=low [--touch]
var m: Node
var out := OS.get_environment("OUT")
var fails := 0

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func wait(s: float) -> void: await create_timer(s).timeout

func shot(n: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless": return
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func send(e: InputEvent) -> void:
	for on in [true, false]:
		e.pressed = on
		Input.parse_input_event(e.duplicate())
		await wait(0.06)

func click(b: MouseButton) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	await send(e)

func tap(at: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.position = root.get_final_transform() * at
	await send(e)

func other(finger: String, mouse: MouseButton) -> void:
	if Device.touch: await tap(m._pad.centre(finger))
	else: await click(mouse)

func go() -> void:
	await process_frame
	var fingers := OS.get_cmdline_user_args().has("--touch")
	Prefs.put("lan_bots", true)
	Prefs.put("language", "de")
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await wait(1.0)
	m.lan.host()
	m.play()
	await wait(1.5)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var sim: MatchSim = m.session.sim
	var me: Actor = m.session.me
	check("eight in the match", sim.running and sim.actors.size() == 8)
	for a in sim.actors: # nobody else is knocked out by chance
		a.bot = null
		a.cmd = Command.new()
	var matches: int = Prefs.value("matches", 0)
	sim.damage(me, 9999.0, sim.actors[3])
	await wait(2.2)
	m._use_touch(fingers) # a real key or click on this computer may have changed it
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	check("out, no result yet, watching the one who did it", not me.alive and not m.menus.visible and m.watched == sim.actors[3] and m.input.active)
	check("counted once", Prefs.value("matches", 0) == matches + 1)
	await shot("watch_1")
	var pad: TouchPad = m._pad
	check("touch controls %s" % pad.visible, pad.visible == fingers)
	await other("next", MOUSE_BUTTON_LEFT)
	check("next one", m.watched.id == 4)
	await other("prev", MOUSE_BUTTON_RIGHT); await other("prev", MOUSE_BUTTON_RIGHT)
	check("back twice", m.watched.id == 2)
	await other("prev", MOUSE_BUTTON_RIGHT); await other("prev", MOUSE_BUTTON_RIGHT)
	check("round the end, never oneself: %d" % m.watched.id, m.watched.id == 7)
	if not fingers:
		var j := InputEventJoypadButton.new()
		j.button_index = JOY_BUTTON_DPAD_RIGHT
		await send(j)
		check("controller: %d" % m.watched.id, m.watched.id == 1)
		await shot("watch_2_pad")
		await click(MOUSE_BUTTON_RIGHT)
	sim.damage(sim.actors[2], 9999.0, sim.actors[5])
	sim.damage(sim.actors[1], 9999.0, sim.actors[5])
	await wait(0.3)
	await other("next", MOUSE_BUTTON_LEFT)
	check("skips those who are out: %d" % m.watched.id, m.watched.id == 3)
	sim.damage(sim.actors[3], 9999.0, sim.actors[6])
	await wait(1.8)
	check("the watched one is out: on to the one who did it", m.watched.id == 6)
	sim.actors[6].velocity = Vector3.ZERO
	await wait(0.2)
	check("camera is there, %.1f m" % m.camera.position.distance_to(m.watched.position), m.camera.position.distance_to(m.watched.position) < 7)
	m.pause()
	await wait(0.2)
	check("menu, match goes on", m.menus.page == "pause" and sim.running)
	m.resume()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await other("next", MOUSE_BUTTON_LEFT)
	check("still watching after the menu", m.watched.id == 7 and not m.menus.visible)
	for i in [4, 5, 7]:
		sim.damage(sim.actors[i], 9999.0, sim.actors[6])
	await wait(2.2)
	check("over: now the result", sim.over and m.menus.page == "result" and not m.input.active and Prefs.value("matches", 0) == matches + 1)
	await shot("watch_3_result")
	m.menus.lobby.emit()
	await wait(0.3)
	m.play()
	await wait(1.2)
	check("next match: controls are back", m.session.me.alive and m.input.active and not m.input.watching and m.watched == m.session.me and not pad.watching)
	await shot("watch_4_again")
	print("FAILED" if fails else "ALL OK")
	quit(fails)
