extends SceneTree
## The left thumb must never move the camera, however the screen reports it: one point, two points, or a new one.
##   TW_HOME=/tmp/x tests/run.sh --resolution 1600x720 -s tests/thumb.gd -- --touch --level=low --seed=7
var m: Node
var pad: TouchPad
var fails := 0

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func finger(i: int, at: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = root.get_final_transform() * at
	e.pressed = on
	Input.parse_input_event(e)

func drag(i: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = root.get_final_transform() * at
	Input.parse_input_event(e)

func turned() -> float:
	return rad_to_deg(maxf(absf(m.input.pitch), absf(angle_difference(0.0, m.input.yaw))))

## Moves these fingers together, evenly over some frames.
func sweep(fingers: Dictionary, by: Vector2) -> void:
	for i in 12:
		for f in fingers:
			fingers[f] += by / 12.0
			drag(f, fingers[f])
		await process_frame

func start() -> void:
	pad.release_all()
	m.input.reset(0.0)
	await process_frame

func go() -> void:
	await process_frame
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await create_timer(1.0).timeout
	m.play()
	await create_timer(0.5).timeout
	pad = m._pad
	var at := Vector2(200, 500)
	for way in [Vector2(0, -260), Vector2(0, 200), Vector2(420, 0)]:
		await start()
		finger(0, at, true)
		await sweep({0: at}, way)
		check("one point, %s: camera %.1f degrees" % [way, turned()], turned() == 0.0 and pad.stick.length() > 0.99)
		finger(0, at + way, false)
	for way in [Vector2(0, -260), Vector2(0, 200)]:
		await start()
		finger(0, at, true)
		drag(0, at + way * 0.2)
		finger(1, at + Vector2(50, 40), true)
		await sweep({0: at, 1: at + Vector2(50, 40)}, way)
		check("a flat thumb seen as two points, %s: camera %.1f degrees" % [way, turned()], turned() == 0.0 and pad.stick.length() > 0.99)
		var had := pad.stick
		finger(0, at + way, false)
		await process_frame
		check("the first point goes: still walking the same way", pad.stick.distance_to(had) < 0.01)
		await sweep({1: at + way + Vector2(50, 40)}, -way)
		check("the other one steers now", pad.stick.dot(had) < -0.5 and turned() == 0.0)
		finger(1, at + Vector2(50, 40), false)
		await process_frame
		check("lifted: stands", pad.stick == Vector2.ZERO)
	await start()
	finger(0, at, true)
	drag(0, at + Vector2(0, -60))
	await create_timer(0.5).timeout
	finger(1, at, true) # the end of the first touch never arrived
	await sweep({1: at}, Vector2(0, 150))
	check("a lost lift does not block the stick: %s" % pad.stick, pad.stick.y < -0.9 and turned() == 0.0)
	await start()
	finger(0, at, true)
	finger(1, Vector2(1000, 300), true)
	await sweep({0: at, 1: Vector2(1000, 300)}, Vector2(0, -90))
	check("the right thumb still looks: %.0f degrees" % turned(), turned() > 15.0 and pad.stick.y > 0.9)
	print("FAILED" if fails else "ALL OK")
	quit(fails)
