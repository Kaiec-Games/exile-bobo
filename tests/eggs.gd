extends SceneTree
## Pictures of the egg in the real game: laying, marker, carrying, waiting, chick.
##   TW_HOME=/tmp/x OUT=/abs/folder tests/run.sh --resolution 1280x720 -s tests/eggs.gd -- --level=low --seed=7 [--touch]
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
	RenderingServer.force_draw()
	if out: root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func press(k: Key) -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = on
		Input.parse_input_event(e)
	await wait(0.15)

func egg_button() -> void:
	if Device.touch: m.input._egg = true; await wait(0.15)
	else: await press(KEY_G)

func go() -> void:
	await process_frame
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await wait(1.0)
	m.play()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var sim: MatchSim = m.session.sim
	var me: Actor = m.session.me
	for a in sim.actors: # nobody disturbs
		a.bot = null
		a.cmd = Command.new()
	m.input.pitch = -0.25
	# the middle of a village is flat
	var v: Vector3 = sim.island.places[1].pos
	me.position = Vector3(v.x + 3, 0, v.z + 5)
	me.position.y = sim.island.height(me.position.x, me.position.z) + 0.3
	await wait(0.8)
	await shot("egg_1_hint")
	await egg_button()
	await wait(1.0)
	await shot("egg_2_laying")
	await wait(1.6)
	check("laid by key", me.egg.state == Egg.State.FREE)
	await shot("egg_3_laid")
	await egg_button()
	await wait(0.6)
	check("carried by key", me.held == me.egg)
	await shot("egg_4_carry")
	m.input.yaw += 2.6
	await wait(0.4)
	await shot("egg_5_carry_front")
	await egg_button()
	var other := sim.actors[1]
	other.position = me.egg.position + Vector3(1.4, 0.4, 0.8)
	await wait(0.4)
	other.egg.lay(me.egg.position + Vector3(-1.2, 0.5, 0.3))
	await wait(1.0)
	var at := me.egg.position
	me.position = at + Vector3(4.5, 0, 4.5)
	me.position.y = sim.island.height(me.position.x, me.position.z) + 0.3
	await wait(0.4)
	await shot("egg_6_marker")
	sim.damage(me, 999.0, other)
	await wait(1.7)
	await shot("egg_7_waiting")
	await wait(0.55)
	check("hatched", me.alive and me.chick)
	await shot("egg_8_hatch")
	await wait(1.2)
	m.input.yaw = atan2(-(other.position.x - me.position.x), -(other.position.z - me.position.z))
	await wait(0.8)
	await shot("egg_9_chick")
	me.tiers = [1, 1, 1, 1, 0]; me.ammo = [0, 28, 5, 4, 0]; me.spare = 4
	m.input._weapon = 2
	await wait(0.5)
	await shot("egg_10_chick_gun")
	# a stranger's egg in reach
	other.position = me.position + Vector3(8, 1, 0)
	me.position = other.egg.position + Vector3(0.9, 0.3, 0)
	await wait(0.4)
	await shot("egg_11_foreign")
	print("FAILED" if fails else "ALL OK")
	quit(fails)
