class_name ChunkyBox
extends StyleBox
## The slanted, graded panel as a StyleBox so that real Controls can use it.

var top := Color.WHITE
var bottom := Color.BLACK
var radius := 16.0
var slant := 8.0
var lip := 6.0
var pressed := false
var focus_only := false

static func make(t: Color, b: Color, r: float, s: float, l: float, mx: float, my: float) -> ChunkyBox:
	var box := ChunkyBox.new()
	box.top = t
	box.bottom = b
	box.radius = r
	box.slant = s
	box.lip = l
	box.content_margin_left = mx
	box.content_margin_right = mx
	box.content_margin_top = my
	box.content_margin_bottom = my + l
	return box

static func ring(col: Color, r: float, s: float) -> ChunkyBox:
	var box := make(col, col, r, s, 0, 0, 0)
	box.focus_only = true
	return box

func _draw(to: RID, rect: Rect2) -> void:
	var p := UiPaint.new()
	if focus_only:
		p.line(UiPaint.outline(rect.grow(6), radius + 4, slant), 3.0, top, true)
	elif pressed:
		# the face sinks onto its lip
		var r := Rect2(rect.position + Vector2(0, lip - 2), rect.size - Vector2(0, lip - 2))
		p.panel(r, top, bottom, radius, slant, 2.0, 3.0, 0.25)
	else:
		p.panel(rect, top, bottom, radius, slant, lip)
	p.flush_to(to)
