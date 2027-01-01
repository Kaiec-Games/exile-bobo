extends SceneTree
## Fields and the game's own keys with fingers, and that nothing but a keyboard or a controller takes the buttons away on a phone.
##   TW_HOME=/tmp/x OUT=/abs/folder tests/run.sh --resolution 1600x720 -s tests/type.gd -- --touch --level=low
var m: Node
var out := OS.get_environment("OUT")
var fails := 0

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func wait(s: float) -> void: await create_timer(s).timeout

func shot(n: String) -> void:
	await wait(0.3)
	RenderingServer.force_draw()
	if out: root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func tap_at(at: Vector2) -> void:
	for on in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = root.get_final_transform() * at
		e.pressed = on
		Input.parse_input_event(e)
		await wait(0.06)

func tap(n: String) -> void:
	var c := m.menus.find_child(n, true, false) as Control
	if c == null: check("there is " + n, false)
	else: await tap_at(c.get_global_rect().get_center())

func calm() -> bool: # nothing that could call the keyboard of the phone
	return not root.gui_get_focus_owner() is LineEdit

func shown() -> String: return (m.menus.find_child("Shown", true, false) as Label).text

func go() -> void:
	await process_frame
	Device.handheld = true
	Device.touch = true
	for lang in ["en", "de"]:
		Prefs.put("language", lang)
		Prefs.put("name", "")
		Prefs.put("lan_address", "")
		Prefs.put("way", "near")
		Prefs.put("online", true)
		m = load("res://main.tscn").instantiate()
		m.pause_unfocused = false
		root.add_child(m)
		await wait(0.8)
		m.menus._open_lan()
		await wait(0.1)
		await tap("name")
		check("own keys, no focus", m.menus.find_child("KeyPad", true, false) != null and calm())
		for c in "ki": await tap("type_" + c)
		await tap("Capital")
		await tap("type_o")
		await tap("type_7")
		await tap("type_o" if lang == "en" else "type_ü")
		check("typed %s" % shown(), shown() == ("KiO7o|" if lang == "en" else "KiO7ü|") and Menus.setting("name") == shown().left(-1))
		await shot("type_" + lang)
		await tap("Erase")
		check("erased", Menus.setting("name") == "KiO7")
		for i in 20: await tap("type_a")
		check("not longer than allowed", Menus.setting("name").length() == 16)
		await tap("Done")
		await wait(0.1)
		check("closed, field shows it", m.menus.find_child("KeyPad", true, false) == null and m.menus.find_child("name", true, false).text == Menus.setting("name"))
		await tap("lan_address")
		for c in ["1", "9", "dot", "0"]: await tap("type_" + c)
		check("address", Menus.setting("lan_address") == "19.0" and m.menus.find_child("type_a", true, false) == null)
		await shot("type_address_" + lang)
		m.menus.back()
		await wait(0.1)
		check("back only closes the keys", m.menus.page == "lan" and m.menus.find_child("KeyPad", true, false) == null)
		if Online.possible():
			await tap("way_code")
			await tap("Code")
			check("code field stays calm", calm())
			await tap("key_K")
			check("code keys", m.menus._code == "K")
			m.menus._code = ""
		m.play()
		await wait(0.5)
		var pad: TouchPad = m._pad
		var all := func() -> bool: return Device.touch and pad.visible and ["fire", "jump", "aim", "ramp", "wall", "deck"].all(func(b): return pad._buttons[b].is_visible_in_tree() and root.get_visible_rect().encloses(Rect2(pad.centre(b), Vector2.ONE)))
		check("buttons at the right", all.call())
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = Vector2(300, 300)
		Input.parse_input_event(e)
		var j := InputEventJoypadMotion.new()
		j.axis = JOY_AXIS_LEFT_X
		j.axis_value = 1.0
		Input.parse_input_event(j)
		await wait(0.2)
		check("a finger posing as a mouse or a sensor as a controller changes nothing", all.call())
		j.axis_value = 0.0
		Input.parse_input_event(j)
		for s in [Vector2i(1600, 260), Vector2i(1280, 720), Vector2i(1600, 720)]: # a keyboard that opens and closes
			root.size = s
			await wait(0.2)
			check("buttons at the right %v" % s, all.call())
		await shot("type_match_" + lang)
		m.queue_free()
		await wait(0.3)
	print("FAILED" if fails else "ALL OK")
	quit(fails)
