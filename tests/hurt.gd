extends SceneTree
## Falling, the sniper against a dodo of full health, and how much timber fits.
##   tests/run.sh --headless --fixed-fps 60 -s tests/hurt.gd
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

## Health left after a fall from this height onto a floor high above the island.
func drop(a: Actor, h: float) -> float:
	a.restore(Vector3(0, 80.0 + h, 0))
	a.grounded = false
	for i in 200:
		await physics_frame
		if a.grounded or not a.alive:
			break
	return a.hp

func go() -> void:
	await process_frame
	sim = MatchSim.new()
	root.add_child(sim)
	sim.setup(5, [])
	for a in sim.actors:
		a.bot = null
		a.cmd = Command.new()
	var floor_ := StaticBody3D.new()
	floor_.collision_layer = Rules.L_WORLD
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = Vector3(20, 1, 20)
	floor_.add_child(c)
	floor_.position = Vector3(0, 79.5, 0)
	sim.add_child(floor_)
	sim.event.connect(func(e: Dictionary): log_.append(e))
	sim.start()
	await ticks(2)
	var a := sim.actors[0]
	var left := {}
	for h in [3.0, 6.0, 7.8, 12.0, 16.0]:
		left[h] = await drop(a, h)
	print("      health after 3, 6, 7.8, 12 and 16 m: ", left.values().map(func(x): return roundi(x)))
	check("two storeys and a jump do not hurt", left[3.0] == 100 and left[6.0] == 100 and left[7.8] == 100)
	check("then it gets worse", left[12.0] < 75 and left[12.0] > 45 and left[16.0] < 35 and left[16.0] > 5)
	a.restore(Vector3(0, 92, 0))
	a.armor = 100
	await ticks(90)
	check("armor does not help", a.armor == 100 and a.hp < 75)
	await drop(a, 19.0)
	var out: Array = log_.filter(func(e): return e.type == "out" and e.actor == 0)
	check("six storeys are deadly and it is said why", not a.alive and out.size() == 1 and out[0].fell and out[0].by == -1)
	# into the sea
	a.place = 0
	sim.tide = 84.0
	sim.last_tide = 84.0
	await drop(a, 20.0)
	check("water breaks the fall: %d" % a.hp, a.alive and a.hp > 90)
	sim.tide = -20.0
	# sniper
	var b := sim.actors[1]
	b.kills = 0
	b.weapon = Rules.Weapon.GLASS
	b.tiers[3] = 1
	var glass: Dictionary = Rules.WEAPONS[Rules.Weapon.GLASS]
	var shoot := func(armor: float, head: bool) -> float:
		a.restore(Vector3(0, 80.1, 0))
		a.armor = armor
		sim.strike(b, {"collider": a, "position": a.global_position + Vector3(0, 1.6 if head else 0.8, 0), "normal": Vector3.UP}, glass)
		return a.hp
	check("head: out at once", shoot.call(0.0, true) <= 0 and not a.alive)
	check("head with armor: still there", shoot.call(50.0, true) > 0)
	check("body: once no, twice yes", shoot.call(0.0, false) > 0 and glass.dmg * 2 >= 100)
	# timber
	a.timber = 190
	var got: Dictionary = a.take({"type": "timber"})
	check("timber stops at %d" % Rules.MAX_TIMBER, a.timber == Rules.MAX_TIMBER and got.amount == 10 and a.take({"type": "timber"}).amount == 0)
	await close_by()
	print("FAILED" if fails else "ALL OK")
	quit(fails)

## The hook swings wide, and every further pump gun brings shells.
func close_by() -> void:
	var a := sim.actors[2]
	var b := sim.actors[3]
	for o in [0, 1]: sim.actors[o].restore(Vector3(8, 80.1, 4 + o * 3)) # out of the way
	for side: float in [0.0, 0.5, -0.5, 1.2]:
		a.restore(Vector3(0, 80.1, 0))
		b.restore(Basis(Vector3.UP, side) * Vector3(0, 0, -2.4) + Vector3(0, 80.1, 0))
		a.cmd = Command.new()
		a.tiers[0] = 1
		a.weapon = Rules.Weapon.HOOK
		await ticks(20)
		a.cmd.buttons = Command.FIRE
		await ticks(3)
		a.cmd.buttons = 0
		print("      %.0f degrees aside: %.0f health left" % [rad_to_deg(side), b.hp])
		check("hit beside the crosshair" if absf(side) < 1.0 else "not all around", (b.hp < 100.0) == (absf(side) < 1.0))
		await ticks(30)
	b.restore(Vector3(0, 80.1, -2.2))
	a.restore(Vector3(0, 80.1, 0))
	a.cmd.buttons = Command.FIRE
	var n := 0
	while b.alive and n < 300:
		n += 1
		await ticks(1)
	a.cmd.buttons = 0
	check("knocked out with the hook after %.1f s" % (n / 60.0), n > 40 and n < 120)
	const H := Rules.Weapon.HORN
	a.tiers[H] = 0
	a.ammo[H] = 0
	var got := []
	for tier in [1, 1, 2, 1, 1, 1]:
		var l := a.take({"type": "weapon", "id": H, "tier": tier})
		got.append([a.ammo[H], l.type])
	check("pump gun fills up: %s" % [got], got.map(func(g): return g[0]) == [5, 10, 15, 20, 20, 20] and got[3][1] == "weapon" and got[4][1] == "timber" and a.tiers[H] == 2)
	a.weapon = H
	a.reloading = 0.0
	a._reload()
	check("nothing to reload then", a.reloading == 0.0)
	a._fill()
	check("and reloading takes nothing away", a.ammo[H] == 20)
