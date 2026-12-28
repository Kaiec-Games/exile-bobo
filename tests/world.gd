extends SceneTree
## Picture and cost of the scenery alone:
##   OUT=/abs/x.png tests/run.sh --resolution 1280x720 -s tests/world.gd -- <seed> <level> <view> [tide]
## Views: beach, village, hill, top-down, sea-level, meadow, shore, props (wobble and removal).
## Also reports how many pixels change when the camera moves 5 mm with time standing still (flicker).

var world: WorldView
var cam := Camera3D.new()

func _initialize() -> void:
	go()

func go() -> void:
	var a := OS.get_cmdline_user_args()
	var seed_value := int(a[0]) if a.size() > 0 else 7
	var level: String = a[1] if a.size() > 1 else "high"
	var view: String = a[2] if a.size() > 2 else "beach"
	var tide := float(a[3]) if a.size() > 3 else 0.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await process_frame
	Quality.use(level)
	Quality.apply_viewport(root)
	var island := Island.new(seed_value)
	var t0 := Time.get_ticks_msec()
	world = WorldView.new()
	root.add_child(world)
	world.setup(island)
	world.set_tide(tide)
	print("setup ms ", Time.get_ticks_msec() - t0)
	cam.fov = 70
	cam.near = 0.2
	root.add_child(cam)
	_place(island, view)
	await _frames(20)
	if view == "props":
		var ids := _near(island, cam.global_position - cam.global_basis.z * 8.0, 2)
		world.prop_hit(ids[0])
		world.remove_prop(ids[1])
		await _frames(40)
	var start := Time.get_ticks_usec()
	await _frames(60)
	var ms := (Time.get_ticks_usec() - start) / 60000.0
	var rid := root.get_viewport_rid()
	print("%s %s: draws %d (shadow %d), triangles %d (shadow %d), frame %.1f ms" % [view, level,
		RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), ms])
	var one := await _shot()
	if OS.has_environment("OUT"):
		one.save_png(OS.get_environment("OUT"))
	Engine.time_scale = 0.0
	await _frames(3)
	var before := await _shot()
	cam.position += cam.global_basis.x * 0.005
	await _frames(3)
	var after := await _shot()
	var changed := 0
	var total := 0
	for y in range(0, before.get_height()):
		for x in range(0, before.get_width()):
			var p := before.get_pixel(x, y)
			var q := after.get_pixel(x, y)
			total += 1
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.24:
				changed += 1
	print("flicker: %.3f %% of pixels change on a 5 mm move" % (100.0 * changed / total))
	quit()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _near(island: Island, p: Vector3, n: int) -> Array:
	var ids := range(island.props.size())
	ids.sort_custom(func(x: int, y: int) -> bool: return island.props[x].xf.origin.distance_to(p) < island.props[y].xf.origin.distance_to(p))
	return ids.slice(0, n)

## The widest beach near direction `ang`.
func _flat_shore(island: Island, ang: float) -> Vector3:
	var best := Vector3.ZERO
	var width := -1.0
	for k in 40:
		var a := ang + (k - 20) * 0.04
		var p := _shore(island, a)
		var inward := -Vector3(p.x, 0, p.z).normalized()
		var w := 0.0
		while w < 14.0 and island.height(p.x + inward.x * w, p.z + inward.z * w) < 1.6:
			w += 0.5
		if w > width:
			width = w
			best = p
	return best

## A spot on the shore in direction `ang`.
func _shore(island: Island, ang: float) -> Vector3:
	var d := Vector3(cos(ang), 0, sin(ang))
	for r in range(100, 20, -1):
		if island.height(d.x * r, d.z * r) > 1.0:
			return d * r + Vector3(0, island.height(d.x * r, d.z * r), 0)
	return Vector3.ZERO

func _eye(island: Island, at: Vector3, target: Vector3, h: float) -> void:
	at.y = maxf(island.height(at.x, at.z), 0.0) + h
	cam.look_at_from_position(at, target)

func _place(island: Island, view: String) -> void:
	var village: Vector3 = island.places[1].pos
	var light: Vector3 = island.places[0].pos
	var shore := _flat_shore(island, atan2(village.z, village.x))
	var out := Vector3(shore.x, 0, shore.z).normalized()
	var along := out.cross(Vector3.UP)
	match view:
		"beach":
			_eye(island, shore - out * 5.0 - along * 9.0, shore + along * 12.0 + Vector3(0, 0.3, 0), 3.0)
		"shore":
			_eye(island, shore + out * 16.0, shore - out * 10.0 + Vector3(0, 2, 0), 6.0)
		"village", "props":
			var d := Vector3(village.x, 0, village.z).normalized()
			_eye(island, village + d * 22.0 + d.cross(Vector3.UP) * 6.0, village, 6.0)
		"meadow":
			var at := village.lerp(light, 0.45) + Vector3(5, 0, 3)
			_eye(island, at, light + Vector3(0, 3, 0), 3.0)
		"hill":
			var d := Vector3(light.x, 0, light.z).normalized()
			var from := light - d * 16.0
			_eye(island, from, from - d * 30.0 + Vector3(0, -2, 0), 8.0)
		"top-down":
			cam.look_at_from_position(Vector3(0, 175, 95), Vector3(0, 0, 8))
		"sea-level":
			cam.look_at_from_position(shore + out * 55.0 + Vector3(0, 2.2 - shore.y + tide_of(), 0), Vector3(0, 9, 0))

func tide_of() -> float:
	return world.sea.position.y
