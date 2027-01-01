extends SceneTree
## A small fort with damaged, collapsing and ghost parts, and all kinds of supply buoys.
##   MODE=fort|pop|loot|stress LEVEL=low OUT=/abs/x.png tests/run.sh --resolution 1280x720 -s tests/pieces.gd

var view: BuildView
var cam: Camera3D
var next := 1

func _initialize() -> void:
	go()

func env(name: String, fallback: String) -> String:
	return OS.get_environment(name) if OS.has_environment(name) else fallback

func build(kind: int, x: float, y: float, z: float, yaw := 0.0) -> int:
	view.on_event({"type": "built", "piece": next, "kind": kind, "xf": Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z)), "actor": 0})
	next += 1
	return next - 1

func crate(id: int, at: Vector3, loot: Dictionary) -> void:
	view.on_event({"type": "crate", "crate": id, "at": at, "loot": loot})

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func go() -> void:
	await process_frame
	var world := WorldEnvironment.new()
	world.environment = Look.make_environment()
	root.add_child(world)
	Quality.use(env("LEVEL", "low"))
	Quality.apply_viewport(root)
	root.scaling_3d_scale = 1.0
	root.msaa_3d = Viewport.MSAA_4X
	var sun := Look.make_sun()
	Quality.apply_sun(sun)
	Look.balance(sun, world.environment)
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Look.GRASS
	ground.material_override = gm
	root.add_child(ground)
	cam = Camera3D.new()
	cam.fov = 50
	root.add_child(cam)
	view = BuildView.new()
	root.add_child(view)
	var mode := env("MODE", "fort")
	var loot := [{"type": "armor"}, {"type": "health"}, {"type": "timber"}, {"type": "weapon", "id": 1, "tier": 1},
		{"type": "weapon", "id": 2, "tier": 2}, {"type": "weapon", "id": 3, "tier": 3}]

	if mode == "loot":
		for i in 6:
			crate(i, Vector3(i * 1.8 - 4.5, 0, 0), loot[i])
		cam.fov = 40
		cam.look_at_from_position(Vector3(0, 3.0, 10.5), Vector3(0, 1.3, 0))
		await wait(0.8)
	elif mode == "churn":
		# build and break in random order, then every standing part must own exactly its slot
		var rng := RandomNumberGenerator.new()
		var live := {}
		for i in 600:
			if live.is_empty() or rng.randf() < 0.6:
				var at := Vector3(rng.randi() % 20 * 4.0, 0, rng.randi() % 20 * 4.0)
				live[build(1 + rng.randi() % 3, at.x, 0, at.z)] = at
			else:
				var id: int = live.keys()[rng.randi() % live.size()]
				view.on_event({"type": "broken", "piece": id})
				live.erase(id)
			if i % 40 == 0:
				await wait(0.1)
		await wait(0.6)
		var bad := 0
		var shown := 0
		for pool in view._pieces.values():
			shown += pool.swarm.mm.visible_instance_count
		for id in live:
			var it = view._built[id]
			var t: Transform3D = it.pool.swarm.mm.get_instance_transform(it.slot)
			bad += int(not t.is_equal_approx(it.xf))
		print("churn: %d standing, %d drawn, %d wrong, %d still moving" % [live.size(), shown, bad, view._moving.size()])
	elif mode == "stress":
		for i in Rules.MAX_PIECES:
			build(1 + i % 3, (i % 21) * 4.0 - 40, 0, (i / 21) * 4.0 - 20)
		for i in 40:
			crate(i, Vector3((i % 10) * 4.0 - 18, 0, 8.0 + (i / 10) * 3.0), loot[i % 6])
		view.show_ghost(Rules.Kind.WALL, Transform3D(Basis.IDENTITY, Vector3(0, 0, 12)), true)
		cam.look_at_from_position(Vector3(0, 45, 60), Vector3(0, 0, 0))
		await wait(0.8)
	else:
		# a two storey tower with a ramp up, seen from a corner
		var W := Rules.Kind.WALL
		var R := Rules.Kind.RAMP
		var D := Rules.Kind.DECK
		var walls: Array[int] = []
		for level in 2:
			var y := level * 3.0
			walls.append(build(W, -2, y, -4))
			walls.append(build(W, 2, y, -4))
			walls.append(build(W, -4, y, -2, PI / 2))
			walls.append(build(W, -4, y, 2, PI / 2))
		walls.append(build(W, -2, 0, 4))
		walls.append(build(W, 4, 0, -2, PI / 2))
		for x in [-2, 2]:
			for z in [-2, 2]:
				if x != 2 or z != 2:
					build(D, x, 3, z)
		build(D, 2, 0, 2)
		build(D, -2, 6, -2)
		build(D, 2, 6, -2)
		build(R, 2, 0, 2)
		build(R, -2, 3, 2, PI)
		build(R, 10, 0, 0, PI / 2)
		build(D, 6, 3, 0)
		crate(1, Vector3(6.5, 0, 4), loot[0])
		crate(2, Vector3(2, 6.1, -2), loot[5])
		await wait(0.5)
		view.on_event({"type": "piece_hurt", "piece": walls[1], "hp": 0.6})
		view.on_event({"type": "piece_hurt", "piece": walls[8], "hp": 0.15})
		view.show_ghost(W, Transform3D(Basis.IDENTITY, Vector3(6, 0, -4)), true)
		cam.look_at_from_position(Vector3(12, 9.5, 16), Vector3(0.5, 2.4, -0.5))
		if mode == "pop":
			view.show_ghost(R, Transform3D(Basis.IDENTITY, Vector3(6, 0, 4)), false)
			view.on_event({"type": "broken", "piece": walls[9]})
			build(W, 6, 0, 2)
			await wait(0.09)
		else:
			await wait(0.6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(env("OUT", "/tmp/pieces.png"))
	print("draw calls %d, triangles %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()
