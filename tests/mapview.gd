extends SceneTree
## Pictures and cost of the maps: OUT=/abs/folder tests/run.sh --resolution 1280x720 -s tests/mapview.gd -- [level] [numbers of maps]
## One from above and some from where a player stands. With "cards": the small pictures for the menu, into assets/maps.
var cam := Camera3D.new()
var world: WorldView

func _initialize() -> void: go()

func go() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var cards := "cards" in args
	var maps := args.filter(func(a: String) -> bool: return a.is_valid_int()).map(func(a: String) -> int: return int(a))
	if maps.is_empty(): maps = range(Maps.LIST.size())
	await process_frame
	Quality.use("low" if "low" in args else "high")
	Quality.apply_viewport(root)
	root.add_child(cam)
	cam.far = 900.0
	for map: int in maps:
		var island := Island.new(Maps.join(map, 7))
		var t := Time.get_ticks_msec()
		world = WorldView.new()
		root.add_child(world)
		world.setup(island)
		t = Time.get_ticks_msec() - t
		cam.fov = 40
		var wide: float = [205, 165, 150, 150, 180, 190, 130][map]
		cam.look_at_from_position(Vector3(0.35, 0.72, 0.6).normalized() * wide * 1.15, Vector3(0, 2, 2))
		await _shot("%s/%s.%s" % ["res://assets/maps" if cards else OS.get_environment("OUT"), Maps.LIST[map][0], "webp" if cards else "png"], map, t, cards)
		if not cards and island.plan:
			cam.fov = 72
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			var spots := island.plan.spots.filter(func(p: Vector3) -> bool: return Vector2(p.x, p.z).length() < 50)
			for k in 3:
				var p: Vector3 = spots[rng.randi() % spots.size()]
				var route := island.plan.route(p, island.places[0].pos)
				var to := route[mini(3, route.size() - 1)] if route.size() > 1 else Vector3.ZERO
				cam.look_at_from_position(p + Vector3(0, 2.1, 0), to + Vector3(0, 1.4, 0))
				await _shot("%s/%s_%d.png" % [OS.get_environment("OUT"), Maps.LIST[map][0], k], map, t)
		world.free()
	quit()

func _shot(path: String, map: int, t: int, small := false) -> void:
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var rid := root.get_viewport_rid()
	var info := func(k: int) -> int: return RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, k)
	print("%s: %d draws, %d triangles, scenery %d ms" % [path.get_file(), info.call(RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), info.call(RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), t])
	if small:
		img.resize(400, 225, Image.INTERPOLATE_LANCZOS)
		img.save_webp(ProjectSettings.globalize_path(path), true, 0.82)
	else:
		img.save_png(path)
