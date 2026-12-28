class_name Menu
extends Canvas
## Every screen outside a running match: start, how to play, settings, licenses, pause and result.

const CHOICES := [
	["sound", "Sound", ["On", "Off"], 0],
	["look", "Look speed", ["Slow", "Normal", "Fast"], 1],
	["bots", "Opponents", ["Easy", "Normal", "Hard"], 1]]
const LICENSES := [
	["Tidewright", "This app", "GPL 3.0", "res://licenses/gpl3.txt"],
	["Godot Engine", "Game engine", "MIT", ""],
	["Fredoka", "Font", "OFL 1.1", "res://licenses/fredoka-ofl.txt"],
	["Luckiest Guy", "Font", "Apache 2.0", "res://licenses/luckiest-guy-apache2.txt"]]

var hud: Control
var page := "home"
var _root := "home"     # where Back ends up: home, pause or end
var _zones := []        # [Rect2, Callable], rebuilt with every drawing
var _down := false
var _moved := false
var _at := Vector2.ZERO
var _age := 0.0
var _doc: RichTextLabel
var _doc_title := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_doc = RichTextLabel.new()
	_doc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_doc.add_theme_font_override("normal_font", font)
	_doc.add_theme_font_size_override("normal_font_size", 20)
	_doc.add_theme_color_override("default_color", PAPER)
	_doc.threaded = true
	_doc.visible = false
	add_child(_doc)

func open(p: String) -> void:
	if p in ["home", "pause", "end"]:
		_root = p
	page = p
	visible = true
	_age = 0.0
	_down = false
	_zones.clear()
	_doc.visible = p == "doc"

func close() -> void:
	visible = false
	_down = false
	_doc.visible = false

func back() -> void:
	match page:
		"home": get_tree().quit()
		"pause": hud.resume()
		"end": hud.show_menu()
		"doc": open("licenses")
		"licenses": open("settings")
		_: open(_root)

func handle(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		if ev.pressed:
			_down = true
			_moved = false
			_at = ev.position
		elif _down:
			_down = false
			if not _moved and not ev.is_canceled():
				_tap(_at)
	elif ev is InputEventScreenDrag or (ev is InputEventMouseMotion and _down):
		_moved = _moved or ev.position.distance_to(_at) > 14
		_scroll(-ev.relative.y)
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll(60)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll(-60)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.physical_keycode == KEY_ESCAPE and page != "home":
			back()
		elif ev.physical_keycode in [KEY_ENTER, KEY_SPACE]:
			if page == "pause":
				hud.resume()
			elif page == "home" or (page == "end" and _age > 1.0):
				hud.main.start_match()

func _scroll(by: float) -> void:
	if page == "doc":
		_doc.get_v_scroll_bar().value += by

func _tap(p: Vector2) -> void:
	# a thumb still busy with the match must not hit a button of the result screen
	if page == "end" and _age < 0.6:
		return
	for z in _zones:
		if z[0].has_point(p):
			z[1].call()
			return

func _process(dt: float) -> void:
	_age += dt
	if visible:
		size = get_viewport_rect().size
		_doc.position = Vector2(size.x / 2 - 520, 130)
		_doc.size = Vector2(1040, size.y - 170)
		queue_redraw()

## ---- drawing ----
func _draw() -> void:
	_zones.clear()
	var solid := page not in ["home", "pause", "end"]
	var top := Color(NIGHT, 0.94 if solid else 0.72)
	var low := Color(Color("123d4c"), 0.94 if solid else 0.4)
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)], [top, top, low, low])
	match page:
		"home": _home()
		"help": _help()
		"settings": _settings()
		"licenses": _licenses()
		"doc": _header(_doc_title)
		"pause": _pause()
		"end": _end()

func _button(r: Rect2, label: String, act: Callable, main_one := false) -> void:
	var held := _down and not _moved and r.has_point(_at)
	var q := r.grow(-3) if held else r
	if main_one:
		gradient(q, CORAL, ROSE)
	else:
		gradient(q, Color("2f7f86"), Color("1d5267"))
	text(q.get_center(), label, 36 if main_one else 25, Color.WHITE)
	_zones.append([r, act])

func _header(s: String) -> void:
	_button(Rect2(24 + insets().x, 28, 150, 60), tr("Back"), back)
	text(Vector2(size.x / 2, 62), s, 48, PAPER, HORIZONTAL_ALIGNMENT_CENTER, title_font)

func _home() -> void:
	var c := size.x / 2
	var h := size.y
	text(Vector2(c, h * 0.22), "TIDEWRIGHT", 112, PAPER, HORIZONTAL_ALIGNMENT_CENTER, title_font)
	text(Vector2(c, h * 0.37), tr("The sea keeps rising. Build upwards and be the last one left."), 28, PAPER)
	_button(Rect2(c - 170, h * 0.5, 340, 92), tr("Play"), hud.main.start_match, true)
	_button(Rect2(c - 250, h * 0.5 + 116, 240, 66), tr("How to play"), open.bind("help"))
	_button(Rect2(c + 10, h * 0.5 + 116, 240, 66), tr("Settings"), open.bind("settings"))
	var n: int = Prefs.value("matches", 0)
	if n > 0:
		text(Vector2(c, h * 0.85), tr("Won %d of %d matches") % [Prefs.value("wins", 0), n], 24, PAPER)
	text(Vector2(c, h * 0.94), str(ProjectSettings.get_setting("application/config/version")), 18, Color(PAPER, 0.7))

func _pause() -> void:
	var c := size.x / 2
	var h := size.y
	text(Vector2(c, h * 0.24), tr("Paused"), 80, PAPER, HORIZONTAL_ALIGNMENT_CENTER, title_font)
	_button(Rect2(c - 170, h * 0.42, 340, 92), tr("Continue"), hud.resume, true)
	_button(Rect2(c - 250, h * 0.42 + 116, 240, 66), tr("Settings"), open.bind("settings"))
	_button(Rect2(c + 10, h * 0.42 + 116, 240, 66), tr("End match"), hud.show_menu)

func _end() -> void:
	var c := size.x / 2
	var h := size.y
	var m: Node3D = hud.main
	var won: bool = m.placed == 1
	text(Vector2(c, h * 0.25), tr("You won") if won else tr("You are out"), 80, PAPER if won else CORAL, HORIZONTAL_ALIGNMENT_CENTER, title_font)
	var sub := "%s   ·   %s   ·   %d:%02d" % [tr("Place %d of 8") % m.placed, tr("%d beaten") % m.player.kills, int(m.match_time) / 60, int(m.match_time) % 60]
	text(Vector2(c, h * 0.4), sub, 30, PAPER)
	if not won and not m.running and hud.winner != "":
		text(Vector2(c, h * 0.48), tr("%s won") % hud.winner, 24, PAPER)
	_button(Rect2(c - 170, h * 0.56, 340, 92), tr("Play again"), m.start_match, true)
	_button(Rect2(c - 120, h * 0.56 + 112, 240, 66), tr("Menu"), hud.show_menu)

func _settings() -> void:
	_header(tr("Settings"))
	var x := size.x / 2 - 480
	var y := 150.0
	for row in CHOICES:
		text(Vector2(x, y + 36), tr(row[1]), 30, PAPER, HORIZONTAL_ALIGNMENT_LEFT)
		var now := Prefs.choice(row[0], row[3], row[2].size())
		for i in row[2].size():
			var r := Rect2(x + 300 + i * 226, y, 210, 72)
			if i == now:
				gradient(r, CORAL, ROSE)
			else:
				panel(r, Color(PAPER, 0.14), 22)
			text(r.get_center(), tr(row[2][i]), 26, Color.WHITE if i == now else Color(PAPER, 0.85))
			_zones.append([r, _choose.bind(row[0], i)])
		y += 104
	_button(Rect2(size.x / 2 - 120, y + 30, 240, 66), tr("Licenses"), open.bind("licenses"))

func _choose(key: String, i: int) -> void:
	Prefs.put(key, i)
	Prefs.apply_sound()

func _help() -> void:
	_header(tr("How to play"))
	var walk := tr("Left thumb walks, right thumb looks around.") if hud.touch_mode else tr("WASD walks, the mouse looks. Q sail, E gangway, F raft, 1-4 weapons, R reload.")
	var rows := [
		["Goal", tr("You play against 7 computer opponents. The last one left wins.")],
		["Tide", tr("The sea rises in stages. Being in the water costs health.")],
		["Move", walk],
		["Build", tr("Sail protects, gangway leads up, raft is a floor. Each costs 10 timber.")],
		["Timber", tr("Use the hook on kelp and wrecks.")],
		["Buoys", tr("Blue: armor. Green: health. Brown: timber. Others: weapons.")]]
	var x := size.x / 2 - 590
	var y := 172.0
	for r in rows:
		text(Vector2(x, y), tr(r[0]), 28, CORAL, HORIZONTAL_ALIGNMENT_LEFT)
		text(Vector2(x + 170, y), r[1], 25, PAPER, HORIZONTAL_ALIGNMENT_LEFT)
		y += 84

func _licenses() -> void:
	_header(tr("Licenses"))
	var y := 150.0
	for l in LICENSES:
		var r := Rect2(size.x / 2 - 420, y, 840, 84)
		panel(r, Color(PAPER, 0.24 if _down and not _moved and r.has_point(_at) else 0.14), 22)
		text(r.position + Vector2(30, 42), l[0], 28, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
		text(Vector2(r.end.x - 30, y + 42), "%s  ·  %s" % [tr(l[1]), l[2]], 24, PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
		_zones.append([r, _read.bind(l)])
		y += 102

func _read(l: Array) -> void:
	_doc_title = l[0]
	_doc.text = FileAccess.get_file_as_string(l[3]) if l[3] != "" else _engine_licenses()
	open("doc")
	_doc.scroll_to_line(0)

## Godot's own license plus those of the libraries built into it.
func _engine_licenses() -> String:
	var out := PackedStringArray([Engine.get_license_text()])
	for c in Engine.get_copyright_info():
		out.append("\n" + c.name)
		for p in c.parts:
			for who in p.copyright:
				out.append("© " + who)
			out.append(p.license)
	var all := Engine.get_license_info()
	for k in all:
		out.append("\n" + k + "\n\n" + all[k])
	return "\n".join(out)
