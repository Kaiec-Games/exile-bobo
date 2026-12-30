class_name UiButton
extends Button
## Button of the game: grows slightly under the pointer or the keyboard focus and sinks when pressed.

var _tween: Tween

static func make(label: String, variation := "", size_px := 24) -> UiButton:
	var b := UiButton.new()
	b.text = label
	b.theme_type_variation = variation
	b.add_theme_font_size_override("font_size", UiTheme.px(size_px))
	return b

func _init() -> void:
	autowrap_mode = TextServer.AUTOWRAP_OFF
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_settle)
	mouse_exited.connect(_settle)
	focus_entered.connect(_settle)
	focus_exited.connect(_settle)
	button_down.connect(_settle)
	button_up.connect(_settle)

func _settle() -> void:
	if not is_inside_tree():
		return
	pivot_offset = size * 0.5
	var target := 1.0
	if button_pressed and not toggle_mode:
		target = 0.97
	elif is_hovered() or has_focus(true):
		target = 1.04
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE * target, 0.14)
