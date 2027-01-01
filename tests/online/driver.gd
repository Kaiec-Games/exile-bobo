extends Node
## Steers the exported game for tests/online/run.sh and apps.sh. Added there as an autoload; never part of a real build.
## The page says who it is with ?host or ?guest=CODE, an installed version with --who=host or --who=guest=CODE; results go to the console as "ONLINE ...".
var m: Node
var who := "host"
var bad := 0

func _ready() -> void: go()

func say(s: String) -> void: print("ONLINE ", who, " ", s)

func check(what: String, ok: bool) -> void:
	say(("ok    " if ok else "FAIL  ") + what)
	bad += int(not ok)

func wait(s: float) -> void: await get_tree().create_timer(s).timeout

func until(test: Callable, limit := 20.0) -> bool:
	var end := Time.get_ticks_msec() + limit * 1000
	while not test.call():
		if Time.get_ticks_msec() > end: return false
		await get_tree().process_frame
	return true

func press(name_: String) -> void:
	var b := m.menus.find_child(name_, true, false) as Button
	check("button " + name_, b != null and not b.disabled)
	if b: b.pressed.emit()

func go() -> void:
	var q := str(JavaScriptBridge.eval("location.search")) if Device.web else ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--who="): q = "?" + a.trim_prefix("--who=")
	if q == "": return
	if q.begins_with("?guest"): who = "guest"
	var code := q.get_slice("=", 1) if "=" in q else ""
	Prefs.put("graphics", "low")
	Prefs.put("scale", 50)
	await wait(1.0)
	m = get_tree().current_scene
	m.pause_unfocused = false
	var t := Time.get_ticks_msec()
	RoomCode.new("ABCDEFGH")
	say("key takes %d ms" % (Time.get_ticks_msec() - t))
	Prefs.put("way", "near")
	Prefs.put("online", false)
	m.menus._pick_way()
	m.menus._open_lan()
	if not Device.web: press("way_code")
	press("Allow")
	if who == "host":
		press("Host")
		check("meeting point", await until(func(): return m.lan.meeting.reachable))
		say("code " + m.lan.code)
		check("somebody comes", await until(func(): return m.lan.people.size() == 2, 50.0))
		await wait(1.0)
		press("Start")
	else:
		for c in code: press("key_" + c)
		press("Join")
		if not await until(func(): return m.lan.role == Lan.GUEST, 62.0):
			say("note: %s / %s" % [m.lan.note(), m.menus.message])
		check("joins", m.lan.role == Lan.GUEST and m.menus.page == "lobby")
	check("match runs", await until(func(): return m.playing and m._together() and m.session.sim.running, 40.0))
	var sim: MatchSim = m.session.sim
	var me: Actor = m.session.me
	var other: Actor = sim.actors[1 - me.id]
	await wait(1.0)
	var from := me.global_position
	Input.action_press("touch_forward")
	var seen := other.global_position
	var late := 0
	var longest := 0.0
	var last := Time.get_ticks_msec()
	for i in 240:
		await get_tree().physics_frame
		late = maxi(late, m.lan.latency())
		longest = maxf(longest, Time.get_ticks_msec() - last)
		last = Time.get_ticks_msec()
	Input.action_release("touch_forward")
	check("walks %.1f m, sees the other walk %.1f m, %d ms there and back, longest frame %d ms" % [me.global_position.distance_to(from), other.global_position.distance_to(seen), late, longest],
		me.global_position.distance_to(from) > 2 and other.global_position.distance_to(seen) > 2)
	await wait(1.0)
	say("me %v" % me.global_position)
	say("other %v" % other.global_position)
	say("shot")
	await wait(3.0)
	if who == "host":
		other.egg.state = Egg.State.LOST
		sim.damage(other, 1000, me)
	check("match over", await until(func(): return sim.over))
	check("result, place %d" % me.place, await until(func(): return m.menus.page == "result") and me.place == (1 if who == "host" else 2))
	m.menus.lobby.emit()
	await wait(2.0)
	if who == "host": press("Start")
	check("again", await until(func(): return m.session.sim != sim and m.session.sim.running, 40.0))
	await wait(2.0)
	if who == "host":
		if "close" in q:
			say("closing")
			return
		m.leave()
		check("back home", m.menus.page == "home" and not m.lan.on())
	else:
		check("told why it ended: %s" % m.menus.message, await until(func(): return m.menus.page == "lan" and m.menus.message != "", 40.0))
	say("FAILED" if bad else "ALL OK")
	await wait(1.5)
	if not Device.web: get_tree().quit()
