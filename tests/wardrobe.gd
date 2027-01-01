extends SceneTree
## Two people on one device: choosing who plays, changing the look, and the look on the island.
##   TW_HOME=$(mktemp -d) OUT=/abs/folder tests/run.sh --resolution 1280x720 -s tests/wardrobe.gd -- --level=low --seed=7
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

func press(n: String) -> void:
	var b := m.menus.find_child(n, true, false) as Button
	check("button " + n, b != null)
	if b: b.pressed.emit()
	await wait(0.1)

func key(k: Key) -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = on
		Input.parse_input_event(e)
		await wait(0.05)

func go() -> void:
	await process_frame
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await wait(0.6)
	check("one profile", Profiles.list().size() == 1)
	await press("Profiles")
	check("page with everybody", m.menus.page == "who")
	await press("NewProfile")
	check("new one is changed at once", m.menus.page == "profile" and Profiles.current() == 2)
	await press("colour_0_3")
	await press("step_2_-1")
	Prefs.put("outfit", [3, 12, 6, 6, 1, 1, 2, 1])
	m.menus.open("profile")
	await press("step_4_1")
	check("saved with every press: %s" % [Profiles.outfit()], Profiles.outfit() == [3, 12, 6, 6, 2, 1, 2, 1])
	await press("step_4_-1")
	await press("step_2_1")
	check("glowing can be looked at, but is not worn", m.menus._tried and Profiles.outfit()[2] == 6 and (m.menus.find_child("Why", true, false) as Label).text != "")
	await press("colour_0_4")
	check("another colour meanwhile is kept", Profiles.outfit()[0] == 4 and m.menus._tried)
	await wait(0.6)
	await shot("w0_locked")
	await press("colour_0_3")
	await press("step_2_1")
	check("one further is the first pattern", Profiles.outfit()[2] == 0 and not m.menus._tried)
	await press("step_2_-1")
	await press("step_2_-1")
	check("and back to the flowers", Profiles.outfit()[2] == 6)
	await wait(1.0)
	await shot("w1_profile")
	m.menus.back()
	m.menus.back()
	await wait(0.2)
	check("home, the dodo there wears it", m.menus.page == "home" and Outfit.of(0) == [3, 12, 6, 6, 1, 1, 2, 1])
	await shot("w2_home")
	await key(KEY_ENTER)
	check("Play asks who", m.menus.page == "who" and not m.playing)
	await shot("w3_who")
	await key(KEY_ENTER)
	check("then the maps", m.menus.page == "maps" and not m.playing)
	await key(KEY_ENTER)
	await wait(1.2)
	check("once more and the match runs", m.playing and m.session.sim.running and Profiles.current() == 2)
	var colours := Outfit.worn.map(func(o): return o[0])
	check("eight colours: %s" % [colours], colours.size() == 8 and colours.all(func(c): return colours.count(c) == 1))
	m.input.pitch = -0.1
	await wait(0.3)
	await shot("w4_match")
	m.pause()
	check("the pause page says that leaving counts", m.menus.at_stake)
	await wait(0.3)
	await shot("w5_pause")
	m.leave()
	check("left: counts as lost, once", Profiles.recent() == [0, 1] and Prefs.value("matches", 0) == 1)
	m.leave()
	m.practice()
	await wait(0.3)
	m.leave()
	check("practice does not count", Prefs.value("matches", 0) == 1)
	m.play()
	await wait(0.3)
	m._cut_off("x")
	m.leave()
	check("playing alone goes on until it is left", Profiles.recent() == [0, 2])
	await wait(0.2)
	await press("Profiles")
	await press("edit_2")
	await press("Delete")
	check("asks first", Profiles.list().size() == 2)
	await press("Delete")
	check("then it is gone, the other one wears its own look", Profiles.list() == [1] and Outfit.of(0) == Outfit.DEFAULT)
	m.menus.open("home")
	await key(KEY_ENTER)
	await wait(0.2)
	await key(KEY_ENTER)
	await wait(0.4)
	check("alone nobody is asked", m.playing)
	m.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	m.menus.open("profile")
	check("the profile shows the results", (m.menus.find_child("Why", true, false) as Label).text.split("\n").size() == 2)
	check("closing the window counts as lost, too", Profiles.recent() == [0, 1])
	print("FAILED" if fails else "ALL OK")
	quit(fails)
