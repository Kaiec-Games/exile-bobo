extends SceneTree
## Waiting on top of a high ramp must not be a way to win: how long somebody who only stands there lasts against bots.
##   tests/run.sh --headless --fixed-fps 60 -s tests/siege.gd [-- <seeds>]
var pending := 0
var times := []
var fails := 0

func _initialize() -> void:
	for a in Array(OS.get_cmdline_user_args()) if OS.get_cmdline_user_args() else ["1", "2", "3", "4", "5", "6"]:
		_one(int(a))

func _one(s: int) -> void:
	pending += 1
	var v := SubViewport.new()
	v.own_world_3d = true
	root.add_child(v)
	var m := MatchSim.new()
	v.add_child(m)
	m.setup(s, ["Camper"])
	m.start()
	await physics_frame
	await physics_frame
	# six ramps in a row, a floor at the end with walls round it
	var me := m.actors[0]
	var d := Vector2i(1, 0)
	var c := Vector2i(floori(me.position.x / 4), floori(me.position.z / 4))
	var y := snappedf(me.position.y, 1.5)
	for i in 6: m.grid.place(m.grid._slot(Rules.Kind.RAMP, c + d * i, y + i * 3, d), me)
	m.grid.place(m.grid._slot(Rules.Kind.DECK, c + d * 6, y + 18, d), me)
	me.position = Vector3((c.x + 6.5) * 4, y + 18.2, (c.y + 0.5) * 4)
	me.last_pos = me.position
	me.velocity = Vector3.ZERO
	var tally := {"ramps": 0}
	var done := func(how: String) -> void:
		if tally.has("done"): return
		tally.done = true
		times.append(m.time if how != "won" else 999.0)
		print("      %d: %s after %d s, %d parts broken" % [s, how, m.time, tally.ramps])
		m.running = false
		pending -= 1
		if pending == 0: _end()
	m.event.connect(func(e: Dictionary) -> void:
		if e.type == "broken": tally.ramps += 1
		if e.type in ["down", "out"] and e.actor == 0: done.call("fell" if e.get("fell", false) else ("knocked out" if e.by >= 0 else "drowned"))
		if e.type == "over": done.call("won" if e.winner == 0 else "lost"))

func _end() -> void:
	times.sort()
	var won := times.filter(func(t: float) -> bool: return t > 900).size()
	print("half of them last no longer than %d s, %d of %d win" % [times[times.size() / 2], won, times.size()])
	fails = int(won > times.size() / 4)
	print("FAILED" if fails else "ALL OK")
	quit(fails)
