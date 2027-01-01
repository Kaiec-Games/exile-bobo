extends SceneTree
## Two devices in one process, each with its own physics world, connected through a deliberately bad line.
##   tests/run.sh --headless -s tests/lan.gd            # in real time, about 40 s
## "-- 0 0 0": delay in ms one way, extra uneven delay in ms, lost packets in percent (default 25 30 3)

var fails := 0
var a := Side.new()   # host
var b := Side.new()   # guest
var line := Line.new()

## Passes packets on late, unevenly and not all of them.
class Line extends Node:
	var delay := 25.0
	var uneven := 30.0
	var loss := 3.0
	var _in := PacketPeerUDP.new()
	var _out := PacketPeerUDP.new()
	var _back := []
	var _late := []
	var _cut := false
	func open(from: int, to: int) -> void:
		_in.bind(from, "127.0.0.1")
		_out.bind(0, "127.0.0.1")
		_out.set_dest_address("127.0.0.1", to)
	## From now on the packets come from another address of this device, after a pause, like a phone that hops to another Wi-Fi.
	func hop(address: String, to: int) -> void:
		var port := _out.get_local_port()
		_cut = true
		_out.close()
		_late.clear()
		await get_tree().create_timer(1.5).timeout
		_out.bind(port, address)
		_out.set_dest_address(address, to)
		_cut = false
	func _process(_dt: float) -> void: pump()
	func _physics_process(_dt: float) -> void: pump()
	func pump() -> void:
		var now := Time.get_ticks_msec()
		while _in.get_available_packet_count() > 0:
			var p := _in.get_packet()
			_back = [_in.get_packet_ip(), _in.get_packet_port()]
			_keep(now, p, true)
		while _out.get_available_packet_count() > 0:
			_keep(now, _out.get_packet(), false)
		for l in _late.duplicate():
			if l[0] <= now:
				_late.erase(l)
				if l[2]: _out.put_packet(l[1])
				elif _back:
					_in.set_dest_address(_back[0], _back[1])
					_in.put_packet(l[1])
	func _keep(now: int, p: PackedByteArray, there: bool) -> void:
		if not _cut and randf() * 100.0 >= loss:
			_late.append([now + delay + randf() * uneven, p, there])

class Side extends SubViewport:
	var lan := Lan.new()
	var session: Session
	var seen := {}
	var why := ""
	var act := Callable()  # returns the command of this tick
	func _init() -> void:
		own_world_3d = true
		process_physics_priority = -10
		add_child(lan)
		lan.started.connect(_open)
		lan.closed.connect(func(w): why = w)
	func _open(info: Dictionary) -> void:
		if session: session.free()
		seen.clear()
		session = HostSession.new() if info.you == 0 else GuestSession.new()
		add_child(session)
		session.open_match(lan, info)
		session.sim.event.connect(func(e): seen[e.type] = seen.get(e.type, 0) + 1)
		session.start()
	func _physics_process(_dt: float) -> void:
		if session and session.sim.running:
			var c: Command = act.call() if act.is_valid() else null
			if c == null:
				c = Command.new()
				c.yaw = session.me.yaw
			session.send(c)

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func wait(s: float) -> void: await create_timer(s).timeout

func until(test: Callable, limit := 5.0) -> bool:
	var end := Time.get_ticks_msec() + limit * 1000
	while not test.call():
		if Time.get_ticks_msec() > end: return false
		await process_frame
	return true

func _initialize() -> void: go()

func order(move := Vector2.ZERO, yaw := 0.0, buttons := 0, pitch := 0.0) -> Command:
	var c := Command.new()
	c.move = move; c.yaw = yaw; c.buttons = buttons; c.pitch = pitch
	return c

func place(x: Actor, p: Vector3) -> void:
	x.global_position = p; x.last_pos = p; x.velocity = Vector3.ZERO

func go() -> void:
	await process_frame
	var n := OS.get_cmdline_user_args()
	if n.size() == 3:
		line.delay = n[0].to_float(); line.uneven = n[1].to_float(); line.loss = n[2].to_float()
	for x in [a, b, line]: root.add_child(x)
	check("host opens", a.lan.host())
	b.lan.finder.search(true)
	check("found by itself", await until(func(): return b.lan.finder.games.has(a.lan._id)))
	if fails: quit(1); return
	var g: Dictionary = b.lan.finder.games[a.lan._id]
	check("listed as %s" % g, g.people == 1 and not g.busy and g.port == a.lan._port)
	b.lan.join("127.0.0.1", 47899)
	check("nobody there: said so", await until(func(): return b.why == "No answer", 8.0))
	line.open(47890, a.lan._port)
	b.lan.join("127.0.0.1", 47890)
	check("joined", await until(func(): return b.lan.role == Lan.GUEST and a.lan.people.size() == 2))
	check("different names %s" % [b.lan.people], b.lan.people[0].name != b.lan.people[1].name)
	check("list shows 2", await until(func(): return b.lan.finder.games.get(a.lan._id, {}).get("people") == 2))
	check("knows the maps of the other", await until(func(): return a.lan.maps_known() == Maps.LIST.size()))
	a.lan.choose_map(3)
	check("the guest sees the chosen map", await until(func(): return b.lan.map == 3))
	a.lan.choose_map(Maps.RANDOM)
	check("random, too", await until(func(): return b.lan.map == Maps.RANDOM))
	a.lan.people[1].erase("maps") # as if the guest had a version before 0.12
	check("an older version: only the island", a.lan.maps_known() == 1 and Maps.pick(3, a.lan.maps_known(), -1) == 0 and Maps.pick(Maps.RANDOM, 1, 0) == 0)
	await play()
	await leaving()
	print("FAILED" if fails else "ALL OK")
	quit(fails)

func play() -> void:
	a.lan.begin(7, false, 1)
	check("both start", await until(func(): return a.session.sim.running and b.session.sim.running, 15.0))
	var hs := a.session.sim
	var gs := b.session.sim as Replica
	var on_host := hs.actors[1]
	var me := gs.me
	check("1 against 1", hs.actors.size() == 2 and me.id == 1 and hs.actors[0].bot == null and hs.actors[1].bot == null)
	check("far apart %.0f m" % hs.actors[0].position.distance_to(on_host.position), hs.actors[0].position.distance_to(on_host.position) > 60)
	await wait(1.0)
	check("supplies agree", gs.crates.size() == hs.crates.size() and hs.crates.size() > 20)
	# obeys at once, and the host agrees afterwards
	var t0 := gs.corrections
	var from := me.position
	var i := [0]
	var home := atan2(me.position.x, me.position.z)
	b.act = func(): i[0] += 1; return order(Vector2(0, 1), home + sin(i[0] * 0.02) * 0.7, Command.JUMP if i[0] % 50 == 0 else (Command.RUN if i[0] % 200 > 100 else 0))
	await wait(0.05)
	var quick := me.position.distance_to(from)
	await wait(5.0)
	b.act = Callable()
	print("      walked %.1f m, corrections %d, delay %.1f ticks, %d ms" % [me.position.distance_to(from), gs.corrections - t0, gs._delay, b.lan.latency()])
	check("moves without waiting (%.3f m)" % quick, quick > 0.0)
	check("walks", me.position.distance_to(from) > 15)
	check("few corrections: %d in 5 s" % (gs.corrections - t0), gs.corrections - t0 < 15)
	await wait(1.5) # it may just have jumped
	check("same place, %.3f m apart" % me.position.distance_to(on_host.position), me.position.distance_to(on_host.position) < 0.06)
	await hopping(me, on_host)
	# building and laying
	var kind := [Rules.Kind.WALL, Rules.Kind.RAMP]
	for k in kind:
		b.act = func(): var c := order(Vector2.ZERO, me.yaw); c.build = k; return c
		await wait(0.25)
		b.act = Callable()
		await wait(0.4)
	check("built %d, %d here" % [hs.grid.pieces.size(), gs.grid.pieces.size()], hs.grid.pieces.size() >= 2 and hs.grid.pieces.keys() == gs.grid.pieces.keys())
	check("timber %d" % me.timber, me.timber == on_host.timber and me.timber < 100)
	b.act = func(): return order(Vector2.ZERO, me.yaw, Command.EGG)
	await wait(0.1)
	b.act = Callable()
	check("laying shows at once", me.laying > 0)
	await wait(3.0)
	check("egg laid on both", hs.eggs[1].intact() and gs.eggs[1].intact() and gs.eggs[1].position.distance_to(hs.eggs[1].position) < 0.3)
	hs.eggs[1].global_position = on_host.global_position + Vector3(0, 0.6, 0) + on_host.forward() * 1.0 # it may have rolled away
	hs.eggs[1].velocity = Vector3.ZERO
	await wait(0.3)
	b.act = func(): return order(Vector2.ZERO, me.yaw, Command.EGG)
	await wait(0.1)
	b.act = Callable()
	await wait(0.5)
	check("egg picked up", me.held == gs.eggs[1] and on_host.held == hs.eggs[1])
	b.act = func(): return order(Vector2(0, 1), me.yaw + 0.01)
	await wait(1.5)
	check("carried egg in the wings, %.2f m" % gs.eggs[1].position.distance_to(me.position), gs.eggs[1].position.distance_to(me.position) < 1.6)
	b.act = func(): return order(Vector2.ZERO, me.yaw, Command.EGG)
	await wait(0.1)
	b.act = Callable()
	await wait(1.0)
	check("egg put down", me.held == null and on_host.held == null)
	await shooting(hs, gs)

func hopping(me: Actor, on_host: Actor) -> void:
	var own := Finder.own_addresses()
	if own.is_empty():
		print("note  no network, change of address not tested"); return
	await line.hop(own[0], a.lan._port)
	b.act = func(): return order(Vector2(0, 1), me.yaw + 0.02)
	await wait(3.0)
	b.act = Callable()
	await wait(1.0)
	check("another address, same guest: %d change, silent %.1f s, %.3f m apart" % [a.lan._door.moves, (b.session as GuestSession).silence(), me.position.distance_to(on_host.position)],
		a.lan._door.moves == 1 and a.lan.people.size() == 2 and (b.session as GuestSession).silence() < 0.3 and me.position.distance_to(on_host.position) < 0.06)

## The host's fighter runs sideways; the guest aims at what it sees.
func shooting(hs: MatchSim, gs: Replica) -> void:
	var target := hs.actors[0]
	var shooter := hs.actors[1]
	var me := gs.me
	# a floor high above the island, so that nothing is in the way
	for w in [a, b]:
		var s := StaticBody3D.new()
		s.collision_layer = Rules.L_WORLD
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = Vector3(80, 1, 80)
		s.add_child(cs)
		s.position = Vector3(0, 79.5, 0)
		w.session.sim.add_child(s)
	place(target, Vector3(0, 80.1, -14))
	place(shooter, Vector3(0, 80.1, 0))
	target.hp = 100000.0
	await wait(1.0)
	check("moved along with the host, %.2f m" % me.position.distance_to(shooter.position), me.position.distance_to(shooter.position) < 0.1)
	var i := [0]
	a.act = func(): i[0] += 1; return order(Vector2(1 if i[0] % 120 < 60 else -1, 0), 0.0)
	var shots := [0, 0]
	var count_shot := func(e): shots[0] += int(e.type == "fire" and e.actor == 1)
	var count_hit := func(e): shots[1] += int(e.type == "hit" and e.actor == 0)
	b.session.sim.event.connect(count_shot)
	hs.event.connect(count_hit)
	shooter.ammo[1] = 28
	b.act = func():
		var o := gs.actors[0]
		var d := o.position + Vector3(0, 0.9, 0) - Rules.pivot(me.position, me.yaw, false)
		return order(Vector2.ZERO, atan2(-d.x, -d.z), Command.FIRE, atan2(d.y, Vector2(d.x, d.z).length()))
	await wait(4.0)
	b.act = Callable()
	a.act = Callable()
	await wait(0.6)
	print("      %d shots, %d hits, shown %.0f ms late" % [shots[0], shots[1], (gs._delay) / 60.0 * 1000])
	check("shots shown at once, hits judged by what was seen", shots[0] >= 20 and shots[1] > shots[0] * 0.5)
	check("hits reported back", b.seen.get("hit", 0) == shots[1])
	check("bullets agree %s" % [me.ammo], me.ammo == shooter.ammo)
	# a bomb put down, taken, put down again and set off by the guest
	shooter.tiers[4] = 1
	shooter.ammo[4] = 3
	b.act = func(): var o := order(); o.weapon = 4; return o
	await wait(0.8)
	b.act = func(): return order(Vector2.ZERO, 1.5, Command.FIRE)
	await wait(0.3)
	b.act = func(): return order(Vector2.ZERO, 1.5)
	await wait(2.0)
	check("bomb lies on both, bombs left %d" % me.ammo[4], hs.bombs.size() == 1 and gs.bombs.size() == 1 and me.ammo == shooter.ammo and me.ammo[4] == 2 and hs.bombs[0].position.distance_to(gs.bombs[0].position) < 0.05)
	b.act = func(): return order(Vector2.ZERO, 1.5, Command.EGG)
	await wait(0.3)
	b.act = func(): return order(Vector2.ZERO, 1.5)
	await wait(0.4)
	check("taken again on both, bombs left %d" % me.ammo[4], hs.bombs.is_empty() and gs.bombs.is_empty() and me.ammo[4] == 3 and shooter.ammo[4] == 3 and b.seen.get("bomb_taken", 0) == 1 and me.laying <= 0)
	b.act = func(): return order(Vector2.ZERO, 1.5, Command.FIRE)
	await wait(0.3)
	b.act = func(): return order(Vector2.ZERO, 1.5)
	await wait(0.6)
	b.act = func(): return order(Vector2.ZERO, 1.5, Command.AIM)
	await wait(0.4)
	b.act = Callable()
	check("set off on both", hs.bombs.is_empty() and gs.bombs.is_empty() and b.seen.get("blast", 0) == 1 and b.seen.get("trigger", 0) == 1)
	# knocked out: hatches from the egg, then for good
	hs.damage(shooter, 500, target)
	await wait(0.6)
	check("knocked out on both", not me.alive and me.hatching > 0 and b.seen.has("down"))
	await wait(2.6)
	check("hatched as a chick on both", me.alive and me.chick and b.seen.has("hatch") and me.position.distance_to(shooter.position) < 0.3)
	b.act = func(): return order(Vector2(0, 1), 0.0)
	await wait(0.8)
	b.act = Callable()
	await wait(0.5)
	check("chick walks, %.3f m apart" % me.position.distance_to(shooter.position), me.position.distance_to(shooter.position) < 0.06)
	hs.damage(shooter, 500, target)
	check("over on both", hs.over and await until(func(): return gs.over, 2.0))
	check("places %d %d" % [gs.actors[0].place, me.place], gs.actors[0].place == 1 and me.place == 2)

func leaving() -> void:
	a.lan.set_busy(false)
	await wait(0.3)
	a.lan.begin(Maps.join(2, 8), true, 1)
	check("second match with bots", await until(func(): return a.session.sim.running and b.session.sim.running, 15.0) and a.session.sim.actors.size() == 8 and a.session.sim.actors[2].bot != null)
	check("both in the town", Maps.of(b.session.sim.island.seed_value) == 2 and b.session.sim.island.plan != null and b.session.sim.island.props.size() == a.session.sim.island.props.size())
	await wait(4.0)
	var worst := 0.0
	for x in range(2, 8):
		worst = maxf(worst, a.session.sim.actors[x].position.distance_to(b.session.sim.actors[x].position))
	check("bots shown where they are, at most %.2f m behind" % worst, worst < 3.0)
	b.lan.leave()
	check("guest has left", await until(func(): return a.lan.people.size() == 1 and a.seen.has("left"), 3.0) and not a.session.sim.actors[1].in_match())
	b.why = ""
	b.lan.join("127.0.0.1", 47890)
	check("may come back to wait", await until(func(): return b.lan.role == Lan.GUEST))
	a.lan.leave()
	check("told that the host closed", await until(func(): return b.why == "The host has closed the game", 3.0))
	check("disappears from the list", await until(func(): return b.lan.finder.games.is_empty(), 6.0))
