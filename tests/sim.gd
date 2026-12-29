extends SceneTree
## Rules without a window: godot --headless --path . --fixed-fps 60 -s tests/sim.gd [-- 100 101]   seeds, default four matches
var fails := 0
var sims: Array[MatchSim] = []
var pending := 0

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func _initialize() -> void:
	var c := Command.new()
	c.tick = 70000; c.move = Vector2(0.6, -0.8); c.yaw = -2.1; c.pitch = 0.7; c.buttons = 5; c.weapon = 3; c.build = Rules.Kind.DECK
	var d := Command.decode(c.encode())
	check("command survives the wire", d.tick == 70000 and d.move.distance_to(c.move) < 0.02 and absf(d.yaw - c.yaw) < 0.001 and absf(d.pitch - c.pitch) < 0.0001 and d.buttons == 5 and d.weapon == 3 and d.build == Rules.Kind.DECK)
	check("short packet is refused", Command.decode(PackedByteArray([1, 2])) == null)
	var a := Island.new(42)
	var b := Island.new(42)
	check("same seed, same island", a.heights == b.heights and a.props.size() == b.props.size() and a.props[-1].xf == b.props[-1].xf)
	for s in 20:
		var isl := Island.new(1000 + s)
		var low := 99.0
		for p in isl.spawns: low = minf(low, p.y)
		if low < 1.0 or isl.top < 14 or isl.top > 45: check("island %d usable: spawn %.1f top %.1f props %d" % [s, low, isl.top, isl.props.size()], false)
	print("island: top %.1f, %d props" % [a.top, a.props.size()])
	# several complete matches at once, each in its own world
	var seeds := Array(OS.get_cmdline_user_args()).map(func(x): return int(x))
	for s in seeds if seeds else [100, 101, 102, 103]:
		var v := SubViewport.new()
		v.own_world_3d = true
		root.add_child(v)
		var m := MatchSim.new()
		v.add_child(m)
		m.setup(s, [])
		var tally := {}
		m.event.connect(func(e): tally[e.type] = tally.get(e.type, 0) + 1; if e.type == "over": _done(m, tally))
		m.start()
		sims.append(m); pending += 1

func _done(m: MatchSim, tally: Dictionary) -> void:
	var places := []
	for a in m.actors: places.append(a.place)
	places.sort()
	check("match ends after %d s, places %s, pieces %d" % [m.time, places, m.grid.pieces.size()], m.time > 40 and places[0] == 1 and places[1] == 2)
	print("      ", tally)
	pending -= 1
	if pending == 0:
		print("FAILED" if fails else "ALL OK")
		quit(fails)
