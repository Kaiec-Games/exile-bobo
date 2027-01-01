class_name PlayerInput
extends Node
## Keyboard and mouse, controller or fingers to Command; Bindings knows which button does what. Looking is applied at once for the camera, everything else once per tick.

signal pause
signal skip
signal other(way: int)       # only watching: the next one or the one before

const KINDS := {"wall": Rules.Kind.WALL, "ramp": Rules.Kind.RAMP, "deck": Rules.Kind.DECK}
const DEAD := 0.16           # of a stick
const TURN := Vector2(3.4, 2.3) # radians per second with a stick pushed all the way

const SWIPE := 0.06          # seconds of finger movement that count as one swipe

var active := false
var watching := false        # out of the match: nothing is steered any more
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
var _trigger := false       # sets off bombs; a tap counts, unlike for aiming
var build_mode := false      # shared buttons build instead of shooting
var _piece := Rules.Kind.WALL # what was built last
var _ducked := false         # controller, or by choice: stays down until pressed again
var _runs := false           # controller: until the stick is let go
var _way := 0.0             # how far the finger went within the last moment
var _swiped := 0            # when it last moved
var _pulled := {}            # triggers that are down

func use_pad(p: TouchPad) -> void:
	pad = p
	p.looked.connect(_swipe)
	p.build.connect(_build)
	p.weapon.connect(func(i: int): _weapon = i)
	p.reload.connect(func(): _reload = true)
	p.jump.connect(func(): _jump = true)
	p.fire.connect(func(): _fire = true)
	p.egg.connect(func(): _egg = true)
	p.trigger.connect(func(): _trigger = true)
	p.other.connect(func(way: int): other.emit(way))

func reset(facing: float) -> void:
	yaw = facing
	pitch = 0.0
	watching = false
	pad.watching = false
	_clear()

func watch() -> void:
	set_active(false)
	watching = true
	pad.watching = true

func _clear() -> void:
	building = Rules.Kind.NONE
	_tapped = Rules.Kind.NONE
	_weapon = -1
	_jump = false
	_reload = false
	_fire = false
	_egg = false
	_trigger = false
	build_mode = false
	_ducked = false
	_runs = false

func set_active(on: bool) -> void:
	active = on
	_clear()
	_locked = false
	pad.show_pad(on and Device.touch)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on and not Device.touch else (Input.MOUSE_MODE_HIDDEN if Bindings.device == "pad" else Input.MOUSE_MODE_VISIBLE)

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

## The further a finger goes in a moment, the more every bit of it turns: small movements aim, a wide swipe turns round.
## Thumbs are quick while walking, too, so a usual swipe must not turn much further than expected.
func _swipe(by: Vector2) -> void:
	var now := Time.get_ticks_usec()
	_way = _way * exp(-(now - _swiped) / 1e6 / SWIPE) + by.length()
	_swiped = now
	var fast := smoothstep(500.0, 2600.0, _way / SWIPE)
	_look(by * 0.0056 * Menus.setting("touch") * lerpf(slow, 1.9, fast))

func _build(kind: int, on: bool) -> void:
	if on:
		building = kind as Rules.Kind
		_tapped = building
	elif building == kind:
		building = Rules.Kind.NONE

## The piece whose place is shown: the one being built, or in building mode the last one.
func preview() -> Rules.Kind:
	return building if building != Rules.Kind.NONE or not build_mode else _piece

func _unhandled_input(ev: InputEvent) -> void:
	if not active or ev.device == InputEvent.DEVICE_ID_EMULATION: # fingers posing as a mouse
		return
	if ev is InputEventMouseMotion:
		_look(ev.screen_relative * 0.0022 * Menus.setting("mouse"))
		return
	if ev is InputEventMouseButton and ev.pressed and Device.web and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED # refused earlier; a click is always allowed to
	var r := Bindings.read(ev)
	var c: int = r[0]
	if c == 0:
		return
	if c % 8 == Bindings.TRIGGER: # reports every small movement
		if _pulled.get(c, false) == r[1]:
			return
		_pulled[c] = r[1]
	var dev := "pad" if Bindings.of_pad(c) else "keys"
	if watching:
		if r[1]:
			_choose_other(c, dev, ev)
		return
	for a in Bindings.table(dev):
		if Bindings.code(dev, a) == c and (not r[1] or _means(dev, a, c)):
			_act(a, r[1], dev)
			if a == "build": # the next action in the list must not see the new mode
				return

func _choose_other(c: int, dev: String, ev: InputEvent) -> void:
	if ev.is_echo():
		return
	if c == Bindings.code(dev, "pause"):
		pause.emit()
	elif ev.is_action("ui_left") or c in [Bindings.code(dev, "aim"), Bindings.code(dev, "prev"), Bindings.code(dev, "left")]:
		other.emit(-1)
	elif ev.is_action("ui_right") or c in [Bindings.code(dev, "fire"), Bindings.code(dev, "next"), Bindings.code(dev, "right"), Bindings.code(dev, "jump")]:
		other.emit(1)

## In building mode a shared button builds, otherwise it does the other thing.
func _means(dev: String, a: String, c: int) -> bool:
	var builds := false
	var other := false
	for b in Bindings.table(dev):
		if Bindings.code(dev, b) == c:
			builds = builds or KINDS.has(b)
			other = other or not KINDS.has(b)
	if not (builds and other):
		return true
	return KINDS.has(a) == build_mode

func _act(a: String, on: bool, dev: String) -> void:
	if KINDS.has(a):
		if on:
			_piece = KINDS[a]
		_build(KINDS[a], on)
		return
	if a == "fire" and build_mode and on:
		_build(_piece, true)
		return
	if not on:
		if a == "fire" and build_mode:
			_build(building, false)
		return
	match a:
		"fire": _fire = true
		"aim": _trigger = true
		"jump":
			_jump = true
			_ducked = false
		"reload": _reload = true
		"egg": _egg = true
		"prev": _choose(-2)
		"next": _choose(-3)
		"hook", "rattler", "horn", "glass", "bomb": _choose(Bindings.WEAPONS.find(a))
		"build":
			build_mode = not build_mode
			building = Rules.Kind.NONE
		"duck":
			if dev == "pad" or Menus.setting("duck") == "toggle":
				_ducked = not _ducked
		"run":
			if dev == "pad":
				_runs = true
				_ducked = false
		"pause": pause.emit()
		"skip": skip.emit()

func _choose(w: int) -> void:
	_weapon = w
	build_mode = false

func _held(a: String) -> bool:
	for dev in ["keys", "pad"]:
		var c := Bindings.code(dev, a)
		if c != 0 and Bindings.down(c) and _means(dev, a, c):
			return true
	return false

## A stick without its dead zone, x right and y up.
func _stick(move: bool) -> Vector2:
	var left: bool = move == (Menus.setting("sticks") == "normal")
	var v := Vector2(Input.get_joy_axis(Bindings.pad_id, JOY_AXIS_LEFT_X if left else JOY_AXIS_RIGHT_X), -Input.get_joy_axis(Bindings.pad_id, JOY_AXIS_LEFT_Y if left else JOY_AXIS_RIGHT_Y))
	var n := v.length()
	return Vector2.ZERO if n < DEAD else v / n * minf((n - DEAD) / (0.95 - DEAD), 1.0)

func _process(dt: float) -> void:
	if not active:
		return
	var v := _stick(false)
	if v != Vector2.ZERO:
		# gentle near the middle for aiming, fast at the rim for turning round
		v *= pow(v.length(), 0.8) * Menus.setting("stick") * slow * dt
		_look(Vector2(v.x * TURN.x, -v.y * TURN.y))

func command(me: Actor) -> Command:
	var c := Command.new()
	c.yaw = yaw
	c.pitch = pitch
	if not active or watching:
		return c
	c.move = Vector2(float(_held("right")) - float(_held("left")), float(_held("forward")) - float(_held("back")))
	var stick := _stick(true)
	c.move = (c.move + pad.stick + stick).limit_length(1.0)
	if stick.y < 0.3:
		_runs = false
	if _jump or _held("jump") or pad.held("jump"):
		c.buttons |= Command.JUMP
	if _fire or pad.held("fire") or (_held("fire") and not build_mode):
		c.buttons |= Command.FIRE
	pad.bombs = me.weapon == Rules.Weapon.BOMB
	pad.takes = Device.touch and me.bomb_near() != null
	if pad.aiming or (_held("aim") and not build_mode) or (_trigger and pad.bombs):
		c.buttons |= Command.AIM
	if pad.running or _runs or _held("run"):
		c.buttons |= Command.RUN
	var holds: bool = Menus.setting("duck") == "hold" and Bindings.device == "keys" and _held("duck")
	if pad.ducking or _ducked or holds:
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
	_trigger = false
	return c

func _next_weapon(me: Actor, way: int) -> int:
	var all := Rules.WEAPONS.size()
	for i in range(1, all):
		var w := posmod(me.weapon + way * i, all)
		if me.tiers[w] > 0:
			return w
	return -1
