extends SceneTree
## App icons from the dodo model: godot --path . -s tools/make_icons.gd   (writes art/)
func _initialize() -> void: go()

func go() -> void:
	await process_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(864, 864)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var world := WorldEnvironment.new()
	world.environment = Look.make_environment()
	vp.add_child(world)
	var sun := Look.make_sun()
	sun.rotation = Vector3(-0.7, 2.7, 0) # from the front
	Look.balance(sun, world.environment)
	vp.add_child(sun)
	var v := ActorView.new()
	vp.add_child(v)
	v.setup(0)
	ActorView._blobs.visible = false
	var a := Actor.new()
	a.yaw = 0.55
	a.last_yaw = 0.55
	a.weapon = 1
	for i in 40: v.update_from(a, 1.0, 1.0 / 60.0)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.fov = 24
	cam.look_at_from_position(Vector3(0, 1.55, -6.6), Vector3(-0.08, 1.2, 0))
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var shot := vp.get_texture().get_image()
	shot.convert(Image.FORMAT_RGBA8)
	var fg := shot.duplicate() as Image
	fg.resize(432, 432, Image.INTERPOLATE_LANCZOS)
	fg.save_png("res://art/fg.png")
	var mono := fg.duplicate() as Image
	for y in 432: for x in 432:
		var c := fg.get_pixel(x, y)
		# dark parts stay open, so that beak and eyes can be read in one colour
		mono.set_pixel(x, y, Color(1, 1, 1, c.a * smoothstep(0.16, 0.34, c.get_luminance())))
	mono.save_png("res://art/mono.png")
	var icon := Image.load_from_file(ProjectSettings.globalize_path("res://art/bg.png"))
	icon.convert(Image.FORMAT_RGBA8)
	icon.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	var big := shot.duplicate() as Image
	big.resize(660, 660, Image.INTERPOLATE_LANCZOS)
	icon.blend_rect(big, Rect2i(74, 74, 512, 512), Vector2i.ZERO)
	icon.save_png("res://art/icon.png")
	icon.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	icon.save_png("res://art/icon192.png")
	quit()
