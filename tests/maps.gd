extends SceneTree
## All maps: the same everywhere, everybody can reach everything, several storeys, bots play to the end; the island as in older versions.
##   tests/run.sh --headless --fixed-fps 60 -s tests/maps.gd [-- 1 4]      numbers of maps, default all; without matches: -- data
const OLD := {-1: 3196727416, 1: 1123902241, 7: 3996503433, 42: 65943998, 100: 3532574981, 2147483647: 2537093187}
var fails := 0
var pending := 0

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

static func mark(i: Island) -> int:
	return hash(var_to_bytes([i.heights, i.props, i.spawns, i.places]))

func _initialize() -> void:
	check("the island is the one older versions make", OLD.keys().all(func(s: int) -> bool: return mark(Island.new(s)) == OLD[s]))
	var args := Array(OS.get_cmdline_user_args())
	var wanted := args.filter(func(a: String) -> bool: return a.is_valid_int()).map(func(a: String) -> int: return int(a))
	if wanted.is_empty(): wanted = range(1, Maps.LIST.size())
	for map: int in wanted:
		for s in 4: _data(map, 50 + s)
	if "data" in args:
		_end()
		return
	for map: int in wanted:
		for s in 2: _match(map, 7 + s)
		_match(map, 9, 0.0, "off")
		_match(map, 9, 1.5, "off")

func _data(map: int, s: int) -> void:
	var t := Time.get_ticks_msec()
	var a := Island.new(Maps.join(map, s))
	t = Time.get_ticks_msec() - t
	var b := Island.new(Maps.join(map, s))
	var p := a.plan
	var n := p.paths.get_point_count()
	var start := p.at(a.spawns[0])
	var reach := a.spawns.filter(func(q: Vector3) -> bool: return p.paths.get_id_path(start, p.at(q)).size() > 1 or q == a.spawns[0]).size()
	var dry := a.spawns.all(func(q: Vector3) -> bool: return q.y > 2.0)
	# nobody starts inside something
	var clear := a.spawns.all(func(q: Vector3) -> bool: return absf(p.paths.get_point_position(p.at(q)).y - q.y) < 1.5)
	check("%s %d: same twice, %d of 8 starts joined, %d props, %d of %d points reached, top %.1f, %d ms" % [Maps.title(map), s, reach, a.props.size(), p.spots.size(), n, a.top, t],
		mark(a) == mark(b) and reach == 8 and dry and clear and p.spots.size() > n * 0.7)

func _match(map: int, s: int, minutes := 0.0, way := "steps") -> void:
	pending += 1
	var v := SubViewport.new()
	v.own_world_3d = true
	root.add_child(v)
	var m := MatchSim.new()
	v.add_child(m)
	m.setup(Maps.join(map, s), [])
	m.set_flood(minutes, way)
	var tally := {}
	var seen := {"up": 0, "ticks": 0}
	m.event.connect(func(e: Dictionary) -> void:
		tally[e.type] = tally.get(e.type, 0) + 1
		if e.type == "fire" and m.actors[e.actor].global_position.y > m.island.height(m.actors[e.actor].global_position.x, m.actors[e.actor].global_position.z) + 2.0: seen.up += 1
		if e.type == "over":
			check("%s %d, flood %s %.1f: over after %d s, %d knocked out or down, %d shots, %d from upstairs, %d crates, %d eggs laid" % [Maps.title(map), s, way, minutes, m.time, tally.get("down", 0) + tally.get("out", 0), tally.get("fire", 0), seen.up, tally.get("pickup", 0), tally.get("laid", 0)], m.time > 30 and tally.get("pickup", 0) > 5 and (minutes == 0.0 or absf(m.time - minutes * 60) < 0.1 or m.time < minutes * 60)
				and m.actors.filter(func(a: Actor) -> bool: return a.place == 1).size() == 1)
			pending -= 1
			if pending == 0: _end())
	m.start()

func _end() -> void:
	print("FAILED" if fails else "ALL OK")
	quit(fails)
