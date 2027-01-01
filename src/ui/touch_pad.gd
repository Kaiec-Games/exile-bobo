class_name TouchPad
extends Control
## Controls for fingers, made of ordinary parts that know nothing of each other: the joystick of the engine at the left,
## an area for looking at the right, and buttons. Every part follows one finger, from touching it to letting go.
## Only collects what the fingers do; PlayerInput turns it into a Command.

signal looked(by: Vector2)         # interface units
signal build(kind: int, on: bool)
signal weapon(slot: int)
signal reload
signal jump
signal fire
signal egg
signal trigger
signal pause
signal other(way: int)

const BUILDS := {"wall": Rules.Kind.WALL, "ramp": Rules.Kind.RAMP, "deck": Rules.Kind.DECK}
## name -> [distance from the bottom right corner, radius]; pause counts from the top right, egg from the
## bottom left: far from everything that is pressed in a fight
const BUTTONS := {
	"fire": [Vector2(129, 235), 64.0], "jump": [Vector2(79, 90), 48.0], "aim": [Vector2(265, 218), 42.0], "reload": [Vector2(236, 322), 34.0],
	"ramp": [Vector2(194, 78), 48.0], "wall": [Vector2(304, 78), 48.0], "deck": [Vector2(414, 78), 48.0], "egg": [Vector2(74, 372), 40.0],
	"duck": [Vector2(362, 192), 36.0], "run": [Vector2(448, 246), 36.0], "pause": [Vector2(232, 44), 26.0]}
const WATCH := {"prev": -1, "next": 1} # beside the name of the one who is watched
const LOOKS := ["fire", "aim", "jump"] # the thumb may look on while it holds these
const STICK_SIZE := 180.0
const STICK_PLACE := Vector2(165, 165) # resting place, from the bottom left corner
const STICK_AREA := Vector2(0.4, 0.62) # share of the screen in which the thumb may land
const ACTIONS := ["touch_left", "touch_right", "touch_forward", "touch_back"]

## A part of the screen that belongs to the first finger that lands on it.
class Part extends Control:
	signal pressed(at: Vector2)
	signal dragged(by: Vector2)
	signal released
	var finger := -1
	var reach := Callable()        # position -> does it count; without it the whole rectangle
	var _at := Vector2.ZERO
	func _has_point(at: Vector2) -> bool:
		return reach.call(at) if reach.is_valid() else Rect2(Vector2.ZERO, size).has_point(at)
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch:
			if ev.pressed and finger < 0:
				finger = ev.index
				_at = ev.position
				pressed.emit(ev.position)
			elif not ev.pressed and ev.index == finger:
				let_go()
		elif ev is InputEventScreenDrag and ev.index == finger:
			# not ev.relative: in browsers it mixes up two fingers
			var by: Vector2 = ev.position - _at
			_at = ev.position
			dragged.emit(by)
	func let_go() -> void:
		if finger >= 0:
			finger = -1
			released.emit()

var watching := false:             # only choosing whom to watch
	set(on):
		watching = on
		_show_parts()
var stick: Vector2:                # x right, y forward
	get:
		return Vector2(Input.get_action_strength("touch_right") - Input.get_action_strength("touch_left"), Input.get_action_strength("touch_forward") - Input.get_action_strength("touch_back"))
var aiming := false                # these three stay on until tapped again
var ducking := false
var running := false
var bombs := false:                # in hand: the button for aiming is the trigger then
	set(on):
		if on != bombs:
			bombs = on
			aiming = false
			_redraw()
var takes := false:                # a bomb is in reach: the egg button takes it
	set(on):
		if on != takes:
			takes = on
			_redraw()
var slot_at := Callable()          # position -> weapon slot or -1, from the HUD
var _inset := Vector2.ZERO
var _joystick := VirtualJoystick.new()
var _view := Part.new()
var _slots := Part.new()
var _buttons := {}                 # name -> Part

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	for a in ACTIONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	add_child(_view)
	_view.dragged.connect(looked.emit)
	_add_joystick()
	add_child(_slots)
	_slots.reach = func(at: Vector2) -> bool: return slot_at.is_valid() and slot_at.call(at) >= 0
	_slots.pressed.connect(func(at: Vector2): weapon.emit(slot_at.call(at)))
	for b: String in BUTTONS.keys() + WATCH.keys():
		_add_button(b)
	resized.connect(arrange.bind(Vector2.ZERO))
	_show_parts()

func _add_joystick() -> void:
	_joystick.joystick_mode = VirtualJoystick.JOYSTICK_DYNAMIC
	_joystick.joystick_size = STICK_SIZE
	_joystick.tip_size = 76.0
	_joystick.deadzone_ratio = 0.12
	_joystick.action_left = ACTIONS[0]
	_joystick.action_right = ACTIONS[1]
	_joystick.action_up = ACTIONS[2]
	_joystick.action_down = ACTIONS[3]
	for state in ["normal", "pressed"]:
		_joystick.add_theme_stylebox_override(state + "_joystick", _disc(STICK_SIZE, Color(Look.INK, 0.32), Color(UiTheme.PAPER, 0.5)))
		_joystick.add_theme_stylebox_override(state + "_tip", _disc(76.0, Color("dfe6f6", 0.85), Color(UiTheme.PAPER, 0.9)))
	add_child(_joystick)

static func _disc(across: float, col: Color, rim: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = rim
	s.set_border_width_all(3)
	s.set_corner_radius_all(int(across * 0.5))
	s.corner_detail = 16
	return s

func _add_button(b: String) -> void:
	var p := Part.new()
	_buttons[b] = p
	add_child(p)
	var r := _radius(b)
	p.size = _room(b)
	p.reach = func(at: Vector2) -> bool: return at.distance_to(p.size * 0.5) < r * 1.15
	p.draw.connect(_draw_button.bind(b, p))
	p.pressed.connect(func(_at: Vector2): _press(b))
	p.released.connect(_release.bind(b))
	if b in LOOKS:
		p.dragged.connect(looked.emit)

func _radius(b: String) -> float:
	return 42.0 if WATCH.has(b) else BUTTONS[b][1]

func _room(b: String) -> Vector2:
	return Vector2.ONE * _radius(b) * 2.4 # a little larger than the picture

func _show_parts() -> void:
	for p: Control in [_view, _joystick, _slots]:
		p.visible = not watching
	for b: String in _buttons:
		_buttons[b].visible = b == "pause" or WATCH.has(b) == watching

func arrange(inset: Vector2) -> void:
	_inset = inset if inset != Vector2.ZERO else Device.insets(get_viewport()) if is_inside_tree() else Vector2.ZERO
	var left := Vector2(size.x * STICK_AREA.x, size.y * STICK_AREA.y)
	_joystick.position = Vector2(0, size.y - left.y)
	_joystick.size = left
	if left.x > 0 and left.y > 0:
		_joystick.initial_offset_ratio = Vector2(STICK_PLACE.x + _inset.x, left.y - STICK_PLACE.y) / left
	_view.position = Vector2(left.x, 0)
	_view.size = Vector2(size.x - left.x, size.y)
	_slots.size = size
	for b: String in _buttons:
		_buttons[b].size = _room(b) # again: a window without height or width takes it away
		_buttons[b].position = centre(b) - _room(b) * 0.5
	_redraw()

func show_pad(on: bool) -> void:
	visible = on
	release_all()

## As if every finger had been lifted.
func release_all() -> void:
	for p: Part in [_view, _slots] + _buttons.values():
		p.let_go()
	_joystick.joystick_size = STICK_SIZE + 1.0 # it has no call for this, but starts again when its size changes
	_joystick.joystick_size = STICK_SIZE
	aiming = false
	ducking = false
	running = false
	_redraw()

func _notification(what: int) -> void:
	# another app or window: the end of a touch may never be reported
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_node_ready():
		release_all()

func held(b: String) -> bool:
	return _buttons[b].finger >= 0

func centre(b: String) -> Vector2:
	if WATCH.has(b):
		return Vector2(size.x * 0.5 + WATCH[b] * 250.0, size.y - 84)
	var d: Vector2 = BUTTONS[b][0]
	if b == "egg":
		return Vector2(_inset.x + d.x, size.y - d.y)
	return Vector2(size.x - _inset.y - d.x, d.y if b == "pause" else size.y - d.y)

func _press(b: String) -> void:
	match b:
		"pause": pause.emit()
		"prev", "next": other.emit(WATCH[b])
		"aim":
			if bombs: trigger.emit()
			else: aiming = not aiming
		"duck": ducking = not ducking
		"run": running = not running
		"reload": reload.emit()
		"jump": jump.emit()
		"fire": fire.emit()
		"egg": egg.emit()
		_: build.emit(BUILDS[b], true)
	_buttons[b].queue_redraw()

func _release(b: String) -> void:
	if BUILDS.has(b):
		build.emit(BUILDS[b], false)
	_buttons[b].queue_redraw()

func _redraw() -> void:
	for b: String in _buttons:
		_buttons[b].queue_redraw()

## ---- drawing ----
func _draw_button(b: String, part: Part) -> void:
	var p := UiPaint.new()
	var on: bool = held(b) or (b == "aim" and aiming) or (b == "duck" and ducking) or (b == "run" and running)
	button(p, "trigger" if b == "aim" and bombs else ("bomb" if b == "egg" and takes else b), part.size * 0.5, _radius(b), on)
	p.flush(part)

static func button(p: UiPaint, b: String, at: Vector2, r: float, on := false) -> void:
	var col := Look.CORAL if b == "fire" else (UiTheme.BUTTON_LOW if BUILDS.has(b) else UiTheme.PANEL_LOW)
	if on:
		col = UiTheme.PICK_LOW
	var a := 0.9 if on else 0.62
	p.disc(at, r, Color(col.lightened(0.15), a), Color(col, a), 32)
	p.arc(at, r, 3.0, 0, TAU, Color(UiTheme.PAPER, 0.8))
	if BUILDS.has(b):
		UiIcons.piece(p, BUILDS[b], at, r * 0.52)
	else:
		UiIcons.action(p, b, at, r)
