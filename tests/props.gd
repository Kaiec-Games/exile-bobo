extends SceneTree
## Scenery under the game's light, from any side, with the collision boxes on request:
##   ANGLE=30 BOXES=1 PITCH=20 ZOOM=1 LEVEL=high OUT=/abs/x.png tests/run.sh --resolution 1280x720 -s tests/props.gd -- hut boat
## ANGLE 0 looks at the front (-Z). A grey figure 1.8 m high stands beside each model.
func _initialize() -> void: go()

func env(key: String, fallback: String) -> String:
	return OS.get_environment(key) if OS.has_environment(key) else fallback

func go() -> void:
	await process_frame
	var world := WorldEnvironment.new(); world.environment = Look.make_environment(); root.add_child(world)
	Quality.use(env("LEVEL", "high")); Quality.apply_viewport(root)
	var sun := Look.make_sun(); Quality.apply_sun(sun); Look.balance(sun, world.environment); root.add_child(sun)
	var angle := deg_to_rad(float(env("ANGLE", "30")))
	var pitch := deg_to_rad(float(env("PITCH", "18")))
	var dir := Vector3(-sin(angle) * cos(pitch), sin(pitch), -cos(angle) * cos(pitch))
	var right := dir.cross(Vector3.UP).normalized() * -1.0
	var x := 0.0
	var h := 1.0
	for kind in OS.get_cmdline_user_args():
		var n: Node3D = load("res://assets/props/%s.glb" % kind).instantiate(); root.add_child(n); Look.dress(n)
		var b := AABB(); var first := true
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var q: AABB = m.global_transform * m.mesh.get_aabb(); b = q if first else b.merge(q); first = false
		var w := absf(right.x) * b.size.x + absf(right.z) * b.size.z
		var at := right * (x + w / 2)
		n.position = at
		x += w + 1.6
		h = maxf(h, maxf(b.end.y, w * 0.5))
		print("%s from %s to %s" % [kind, b.position, b.end])
		var man := MeshInstance3D.new(); var cap := CapsuleMesh.new(); cap.radius = 0.35; cap.height = 1.8; man.mesh = cap
		var mm := StandardMaterial3D.new(); mm.albedo_color = Color("8890a8"); man.material_override = mm
		man.position = at + right * (w / 2 + 0.6) + Vector3(0, 0.9, 0) - Vector3(dir.x, 0, dir.z).normalized() * -1.0
		if env("MAN", "1") == "1": root.add_child(man)
		if env("BOXES", "0") == "1": boxes(Island.PROPS[kind], at)
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Look.GRASS; ground.material_override = gm; root.add_child(ground)
	var cam := Camera3D.new(); cam.fov = 35; root.add_child(cam); cam.near = 0.2; cam.far = 500
	var c := right * ((x - 0.6) / 2) + Vector3(0, h * 0.45, 0)
	var r := (maxf(h * 1.75, x * 0.95) + 1.5) / float(env("ZOOM", "1"))
	cam.look_at_from_position(c + dir * r, c)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT")); quit()

func boxes(prop: Dictionary, at: Vector3) -> void:
	var list: Array = prop.get("boxes", [])
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(1, 0.1, 0.8, 0.28)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for b in list:
		var m := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = b[0]; m.mesh = bm; m.material_override = mat
		m.position = at + b[1]; root.add_child(m)
	if prop.has("radius"):
		var m := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = prop.radius; cm.bottom_radius = prop.radius; cm.height = prop.height
		m.mesh = cm; m.material_override = mat; m.position = at + Vector3(0, prop.height / 2.0, 0); root.add_child(m)
