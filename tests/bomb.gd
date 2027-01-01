extends SceneTree
## Bombs: putting down, taking, trigger, touching, what a blast breaks, and how they travel to other devices.
##   tests/run.sh --headless --fixed-fps 60 -s tests/bomb.gd
const B := Rules.Weapon.BOMB
const TOP := Vector3(0, 80, 0)
var fails := 0
var sim: MatchSim
var log_ := []

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func count(t: String) -> int:
	return log_.filter(func(e): return e.type == t).size()

## Everybody far away, a and b on the floor, no bombs left.
func fresh(gap := 8.0) -> void:
	for b in sim.bombs.duplicate():
		sim._drop(b)
	for a in sim.actors:
		a.restore(TOP + Vector3(-9 + a.id * 2.0, 0.05, 25))
		a.cmd = Command.new()
	var me := sim.actors[0]
	me.restore(TOP + Vector3(0, 0.05, 0))
	sim.actors[1].restore(TOP + Vector3(0, 0.05, -gap))
	me.weapon = B
	me.tiers[B] = 1
	me.ammo[B] = 3
	me._cool = 0.0
	await ticks(3)
	log_.clear()

func press(a: Actor, b: int, t := 1) -> void:
	a.cmd.buttons = b
	await ticks(t)
	a.cmd.buttons = 0
	await ticks(1)

func lay(by: int, at: Vector3) -> Bomb:
	sim.place_bomb(sim.actors[by], at)
	var b: Bomb = sim.bombs[-1]
	b.global_position = at + Vector3(0, Bomb.RADIUS + 0.05, 0)
	b.velocity = Vector3.ZERO
	b._arm = 0.0
	return b

func go() -> void:
	await process_frame
	sim = MatchSim.new()
	root.add_child(sim)
	sim.setup(5, [])
	for a in sim.actors:
		a.bot = null
	var floor_ := StaticBody3D.new()
	floor_.collision_layer = Rules.L_WORLD
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = Vector3(80, 1, 80)
	floor_.add_child(c)
	floor_.position = TOP - Vector3(0, 0.5, 0)
	sim.add_child(floor_)
	sim.event.connect(func(e: Dictionary): log_.append(e))
	sim.start()
	await ticks(2)
	var me := sim.actors[0]
	var foe := sim.actors[1]

	await fresh(30.0)
	await press(me, Command.FIRE)
	check("one press puts down one", sim.bombs.size() == 1 and me.ammo[B] == 2)
	await ticks(60)
	var far := me.global_position.distance_to(sim.bombs[0].global_position)
	var at := sim.bombs[0].global_position
	await ticks(60)
	check("lies %.1f m away and stays there" % far, far > 1.5 and far < 3.2 and sim.bombs[0].global_position.distance_to(at) < 0.01 and count("blast") == 0)
	await press(me, Command.AIM, 5)
	check("the trigger sets it off", sim.bombs.is_empty() and count("blast") == 1 and count("trigger") == 1 and not me.aiming)
	check("only its owner was near", log_.all(func(e): return e.type != "hit" or e.actor == 0))
	me.cmd.buttons = Command.AIM
	await ticks(40)
	me.cmd.buttons = Command.AIM | Command.FIRE
	await ticks(20)
	check("a held trigger does nothing to the next one", sim.bombs.size() == 1)

	await fresh(2.6)
	await press(me, Command.FIRE)
	await ticks(20)
	check("not at once beside a dodo", count("blast") == 0)
	await ticks(30)
	check("but a moment later: %d health left" % foe.hp, count("blast") == 1 and foe.alive and foe.hp < 60 and me.hp > foe.hp)

	await fresh(30.0)
	var sl := StaticBody3D.new()
	sl.collision_layer = Rules.L_WORLD
	var sc := CollisionShape3D.new()
	sc.shape = BoxShape3D.new()
	(sc.shape as BoxShape3D).size = Vector3(6, 0.4, 6)
	sl.add_child(sc)
	sl.transform = Transform3D(Basis(Vector3.RIGHT, 0.7), TOP + Vector3(20, 2, 0))
	sim.add_child(sl)
	await ticks(2)
	var onto := lay(0, TOP + Vector3(20, 3.5, 0))
	await ticks(60)
	at = onto.global_position
	await ticks(60)
	check("does not roll down a slope", onto.global_position.distance_to(at) < 0.01 and at.y > TOP.y + 1.0 and Vector2(at.x - 20, at.z).length() < 0.05)
	sl.free()

	# taken again: by its owner, by others, safe from then on
	await fresh(2.4)
	lay(0, TOP + Vector3(0, 0, 2.0))
	await ticks(2)
	await press(me, Command.EGG)
	check("the owner takes it back", sim.bombs.is_empty() and me.ammo[B] == 4 and count("bomb_taken") == 1 and count("blast") == 0 and me.laying == 0)
	foe.ammo[B] = 0
	foe.tiers[B] = 0
	lay(0, TOP + Vector3(1.6, 0, -2.4))
	await ticks(2)
	await press(foe, Command.EGG)
	check("another one takes it", sim.bombs.is_empty() and foe.ammo[B] == 1 and foe.tiers[B] == 1 and count("blast") == 0)
	await press(me, Command.AIM)
	check("safe: the trigger of the first owner does nothing", count("blast") == 0)
	foe.weapon = B
	foe._cool = 0.0
	await press(foe, Command.FIRE)
	check("and now it belongs to whoever took it", sim.bombs.size() == 1 and sim.bombs[0].by == foe.id)
	await fresh(30.0)
	me.ammo[B] = 6
	lay(2, TOP + Vector3(1.8, 0, 0))
	await ticks(2)
	check("no room for a seventh", me.bomb_near() == null)
	me.ammo[B] = 0
	check("out of reach from further away", me.bomb_near() != null and foe.bomb_near() == null)
	me.egg.lay(TOP + Vector3(0.6, 0.5, 0))
	check("an egg that is closer comes first", me.bomb_near() == null)
	me.egg.state = Egg.State.UNLAID

	await fresh(20.0)
	lay(0, TOP + Vector3(0, 0, -5))
	me.cmd.move = Vector2(0, 1)
	await ticks(45)
	check("its owner may walk over it", count("blast") == 0 and me.global_position.z < -5.0)
	me.cmd.move = Vector2.ZERO
	me.restore(TOP + Vector3(6, 0.05, 6))
	foe.cmd.yaw = PI
	foe.cmd.move = Vector2(0, 1)
	await ticks(150)
	check("others may not", count("blast") == 1 and foe.hp < 40)

	await fresh(30.0)
	var speed := 0.0
	lay(0, me.global_position + Vector3(1.0, 0, 0))
	await ticks(2)
	me.cmd.buttons = Command.AIM
	for i in 4:
		await ticks(1)
		speed = maxf(speed, me.velocity.length())
	check("hurts its owner less and throws it: %d health, %.1f m/s" % [me.hp, speed], me.hp > 45 and me.hp < 80 and speed > 6.0)
	await fresh(30.0)
	me.hp = 10
	lay(0, me.global_position + Vector3(0.6, 0, 0))
	await press(me, Command.AIM)
	var out: Array = log_.filter(func(e): return e.type in ["out", "down"])
	check("an own bomb is nobody's win", out.size() == 1 and out[0].by == -1 and out[0].own and me.kills == 0)

	await fresh(6.0)
	for t in [[Rules.Kind.WALL, 0], [Rules.Kind.DECK, 0], [Rules.Kind.WALL, 1], [Rules.Kind.WALL, 5]]:
		sim.grid.add(sim.grid._slot(t[0], Vector2i(t[1], 1), 80.0, Vector2i(0, -1)), 900 + sim.grid.pieces.size())
	await ticks(2)
	lay(0, TOP + Vector3(3, 0, 4.6))
	await ticks(2)
	sim.trigger(me)
	await ticks(2)
	check("breaks several parts at once, not those far away: %d left" % sim.grid.pieces.size(), sim.grid.pieces.size() == 1)
	for p in sim.grid.pieces.values(): sim.grid.remove(p)

	var hurt := []
	for wall in [false, true]:
		await fresh(6.0)
		if wall:
			var t := sim.grid._slot(Rules.Kind.WALL, Vector2i(0, -1), 80.0, Vector2i(0, 1))
			foe.restore(t.xf.origin + Vector3(0, 0.05, -1.2))
			sim.grid.add(t, 950)
			await ticks(2)
			lay(0, t.xf.origin + Vector3(0, 0, 1.0))
		else:
			lay(0, foe.global_position + Vector3(0, 0, 2.2))
		await ticks(2)
		sim.trigger(me)
		hurt.append(100.0 - foe.hp)
	check("a wall takes most of it: %d instead of %d" % [hurt[1], hurt[0]], hurt[1] < hurt[0] * 0.5 and hurt[1] > 0)

	await fresh(30.0)
	foe.egg.lay(TOP + Vector3(4, 0.5, 0))
	me.egg.lay(TOP + Vector3(4, 0.5, 6.0))
	lay(0, TOP + Vector3(4.7, 0, 0))
	await ticks(3)
	sim.trigger(me)
	check("breaks an egg beside it, not one further away", foe.egg.state == Egg.State.LOST and me.egg.state == Egg.State.FREE)
	me.egg.state = Egg.State.UNLAID

	await fresh(30.0)
	lay(0, TOP + Vector3(6, 0, 0)); lay(2, TOP + Vector3(8, 0, 0)); lay(2, TOP + Vector3(20, 0, 0))
	await ticks(3)
	sim.trigger(me)
	check("one sets off the next, not those far away", count("blast") == 2 and sim.bombs.size() == 1)
	sim.strike(me, {"collider": sim.bombs[0], "position": sim.bombs[0].global_position, "normal": Vector3.UP}, Rules.WEAPONS[1])
	check("a shot sets one off", count("blast") == 3 and sim.bombs.is_empty())

	lay(0, Vector3(0, sim.tide - 1.0, 0) - Vector3(0, 1, 0))
	await ticks(2)
	check("the sea takes it", sim.bombs.is_empty() and count("bomb_lost") == 1 and count("blast") == 3)

	await fresh(30.0)
	me.ammo[B] = 5
	var got := me.take({"type": "weapon", "id": B, "tier": 1})
	check("six at most", me.ammo[B] == 6 and got.type == "weapon" and me.take({"type": "weapon", "id": B, "tier": 1}).type == "timber")

	lay(0, TOP + Vector3(6, 0, 0)); lay(2, TOP + Vector3(9, 0, 0))
	await ticks(3)
	var s := StreamPeerBuffer.new()
	s.data_array = Wire.world(sim)
	var w := Wire.read_world(s, sim.actors.size())
	var same: bool = w.bombs.size() == 2
	for b in sim.bombs:
		same = same and w.bombs[b.id][0] == b.by and w.bombs[b.id][1].distance_to(b.global_position) < 0.01
	check("arrives whole on other devices", same and w.actors[0].weapon == B and s.get_available_bytes() == 0)
	var k := Command.new()
	k.weapon = B
	check("can be chosen over the network", Command.decode(k.encode()).weapon == B)
	print("FAILED" if fails else "ALL OK")
	quit(fails)
