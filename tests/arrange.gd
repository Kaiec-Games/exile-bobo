extends SceneTree
## Moves the touch controls with fingers, swaps the sides, then plays with them.
##   TW_HOME=$(mktemp -d) OUT=/abs/folder tests/run.sh --resolution 1600x720 -s tests/arrange.gd -- --touch --level=low --seed=7
## Settings are changed: always use a scratch TW_HOME.
var m: Node
var pad: TouchPad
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

func finger(i: int, at: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = root.get_final_transform() * at
	e.pressed = on
	Input.parse_input_event(e)

func sweep(i: int, from: Vector2, to: Vector2) -> void:
	for k in 8:
		var e := InputEventScreenDrag.new()
		e.index = i
		e.position = root.get_final_transform() * from.lerp(to, (k + 1) / 8.0)
		Input.parse_input_event(e)
		await process_frame

func move(from: Vector2, to: Vector2) -> void:
	finger(0, from, true)
	await sweep(0, from, to)
	finger(0, to, false)
	await process_frame

func press(n: String) -> void:
	var at: Vector2 = (m.menus.find_child(n, true, false) as Control).get_global_rect().get_center()
	finger(0, at, true)
	await wait(0.1)
	finger(0, at, false)
	await wait(0.2)

func place(b: String) -> Vector2: return TouchPlaces.at(b, pad.size)

func near(b: String, p: Vector2) -> bool: return place(b).distance_to(p) < 1.5

## Turns when a finger presses this button and moves on?
func looks(b: String) -> bool:
	m.input.reset(0.0)
	var at := pad.centre(b)
	finger(3, at, true)
	await process_frame
	var on := pad.held(b)
	await sweep(3, at, at + Vector2(0, -60))
	finger(3, at + Vector2(0, -60), false)
	await process_frame
	check("%s is pressed and let go" % b, on and not pad.held(b))
	return absf(m.input.pitch) > 0.05

func go() -> void:
	await process_frame
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await wait(1.0)
	pad = m._pad
	var size := pad.size
	m.menus.tab = 2
	m.menus.open("settings")
	await wait(0.3)
	shot("arrange_1_settings")
	await press("Arrange")
	check("the page opens", m.menus.page == "touch")
	shot("arrange_2_usual")
	check("usual places", near("fire", size - Vector2(129, 235)) and near("egg", Vector2(74, size.y - 372)) and near("pause", Vector2(size.x - 232, 44)) and near("stick", Vector2(165, size.y - 165)))
	await move(place("fire"), Vector2(1000, 300))
	check("a button follows the finger", near("fire", Vector2(1000, 300)))
	await move(place("jump"), Vector2(300, 250))
	check("also to the side of the stick", near("jump", Vector2(300, 250)))
	await move(place("stick"), Vector2(1200, 400))
	check("the stick stays on its side: %s" % place("stick"), place("stick").x <= size.x * 0.4 - 89 and absf(place("stick").y - 400) < 2)
	await move(place("egg"), Vector2(-50, 5000))
	check("nothing leaves the screen", near("egg", Vector2(40, size.y - 40)))
	var bar: Control = m.menus.find_child("Bar", true, false)
	await move(place("aim"), bar.get_global_rect().get_center())
	check("nothing hides behind the page's own buttons", not bar.get_global_rect().grow(40).has_point(place("aim")))
	shot("arrange_3_own")
	Prefs._file = null
	check("saved", near("fire", Vector2(1000, 300)))
	check("fits another screen, still at the same edge", absf(TouchPlaces.at("jump", Vector2(1280, 720)).x - 300) < 2 and absf(TouchPlaces.at("fire", Vector2(1280, 720)).x - (1280 - 600)) < 2)
	m.play()
	await wait(0.5)
	check("the match uses them", pad.centre("fire").distance_to(Vector2(1000, 300)) < 1.5)
	shot("arrange_4_match")
	check("looks while shooting", await looks("fire"))
	check("looks with every button of that side", await looks("wall"))
	check("but not on the side of the stick", not await looks("jump"))
	var at := place("stick")
	finger(0, at, true)
	await sweep(0, at, at + Vector2(0, -90))
	check("the moved stick walks: %s" % pad.stick, pad.stick.y > 0.9)
	finger(0, at, false)
	m.pause()
	var was := place("fire")
	m.menus.open("touch")
	await wait(0.2)
	await press("Swap")
	check("sides swapped with everything but pause", near("fire", Vector2(size.x - was.x, was.y)) and near("wall", Vector2(304, size.y - 78)) and place("stick").x > size.x * 0.6 and near("pause", Vector2(size.x - 232, 44)))
	await press("Swap")
	check("and back", near("fire", was) and place("stick").x < size.x * 0.4)
	await press("Reset")
	await press("Swap")
	shot("arrange_5_left")
	m.resume()
	await wait(0.3)
	shot("arrange_6_left_match")
	m.input.reset(0.0)
	finger(1, Vector2(700, 250), true)
	await sweep(1, Vector2(700, 250), Vector2(500, 250))
	finger(1, Vector2(500, 250), false)
	check("the left side looks around", absf(m.input.yaw) > 0.5 and pad.stick == Vector2.ZERO)
	check("and so does shooting there", await looks("fire"))
	m.input.reset(0.0)
	at = place("stick")
	finger(0, at, true)
	await sweep(0, at, at + Vector2(-90, 0))
	check("the stick at the right walks and does not look", pad.stick.x < -0.9 and m.input.yaw == 0.0)
	finger(0, at, false)
	m.pause()
	Profiles.add()
	check("another profile has the usual places", near("fire", size - Vector2(129, 235)))
	Profiles.choose(1)
	check("and the first one its own", TouchPlaces.left())
	m.menus.open("touch")
	await wait(0.2)
	await press("Reset")
	check("standard again", not TouchPlaces.left() and near("fire", size - Vector2(129, 235)))
	Prefs.put("touch_places", {"fire": "x", "jump": Vector2(NAN, 1), "aim": Vector2(1e9, -1e9)})
	check("nonsense in the file does no harm", near("fire", size - Vector2(129, 235)) and near("jump", size - Vector2(79, 90)) and Rect2(Vector2.ZERO, size).has_point(place("aim")))
	print("FAILED" if fails else "ALL OK")
	quit(fails)
