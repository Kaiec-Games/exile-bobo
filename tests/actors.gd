extends SceneTree
## Pictures of the fighters. MODE=lineup|back|outfits|extras|faces|poses|weapons|timing, LEVEL, OUT=/abs/x.png
##   tests/run.sh --resolution 1280x720 -s tests/actors.gd

var views: Array[ActorView] = []
var actors: Array[Actor] = []
var cam: Camera3D

func _initialize() -> void:
	go()

func env(name: String, fallback: String) -> String:
	return OS.get_environment(name) if OS.has_environment(name) else fallback

func stage() -> void:
	var world := WorldEnvironment.new()
	world.environment = Look.make_environment()
	root.add_child(world)
	Quality.use(env("LEVEL", "low"))
	Quality.apply_viewport(root)
	if env("MODE", "lineup") != "perf":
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
	cam.fov = 35
	root.add_child(cam)

func fighter(i: int, at: Vector3, yaw: float) -> int:
	var v := ActorView.new()
	root.add_child(v)
	v.setup(i)
	var a := Actor.new()
	a.id = i
	a.position = at
	a.last_pos = at
	a.yaw = yaw
	a.last_yaw = yaw
	views.append(v)
	actors.append(a)
	return views.size() - 1

## Advances one view as if the actor kept doing this.
func run(k: int, seconds: float, vel := Vector3.ZERO, fps := 60.0) -> void:
	var a := actors[k]
	for i in int(seconds * fps):
		a.last_pos = a.position - Basis(Vector3.UP, a.yaw) * vel / Rules.TICK
		views[k].update_from(a, 1.0, 1.0 / fps)

func shot() -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(env("OUT", "/tmp/actors.png"))
	print("draw calls %d, triangles %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

func look(from: Vector3, at: Vector3, fov := 35.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, at)

func go() -> void:
	await process_frame
	stage()
	var mode := env("MODE", "lineup")
	if mode == "lineup" or mode == "back" or mode == "perf":
		for i in 8:
			var at := Vector3((i % 4) * 1.6 - 2.4, 0, (i / 4) * 2.6)
			if mode != "perf":
				at = Vector3(i * 1.45 - 5.1, 0, 0)
			var k := fighter(i, at, PI if mode == "back" else 0.0)
			actors[k].yaw += 0.35 if i % 2 else -0.35
			actors[k].last_yaw = actors[k].yaw
			actors[k].weapon = [1, 2, 3, 0][i % 4]
			actors[k].tiers = [1, 1 + i % 3, 1 + i % 3, 1 + i % 3, 1]
			run(k, 0.7)
		if mode == "perf":
			look(Vector3(0, 5, -13), Vector3(0, 0.8, 1.3))
		else:
			look(Vector3(0, 1.9, -11.5), Vector3(0, 1.0, 0), 36)
	elif mode == "outfits": # every colour, pattern, hat; the lower row runs
		for i in 14:
			var k := fighter(i % 8, Vector3((i % 7) * 1.5 - 4.5, 0, (i / 7) * -2.6), 0.4 if i % 3 else PI - 0.5)
			views[k].dress([i, (i + 5) % 14, i % 7, i % Outfit.HATS.size(), i % 3, int(i % 4 != 0), i % 3, i % 2])
			actors[k].weapon = [1, 2, 3, 0][i % 4]
			run(k, 0.7, Vector3.ZERO if i < 7 else Vector3(0, 0, -7.2))
		look(Vector3(0, 3.6, -13.5), Vector3(0, 0.95, -1.0), 31.0)
	elif mode == "extras": # horns, glasses and the cape from the front, the side, behind, running, ducking and as a chick
		var looks := [[0, 12, 0, 12, 0, 0, 0, 0], [6, 12, 0, 13, 0, 0, 0, 0], [9, 12, 0, 0, 0, 0, 1, 0], [3, 12, 0, 0, 0, 0, 2, 0], [5, 12, 1, 0, 0, 0, 0, 1]]
		for i in 10:
			var k := fighter(i % 8, Vector3((i % 5) * 1.9 - 3.8, 0, (i / 5) * 3.0), [0.5, -0.4, -0.35, 0.35, 0.7][i % 5] if i < 5 else PI + [0.5, 0.0, 0.3, -PI / 2, -0.4][i % 5])
			views[k].dress(looks[i % 5] if i < 5 else looks[4])
			actors[k].weapon = 1
			if i == 6: actors[k].low = 1.0
			run(k, 1.0, Vector3(0, 0, -7.2) if i in [7, 8] else Vector3.ZERO)
		look(Vector3(0, 3.4, -11.0), Vector3(0, 1.1, 0.8), 36.0)
	elif mode == "faces": # the same from close by, the last two as chicks
		for i in 6:
			var k := fighter(i, Vector3((i % 3) * 1.7 - 1.7, 0, (i / 3) * 1.5), [0.45, -0.3, -0.5, 0.5, 0.4, PI + 0.4][i])
			views[k].dress([[11, 12, 0, 12, 1, 0, 1, 0], [13, 12, 0, 13, 2, 0, 1, 1], [9, 12, 0, 9, 0, 0, 2, 1], [1, 12, 0, 11, 0, 0, 1, 1], [3, 12, 0, 12, 0, 0, 2, 1], [6, 12, 0, 13, 0, 0, 0, 1]][i])
			actors[k].weapon = 1
			actors[k].size = Rules.CHICK_SIZE if i > 3 else 1.0
			if i > 2:
				actors[k].position.y = 1.0
			run(k, 1.0)
		look(Vector3(0, 2.3, -7.0), Vector3(0, 1.75, 0), 36.0)
	elif mode == "close":
		for i in 3:
			var k := fighter(i, Vector3(i * 1.7 - 1.7, 0, 0), [-0.4, PI - 0.5, PI / 2][i])
			actors[k].weapon = 1
			run(k, 0.7)
		look(Vector3(0, 1.9, -6.0), Vector3(0, 1.0, 0))
	elif mode == "poses":
		var names := ["idle", "run a", "run b", "back", "strafe", "jump", "fall", "land", "aim up", "aim down", "recoil", "reload a", "reload b",
			"hook wind", "hook hit", "water", "build", "flinch", "dead a", "dead b", "hook run", "horn run", "glass aim", "turn", "duck", "duck walk", "duck aim"]
		for i in names.size():
			var part := int(env("PART", "0"))
			if i / 12 != part:
				continue
			var at := Vector3(((i % 12) % 4) * 2.4 - 3.6, 0, ((i % 12) / 4) * 3.0)
			var k := fighter(i % 8, at, -PI / 2 + 0.55)
			var a := actors[k]
			var v := views[k]
			var fwd := Vector3(0, 0, -7.2)
			match names[i]:
				"idle": run(k, 1.0)
				"run a": run(k, 1.0, fwd)
				"run b": run(k, 1.12, fwd)
				"back": run(k, 1.0, Vector3(0, 0, 6))
				"strafe": run(k, 1.0, Vector3(7, 0, 0))
				"jump":
					v.on_event({"type": "jump", "actor": a.id})
					run(k, 0.2, Vector3(0, 6, -5))
					a.position.y = 0.8
					run(k, 0.05, Vector3(0, 5, -5))
				"fall":
					a.position.y = 0.6
					run(k, 0.4, Vector3(0, -9, -4))
				"land":
					run(k, 0.3, Vector3(0, -12, 0))
					run(k, 0.09)
				"aim up":
					a.aiming = true
					a.pitch = 0.8
					a.last_pitch = 0.8
					run(k, 0.8)
				"aim down":
					a.aiming = true
					a.pitch = -0.6
					a.last_pitch = -0.6
					run(k, 0.8)
				"recoil":
					a.weapon = 2
					run(k, 0.5)
					v.on_event({"type": "fire", "actor": a.id, "weapon": 2})
					run(k, 0.06)
				"reload a", "reload b":
					run(k, 0.4)
					v.on_event({"type": "reload", "actor": a.id, "time": 1.7})
					a.reloading = 1.7 * (0.65 if names[i] == "reload a" else 0.2)
					run(k, 0.4)
				"hook wind", "hook hit":
					a.weapon = 0
					run(k, 0.5)
					v.on_event({"type": "fire", "actor": a.id, "weapon": 0})
					run(k, 0.07 if names[i] == "hook wind" else 0.2)
				"water":
					a.in_water = true
					a.position.y = -0.0
					run(k, 0.9)
				"build":
					run(k, 0.5)
					v.on_event({"type": "built", "actor": a.id})
					run(k, 0.25)
				"flinch":
					run(k, 0.5)
					v.on_event({"type": "hit", "actor": a.id, "damage": 30.0})
					run(k, 0.06)
				"dead a", "dead b":
					run(k, 0.5)
					a.alive = false
					run(k, 0.35 if names[i] == "dead a" else 0.9)
				"hook run":
					a.weapon = 0
					run(k, 1.05, fwd)
				"horn run":
					a.weapon = 2
					run(k, 1.2, fwd)
				"glass aim":
					a.weapon = 3
					a.aiming = true
					run(k, 0.8)
				"duck", "duck walk", "duck aim":
					a.low = 1.0
					a.aiming = names[i] == "duck aim"
					run(k, 1.12, Vector3(0, 0, -3.6) if names[i] == "duck walk" else Vector3.ZERO)
				"turn": run(k, 0.7, Vector3(5, 0, -5))
			var label := Label3D.new()
			label.text = names[i]
			label.font_size = 40
			label.pixel_size = 0.006
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.position = at + Vector3(0, 0.05, -1.0)
			root.add_child(label)
		look(Vector3(0, 9.0, -9.0), Vector3(0, 0.6, 2.8), 38)
	elif mode == "cycle":
		var kind := env("KIND", "run")
		for i in 8:
			var k := fighter(0, Vector3(i * 1.7 - 5.95, 0, 0), -PI / 2)
			var a := actors[k]
			if kind == "run":
				run(k, 1.0 + i * 2.7 / 7.2 / 8.0, Vector3(0, 0, -7.2))
			elif kind == "back":
				run(k, 1.0 + i * 2.7 / 7.2 / 8.0, Vector3(0, 0, 7.2))
			elif kind == "hook":
				a.weapon = 0
				run(k, 0.5)
				views[k].on_event({"type": "fire", "actor": 0, "weapon": 0})
				run(k, 0.01 + i * 0.055)
			elif kind == "die":
				run(k, 0.5)
				a.alive = false
				run(k, 0.05 + i * 0.21)
			elif kind == "jump":
				run(k, 0.4)
				var vy := 9.6
				var y := 0.0
				views[k].on_event({"type": "jump", "actor": 0})
				for f in int(i * 7.6) + 1:
					vy -= 25.0 / 60.0
					y = maxf(y + vy / 60.0, 0.0)
					if y <= 0.0:
						vy = 0.0
					a.last_pos = Vector3(a.position.x, y - vy / 60.0, a.position.z)
					a.position.y = y
					views[k].update_from(a, 1.0, 1.0 / 60.0)
		look(Vector3(0, 2.6, -13.5), Vector3(0, 0.9, 0), 46)
	elif mode == "weapons":
		for i in 4:
			var m: Node3D = ActorView.WEAPONS[i].instantiate()
			root.add_child(m)
			m.position = Vector3(0, 1.9 - i * 0.55, 0)
			m.rotation.y = PI / 2 + 0.25
			var mat := ShaderMaterial.new()
			mat.shader = ActorView.SHADER
			mat.set_shader_parameter("suit", Look.TIERS[maxi(i, 1)])
			mat.set_shader_parameter("lamp", Look.FOAM)
			for c in m.find_children("*", "MeshInstance3D", true, false):
				c.material_override = mat
		look(Vector3(0, 1.4, -4.2), Vector3(0, 1.05, 0))
	elif mode == "behind":
		var k := fighter(0, Vector3.ZERO, 0.0)
		run(k, 1.0, Vector3(0, 0, -float(env("SPEED", "7"))))
		var k2 := fighter(1, Vector3(1.5, 0, -6), PI)
		run(k2, 1.0)
		var piv := Rules.pivot(Vector3.ZERO, 0.0, false)
		look(piv + Vector3(0, 0.1, 4.2), piv + Vector3(0, -0.2, -3), 65)
	elif mode == "timing":
		for i in 8:
			fighter(i, Vector3(i, 0, 0), 0.0)
		look(Vector3(0, 3, -10), Vector3.ZERO)
		var t := Time.get_ticks_usec()
		for f in 300:
			for k in 8:
				run(k, 1.0 / 60.0, Vector3(0, 0, -7))
		print("update_from: %.1f us per fighter" % ((Time.get_ticks_usec() - t) / 2400.0))
		var far := fighter(0, Vector3(0, 0, 100), 0.0)
		run(far, 2.0)
		print("near updates %d, far updates %d of 120" % [views[0].updates, views[far].updates])
	await shot()
	quit()
