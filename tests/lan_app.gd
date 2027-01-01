extends SceneTree
## The whole game twice, side by side: one hosts, the other finds it, joins and plays. Start both at the same time:
##   TW_HOME=/tmp/a OUT=/abs tests/run.sh --resolution 1280x800 -s tests/lan_app.gd -- host --deck --level=low
##   TW_HOME=/tmp/b OUT=/abs tests/run.sh --resolution 1600x720 -s tests/lan_app.gd -- guest --touch --level=low
var m: Node
var out := OS.get_environment("OUT")
var fails := 0
var who := ""

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + who + ": " + what)
	fails += int(not ok)

func wait(s: float) -> void: await create_timer(s).timeout

func until(test: Callable, limit := 15.0) -> bool:
	var end := Time.get_ticks_msec() + limit * 1000
	while not test.call():
		if Time.get_ticks_msec() > end: return false
		await process_frame
	return true

func shot(n: String) -> void:
	await wait(0.3)
	RenderingServer.force_draw()
	if out: root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, who, n])

const LOOKS := [[4, 1, 6, 12, 1, 1, 1, 1], [13, 2, 4, 9, 2, 0, 2, 0]]

func press(name_: String) -> void:
	var b := m.menus.find_child(name_, true, false) as Button
	check("button " + name_, b != null and not b.disabled)
	if b: b.pressed.emit()

func go() -> void:
	await process_frame
	who = "host" if OS.get_cmdline_user_args().has("host") else "guest"
	Prefs.put("language", "de" if who == "host" else "en")
	Prefs.put("name", "")
	Prefs.put("outfit", LOOKS[int(who == "guest")])
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await wait(1.0)
	await shot("0_home")
	m.menus._open_lan()
	await shot("1_list")
	if who == "host":
		press("Host")
		await shot("2_alone")
		check("cannot start alone", not m.menus.can_start())
		check("somebody comes", await until(func(): return m.lan.people.size() == 2, 30.0))
		await shot("3_two")
		press("Start")
	else:
		check("finds the game", await until(func(): return not m.lan.finder.games.is_empty(), 30.0))
		await shot("2_found")
		press("game_%d" % m.lan.finder.games.keys()[0])
		check("joins", await until(func(): return m.lan.role == Lan.GUEST and m.menus.page == "lobby"))
		await shot("3_two")
	check("match runs", await until(func(): return m.playing and m._together() and m.session.sim.running, 30.0))
	var sim: MatchSim = m.session.sim
	var me: Actor = m.session.me
	check("two fighters, controls on", sim.actors.size() == 2 and m.input.active and m.hud.visible and not m.menus.visible)
	check("both looks are known here", Outfit.worn == LOOKS)
	await wait(1.0)
	if who == "host": # brings both together on the highest ground
		var top := sim.higher_ground(sim.higher_ground(Vector3.ZERO))
		for a in sim.actors:
			a.global_position = top + Vector3(-1.5 + a.id * 3.0, 0.8, -a.id * 5.0)
			a.last_pos = a.global_position
	await wait(1.5)
	var other: Actor = sim.actors[1 - me.id]
	var d := other.position - me.position
	check("see each other %.1f m" % d.length(), d.length() < 14)
	m.input.yaw = atan2(-d.x, -d.z)
	await shot("4_match")
	m.pause()
	await wait(0.6)
	check("menu open, match goes on", m.menus.page == "pause" and sim.running)
	await shot("5_menu")
	m.resume()
	if who == "host":
		await wait(1.0)
		other.egg.state = Egg.State.LOST
		sim.damage(other, 1000, me)
	check("match over", await until(func(): return sim.over))
	check("result", await until(func(): return m.menus.page == "result"))
	check("place %d" % me.place, me.place == (1 if who == "host" else 2))
	await shot("6_result")
	m.menus.lobby.emit()
	await wait(0.5)
	if who == "host":
		await wait(1.0)
		press("Start")
	check("again", await until(func(): return m.session.sim != sim and m.session.sim.running))
	await wait(1.0)
	if who == "host":
		m.leave()
		check("back home", m.menus.page == "home" and not m.lan.on())
		await wait(2.0)
	else:
		check("told why it ended: %s" % m.menus.message, await until(func(): return m.menus.page == "lan" and m.menus.message == "The host has closed the game"))
		await shot("7_closed")
	print("FAILED" if fails else "ALL OK")
	quit(fails)
