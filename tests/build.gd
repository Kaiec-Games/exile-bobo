extends SceneTree
## The rules of building, without a window: godot --headless --path . --fixed-fps 60 -s tests/build.gd
var fails := 0
var sim: MatchSim
var a: Actor

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func ticks(n: int) -> void:
	for i in n: await physics_frame

func _initialize() -> void: go()

## Actor 0 alone on a large flat floor high above the island.
func fresh() -> void:
	if sim: sim.get_parent().queue_free()
	var v := SubViewport.new()
	v.own_world_3d = true
	root.add_child(v)
	sim = MatchSim.new()
	v.add_child(sim)
	sim.setup(7, [])
	var s := StaticBody3D.new()
	s.collision_layer = Rules.L_WORLD
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(120, 2, 120)
	s.add_child(c)
	s.position = Vector3(0, 59, 0)
	sim.add_child(s)
	sim.start()
	for x in sim.actors:
		x.bot = null
		x.cmd = Command.new()
		x.position = Vector3(-50 + x.id * 5, 60.1, 50)
	a = sim.actors[0]
	a.position = Vector3(2, 60.1, 2)
	a.timber = 500
	await ticks(20)

func press(kind: int) -> int:
	var had := sim.grid.pieces.size()
	a.cmd.build = kind
	await ticks(2)
	a.cmd.build = Rules.Kind.NONE
	await ticks(2)
	return sim.grid.pieces.size() - had

func at(kind: int, x: int, z: int, base: float, d := Vector2i(0, -1)) -> Piece:
	var g := sim.grid
	var t := g._slot(kind, Vector2i(x, z), 60.0 + base, d)
	g.place(t, a)
	return g.pieces.get(t.key)

func go() -> void:
	await process_frame
	await fresh()
	for k in [[Rules.Kind.WALL, "wall"], [Rules.Kind.RAMP, "ramp"], [Rules.Kind.DECK, "floor"]]:
		check("%s on the ground" % k[1], await press(k[0]) == 1)
	await fresh()
	a.cmd.buttons = Command.JUMP
	await ticks(14)
	a.cmd.buttons = 0
	check("in the air, %.1f m up" % (a.position.y - 60), a.position.y > 60.8 and not a.grounded)
	for k in [Rules.Kind.WALL, Rules.Kind.RAMP, Rules.Kind.DECK]:
		check("nothing in the air", sim.grid.target(a, k).is_empty())
	await ticks(60)
	a.pitch = 0.9; a.cmd.pitch = 0.9
	await ticks(2)
	check("no floating roof", await press(Rules.Kind.DECK) == 0)
	a.cmd.pitch = 0.0
	check("walls first", await press(Rules.Kind.WALL) == 1)
	a.cmd.pitch = 0.9
	await ticks(2)
	check("then the roof", await press(Rules.Kind.DECK) == 1)

	# a long ramp: ten parts, only the first one reaches the ground
	await fresh()
	var parts := []
	for i in 10:
		parts.append(at(Rules.Kind.RAMP, 5, 5 - i, i * 3.0))
	var other := at(Rules.Kind.WALL, 12, 5, 0.0)
	await ticks(5)
	sim.grid.remove(parts[9])
	await ticks(60)
	check("the top breaks, the rest stands", sim.grid.pieces.size() == 10)
	sim.grid.remove(parts[4])
	await ticks(8)
	var soon := sim.grid.pieces.size()
	await ticks(60)
	check("broken in the middle: only what is above falls, one after the other (%d, then %d)" % [soon, sim.grid.pieces.size()], sim.grid.pieces.size() == 5 and soon > 5)
	sim.grid.remove(parts[0])
	await ticks(60)
	check("the base breaks: all of it falls, others stand", sim.grid.pieces.values() == [other])

	# two legs
	await fresh()
	var l := at(Rules.Kind.WALL, 5, 5, 0.0)
	var r := at(Rules.Kind.RAMP, 5, 5, 0.0)
	at(Rules.Kind.DECK, 5, 5, 3.0)
	await ticks(3)
	sim.grid.remove(l)
	await ticks(40)
	check("one of two supports is enough", sim.grid.pieces.size() == 2)
	sim.grid.remove(r)
	await ticks(40)
	check("without the second it falls", sim.grid.pieces.is_empty())

	# the limit
	await fresh()
	for i in 5: at(Rules.Kind.RAMP, 5, 5 - i, i * 3.0)
	for i in Rules.MAX_PIECES - 5: at(Rules.Kind.WALL, -14 + (i % 14) * 2 - 0, -13 + (i / 14) * 2 % 26, (i / 182) * 3.0)
	await ticks(3)
	var full := sim.grid.pieces.size()
	var t0 := Time.get_ticks_usec()
	at(Rules.Kind.WALL, 13, 13, 0.0); at(Rules.Kind.WALL, 13, 9, 0.0)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	await ticks(60)
	check("limit of %d (%d) takes loose parts, not buildings, %.1f ms" % [Rules.MAX_PIECES, full, ms], sim.grid.pieces.size() == Rules.MAX_PIECES and ms < 20)
	print("FAILED" if fails else "ALL OK")
	quit(fails)
