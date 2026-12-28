class_name Governor
extends Node
## Keeps the game fluid on "auto": first lowers the inner resolution, then the graphics level. Never raises
## anything during a match, so the picture cannot swing back and forth.

signal level_changed

const LIMIT := 1.0 / 50.0    # slower than this on average counts as not fluid
const WINDOW := 2.5

var enabled := false
var scale_now := 1.0
var _sum := 0.0
var _n := 0
var _skip := 1.5            # loading and shader compilation do not count

func settle() -> void:
	_sum = 0.0
	_n = 0
	_skip = 1.5

func _process(dt: float) -> void:
	if not enabled or not DisplayServer.window_is_focused():
		return
	if _skip > 0:
		_skip -= minf(dt, 0.1)
		return
	_sum += dt
	_n += 1
	if _sum < WINDOW:
		return
	var slow := _sum / _n > LIMIT
	settle()
	if not slow:
		return
	if scale_now > Quality.now.scale - 0.15 and scale_now > 0.56:
		scale_now -= 0.1
		get_viewport().scaling_3d_scale = scale_now
	elif Quality.level != "low":
		Quality.use("low" if Quality.level == "medium" else "medium")
		Prefs.put("auto_level", Quality.level)
		level_changed.emit()
