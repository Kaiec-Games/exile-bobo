class_name KeyPad
extends Control
## The game's own keys for text, used with fingers or a controller. The keyboard of a phone covers half the screen, and in browsers it
## only comes sometimes and may leave the page enlarged, so fields never ask for it (see Menus._by_finger).

const LETTERS := {"en": ["qwertyuiop", "asdfghjkl", "zxcvbnm"], "de": ["qwertzuiopü", "asdfghjklöä", "yxcvbnmß"]}
const DIGITS := "1234567890"

signal typed(text: String)
signal closed

var _text := ""
var _most := 0
var _shown := Label.new()
var _letters: Array[Button] = []
var _capital := false:
	set(on):
		_capital = on
		for b in _letters:
			b.text = b.get_meta("c").to_upper() if on else b.get_meta("c")

## numbers: only digits and the dot, for addresses.
static func make(title: String, text: String, most: int, numbers := false) -> KeyPad:
	var k := KeyPad.new()
	k._text = text
	k._most = most
	k._lay_out(title, numbers)
	k._capital = text == "" and not numbers
	k._show_text()
	return k

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(func(ev: InputEvent): # beside the keys: done
		if ev is InputEventMouseButton and ev.pressed:
			close())

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.07, 0.18, 0.7))

func close() -> void:
	if not is_queued_for_deletion():
		queue_free()
		closed.emit()

## Keys only take the focus with a controller.
func by_pad() -> void:
	if Bindings.device != "pad":
		return
	for b: Button in find_children("*", "Button", true, false):
		b.focus_mode = Control.FOCUS_ALL
	var now := get_viewport().gui_get_focus_owner()
	if now == null or not is_ancestor_of(now):
		(find_child("type_5" if _letters.is_empty() else "type_g", true, false) as Control).grab_focus()

func _lay_out(title: String, numbers: bool) -> void:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 560 if numbers else 1120
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var top := _row(column)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", UiTheme.px(21))
	l.add_theme_color_override("font_color", UiTheme.MUTED)
	top.add_child(l)
	_shown.name = "Shown"
	_shown.add_theme_font_size_override("font_size", UiTheme.px(32))
	_shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shown.clip_text = true
	_shown.custom_minimum_size.y = 58
	_shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_shown)
	if numbers:
		for three in ["123", "456", "789"]:
			_keys(column, three)
		var last := _row(column)
		_key(last, ".")
		_key(last, "0")
		_act(last, tr("Delete"), _erase, "Erase")
		_act(_row(column), tr("Done"), close, "Done", "PrimaryButton")
		return
	_keys(column, DIGITS)
	var rows: Array = LETTERS["de" if TranslationServer.get_locale().begins_with("de") else "en"]
	for r in 2:
		_keys(column, rows[r], true)
	var third := _row(column)
	_act(third, "ABC", func(): _capital = not _capital, "Capital", "PlainButton", 1.5)
	for c in rows[2]:
		_key(third, c, true)
	_act(third, tr("Delete"), _erase, "Erase", "PlainButton", 1.9)
	var last := _row(column)
	_key(last, "-")
	_key(last, ".")
	_act(last, tr("Space"), _add.bind(" "), "Space", "PlainButton", 5.0)
	_act(last, tr("Done"), close, "Done", "PrimaryButton", 3.0)

func _row(to: Node) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	to.add_child(r)
	return r

func _keys(to: Node, all: String, letters := false) -> void:
	var r := _row(to)
	for c in all:
		_key(r, c, letters)

func _key(to: Node, c: String, letter := false) -> void:
	var b := _act(to, c, func(): _add(c.to_upper() if letter and _capital else c), "type_" + ("dot" if c == "." else c))
	if letter:
		b.set_meta("c", c)
		_letters.append(b)

func _act(to: Node, label: String, what: Callable, name_: String, look := "PlainButton", share := 1.0) -> Button:
	var b := UiButton.make(label, look, 25 if label.length() == 1 else 20)
	b.name = name_
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 68)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = share
	b.pressed.connect(func():
		get_tree().call_group("sounds", "ui", "click")
		what.call())
	to.add_child(b)
	return b

func _add(c: String) -> void:
	if _text.length() < _most:
		_text += c
		_capital = c == " "
		_show_text()
		typed.emit(_text)

func _erase() -> void:
	_text = _text.left(-1)
	_capital = _text == ""
	_show_text()
	typed.emit(_text)

func _show_text() -> void:
	_shown.text = _text + "|"
