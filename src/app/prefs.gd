class_name Prefs
## Settings and results. Every choice is written the moment it is made.

const PATH := "user://settings.cfg"
static var _file: ConfigFile

static func value(key: String, default: Variant) -> Variant:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(PATH) # a missing file just means defaults
	var v: Variant = _file.get_value("app", key, default)
	return v if typeof(v) == typeof(default) else default

static func put(key: String, v: Variant) -> void:
	value(key, v)
	_file.set_value("app", key, v)
	_file.save(PATH)
