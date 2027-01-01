extends SceneTree
## When the sea rises: in steps, without a break, not at all, with a time limit.
##   tests/run.sh --headless --fixed-fps 60 -s tests/flood.gd
var fails := 0

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func sim(minutes: float, way: String, map := 0) -> MatchSim:
	var m := MatchSim.new()
	root.add_child(m)
	m.setup(Maps.join(map, 7), ["A"])
	m.set_flood(minutes, way)
	m.running = true
	return m

## Moves only the sea. Returns when it covered the highest ground, the largest step back and the number of warnings.
func rise(m: MatchSim, most := 1200.0) -> Array:
	var said := [0]
	m.event.connect(func(e: Dictionary) -> void: said[0] += int(e.type == "tide"))
	var t := 0.0
	var back := 0.0
	var still := 0.0
	while t < most and m.tide < m.island.top:
		var was := m.tide
		m._move_tide(1.0 / 60)
		back = maxf(back, was - m.tide)
		still += 1.0 / 60 if m.tide == was else 0.0
		t += 1.0 / 60
	return [t, back, said[0], still]

func _initialize() -> void:
	for map in [0, 2]:
		var usual := rise(sim(0, "steps", map))
		check("%s as usual: %d s, %d warnings" % [Maps.title(map), usual[0], usual[2]], usual[2] >= 3 and usual[3] > 30 and usual[1] == 0)
		for way: String in ["steps", "steady"]:
			for minutes in [3, 15]:
				var r := rise(sim(minutes, way, map))
				check("%s, %s, %d min: %d s, %d s still, %d warnings" % [Maps.title(map), way, minutes, r[0], r[3], r[2]], absf(r[0] - minutes * 60) < 3 and r[1] < 0.001 and (r[3] < 1 and r[2] == 1 if way == "steady" else r[3] > 30 and r[2] > 1))
	var off := sim(0, "off")
	check("off: stays dry, no end", rise(off, 900.0)[2] == 0 and off.tide == 0 and not off.over)
	var m := sim(3, "off")
	m.actors[3].kills = 4
	m.actors[5].kills = 4
	m.actors[5].hp = 30
	var ends := []
	m.event.connect(func(e: Dictionary) -> void: if e.type == "over": ends.append(e))
	rise(m, 181.0)
	check("time limit: the best wins %s" % [ends], ends.size() == 1 and ends[0].winner == 3 and m.actors[3].place == 1 and m.actors[5].place == 2 and m.over)
	print("FAILED %d" % fails if fails else "ALL OK")
	quit(fails)
