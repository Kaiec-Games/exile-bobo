extends SceneTree
## Plays with a pretended controller, changes buttons in the menu, then the second keyboard preset.
##   TW_HOME=/tmp/x OUT=/abs/folder tests/run.sh --resolution 1280x720 -s tests/pad.gd -- --level=low --seed=7
## Settings are changed: always use a scratch TW_HOME.
var m: Node
var out := OS.get_environment("OUT")
var fails := 0

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func wait(s: float) -> void:
	await create_timer(s).timeout

func shot(n: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless": return
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func button(i: int, on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = i as JoyButton
	e.pressed = on
	Input.parse_input_event(e)

func tap(i: int) -> void:
	button(i, true)
	await wait(0.08)
	button(i, false)
	await wait(0.08)

func axis(i: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = i as JoyAxis
	e.axis_value = v
	Input.parse_input_event(e)

func pull(i: int, sec := 0.12) -> void:
	for v in [0.2, 0.6, 1.0]: axis(i, v)
	await wait(sec)
	for v in [0.5, 0.1, 0.0]: axis(i, v)
	await wait(0.1)

func key(k: int, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k as Key; e.keycode = k as Key; e.pressed = on; e.unicode = k if k >= KEY_A and k <= KEY_Z else 0
	Input.parse_input_event(e)

func press(k: int) -> void:
	key(k, true); await wait(0.08); key(k, false); await wait(0.08)

func bind(action: String) -> Button:
	return m.menus.find_child("bind_" + action, true, false)

func go() -> void:
	await process_frame
	tables()
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await wait(1.0)
	await tap(JOY_BUTTON_DPAD_DOWN)
	check("the cross moves through the menu", root.gui_get_focus_owner() != null and (root.gui_get_focus_owner() as Button).text == ("Play together" if Online.possible() else "Local network"))
	m.play()
	await wait(0.6)
	for a in m.session.sim.actors:
		if a != m.session.me: a.position += Vector3(0, 0, 0); a.bot = null # nobody disturbs
	await play()
	await menu()
	await rows()
	await keys()
	print("FAILED" if fails else "ALL OK")
	quit(fails)

## what cannot go wrong however buttons are assigned
func tables() -> void:
	for dev in ["keys", "pad"]:
		for n in Bindings.PRESETS[dev]:
			Bindings.use_preset(dev, n)
			var t := Bindings.table(dev)
			check("%s %s knows its name and every action" % [dev, n], Bindings.preset(dev) == n and Bindings.ACTIONS.all(func(a): return t.has(a[0]) or (dev == "pad" and a[0] in Bindings.STICK_ONLY)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var bad := 0
	for round_ in 300:
		var dev: String = ["keys", "pad"][round_ % 2]
		if round_ % 20 < 2: Bindings.use_preset(dev, Bindings.PRESETS[dev].keys()[rng.randi() % 2])
		var t := Bindings.table(dev)
		var a: String = t.keys()[rng.randi() % t.size()]
		var c: int = t.values()[rng.randi() % t.size()] if rng.randf() < 0.7 else (rng.randi_range(0, 14) * 8 + Bindings.BUTTON if dev == "pad" else rng.randi_range(KEY_A, KEY_Z) * 8)
		if c == 0: continue
		var kept := Bindings.assign(dev, a, c)
		for x in t:
			for y in t:
				if x < y and t[x] == t[y] and t[x] != 0 and Bindings._clash(dev, x, y): bad += 1
		if (t[a] != c) != (kept != "") or t["pause"] == 0: bad += 1
	check("300 random changes leave no button with two meanings (%d)" % bad, bad == 0)
	Bindings.use_preset("keys", "standard")
	Bindings.use_preset("pad", "builder")
	Prefs.put("pad_names", "switch")
	check("names: %s %s %s" % [Bindings.name_of(Bindings.code("pad", "jump")), Bindings.name_of(Bindings.code("pad", "fire")), Bindings.name_of(Bindings.code("pad", "pause"))],
		Bindings.name_of(Bindings.code("pad", "jump")) == "B" and Bindings.name_of(Bindings.code("pad", "fire")) == "ZR")

func play() -> void:
	var me: Actor = m.session.me
	me.timber = 200
	me.tiers = [1, 1, 1, 0, 0]
	me.ammo = [0, 28, 5, 0, 0]
	var from := me.position
	var yaw: float = m.input.yaw
	axis(JOY_AXIS_RIGHT_X, 1.0)
	await wait(0.4)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	check("right stick turns %.2f" % (m.input.yaw - yaw), absf(m.input.yaw - yaw) > 0.4)
	yaw = m.input.yaw
	axis(JOY_AXIS_RIGHT_X, 0.1)
	await wait(0.2)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	check("a stick that is not quite centred does nothing", m.input.yaw == yaw)
	axis(JOY_AXIS_LEFT_Y, -1.0)
	await tap(JOY_BUTTON_LEFT_STICK)
	await wait(0.3)
	check("walks and runs", me.position.distance_to(from) > 0.8 and me.cmd.has(Command.RUN))
	axis(JOY_AXIS_LEFT_Y, 0.0)
	await wait(0.2)
	check("letting go ends the run", not me.cmd.has(Command.RUN))
	await tap(JOY_BUTTON_RIGHT_STICK)
	await wait(0.3)
	check("ducks until pressed again", me.low == 1.0)
	await tap(JOY_BUTTON_RIGHT_STICK)
	await wait(0.4)
	check("stands", me.low == 0.0)
	button(JOY_BUTTON_A, true)
	await wait(0.15)
	check("jumps", not me.is_on_floor())
	button(JOY_BUTTON_A, false)
	await wait(0.8)
	var ammo: int = me.ammo[1]
	await pull(JOY_AXIS_TRIGGER_RIGHT)
	check("trigger shoots", me.ammo[1] < ammo)
	await tap(JOY_BUTTON_X)
	check("reloads", me.reloading > 0)
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check("next weapon", me.weapon == Rules.Weapon.HORN)
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	check("previous weapon", me.weapon == Rules.Weapon.RATTLER)
	await tap(JOY_BUTTON_Y)
	check("hook", me.weapon == Rules.Weapon.HOOK)
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await wait(0.15)
	check("aims", me.aiming)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await wait(0.6)
	await tap(JOY_BUTTON_B)
	check("building mode shows the place", m.input.build_mode and m.hud.building == Rules.Kind.WALL)
	shot("pad_1_build")
	ammo = me.ammo[1]
	var had: int = m.session.sim.grid.pieces.size()
	await pull(JOY_AXIS_TRIGGER_RIGHT, 0.2)
	check("the trigger builds a wall and does not shoot", m.session.sim.grid.pieces.size() == had + 1 and me.ammo[1] == ammo)
	m.input.yaw += PI * 0.5
	await wait(0.3)
	await pull(JOY_AXIS_TRIGGER_LEFT, 0.2)
	check("the other one a ramp and does not aim", m.session.sim.grid.pieces.size() == had + 2 and not me.aiming)
	m.input.yaw += PI * 0.5
	await wait(0.3)
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(0.1)
	check("right shoulder a floor", m.session.sim.grid.pieces.size() == had + 3 and me.weapon == Rules.Weapon.RATTLER)
	await tap(JOY_BUTTON_LEFT_SHOULDER)
	check("previous weapon ends the building mode", not m.input.build_mode)
	await tap(JOY_BUTTON_DPAD_DOWN)
	await wait(0.3)
	check("cross down lays the egg", me.laying > 0 or me.egg != null)

func menu() -> void:
	await tap(JOY_BUTTON_START)
	check("start pauses", m.menus.visible and m.menus.page == "pause")
	await tap(JOY_BUTTON_START)
	check("start goes on", not m.menus.visible)
	await tap(JOY_BUTTON_START)
	await tap(JOY_BUTTON_A) # says B here
	check("B on the controller goes back", not m.menus.visible)
	await tap(JOY_BUTTON_START)
	await tap(JOY_BUTTON_DPAD_DOWN)
	m.menus.open("buttons")
	m.menus.pad_page = true
	m.menus.open("buttons")
	await wait(0.2)
	shot("pad_2_buttons")
	bind("reload").grab_focus()
	await tap(JOY_BUTTON_B) # says A
	check("waits for a button", bind("reload").text == "...")
	await tap(JOY_BUTTON_A)
	check("reload and jump have changed places", Bindings.code("pad", "reload") == JOY_BUTTON_A * 8 + Bindings.BUTTON and Bindings.code("pad", "jump") == JOY_BUTTON_X * 8 + Bindings.BUTTON and m.menus._asking == "")
	var f := ConfigFile.new()
	f.load(Prefs.PATH)
	check("and are saved", (f.get_value("profile_1", "bindings_pad") as Dictionary).reload == JOY_BUTTON_A * 8 + Bindings.BUTTON)
	Bindings._now.clear()
	check("and still there after a restart", Bindings.code("pad", "reload") == JOY_BUTTON_A * 8 + Bindings.BUTTON and Bindings.preset("pad") == "")
	check("page still open and focus kept", m.menus.page == "buttons" and root.gui_get_focus_owner() == bind("reload"))
	bind("fire").pressed.emit()
	await pull(JOY_AXIS_TRIGGER_LEFT)
	check("triggers can be chosen", Bindings.code("pad", "fire") == JOY_AXIS_TRIGGER_LEFT * 8 + Bindings.TRIGGER and Bindings.code("pad", "aim") == JOY_AXIS_TRIGGER_RIGHT * 8 + Bindings.TRIGGER)
	(m.menus.find_child("preset_builder", true, false) as Button).pressed.emit()
	check("the preset brings everything back", Bindings.preset("pad") == "builder")
	m.menus.pad_page = false
	m.menus.open("buttons")
	bind("jump").pressed.emit()
	await tap(JOY_BUTTON_X)
	check("a controller button is no key", m.menus._asking == "jump")
	await press(KEY_ESCAPE)
	check("Esc keeps the old one", m.menus._asking == "" and m.menus.page == "buttons" and Bindings.code("keys", "jump") == KEY_SPACE * 8)
	bind("jump").pressed.emit()
	await press(KEY_J)
	check("a key can be changed", Bindings.code("keys", "jump") == KEY_J * 8)
	Bindings.use_preset("keys", "builder")
	m.menus.open("pause")
	m.resume()
	await wait(0.2)

## Everything on every page is reached with the cross, one step at a time.
func rows() -> void:
	Profiles.add()
	Profiles.choose(Profiles.list()[0])
	Prefs.put("online", true)
	for q in ["home", "who", "profile", "maps", "licenses", "touch", "pause", "lan near", "lan code", "buttons", "settings 0", "settings 1", "settings 2", "settings 3"]:
		m.menus.pad_page = true
		if q.begins_with("settings"): m.menus.tab = int(q)
		if q.begins_with("lan"):
			Prefs.put("way", q.get_slice(" ", 1))
			m.menus._pick_way()
		m.menus.open(q.get_slice(" ", 0))
		await wait(0.1)
		m.menus._link()
		reached(q, m.menus._body)
	await typing()
	m.menus.open("buttons")
	Prefs.put("pad_names", "xbox")
	Bindings.menu_buttons()
	m.menus.open("buttons")
	await wait(0.1)
	(m.menus.find_child("pad_names_xbox", true, false) as Control).grab_focus()
	await tap(JOY_BUTTON_DPAD_LEFT)
	check("left of Xbox is Switch", root.gui_get_focus_owner().name == "pad_names_switch")
	await tap(JOY_BUTTON_A)
	check("chosen, and the controller stays there", Prefs.value("pad_names", "") == "switch" and root.gui_get_focus_owner().name == "pad_names_switch")
	await tap(JOY_BUTTON_DPAD_RIGHT)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	await tap(JOY_BUTTON_B) # says A now
	check("PlayStation with the button that says A", Prefs.value("pad_names", "") == "playstation")
	var list := "[slot 0]\nname=x\nVID=0x28de\ntype=steam\n[slot 1]\nname=Pro\ntype=switchpro\n[slot 2]\ntype=ps5\n"
	check("Steam's list tells what a controller is", [0, 1, 2, 3].map(func(i): return Bindings.steam_style(list, i)) == ["", "switch", "playstation", ""])
	Prefs.put("pad_names", "auto")
	var f := FileAccess.open("user://pads.txt", FileAccess.WRITE)
	f.store_string("[slot 0]\ntype=switchpro\n")
	f.close()
	OS.set_environment("SteamVirtualGamepadInfo", ProjectSettings.globalize_path("user://pads.txt"))
	await wait(2.2)
	check("noticed while running, A and B are where they say", Bindings.style() == "switch" and InputMap.action_get_events("ui_accept").any(func(e): return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_B))
	OS.unset_environment("SteamVirtualGamepadInfo")
	Bindings.ask_steam()
	Prefs.put("pad_names", "switch")
	Bindings.menu_buttons()
	m.menus.open("pause")
	m.resume()
	await wait(0.2)

func reached(what: String, page: Control) -> void:
	var all := Steps.reachable(page)
	var seen := [root.gui_get_focus_owner()]
	var one_way := PackedStringArray()
	for c: Control in seen: # grows
		for side in 4:
			var n: Control = c.find_valid_focus_neighbor(side as Side)
			if n and n not in seen: seen.append(n)
			if n and n != c and side in [SIDE_LEFT, SIDE_RIGHT] and absf(n.get_global_rect().get_center().y - c.get_global_rect().get_center().y) < 5 and n.find_valid_focus_neighbor((2 - side) as Side) != c:
				one_way.append("%s>%s" % [c.name, n.name])
	check("%s: all %d reached, and back the same way %s" % [what, all.size(), one_way], seen.size() == all.size() and one_way.is_empty())

func at() -> String:
	var f := root.gui_get_focus_owner()
	return str(f.name) if f else ""

## Code and name only with the controller. B says A here (names of the Switch).
func typing() -> void:
	Prefs.put("pad_names", "switch")
	Bindings.menu_buttons()
	Prefs.put("way", "code")
	m.menus._pick_way()
	m.menus.open("lan")
	await wait(0.1)
	await tap(JOY_BUTTON_DPAD_DOWN)
	check("below is the code (%s)" % at(), at() == "Code")
	await wait(0.6)
	shot("pad_5_code")
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check("Delete is beside it (%s)" % at(), at() == "Erase")
	await tap(JOY_BUTTON_DPAD_LEFT)
	await tap(JOY_BUTTON_B)
	check("A goes to the keys (%s)" % at(), at().begins_with("key_"))
	for i in 3: await tap(JOY_BUTTON_B)
	check("three letters", m.menus._code.length() == 3)
	for i in 5: await tap(JOY_BUTTON_DPAD_RIGHT)
	await tap(JOY_BUTTON_DPAD_UP)
	check("Delete is above the keys (%s)" % at(), at() == "Erase")
	await tap(JOY_BUTTON_B)
	check("deletes", m.menus._code.length() == 2)
	await tap(JOY_BUTTON_DPAD_DOWN)
	for i in RoomCode.LENGTH - 2: await tap(JOY_BUTTON_B)
	check("complete: on Join (%s)" % at(), at() == "Join")
	m.menus._code = ""
	m.menus.open("lan")
	var f: LineEdit = m.menus.find_child("name", true, false)
	f.text = ""
	f.grab_focus()
	await tap(JOY_BUTTON_B)
	var k: KeyPad = m.menus._keys()
	check("A on the name opens the keys", k != null and at() == "type_g")
	m.menus._link()
	reached("keys", k)
	await tap(JOY_BUTTON_B)
	await tap(JOY_BUTTON_DPAD_RIGHT)
	await tap(JOY_BUTTON_B)
	shot("pad_6_name")
	check("types (%s)" % f.text, f.text == "Gh")
	await tap(JOY_BUTTON_A)
	check("back closes only the keys, the field has the focus (%s)" % at(), m.menus._keys() == null and m.menus.page == "lan" and at() == "name")
	await press(KEY_X)
	check("a real keyboard writes at once (%s)" % f.text, f.text.to_lower() == "ghx" and f.is_editing())
	await press(KEY_DOWN)
	check("and leaves with the arrows (%s)" % at(), at() == "Host")
	m.menus.open("lan")
	m.menus.find_child("Code", true, false).grab_focus()
	await press(KEY_RIGHT)
	check("arrow right from the code (%s)" % at(), at() == "Erase")
	Prefs.put("way", "near")
	m.menus._pick_way()

func keys() -> void:
	var me: Actor = m.session.me
	me.laying = 0.0
	me.timber = 100
	await press(KEY_1)
	check("second preset: 1 is the Rattler, names follow the device", me.weapon == Rules.Weapon.RATTLER and Bindings.label("hook") == "F")
	key(KEY_CTRL, true)
	await wait(0.3)
	var low := me.low
	key(KEY_CTRL, false)
	await wait(0.4)
	check("Ctrl ducks while held", low == 1.0 and me.low == 0.0)
	await press(KEY_Q)
	m.input.yaw += PI * 0.25
	await wait(0.4)
	var had: int = m.session.sim.grid.pieces.size()
	var ammo: int = me.ammo[1]
	for on in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = Vector2(400, 300)
		e.pressed = on
		Input.parse_input_event(e)
		await wait(0.12)
	check("building mode: a click builds and does not shoot", m.session.sim.grid.pieces.size() == had + 1 and me.ammo[1] == ammo)
	shot("pad_3_keys")
	m.menus.open("home")
	Bindings.use("pad")
	m.practice()
	await wait(1.0)
	for i in 6: await tap(JOY_BUTTON_BACK)
	await wait(0.4)
	check("the select button skips steps", m.session.sim.step >= 5)
	shot("pad_4_coach")
