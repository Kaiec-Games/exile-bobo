extends SceneTree
## The rules of the egg, without a window: godot --headless --path . --fixed-fps 60 -s tests/egg.gd
var fails := 0
var sim: MatchSim
var log: Array[Dictionary] = []

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func saw(type: String) -> int:
	return log.filter(func(e): return e.type == type).size()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

## A fresh match without bots, everyone far apart on decks in the air; actor 0 looks north.
func fresh() -> Actor:
	if sim:
		sim.get_parent().queue_free()
	var v := SubViewport.new()
	v.own_world_3d = true
	root.add_child(v)
	sim = MatchSim.new()
	v.add_child(sim)
	sim.setup(7, [])
	log.clear()
	sim.event.connect(func(e): log.append(e))
	sim.start()
	for id in sim.crates.keys():
		sim.crates.erase(id)
	for a in sim.actors:
		a.bot = null
		a.cmd = Command.new()
		a.position = Vector3(-70 + a.id * 20, 60.15, 0)
		for x in range(-1, 2):
			for z in range(-2, 3):
				_deck(a.position + Vector3(x * 4, 0, z * 4))
	await ticks(30)
	log.clear()
	return sim.actors[0]

func _deck(at: Vector3) -> void:
	var c := Vector2i(floori(at.x / 4), floori(at.z / 4))
	sim.grid.place(sim.grid._slot(Rules.Kind.DECK, c, 60.0, Vector2i(0, -1)), null)

func press(a: Actor, b: int) -> void:
	a.cmd.buttons |= b
	await ticks(2)
	a.cmd.buttons &= ~b
	await ticks(1)

func lay(a: Actor) -> void:
	await press(a, Command.EGG)
	await ticks(roundi(Rules.LAY_TIME * 60) + 20)

func _initialize() -> void:
	if OS.get_cmdline_user_args().has("roll"): roll()
	else: go()

func go() -> void:
	var c := Command.new()
	c.buttons = Command.EGG | Command.JUMP
	check("egg button survives the wire", Command.decode(c.encode()).buttons == c.buttons)

	var a: Actor = await fresh()
	await press(a, Command.EGG)
	a.cmd.move = Vector2(0, 1)
	var from := a.position
	await ticks(60)
	check("cannot walk while laying", a.position.distance_to(from) < 0.05 and a.laying > 0)
	a.cmd.move = Vector2.ZERO
	await ticks(90)
	check("laid behind and lies still", a.egg.state == Egg.State.FREE and saw("laid") == 1 and a.egg.velocity.length() < 0.1 and a.egg.position.z > a.position.z + 0.5)

	await press(a, Command.EGG)
	check("picked up", a.held == a.egg and a.egg.state == Egg.State.CARRIED)
	a.cmd.buttons = Command.FIRE
	a.cmd.build = Rules.Kind.WALL
	a.cmd.move = Vector2(0, 1)
	from = a.position
	await ticks(60)
	var way := from.distance_to(a.position)
	check("carrying: no shot, no wall, half speed (%.1f m/s)" % way, saw("fire") == 0 and saw("built") == 0 and way < Rules.SPEED * 0.55 and way > 2.0)
	a.cmd = Command.new()
	sim.damage(a, 20.0, sim.actors[1])
	check("a hit does not shake it loose", a.held == a.egg)
	await press(a, Command.EGG)
	check("let go", a.held == null and a.egg.state == Egg.State.FREE)
	a.cmd.buttons = Command.FIRE
	await ticks(5)
	check("fires again at once", saw("fire") > 0)
	a.cmd = Command.new()
	await ticks(60)

	# nothing lies inside an egg
	var spot := a.egg.global_position
	var second := sim.eggs[1]
	var third := sim.eggs[2]
	second.lay(spot)
	third.lay(spot + Vector3(0.1, 0, 0))
	await ticks(90)
	var near := minf(minf(a.egg.position.distance_to(second.position), a.egg.position.distance_to(third.position)), second.position.distance_to(third.position))
	check("eggs lie side by side, %.2f m apart" % near, near > 0.8 and near < 2.0)
	second.lay(a.position + Vector3(0.1, 0.5, 0))
	await ticks(60)
	var beside := Vector2(second.position.x - a.position.x, second.position.z - a.position.z).length()
	check("a dodo standing still is no place for an egg, %.2f m" % beside, beside > 0.8 and beside < 2.0)
	for g in [second, third]:
		g.lose("broken")
	log.clear()

	# hatching
	var at := a.egg.position
	a.position += Vector3(0, 0, 6)
	await ticks(2)
	sim.damage(a, 999.0, sim.actors[1])
	check("down, not out", saw("down") == 1 and saw("out") == 0 and not a.alive and sim.alive_count() == 8)
	await ticks(roundi(Rules.HATCH_TIME * 60) + 3)
	check("hatches as a chick at the egg", a.alive and a.chick and a.position.distance_to(at) < 1.5 and a.hp == Rules.CHICK_HP and a.tiers == [1, 0, 0, 0, 0])
	sim.damage(a, 999.0, sim.actors[1])
	check("a fresh chick is safe", a.alive)
	await ticks(100)

	# stomping
	var b := sim.actors[1]
	b.position = a.position + Vector3(0, 3.0, 0)
	b.velocity = Vector3.ZERO
	await ticks(50)
	check("stomped flat and extinct", saw("stomp") == 1 and saw("out") == 1 and a.place == 8 and sim.alive_count() == 7)

	# without an egg there is no second life
	sim.damage(sim.actors[2], 999.0, b)
	check("no egg, out", saw("out") == 2 and sim.alive_count() == 6)

	# the waiting egg is destroyed
	a = await fresh()
	b = sim.actors[1]
	await lay(a)
	sim.damage(a, 999.0, b)
	a.egg.hurt(999.0, Vector3.FORWARD, b)
	check("egg broken before hatching: out", saw("out") == 1 and a.place == 8 and a.hatching == 0)

	# theft: it hatches in the thief's wings
	a = await fresh()
	b = sim.actors[1]
	await lay(a)
	b.position = a.egg.position + Vector3(0, 0.2, 1.0)
	a.position += Vector3(0, 0, -7)
	await ticks(20)
	await press(b, Command.EGG)
	check("a foreign egg can be carried", b.held == a.egg)
	sim.damage(a, 999.0, sim.actors[2])
	await ticks(roundi(Rules.HATCH_TIME * 60) + 3)
	check("hatches in the thief's wings", a.alive and b.held == null and a.position.distance_to(b.position) < 2.5)

	# kicking, falling, drowning
	a = await fresh()
	b = sim.actors[1]
	await lay(a)
	b.position = a.egg.position + Vector3(-2.5, -0.2, 0)
	b.cmd.yaw = -PI / 2
	b.cmd.move = Vector2(0, 1)
	await ticks(40)
	check("kicked, %.1f m/s" % a.egg.velocity.length(), saw("egg_kick") > 0 and a.egg.last_touch == b.id)
	b.cmd = Command.new()
	await ticks(300)
	check("falls off the edge and is gone", a.egg.state == Egg.State.LOST and saw("egg_lost") == 1)
	a = await fresh()
	await lay(a)
	sim.tide = a.egg.position.y + 0.1
	await ticks(3)
	check("the sea takes the egg", a.egg.state == Egg.State.LOST and log.filter(func(e): return e.type == "egg_lost" and e.how == "tide").size() == 1)

	# floor breaks under it: one storey is fine
	a = await fresh()
	await lay(a)
	var low := a.egg.position
	var piece: Piece = sim.ray(low, low + Vector3.DOWN, Rules.L_PIECE).collider
	sim.grid.place(sim.grid._slot(Rules.Kind.DECK, piece.cell, piece.base - 3.0, Vector2i(0, -1)), null)
	sim.grid.remove(piece)
	await ticks(90)
	check("survives one storey", a.egg.state == Egg.State.FREE and a.egg.position.y < low.y - 2.5)

	# sniper: no knock-out at full health, but the egg rolls
	a = await fresh()
	var s: Dictionary = Rules.WEAPONS[3]
	check("sniper leaves a healthy dodo standing", s.dmg * Rules.HEAD_FACTOR < 100.0)
	a.weapon = Rules.Weapon.GLASS
	a.tiers[3] = 3; a.ammo[3] = 1; a.spare = 0
	await lay(sim.actors[1])
	var e := sim.actors[1].egg
	sim.strike(a, {"collider": e, "position": e.position, "normal": Vector3.UP}, s)
	await ticks(5)
	check("sniper only rolls an egg", e.hp == Rules.EGG_HP and e.velocity.length() > 1.0)
	a.cmd.buttons = Command.FIRE
	await ticks(300)
	check("sniper runs dry", a.ammo[3] == 0 and a.reloading <= 0 and saw("fire") == 1)

	print("FAILED" if fails else "ALL OK")
	quit(fails)

## Rolling on the real island, from many places. Runs alone: -- roll
func roll() -> void:
	await fresh()
	var far := 0.0; var lost := 0; var moving := 0; var fast := 0.0
	for round_ in 6:
		for g in sim.eggs:
			var p := sim.dry_point(1.0)
			g.state = Egg.State.UNLAID
			g.lay(p + Vector3(0, 0.6, 0))
			g.set_meta("from", p)
		for i in 60:
			await ticks(8)
			for g in sim.eggs:
				if g.state == Egg.State.FREE: fast = maxf(fast, Vector2(g.velocity.x, g.velocity.z).length())
		for g in sim.eggs:
			if g.state == Egg.State.LOST: lost += 1
			else:
				far += g.position.distance_to(g.get_meta("from"))
				moving += int(g.velocity.length() > 0.3)
		sim.tide = 0.0; sim.rising = false; sim.phase_left = 30.0
	print("      48 eggs on the island after 8 s: %.1f m on average, %d still rolling, %d lost, fastest %.1f m/s" % [far / maxf(1, 48 - lost), moving, lost, fast])
	check("never faster than a running dodo", fast < Rules.SPEED)
	check("most eggs come to rest on land", lost + moving < 16)
	print("FAILED" if fails else "ALL OK")
	quit(fails)
