class_name TouchPad
extends Control
## Controls for fingers: a stick wherever the left thumb lands, looking with the right one, round buttons.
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

const Part := preload("res://src/ui/hud/hud_part.gd")
const REACH := 78.0
const BUILDS := {"wall": Rules.Kind.WALL, "ramp": Rules.Kind.RAMP, "deck": Rules.Kind.DECK}
## name -> [distance from the bottom right corner, radius]; pause counts from the top right, egg from the
## bottom left: far from everything that is pressed in a fight
const BUTTONS := {
	"fire": [Vector2(129, 235), 64.0], "jump": [Vector2(79, 90), 48.0], "aim": [Vector2(265, 218), 42.0], "reload": [Vector2(236, 322), 34.0],
	"ramp": [Vector2(194, 78), 48.0], "wall": [Vector2(304, 78), 48.0], "deck": [Vector2(414, 78), 48.0], "egg": [Vector2(74, 372), 40.0],
	"duck": [Vector2(362, 192), 36.0], "run": [Vector2(448, 246), 36.0], "pause": [Vector2(232, 44), 26.0]}

const WATCH := {"prev": -1, "next": 1} # beside the name of the one who is watched

var watching := false:             # only choosing whom to watch
	set(on):
		watching = on
		_base.visible = not on
		_knob.visible = not on
		_buttons.queue_redraw()
var stick := Vector2.ZERO          # x right, y forward
var aiming := false                # these three stay on until tapped again
var ducking := false
var bombs := false:                # in hand: the button for aiming is the trigger then
	set(on):
		if on != bombs:
			bombs = on
			aiming = false
			_buttons.queue_redraw()
var running := false
var takes := false:                # a bomb is in reach: the egg button takes it
	set(on):
		if on != takes:
			takes = on
			_buttons.queue_redraw()
var slot_at := Callable()          # position -> weapon slot or -1, from the HUD
var _roles := {}                   # finger -> button name, "stick", "spare" or "look"
var _last := {}                    # finger -> where it was
var _origin := Vector2.ZERO
var _walked := 0                   # when the finger on the stick last moved, in ms
var _inset := Vector2.ZERO
var _buttons := Part.new()
var _base := Part.new()
var _knob := Part.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	for p in [_buttons, _base, _knob]:
		add_child(p)
	_buttons.draw.connect(_draw_buttons)
	_base.draw.connect(_draw_base)
	_knob.draw.connect(_draw_knob)
	resized.connect(arrange.bind(Vector2.ZERO))

func arrange(inset: Vector2) -> void:
	_inset = inset if inset != Vector2.ZERO else Device.insets(get_viewport()) if is_inside_tree() else Vector2.ZERO
	_buttons.queue_redraw()
	if not held("stick"):
		_rest()

func show_pad(on: bool) -> void:
	visible = on
	release_all()

func release_all() -> void:
	for r in _roles.values():
		if BUILDS.has(r):
			build.emit(BUILDS[r], false)
	_roles.clear()
	aiming = false
	ducking = false
	running = false
	_rest()
	_buttons.queue_redraw()

func held(role: String) -> bool:
	return _roles.values().has(role)

func centre(b: String) -> Vector2:
	if WATCH.has(b):
		return Vector2(size.x * 0.5 + WATCH[b] * 250.0, size.y - 84)
	var d: Vector2 = BUTTONS[b][0]
	if b == "egg":
		return Vector2(_inset.x + d.x, size.y - d.y)
	return Vector2(size.x - _inset.y - d.x, d.y if b == "pause" else size.y - d.y)

func _input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed and not ev.canceled:
			_last[ev.index] = ev.position
			_press(ev.index, ev.position)
		else:
			_last.erase(ev.index)
			_release(ev.index)
	elif ev is InputEventScreenDrag:
		# not ev.relative: in browsers it mixes up two fingers, and the camera jumps from one to the other
		var by: Vector2 = ev.position - _last.get(ev.index, ev.position)
		_last[ev.index] = ev.position
		_drag(ev.index, ev.position, by)

func _press(finger: int, at: Vector2) -> void:
	_release(finger)
	if watching:
		for w in WATCH:
			if at.distance_to(centre(w)) < 58.0:
				other.emit(WATCH[w])
				return
		if at.distance_to(centre("pause")) < 40.0:
			pause.emit()
		return
	var b := _button_at(at)
	var slot: int = slot_at.call(at) if slot_at.is_valid() else -1
	if b != "":
		_roles[finger] = b
		match b:
			"pause":
				_roles.erase(finger)
				pause.emit()
				return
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
		_buttons.queue_redraw()
	elif slot >= 0:
		weapon.emit(slot)
	elif at.x < size.x * 0.42:
		# a flat thumb can count as two fingers: the second one waits, it must never move the camera
		if held("stick"):
			_roles[finger] = "spare"
			return
		_roles[finger] = "stick"
		_walked = Time.get_ticks_msec()
		_origin = at
		_place()
	else:
		_roles[finger] = "look"

func _release(finger: int) -> void:
	var r: String = _roles.get(finger, "")
	if r == "":
		return
	_roles.erase(finger)
	if r == "stick":
		var spare: Variant = _roles.find_key("spare")
		if spare == null:
			_rest()
		else:
			_take_over(spare, _last[spare])
	elif BUILDS.has(r):
		build.emit(BUILDS[r], false)
	_buttons.queue_redraw()

## Another finger has the stick now, which stays where it is.
func _take_over(finger: int, at: Vector2) -> void:
	_roles[finger] = "stick"
	_walked = Time.get_ticks_msec()
	_origin = at - Vector2(stick.x, -stick.y) * REACH
	_place()

func _drag(finger: int, at: Vector2, by: Vector2) -> void:
	match _roles.get(finger, ""):
		"", "egg": pass # the egg button is under the thumb that walks
		"spare":
			# the one on the stick is silent while this one moves: its lifting was never reported
			if by != Vector2.ZERO and Time.get_ticks_msec() - _walked > 250:
				_roles.erase(_roles.find_key("stick"))
				_take_over(finger, at - by)
				_drag(finger, at, by)
		"stick":
			if by != Vector2.ZERO:
				_walked = Time.get_ticks_msec()
			var v := (at - _origin) / REACH
			if v.length() > 1.0: # the stick follows a thumb that wanders off
				v = v.normalized()
				_origin = at - v * REACH
			stick = Vector2(v.x, -v.y)
			_place()
		_: looked.emit(by) # a finger on a button can look as well

func _button_at(at: Vector2) -> String:
	var best := ""
	var near := 1.15
	for b in BUTTONS:
		var d := at.distance_to(centre(b)) / float(BUTTONS[b][1])
		if d < near:
			near = d
			best = b
	return best

func _rest() -> void:
	stick = Vector2.ZERO
	_origin = Vector2(165 + _inset.x, size.y - 165)
	_place()

func _place() -> void:
	_base.position = _origin
	_knob.position = _origin + Vector2(stick.x, -stick.y) * REACH

## ---- drawing ----
func _draw_base() -> void:
	var p := UiPaint.new()
	p.disc(Vector2.ZERO, REACH, Color(Look.INK, 0.3), Color(Look.INK, 0.3), 40)
	p.arc(Vector2.ZERO, REACH, 3.0, 0, TAU, Color(UiTheme.PAPER, 0.5))
	p.flush(_base)

func _draw_knob() -> void:
	var p := UiPaint.new()
	p.disc(Vector2.ZERO, 34, Color(UiTheme.PAPER, 0.8), Color("c6d0ea", 0.8), 28)
	p.flush(_knob)

func _draw_buttons() -> void:
	var p := UiPaint.new()
	for b in (["prev", "next", "pause"] if watching else []):
		button(p, b, centre(b), 26.0 if b == "pause" else 42.0)
	for b in (BUTTONS if not watching else {}):
		button(p, "trigger" if b == "aim" and bombs else ("bomb" if b == "egg" and takes else b), centre(b), BUTTONS[b][1], held(b) or (b == "aim" and aiming) or (b == "duck" and ducking) or (b == "run" and running))
	p.flush(_buttons)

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
