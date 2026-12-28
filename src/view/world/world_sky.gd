class_name WorldSky
extends Node3D
## Sky, haze and the far sea stacks on the horizon.

var _sky := ShaderMaterial.new()
var _env: Environment

func setup(e: Environment, sun: DirectionalLight3D, data: WorldData) -> void:
	_env = e
	_sky.shader = preload("res://src/view/world/shaders/sky.gdshader")
	_sky.set_shader_parameter("noise_tex", data.noise)
	_sky.set_shader_parameter("top_color", Look.SKY_TOP)
	_sky.set_shader_parameter("low_color", Look.SKY_LOW)
	_sky.set_shader_parameter("sun_color", Look.SUN)
	_sky.set_shader_parameter("sun_dir", Basis.from_euler(Look.SUN_ANGLES).z)
	var sky := Sky.new()
	sky.sky_material = _sky
	# nothing is lit or reflected by the sky, so its cube map is as small as it gets
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Look.SKY_LOW
	e.fog_depth_begin = 45.0
	e.fog_depth_end = 650.0
	e.fog_depth_curve = 0.8
	e.fog_density = 1.0
	e.fog_sky_affect = 0.0
	e.glow_intensity = 0.5
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 0.98
	_islets(data)

func apply_quality() -> void:
	_sky.set_shader_parameter("layers", Quality.now.clouds)

## Rings of chunky sea stacks far out, one mesh, hazed by hand so they need neither light nor fog.
func _islets(data: WorldData) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = data.seed_value + 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var ang := TAU * k / 9.0 + rng.randf_range(-0.25, 0.25)
		var dist := rng.randf_range(330.0, 560.0)
		var centre := Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		var haze := remap(dist, 330.0, 560.0, 0.25, 0.6)
		for s in rng.randi_range(2, 4):
			var at := centre + Vector3(rng.randf_range(-22, 22), 0, rng.randf_range(-22, 22))
			var r := rng.randf_range(7.0, 17.0) * (1.0 if s > 0 else 1.5)
			var h := rng.randf_range(12.0, 40.0) * (1.0 if s > 0 else 0.6)
			_stack(st, at, r, h, haze, rng)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/view/world/shaders/islet.gdshader")
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

func _stack(st: SurfaceTool, at: Vector3, r: float, h: float, haze: float, rng: RandomNumberGenerator) -> void:
	var sides := 9
	# height, radius, green
	var rows := [[-6.0, 1.15, false], [h * 0.12, 0.92, false], [h * 0.55, 0.78, false], [h * 0.86, 0.82, false], [h * 0.86, 0.9, true], [h, 0.66, true]]
	var jag: Array[float] = []
	for i in sides:
		jag.append(rng.randf_range(0.75, 1.2))
	var sun := Basis.from_euler(Look.SUN_ANGLES).z
	var point := func(row: int, i: int) -> Vector3:
		var a := TAU * i / sides
		return at + Vector3(cos(a) * r * rows[row][1] * jag[i % sides], rows[row][0], sin(a) * r * rows[row][1] * jag[i % sides])
	var tri := func(a: Vector3, b: Vector3, c: Vector3, base: Color) -> void:
		var n := (c - a).cross(b - a).normalized()
		var lit := clampf(n.dot(sun) * 0.6 + 0.55, 0.0, 1.0)
		var col := (base * Color(0.55, 0.6, 0.85)).lerp(base, lit).lerp(Look.SKY_LOW, haze)
		for v: Vector3 in [a, b, c]:
			# thicker haze at the waterline
			st.set_color(col.lerp(Look.SKY_LOW, clampf(1.0 - v.y / 14.0, 0.0, 1.0) * 0.35))
			st.add_vertex(v)
	for row in rows.size() - 1:
		var base := Look.GRASS_DARK if rows[row + 1][2] else Look.ROCK
		for i in sides:
			var a: Vector3 = point.call(row, i)
			var b: Vector3 = point.call(row, i + 1)
			var c: Vector3 = point.call(row + 1, i)
			var d: Vector3 = point.call(row + 1, i + 1)
			tri.call(a, b, c, base)
			tri.call(b, d, c, base)
	var tip := at + Vector3(0, h * 1.12, 0)
	for i in sides:
		tri.call(point.call(rows.size() - 1, i), point.call(rows.size() - 1, i + 1), tip, Look.GRASS)
