extends SceneTree
## Plays with fingers: stick and looking at the same time, every button, weapon slots, pause.
##   TW_HOME=/tmp/x OUT=/abs/folder tests/run.sh --resolution 1600x720 -s tests/touch.gd -- --touch --level=low --seed=7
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
	RenderingServer.force_draw() # a covered window is not drawn by itself
	if out: root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

## positions are in interface units, events arrive in window pixels
func finger(i: int, at: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = root.get_final_transform() * at
	e.pressed = on
	Input.parse_input_event(e)

func drag(i: int, at: Vector2, by: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = root.get_final_transform() * at
	e.relative = by * root.get_final_transform().get_scale()
	Input.parse_input_event(e)

func go() -> void:
	await process_frame
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await wait(1.0)
	m.play()
	await wait(0.6)
	var me: Actor = m.session.me
	var pad: TouchPad = m._pad
	me.hp = 100.0
	check("pad shown", pad.visible)
	var from := me.position
	var yaw: float = m.input.yaw
	finger(0, Vector2(200, 540), true)
	drag(0, Vector2(200, 470), Vector2(0, -70))
	finger(1, Vector2(900, 300), true)
	for i in 10:
		drag(1, Vector2(900 + i * 6, 300), Vector2(6, 0))
		await process_frame
	await wait(0.7)
	await shot("touch_1_run")
	check("walks %.1f m and turns %.2f" % [from.distance_to(me.position), m.input.yaw - yaw], from.distance_to(me.position) > 1.0 and m.input.yaw != yaw)
	# browsers report the way between two fingers as movement: both only tremble here
	var still: float = m.input.yaw
	for i in 6:
		drag(0, Vector2(200 + i % 2, 470), Vector2(-700, 170))
		drag(1, Vector2(954, 300 + i % 2), Vector2(700, -170))
		await process_frame
	check("a thumb on the stick does not move the camera: %.3f" % absf(angle_difference(still, m.input.yaw)), absf(angle_difference(still, m.input.yaw)) < 0.05 and absf(m.input.pitch) < 0.2)
	still = m.input.yaw
	m._pad._roles[5] = "egg"
	drag(5, Vector2(80, 340), Vector2.ZERO)
	drag(5, Vector2(180, 340), Vector2(100, 0))
	await process_frame
	check("nor does one that slips off the egg button", m.input.yaw == still)
	m._pad._roles.erase(5)
	# the same 240 units: slowly for aiming, then as one swipe
	var turns := []
	m.set_process(false) # an opponent near the crosshair would slow it down
	m.input.slow = 1.0
	for speed in [120.0, 480.0, 2000.0]:
		await wait(0.4)
		var before: float = m.input.yaw
		var left := 240.0
		var t := Time.get_ticks_usec()
		while left > 0:
			await process_frame
			var now := Time.get_ticks_usec()
			var way := minf(speed * (now - t) / 1e6, left)
			t = now
			left -= way
			m._pad.looked.emit(Vector2(way, 0))
		turns.append(absf(angle_difference(before, m.input.yaw)))
	m.set_process(true)
	print("      240 units turn %.0f, %.0f and %.0f degrees" % turns.map(func(a): return rad_to_deg(a)))
	check("a fast swipe turns further", turns[1] > turns[0] * 0.97 and turns[2] > turns[0] * 1.25 and turns[2] < 2.3 and turns[0] < 1.45)
	finger(1, Vector2(960, 300), false)
	finger(2, pad.centre("jump"), true)
	await wait(0.15)
	check("jumps while walking", not me.is_on_floor())
	finger(2, pad.centre("jump"), false)
	finger(0, Vector2(200, 470), false)
	await wait(0.8)
	check("stops", pad.stick == Vector2.ZERO)
	finger(8, pad.centre("duck"), true); finger(8, pad.centre("duck"), false)
	await wait(0.4)
	check("ducks until tapped again", me.low == 1.0)
	finger(8, pad.centre("duck"), true); finger(8, pad.centre("duck"), false)
	finger(9, pad.centre("run"), true); finger(9, pad.centre("run"), false)
	await wait(0.4)
	check("stands and is ready to run", me.low == 0.0 and me.cmd.has(Command.RUN))
	finger(9, pad.centre("run"), true); finger(9, pad.centre("run"), false)
	me.timber = 200
	for b in ["wall", "ramp"]:
		var had: int = m.session.sim.grid.pieces.size()
		finger(3, pad.centre(b), true)
		await wait(0.3)
		if b == "ramp": await shot("touch_2_build")
		finger(3, pad.centre(b), false)
		await wait(0.2)
		check("%s built" % b, m.session.sim.grid.pieces.size() > had)
	me.tiers = [1, 2, 1, 1, 0]
	me.ammo = [0, 20, 5, 5, 0]
	await wait(0.1)
	var bar: Control = m.hud._weapons
	finger(4, bar.get_global_transform() * Vector2(154, 60), true)
	finger(4, bar.get_global_transform() * Vector2(154, 60), false)
	await wait(0.6)
	check("weapon tapped", me.weapon == 1)
	finger(5, pad.centre("aim"), true)
	finger(5, pad.centre("aim"), false)
	finger(6, pad.centre("fire"), true)
	await wait(0.6)
	await shot("touch_3_fire")
	check("fires and aims", me.ammo[1] < 20 and me.aiming)
	finger(6, pad.centre("fire"), false)
	await wait(0.2)
	var left: int = me.ammo[1]
	await wait(0.3)
	check("stops firing", me.ammo[1] == left)
	finger(5, pad.centre("aim"), true)
	finger(5, pad.centre("aim"), false)
	me.tiers[4] = 1
	me.ammo[4] = 3
	await wait(0.1)
	finger(4, bar.get_global_transform() * Vector2(154 + 3 * 104, 60), true)
	finger(4, bar.get_global_transform() * Vector2(154 + 3 * 104, 60), false)
	await wait(0.5)
	check("bombs tapped", me.weapon == Rules.Weapon.BOMB and pad.bombs)
	finger(6, pad.centre("fire"), true)
	finger(6, pad.centre("fire"), false)
	await wait(0.7)
	await shot("touch_3b_bomb")
	var lying: int = m.session.sim.bombs.size()
	finger(5, pad.centre("egg"), true)
	finger(5, pad.centre("egg"), false)
	await wait(0.2)
	check("taken again by finger: %s %s %s %s" % [me.ammo[4], m.session.sim.bombs.size(), lying, me.laying], me.ammo[4] == 3 and m.session.sim.bombs.is_empty() and lying == 1 and me.laying <= 0)
	finger(6, pad.centre("fire"), true)
	finger(6, pad.centre("fire"), false)
	await wait(0.7)
	lying = m.session.sim.bombs.size()
	finger(5, pad.centre("aim"), true)
	finger(5, pad.centre("aim"), false)
	await wait(0.1)
	await shot("touch_3c_blast")
	check("put down and set off by finger, aiming stays off", me.ammo[4] == 2 and lying == 1 and m.session.sim.bombs.is_empty() and not me.aiming)
	finger(7, pad.centre("pause"), true)
	finger(7, pad.centre("pause"), false)
	await wait(0.3)
	check("pauses", m.menus.page == "pause" and not pad.visible)
	await shot("touch_4_pause")
	m.menus.open("help")
	await wait(0.2)
	await shot("touch_5_help")
	m.practice()
	await wait(0.6)
	await shot("touch_6_practice")
	var skip: Vector2 = m.hud._coach.get_global_rect().get_center()
	finger(0, skip, true); finger(0, skip, false)
	await wait(0.2)
	check("step skipped by finger", m.session.sim.step == 1)
	print("FAILED" if fails else "ALL OK")
	quit(fails)
