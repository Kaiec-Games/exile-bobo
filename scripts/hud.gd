extends Control
## All 2D: menus, status, touch controls. Drawn by hand so it scales to any phone.

var main: Node3D
var screen := "menu"
var winner := ""
var hits := []
var mark := 0.0
var flash := 0.0
var ghost_kind := ""
var _toast := ""
var _toast_t := 0.0
var _feed := []
var _btn := {}          # name -> [center, radius]
var _touch := {}        # finger -> role
var _stick_o := Vector2.ZERO
var _stick := Vector2.ZERO
var _held := {}
var _build_t := 0.0
var _end_t := 0.0
var _play_rect := Rect2()
var _touch_mode := false
var _aim_toggle := false
var _font: Font
const INK := Color("0d2230")
const PAPER := Color("f3e6cb")
const CORAL := Color("ff8b6b")
const FOAM := Color("63d2ff")
const BUILDS := ["wall", "ramp", "deck"]
const LABEL := {"wall": "SAIL", "ramp": "GANGWAY", "deck": "RAFT"}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_touch_mode = DisplayServer.is_touchscreen_available() or OS.get_cmdline_user_args().has("--touch")

func show_menu() -> void:
	screen = "menu"
	main.running = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_reset()

func show_game() -> void:
	screen = "game"
	_feed.clear()
	hits.clear()
	_reset()
	if not _touch_mode and not main.auto:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func show_end() -> void:
	screen = "end"
	_end_t = 0.0
	_reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _reset() -> void:
	_touch.clear()
	_held.clear()
	_stick = Vector2.ZERO
	ghost_kind = ""
	_aim_toggle = false

func toast(s: String) -> void:
	_toast = s
	_toast_t = 2.2

func feed(s: String) -> void:
	_feed.append([s, 6.0])
	if _feed.size() > 4:
		_feed.pop_front()

func _layout() -> void:
	size = get_viewport_rect().size
	var s := size
	var m := 34.0
	_btn = {"fire": [Vector2(s.x - m - 95, s.y - 235), 64.0], "jump": [Vector2(s.x - m - 45, s.y - 90), 48.0],
		"aim": [Vector2(s.x - m - 235, s.y - 215), 42.0], "reload": [Vector2(s.x - m - 215, s.y - 315), 36.0],
		"ramp": [Vector2(s.x - m - 160, s.y - 78), 48.0], "wall": [Vector2(s.x - m - 270, s.y - 78), 48.0], "deck": [Vector2(s.x - m - 380, s.y - 78), 48.0],
		"menu": [Vector2(s.x - m - 26, 42), 26.0]}
	for i in 4:
		_btn["w%d" % i] = [Vector2(s.x / 2 - 171 + i * 86, s.y - 46), 38.0]
	_play_rect = Rect2(s.x / 2 - 150, s.y * 0.6, 300, 82)

func _hit_button(p: Vector2) -> String:
	for k in _btn:
		if p.distance_to(_btn[k][0]) < _btn[k][1] * 1.12:
			return k
	return ""

func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		_touch_mode = true
		if ev.pressed:
			_press(ev.index, ev.position)
		else:
			_release(ev.index)
	elif ev is InputEventScreenDrag:
		_drag(ev.index, ev.position, ev.relative)
	elif screen != "game":
		if ev is InputEventMouseButton and ev.pressed:
			_press(-1, ev.position)
			_release(-1)
		elif ev is InputEventKey and ev.pressed and ev.physical_keycode in [KEY_ENTER, KEY_SPACE] and (screen == "menu" or _end_t > 1.0):
			main.start_match()
	elif not _touch_mode:
		_desktop(ev)

func _desktop(ev: InputEvent) -> void:
	var p: Fighter = main.player
	if ev is InputEventMouseMotion:
		_look(ev.relative * 0.0024)
	elif ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_held["fire"] = ev.pressed
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			_aim_toggle = ev.pressed
	elif ev is InputEventKey and not ev.echo:
		var k: int = ev.physical_keycode
		if k in [KEY_Q, KEY_E, KEY_F]:
			_build({KEY_Q: "wall", KEY_E: "ramp", KEY_F: "deck"}[k], ev.pressed)
		elif ev.pressed:
			if k >= KEY_1 and k <= KEY_4:
				p.select(k - KEY_1)
			elif k == KEY_R:
				p.reload()
			elif k == KEY_ESCAPE:
				show_menu()

func _press(i: int, pos: Vector2) -> void:
	if screen != "game":
		if _play_rect.has_point(pos) and (screen == "menu" or _end_t > 0.6):
			main.start_match()
		elif screen == "end" and _end_t > 0.6 and Rect2(_play_rect.position + Vector2(0, 96), Vector2(300, 60)).has_point(pos):
			show_menu()
		return
	var b := _hit_button(pos)
	if b != "":
		_touch[i] = b
		_held[b] = true
		match b:
			"menu": show_menu()
			"reload": main.player.reload()
			"aim": _aim_toggle = not _aim_toggle
			"wall", "ramp", "deck": _build(b, true)
			_:
				if b[0] == "w":
					main.player.select(int(b.substr(1)))
	elif pos.x < size.x * 0.42 and not _touch.values().has("stick"):
		_touch[i] = "stick"
		_stick_o = pos
		_stick = Vector2.ZERO
	else:
		_touch[i] = "look"

func _release(i: int) -> void:
	var r: String = _touch.get(i, "")
	_touch.erase(i)
	if r == "stick":
		_stick = Vector2.ZERO
	elif r in BUILDS:
		_build(r, false)
	if r != "":
		_held.erase(r)

func _drag(i: int, pos: Vector2, rel: Vector2) -> void:
	if screen != "game":
		return
	match _touch.get(i, ""):
		"stick":
			_stick = (pos - _stick_o) / 78.0
			if _stick.length() > 1.0:
				_stick_o = pos - _stick.normalized() * 78.0
				_stick = _stick.normalized()
		"look", "fire", "jump", "wall", "ramp", "deck":
			_look(rel * 0.0052 * _friction())

## Slows the view a little while the crosshair is near an opponent: gentle touch aim help.
func _friction() -> float:
	var r: Array = main.aim_ray()
	for f in main.fighters:
		if f != main.player and f.alive:
			var d: Vector3 = f.global_position + Vector3.UP - r[0]
			if d.length() < 60 and d.normalized().dot(r[1]) > 0.9965:
				return 0.5
	return 1.0

func _look(v: Vector2) -> void:
	var p: Fighter = main.player
	var z := main.cam.fov / 70.0 as float
	p.yaw = wrapf(p.yaw - v.x * z, -PI, PI)
	p.pitch = clampf(p.pitch - v.y * z, -1.3, 1.3)

func _build(kind: String, on: bool) -> void:
	if on:
		ghost_kind = kind
		_held["build"] = true
		_build_t = 0.24
		main.player.try_build(kind)
	elif ghost_kind == kind:
		ghost_kind = ""
		_held.erase("build")

func _process(dt: float) -> void:
	_layout()
	mark -= dt
	flash = move_toward(flash, 0, dt * 2.5)
	_toast_t -= dt
	_end_t += dt
	for h in hits:
		h.t -= dt
	hits = hits.filter(func(h): return h.t > 0)
	for f in _feed:
		f[1] -= dt
	_feed = _feed.filter(func(f): return f[1] > 0)
	if screen == "game" and main.player and main.player.alive and not main.auto:
		var p: Fighter = main.player
		var mv := _stick
		if not _touch_mode:
			mv = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length(1)
			if Input.is_physical_key_pressed(KEY_SPACE):
				p.want_jump = true
		p.wish = Basis(Vector3.UP, p.yaw) * Vector3(mv.x, 0, mv.y)
		if _held.get("jump", false):
			p.want_jump = true
		p.want_fire = _held.get("fire", false)
		p.aiming = _aim_toggle and p.weapon > 0
		if ghost_kind != "":
			_build_t -= dt
			if _build_t <= 0:
				_build_t = 0.2
				if p.timber >= Fighter.COST:
					p.try_build(ghost_kind)
	queue_redraw()

## ---- drawing ----
func _text(p: Vector2, s: String, fs: int, c: Color, al := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := p.x - (w / 2 if al == HORIZONTAL_ALIGNMENT_CENTER else (w if al == HORIZONTAL_ALIGNMENT_RIGHT else 0.0))
	var q := Vector2(x, p.y + fs * 0.35)
	draw_string_outline(_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(4, fs / 5), Color(INK, 0.75 * c.a))
	draw_string(_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)

func _panel(r: Rect2, c: Color, rad := 14) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(rad)
	draw_style_box(sb, r)

func _bar(r: Rect2, v: float, c: Color) -> void:
	_panel(r, Color(INK, 0.6), 7)
	if v > 0.02:
		_panel(Rect2(r.position, Vector2(maxf(14, r.size.x * v), r.size.y)), c, 7)

func _draw() -> void:
	if _btn.is_empty():
		_layout()
	match screen:
		"menu": _draw_menu()
		"game": _draw_game()
		"end":
			if main.running:
				_draw_status()
			_draw_end()

func _draw_menu() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.28))
	var c := size.x / 2
	_text(Vector2(c, size.y * 0.24), "TIDEWRIGHT", 104, PAPER)
	_text(Vector2(c, size.y * 0.375), "The island is sinking. Build higher. Keep your light on.", 28, PAPER)
	_panel(_play_rect, CORAL, 22)
	_text(_play_rect.get_center(), "DIVE IN", 38, Color.WHITE)
	var h := "Left thumb moves, right thumb looks. Hook kelp and wrecks for timber." if _touch_mode else "WASD move   Mouse aim   Q sail   E gangway   F raft   1-4 weapons   R reload"
	_text(Vector2(c, size.y * 0.83), h, 23, PAPER)
	_text(Vector2(c, size.y * 0.95), "prototype 0.1  -  offline, 7 bots", 18, Color(PAPER, 0.8))

func _draw_end() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.42))
	var c := size.x / 2
	var won: bool = main.placed == 1
	_text(Vector2(c, size.y * 0.25), "LAST LIGHT STANDING" if won else "YOUR LIGHT WENT OUT", 66, PAPER if won else CORAL)
	var sub := "Place %d of 8   -   %d put out   -   %d:%02d" % [main.placed, main.player.kills, int(main.match_time) / 60, int(main.match_time) % 60]
	_text(Vector2(c, size.y * 0.4), sub, 30, PAPER)
	if not won and not main.running and winner != "":
		_text(Vector2(c, size.y * 0.48), "%s kept their light on" % winner, 24, PAPER)
	_panel(_play_rect, CORAL, 22)
	_text(_play_rect.get_center(), "DIVE AGAIN", 34, Color.WHITE)
	_panel(Rect2(_play_rect.position + Vector2(0, 96), Vector2(300, 60)), Color(INK, 0.75), 18)
	_text(_play_rect.get_center() + Vector2(0, 126 - 41 + 0), "MENU", 24, PAPER)

func _draw_status() -> void:
	var s := size
	var tx := "TIDE RISING" if main.rising else "Tide rises in %d" % ceili(main.phase_t)
	_panel(Rect2(s.x / 2 - 135, 14, 270, 58), Color(INK, 0.55))
	_text(Vector2(s.x / 2, 34), tx, 23, CORAL if main.rising else PAPER)
	_bar(Rect2(s.x / 2 - 115, 53, 230, 9), clampf(main.phase_t / (main.RISE if main.rising else main.CALM), 0, 1), FOAM)
	_panel(Rect2(s.x - 212, 16, 110, 50), Color(INK, 0.55))
	_text(Vector2(s.x - 157, 41), "%d lit" % main.alive_count(), 25, PAPER)
	var y := 92.0
	for f in _feed:
		_text(Vector2(s.x - 34, y), f[0], 19, Color(PAPER, minf(1, f[1])), HORIZONTAL_ALIGNMENT_RIGHT)
		y += 26

func _draw_game() -> void:
	var s := size
	var p: Fighter = main.player
	if p.in_water:
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.05, 0.4, 0.5, 0.32))
	if flash > 0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0.25, 0.15, flash * 0.22))
	_draw_status()
	# health, shell, timber
	_bar(Rect2(34, 20, 250, 17), p.shell / 100, FOAM)
	_bar(Rect2(34, 43, 250, 25), p.hp / 100, Color("8fd66a") if p.hp > 35 else CORAL)
	_text(Vector2(159, 55), str(ceili(p.hp)), 19, Color.WHITE)
	_panel(Rect2(34, 77, 132, 36), Color(INK, 0.55), 10)
	_text(Vector2(100, 95), "timber %d" % p.timber, 20, PAPER if p.timber >= 10 else CORAL)
	# crosshair
	var c := s / 2
	var g := 5.0 + (0.0 if p.aiming else 5.0)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + d * g, c + d * (g + 9), Color(INK, 0.7), 5)
		draw_line(c + d * g, c + d * (g + 9), Color.WHITE, 2.5)
	if mark > 0:
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 10, c + d * 19, CORAL, 4)
	for h in hits:
		if not main.cam.is_position_behind(h.p):
			_text(main.cam.unproject_position(h.p) + Vector2(24, -50 * (0.8 - h.t) - 14), str(h.d), 30 if h.c else 24, Color("ffd45e") if h.c else Color.WHITE)
	if _toast_t > 0:
		_text(Vector2(s.x / 2, s.y * 0.23), _toast, 28, Color(PAPER, minf(1, _toast_t)))
	if p.in_water:
		_text(Vector2(s.x / 2, s.y * 0.33), "GET OUT OF THE WATER", 32, CORAL)
	# weapons
	for i in 4:
		var b: Array = _btn["w%d" % i]
		var own: bool = p.tiers[i] > 0
		_panel(Rect2(b[0] - Vector2(40, 34), Vector2(80, 68)), Color(PAPER, 0.92) if p.weapon == i else Color(INK, 0.55 if own else 0.25))
		if own:
			var on := p.weapon == i
			draw_rect(Rect2(b[0] + Vector2(-28, 24), Vector2(56, 5)), main.TIER_COL[p.tiers[i]] if i > 0 else Color("9a6f4a"))
			var nm: String = ["Hook", "Rattler", "Horn", "Glass"][i]
			var fs := 17
			var w := _font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(_font, b[0] + Vector2(-w / 2, -8), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK if on else PAPER)
			var am := "timber" if i == 0 else ("..." if on and p.reloading > 0 else str(p.ammo[i]))
			w = _font.get_string_size(am, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			draw_string(_font, b[0] + Vector2(-w / 2, 15), am, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, INK if on else PAPER)
	if _touch_mode:
		_draw_touch()

func _draw_touch() -> void:
	var o := _stick_o if _touch.values().has("stick") else Vector2(165, size.y - 165)
	draw_circle(o, 78, Color(INK, 0.28))
	draw_arc(o, 78, 0, TAU, 48, Color(PAPER, 0.5), 3, true)
	draw_circle(o + _stick * 78, 34, Color(PAPER, 0.7))
	for k in ["fire", "jump", "aim", "reload", "wall", "ramp", "deck", "menu"]:
		var b: Array = _btn[k]
		var on: bool = _held.get(k, false) or (k == "aim" and _aim_toggle)
		var col := CORAL if k == "fire" else (Color("2f7f86") if k in BUILDS else INK)
		draw_circle(b[0], b[1], Color(col.lightened(0.25) if on else col, 0.75 if on else 0.5))
		draw_arc(b[0], b[1], 0, TAU, 48, Color(PAPER, 0.75), 3, true)
		_icon(k, b[0], b[1])

func _icon(k: String, c: Vector2, r: float) -> void:
	var w := Color.WHITE
	match k:
		"fire":
			draw_circle(c, r * 0.16, w)
			draw_arc(c, r * 0.42, 0, TAU, 32, w, 5, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(c + d * r * 0.3, c + d * r * 0.62, w, 5)
		"jump": draw_polyline([c + Vector2(-15, 8), c + Vector2(0, -10), c + Vector2(15, 8)], w, 6, true)
		"aim":
			draw_arc(c, r * 0.45, 0, TAU, 32, w, 4, true)
			draw_circle(c, 3, w)
		"reload":
			draw_arc(c, r * 0.42, 0.4, TAU - 0.5, 28, w, 4, true)
			draw_colored_polygon([c + Vector2(r * 0.62, -r * 0.22), c + Vector2(r * 0.2, -r * 0.2), c + Vector2(r * 0.45, r * 0.12)], w)
		"menu":
			for y in [-7, 0, 7]:
				draw_line(c + Vector2(-10, y), c + Vector2(10, y), w, 3)
		"wall": draw_rect(Rect2(c - Vector2(17, 21), Vector2(34, 28)), w, false, 4)
		"ramp": draw_polyline([c + Vector2(-19, 6), c + Vector2(19, -20), c + Vector2(19, 6), c + Vector2(-19, 6)], w, 4, true)
		"deck": draw_polyline([c + Vector2(-21, -4), c + Vector2(0, -16), c + Vector2(21, -4), c + Vector2(0, 8), c + Vector2(-21, -4)], w, 4, true)
	if k in BUILDS:
		_text(c + Vector2(0, r * 0.58), LABEL[k], 12, w)
