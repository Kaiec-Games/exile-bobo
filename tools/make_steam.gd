extends SceneTree
## Pictures for the Steam library and the feature graphic for Google Play (writes store/steam/ and store/): godot --path . -s tools/make_steam.gd
## Real island behind, dodos and an egg in front, the title drawn as in the menu.
func _initialize() -> void: go()

func go() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://store/steam"))
	Quality.use("high")
	Quality.apply_viewport(root)
	# name, size, camera of the island (height, distance, fov), dodos [id, x, z, yaw, weapon], egg x, camera (y, distance, look y, fov), title [centre, size]
	# +x is on the left here: the camera looks along +z
	await make("portrait", Vector2i(600, 900), 50.0,
		[[0, 0.0, 0.0, 0.5, 1], [1, 1.25, 1.5, 0.75, 2], [6, -1.3, 1.6, -0.45, 3]], Vector3(-0.85, 0, -0.1), [1.9, 8.6, 1.8, 32.0], [Vector2(300, 150), 150])
	await make("wide", Vector2i(920, 430), 42.0,
		[[0, -1.3, 0.0, 0.5, 1], [1, -0.05, 1.5, 0.5, 2], [6, -2.75, 1.5, -0.3, 3]], Vector3(-2.15, 0, 0.0), [1.6, 8.0, 1.12, 20.0], [Vector2(240, 205), 130])
	await make("../feature-1024x500", Vector2i(1024, 500), 42.0, # Google Play
		[[0, -1.5, 0.0, 0.5, 1], [1, -0.2, 1.5, 0.5, 2], [6, -3.0, 1.5, -0.3, 3]], Vector3(-2.4, 0, 0.0), [1.6, 8.0, 1.12, 21.0], [Vector2(270, 240), 140])
	await make("hero", Vector2i(1920, 620), 40.0,
		[[0, -1.7, 0.0, 0.5, 1], [1, -0.4, 1.4, 0.5, 2], [6, -3.2, 1.4, -0.3, 3], [2, -4.7, 2.0, -0.2, 1]], Vector3(-2.55, 0, 0.0), [1.6, 8.0, 1.12, 20.0], [])
	await make("logo", Vector2i(900, 520), 0.0, [], Vector3.ZERO, [], [Vector2(450, 260), 220])
	quit()

func stage(size: Vector2i, clear: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = clear
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	return vp

func island(size: Vector2i, fov: float) -> SubViewport:
	var vp := stage(size, false)
	var land := Island.new(7)
	var world := WorldView.new()
	vp.add_child(world)
	world.setup(land)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.near = 0.2
	cam.far = 600
	cam.fov = fov
	var v: Vector3 = land.places[1].pos
	var out := Vector3(v.x, 0, v.z).normalized()
	cam.look_at_from_position(out * 118.0 + Vector3(0, 9, 0), Vector3(0, 9, 0))
	return vp

func dodos(size: Vector2i, birds: Array, egg: Vector3, c: Array) -> SubViewport:
	var vp := stage(size * 2, true)
	var world := WorldEnvironment.new()
	world.environment = Look.make_environment()
	vp.add_child(world)
	var sun := Look.make_sun()
	sun.rotation = Vector3(-0.7, 2.7, 0) # from the front
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	Look.balance(sun, world.environment)
	vp.add_child(sun)
	for b in birds:
		var v := ActorView.new()
		vp.add_child(v)
		v.setup(b[0])
		var a := Actor.new()
		a.position = Vector3(b[1], 0, b[2])
		a.last_pos = a.position
		a.yaw = b[3]
		a.last_yaw = b[3]
		a.weapon = b[4]
		for i in 40: v.update_from(a, 1.0, 1.0 / 60.0)
	ActorView._blobs.visible = false
	var beach := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 9.0
	disc.bottom_radius = 9.4
	disc.height = 0.3
	disc.radial_segments = 128
	beach.mesh = disc
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Look.SAND
	beach.material_override = sand
	beach.position = Vector3(-1, -0.15, -5.2)
	vp.add_child(beach)
	var m := MeshInstance3D.new()
	m.mesh = EggView._mesh(Outfit.colour(0), 0)
	m.material_override = Look.solid()
	m.position = egg + Vector3(0, 0.44, 0)
	m.rotation.z = 0.16
	vp.add_child(m)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = c[3]
	cam.look_at_from_position(Vector3(0, c[0], -c[1]), Vector3(0, c[2], 0))
	return vp

func make(name_: String, size: Vector2i, fov: float, birds: Array, egg: Vector3, c: Array, title: Array) -> void:
	var out := stage(size, true)
	var used := [out]
	for part in ([] if birds.is_empty() else [island(size, fov), dodos(size, birds, egg, c)]):
		used.append(part)
		var t := TextureRect.new()
		t.texture = part.get_texture()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.size = size
		out.add_child(t)
	if not title.is_empty():
		var t := Control.new()
		t.size = size
		out.add_child(t)
		t.draw.connect(func() -> void:
			var words := str(ProjectSettings.get_setting("application/config/name")).to_upper().split(" ")
			var px: int = title[1]
			for i in words.size():
				var at: Vector2 = title[0] + Vector2(0, (i - (words.size() - 1) / 2.0) * px * 0.92)
				UiTheme.write(t, at, words[i], px, UiTheme.PAPER if i == 0 else Look.BRASS, HORIZONTAL_ALIGNMENT_CENTER, px / 5, UiTheme.title(), Look.INK))
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	out.get_texture().get_image().save_png("res://store/steam/%s.png" % name_)
	for vp in used: vp.queue_free()
	await process_frame
