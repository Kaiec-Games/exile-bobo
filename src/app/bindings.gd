class_name Bindings
## Which key, mouse button or controller button does what. Presets, own changes, and the names shown on screen.
##
## A code is one number: value * 8 + kind. 0 means not assigned. Controller buttons are meant by their place,
## so one preset fits every make; only the names differ.

enum { KEY, MOUSE, BUTTON, TRIGGER }

const ACTIONS := [
	["forward", "Forward"], ["back", "Backward"], ["left", "Left"], ["right", "Right"], ["jump", "Jump"], ["run", "Run"], ["duck", "Duck"],
	["fire", "Shoot or strike"], ["aim", "Aim"], ["reload", "Reload"], ["egg", "Egg"], ["hook", "Hook"], ["rattler", "Rattler"], ["horn", "Blunderhorn"],
	["glass", "Longglass"], ["bomb", "Bombs"], ["prev", "Previous weapon"], ["next", "Next weapon"], ["wall", "Wall"], ["ramp", "Ramp"], ["deck", "Floor"],
	["build", "Building mode"], ["pause", "Pause"], ["skip", "Skip a practice step"]]
const BUILDING := ["wall", "ramp", "deck"]
const ALONE := ["build", "pause"]                       # must work in both modes, so they share with nothing
const STICK_ONLY := ["forward", "back", "left", "right"] # on a controller this is a stick
const WEAPONS := ["hook", "rattler", "horn", "glass", "bomb"]

const M := MOUSE
const B := BUTTON
const T := TRIGGER

## device -> preset -> action -> code
const PRESETS := {
	"keys": {
		"standard": {"forward": KEY_W * 8, "back": KEY_S * 8, "left": KEY_A * 8, "right": KEY_D * 8, "jump": KEY_SPACE * 8, "run": KEY_SHIFT * 8, "duck": KEY_C * 8,
			"fire": MOUSE_BUTTON_LEFT * 8 + M, "aim": MOUSE_BUTTON_RIGHT * 8 + M, "reload": KEY_R * 8, "egg": KEY_G * 8,
			"hook": KEY_1 * 8, "rattler": KEY_2 * 8, "horn": KEY_3 * 8, "glass": KEY_4 * 8, "bomb": KEY_5 * 8, "prev": MOUSE_BUTTON_WHEEL_UP * 8 + M, "next": MOUSE_BUTTON_WHEEL_DOWN * 8 + M,
			"wall": KEY_Q * 8, "ramp": KEY_E * 8, "deck": KEY_F * 8, "build": 0, "pause": KEY_P * 8, "skip": KEY_N * 8},
		"builder": {"forward": KEY_W * 8, "back": KEY_S * 8, "left": KEY_A * 8, "right": KEY_D * 8, "jump": KEY_SPACE * 8, "run": KEY_SHIFT * 8, "duck": KEY_CTRL * 8,
			"fire": MOUSE_BUTTON_LEFT * 8 + M, "aim": MOUSE_BUTTON_RIGHT * 8 + M, "reload": KEY_R * 8, "egg": KEY_E * 8,
			"hook": KEY_F * 8, "rattler": KEY_1 * 8, "horn": KEY_2 * 8, "glass": KEY_3 * 8, "bomb": KEY_4 * 8, "prev": MOUSE_BUTTON_WHEEL_UP * 8 + M, "next": MOUSE_BUTTON_WHEEL_DOWN * 8 + M,
			"wall": KEY_Z * 8, "ramp": KEY_C * 8, "deck": KEY_X * 8, "build": KEY_Q * 8, "pause": KEY_P * 8, "skip": KEY_N * 8}},
	"pad": {
		# the triggers and the right shoulder button build while the building mode is on
		"builder": {"jump": JOY_BUTTON_A * 8 + B, "run": JOY_BUTTON_LEFT_STICK * 8 + B, "duck": JOY_BUTTON_RIGHT_STICK * 8 + B,
			"fire": JOY_AXIS_TRIGGER_RIGHT * 8 + T, "aim": JOY_AXIS_TRIGGER_LEFT * 8 + T, "reload": JOY_BUTTON_X * 8 + B, "egg": JOY_BUTTON_DPAD_DOWN * 8 + B,
			"hook": JOY_BUTTON_Y * 8 + B, "rattler": 0, "horn": 0, "glass": 0, "bomb": 0, "prev": JOY_BUTTON_LEFT_SHOULDER * 8 + B, "next": JOY_BUTTON_RIGHT_SHOULDER * 8 + B,
			"wall": JOY_AXIS_TRIGGER_RIGHT * 8 + T, "ramp": JOY_AXIS_TRIGGER_LEFT * 8 + T, "deck": JOY_BUTTON_RIGHT_SHOULDER * 8 + B,
			"build": JOY_BUTTON_B * 8 + B, "pause": JOY_BUTTON_START * 8 + B, "skip": JOY_BUTTON_BACK * 8 + B},
		"direct": {"jump": JOY_BUTTON_A * 8 + B, "run": JOY_BUTTON_LEFT_STICK * 8 + B, "duck": JOY_BUTTON_B * 8 + B,
			"fire": JOY_AXIS_TRIGGER_RIGHT * 8 + T, "aim": JOY_AXIS_TRIGGER_LEFT * 8 + T, "reload": JOY_BUTTON_X * 8 + B, "egg": JOY_BUTTON_DPAD_DOWN * 8 + B,
			"hook": JOY_BUTTON_Y * 8 + B, "rattler": 0, "horn": 0, "glass": 0, "bomb": 0, "prev": JOY_BUTTON_LEFT_SHOULDER * 8 + B, "next": JOY_BUTTON_RIGHT_SHOULDER * 8 + B,
			"wall": JOY_BUTTON_DPAD_LEFT * 8 + B, "ramp": JOY_BUTTON_DPAD_UP * 8 + B, "deck": JOY_BUTTON_DPAD_RIGHT * 8 + B,
			"build": 0, "pause": JOY_BUTTON_START * 8 + B, "skip": JOY_BUTTON_BACK * 8 + B}}}
const PRESET_NAMES := {"keys": [["standard", "Standard"], ["builder", "Builder"]], "pad": [["builder", "Builder"], ["direct", "Direct"]]}
const DEFAULT := {"keys": "standard", "pad": "builder"}

const NAMES := {
	"xbox": {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 6: "Menu", 7: "LS", 8: "RS", 9: "LB", 10: "RB", "l": "LT", "r": "RT"},
	"switch": {0: "B", 1: "A", 2: "Y", 3: "X", 4: "-", 6: "+", 7: "L3", 8: "R3", 9: "L", 10: "R", "l": "ZL", "r": "ZR"},
	"deck": {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 6: "Menu", 7: "L3", 8: "R3", 9: "L1", 10: "R1", "l": "L2", "r": "R2"},
	"playstation": {0: "Cross", 1: "Circle", 2: "Square", 3: "Triangle", 4: "Create", 6: "Options", 7: "L3", 8: "R3", 9: "L1", 10: "R1", "l": "L2", "r": "R2"}}

static var device := "pad" if Device.deck else "keys" # what was used last: "keys" or "pad"
static var pad_id := 0
static var version := 0          # rises whenever a name on screen may have changed
static var _now := {}

static func table(dev: String) -> Dictionary:
	if not _now.has(dev):
		var t: Dictionary = PRESETS[dev][DEFAULT[dev]].duplicate()
		var kept: Dictionary = Prefs.value("bindings_" + dev, {})
		for a in kept:
			if t.has(a) and kept[a] is int:
				t[a] = kept[a]
		_now[dev] = t
	return _now[dev]

## Another profile has other buttons.
static func reload() -> void:
	_now.clear()
	version += 1
	menu_buttons()

static func code(dev: String, action: String) -> int:
	return table(dev).get(action, 0)

static func _save(dev: String) -> void:
	Prefs.put("bindings_" + dev, _now[dev])
	version += 1

static func use_preset(dev: String, name: String) -> void:
	_now[dev] = PRESETS[dev][name].duplicate()
	_save(dev)

## Name of the preset in use, or "" after own changes.
static func preset(dev: String) -> String:
	for n in PRESETS[dev]:
		if PRESETS[dev][n] == table(dev):
			return n
	return ""

## Building buttons may double as others only while there is a building mode to tell them apart.
static func _clash(dev: String, a: String, b: String) -> bool:
	if a in ALONE or b in ALONE:
		return true
	return (a in BUILDING) == (b in BUILDING) or code(dev, "build") == 0

## True if this building action only works in the building mode, because its button does something else otherwise.
static func needs_mode(dev: String, a: String) -> bool:
	var t := table(dev)
	return t[a] != 0 and t.keys().any(func(b): return b not in BUILDING and t[b] == t[a])

## Gives an action a new button. Whatever had it before gets the old one in return, or none if that one is still in use.
## Returns the action that cannot do without its button, then nothing has changed, else "".
static func assign(dev: String, action: String, c: int) -> String:
	var t := table(dev)
	var old: int = t[action]
	if c == old:
		return ""
	var losers := t.keys().filter(func(a): return a != action and t[a] == c and _clash(dev, a, action))
	var taken := {}
	for l in losers:
		taken[l] = old == 0 or t.keys().any(func(a): return a != action and a != l and t[a] == old and _clash(dev, a, l))
		if taken[l] and l in ALONE:
			return l
	for l in losers:
		t[l] = 0 if taken[l] else old
	t[action] = c
	_save(dev)
	return ""

## ---- events and state ----
## [code, pressed] of an event, or [0, false] if it is none of a button.
static func read(ev: InputEvent) -> Array:
	if ev is InputEventKey and not ev.echo:
		return [int(ev.physical_keycode) * 8 + KEY, ev.pressed]
	if ev is InputEventMouseButton:
		return [int(ev.button_index) * 8 + MOUSE, ev.pressed]
	if ev is InputEventJoypadButton:
		return [int(ev.button_index) * 8 + BUTTON, ev.pressed]
	if ev is InputEventJoypadMotion and ev.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		return [int(ev.axis) * 8 + TRIGGER, ev.axis_value > 0.4]
	return [0, false]

static func of_pad(c: int) -> bool:
	return c % 8 >= BUTTON

static func down(c: int) -> bool:
	match c % 8:
		KEY: return c > 0 and Input.is_physical_key_pressed((c / 8) as Key)
		MOUSE: return not Device.touch and Input.is_mouse_button_pressed((c / 8) as MouseButton)
		BUTTON: return Input.is_joy_button_pressed(pad_id, (c / 8) as JoyButton)
	return Input.get_joy_axis(pad_id, (c / 8) as JoyAxis) > 0.4

static func use(dev: String, id := 0) -> void:
	if dev != device or (dev == "pad" and id != pad_id):
		device = dev
		pad_id = id if dev == "pad" else pad_id
		version += 1

## ---- names ----
## Steam shows every controller as the same one, but keeps a list of what they really are; it changes while the game runs.
static var _steam := ""

static func ask_steam() -> void:
	var path := OS.get_environment("SteamVirtualGamepadInfo")
	var now := FileAccess.get_file_as_string(path) if path != "" and FileAccess.file_exists(path) else ""
	if now != _steam:
		_steam = now
		version += 1
		menu_buttons()

## The names for the controller in this slot of Steam's list, or "" if it says nothing of use.
static func steam_style(list: String, slot: int) -> String:
	var here := false
	for line in list.split("\n"):
		line = line.strip_edges()
		if line.begins_with("["):
			here = line == "[slot %d]" % slot
		elif here and line.begins_with("type="):
			var t := line.trim_prefix("type=")
			if t.begins_with("switch") or t.begins_with("joycon"): return "switch"
			if t.begins_with("ps"): return "playstation"
			if t.begins_with("xbox"): return "xbox"
	return ""

static func style() -> String:
	var s: String = Prefs.value("pad_names", "auto")
	if s != "auto":
		return s
	s = steam_style(_steam, maxi(Input.get_connected_joypads().find(pad_id), 0))
	if s != "":
		return s
	var info := Input.get_joy_info(pad_id) if pad_id in Input.get_connected_joypads() else {}
	match str(info.get("vendor_id", "")).to_int():
		0x057e: return "switch"
		0x054c: return "playstation"
	var n := Input.get_joy_name(pad_id).to_lower()
	for w in ["nintendo", "switch", "joy-con", "joycon"]:
		if n.contains(w):
			return "switch"
	for w in ["playstation", "dualsense", "dualshock", "ps3", "ps4", "ps5", "sony"]:
		if n.contains(w):
			return "playstation"
	return "deck" if Device.deck else "xbox"

static func name_of(c: int) -> String:
	if c == 0:
		return "–"
	var v := c / 8
	match c % 8:
		KEY:
			match v:
				KEY_SPACE: return _tr("Space")
				KEY_SHIFT: return _tr("Shift")
				KEY_CTRL: return _tr("Ctrl")
			var k := DisplayServer.keyboard_get_label_from_physical(v as Key) if DisplayServer.get_name() != "headless" else v as Key
			return OS.get_keycode_string(k if k != KEY_NONE else v as Key)
		MOUSE:
			var names := {1: "Left click", 2: "Right click", 3: "Middle click", 4: "Wheel up", 5: "Wheel down"}
			return _tr(names[v]) if names.has(v) else _tr("Mouse button %d") % (v - 4)
	var n: Dictionary = NAMES[style()]
	if c % 8 == TRIGGER:
		return n["l" if v == JOY_AXIS_TRIGGER_LEFT else "r"]
	if v >= JOY_BUTTON_DPAD_UP and v <= JOY_BUTTON_DPAD_RIGHT:
		return _tr(["Pad up", "Pad down", "Pad left", "Pad right"][v - JOY_BUTTON_DPAD_UP])
	return _tr(n[v]) if n.has(v) else _tr("Button %d") % v

## The button for an action on the device in use.
static func label(action: String) -> String:
	return name_of(code(device, action))

## Fills {jump}, {fire} ... into a text; {move} and {look} are sticks, keys or the mouse.
static func fill(text: String) -> String:
	var on_pad := device == "pad"
	var swapped: bool = Prefs.value("sticks", "normal") == "swapped"
	var move := _tr("right stick" if swapped else "left stick") if on_pad else " ".join(STICK_ONLY.map(func(a): return label(["forward", "left", "back", "right"][STICK_ONLY.find(a)])))
	var out := text.replace("{move}", move).replace("{look}", _tr("left stick" if swapped else "right stick") if on_pad else _tr("Mouse"))
	for a in ACTIONS:
		out = out.replace("{%s}" % a[0], label(a[0]))
	return out

## In menus the button that says A confirms and the one that says B goes back, also where they are the other way round.
static func menu_buttons() -> void:
	var yes := JOY_BUTTON_B if style() == "switch" else JOY_BUTTON_A
	for q in [["ui_accept", yes], ["ui_cancel", JOY_BUTTON_A if yes == JOY_BUTTON_B else JOY_BUTTON_B]]:
		for e in InputMap.action_get_events(q[0]):
			if e is InputEventJoypadButton:
				InputMap.action_erase_event(q[0], e)
		var e := InputEventJoypadButton.new()
		e.device = -1
		e.button_index = q[1]
		InputMap.action_add_event(q[0], e)

static func _tr(s: String) -> String:
	return TranslationServer.translate(s)
