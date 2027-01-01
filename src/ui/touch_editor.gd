class_name TouchEditor
extends Control
## The touch controls at their real places, to be dragged elsewhere. Saved when the finger lets go.

signal changed

var bar: Control               # the buttons of the page: nothing may end up behind them
var _inset := Vector2.ZERO
var _held := ""
var _finger := -1
var _grip := Vector2.ZERO
var _at := Vector2.ZERO

func _init() -> void:
	name = "TouchEditor"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)

func _ready() -> void:
	_inset = Device.insets(get_viewport())

func place(b: String) -> Vector2:
	return _at if b == _held else TouchPlaces.at(b, size, _inset)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed and _finger < 0:
			var best := 1.3
			for b: String in TouchPlaces.USUAL:
				var d: float = place(b).distance_to(ev.position) / TouchPlaces.RADIUS[b]
				if d < best:
					best = d
					_held = b
			if _held != "":
				_finger = ev.index
				_at = TouchPlaces.at(_held, size, _inset)
				_grip = _at - ev.position
		elif not ev.pressed and ev.index == _finger:
			TouchPlaces.put(_held, _at, size, _inset)
			_held = ""
			_finger = -1
			changed.emit()
		queue_redraw()
	elif ev is InputEventScreenDrag and ev.index == _finger:
		var p := TouchPlaces.clamped(_held, ev.position + _grip, size, _inset)
		var r: float = TouchPlaces.RADIUS[_held]
		if bar and Rect2(bar.position, bar.size).grow(r).has_point(p):
			p.y = bar.position.y + bar.size.y + r
		_at = p
		queue_redraw()

func _draw() -> void:
	var view := TouchPlaces.view(size)
	var edge := view.end.x if TouchPlaces.left() else view.position.x
	draw_rect(view, Color(UiTheme.PAPER, 0.1))
	draw_line(Vector2(edge, 0), Vector2(edge, size.y), Color(UiTheme.PAPER, 0.5), 3.0)
	var box := StyleBoxFlat.new() # what else is on the screen in a match
	box.bg_color = Color(Look.INK, 0.35)
	box.set_corner_radius_all(14)
	for r in [Rect2(8 + _inset.x, 6, 400, 62), Rect2(size.x - _inset.y - 167, 16, 150, 150), Rect2(size.x * 0.5 - 252, size.y - 96, 504, 84)]:
		draw_style_box(box, r)
	var other := size.x - view.size.x
	for q in [["Look around", view.get_center().x], ["Move", view.size.x + other * 0.5 if TouchPlaces.left() else other * 0.5]]:
		UiTheme.write(self, Vector2(q[1], size.y * 0.36), tr(q[0]), 26, UiTheme.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 6)
	var p := UiPaint.new()
	for b: String in TouchPlaces.USUAL:
		if b != _held:
			_one(p, b)
	if _held != "":
		_one(p, _held)
	p.flush(self)

func _one(p: UiPaint, b: String) -> void:
	var r: float = TouchPlaces.RADIUS[b]
	if b == TouchPlaces.STICK:
		p.disc(place(b), r, Color(Look.INK, 0.5), Color(Look.INK, 0.5), 40)
		p.arc(place(b), r, 3.0, 0, TAU, Color(UiTheme.PICK_TOP if b == _held else UiTheme.PAPER, 0.8))
		p.disc(place(b), 38.0, Color("dfe6f6", 0.85), Color("dfe6f6", 0.85), 32)
	else:
		TouchPad.button(p, b, place(b), r, b == _held)
