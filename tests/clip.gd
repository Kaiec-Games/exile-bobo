extends SceneTree
## Do barrel, beak and tail stay out of walls, slopes and roofs? Measures how deep the drawn mesh reaches in.
##   TW_HOME=/tmp/x OUT=/abs/x.png tests/run.sh --resolution 1280x720 -s tests/clip.gd     (headless without OUT)
## With "-- match --watch --seed=7": how often a barrel is inside something while bots play.
const LIMIT := 0.06
var fails := 0

func _initialize() -> void: go()

func block(at: Vector3, size: Vector3, turn := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Rules.L_WORLD
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = size
	b.add_child(c)
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Look.WOOD_LIGHT
	m.material_override = mat
	b.add_child(m)
	b.transform = Transform3D(Basis.from_euler(turn), at)
	root.add_child(b)
	return b

func depth(p: Vector3, boxes: Array) -> float:
	var worst := 0.0
	for b: StaticBody3D in boxes:
		var q: Vector3 = b.global_transform.affine_inverse() * p
		var h: Vector3 = b.get_child(0).shape.size / 2
		worst = maxf(worst, minf(h.x - absf(q.x), minf(h.y - absf(q.y), h.z - absf(q.z))))
	return worst

func deepest(v: ActorView, boxes: Array) -> Array:
	var gun := v._weapons[v._weapon]
	var g := 0.0
	for p in gun.mesh.get_faces(): g = maxf(g, depth(gun.global_transform * p, boxes))
	var at := v._model.global_transform
	var beak: Vector3 = at * (v._p[ActorView.B.HEAD] + v._g[ActorView.B.HEAD] * (Vector3(0, 1.5, -0.66) - v._rest[ActorView.B.HEAD]))
	var tail: Vector3 = at * (v._p[ActorView.B.TAIL2] + v._g[ActorView.B.TAIL2] * (Vector3(0, 1.1, 0.78) - v._rest[ActorView.B.TAIL2]))
	return [g, depth(beak, boxes), depth(tail, boxes)]

func in_match() -> void:
	var m: Node = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await create_timer(1.0).timeout
	var seen := 0
	var inside := 0
	var why := {}
	var until := Time.get_ticks_msec() + 40000
	while Time.get_ticks_msec() < until:
		await physics_frame
		if m.session == null: continue
		for a: Actor in m.session.sim.actors:
			var v: ActorView = m.fighters[a.id]
			if not a.alive or a.held or a.laying > 0 or v._swing < 1.0: continue
			var tip := v.muzzle()
			seen += 1
			var hit: Dictionary = m.session.sim.ray(a.global_position + Vector3(0, 1.15 * a.size, 0), tip, Rules.L_WORLD | Rules.L_PIECE, a)
			if hit:
				inside += 1
				var k := "weapon %d %s %s%s%s" % [a.weapon, "piece" if hit.collider is Piece else "world", "moving " if a.velocity.length() > 2.0 else "still ", "chick " if a.chick else "", "far" if m.get_viewport().get_camera_3d().global_position.distance_to(a.position) > 60.0 else "near"]
				why[k] = why.get(k, 0) + 1
	print("%d looks, barrel inside something in %.2f %%" % [seen, 100.0 * inside / maxi(seen, 1)])
	print(why)
	quit()

func go() -> void:
	await process_frame
	if "match" in OS.get_cmdline_user_args():
		in_match()
		return
	var world := WorldEnvironment.new()
	world.environment = Look.make_environment()
	root.add_child(world)
	Quality.use("low")
	var sun := Look.make_sun()
	Quality.apply_sun(sun); Look.balance(sun, world.environment); root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	cam.look_at_from_position(Vector3(-9, 10, 9), Vector3(0, 0.5, 0.5))
	# name, pitch, boxes around a bird that looks along -Z
	var wall := [Vector3(0, 2, -0.93), Vector3(2.4, 4, 1)]
	var cases := [["wall", 0.0, [wall]], ["wall, looking up", 0.7, [wall]], ["wall, looking down", -0.7, [wall]],
		["wall behind", 0.0, [[Vector3(0, 1, 0.93), Vector3(2.4, 2, 1)]]], ["wall on the right", 0.0, [[Vector3(0.93, 1, -0.5), Vector3(1, 2, 3)]]],
		["wall at an angle", 0.0, [[Vector3(0, 2, -1.05), Vector3(4, 4, 1), Vector3(0, 0.5, 0)]]],
		["steep slope", 0.0, [[Vector3(0, 0.45, -1.42), Vector3(2.4, 1, 4), Vector3(0.75, 0, 0)]]],
		["ground, looking down", -1.2, []], ["wall and roof", 0.0, [wall, [Vector3(0, 2.5, 0), Vector3(2.4, 0.6, 2.4)]]]]
	var ground := block(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	var views := []
	for w in 4:
		for i in cases.size():
			var at := Vector3((i - 4) * 5.0, 0, (w - 1.5) * 8.0)
			var boxes := [ground]
			for b in cases[i][2]: boxes.append(block(at + b[0], b[1], b[2] if b.size() > 2 else Vector3.ZERO))
			var v := ActorView.new()
			root.add_child(v)
			v.setup(i % 8)
			var a := Actor.new()
			a.id = i % 8
			a.position = at; a.last_pos = at
			a.pitch = cases[i][1]; a.last_pitch = a.pitch
			a.weapon = w
			views.append([v, a, boxes, w, cases[i][0]])
	for i in 3: await physics_frame
	for e in views:
		for k in 60: e[0].update_from(e[1], 1.0, 1.0 / 60.0)
		var d := deepest(e[0], e[2])
		var ok: bool = maxf(d[0], maxf(d[1], d[2])) <= LIMIT
		fails += int(not ok)
		print("%s  %-22s weapon %d   weapon %.2f  beak %.2f  tail %.2f m inside" % ["ok   " if ok else "FAIL ", e[4], e[3], d[0], d[1], d[2]])
	if OS.has_environment("OUT"):
		cam.look_at_from_position(Vector3(-24, 13, 1), Vector3(-9, 0.5, -5))
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("OUT"))
	print("FAILED %d" % fails if fails else "ALL OK")
	quit(int(fails > 0))
