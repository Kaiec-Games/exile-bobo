class_name UiIcons
## Small pictures built from polygons in a box of -1..1 around `at`, `s` being half their size.

static func _p(at: Vector2, s: float, v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, v.size(), 2):
		out.append(at + Vector2(v[i], v[i + 1]) * s)
	return out

static func weapon(p: UiPaint, i: int, at: Vector2, s: float, col: Color) -> void:
	var dim := col.darkened(0.28)
	var wood := Color(Look.WOOD_LIGHT, col.a)
	match i:
		0: # hook on a handle
			p.line(_p(at, s, [-0.75, 0.7, 0.05, -0.1]), s * 0.24, wood)
			p.line(_p(at, s, [0.0, -0.05, 0.42, -0.5, 0.42, -0.72, 0.2, -0.86, -0.08, -0.74, -0.14, -0.48]), s * 0.18, col)
		1: # rattler with its drum
			p.poly(_p(at, s, [-0.95, 0.1, -0.55, -0.22, -0.35, -0.22, -0.35, 0.18, -0.6, 0.55, -0.95, 0.55]), wood)
			p.poly(_p(at, s, [-0.4, -0.34, 0.35, -0.34, 0.35, 0.14, -0.4, 0.14]), col, dim)
			p.poly(_p(at, s, [0.3, -0.26, 0.98, -0.26, 0.98, -0.04, 0.3, -0.04]), col, dim)
			p.disc(at + Vector2(-0.02, 0.32) * s, s * 0.33, col, dim)
			p.disc(at + Vector2(-0.02, 0.32) * s, s * 0.1, Color(Look.INK, col.a))
		2: # horn with a flared mouth
			p.poly(_p(at, s, [-0.95, 0.2, -0.5, -0.2, -0.3, 0.14, -0.62, 0.62, -0.95, 0.58]), wood)
			p.poly(_p(at, s, [-0.45, -0.24, 0.3, -0.24, 0.62, -0.34, 0.98, -0.66, 0.98, 0.54, 0.62, 0.22, 0.3, 0.14, -0.45, 0.14]), col, dim)
			p.poly(_p(at, s, [0.8, -0.5, 0.94, -0.6, 0.94, 0.48, 0.8, 0.38]), Color(Look.INK, col.a * 0.7))
		3: # long telescope tube
			p.poly(_p(at, s, [-1.0, 0.18, -0.62, -0.06, -0.5, 0.3, -0.72, 0.62, -1.0, 0.56]), wood)
			p.poly(_p(at, s, [-0.65, -0.16, 0.45, -0.16, 0.45, 0.12, -0.65, 0.12]), col, dim)
			p.poly(_p(at, s, [0.42, -0.28, 1.0, -0.34, 1.0, 0.26, 0.42, 0.2]), col, dim)
			p.poly(_p(at, s, [-0.32, -0.46, 0.22, -0.46, 0.22, -0.24, -0.32, -0.24]), col)
			p.line(_p(at, s, [-0.18, 0.14, -0.3, 0.55]), s * 0.14, dim)
		4: # sea mine with studs
			for j in 8:
				var d := Vector2.from_angle(TAU * (j + 0.5) / 8)
				p.line(PackedVector2Array([at + (d * 0.42 + Vector2(0, -0.1)) * s, at + (d * 0.7 + Vector2(0, -0.1)) * s]), s * 0.17, wood)
			p.disc(at + Vector2(0, -0.1) * s, s * 0.5, col, dim)
			p.line(_p(at, s, [-0.47, -0.07, 0, 0.01, 0.47, -0.07]), s * 0.14, Color(Look.INK, col.a * 0.7))
			p.disc(at + Vector2(0, -0.7) * s, s * 0.17, Color(Look.CORAL, col.a))

## 1 sail (wall), 2 gangway (ramp), 3 raft (floor)
static func piece(p: UiPaint, kind: int, at: Vector2, s: float, a := 1.0) -> void:
	var wood := Color(Look.WOOD_LIGHT, a)
	var dark := Color(Look.WOOD, a)
	var cloth := Color(Look.CLOTH, a)
	match kind:
		Rules.Kind.WALL:
			p.poly(_p(at, s, [-0.72, -0.62, 0.72, -0.62, 0.62, 0.52, -0.62, 0.52]), cloth, cloth.darkened(0.2))
			p.poly(_p(at, s, [-0.68, -0.14, 0.68, -0.14, 0.66, 0.12, -0.66, 0.12]), Color(Look.CORAL, a))
			for x in [-0.78, 0.78]:
				p.line(_p(at, s, [x, -0.9, x, 0.9]), s * 0.2, wood)
			p.line(_p(at, s, [-0.9, -0.68, 0.9, -0.68]), s * 0.2, dark)
		Rules.Kind.RAMP:
			p.poly(_p(at, s, [-0.95, 0.72, 0.95, -0.62, 0.95, -0.22, -0.4, 0.74]), wood, dark)
			for i in 4:
				var t := 0.18 + i * 0.22
				var q := Vector2(-0.95, 0.72).lerp(Vector2(0.95, -0.62), t)
				p.line(_p(at, s, [q.x - 0.12, q.y - 0.17, q.x + 0.1, q.y + 0.14]), s * 0.12, Color(Look.WOOD_DARK, a))
			p.line(_p(at, s, [0.78, -0.3, 0.78, 0.76]), s * 0.2, dark)
		_:
			for i in 4:
				var y := -0.51 + i * 0.34
				var shift := -y * 0.25
				p.line(_p(at, s, [-0.78 + shift, y, 0.78 + shift, y]), s * 0.27, wood if i % 2 == 0 else dark.lightened(0.15))
				p.disc(at + Vector2(-0.78 + shift, y) * s, s * 0.11, Color(Look.CLOTH, a))
			p.line(_p(at, s, [-0.3, -0.66, -0.55, 0.64]), s * 0.11, Color(Look.TEAL, a))
			p.line(_p(at, s, [0.55, -0.66, 0.3, 0.64]), s * 0.11, Color(Look.TEAL, a))

static func wave(p: UiPaint, at: Vector2, s: float, col: Color) -> void:
	for row in 2:
		var pts := PackedVector2Array()
		for i in 13:
			var x := -1.0 + i / 6.0
			pts.append(at + Vector2(x, -0.3 + row * 0.66 + sin(x * PI * 2.0) * 0.22) * s)
		p.line(pts, s * 0.3, col)

static func heart(p: UiPaint, at: Vector2, s: float, col: Color) -> void:
	p.poly(_p(at, s, [0, -0.45, 0.3, -0.8, 0.72, -0.78, 0.95, -0.4, 0.88, 0.05, 0, 0.92, -0.88, 0.05, -0.95, -0.4, -0.72, -0.78, -0.3, -0.8]), col, col.darkened(0.2))

static func shield(p: UiPaint, at: Vector2, s: float, col: Color) -> void:
	p.poly(_p(at, s, [0, -0.92, 0.8, -0.62, 0.68, 0.3, 0, 0.95, -0.68, 0.3, -0.8, -0.62]), col, col.darkened(0.25))

static func logs(p: UiPaint, at: Vector2, s: float) -> void:
	for q in [Vector2(-0.45, 0.35), Vector2(0.45, 0.35), Vector2(0, -0.38)]:
		p.disc(at + q * s, s * 0.52, Look.WOOD_DARK)
		p.disc(at + q * s, s * 0.38, Look.WOOD_LIGHT)
		p.disc(at + q * s, s * 0.14, Look.WOOD)

## A dodo from the side.
static func fighter(p: UiPaint, at: Vector2, s: float, col: Color) -> void:
	p.disc(at + Vector2(-0.12, -0.5) * s, s * 0.42, col)
	p.poly(_p(at, s, [0.0, -0.86, 0.55, -0.72, 0.92, -0.42, 0.86, -0.02, 0.62, -0.26, 0.0, -0.2]), col)
	p.poly(_p(at, s, [-0.5, -0.4, 0.26, -0.3, 0.52, 0.2, 0.5, 0.68, 0.16, 0.98, -0.42, 0.98, -0.72, 0.62, -1.0, 0.2, -0.62, 0.26]), col)

## A speckled egg, col is the owner's colour.
static func egg(p: UiPaint, at: Vector2, s: float, col: Color) -> void:
	var v := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24
		v.append(at + Vector2(sin(a) * (0.74 - 0.1 * cos(a)), -cos(a)) * s)
	p.poly(v, Look.CLOTH, Look.CLOTH.darkened(0.2))
	for q in [Vector3(-0.25, -0.35, 0.24), Vector3(0.3, 0.05, 0.28), Vector3(-0.2, 0.45, 0.2)]:
		p.disc(at + Vector2(q.x, q.y) * s, q.z * s, col)

static func cross(p: UiPaint, at: Vector2, s: float, col: Color) -> void:
	p.line(_p(at, s, [-0.7, -0.7, 0.7, 0.7]), s * 0.34, col)
	p.line(_p(at, s, [-0.7, 0.7, 0.7, -0.7]), s * 0.34, col)

## Pictures on the round touch buttons; r is the radius of the button.
static func action(p: UiPaint, name: String, at: Vector2, r: float) -> void:
	var w := UiTheme.PAPER
	match name:
		"fire":
			p.disc(at, r * 0.13, w)
			p.arc(at, r * 0.42, r * 0.09, 0, TAU, w)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				p.line(PackedVector2Array([at + d * r * 0.32, at + d * r * 0.66]), r * 0.09, w)
		"aim":
			p.arc(at, r * 0.46, r * 0.11, 0, TAU, w)
			p.disc(at, r * 0.12, w)
		"trigger":
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8 + 0.2)
				p.line(PackedVector2Array([at + d * r * 0.26, at + d * r * (0.62 if i % 2 == 0 else 0.46)]), r * 0.13, w)
			p.disc(at, r * 0.17, Look.CORAL)
		"jump":
			p.line(_p(at, r, [-0.4, 0.05, 0, -0.35, 0.4, 0.05]), r * 0.16, w)
			p.line(_p(at, r, [-0.4, 0.42, 0, 0.02, 0.4, 0.42]), r * 0.16, w)
		"duck":
			p.line(_p(at, r, [-0.4, -0.4, 0, 0.0, 0.4, -0.4]), r * 0.16, w)
			p.line(_p(at, r, [-0.5, 0.38, 0.5, 0.38]), r * 0.16, w)
		"run":
			for x in [-0.32, 0.06]:
				p.line(_p(at, r, [x, -0.38, x + 0.36, 0, x, 0.38]), r * 0.16, w)
		"prev", "next":
			var d := -1.0 if name == "prev" else 1.0
			p.line(_p(at, r, [-0.16 * d, -0.4, 0.22 * d, 0, -0.16 * d, 0.4]), r * 0.18, w)
		"reload":
			p.arc(at, r * 0.42, r * 0.13, 0.5, TAU - 0.5, w)
			p.poly(_p(at, r, [0.68, -0.3, 0.14, -0.26, 0.5, 0.14]), w)
		"egg":
			egg(p, at, r * 0.56, Look.CORAL)
		"bomb":
			weapon(p, 4, at + Vector2(0, r * 0.08), r * 0.62, w)
		"pause":
			for x in [-0.2, 0.2]:
				p.line(_p(at, r, [x, -0.36, x, 0.36]), r * 0.2, w)
