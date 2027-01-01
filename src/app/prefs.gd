class_name Prefs
## Settings and results. Every choice is written the moment it is made.

const PATH := "user://settings.cfg"
## What belongs to the profile in use, see Profiles. Everything else belongs to the device.
const PERSONAL := ["name", "outfit", "matches", "wins", "recent", "bots", "mouse", "touch", "touch_side", "touch_places", "stick", "sticks", "pad_names", "duck", "invert_y", "bindings_keys", "bindings_pad"]

static var profile := 1
static var _file: ConfigFile

static func _load() -> void:
	if _file:
		return
	_file = ConfigFile.new()
	_file.load(PATH) # a missing file just means defaults
	if not _file.has_section_key("app", "profiles"): # from before there were profiles
		for k in PERSONAL:
			if _file.has_section_key("app", k):
				_file.set_value(_part(1, k), k, _file.get_value("app", k))
				_file.erase_section_key("app", k)
		_file.set_value("app", "profiles", [1])
	var all: Variant = _file.get_value("app", "profiles")
	if not all is Array or all.is_empty() or all.any(func(i: Variant) -> bool: return not i is int):
		_file.set_value("app", "profiles", [1])
	profile = value("profile", 1)
	if profile not in value("profiles", [1]):
		profile = value("profiles", [1])[0]

static func _part(id: int, key: String) -> String:
	return "profile_%d" % id if key in PERSONAL else "app"

static func value(key: String, default: Variant) -> Variant:
	_load()
	return value_of(profile, key, default)

static func value_of(id: int, key: String, default: Variant) -> Variant:
	_load()
	var v: Variant = _file.get_value(_part(id, key), key, default)
	return v if typeof(v) == typeof(default) else default

static func put(key: String, v: Variant) -> void:
	_load()
	_file.set_value(_part(profile, key), key, v)
	_file.save(PATH)

static func use(id: int) -> void:
	_load()
	profile = id
	put("profile", id)

static func forget(id: int) -> void:
	_load()
	if _file.has_section("profile_%d" % id):
		_file.erase_section("profile_%d" % id)
		_file.save(PATH)
