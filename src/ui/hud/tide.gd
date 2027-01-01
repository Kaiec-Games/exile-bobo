extends "res://src/ui/hud/hud_part.gd"
## Countdown to the next rise (top left) and a gauge comparing the own height with the sea and its next level.

var _rising := false
var _seconds := 0
var _share := 0.0
var _own := 0.0      # own height above the sea
var _next := 0.0     # next level above the sea
var _wet := false
var _dry := false    # no flood: the panel shows the time limit instead
var _limit := false

func _init() -> void:
	super()
	place(Vector2.ZERO, Vector2(16, 14), Vector2(300, 330))

func update(sim: MatchSim, height: float) -> void:
	_rising = sim.rising
	_seconds = ceili(maxf(sim.phase_left, 0))
	_share = clampf(sim.phase_left / maxf(sim.phase_length, 0.1), 0, 1)
	_dry = sim.dry
	_limit = sim.phase_length > 0
	var next: float = sim.tide if sim.dry else sim.tide + Rules.RISE_BY * (clampf(sim.phase_left / maxf(sim.phase_length, 0.1), 0, 1) if sim.rising else 1.0)
	_own = height - sim.tide
	_next = next - sim.tide
	_wet = height + 0.9 < sim.tide
	refresh([_rising, _seconds, int(_share * 200), int(_own * 5), int(_next * 8), _wet, _dry, _limit])

func _draw() -> void:
	var p := UiPaint.new()
	var top := Look.CORAL if _rising else UiTheme.PANEL_TOP
	var low := Color("b8334f") if _rising else UiTheme.PANEL_LOW
	if not _dry or _limit:
		_draw_countdown(p, top, low)
	_draw_gauge(p)

func _draw_countdown(p: UiPaint, top: Color, low: Color) -> void:
	p.panel(Rect2(10, 8, 254, 80), Color(top, 0.95), Color(low, 0.95), 18, 12)
	p.disc(Vector2(48, 45), 25, UiTheme.DEEP)
	UiIcons.wave(p, Vector2(48, 44), 17, Look.WATER.lightened(0.35))
	var bar := Rect2(86, 68, 160, 8)
	p.poly(UiPaint.outline(bar.grow(3), 5, 3), UiTheme.DEEP)
	p.bar(bar, 1.0 - _share, UiTheme.PICK_TOP if _rising else Look.WATER.lightened(0.3), UiTheme.PICK_LOW if _rising else Look.WATER, 3)

func _draw_gauge(p: UiPaint) -> void:
	# gauge: the sea fills the lower part, the dashed line is where it stops next
	var g := Rect2(18, 108, 44, 200)
	p.panel(g, Color(UiTheme.PANEL_TOP, 0.9), Color(UiTheme.PANEL_LOW, 0.92), 16, 8, 4)
	var inner := Rect2(23, 114, 34, 186)
	var span := 18.0
	var sea_y := inner.end.y - 42.0
	var scale_y := (sea_y - inner.position.y - 8.0) / span
	p.poly(UiPaint.outline(Rect2(inner.position.x, sea_y, inner.size.x, inner.end.y - sea_y), 8, 1), Look.WATER, Look.WATER_DEEP)
	p.line(PackedVector2Array([Vector2(inner.position.x, sea_y), Vector2(inner.end.x, sea_y)]), 3.0, Look.FOAM)
	var next_y := sea_y - minf(_next, span) * scale_y
	p.poly(PackedVector2Array([Vector2(inner.position.x, next_y), Vector2(inner.end.x, next_y), Vector2(inner.end.x, sea_y - 2), Vector2(inner.position.x, sea_y - 2)]), Color(Look.CORAL if _rising else Look.WATER, 0.38))
	for i in 4:
		var x := inner.position.x + i * 9.5
		p.line(PackedVector2Array([Vector2(x, next_y), Vector2(x + 5.5, next_y)]), 3.0, Look.CORAL.lightened(0.15) if _rising else UiTheme.PICK_TOP)
	var me_y := clampf(sea_y - _own * scale_y, inner.position.y + 9, inner.end.y - 9)
	var safe := _own > _next + 0.2
	var col := Look.CORAL if _wet else (Color("8cef6a") if safe else UiTheme.PICK_TOP)
	p.poly(PackedVector2Array([Vector2(59, me_y), Vector2(74, me_y - 11), Vector2(74, me_y + 11)]), UiTheme.DEEP)
	p.poly(PackedVector2Array([Vector2(63, me_y), Vector2(73, me_y - 7), Vector2(73, me_y + 7)]), col)
	p.disc(Vector2(40, me_y), 11, UiTheme.DEEP)
	UiIcons.fighter(p, Vector2(40, me_y), 8.5, col)
	p.flush(self)
	var texts := [] if _dry and not _limit else [[Vector2(166, 30), tr("Time left") if _dry else (tr("Tide rising") if _rising else tr("Tide rises in")), UiTheme.PAPER, true]]
	var label := "%+.0f m" % roundf(_own)
	texts.append([Vector2(80 + UiTheme.width(label, 19) * 0.5, me_y), label, col, true])
	UiTheme.write_group(self, texts, 19, 6)
	if not _rising and (_limit or not _dry):
		UiTheme.write(self, Vector2(166, 51), "%d:%02d" % [_seconds / 60, _seconds % 60], 22, UiTheme.PICK_TOP if _seconds <= 8 else UiTheme.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 6, UiTheme.title())
