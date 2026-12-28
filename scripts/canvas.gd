class_name Canvas
extends Control
## Colours, fonts and drawing helpers shared by the match display and the menus.

const INK := Color("0d2230")
const NIGHT := Color("081722")
const PAPER := Color("f3e6cb")
const CORAL := Color("ff8b6b")
const ROSE := Color("e2536f")
const FOAM := Color("63d2ff")
const TEAL := Color("2f7f86")

static var font: Font
static var title_font: Font
static var _boxes := {}

static func load_fonts() -> void:
	if font:
		return
	var f := FontVariation.new()
	f.base_font = preload("res://fonts/fredoka.ttf")
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	font = f
	title_font = preload("res://fonts/luckiest_guy.ttf")

func text(p: Vector2, s: String, fs: int, c: Color, al := HORIZONTAL_ALIGNMENT_CENTER, f: Font = font, outline := true) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := p.x - (w / 2 if al == HORIZONTAL_ALIGNMENT_CENTER else (w if al == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	var q := Vector2(x, p.y + fs * 0.35)
	if outline:
		draw_string_outline(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(4, fs / 5), Color(INK, 0.75 * c.a))
	draw_string(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

func panel(r: Rect2, c: Color, rad := 14) -> void:
	var k := [c, rad]
	if not _boxes.has(k):
		if _boxes.size() > 200:
			_boxes.clear()
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(rad)
		_boxes[k] = sb
	draw_style_box(_boxes[k], r)

## Rounded box with a gradient from top left to bottom right.
func gradient(r: Rect2, a: Color, b: Color, rad := 22.0) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var corners := [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)]
	for i in 4:
		for j in 9:
			var p: Vector2 = corners[i] + Vector2.from_angle(PI + i * PI / 2 + j * PI / 16) * rad
			var q := (p - r.position) / r.size
			pts.append(p)
			cols.append(a.lerp(b, (q.x + q.y) / 2))
	draw_polygon(pts, cols)
	pts.append(pts[0])
	cols.append(cols[0])
	draw_polyline_colors(pts, cols, 1.5, true)

## Space taken by camera cutouts: x on the left, y on the right.
func insets() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0 or safe.size.x <= 0:
		return Vector2.ZERO
	var k := get_viewport_rect().size.x / win.x
	return Vector2(maxf(0, safe.position.x), maxf(0, win.x - safe.end.x)) * k
