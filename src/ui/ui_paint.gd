class_name UiPaint
extends RefCounted
## Collects flat and graded shapes into one triangle array: one draw call per widget, with soft edges without MSAA.

var feather := 1.0
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _index := PackedInt32Array()

func _init() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		# one screen pixel in interface units
		var win := tree.root
		feather = 1.0 / maxf(minf(win.size.x / 1280.0, win.size.y / 720.0), 0.5)

## Rounded rectangle whose top edge is shifted right against the bottom edge by `slant`.
static func outline(r: Rect2, radius: float, slant := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	radius = minf(radius, minf(r.size.x, r.size.y) * 0.5)
	var steps := 1 if radius < 0.5 else clampi(int(radius / 3.0), 3, 10)
	var centres := [Vector2(r.end.x - radius, r.position.y + radius), Vector2(r.end.x - radius, r.end.y - radius),
		Vector2(r.position.x + radius, r.end.y - radius), Vector2(r.position.x + radius, r.position.y + radius)]
	for c in 4:
		for s in steps + 1:
			var a := -PI / 2 + PI / 2 * (c + float(s) / steps)
			var p: Vector2 = centres[c] + Vector2(cos(a), sin(a)) * radius
			p.x += slant * (0.5 - (p.y - r.position.y) / maxf(r.size.y, 1.0))
			if out.is_empty() or out[out.size() - 1].distance_squared_to(p) > 0.01:
				out.append(p)
	return out

static func circle_points(c: Vector2, radius: float, n := 24) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2.from_angle(TAU * i / n) * radius)
	return out

## Filled simple polygon, graded from top to bottom.
func poly(p: PackedVector2Array, top: Color, bottom := Color(0, 0, 0, -1), soft := true) -> void:
	if p.size() < 3:
		return
	if bottom.a < 0:
		bottom = top
	var lo := p[0].y
	var hi := p[0].y
	for v in p:
		lo = minf(lo, v.y)
		hi = maxf(hi, v.y)
	var tris := Geometry2D.triangulate_polygon(p)
	if tris.is_empty():
		return
	var base := _points.size()
	var cols := PackedColorArray()
	for v in p:
		cols.append(top.lerp(bottom, (v.y - lo) / maxf(hi - lo, 0.001)))
	_points.append_array(p)
	_colors.append_array(cols)
	for t in tris:
		_index.append(base + t)
	if soft:
		_ring(p, _normals(p), cols, 0.0, feather)

## Soft shadow: a filled core with a wide fading rim.
func shadow(p: PackedVector2Array, offset: Vector2, spread: float, alpha := 0.35) -> void:
	var q := PackedVector2Array()
	for v in p:
		q.append(v + offset)
	var col := Color(0.03, 0.06, 0.14, alpha)
	poly(q, col, col, false)
	var cols := PackedColorArray()
	cols.resize(q.size())
	cols.fill(col)
	_ring(q, _normals(q), cols, 0.0, spread)

## Thick line; closed lines join up.
func line(p: PackedVector2Array, width: float, col: Color, closed := false) -> void:
	var n := p.size()
	for i in (n if closed else n - 1):
		var a := p[i]
		var b := p[(i + 1) % n]
		var d := (b - a).normalized()
		var s := Vector2(-d.y, d.x) * width * 0.5
		poly(PackedVector2Array([a + s, b + s, b - s, a - s]), col)
	if width > 2.5:
		for i in n:
			if closed or (i > 0 and i < n - 1) or width > 4.0:
				disc(p[i], width * 0.5, col, col, 10)

func disc(c: Vector2, radius: float, top: Color, bottom := Color(0, 0, 0, -1), n := 24) -> void:
	poly(circle_points(c, radius, n), top, bottom)

## Part of a ring with soft edges; a full circle is allowed.
func arc(c: Vector2, radius: float, width: float, from: float, to: float, col: Color) -> void:
	var n := maxi(int(absf(to - from) / 0.16), 2)
	var rows := [[radius + width * 0.5 + feather, 0.0], [radius + width * 0.5, col.a], [radius - width * 0.5, col.a], [radius - width * 0.5 - feather, 0.0]]
	var base := _points.size()
	for i in n + 1:
		var d := Vector2.from_angle(lerpf(from, to, float(i) / n))
		for r in rows:
			_points.append(c + d * r[0])
			_colors.append(Color(col, r[1]))
	for i in n:
		for k in 3:
			var q := base + i * 4 + k
			_index.append_array([q, q + 4, q + 1, q + 4, q + 5, q + 1])

## Band between two outlines of equal size, each side with one colour.
func band(outer: PackedVector2Array, inner: PackedVector2Array, outer_col: Color, inner_col: Color) -> void:
	var base := _points.size()
	var n := outer.size()
	for i in n:
		_points.append(outer[i])
		_colors.append(outer_col)
		_points.append(inner[i])
		_colors.append(inner_col)
	for i in n:
		var a := base + i * 2
		var b := base + ((i + 1) % n) * 2
		_index.append_array([a, b, a + 1, b, b + 1, a + 1])

## A chunky slanted panel: shadow, dark rim, lower lip, graded face and a light top edge.
func panel(r: Rect2, top: Color, bottom: Color, radius := 16.0, slant := 8.0, lip := 5.0, rim := 3.0, shade := 0.35) -> void:
	var rim_col := Color(Look.INK, minf(top.a * 1.15, 1.0))
	var outer := outline(r.grow(rim), radius + rim, slant)
	if shade > 0:
		shadow(outer, Vector2(0, 7), 14.0, shade)
	if rim > 0:
		poly(outer, rim_col)
	if lip > 0:
		poly(outline(r, radius, slant), bottom.darkened(0.35))
	var face := Rect2(r.position, r.size - Vector2(0, lip))
	var shift := slant * face.size.y / maxf(r.size.y, 1.0)
	var fp := outline(face, radius, shift)
	for i in fp.size():
		fp[i].x += (slant - shift) * 0.5
	poly(fp, top, bottom)
	if face.size.y > 22 and top.a > 0.6:
		var gloss := Rect2(face.position + Vector2(radius * 0.6, 3), Vector2(face.size.x - radius * 1.2, minf(face.size.y * 0.2, 9.0)))
		if gloss.size.x > 8:
			var gp := outline(gloss, gloss.size.y * 0.5, shift * gloss.size.y / face.size.y)
			for i in gp.size():
				gp[i].x += slant * 0.5 - shift * 4.0 / face.size.y
			poly(gp, Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.04))

## Slanted bar filled from the left to `share` (0..1).
func bar(r: Rect2, share: float, top: Color, bottom: Color, slant := 6.0) -> void:
	if share <= 0.001:
		return
	var w := maxf(r.size.x * clampf(share, 0, 1), 4.0)
	poly(outline(Rect2(r.position, Vector2(w, r.size.y)), 4.0, slant), top, bottom)

func flush(ci: CanvasItem) -> void:
	flush_to(ci.get_canvas_item())

func flush_to(item: RID) -> void:
	if not _index.is_empty():
		RenderingServer.canvas_item_add_triangle_array(item, _index, _points, _colors)
	_points = PackedVector2Array()
	_colors = PackedColorArray()
	_index = PackedInt32Array()

func _normals(p: PackedVector2Array) -> PackedVector2Array:
	var n := p.size()
	var area := 0.0
	for i in n:
		area += p[i].cross(p[(i + 1) % n])
	var side := 1.0 if area > 0 else -1.0
	var out := PackedVector2Array()
	for i in n:
		var d0 := (p[i] - p[(i + n - 1) % n]).normalized()
		var d1 := (p[(i + 1) % n] - p[i]).normalized()
		var n0 := Vector2(d0.y, -d0.x) * side
		var n1 := Vector2(d1.y, -d1.x) * side
		var m := n0 + n1
		out.append(m / maxf(m.length_squared() * 0.5, 0.35))
	return out

func _ring(p: PackedVector2Array, normals: PackedVector2Array, cols: PackedColorArray, from: float, to: float) -> void:
	var base := _points.size()
	var n := p.size()
	for i in n:
		_points.append(p[i] + normals[i] * from)
		_colors.append(cols[i])
		_points.append(p[i] + normals[i] * to)
		_colors.append(Color(cols[i], 0.0))
	for i in n:
		var a := base + i * 2
		var b := base + ((i + 1) % n) * 2
		_index.append_array([a, b, a + 1, b, b + 1, a + 1])
