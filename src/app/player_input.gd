class_name PlayerInput
extends Node
## Mouse and keyboard to Command. Looking is applied at once for the camera, everything else once per tick.

const MOVE := {KEY_W: Vector2(0, 1), KEY_S: Vector2(0, -1), KEY_A: Vector2(-1, 0), KEY_D: Vector2(1, 0)}
const BUILD := {KEY_Q: Rules.Kind.WALL, KEY_E: Rules.Kind.RAMP, KEY_F: Rules.Kind.DECK}

var active := false
var yaw := 0.0
var pitch := 0.0
var zoom := 1.0              # field of view relative to normal; slows the mouse while aiming
var building := Rules.Kind.NONE
var _weapon := -1
var _jump := false          # remembered until the next tick, so a short tap is never lost
var _reload := false
var _fire := false

func reset(facing: float) -> void:
	yaw = facing
	pitch = 0.0
	_clear()

func _clear() -> void:
	building = Rules.Kind.NONE
	_weapon = -1
	_jump = false
	_reload = false
	_fire = false

func set_active(on: bool) -> void:
	active = on
	_clear()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func _unhandled_input(ev: InputEvent) -> void:
	if not active:
		return
	if ev is InputEventMouseMotion:
		var k: float = 0.0022 * Prefs.value("mouse", 1.0) * zoom
		yaw = wrapf(yaw - ev.screen_relative.x * k, -PI, PI)
		pitch = clampf(pitch - ev.screen_relative.y * k * (-1.0 if Prefs.value("invert_y", false) else 1.0), -1.3, 1.3)
	elif ev is InputEventMouseButton and ev.pressed:
		match ev.button_index:
			MOUSE_BUTTON_LEFT: _fire = true
			MOUSE_BUTTON_WHEEL_UP: _weapon = -2
			MOUSE_BUTTON_WHEEL_DOWN: _weapon = -3
	elif ev is InputEventKey and not ev.echo:
		var k: Key = ev.physical_keycode
		if BUILD.has(k):
			if ev.pressed:
				building = BUILD[k]
			elif building == BUILD[k]:
				building = Rules.Kind.NONE
		elif ev.pressed and k >= KEY_1 and k <= KEY_4:
			_weapon = k - KEY_1
		elif ev.pressed and k == KEY_R:
			_reload = true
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
	c.move = c.move.limit_length(1.0)
	if _jump or Input.is_physical_key_pressed(KEY_SPACE):
		c.buttons |= Command.JUMP
	if _fire or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		c.buttons |= Command.FIRE
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		c.buttons |= Command.AIM
	if _reload:
		c.buttons |= Command.RELOAD
	c.weapon = _weapon if _weapon >= -1 else _next_weapon(me, 1 if _weapon == -3 else -1)
	c.build = building
	_weapon = -1
	_jump = false
	_reload = false
	_fire = false
	return c

func _next_weapon(me: Actor, way: int) -> int:
	for i in range(1, 4):
		var w := posmod(me.weapon + way * i, 4)
		if me.tiers[w] > 0:
			return w
	return -1
