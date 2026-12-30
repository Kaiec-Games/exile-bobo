class_name PlayerInput
extends Node
## Mouse and keyboard or fingers to Command. Looking is applied at once for the camera, everything else once per tick.

const MOVE := {KEY_W: Vector2(0, 1), KEY_S: Vector2(0, -1), KEY_A: Vector2(-1, 0), KEY_D: Vector2(1, 0)}
const BUILD := {KEY_Q: Rules.Kind.WALL, KEY_E: Rules.Kind.RAMP, KEY_F: Rules.Kind.DECK}

var active := false
var yaw := 0.0
var pitch := 0.0
var zoom := 1.0              # field of view relative to normal; slows the mouse while aiming
var building := Rules.Kind.NONE
var pad: TouchPad
var slow := 1.0              # touch only: below 1 while an opponent is near the crosshair
var _tapped := Rules.Kind.NONE # like _jump below, for building
var _locked := false         # browser: the mouse has been caught
var _weapon := -1
var _jump := false          # remembered until the next tick, so a short tap is never lost
var _reload := false
var _fire := false
var _egg := false

func use_pad(p: TouchPad) -> void:
	pad = p
	p.looked.connect(func(by: Vector2): _look(by * 0.0052 * Menus.setting("touch") * slow))
	p.build.connect(_build)
	p.weapon.connect(func(i: int): _weapon = i)
	p.reload.connect(func(): _reload = true)
	p.jump.connect(func(): _jump = true)
	p.fire.connect(func(): _fire = true)
	p.egg.connect(func(): _egg = true)

func reset(facing: float) -> void:
	yaw = facing
	pitch = 0.0
	_clear()

func _clear() -> void:
	building = Rules.Kind.NONE
	_tapped = Rules.Kind.NONE
	_weapon = -1
	_jump = false
	_reload = false
	_fire = false
	_egg = false

func set_active(on: bool) -> void:
	active = on
	_clear()
	_locked = false
	pad.show_pad(on and Device.touch)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on and not Device.touch else Input.MOUSE_MODE_VISIBLE

## Browsers free the mouse on Esc without telling the page about the key.
func mouse_lost() -> bool:
	if not Device.web or not active or Device.touch:
		return false
	var caught := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var lost := _locked and not caught
	_locked = caught
	return lost

func _look(by: Vector2) -> void:
	yaw = wrapf(yaw - by.x * zoom, -PI, PI)
	pitch = clampf(pitch - by.y * zoom * (-1.0 if Menus.setting("invert_y") else 1.0), -1.3, 1.3)

func _build(kind: int, on: bool) -> void:
	if on:
		building = kind as Rules.Kind
		_tapped = building
	elif building == kind:
		building = Rules.Kind.NONE

func _unhandled_input(ev: InputEvent) -> void:
	if not active or ev.device == InputEvent.DEVICE_ID_EMULATION: # fingers posing as a mouse
		return
	if ev is InputEventMouseMotion:
		_look(ev.screen_relative * 0.0022 * Menus.setting("mouse"))
	elif ev is InputEventMouseButton and ev.pressed:
		if Device.web and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED # refused earlier; a click is always allowed to
		match ev.button_index:
			MOUSE_BUTTON_LEFT: _fire = true
			MOUSE_BUTTON_WHEEL_UP: _weapon = -2
			MOUSE_BUTTON_WHEEL_DOWN: _weapon = -3
	elif ev is InputEventKey and not ev.echo:
		var k: Key = ev.physical_keycode
		if BUILD.has(k):
			_build(BUILD[k], ev.pressed)
		elif ev.pressed and k >= KEY_1 and k <= KEY_4:
			_weapon = k - KEY_1
		elif ev.pressed and k == KEY_R:
			_reload = true
		elif ev.pressed and k == KEY_G:
			_egg = true
		elif ev.pressed and k == KEY_SPACE:
			_jump = true

func command(me: Actor) -> Command:
	var c := Command.new()
	c.yaw = yaw
	c.pitch = pitch
	if not active:
		return c
	for k in MOVE:
		if Input.is_physical_key_pressed(k):
			c.move += MOVE[k]
	c.move = (c.move + pad.stick).limit_length(1.0)
	if _jump or Input.is_physical_key_pressed(KEY_SPACE) or pad.held("jump"):
		c.buttons |= Command.JUMP
	if _fire or pad.held("fire") or (not Device.touch and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		c.buttons |= Command.FIRE
	if pad.aiming or (not Device.touch and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		c.buttons |= Command.AIM
	if pad.running or Input.is_physical_key_pressed(KEY_SHIFT):
		c.buttons |= Command.RUN
	# not in the browser: Ctrl and W together would close the page
	if pad.ducking or Input.is_physical_key_pressed(KEY_C) or (not Device.web and Input.is_physical_key_pressed(KEY_CTRL)):
		c.buttons |= Command.DUCK
	if _reload:
		c.buttons |= Command.RELOAD
	if _egg:
		c.buttons |= Command.EGG
	c.weapon = _weapon if _weapon >= -1 else _next_weapon(me, 1 if _weapon == -3 else -1)
	c.build = building if building != Rules.Kind.NONE else _tapped
	_tapped = Rules.Kind.NONE
	_weapon = -1
	_jump = false
	_reload = false
	_fire = false
	_egg = false
	return c

func _next_weapon(me: Actor, way: int) -> int:
	for i in range(1, 4):
		var w := posmod(me.weapon + way * i, 4)
		if me.tiers[w] > 0:
			return w
	return -1
