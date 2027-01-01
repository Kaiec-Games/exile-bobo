extends SceneTree
## What is different on a Steam Deck. Not a Deck itself: speed and Steam's own layers can only be judged there.
##   TW_HOME=/tmp/x OUT=/abs/folder tests/run.sh --resolution 1280x800 -s tests/deck.gd -- --deck --seed=7
var m: Node
var out := OS.get_environment("OUT")
var fails := 0

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func shot(n: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless": return
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func wait(s: float) -> void: await create_timer(s).timeout

func tap(i: int) -> void:
	for on in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = i as JoyButton
		e.pressed = on
		Input.parse_input_event(e)
		await wait(0.08)

func go() -> void:
	await process_frame
	check("recognised by Steam or by the board", Device._is_deck("1", "") and Device._is_deck("", "Jupiter\n") and Device._is_deck("", "Galileo") and not Device._is_deck("", "20XW") and not Device._is_deck("0", ""))
	check("starts in full screen, medium, all pixels", Menus.setting("window") == "fullscreen" and Quality.guess() == "medium")
	governor()
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await wait(1.0)
	check("scale %.2f on %s" % [root.scaling_3d_scale, Quality.level], root.scaling_3d_scale == 1.0 and Quality.level == "medium")
	check("buttons are named from the start: %s %s" % [Bindings.label("jump"), Bindings.label("fire")], Bindings.label("jump") == "A" and Bindings.label("fire") == "R2")
	check("the chosen entry is marked from the start", root.gui_get_focus_owner() != null and root.gui_get_focus_owner().has_focus(true))
	shot("deck_1_home")
	await tap(JOY_BUTTON_A)
	await wait(0.6)
	check("A opens the maps", m.menus.page == "maps" and root.gui_get_focus_owner().name == "StartMap")
	shot("deck_1_maps")
	await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_DPAD_UP)
	await tap(JOY_BUTTON_DPAD_UP)
	var on := root.gui_get_focus_owner()
	check("up to the maps: %s" % on.name, on.name.begins_with("map_"))
	await tap(JOY_BUTTON_A)
	check("A chooses one: %s" % Prefs.value("map", 0), on.name == "map_%d" % Prefs.value("map", 0) and not m.playing)
	(m.menus.find_child("StartMap", true, false) as Control).grab_focus()
	await tap(JOY_BUTTON_A)
	await wait(0.6)
	check("A starts a match on it", m.playing and m.session.sim.island.seed_value == Maps.join(Maps.of(m.session.sim.island.seed_value), m.session.sim.island.seed_value & 0xffffffff) and (Prefs.value("map", 0) < 0 or Maps.of(m.session.sim.island.seed_value) == Prefs.value("map", 0)))
	shot("deck_2_match")
	var t := InputEventScreenTouch.new()
	t.position = Vector2(300, 300); t.pressed = true
	Input.parse_input_event(t)
	var c := InputEventMouseButton.new()
	c.button_index = MOUSE_BUTTON_LEFT; c.pressed = true
	Input.parse_input_event(c)
	await wait(0.1)
	check("touch and trackpad change neither controls nor names", not Device.touch and not m._pad.visible and Bindings.device == "pad")
	c = c.duplicate(); c.pressed = false
	Input.parse_input_event(c)
	var yaw: float = m.input.yaw
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(80, 0); mm.screen_relative = Vector2(80, 0)
	Input.parse_input_event(mm)
	await wait(0.1)
	check("trackpad and gyro turn along with the stick", m.input.yaw != yaw and Bindings.device == "pad")
	m.pause_unfocused = true
	m._awake -= 60.0
	await process_frame
	await process_frame
	check("paused after sleep", m.menus.page == "pause")
	await wait(0.2)
	shot("deck_3_pause")
	await tap(JOY_BUTTON_START)
	check("and goes on", m.input.active)
	print("FAILED" if fails else "ALL OK")
	quit(fails)

func governor() -> void:
	var g := Governor.new()
	root.add_child(g)
	Quality.use("medium"); g.scale_now = 1.0
	for i in 6: g.judge(1.0 / 40.0) # limited to 40 by the player: nothing helps
	check("a limit from outside costs no quality", g.scale_now == 1.0 and Quality.level == "medium")
	g.restart()
	var mean := 1.0 / 30.0
	for i in 8:
		g.judge(mean)
		mean = 1.0 / 30.0 * (0.55 + 0.45 * g.scale_now) * (0.6 if Quality.level == "low" else 1.0)
	check("a real lack of speed still does: %.1f %s" % [g.scale_now, Quality.level], Quality.level == "low")
	Quality.use("medium")
	Prefs.put("auto_level", "medium") # the slow machine was only pretended
	root.scaling_3d_scale = 1.0
	g.free()
