extends "res://src/ui/hud/hud_part.gd"
## Fighters left and own knock-outs, top centre.

var _left := 0
var _kos := 0

func _init() -> void:
	super()
	place(Vector2(0.5, 0), Vector2(-120, 12), Vector2(240, 60))

func update(left: int, kos: int) -> void:
	_left = left
	_kos = kos
	refresh([left, kos])

func _draw() -> void:
	var p := UiPaint.new()
	for i in 2:
		var r := Rect2(10 + i * 118, 6, 102, 42)
		p.panel(r, Color(UiTheme.PANEL_TOP, 0.92), Color(UiTheme.PANEL_LOW, 0.94), 14, 9, 4)
	UiIcons.fighter(p, Vector2(40, 24), 13, UiTheme.PAPER)
	UiIcons.cross(p, Vector2(156, 25), 10, Look.CORAL)
	p.flush(self)
	UiTheme.write_group(self, [[Vector2(80, 26), str(_left), UiTheme.PAPER, true], [Vector2(197, 26), str(_kos), UiTheme.PAPER, true]], 28, 6, UiTheme.title())
