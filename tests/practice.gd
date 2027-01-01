extends SceneTree
## Walks through every step of the practice island with real commands. With OUT also pictures.
##   TW_HOME=/tmp/x OUT=/abs/folder tests/run.sh --resolution 1280x720 -s tests/practice.gd -- --level=low      (or --headless)
var m: Node
var sim: Practice
var me: Actor
var out := OS.get_environment("OUT")
var fails := 0
var cmd := Command.new()

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func shot(n: String) -> void:
	if out:
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

## Keeps sending cmd until `done` says so, at most `seconds`.
func until(done: Callable, seconds: float) -> bool:
	for i in int(seconds * 60):
		m.input.yaw = cmd.yaw
		m.input.pitch = cmd.pitch
		m.session.send(cmd)
		await physics_frame
		if done.call(): return true
	return false

func face(p: Vector3, height := 1.0) -> void:
	for i in 3: # the shoulder moves with the view
		var d := p + Vector3(0, height, 0) - Rules.pivot(me.global_position, cmd.yaw, cmd.has(Command.AIM), me.size, me.low)
		cmd.yaw = atan2(-d.x, -d.z)
		cmd.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func walk_to(p: Vector3, near: float, seconds := 12.0, buttons := 0) -> bool:
	cmd.buttons = buttons
	cmd.pitch = -0.1
	cmd.move = Vector2(0, 1)
	var ok := await until(func():
		var d := p - me.global_position
		cmd.yaw = atan2(-d.x, -d.z)
		return Vector2(d.x, d.z).length() < near, seconds)
	cmd.move = Vector2.ZERO
	cmd.buttons = 0
	return ok

func press(b: int) -> void:
	cmd.buttons = b
	await until(func(): return false, 0.06)
	cmd.buttons = 0
	await until(func(): return false, 0.06)

func done(step: String) -> void:
	check("%s, then %s" % [step, sim.id()], Practice.STEPS[sim.step - 1][0] == step)

func shoot(w: int, target: int, aim := false) -> bool:
	var s := sim.step
	cmd.weapon = w
	await until(func(): return false, 0.4)
	cmd.weapon = -1
	return await until(func():
		cmd.buttons = Command.AIM if aim else 0
		face(sim.actors[target].global_position)
		cmd.buttons |= Command.FIRE
		return sim.step > s, 14.0)

func go() -> void:
	await process_frame
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await create_timer(0.5).timeout
	m.practice()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	m.input.active = false # the test steers
	sim = m.session.sim
	me = m.session.me
	m.set_physics_process(false)
	await until(func(): return false, 0.6)
	await shot("p_01_start")
	await walk_to(sim.mark, 2.0); done("walk")
	await walk_to(sim.mark, 2.0)
	check("walking is not enough for running", sim.id() == "run")
	await walk_to(sim.mark + Vector3(0, 0, 9), 1.0)
	await walk_to(sim.mark, 2.0, 6.0, Command.RUN); done("run")
	await until(func(): return false, 0.3)
	await shot("p_03_barrels")
	await walk_to(Vector3(0, 0, 13.6), 0.6)
	check("barrels stop a walker", not await walk_to(Vector3(0, 0, 8), 0.8, 1.0))
	await walk_to(Vector3(0, 0, 8), 1.0, 3.0, Command.JUMP)
	await walk_to(sim.mark, 1.0, 3.0); done("jump")
	check("beam stops who stands", not await walk_to(Vector3(0, 0, -1.5), 0.8, 2.0))
	await until(func(): return false, 0.2)
	cmd.buttons = Command.DUCK
	cmd.move = Vector2(0, 1); cmd.yaw = 0.0
	await until(func(): return absf(me.position.z - 2.0) < 0.3, 3.0)
	cmd.move = Vector2.ZERO
	await until(func(): return false, 0.3)
	await shot("p_04_duck")
	cmd.buttons = 0
	await until(func(): return false, 0.3)
	check("stays down under the beam", me.low > 0.9)
	await walk_to(sim.mark, 1.0, 5.0, Command.DUCK); done("duck")
	await until(func(): return false, 0.3)
	check("stands up again", me.low == 0.0)
	cmd.weapon = 0
	await walk_to(Vector3(-13, 0, -6), 1.5, 5.0)
	cmd.weapon = -1
	face(Vector3(-13, sim.island.height(-13, -6), -6), 1.4)
	cmd.buttons = Command.FIRE
	await until(func(): return sim.id() != "hook", 5.0); done("hook")
	await walk_to(sim.at(Vector2(0, -3)), 1.0, 6.0)
	await shoot(1, 3); done("rattler")
	await shot("p_07_horn")
	await shoot(2, 1); done("horn")
	await shoot(3, 5, true); await shot("p_08_glass"); done("glass")
	await walk_to(sim.at(Vector2(4, -4.9)), 0.5, 6.0)
	await shoot(4, 1); await shot("p_09_bomb"); done("bomb")
	cmd = Command.new()
	await until(func(): return me.alive, 4.0)
	await until(func(): return false, 0.8)
	cmd.yaw = PI
	await press(Command.FIRE)
	await until(func(): return false, 0.7)
	await shot("p_09_defuse")
	await press(Command.EGG); done("defuse")
	cmd = Command.new()
	await walk_to(sim.at(Vector2(9, -3)), 1.0, 6.0)
	for k in [Rules.Kind.WALL, Rules.Kind.DECK, Rules.Kind.RAMP]:
		cmd.yaw += 1.2
		cmd.build = k
		await until(func(): return false, 0.15)
		cmd.build = Rules.Kind.NONE
		await until(func(): return false, 0.3)
	done("build")
	for p in sim.grid.pieces.values() if sim.grid.pieces is Dictionary else sim.grid.pieces: sim.grid.hurt(p, 9999.0)
	await until(func(): return false, 0.3)
	await press(Command.EGG)
	await until(func(): return sim.id() != "lay", 4.0); done("lay")
	for i in 3:
		await walk_to(me.egg.global_position, 0.6, 6.0)
		await until(func(): return me.egg.velocity.length() < 0.1, 5.0)
	await until(func(): return sim.id() != "kick", 1.0); done("kick")
	await walk_to(me.egg.global_position, 1.5, 9.0)
	await press(Command.EGG)
	check("holds the egg", me.held == me.egg)
	await walk_to(sim.at(Vector2(24, 12)), 1.0, 14.0)
	await walk_to(sim.mark, 1.0, 9.0)
	await shot("p_12_hut")
	await press(Command.EGG); done("carry")
	await walk_to(sim.at(Vector2(24, -4)), 1.5, 9.0)
	await walk_to(sim.eggs[6].global_position, 1.5, 9.0)
	await press(Command.EGG)
	await until(func(): return false, 0.3)
	await shot("p_13_steal")
	await walk_to(sim.mark, 1.0, 12.0)
	await press(Command.EGG); done("steal")
	await walk_to(sim.mark, 2.6, 9.0)
	await until(func(): return false, 0.4)
	await shot("p_14_chick")
	for i in 4: # jump towards it, then steer in the air until above it
		if sim.id() != "stomp": break
		cmd.buttons = Command.JUMP
		await until(func():
			var d: Vector3 = sim.actors[7].position - me.position
			d.y = 0.0
			var want := (d * 5.0 - me.velocity * 0.6) / Rules.SPEED
			var local := Basis(Vector3.UP, -cmd.yaw) * want
			cmd.move = Vector2(local.x, -local.z).limit_length(1.0)
			if me.velocity.y < 0: cmd.buttons = 0
			return sim.id() != "stomp" or (me.is_on_floor() and cmd.buttons == 0), 2.0)
		cmd.move = Vector2.ZERO
	await until(func(): return sim.id() != "stomp", 1.5); done("stomp")
	await until(func(): return sim.id() != "hatch", 9.0); done("hatch")
	check("a chick", me.chick)
	await until(func(): return not me.chick, 14.0)
	check("grown up again with everything", me.alive and me.size == 1.0 and me.tiers.min() > 0)
	await until(func(): return sim.actors.all(func(a): return a.alive), 3.0)
	check("everybody stands again", sim.actors.all(func(a): return a.alive))
	await until(func(): return me.can_lay(), 3.0)
	check("may lay another egg", me.can_lay())
	sim.damage(me, 999.0, null)
	await until(func(): return me.alive, 3.0)
	check("without an egg it gets up again", me.alive and not sim.over)
	m.leave()
	await until_frames(5)
	m.play()
	check("a normal match follows", not (m.session.sim is Practice) and m.marks == null)
	print("FAILED" if fails else "ALL OK")
	quit(fails)

func until_frames(n: int) -> void:
	for i in n: await process_frame
