class_name Governor
extends Node
## Keeps the game fluid on "auto": first lowers the inner resolution, then the graphics level. Never raises
## anything during a match, so the picture cannot swing back and forth. One exception on a Steam Deck: the player can
## limit the frame rate outside the game. If a lower step brings nothing, it is taken back once and for all.

signal level_changed

const LIMIT := 1.0 / 50.0    # slower than this on average counts as not fluid
const WINDOW := 2.5

var enabled := false
var scale_now := 1.0
var _before := 0.0          # Deck: seconds per frame before the last step, 0 = no step to check
var _undo := []             # scale and level before it
var _limited := false       # Deck: slow because somebody wants it so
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
	var mean := _sum / _n
	settle()
	judge(mean)

## mean: seconds per frame over the last while.
func judge(mean: float) -> void:
	if _before > 0.0:
		if mean > _before * 0.98: # a limit holds the pace to a fraction of a percent
			_limited = true
			if Quality.level != _undo[1]:
				_level(_undo[1])
			_scale(_undo[0])
		_before = 0.0
	if mean <= LIMIT or _limited:
		return
	var was := [scale_now, Quality.level]
	if scale_now > Quality.full_scale() - 0.15 and scale_now > 0.56:
		_scale(scale_now - 0.1)
	elif Quality.level != "low":
		_level("low" if Quality.level == "medium" else "medium")
	else:
		return
	if Device.deck:
		_before = mean
		_undo = was

## After a new choice of graphics: judge afresh.
func restart() -> void:
	_before = 0.0
	_limited = false
	settle()

func _scale(to: float) -> void:
	scale_now = to
	get_viewport().scaling_3d_scale = to

func _level(to: String) -> void:
	Quality.use(to)
	Prefs.put("auto_level", to)
	level_changed.emit()
