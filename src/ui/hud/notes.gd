extends Control
## Everything written during a match: elimination feed, pickups, banner, water warning, spectator line.

const Part := preload("res://src/ui/hud/hud_part.gd")
const LINES := 5

## One line of text on a slanted plate that fades by itself.
class Plate extends Control:
	var text := ""
	var size_px := 20
	var col := UiTheme.PAPER
	var top := UiTheme.PANEL_TOP
	var bottom := UiTheme.PANEL_LOW
	var align := 0.5      # which part of the width sits at the origin
	var height := 34.0
	var icon := ""
	var age := 0.0
	var life := 0.0       # 0 = until hidden

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func say(s: String, time := 0.0) -> void:
		text = s
		life = time
		age = 0.0
		visible = true
		modulate.a = 1.0 if time == 0.0 else 0.0
		queue_redraw()

	func tick(dt: float) -> void:
		if not visible or life == 0.0:
			return
		age += dt
		modulate.a = minf(age * 8.0, 1.0) * (1.0 - smoothstep(life - 0.4, life, age))
		if age >= life:
			visible = false

	func _draw() -> void:
		var extra := height * 0.8 if icon != "" else 0.0
		var w := UiTheme.width(text, size_px) + height + extra
		var r := Rect2(-w * align, -height * 0.5, w, height)
		var p := UiPaint.new()
		p.panel(r, Color(top, 0.93), Color(bottom, 0.95), height * 0.32, 9, 3, 2.5, 0.3)
		if icon == "wave":
			UiIcons.wave(p, Vector2(r.position.x + height * 0.75, -1), height * 0.3, UiTheme.PAPER)
		elif icon == "egg":
			UiIcons.egg(p, Vector2(r.position.x + height * 0.75, -1), height * 0.34, Look.CORAL)
		p.flush(self)
		UiTheme.write(self, Vector2(r.get_center().x + extra * 0.5, -1.5), text, size_px, col, HORIZONTAL_ALIGNMENT_CENTER, 6)

var feed_at := Vector2(22, 250)  # from the top right corner
var _feed: Array[Plate] = []
var _pickups: Array[Plate] = []
var _banner := Plate.new()
var _water := Plate.new()
var _watch := Plate.new()
var _keys := Plate.new()          # which buttons choose somebody else to watch
var _net := Plate.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in LINES:
		var f := Plate.new()
		f.align = 1.0
		f.height = 30
		f.size_px = 17
		_feed.append(f)
		add_child(f)
	for i in 3:
		var m := Plate.new()
		m.height = 36
		_pickups.append(m)
		add_child(m)
	_banner.height = 58
	_banner.size_px = 32
	_banner.top = Look.CORAL
	_banner.bottom = Color("b8334f")
	_banner.icon = "wave"
	_water.height = 46
	_water.size_px = 25
	_water.top = Look.WATER
	_water.bottom = Look.WATER_DEEP
	_water.icon = "wave"
	_watch.height = 48
	_watch.size_px = 24
	_net.height = 46
	_net.size_px = 25
	_keys.height = 30
	_keys.size_px = 17
	for p in [_banner, _water, _watch, _keys, _net]:
		add_child(p)
	resized.connect(layout)

func reset() -> void:
	for p in get_children():
		p.visible = false
		p.text = ""

func layout() -> void:
	for i in LINES:
		_feed[i].position = Vector2(size.x - feed_at.x, feed_at.y + i * 37)
	for i in _pickups.size():
		_pickups[i].position = Vector2(size.x * 0.5, size.y - 200 - i * 42)
	_banner.position = Vector2(size.x * 0.5, size.y * 0.19)
	_water.position = Vector2(size.x * 0.5, size.y * 0.19 + 66)
	_net.position = Vector2(size.x * 0.5, size.y * 0.42)
	_watch.position = Vector2(size.x * 0.5, size.y - 84)
	_keys.position = Vector2(size.x * 0.5, size.y - 36)

func feed(s: String, mine: bool) -> void:
	# older lines move down; the newest is on top
	for i in range(LINES - 1, 0, -1):
		_copy(_feed[i - 1], _feed[i])
	_feed[0].top = Color("d98a2b") if mine else UiTheme.PANEL_TOP
	_feed[0].bottom = Color("a95a24") if mine else UiTheme.PANEL_LOW
	_feed[0].say(s, 6.0)

func pickup(s: String, col: Color) -> void:
	for p in _pickups:
		if p.visible and p.text == s:
			p.say(s, 2.2)
			return
	for i in range(_pickups.size() - 1, 0, -1):
		_copy(_pickups[i - 1], _pickups[i])
	_pickups[0].col = col
	_pickups[0].say(s, 2.2)

func banner(s: String, icon := "wave") -> void:
	_banner.icon = icon
	_banner.say(s, 2.8)

func water(on: bool) -> void:
	if on != _water.visible:
		if on:
			_water.say(tr("Get out of the water"))
		else:
			_water.visible = false

## Network: what everybody is waiting for, "" for nothing.
func network(s: String) -> void:
	if s != (_net.text if _net.visible else ""):
		_net.say(s)
		_net.visible = s != ""

func watching(who: String, keys: String) -> void:
	if keys != (_keys.text if _keys.visible else ""):
		_keys.say(keys)
		_keys.visible = keys != ""
	var s := tr("Watching %s") % who
	if not _watch.visible or _watch.text != s:
		_watch.say(s)

func update(dt: float) -> void:
	for p in _feed:
		p.tick(dt)
	for p in _pickups:
		p.tick(dt)
	_banner.tick(dt)

func _copy(from: Plate, to: Plate) -> void:
	to.visible = from.visible
	if not from.visible:
		return
	to.text = from.text
	to.col = from.col
	to.top = from.top
	to.bottom = from.bottom
	to.age = from.age
	to.life = from.life
	to.modulate.a = from.modulate.a
	to.queue_redraw()
