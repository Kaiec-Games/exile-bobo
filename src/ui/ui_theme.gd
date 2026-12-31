class_name UiTheme
## Fonts, colours, text drawing and the Theme shared by menus and HUD.

const PAPER := Color("fff6de")
const MUTED := Color("c3d3f0")
const PANEL_TOP := Color("2c4a82")
const PANEL_LOW := Color("192b56")
const PRIMARY_TOP := Color("ffa04a")
const PRIMARY_LOW := Color("f2524f")
const BUTTON_TOP := Color("2cb8b6")
const BUTTON_LOW := Color("17718c")
const PICK_TOP := Color("ffd862")
const PICK_LOW := Color("f2a32e")
const DEEP := Color("101c3b")

static var _title: Font
static var _text: Font
static var _theme: Theme

## Luckiest Guy for big titles and numbers.
static func title() -> Font:
	if _title == null:
		_title = preload("res://fonts/luckiest_guy.ttf")
	return _title

static func text() -> Font:
	if _text == null:
		var f := FontVariation.new()
		f.base_font = preload("res://fonts/fredoka.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
		_text = f
	return _text

## Smallest text on a Steam Deck: its screen is small, small letters should be 9 pixels high there.
const SMALLEST := 19

static func px(size: int) -> int:
	return maxi(size, SMALLEST) if Device.deck else size

static func width(s: String, size: int, font: Font = null) -> float:
	return (font if font else text()).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px(size)).x

## Draws a string around `at`: vertically centred, horizontally by `align`. An outline keeps it readable over the world.
## Every font size and outline width has its own glyph texture, so several texts that share them should use pass
## OUTLINE for all of them first and then FILL: that makes two draw calls instead of two per text.
enum { BOTH, OUTLINE, FILL }

static func write(ci: CanvasItem, at: Vector2, s: String, size: int, col := PAPER, align := HORIZONTAL_ALIGNMENT_CENTER, outline := 0, font: Font = null, outline_col := Color(0.04, 0.08, 0.18, 0.95), stage := BOTH) -> void:
	size = px(size)
	var f := font if font else text()
	var w := width(s, size, f)
	var x := at.x - (w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (w if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	# capitals and digits sit in the middle, not the whole line box
	var p := Vector2(x, at.y + size * (0.36 if f == title() else 0.35))
	if outline > 0 and stage != FILL:
		ci.draw_string_outline(f, p + Vector2(0, outline * 0.25), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(outline_col, outline_col.a * col.a))
	if stage != OUTLINE:
		ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

## Centred texts of one size: [position, text, colour, outlined].
static func write_group(ci: CanvasItem, items: Array, size: int, outline: int, font: Font = null) -> void:
	for stage in [OUTLINE, FILL]:
		for t in items:
			write(ci, t[0], t[1], size, t[2], HORIZONTAL_ALIGNMENT_CENTER, outline if t[3] else 0, font, Color(0.04, 0.08, 0.18, 0.95), stage)

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = text()
	t.default_font_size = 24
	t.set_color("font_color", "Label", PAPER)

	t.set_stylebox("panel", "PanelContainer", ChunkyBox.make(Color(PANEL_TOP, 0.96), Color(PANEL_LOW, 0.96), 26, 10, 7, 36, 28))
	for kind in [["Button", BUTTON_TOP, BUTTON_LOW, PAPER], ["PrimaryButton", PRIMARY_TOP, PRIMARY_LOW, PAPER],
			["PlainButton", Color("40619f"), Color("2b447a"), PAPER]]:
		var n: String = kind[0]
		if n != "Button":
			t.set_type_variation(n, "Button")
		var normal := ChunkyBox.make(kind[1], kind[2], 16, 9, 6, 24, 10)
		var hover := ChunkyBox.make(kind[1].lightened(0.14), kind[2].lightened(0.14), 16, 9, 6, 24, 10)
		var down := ChunkyBox.make(kind[1].darkened(0.08), kind[2].darkened(0.08), 16, 9, 6, 24, 10)
		down.pressed = true
		var picked := ChunkyBox.make(PICK_TOP, PICK_LOW, 16, 9, 6, 24, 10)
		t.set_stylebox("normal", n, normal)
		t.set_stylebox("hover", n, hover)
		t.set_stylebox("pressed", n, picked if n == "PlainButton" else down)
		t.set_stylebox("hover_pressed", n, picked if n == "PlainButton" else down)
		t.set_stylebox("disabled", n, down)
		t.set_stylebox("focus", n, ChunkyBox.ring(PAPER, 18, 9))
		for c in ["font_color", "font_hover_color", "font_focus_color", "font_disabled_color"]:
			t.set_color(c, n, kind[3])
		var on := DEEP if n == "PlainButton" else PAPER
		t.set_color("font_pressed_color", n, on)
		t.set_color("font_hover_pressed_color", n, on)
		t.set_color("font_outline_color", n, Color(Look.INK, 0.55))
		t.set_constant("outline_size", n, 0 if n == "PlainButton" else 6)

	var field := ChunkyBox.make(Color("101c3b"), Color("101c3b"), 14, 0, 0, 18, 10)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("read_only", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", ChunkyBox.ring(PAPER, 16, 0))
	t.set_color("font_color", "LineEdit", PAPER)
	t.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.6))
	t.set_color("caret_color", "LineEdit", PICK_TOP)

	var track := StyleBoxFlat.new()
	track.bg_color = DEEP
	track.set_corner_radius_all(8)
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	var fill := track.duplicate()
	fill.bg_color = PICK_LOW
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_stylebox("focus", "HSlider", ChunkyBox.ring(PAPER, 14, 0))
	t.set_icon("grabber", "HSlider", _knob(PAPER))
	t.set_icon("grabber_highlight", "HSlider", _knob(PICK_TOP))

	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(DEEP, 0.6)
	bar.set_corner_radius_all(5)
	bar.content_margin_left = 5
	bar.content_margin_right = 5
	var grip := bar.duplicate()
	grip.bg_color = BUTTON_TOP
	grip.content_margin_top = 18
	grip.content_margin_bottom = 18
	t.set_stylebox("scroll", "VScrollBar", bar)
	for s in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(s, "VScrollBar", grip)
	t.set_color("default_color", "RichTextLabel", MUTED)
	t.set_font("normal_font", "RichTextLabel", text())
	t.set_font_size("normal_font_size", "RichTextLabel", px(17))
	t.set_stylebox("focus", "RichTextLabel", StyleBoxEmpty.new())
	_theme = t
	return t

static func _knob(col: Color) -> Texture2D:
	var n := 34
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length()
			var c := col if d < 12.0 else Look.INK
			img.set_pixel(x, y, Color(c, clampf(n / 2.0 - d, 0, 1)))
	return ImageTexture.create_from_image(img)
