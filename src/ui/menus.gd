class_name Menus
extends Control
## All screens outside a running match. Choices are saved the moment they are made; the app reacts to the signals
## and opens or closes the menus itself.

signal play
signal practice
signal profile_changed
signal lobby               # after a network match
signal resume
signal leave
signal quit
signal settings_changed(key: String)

## Every setting and its default, stored with Prefs. scale 0 = from the graphics level, fps 0 = display, -1 = unlimited.
const DEFAULTS := {
	"graphics": "auto", "scale": 0, "window": "window", "fps": 0, "show_fps": false,
	"sound": 80, "music": 60, "mouse": 1.0, "touch": 1.0, "touch_side": "right", "touch_places": {}, "stick": 1.0, "sticks": "normal", "pad_names": "auto", "duck": "hold", "invert_y": false, "bots": 1, "language": "auto",
	"name": "", "way": "near", "lan_bots": false, "map": 0, "flood": 0, "flood_way": "steps", "online": false, "lan_address": ""}

const ROWS := ["settings", "buttons", "touch", "maps"] # a choice here may build the page again
const TABS := ["Graphics", "Sound", "Controls", "Game"]
const LICENSES := [
	["Exile Dodo", "GPL 3.0", "res://licenses/gpl3.txt"],
	["Godot Engine", "MIT", ""],
	["Fredoka", "OFL 1.1", "res://licenses/fredoka-ofl.txt"],
	["Luckiest Guy", "Apache 2.0", "res://licenses/luckiest-guy-apache2.txt"],
	["webrtc-native", "MIT, MPL 2.0", "res://licenses/webrtc-native.txt"]]

var page := ""
var lan: Lan               # games with others; null in picture tests
var _ways: Array[Lan] = []  # local network, with a code; browsers only know the second
var message := ""          # why the last connection ended, in English
var at_stake := false      # a match is running that still counts as won or lost
var practising := false    # the pause page belongs to the practice island
var tab := 0
var license := 0
var pad_page := false      # buttons page: controller instead of keyboard
var _then := Callable()    # who page: what starts once somebody was chosen
var _goes := Callable()    # maps page: starts the match; not valid in a lobby
var _tried := false        # the glowing pattern is only looked at, not earned
var _sure := false         # the profile is deleted when pressed once more
var _stay := "lobby"        # sure page: where it goes back to
var _asking := ""          # the action that waits for its new button
var _root := "home"        # where Back ends up: home, pause or result
var _result := {}
var _body: Control
var _built := ""           # the page that _body shows

static func setting(key: String) -> Variant:
	return Prefs.value(key, Device.default(key, DEFAULTS[key]))

static func apply_language() -> void:
	Texts.install()
	var l: String = setting("language")
	TranslationServer.set_locale(OS.get_locale() if l == "auto" else l)

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiTheme.theme()
	visible = false

func _ready() -> void:
	apply_language()

func open(p: String) -> void:
	if lan:
		lan.search(p == "lan" and not online())
	if p in ["home", "pause", "result"]:
		_root = p
	page = p
	visible = true
	_build()

func close() -> void:
	visible = false
	if lan:
		lan.search(false)
	page = ""
	_clear()

func back() -> void:
	var keys := _keys()
	if keys:
		keys.close()
		return
	match page:
		"home":
			pass
		"pause":
			resume.emit()
		"result", "lobby":
			_go()
		"sure":
			open(_stay)
		"profile":
			open("who")
		"maps":
			open("lobby" if lan and lan.on() else "home")
		"licenses", "buttons", "touch":
			open("settings")
		_:
			open(_root)

## Leaves the match or the lobby. A host is asked first, as the game ends for all the others, too.
func _go() -> void:
	if lan and lan.role == Lan.HOST:
		_stay = page
		open("sure")
	else:
		leave.emit()

## Keeps what the result page shows; `sim` may be freed afterwards.
func show_result(sim: MatchSim, me: Actor) -> void:
	var winner := ""
	for a in sim.actors:
		if a.place == 1:
			winner = a.title
	_result = {"place": me.place if me.place > 0 else 1, "kills": me.kills, "time": int(sim.time), "of": sim.actors.size(), "winner": winner}
	open("result")

func _input(ev: InputEvent) -> void:
	if visible and _asking != "":
		_answer(ev)
		return
	var r := Bindings.read(ev)
	if visible and page == "pause" and r[1] and r[0] == Bindings.code("pad" if Bindings.of_pad(r[0]) else "keys", "pause"):
		get_viewport().set_input_as_handled()
		resume.emit()
		return
	if visible and _body and ["ui_left", "ui_right", "ui_up", "ui_down", "ui_focus_next", "ui_focus_prev"].any(func(a: String) -> bool: return ev.is_action_pressed(a, true)):
		_link()
	if visible and ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()

## ---- building blocks ----
func _clear() -> void:
	if _body:
		remove_child(_body)
		_body.queue_free()
		_body = null

func _build() -> void:
	# a choice that builds the same page again must not move a controller back to its start
	var had := get_viewport().gui_get_focus_owner()
	var kept := str(had.name) if had and _body and _body.is_ancestor_of(had) and _built == page and page in ROWS else ""
	_built = page
	_clear()
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_body)
	var first: Control
	match page:
		"home": first = _home()
		"lan": first = _lan()
		"who": first = _who()
		"profile": first = _profile()
		"lobby": first = _lobby()
		"maps": first = _maps()
		"pause": first = _pause()
		"sure": first = _ask_sure()
		"result": first = _show()
		"help": first = _help()
		"settings": first = _settings()
		"licenses": first = _licenses()
		"buttons": first = _buttons()
		"touch": first = _touch()
	queue_redraw()
	if kept != "":
		var same := _body.find_child(kept, true, false) as Control
		first = same if same else first
	if first and first.is_inside_tree():
		first.grab_focus(Bindings.device != "pad") # with a mouse the ring shows as soon as a key is used

## Before every step, as pages change while they are open.
func _link() -> void:
	var keys := _keys()
	if keys:
		keys.by_pad()
		Steps.link(keys)
		return
	for f: LineEdit in _body.find_children("*", "LineEdit", true, false):
		f.focus_mode = Control.FOCUS_ALL if not Device.touch or Bindings.device == "pad" else Control.FOCUS_NONE
	Steps.link(_body)

func _keys() -> KeyPad:
	return _body.find_child("KeyPad", false, false) as KeyPad if _body else null

## Darkens the world behind: only the left third on the home page, everything elsewhere.
func _draw() -> void:
	var ink := Color(0.04, 0.07, 0.18)
	var p := UiPaint.new()
	var h := size.y
	if page == "home":
		var xs := [0.0, size.x * 0.22, size.x * 0.34, size.x * 0.46]
		var alpha := [0.82, 0.62, 0.26, 0.0]
		for i in 3:
			p.band(PackedVector2Array([Vector2(xs[i], 0), Vector2(xs[i], h)]), PackedVector2Array([Vector2(xs[i + 1], 0), Vector2(xs[i + 1], h)]), Color(ink, alpha[i]), Color(ink, alpha[i + 1]))
	else:
		var a := 0.55 if page in ["pause", "result"] else 0.66
		p.poly(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, h)]), Color(ink, a), Color(ink, a + 0.1), false)
	p.flush(self)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _label(text_: String, size_px: int, col := UiTheme.PAPER, big := false, outline := 0) -> Label:
	var l := Label.new()
	l.text = text_
	l.add_theme_font_size_override("font_size", UiTheme.px(size_px))
	l.add_theme_color_override("font_color", col)
	if big:
		l.add_theme_font_override("font", UiTheme.title())
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Look.INK)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
		l.add_theme_constant_override("shadow_offset_y", outline / 2)
		l.add_theme_constant_override("shadow_outline_size", outline)
	return l

func _box(vertical := true, gap := 16) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _button(to: Node, label: String, act: Callable, variation := "", size_px := 24, min_size := Vector2.ZERO) -> UiButton:
	var b := UiButton.make(label, variation, size_px)
	b.custom_minimum_size = min_size
	if page == "home":
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if act.is_valid():
		b.pressed.connect(act)
	b.pressed.connect(_click)
	to.add_child(b)
	return b

func _click() -> void:
	var sounds := get_tree().get_first_node_in_group("sounds")
	if sounds:
		sounds.ui("click")

## A panel in the middle of the screen with a slanted heading on its top edge; returns the column inside.
func _card(title_: String, width: float, gap := 16, back_button := false) -> VBoxContainer:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	center.add_child(panel)
	var column := _box(true, gap)
	panel.add_child(column)
	var head := _box(false, 16)
	column.add_child(head)
	if back_button:
		_button(head, tr("Back"), back, "PlainButton", 21, Vector2(130, 0)).name = "Back"
	var t := _label(title_, 46, UiTheme.PAPER, true, 12)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if back_button:
		var balance := Control.new()
		balance.custom_minimum_size.x = 130
		head.add_child(balance)
	return column

## ---- pages ----
func _home() -> Control:
	var column := _box(true, 18)
	column.anchor_top = 0.5
	column.anchor_bottom = 0.5
	column.offset_left = 64
	column.offset_right = 64 + 420
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.set_meta("side", 0)
	_body.add_child(column)
	var title_ := Control.new()
	title_.custom_minimum_size = Vector2(420, 112)
	title_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_.draw.connect(_draw_title.bind(title_))
	column.add_child(title_)
	var sub := _label(tr("Be the last one left on a sinking island."), 21, UiTheme.PAPER, false, 6)
	column.add_child(sub)
	column.add_child(_gap(14))
	var first := _button(column, tr("Play"), _ask_who.bind(_choose_map), "PrimaryButton", 38, Vector2(330, 88))
	if lan:
		_button(column, _together(), _ask_who.bind(_open_lan), "", 26, Vector2(330, 62))
	_button(column, tr("Practice"), _ask_who.bind(func(): practice.emit()), "", 26, Vector2(330, 62))
	_button(column, tr("Settings"), open.bind("settings"), "", 26, Vector2(330, 62))
	_button(column, tr("How to play"), open.bind("help"), "", 26, Vector2(330, 62))
	if Device.can_quit():
		_button(column, tr("Quit"), func(): quit.emit(), "PlainButton", 23, Vector2(330, 54))
	var version := _label(str(ProjectSettings.get_setting("application/config/version")), 15, Color(UiTheme.MUTED, 0.8), false, 4)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.position -= Vector2(16, 10)
	_body.add_child(version)
	if Device.web and Device.can_fullscreen():
		_full_button()
	# who plays and how well, top right
	var won := Profiles.recent()
	var results := "\n" + tr("Wins %d/%d, last %d: %d") % [Prefs.value("wins", 0), Prefs.value("matches", 0), won[1], won[0]] if won[1] > 0 else ""
	var who := _button(_body, Profiles.title(Profiles.current()) + results, func():
		_then = Callable()
		open("who"), "", 19 if results else 24, Vector2(330, 84) if results else Vector2(250, 66))
	who.name = "Profiles"
	who.icon = _egg_icon(Profiles.current())
	who.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	who.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	who.offset_left = -28 - who.custom_minimum_size.x
	who.offset_right = -28
	who.offset_top = 24
	who.offset_bottom = 24 + who.custom_minimum_size.y
	who.set_meta("side", 1)
	return first

## Not every page around the game has a button for full screen. Bottom right, says what a press does.
func _full_button() -> void:
	var full := func() -> bool: return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	var b := _button(_body, "", func(): _choose("window", "window" if full.call() else "fullscreen"), "PlainButton", 21, Vector2(200, 54))
	b.name = "Full"
	b.set_meta("side", 1)
	b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = -228
	b.offset_right = -28
	b.offset_top = -98
	b.offset_bottom = -44
	var tell := func() -> void: b.text = tr("Window") if full.call() else tr("Full screen")
	tell.call()
	var often := Timer.new() # it can also be left with a key of the browser, which tells nobody
	often.wait_time = 0.25
	often.autostart = true
	often.timeout.connect(tell)
	b.add_child(often)

## ---- profiles ----
## With several people on this device it asks before every start who is playing.
func _ask_who(then: Callable) -> void:
	if Profiles.list().size() < 2:
		then.call()
		return
	_then = then
	open("who")

## A small egg in the colours of a profile.
static func _egg_icon(id: int) -> Texture2D:
	var o := Profiles.outfit(id)
	var one: Color = Outfit.COLOURS[o[Outfit.COLOUR]][1]
	var two: Color = Outfit.COLOURS[o[Outfit.SECOND]][1] if o[Outfit.PATTERN] > 0 else one
	const N := 40
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var p := Vector2(x + 0.5, y + 0.5) / N * 2.0 - Vector2.ONE
			var r := Vector2(p.x / (0.76 + 0.12 * p.y), p.y).length()
			var c := Look.INK.lerp(one.lerp(two, clampf((p.x + p.y * 0.4) * N * 0.4 + 0.5, 0.0, 1.0)), clampf((0.84 - r) * N * 0.5 + 0.5, 0.0, 1.0))
			img.set_pixel(x, y, Color(c, clampf((1.0 - r) * N * 0.5, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _who() -> Control:
	var column := _card(tr("Who is playing?") if _then.is_valid() else tr("Profiles"), 1120, 14, true)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 12)
	grid.custom_minimum_size.y = 330
	column.add_child(grid)
	var first: Control
	for id: int in Profiles.list():
		var cell := _box(false, 8)
		grid.add_child(cell)
		var b := _button(cell, Profiles.title(id), _take.bind(id), "PrimaryButton" if id == Profiles.current() else "", 20, Vector2(370, 64))
		b.name = "who_%d" % id
		b.icon = _egg_icon(id)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_button(cell, tr("Change"), _edit.bind(id), "PlainButton", 19, Vector2(120, 0)).name = "edit_%d" % id
		if id == Profiles.current():
			first = b
	var add := _button(column, tr("New profile"), func():
		Profiles.add()
		profile_changed.emit()
		_sure = false
		open("profile"), "PlainButton", 24, Vector2(300, 60))
	add.name = "NewProfile"
	add.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add.visible = Profiles.list().size() < Profiles.MOST
	column.add_child(_label(tr("Name, look, results and controls belong to the profile."), 19, UiTheme.MUTED))
	return first

func _switch(id: int) -> void:
	if id != Profiles.current():
		Profiles.choose(id)
		profile_changed.emit()

func _take(id: int) -> void:
	_switch(id)
	if _then.is_valid():
		_then.call()
	else:
		open("home")

func _edit(id: int) -> void:
	_switch(id)
	_sure = false
	open("profile")

## Name and look, with the dodo turning beside it.
func _profile() -> Control:
	var id := Profiles.current()
	var column := _card(tr("Profile"), 1120, 10, true)
	var sides := _box(false, 30)
	column.add_child(sides)
	var left := _box(true, 10)
	left.set_meta("side", 0)
	sides.add_child(left)
	_field(left, "name", Profiles.title(id), 16)
	var doll := Doll.new()
	doll.custom_minimum_size = Vector2(380, 380)
	left.add_child(doll)
	doll.wear(Profiles.outfit())
	_tried = false
	var why := _label(_results(), 17, UiTheme.MUTED)
	why.name = "Why"
	why.custom_minimum_size = Vector2(380, 44)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(why)
	var below := _box(false, 10)
	left.add_child(below)
	var dice := _button(below, tr("Random"), func():
		_put_outfit(Outfit.random(Profiles.glows()))
		_build()
		(_body.find_child("Random", true, false) as Control).grab_focus(Bindings.device != "pad"), "PlainButton", 20, Vector2(0, 50))
	dice.name = "Random"
	dice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if Profiles.list().size() > 1:
		var gone := _button(below, tr("Delete"), _delete.bind(id), "PlainButton", 20, Vector2(0, 50))
		gone.name = "Delete"
		gone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rows := _box(true, 4)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.set_meta("side", 1)
	sides.add_child(rows)
	_swatches(rows, "Colour", Outfit.COLOUR, doll)
	_stepper(rows, "Pattern", Outfit.PATTERN, doll)
	_swatches(rows, "Second colour", Outfit.SECOND, doll)
	_stepper(rows, "Hat", Outfit.HAT, doll)
	_stepper(rows, "Glasses", Outfit.GLASSES, doll)
	_stepper(rows, "Above", Outfit.ABOVE, doll)
	_stepper(rows, "Cape", Outfit.CAPE, doll)
	_stepper(rows, "Shoes", Outfit.SHOES, doll)
	_need_second()
	return column.find_child("Back", true, false)

func _results() -> String:
	var n: int = Prefs.value("matches", 0)
	if n == 0:
		return tr("No matches played yet")
	var r := Profiles.recent()
	var text := tr("Matches won: %d of %d") % [Prefs.value("wins", 0), n]
	return text + ("\n" + tr("Of the last %d: %d") % [r[1], r[0]] if r[1] > 0 else "")

func _short_row(to: Node, label: String) -> HBoxContainer:
	var row := _row(to, label)
	(row.get_child(0) as Label).custom_minimum_size.x = 170
	return row

func _put_outfit(o: Array) -> void:
	_save("outfit", o)

func _wear(slot: int, v: int, doll: Doll) -> void:
	var o := Profiles.outfit()
	if slot == Outfit.PATTERN:
		_tried = v == Outfit.GLOW and not Profiles.glows()
		(_body.find_child("Why", true, false) as Label).text = tr("For more than %d %% wins in the last %d matches, at least %d played. So far: %d of %d") % ([Profiles.GLOW_PERCENT, Profiles.RECENT, Profiles.GLOW_MATCHES] + Profiles.recent()) if _tried else _results()
	if slot != Outfit.PATTERN or not _tried:
		o[slot] = v
		_put_outfit(o)
	if _tried:
		o[Outfit.PATTERN] = Outfit.GLOW
	doll.wear(o)
	_need_second()

## The second colour only shows with a pattern.
func _need_second() -> void:
	var row := _body.find_child("swatches_%d" % Outfit.SECOND, true, false) as Control
	if row:
		row.get_parent().modulate.a = 1.0 if _tried or Profiles.outfit()[Outfit.PATTERN] > 0 else 0.35

func _swatches(to: Node, label: String, slot: int, doll: Doll) -> void:
	var row := _short_row(to, label)
	var grid := GridContainer.new()
	grid.name = "swatches_%d" % slot
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	row.add_child(grid)
	var group := ButtonGroup.new()
	for i in Outfit.COLOURS.size():
		var b := UiButton.new()
		b.name = "colour_%d_%d" % [slot, i]
		b.custom_minimum_size = Vector2(62, 42)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = Profiles.outfit()[slot] == i
		b.tooltip_text = tr(Outfit.COLOURS[i][0])
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.draw.connect(func():
			var p := UiPaint.new()
			var r := Rect2(Vector2.ZERO, b.size)
			var ring := UiTheme.PICK_TOP if b.button_pressed else (UiTheme.PAPER if b.has_focus(true) or b.is_hovered() else Look.INK)
			p.panel(r, ring, ring, 12, 0, 0)
			p.panel(r.grow(-6.0 if b.button_pressed else -4.0), Outfit.COLOURS[i][1], (Outfit.COLOURS[i][1] as Color).darkened(0.12), 8, 0, 0)
			p.flush(b))
		b.pressed.connect(func():
			_click()
			_wear(slot, i, doll))
		grid.add_child(b)

## One choice out of many, with an arrow on either side.
func _stepper(to: Node, label: String, slot: int, doll: Doll) -> void:
	var row := _short_row(to, label)
	var names: Array = Outfit.LISTS[slot]
	var now := _label(tr(names[Profiles.outfit()[slot]]), 23)
	now.name = "now_%d" % slot
	for way: int in [-1, 1]:
		var b := _button(row, "<" if way < 0 else ">", func():
			var v := posmod((Outfit.GLOW if _tried and slot == Outfit.PATTERN else Profiles.outfit()[slot]) + way, names.size())
			now.text = tr(names[v])
			_wear(slot, v, doll)
			now.modulate.a = 0.5 if _tried and slot == Outfit.PATTERN else 1.0, "PlainButton", 24, Vector2(70, 48))
		b.name = "step_%d_%d" % [slot, way]
		if way < 0:
			now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			now.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(now)

func _delete(id: int) -> void:
	if not _sure:
		_sure = true
		(_body.find_child("Delete", true, false) as Button).text = tr("Really?")
		return
	Profiles.remove(id)
	profile_changed.emit()
	open("who")

## The name with a slight tilt, a deep shadow and a wave below.
func _draw_title(on: Control) -> void:
	var f := UiTheme.title()
	var title := str(ProjectSettings.get_setting("application/config/name")).to_upper()
	var at := Vector2(0, 52)
	on.draw_set_transform(Vector2(0, 14), -0.035)
	UiTheme.write(on, at + Vector2(4, 9), title, 72, Color(0, 0, 0, 0.4), HORIZONTAL_ALIGNMENT_LEFT, 20, f, Color(0, 0, 0, 0.4))
	UiTheme.write(on, at + Vector2(0, 5), title, 72, Color("d9622f"), HORIZONTAL_ALIGNMENT_LEFT, 20, f, Look.INK)
	UiTheme.write(on, at, title, 72, Color("ffd862"), HORIZONTAL_ALIGNMENT_LEFT, 0, f)
	var w := UiTheme.width(title, 72, f)
	var p := UiPaint.new()
	var wave := PackedVector2Array()
	for i in 49:
		wave.append(at + Vector2(6 + (w - 12) * i / 48.0, 46 + sin(i * PI / 6.0) * 5.0))
	p.line(wave, 11.0, Look.INK)
	p.line(wave, 5.0, Look.WATER.lightened(0.25))
	p.flush(on)

func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _pause() -> Control:
	var others := lan != null and lan.on()
	var column := _card(tr("The match goes on") if others else tr("Paused"), 460)
	var first := _button(column, tr("Continue"), func(): resume.emit(), "PrimaryButton", 34, Vector2(0, 80))
	_button(column, tr("Settings"), open.bind("settings"), "", 26, Vector2(0, 60))
	_button(column, tr("How to play"), open.bind("help"), "", 26, Vector2(0, 60))
	_button(column, tr("Leave the game") if others else (tr("End practice") if practising else tr("End match")), _go, "PlainButton", 23, Vector2(0, 54))
	if at_stake:
		var note := _label(tr("Leaving now counts as lost."), 17, UiTheme.MUTED)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(note)
	return first

func _ask_sure() -> Control:
	var column := _card(tr("Close the game?"), 560)
	var note := _label(tr("You are the host. The game ends for everybody."), 21)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)
	if at_stake:
		var lost := _label(tr("Leaving now counts as lost."), 17, UiTheme.MUTED)
		lost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(lost)
	var first := _button(column, tr("Stay"), back, "PrimaryButton", 32, Vector2(0, 78))
	first.name = "Stay"
	_button(column, tr("Close the game"), func(): leave.emit(), "PlainButton", 23, Vector2(0, 54)).name = "CloseGame"
	return first

func _show() -> Control:
	var won: bool = _result.get("place", 0) == 1
	var column := _card(tr("You won") if won else tr("You are extinct"), 600, 18)
	var row := _box(false, 14)
	column.add_child(row)
	var seconds: int = _result.get("time", 0)
	for tile in [[tr("Place"), "%d / %d" % [_result.get("place", 0), _result.get("of", 8)]],
			[tr("Knocked out"), str(_result.get("kills", 0))],
			[tr("Time"), "%d:%02d" % [seconds / 60, seconds % 60]]]:
		var panel := PanelContainer.new()
		var style := ChunkyBox.make(Color("17264c"), Color("101c3b"), 16, 9, 4, 14, 12)
		panel.add_theme_stylebox_override("panel", style)
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size.x = 170
		var v := _box(true, 2)
		panel.add_child(v)
		for l in [_label(tile[0], 19, UiTheme.MUTED), _label(tile[1], 40, Color("ffd862") if won else UiTheme.PAPER, true, 8)]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		row.add_child(panel)
	if not won and _result.get("winner", "") != "":
		var w := _label(tr("%s won") % _result.winner, 22, UiTheme.MUTED)
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(w)
	column.add_child(_gap(2))
	if lan and lan.on():
		var on := _button(column, tr("Continue"), func(): lobby.emit(), "PrimaryButton", 34, Vector2(0, 80))
		_button(column, tr("Leave the game"), _go, "PlainButton", 23, Vector2(0, 54))
		return on
	var first := _button(column, tr("Play again"), func(): play.emit(), "PrimaryButton", 34, Vector2(0, 80))
	_button(column, tr("Menu"), _go, "PlainButton", 23, Vector2(0, 54))
	return first

## ---- maps ----
func _choose_map() -> void:
	_goes = func() -> void: play.emit()
	open("maps")

## Pictures to choose from. The choice stays; the match only starts with the button below.
func _maps() -> Control:
	var others := lan != null and lan.on()
	var column := _card(tr("Choose a map"), 1130, 9, true)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	column.add_child(grid)
	var group := ButtonGroup.new()
	var now: int = setting("map")
	var known := lan.maps_known() if others else Maps.LIST.size()
	for map in range(Maps.LIST.size()) + [Maps.RANDOM]:
		var b := UiButton.make(tr(Maps.title(map)), "PlainButton", 20)
		b.name = "map_%d" % map
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = map == now
		b.custom_minimum_size = Vector2(256, 158)
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = true
		b.icon = load("res://assets/maps/%s.webp" % ("random" if map < 0 else Maps.LIST[map][0]))
		b.disabled = map >= known
		b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
		b.modulate.a = 0.4 if b.disabled else 1.0
		b.pressed.connect(_take_map.bind(map))
		grid.add_child(b)
	var dry: bool = setting("flood_way") == "off"
	_choice(column, "flood_way", "Flood", [["steps", tr("In steps")], ["steady", tr("Without a break")], ["off", tr("Off")]])
	_choice(column, "flood", "Time limit" if dry else "Everything under water after", [[0, tr("No limit") if dry else tr("Usual")], [3, "3 min"], [5, "5 min"], [10, "10 min"], [15, "15 min"]])
	var about := _label("", 19, UiTheme.MUTED)
	about.name = "About"
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(about)
	column.move_child(about, grid.get_index() + 1)
	_tell_about(now, known)
	var on := _button(column, tr("Done") if others else tr("Start match"), back if others else (func(): _goes.call()), "PrimaryButton", 30, Vector2(360, 68))
	on.name = "StartMap"
	on.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return on

func _take_map(map: int) -> void:
	_click()
	_save("map", map)
	if lan and lan.on():
		lan.choose_map(map)
	_tell_about(map, Maps.LIST.size())

func _tell_about(map: int, known: int) -> void:
	(_body.find_child("About", true, false) as Label).text = tr("Somebody here has an older version that only knows the island.") if known < Maps.LIST.size() else tr(Maps.about(map))

## ---- with others ----
## With a code instead of a list. Browsers can do nothing else.
func online() -> bool:
	return lan is Online

func _together() -> String:
	return tr("Play together") if online() or _ways.size() > 1 else tr("Local network")

func _pick_way() -> void:
	for l in _ways:
		if lan == null or (l is Online) == (setting("way") == "code"):
			lan = l

func _show_ways(column: Control) -> void:
	if _ways.size() > 1:
		_choice(column, "way", "Connection", [["near", tr("Local network")], ["code", tr("With a code")]])
		(column.get_child(-1).get_child(0) as Label).custom_minimum_size.x = 210

func use(l: Lan) -> void:
	_ways.append(l)
	_pick_way()
	l.finder.changed.connect(func():
		if l == lan and page == "lan" and not online():
			_list_games())
	l.changed.connect(func():
		if l != lan:
			return
		if page == "lobby" or (page == "lan" and lan.on()):
			var had := get_viewport().gui_get_focus_owner()
			var name_ := str(had.name) if had and is_ancestor_of(had) else ""
			var could := _can_press("Start")
			open("lobby")
			if _can_press("Start") and not could:
				return # the match can start now: that button is chosen, not the one for leaving
			var again := _body.find_child(name_, true, false) as Control if name_ != "" else null
			if again:
				again.grab_focus(Bindings.device != "pad"))

func _can_press(button: String) -> bool:
	var b := _body.find_child(button, true, false) as Button if _body else null
	return b != null and not b.disabled

func _open_lan() -> void:
	message = ""
	open("lan")

func _field(to: Node, key: String, hint: String, length: int) -> LineEdit:
	var f := LineEdit.new()
	f.name = key
	f.text = setting(key)
	f.placeholder_text = hint
	f.max_length = length
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_theme_font_size_override("font_size", UiTheme.px(21))
	f.text_changed.connect(func(s: String): _save(key, s))
	_by_finger(f)
	_cursor(f)
	f.gui_input.connect(func(ev: InputEvent):
		var tapped: bool = Device.touch and ev is InputEventMouseButton and ev.pressed
		if tapped or (ev is InputEventJoypadButton and ev.is_action_pressed("ui_accept")):
			f.accept_event()
			var k := KeyPad.make(hint if key == "lan_address" else tr("Name"), f.text, length, key == "lan_address")
			k.name = "KeyPad"
			k.typed.connect(func(s: String):
				f.text = s
				f.caret_column = s.length()
				_save(key, s))
			_body.add_child(k)
			if not tapped:
				k.closed.connect(f.grab_focus)
				k.by_pad())
	to.add_child(f)
	return f

## With fingers a field is only shown and never gets the focus. Otherwise the keyboard of the phone comes up, in browsers
## even if it is switched off: Godot puts an invisible field over the page there, for writing Chinese and the like.
func _by_finger(f: LineEdit) -> void:
	f.virtual_keyboard_enabled = false
	if Device.touch:
		f.editable = false
		f.focus_mode = Control.FOCUS_NONE
		f.selecting_enabled = false
		f.context_menu_enabled = false
		f.add_theme_color_override("font_uneditable_color", UiTheme.PAPER)

## The engine only shows a cursor while a keyboard writes into the field. This one also shows it when the field was reached
## with a controller. always: the keys on the page write into it, wherever the focus is.
func _cursor(f: LineEdit, always := false) -> void:
	f.caret_blink = true
	f.caret_column = f.text.length()
	f.keep_editing_on_text_submit = true
	var blink := Timer.new()
	blink.wait_time = 0.5
	blink.autostart = true
	blink.timeout.connect(f.queue_redraw)
	f.add_child(blink)
	f.draw.connect(func():
		if (always or f.has_focus()) and not f.is_editing() and Time.get_ticks_msec() % 1000 < 500:
			var style := f.get_theme_stylebox("normal")
			var px := f.get_theme_font_size("font_size")
			var x := style.get_margin(SIDE_LEFT) + f.get_theme_font("font").get_string_size(f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 2.0
			f.draw_rect(Rect2(minf(x, f.size.x - style.get_margin(SIDE_RIGHT)), (f.size.y - px * 1.1) * 0.5, 3.0, px * 1.1), UiTheme.PICK_TOP))
	f.gui_input.connect(func(ev: InputEvent):
		if not ev is InputEventKey or not ev.pressed or not f.editable:
			return
		for way in [["ui_left", SIDE_LEFT, 0], ["ui_right", SIDE_RIGHT, f.text.length()], ["ui_up", SIDE_TOP, -1], ["ui_down", SIDE_BOTTOM, -1]]: # left and right only at the ends of the text
			if ev.is_action(way[0]) and not ev.shift_pressed and (way[2] in [-1, f.caret_column] or not f.is_editing()):
				var to := f.find_valid_focus_neighbor(way[1])
				f.accept_event()
				if to:
					to.grab_focus()
				return
		if not f.is_editing() and not ["ui_focus_next", "ui_focus_prev"].any(func(a: String) -> bool: return ev.is_action(a)):
			f.edit()
			f.caret_column = f.text.length())

var _code := ""              # what has been entered so far

## The first time it says what happens, and nothing does before it is allowed.
func _ask_online() -> Control:
	var column := _card(tr("Play together"), 860, 18, true)
	_show_ways(column)
	for t in ["Here you play with others, in the browser or in the installed game: in the same Wi-Fi or over the internet.",
			"To find each other, the devices use two public services. test.mosquitto.org passes on the first greeting, which is encrypted. stun.cloudflare.com tells each device its internet address. After that the devices talk to each other directly.",
			"These services can see your internet address, and so can the host or the guests of your game. Nothing is sent unless you open or join a game here."]:
		var l := _label(tr(t), 21)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(l)
	var yes := _button(column, tr("Allow"), func():
		_save("online", true)
		open("lan"), "PrimaryButton", 30, Vector2(0, 74))
	yes.name = "Allow"
	column.add_child(_label(tr("You can switch this off again in the settings under Game."), 18, UiTheme.MUTED))
	return yes

func _online() -> Control:
	var column := _card(tr("Play together"), 900, 10, true)
	_show_ways(column)
	if message != "":
		column.add_child(_label(tr(message), 20, Look.CORAL.lightened(0.3)))
	var top := _row(column, "Your name")
	(top.get_child(0) as Label).custom_minimum_size.x = 210
	_field(top, "name", Lan.own_name(), 16)
	var first := _button(column, tr("Open a game"), func():
		message = ""
		lan.host()
		open("lobby"), "PrimaryButton", 28, Vector2(0, 66))
	first.name = "Host"
	var by := _row(column, "Code of the host")
	(by.get_child(0) as Label).custom_minimum_size.x = 210
	var f := LineEdit.new()
	f.name = "Code"
	f.text = _code
	f.max_length = RoomCode.LENGTH + 4
	_by_finger(f) # the keys are below
	_cursor(f, true)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_theme_font_size_override("font_size", UiTheme.px(26))
	by.add_child(f)
	var go := _button(by, tr("Join"), func():
		message = ""
		lan.join(_code), "PlainButton", 21, Vector2(150, 0))
	go.name = "Join"
	var enter := func(s: String):
		_code = RoomCode.clean(s)
		if f.text != _code:
			f.text = _code
			f.caret_column = _code.length()
		go.disabled = _code.length() < RoomCode.LENGTH
		go.modulate.a = 0.5 if go.disabled else 1.0
	f.text_changed.connect(enter)
	f.text_submitted.connect(func(_s: String):
		if not go.disabled:
			go.pressed.emit())
	var erase := _button(by, tr("Delete"), func(): enter.call(_code.left(-1)), "PlainButton", 21, Vector2(130, 0))
	erase.name = "Erase"
	by.move_child(erase, go.get_index())
	enter.call(_code)
	var keys := GridContainer.new()
	keys.columns = 8
	keys.add_theme_constant_override("h_separation", 8)
	keys.add_theme_constant_override("v_separation", 8)
	column.add_child(keys)
	for c in RoomCode.LETTERS:
		var b := _button(keys, c, func():
			enter.call(_code + c)
			if not go.disabled and Bindings.device == "pad":
				go.grab_focus(), "PlainButton", 23, Vector2(0, 52 if _ways.size() < 2 else 44))
		b.name = "key_" + c
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventJoypadButton and ev.is_action_pressed("ui_accept"):
			f.accept_event()
			(keys.get_child(0) as Control).grab_focus())
	return first

func _lan() -> Control:
	if online():
		return _online() if setting("online") else _ask_online()
	var column := _card(_together(), 860, 12, true)
	_show_ways(column)
	var top := _row(column, "Your name")
	(top.get_child(0) as Label).custom_minimum_size.x = 210
	_field(top, "name", Lan.own_name(), 16)
	var first := _button(column, tr("Open a game"), func():
		message = ""
		if lan.host():
			open("lobby")
		else:
			message = "This device cannot open a game"
			open("lan"), "PrimaryButton", 30, Vector2(0, 74))
	first.name = "Host"
	column.add_child(_gap(2))
	column.add_child(_label(tr("Games in this network"), 23, Color("ffd862"), true, 6))
	var list := _box(true, 8)
	list.name = "Games"
	list.custom_minimum_size.y = 196
	column.add_child(list)
	var by := _row(column, "Not in the list?")
	(by.get_child(0) as Label).custom_minimum_size.x = 210
	var address := _field(by, "lan_address", tr("Address of the host"), 15)
	_button(by, tr("Join"), func(): _join(address.text.strip_edges(), Lan.PORT), "PlainButton", 21, Vector2(160, 0)).name = "JoinAddress"
	_list_games()
	return first

func _list_games() -> void:
	var list := _body.find_child("Games", true, false)
	var had := get_viewport().gui_get_focus_owner()
	var focus := str(had.name) if had and list.is_ancestor_of(had) else ""
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	if message != "":
		list.add_child(_label(tr(message), 20, Look.CORAL.lightened(0.3)))
	var games := lan.finder.games
	for id in games.keys().slice(0, 3 if message == "" else 2):
		var g: Dictionary = games[id]
		var text_ := "%s    %d / %d" % [g.name, g.people, g.most]
		if g.busy:
			text_ += "    " + tr("Match is running")
		if g.proto != Lan.PROTO:
			text_ = "%s    %s" % [g.name, tr("Different version")]
		var b := _button(list, text_, _join.bind(g.address, g.port), "", 23, Vector2(0, 56))
		b.name = "game_%d" % id
		b.disabled = g.proto != Lan.PROTO or g.people >= g.most
		if b.name == focus:
			b.grab_focus(Bindings.device != "pad")
	if games.is_empty():
		var l := _label(tr("Searching. Both devices must be in the same Wi-Fi."), 20, UiTheme.MUTED)
		list.add_child(l)
	if focus != "" and get_viewport().gui_get_focus_owner() == null:
		(_body.find_child("Host", true, false) as Control).grab_focus(Bindings.device != "pad")

func _join(address: String, port: int) -> void:
	message = ""
	lan.join(address, port)

func _lobby() -> Control:
	var column := _card(_together(), 700, 14)
	var hosting := lan.role == Lan.HOST
	if lan.role == Lan.JOINING:
		column.add_child(_label(tr((lan as Online).note() if online() else "Connecting"), 24))
	else:
		var head := _box(false, 14)
		column.add_child(head)
		var who := _label(tr("People"), 23, Color("ffd862"), true, 6)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(who)
		if hosting:
			if lan.map != setting("map"):
				lan.choose_map(setting("map"))
			_button(head, tr("Map: %s") % tr(Maps.title(lan.map if lan.map < lan.maps_known() else 0)), open.bind("maps"), "PlainButton", 20, Vector2(300, 0)).name = "Map"
		else:
			head.add_child(_label(tr("Map: %s") % tr(Maps.title(lan.map)), 20, UiTheme.MUTED))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 30)
		grid.custom_minimum_size.y = 120
		column.add_child(grid)
		for i in lan.people.size():
			var l := _label(lan.people[i].name + ("  (%s)" % tr("Host") if i == 0 else ""), 23)
			l.custom_minimum_size.x = 290
			grid.add_child(l)
	var first: Control
	if hosting:
		_choice(column, "lan_bots", "Computer opponents", [[false, tr("None")], [true, tr("Fill up to 8")]])
		var start := _button(column, tr("Start match"), func(): play.emit(), "PrimaryButton", 32, Vector2(0, 78))
		start.name = "Start"
		_allow(start)
		first = start
		var note := ""
		if lan.busy:
			note = tr("Match is running")
		elif online():
			note = tr("Others choose Play together, with a code, and enter it. Keep the game in front while you play.")
		elif lan.people.size() < 2:
			note = tr("Waiting for others. They choose this game under Local network.")
		var line := _label(note, 19, UiTheme.MUTED)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(line)
		var own := PackedStringArray() if online() else Finder.own_addresses()
		if online():
			_show_code(column)
		else:
			column.add_child(_label(tr("Address of this device: %s") % (own[0] if own else tr("no network")), 19, UiTheme.MUTED))
	elif lan.role == Lan.GUEST:
		column.add_child(_label(tr("Match is running") if lan.busy else tr("The host starts the match."), 21, UiTheme.MUTED))
	var out := _button(column, tr("Leave the game"), _go, "PlainButton", 23, Vector2(0, 54))
	out.name = "Leave"
	return first if first and not (first as Button).disabled else out

func _allow(start: Button) -> void:
	start.disabled = not can_start()
	start.focus_mode = Control.FOCUS_NONE if start.disabled else Control.FOCUS_ALL
	start.modulate.a = 0.5 if start.disabled else 1.0

func _show_code(column: Control) -> void:
	var trouble := (lan as Online).note()
	var l := _label(tr(trouble) if trouble else tr("Code: %s") % RoomCode.spaced((lan as Online).code), 23 if trouble else 44, Color("ffd862"), trouble == "", 0 if trouble else 8)
	l.name = "RoomCode"
	l.custom_minimum_size.y = 64
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if trouble:
		column.add_child(l)
		return
	var line := _box(false, 14)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(line)
	line.add_child(l)
	var code := (lan as Online).code
	var copy := _button(line, tr("Copy"), Callable(), "PlainButton", 20, Vector2(124, 0))
	copy.name = "Copy"
	for s in ["Copied", "Not possible", "Copy"]: # wide enough for all of them, so nothing moves
		copy.text = tr(s)
		copy.custom_minimum_size.x = maxf(copy.custom_minimum_size.x, copy.get_minimum_size().x)
	copy.pressed.connect(func(): Share.copy(code, _copied.bind(copy)))
	if Share.can_send():
		_button(line, tr("Share"), func(): Share.send(tr("Play Exile Dodo with me. Code: %s") % RoomCode.spaced(code) + "\n" + Share.PAGE,
			func(): Share.copy(code, _copied.bind(copy))), "PlainButton", 20, Vector2(124, 0)).name = "Share"
	for b: Button in line.get_children().slice(1):
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER

## The button itself says for a moment whether it worked.
func _copied(ok: bool, b: Variant) -> void:
	if not is_instance_valid(b):
		return # the page has been built again meanwhile
	b.text = tr("Copied") if ok else tr("Not possible")
	var t: Tween = b.create_tween()
	t.tween_interval(2.0)
	t.tween_callback(func(): b.text = tr("Copy"))

func can_start() -> bool:
	return lan.role == Lan.HOST and not lan.busy and (lan.people.size() > 1 or setting("lan_bots"))

## ---- settings ----
func _settings() -> Control:
	var column := _card(tr("Settings"), 1140, 14, true)
	var tabs := _box(false, 14)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(tabs)
	var group := ButtonGroup.new()
	var first: Control
	for i in TABS.size():
		var b := UiButton.make(tr(TABS[i]), "PlainButton", 23)
		b.name = "Tab%d" % i
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == tab
		b.custom_minimum_size = Vector2(200, 0)
		b.pressed.connect(_show_tab.bind(i))
		tabs.add_child(b)
		if i == tab:
			first = b
	var rows := _box(true, 14)
	rows.custom_minimum_size.y = 326
	column.add_theme_constant_override("separation", 20)
	column.add_child(rows)
	match TABS[tab]:
		"Graphics":
			_choice(rows, "graphics", "Level", [["auto", tr("Auto")], ["low", tr("Low")], ["medium", tr("Medium")], ["high", tr("High")]])
			var scales := [[0, tr("Auto")]]
			for s in [50, 60, 70, 80, 90, 100]:
				scales.append([s, "%d %%" % s])
			_choice(rows, "scale", "3D resolution", scales)
			if Device.can_fullscreen():
				_choice(rows, "window", "Display", [["window", tr("Window")], ["fullscreen", tr("Full screen")]])
			_choice(rows, "fps", "Frame limit", [[0, tr("Display rate")], [30, "30"], [60, "60"], [120, "120"], [-1, tr("Unlimited")]])
			_choice(rows, "show_fps", "Show frame rate", [[false, tr("Off")], [true, tr("On")]])
		"Sound":
			_slider(rows, "sound", "Effects volume", 0, 100, 5, func(v): return "%d %%" % v)
			_slider(rows, "music", "Music volume", 0, 100, 5, func(v): return "%d %%" % v)
		"Controls":
			if Device.touch:
				_slider(rows, "touch", "Look speed", 0.2, 3.0, 0.1, func(v): return "%.1f" % v)
			if not Device.handheld:
				_slider(rows, "mouse", "Mouse speed", 0.2, 3.0, 0.1, func(v): return "%.1f" % v)
			_slider(rows, "stick", "Stick speed", 0.2, 3.0, 0.1, func(v): return "%.1f" % v)
			_choice(rows, "invert_y", "Invert vertical look", [[false, tr("Off")], [true, tr("On")]])
			if Device.touch:
				_button(_row(rows, "Touch controls"), tr("Arrange"), open.bind("touch"), "", 21, Vector2(260, 0)).name = "Arrange"
			_button(_row(rows, "Buttons and keys"), tr("Change"), _open_buttons, "", 21, Vector2(260, 0)).name = "Change"
		"Game":
			_choice(rows, "bots", "Opponents", [[0, tr("Easy")], [1, tr("Normal")], [2, tr("Hard")]])
			_choice(rows, "language", "Language", [["auto", tr("Automatic")], ["en", "English"], ["de", "Deutsch"]])
			if _ways.any(func(l: Lan) -> bool: return l is Online) and not lan.on():
				_choice(rows, "online", "Play together over the internet", [[false, tr("Off")], [true, tr("On")]])
			var note := _label(tr("Opponent strength counts from the next match."), 18, UiTheme.MUTED)
			rows.add_child(note)
	var lic := _button(column, tr("Licenses"), open.bind("licenses"), "PlainButton", 20, Vector2(200, 0))
	lic.size_flags_horizontal = Control.SIZE_SHRINK_END
	lic.name = "Licenses"
	return first

func _show_tab(i: int) -> void:
	_click()
	if i != tab:
		tab = i
		_build()

func _row(to: Node, label: String) -> HBoxContainer:
	var row := _box(false, 14)
	row.custom_minimum_size.y = 54
	to.add_child(row)
	var l := _label(tr(label), 23)
	l.custom_minimum_size.x = 290
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	return row

func _choice(to: Node, key: String, label: String, options: Array) -> void:
	var row := _row(to, label)
	var group := ButtonGroup.new()
	var now: Variant = setting(key)
	for o in options:
		var b := UiButton.make(o[1], "PlainButton", 20)
		b.name = "%s_%s" % [key, str(o[0])]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = o[0] == now
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_choose.bind(key, o[0]))
		row.add_child(b)

func _slider(to: Node, key: String, label: String, from: float, till: float, step: float, show: Callable) -> void:
	var row := _row(to, label)
	var s := HSlider.new()
	s.name = key
	s.min_value = from
	s.max_value = till
	s.step = step
	s.value = setting(key)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var out := _label(show.call(s.value), 26, UiTheme.PAPER, true)
	out.custom_minimum_size.x = 100
	out.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	out.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(out)
	s.value_changed.connect(func(v: float):
		out.text = show.call(v)
		if DEFAULTS[key] is int:
			_save(key, roundi(v))
		else:
			_save(key, snappedf(v, step)))

func _save(key: String, v: Variant) -> void:
	Prefs.put(key, v)
	settings_changed.emit(key)

func _choose(key: String, v: Variant) -> void:
	_click()
	_save(key, v)
	if key == "pad_names":
		Bindings.version += 1
		Bindings.menu_buttons()
		_build()
	if key == "flood_way":
		_build() # the other row means something else now
	if key == "way":
		message = ""
		lan.search(false)
		_pick_way()
		open("lan")
		(_body.find_child("way_" + v, true, false) as Control).grab_focus(Bindings.device != "pad")
	if key == "lan_bots":
		_allow(_body.find_child("Start", true, false))
	if key == "language":
		apply_language()
		_build()

## ---- touch controls ----
func _touch() -> Control:
	var editor := TouchEditor.new()
	_body.add_child(editor)
	editor.changed.connect(func(): settings_changed.emit("touch_places"))
	var bar := _box(true, 8)
	bar.name = "Bar"
	_body.add_child(bar)
	var row := _box(false, 14)
	bar.add_child(row)
	var first := _button(row, tr("Back"), back, "PlainButton", 21, Vector2(130, 0))
	first.name = "Back"
	_button(row, tr("Swap sides"), func():
		TouchPlaces.swap()
		settings_changed.emit("touch_side")
		editor.queue_redraw(), "PlainButton", 21, Vector2(200, 0)).name = "Swap"
	_button(row, tr("Standard"), func():
		TouchPlaces.reset()
		settings_changed.emit("touch_places")
		editor.queue_redraw(), "PlainButton", 21, Vector2(150, 0)).name = "Reset"
	var note := _label(tr("Drag the stick and the buttons. On the bright side you can look around while holding a button."), 18)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(note)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 0)
	bar.position.y = 76
	bar.minimum_size_changed.connect(bar.reset_size) # the text needs less height as soon as its width is known
	editor.bar = bar
	return first

## ---- buttons and keys ----
func _open_buttons() -> void:
	pad_page = Bindings.device == "pad"
	open("buttons")

func _buttons() -> Control:
	_asking = ""
	var dev := "pad" if pad_page else "keys"
	var column := _card(tr("Buttons and keys"), 1200, 10, true)
	var tabs := _box(false, 14)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(tabs)
	var group := ButtonGroup.new()
	var first: Control
	for i in 2:
		var b := UiButton.make(tr(["Keyboard and mouse", "Controller"][i]), "PlainButton", 21)
		b.name = ["Keys", "Pad"][i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = pad_page == (i == 1)
		b.custom_minimum_size = Vector2(300, 0)
		b.pressed.connect(func():
			_click()
			pad_page = i == 1
			_build())
		tabs.add_child(b)
		if b.button_pressed:
			first = b
	var line := _box(false, 24)
	column.add_child(line)
	var top := _row(line, "Preset")
	var now := Bindings.preset(dev)
	var presets := ButtonGroup.new()
	for q in Bindings.PRESET_NAMES[dev] + ([["", "Own"]] if now == "" else []):
		var b := UiButton.make(tr(q[1]), "PlainButton", 20)
		b.name = "preset_" + q[0]
		b.toggle_mode = true
		b.button_group = presets
		b.button_pressed = q[0] == now
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if q[0] != "":
			b.pressed.connect(func():
				_click()
				Bindings.use_preset(dev, q[0])
				_build())
		top.add_child(b)
	if pad_page:
		var both := _box(false, 24)
		column.add_child(both)
		_choice(both, "sticks", "Sticks", [["normal", tr("Normal")], ["swapped", tr("Swapped")]])
		_choice(both, "pad_names", "Button names", [["auto", tr("Auto")], ["switch", tr("Switch")], ["xbox", tr("Xbox")], ["playstation", tr("PlayStation")]])
		for row in both.get_children():
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(row.get_child(0) as Label).custom_minimum_size.x = 0
	else:
		_choice(line, "duck", "Duck", [["hold", tr("Hold")], ["toggle", tr("Toggle")]])
	for row in line.get_children():
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not pad_page:
			(row.get_child(0) as Label).custom_minimum_size.x = 0
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 3)
	column.add_child(grid)
	var shown := Bindings.ACTIONS.filter(func(a): return not pad_page or a[0] not in Bindings.STICK_ONLY)
	var rows := ceili(shown.size() / 3.0)
	for i in rows * 3: # reads downwards
		var k := (i % 3) * rows + i / 3
		var cell := _box(false, 8)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cell)
		if k >= shown.size():
			continue
		var l := _label(tr(shown[k][1]), 18)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.add_child(l)
		var b := _button(cell, Bindings.name_of(Bindings.code(dev, shown[k][0])), _ask.bind(shown[k][0]), "PlainButton", 16, Vector2(152, 38))
		b.name = "bind_" + shown[k][0]
	var note := _label(tr("Choose an action, then press the new button. If it is taken, both change places."), 17, UiTheme.MUTED)
	note.name = "Note"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)
	return first

func _ask(action: String) -> void:
	_asking = action
	var b := _body.find_child("bind_" + action, true, false) as Button
	b.text = "..."
	(_body.find_child("Note", true, false) as Label).text = tr("Press a button") if pad_page else tr("Press a key or mouse button")

## The next button pressed on the right device is taken; Esc keeps the old one.
func _answer(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	var r := Bindings.read(ev)
	var c: int = r[0]
	if not r[1] or c == 0 or ev.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var esc := c == KEY_ESCAPE * 8
	if not esc and Bindings.of_pad(c) != pad_page:
		return
	var action := _asking
	_asking = ""
	var kept := ""
	if not esc:
		kept = Bindings.assign("pad" if pad_page else "keys", action, c)
	_click()
	_build()
	var b := _body.find_child("bind_" + action, true, false) as Button
	if b:
		b.grab_focus(not pad_page)
	if kept != "":
		for a in Bindings.ACTIONS:
			if a[0] == kept:
				(_body.find_child("Note", true, false) as Label).text = tr("This button is needed for: %s") % tr(a[1])

## ---- how to play ----
func _help() -> Control:
	var column := _card(tr("How to play"), 1160, 18, true)
	var sides := _box(false, 40)
	column.add_child(sides)
	var keys := _box(true, 9)
	keys.custom_minimum_size.x = 440
	sides.add_child(keys)
	if Device.touch:
		_fingers(keys)
	var list := []
	if not Device.touch:
		var pad := Bindings.device == "pad"
		var swapped: bool = setting("sticks") == "swapped"
		list = [[[tr("right stick" if swapped else "left stick")] if pad else ["forward", "left", "back", "right"].map(Bindings.label), "Move"],
			[[tr("left stick" if swapped else "right stick") if pad else tr("Mouse")], "Look around"]]
		for q in [["jump", "Jump"], ["run", "Run"], ["duck", "Duck"], ["fire", "Shoot or strike"], ["aim", "Aim, set off bombs"], ["", "Choose weapon"], ["reload", "Reload"], ["build", "Building mode"],
				["wall", "Sail (wall)"], ["ramp", "Gangway (ramp)"], ["deck", "Raft (floor)"], ["egg", "Egg: lay, pick up, put down"], ["pause", "Pause"]]:
			if q[0] == "":
				list.append([(["hook", "prev", "next"] if pad else Bindings.WEAPONS).map(Bindings.label), q[1]])
			elif Bindings.code(Bindings.device, q[0]) != 0:
				list.append([[Bindings.label(q[0])], q[1]])
	for k in list:
		var row := _box(false, 8)
		var caps := _box(false, 6)
		caps.custom_minimum_size.x = 212
		for c in k[0]:
			var cap := PanelContainer.new()
			var style := ChunkyBox.make(UiTheme.PAPER, Color("c6d0ea"), 7, 3, 4, 9, 0)
			cap.add_theme_stylebox_override("panel", style)
			cap.custom_minimum_size.x = 36
			var l := _label(c, 17, UiTheme.DEEP)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cap.add_child(l)
			caps.add_child(cap)
		row.add_child(caps)
		row.add_child(_label(tr(k[1]), 19))
		keys.add_child(row)
	var rules := _box(true, 6)
	rules.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sides.add_child(rules)
	for r in [["Goal", "You play against 7 computer opponents. The last one left wins."],
			["Egg", "You have one egg. Knocked out, you hatch from it as a chick. Without an egg you are extinct."],
			["Hiding", "Everyone near hears you lay. Carry the egg elsewhere, but you cannot fight or build with it."],
			["Tide", "The sea rises in stages. It costs health and takes every egg it reaches."],
			["Building", "Sail protects, gangway leads up, raft is a floor. Each costs 10 timber. What loses its hold on the ground falls down."],
			["Timber", "Strike trees, boats and barrels with the hook. You can carry 200."],
			["Bombs", "Aiming sets them off, so does touching. The egg button takes one back."],
			["Falling", "More than two storeys hurt, six are deadly. Water breaks the fall."],
			["Buoys", "Blue: armor. Green: health. Brown: timber. Others: weapons."]]:
		var block := _box(true, 0)
		block.add_child(_label(tr(r[0]), 23, Color("ffd862"), true, 6))
		var t := _label(tr(r[1]), 18)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 520
		block.add_child(t)
		rules.add_child(block)
	return column.find_child("Back", true, false)

## The touch controls with the pictures on their buttons.
func _fingers(to: Node) -> void:
	for t in (["Right thumb: move", "Left thumb: look around"] if TouchPlaces.left() else ["Left thumb: move", "Right thumb: look around"]) + ["Tap a weapon to choose it"]:
		to.add_child(_label(tr(t), 19))
	for k in [["fire", "Shoot or strike"], ["aim", "Aim, set off bombs"], ["jump", "Jump"], ["run", "Run"], ["duck", "Duck"], ["reload", "Reload"], ["wall", "Sail (wall)"], ["ramp", "Gangway (ramp)"], ["deck", "Raft (floor)"], ["egg", "Egg: lay, pick up, put down"], ["pause", "Pause"]]:
		var row := _box(false, 14)
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(44, 42)
		icon.draw.connect(func():
			var p := UiPaint.new()
			TouchPad.button(p, k[0], Vector2(22, 21), 20)
			p.flush(icon))
		row.add_child(icon)
		var l := _label(tr(k[1]), 19)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		to.add_child(row)

## ---- licenses ----
func _licenses() -> Control:
	var column := _card(tr("Licenses"), 1120, 14, true)
	var sides := _box(false, 22)
	column.add_child(sides)
	var list := _box(true, 12)
	list.set_meta("side", 0)
	sides.add_child(list)
	var group := ButtonGroup.new()
	var doc := RichTextLabel.new()
	var first: Control
	for i in LICENSES.size():
		var b := UiButton.make("%s\n%s" % [LICENSES[i][0], LICENSES[i][1]], "PlainButton", 20)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == license
		b.custom_minimum_size = Vector2(230, 0)
		b.pressed.connect(func():
			_click()
			license = i
			_read(doc))
		list.add_child(b)
		if i == license:
			first = b
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ChunkyBox.make(Color("101c3b"), Color("101c3b"), 16, 0, 0, 20, 14))
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.set_meta("side", 1)
	sides.add_child(frame)
	doc.custom_minimum_size.y = 500
	doc.focus_mode = Control.FOCUS_ALL
	doc.selection_enabled = false
	doc.threaded = true
	frame.add_child(doc)
	_read(doc)
	return first

func _read(doc: RichTextLabel) -> void:
	var path: String = LICENSES[license][2]
	doc.text = FileAccess.get_file_as_string(path) if path != "" else _engine_licenses()
	doc.scroll_to_line(0)

## Godot's own license plus those of the libraries built into it.
static func _engine_licenses() -> String:
	var out := PackedStringArray([Engine.get_license_text()])
	for c in Engine.get_copyright_info():
		out.append("\n" + c.name)
		for p in c.parts:
			for who in p.copyright:
				out.append("(c) " + who)
			out.append(p.license)
	var all := Engine.get_license_info()
	for k in all:
		out.append("\n" + k + "\n\n" + all[k])
	return "\n".join(out)
