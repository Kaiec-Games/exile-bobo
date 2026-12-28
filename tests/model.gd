extends SceneTree
## Picture of models under the game's light:
##   LEVEL=high OUT=/abs/x.png tests/run.sh --resolution 1280x720 -s tests/model.gd -- res://a.glb res://b.glb
func _initialize() -> void: go()
func go() -> void:
	await process_frame
	var world := WorldEnvironment.new(); world.environment = Look.make_environment(); root.add_child(world)
	Quality.use(OS.get_environment("LEVEL") if OS.has_environment("LEVEL") else "high"); Quality.apply_viewport(root)
	var sun := Look.make_sun(); Quality.apply_sun(sun); Look.balance(sun, world.environment); root.add_child(sun)
	var x := 0.0; var h := 1.0
	for p in OS.get_cmdline_user_args():
		var n: Node3D = load(p).instantiate(); root.add_child(n); Look.dress(n)
		var b := AABB(); var first := true
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var q: AABB = m.global_transform * m.mesh.get_aabb(); b = q if first else b.merge(q); first = false
		n.position.x = x - b.position.x; x += b.size.x + 0.6; h = maxf(h, maxf(b.size.y, b.size.z * 0.6))
		print("%s size %s" % [p.get_file(), b.size])
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 200); ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Look.GRASS; ground.material_override = gm; root.add_child(ground)
	var cam := Camera3D.new(); cam.fov = 35; root.add_child(cam); cam.near = 0.2
	var c := Vector3((x - 0.6) / 2, h * 0.45, 0); var r := maxf(h * 1.9, x * 1.05) + 1.0
	cam.look_at_from_position(c + Vector3(-0.45, 0.4, -1).normalized() * r, c)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT")); quit()
