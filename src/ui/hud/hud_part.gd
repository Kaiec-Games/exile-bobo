extends Control
## A piece of the HUD that is redrawn only when the values it shows change.

var _key: Variant = null

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func refresh(key: Variant) -> void:
	if typeof(key) != typeof(_key) or key != _key:
		_key = key
		queue_redraw()

## Puts the part at `offset` from a corner or edge given as anchor (0..1).
func place(anchor: Vector2, offset: Vector2, extent: Vector2) -> void:
	anchor_left = anchor.x
	anchor_right = anchor.x
	anchor_top = anchor.y
	anchor_bottom = anchor.y
	offset_left = offset.x
	offset_top = offset.y
	offset_right = offset.x + extent.x
	offset_bottom = offset.y + extent.y
