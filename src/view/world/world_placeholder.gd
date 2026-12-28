class_name WorldPlaceholder
## Stand-ins of the right size for props whose model does not exist yet.

static func make(kind: String) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spec: Dictionary = Island.PROPS[kind]
	match kind:
		"palm":
			_cone(st, Vector3.ZERO, 0.4, 0.22, 6.2, Look.WOOD_LIGHT, Look.WOOD_DARK)
			_cone(st, Vector3(0, 5.6, 0), 2.8, 0.1, 1.2, Look.GRASS, Look.GRASS_DARK)
		"pine":
			_cone(st, Vector3.ZERO, 0.5, 0.35, 2.4, Look.WOOD, Look.WOOD_DARK)
			for i in 3:
				_cone(st, Vector3(0, 1.8 + i * 1.8, 0), 2.3 - i * 0.55, 0.1, 2.7, Look.GRASS, Look.GRASS_DARK)
		"bush":
			_cone(st, Vector3.ZERO, 0.75, 0.55, 0.55, Look.GRASS, Look.GRASS_DARK)
			_cone(st, Vector3(0, 0.55, 0), 0.55, 0.05, 0.45, Look.GRASS, Look.GRASS)
		"rock":
			_cone(st, Vector3.ZERO, 1.6, 1.25, 1.2, Look.ROCK, Look.ROCK.darkened(0.3))
			_cone(st, Vector3(0, 1.2, 0), 1.25, 0.6, 0.8, Look.ROCK.lightened(0.15), Look.ROCK)
		_:
			var col: Color = {"cliff": Look.ROCK, "hut": Look.CLOTH, "lighthouse": Look.CLOTH}.get(kind, Look.WOOD_LIGHT)
			var boxes: Array = spec.boxes
			for i in boxes.size():
				var c := col if not (kind == "hut" and i == boxes.size() - 1) else Look.CORAL
				_box(st, boxes[i][1], boxes[i][0], c, c.darkened(0.35))
	return st.commit()

static func _tri(st: SurfaceTool, v: Array, c: Array, n: Vector3) -> void:
	for i in 3:
		st.set_color(c[i])
		st.set_normal(n)
		st.add_vertex(v[i])

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, low: Color, high: Color) -> void:
	# a b bottom edge, c d top edge
	var n := (c - a).cross(b - a)
	n = (n if n.length() > 0.0001 else (d - b).cross(a - b)).normalized()
	_tri(st, [a, c, b], [low, high, low], n)
	_tri(st, [b, c, d], [low, high, high], n)

static func _cone(st: SurfaceTool, at: Vector3, r0: float, r1: float, h: float, high: Color, low: Color) -> void:
	for i in 8:
		var a := Vector3(cos(TAU * i / 8), 0, sin(TAU * i / 8))
		var b := Vector3(cos(TAU * (i + 1) / 8), 0, sin(TAU * (i + 1) / 8))
		var up := at + Vector3(0, h, 0)
		_quad(st, at + b * r0, at + a * r0, up + b * r1, up + a * r1, low, high)
		_tri(st, [up, up + a * r1, up + b * r1], [high, high, high], Vector3.UP)

static func _box(st: SurfaceTool, at: Vector3, size: Vector3, high: Color, low: Color) -> void:
	var h := size / 2
	var p := func(x: float, y: float, z: float) -> Vector3: return at + Vector3(x * h.x, y * h.y, z * h.z)
	for s: float in [-1.0, 1.0]:
		_quad(st, p.call(-s, -1, s), p.call(s, -1, s), p.call(-s, 1, s), p.call(s, 1, s), low, high)
		_quad(st, p.call(s, -1, s), p.call(s, -1, -s), p.call(s, 1, s), p.call(s, 1, -s), low, high)
	_quad(st, p.call(-1, 1, 1), p.call(1, 1, 1), p.call(-1, 1, -1), p.call(1, 1, -1), high, high)
