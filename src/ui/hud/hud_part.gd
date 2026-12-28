extends Control
## A piece of the HUD that is redrawn only when the values it shows change.

var _key: Variant = null
var _home := []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func refresh(key: Variant) -> void:
	if typeof(key) != typeof(_key) or key != _key:
		_key = key
		queue_redraw()

## Puts the part at `offset` from a corner or edge given as anchor (0..1).
func place(anchor: Vector2, offset: Vector2, extent: Vector2) -> void:
	if _home.is_empty():
		_home = [anchor, offset, extent]
	anchor_left = anchor.x
	anchor_right = anchor.x
	anchor_top = anchor.y
	anchor_bottom = anchor.y
	offset_left = offset.x
	offset_top = offset.y
	offset_right = offset.x + extent.x
	offset_bottom = offset.y + extent.y

## Another place and size for small screens; without arguments back to where place() first put it.
func move(anchor := Vector2.INF, offset := Vector2.ZERO, factor := 1.0) -> void:
	scale = Vector2.ONE * factor
	if anchor == Vector2.INF:
		place(_home[0], _home[1], _home[2])
	else:
		place(anchor, offset, _home[2])
