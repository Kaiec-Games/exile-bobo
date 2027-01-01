extends SceneTree
## The camera in narrow places: never inside rock or houses, and the dodo stays in sight between built parts.
##   TW_HOME=$(mktemp -d) OUT=/abs/folder tests/run.sh --resolution 1600x720 --fixed-fps 60 -s tests/camera.gd -- --level=low --seed=7
var m: Node
var sim: MatchSim
var me: Actor
var out := OS.get_environment("OUT")
var fails := 0

func _initialize() -> void: go()

func check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)

func frames(n: int) -> void:
	for i in n: await process_frame

func shot(n: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless": return
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])

func inside(mask: int, r := 0.19) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = SphereShape3D.new()
	q.shape.radius = r
	q.transform.origin = m.camera.global_position
	q.collision_mask = mask
	return not sim.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func part(kind: int, x: int, z: int, base: float, d := Vector2i(0, -1)) -> void:
	sim.grid.place(sim.grid._slot(kind, Vector2i(x, z), 60.0 + base, d), me)

func clear() -> void:
	for p in sim.grid.pieces.values(): sim.grid.remove(p)
	await frames(30)

func stand(at: Vector3, yaw: float, pitch: float) -> void:
	me.position = at; me.last_pos = at; me.velocity = Vector3.ZERO
	m.input.yaw = yaw; m.input.pitch = pitch
	await frames(50)

func go() -> void:
	await process_frame
	m = load("res://main.tscn").instantiate()
	m.pause_unfocused = false
	root.add_child(m)
	await frames(60)
	m.play()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sim = m.session.sim
	me = m.session.me
	for a in sim.actors:
		if a != me:
			a.bot = null
			a.cmd = Command.new()
	await houses()
	# a floor high above the island
	var s := StaticBody3D.new()
	s.collision_layer = Rules.L_WORLD | Rules.L_GROUND
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(60, 2, 60)
	s.add_child(c)
	var g := MeshInstance3D.new()
	g.mesh = BoxMesh.new()
	g.mesh.size = c.shape.size
	g.material_override = StandardMaterial3D.new()
	g.material_override.albedo_color = Look.GRASS
	s.add_child(g)
	s.position = Vector3(0, 59, 0)
	sim.add_child(s)
	var mid := Vector3(2, 60.1, 2)
	await stand(mid, 0.0, -0.1)
	check("nothing is cut in the open", not m.camera.blocked and m.sight.open == 0.0)
	# a narrow room, walls stand in the middle of their cells
	for z in [-1, 0]:
		part(Rules.Kind.WALL, 0, z, 0)
		for x in [-1, 1]: part(Rules.Kind.WALL, x, z, 0, Vector2i(1, 0))
		for x in [-1, 0, 1]: part(Rules.Kind.DECK, x, z, 3)
	for v in [["room", 0.0, -0.1], ["room_up", 0.8, 0.7], ["room_down", 2.4, -0.8]]:
		await stand(Vector3(2, 60.1, 0), v[1], v[2])
		await shot(v[0])
		check("%s: %.1f m away, cut %s" % [v[0], m.camera.global_position.distance_to(m.camera.focus), m.camera.blocked], m.camera.global_position.distance_to(m.camera.focus) > 2.0 and not inside(Rules.L_GROUND))
	await clear()
	# under, on and behind ramps
	for z in 3: part(Rules.Kind.RAMP, 0, -z, z * 3.0)
	for v in [["ramp_under", Vector3(2, 60.1, -3.5), 0.0, 0.0], ["ramp_side", Vector3(-1, 60.1, 0.5), PI / 2, 0.1], ["ramp_on", Vector3(2, 64.8, -2.0), 0.0, 0.5], ["ramp_back", Vector3(2, 64.8, -2.0), PI, -0.2]]:
		await stand(v[1], v[2], v[3])
		await shot(v[0])
		check("%s: %.1f m away" % [v[0], m.camera.global_position.distance_to(m.camera.focus)], m.camera.global_position.distance_to(m.camera.focus) > 1.8 and not inside(Rules.L_GROUND))
		if v[0] == "ramp_side": check("the posts below a ramp are cut", m.sight.open == 1.0)
	await clear()
	# the back right at a built wall, straight and at an angle
	part(Rules.Kind.WALL, 0, 0, 0)
	for v in [["back", 0.0, 0.0], ["back_angle", 0.5, -0.3], ["back_up", -0.4, 0.5]]:
		await stand(Vector3(2, 60.1, 1.4), v[1], v[2])
		await shot(v[0])
		check("%s at a wall: %.1f m away, cut %.0f" % [v[0], m.camera.global_position.distance_to(m.camera.focus), m.sight.open], m.sight.open == 1.0 and m.camera.global_position.distance_to(m.camera.focus) > 2.0)
	await clear()
	await frames(30)
	check("whole again", m.sight.open == 0.0)
	print("FAILED" if fails else "ALL OK")
	quit(int(fails > 0))

## Turns quickly beside every big thing on the island.
func houses() -> void:
	var places: Array[Vector3] = []
	var space := sim.get_world_3d().direct_space_state
	for i in 4000:
		if places.size() >= 40: break
		var x := fposmod(i * 37.7, 150.0) - 75.0
		var z := fposmod(i * 91.3, 150.0) - 75.0
		var p := Vector3(x, sim.island.height(x, z) + 0.1, z)
		if p.y < 1.5: continue
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = SphereShape3D.new()
		q.shape.radius = 0.5
		q.collision_mask = Rules.L_WORLD
		q.transform.origin = p + Vector3.UP * 1.2
		if space.intersect_shape(q, 1): continue
		q.shape.radius = 1.4
		q.collision_mask = Rules.L_SOLID
		if space.intersect_shape(q, 1).is_empty(): continue
		places.append(p)
	var low := 0
	var near := 0
	var hidden := 0
	var n := 0
	var shots := 0
	for p in places:
		me.position = p; me.last_pos = p
		me.hp = 100.0
		await frames(3)
		for k in 45:
			m.input.yaw += 0.21
			m.input.pitch = sin(k * 0.35) * 0.9
			await process_frame
			n += 1
			var eye: Vector3 = m.camera.global_position
			var middle := me.position + Vector3(0, 1.2, 0)
			low += int(eye.y < sim.island.height(eye.x, eye.z) + 0.1)
			near += int(eye.distance_to(middle) < 1.4)
			if k == 20 and shots < 8:
				await shot("place_%d" % shots)
				shots += 1
			var q := PhysicsRayQueryParameters3D.create(eye, middle, Rules.L_SOLID)
			q.hit_from_inside = true
			hidden += int(not space.intersect_ray(q).is_empty() and m.sight.open < 0.3)
	check("turning at %d walls, %d frames: below the ground %d, inside the dodo %d, hidden %d" % [places.size(), n, low, near, hidden], places.size() > 20 and low == 0 and near == 0 and hidden < n * 0.03)
